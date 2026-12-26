--!nonstrict
-- Boss arenas off the map (AsuraFarArenas; plan: outputs/orchestration/evidence/cloud-gpu/ARENAS_APART.md). Drust is the trial.
-- Run from the project root: python tools/lune_compat.py tools/test_far_arena.luau
local fs, luau = require("@lune/fs"), require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Vector3 = roblox.Vector3
local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a, b) return math.abs(a - b) < 1e-6 end
-- Overworld as a place with the attribute set to `value` loads it; "none" is outside Roblox.
local function overworld(value)
	local env = {}
	for _, k in { "Color3", "Vector3", "Vector2", "CFrame", "Enum" } do env[k] = roblox[k] end
	if value ~= "none" then env.workspace = { GetAttribute = function(_, name) return if name == "AsuraFarArenas" then value else nil end } end
	return luau.load(fs.readFile("src/shared/Overworld.luau"), { debugName = "Overworld", environment = env })()
end

-- 1. Off, in every way it can be off: three courts, nothing far.
for _, value in { "none", false, "true", 1 } do
	local O = overworld(value)
	local n = 0
	for _ in O.Courts do n += 1 end
	check("off with " .. tostring(value) .. ": three courts, no far place", n == 3 and O.Courts.VenerableBaize == nil and not O.FarArenas
		and O.awayAt(3750, 8003, -3750) == nil and O.regionAt(3750, 8003, -3750) == nil)
end

-- 2. On: one court more, its gate in the world, its arena far off the map.
local Off, O = overworld(false), overworld(true)
local court = O.Courts.VenerableBaize
local gate, arena = court.Gate, court.Arena
local function inside(b, p, margin)
	local m = margin or 0
	return math.abs(p.X - b.Center.X) <= b.Size.X / 2 - m and math.abs(p.Y - b.Center.Y) <= b.Size.Y / 2 - m and math.abs(p.Z - b.Center.Z) <= b.Size.Z / 2 - m
end
check("the gate and the way back stand in the world, where the forecourt hint expects his door", O.regionAt(gate.Placement.X, gate.Placement.Y, gate.Placement.Z) == "Snowfields"
	and O.regionAt(gate.Outside.X, gate.Outside.Y, gate.Outside.Z) == "Snowfields" and O.awayAt(gate.Outside.X, gate.Outside.Y, gate.Outside.Z) == nil)
check("a player outside the gate can reach it (28 studs)", (Vector3.new(gate.Outside.X - gate.Placement.X, gate.Outside.Y - gate.Placement.Y, gate.Outside.Z - gate.Placement.Z)).Magnitude <= 28)
local frame = O.Frame
-- The land will grow to 12,600 studs on every side. A far place stands outside that altogether, or wholly above 4,000.
local function clearOfTheLand(place)
	local c, s = place.Center, place.Size
	return math.abs(c.X) - s.X / 2 >= 12600 or math.abs(c.Z) - s.Z / 2 >= 12600 or c.Y - s.Y / 2 >= 4000
end
for id, far in O.Courts do
	if not far.Gate.Away then continue end
	check(id .. "'s far arena stands where no land will ever grow", clearOfTheLand(far.Gate.Place))
	for _, p in { far.Arena.Center, far.Spawn, far.Gate.Threshold, far.Gate.Inside } do
		check(id .. ": all of it lies in that place", inside(far.Gate.Place, p) and math.max(math.abs(p.X), math.abs(p.Y), math.abs(p.Z)) < 16000) -- shaking is reported from about 20,000
	end
end
check("that rule refuses the first place, beside the map, and lets the strip in the east pass", not clearOfTheLand({ Center = Vector3.new(4000, 600, -4000), Size = gate.Place.Size })
	and clearOfTheLand({ Center = Vector3.new(15000, 600, 0), Size = gate.Place.Size }))
