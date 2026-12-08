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

function Footsteps.start()
	ActorPose.OnPlant = Footsteps.plant
	-- A fresh Sound takes 0.3 to 0.5 s to load; load both takes now so the first steps are not late.
	task.spawn(function()
		local ids = {}
		for key in SfxCues.StepRegions do
			local id = Audio.id(key)
			if id ~= "" then table.insert(ids, id) end
		end
		if #ids > 0 then pcall(ContentProvider.PreloadAsync, ContentProvider, ids) end
	end)
end

function Footsteps.stop()
	if ActorPose.OnPlant == Footsteps.plant then ActorPose.OnPlant = nil end
	for running, volume in mutedVolume do
		if running.Parent then running.Volume = volume end
	end
	table.clear(mutedVolume)
end

return Footsteps
