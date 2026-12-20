--!strict
-- LocalScript: plays the Abbot's flashback (Shared/AbbotFlashback) once, on this client only, when WorldService sets the
-- read-only attribute. The people are ghost bodies: the cast's real textured bodies worn on this player's cloned rig, see-through and
-- tinted cool silver (no fill, no outline), posed by joint rotation only (hand-run forward kinematics on anchored parts) with the feet put on the ground each frame.
-- Props are plain ghost parts. Nothing collides. For its 26 seconds the camera holds a low, close view from the stair (the
-- figures half the frame high, the bell beside them, the far shore a dim backdrop) with one slow push-in, the world dims
-- to a grey memory grade with a soft vignette, one soft cue sounds, and the HUD is put away; walking Leave studs away ends it and gives all of it back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Kit = require(Shared:WaitForChild("AbbotFlashback") :: ModuleScript)
local player = Players.LocalPlayer
local CAMERA_STEP = "AsuraFlashbackCamera"

type Joint = { Name: string, P0: BasePart, P1: BasePart, C0: CFrame, C1: CFrame }
type Worn = { Part: BasePart, Limb: BasePart, Offset: CFrame }
type Ghost = { Model: Model, Root: BasePart, Parts: { BasePart }, Joints: { Joint }, Hand: BasePart?, Worn: { Worn } }
type Play = { Folder: Folder, Parts: { Part }, Ghosts: { Ghost }, Frame: CFrame, Started: number, Hidden: { ScreenGui },
	Dim: ColorCorrectionEffect, Veil: ScreenGui, Edges: { Frame }, Eye: Vector3, Focus: Vector3, Bell: { Worn } }

local active: Play? = nil
local played = false
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.IgnoreWater = true

local function rgb(tone: { number }): Color3 return Color3.fromRGB(tone[1], tone[2], tone[3]) end

-- A ghost body from this player's rig: no clothes, accessories, face, scripts or humanoid; joints read once, then removed.
local function ghost(character: Model, f: any, parent: Instance): Ghost?
	local was = character.Archivable
	character.Archivable = true
	local model = character:Clone()
	character.Archivable = was
	if not model then return nil end
	for _, d in model:GetDescendants() do
		if d:IsA("Accessory") or d:IsA("Clothing") or d:IsA("ShirtGraphic") or d:IsA("BodyColors") or d:IsA("Decal")
			or d:IsA("LuaSourceContainer") or d:IsA("Humanoid") or d:IsA("Tool") or d:IsA("SurfaceAppearance")
			or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Sound") or d:IsA("LayerCollector") or d:IsA("Light") then
			d:Destroy()
		end
	end
	model:ScaleTo(f.Scale)
	local joints: { Joint } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			table.insert(joints, { Name = d.Name, P0 = d.Part0 :: BasePart, P1 = d.Part1 :: BasePart, C0 = d.C0, C1 = d.C1 })
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			local a0, a1 = d.Attachment0 :: Attachment, d.Attachment1 :: Attachment
			local p0, p1 = a0.Parent, a1.Parent
			if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
				table.insert(joints, { Name = d.Name, P0 = p0, P1 = p1, C0 = a0.CFrame, C1 = a1.CFrame })
			end
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then model:Destroy(); return nil end
	-- Root outward, so every part's parent is placed before it.
	local order: { Joint }, placed: { [BasePart]: boolean } = {}, { [root] = true }
	local grew = true
	while grew do
		grew = false
		for _, j in joints do
			if placed[j.P0] and not placed[j.P1] then placed[j.P1] = true; table.insert(order, j); grew = true end
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("AnimationConstraint") or d:IsA("WeldConstraint") then d:Destroy() end
	end
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
			d.Material = Enum.Material.SmoothPlastic -- lit, so the body's shape reads (ForceField read as glitches, Neon as a toy)
			d.Color = rgb(Kit.Tones[f.Tone])
			d.Transparency = 1
			if d:IsA("MeshPart") then d.TextureID = "" end
			table.insert(parts, d)
		end
	end
	model.Name = f.Name
	-- Wear the figure's real body (Kit.Bodies): each piece follows its R15 limb (AsuraBone, AsuraBind, as BossSkin binds
	-- it), drawn in the memory look: its own shape, pale and a little see-through. Without the body the bare rig shows.
	local worn: { Worn } = {}
	local body = Kit.bodyOf(f.Name)
	local cast = ReplicatedStorage:FindFirstChild(Kit.CastFolder)
	local template = body and cast and cast:FindFirstChild(body)
	if template and template:IsA("Model") then
		local copy = template:Clone()
		copy:ScaleTo(f.Scale)
		for _, d in copy:GetDescendants() do
			if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint")
				or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Sound") or d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		for _, d in copy:GetDescendants() do
			if not d:IsA("BasePart") then continue end
			local bone = d:GetAttribute("AsuraBone")
			local limb = if type(bone) == "string" then model:FindFirstChild(bone) else nil
			local bind = d:FindFirstChild("AsuraBind")
			if limb and limb:IsA("BasePart") and bind and bind:IsA("Attachment") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
				d.Transparency = 1 -- its own textures stay; only a cool silver tint goes over them
				local look = d:FindFirstChildOfClass("SurfaceAppearance")
				if look then pcall(function() (look :: any).Color = rgb(Kit.Tint) end) else d.Color = d.Color:Lerp(rgb(Kit.Tint), 0.5) end
				table.insert(worn, { Part = d, Limb = limb, Offset = bind.CFrame:Inverse() })
			else
				d:Destroy()
			end
		end
		copy.Parent = model
	end
	model.Parent = parent
	local hand = model:FindFirstChild("RightHand")
	return { Model = model, Root = root, Parts = parts, Joints = order, Hand = if hand and hand:IsA("BasePart") then hand else nil, Worn = worn }
