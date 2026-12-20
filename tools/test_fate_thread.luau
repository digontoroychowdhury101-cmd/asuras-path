--!nonstrict
-- The string of fate and the wakeable shrines (creator's 14 Dec interview, phase 1's smallest slice), offline:
--   1. the thread's goal walks the guided order (Abbot, Twins, Hester, Skarn; Cairn and Drust skipped until live with a
--      court), its colour is silver-white and never red, its route runs from the player along the road graph to the
--      goal, the drawn points sit on the ground every Step studs, and it thins in a fight and near the goal;
--   2. the seven shrines are real altars, wake on their sovereign's fall, sit outside every arena and short of the
--      Colosseum barrier, and travel runs only between woken shrines (home always open), with the refusal wired into
--      WorldService and a short on-screen line;
--   3. default.project.json places the three files. (CANON_MAP's changed line is a doc, outside this harness's files.)
-- Run from the project root: python3 tools/lune_compat.py tools/test_fate_thread.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, Color3, CFrame = roblox.Vector3, roblox.Color3, roblox.CFrame
local Shrines = require("../src/shared/Shrines")
local Overworld = require("../src/shared/Overworld")
-- FateThread and EndingRules build Vector3/Color3 values at load, so they run with the shim's datatypes.
local function load(name: string, modules: { [string]: any })
	return luau.load(fs.readFile("src/shared/" .. name .. ".luau"), { debugName = name, environment = {
		Vector3 = Vector3, Color3 = Color3, CFrame = CFrame, script = nil, require = function(path) return modules[path] end } })()
end
local Ending = load("EndingRules", {})
local Fate = load("FateThread", { ["./Overworld"] = Overworld, ["./EndingRules"] = Ending })

local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function vec(p) return Vector3.new(p.X, p.Y, p.Z) end

-- 1. Goal order. The live list here is today's build: Cairn and Drust inactive.
local live = { "GrandmasterShen", "TwinSentinels", "SovereignWu", "AzureWyrm" }
local lake = Overworld.shenLake()
local function goal(down, active)
	local set = {}
	for _, id in down do set[id] = true end
	return Fate.goal(set, active, live)
