--!strict
local game: any = game
local workspace: any = workspace
local Instance: any = Instance
local Vector3: any = Vector3
local CFrame: any = CFrame
local Color3: any = Color3
local Enum: any = Enum
local RaycastParams: any = RaycastParams
local Content: any = Content
local task: any = task
local warn: any = warn
local clock: () -> number = os.clock

local CollectionService: any = if game then game:GetService("CollectionService") else nil
local PhysicsService: any = if game then game:GetService("PhysicsService") else nil
local Players: any = if game then game:GetService("Players") else nil
local ReplicatedStorage: any = if game then game:GetService("ReplicatedStorage") else nil

local Shared: any = if ReplicatedStorage then ReplicatedStorage.AsurasPath.Shared else nil
local BiomeDressing: any = if Shared then require(Shared.BiomeDressing) else nil
local Overworld: any = if Shared then require(Shared.Overworld) else nil
local Data = if Shared then require(Shared.TownsfolkData) else require("../../shared/TownsfolkData")

local Service = {}
local FOLDER_NAME = "Townsfolk_QasrMelh"
local TAG = "TownsfolkNPC" -- TownsfolkAnimator swings the limbs of tagged models on each client
local GROUP = "AsuraTownsfolk"
local WORLD_GROUP = "WorldGeometry"
local ACTIVE_RADIUS = 400
local TICK = 0.25
local SPAWNS_PER_TICK = 4
local RAY_DOWN: any = if Vector3 then Vector3.new(0, -200, 0) else nil
local GROUND_TOLERANCE = 3 -- studs between the terrain hit and Overworld.heightAt; the written surface sits up to ~2 above it (4-stud voxels, road fill)
local GROUND_WAIT = 120 -- seconds to wait for that before spawning anyway

type Walker = {
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	waypoints: { Vector3 },
	waypointIndex: number,
	direction: number,
	goal: Vector3?,
	moveDeadline: number,
	idleUntil: number,
	nextInt: (number, number) -> number,
	walking: boolean,
}
type Placed = { model: Model, root: BasePart, humanoid: Humanoid }
type Pending = {
	index: number,
	resident: Data.Resident,
	spawn: Vector3,
	facing: Vector3,
	waypoints: { Vector3 },
}
type Session = { running: boolean, folder: Folder, template: Model?, walkers: { Walker }, placed: { Placed } }
local active: Session? = nil

-- Attire geometry. Each named piece of Data.planAttire is one Part welded to one limb; sizes come from
-- the live rig, so a rescaled avatar body still fits its clothes.
type Shape = "Block" | "Cylinder" | "Wedge" | "Ball"
type Cut = { limb: BasePart, size: Vector3, offset: CFrame, shape: Shape }
type Body = {
	head: BasePart,
	headSize: Vector3,
	chest: BasePart,
	waist: BasePart,
	hand: BasePart,
	arms: { [string]: BasePart },
	legs: { [string]: BasePart },
	shin: number,
	hem: number,
	crown: number, -- height of the headwear top above the head's centre
}
local UPRIGHT: any = if CFrame then CFrame.Angles(0, 0, math.pi / 2) else nil -- a Cylinder's axis is X; this stands it on end
local CROWN: { [Data.Headwear]: number } = { turban = 0.19, keffiyeh = 0.17, scarf = 0.17 }
local function buildMaterials(enumApi: any): { [string]: any }
	if not enumApi then return {} end
	return {
		Fabric = enumApi.Material.SmoothPlastic, -- Roblox's Fabric renders as chunky knit at this scale; robes read as plain dyed cloth
		Leather = enumApi.Material.Leather,
		Plaster = enumApi.Material.Plaster,
		Wood = enumApi.Material.Wood,
		SmoothPlastic = enumApi.Material.SmoothPlastic,
	}
end
local MATERIALS: { [string]: any } = buildMaterials(Enum)

local function cut(limb: BasePart, size: Vector3, offset: CFrame, shape: Shape?): Cut
	return { limb = limb, size = size, offset = offset, shape = shape or "Block" }
