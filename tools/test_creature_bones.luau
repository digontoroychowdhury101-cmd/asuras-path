--!nonstrict
-- Check the Baize bone maps against the shared skeleton, and the transforms on Lune's datatypes through rig_scene.
-- Actual skinning requires a Studio Play check.
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local CF, V3 = Scene.CF, Scene.V3
local Bones = Scene.load("src/shared/CreatureBones.luau", {})
local Bodies = require("../src/shared/BossBodies")
local workspaceStub = { CurrentCamera = nil }
local Motion = Scene.load("src/client/Controllers/CreatureMotion.luau", { game = { GetService = function() return workspaceStub end } })

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a, b, e) return (a - b).Magnitude <= (e or 1e-4) end

-- The 37 bones of model 114892056678829 (Studio read of ServerStorage.AsuraAssets.AsuraBoss_VenerableBaize_P2, 2026-12-03).
local RIG = {}
for _, name in { "Root", "Hips", "Spine1", "Spine2", "Spine3", "Spine4", "Neck1", "Neck2", "Neck3", "Head", "Jaw",
	"L_Scapula", "L_UpperArm", "L_Forearm", "L_ForePaw", "L_ForeToes", "R_Scapula", "R_UpperArm", "R_Forearm", "R_ForePaw", "R_ForeToes",
	"L_Thigh", "L_Shin", "L_HindPaw", "L_HindToes", "R_Thigh", "R_Shin", "R_HindPaw", "R_HindToes",
	"Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6", "Tail7", "Tail8" } do RIG[name] = true end

