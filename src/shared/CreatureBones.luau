--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/CreatureBones
-- Which skeleton bones of a skinned creature boss follow which CreatureMotion role, and by how much. BossBones (client) turns
-- each listed bone by its role's pitch, yaw and roll, measured about the root's axes at the bone's own joint, times Weight.
-- A negative weight turns the bone against the role: the jaw opens downward where the costume jaw piece hinged upward.
-- Cosmetic only. Bone names are the uploaded rig's (Baize phase 2: model 114892056678829, 37 bones under RootPart > Root).
local Bones = {}

export type Link = { Bone: string, Role: string, Weight: number }

local function link(bone: string, role: string, weight: number): Link
	return table.freeze({ Bone = bone, Role = role, Weight = weight })
end

local function quadruped(): { Link }
	local list = {
		-- each leg swings from the shoulder or hip; the lower joint folds back against it so the paw stays near the ground
		link("L_UpperArm", "LegFL", 1), link("L_Forearm", "LegFL", -0.5),
		link("R_UpperArm", "LegFR", 1), link("R_Forearm", "LegFR", -0.5),
		link("L_Thigh", "LegHL", 1), link("L_Shin", "LegHL", 0.6),
		link("R_Thigh", "LegHR", 1), link("R_Shin", "LegHR", 0.6),
		link("Neck1", "Neck", 0.4), link("Neck2", "Neck", 0.4), link("Head", "Neck", 0.3),
		link("Jaw", "Jaw", -1),
		link("Spine3", "Mane", 0.5), link("Spine4", "Mane", 0.5),
	}
	for k = 1, 8 do table.insert(list, link("Tail" .. k, "Tail" .. k, 0.25)) end
	return table.freeze(list)
end

local function dragon(): { Link }
	-- the Azure Wyrm's 46-bone winged quadruped (tools/blender/boss_import/fit_dragon.py, rig_quadruped.py): the body
	-- keeps Baize's quadruped roles; each wing beats from the humerus and its leading finger adds the tip's beat on top
	local list = {
		link("L_UpperArm", "LegFL", 1), link("L_Forearm", "LegFL", -0.5),
		link("R_UpperArm", "LegFR", 1), link("R_Forearm", "LegFR", -0.5),
		link("L_Thigh", "LegHL", 1), link("L_Shin", "LegHL", 0.6),
		link("R_Thigh", "LegHR", 1), link("R_Shin", "LegHR", 0.6),
		link("Neck1", "Neck", 0.3), link("Neck2", "Neck", 0.3), link("Neck3", "Neck", 0.3), link("Head", "Neck", 0.3),
		link("Jaw", "Jaw", -1),
		-- the Wyrm's spine is Spine1..3 (Spine3 is the chest the wings hang from)
		link("Spine2", "Mane", 0.4), link("Spine3", "Mane", 0.4),
		link("L_Wing1", "WingL", 1), link("L_Wing3", "WingTipL", 1),
		link("R_Wing1", "WingR", 1), link("R_Wing3", "WingTipR", 1),
	}
	-- nine tail bones: a lighter weight each, so the whole tail swings about as far as Baize's eight
	for k = 1, 9 do table.insert(list, link("Tail" .. k, "Tail" .. k, 0.2)) end
	return table.freeze(list)
end

local function colossus(): { Link }
	-- Checked pose by pose for phasing by tools/blender/boss_import/phase_check.py, which holds a copy of this table.
	return table.freeze({
		-- a pace: each arm swings with its own leg. The left fist hangs just ahead of the left knee, so a trot's opposite
		-- swing drove the knee through it. The knee folds back against the thigh and the foot turns back level.
		link("L_UpperArm", "LegHL", 0.5), link("L_UpperArm", "Slam", -1), link("L_Forearm", "LegHL", 0.2),
		link("R_UpperArm", "LegHR", 0.5), link("R_UpperArm", "Slam", 1), link("R_Forearm", "LegHR", 0.2),
		link("L_Thigh", "LegHL", 0.7), link("L_Shin", "LegHL", -0.5), link("L_Foot", "LegHL", -0.2),
		link("R_Thigh", "LegHR", 0.7), link("R_Shin", "LegHR", -0.5), link("R_Foot", "LegHR", -0.2),
		-- the arms spread out to the sides for the stomp and the ritual (left arm outward is a negative roll); the
		-- fingers close on the grab
		link("L_Fingers", "Jaw", -1), link("R_Fingers", "Jaw", -1),
		link("Neck", "Neck", 0.5), link("Head", "Neck", 0.5),
		link("Spine2", "Mane", 0.4), link("Chest", "Mane", 0.4), link("Column", "Mane", 0.6),
	})
end

local function sorceress(): { Link }
	return table.freeze({
		link("Neck", "Neck", 0.25), link("Head", "Neck", 0.25),
		link("Spine2", "Mane", 0.24),
		-- A negative pitch weight lifts the left arm forward while the neck dips into a cast.
		link("L_UpperArm", "Neck", -0.85), link("L_Forearm", "Neck", -0.55),
		link("L_UpperArm", "Slam", -0.4), link("R_UpperArm", "Slam", 0.3),
	})
end

Bones.Maps = table.freeze({
	AsuraBoss_VenerableBaize_P1 = quadruped(),
	AsuraBoss_VenerableBaize_P2 = quadruped(),
	-- the Slumbering Titan's 28-bone biped (tools/blender/boss_import/rig_colossus.py, fit_colossus.py)
	AsuraBoss_SlumberingTitan_P1 = colossus(),
	AsuraBoss_AzureWyrm_P1 = dragon(),
	AsuraBoss_SovereignWu_P1 = sorceress(),
	AsuraBoss_SovereignWu_P2 = sorceress(),
} :: { [string]: { Link } })

-- Pure: the Transform that turns a bone by (pitch, yaw, roll) about the root's axes while its joint stays put. `rest` is the
-- bone's rest frame in the root's space (only its rotation is used).
function Bones.transform(rest: CFrame, pitch: number, yaw: number, roll: number): CFrame
	local r = rest.Rotation
	return r:Inverse() * CFrame.Angles(pitch, yaw, roll) * r
end

return Bones