end

local function capWidth(body: Body): number
	return math.max(body.headSize.X, body.headSize.Z) + 0.16
end

-- Top and length of the robe skirt on an upper leg, from the hip to the hem on the shin.
local function skirt(body: Body, leg: BasePart): (number, number)
	return leg.Size.Y / 2 + 0.12, leg.Size.Y + 0.12 + body.shin * body.hem
end

local function frontOfSkirt(body: Body): number
	return (body.legs.L.Size.Z + 0.26) / 2
end

local function drape(body: Body, width: number, length: number): Cut
	local h = body.headSize
	return cut(body.head, Vector3.new(width, length, 0.14),
		CFrame.new(0, h.Y / 2 + 0.08 - length / 2, h.Z / 2 + 0.05) * CFrame.Angles(math.rad(-8), 0, 0))
end

local CUTS: { [string]: (Body, number) -> Cut } = {
	Robe = function(b) return cut(b.chest, b.chest.Size + Vector3.new(0.1, 0.04, 0.12), CFrame.identity) end,
	Sash = function(b)
		local w = b.waist.Size
		return cut(b.waist, Vector3.new(w.X + 0.2, 0.3, w.Z + 0.18), CFrame.new(0, 0.02, 0))
	end,
	Turban = function(b)
		local h = b.headSize
		local width = math.max(h.X, h.Z) + 0.2
		return cut(b.head, Vector3.new(0.55, width, width), CFrame.new(0, h.Y / 2 - 0.08, 0.03) * UPRIGHT, "Cylinder")
	end,
	WrapTail = function(b)
		local h = b.headSize
		return cut(b.head, Vector3.new(0.32, 0.8, 0.1),
			CFrame.new(h.X * 0.22, h.Y / 2 - 0.55, h.Z / 2 + 0.1) * CFrame.Angles(math.rad(-6), 0, math.rad(8)))
	end,
	Litham = function(b)
		local h = b.headSize
		return cut(b.head, Vector3.new(h.X + 0.1, h.Y * 0.46, h.Z + 0.1), CFrame.new(0, -h.Y * 0.27, 0))
	end,
	HeadCap = function(b)
		local width = capWidth(b)
		return cut(b.head, Vector3.new(0.42, width, width), CFrame.new(0, b.headSize.Y / 2 - 0.04, 0.02) * UPRIGHT, "Cylinder")
	end,
	Agal = function(b)
		local width = capWidth(b) + 0.08
		return cut(b.head, Vector3.new(0.1, width, width), CFrame.new(0, b.headSize.Y / 2 - 0.1, 0.02) * UPRIGHT, "Cylinder")
	end,
	HeadDrape = function(b) return drape(b, capWidth(b), b.headSize.Y * 0.9 + 0.45) end,
	ScarfDrape = function(b) return drape(b, capWidth(b) + 0.08, b.headSize.Y + 0.8) end,
	Beard = function(b)
		local h = b.headSize
		-- Flipped wedge: flat against the chin and full under the mouth, tapering toward the throat.
		return cut(b.head, Vector3.new(h.X * 0.6, h.Y * 0.4, 0.26),
			CFrame.new(0, -h.Y * 0.33, -h.Z / 2 - 0.02) * CFrame.Angles(0, 0, math.pi), "Wedge")
	end,
	Shawl = function(b)
		local c = b.chest.Size
		return cut(b.chest, Vector3.new(c.X + 0.28, 0.34, c.Z + 0.3), CFrame.new(0, c.Y / 2 - 0.08, 0.02) * CFrame.Angles(0, 0, math.rad(4)))
	end,
	Cloak = function(b)
		local c = b.chest.Size
		local length = c.Y + b.waist.Size.Y + b.legs.L.Size.Y * 0.9
		return cut(b.chest, Vector3.new(c.X + 0.3, length, 0.13),
			CFrame.new(0, c.Y / 2 + 0.1 - length / 2, c.Z / 2 + 0.14) * CFrame.Angles(math.rad(-5), 0, 0))
	end,
	Staff = function(b)
		return cut(b.hand, Vector3.new(5.2, 0.2, 0.2), CFrame.new(0, 0.55, -0.12) * CFrame.Angles(math.rad(6), 0, 0) * UPRIGHT, "Cylinder")
	end,
	Apron = function(b)
		local w = b.waist.Size
		local length = 0.25 + b.legs.L.Size.Y * 0.95
		return cut(b.waist, Vector3.new(w.X * 0.78, length, 0.07), CFrame.new(0, w.Y / 2 + 0.05 - length / 2, -(frontOfSkirt(b) + 0.06)))
	end,
	Pouch = function(b)
		return cut(b.waist, Vector3.new(0.42, 0.46, 0.22), CFrame.new(b.waist.Size.X * 0.41, -0.12, -(frontOfSkirt(b) + 0.14)))
	end,
	Satchel = function(b)
		return cut(b.waist, Vector3.new(0.55, 0.55, 0.22),
			CFrame.new(b.waist.Size.X * 0.26, -0.3, frontOfSkirt(b) + 0.12) * CFrame.Angles(0, 0, math.rad(6)))
	end,
	HeadBasket = function(b)
		return cut(b.head, Vector3.new(0.34, 1.05, 1.05), CFrame.new(0, b.crown + 0.17, 0) * UPRIGHT, "Cylinder")
	end,
	HeadJar = function(b, s)
		return cut(b.head, Vector3.new(0.9, 0.9, 0.9) * s, CFrame.new(0, b.crown + 0.42 * s, 0), "Ball") -- a round-bellied clay jar, not a hat
	end,
	JarLip = function(b, s)
		return cut(b.head, Vector3.new(0.22, 0.4, 0.4) * s, CFrame.new(0, b.crown + 0.92 * s, 0) * UPRIGHT, "Cylinder")
	end,
}
for side, sign in { L = -1, R = 1 } do
	CUTS["Eye" .. side] = function(b)
		local h = b.headSize
		return cut(b.head, Vector3.new(0.13, 0.085, 0.06), CFrame.new(sign * h.X * 0.17, h.Y * 0.06, -h.Z / 2 + 0.005))
	end
	CUTS["Sleeve" .. side] = function(b)
		local arm = b.arms[side]
		return cut(arm, arm.Size + Vector3.new(0.14, 0.3, 0.12), CFrame.new(0, -0.13, 0))
	end
	-- One skirt panel per thigh, meeting at the centre line, so the robe parts as the legs swing.
	CUTS["Skirt" .. side] = function(b)
		local leg = b.legs[side]
		local top, length = skirt(b, leg)
		return cut(leg, Vector3.new(leg.Size.X + 0.08, length, leg.Size.Z + 0.26), CFrame.new(sign * 0.04, top - length / 2, 0))
	end
	-- A wedge on the outer side of each panel widens the hem into an A-line.
	CUTS["Flare" .. side] = function(b)
		local leg = b.legs[side]
		local top, length = skirt(b, leg)
		local rise = length * 0.6
		return cut(leg, Vector3.new(leg.Size.Z + 0.26, rise, 0.24),
			CFrame.new(sign * (leg.Size.X / 2 + 0.2), top - length + rise / 2, 0) * CFrame.Angles(0, -sign * math.pi / 2, 0), "Wedge")
	end