local map = Bones.Maps.AsuraBoss_VenerableBaize_P2
check("Baize phase 2 has a bone map", map ~= nil and #map > 0)
local seen, roles = {}, {}
for _, link in map or {} do
	check(link.Bone .. " is a bone of the uploaded rig", RIG[link.Bone])
	check(link.Bone .. " is driven by one role only", not seen[link.Bone])
	seen[link.Bone] = true
	roles[link.Role] = true
	check(link.Bone .. " weight is finite and at most a full turn", link.Weight == link.Weight and math.abs(link.Weight) <= 1 and link.Weight ~= 0)
	-- every role the map names is one CreatureMotion actually moves (a typo would leave the bone still)
	local moved = false
	for _, t in { 0.3, 1.1, 2.7 } do
		local p, y, r = Motion.angles(link.Role, t, t * 3, 1, if link.Role == "Jaw" then "PerilousGrab" else nil, false)
		if math.abs(p) + math.abs(y) + math.abs(r) > 1e-6 then moved = true end
	end
	check(link.Role .. " is a role CreatureMotion poses", moved)
end
for _, role in { "LegFL", "LegFR", "LegHL", "LegHR", "Neck", "Jaw", "Tail1" } do check("the map moves " .. role, roles[role]) end
check("the Root and Hips bones are never turned (the body stays on the hurtboxes)", not seen.Root and not seen.Hips)

local p1Template = "AsuraBoss_VenerableBaize_P1"
local p1Map = Bones.Maps[p1Template]
check("Baize phase 1 maps all the same bones as phase 2", p1Map ~= nil and #p1Map == #map)
for i, link in p1Map or {} do
	local p2Link = map[i]
	check("Baize phase 1 drives " .. link.Bone .. " with its shared quadruped role",
		p2Link and link.Bone == p2Link.Bone and link.Role == p2Link.Role and link.Weight == p2Link.Weight)
end

local p1Body = Bodies.ByTemplate[p1Template]
check("the phase 1 template brings its own sculpt body", p1Body == "BaizeP1Sculpt")
local shape = Bodies.shape(p1Body)
check("the phase 1 body has seven capsules", shape and #shape.Capsules == 7)
local regions = {}
local boxCovers, reachCovers = shape ~= nil, shape ~= nil
if shape then
	local box = shape.Box
	for _, capsule in shape.Capsules do
		regions[capsule.Region] = (regions[capsule.Region] or 0) + 1
		for _, point in { capsule.A, capsule.B } do
			local x, y, z, radius = point[1], point[2], point[3], capsule.Radius
			boxCovers = boxCovers and math.abs(x) + radius <= box[2]
				and math.abs(y - box[1]) + radius <= box[3] and math.abs(z) + radius <= box[4]
			reachCovers = reachCovers and V3.new(x, y, z).Magnitude + radius <= shape.Reach
		end
	end
end
for region, count in { Head = 1, Torso = 2, LeftArm = 1, RightArm = 1, LeftLeg = 1, RightLeg = 1 } do
	check("Baize phase 1 capsule count for " .. region, regions[region] == count)
end
check("the phase 1 broad-phase box and reach cover every capsule", boxCovers and reachCovers)
local hull = Bodies.hullFor(nil, p1Body)
check("the phase 1 body has a world hull", hull and #hull == 6 and hull[1] > 0 and hull[2] > 0 and hull[3] > 0)

-- The transform turns the bone about the root's axes at its own joint: rest * T == Angles * rest, joint fixed.
for i, rest in { CF.new(1, 2, 3) * CF.Angles(0.4, -1.1, 0.25), CF.new(-0.5, 0, 4) * CF.Angles(-2.2, 0.3, 1.7), CF.identity } do
	local T = Bones.transform(rest, 0.3, -0.2, 0.5)
	local want = CF.Angles(0.3, -0.2, 0.5) * rest.Rotation
	local got = (rest * T).Rotation
	check("transform " .. i .. " turns about the root axes", near(got.XVector, want.XVector) and near(got.YVector, want.YVector) and near(got.ZVector, want.ZVector))
	check("transform " .. i .. " keeps the joint in place", near(T.Position, V3.zero) and near((rest * T).Position, rest.Position))
	local still = Bones.transform(rest, 0, 0, 0)
	check("transform " .. i .. " at zero is the rest pose", near(still.XVector, V3.xAxis) and near(still.YVector, V3.yAxis) and near(still.Position, V3.zero))
end

-- The jaw opens downward for a grab: a point ahead of the jaw joint (-Z, the head's forward) drops.
local jaw
for _, link in map do if link.Bone == "Jaw" then jaw = link end end
local p, y, r = Motion.angles("Jaw", 0, 0, 0, "PerilousGrab", false)
local tip = CF.Angles(p * jaw.Weight, y * jaw.Weight, r * jaw.Weight) * V3.new(0, 0, -1)
check("the jaw opens downward on a grab", tip.Y < -0.3)
-- The forelegs swing in opposite phase (a trot), so the body never pogoes on two planted forepaws.
local fl = Motion.angles("LegFL", 0, math.pi / 2, 1, nil, false)
local fr = Motion.angles("LegFR", 0, math.pi / 2, 1, nil, false)
check("the forelegs swing opposite", fl * fr < 0)

-- The Slumbering Titan's 28-bone biped (tools/blender/boss_import/fit_colossus.py: skeleton.json of the uploaded rig).
local TITAN = {}
for _, name in { "Root", "Hips", "Spine1", "Spine2", "Spine3", "Chest", "Neck", "Head", "Antler", "Column" } do TITAN[name] = true end
for _, side in { "L_", "R_" } do
	for _, name in { "Clavicle", "UpperArm", "Forearm", "Hand", "Fingers", "Thigh", "Shin", "Foot", "Toes" } do TITAN[side .. name] = true end
end
local titan = Bones.Maps.AsuraBoss_SlumberingTitan_P1
check("the Titan has a bone map", titan ~= nil and #titan > 0)
local tseen, troles, walkOf, spreadOf = {}, {}, {}, {}
for _, link in titan or {} do
	check("Titan " .. link.Bone .. " is a bone of the rig", TITAN[link.Bone])
	-- one role per bone, except an upper arm, which walks and also spreads for the stomp
	local spare = string.find(link.Bone, "UpperArm") ~= nil and link.Role == "Slam"
	check("Titan " .. link.Bone .. " is driven by one walking or posing role", spare or not tseen[link.Bone])
	if spare then spreadOf[link.Bone] = link.Weight elseif string.sub(link.Role, 1, 3) == "Leg" then walkOf[link.Bone] = link.Role end
	tseen[link.Bone], troles[link.Role] = true, true
	check("Titan " .. link.Bone .. " weight is finite and at most a full turn", link.Weight == link.Weight and math.abs(link.Weight) <= 1 and link.Weight ~= 0)
end
for _, role in { "LegHL", "LegHR", "Neck", "Jaw", "Slam" } do check("the Titan map moves " .. role, troles[role]) end
check("the Titan's Root and Hips are never turned", not tseen.Root and not tseen.Hips)
-- a pace (checked for phasing by tools/blender/boss_import/phase_check.py): each arm swings with its own leg, so the
-- left fist, which hangs ahead of the left knee, never meets it
check("the Titan's arms pace with their own legs", walkOf.L_UpperArm == "LegHL" and walkOf.R_UpperArm == "LegHR")
-- the stomp, ritual and grab spread the arms out sideways (a roll), never toward the player in front
local function spread(attack: string?): (number, number)
	local pitch, _, roll = Motion.angles("Slam", 0, 0, 0, attack, false)
	return pitch, roll
end
local sp, sr = spread("Shockwave")
check("the Titan spreads its arms for the stomp, sideways only", sp == 0 and sr > math.rad(30) and sr < math.rad(40))
check("the ritual and the grab spread them less", select(2, spread("Ritual")) < sr and select(2, spread("PerilousGrab")) < select(2, spread("Ritual")))
check("between attacks the arms only breathe", math.abs(select(2, spread(nil))) < math.rad(3))
check("the two arms spread to opposite sides", spreadOf.L_UpperArm ~= nil and spreadOf.R_UpperArm ~= nil and spreadOf.L_UpperArm * spreadOf.R_UpperArm < 0)

-- The Azure Wyrm's 46-bone winged rig (model 105400497517891; tools/blender/boss_import/fit_dragon.py skeleton.json).
local WYRM = {}
for _, name in { "Root", "Hips", "Spine1", "Spine2", "Spine3", "Neck1", "Neck2", "Neck3", "Neck4", "Head", "Jaw",
	"Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6", "Tail7", "Tail8", "Tail9" } do WYRM[name] = true end
for _, side in { "L_", "R_" } do
	for _, name in { "Scapula", "UpperArm", "Forearm", "ForePaw", "ForeToes", "Thigh", "Shin", "HindPaw", "HindToes",
		"Wing1", "Wing2", "Wing3" } do WYRM[side .. name] = true end
	WYRM["Sec_" .. side .. "Membrane"] = true
end
local wyrm = Bones.Maps.AsuraBoss_AzureWyrm_P1
check("the Wyrm has a bone map", wyrm ~= nil and #wyrm > 0)
local wseen, wroles = {}, {}
for _, link in wyrm or {} do
	check("Wyrm " .. link.Bone .. " is a bone of the rig", WYRM[link.Bone])
	check("Wyrm " .. link.Bone .. " is driven by one role only", not wseen[link.Bone])
	wseen[link.Bone], wroles[link.Role] = true, true
	check("Wyrm " .. link.Bone .. " weight is finite and at most a full turn", link.Weight == link.Weight and math.abs(link.Weight) <= 1 and link.Weight ~= 0)
	-- joint chains only (creator, 5 Dec 2026): every pose of every role turns the bone about its own joint, never moves it
	local rest = CF.new(1, 2, 3) * CF.Angles(0.3, -0.7, 0.2)
	for _, attack in { "Orbit", "WingSweep", "PerilousGrab", "" } do
		for _, airborne in { false, true } do
			local p, y, r = Motion.angles(link.Role, 1.3, 2.1, 1, if attack == "" then nil else attack, airborne)
			local T = Bones.transform(rest, p * link.Weight, y * link.Weight, r * link.Weight)
			check("Wyrm " .. link.Bone .. " turns in place (" .. attack .. ")", near(T.Position, V3.zero) and near((rest * T).Position, rest.Position))
		end
	end
end
for _, role in { "LegFL", "LegFR", "LegHL", "LegHR", "Neck", "Jaw", "Tail1", "WingL", "WingR", "WingTipL", "WingTipR" } do
	check("the Wyrm map moves " .. role, wroles[role])
end
check("the Wyrm's Root and Hips are never turned", not wseen.Root and not wseen.Hips)
check("the Wyrm template brings its sculpt body", Bodies.ByTemplate.AsuraBoss_AzureWyrm_P1 == "WyrmSculpt"
	and Bodies.Shapes.WyrmSculpt ~= nil and Bodies.Hulls.WyrmSculpt ~= nil)

-- Sovereign Wu's attire wings keep the shared beat (no wyrm events): a 2 s stroke, at least 30 degrees each way.
local function sweep(role, airborne, attack, ev)
	local lo, hi = math.huge, -math.huge
	for i = 0, 499 do -- 5 s: two full beats and a full breath
		local _, _, r = Motion.angles(role, i * 0.01, 0, 0, attack, airborne, ev)
		lo, hi = math.min(lo, r), math.max(hi, r)
	end
	return math.deg(lo), math.deg(hi)
end
local alo, ahi = sweep("WingL", true)
check("attire wings (Wu) still stroke at least 30 degrees up and down", ahi >= 30 and alo <= -30, { lo = alo, hi = ahi })
check("attire wings (Wu) still beat every 2 s", math.abs(Motion.WingRate - math.pi) < 1e-9)

-- Skarn's motion from the frame study (creator 5 Dec 2026: "his wings do not move ... he just hovers";
-- outputs/research/skarn-placidusax/STUDY.md section 8). Rotations only: the wing, chest, neck and tail roles turn, and
-- the Hips heave is the one translation.
check("the Wyrm map heaves the chest on Spine1", wroles.Hover)
local SETTLED = { Since = 30, AttackFor = 30 } -- long after any take-off, landing or attack start
local function wing(tip, t, attack, airborne, ev) return Motion.wyrmWing(tip, t, attack, airborne, ev or SETTLED) end
check("row 1: one heavy stroke every 2.4 s", math.abs(2 * math.pi / Motion.WyrmRate - 2.4) < 1e-9)
local lo, hi, down = math.huge, -math.huge, 0
local N = 2400
for i = 0, N - 1 do
	local t = i * 2.4 / N
	local a, b = wing(false, t, nil, true), wing(false, t + 2.4 / N, nil, true)
	lo, hi = math.min(lo, a), math.max(hi, a)
	if b < a then down += 1 end
end
check("row 3: aloft the humerus strokes +50 up and -38 down", math.abs(hi - 50) < 0.5 and math.abs(lo + 38) < 0.5, { lo = lo, hi = hi })
check("row 2: the downstroke is the fast third of the cycle", down / N > 0.3 and down / N < 0.42, { share = down / N })
local tlo, thi = math.huge, -math.huge
for i = 0, N - 1 do
	local v = wing(true, i * 2.4 / N, nil, true)
	tlo, thi = math.min(tlo, v), math.max(thi, v)
end
check("row 4: the tip trails the stroke and folds going up", thi >= 25 and tlo <= -35, { lo = tlo, hi = thi })
local _, _, rl = Motion.angles("WingL", 0.7, 0, 0, nil, true, SETTLED)
local _, _, rr = Motion.angles("WingR", 0.7, 0, 0, nil, true, SETTLED)
check("the right wing mirrors the left", math.abs(rl + rr) < 1e-9 and math.abs(rl) > 0.05)
local glo, ghi = math.huge, -math.huge
for i = 0, 599 do
	local v = wing(false, i * 0.01, nil, false)
	glo, ghi = math.min(glo, v), math.max(ghi, v)
end
check("rows 9-10: grounded, the wings stand in a raised V that breathes", glo >= 30 and ghi <= 40 and ghi - glo >= 6, { lo = glo, hi = ghi })
local gt = wing(true, 1.0, nil, false)
check("rows 9-10: the tips droop from the raised humerus", gt <= -18 and gt >= -26, { tip = gt })
check("row 14: take-off is one downstroke from +55", math.abs(wing(false, 0, nil, true, { Since = 0, AttackFor = 30 }) - 55) < 1e-6)
check("row 14: ... to -40 in 0.35 s", math.abs(wing(false, 0, nil, true, { Since = 0.35, AttackFor = 30 }) + 40) < 1e-6)
local same = true
for i = 0, 23 do same = same and wing(false, i * 0.1, "Leap", true) == wing(false, i * 0.1, nil, true) and wing(true, i * 0.1, "Leap", true) == wing(true, i * 0.1, nil, true) end
check("on the dive the wings keep their full beat (creator, 11 Dec: always flapping in the air)", same)
check("row 12: a landing flares the wings to +60", wing(false, 0.4, nil, false, { Since = 0.4, AttackFor = 30 }) >= 59)
local after = wing(false, 2.0, nil, false, { Since = 2.0, AttackFor = 30 })
check("row 12: ... and settles into the V after 1.5 s", after >= 30 and after <= 40, { after = after })
check("row 11: the wing sweep's tell raises the wings to 70", wing(false, 0.81, "WingSweep", false, { Since = 30, AttackFor = 0.81 }) >= 69.5)
check("row 11: ... then strokes them down to -30 in 0.25 s", math.abs(wing(false, 1.4, "WingSweep", false, { Since = 30, AttackFor = 1.4 }) + 30) < 1e-6)
local back = wing(false, 3.0, "WingSweep", false, { Since = 30, AttackFor = 3.0 })
check("row 11: ... and returns to the V", back >= 30 and back <= 40, { back = back })
local Catalog = require("../src/shared/BossAttackCatalog")
local sweepMove
for _, a in Catalog.Wyrm do if a.Id == "WingSweep" then sweepMove = a end end
check("the sweep's tell is timed to the catalog's windup", sweepMove ~= nil and math.abs(sweepMove.Windup - Motion.SweepWindup) < 1e-9)
local cmax, gmax, nmax, tmax = 0, 0, 0, 0
for i = 0, 239 do
	local t = i * 0.01
	local c = Motion.angles("Hover", t, 0, 0, nil, true, SETTLED)
	cmax = math.max(cmax, math.abs(math.deg(c)))
	gmax = math.max(gmax, math.abs(math.deg((Motion.angles("Hover", t, 0, 0, "Leap", true, SETTLED)))))
	local n0 = Motion.angles("Neck", t, 0, 0, nil, false, SETTLED)
	local n1 = Motion.angles("Neck", t, 0, 0, nil, true, SETTLED)
	nmax = math.max(nmax, math.abs(math.deg(n1 - n0 + 0.6 * c)))
	tmax = math.max(tmax, math.abs(math.deg((Motion.angles("Tail3", t, 0, 0, nil, true, SETTLED)))))
end
check("row 7: aloft the chest pitches 5 degrees with the stroke", math.abs(cmax - 5) < 0.1, { chest = cmax })
check("and the chest rides that beat on the dive too", math.abs(gmax - cmax) < 1e-9, { dive = gmax, beat = cmax })
check("row 8: the necks give back 0.6 of the chest's pitch, so the heads hold their aim", nmax < 1e-6)
check("row 15: the tail ripples behind the heave", tmax >= 8.5, { tail3 = tmax })
local hover = Bones.Hover.AsuraBoss_AzureWyrm_P1
check("the Wyrm heaves its Hips (the one bone besides the root that may move)", hover ~= nil and hover.Hips == "Hips" and WYRM[hover.Hips])
local lowest, highest, peakAt = math.huge, -math.huge, 0
for i = 0, N - 1 do
	local phase = Motion.wyrmPhase(i * 2.4 / N)
	local h = Bones.heave(hover, phase, 1)
	if h > highest then highest, peakAt = h, math.fmod(phase, 2 * math.pi) end
	lowest = math.min(lowest, h)
	for _, air in { 0, 0.3, 0.7 } do
		for _, beat in { 0, 0.5, 1 } do
			if Bones.heave(hover, phase, air, beat) < -1e-9 then lowest = -1 end
		end
	end
end
check("the heave only ever lifts the body, so a landing never sinks the feet", lowest >= -1e-9, { lowest = lowest })
check("row 5: aloft the body rises about 5.2 studs at scale 5.8 on each beat", math.abs(highest * 5.8 - 5.2) < 0.1, { peak = highest * 5.8 })
check("row 6: the body peaks as the wings bottom out, not as they rise", math.abs(peakAt - 3 * math.pi / 2) < 0.4, { at = peakAt })
check("grounded, the body does not heave", Bones.heave(hover, 0.37, 0) == 0)
check("in the glide the body rides level", math.abs(Bones.heave(hover, 0.37, 1, 0) - Bones.heave(hover, 2.1, 1, 0)) < 1e-12)
-- TIMING_CONTRACT 5.6 row 19: the breath rears back from the tell until 0.8 s before impact, then drives forward with
-- the jaw open on the mouth glow; keyed to the time left, so a late cue shortens the rear-back and never the glow.
local function deg(x: number): number return math.deg(x) end
local rn, rj = Motion.breathPose(1.5, 0.6)
check("row 19: during the rear-back the head is drawn up 16 degrees with the jaw shut", math.abs(deg(rn) - 16) < 0.1 and deg(rj) < 2.5,
	{ neck = deg(rn), jaw = deg(rj) })
local gn, gj = Motion.breathPose(0.3, 1.7)
check("row 19: in the glow the head drives forward and the jaw is open", math.abs(deg(gn) + 12) < 0.1 and math.abs(deg(gj) - 28) < 0.1)
local _, lj = Motion.breathPose(0.55, 0.05)
check("row 19: a late cue opens the jaw on time for the glow", deg(lj) > 27.9)
check("row 19: the glow lasts the contract's 0.8 s", Motion.BreathGlow == 0.8)
local ev = { Since = 30, AttackFor = 0.6, ToImpact = 1.5 }
check("row 19: Skarn's neck turn follows the rear-back", math.abs(deg((Motion.angles("Neck", 0, 0, 0, "Breath", false, ev))) - 16) < 3.5)
check("row 19: Skarn's jaw follows the rear-back", deg((Motion.angles("Jaw", 0, 0, 0, "Breath", false, ev))) < 2.5)
check("other creatures' breath keeps the open jaw", math.abs(deg((Motion.angles("Jaw", 0, 0, 0, "Breath", false))) - 28) < 1e-6)

-- The Titan's planted-foot gait (creator, 5 Dec 2026: feet planted in a pose must not slide or sink). This is the skate
-- measure: the left leg from tools/blender/boss_import/titan_landmarks.json (glTF units, y up, +z forward; Roblox studs at
-- scale 1 are (-x, y, -z) x 3.2) runs BossBones' full rotation chain while the body walks forward, and the ball of the
-- planted foot must hold its place on the ground through each stance.
local gait = Bones.Gaits.AsuraBoss_SlumberingTitan_P1
check("the Titan has a planted-foot gait", gait ~= nil)
local function rb(x, y, z) return V3.new(-x, y, -z) * 3.2 end
local HIP, KNEE, ANKLE, BALL = rb(0.22, -0.14, -0.08), rb(0.48, -0.44, 0.04), rb(0.56, -0.74, -0.10), rb(0.63, -0.88, 0.02)
local weights = {}
for _, l in Bones.Maps.AsuraBoss_SlumberingTitan_P1 do
	if l.Role == "LegHL" and string.sub(l.Bone, 1, 2) == "L_" then weights[l.Bone] = l.Weight end
end
check("the Titan's left leg is mapped as thigh, shin and foot", weights.L_Thigh and weights.L_Shin and weights.L_Foot)
check("the colossus foot weight keeps the sole level", math.abs(weights.L_Thigh + weights.L_Shin + weights.L_Foot) < 1e-9)
local thighV, shankV = KNEE - HIP, ANKLE - KNEE
check("the gait's leg matches the landmarks and the map weights",
	math.abs(gait.Thigh[1] - thighV.Y) < 1e-6 and math.abs(gait.Thigh[2] - thighV.Z) < 1e-6 and gait.Thigh[3] == weights.L_Thigh
	and math.abs(gait.Shank[1] - shankV.Y) < 1e-6 and math.abs(gait.Shank[2] - shankV.Z) < 1e-6
	and math.abs(gait.Shank[3] - (weights.L_Thigh + weights.L_Shin)) < 1e-9)
local function ball(u: number, stride: number): Vector3
	local sweep, lift = Bones.stance(u + Bones.LegPhase.LegHL)
	local p = Bones.Swing * stride * sweep
	local raise = gait.Lift * stride * lift
	local at = weights.L_Thigh * p
	local as = weights.L_Shin * p + gait.Flex.L_Shin.Weight * raise
	local af = weights.L_Foot * p + gait.Flex.L_Foot.Weight * raise
	local knee = HIP + CF.Angles(at, 0, 0):VectorToWorldSpace(KNEE - HIP)
	local ankle = knee + CF.Angles(at + as, 0, 0):VectorToWorldSpace(ANKLE - KNEE)
	return ankle + CF.Angles(at + as + af, 0, 0):VectorToWorldSpace(BALL - ANKLE)
end
local restBall = ball(math.pi / 2, 0)
for _, speed in { 0.4, 1, 2.3, 4 } do
	local rate, stride = Bones.cadence(gait, speed)
	local dt, u, bodyZ = 1 / 240, 0, 0
	local worst, lowest, highest, stances = 0, math.huge, -math.huge, 0
	local inStance, first, last, travelled = false, 0, 0, 0
	for _ = 1, 240 * 8 do
		u += rate * dt
		bodyZ -= speed * dt -- walking forward is -Z
		local local_ = (u + Bones.LegPhase.LegHL) % (2 * math.pi)
		local planted = local_ > 0.05 * math.pi and local_ < 0.95 * math.pi
		-- the hips ride the planted leg (BossBones: Hips drops by plantedHeight)
		local b = ball(u, stride) - V3.new(0, Bones.plantedHeight(gait, u, stride), 0)
		if planted then
			local world = bodyZ + b.Z
			if not inStance then inStance, first, travelled = true, world, 0 end
			last = world
			travelled += speed * dt
			lowest = math.min(lowest, b.Y)
			highest = math.max(highest, b.Y)
		elseif inStance then
			inStance, stances = false, stances + 1
			worst = math.max(worst, math.abs(last - first) / travelled)
		end
	end
	print(string.format("Titan stance at %.1f studs/s (scale 1): %d stances, foot slip %.1f%% of ground travel, ball %.4f to %.4f (rest %.4f)",
		speed, stances, worst * 100, lowest, highest, restBall.Y))
	check(string.format("the Titan's planted foot holds at %.1f studs/s", speed), stances >= 2 and worst < 0.05)
	check(string.format("the Titan's planted foot neither sinks nor lifts at %.1f studs/s", speed),
		lowest >= restBall.Y - 1e-3 and highest <= restBall.Y + 1e-3)
end
local _, liftMid = Bones.stance(1.5 * math.pi)
local midSwing = 1.5 * math.pi - Bones.LegPhase.LegHL
check("the swinging foot lifts clear of the ground",
	liftMid == 1 and ball(midSwing, 1).Y - Bones.plantedHeight(gait, midSwing, 1) > restBall.Y + 0.1)
local rateIdle, strideIdle = Bones.cadence(gait, 0)
check("standing still the legs rest at their bind pose", strideIdle == 0 and rateIdle > 0)

print(string.format("creature bones: %d passed, %d failed", passed, failed))
if failed > 0 then error("creature bone checks failed") end
local _ = roblox
