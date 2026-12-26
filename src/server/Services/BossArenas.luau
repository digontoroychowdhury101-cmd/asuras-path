--!strict
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local World = require(Shared.Shared.WorldDefinitions)
local InputMap = require(Shared.Shared.InputMap)
local Rules = require(Shared.Shared.BossEncounterRules)
local Bodies = require(Shared.Shared.BossBodies)
local Characters = require(script.Parent.CharacterService)
local PreStream = require(script.Parent.PreStream)
local Routes = require(Shared.Shared.SanctuaryRoutes)
local Campaign = require(Shared.Shared.CampaignZones)
local Overworld = require(Shared.Shared.Overworld)
local Narrative = require(Shared.Shared.NarrativeCatalog)
local Faces = require(Shared.Shared.ArenaFaces)
-- Expose an authored floor without moving it: the voxel ground must not cover an arena's lid. The smooth surface
-- can protrude ~0.4 stud past the last voxel, so undercut inside the solid slab and let the Part lid own contact.
local function exposeFloor(p: BasePart)
	local t = workspace:FindFirstChildOfClass("Terrain")
	if t then
		local undercut = math.min(4, p.Size.Y)
		t:FillBlock(p.CFrame * CFrame.new(0, p.Size.Y / 2 + (8 - undercut) / 2, 0), Vector3.new(p.Size.X + 0.5, 8 + undercut, p.Size.Z + 0.5), Enum.Material.Air)
	end
end
local Decor = require(script.Parent.RegionDecor)
local Arenas = {}
Arenas.FloorColor = Color3.fromRGB(118, 110, 100) -- duel floor tone (F09 readability)
-- Floor/approach tops sit this far above the spawn-3 surface: the summit terrain pad is voxel-flat at exactly that
-- height (+-0.9 jitter), so a coplanar slab z-fought into dark panels. Must exceed the jitter and stay a walkable step.
Arenas.FloorLift = 1
local walls: { [string]: { Part } } = {}
-- What stands in the lake where the wide ring closes (tagged by LandmarkWorld, AsuraSinkBy studs): it sinks as the lake grows still.
Arenas.SinkTag, Arenas.SinkSeconds = "AsuraLakeSinks", 4
local sunk = false
-- Dry ground in the ring (LandmarkWorld.dryEarth): `share` of it is gone, 0 to 1. What stood there is read before the first change, and at
-- 0 that very ground is written back. Sixteen steps, so the terrain is not sent to everybody twenty times a second.
local grounds: { [Instance]: any } = {}
local function earth(model: Instance, home: CFrame, share: number)
	local block = model:FindFirstChild("Earth") :: BasePart?
	local step = math.floor(share * 16 + 0.5) / 16
	local ground = grounds[model]
	if not block then return end
	local terrain = workspace.Terrain
	if not ground then
		local half = block.Size / 2 + Vector3.new(3, 0, 3) -- a cell that the walk only touches is its too
		local x, z = home.RightVector * half.X, home.LookVector * half.Z
		local reach = Vector3.new(math.abs(x.X) + math.abs(z.X), half.Y, math.abs(x.Z) + math.abs(z.Z))
		local region = Region3.new(home.Position - reach, home.Position + reach):ExpandToGrid(4)
		ground = { Step = 0, Region = region, Half = half, Corner = region.CFrame.Position - region.Size / 2,
			Was = terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }) }
		grounds[model] = ground
	end
	if ground.Step == step then return end
	ground.Step = step
	local was = ground.Was
	if step == 0 then
		terrain:WriteVoxelChannels(ground.Region, 4, { SolidMaterial = was.SolidMaterial, SolidOccupancy = was.SolidOccupancy, LiquidOccupancy = was.LiquidOccupancy })
		return
	end
	local material, solid, liquid = {}, {}, {}
	for x, planes in was.SolidOccupancy do
		material[x], solid[x], liquid[x] = {}, {}, {}
		for y, row in planes do
			local full = 0 -- how high the open water beside it stands
			for _, plane in was.LiquidOccupancy do full = math.max(full, table.unpack(plane[y])) end
			material[x][y], solid[x][y], liquid[x][y] = {}, {}, {}
			for z, occupancy in row do
				local at = home:PointToObjectSpace(ground.Corner + Vector3.new(x - 0.5, y - 0.5, z - 0.5) * 4)
				local ours = occupancy > 0 and math.abs(at.X) <= ground.Half.X and math.abs(at.Z) <= ground.Half.Z
				local left = if ours then occupancy * (1 - step) else occupancy
				solid[x][y][z] = left
				material[x][y][z] = if left > 0 then was.SolidMaterial[x][y][z] else Enum.Material.Air
				liquid[x][y][z] = if ours then full else was.LiquidOccupancy[x][y][z]
			end
		end
	end
	terrain:WriteVoxelChannels(ground.Region, 4, { SolidMaterial = material, SolidOccupancy = solid, LiquidOccupancy = liquid })
