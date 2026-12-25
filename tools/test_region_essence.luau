--!nonstrict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Rules = require("../src/shared/ProgressionRules")
local Overworld = require("../src/shared/Overworld")
local World = require("../src/shared/WorldDefinitions")
local Crews = require("../src/shared/RobberCrews")
local Store = require("../src/server/ProfileStore")
local Schema = require("../src/shared/ProfileSchema")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(label, ok)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. label)
	end
end

local function source(name)
	return (fs.readFile("src/server/Services/" .. name .. ".luau"):gsub("\r\n", "\n"))
end

local function cut(text, first, after)
	local start = assert(string.find(text, first, 1, true), first)
	local finish = assert(string.find(text, after, start + #first, true), after)
	return string.sub(text, start, finish - 1)
end

local expected = { Forest = 1, Snowfields = 1.5, GoldenRavine = 1.5, AridBasin = 2, MountainAscent = 2.5 }
for region, multiplier in expected do
	check(region .. " multiplier", (Rules.RegionEssence or {})[region] == multiplier)
end
for region in Rules.RegionEssence or {} do
	check("known multiplier key " .. region, expected[region] ~= nil)
end
check("place base is 50", Rules.PlaceEssence == 50)
check("crew drop is 20 to 40", Crews.Drops.Essence.Min == 20 and Crews.Drops.Essence.Max == 40)
check("crew ceiling is 120", Crews.Drops.Ceiling == 120)

local others = {}
local function reserve(id, owner)
	assert(type(id) == "string" and id ~= "", owner)
	others[id] = owner
end
local function reserveRows(rows, owner, field)
	for _, row in rows do
		reserve(row[field or "Id"], owner)
	end
end

local EasterEggs = require("../src/shared/EasterEggs")
local ClearedGround = require("../src/shared/ClearedGround")
local quest = luau.load(fs.readFile("src/shared/QuestRules.luau"), { environment = { Vector3 = Vector3 } })()
reserveRows(Overworld.Lore, "Overworld.Lore")
for id in require("../src/shared/NarrativeCatalog").Lore do
	reserve(id, "tablet")
end
reserveRows(EasterEggs.Eggs, "EasterEggs")
reserveRows(require("../src/shared/HiddenWalls").Walls, "HiddenWalls")
reserveRows(require("../src/shared/OddCorners").Rooms, "OddCorners")
reserveRows(require("../src/shared/WitnessBirds").Stories, "WitnessBirds")
reserveRows(require("../src/shared/BowlMemories").Bowls, "BowlMemories")
reserveRows(ClearedGround.Scenes, "ClearedGround")
reserveRows(ClearedGround.Scenes, "ClearedGround flags", "Flag")
reserveRows(Crews.Regions, "Robber crews", "Discovery")
for _, camp in { require("../src/shared/GraveRobberCamp"), require("../src/shared/SaltRoadCamp"), require("../src/shared/StairDeserterPost") } do
	reserve(camp.Discovery, camp.Id)
end
reserve(require("../src/shared/HearthScene").Id, "HearthScene")
for _, flags in { quest.Flags, quest.Ledger.Flags } do
	for _, flag in flags do
		reserve(flag, "quest flag")
	end
end

local places = {}
local function checkPlaceId(id)
	check("unique place id " .. id .. (if others[id] then " conflicts with " .. others[id] else ""), not places[id] and not others[id])
	places[id] = true
end
for id in Overworld.Landmarks do
	checkPlaceId(id)
end
for _, poi in Overworld.POIs do
	checkPlaceId(poi.Id)
end

local aiSource = source("AIService")
local worldSource = source("WorldService")
do
	local function noop() end
	local bodies, agents, api = {}, {}, {}
	local env = {
		AIService = api, World = World, Progression = Rules, agents = agents, spawnAgents = {},
		Overworld = Overworld, Random = roblox.Random, Vector3 = Vector3,
		DamageShare = require("../src/shared/DamageShare"), GuardRoster = require("../src/shared/GuardRoster"),
		awaitGround = function() return true end, staysDown = noop, armKnots = noop, mindFor = noop,
		toCFrame = function(p) return CFrame.new(p.X, p.Y, p.Z) end,
		task = { defer = function(fn) fn() end }, rising = {},
		Characters = {
			Now = function() return 0 end,
			GetEntity = function(id) return bodies[id] end,
			SpawnEnemy = function(spec)
				local id = -1
				bodies[id] = { Fighter = spec.Stats, Model = { SetAttribute = noop } }
				return id
			end,
			ApplyStats = noop, ScaleEnemy = noop,
		},
	}
	local added = luau.load(table.concat({
		cut(aiSource, "local function newAgent(", "\n---"),
		cut(aiSource, "function AIService.SpawnMob(", "function AIService.ResetMob("),
		cut(aiSource, "function AIService.GetAgent(", "\n-- M2-03"),
		cut(aiSource, "local function onAdded(", "function AIService.Start("),
		"return onAdded",
	}, "\n"), { environment = env })()

	local guard = Overworld.Minibosses.GraveRobberCaptain
	local id = assert(api.SpawnMob(guard.Spawn))
	local agent = api.GetAgent(id)
	check("ordinary spawn sets Saltreach kill pay", agent.Region == "AridBasin" and agent.Essence == 120)
	local home = CFrame.new(guard.Placement.X, guard.Placement.Y, guard.Placement.Z)
	bodies[-2] = { Definition = "CorruptWanderingMonk", Root = { Position = home.Position, CFrame = home }, Fighter = {} }
	added(-2, "Enemy")
	local addedAgent = api.GetAgent(-2)
	check("entity-added mob uses its position for the region and pay", addedAgent.Region == "AridBasin" and addedAgent.Essence == 90)
	local bossSpawn = cut(aiSource, "local function spawnBoss(", "-- True while any agent")
	check("boss goes to newAgent at base pay",
		string.find(bossSpawn, 'newAgent(id, "Boss", boss.Id, opening.AI, boss.Region, boss.Essence, home, {})', 1, true) ~= nil)
end

local db = {}
local data = {}
function db:UpdateAsync(key, update)
	local value = update(Store.Copy(data[key]))
	if value then data[key] = Store.Copy(value) end
	return Store.Copy(data[key])
end
local userId = 263
local store = Store.new(db, Schema, {
	owner = "region-test", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180,
})
assert(store:Load(userId))
local function balance()
	return store:Souls(userId).essence
end
local function noop() end
local session = {
	UserId = userId, Minibosses = {}, Discoveries = {}, MaxElixirs = 3, Elixirs = 3,
	Player = { Parent = true, SetAttribute = noop }, PendingMastery = {}, PendingOre = 0, Unbanked = 0,
}
local jobs = {}
local cueAmount, cueCount
local defeatedAgent
local service = {}
local env = {
	Overworld = Overworld, Progression = Rules, WorldService = service, World = World, sessions = { [userId] = session },
	MAX_SAFE_INTEGER = 9007199254740991,
	AI = { GetAgent = function() return defeatedAgent end },
	Characters = {
		GetEntity = noop, GetFighter = noop,
		Cue = function(kind, recipient, payload)
			assert(kind == "MinibossReward" and recipient == userId)
			cueAmount = payload.essence
			cueCount = (cueCount or 0) + 1
		end,
	},
	publishDiscoveries = noop, publish = noop, flush = noop,
	souls = function(id) return store:Souls(id) end,
	enqueue = function(_, _, run, onFailure) table.insert(jobs, { run, onFailure }) end,
}
local discoveryStart = if string.find(worldSource, "local placesById", 1, true) then "local placesById" else "local function discover("
local onEvent, discover = luau.load(table.concat({
	cut(worldSource, discoveryStart, "\n-- Expansion M5-02"),
	cut(worldSource, "local MINIBOSS_SHARE", "\nlocal function onPartyKill("),
	cut(worldSource, "local function onEvent(", "\nlocal function onBossDefeated("),
	cut(worldSource, "function WorldService.ReadFind(", "function WorldService.GrantCrewDrop("),
	cut(worldSource, "function WorldService.ReadPaidFind(", "function WorldService.IsInBossFight("),
	"return onEvent, discover",
}, "\n"), { environment = env })()
local function drain(engine)
	for _, job in jobs do
		if not job[1](engine or store) and job[2] then job[2]() end
	end
	table.clear(jobs)
end

for _, sample in {
	{ mob = "GraveRobberCaptain", expected = 800 },
	{ mob = "DeserterQuartermaster", expected = 1000 },
	{ mob = "HollowBellWarden", expected = 400 },
} do
	local region = Overworld.Minibosses[sample.mob].Region
	defeatedAgent = { Definition = sample.mob, Kind = "Mob", Region = region, Essence = 1 }
	local before, cues = balance(), cueCount or 0
	onEvent({ Kind = "KO", Target = -1, Source = userId })
	drain()
	check(sample.mob .. " store and cue agree", balance() - before == sample.expected and cueAmount == sample.expected)
	table.clear(session.Minibosses)
	onEvent({ Kind = "KO", Target = -1, Source = userId })
	drain()
	check(sample.mob .. " replay pays and cues once", balance() - before == sample.expected and cueCount == cues + 1)
end

local function position(row)
	return Vector3.new(row.Position.X, row.Position.Y, row.Position.Z)
end
local function poiOf(id)
	for _, poi in Overworld.POIs do
		if poi.Id == id then return poi end
	end
	error(id)
end

for _, sample in {
	{ Overworld.Landmarks.GateStatue, 100 },
	{ poiOf("WhitePass"), 75 },
	{ poiOf("ReturnGate"), 50 },
} do
	local row, pay = sample[1], sample[2]
	local before = balance()
	discover(session, position(row))
	discover(session, position(row))
	drain()
	check(row.Id .. " first discovery pays", balance() == before + pay and store:Souls(userId).world.discoveries[row.Id])
	table.clear(session.Discoveries)
	discover(session, position(row))
	drain()
	check(row.Id .. " repeat discovery stays paid once", balance() == before + pay)
end

local cache
for _, poi in Overworld.POIs do
	if poi.Kind == "Cache" and #Overworld.revealedAt(poi.Position.X, poi.Position.Y, poi.Position.Z) == 1 then
		cache = poi
		break
	end
end
assert(cache, "isolated cache fixture")
local before = balance()
discover(session, position(cache))
drain()
check("cache still records without place pay", balance() == before and store:Souls(userId).world.discoveries[cache.Id])

local retryPlace = Overworld.Landmarks.ThousandSteps
discover(session, position(retryPlace))
drain({ RecordDiscovery = function() return false, "Write failed" end })
check("failed discovery can retry", not session.Discoveries[retryPlace.Id] and balance() == before)
discover(session, position(retryPlace))
drain()
check("retry records discovery and scaled pay", balance() == before + 125 and store:Souls(userId).world.discoveries[retryPlace.Id])
before = balance()

local ledger = require("../src/shared/GraveRobberCamp").Discovery
local bowlKit = require("../src/shared/BowlMemories")
local bowl = bowlKit.Bowls[1]
check("read-find can record the real ledger", service.ReadFind(userId, ledger) == "Read")
drain()
check("read-find stays unpaid", balance() == before and service.ReadFind(userId, ledger) == "Known")
check("paid read uses its own real bowl reward", service.ReadPaidFind(userId, bowl.Id, bowlKit.Essence) == "Read")
drain()
check("bowl pays only its existing reward", balance() == before + bowlKit.Essence and service.ReadPaidFind(userId, bowl.Id, bowlKit.Essence) == "Known")

check("regionEssence exists", type(Rules.regionEssence) == "function")
if Rules.regionEssence then
	for _, sample in {
		{ 45, "Snowfields", 68 }, { 45, "GoldenRavine", 68 }, { 45, "MountainAscent", 113 },
		{ 3, "GoldenRavine", 5 }, { 4, "GoldenRavine", 6 }, { 0, "AridBasin", 0 },
		{ 45, "Forest", 45 }, { 80, "Forest", 80 }, { 60, "Forest", 60 }, { 400, "Forest", 400 },
		{ 45, "Unknown", 45 }, { 45, nil, 45 },
	} do
		check("region pay for " .. sample[1] .. " in " .. tostring(sample[2]), Rules.regionEssence(sample[1], sample[2]) == sample[3])
	end
end

print(string.format("region essence: %d passed, %d failed", passed, failed))
assert(failed == 0, "region essence regression failed")
