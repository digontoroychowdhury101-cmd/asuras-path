--!strict
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.AsurasPath.Shared
local BiomeDressing = require(Shared.BiomeDressing)
local Overworld = require(Shared.Overworld)
local Data = require(Shared.TownsfolkData)

local Service = {}
local FOLDER_NAME = "Townsfolk_QasrMelh"
local GROUP = "AsuraTownsfolk"
local WORLD_GROUP = "WorldGeometry"
local ACTIVE_RADIUS = 400
local TICK = 0.25
local SPAWNS_PER_TICK = 4
local RAY_DOWN = Vector3.new(0, -200, 0)

type Stride = { joint: Motor6D, rest: CFrame, start: CFrame, tween: Tween }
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
	strides: { Stride },
}
type Pending = {
	index: number,
	resident: Data.Resident,
	spawn: Vector3,
	facing: Vector3,
	waypoints: { Vector3 },
}
type Session = { running: boolean, folder: Folder, template: Model?, walkers: { Walker } }
local active: Session? = nil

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

local function garment(model: Model, limb: BasePart, name: string, size: Vector3, offset: CFrame,
	tint: Color3, shape: Enum.PartType?, material: Enum.Material?)
	local piece = Instance.new("Part")
	piece.Name = name
	piece.Size = size
	piece.Shape = shape or Enum.PartType.Block
	piece.CFrame = limb.CFrame * offset
	piece.Color = tint
	piece.Material = material or Enum.Material.Fabric
	piece.CollisionGroup = GROUP
	piece.Massless = true
	piece.CanCollide, piece.CanTouch, piece.CanQuery = false, false, false
	piece.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = limb, piece, piece
	return piece
end

local function dress(model: Model, resident: Data.Resident, root: BasePart)
	local robe = color(Data.Palette[resident.paletteIndex].color)
	local wrap = color(Data.HeadWraps[resident.wrapIndex])
	local skin = color(Data.SkinTones[resident.skinIndex])
	local trousers = robe:Lerp(Color3.fromRGB(54, 40, 30), 0.7)
	local body = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	body.HeadColor3, body.LeftArmColor3, body.RightArmColor3 = skin, skin, skin
	body.TorsoColor3 = robe
	body.LeftLegColor3, body.RightLegColor3 = trousers, trousers
	body.Parent = model

	for _, item in model:GetChildren() do
		if item:IsA("BasePart") then
			item.CollisionGroup = GROUP
			item.Anchored = item == root
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
		end
	end
	local hull = garment(model, root, "WalkCollider", Vector3.new(1.3, 2.2, 1.05), CFrame.new(0, -0.35, 0), robe)
	hull.Transparency, hull.CastShadow, hull.CanCollide = 1, false, true

	local chest, waist, head = model.UpperTorso :: BasePart, model.LowerTorso :: BasePart, model.Head :: BasePart
	garment(model, chest, "Robe", chest.Size + Vector3.new(0.10, 0.03, 0.12), CFrame.identity, robe)
	garment(model, waist, "Sash", Vector3.new(waist.Size.X + 0.18, 0.23, waist.Size.Z + 0.16), CFrame.identity, wrap)
	for _, side in { "Left", "Right" } do
		local sleeve = model[side .. "UpperArm"] :: BasePart
		local leg = model[side .. "UpperLeg"] :: BasePart
		garment(model, sleeve, side .. "Sleeve", sleeve.Size + Vector3.new(0.11, 0.03, 0.10), CFrame.identity, robe)
		garment(model, leg, side .. "RobePanel", Vector3.new(leg.Size.X + 0.08, leg.Size.Y + 0.3, 0.15),
			CFrame.new(0, -0.12, -leg.Size.Z / 2), robe)
	end
	garment(model, head, "HeadWrap", Vector3.new(0.33, head.Size.X + 0.06, head.Size.Z + 0.14),
		CFrame.new(0, head.Size.Y / 2 - 0.09, 0) * CFrame.Angles(0, 0, math.pi / 2), wrap, Enum.PartType.Cylinder)
	garment(model, head, "WrapTail", Vector3.new(0.32, 0.63, 0.12),
		CFrame.new(0.24, 0.02, head.Size.Z / 2) * CFrame.Angles(0, 0, math.rad(12)), wrap)
	if resident.role == "waterCarrier" then
		local clay = Color3.fromRGB(144, 88, 58)
		local jar = CFrame.new(waist.Size.X / 2 + 0.38, 0.04, 0.08) * CFrame.Angles(0, 0, math.pi / 2)
		garment(model, waist, "WaterJar", Vector3.new(0.75, 0.66, 0.66), jar, clay, Enum.PartType.Cylinder, Enum.Material.CeramicTiles)
		garment(model, waist, "JarLip", Vector3.new(0.12, 0.45, 0.45), jar * CFrame.new(0.4, 0, 0),
			clay:Lerp(Color3.new(0, 0, 0), 0.18), Enum.PartType.Cylinder, Enum.Material.CeramicTiles)
	end
