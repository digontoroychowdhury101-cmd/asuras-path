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

print(string.format("creature bones: %d passed, %d failed", passed, failed))
if failed > 0 then error("creature bone checks failed") end
local _ = roblox
