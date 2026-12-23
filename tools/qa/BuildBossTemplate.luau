--!strict
-- Set Config and pass this file to Studio MCP execute_luau in Edit mode.
local Config = {
	Source = "ImportedBossRig" :: string | Instance, -- A direct Workspace name or an Instance expression such as workspace.Imports.Baize.
	TemplateName = "AsuraBoss_VenerableBaize_P1",
	Scale = 5.5,
	SoleDrop = 0,
	OwnsWeapon = false,
	Replace = false,
	Maps = {
		Color = "rbxassetid://0",
		Normal = "rbxassetid://0",
		Roughness = "rbxassetid://0",
		Metalness = "rbxassetid://0",
	} :: { [string]: string }, -- the body's set
	-- Per-mesh atlases: the first entry whose Match is in a MeshPart's name gives its maps, else Maps.
	-- Hester P1: { Match = "Regalia_", Maps = {...} }, { Match = "Mask_", Maps = {...} }, { Match = "Beads", Maps = <mask set> }.
	MapSets = {} :: { { Match: string, Maps: { [string]: string } } },
	-- The MeshPart that keeps the import's RootPart joint. Nil: the one named model, else the primary or sole linked mesh.
	-- Hester P1 (rig 106423548954238) has no model and links all 22 meshes alike, so it names one: "model.016". The named mesh
	-- is renamed model (joint modelMotor6D), because every clip keys its top pose Keyframe > model > RootPart > Root.
	Main = nil :: string?,
}

local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local PAW_BONES = { "L_ForeToes", "R_ForeToes", "L_HindToes", "R_HindToes" }
local SOLE_Y = -3
local PAW_CENTRE_Z = 0.05

local function isAssetId(uri: string): boolean
	return string.match(uri, "^rbxassetid://[1-9]%d*$") ~= nil
end

local function findRootMotor(rig: Model, root: BasePart): (Motor6D, MeshPart)
	local motor: Motor6D? = nil
	local main: MeshPart? = nil
	local priority, tied = 0, false
	for _, item in rig:GetDescendants() do
		if not item:IsA("Motor6D") then continue end
		local part = if item.Part1 == root then item.Part0 elseif item.Part0 == root then item.Part1 else nil
		if not part or not part:IsA("MeshPart") or not part:IsDescendantOf(rig) then continue end
		-- Baize names the main mesh model. Otherwise use the primary mesh or the sole linked mesh.
		local rank = if part.Name == Config.Main then 4 elseif part.Name == "model" then 3 elseif part == rig.PrimaryPart then 2 else 1
		if rank > priority then
			motor, main, priority, tied = item, part, rank, false
		elseif rank == priority then
			tied = true
		end
	end
	assert(motor and main and not tied, "Expected one identifiable Motor6D linking the main MeshPart and RootPart (set Config.Main)")
	assert(Config.Main == nil or main.Name == Config.Main, "Config.Main " .. tostring(Config.Main) .. " has no Motor6D to RootPart")
	return motor, main
end

local function meshBounds(meshes: { MeshPart }): (Vector3, Vector3)
	local lowest = Vector3.new(math.huge, math.huge, math.huge)
	local highest = -lowest
	for _, mesh in meshes do
		local half = mesh.Size * 0.5
		for _, x in { -half.X, half.X } do
			for _, y in { -half.Y, half.Y } do
				for _, z in { -half.Z, half.Z } do
					local corner = mesh.CFrame:PointToWorldSpace(Vector3.new(x, y, z))
					lowest, highest = lowest:Min(corner), highest:Max(corner)
				end
			end
		end
	end
	return lowest, highest
end

