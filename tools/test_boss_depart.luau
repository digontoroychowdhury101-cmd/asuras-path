--!nonstrict
-- BossMotion's Depart (Twin Sentinels travel clips, 9 Dec 2026): a Lunge begun with a depart time holds its root where it
-- stood until then and covers the whole distance between depart and impact; begun without one it lerps from the windup
-- start exactly as before. Runs the real BossMotion.begin/step on a stand-in entity (no Studio, no arena: clamp and the
-- wall stop pass the point through when the model names no encounter).
local Scene = require("./rig_scene")
local V3 = Scene.V3

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

local entity
local function stand(position)
	local root = { Position = position, Anchored = false, Size = V3.new(2, 2, 1), AssemblyLinearVelocity = V3.zero }
	function root:SetNetworkOwner() end
	local model = { GetAttribute = function() return nil end }
	function model:PivotTo(cf) root.Position = cf.Position end
	entity = { Id = 7, Root = root, Model = model, Fighter = { State = "Idle" }, Humanoid = { HipHeight = 3 } }
	return entity
end
local function stub() return setmetatable({}, { __index = function() return {} end }) end
local Workspace = { Name = "Workspace" }
local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace,
	ReplicatedStorage = { AsurasPath = { Shared = { WorldDefinitions = { Bosses = {} }, BossBodies = stub() }, Simulation = { WeaponSchema = stub() } } } }
local Motion = Scene.load("src/server/Services/BossMotion.luau", {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = { CharacterService = { GetEntity = function() return entity end, StopMoving = function() end } } },
	Workspace = Workspace,
})

local FROM, TO = V3.new(0, 5, 0), V3.new(20, 5, 0)
local function flat(p) return V3.new(p.X - FROM.X, 0, p.Z - FROM.Z).Magnitude end
local function at(t) Motion.step(7, t); return entity.Root.Position end

-- 1. No depart: the old path, a lerp from the windup start with the 4-stud hop.
do
	local e = stand(FROM)
	Motion.begin(7, "Lunge", TO, 10, 11)
	local mid = at(10.5)
	check("without Depart a lunge is halfway at half the windup (the old glide)", math.abs(mid.X - 10) < 1e-4, mid.X)
	check("without Depart the hop is the old 4 studs", math.abs(mid.Y - (5 + 4)) < 1e-4, mid.Y)
	local early = at(10.2)
	check("without Depart the root already moves 0.2 s in", math.abs(early.X - 4) < 1e-4, early.X)
	local done = at(11)
	check("without Depart it lands on the mark at impact", (done - TO).Magnitude < 1e-4 and e.Root.Anchored == false)