end
-- Covered R15 limbs and small/layered garment accents skip shadows so each resident casts one silhouette.
local COVERED_LIMBS: { [string]: boolean } = {
	HumanoidRootPart = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	RightUpperArm = true,
	LeftUpperLeg = true,
	RightUpperLeg = true,
}
local NO_SHADOW_PIECES: { [string]: boolean } = {
	EyeL = true, EyeR = true,
	Sash = true, Agal = true, WrapTail = true, Litham = true, Beard = true,
	Pouch = true, Satchel = true, Apron = true, FlareL = true, FlareR = true, JarLip = true,
}
for name in Data.Pieces do
	assert(CUTS[name], "No townsfolk cut for " .. name)
end
for name in NO_SHADOW_PIECES do
	assert(Data.Pieces[name], "Unknown no-shadow townsfolk piece " .. name)
end

local function setupCollision()
	assert(PhysicsService:IsCollisionGroupRegistered(WORLD_GROUP), "Start townsfolk after WorldService")
	if not PhysicsService:IsCollisionGroupRegistered(GROUP) then
		PhysicsService:RegisterCollisionGroup(GROUP)
	end
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		PhysicsService:CollisionGroupSetCollidable(GROUP, group.name, group.name == WORLD_GROUP)
	end
end

local function color(rgb: Data.RGB): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function garment(model: Model, spec: Cut, name: string, tint: Color3, material: Enum.Material): BasePart
	local piece: BasePart
	if spec.shape == "Wedge" then
		piece = Instance.new("WedgePart")
	else
		local part = Instance.new("Part")
		part.Shape = if spec.shape == "Cylinder" then Enum.PartType.Cylinder elseif spec.shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
		piece = part
	end
	piece.Name = name
	piece.Size = spec.size
	piece.CFrame = spec.limb.CFrame * spec.offset
	piece.Color = tint
	piece.Material = material
	piece.CollisionGroup = GROUP
	piece.Massless = true
	piece.CanCollide, piece.CanTouch, piece.CanQuery = false, false, false
	piece.CastShadow = not NO_SHADOW_PIECES[name]
	piece.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = spec.limb, piece, piece
	return piece