end

local CORNERS = { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1),
	Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(1, -1, -1), Vector3.new(-1, -1, -1) }

-- Place a ghost: its root at (x, z) on the stage facing yaw, joints rotated, then the whole body lifted or lowered so its
-- lowest point meets the ground under it (planted feet or knees, never sunk, never floating).
local function pose(g: Ghost, frame: CFrame, x: number, z: number, yaw: number, angles: { [string]: { number } })
	local at = frame * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local cfs: { [BasePart]: CFrame } = { [g.Root] = at * CFrame.new(0, 3, 0) }
	for _, j in g.Joints do
		local r = angles[j.Name]
		local turn = if r then CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3])) else CFrame.identity
		cfs[j.P1] = (cfs[j.P0] or g.Root.CFrame) * j.C0 * turn * j.C1:Inverse()
	end
	local low = math.huge
	for part, cf in cfs do
		if part ~= g.Root then
			local h = part.Size / 2
			for _, c in CORNERS do low = math.min(low, (cf * (c * h)).Y) end
		end
	end
	local hit = Workspace:Raycast(at.Position + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), rays)
	local ground = math.max(if hit then hit.Position.Y else frame.Y, frame.Y)
	local lift = Vector3.new(0, ground - low, 0)
	local list: { BasePart }, where: { CFrame } = {}, {}
	for part, cf in cfs do table.insert(list, part); table.insert(where, cf + lift) end
	for _, w in g.Worn do
		local cf = cfs[w.Limb]
		if cf then table.insert(list, w.Part); table.insert(where, (cf + lift) * w.Offset) end
	end
	Workspace:BulkMoveTo(list, where, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The player's own body stays out of the memory's shot (it stood in the camera's foreground, agy 18 Dec).
local function seeSelf(hidden: number)
	local character = player.Character
	if not character then return end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = hidden end
	end
end

local function stop()
	local play = active
	active = nil
	if not play then return end
	RunService:UnbindFromRenderStep(CAMERA_STEP)
	for _, gui in play.Hidden do if gui.Parent then gui.Enabled = true end end
	seeSelf(0)
	play.Dim:Destroy()
	play.Veil:Destroy()
	play.Folder:Destroy()
end

local function start()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if played or active or not (character and root and root:IsA("BasePart")) then return end
	local o, f = Kit.stage()
	local folder = Instance.new("Folder")
	folder.Name = "AsuraAbbotFlashback"
	rays.FilterDescendantsInstances = { character, folder }
	-- Stand the scene on whatever is at the toe (stair or causeway), never below the water line.
	local hit = Workspace:Raycast(Vector3.new(o.X, o.Y + 25, o.Z), Vector3.new(0, -50, 0), rays)
	local origin = Vector3.new(o.X, math.max(if hit then hit.Position.Y else o.Y, o.Y), o.Z)
	local frame = CFrame.lookAt(origin, origin + Vector3.new(f.X, 0, f.Z))
	local parts: { Part } = {}
	for _, r in Kit.Rows do
		local part = Instance.new("Part")
		part.Name = r.Name
		part.Shape = (Enum.PartType :: any)[r.Shape]
		part.Size = Vector3.new(r.Size[1], r.Size[2], r.Size[3])
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Color = rgb(Kit.Tones[r.Tone])
		part.Material = if r.Tone == "Flame" then Enum.Material.Neon
			elseif r.Tone == "Bronze" or r.Tone == "Iron" then Enum.Material.Metal
			else Enum.Material.ForceField
		part.Transparency = 1
		part.CFrame = frame
		if r.Tone == "Flame" then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = rgb(Kit.Tones.Flame), 9, 0, false
			light.Parent = part
		end
		part.Parent = folder
		table.insert(parts, part)
	end
	-- The real bell (Kit.BellBody) hangs where the Bell row is, scaled to its height; the row itself stays unseen.
	local bell: { Worn } = {}
	local cast = ReplicatedStorage:FindFirstChild(Kit.CastFolder)
	local bellModel = cast and cast:FindFirstChild(Kit.BellBody)
	local bellRow = folder:FindFirstChild("Bell")
	if bellModel and bellModel:IsA("Model") and bellRow and bellRow:IsA("BasePart") then
		local copy = bellModel:Clone()
		copy:ScaleTo(bellRow.Size.Y / copy:GetExtentsSize().Y)
		local pivot = copy:GetBoundingBox()
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
				table.insert(bell, { Part = d, Limb = bellRow, Offset = pivot:ToObjectSpace(d.CFrame) })
			end
		end
		copy.Parent = folder
	end
	local ghosts: { Ghost } = {}
	for _, fig in Kit.Figures do
		local g = ghost(character, fig, folder)
		if g then table.insert(ghosts, g) end
	end
	if #ghosts ~= #Kit.Figures then folder:Destroy(); return end -- an unclonable rig: no half scene
	played = true
	folder.Parent = Workspace
	-- The camera: low and close on the stair, about 10 studs from the action, so the figures stand half the frame high
	-- with the bell beside them and the lake and far shore behind; it pushes in slowly over the whole scene.
	local eye = (frame * CFrame.new(Kit.Camera.X, 0, Kit.Camera.Z)).Position
	local under = Workspace:Raycast(eye + Vector3.new(0, 40, 0), Vector3.new(0, -80, 0), rays)
	eye = Vector3.new(eye.X, math.max(origin.Y + Kit.Camera.Height, (if under then under.Position.Y else eye.Y) + 2), eye.Z)
	local focus = (frame * CFrame.new(Kit.Camera.X, Kit.Camera.FocusY, 0)).Position
	RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Camera.Value + 2, function()
		local play = active
		if not play then return end
		local k = math.clamp((os.clock() - play.Started) / Kit.Length, 0, 1)
		Workspace.CurrentCamera.CFrame = CFrame.lookAt(play.Eye:Lerp(play.Focus, Kit.Camera.Push * k), play.Focus)
	end)
	local dim = Instance.new("ColorCorrectionEffect") -- the world dims round the memory; destroyed (so restored) at the end
	dim.Name, dim.Brightness, dim.Saturation, dim.Contrast = "AsuraFlashbackDim", 0, 0, 0
	dim.Parent = Workspace.CurrentCamera
	local hidden: { ScreenGui } = {}
	for _, gui in player:WaitForChild("PlayerGui"):GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then gui.Enabled = false; table.insert(hidden, gui) end
	end
	-- A soft dark vignette (CombatFeedback's edge frames); it lives in the scene folder, so it goes with it.
	local veil = Instance.new("ScreenGui")
	veil.Name, veil.IgnoreGuiInset, veil.ResetOnSpawn, veil.DisplayOrder = "AsuraFlashbackVignette", true, false, 5
	local edges: { Frame } = {}
	for _, e in { { 0.3, 1, 0, 0, 0 }, { 0.3, 1, 0.7, 0, 180 }, { 1, 0.3, 0, 0, 90 }, { 1, 0.3, 0, 0.7, 270 } } do
		local edge = Instance.new("Frame")
		edge.Size, edge.Position = UDim2.fromScale(e[1], e[2]), UDim2.fromScale(e[3], e[4])
		edge.BackgroundColor3, edge.BorderSizePixel, edge.BackgroundTransparency = Color3.new(0, 0, 0), 0, 1
		local fall = Instance.new("UIGradient")
		fall.Rotation, fall.Transparency = e[5], NumberSequence.new(0, 1)
		fall.Parent = edge
		edge.Parent = veil
		table.insert(edges, edge)
	end
	veil.Parent = player:WaitForChild("PlayerGui")
	if Kit.Sound.Id ~= "" then
		local cue = Instance.new("Sound")
		cue.SoundId, cue.Volume = Kit.Sound.Id, Kit.Sound.Volume
		cue.Parent = SoundService -- 2D, this client only
		cue:Play()
		-- shortcut: always fades out from 2.5 s because the clip length is unmeasured; drop it once TimeLength is read in Play
		task.delay(2.5, function()
			TweenService:Create(cue, TweenInfo.new(0.8), { Volume = 0 }):Play()
			task.delay(0.8, cue.Destroy, cue)
		end)
	end
	active = { Folder = folder, Parts = parts, Ghosts = ghosts, Frame = frame, Started = os.clock(), Hidden = hidden,
		Dim = dim, Veil = veil, Edges = edges, Eye = eye, Focus = focus, Bell = bell }

end

local function step()
	local play = active
	if not play then return end
	local t = os.clock() - play.Started
	seeSelf(1) -- each frame: the camera scripts reset the modifier
	-- the memory grade eases in over Kit.Ease and back out over the last Kit.Ease (smoothstep, easing-curves)
	local u = math.clamp(math.min(t, Kit.Length - t) / Kit.Ease, 0, 1)
	local fade = u * u * (3 - 2 * u)
	for _, edge in play.Edges do edge.BackgroundTransparency = 1 - Kit.Vignette * fade end
	play.Dim.Brightness, play.Dim.Saturation, play.Dim.Contrast = Kit.Dim.Brightness * fade, Kit.Dim.Saturation * fade, Kit.Dim.Contrast * fade
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if t >= Kit.Length or not (root and root:IsA("BasePart")) or (root.Position - play.Frame.Position).Magnitude >= Kit.Leave then
		stop()
		return
	end
	local hands: { [string]: BasePart } = {}
	for i, fig in Kit.Figures do
		local g = play.Ghosts[i]
		local x, z, hidden, yaw, angles = Kit.figureAt(fig, t)
		pose(g, play.Frame, x, z, yaw, angles)
		local see = Kit.Ghost + (1 - Kit.Ghost) * hidden
		local dressed = #g.Worn > 0 -- a worn body hides the bare rig under it
		for _, part in g.Parts do part.Transparency = if part == g.Root or dressed then 1 else see end
		for _, w in g.Worn do w.Part.Transparency = see end
		if g.Hand then hands[fig.Name] = g.Hand end
	end
	for i, r in Kit.Rows do
		local x, y, z, hidden = Kit.pose(r, t)
		local part = play.Parts[i]
		local hold = r.Hold
		local hand = if hold and t >= hold[2] and t < hold[3] then hands[hold[1]] else nil
		if hand then
			part.CFrame = hand.CFrame * CFrame.new(0, -0.5, -0.3)
		else
			-- a cylinder's axis is its X: turned upright, the crown lies flat as a ring
			part.CFrame = play.Frame * CFrame.new(x, y, z) * (if r.Shape == "Cylinder" then CFrame.Angles(0, 0, math.rad(90)) else CFrame.identity)
		end
		local shown = if r.Tone == "Flame" then Kit.Flame else Kit.Ghost
		part.Transparency = shown + (1 - shown) * hidden
		local light = part:FindFirstChildOfClass("PointLight")
		if light then light.Brightness = 2.2 * (1 - hidden) end
		if r.Name == "Bell" and #play.Bell > 0 then -- the real bell is worn on the row: the ball only carries its place
			for _, w in play.Bell do w.Part.CFrame, w.Part.Transparency = part.CFrame * w.Offset, part.Transparency end
			part.Transparency = 1
		end
	end
end

local function listen()
	if player:GetAttribute(Kit.Attribute) == Kit.Id then start() end
end

local connections = {
	player:GetAttributeChangedSignal(Kit.Attribute):Connect(listen),
	RunService.Heartbeat:Connect(step),
	player.CharacterRemoving:Connect(stop),
}
script.Destroying:Connect(function()
	for _, connection in connections do connection:Disconnect() end
	stop()
end)
listen()
