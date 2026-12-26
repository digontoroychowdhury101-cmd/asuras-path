-- The part "others" of EngineRun.luau (another boss, an ordinary foe) in a made-up world, for `engine_run.py --stand-in`. What the game does here:
-- Anselm waits in his lake again once his fight is broken off (WorldService.endFight), the pilot in "Fight" walks the player to him wherever he is,
-- the bandit strikes from 5 studs and goes home past 60 (his leash), Hester strikes from afar.
local V = {}
V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end end
local function at(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
V.__sub = function(a, b) return at(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) return at(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
local C = {}
local function frame(p) return setmetatable({ Position = p }, C) end
C.__mul = function(a, b) return frame(at(a.Position.X + b.Position.X, a.Position.Y + b.Position.Y, a.Position.Z + b.Position.Z)) end
local Vector3 = { new = at }
local CFrame = { new = function(x, y, z) return frame(at(x, y, z)) end, Angles = function() return frame(at(0, 0, 0)) end, lookAt = function(p) return frame(p) end }

local now, all, goal = 0, {}, nil
local os = { clock = function() return now end }
local function holder(values) return { GetAttribute = function(_, k) return values[k] end, SetAttribute = function(_, k, v) values[k] = v end } end
local function body(id, x, z) all[id] = { Model = holder({}), Root = { Position = at(x, 0, z), CFrame = frame(at(x, 0, z)) }, Humanoid = { MoveTo = function(_, p) goal = p end } }; return id end
local function put(e, p) e.Root.Position, e.Root.CFrame = p, frame(p) end
local function step(e, to, studs)
	local way = to - e.Root.Position
	local n = math.min(1, studs / math.max(way.Magnitude, 0.01))
	put(e, at(e.Root.Position.X + way.X * n, 0, e.Root.Position.Z + way.Z * n))
end
local workspace, player = holder({ AnselmPilot = "Fight" }), holder({ AsuraEncounter = "GrandmasterShen" })
player.UserId = 1
body(1, 0, 0)
local AI = {
	DespawnBoss = function(id) all[id] = nil; if id == "GrandmasterShen" then player:SetAttribute("AsuraEncounter", nil); body(id, 3000, 0) end end,
	SpawnBoss = function(id) return body(id, -7100, 0) end,
	SpawnTrial = function(_, home) local p = home.Position; body("foe", p.X, p.Z); all.foe.Home = p; return "foe" end,
}
local characters = { GetEntity = function(id) return all[id] end, Teleport = function(id, to) put(all[id], to.Position) end, DespawnEnemy = function(id) all[id] = nil end }
local task = { wait = function(s)
	now += s
	if workspace:GetAttribute("AnselmPilot") == "Fight" and all.GrandmasterShen then goal = all.GrandmasterShen.Root.Position end
	if goal then step(all[1], goal, 16 * s) end
	for id, e in all do
		if id == 1 or id == "GrandmasterShen" then continue end
		local gap = (all[1].Root.Position - e.Root.Position).Magnitude
		if e.Home and (e.Root.Position - e.Home).Magnitude > 60 then e.Back = true end
		if e.Back then step(e, e.Home, 14 * s) elseif gap > 5 then step(e, all[1].Root.Position, 14 * s) end
		if gap < (if e.Home then 6 else 40) and not e.Back then e.Model:SetAttribute("AsuraTelegraph", "Heavy|Cut|1") end
	end
end }
local services = { Players = { GetPlayers = function() return { player } end }, ServerScriptService = { FindFirstChild = function() return AI end } }
local game = { GetService = function(_, name) return services[name] end }
local function require(module) return module end
local Players, Shared, E = services.Players, { WorldDefinitions = { FogGates = {} }, Overworld = { Courts = {} } }, { Acts = {} }
--[[OTHERS]]
others()
for _, name in { "boss", "foe" } do print(name, E.Acts[name].Good, E.Acts[name].Said) end