end

local function makeStrides(model: Model): { Stride }
	local strides: { Stride } = {}
	local timing = TweenInfo.new(0.33, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	for index, name in { "LeftHip", "RightHip" } do
		local joint = model:FindFirstChild(name, true)
		if joint and joint:IsA("Motor6D") then
			local swing = if index == 1 then 0.32 else -0.32
			local rest = joint.C0
			table.insert(strides, {
				joint = joint,
				rest = rest,
				start = rest * CFrame.Angles(-swing, 0, 0),
				tween = TweenService:Create(joint, timing, { C0 = rest * CFrame.Angles(swing, 0, 0) }),
			})
		end
	end
	return strides
end

local function setStride(walker: Walker, walking: boolean)
	for _, stride in walker.strides do
		if walking then
			stride.joint.C0 = stride.start
			stride.tween:Play()
		else
			stride.tween:Cancel()
			stride.joint.C0 = stride.rest
		end
	end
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
	CollectionService:AddTag(model, "TownsfolkNPC")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = math.huge -- residents cannot die, so the walker loop never culls one for good
	humanoid.Health = math.huge
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid.WalkSpeed = if resident.role == "waterCarrier" then 6.5 else 8.5
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	dress(model, resident, root)
	model.PrimaryPart = root
	local stand = ground + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	model:PivotTo(CFrame.lookAlong(stand, entry.facing))
	model.Parent = session.folder

	if #entry.waypoints > 1 then
		local nextInt = Data.newRandom(resident.idleSeed)
		local walker: Walker = {
			model = model, root = root, humanoid = humanoid, waypoints = entry.waypoints,
			waypointIndex = resident.startIndex, direction = resident.direction,
			goal = nil, moveDeadline = 0, idleUntil = now + nextInt(3, 28) / 10, nextInt = nextInt,
			strides = makeStrides(model),
		}
		advance(walker)
		table.insert(session.walkers, walker)
	end
end

local function snap(point: Vector3, params: RaycastParams): Vector3?
	local hit = workspace:Raycast(point + Vector3.new(0, 60, 0), RAY_DOWN, params)
	return if hit then hit.Position else nil
end

local function park(walker: Walker)
	if walker.root.Anchored then return end
	walker.humanoid:MoveTo(walker.root.Position)
	walker.root.Anchored = true
	walker.root.AssemblyLinearVelocity = Vector3.zero
	walker.root.AssemblyAngularVelocity = Vector3.zero
	walker.goal = nil
	setStride(walker, false)
end

local function tickWalker(walker: Walker, now: number, params: RaycastParams)
	local goal = walker.goal
	local root, humanoid = walker.root, walker.humanoid
	if goal then
		local position = root.Position
		local reached = (position.X - goal.X) ^ 2 + (position.Z - goal.Z) ^ 2 <= 1.6 ^ 2
		if reached or now >= walker.moveDeadline then
			humanoid:MoveTo(position)
			setStride(walker, false)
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
		setStride(walker, true)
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

local function destroyStrides(walker: Walker)
	for _, stride in walker.strides do stride.tween:Destroy() end
end

local function run(session: Session)
	setupCollision()
	local road = BiomeDressing.pathOf(Data.ROAD).Points
	local x, z = Data.toPosition(road, (Data.EAST_GATE + Data.WEST_GATE) / 2, 0)
	local centre = Vector3.new(x, Overworld.heightAt(x, z), z)
	local pending = prepareRoster(road, centre)
	local template = makeTemplate()
	if not session.running then
		template:Destroy()
		return
	end
	session.template = template

	local params = RaycastParams.new()
	-- The cast may pass through the well roof, awnings or roofs below its origin.
	params.IncludeInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local nextSpawnCheck = 0
	while session.running do
		local now = os.clock()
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
				destroyStrides(walker)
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
	for _, walker in session.walkers do destroyStrides(walker) end
	table.clear(session.walkers)
	if session.template then session.template:Destroy() end
	session.template = nil
	session.folder:Destroy()
end

function Service.Start()
	if active or not Overworld.Active then return end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = workspace
	local session: Session = { running = true, folder = folder, template = nil, walkers = {} }
	active = session
	task.spawn(function()
		local ok, problem = pcall(run, session)
		if not ok and session.running then
			Service.Stop()
			warn("[TownsfolkService] " .. tostring(problem))
		end
	end)
end

return Service