do -- beyond the loading distance: from down there it cannot be seen, and nothing of the map from up here
	local top = 0
	for _, r in O.Regions do top = math.max(top, r.Bounds.Center.Y + r.Bounds.Size.Y / 2) end
	check("the highest land is far below it", gate.Place.Center.Y - gate.Place.Size.Y / 2 - top > 1024)
end
for name, p in { threshold = gate.Threshold, inside = gate.Inside, spawn = court.Spawn } do
	check(name .. " is in the far place and belongs to Snowfields", inside(gate.Place, p) and O.awayAt(p.X, p.Y, p.Z) == court and O.regionAt(p.X, p.Y, p.Z) == "Snowfields")
	local blend = O.blendAt(p.X, p.Z, p.Y)
	check(name .. ": light and weather take Snowfields alone", blend.Snowfields == 1 and next(blend, "Snowfields") == nil)
	check(name .. " stands 3 over the floor the blows are measured from", near(p.Y, court.Floor + 3))
end
check("the threshold is outside the arena and inside its muster, so nobody arrives in the fight", not inside(arena, gate.Threshold) and inside(gate.Muster, gate.Threshold, 5))
check("a short walk: 30 studs to the arena, 160 to him", near(gate.Threshold.Z - (arena.Center.Z + arena.Size.Z / 2), 30) and near(gate.Threshold.Z - court.Spawn.Z, 160))
check("the trigger is the whole arena, with no strip at its edge where a runner is seen and not counted", inside(arena, gate.Trigger.Center) and gate.Trigger.Size.X == arena.Size.X and gate.Trigger.Size.Z == arena.Size.Z)
do -- the unseen walls: pressed against one a fighter is still in the arena, and it never closes on who has just stepped in
	local Faces = luau.load(fs.readFile("src/shared/ArenaFaces.luau"), { debugName = "ArenaFaces", environment = { math = math, table = table, ipairs = ipairs, pairs = pairs } })()
	local source = fs.readFile("src/server/Services/BossArenas.luau")
	local out = tonumber(source:match("Faces%.closed%({ X = s%.X %+ (%d+), Z = s%.Z %+ %1 }%)"))
	local nearest = math.huge
	for _, w in Faces.closed({ X = arena.Size.X + out, Z = arena.Size.Z + out }) do
		local x, z = math.abs(w.Offset[1]) - w.Size[1] / 2, math.abs(w.Offset[3]) - w.Size[3] / 2
		nearest = math.min(nearest, math.max(x, z))
	end
	check("the unseen walls' inner face lies on the arena's edge", near(nearest, arena.Size.X / 2) and near(nearest, arena.Size.Z / 2))
	check("the camera passes through them", source:find('wall:AddTag("AsuraCameraFade")', 1, true) ~= nil)
end
check("he and his four pillars stand inside the walls", inside(arena, court.Spawn, 20) and arena.Size.X / 2 > 60 + 4 and arena.Size.Z / 2 > 50 + 4)
do -- the sister he guards: his brain keeps between her and the player, and leaps nowhere near her
	local her = Vector3.new(arena.Center.X + court.Sister.X, court.Spawn.Y, arena.Center.Z + court.Sister.Z)
	local start = Vector3.new(court.Spawn.X, court.Spawn.Y, court.Spawn.Z)
	local free = math.huge
	for _, x in { -60, 60 } do for _, z in { -50, 50 } do free = math.min(free, (Vector3.new(arena.Center.X + x, her.Y, arena.Center.Z + z) - her).Magnitude) end end
	check("she lies in the arena with 25 studs free all round, clear of the columns", inside(arena, her, 25) and free >= 25 + 5)
	local door = Vector3.new(gate.Threshold.X, her.Y, gate.Threshold.Z)
	check("he starts between her and whoever comes in, not on her", (start - her).Unit:Dot((door - her).Unit) > 0.99 and (start - her).Magnitude > 14 and (start - her).Magnitude < (door - her).Magnitude)
end
local ice = O.courtDressing("VenerableBaize")
check("version one: one plate, half a stud under the stone, past the threshold on every side", #ice == 1 and near(ice[1].At.Y + ice[1].Size[2] / 2, court.Floor + 0.5)
	and ice[1].Size[3] / 2 > arena.Size.Z / 2 + 100)

