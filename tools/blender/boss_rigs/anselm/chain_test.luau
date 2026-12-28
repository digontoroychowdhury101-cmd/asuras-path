-- Does a clip made for the 15 old joints still turn them when new joints stand between? Three stand-ins of blank parts, server side, inside a Play; nothing is kept.
local root = game:GetService("ServerStorage"):FindFirstChild("AsuraAssets"); local clips = root and root:FindFirstChild("AsuraBossAnimations")
local OLD = { {"LowerTorso","HumanoidRootPart"}, {"UpperTorso","LowerTorso"}, {"Head","UpperTorso"}, {"RightUpperArm","UpperTorso"}, {"RightLowerArm","RightUpperArm"}, {"RightHand","RightLowerArm"}, {"LeftUpperArm","UpperTorso"}, {"LeftLowerArm","LeftUpperArm"}, {"LeftHand","LeftLowerArm"},
	{"RightUpperLeg","LowerTorso"}, {"RightLowerLeg","RightUpperLeg"}, {"RightFoot","RightLowerLeg"}, {"LeftUpperLeg","LowerTorso"}, {"LeftLowerLeg","LeftUpperLeg"}, {"LeftFoot","LeftLowerLeg"}, {"Glaive","LowerTorso"} }
local BETWEEN = { UpperTorso = "Spine2", Head = "Neck", RightUpperArm = "RightShoulderBlade", LeftUpperArm = "LeftShoulderBlade" }
local out = {}
local function rig(kind)
	local model = Instance.new("Model"); model.Name = "ChainTest_" .. kind; local parts, joints = {}, {}
	local function part(name) local p = Instance.new("Part"); p.Name, p.Size, p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = name, Vector3.one * .2, 1, false, false, false, true; p.CFrame = CFrame.new(0, 900, 0); p.Parent = model; parts[name] = p; return p end
	local function join(name, parent) local p = part(name); local m = Instance.new("Motor6D"); m.Name, m.Part0, m.Part1 = name .. "Motor", parts[parent], p; m.C0 = CFrame.new(0, .3, 0); m.Parent = p; joints[name] = m end
	part("HumanoidRootPart").Anchored = true; model.PrimaryPart = parts.HumanoidRootPart
	for _, j in OLD do
		local new, parent = BETWEEN[j[1]], j[2]
		if new and kind ~= "old" then join(new, parent); if kind == "between" then parent = new end end
		join(j[1], parent)
	end
	local control = Instance.new("AnimationController"); control.Parent = model; local animator = Instance.new("Animator"); animator.Parent = control; model.Parent = workspace
	return { model = model, joints = joints, animator = animator }
end
local function run()
	if not clips then return "no clips folder" end
	local rigs = { old = rig("old"), between = rig("between"), beside = rig("beside") }
	for _, name in { "GrandmasterShen_P1_Strike", "GrandmasterShen_P1_Idle", "GrandmasterShen_P1_SwordCombo" } do
		local clip = clips:FindFirstChild(name)
		if not clip then table.insert(out, name .. " missing") continue end
		local tracks = {}
		for kind, r in rigs do local t = r.animator:LoadAnimation(clip); t.Looped = true; t.Priority = Enum.AnimationPriority.Action4; t:Play(0); tracks[kind] = t end
		local wait0 = os.clock(); while os.clock() - wait0 < 12 and (tracks.old.Length == 0 or tracks.between.Length == 0 or tracks.beside.Length == 0) do task.wait() end
		local worst, moved = { between = {}, beside = {} }, {}
		for _, share in { .1, .25, .4, .55, .7, .85 } do
			for _, t in tracks do t:AdjustSpeed(0); t.TimePosition = t.Length * share end
			for _ = 1, 8 do task.wait() end
			for bone, joint in rigs.old.joints do
				local a = joint.Transform; moved[bone] = math.max(moved[bone] or 0, select(2, a:ToAxisAngle()))
				for kind, w in worst do w[bone] = math.max(w[bone] or 0, select(2, (a:Inverse() * rigs[kind].joints[bone].Transform):ToAxisAngle()) + (a.Position - rigs[kind].joints[bone].Transform.Position).Magnitude) end
			end
		end
		for _, kind in { "between", "beside" } do
			local text = {}; for bone, v in worst[kind] do table.insert(text, string.format("%s %.0f/%.1f", bone, math.deg(moved[bone]), math.deg(v))) end; table.sort(text)
			table.insert(out, string.format("%s len %.2f %s (turns by / differs by, degrees): %s", name, tracks.old.Length, kind, table.concat(text, ", ")))
		end
		for _, t in tracks do t:Stop(0) end
	end
	for _, r in rigs do r.model:Destroy() end
	return table.concat(out, "\n")
end
return run()
