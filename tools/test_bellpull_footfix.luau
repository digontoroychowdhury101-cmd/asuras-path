--!nonstrict
-- BellPull foot-plant fix (tools/qa/BellPullFootFix.luau) on Lune's datatypes through tools/roblox_shim.luau. It checks the tool's
-- arithmetic on emulated rigs and on a synthetic clip shaped like the uploaded bell pull. It does not check the uploaded clip or a
-- Studio view. (8 Dec 2026) The first Studio run stopped at "default R15 rig has no Motor6D Root", because the rig that
-- CreateHumanoidModelFromDescription builds joins its parts with AnimationConstraints. Once those were read, the plan still left
-- the feet floating while the hips rose 0.15 above the first keyframe, where the knees are already straight. The fix lifts the
-- heel about the toe edge for that rise.
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Fix = Scene.load("tools/qa/BellPullFootFix.luau", {})
local V3, CF, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a: number, b: number, tol: number?): boolean
	return math.abs(a - b) <= (tol or 1e-6)
end

-- The default R15 rig's leg joints as Studio read them on 8 Dec: parent part, moved part, C0 and C1 offsets (rotations identity).
local JOINTS = {
	Root = { "HumanoidRootPart", "LowerTorso", V3.new(0, -1, 0), V3.new(0, -0.2, 0) },
	LeftHip = { "LowerTorso", "LeftUpperLeg", V3.new(-0.498, -0.2, 0), V3.new(0, 0.471, 0) },
	RightHip = { "LowerTorso", "RightUpperLeg", V3.new(0.498, -0.2, 0), V3.new(0, 0.471, 0) },
	LeftKnee = { "LeftUpperLeg", "LeftLowerLeg", V3.new(0, -0.449, 0), V3.new(0, 0.413, 0) },
	RightKnee = { "RightUpperLeg", "RightLowerLeg", V3.new(0, -0.449, 0), V3.new(0, 0.413, 0) },
	LeftAnkle = { "LeftLowerLeg", "LeftFoot", V3.new(0, -0.596, 0), V3.new(0, 0.106, 0) },
	RightAnkle = { "RightLowerLeg", "RightFoot", V3.new(0, -0.596, 0), V3.new(0, 0.106, 0) },
}

-- An emulated rig joined by AnimationConstraints (as CreateHumanoidModelFromDescription builds it) or by Motor6Ds.
-- `swap` wires that joint backwards (its parts exchanged), which the reader must refuse.
local function model(kind: string, swap: string?)
	local actor = Scene.rig("BellPuller")
	for name, j in JOINTS do
		local p0, p1 = actor:FindFirstChild(j[1]), actor:FindFirstChild(j[2])
		if name == swap then
			p0, p1 = p1, p0
		end
		if kind == "Motor6D" then
			local m = Instance.new("Motor6D")
			m.Name, m.Part0, m.Part1, m.C0, m.C1 = name, p0, p1, CF.new(j[3]), CF.new(j[4])
			m.Parent = p1
		else
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Name, a1.Name = name .. "RigAttachment", name .. "RigAttachment"
			a0.CFrame, a0.Parent = CF.new(j[3]), p0
			a1.CFrame, a1.Parent = CF.new(j[4]), p1
			local c = Instance.new("AnimationConstraint")
			c.Name, c.Attachment0, c.Attachment1 = name, a0, a1
			c.Parent = p1
		end
	end
	return actor
end

-- 1. Reading the rig, either joint type.
local rig = Fix.rigFromModel(model("AnimationConstraint"))
local rigM = Fix.rigFromModel(model("Motor6D"))
for name, j in JOINTS do
	check(name .. " C0 and C1 read from its AnimationConstraint",
		(rig[name].C0.Position - j[3]).Magnitude < 1e-9 and (rig[name].C1.Position - j[4]).Magnitude < 1e-9)
	check(name .. " reads the same from a Motor6D",
		(rigM[name].C0.Position - j[3]).Magnitude < 1e-9 and (rigM[name].C1.Position - j[4]).Magnitude < 1e-9)
end
check("toe edge at the sole's front (-Z)", (rig.Feet.Left.toe - V3.new(0, -0.15, -0.5)).Magnitude < 1e-9)
check("heel edge at the sole's back (+Z)", (rig.Feet.Right.heel - V3.new(0, -0.15, 0.5)).Magnitude < 1e-9)
check("a knee wired to the wrong part is refused", not pcall(Fix.rigFromModel, model("AnimationConstraint", "LeftKnee")))
check("a backwards Motor6D is refused too", not pcall(Fix.rigFromModel, model("Motor6D", "RightAnkle")))

