--!strict
-- Footsteps and the body's other sounds (outputs/research/sfx-auditions-2026-12/SFX_AUDITIONS.md sections 7, 26, 28).
-- When ActorPose lands a foot, one step from that surface's take plays on the fighter's root. A floor with no take
-- keeps Roblox's default running sound; on ours that sound is muted, so a step never sounds twice. Also here: your
-- jump and landing, the flask, and a clip's Dig marker. Each plays only once its id is in PresentationAssets.Audio,
-- and until then today's sound (or silence) stays. SoundscapeController starts and stops this.
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local SfxCues = require(Shared.Shared.SfxCues)
local Audio = require(script.Parent.SpatialAudio)
local ActorPose = require(script.Parent.ActorPose)
local Assets = require(Shared.Shared.PresentationAssets)
local Scenes = require(Shared.Shared.AnselmScenes)

local Step = SfxCues.Step
local Footsteps = {}
local rng = Random.new()
local perModel: { [Model]: { Sound } } = setmetatable({}, { __mode = "k" }) :: any
local all: { Sound } = {}
local lastSlice: { [string]: number } = {}
local mutedVolume: { [Sound]: number } = setmetatable({}, { __mode = "k" }) :: any
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.IgnoreWater = true

-- Voices still sounding; SpatialAudio destroys a voice when its slice ends or its lifetime runs out.
local function sounding(list: { Sound }): number
	for i = #list, 1, -1 do
		if list[i].Parent == nil then table.remove(list, i) end
	end
	return #list
end

-- RbxCharacterSounds puts its "Running" loop on the root of player characters.
local function defaultRunning(root: BasePart, mute: boolean)
	local running = root:FindFirstChild("Running")
	if not running or not running:IsA("Sound") then return end
	if mute then
		if mutedVolume[running] == nil then mutedVolume[running] = running.Volume end
		running.Volume = 0
	else
		local volume = mutedVolume[running]
		if volume ~= nil then
			running.Volume = volume
			mutedVolume[running] = nil
		end
	end
end

-- The new step on water (off until Workspace.AsuraNewHitLooks): a short torn wake from this footprint back towards the last one, of broken
-- glints that lie across the watcher's view as on real water seen from low down. Never a ring: two a step, round every foot, they made
-- targets of both fighters (creator, 25 Dec 2026).
type Patch = { Pad: BasePart, Glints: ParticleEmitter, Drops: ParticleEmitter? }
local patches: { [number]: Patch } = {} -- one for each size and place: what an emitter is told also changes what it has already thrown
local before: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
local function patch(scale: number, n: number): Patch
	local key = scale * 10 + n
	local p = patches[key]
	if p and p.Pad.Parent then return p end
	local share = 1.25 - n * 0.3
	local pad = Instance.new("Part")
	pad.Name, pad.Anchored, pad.Transparency, pad.CanCollide, pad.CanQuery, pad.CanTouch, pad.CastShadow = "LakeStep", true, 1, false, false, false, false
	pad.Size = Vector3.new(2.6, 0.05, 1.5) * scale * share
	local function emitter(): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.LockedToPart, e.Orientation, e.Rotation = "rbxassetid://101037897911108", 0, false, Enum.ParticleOrientation.VelocityParallel, NumberRange.new(-90) -- turned, its top leads (measured in Studio); Size is half its width
		e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(Color3.fromRGB(206, 220, 226)), 0.45, 0.45
		e.Parent = pad
		return e
	end
	local g = emitter()
	g.EmissionDirection, g.Speed, g.SpreadAngle, g.Drag = Enum.NormalId.Right, NumberRange.new(-1.6, 1.6), Vector2.new(9, 0), 2
	g.Lifetime = NumberRange.new(0.25, 0.95)
	g.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15 * scale), NumberSequenceKeypoint.new(0.3, 0.48 * scale * share, 0.22 * scale * share), NumberSequenceKeypoint.new(1, 0.3 * scale * share) })
	g.Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.52), NumberSequenceKeypoint.new(1, 1.14, 0.2) })
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.15, 0.2, 0.2), NumberSequenceKeypoint.new(0.5, 0.5, 0.2), NumberSequenceKeypoint.new(1, 1) })
	local d = nil
	if n == 1 then
		d = emitter()
		d.EmissionDirection, d.SpreadAngle, d.Acceleration, d.Lifetime = Enum.NormalId.Top, Vector2.new(38, 38), Vector3.yAxis * -46, NumberRange.new(0.14, 0.34)
		d.Size, d.Speed, d.Transparency, d.Squash = NumberSequence.new(0.1 * scale, 0.03), NumberRange.new(4 * scale, 9 * scale), NumberSequence.new(0.15, 0.8), NumberSequence.new(0.52)
	end
	pad.Parent = Workspace.Terrain
	p = { Pad = pad, Glints = g, Drops = d }
	patches[key] = p
	return p
