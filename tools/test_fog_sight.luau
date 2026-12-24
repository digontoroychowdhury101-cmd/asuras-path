--!nonstrict
-- Fog and noticing (weather, 24 Dec 2026; agreed with Combat): the real AIService.perceive, cut from its source, with the real
-- EnvironmentService.Sight on the real weather. Off, nothing differs from today; in full fog a foe that sees 65 studs notices at 38 and not at
-- 40, and one already fighting keeps its 65. Rules on stubs; no Studio.
-- Run from the project root: python3 tools/lune_compat.py tools/test_fog_sight.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local V = roblox.Vector3
local Overworld = require("../src/shared/Overworld")
local Profiles = luau.load(fs.readFile("src/shared/EnvironmentProfiles.luau"), { debugName = "Profiles", environment = { Color3 = roblox.Color3, Vector3 = V } })()

-- A slot of steady fog in the Bellwood, and one of clear sky.
local SLOT, L = Profiles.Clock.SlotLength, Profiles.Living
L.Enabled = true
local fogAt, clearAt
for slot = 1, 200 do
	local t = slot * SLOT + SLOT * 0.7
	local light = Profiles.weatherAt({ Forest = 1 }, t).Light
	fogAt, clearAt = fogAt or (light.Fog == 1 and t), clearAt or (light.Clear == 1 and t)
end
local EPOCH, now = 5000, 5000 + fogAt
local Workspace = { GetAttribute = function() return EPOCH end, GetServerTimeNow = function() return now end }
local storage = { AsurasPath = { Config = "Config", Shared = { EnvironmentProfiles = Profiles, Overworld = Overworld } } }
storage.AsurasPath.WaitForChild = function(_, name) return storage.AsurasPath[name] end
storage.WaitForChild = function(_, name) return storage[name] end
local Environment = luau.load(fs.readFile("src/server/Services/EnvironmentService.luau"), { debugName = "EnvironmentService", environment = {
	game = { GetService = function(_, name) return ({ Workspace = Workspace, ReplicatedStorage = storage, Lighting = {} })[name] end },
	require = function(module) return if module == "Config" then {} else module end, Vector3 = V, Color3 = roblox.Color3 } })()

local HERE = V.new(-3000, 140, -2000) -- deep in the Bellwood
local entities = {}
local source = fs.readFile("src/server/Services/AIService.luau")
local first = string.find(source, "local function perceive(", 1, true)
local _, last = string.find(source, "\nend\r?\n", first or 1)
assert(first and last, "perceive not found")
local perceive = luau.load("type Agent = any type Entity = any\n" .. string.sub(source, first, last) .. "return perceive", { debugName = "perceive", environment = {
	Characters = { Entities = function() return entities end }, Environment = Environment, noises = {}, NOISE_LIFETIME = 1, LOS_HEIGHT = V.new(0, 1.5, 0), CLOSE_DETECT = 6,
	isTargetable = function() return true end, spared = function() return false end, noisy = function(e) return e.Loud == true end,
	lineOfSight = function() return true end, flatUnit = function(v) return V.new(v.X, 0, v.Z).Unit end } })()
local self = { Root = { Position = HERE, CFrame = { LookVector = V.new(0, 0, -1) } } }
local function agent(mode, boss)
	return { Mode = mode, Boss = boss, Profile = { SightRange = 65, FieldOfView = 120, HearingRange = 30 } }
end
local function sees(a, studs, loud)
	entities = { { Model = { Parent = true }, Root = { Position = HERE + V.new(0, 0, -studs) }, Loud = loud } }
	local seen, heard = perceive(a, self, 0)
	return seen ~= nil, heard ~= nil
end
-- the farthest whole stud at which it notices
local function reach(a)
	local far = 0
	for studs = 1, 80 do if sees(a, studs) then far = studs end end
	return far
end

L.Enabled = false
check("off: exactly 1", Environment.Sight(HERE) == 1)
for _, mode in { "Idle", "Patrol", "Alert", "Return", "Engage", "Combat" } do check("off: " .. mode .. " sees its 65", reach(agent(mode)) == 65) end
L.Enabled = true
check("full fog: notices at 38 and not at 40", sees(agent("Patrol"), 38) and not sees(agent("Patrol"), 40))
for _, mode in { "Idle", "Patrol", "Alert", "Return" } do check("full fog: " .. mode .. " sees 39", reach(agent(mode)) == 39) end
check("full fog: a fight already begun keeps him at 60", sees(agent("Engage"), 60) and sees(agent("Combat"), 60))
check("full fog: a boss sees its 65", reach(agent("Patrol", {})) == 65)
check("full fog: hearing stays", select(2, sees(agent("Patrol"), 29, true)))
now = 5000 + clearAt
check("clear sky with the switch on: 65", reach(agent("Patrol")) == 65)
now = 5000 + fogAt
check("fog is the Bellwood's, not the Saltreach's or the lobby's", Environment.Sight(V.new(-9500, 60, -1400)) == 1 and Environment.Sight(V.new(0, 600, 900)) == 1)
L.Enabled = false
print(string.format("fog sight: %d passed, %d failed", passed, failed))
if failed > 0 then error("fog sight failed") end
