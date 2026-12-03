--!strict
-- Paste into a temporary server Script during Studio Play. Read Log and Done.
-- A solo run checks the live mob's base stats, then uses a synthetic roster on a
-- copy of its fighter to check the two-player multipliers and the Startup gate.
-- Two real clients are needed to verify live roster changes, replicated banners
-- and rewards. Form a party, approach a common mob together, and check "Sized for 2".
-- Step away during its windup and check the tag and caps change after the strike.
-- Rejoin before the kill and check each player receives the full Essence and one ore.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local output: { string } = {}
local function log(message: string)
	table.insert(output, message)
	script:SetAttribute("Log", table.concat(output, "\n"))
end

local function check(name: string, test: () -> ())
	local ok, err = pcall(test)
	log(if ok then "PASS " .. name else "FAIL " .. name .. " " .. tostring(err))
end

local function waitFor<T>(value: () -> T?, seconds: number): T?
	local deadline = os.clock() + seconds
	repeat
		local result = value()
		if result ~= nil then
			return result
		end
		task.wait(0.1)
	until os.clock() >= deadline
	return nil
end

local ok, err = pcall(function()
	assert(RunService:IsStudio(), "Studio only")
	local shared = ReplicatedStorage.AsurasPath.Shared
	local services = ServerScriptService.AsurasPath.Services
	local Scaling = require(shared.PartyScaling)
	local World = require(shared.WorldDefinitions)
	local Characters = require(services.CharacterService)
	local AI = require(services.AIService)
	local player = assert(waitFor(function()
		local roster = Players:GetPlayers()
		local first = roster[1]
		if #roster == 1 and first then
			return Characters.GetEntity(first.UserId)
		end
		return nil
	end, 45), "run the automated checks with one ready player")
	local mob = World.Mobs.CorruptWanderingMonk
	local id = assert(Characters.SpawnEnemy({
		Name = "Party scaling probe monk",
		Weapon = mob.Weapon,
		Definition = mob.Id,
		Stats = mob.Stats,
		CFrame = player.Root.CFrame * CFrame.new(0, 0, -24),
	}), "could not create probe mob")

	local tested, problem = pcall(function()
		local foe = assert(Characters.GetEntity(id))
		assert(waitFor(function() return AI.GetAgent(id) end, 5), "AI did not register probe mob")
		task.wait(0.35)
		local base = { MaxHP = assert(mob.Stats.MaxHP), PostureCapacity = assert(mob.Stats.PostureCapacity) }
		check("solo mob uses base stats and has no size tag", function()
			assert(foe.Model:GetAttribute("AsuraSizedFor") == nil)
			assert(foe.Fighter.MaxHP == base.MaxHP and foe.Fighter.PostureCapacity == base.PostureCapacity)
			assert(foe.Humanoid.MaxHealth == base.MaxHP)
		end)

		local position = foe.Root.Position
		local point = { X = position.X, Y = position.Y, Z = position.Z }
		local size = Scaling.resolve(point, nil, {
			{ userId = player.Id, position = point, partyId = "probe", alive = true, inDuel = false, leaving = false },
			{ userId = player.Id + 1, position = point, partyId = "probe", alive = true, inDuel = false, leaving = false },
		})
		local fighter = table.clone(foe.Fighter)
		fighter.MaxHP, fighter.PostureCapacity = base.MaxHP, base.PostureCapacity
		fighter.ActiveHP = base.MaxHP / 2

		check("synthetic join waits out Startup", function()
			fighter.State = "Startup"
			if Scaling.canRescale(fighter.State) then
				Scaling.apply(fighter, base, size)
			end
			assert(size == 2 and fighter.MaxHP == base.MaxHP and fighter.PostureCapacity == base.PostureCapacity)
		end)
		check("synthetic party of two scales both caps in Recovery and keeps the health fraction", function()
			fighter.State = "Recovery"
			assert(Scaling.canRescale(fighter.State) and Scaling.apply(fighter, base, size))
			assert(fighter.MaxHP == base.MaxHP * 1.6 and fighter.PostureCapacity == base.PostureCapacity * 1.25)
			assert(math.abs(fighter.ActiveHP / fighter.MaxHP - 0.5) < 1e-6)
		end)
	end)
	Characters.DespawnEnemy(id)
	assert(tested, problem)
end)
if not ok then
	log("FAIL " .. tostring(err))
end
script:SetAttribute("Done", true)
