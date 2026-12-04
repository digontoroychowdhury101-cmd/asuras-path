-- M1-09. Paste into a temporary server Script in ServerScriptService during solo Studio Play.
-- The live altar hook uses a private store. Ranked stats are checked on a copied record.
local out = {}
local function log(message)
	table.insert(out, message)
	script:SetAttribute("Log", table.concat(out, "\n"))
end

local function stage(name)
	script:SetAttribute("Stage", name)
	log("STAGE " .. name)
end

local function waitFor(read, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = read()
		if value then return value end
		task.wait(0.1)
	until os.clock() >= deadline
	return nil
end

local function same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in a do
		if not same(value, b[key]) then return false end
	end
	for key in b do
		if a[key] == nil then return false end
	end
	return true
end

local restorePlayer, restoreSession, restoreRoutes, verifyProfile
script:SetAttribute("Done", nil)
local ok, problem = pcall(function()
	stage("setup")
	local Players = game:GetService("Players")
	local CollectionService = game:GetService("CollectionService")
	local rs = game:GetService("ReplicatedStorage").AsurasPath
	local services = game:GetService("ServerScriptService").AsurasPath.Services
	assert(game:GetService("RunService"):IsStudio(), "run in Studio Play")
	local Persistence = require(services.PersistenceService)
	assert(Persistence.IsMock, "Studio must use in-memory profiles")
	local Store = require(services.ProfileStore)
	local Schema = require(rs.ProfileSchema)
	local World = require(rs.Shared.WorldDefinitions)
	local Overworld = require(rs.Shared.Overworld)
	local AI = require(services.AIService)
	local Characters = require(services.CharacterService)
	local WorldService = require(services.WorldService)
	local Colosseum = require(services.ColosseumService)
	assert(waitFor(function()
		local map = workspace:FindFirstChild(Overworld.Root)
		return map and map:GetAttribute("AllReadySeconds") ~= nil
	end, 180), "overworld is not ready")
	local player = assert(waitFor(function()
		local roster = Players:GetPlayers()
		local first = roster[1]
		return if #roster == 1 and first:GetAttribute("AsuraEssence") ~= nil then first else nil
	end, 45), "run with one ready player")
	local id = player.UserId
	local entity = assert(waitFor(function()
		local e = Characters.GetEntity(id)
		return if e and e.Fighter.State == "Idle" and not e.Duel and not Characters.IsSettling(id) then e else nil
	end, 15), "player must be idle and outside a duel")
	local session = assert(WorldService.GetSession(id), "world session is missing")
	assert(not session.Fight and not AI.IsHunting(id), "player is in a fight")
	local altar = World.Altars.Altar_SanctuaryBonfire
	assert(#World.spawnsIn(altar.Region) == 0, "probe altar would reset live mobs")
	local anchor
	for _, tagged in CollectionService:GetTagged("AsuraAltar") do
		if tagged:GetAttribute("AltarId") == altar.Id then
			anchor = if tagged:IsA("Model") then tagged.PrimaryPart else tagged
			break
		end
	end
	assert(anchor and anchor:IsA("BasePart"), "bonfire anchor is missing")
	assert(waitFor(function() return not session.Processing and #session.Queue == 0 end, 10), "world queue is busy")
	assert(Players:GetPlayers()[1] == player and #Players:GetPlayers() == 1 and Characters.GetEntity(id) == entity
		and entity.Fighter.State == "Idle" and not entity.Duel and not session.Fight and not AI.IsHunting(id),
		"player or combat state changed during setup")

	local originalEngine, originalGet, originalShelter = Persistence.Engine, Persistence.Get, AI.Shelter
	local before = assert(originalGet(id), "player profile is unavailable")
	verifyProfile = function()
		assert(same(before, originalGet(id)), "player profile changed")
	end
	local memory = {}
	local engine = Store.new({ UpdateAsync = function(_, key, update)
		local value = update(Store.Copy(memory[key]))
		if value ~= nil then memory[key] = Store.Copy(value) end
		return Store.Copy(value)
	end }, Schema, { owner = "m1_09", now = os.time, wait = task.wait, attempts = 1, leaseSeconds = 180 })
	assert(engine:Load(id))
	local base = Store.DeriveStats(engine:Get(id).souls)
	local hooks = Characters.GetHooks()
	assert(hooks.Stats and hooks.Rest, "world stats or altar rest hook is missing")

	local fighter, shrine = entity.Fighter, entity.Shrine
	local pivot, root = entity.Model:GetPivot(), entity.Root
	local linear, angular = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
	local humanoid = entity.Humanoid
	local maxHealth, health, mirrored = humanoid.MaxHealth, humanoid.Health, entity.MirroredHealth
	restorePlayer = function()
		entity.Fighter, entity.Shrine, entity.MirroredHealth = fighter, shrine, mirrored
		if entity.Model.Parent and root.Parent then
			entity.Model:PivotTo(pivot)
			root.AssemblyLinearVelocity = linear
			root.AssemblyAngularVelocity = angular
		end
		if humanoid.Parent then
			humanoid.MaxHealth, humanoid.Health = maxHealth, health
		end
	end
	local sessionBefore = table.clone(session)
	restoreSession = function()
		table.clear(session)
		for key, value in sessionBefore do session[key] = value end
	end
	restoreRoutes = function()
		Persistence.Engine, Persistence.Get, AI.Shelter = originalEngine, originalGet, originalShelter
		WorldService.Refresh(id)
	end

	-- The empty Sanctuary region has no mobs to reset. Preserve the player's existing shelter.
	AI.Shelter = function(userId, ...)
		if userId ~= id then originalShelter(userId, ...) end
	end
	Persistence.Engine = engine
	Persistence.Get = function(userId)
		if userId == id then return engine:Get(id) end
		return originalGet(userId)
	end
	session.Queue, session.Altars = {}, table.clone(session.Altars)
	session.Unbanked, session.PendingOre, session.PendingMastery, session.ElixirsDirty = 0, 0, {}, false
	entity.Fighter = Store.Copy(fighter)
	entity.Model:PivotTo(CFrame.new(anchor.Position + Vector3.new(0, 4, 0)))

	local function restWith(count, hpBonus, postureBonus)
		assert(engine:Transaction(id, function(p)
			local flags = {}
			for index = 1, count do flags["Guard" .. index] = true end
			p.souls.world.minibosses = flags
		end))
		-- A rest refills the applied pools. Load the case through the live progression hooks first.
		Characters.ApplyStats(id, assert(hooks.Stats(id), "test profile stats are missing"), false)
		local trial = entity.Fighter
		trial.ActiveHP = math.min(trial.ActiveHP, 20)
		local rested, reason = hooks.Rest(id)
		assert(rested and reason == "Rest" and trial.State == "RestingAtShrine", "altar rest failed: " .. tostring(reason))
		assert(not session.Processing and #session.Queue == 0, "test altar commit did not finish")
		assert(trial.MaxHP == base.MaxHP + hpBonus and trial.ActiveHP == trial.MaxHP,
			string.format("%d beads gave HP %.2f/%.2f; expected %d", count, trial.ActiveHP, trial.MaxHP, base.MaxHP + hpBonus))
		assert(trial.PostureCapacity == base.PostureCapacity + postureBonus and trial.Posture == 0,
			string.format("%d beads gave posture capacity %.2f; expected %d", count, trial.PostureCapacity, base.PostureCapacity + postureBonus))
		log(string.format("PASS %d beads: rest refilled health, maximum HP +%d, posture capacity +%d", count, hpBonus, postureBonus))
	end

	stage("three-beads")
	restWith(3, 0, 0)
	local rose, reason = Characters.Rest(id)
	assert(rose and reason == "Rose", "could not rise between rests")

	stage("four-beads")
	restWith(4, 6, 3)

	stage("ranked")
	-- Mirror ColosseumService.rankedStats on a copy, as the offline test does.
	local ranked = engine:Get(id).souls
	for index = 5, 24 do ranked.world.minibosses["Guard" .. index] = true end
	ranked.attributes = Colosseum.NormalizeAttributes(ranked.attributes)
	ranked.inventory.reinforcement = {}
	ranked.rpg = nil
	local withBeads = Store.DeriveStats(ranked)
	ranked.world = nil
	local withoutWorld = Store.DeriveStats(ranked)
	local noBeads = Store.DefaultSouls()
	noBeads.attributes = ranked.attributes
	local rankedBase = Store.DeriveStats(noBeads)
	assert(withBeads.MaxHP == rankedBase.MaxHP + 36 and withBeads.PostureCapacity == rankedBase.PostureCapacity + 18,
		"the 24-bead control did not earn six steps")
	assert(withoutWorld.MaxHP == rankedBase.MaxHP and withoutWorld.PostureCapacity == rankedBase.PostureCapacity,
		"ranked view retained a vow-bead bonus")
	log("PASS ranked stat view drops the health and posture bonuses")
end)

local failures = {}
if not ok then table.insert(failures, tostring(problem)) end
local function cleanup(name, action)
	if not action then return end
	local restored, err = pcall(action)
	if not restored then table.insert(failures, name .. ": " .. tostring(err)) end
end

stage("restore")
cleanup("player", restorePlayer)
cleanup("world session", restoreSession)
cleanup("profile routes and mirrors", restoreRoutes)
cleanup("profile snapshot", verifyProfile)

stage("done")
local result = if #failures == 0 then "PASS" else "FAIL: " .. table.concat(failures, " | ")
log(result)
script:SetAttribute("Done", result)