local function fitTemplate(template: Model, meshes: { MeshPart }, bones: { [string]: Bone }): (Vector3, number)
	template:PivotTo(CFrame.identity)
	local paws: { Bone } = {}
	for _, name in PAW_BONES do
		local bone = bones[name]
		if bone then table.insert(paws, bone) end
	end

	-- fit_body.py uses Head and Tail8 to put Baize's head toward -Z.
	local head, tail = bones.Head, bones.Tail8
	if #paws == #PAW_BONES and head and tail and head.WorldPosition.Z > tail.WorldPosition.Z then
		template:PivotTo(CFrame.Angles(0, math.pi, 0))
	end

	-- The handoff gives a horizontal fit for Baize's four paws. Other rigs retain the imported root's X/Z.
	local x, z = 0, 0
	if #paws == #PAW_BONES then
		local sum = Vector3.zero
		for _, paw in paws do sum += paw.WorldPosition end
		local centre = sum / #paws
		x, z = -centre.X, PAW_CENTRE_Z - centre.Z
	end
	-- Studio's MeshPart bounds stand in for the vertex minimum used by fit_body.py.
	local lowest, highest = meshBounds(meshes)
	local offset = Vector3.new(x, SOLE_Y - lowest.Y, z)
	template:PivotTo(template:GetPivot() + offset)
	template.WorldPivot = CFrame.identity
	return highest - lowest, lowest.Y + offset.Y
end