-- 2. A clip shaped like the uploaded one: straight legs at the first key, a 0.15 anticipation lift, a 0.9 drop with a lean.
local KEYS = {
	{ 0.000, 0, 0, 0 },
	{ 0.050, 0.08, 0, 0 },
	{ 0.100, 0.15, 0, 0 },
	{ 0.150, 0.10, 0, 0 },
	{ 0.200, 0.02, 0, 0 },
	{ 0.300, -0.90, 0, 0 },
	{ 0.450, -0.85, -0.04, -0.15 },
	{ 0.833, -0.80, 0, -0.1 },
	{ 1.100, -0.30, 0, 0 },
	{ 1.400, 0, 0, 0 },
}
local frames = {}
for i, key in KEYS do
	local f = { time = key[1], root = CF.new(0, key[2], key[3]) * CF.Angles(key[4], 0, 0) }
	for _, side in Fix.SIDES do
		f[side .. "Hip"], f[side .. "Knee"], f[side .. "Ankle"] = CF.identity, CF.identity, CF.identity
	end
	frames[i] = f
end
local function at(rows, t)
	for _, r in rows do
		if near(r.time, t) then
			return r
		end
	end
	error("no row at " .. t)
end

local before = Fix.measure(rig, frames)
check("as authored, the lift floats the toes", at(before, 0.1).LeftSink > 0.1)
check("as authored, the drop sinks the toes", at(before, 0.3).LeftSink < -0.5)

-- 3. The plan.
local fixed, k, stats = Fix.plan(rig, frames, { maxKneeDeg = 100 })
check("the knee cap scales the drop", k > 0.5 and k < 1)
check("no knee bends past 100 degrees", stats.maxKneeDeg <= 100 + 1e-3)
check("every leg reaches its planted foot", stats.maxShort < 1e-3)
check("the heel rises for the lift, under 40 degrees", stats.maxHeelDeg > 5 and stats.maxHeelDeg < 40)
check("each foot sits on its target", stats.maxFit < 1e-6)
check("the anticipation lift is kept as authored", near(fixed[3].root.Position.Y, 0.15))
check("the drop is scaled by k", near(fixed[6].root.Position.Y, -0.9 * k))
check("root travel across the ground is kept", near(fixed[7].root.Position.Z, -0.04))
local _, tilt = (Fix.rotationOnly(fixed[7].root):Inverse() * Fix.rotationOnly(frames[7].root)):ToAxisAngle()
check("the root's lean is kept", math.abs(tilt) < 1e-9)
local limb = 0
for _, f in fixed do
	for _, side in Fix.SIDES do
		for _, joint in { "Hip", "Knee", "Ankle" } do
			limb = math.max(limb, f[side .. joint].Position.Magnitude)
		end
	end
end
check("limb poses only rotate (no translation)", limb < 1e-9)

-- 4. The result, measured on its own.
local after = Fix.measure(rig, fixed)
local x = Fix.extremes(after)
check("toe edges stay planted (no sink)", x.sink < 0.01)
check("toe edges stay planted (no slide)", x.slide < 0.01)
check("heels never go below the ground", x.heelLow > -0.01)
check("both heels rise at the top of the lift", at(after, 0.1).LeftHeel > 0.05 and at(after, 0.1).RightHeel > 0.05)
check("feet are flat again through the drop",
	math.abs(at(after, 0.3).LeftHeel) < 0.01 and math.abs(at(after, 0.833).RightHeel) < 0.01)
check("feet are flat at the first keyframe", at(after, 0).LeftHeel == 0 and at(after, 0).RightHeel == 0)

-- 5. Knees bend forward, as human knees do.
local lt = Fix.lowerTorso(rig, fixed[6].root)
local hip, knee = rig.LeftHip, rig.LeftKnee
local kneeAt = (lt * hip.C0 * fixed[6].LeftHip * hip.C1:Inverse() * knee.C0).Position
check("the knee comes forward (-Z) in the drop", kneeAt.Z < -0.1)

-- 6. Without the heel raise, the lift leaves the legs short (the 8 Dec failure).
local _, _, flat = Fix.plan(rig, frames, { maxKneeDeg = 100, maxHeelDeg = 0 })
check("without the heel raise the lift leaves a leg short", flat.maxShort > 0.1)

print(string.format("bellpull footfix: %d passed, %d failed (emulated rig and clip: drop scale %.3f, knee %.1f deg, heel %.1f deg)",
	passed, failed, k, stats.maxKneeDeg, stats.maxHeelDeg))
if failed > 0 then error("bellpull footfix regression failed") end
