--!strict
-- BellPull foot-plant fix, a Studio tool (8 Dec 2026), not game code.
-- The uploaded clip lifts the hips 0.15 studs as anticipation, then drops them about 0.9. Its knees are straight at the
-- first keyframe and bend enough for only about 0.45 of the drop, so the feet float during the lift and sink during the drop.
-- run() reads the uploaded clip and re-solves each leg with two-bone IK, so both feet stay where they stand at the first
-- keyframe (never below their rest height). It writes rotation-only hip, knee and ankle poses.
--   Lift: where a straight leg cannot reach the planted foot, the heel rises about the toe edge, only as far as the leg
--   needs (up on the toes, as a body rises to pull). The toe edge stays planted.
--   Drop: if keeping the authored drop would bend a knee past maxKneeDeg, one scale shrinks the root's downward travel in
--   every keyframe. The lift is kept as authored, and the keyframe timing and easing are unchanged.
-- The default R15 rig built by CreateHumanoidModelFromDescription joins its parts with AnimationConstraints, not Motor6Ds;
-- rigFromModel reads either (an AnimationConstraint's Attachment0/Attachment1 CFrames act as C0/C1).
-- Usage through execute_luau: install as a ModuleScript, then require(clone).run({ mode = "probe" })
--   mode "probe": report toe sink and slide and heel height per keyframe against the first keyframe's feet.
--   mode "fix": build ServerStorage.BellPull_FootFix from a clone, verify it, and report the scale and errors.
--   mode "publish" (opts.confirm = true): upload ServerStorage.BellPull_FootFix and read the new id back.

local M = {}

M.SIDES = { "Left", "Right" }
-- The live clip: the fix published on 8 Dec 2026. The STYL original it was solved from is rbxassetid://127499684881582.
M.CLIP_ID = "rbxassetid://107456328220854"
M.JOINT_POSE = { Root = "LowerTorso", Hip = "UpperLeg", Knee = "LowerLeg", Ankle = "Foot" }
-- Each joint and the part it moves (its Part1, or its Attachment1's parent).
M.JOINT_CHILD = {
	Root = "LowerTorso",
	LeftHip = "LeftUpperLeg",
	LeftKnee = "LeftLowerLeg",
	LeftAnkle = "LeftFoot",
	RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg",
	RightAnkle = "RightFoot",
}
M.JOINTS = { "Root", "LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle" }

local function rotationOnly(cf: CFrame): CFrame
	return CFrame.new(-cf.Position) * cf
end
M.rotationOnly = rotationOnly

-- The sole's front and back edge centres in a foot's own space. Parts face -Z, so the toe edge is at -Z.
function M.footEdges(size: Vector3): any
	return { toe = Vector3.new(0, -size.Y / 2, -size.Z / 2), heel = Vector3.new(0, -size.Y / 2, size.Z / 2) }
end

-- rig: { Root = { C0, C1 }, LeftHip = ..., LeftKnee = ..., LeftAnkle = ..., RightHip = ..., ..., Feet = { Left = edges, Right = edges } }.
function M.rigFromModel(model: Instance): any
	local rig: any = { Feet = {} }
	for _, name in M.JOINTS do
		local joint = model:FindFirstChild(name, true) :: any
		assert(joint, "rig has no joint " .. name)
		local child
		if joint:IsA("Motor6D") then
			rig[name] = { C0 = joint.C0, C1 = joint.C1 }
			child = joint.Part1
		else
			assert(joint:IsA("AnimationConstraint"), "joint " .. name .. " is a " .. joint.ClassName)
			assert(joint.Attachment0 and joint.Attachment1, "joint " .. name .. " lacks an attachment")
			rig[name] = { C0 = joint.Attachment0.CFrame, C1 = joint.Attachment1.CFrame }
			child = joint.Attachment1.Parent
		end
		assert(child and child.Name == M.JOINT_CHILD[name], "joint " .. name .. " moves " .. tostring(child and child.Name))
	end
	for _, side in M.SIDES do
		local foot = model:FindFirstChild(side .. "Foot") :: any
		assert(foot and foot:IsA("BasePart"), "rig has no part " .. side .. "Foot")
		rig.Feet[side] = M.footEdges(foot.Size)
	end
	return rig
end

function M.lowerTorso(rig: any, rootT: CFrame): CFrame
	return rig.Root.C0 * rootT * rig.Root.C1:Inverse()
end

function M.footWorld(rig: any, side: string, lt: CFrame, hipT: CFrame, kneeT: CFrame, ankleT: CFrame): CFrame
	local hip, knee, ankle = rig[side .. "Hip"], rig[side .. "Knee"], rig[side .. "Ankle"]
	local ul = lt * hip.C0 * hipT * hip.C1:Inverse()
	local ll = ul * knee.C0 * kneeT * knee.C1:Inverse()
	return ll * ankle.C0 * ankleT * ankle.C1:Inverse()
end

-- World toe and heel edge centres of a foot placed at `foot`.
function M.footPoints(rig: any, side: string, foot: CFrame): (Vector3, Vector3)
	local edges = rig.Feet[side]
	return foot * edges.toe, foot * edges.heel
end

-- The planted foot turned heel-up by theta radians about its toe edge (the foot's own X axis through the toe).
function M.heelUp(rig: any, side: string, planted: CFrame, theta: number): CFrame
	local toe = rig.Feet[side].toe
	return planted * CFrame.new(toe) * CFrame.Angles(-theta, 0, 0) * CFrame.new(-toe)
end

-- Two-bone IK for one leg. The knee is a hinge about its joint's X axis, bent so the shin swings back (+Z).
-- The hip keeps the authored rotation and takes the smallest extra swing that puts the ankle on target.
-- Returns hipT, kneeT, ankleT (all rotation only), the knee angle in radians, and how far short the leg fell.
function M.solveLeg(rig: any, side: string, lt: CFrame, footTarget: CFrame, hipAuth: CFrame)
	local hip, knee, ankle = rig[side .. "Hip"], rig[side .. "Knee"], rig[side .. "Ankle"]
	local socket = lt * hip.C0
	local t = socket:PointToObjectSpace((footTarget * ankle.C1).Position)
	local d = t.Magnitude
	local w = knee.C1:PointToObjectSpace(ankle.C0.Position)
	local base = hip.C1:Inverse() * knee.C0
	local function q(phi: number): Vector3
		return base * (CFrame.Angles(phi, 0, 0) * w)
	end
	local zPlus = (knee.C0 * (CFrame.Angles(0.5, 0, 0) * w)).Z
	local zMinus = (knee.C0 * (CFrame.Angles(-0.5, 0, 0) * w)).Z
	local s = if zPlus > zMinus then 1 else -1
	local uStar, reach = 0, -math.huge
	for i = 0, 200 do
		local u = -0.5 + i * 0.005
		local m = q(s * u).Magnitude
		if m > reach then
			uStar, reach = u, m
		end
	end
	local u, short = uStar, 0
	if d >= reach then
		short = d - reach
	else
		local lo, hi = uStar, 2.6
		for _ = 1, 60 do
			local mid = (lo + hi) / 2
			if q(s * mid).Magnitude > d then
				lo = mid
			else
				hi = mid
			end
		end
		u = (lo + hi) / 2
	end
	local phi = s * u
	local kneeT = CFrame.Angles(phi, 0, 0)
	local hipRot = rotationOnly(hipAuth)
	local qa = hipRot * q(phi)
	local axis = qa:Cross(t)
	local angle = math.atan2(axis.Magnitude, qa:Dot(t))
	local hipT = if axis.Magnitude > 1e-9 and math.abs(angle) > 1e-9
		then CFrame.fromAxisAngle(axis.Unit, angle) * hipRot
		else hipRot
	local ul = socket * hipT * hip.C1:Inverse()
	local ll = ul * knee.C0 * kneeT * knee.C1:Inverse()
	local ankleT = rotationOnly(ankle.C0:Inverse() * ll:Inverse() * footTarget * ankle.C1)
	return hipT, kneeT, ankleT, phi, short
end

-- solveLeg on a planted foot. Where the leg falls short, the heel rises about the toe edge by the smallest angle
-- (at most maxHeel) that lets the leg reach. Returns solveLeg's five values, the heel angle and the foot's target.
function M.solvePlanted(rig: any, side: string, lt: CFrame, planted: CFrame, hipAuth: CFrame, maxHeel: number)
	local hipT, kneeT, ankleT, phi, short = M.solveLeg(rig, side, lt, planted, hipAuth)
	if short <= 1e-6 then
		return hipT, kneeT, ankleT, phi, short, 0, planted
	end
	local function shortAt(theta: number): number
		local _, _, _, _, s = M.solveLeg(rig, side, lt, M.heelUp(rig, side, planted, theta), hipAuth)
		return s
	end
	local theta = maxHeel
	if shortAt(maxHeel) <= 1e-6 then
		local lo, hi = 0, maxHeel
		for _ = 1, 50 do
			local mid = (lo + hi) / 2
			if shortAt(mid) > 1e-6 then
				lo = mid
			else
				hi = mid
			end
		end
		theta = hi
	end
	local target = M.heelUp(rig, side, planted, theta)
	local h, k, a, p, s = M.solveLeg(rig, side, lt, target, hipAuth)
	return h, k, a, p, s, theta, target
end

-- Shrinks only the root's downward travel; the anticipation lift stays as authored.
local function scaledRoot(rootT: CFrame, k: number): CFrame
	local p = rootT.Position
	return CFrame.new(p.X, if p.Y < 0 then p.Y * k else p.Y, p.Z) * rotationOnly(rootT)
end
M.scaledRoot = scaledRoot

-- frames: array sorted by time of { time = number, root = CFrame, LeftHip = CFrame, LeftKnee = CFrame,
-- LeftAnkle = CFrame, RightHip = ..., ... } holding each joint's Transform at that keyframe.
-- Returns the fixed frames (same shape), the drop scale k, stats and the planted foot targets.
function M.plan(rig: any, frames: { any }, opts: any?)
	local maxKnee = math.rad((opts and opts.maxKneeDeg) or 100)
	local maxHeel = math.rad((opts and opts.maxHeelDeg) or 40)
	local restLt = M.lowerTorso(rig, CFrame.identity)
	local targets = {}
	local f0 = frames[1]
	for _, side in M.SIDES do
		local foot0 =
			M.footWorld(rig, side, M.lowerTorso(rig, f0.root), f0[side .. "Hip"], f0[side .. "Knee"], f0[side .. "Ankle"])
		local rest = M.footWorld(rig, side, restLt, CFrame.identity, CFrame.identity, CFrame.identity)
		local lift = math.max(0, rest.Position.Y - foot0.Position.Y)
		targets[side] = CFrame.new(0, lift, 0) * foot0
	end
	-- The heel raise only acts where a leg is straight and short, so the knee cap depends on the drop alone.
	local function worstBend(k: number): number
		local worst = 0
		for _, f in frames do
			local lt = M.lowerTorso(rig, scaledRoot(f.root, k))
			for _, side in M.SIDES do
				local _, _, _, phi = M.solveLeg(rig, side, lt, targets[side], f[side .. "Hip"])
				worst = math.max(worst, math.abs(phi))
			end
		end
		return worst
	end
	local k = 1
	if worstBend(1) > maxKnee then
		local lo, hi = 0, 1
		for _ = 1, 30 do
			local mid = (lo + hi) / 2
			if worstBend(mid) > maxKnee then
				hi = mid
			else
				lo = mid
			end
		end
		k = lo
	end
	local planted = {}
	for _, side in M.SIDES do
		local toe, heel = M.footPoints(rig, side, targets[side])
		planted[side] = { toe = toe, heel = heel }
	end
	local out = {}
	local stats = {
		scale = k,
		maxKneeDeg = 0,
		maxShort = 0,
		maxHeelDeg = 0,
		maxToeSink = 0,
		maxToeSlide = 0,
		minHeelLift = math.huge,
		maxFit = 0,
	}
	for i, f in frames do
		local g = table.clone(f)
		g.root = scaledRoot(f.root, k)
		local lt = M.lowerTorso(rig, g.root)
		for _, side in M.SIDES do
			local hipT, kneeT, ankleT, phi, short, theta, target =
				M.solvePlanted(rig, side, lt, targets[side], f[side .. "Hip"], maxHeel)
			g[side .. "Hip"], g[side .. "Knee"], g[side .. "Ankle"] = hipT, kneeT, ankleT
			stats.maxKneeDeg = math.max(stats.maxKneeDeg, math.deg(math.abs(phi)))
			stats.maxShort = math.max(stats.maxShort, short)
			stats.maxHeelDeg = math.max(stats.maxHeelDeg, math.deg(theta))
			local foot = M.footWorld(rig, side, lt, hipT, kneeT, ankleT)
			stats.maxFit = math.max(stats.maxFit, (foot.Position - target.Position).Magnitude)
			local toe, heel = M.footPoints(rig, side, foot)
			local e = toe - planted[side].toe
			stats.maxToeSink = math.max(stats.maxToeSink, math.abs(e.Y))
			stats.maxToeSlide = math.max(stats.maxToeSlide, Vector3.new(e.X, 0, e.Z).Magnitude)
			stats.minHeelLift = math.min(stats.minHeelLift, heel.Y - planted[side].heel.Y)
		end
		out[i] = g
	end
	return out, k, stats, targets
end

-- Per keyframe, against the first keyframe's feet: each toe edge's height change (Sink, negative = below) and
-- horizontal drift (Slide), and each heel edge's height change (Heel, positive = raised, negative = below).
function M.measure(rig: any, frames: { any }): { any }
	local f0 = frames[1]
	local rows = {}
	local ref = {}
	for _, side in M.SIDES do
		local foot0 =
			M.footWorld(rig, side, M.lowerTorso(rig, f0.root), f0[side .. "Hip"], f0[side .. "Knee"], f0[side .. "Ankle"])
		local toe, heel = M.footPoints(rig, side, foot0)
		ref[side] = { toe = toe, heel = heel }
	end
	for _, f in frames do
		local lt = M.lowerTorso(rig, f.root)
		local row = { time = f.time, rootY = f.root.Position.Y }
		for _, side in M.SIDES do
			local foot = M.footWorld(rig, side, lt, f[side .. "Hip"], f[side .. "Knee"], f[side .. "Ankle"])
			local toe, heel = M.footPoints(rig, side, foot)
			local e = toe - ref[side].toe
			row[side .. "Sink"] = e.Y
			row[side .. "Slide"] = Vector3.new(e.X, 0, e.Z).Magnitude
			row[side .. "Heel"] = heel.Y - ref[side].heel.Y
		end
		table.insert(rows, row)
	end
	return rows
end

-- The worst toe sink and slide and the lowest and highest heel over all rows.
function M.extremes(rows: { any }): any
	local x = { sink = 0, slide = 0, heelLow = 0, heelHigh = 0 }
	for _, r in rows do
		for _, side in M.SIDES do
			x.sink = math.max(x.sink, math.abs(r[side .. "Sink"]))
			x.slide = math.max(x.slide, r[side .. "Slide"])
			x.heelLow = math.min(x.heelLow, r[side .. "Heel"])
			x.heelHigh = math.max(x.heelHigh, r[side .. "Heel"])
		end
	end
	return x
end

---------------------------------------------------------------------------------------------------
-- Studio side
---------------------------------------------------------------------------------------------------

local function readRig(): any
	local Players = game:GetService("Players")
	local model = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	local ok, rig = pcall(M.rigFromModel, model)
	model:Destroy()
	assert(ok, rig)
	return rig
end
M.readRig = readRig

local function poseFor(keyframe: Keyframe, name: string): Pose?
	for _, d in keyframe:GetDescendants() do
		if d:IsA("Pose") and d.Name == name then
			return d
		end
	end
	return nil
end

local function jointPoseName(joint: string, side: string?): string
	if joint == "Root" then
		return "LowerTorso"
	end
	return (side :: string) .. M.JOINT_POSE[joint]
end

local LEG_JOINTS = { "Hip", "Knee", "Ankle" }

-- Effective transforms per keyframe. A joint with no pose at a keyframe holds its last keyed value; the count is reported.
local function readFrames(seq: KeyframeSequence): ({ any }, { Keyframe }, number)
	local keyframes = {}
	for _, k in seq:GetChildren() do
		if k:IsA("Keyframe") then
			table.insert(keyframes, k)
		end
	end
	table.sort(keyframes, function(a, b)
		return a.Time < b.Time
	end)
	local frames, last, missing = {}, {}, 0
	for i, kf in keyframes do
		local f = { time = kf.Time }
		local function read(key: string, poseName: string)
			local pose = poseFor(kf, poseName)
			if pose then
				last[key] = pose.CFrame
			else
				missing += 1
			end
			f[key] = last[key] or CFrame.identity
		end
		read("root", "LowerTorso")
		for _, side in M.SIDES do
			for _, joint in LEG_JOINTS do
				read(side .. joint, jointPoseName(joint, side))
			end
		end
		frames[i] = f
	end
	return frames, keyframes, missing
end
M.readFrames = readFrames

-- Write a frame's root and leg transforms into a keyframe, creating any pose the chain lacks.
local function writeFrame(kf: Keyframe, f: any)
	local function ensure(parent: Instance, name: string): Pose
		local existing = parent:FindFirstChild(name)
		if existing and existing:IsA("Pose") then
			return existing
		end
		local pose = Instance.new("Pose")
		pose.Name = name
		pose.Weight = 1
		pose.Parent = parent
		return pose
	end
	local hrp = ensure(kf, "HumanoidRootPart")
	local lower = ensure(hrp, "LowerTorso")
	lower.CFrame = f.root
	for _, side in M.SIDES do
		local upper = ensure(lower, side .. "UpperLeg")
		upper.CFrame = f[side .. "Hip"]
		local shin = ensure(upper, side .. "LowerLeg")
		shin.CFrame = f[side .. "Knee"]
		local foot = ensure(shin, side .. "Foot")
		foot.CFrame = f[side .. "Ankle"]
	end
end

local function fmt(rows: { any }): string
	local lines = { "time  rootY   Ltoe    Lslide Lheel   Rtoe    Rslide Rheel" }
	for _, r in rows do
		table.insert(
			lines,
			string.format(
				"%.3f %+.3f %+.3f %.3f %+.3f %+.3f %.3f %+.3f",
				r.time,
				r.rootY,
				r.LeftSink,
				r.LeftSlide,
				r.LeftHeel,
				r.RightSink,
				r.RightSlide,
				r.RightHeel
			)
		)
	end
	return table.concat(lines, "\n")
end

local function worst(rows: { any }): string
	local x = M.extremes(rows)
	return string.format(
		"toe sink %.3f, toe slide %.3f, heel lowest %+.3f, heel highest %+.3f",
		x.sink,
		x.slide,
		x.heelLow,
		x.heelHigh
	)
end

function M.run(opts: any): string
	local mode = opts.mode or "probe"
	local ServerStorage = game:GetService("ServerStorage")
	if mode == "publish" then
		assert(opts.confirm == true, "publish needs opts.confirm = true")
		local seq = ServerStorage:FindFirstChild("BellPull_FootFix") :: KeyframeSequence?
		assert(seq and seq:IsA("KeyframeSequence"), "run mode fix first")
		local AssetService = game:GetService("AssetService")
		local ok, result, id = pcall(function()
			return AssetService:CreateAssetAsync(
				seq,
				Enum.AssetType.Animation,
				{ Name = "BellPull", Description = "Asura's Path bell pull, feet planted (8 Dec 2026)" }
			)
		end)
		assert(ok, "CreateAssetAsync failed: " .. tostring(result))
		assert(result == Enum.CreateAssetResult.Success, "CreateAssetAsync returned " .. tostring(result))
		local back = game:GetService("KeyframeSequenceProvider"):GetKeyframeSequenceAsync("rbxassetid://" .. tostring(id))
		return string.format("published rbxassetid://%s, read back %d keyframes", tostring(id), #back:GetChildren())
	end
	local rig = readRig()
	local source = game:GetService("KeyframeSequenceProvider"):GetKeyframeSequenceAsync(opts.clipId or M.CLIP_ID)
	local frames, _, missing = readFrames(source)
	local before = M.measure(rig, frames)
	local report = {
		string.format("%d keyframes, %d missing root or leg poses held from the last key", #frames, missing),
		"before: " .. worst(before),
	}
	if mode == "probe" then
		table.insert(report, fmt(before))
		return table.concat(report, "\n")
	end
	assert(mode == "fix", "unknown mode " .. tostring(mode))
	local fixed, k, stats = M.plan(rig, frames, opts)
	local seq = source:Clone()
	seq.Name = "BellPull_FootFix"
	local _, keyframes = readFrames(seq)
	for i, kf in keyframes do
		writeFrame(kf, fixed[i])
	end
	local check = M.measure(rig, (readFrames(seq)))
	local x = M.extremes(check)
	local limb = 0
	for _, d in seq:GetDescendants() do
		if d:IsA("Pose") and d.Name ~= "HumanoidRootPart" and d.Name ~= "LowerTorso" then
			limb = math.max(limb, d.CFrame.Position.Magnitude)
		end
	end
	assert(stats.maxShort < 1e-3, string.format("a leg falls %.4f short even with the heel up %.1f deg", stats.maxShort, stats.maxHeelDeg))
	assert(x.sink < 0.01 and x.slide < 0.01 and x.heelLow > -0.01, "feet still move: " .. worst(check))
	assert(limb < 1e-4, string.format("a limb pose translates %.5f studs", limb))
	local old = ServerStorage:FindFirstChild("BellPull_FootFix")
	if old then
		old:Destroy()
	end
	seq.Parent = ServerStorage
	table.insert(
		report,
		string.format(
			"fixed: drop scale %.3f, deepest knee %.1f deg, heel up to %.1f deg, leg short by %.4f, foot fit %.4f, limb translation %.6f",
			k,
			stats.maxKneeDeg,
			stats.maxHeelDeg,
			stats.maxShort,
			stats.maxFit,
			limb
		)
	)
	table.insert(report, "after: " .. worst(check))
	table.insert(report, fmt(check))
	return table.concat(report, "\n")
end

return M
