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

Bones.Maps = table.freeze({
	AsuraBoss_VenerableBaize_P2 = quadruped(),
} :: { [string]: { Link } })

-- Pure: the Transform that turns a bone by (pitch, yaw, roll) about the root's axes while its joint stays put. `rest` is the
-- bone's rest frame in the root's space (only its rotation is used).
function Bones.transform(rest: CFrame, pitch: number, yaw: number, roll: number): CFrame
	local r = rest.Rotation
	return r:Inverse() * CFrame.Angles(pitch, yaw, roll) * r
end

return Bones