end
local function wake(model: Model, at: Vector3, scale: number)
	local last = before[model]
	before[model] = at
	local back = if last then last - at else Vector3.zero
	if back.Magnitude > 5 * scale then back = Vector3.zero end -- he has jumped or was moved
	local camera = Workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector * Vector3.new(1, 0, 1) else Vector3.zAxis
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.zAxis
	local size = math.clamp(math.round(scale * 2) / 2, 1, 2)
	for n = 1, 3 do -- denser at the foot, thin where he came from
		local p = patch(size, n)
		local spot = at + back * (n - 1) * 0.55 + look * size * rng:NextNumber(-0.3, 0.3) + look:Cross(Vector3.yAxis) * size * rng:NextNumber(-0.7, 0.7)
		p.Pad.CFrame = CFrame.lookAt(spot, spot + look) + Vector3.yAxis * 0.06
		p.Glints:Emit(12 - n * 3)
		if p.Drops then p.Drops:Emit(4) end
	end
end

-- A step on the stilled lake opens soft rings on the water. One emitter serves every step: rings stay where they were born.
local rings: ParticleEmitter? = nil
local function ripple(floor: RaycastResult?, model: Model)
	if not floor or floor.Instance:GetAttribute("AsuraStepSurface") ~= "Water" then return end
	if Workspace:GetAttribute("AsuraNewHitLooks") == true then return wake(model, floor.Position, model:GetScale()) end
	if Scenes.on() then return end -- no rings on his lake, in any form (the creator); torn water is the effects' work
	local e = rings
	if not e or not e.Parent then
		local spot = Instance.new("Attachment")
		spot.Name, spot.Parent = "LakeStepRings", Workspace.Terrain
		e = Instance.new("ParticleEmitter")
		e.Texture, e.Rate, e.LockedToPart = Assets.Textures.Shockwave, 0, false
		e.Orientation, e.EmissionDirection, e.Speed = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top, NumberRange.new(0.01)
		e.Lifetime, e.Rotation = NumberRange.new(0.8, 1.7), NumberRange.new(0, 360)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.4, 3.4), NumberSequenceKeypoint.new(1, 6) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(Color3.fromRGB(176, 192, 200)), 0.1, 1
		e.Parent = spot
		rings = e
	end
	(e.Parent :: Attachment).WorldPosition = floor.Position + Vector3.yAxis * 0.05
	e:Emit(2)
end

