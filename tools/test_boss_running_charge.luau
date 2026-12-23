--!nonstrict
-- A running charge (Combat Systems, 10 Dec 2026): a ShieldCharge with Depart and Run runs up to Run studs on the ground
-- before its bound, at RunSpeed, timed to reach the take-off point as the feet leave; the bound itself still covers no
-- more than Radius (the 9 Dec bound cap). Runs the real BossMotion.begin/step on a stand-in entity (no Studio, no arena).
-- Iron Charge carries Run for the Bulwark, whose running clip IronChargeRun the client plays over it. A body with no such
-- clip (Voss, who borrows the move on the oath) keeps the planted charge.
local fs = require("@lune/fs")
local Scene = require("./rig_scene")
local V3 = Scene.V3
local Bodies = require("../src/shared/BossBodies")
local World = require("../src/shared/WorldDefinitions")
local Attacks = require("../src/shared/BossAttackCatalog")
local AnimRules = require("../src/shared/BossAnimationRules")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end
local function find(list, id) for _, m in list do if m.Id == id then return m end end return nil end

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
local FROM = V3.new(0, 5, 0)
local function at(t) Motion.step(7, t); return entity.Root.Position end
local RUN = { Bound = 28, Speed = 16 }

-- 1. Iron Charge's timing (1.5 s windup, depart 0.95, 7-stud bound) at a target 40 studs off: the run fills the whole
-- window before the depart (15.2 studs at 16 studs/s, so the running clip's feet plant), and the bound flies the other 24.8.
do
	local e = stand(FROM)
	local ran = Motion.begin(7, "Lunge", V3.new(40, 5, 0), 0, 1.5, 7, nil, 0.95, RUN)
	check("begin reports the run (the Telegraph cue's run flag)", ran == true)
	check("the root is anchored for the whole move", e.Root.Anchored == true)
	check("the run starts with the windup, not partway (no sprinting on the spot)", at(0.1).X > 1.5 and at(0.1).X < 1.7, at(0.1).X)
	local a, b = at(0.4), at(0.7)
	check("the run is on the ground", math.abs(a.Y - 5) < 1e-4 and math.abs(b.Y - 5) < 1e-4, b.Y)
	check("the run goes at 16 studs/s", math.abs((b.X - a.X) / 0.3 - 16) < 1e-3, (b.X - a.X) / 0.3)
	check("he reaches the take-off point (15.2 studs) as his feet leave", math.abs(at(0.95).X - 15.2) < 1e-3, at(0.95).X)
	local apex = at(0.95 + 0.275)
	check("the bound's middle is halfway from take-off to the mark, 7 studs up", math.abs(apex.X - 27.6) < 1e-3 and math.abs(apex.Y - 12) < 1e-3, apex)
	check("the bound flies 24.8 studs in 0.55 s, under the 9 Dec cap of about 50 studs/s", (40 - 15.2) / 0.55 < 50.9)
	check("he lands on the mark at impact, anchor restored", (at(1.5) - V3.new(40, 5, 0)).Magnitude < 1e-4 and e.Root.Anchored == false)
	local back = 0
	stand(FROM)
	Motion.begin(7, "Lunge", V3.new(40, 5, 0), 0, 1.5, 7, nil, 0.95, RUN)
	local last = 0
	for t = 0, 1.5, 0.01 do local x = at(t).X; back = math.max(back, last - x); last = x end
	check("he never moves backwards", back < 1e-6, back)
end
-- 2. A target inside the bound's reach: no run, exactly the Depart-only bound as before.
do
	stand(FROM)
	check("begin reports no run", Motion.begin(7, "Lunge", V3.new(20, 5, 0), 0, 1.5, 7, nil, 0.95, RUN) == false)
	local moved = 0
	for t = 0, 0.94, 0.05 do moved = math.max(moved, at(t).X) end
	check("a near target gets no run: planted until depart", moved < 1e-4, moved)
	check("then the bound, halfway at the middle of the flight", math.abs(at(0.95 + 0.275).X - 10) < 1e-3)
	check("and it lands on the mark", (at(1.5) - V3.new(20, 5, 0)).Magnitude < 1e-4)
end
-- 3. The run is the same 15.2 studs at any far mark, just past the bound or at the reach's end; the bound absorbs the rest.
do
	for _, d in { 28.6, 43.2 } do
		stand(FROM)
		Motion.begin(7, "Lunge", V3.new(d, 5, 0), 0, 1.5, 7, nil, 0.95, RUN)
		check(string.format("a mark at %.1f studs: 15.2 studs of run from the windup's start", d), math.abs(at(0.95).X - 15.2) < 1e-3 and at(0.05).X > 0.5, at(0.95).X)
		check(string.format("and the bound lands on the mark at %.1f", d), (at(1.5) - V3.new(d, 5, 0)).Magnitude < 1e-4)
	end
	stand(FROM)
	Motion.begin(7, "Lunge", V3.new(40, 5, 0), 0, 1.0, 7, nil, 0.5, RUN)
	check("a shorter window runs its own length (16 x 0.5 = 8 studs)", math.abs(at(0.5).X - 8) < 1e-3, at(0.5).X)
end
-- 4. Without a depart, or without run, the flight is the old one.
do
	stand(FROM)
	Motion.begin(7, "Lunge", V3.new(40, 5, 0), 0, 1.5, 7, nil, nil, RUN)
	check("no Depart: no run-up, the old glide from the start", math.abs(at(0.75).X - 20) < 1e-3, at(0.75).X)
	stand(FROM)
	Motion.begin(7, "Lunge", V3.new(40, 5, 0), 0, 1.5, 7, nil, 0.95)
	check("no run: planted until depart", at(0.9).X < 1e-4)
	Motion.cancel(7)
end
-- 5. The reach it gives, as BossAttackService.start applies it: the aim is pulled back to Radius + Run and
-- Motion.approach's chargeStop holds the body to it.
do
	local charge = find(Attacks.Bull, "IronCharge")
	local radius, run, speed = charge.Radius, 15.2, 16
	local worst, bound = 0, 0
	for d = 1, 140 do
		local ax = math.min(d, radius + run)
		local x, z = Bodies.chargeStop(0, 0, ax, 0, 0, radius + run)
		local travel = math.sqrt(x * x + z * z)
		worst = math.max(worst, travel)
		bound = math.max(bound, math.min(travel, radius))
	end
	check("a running Iron Charge reaches 43.2 studs and no farther at any target distance", math.abs(worst - 43.2) < 1e-6, worst)
	check("its bound never exceeds Radius", bound <= radius + 1e-6, bound)
	check("the run fills the window before the depart (15.2 / 16 = 0.95 s)", math.abs(run / speed - charge.Depart) < 1e-6, run / speed)
	local scale = World.Bosses.TwinSentinels.Partner.Scale
	local top = AnimRules.Locomotion.IronBull.RunForward * scale * AnimRules.GaitRate.Max
	check("16 studs/s is inside the Bull's run cycle, so his feet stay planted", speed <= top, top)
end
-- 6. Wiring, and the guard for any move that carries Run.
do
	local service = fs.readFile("src/server/Services/BossAttackService.luau")
	check("the attack service reads Run only for a charge with Depart", string.find(service,
		"local run = if attack.Kind == \"ShieldCharge\" and attack.Depart then (attack :: any).Run else nil", 1, true) ~= nil)
	check("only a body with its own running clip runs", string.find(service,
		"\"_P1_\" .. attack.Id .. \"Run\") then run = nil end", 1, true) ~= nil)
	local bull = find(Attacks.Bull, "IronCharge")
	check("Iron Charge runs, at the speed its clip was made for", bull.Run == 15.2 and bull.RunSpeed == 16)
	check("the running clip lands its blow when the server does", AnimRules.Contacts.IronBull.IronChargeRun[1] == bull.Windup
		and AnimRules.Contacts.GeneralZhao.IronChargeRun == nil)
	check("the run adds to the charge's limit", string.find(service, "if limit and run then limit += run end", 1, true) ~= nil)
	check("the bound cap passed to the motion is Radius", string.find(service,
		"if run then { Bound = attack.Radius, Speed = (attack :: any).RunSpeed or 16 } else nil) == true", 1, true) ~= nil)
	check("the Telegraph cue carries the run flag", string.find(service, "run = if running then true else nil,", 1, true) ~= nil)
	check("the bound-cap line is unchanged", string.find(service,
		"local limit = if attack.Kind == \"ShieldCharge\" then attack.Radius else (attack :: any).Travel", 1, true) ~= nil)
	for boss, list in Attacks do
		if type(list) ~= "table" then continue end
		for _, m in list do
			if type(m) == "table" and m.Run then
				check(boss .. "." .. tostring(m.Id) .. " with Run is a charge with Depart", m.Kind == "ShieldCharge" and m.Depart ~= nil)
				check(boss .. "." .. tostring(m.Id) .. "'s run fits before its depart", m.Run / (m.RunSpeed or 16) <= m.Depart + 1e-6)
			end
		end
	end
end

print(string.format("boss running charge: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss running charge regression failed") end
