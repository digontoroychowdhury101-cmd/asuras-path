--!strict
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Root = game:GetService("ReplicatedStorage").AsurasPath
local Shared = Root.Shared
local Assets = require(Shared.PresentationAssets)
local Crews = require(Shared.RobberCrews)
local InputMap = require(Shared.InputMap)
local Overworld = require(Shared.Overworld)
local PartyScaling = require(Shared.PartyScaling)
local World = require(Shared.WorldDefinitions)
local AI = require(script.Parent.AIService)
local Characters = require(script.Parent.CharacterService)
local Dialogue = require(script.Parent.DialogueActions)
local remote = Root.Net.DialogueIntent :: RemoteEvent

type Api = {
	ReadFind: (number, string) -> string,
	GrantDrop: (number, Crews.Drop) -> boolean,
	GetSession: (number) -> any,
	RegisterInteractable: ((number, Vector3) -> (boolean?, string?)) -> (() -> ()),
}
type Camp = {
	Crew: Crews.Crew,
	Map: Instance,
	Model: Model,
	Board: BasePart?,
	SpawnIds: { string },
}
type Run = {
	Api: Api,
	Clock: () -> number,
	Rng: Crews.Rng,
	Scheduler: Crews.Scheduler,
	Camps: { [string]: Camp },
	Foes: { [number]: Camp },
	Disconnectors: { () -> () },
}

local Service = {}
local active: Run? = nil
local SWEEP = 0.5

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = { Workspace.Terrain }
ground.IgnoreWater = true

local function floorAt(x: number, z: number): number?
	local y = Overworld.heightAt(x, z)
	local hit = Workspace:Raycast(Vector3.new(x, y + 16, z), Vector3.new(0, -36, 0), ground)
	return if hit then hit.Position.Y else nil
end

local function color(key: string): Color3
	local rgb = Crews.Colors[key]
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function buildParts(model: Model, rows: { Crews.Prop }, x: number, z: number, yaw: number): { [string]: BasePart }
	local frame = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local parts = {}
	for _, row in rows do
		local point = frame * CFrame.new(row.At[1], 0, row.At[3])
		local floor = floorAt(point.X, point.Z) or Overworld.heightAt(point.X, point.Z) + Crews.FloorLift
		local placement = point + Vector3.new(0, floor + row.At[2], 0)
		if row.Turn then
			placement *= CFrame.Angles(math.rad(row.Turn[1]), math.rad(row.Turn[2]), math.rad(row.Turn[3]))
		end
		local part = Instance.new("Part")
		part.Parent = model
		part.Name = row.Name
		part.Anchored = true
		part.CanCollide = row.Solid == true
		part.CanQuery = part.CanCollide or row.Name == Crews.Prompt
		part.CanTouch = false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.Shape = if row.Shape then (Enum.PartType :: any)[row.Shape] else Enum.PartType.Block
		part.Material = (Enum.Material :: any)[row.Material]
		part.Color = color(row.Color)
		part.Transparency = row.Transparency or 0
		part.Size = Vector3.new(row.Size[1], row.Size[2], row.Size[3])
		part.CFrame = placement
		if part.CanCollide then part.CollisionGroup = "WorldGeometry" end
		parts[row.Name] = part
	end
	return parts
end

local function readBoard(run: Run, camp: Camp, player: Player): string
	local board, crew = camp.Board, camp.Crew
	if active ~= run or run.Camps[crew.Id] ~= camp or not board or not board:IsDescendantOf(Workspace) then
		return "NoPage"
	end
	if not Dialogue.near(player, board.Position, Crews.ReadDistance) then
		return "TooFar"
	end
	if crew.State ~= "Cleared" or not crew.Earners[player.UserId] then
		remote:FireClient(player, { action = "Refused", message = "Help defeat the crew to read their tally." })
		return "Locked"
	end
	local region = Crews.Regions[crew.Region]
	local result = run.Api.ReadFind(player.UserId, region.Discovery)
	if result == "Read" or result == "Known" then
		remote:FireClient(player, { action = "Result", title = region.Lore.Title, message = region.Lore.Text })
	end
	return result
end