-- He waits on the stone: spawnBoss lifts him by the stud the arena's floor stands over his spawn's, and nobody else but the wyrm.
do
	local lift = fs.readFile("src/server/Services/AIService.luau"):match("local floorLift = ([^\r\n]+)")
	local floorLift = luau.load("return function(boss) return " .. lift .. " end", { debugName = "floorLift" })()
	check("in the far place he is lifted onto the stone", floorLift({ Id = "VenerableBaize", Away = gate.Away }) == 1)
	check("with the switch off he stands as he does today", floorLift({ Id = "VenerableBaize" }) == 0)
	check("the wyrm and the Abbot as before", floorLift({ Id = "AzureWyrm" }) == 1 and floorLift({ Id = "GrandmasterShen" }) == 0)
end

-- 3. The world itself does not move: same land, same pads, same regions with the switch on.
local same, pads = true, true
for x = frame.MinX, frame.MaxX, 420 do
	for z = frame.MinZ, frame.MaxZ, 420 do
		same = same and Off.heightAt(x, z) == O.heightAt(x, z) and Off.regionAt(x, 400, z) == O.regionAt(x, 400, z)
	end
end
local a, b = Off.terrainData().Pads, O.terrainData().Pads
pads = #a == #b
check("the land and its regions are the same", same)
check("no pad is added to the terrain", pads)

-- 4. The light: as bright and no mistier than any fight has to be, in both phases, and never the world's own weather look.
do
	local env = {}
	for _, k in { "Color3", "Vector3", "Vector2", "CFrame", "Enum" } do env[k] = roblox[k] end
	local src = fs.readFile("src/shared/EnvironmentProfiles.luau")
	local P = luau.load(src, { debugName = "Profiles", environment = setmetatable(env, { __index = getfenv and getfenv() or nil }) })()
	for _, phase in { 1, 2 } do
		local p = P.get(P.far(court.Look, true, phase))
		check("phase " .. phase .. ": bright enough and clear enough to fight in", p ~= nil and P.luminance(p.Lighting.Ambient) >= P.Floor.Ambient
			and P.luminance(p.Lighting.OutdoorAmbient) >= P.Floor.Outdoor and p.Lighting.ExposureCompensation >= P.Floor.Exposure
			and p.CB_Atmosphere.Density <= P.Floor.Density and p.CB_Atmosphere.Haze <= P.Floor.Haze)
	end
	check("walking in changes no light", P.far("FrostSea", false, 1) == P.far("FrostSea", true, 1) and P.nightSky(P.far("FrostSea", false, 1)))
end