local function build(clone: Model, template: Model): string
	clone:ScaleTo(Config.Scale)
	local root = clone:FindFirstChild("RootPart", true)
	assert(root and root:IsA("BasePart") and not root:IsA("MeshPart"), "Expected a separate, non-mesh RootPart")
	local motor, main = findRootMotor(clone, root)
	if Config.Main then
		for _, item in clone:GetDescendants() do assert(item.Name ~= "model" or not item:IsA("MeshPart"), "Config.Main set but the rig already has a model") end
		main.Name, motor.Name = "model", "modelMotor6D"
	end
	local meshes: { MeshPart } = {}
	local bones: { [string]: Bone } = {}
	local boneCount = 0
	for _, item in clone:GetDescendants() do
		if item:IsA("MeshPart") then
			assert(isAssetId(item.MeshId), item:GetFullName() .. " needs an uploaded MeshId")
			table.insert(meshes, item)
		elseif item:IsA("Bone") then
			assert(item:IsDescendantOf(root), item:GetFullName() .. " must be under RootPart")
			bones[item.Name] = item
			boneCount += 1
		end
	end
	assert(boneCount > 0, "RootPart contains no bones")

	-- The import pivot supplies the axes. RootPart supplies the origin before the ground and paw fit.
	local importFrame = CFrame.new(root.Position) * clone:GetPivot().Rotation
	motor.Parent = template
	root.Parent = template
	for _, mesh in meshes do mesh.Parent = template end
	for _, item in template:GetDescendants() do
		if item == motor or item == root or item:IsA("MeshPart") or item:IsA("Bone") then continue end
		if item:IsA("Attachment") and item.Name ~= "AsuraBind" and item.Name ~= "InitialPoses" then continue end
		item:Destroy()
	end
	for _, bone in bones do
		assert(bone:IsDescendantOf(root), "Unexpected container above bone " .. bone.Name)
	end
	for _, part in template:GetChildren() do
		if part:IsA("BasePart") then
			part.Anchored, part.Massless, part.CanCollide, part.CanQuery, part.CanTouch = false, true, false, false, false
		end
	end
	root.Transparency, root.CastShadow = 1, false
	if motor.Part0 == root then
		motor.Part0, motor.Part1, motor.C0, motor.C1 = main, root, motor.C1, motor.C0
	end
	motor.Parent = main
	template.WorldPivot = importFrame
	local size, lowestY = fitTemplate(template, meshes, bones)

	local function finishFor(mesh: MeshPart): SurfaceAppearance
		local maps = Config.Maps
		for _, set in Config.MapSets do
			if string.find(mesh.Name, set.Match, 1, true) then
				maps = set.Maps
				break
			end
		end
		local finish = Instance.new("SurfaceAppearance")
		finish.ColorMapContent = Content.fromUri(maps.Color)
		finish.NormalMapContent = Content.fromUri(maps.Normal)
		finish.RoughnessMapContent = Content.fromUri(maps.Roughness)
		finish.MetalnessMapContent = Content.fromUri(maps.Metalness)
		finish.Parent = mesh
		return finish
	end
	-- Keep the template at -3. The inverse bind lowers the worn skin by SoleDrop along the actor's Y.
	local bindTarget = CFrame.new(0, Config.SoleDrop, 0)
	for _, mesh in meshes do
		mesh:SetAttribute("AsuraBone", "HumanoidRootPart")
		mesh:SetAttribute("AsuraSkinned", "true")
		local bind = Instance.new("Attachment")
		bind.Name = "AsuraBind"
		bind.CFrame = mesh.CFrame:ToObjectSpace(bindTarget)
		bind.Parent = mesh
		finishFor(mesh)
		if mesh ~= main then
			-- Roblox skins a MeshPart only through a joint to the bones' part: without it the piece renders frozen in bind pose
			local joint = Instance.new("Motor6D")
			joint.Name, joint.Part0, joint.Part1, joint.C0 = mesh.Name .. "Motor6D", root, mesh, root.CFrame:ToObjectSpace(mesh.CFrame)
			joint.Parent = mesh
		end
	end
	template:SetAttribute("AsuraSoleDrop", Config.SoleDrop)
	template:SetAttribute("AsuraOwnsWeapon", Config.OwnsWeapon)
	return string.format("%s | %d MeshParts, %d bones | scale 1 size %.2f x %.2f x %.2f studs | lowest Y %.2f (bound %.2f)",
		template.Name, #meshes, boneCount, size.X, size.Y, size.Z, lowestY, lowestY - Config.SoleDrop)
end

assert(RunService:IsStudio() and not RunService:IsRunning(), "Run BuildBossTemplate in Studio Edit mode")
assert(Config.TemplateName:match("%S"), "Config.TemplateName must be nonempty")
assert(Config.Scale > 0 and Config.Scale < math.huge, "Config.Scale must be finite and positive")
assert(math.abs(Config.SoleDrop) < math.huge, "Config.SoleDrop must be finite")
for map, uri in Config.Maps do
	assert(isAssetId(uri), "Set Config.Maps." .. map .. " to an uploaded rbxassetid:// URI")
end
for i, set in Config.MapSets do
	assert(type(set.Match) == "string" and set.Match ~= "", "Config.MapSets[" .. i .. "].Match must be nonempty")
	for map, uri in set.Maps do
		assert(isAssetId(uri), "Set Config.MapSets[" .. i .. "].Maps." .. map .. " to an uploaded rbxassetid:// URI")
	end
end
-- BossTemplateCheck fails a mesh missing any of the four maps.
local function allFour(maps: { [string]: string }, where: string)
	for _, map in { "Color", "Normal", "Roughness", "Metalness" } do assert(maps[map], where .. " needs a " .. map .. " map") end
end
allFour(Config.Maps, "Config.Maps")
for i, set in Config.MapSets do allFour(set.Maps, "Config.MapSets[" .. i .. "]") end

local configuredSource = Config.Source
local source = if type(configuredSource) == "string" then workspace:FindFirstChild(configuredSource) else configuredSource
assert(source and source:IsA("Model"), "Config.Source must resolve to a Model: " .. tostring(configuredSource))
local library = ServerStorage:FindFirstChild("AsuraAssets")
assert(not library or library:IsA("Folder"), "ServerStorage.AsuraAssets must be a Folder")
local existing: Model? = nil
if library then
	for _, child in library:GetChildren() do
		if child.Name ~= Config.TemplateName then continue end
		assert(Config.Replace == true, "ServerStorage.AsuraAssets already contains " .. Config.TemplateName .. ". Set Config.Replace = true to replace it.")
		assert(child:IsA("Model") and not existing, "Expected one Model named " .. Config.TemplateName .. " to replace")
		assert(child ~= source and not source:IsDescendantOf(child) and not child:IsDescendantOf(source),
			"Config.Source overlaps the template being replaced")
		existing = child
	end
end

local clone = source:Clone()
assert(clone, "Config.Source must be Archivable")
local template = Instance.new("Model")
template.Name = Config.TemplateName
local ok, summary = pcall(build, clone, template)
clone:Destroy()
if not ok then
	template:Destroy()
	error(summary, 0)
end

if not library then
	library = Instance.new("Folder")
	library.Name = "AsuraAssets"
	library.Parent = ServerStorage
end
template.Parent = library
if existing then existing:Destroy() end

print(summary)
print(string.format('Run tools/qa/BossTemplateCheck.luau in Studio Edit with MODE = "VALIDATE" and NAME = %q. Expect R15 limb, height or non-mesh RootPart diagnostics for skinned creature rigs.',
	Config.TemplateName))
return summary