end

-- The blank-description head is either a MeshPart sized to its mesh or a classic 2x1x1 Part whose
-- SpecialMesh renders it about 1.2 studs across.
local function headExtent(head: BasePart): Vector3
	local mesh = head:FindFirstChildOfClass("SpecialMesh")
	if mesh and mesh.MeshType == Enum.MeshType.Head then
		local side = math.min(head.Size.X, head.Size.Y, head.Size.Z) * 1.2
		return Vector3.new(side, side, side)
	end
	return head.Size
end

local function dress(model: Model, resident: Data.Resident, root: BasePart)
	local attire = Data.planAttire(resident)
	local robe = color(Data.Palette[resident.paletteIndex].color)
	local skin, legs = color(attire.skin), color(attire.legs)
	local body = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	body.HeadColor3, body.LeftArmColor3, body.RightArmColor3 = skin, skin, skin
	body.TorsoColor3 = robe
	body.LeftLegColor3, body.RightLegColor3 = legs, legs
	body.Parent = model

	for _, item in model:GetChildren() do
		if item:IsA("BasePart") then
			item.CollisionGroup = GROUP
			item.Anchored = item == root
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			if COVERED_LIMBS[item.Name] then
				item.CastShadow = false
			end
		end
	end
	local hull = garment(model, cut(root, Vector3.new(1.3, 2.2, 1.05), CFrame.new(0, -0.35, 0)), "WalkCollider", robe, Enum.Material.Fabric)
	hull.Transparency, hull.CastShadow, hull.CanCollide = 1, false, true

	local head = model.Head :: BasePart
	local face = head:FindFirstChild("face") -- the drawn eyes replace any default face decal
	if face and face:IsA("Decal") then face:Destroy() end
	local headSize = headExtent(head)
	local frame: Body = {
		head = head,
		headSize = headSize,
		chest = model.UpperTorso :: BasePart,
		waist = model.LowerTorso :: BasePart,
		hand = model.RightHand :: BasePart,
		arms = { L = model.LeftUpperArm :: BasePart, R = model.RightUpperArm :: BasePart },
		legs = { L = model.LeftUpperLeg :: BasePart, R = model.RightUpperLeg :: BasePart },
		shin = (model.LeftLowerLeg :: BasePart).Size.Y,
		hem = attire.hem,
		crown = headSize.Y / 2 + CROWN[attire.headwear],
	}
	for _, piece in attire.pieces do
		garment(model, CUTS[piece.name](frame, piece.scale), piece.name, color(piece.tint), MATERIALS[piece.material])
	end
