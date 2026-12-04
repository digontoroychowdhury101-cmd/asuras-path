-- M1-10. Paste into a temporary server Script in ServerScriptService during solo Studio Play.
-- The live combat step emits KO events for disposable foes. The finisher is a fighter copy.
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
		task.wait(0.05)
	until os.clock() >= deadline
	return nil
end

local function sameProfile(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in a do
		if key ~= "lastSaveTime" and not sameProfile(value, b[key]) then return false end
	end
	for key in b do
		if key ~= "lastSaveTime" and a[key] == nil then return false end
	end
	return true
end

local Characters, entitiesFolder, disconnect, verifyPlayer
local spawned = {}
script:SetAttribute("Done", nil)
local ok, problem = pcall(function()
	stage("setup")
	local Players = game:GetService("Players")
	local rs = game:GetService("ReplicatedStorage").AsurasPath
	local services = game:GetService("ServerScriptService").AsurasPath.Services
	assert(game:GetService("RunService"):IsStudio(), "run in Studio Play")
	local Persistence = require(services.PersistenceService)
	assert(Persistence.IsMock, "Studio must use in-memory profiles")
	local Store = require(services.ProfileStore)
	local AI = require(services.AIService)
	Characters = require(services.CharacterService)
	local Combat = require(rs.Simulation.CombatRules)
	local Tempo = require(rs.Simulation.Tempo)
	local Config = require(rs.Config)
	local Settings = require(rs.Shared.CombatSettings)
	local Overworld = require(rs.Shared.Overworld)
	local World = require(rs.Shared.WorldDefinitions)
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
	local profileBefore = assert(Persistence.Get(id), "player profile is unavailable")
	verifyPlayer = function()
		assert(player.Parent and sameProfile(profileBefore, Persistence.Get(id)), "player left or profile changed")
	end
	local root = assert(workspace:FindFirstChild(Config.Names.Root), "world root is missing")
	entitiesFolder = assert(root:FindFirstChild("Entities"), "entity folder is missing")
	local suffix = "_" .. game:GetService("HttpService"):GenerateGUID(false)
	local mob = World.Mobs.CorruptWanderingMonk
	local origin = entity.Root.CFrame + Vector3.new(0, 60, 0)
	local function spawnFoe(label, offset)
		local fixture = { Name = label .. suffix }
		table.insert(spawned, fixture)
		-- Use the mob spawn spec without a Definition so AI never registers a reward-bearing agent.
		fixture.Id = assert(Characters.SpawnEnemy({
			Name = fixture.Name,
			Weapon = mob.Weapon,
			CFrame = origin * CFrame.new(offset, 0, 0),
			Stats = mob.Stats,
			BodyColor = mob.BodyColor,
		}), "could not spawn " .. label)
		local foe = assert(Characters.GetEntity(fixture.Id), "foe entity is missing")
		foe.Root.Anchored = true
		return foe
	end

	local burner = spawnFoe("ProbeBurnSource", -16)
	local finished = spawnFoe("ProbeFinishedFoe", 0)
	local burned = spawnFoe("ProbeBurnedFoe", 16)
	assert(not AI.GetAgent(finished.Id) and not AI.GetAgent(burned.Id), "test foes must be reward-free")
	local kos = { [finished.Id] = {}, [burned.Id] = {} }
	disconnect = Characters.Subscribe(function(event)
		local hits = kos[event.Target]
		if hits and event.Kind == "KO" then
			table.insert(hits, { Source = event.Source, At = Characters.Now() })
		end
	end)
	local function burn(fighter, now)
		fighter.BurnRate, fighter.BurnUntil, fighter.BurnSource = 40, now + 4, burner.Id
	end

	stage("killing-finish")
	local now = Characters.Now()
	local finisher = Store.Copy(entity.Fighter)
	local victim, finishKOs = finished.Fighter, kos[finished.Id]
	victim.ActiveHP = 20
	burn(victim, now)
	assert(Combat.addPosture(victim, Combat.maxPosture(victim) + 1, now, nil, id), "could not break the foe's stance")
	assert(victim.State == "StanceBroken", "foe did not enter StanceBroken")
	Combat.executeDeathblow(finisher, victim, now, nil)
	assert(victim.State == "DeathblowVictim" and victim.ActiveHP == 0 and victim.PendingKO, "finish did not set up a killing window")
	local windowEnd = now + Settings.Stun.DeathblowVictim
	assert(waitFor(function() return Characters.Now() >= now + 0.25 end, 3), "combat step did not advance")
	assert(Characters.Now() < windowEnd and victim.State == "DeathblowVictim" and #finishKOs == 0,
		"burn ended the killing finish before its window expired")
	assert(waitFor(function() return Characters.Now() >= windowEnd + 0.3 end, 6), "finish window did not elapse")
	assert(#finishKOs == 1 and victim.State == "KO", "expected one KO from the killing finish")
	assert(finishKOs[1].Source == id and finishKOs[1].At >= windowEnd - Tempo.TickSeconds * 0.5,
		"killing finish KO was early or credited the wrong source: " .. tostring(finishKOs[1].Source))
	log("PASS live burn ticks left the finish intact and the finisher got the only KO")

	stage("burn-only")
	now = Characters.Now()
	local burnVictim, burnKOs = burned.Fighter, kos[burned.Id]
	assert(burnVictim.State == "Idle", "burn-only foe is not idle")
	burnVictim.ActiveHP = 5
	burn(burnVictim, now)
	assert(waitFor(function() return Characters.Now() >= now + 1 end, 4), "burn-only window did not elapse")
	assert(#burnKOs == 1 and burnVictim.State == "KO", "expected one KO from burn alone")
	assert(burnKOs[1].Source == burnVictim.BurnSource and burnKOs[1].Source == burner.Id,
		"burn-only KO credited the wrong source: " .. tostring(burnKOs[1].Source))
	log("PASS burn alone credited BurnSource once")
end)

local failures = {}
if not ok then table.insert(failures, tostring(problem)) end
local function cleanup(name, action)
	local restored, err = pcall(action)
	if not restored then table.insert(failures, name .. ": " .. tostring(err)) end
end

stage("restore")
-- Only the fighter copy was changed. Verify the player's snapshot before despawning fixtures.
cleanup("player", function() if verifyPlayer then verifyPlayer() end end)
cleanup("KO subscription", function() if disconnect then disconnect() end end)
for _, fixture in spawned do
	cleanup(fixture.Name, function()
		if fixture.Id then Characters.DespawnEnemy(fixture.Id) end
	end)
	cleanup(fixture.Name .. " model", function()
		local model = entitiesFolder:FindFirstChild(fixture.Name)
		if model then model:Destroy() end
	end)
end

stage("done")
local result = if #failures == 0 then "PASS" else "FAIL: " .. table.concat(failures, " | ")
log(result)
script:SetAttribute("Done", result)