end
local function sink(on: boolean)
	if on == sunk then return end
	sunk = on
	for _, model in CollectionService:GetTagged(Arenas.SinkTag) do
		local home = model:GetAttribute("AsuraHome") or model:GetPivot()
		model:SetAttribute("AsuraHome", home)
		local solid: { BasePart } = {}
		local box, size = model:GetBoundingBox()
		box = home * model:GetPivot():ToObjectSpace(box)
		-- Nothing rises through anybody, and nobody is walled into it: a piece waits until its place is free.
		local function free()
			while sunk == on and model.Parent do
				local clear = true
				for _, player in game:GetService("Players"):GetPlayers() do
					local root = player.Character and player.Character.PrimaryPart
					local at = root and box:PointToObjectSpace(root.Position)
					if at and math.abs(at.X) < size.X / 2 + 4 and math.abs(at.Y) < size.Y / 2 + 6 and math.abs(at.Z) < size.Z / 2 + 4 then clear = false end
				end
				if clear then return end
				task.wait(0.25)
			end
		end
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and (p.CanCollide or p:GetAttribute("AsuraSolid")) then
				p:SetAttribute("AsuraSolid", true)
				p.CanCollide = false -- nobody is lifted or crushed on the way
				table.insert(solid, p)
			end
		end
		task.spawn(function()
			if not on then free() end
			if sunk ~= on or not model.Parent then return end
			local from, by, began = home.Position.Y - model:GetPivot().Position.Y, model:GetAttribute("AsuraSinkBy") or 0, os.clock()
			local to = if on then by else 0
			repeat
				task.wait(1 / 20)
				if sunk ~= on or not model.Parent then return end
				local t = math.min((os.clock() - began) / Arenas.SinkSeconds, 1)
				local down = from + (to - from) * t * t * (3 - 2 * t)
				model:PivotTo(home - Vector3.yAxis * down)
				earth(model, home, down)
			until t >= 1
			if not on then
				free()
				if sunk ~= on then return end
				for _, p in solid do p.CanCollide = true end
			end
		end)
	end
