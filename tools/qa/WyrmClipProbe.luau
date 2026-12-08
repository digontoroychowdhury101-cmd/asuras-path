--!nonstrict
-- Studio QA, Edit mode, read-only: Skarn's (the Azure Wyrm's) bone-clip layout and Root translation, before his clips upload.
-- Run with execute_luau in the Edit DataModel; prints "[WyrmProbe]" lines and returns one flat key=value report. Nothing
-- persists: the scratch actor and the registered sequences are destroyed at the end, success or failure; nothing is saved.
-- Adapted from tools/qa/TitanClipProbe.luau (itself from Sovereign Wu's queue item 24a probe), for the Wyrm's 46-bone chain.
--   1. Template layout: AsuraBoss_AzureWyrm_P1's main MeshPart (expected `model`, holding modelMotor6D to RootPart),
--      and the bone chain RootPart > Root > Hips > Spine1.
--   2. Rotation: a registered clip in layout A (Keyframe > model > RootPart > Root > Hips > Spine1 ... Neck4 > Head) turns Spine1
--      30 degrees about its X and Head 20 about Y; both must read back exactly, and the R15 Neck must stay at rest.
--   3. Translation: the same clip with Root's Pose at (1, 0, 0), then (0, 1, 0), then (0, 0, 1) studs. For each, Root's world
--      displacement, worn at scale 1 and again after the actor's ScaleTo(5.8) (his roster scale). wyrm_export.py writes Root's
--      offset in Root's own frame in scale-1 studs, so the displacement must equal Root.WorldCFrame:VectorToWorldSpace(p),
--      times 5.8 once scaled if the Animator scales bone translations (the report says which).
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local KSP = game:GetService("KeyframeSequenceProvider")
local lib = SS:FindFirstChild("AsuraAssets")
assert(lib, "no ServerStorage.AsuraAssets")
local TEMPLATE = "AsuraBoss_AzureWyrm_P1"

local lines = {}
local function put(key, value) table.insert(lines, key .. "=" .. tostring(value)); print("[WyrmProbe] " .. key .. "=" .. tostring(value)) end
local function v3(v: Vector3): string return string.format("(%.4f,%.4f,%.4f)", v.X, v.Y, v.Z) end

local template = lib:FindFirstChild(TEMPLATE)
put("template", if template then template:GetFullName() else "MISSING")
assert(template, "no " .. TEMPLATE)

local made: { Instance } = {}
local ok, err = pcall(function()
	local actor = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	table.insert(made, actor)
	actor.Name = "WyrmProbeActor"
	actor:PivotTo(CFrame.new(0, 600, 0))
	actor.Parent = workspace
	local hrp = actor:FindFirstChild("HumanoidRootPart") :: BasePart
	for _, p in actor:GetDescendants() do if p:IsA("BasePart") then p.Anchored = (p == hrp) end end
	local skin = template:Clone()
	skin.Name = "AsuraBossSkin"
	local main: MeshPart? = nil
	for _, part in skin:GetDescendants() do
		if part:IsA("BasePart") then part.Anchored = false end
		if part:IsA("MeshPart") then
			local bind = part:FindFirstChild("AsuraBind") :: Attachment
			if bind then
				part.CFrame = hrp.CFrame * bind.CFrame:Inverse()
				local w = Instance.new("Weld")
				w.Part0, w.Part1, w.C0, w.Parent = hrp, part, bind.CFrame:Inverse(), part
			end
			if part:FindFirstChildOfClass("Motor6D") then main = part end
		end
	end
	skin.Parent = actor
	put("main_meshpart", if main then main.Name else "MISSING")
	local motor = main and main:FindFirstChildOfClass("Motor6D")
	put("main_motor", if motor then string.format("%s Part0=%s Part1=%s", motor.Name, tostring(motor.Part0 and motor.Part0.Name),
		tostring(motor.Part1 and motor.Part1.Name)) else "MISSING")
	assert(main, "no main MeshPart with a Motor6D")
	local bones: { [string]: Bone } = {}
	local count = 0
	for _, b in skin:GetDescendants() do if b:IsA("Bone") then bones[b.Name] = b; count += 1 end end
	put("bones", count)
	put("chain", string.format("RootPart>Root=%s Root>Hips=%s Hips>Spine1=%s", tostring(bones.Root and bones.Root.Parent.Name == "RootPart"),
		tostring(bones.Hips and bones.Hips.Parent == bones.Root), tostring(bones.Spine1 and bones.Spine1.Parent == bones.Hips)))
	local humanoid = actor:FindFirstChildOfClass("Humanoid") :: Humanoid
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
	local neck = actor:FindFirstChild("Neck", true) :: Motor6D

	local function seq(rootPos: Vector3): KeyframeSequence
		local ks = Instance.new("KeyframeSequence")
		ks.Loop = true
		for _, t in { 0, 1 } do
			local kf = Instance.new("Keyframe"); kf.Time = t; kf.Parent = ks
			local parent: Instance = kf
			local poses = {}
			for _, n in { main.Name, "RootPart", "Root", "Hips", "Spine1", "Spine2", "Spine3", "Neck1", "Neck2", "Neck3", "Neck4", "Head" } do
				local p = Instance.new("Pose"); p.Name = n; p.Parent = parent
				p.Weight = if n == main.Name or n == "RootPart" then 0 else 1
				poses[n], parent = p, p
			end
			poses.Root.CFrame = CFrame.new(rootPos)
			poses.Spine1.CFrame = CFrame.Angles(math.rad(30), 0, 0)
			poses.Head.CFrame = CFrame.Angles(0, math.rad(20), 0)
		end
		return ks
	end
	local function run(tag: string, rootPos: Vector3)
		for _, b in bones do b.Transform = CFrame.identity end
		neck.Transform = CFrame.identity
		local before = bones.Root.TransformedWorldCFrame.Position
		local axes = bones.Root.WorldCFrame
		local ks = seq(rootPos)
		table.insert(made, ks)
		local anim = Instance.new("Animation"); anim.AnimationId = KSP:RegisterKeyframeSequence(ks)
		table.insert(made, anim)
		local track = animator:LoadAnimation(anim)
		track:Play(0)
		for _ = 1, 20 do
			animator:StepAnimations(0.05)
			if track.Length > 0 then break end
			task.wait(0.05)
		end
		animator:StepAnimations(0.5)
		local rx = math.deg((bones.Spine1.Transform:ToEulerAnglesXYZ()))
		local _, hy = bones.Head.Transform:ToEulerAnglesXYZ()
		local nx, ny = neck.Transform:ToEulerAnglesXYZ()
		local moved = bones.Root.TransformedWorldCFrame.Position - before
		local want = axes:VectorToWorldSpace(rootPos)
		put(tag .. ".spine1_rotx", string.format("%.2f", rx))
		put(tag .. ".head_roty", string.format("%.2f", math.deg(hy)))
		put(tag .. ".r15_neck", string.format("%.2f,%.2f", math.deg(nx), math.deg(ny)))
		put(tag .. ".root_transform_pos", v3(bones.Root.Transform.Position))
		put(tag .. ".root_world_moved", v3(moved))
		put(tag .. ".root_world_want_scale1", v3(want))
		put(tag .. ".moved_over_want", string.format("%.4f", if want.Magnitude > 0 then moved:Dot(want) / want.Magnitude ^ 2 else 0))
		put(tag .. ".track", string.format("playing=%s len=%.2f", tostring(track.IsPlaying), track.Length))
		track:Stop(0); animator:StepAnimations(0.1); track:Destroy()
	end
	for _, case in { { "s1.x", Vector3.new(1, 0, 0) }, { "s1.y", Vector3.new(0, 1, 0) }, { "s1.z", Vector3.new(0, 0, 1) } } do
		run(case[1], case[2])
	end
	actor:ScaleTo(5.8)
	put("scale", actor:GetScale())
	for _, case in { { "s58.x", Vector3.new(1, 0, 0) }, { "s58.y", Vector3.new(0, 1, 0) }, { "s58.z", Vector3.new(0, 0, 1) } } do
		run(case[1], case[2])
	end
end)
if not ok then put("error", tostring(err)) end
for _, i in made do pcall(function() i:Destroy() end) end
put("cleaned", #made)
return table.concat(lines, "\n")
