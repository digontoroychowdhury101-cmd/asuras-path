--!strict
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local BellSwing = require(Shared:WaitForChild("BellSwing") :: ModuleScript)
local InputMap = require(Shared:WaitForChild("InputMap") :: ModuleScript)

local TAG = "OssuaryBell"
local PROMPT_NAME = "OssuaryBellPrompt"
local BELL_NAMES: { [string]: string } = { GreatBell = "Great Bell", MourningBell = "Mourning Bell" }
local PLAYER_COOLDOWN = 1.0
local BELL_COOLDOWN = 0.8

type BellState = {
	prompt: ProximityPrompt,
	connection: RBXScriptConnection?,
	lastPull: number,
}

local Service = {}
local running = false
local bells: { [Instance]: BellState } = {}
local lastPlayerPull: { [number]: number } = {}
local connections: { RBXScriptConnection } = {}

local function swingTarget(model: Model): Model
	return BellSwing.resolveSwingTarget(model, model:GetChildren(), function(child: Instance)
		return child.ClassName, child.Name
	end) :: Model
end

-- The prompt's part: the still anchor BiomeDressingService puts outside a porch bell (PromptAnchor), else the bell part PromptPart names.
local function promptPart(model: Model): BasePart?
	local anchor = model:GetAttribute("PromptAnchor")
	if type(anchor) == "string" and anchor ~= "" then
		local part = model:FindFirstChild(anchor)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	local name = model:GetAttribute("PromptPart")
	if type(name) == "string" and name ~= "" then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part.Name == name then
				return part
			end
		end
	end
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

local function unbind(instance: Instance)
	local state = bells[instance]
	if not state then
		return
	end
	bells[instance] = nil
	if state.connection then
		state.connection:Disconnect()
	end
	state.prompt:Destroy()
end

local function bind(model: Instance)
	if not model:IsA("Model") or bells[model] then
		return
	end
	local part = promptPart(model)
	if not part then
		return
	end

	local bellId = model:GetAttribute("BellId")
	local id = if type(bellId) == "string" and bellId ~= "" then bellId else model.Name
	-- A Model without a PrimaryPart does not replicate its WorldPivot. The pivot belongs to what swings: the "Swing"
	-- sub-model when the bell has one (its rope stays still), else the whole bell.
	local swing = swingTarget(model)
	if not swing.PrimaryPart then
		swing:SetAttribute("BellRestPivot", swing:GetPivot())
	end
	if model:GetAttribute("RingStart") == nil then
		model:SetAttribute("RingStart", Workspace:GetServerTimeNow())
	end
	if model:GetAttribute("RingAmplitude") == nil then
		model:SetAttribute("RingAmplitude", 0)
	end

	local existing = part:FindFirstChild(PROMPT_NAME)
	local prompt = if existing and existing:IsA("ProximityPrompt") then existing else Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.ActionText = "Ring"
	prompt.ObjectText = BELL_NAMES[id] or id
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	InputMap.applyPrompt(prompt)

	local state: BellState = { prompt = prompt, lastPull = -math.huge }
	bells[model] = state
	state.connection = prompt.Triggered:Connect(function(player: Player)
		if bells[model] ~= state or prompt.Parent ~= part or not part:IsDescendantOf(model)
			or not model:IsDescendantOf(Workspace) then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildWhichIsA("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or humanoid.Health <= 0 or player:GetAttribute("AsuraDowned") == true or not root or not root:IsA("BasePart") then
			return
		end
		if (root.Position - part.Position).Magnitude > prompt.MaxActivationDistance + 4 then
			return
		end

		local now = Workspace:GetServerTimeNow()
		local userId = player.UserId
		if now - state.lastPull < BELL_COOLDOWN or now - (lastPlayerPull[userId] or -math.huge) < PLAYER_COOLDOWN then
			return
		end

		local defaults = BellSwing.defaultsFor(id) or BellSwing.DEFAULTS.GreatBell
		local damping = model:GetAttribute("Damping")
		local maxAngle = model:GetAttribute("MaxAngle")
		local ringStart = model:GetAttribute("RingStart")
		local amplitude = model:GetAttribute("RingAmplitude")
		local current = BellSwing.amplitudeAt(
			if type(ringStart) == "number" then now - ringStart else 0,
			if type(amplitude) == "number" then amplitude else 0,
			if type(damping) == "number" and damping > 0 and damping < math.huge then damping else defaults.damping
		)
		local newAmplitude = BellSwing.addRing(current,
			if type(maxAngle) == "number" and maxAngle >= 0 and maxAngle < math.huge then maxAngle else defaults.maxAngle)

		state.lastPull = now
		lastPlayerPull[userId] = now
		local swinging = swingTarget(model)
		if not swinging.PrimaryPart then
			swinging:SetAttribute("BellRestPivot", swinging:GetPivot())
		end
		model:SetAttribute("RingStart", now)
		model:SetAttribute("RingAmplitude", newAmplitude)
	end)
	prompt.Parent = part
end

function Service.Start()
	if running then
		return
	end
	running = true
	table.insert(connections, CollectionService:GetInstanceAddedSignal(TAG):Connect(bind))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(TAG):Connect(unbind))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		lastPlayerPull[player.UserId] = nil
	end))
	for _, instance in CollectionService:GetTagged(TAG) do
		bind(instance)
	end
end

function Service.Destroy()
	running = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for instance in bells do
		unbind(instance)
	end
	table.clear(lastPlayerPull)
end

return table.freeze(Service)