function Footsteps.plant(model: Model, root: BasePart, _side: string, at: Vector3)
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - at).Magnitude > Step.RollOffMax then return end
	ray.FilterDescendantsInstances = { model }
	local hit = Workspace:Raycast(at + Vector3.yAxis, Vector3.yAxis * -4, ray)
	ripple(hit, model)
	local key = if hit then SfxCues.stepKey(SfxCues.surfaceOf(hit.Instance:GetAttribute("AsuraStepSurface"), hit.Material.Name)) else nil
	defaultRunning(root, key ~= nil)
	if not key then return end
	local regions = SfxCues.StepRegions[key]
	local mine = perModel[model]
	if not mine then
		mine = {}
		perModel[model] = mine
	end
	if sounding(mine) >= Step.PerCharacter or sounding(all) >= Step.Total then return end
	local index = SfxCues.pickStep(#regions, lastSlice[key], rng:NextNumber())
	lastSlice[key] = index
	local slice = regions[index]
	local pitch = rng:NextNumber(Step.PitchMin, Step.PitchMax)
	local own = model == Players.LocalPlayer.Character
	local sound = Audio.play(key, root, if own then Step.OwnVolume else Step.OtherVolume, false, pitch,
		(slice[2] - slice[1]) / pitch + Step.Margin, NumberRange.new(slice[1], slice[2]))
	if not sound then return end
	sound.RollOffMinDistance, sound.RollOffMaxDistance = Step.RollOffMin, Step.RollOffMax
	table.insert(mine, sound)
	table.insert(all, sound)
end

-- Boss steps come from the clips: each "Footfall" marker (value "L" or "R") plays the boss's step at that foot.
type Watch = { Links: { RBXScriptConnection }, Tracks: { [AnimationTrack]: RBXScriptConnection }, Animator: Animator? }
local watched: { [Model]: Watch } = {}
local lastFall: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local unsubscribe: { () -> () } = {}
local cameraController: any = nil

local function footAt(model: Model, side: string): Vector3?
	local foot = model:FindFirstChild(SfxCues.FootBone[side], true) or model:FindFirstChild(SfxCues.FootPart[side] or "", true)
	if foot and foot:IsA("Bone") then return foot.TransformedWorldCFrame.Position end
	if foot and foot:IsA("BasePart") then return foot.Position end
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

function Footsteps.footfall(model: Model, side: any)
	local last = lastFall[model]
	if not last then
		last = {}
		lastFall[model] = last
	end
	local now = os.clock()
	local cue = SfxCues.bossFootfall(model:GetAttribute("AsuraLookKey"), model:GetAttribute("AsuraBoss") == true, side,
		last[side], now)
	if not cue then return end
	last[side] = now
	local at = footAt(model, side)
	if not at then return end
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - at).Magnitude else 0
	if distance > cue.RollOffMax then return end
	local scale = model:GetScale()
	ray.FilterDescendantsInstances = { model }
	ripple(Workspace:Raycast(at + Vector3.yAxis, Vector3.yAxis * -4, ray), model)
	local volume, pitch = SfxCues.bossStepMix(cue, scale)
	local sound = Audio.at(cue.Key, at, volume)
	if sound then
		sound.PlaybackSpeed = pitch
		sound.RollOffMinDistance, sound.RollOffMaxDistance = 10, cue.RollOffMax
	end
	-- The camera only decays shake while it follows an own root; without one the impulses would stack.
	local own = cameraController and cameraController.State and cameraController.State:Own()
	if cue.Shake and own and own.Root and distance <= cue.ShakeReach then
		cameraController:Impulse(Vector3.yAxis,
			cue.Shake * (1 - distance / cue.ShakeReach) * math.clamp(scale / cue.BaseScale, 0.5, 3))
	end
end

-- A walking boss whose clips carry no markers (cue.Feet): each frame, does either foot come to rest?
local gaits: { [Model]: { L: any, R: any } } = setmetatable({}, { __mode = "k" }) :: any
local function readFeet(dt: number)
	for model in watched do
		local cue = SfxCues.BossStep[model:GetAttribute("AsuraLookKey") :: any]
		local root = model.PrimaryPart
		if not cue or not cue.Feet or not root or model:GetAttribute("AsuraBoss") ~= true
			or (cue.Phase and (model:GetAttribute("AsuraBossPhase") or 1) ~= cue.Phase) then continue end
		local gait = gaits[model]
		if not gait then
			gait = { L = {}, R = {} }
			gaits[model] = gait
		end
		for side, name in SfxCues.FootPart do
			local foot = model:FindFirstChild(name)
			if foot and foot:IsA("BasePart") then
				local height = root.CFrame:PointToObjectSpace(foot.Position).Y / model:GetScale()
				if SfxCues.footLanded(gait[side], height, dt) then Footsteps.footfall(model, side) end
			end
		end
	end
