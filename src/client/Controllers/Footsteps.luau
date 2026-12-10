--!strict
-- Footsteps (outputs/research/sfx-auditions-2026-12/SFX_AUDITIONS.md section 7). When ActorPose lands a foot on stone
-- or snow, one step from that surface's take plays on the fighter's root. Other floors keep Roblox's default running
-- sound; on ours that sound is muted, so a step never sounds twice. SoundscapeController starts and stops this.
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local SfxCues = require(Shared.Shared.SfxCues)
local Audio = require(script.Parent.SpatialAudio)
local ActorPose = require(script.Parent.ActorPose)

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

function Footsteps.plant(model: Model, root: BasePart, _side: string, at: Vector3)
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - at).Magnitude > Step.RollOffMax then return end
	ray.FilterDescendantsInstances = { model }
	local hit = Workspace:Raycast(at + Vector3.yAxis, Vector3.yAxis * -4, ray)
	local key = if hit then SfxCues.stepKey(hit.Material.Name) else nil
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
	local foot = model:FindFirstChild(SfxCues.FootBone[side], true)
	if foot and foot:IsA("Bone") then return foot.WorldPosition end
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

local function detach(model: Model)
	local watch = watched[model]
	if not watch then return end
	watched[model] = nil
	for _, link in watch.Links do link:Disconnect() end
	for _, link in watch.Tracks do link:Disconnect() end
end

local function attach(entity: any)
	local model = entity.Model
	if not model or watched[model] or not SfxCues.BossStep[model:GetAttribute("AsuraLookKey") :: any] then return end
	local watch: Watch = { Links = {}, Tracks = setmetatable({}, { __mode = "k" }) :: any, Animator = nil }
	watched[model] = watch
	local function track(played: AnimationTrack)
		if watch.Tracks[played] then return end -- a track replayed keeps its one connection
		watch.Tracks[played] = played:GetMarkerReachedSignal("Footfall"):Connect(function(side)
			Footsteps.footfall(model, side)
		end)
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

function Footsteps.start(state: any?, camera: any?)
	cameraController = camera
	if state then
		for _, entity in state.Entities do attach(entity) end
		table.insert(unsubscribe, state:OnEntityAdded(attach))
		table.insert(unsubscribe, state:OnEntityRemoved(function(entity: any) detach(entity.Model) end))
	end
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
		if #sounds > 0 then pcall(ContentProvider.PreloadAsync, ContentProvider, sounds) end
		for _, sound in sounds do sound:Destroy() end
	end)
end

function Footsteps.stop()
	if ActorPose.OnPlant == Footsteps.plant then ActorPose.OnPlant = nil end
	for _, cancel in unsubscribe do cancel() end
	table.clear(unsubscribe)
	for model in watched do detach(model) end
	cameraController = nil
	for running, volume in mutedVolume do
		if running.Parent then running.Volume = volume end
	end
	table.clear(mutedVolume)
end

return Footsteps
