--!strict
-- BellPull foot-plant fix, a Studio tool (8 Dec 2026), not game code.
-- The uploaded clip drops the hips about 0.9 studs, but its knees bend enough for about 0.45, so the feet sink.
-- run() reads the uploaded clip and re-solves each leg with two-bone IK, so both feet stay where they stand at the
-- first keyframe (never below their rest height). It writes rotation-only hip, knee and ankle poses. If keeping the
-- authored drop would bend a knee past maxKneeDeg, one uniform scale shrinks the root's vertical travel in every
-- keyframe, which keeps the curve's timing and easing.
-- Usage through execute_luau: local M = (function() <this file> end)(); return M.run({ mode = "probe" })
--   mode "probe": report sink and slide per keyframe against the first keyframe's feet.
--   mode "fix": build ServerStorage.BellPull_FootFix from a clone, verify it, and report the scale and errors.
--   mode "publish" (opts.confirm = true): upload ServerStorage.BellPull_FootFix and read the new id back.

local M = {}

M.SIDES = { "Left", "Right" }
M.CLIP_ID = "rbxassetid://127499684881582"
M.JOINT_POSE = { Root = "LowerTorso", Hip = "UpperLeg", Knee = "LowerLeg", Ankle = "Foot" }

local function rotationOnly(cf: CFrame): CFrame
	return CFrame.new(-cf.Position) * cf
end
M.rotationOnly = rotationOnly

-- rig: { Root = { C0, C1 }, LeftHip = ..., LeftKnee = ..., LeftAnkle = ..., RightHip = ..., ... } as Motor6D C0/C1.
function M.lowerTorso(rig: any, rootT: CFrame): CFrame
	return rig.Root.C0 * rootT * rig.Root.C1:Inverse()
end

function M.footWorld(rig: any, side: string, lt: CFrame, hipT: CFrame, kneeT: CFrame, ankleT: CFrame): CFrame
	local hip, knee, ankle = rig[side .. "Hip"], rig[side .. "Knee"], rig[side .. "Ankle"]
	local ul = lt * hip.C0 * hipT * hip.C1:Inverse()
	local ll = ul * knee.C0 * kneeT * knee.C1:Inverse()
	return ll * ankle.C0 * ankleT * ankle.C1:Inverse()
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

local function scaledRoot(rootT: CFrame, k: number): CFrame
	local p = rootT.Position
	return CFrame.new(p.X, p.Y * k, p.Z) * rotationOnly(rootT)
end
M.scaledRoot = scaledRoot

-- frames: array sorted by time of { time = number, root = CFrame, LeftHip = CFrame, LeftKnee = CFrame,
-- LeftAnkle = CFrame, RightHip = ..., ... } holding each joint's Transform at that keyframe.
-- Returns the fixed frames (same shape), the drop scale k and stats.
function M.plan(rig: any, frames: { any }, opts: any?)
	local maxKnee = math.rad((opts and opts.maxKneeDeg) or 100)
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
	local function worstBend(k: number): (number, number)
		local worst, short = 0, 0
		for _, f in frames do
			local lt = M.lowerTorso(rig, scaledRoot(f.root, k))
			for _, side in M.SIDES do
				local _, _, _, phi, s = M.solveLeg(rig, side, lt, targets[side], f[side .. "Hip"])
				worst = math.max(worst, math.abs(phi))
				short = math.max(short, s)
			end
		end
		return worst, short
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
	local out = {}
	local stats = { scale = k, maxKneeDeg = 0, maxShort = 0, maxSink = 0, maxSlide = 0, maxRot = 0 }
	for i, f in frames do
		local g = table.clone(f)
		g.root = scaledRoot(f.root, k)
		local lt = M.lowerTorso(rig, g.root)
		for _, side in M.SIDES do
			local hipT, kneeT, ankleT, phi, short = M.solveLeg(rig, side, lt, targets[side], f[side .. "Hip"])
			g[side .. "Hip"], g[side .. "Knee"], g[side .. "Ankle"] = hipT, kneeT, ankleT
			stats.maxKneeDeg = math.max(stats.maxKneeDeg, math.deg(math.abs(phi)))
			stats.maxShort = math.max(stats.maxShort, short)
			local foot = M.footWorld(rig, side, lt, hipT, kneeT, ankleT)
			local e = foot.Position - targets[side].Position
			stats.maxSink = math.max(stats.maxSink, math.abs(e.Y))
			stats.maxSlide = math.max(stats.maxSlide, Vector3.new(e.X, 0, e.Z).Magnitude)
			local r = rotationOnly(targets[side]):Inverse() * rotationOnly(foot)
			local _, rotAngle = r:ToAxisAngle()
			stats.maxRot = math.max(stats.maxRot, math.deg(math.abs(rotAngle)))
		end
		out[i] = g
	end
	return out, k, stats, targets