local function raise(run: Run, camp: Camp)
	local crew, model, map = camp.Crew, camp.Model, camp.Map
	local site = crew.Site
	local parts = buildParts(model, Crews.Props, site.X, site.Z, Crews.yaw(site))
	for _, station in Crews.stations(site) do
		buildParts(model, Crews.TrackProps[station.Kind], station.X, station.Z, station.Yaw)
	end

	local glow = assert(parts[Crews.Light.On])
	local light = Instance.new("PointLight")
	light.Color = color("LampGlow")
	light.Brightness, light.Range = Crews.Light.Brightness, Crews.Light.Range
	light.Shadows = false
	light.Parent = glow

	local bed = Crews.Sound
	local sound = Instance.new("Sound")
	sound.Name = bed.Name
	sound.SoundId = Assets.Audio[bed.Key]
	sound.Volume, sound.Looped = bed.Volume, true
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance, sound.RollOffMaxDistance = 6, bed.Reach
	sound.Parent = assert(parts[bed.On])

	local board = assert(parts[Crews.Prompt])
	camp.Board = board
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ReadCrewTally"
	prompt.ActionText = "Read"
	prompt.ObjectText = "Crew tally"
	prompt.MaxActivationDistance = Crews.ReadDistance
	prompt.RequiresLineOfSight = false
	InputMap.applyPrompt(prompt)
	prompt.Triggered:Connect(function(player)
		readBoard(run, camp, player)
	end)
	prompt.Parent = board

	for index, home in Crews.homes(site) do
		local floor = assert(floorAt(home.X, home.Z), "No terrain under crew home")
		local spawnId = crew.Id .. "_" .. index
		World.registerSpawn({
			Id = spawnId, Mob = home.Mob, Region = crew.Region :: World.RegionId,
			Placement = { X = home.X, Y = floor + 3, Z = home.Z, Yaw = home.Yaw },
			Patrol = {},
		})
		table.insert(camp.SpawnIds, spawnId)
		-- AIService waits on this flag for every SpawnMob, including rows created after terrain generation.
		map:SetAttribute("SiteReady_Spawn_" .. spawnId, true)
		local id = assert(AI.SpawnMob(spawnId), "Could not spawn " .. spawnId)
		if active ~= run or run.Camps[crew.Id] ~= camp then
			Characters.DespawnEnemy(id)
			return
		end
		crew.Foes[spawnId] = id
		run.Foes[id] = camp
	end
	run.Scheduler:markRaised(crew, run.Clock())
	model.Parent = map
	sound:Play()
end

local function unload(run: Run, camp: Camp)
	local crew = camp.Crew
	run.Camps[crew.Id] = nil
	camp.Model:Destroy()
	for _, id in crew.Foes do
		run.Foes[id] = nil
		Characters.DespawnEnemy(id)
	end
	for _, spawnId in camp.SpawnIds do
		World.unregisterSpawn(spawnId)
		camp.Map:SetAttribute("SiteReady_Spawn_" .. spawnId, nil)
	end
end

local function livePlayer(run: Run, player: Player): any
	local session = run.Api.GetSession(player.UserId)
	local entity = Characters.GetEntity(player.UserId)
	if not session or session.Leaving or session.Player ~= player or not entity or not entity.Model.Parent
		or entity.Fighter.State == "KO" or entity.Respawning then
		return nil
	end
	return entity
end