end
-- 2. Depart 0.6 of a 1 s windup (the Twins' Pursuit): planted until 10.6, then the whole distance in 0.4 s.
do
	local e = stand(FROM)
	Motion.begin(7, "Lunge", TO, 10, 11, nil, nil, 10.6)
	check("with Depart the root is anchored for the flight", e.Root.Anchored == true)
	local moved = 0
	for t = 10, 10.59, 0.05 do moved = math.max(moved, flat(at(t))) end
	check("with Depart the root holds still through the anticipation", moved < 1e-4, moved)
	local mid = at(10.8)
	check("with Depart it is halfway at the middle of the flight", math.abs(mid.X - 10) < 1e-4 and math.abs(mid.Y - 9) < 1e-4, mid)
	local done = at(11)
	check("with Depart it still lands on the mark at impact", (done - TO).Magnitude < 1e-4 and e.Root.Anchored == false)
end
-- 3. Iron Charge: a 7-stud bound (a Lunge's AerialHeight); a depart outside the windup is clamped into it.
do
	stand(FROM)
	Motion.begin(7, "Lunge", TO, 0, 1.5, 7, nil, 0.95)
	local apex = at(0.95 + 0.275)
	check("a Lunge given AerialHeight 7 bounds 7 studs high", math.abs(apex.Y - 12) < 1e-4, apex.Y)
	stand(FROM)
	Motion.begin(7, "Lunge", TO, 0, 1, nil, nil, 5)
	check("a depart after the impact is clamped to it (a snap, never a late landing)", (at(1) - TO).Magnitude < 1e-4)
	stand(FROM)
	Motion.begin(7, "Lunge", TO, 0, 1, nil, nil, -3)
	check("a depart before the start is the old glide", math.abs(at(0.5).X - 10) < 1e-4)
end

-- 4. Twin spacing (9 Dec recording: both Twins lunged together and landed on one spot). A lunge flanks where its partner
-- will stand: the partner's landing mark from the moment its flight is planned, its root again once it has landed.
do
	Motion.cancel(7) -- section 3 left a flight under way
	local e = stand(FROM)
	check("a body with no flight stands where its root is", (Motion.standing(e) - FROM).Magnitude < 1e-4)
	Motion.begin(7, "Lunge", TO, 0, 1, nil, nil, 0.6)
	check("through the planted anticipation it will stand on its landing mark", (Motion.standing(e) - TO).Magnitude < 1e-4)
	at(0.8)
	check("in flight it will stand on its landing mark", (Motion.standing(e) - TO).Magnitude < 1e-4)
	at(1)
	check("landed, it stands where its root is", (Motion.standing(e) - e.Root.Position).Magnitude < 1e-4)
	local source = (require("@lune/fs") :: any).readFile("src/server/Services/BossMotion.luau")
	check("a lunge flanks the partner's landing mark, not its take-off point", string.find(source, "local o = Motion.standing(partner)", 1, true) ~= nil)
end

-- 5. Motion.carry (Skarn's Orbit dive, w29q 11 Dec 2026: the lap stopped dead, the dive crossed 213 studs at a steady 164
-- studs/s and stopped in one frame). A carried flight leaves at the lap's velocity and comes to rest on its mark, on time.
do
	Motion.cancel(7)
	local from, to, v = V3.new(0, 50, 0), V3.new(150, 20, -150), V3.new(0, 0, 60)
	stand(from)
	Motion.begin(7, "Aerial", to, 0, 1.3, 0)
	check("an Aerial flight without carry is still a straight lerp", (at(0.65) - from:Lerp(to, 0.5)).Magnitude < 1e-3)
	Motion.cancel(7)
	stand(from)
	Motion.begin(7, "Aerial", to, 0, 1.3, 0)
	Motion.carry(7, v)
	check("a carried flight starts where it stood", (at(0) - from).Magnitude < 1e-4)
	local leave = (at(0.013) - from) / 0.013
	check("it leaves at the carried velocity", (leave - v).Magnitude < 6, leave)
	local average = (to - from).Magnitude / 1.3
	local before = at(1.3 - 1 / 30)
	local last = (at(1.3) - before).Magnitude * 30
	check("it lands on its mark at the impact", (entity.Root.Position - to).Magnitude < 1e-4)
	check("the last frame comes in slow, not at full speed", last < 0.15 * average, last)
	stand(from)
	Motion.begin(7, "Aerial", to, 0, 1.3, 0)
	Motion.carry(7, v)
	local level, fastest, prev = true, 0, from
	for i = 1, 39 do
		local p = at(i / 30)
		if p.Y > from.Y + 1e-3 or p.Y < to.Y - 1e-3 then level = false end
		fastest = math.max(fastest, (p - prev).Magnitude * 30)
		prev = p
	end
	check("it never climbs above the lap or sinks below the landing", level)
	check("its fastest frame stays within 1.6x the old steady speed", fastest < 1.6 * average, fastest)
	local source = (require("@lune/fs") :: any).readFile("src/server/Services/BossAttackService.luau")
	check("the Orbit dive carries the lap's speed", string.find(source, "Motion.carry(id, Vector3.new(heading.X, 0, heading.Z).Unit * (a.Speed or 60))", 1, true) ~= nil)
end

print(string.format("boss depart: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss depart regression failed") end