end

-- Sink and slide of each foot at every keyframe against the first keyframe's feet.
function M.measure(rig: any, frames: { any }): { any }
	local f0 = frames[1]
	local rows = {}
	local ref = {}
	for _, side in M.SIDES do
		ref[side] =
			M.footWorld(rig, side, M.lowerTorso(rig, f0.root), f0[side .. "Hip"], f0[side .. "Knee"], f0[side .. "Ankle"])
	end
	for _, f in frames do
		local lt = M.lowerTorso(rig, f.root)
		local row = { time = f.time, rootY = f.root.Position.Y }
		for _, side in M.SIDES do
			local foot = M.footWorld(rig, side, lt, f[side .. "Hip"], f[side .. "Knee"], f[side .. "Ankle"])
			local e = foot.Position - ref[side].Position
			row[side .. "Sink"] = e.Y
			row[side .. "Slide"] = Vector3.new(e.X, 0, e.Z).Magnitude
		end
		table.insert(rows, row)
	end
	return rows
end

---------------------------------------------------------------------------------------------------
-- Studio side
---------------------------------------------------------------------------------------------------

local function readRig(): any
	local Players = game:GetService("Players")
	local model = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	local rig = {}
	for _, name in { "Root", "LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle" } do
		local motor = model:FindFirstChild(name, true) :: Motor6D?
		assert(motor and motor:IsA("Motor6D"), "default R15 rig has no Motor6D " .. name)
		rig[name] = { C0 = motor.C0, C1 = motor.C1 }
	end
	model:Destroy()
	return rig
end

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
	local lines = { "time  rootY   Lsink   Lslide  Rsink   Rslide" }
	for _, r in rows do
		table.insert(
			lines,
			string.format(
				"%.3f %+.3f %+.3f %.3f %+.3f %.3f",
				r.time,
				r.rootY,
				r.LeftSink,
				r.LeftSlide,
				r.RightSink,
				r.RightSlide
			)
		)
	end
	return table.concat(lines, "\n")
end

local function worst(rows: { any }): string
	local s, sl = 0, 0
	for _, r in rows do
		s = math.min(s, r.LeftSink, r.RightSink)
		sl = math.max(sl, r.LeftSlide, r.RightSlide)
	end
	return string.format("deepest sink %.3f, widest slide %.3f", s, sl)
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
	local limb = 0
	for _, d in seq:GetDescendants() do
		if d:IsA("Pose") and d.Name ~= "HumanoidRootPart" and d.Name ~= "LowerTorso" then
			limb = math.max(limb, d.CFrame.Position.Magnitude)
		end
	end
	assert(stats.maxSink < 0.01 and stats.maxSlide < 0.01, "feet still move: " .. worst(check))
	assert(limb < 1e-4, string.format("a limb pose translates %.5f studs", limb))
	local old = ServerStorage:FindFirstChild("BellPull_FootFix")
	if old then
		old:Destroy()
	end
	seq.Parent = ServerStorage
	table.insert(
		report,
		string.format(
			"fixed: drop scale %.3f, deepest knee %.1f deg, leg short by %.4f, foot error sink %.4f slide %.4f rot %.2f deg, limb translation %.6f",
			k,
			stats.maxKneeDeg,
			stats.maxShort,
			stats.maxSink,
			stats.maxSlide,
			stats.maxRot,
			limb
		)
	)
	table.insert(report, "after: " .. worst(check))
	table.insert(report, fmt(check))
	return table.concat(report, "\n")
end

return M
