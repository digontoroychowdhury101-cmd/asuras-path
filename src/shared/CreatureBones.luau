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
		-- heavier than Baize's so the long neck reads on a 55-stud body (creator 5 Dec 2026: "barely anything moves")
		link("Neck1", "Neck", 0.45), link("Neck2", "Neck", 0.45), link("Neck3", "Neck", 0.45), link("Head", "Neck", 0.45),
		link("Jaw", "Jaw", -1),
		-- the Wyrm's spine is Spine1..3 (Spine3 is the chest the wings hang from); Spine1 heaves with the wing beat
		link("Spine1", "Hover", 1), link("Spine2", "Mane", 0.4), link("Spine3", "Mane", 0.4),
		link("L_Wing1", "WingL", 1), link("L_Wing3", "WingTipL", 1),
		link("R_Wing1", "WingR", 1), link("R_Wing3", "WingTipR", 1),
	}
	-- nine tail bones: 4 degrees at the root growing to 12 at the tip, each 0.6 rad behind the last (PLACIDUSAX_STUDY.md 6.5)
	for k = 1, 9 do table.insert(list, link("Tail" .. k, "Tail" .. k, 0.35)) end
	return table.freeze(list)
end

local function colossus(): { Link }
	-- Checked pose by pose for phasing by tools/blender/boss_import/phase_check.py, which holds a copy of this table.
	return table.freeze({
		-- a pace: each arm swings with its own leg. The left fist hangs just ahead of the left knee, so a trot's opposite
		-- swing drove the knee through it. The knee folds back a little against the thigh (-0.1: the foot then stands as
		-- high at the front of a stance as at the back, so the planted foot stays level) and the foot turns back level.
		link("L_UpperArm", "LegHL", 0.5), link("L_UpperArm", "Slam", -1), link("L_Forearm", "LegHL", 0.2),
		link("R_UpperArm", "LegHR", 0.5), link("R_UpperArm", "Slam", 1), link("R_Forearm", "LegHR", 0.2),
		link("L_Thigh", "LegHL", 0.7), link("L_Shin", "LegHL", -0.1), link("L_Foot", "LegHL", -0.6),
		link("R_Thigh", "LegHR", 0.7), link("R_Shin", "LegHR", -0.1), link("R_Foot", "LegHR", -0.6),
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

-- A planted-foot gait for a map whose legs would otherwise skate (creator, 5 Dec 2026: feet planted in a pose must not
-- slide). Reach: scale-1 studs the foot travels per radian of leg-role pitch at weight 1, from the rig's leg. MinSpeed: the
-- scale-1 ground speed that reaches a full stride; slower, the stride shrinks and the cadence holds. Lift: the knee flex
-- that raises the swinging foot; Flex lists each bone's leg role and weight (the knee folds back, the foot turns level).
-- Thigh and Shank: the hip-to-knee and knee-to-ankle drops (root Y, Z; scale-1 studs) with the thigh's and the shin's
-- summed weights, so footHeight can bob Hips (the one bone besides the root the rule lets move) by the planted foot.
-- Measured (opt-in per template): the stride's pace comes from how far the root actually travels, not from its replicated
-- velocity. Studio queue 22b (8 Dec 2026) saw the Titan's root reach a client in 1.8-stud steps about 7.5 times a second
-- with a velocity of 0, so a velocity-paced stride stood still while the body was carried along. Window: seconds of travel
-- averaged; Top: the gait's top speed (scale-1 studs a second), the cap; Jump: a single frame's move beyond this (scale-1
-- studs) is a teleport, not a step, and starts the window afresh.
export type Measure = { Window: number, Top: number, Jump: number }
export type Gait = { Reach: number, MinSpeed: number, Lift: number, Flex: { [string]: { Role: string, Weight: number } },
	Hips: string, Thigh: { number }, Shank: { number }, Measured: Measure? }

Bones.Swing = math.rad(28) -- CreatureMotion's leg swing at stride 1
Bones.LegPhase = table.freeze({ LegFL = 0, LegHR = 0, LegFR = math.pi, LegHL = math.pi } :: { [string]: number })

Bones.Gaits = table.freeze({
	-- Titan leg (tools/blender/boss_import/titan_landmarks.json, glTF y up and +z forward, 3.2 studs per unit at scale 1):
	-- hip to knee drops 0.96 studs and leans 0.384 forward, knee to ankle drops 0.96 and leans 0.448 back. The colossus
	-- weights turn the thigh 0.7 and the shin 0.7 - 0.1, so the foot moves 0.96 x 0.7 + 0.96 x 0.6 = 1.248 studs per radian
	-- at the joint, 1.224 over a full sweep; 1.24 is used. The foot weight keeps the sole level, so the ball adds nothing.
	AsuraBoss_SlumberingTitan_P1 = table.freeze({
		Reach = 1.24, MinSpeed = 1, Lift = math.rad(30), Hips = "Hips",
		-- 0.4 s spans three of 22b's root steps. Top 12 is above his chase (WalkSpeed 35.3 at scale 3 is 11.8, Studio 22d).
		-- Jump 10: 22d's client saw 2.2 root updates a second, so a chase step reached about 16 studs (5.3 at scale 1);
		-- the old cut of 4 read those as teleports and dropped the stride to rest.
		Measured = table.freeze({ Window = 0.4, Top = 12, Jump = 10 }),
		Thigh = table.freeze({ -0.96, -0.384, 0.7 }), Shank = table.freeze({ -0.96, 0.448, 0.6 }),
		Flex = table.freeze({
			L_Shin = { Role = "LegHL", Weight = -1 }, L_Foot = { Role = "LegHL", Weight = 1 },
			R_Shin = { Role = "LegHR", Weight = -1 }, R_Foot = { Role = "LegHR", Weight = 1 },
		}),
	}),
} :: { [string]: Gait })

-- A winged creature's body heave aloft: BossBones lifts Hips (the one bone besides the root the rule lets move) on each
-- wing beat, from 0 up to 2 x Rise scale-1 studs, Lag radians behind the downstroke, fading in and out over about 0.4 s as
-- it takes off and lands. It only ever lifts, so a landing never sinks the feet (PLACIDUSAX_STUDY.md 6.2: +-1.8 studs at 55).
export type Hover = { Hips: string, Rise: number, Lag: number }
Bones.Hover = table.freeze({
	-- outputs/research/skarn-placidusax/STUDY.md rows 5-6: 0 to 5.2 studs at scale 5.8, peaking just after the wings
	-- bottom out (3 rad behind the stroke), not with them
	AsuraBoss_AzureWyrm_P1 = table.freeze({ Hips = "Hips", Rise = 0.45, Lag = 3.0 }),
} :: { [string]: Hover })

-- Pure: the hips' lift (scale-1 studs, up positive) at wing-beat phase `phase` (CreatureMotion.wyrmPhase) for a heave
-- `air` (0 grounded, 1 aloft). `beat` (0..1, default 1) is how much of the flapping runs: in the launch stroke and the
-- dive glide the body rides level at the middle of its rise.
function Bones.heave(hover: Hover, phase: number, air: number, beat: number?): number
	return hover.Rise * air * (1 + (beat or 1) * math.sin(phase - hover.Lag))
end

-- Pure: one leg's wave at phase u. Sweep falls linearly from 1 to -1 through the stance half, so the planted foot moves
-- back at a constant rate, and returns on a cosine through the swing half; lift is 0 in stance and peaks mid-swing.
function Bones.stance(u: number): (number, number)
	u %= 2 * math.pi
	if u < math.pi then return 1 - 2 * u / math.pi, 0 end
	return -math.cos(u - math.pi), math.sin(u - math.pi)
end

-- Pure: how far (scale-1 studs, up positive) a leg pitched by `pitch` at weight 1 lifts its foot above the bind pose.
function Bones.footHeight(gait: Gait, pitch: number): number
	local function drop(seg: { number }): number
		local a = seg[3] * pitch
		return seg[1] * math.cos(a) - seg[2] * math.sin(a) - seg[1]
	end
	return drop(gait.Thigh) + drop(gait.Shank)
end

-- Pure: the hips' drop (scale-1 studs, up positive; negate to apply) that keeps the planted foot on the ground at gait phase
-- `phase`: the leg in its stance half carries the body.
function Bones.plantedHeight(gait: Gait, phase: number, stride: number): number
	for _, role in { "LegHL", "LegHR" } do
		local u = (phase + Bones.LegPhase[role]) % (2 * math.pi)
		if u < math.pi then return Bones.footHeight(gait, Bones.Swing * stride * (Bones.stance(u))) end
	end
	return 0
end

-- Pure: the gait's phase rate (radians a second) and stride for a scale-1 ground speed. The planted foot then moves back
-- at Reach x Swing x stride x (2 / pi) x rate, which equals the speed.
function Bones.cadence(gait: Gait, speed: number): (number, number)
	local stride = math.clamp(speed / gait.MinSpeed, 0, 1)
	return math.pi * math.max(speed, gait.MinSpeed) / (2 * Bones.Swing * gait.Reach), stride
end

-- The root's recent positions for Bones.measure: { time, x, z } rows, oldest first.
export type Track = { { number } }

-- Updates `track`: the root's measured horizontal velocity (scale-1 studs a second; x and z) at time `t` and scale-1 position
-- (x, z), from its travel since the oldest row inside `measure.Window`, capped at `measure.Top`. A frame's step beyond
-- `measure.Jump` (a teleport) clears the track, so the stride does not race to cover it.
function Bones.measure(measure: Measure, track: Track, t: number, x: number, z: number): (number, number)
	local last = track[#track]
	if last and (t < last[1] or math.sqrt((x - last[2]) ^ 2 + (z - last[3]) ^ 2) > measure.Jump) then table.clear(track) end
	table.insert(track, { t, x, z })
	while #track > 2 and t - track[2][1] >= measure.Window do table.remove(track, 1) end
	local first = track[1]
	local span = t - first[1]
	if span <= 0 then return 0, 0 end
	local vx, vz = (x - first[2]) / span, (z - first[3]) / span
	local speed = math.sqrt(vx * vx + vz * vz)
	if speed > measure.Top then vx, vz = vx * measure.Top / speed, vz * measure.Top / speed end
	return vx, vz
end

-- Pure: the Transform that turns a bone by (pitch, yaw, roll) about the root's axes while its joint stays put. `rest` is the
-- bone's rest frame in the root's space (only its rotation is used).
function Bones.transform(rest: CFrame, pitch: number, yaw: number, roll: number): CFrame
	local r = rest.Rotation
	return r:Inverse() * CFrame.Angles(pitch, yaw, roll) * r
end

return Bones