local function regionReady(map: Instance, region: string): boolean
	return map:GetAttribute("RegionReadySeconds_" .. region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil
end

local function onKO(run: Run, event: any)
	local camp = run.Foes[event.Target]
	if event.Kind ~= "KO" or not camp then return end
	local agent, victim = AI.GetAgent(event.Target), Characters.GetEntity(event.Target)
	local spawnId = if agent then agent.SpawnId else nil
	if not spawnId or not victim then return end

	local earners = {}
	for _, player in Players:GetPlayers() do
		local userId = player.UserId
		local entity = livePlayer(run, player)
		if entity and not Characters.IsInDuel(userId)
			and (entity.Root.Position - victim.Root.Position).Magnitude <= PartyScaling.RADIUS
			and AI.Earned(event.Target, userId, event.Source) then
			table.insert(earners, userId)
		end
	end
	local crew = camp.Crew
	if run.Scheduler:foeDown(crew.Region, spawnId, earners, run.Clock()) then
		local eligible = {}
		for _, userId in earners do eligible[userId] = true end
		for userId, drop in Crews.rollDrops(run.Rng, eligible) do
			run.Api.GrantDrop(userId, drop)
		end
	end
end

local function quote(run: Run, player: Player): (Dialogue.RumourQuote?, string?)
	if not livePlayer(run, player) then return nil, Crews.Lines.None end
	local crew = run.Scheduler:live("AridBasin")
	if not crew then return nil, Crews.Lines.None end
	local line = Crews.rumourText(Crews.Regions[crew.Region], crew.Site)
	local function valid(): (boolean, string?)
		local map = Workspace:FindFirstChild(Overworld.Root)
		if active ~= run or run.Scheduler:live(crew.Region) ~= crew or not map or not regionReady(map, crew.Region)
			or (crew.State == "Waiting" and run.Clock() - crew.PickedAt >= Crews.WaitMax) then
			return false, Crews.Lines.Gone
		end
		if crew.State == "Raised" then
			local camp = run.Camps[crew.Id]
			if not camp or camp.Map ~= map or camp.Model.Parent ~= map or crew.EmptySince then -- empty: it is already being cleared away
				return false, Crews.Lines.Gone
			end
		end
		if crew.Buyers[player.UserId] and crew.State ~= "Cleared" then
			return false, line
		end
		return Crews.canBuy(crew, player.UserId)
	end
	local available, refusal = valid()
	if not available then return nil, refusal end
	return {
		Charge = function(profile)
			local stillAvailable, reason = valid()
			assert(stillAvailable, reason)
			Crews.chargeRumour(profile)
		end,
		Confirm = function()
			local stillAvailable, reason = valid()
			if not stillAvailable then return false, reason end
			crew.Buyers[player.UserId] = true
			crew.PickedAt = run.Clock() -- the buyer has the full waiting time; each player buys a crew once, so it ends
			return true, line
		end,
		Refund = function(profile)
			profile.qiEssence = math.min(Crews.MaxSafe, profile.qiEssence + Crews.Price)
		end,
	}, nil
end

function Service.CanBuyRumour(player: Player): boolean
	local run = active
	return run ~= nil and quote(run, player) ~= nil
end

local function sweep(run: Run)
	local map = Workspace:FindFirstChild(Overworld.Root)
	for _, camp in table.clone(run.Camps) do
		if camp.Map ~= map or camp.Model.Parent ~= map then
			unload(run, camp)
			run.Scheduler:retire(camp.Crew)
		end
	end
	if not map then return end
	local positions: { Vector3 } = {}
	for _, player in Players:GetPlayers() do
		local entity = livePlayer(run, player)
		if entity then table.insert(positions, entity.Root.Position) end
	end
	local sched = run.Scheduler
	local events = sched:step(run.Clock(), {
		Online = #positions,
		Ready = function(region) return regionReady(map, region) end,
		Nearest = function(x, z)
			local nearest = math.huge
			for _, position in positions do
				local dx, dz = position.X - x, position.Z - z
				nearest = math.min(nearest, math.sqrt(dx * dx + dz * dz))
			end
			return nearest
		end,
	})
	for _, event in events do
		if active ~= run then return end
		local crew = event.Crew
		local camp = run.Camps[crew.Id]
		if event.Kind == "Raise" then
			local model = Instance.new("Model")
			model.Name = crew.Id
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			model:SetAttribute(Crews.Attribute, crew.Site.Id)
			local created: Camp = { Crew = crew, Model = model, Map = map, SpawnIds = {} }
			run.Camps[crew.Id] = created
			local ok, problem = pcall(raise, run, created)
			if not ok and run.Camps[crew.Id] == created then
				unload(run, created)
				sched:retire(crew)
				warn("[RobberCrewService] Could not raise " .. crew.Id .. ": " .. tostring(problem))
			end
		elseif camp then
			unload(run, camp)
		end
	end
end

function Service.Start(api: Api, clock: (() -> number)?, random: Crews.Rng?)
	if not Overworld.Active or active then return end
	local now, rng = clock or os.clock, random or (Random.new() :: any)
	local run: Run = {
		Api = api, Clock = now, Rng = rng, Scheduler = Crews.newScheduler(Crews.Regions, rng, now()),
		Camps = {}, Foes = {}, Disconnectors = {},
	}
	local ok, problem = pcall(function()
		table.insert(run.Disconnectors, Characters.Subscribe(function(event)
			if active == run then onKO(run, event) end
		end))
		table.insert(run.Disconnectors, api.RegisterInteractable(function(_, position)
			for _, camp in run.Camps do
				local board = camp.Board
				if board and board:IsDescendantOf(Workspace) and (position - board.Position).Magnitude <= Crews.ReadDistance then
					return true, "CrewTally"
				end
			end
			return nil, nil
		end))
	end)
	if not ok then
		for _, disconnect in run.Disconnectors do disconnect() end
		error(problem)
	end
	active = run
	Dialogue.setRumour(function(player) return quote(run, player) end)
	task.spawn(function()
		while active == run do
			local swept, err = pcall(sweep, run)
			if not swept then warn("[RobberCrewService] Sweep failed: " .. tostring(err)) end
			task.wait(SWEEP)
		end
	end)
end

function Service.Destroy()
	local run = active
	if not run then return end
	active = nil
	Dialogue.setRumour(nil)
	for _, disconnect in run.Disconnectors do disconnect() end
	for _, camp in table.clone(run.Camps) do unload(run, camp) end
end

return Service
