--!nonstrict
-- Studio QA, Play only: does an uploaded boss body show all its joints in the game? Nothing is saved; the live boss is not touched.
-- boss_joints_take.py fills in CFG and runs the server part first, then the client part. The driver then talks to the client part through
-- attributes on workspace.BossJointsTrial, because each MCP call may run in a VM of its own:
--   Look = shot name    camera on a joint             Turn = "group,group"    those groups of joints turned, "" for rest
--   Said                what was done: joints turned, and where on the screen the joint's box lies
-- A joint the engine drops shows up in two ways: it is missing from the count, or its picture does not change.
local CFG = --[[CFG]] {}
local Run = game:GetService("RunService")
if not Run:IsStudio() or not Run:IsRunning() then return "refused: Play in Studio only" end

local function bonesOf(model)
	local all, count = {}, 0
	for _, d in model:GetDescendants() do
		if d:IsA("Bone") then
			count += 1
			all[d.Name] = d
		end
	end
	return all, count
end

if Run:IsServer() then
	local old = workspace:FindFirstChild("BossJointsTrial")
	if old then old:Destroy() end
	local ok, box = pcall(function() return game:GetService("InsertService"):LoadAsset(CFG.Model) end)
	if not ok then return "FAIL load: " .. tostring(box) end
	local model = box:FindFirstChildWhichIsA("Model") or box
	model.Name = "BossJointsTrial"
	-- Only the root is held: an anchored piece may lose its joint to the bones and stand still. A piece without that joint would fall, so it is held and counted.
	local root = model:FindFirstChild("RootPart", true)
	if not root or not root:IsA("BasePart") then return "FAIL no RootPart" end
	local jointed = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("Weld") then
			if d.Part0 == root and d.Part1 then jointed[d.Part1] = true end
			if d.Part1 == root and d.Part0 then jointed[d.Part0] = true end
		end
	end
	local loose = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.Massless = false, true
			d.Anchored = d == root or not jointed[d]
			if d ~= root and not jointed[d] then loose += 1 end
		end
	end
	root.Transparency, root.CastShadow = 1, false
	model.Parent = workspace
	local meshes, linked, unread = 0, 0, 0
	local pieces = {} -- read back from Roblox: triangles and size of every piece, for the driver to compare with the file that was sent
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") then
			meshes += 1
			local readable, skinned = pcall(function() return (d :: any).HasSkinnedMesh end)
			if not readable then unread += 1 elseif skinned then linked += 1 end
			local got, mesh = pcall(function() return game:GetService("AssetService"):CreateEditableMeshAsync(d.MeshContent) end)
			local faces = "?"
			if got and mesh then
				faces = tostring(#mesh:GetFaces())
				mesh:Destroy()
			end
			table.insert(pieces, string.format("%s:%s:%.6f:%.6f:%.6f", d.Name, faces, d.MeshSize.X, d.MeshSize.Y, d.MeshSize.Z))
			for match, maps in CFG.Maps or {} do -- for the pictures only; where a script may not set maps, the body stays plain
				if string.find(d.Name, match, 1, true) then
					pcall(function()
						local finish = Instance.new("SurfaceAppearance")
						for map, id in maps do
							(finish :: any)[map .. "MapContent"] = Content.fromUri("rbxassetid://" .. id)
						end
						finish.Parent = d
					end)
				end
			end
		end
	end
	local size = model:GetExtentsSize()
	model:ScaleTo(model:GetScale() * CFG.Length / math.max(size.X, size.Y, size.Z))
	local char = game:GetService("Players"):GetPlayers()[1].Character
	model:PivotTo(CFrame.new(char:GetPivot().Position + Vector3.new(0, CFG.Lift, 0)))
	local all, count = bonesOf(model)
	local missing = {}
	for _, name in CFG.Names do
		if not all[name] then table.insert(missing, name) end
	end
	return string.format("%s joints %d of %d, missing %d %s | meshes %d of %d, skinned %d, not readable %d, without a joint to the root %d | size %s, root %s",
		if count >= #CFG.Names and #missing == 0 and meshes == CFG.Meshes and linked + unread == meshes and loose == 0 then "PASS" else "FAIL",
		count, #CFG.Names, #missing, table.concat(missing, " "), meshes, CFG.Meshes, linked, unread, loose, tostring(model:GetExtentsSize()), tostring(root.Size)) .. "\nPIECES " .. table.concat(pieces, " ")
end

local model = workspace:WaitForChild("BossJointsTrial", 20)
if not model then return "FAIL: the client never got the model" end
local bones, count = bonesOf(model)
local camera = workspace.CurrentCamera
local forward = (bones[CFG.Front[2]].WorldPosition - bones[CFG.Front[1]].WorldPosition) * Vector3.new(1, 0, 1)
local face = CFrame.lookAt(Vector3.zero, forward) -- From is given as (his left, up, forward), whichever way the file came in
local light = Instance.new("PointLight")
light.Range, light.Brightness = 60, 2
light.Parent = model:FindFirstChildWhichIsA("MeshPart", true)
local turned, view, mark, note = {}, nil, nil, ""
Run:BindToRenderStep("BossJoints", Enum.RenderPriority.Last.Value + 6, function()
	if not model.Parent then
		Run:UnbindFromRenderStep("BossJoints")
		return
	end
	local shot, groups = CFG.Shots[model:GetAttribute("Look") or ""], model:GetAttribute("Turn") or ""
	if shot and bones[shot.Bone] then
		local at = bones[shot.Bone].WorldPosition
		view, mark = CFrame.lookAt(at + face:VectorToWorldSpace(Vector3.new(-shot.From[1], shot.From[2], -shot.From[3])), at), { at, shot.Box }
	end
	local n, want = 0, 0
	table.clear(turned)
	for group in string.gmatch(groups, "[^,]+") do
		for _, t in CFG.Groups[group] or {} do
			want += 1
			if bones[t[1]] then
				turned[t[1]] = CFrame.Angles(math.rad(t[2]), math.rad(t[3]), math.rad(t[4]))
				n += 1
			end
		end
	end
	for name, bone in bones do bone.Transform = turned[name] or CFrame.identity end
	if view then
		camera.CameraType, camera.CFrame = Enum.CameraType.Scriptable, view
		local p, screen = camera:WorldToViewportPoint(mark[1]), camera.ViewportSize
		local half = mark[2] / (p.Z * math.tan(math.rad(camera.FieldOfView) / 2)) / 2 -- share of the picture's height
		note = string.format("%s|%s|%d of %d joints turned|%.4f %.4f %.4f", tostring(model:GetAttribute("Look")), groups, n, want, p.X / screen.X, p.Y / screen.Y, half)
		if model:GetAttribute("Said") ~= note then model:SetAttribute("Said", note) end
	end
end)
return "client has " .. count .. " joints"