end

local function detach(model: Model)
	local watch = watched[model]
	if not watch then return end
	watched[model] = nil
	for _, link in watch.Links do link:Disconnect() end
	for _, link in watch.Tracks do link:Disconnect() end
end

-- A clip's "Dig" marker (the grave robbers' digging): the shovel bite at the part the marker names, else ahead of the root.
function Footsteps.dig(model: Model, value: any)
	if Audio.id(SfxCues.Dig.Key) == "" then return end
	local part = if type(value) == "string" and value ~= "" then model:FindFirstChild(value, true) else nil
	local root = model.PrimaryPart
	local at = if part and part:IsA("BasePart") then part.Position elseif root then root.Position + root.CFrame.LookVector * 2 else nil
	local camera = Workspace.CurrentCamera
	if not at or (camera and (camera.CFrame.Position - at).Magnitude > SfxCues.Dig.RollOffMax) then return end
	local sound = Audio.at(SfxCues.Dig.Key, at, SfxCues.Dig.Volume)
	if sound then
		sound.PlaybackSpeed = rng:NextNumber(0.95, 1.05)
		sound.RollOffMinDistance, sound.RollOffMaxDistance = 6, SfxCues.Dig.RollOffMax
	end
end

-- A clip's "Sfx" marker: the sound its Value names, at the root; an unknown key plays nothing (Audio.at returns nil).
function Footsteps.clipSfx(model: Model, value: any)
	local root = model.PrimaryPart
	if type(value) ~= "string" or not root then return end
	local cue = SfxCues.ClipSfx
	local sound = Audio.at(value, root.Position, cue.Volume)
	if sound then sound.RollOffMinDistance, sound.RollOffMaxDistance = cue.RollOffMin, cue.RollOffMax end
end

local function attach(entity: any)
	local model = entity.Model
	if not model or watched[model] then return end
	local watch: Watch = { Links = {}, Tracks = setmetatable({}, { __mode = "k" }) :: any, Animator = nil }
	watched[model] = watch
	local function track(played: AnimationTrack)
		if watch.Tracks[played] then return end -- a track replayed keeps its one connection
		watch.Tracks[played] = played:GetMarkerReachedSignal("Footfall"):Connect(function(side)
			Footsteps.footfall(model, side)
		end)
		local dig = played:GetMarkerReachedSignal("Dig"):Connect(function(value) Footsteps.dig(model, value) end)
		local sfx = played:GetMarkerReachedSignal("Sfx"):Connect(function(value) Footsteps.clipSfx(model, value) end)
		played.Stopped:Once(function() dig:Disconnect(); sfx:Disconnect() end)
	end
	local function hook(item: Instance)
		if watch.Animator or not item:IsA("Animator") then return end
		watch.Animator = item
		table.insert(watch.Links, item.AnimationPlayed:Connect(track))
		for _, playing in item:GetPlayingAnimationTracks() do track(playing) end
	end
	local found = model:FindFirstChildWhichIsA("Animator", true)
	if found then hook(found) else table.insert(watch.Links, model.DescendantAdded:Connect(hook)) end
	table.insert(watch.Links, model.Destroying:Connect(function() detach(model) end))
end