-- 5. A whole trial through WorldService's own functions, with pretend players and a clock of our own.
local clock = 100
local function trial()
	local source = fs.readFile("src/server/Services/WorldService.luau"):gsub("\r\n", "\n")
	local function cut(from, to)
		local a = assert(string.find(source, from, 1, true), "missing: " .. from)
		local b = assert(string.find(source, to, a + 1, true), "missing: " .. to)
		return string.sub(source, a, b - 1)
	end
	local G = { math = math, table = table, string = string, os = { clock = function() return clock end }, next = next, pairs = pairs, ipairs = ipairs, type = type,
		tostring = tostring, assert = assert, setmetatable = setmetatable, pcall = pcall, Vector3 = Vector3, CFrame = roblox.CFrame }
	local FarGate = luau.load(fs.readFile("src/server/Services/FarGate.luau"), { debugName = "FarGate", environment = table.clone(G) })()
	local w = { entities = {}, sessions = {}, fights = {}, log = {}, FarGate = FarGate, boss = nil, during = nil }
	local boss = { Id = "VenerableBaize", Title = "", Arena = arena, Spawn = court.Spawn, Essence = 1, FogGate = gate.Id }
	local function note(...) table.insert(w.log, table.concat({ ... }, " ")) end
	local Characters = {
		GetEntity = function(id) return w.entities[id] end,
		Teleport = function(id, cf) w.entities[id].Root.Position = cf.Position; note("move", id) end,
		Cinematic = function(id, seconds) w.entities[id].Held = seconds; note("hold", id, seconds) end,
		Cue = function(kind, id) note(kind, id) end, IsInDuel = function() return false end, Now = function() return clock end,
	}
	local env = table.clone(G)
	local telemetry = { bossLost = function() end, bossWon = function() end }
	for k, v in {
		Characters = Characters, FarGate = FarGate, Overworld = O, sessions = w.sessions, fights = w.fights, running = true, lake = { State = "Dormant", Summoners = {} },
		World = { contains = function(b, x, y, z) return inside(b, { X = x, Y = y, Z = z }) end, Bosses = { VenerableBaize = boss }, FogGates = {}, CourtGates = { [gate.Id] = gate } }, hasTelemetry = true, Telemetry = telemetry,
		BossArenas = { ready = function() return true end, loot = function() end }, setGate = function(_, sealed) w.sealed = sealed end,
		AI = { PreviewBoss = function() w.preview = true end, SpawnBoss = function() w.boss, w.preview = 1, false; return 900 end, DespawnBoss = function() w.boss = nil end,
			IsBossPresent = function() return w.boss ~= nil end, SetBossTargets = function() end },
		EncounterHandoff = { forget = function() end, release = function() end }, LakeRules = { step = function() return "Dormant" end }, lakeGate = function() return nil end,
		BossRules = { lifecycle = function(living, _, present) return if living == 0 or not present then "Reset" else "Running" end },
		PreStream = { start = function(player, _, to)
			note("load", player.UserId, math.round(to.X))
			return function() if w.during then local f = w.during; w.during = nil; f() end; return true end
		end },
		publish = function() end, flush = function() end, enqueue = function() end, session = function(id) return w.sessions[id] end,
		task = { wait = function(s) clock += s; if w.veil then local f = w.veil; w.veil = nil; f() end end, spawn = function(f, ...) f(...) end },
	} do env[k] = v end
	local body = table.concat({
		cut("local function toCFrame(", "\nlocal function inBounds("), cut("local function inBounds(", "\nend") .. "\nend",
		"local function entityPosition(id) local e = Characters.GetEntity(id); return e and e.Root.Position end",
		cut("local function admits(", "\nend") .. "\nend", cut("local OPEN_COURT_PREVIEW", "local function showRelic("),
		"local function tickLake() end local function setLake() end",
		cut("local function endFight(", "local function updateGates()"), cut("local function updateGates()", "\n-------"),
		"local far = ... return { press = traverseGate, back = function(id) return stepOut(id, far) end, tick = updateGates, endFight = endFight }",
	}, "\n")
	body = string.gsub(body, "%-%-!strict", "")
	local api = luau.load(body, { debugName = "WorldService cut", environment = env })(gate)
	for k, v in api do w[k] = v end
	function w.join(id, at, felled)
		w.entities[id] = { Root = { Position = Vector3.new(at.X, at.Y, at.Z) }, Fighter = { State = "Idle" }, Respawning = false, Humanoid = { Health = 100 } }
		w.sessions[id] = { UserId = id, Player = { UserId = id, SetAttribute = function() end }, Bosses = { GrandmasterShen = true, VenerableBaize = felled or nil }, Unpaid = {} }
	end
	function w.at(id) return w.entities[id].Root.Position end
	function w.go(id, x, z) w.entities[id].Root.Position = Vector3.new(x, court.Floor + 4, z); w.tick() end
	function w.said(what) return table.find(w.log, what) ~= nil end
	return w