end

local function setWalking(walker: Walker, walking: boolean)
	if walker.walking == walking then return end
	walker.walking = walking
	walker.model:SetAttribute("Walking", walking)
end

local function advance(walker: Walker)
	local nextIndex = walker.waypointIndex + walker.direction
	if nextIndex < 1 or nextIndex > #walker.waypoints then
		walker.direction = -walker.direction
		nextIndex = walker.waypointIndex + walker.direction
	end
	walker.waypointIndex = nextIndex
end

local function spawnResident(session: Session, template: Model, entry: Pending, ground: Vector3, now: number)
	local model = template:Clone()
	local root = model.HumanoidRootPart :: BasePart
	local humanoid = model.Humanoid :: Humanoid
	local resident = entry.resident
	model.Name = string.format("%s_%02d", resident.role, entry.index)
	model:SetAttribute("NonCombatant", true)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = math.huge -- residents cannot die, so the walker loop never culls one for good
	humanoid.Health = math.huge
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid.WalkSpeed = if resident.role == "waterCarrier" then 6.5 else 8.5
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	-- Replicated once; each client turns these into the gait (TownsfolkAnimator).
	model:SetAttribute("Walking", false)
	model:SetAttribute("Stride", Data.cadence(humanoid.WalkSpeed))
	model:SetAttribute("GaitSeed", resident.idleSeed % 997)
	dress(model, resident, root)
	model.PrimaryPart = root
	local stand = ground + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	model:PivotTo(CFrame.lookAlong(stand, entry.facing))
	CollectionService:AddTag(model, TAG)
	model.Parent = session.folder
	table.insert(session.placed, { model = model, root = root, humanoid = humanoid })

	if #entry.waypoints > 1 then
		local nextInt = Data.newRandom(resident.idleSeed)
		local walker: Walker = {
			model = model, root = root, humanoid = humanoid, waypoints = entry.waypoints,
			waypointIndex = resident.startIndex, direction = resident.direction,
			goal = nil, moveDeadline = 0, idleUntil = now + nextInt(3, 28) / 10, nextInt = nextInt,
			walking = false,
		}
		advance(walker)
		table.insert(session.walkers, walker)
	end
end

local function snap(point: Vector3, params: RaycastParams): Vector3?
	local hit = workspace:Raycast(point + Vector3.new(0, 60, 0), RAY_DOWN, params)
	return if hit then hit.Position else nil
end

-- Terrain can still be writing when a resident is placed, so anchored residents are dropped onto the
-- finished ground when a player arrives.
local function resnap(placed: Placed, params: RaycastParams)
	local root = placed.root
	if not root.Anchored or not placed.model.Parent then return end
	local ground = snap(root.Position, params)
	if not ground then return end
	local pivot = placed.model:GetPivot()
	local rise = ground.Y + placed.humanoid.HipHeight + root.Size.Y / 2 - pivot.Position.Y
	if math.abs(rise) > 0.1 then
		placed.model:PivotTo(pivot + Vector3.new(0, rise, 0))
	end
end

local function park(walker: Walker)
	if walker.root.Anchored then return end
	walker.humanoid:MoveTo(walker.root.Position)
	walker.root.Anchored = true
	walker.root.AssemblyLinearVelocity = Vector3.zero
	walker.root.AssemblyAngularVelocity = Vector3.zero
	walker.goal = nil
	setWalking(walker, false)
end

