--!strict
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local BellSwing = require(Shared:WaitForChild("BellSwing") :: ModuleScript)
local Assets = require(Shared:WaitForChild("PresentationAssets") :: ModuleScript)
local controllers = assert(script.Parent):WaitForChild("AsurasPath"):WaitForChild("Controllers")
local Audio = require(controllers:WaitForChild("SpatialAudio") :: ModuleScript)

local TAG = "OssuaryBell"
local random = Random.new()
local audioIds: { [string]: string } = Assets.Audio
local warnedKeys: { [string]: boolean } = {}
local bound: { [Instance]: () -> () } = {}

local function numberOr(value: unknown, fallback: number): number
	return if type(value) == "number" and value > 0 and value < math.huge then value else fallback
end

local function soundPart(model: Model): BasePart?
	local promptPart: BasePart? = nil
	local promptName = model:GetAttribute("PromptPart")
	local firstPart: BasePart? = nil
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if part.Name == "Mouth" then
				return part
			end
			if promptPart == nil and part.Name == promptName then
				promptPart = part
			end
			firstPart = firstPart or part
		end
	end
	return promptPart or model.PrimaryPart or firstPart
end

local function swingTarget(model: Model): Model
	return BellSwing.resolveSwingTarget(model, model:GetChildren(), function(child: Instance)
		return child.ClassName, child.Name
	end) :: Model
end