end
local X, Z = arena.Center.X, arena.Center.Z
local mark = Vector3.new(gate.Threshold.X, gate.Threshold.Y, gate.Threshold.Z)
local function atMark(p) return (p - mark).Magnitude <= 12 end
do -- wherever the ten checks a second happen to catch a walker (1.6 studs apart) or a runner (2.4), the fight starts
	local missed = 0
	for _, step in { 1.6, 2.4 } do
		for k = 0, 19 do
			local w = trial()
			w.join(1, gate.Outside); w.tick(); w.press(1, gate); w.tick()
			for z = mark.Z - 5 - k * step / 20, Z + arena.Size.Z / 2 - 30, -step do w.go(1, X, z) end
			if not w.fights[gate.Id] then missed += 1 end
		end
	end
	check("walking or running in always starts the fight", missed == 0)
end
do -- alone: in, walk in, die, come back, win, stay, leave
	local w = trial()
	w.join(1, gate.Outside)
	w.tick()
	check("coming near loads the far side and sets him out", w.said("load 1 " .. math.round(mark.X)) and w.preview)
	local ok = w.press(1, gate)
	check("the key takes a player alone to the threshold, no fight yet", ok and atMark(w.at(1)) and next(w.fights) == nil)
	check("held through the way, then let go; the veil names no checkpoint", w.entities[1].Held == 0 and w.said("PortalTransit 1"))
	w.tick()
	check("standing at the threshold starts nothing", next(w.fights) == nil and atMark(w.at(1)))
	check("the way back works before the seal", (w.back(1)) and inside(O.Regions.Snowfields.Bounds, w.at(1)))
	w.press(1, gate)
	w.go(1, X, Z + arena.Size.Z / 2 - 4)
	check("stepping into the arena starts and seals the fight", w.fights[gate.Id] ~= nil and w.sealed == true and w.sessions[1].Fight == gate.Id)
	check("no way back once it is sealed", not w.back(1) and not w.press(1, gate))
	w.entities[1].Fighter.State = "KO"
	w.tick()
	check("a death ends it and clears him away", next(w.fights) == nil and w.sealed == false and w.boss == nil)
	w.join(1, gate.Outside); w.tick(); w.press(1, gate); w.go(1, X, Z + arena.Size.Z / 2 - 4)
	check("the next try starts again", w.fights[gate.Id] ~= nil)
	w.go(1, X, Z)
	w.endFight(gate.Id, true)
	w.sessions[1].Bosses.VenerableBaize = true
	for _ = 1, 5 do w.tick() end
	check("the winner stays where they stood", (w.at(1) - Vector3.new(X, court.Floor + 4, Z)).Magnitude < 1 and next(w.fights) == nil)
	clock += 31
	w.preview = false
	w.tick()
	check("and nothing starts again for a winner alone", next(w.fights) == nil and not w.preview)
	w.go(1, mark.X, mark.Z)
	check("the winner leaves by the same key", (w.back(1)) and not atMark(w.at(1)))
	check("and may not go in alone again", select(2, w.press(1, gate)) == "BossFelled")
	-- Won with under a tenth of the damage: the reward is still to be earned, so the way back is open, alone, until it is paid.
	w.sessions[1].Unpaid.VenerableBaize = true
	w.go(1, gate.Outside.X, gate.Outside.Z); w.entities[1].Root.Position = Vector3.new(gate.Outside.X, gate.Outside.Y, gate.Outside.Z); w.tick()
	check("an unpaid win: he is set out again as they come near", w.preview)
	check("an unpaid win: the key takes them in alone", (w.press(1, gate)) and atMark(w.at(1)))
	w.tick(); w.go(1, X, Z + arena.Size.Z / 2 - 4)
	check("an unpaid win: the fight starts", w.fights[gate.Id] ~= nil and w.sessions[1].Fight == gate.Id)
	w.endFight(gate.Id, true)
	check("paid now: the mark is gone and the way in is shut again", next(w.sessions[1].Unpaid) == nil and w.sessions[1].Bosses.VenerableBaize == true)