-- Your jump and landing replace RbxCharacterSounds' "Jumping" and "Landing" once their ids exist.
local bodyLinks: { RBXScriptConnection } = {}
local function body(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then return end
	local airborne = 0
	table.insert(bodyLinks, humanoid.StateChanged:Connect(function(_, new)
		-- Mute the stock sound whose replacement has an id; the first state change comes at spawn, before any jump.
		for stock, key in { Jumping = SfxCues.Body.Jump, Landing = SfxCues.Body.Land } do
			local sound = root:FindFirstChild(stock)
			if sound and sound:IsA("Sound") and Audio.id(key) ~= "" then sound.Volume = 0 end
		end
		local key = SfxCues.bodyKey(new.Name, airborne, os.clock())
		if new == Enum.HumanoidStateType.Jumping or (new == Enum.HumanoidStateType.Freefall and airborne == 0) then
			airborne = os.clock()
		elseif new == Enum.HumanoidStateType.Landed then
			airborne = 0
		end
		if key and Audio.id(key) ~= "" then
			Audio.play(key, root, SfxCues.Body.Volume, false, rng:NextNumber(0.96, 1.04), 1.2)
		end
	end))
end

-- The flask: the drink while the server's HealDrink cue runs, the heal as it lands, the drink cut if interrupted.
local drinking: { [number]: Sound } = {}
local function flask(state: any, cue: any)
	local kind = cue.Kind
	if kind ~= "HealDrink" and kind ~= "HealComplete" and kind ~= "HealInterrupted" then return end
	local playing = drinking[cue.Source]
	if playing then
		drinking[cue.Source] = nil
		if kind ~= "HealComplete" then playing:Destroy() end
	end
	if kind == "HealInterrupted" then return end
	local key = if kind == "HealDrink" then SfxCues.Body.Drink else SfxCues.Body.Heal
	local entity = state:Get(cue.Source)
	if not entity or not entity.Root or Audio.id(key) == "" then return end
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - entity.Root.Position).Magnitude > Step.RollOffMax then return end
	local sound = Audio.play(key, entity.Root, SfxCues.Body.Volume, false, 1, 2)
	if sound and kind == "HealDrink" then drinking[cue.Source] = sound end
end

function Footsteps.start(state: any?, camera: any?)
	cameraController = camera
	local player = Players.LocalPlayer
	table.insert(bodyLinks, player.CharacterAdded:Connect(body))
	if player.Character then task.spawn(body, player.Character) end
	if state then table.insert(unsubscribe, state:OnCue(function(cue: any) flask(state, cue) end)) end
	if state then
		for _, entity in state.Entities do attach(entity) end
		table.insert(unsubscribe, state:OnEntityAdded(attach))
		table.insert(unsubscribe, state:OnEntityRemoved(function(entity: any) detach(entity.Model) end))
	end
	local stepped = RunService.PreRender:Connect(readFeet)
	table.insert(unsubscribe, function() stepped:Disconnect() end)
	ActorPose.OnPlant = Footsteps.plant
	-- A fresh Sound takes 0.3 to 0.5 s to load; load both takes now so the first steps are not late.
	-- Preload Sound instances: a bare id string is fetched untyped and fails "Asset type does not match requested type".
	task.spawn(function()
		local sounds = {}
		local function add(key: string)
			local id = Audio.id(key)
			if id == "" then return end
			local sound = Instance.new("Sound")
			sound.SoundId = id
			table.insert(sounds, sound)
		end
		for key in SfxCues.StepRegions do add(key) end
		for _, cue in SfxCues.BossStep do add(cue.Key) end
		for _, key in { SfxCues.Body.Jump, SfxCues.Body.Land, SfxCues.Body.Drink, SfxCues.Body.Heal, SfxCues.Dig.Key } do add(key) end
		if #sounds > 0 then pcall(ContentProvider.PreloadAsync, ContentProvider, sounds) end
		for _, sound in sounds do sound:Destroy() end
	end)
end

function Footsteps.stop()
	if ActorPose.OnPlant == Footsteps.plant then ActorPose.OnPlant = nil end
	for _, cancel in unsubscribe do cancel() end
	table.clear(unsubscribe)
	for _, link in bodyLinks do link:Disconnect() end
	table.clear(bodyLinks)
	table.clear(drinking)
	for model in watched do detach(model) end
	cameraController = nil
	for running, volume in mutedVolume do
		if running.Parent then running.Volume = volume end
	end
	table.clear(mutedVolume)
	if rings and rings.Parent then rings.Parent:Destroy() end
	rings = nil
end

return Footsteps