local function tickWalker(walker: Walker, now: number, params: RaycastParams)
	local goal = walker.goal
	local root, humanoid = walker.root, walker.humanoid
	if goal then
		local position = root.Position
		local reached = (position.X - goal.X) ^ 2 + (position.Z - goal.Z) ^ 2 <= 1.6 ^ 2
		if reached or now >= walker.moveDeadline then
			humanoid:MoveTo(position)
			setWalking(walker, false)
			walker.goal = nil
			walker.idleUntil = now + walker.nextInt(7, 32) / 10
			if not reached then walker.direction = -walker.direction end
			advance(walker)
		end
	elseif now >= walker.idleUntil then
		local target = snap(walker.waypoints[walker.waypointIndex], params)
		if not target then
			walker.idleUntil = now + 1
			return
		end
		if root.Anchored then
			root.Anchored = false
			root:SetNetworkOwner(nil)
		end
		-- Reverse a blocked leg of the route before Humanoid's MoveTo timeout.
		walker.moveDeadline = now + 7.75
		walker.goal = target
		humanoid:MoveTo(target)
		setWalking(walker, true)
	end
end

-- Runtime scripts cannot assign MeshPart.RenderFidelity directly (Plugin-only); cook through AssetService + ApplyMesh once on the template.
local function setPerformanceFidelity(model: Model)
	local AssetService = game:GetService("AssetService") :: any
	for _, item in model:GetDescendants() do
		if not item:IsA("MeshPart") then continue end
		local mesh = item :: MeshPart
		if mesh.RenderFidelity == Enum.RenderFidelity.Performance or mesh.MeshId == "" then continue end
		local cooked: MeshPart? = nil
		pcall(function()
			local built = AssetService:CreateMeshPartAsync(Content.fromUri(mesh.MeshId), {
				CollisionFidelity = mesh.CollisionFidelity,
				RenderFidelity = Enum.RenderFidelity.Performance,
				FluidFidelity = mesh.FluidFidelity,
			})
			cooked = built
			local size, texture = mesh.Size, mesh.TextureContent
			mesh:ApplyMesh(built)
			mesh.Size, mesh.TextureContent = size, texture
		end)
		if cooked then cooked:Destroy() end
	end
end

local function makeTemplate(): Model
	-- SanctuaryService's smith uses the same blank-description R15 pattern.
	local description = Instance.new("HumanoidDescription")
	description.UseAvatarSettings = false
	local ok, model
	for attempt = 1, 3 do -- the avatar service fails transiently; one miss should not empty the town for the session
		ok, model = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
		end)
		if ok then break end
		if attempt < 3 then task.wait(2) end
	end
	description:Destroy()
	if not ok then error(model) end
	local animate = model:FindFirstChild("Animate")
	if animate then animate:Destroy() end
	setPerformanceFidelity(model)
	model.Archivable = true
	return model
end

local function prepareRoster(road: { { number } }, centre: Vector3): { Pending }
	local pending: { Pending } = {}
	for index, resident in Data.buildRoster() do
		local x, z = Data.toPosition(road, resident.d, resident.offset)
		local spawn = Vector3.new(x, centre.Y, z)
		local waypoints: { Vector3 } = {}
		for _, point in resident.waypoints do
			local px, pz = Data.toPosition(road, point.d, point.offset)
			table.insert(waypoints, Vector3.new(px, centre.Y, pz))
		end
		local lookX, lookZ = Data.toPosition(road, resident.d, 0)
		local facing = Vector3.new(lookX - x, 0, lookZ - z)
		if #waypoints > 1 then
			local nextIndex = resident.startIndex + resident.direction
			local nextPoint = waypoints[nextIndex] or waypoints[resident.startIndex - resident.direction]
			facing = nextPoint - spawn
		elseif resident.role == "caravanHand" then
			facing = CFrame.Angles(0, math.rad(resident.facing), 0):VectorToWorldSpace(facing)
		end
		table.insert(pending, { index = index, resident = resident, spawn = spawn, facing = facing, waypoints = waypoints })
	end
	return pending
end

-- Polls once a second until the terrain under the town centre matches the height field.
local function awaitGround(session: Session, centre: Vector3, params: RaycastParams)
	local deadline = clock() + GROUND_WAIT
	while session.running do
		local hit = snap(centre, params)
		if hit and math.abs(hit.Y - centre.Y) <= GROUND_TOLERANCE then return end
		if clock() >= deadline then
			warn("[TownsfolkService] Qasr Melh terrain not settled after " .. GROUND_WAIT .. " s; spawning anyway")
			return
		end
		task.wait(1)
	end