end
do -- together, and what can go wrong on the way
	local w = trial()
	w.join(1, gate.Outside); w.join(2, gate.Outside); w.join(3, gate.Outside); w.join(4, { X = gate.Outside.X - 200, Y = 376, Z = gate.Outside.Z })
	w.during = function() w.entities[3].Fighter.State = "KO" end
	w.press(1, gate)
	w.tick() -- a step in counts only for someone seen outside first (the game looks ten times a second)
	check("everyone at the gate goes along, side by side", atMark(w.at(1)) and atMark(w.at(2)) and (w.at(1) - w.at(2)).Magnitude >= 3.9)
	check("who falls while it loads stays behind; who stands far off too", not atMark(w.at(3)) and not atMark(w.at(4)))
	check("nobody is left held or marked as travelling", not w.FarGate.moving(1) and not w.FarGate.moving(3) and w.entities[2].Held == 0)
	w.go(1, X, Z + arena.Size.Z / 2 - 4)
	check("the friend at the threshold is taken into the fight", w.sessions[2].Fight == gate.Id and inside(arena, w.at(2)))
	w.entities[4].Root.Position = Vector3.new(gate.Outside.X, 376, gate.Outside.Z)
	w.press(4, gate); w.tick()
	check("a late friend arrives and watches from the threshold", atMark(w.at(4)) and w.sessions[4].Fight == nil)
	w.go(4, X, Z + 100)
	check("and is set back there if they stray into the fight", atMark(w.at(4)))
	w.boss = nil
	w.tick()
	check("the boss lost: those still standing are set back to the threshold, no new fight by itself", next(w.fights) == nil and atMark(w.at(1)) and atMark(w.at(2)))
	w.go(4, X + 600, Z); w.entities[4].Root.Position = Vector3.new(X + 600, court.Floor - 40, Z); w.tick()
	check("off the edge of the ice: back at the threshold", atMark(w.at(4)))
end
do -- winners and a friend, the pause between, two presses, a player who leaves
	local w = trial()
	w.join(1, { X = X, Y = court.Floor + 4, Z = Z }, true); w.join(2, gate.Outside)
	w.FarGate.won(gate.Id, clock)
	w.press(2, gate); w.tick()
	check("a friend at the threshold does not start a fight for the winner inside", next(w.fights) == nil and atMark(w.at(2)))
	w.go(2, X, Z + arena.Size.Z / 2 - 4)
	check("no fight in the 30 seconds after a win", next(w.fights) == nil)
	clock += 31; w.tick()
	check("then the friend's fight starts and the winner fights beside them", w.sessions[2].Fight == gate.Id and w.sessions[1].Fight == gate.Id)
	local v = trial()
	v.join(1, gate.Outside, true); v.join(2, gate.Outside)
	v.press(1, gate)
	check("a winner's press takes along a friend who has yet to win", atMark(v.at(1)) and atMark(v.at(2)))
	local u = trial()
	u.join(1, gate.Outside); u.join(2, gate.Outside)
	u.during = function() u.second = select(2, u.press(1, gate)); u.sessions[2], u.entities[2] = nil, nil end
	u.press(1, gate)
	check("a second press on the way does nothing", u.second == "Moving")
	check("a player who leaves on the way harms nobody", atMark(u.at(1)) and u.entities[1].Held == 0 and not u.FarGate.moving(2))
	u.join(6, gate.Outside); u.entities[6].Fighter.State = "DeathblowVictim"
	u.join(7, gate.Outside); u.press(7, gate)
	check("nobody is carried out of a finishing blow", not atMark(u.at(6)) and u.entities[6].Held == nil and atMark(u.at(7)))
	local F, asks = u.FarGate, 0
	for i = 1, 10 do
		if F.approach("A", 9, true, clock + i / 10) then asks += 1 end
		F.approach("B", 9, false, clock + i / 10)
	end
	check("a second far gate does not repeat the first one's loading", asks == 1)
	u.join(5, gate.Outside); u.sessions[5].Bosses.GrandmasterShen = nil
	check("without the Abbot's fall the gate stays shut", select(2, u.press(5, gate)) == "Unavailable")
end

print(string.format("far arena: %d passed, %d failed", passed, failed))
if failed > 0 then error("far arena failed") end