end
Arenas.sink = sink -- before the lake is still: his awakening is seen over open water (AnselmScenes.Wake)
-- Courts (World.CourtGates, expansion M4-01): their perimeter stays solid while unsealed, so only the server's gate admits.
local shut: { [string]: boolean } = {}
-- Each live non-lake arena's floor slab, by boss id (Arenas.ready).
local floors: { [string]: BasePart } = {}
-- Summoned arenas (Shen's lake, ShenLakeRules): the invisible floor that holds fighters on the stilled water, by boss id.
local stills: { [string]: Part } = {}
local function part(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Color = name, size, position, color
	p.Anchored, p.Material, p.Parent = true, Enum.Material.Slate, parent
	return p
end
-- The stilled lake: while `on`, the invisible floor at the water surface collides, so the fight walks on the water.
function Arenas.still(bossId: string, on: boolean)
	local p = stills[bossId]
	if p then
		p.CanCollide, p.CanQuery = on, on
		p:SetAttribute("Stilled", on)
		sink(on)
		if not on then return end
		-- A wader in the arena (feet on the drowned causeway at 148, 13 Dec) would be caught under the floor as it appears: lift them onto it.
		local radius = p:GetAttribute("Radius") -- a round floor is a disc: its height is its X
		local top = p.Position.Y + (if radius then p.Size.X else p.Size.Y) / 2
		for _, player in game:GetService("Players"):GetPlayers() do
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = humanoid and humanoid.RootPart
			if not (character and root) then continue end
			local feet = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
			local rel = root.Position - p.Position
			local over = if radius then rel.X ^ 2 + rel.Z ^ 2 <= radius ^ 2 else math.abs(rel.X) <= p.Size.X / 2 and math.abs(rel.Z) <= p.Size.Z / 2
			if over and feet < top and feet > top - 15 then
				character:PivotTo(character:GetPivot() + Vector3.new(0, top - feet + 0.1, 0))
			end
		end
	end
end
function Arenas.seal(gateId: string, sealed: boolean)
	for _, p in walls[gateId] or {} do
		p.CanCollide = sealed or shut[gateId] == true
		p.Transparency = if sealed and not p:GetAttribute("Unseen") then 0.45 else 1
		p:SetAttribute("Sealed", sealed)
	end
end
-- `destination` arrives facing `yaw` (degrees, 0 = -Z), so every portal leg lands looking along its route.
local PORTAL_STREAM = 1 -- seconds a portal waits at most for its far end to stream in
local traversing: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function portal(parent: Instance, name: string, position: Vector3, destination: Vector3, yaw: number?)
	local anchor = part(parent, name, Vector3.new(8, 10, 2), position, Color3.fromRGB(170, 148, 80))
	anchor.CanCollide, anchor.Material, anchor.Transparency = false, Enum.Material.ForceField, 0.3
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = "Traverse", name, 0.4
	InputMap.applyPrompt(prompt)
	prompt.MaxActivationDistance, prompt.Parent = 12, anchor
	prompt.Triggered:Connect(function(player: Player)
		local function ready(): any
			local e = Characters.GetEntity(player.UserId)
			if e and e.Fighter.State ~= "KO" and not Characters.IsInDuel(e.Id) and (e.Root.Position - position).Magnitude <= 15 then
				return e
			end
			return nil
		end
		local e = ready()
		if e and not traversing[player] then
			-- Stream the far end in before the pivot (PreStream; perf-lag 8 Dec), then check again: the wait is up to
			-- PORTAL_STREAM s, and a second press meanwhile is ignored.
			traversing[player] = true
			PreStream.start(player, e.Root.Position, destination)(PORTAL_STREAM)
			traversing[player] = nil
			e = ready()
			if e then
				Characters.Teleport(e.Id, CFrame.new(destination) * CFrame.Angles(0, math.rad(yaw or 0), 0))
			end
		end
	end)
end
local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end
local LandmarkKit: any = nil -- VesperholdKit, loaded the first time a court piece names a Landmark (false: not found)
-- A Landmark shell loads over the network (VesperholdKit: LoadAsset and CreateMeshPartAsync behind shared slots), so it
-- lands on its own thread: WorldService.Start, and AsuraReady with it, no longer wait for it (perf-lag 5e-2, 9 Dec: the
-- boot took 15.6 s). The primitive stays visible until its shell lands. A shell that lands after its court was
-- destroyed or rebuilt (Arenas.build replaces the folder) is destroyed, not parented.
local function landShell(model: Model, primitive: BasePart, name: string, foot: CFrame, scale: number)
	if LandmarkKit == false then return end
	local source: any = nil -- the kit's ModuleScript, found without yielding; with none there is no shell and no thread
	if LandmarkKit == nil then
		local parent = script.Parent :: any
		source = if typeof(parent) == "Instance" then parent:FindFirstChild("VesperholdKit") else parent.VesperholdKit
		if not source then
			LandmarkKit = false
			return
		end
	end
	task.spawn(function()
		if LandmarkKit == nil then LandmarkKit = require(source) :: any end -- the require (WaitForChild) stays off dressCourt
		if not LandmarkKit then return end
		local ok, shell = pcall(LandmarkKit.place, name, foot, Vector3.one * scale, { Fidelity = {} })
		if not ok then
			warn("[BossArenas] court shell " .. name .. " failed: " .. tostring(shell))
			return
		end
		if not shell then return end
		if model.Parent == nil or primitive.Parent ~= model then
			shell:Destroy()
			return
		end
		shell.Parent = model
		primitive.Transparency, primitive.CastShadow = 1, false
	end)
end
-- A court's dressing (Overworld.courtDressing): solid pieces are world geometry outside the fight box; the rest neither
-- collide nor stop a camera or a query. A piece with a Kit or a Landmark shows that kit model, its primitive kept as the hidden collider.
local function dressCourt(parent: Instance, bossId: string)
	local model = Instance.new("Model")
	model.Name = bossId .. "Court"
	model.Parent = parent
	for _, piece in Overworld.courtDressing(bossId) do
		local a = piece.At
		local p = part(model, piece.Name, Vector3.new(piece.Size[1], piece.Size[2], piece.Size[3]), Vector3.zero, rgb(piece.Color))
		p.CFrame = CFrame.new(a.X, a.Y, a.Z) * CFrame.Angles(0, math.rad(a.Yaw), math.rad(piece.Roll or 0))
		p.Material = (Enum.Material :: any)[piece.Material]
		if piece.Shape then p.Shape = (Enum.PartType :: any)[piece.Shape] end
		p.CanCollide, p.CanQuery, p.CanTouch = piece.Solid, piece.Solid, false
		if piece.Solid then
			p.CollisionGroup = "WorldGeometry"
		else
			p.CastShadow = not piece.Inlay
			p:SetAttribute("AsuraDecorative", true)
		end
		if piece.Light then
			local light = Instance.new("PointLight")
			light.Range, light.Brightness, light.Color, light.Shadows = piece.Light.Range, piece.Light.Brightness, rgb(piece.Light.Color), false
			light.Parent = p
		end
		if piece.Smoke then -- a fire's smoke column (court braziers): CourtAftermath puts it out with the fire
			local smoke = Instance.new("Smoke")
			smoke.Name = "BrazierSmoke"
			smoke.Size, smoke.RiseVelocity, smoke.Opacity = piece.Smoke.Size, piece.Smoke.RiseVelocity, piece.Smoke.Opacity
			smoke.Color = rgb(piece.Smoke.Color)
			smoke.Parent = p
		end
		if piece.Kit then
			local shell = Decor.han(model, "AsuraLobbyKit", piece.Kit, p.CFrame * CFrame.new(0, -piece.Size[2] / 2, 0), piece.Size[2] / 11.776619)
			if shell then p.Transparency, p.CastShadow = 1, false end
		end
		if piece.Landmark then -- an uploaded landmark kit piece (LandmarkKitRegistry) on the primitive's foot; it never collides
			-- LandmarkAnchor: the point of the placed model (studs at scale 1, x and z) that stands on the primitive's foot
			local scale, anchor = piece.LandmarkScale or 1, piece.LandmarkAnchor or { 0, 0 }
			local foot = CFrame.new(a.X, a.Y - piece.Size[2] / 2, a.Z) * CFrame.Angles(0, math.rad(a.Yaw + (piece.LandmarkYaw or 0)), 0)
				* CFrame.new(-anchor[1] * scale, 0, -anchor[2] * scale)
			landShell(model, p, piece.Landmark, foot, scale)
		end
		local carving = piece.Carving and Narrative.Carvings[piece.Carving]
		if carving then -- a line cut into the stone (M4-05), on the face toward the approach (+Z at yaw 0)
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.LightInfluence, gui.PixelsPerStud, gui.MaxDistance = Enum.NormalId.Back, 0.6, 40, 70
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			local label = Instance.new("TextLabel")
			label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.8)
			label.BackgroundTransparency, label.Text, label.TextWrapped, label.TextScaled = 1, carving.Text, true, true
			label.Font, label.TextColor3 = Enum.Font.Antique, Color3.fromRGB(214, 198, 160)
			label.Parent = gui
			gui.Parent = p
		end
	end
	return model
end
Arenas.dressCourt = dressCourt -- for tools/test_court_shells.luau
local function hasPerimeter(boss: World.BossDef): boolean
	local court = if Overworld.Active then Overworld.Courts[boss.Id] else nil
	if court and court.Gate.Away then return true end -- open sky, but unseen walls close with the fight
	return not ((court and court.OpenRim == true) or (boss.Arena :: any).OpenSky == true)
end
-- Court readiness needs a built floor, any required walls, and written terrain.
function Arenas.ready(bossId: string): boolean
	local boss = World.Bosses[bossId]
	local floor = floors[bossId]
	if not boss or boss.Inactive or not floor or not floor:IsDescendantOf(workspace) then
		return false
	end
	if hasPerimeter(boss) and #(walls[boss.FogGate] or {}) == 0 then return false end
	if not Overworld.Active then return true end
	local map = workspace:FindFirstChild("Map_Overworld")
	-- The Titan, before he goes live: his hall is dug after its ground is written, so his court also needs UnderhallBuilt (Map_Overworld.TitanUnderhall).
	return map ~= nil and (map:GetAttribute("RegionReadySeconds_" .. boss.Region) ~= nil or map:GetAttribute("GroundReadySeconds_Court_" .. bossId) ~= nil)
end
function Arenas.build(root: Instance)
	table.clear(walls)
	table.clear(stills)
	table.clear(shut)
	table.clear(floors)
	local old = root:FindFirstChild("BossArenas")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "BossArenas", root
	local oldFar = workspace:FindFirstChild("Map_FarArenas")
	if oldFar then oldFar:Destroy() end
	for _, boss in World.Bosses do
		if boss.Inactive then continue end
		local c, s = boss.Arena.Center, boss.Arena.Size
		local gate = World.FogGates[boss.FogGate]
		if gate and gate.Summons then
			-- Shen's lake: no slab, approach or aperture. The floor is the water itself, made walkable only while stilled
			-- (its top is three under the spawn, on the water surface); the wind wall rings all four sides.
			local top = boss.Spawn.Y - 3
			local still = part(folder, boss.Id .. "Stillwater", Vector3.new(s.X, 2, s.Z), Vector3.new(c.X, top - 1, c.Z), Arenas.FloorColor)
			still.Transparency, still.CastShadow, still.CanTouch = 1, false, false
			local radius = boss.Arena.Radius
			if radius then
				still.Shape, still.Size = Enum.PartType.Cylinder, Vector3.new(2, s.X, s.Z)
				still.CFrame = CFrame.new(still.Position) * CFrame.Angles(0, 0, math.pi / 2)
				still:SetAttribute("Radius", radius)
			end
			-- Glass, not Slate: Footsteps played the stone take on the lake. The attribute names the surface for steps and splashes.
			still.Material = Enum.Material.Glass
			still:SetAttribute("AsuraStepSurface", "Water")
			stills[boss.Id] = still
			Arenas.still(boss.Id, false)
			local ring: { Part } = {}
			for _, spec in if radius then Faces.round(radius + 1, 48) else {} do
				local at = Vector3.new(c.X, top, c.Z) + Vector3.new(spec.Offset[1], spec.Offset[2], spec.Offset[3])
				local wall = part(folder, "StormPerimeter", Vector3.new(spec.Size[1], spec.Size[2], spec.Size[3]), at, Color3.fromRGB(176, 196, 206))
				wall.CFrame, wall.CastShadow = CFrame.new(at) * CFrame.Angles(0, math.rad(spec.Yaw), 0), false
				wall:SetAttribute("Unseen", true) -- torn mist shows it where somebody comes near (LakeLight.edge)
				wall:AddTag("AsuraCameraFade") -- the player's lens passes through (CameraClearance)
				table.insert(ring, wall)
			end
			for _, spec in if radius then {} else {
				{ Vector3.new(2, 100, s.Z), Vector3.new(-s.X / 2, 48, 0) },
				{ Vector3.new(2, 100, s.Z), Vector3.new(s.X / 2, 48, 0) },
				{ Vector3.new(s.X, 100, 2), Vector3.new(0, 48, -s.Z / 2) },
				{ Vector3.new(s.X, 100, 2), Vector3.new(0, 48, s.Z / 2) },
			} do
				local wall = part(folder, "StormPerimeter", spec[1], Vector3.new(c.X, top, c.Z) + spec[2], Color3.fromRGB(176, 196, 206))
				wall.Material, wall.CastShadow = Enum.Material.ForceField, false
				table.insert(ring, wall)
			end
			walls[boss.FogGate] = ring
			Arenas.seal(boss.FogGate, false)
			continue
		end
		-- Floor top is three studs under the boss spawn (0 in the old corridor, the summit in the overworld).
		local center = Vector3.new(c.X, boss.Spawn.Y - 3 + Arenas.FloorLift, c.Z)
		-- F09: a mid stone, not near-black slate: at the low dusk sun the bare Titan and Wu floors read
		-- black, and dark costumes (the player, Wu) vanished against them. Lights are unchanged.
		local floor = part(folder, boss.Id .. "Floor", Vector3.new(s.X, 4, s.Z), center - Vector3.new(0, 2, 0), Arenas.FloorColor)
		if boss.Region == "BambooPass" then
			floor.MaterialVariant, floor.Color = "AsuraPaving", Color3.fromRGB(177, 179, 169)
			exposeFloor(floor)
		end
		floors[boss.Id] = floor
		local court = World.CourtGates[boss.FogGate]
		if court then
			-- Worn pale stone (AR02), mid enough that dark costumes still read on it (F09).
			floor.Material, floor.Color = Enum.Material.Limestone, rgb(Overworld.Courts[boss.Id].Palette.Floor)
			if court.Away then -- its own root beside the map's: the client's LandscapeBudget thins only Sanctuary and Map_*
				local far = workspace:FindFirstChild("Map_FarArenas") or Instance.new("Folder")
				far.Name, far.Parent = "Map_FarArenas", workspace
				dressCourt(far, boss.Id)
			else
				dressCourt(folder, boss.Id)
			end
		end
		-- The entrance face (Arena.Entrance, ArenaFaces) is north (+Z) unless the site says otherwise; only the fog
		-- aperture stays open there, and the approach slab runs out from it.
		local entrance = (boss.Arena :: any).Entrance
		local approach = Faces.approach(s, entrance)
		local function v3(t: { number }): Vector3 return Vector3.new(t[1], t[2], t[3]) end
		local away = court ~= nil and (court :: any).Away == true
		if not away then part(folder, boss.Id .. "Approach", v3(approach.Size), center + v3(approach.Offset), Color3.fromRGB(61, 56, 48)) end
		if away then
			-- A far arena lies open until its fight seals: four unseen walls with their inner face on its edge (whoever is
			-- pressed against one still counts as inside), 3 studs behind the trigger, so they close behind and never on anyone.
			local ring: { Part } = {}
			for _, spec in Faces.closed({ X = s.X + 2, Z = s.Z + 2 }) do
				local wall = part(folder, "FarPerimeter", v3(spec.Size), center + v3(spec.Offset), Color3.fromRGB(176, 196, 206))
				wall.CastShadow = false
				wall:SetAttribute("Unseen", true)
				wall:AddTag("AsuraCameraFade") -- the follow camera passes through (CameraClearance): nothing there to see it stop at
				table.insert(ring, wall)
			end
			walls[boss.FogGate] = ring
			Arenas.seal(boss.FogGate, false)
		elseif hasPerimeter(boss) then
			if court then shut[boss.FogGate] = true end
			local boundary: { Part } = {}
			for _, spec in Faces.walls(s, entrance) do
				local wall = part(folder, "AshPerimeter", v3(spec.Size), center + v3(spec.Offset), Color3.fromRGB(198, 163, 81))
				wall.Material = Enum.Material.ForceField
				table.insert(boundary, wall)
			end
			walls[boss.FogGate] = boundary
			Arenas.seal(boss.FogGate, false)
		end
		-- Shared layout (BossBodies): AI steering and the pounce path avoid these exact columns, and
		-- they are world geometry so the creature hull and the camera probe both meet them.
		for _, pillar in Bodies.pillars(boss) do
			local column = part(folder, "FrostPillar", Vector3.new(pillar.Half * 2, pillar.Top, pillar.Half * 2),
				Vector3.new(pillar.X, pillar.Base + pillar.Top / 2, pillar.Z), Color3.fromRGB(97, 128, 140))
			column.CollisionGroup = "WorldGeometry"
			if boss.Region == "BambooPass" then
				local shell = Decor.han(folder, "AsuraLobbyKit", "Ruin_Pillar", CFrame.new(pillar.X, pillar.Base, pillar.Z), pillar.Top / 11.776619)
				if shell then column.Transparency, column.CastShadow = 1, false end
			end
		end
	end
	if Overworld.Active then return end -- the old corridor's road and portal legs are retired
	-- Traversable link for the Monastery's side courtyard. The Pagoda and Summit roads that used to
	-- bridge the campaign regions are now their layouts' cloud stair and saddle bridge (batches 20-21).
	part(folder, "CourtyardRoad", Vector3.new(160, 4, 24), Vector3.new(220, -2, -810), Color3.fromRGB(61, 56, 48))
	-- Crypt leg (batches 16/19): the Well of Descent south of the plaza <-> the crypt's Descent Landing;
	-- the Sky Citadel's bastion returns to the bonfire for the ending (batch 21).
	local function at(m: any, lift: number): Vector3 return Vector3.new(m.X, m.Y + lift, m.Z) end
	local descent, back = Routes.Marks.CryptDescent, Routes.Marks.CryptReturn
	local arrival, home = Campaign.mark("SanctuaryDepths", "Arrival"), Campaign.mark("SanctuaryDepths", "ReturnPortal")
	local bonfire = World.startingAltar().Spawn
	portal(folder, "Descend to the Sunken Crypt", at(descent, 5), at(arrival, 3), arrival.Yaw)
	portal(folder, "Return to the Shrine", at(home, 5), at(back, 3), back.Yaw)
	portal(folder, "Return to the Shrine", at(Campaign.mark("SkyCitadel", "ReturnPortal"), 5), Vector3.new(bonfire.X, bonfire.Y, bonfire.Z), bonfire.Yaw)
end
function Arenas.loot(position: Vector3, essence: number)
	for _, drop in Rules.loot(essence, 12) do
		local orb = part(workspace, "QiEssence", Vector3.one, position, Color3.fromRGB(244, 196, 91))
		orb.Shape, orb.Material, orb.CanCollide, orb.CanQuery = Enum.PartType.Ball, Enum.Material.Neon, false, false
		orb:SetAttribute("Essence", drop.Amount)
		orb:SetAttribute("CosmeticReward", true)
		TweenService:Create(orb, TweenInfo.new(1.6), { Position = position + Vector3.new(drop.X, 6, drop.Z), Transparency = 1 }):Play()
		Debris:AddItem(orb, 2)
	end
end
return Arenas