end

local function run(session: Session)
	setupCollision()
	local road = BiomeDressing.pathOf(Data.ROAD).Points
	local x, z = Data.toPosition(road, (Data.EAST_GATE + Data.WEST_GATE) / 2, 0)
	local centre = Vector3.new(x, Overworld.heightAt(x, z), z)
	local pending = prepareRoster(road, centre)

	local params = RaycastParams.new()
	-- The cast may pass through the well roof, awnings or roofs below its origin.
	params.IncludeInstances = { workspace.Terrain }
	params.IgnoreWater = true
	awaitGround(session, centre, params)
	if not session.running then return end

	local template = makeTemplate()
	if not session.running then
		template:Destroy()
		return
	end
	session.template = template

	local nextSpawnCheck = 0
	local wasNear = false
	while session.running do
		local now = clock()
		local near = false
		local excluded: { Instance } = { session.folder }
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character then
				table.insert(excluded, character)
				local root = character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") and (root.Position - centre).Magnitude <= ACTIVE_RADIUS then
					near = true
				end
			end
		end
		params.ExcludeInstances = excluded

		if near and not wasNear then
			for _, placed in session.placed do resnap(placed, params) end
		end
		wasNear = near

		if #pending > 0 and now >= nextSpawnCheck then
			local spawned = 0
			for i = #pending, 1, -1 do
				local entry = pending[i]
				local ground = snap(entry.spawn, params)
				if ground then
					spawnResident(session, template, entry, ground, now)
					table.remove(pending, i)
					spawned += 1
					if spawned == SPAWNS_PER_TICK then break end
				end
			end
			nextSpawnCheck = now + (if spawned > 0 then TICK else 1)
			if #pending == 0 then
				template:Destroy()
				session.template = nil
			end
		end
		for i = #session.walkers, 1, -1 do
			local walker = session.walkers[i]
			if not walker.model.Parent or not walker.root.Parent or walker.humanoid.Health <= 0 then
				walker.model:Destroy()
				table.remove(session.walkers, i)
			elseif near then
				tickWalker(walker, now, params)
			else
				park(walker)
			end
		end
		task.wait(TICK)
	end
end

function Service.Stop()
	local session = active
	if not session then return end
	active = nil
	session.running = false
	table.clear(session.walkers)
	table.clear(session.placed)
	if session.template then session.template:Destroy() end
	session.template = nil
	session.folder:Destroy()
end

function Service.Start()
	if active or not Overworld.Active then return end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = workspace
	local session: Session = { running = true, folder = folder, template = nil, walkers = {}, placed = {} }
	active = session
	task.spawn(function()
		local ok, problem = pcall(run, session)
		if not ok and session.running then
			Service.Stop()
			warn("[TownsfolkService] " .. tostring(problem))
		end
	end)
end

-- Plain-Luau test hook (in the style of PerfBudget): binds fake engine globals/services when running outside Roblox.
function Service._bindEnv(env: any)
	game = env.game
	workspace = env.workspace
	Instance = env.Instance
	Vector3 = env.Vector3
	CFrame = env.CFrame
	Color3 = env.Color3
	Enum = env.Enum
	RaycastParams = env.RaycastParams
	Content = env.Content
	task = env.task
	warn = env.warn
	clock = env.clock or os.clock
	CollectionService = game:GetService("CollectionService")
	PhysicsService = game:GetService("PhysicsService")
	Players = game:GetService("Players")
	ReplicatedStorage = game:GetService("ReplicatedStorage")
	Shared = ReplicatedStorage.AsurasPath.Shared
	BiomeDressing = Shared.BiomeDressing
	Overworld = Shared.Overworld
	RAY_DOWN = Vector3.new(0, -200, 0)
	UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
	MATERIALS = buildMaterials(Enum)
end

return Service