end
local id, at = goal({})
check("first goal is the Abbot's relic", id == "GrandmasterShen" and at == vec(lake.Relic))
id, at = goal({}, true)
check("with the lake stirring the thread leads to the stair toe", id == "GrandmasterShen" and at == vec(lake.StairToe))
id, at = goal({ "GrandmasterShen" })
check("then the Twins' gate", id == "TwinSentinels" and at == vec(Overworld.Courts.TwinSentinels.Gate.Outside))
id = goal({ "GrandmasterShen", "TwinSentinels" })
check("then Hester", id == "SovereignWu")
id = goal({ "GrandmasterShen", "TwinSentinels", "SovereignWu" })
check("then Skarn", id == "AzureWyrm")
id, at = goal({ "GrandmasterShen", "TwinSentinels", "SovereignWu", "AzureWyrm" })
check("nothing once all are down", id == nil and at == nil)
id = Fate.goal({ GrandmasterShen = true, TwinSentinels = true }) -- default live list: offline, all six count
check("a live sovereign with no court yet is skipped", id == "SovereignWu")
check("the order holds every sovereign once", #Fate.Order == #Ending.Sovereigns)

local c = Fate.Color
check("colour is light", (c.R + c.G + c.B) / 3 > 0.8)
check("colour is not red (red no stronger than green or blue)", c.R <= math.max(c.G, c.B) + 0.02)
check("colour is silver-white, channels within 0.1 of each other", math.max(c.R, c.G, c.B) - math.min(c.R, c.G, c.B) < 0.1)

-- Route from the Gateway Glade to the relic, and from the Ravine Overlook toward Hester.
local glade = vec(Overworld.Altars.Altar_MonasteryGate.Placement)
local route = Fate.route(glade, vec(lake.Relic))
check("route starts at the player", route[1] == glade)
check("route ends at the goal", route[#route] == vec(lake.Relic))
local walked = 0
for i = 2, #route do walked += (route[i] - route[i - 1]).Magnitude end
local straight = (vec(lake.Relic) - glade).Magnitude
check("route is a road, not a beeline or a detour", walked >= straight and walked < straight * 3)
local frame = Overworld.Frame
local inside = true
for _, p in route do
	if p.X < frame.MinX or p.X > frame.MaxX or p.Z < frame.MinZ or p.Z > frame.MaxZ then inside = false end
end
check("route stays in the world frame", inside)
local hester = vec(Overworld.Courts.SovereignWu.Gate.Outside)
local far = Fate.route(vec(Overworld.Altars.Altar_RavineOverlook.Placement), hester)
local skipsBarrier = true
local gate = vec(Overworld.Nodes[Overworld.BarrierNode].Position)
for _, p in far do
	if (p - gate).Magnitude < 1 then skipsBarrier = false end
end
check("route toward Hester reaches her gate and never the barrier", far[#far] == hester and skipsBarrier)

local pts, left = Fate.sample(route)
check("drawn points cover at most Ahead studs", #pts <= math.floor(Fate.Ahead / Fate.Step) + 2 and #pts > 5)
local spaced, grounded = true, true
for i = 2, #pts do
	if (pts[i] - pts[i - 1]).Magnitude > Fate.Step * 1.6 then spaced = false end
	local h = Overworld.heightAt(pts[i].X, pts[i].Z)
	if pts[i].Y < h + Fate.Lift - 0.01 and pts[i].Y > h - 30 then grounded = false end
end
check("drawn points are about Step studs apart", spaced)
check("drawn points sit on the ground, Lift above it", grounded)
check("walked distance left matches the route", math.abs(left - walked) < 1)
-- agy (14 Dec) read the raw polyline's corners as a debug nav line: the drawn thread turns gently between points (raw sampling bent 21 degrees here, smoothed 10).
local function sharpest(list)
	local worst = 0
	for i = 3, #list do
		local u, v = list[i - 1] - list[i - 2], list[i] - list[i - 1]
		u, v = Vector3.new(u.X, 0, u.Z), Vector3.new(v.X, 0, v.Z)
		if u.Magnitude > 0.5 and v.Magnitude > 0.5 then
			worst = math.max(worst, math.deg(math.acos(math.clamp(u.Unit:Dot(v.Unit), -1, 1))))
		end
	end
	return worst
end
local turn = math.max(sharpest(pts), sharpest((Fate.sample(far))))
check("no drawn bend sharper than 15 degrees (" .. math.floor(turn) .. ")", turn <= 15)
-- Stairs (agy, 20 Dec): grounded heights step every Step studs, and the thread zigzagged. Smoothed, no up or down turn
-- between spans is sharper than Fate.MaxBend, and no point drops below its own ground.
local stairs = { 0, 0, 0, 0, 2, 7, 8, 13, 14, 19, 20, 20, 20, 20, 20 }
local eased = Fate.smoothHeights(stairs)
local steepest, above = 0, true
for i = 2, #eased - 1 do
	local a, b = math.atan((eased[i] - eased[i - 1]) / Fate.Step), math.atan((eased[i + 1] - eased[i]) / Fate.Step)
	steepest = math.max(steepest, math.abs(math.deg(b - a)))
end
for i, y in eased do if y < stairs[i] - 0.01 then above = false end end
check("no turn over stairs sharper than MaxBend (" .. math.floor(steepest) .. ")", steepest <= Fate.MaxBend)
check("smoothing over stairs never sinks into a step", above)
-- The thread leaves the chest on the off-hand side (agy, 20 Dec: from the head it read as a hat, in line with the blade as a sword trail).
local hrp = CFrame.new(10, 3, 20) -- HumanoidRootPart of an R15 player standing on ground at Y 0: head about Y 5.5
local start = Fate.start(hrp)
check("the thread leaves at chest height, not the head", start.Y > 3.5 and start.Y < 4.6)
check("the thread leaves on the left, away from the sword hand", hrp:PointToObjectSpace(start).X < -0.3)
-- A player beside the road just past a corner (agy, 15 Dec: the thread ran back to that corner in a V at their feet).
local legA, legB = route[3], route[4]
local side = (legB - legA).Unit:Cross(Vector3.yAxis)
local beside = legA + (legB - legA).Unit * 3 + side * 4
local joined = Fate.route(beside, vec(lake.Relic))
local onward = (joined[2] - beside):Dot(legB - legA) > 0
check("the thread joins the road ahead of a player standing past a corner, never back at it", onward)
local near = Fate.sample(joined)
local first = sharpest({ near[1], near[2], near[3], near[4], near[5] })
check("no sharp bend at the player's feet (" .. math.floor(first) .. ")", first <= 30)
-- The lobby shrine (0, 600, 900) is outside the world frame: no thread there, not a line through the air to the world.
local lobbyLine, lobbyLeft = Fate.sample(Fate.route(Vector3.new(4, 600, 900), vec(lake.Relic)))
check("no thread in the lobby", #lobbyLine == 1 and lobbyLeft == 0 and Fate.strength(lobbyLeft, false) == 0)
-- The drawn thread reads as thread (orchestrator, 16 Dec): sags, a soft layer, nothing at the feet, away while locked on.
local ctl = fs.readFile("src/client/Controllers/FateThreadController.client.luau")
check("the thread sags between points", string.find(ctl, "SAG * 4 / 3, -SAG * 4 / 3", 1, true) ~= nil and string.find(ctl, "Vector3.new(0, 0, -90)", 1, true) ~= nil)
check("the span at the player's feet fades from nothing", string.find(ctl, "math.clamp(k / 1.5, 0, 1)", 1, true) ~= nil and string.find(ctl, "glowAt(i - 1, drawn - 1, strength)", 1, true) ~= nil)
check("the thread hangs in the air and drifts, tied still at the player", Fate.Lift >= 2.8 and string.find(ctl, "math.clamp((i - 1) / 2, 0, 1) * DRIFT", 1, true) ~= nil)
check("the thread goes away while the HUD shows a lock-on target", string.find(ctl, 'hud:FindFirstChild("LockOn")', 1, true) ~= nil and string.find(ctl, "calm = if locked() then CALM", 1, true) ~= nil)
check("full strength far from the goal", Fate.strength(1000, false) == 1)
check("thin in a fight", Fate.strength(1000, true) <= 0.25)
check("gone at the goal", Fate.strength(20, false) == 0)
check("fading near the goal", Fate.strength(100, false) > 0 and Fate.strength(100, false) < 1)

-- 2. Shrines.
local count, real, sovereign = 0, true, true
local sovereigns = {}
for _, s in Ending.Sovereigns do sovereigns[s] = true end
for altarId, boss in Shrines.Of do
	count += 1
	if not Overworld.Altars[altarId] then real = false end
	if not sovereigns[boss] then sovereign = false end
end
check("seven shrines", count == 7)
check("every shrine is an existing altar", real)
check("every shrine wakes on a sovereign", sovereign)
check("no shrine past the Colosseum barrier", Shrines.Of.Altar_ColosseumAntechamber == nil)
local boxes = { Overworld.shenLake().Arena, Overworld.Barrier.Arena }
for _, court in Overworld.Courts do table.insert(boxes, court.Arena) end
local clear = true
for altarId in Shrines.Of do
	local p = vec(Overworld.Altars[altarId].Spawn)
	for _, box in boxes do
		local ctr, size = box.Center, box.Size
		if math.abs(p.X - ctr.X) <= size.X / 2 + 20 and math.abs(p.Z - ctr.Z) <= size.Z / 2 + 20 then clear = false end
	end
end
check("no shrine arrival inside or beside an arena", clear)
check("asleep before its sovereign falls", not Shrines.woken("Altar_BellTerrace", {}))
check("woken after", Shrines.woken("Altar_BellTerrace", { GrandmasterShen = true }))
check("home is always woken", Shrines.woken(Shrines.Home, {}))
check("a plain altar never wakes", not Shrines.woken("Altar_MonasteryGate", { GrandmasterShen = true }))
local down = { GrandmasterShen = true, TwinSentinels = true }
check("woken to woken travels", Shrines.refusal("Altar_BellTerrace", "Altar_BambooShrine", down) == nil)
check("to an asleep shrine refused", Shrines.refusal("Altar_BellTerrace", "Altar_RavineOverlook", down) == "ShrineAsleep")
check("from a plain altar refused", Shrines.refusal("Altar_MonasteryGate", "Altar_BellTerrace", down) == "ShrineAsleep")
check("home from any altar", Shrines.refusal("Altar_MonasteryGate", Shrines.Home, {}) == nil)
check("from home to a woken shrine", Shrines.refusal(Shrines.Home, "Altar_BellTerrace", down) == nil)

local service = fs.readFile("src/server/Services/WorldService.luau")
local refusalFn = string.match(service, "local function travelRefusal.-\nend") or ""
check("WorldService travel asks Shrines", string.find(refusalFn, "Shrines.refusal(origin.Id, altarId, s.Bosses)", 1, true) ~= nil)
local ui = fs.readFile("src/client/Controllers/InterfaceController.luau")
local line = string.match(ui, 'ShrineAsleep = "([^"]+)"')
local words = 0
for _ in string.gmatch(line or "", "%S+") do words += 1 end
check("the refusal has an on-screen line of 12 words or fewer", line ~= nil and words <= 12)

-- 3. Placement.
local project = fs.readFile("default.project.json")
check("project maps FateThread", string.find(project, '"$path": "src/shared/FateThread.luau"', 1, true) ~= nil)
check("project maps Shrines", string.find(project, '"$path": "src/shared/Shrines.luau"', 1, true) ~= nil)
check("project maps the thread controller", string.find(project, '"$path": "src/client/Controllers/FateThreadController.client.luau"', 1, true) ~= nil)
print(string.format("test_fate_thread: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_fate_thread failed") end