local function bind(model: Instance)
	if not model:IsA("Model") or bound[model] then
		return
	end
	local boundAt = Workspace:GetServerTimeNow()
	local target = swingTarget(model)
	local rest: CFrame? = nil
	local authoredPivot: CFrame? = nil
	local render: RBXScriptConnection? = nil
	local ringStart: number? = nil
	local heardThrough = 0
	local sounds: { [Sound]: boolean } = {}
	local connections: { RBXScriptConnection } = {}

	local function stopAnimation()
		if render then
			render:Disconnect()
			render = nil
			if rest and target:IsDescendantOf(Workspace) then
				target:PivotTo(rest)
			end
		end
	end

	local function playStrike(rollOff: number)
		local soundKey = model:GetAttribute("SoundKey")
		local key = if type(soundKey) == "string" then soundKey else ""
		if not audioIds[key] or audioIds[key] == "" then
			if not warnedKeys[key] then
				warnedKeys[key] = true
				warn(string.format("[Bells] No audio ID in PresentationAssets for SoundKey %q", key))
			end
			return
		end
		local part = soundPart(model)
		if part then
			local sound = Audio.play(key, part, nil, false, 1 + random:NextNumber(-0.02, 0.02), "ClipLength")
			if sound then
				sound.RollOffMaxDistance = rollOff
				sounds[sound] = true
				sound.Destroying:Once(function()
					sounds[sound] = nil
				end)
			end
		end
	end

	local function refresh()
		if not model:IsDescendantOf(Workspace) then
			stopAnimation()
			return
		end
		local serverPivot = target:GetAttribute("BellRestPivot")
		if not target.PrimaryPart and typeof(serverPivot) == "CFrame" and serverPivot ~= authoredPivot then
			stopAnimation()
			target.WorldPivot = serverPivot
			authoredPivot = serverPivot
			rest = target:GetPivot()
		elseif not rest and target:FindFirstChildWhichIsA("BasePart", true) then
			rest = target:GetPivot()
		end

		local start = model:GetAttribute("RingStart")
		local amplitude = model:GetAttribute("RingAmplitude")
		local pivot = rest
		if not pivot or type(start) ~= "number" or type(amplitude) ~= "number" then
			stopAnimation()
			return
		end
		local bellId = model:GetAttribute("BellId")
		local defaults = BellSwing.defaultsFor(if type(bellId) == "string" then bellId else "") or BellSwing.DEFAULTS.GreatBell
		local period = numberOr(model:GetAttribute("Period"), defaults.period)
		local damping = numberOr(model:GetAttribute("Damping"), defaults.damping)
		local strikeValue = model:GetAttribute("StrikeAngle")
		local strikeAngle = if type(strikeValue) == "number" and strikeValue >= 0 and strikeValue < math.huge
			then strikeValue else defaults.strikeAngle
		local horizon = BellSwing.restTime(amplitude, damping, strikeAngle)
		if horizon <= 0 or Workspace:GetServerTimeNow() - start >= horizon then
			stopAnimation()
			return
		end
		if ringStart ~= start then
			ringStart = start
			-- A bell that just streamed in should skip strikes that already happened.
			heardThrough = math.max(0, boundAt - start)
		end
		local axisValue = model:GetAttribute("SwingAxis")
		local axis = if typeof(axisValue) == "Vector3" and axisValue.Magnitude > 0 then axisValue.Unit else Vector3.xAxis
		local strikes = BellSwing.strikes(amplitude, period, damping, strikeAngle, horizon)
		local nextStrike = 1
		while nextStrike <= #strikes and strikes[nextStrike] <= heardThrough do
			nextStrike += 1
		end

		if render then
			render:Disconnect()
		end
		render = RunService.RenderStepped:Connect(function()
			if not model:IsDescendantOf(Workspace) or (target ~= model and target.Parent ~= model) then
				stopAnimation()
				return
			end
			local elapsed = Workspace:GetServerTimeNow() - start
			while nextStrike <= #strikes and strikes[nextStrike] <= elapsed do
				nextStrike += 1
				playStrike(defaults.soundRollOff)
			end
			heardThrough = math.max(heardThrough, elapsed)
			if elapsed >= horizon then
				stopAnimation()
				return
			end
			local angle = BellSwing.angle(elapsed, amplitude, period, damping)
			target:PivotTo(pivot * CFrame.fromAxisAngle(axis, math.rad(angle)))
		end)
	end

	local pivotChanged = target:GetAttributeChangedSignal("BellRestPivot"):Connect(refresh)
	local function refreshTarget()
		local nextTarget = swingTarget(model)
		if nextTarget == target then
			return
		end
		-- Restoring a swinging parent also moves the child that just streamed in.
		local incomingPivot = if target == model and render and nextTarget:FindFirstChildWhichIsA("BasePart", true)
			then nextTarget:GetPivot() else nil
		stopAnimation()
		if incomingPivot then
			nextTarget:PivotTo(incomingPivot)
		end
		pivotChanged:Disconnect()
		target = nextTarget
		rest = nil
		authoredPivot = nil
		pivotChanged = target:GetAttributeChangedSignal("BellRestPivot"):Connect(refresh)
		refresh()
	end

	bound[model] = function()
		stopAnimation()
		pivotChanged:Disconnect()
		for _, connection in connections do
			connection:Disconnect()
		end
		for sound in sounds do
			Audio.stop(sound)
		end
	end
	for _, attribute in { "RingStart", "RingAmplitude" } do
		table.insert(connections, model:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	table.insert(connections, model.ChildAdded:Connect(refreshTarget))
	table.insert(connections, model.ChildRemoved:Connect(refreshTarget))
	table.insert(connections, model.DescendantAdded:Connect(function(descendant: Instance)
		if not rest and descendant:IsA("BasePart") and (target == model or descendant:IsDescendantOf(target)) then
			refresh()
		end
	end))
	refresh()
end

local function unbind(instance: Instance)
	local cleanup = bound[instance]
	if cleanup then
		bound[instance] = nil
		cleanup()
	end
end

-- The local player's rope pull (STYL trial). Off until BellPull holds an uploaded Animation ID.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local BellPull = require(Shared:WaitForChild("BellPull") :: ModuleScript)
local pullTrack: AnimationTrack? = nil
local pullCharacter: Model? = nil

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
	local id = BellPull.animationId
	if player ~= Players.LocalPlayer or not id or not BellPull.isBellPrompt(prompt.Name) then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildWhichIsA("Animator")
	if not character or not animator then
		return
	end
	if pullCharacter ~= character or not pullTrack then
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not ok or not track then
			return
		end
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		pullTrack, pullCharacter = track, character
	end
	local track = pullTrack :: AnimationTrack
	if not track.IsPlaying then
		track:Play(0.1)
	end
end)

CollectionService:GetInstanceAddedSignal(TAG):Connect(bind)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(unbind)
for _, instance in CollectionService:GetTagged(TAG) do
	bind(instance)
end
