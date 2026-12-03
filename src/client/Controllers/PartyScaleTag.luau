--!strict
local PartyScaleTag = { FadeSeconds = 0.4 }
local MAX_OPACITY = 0.85
local RANGE = 70
local SCAN_INTERVAL = 0.2

function PartyScaleTag.fadeProgress(progress: number, visible: boolean, dt: number): number
	local step = dt / PartyScaleTag.FadeSeconds
	return math.clamp(progress + (if visible then step else -step), 0, 1)
end

function PartyScaleTag.fadeOpacity(progress: number): number
	return MAX_OPACITY * progress * progress * (3 - 2 * progress)
end

type View = { gui: BillboardGui, label: TextLabel, anchor: BasePart, progress: number }

local function makeView(model: Model, anchor: BasePart): View
	local gui = Instance.new("BillboardGui")
	gui.Name = "PartyScaleTag"
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(106, 22)
	gui.StudsOffsetWorldSpace = Vector3.new(0, anchor.Size.Y / 2 + (if anchor.Name == "Head" then 1.5 else 3), 0)
	gui.LightInfluence = 0

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 15
	label.TextColor3 = Color3.fromRGB(246, 226, 183)
	label.TextStrokeColor3 = Color3.fromRGB(28, 22, 15)
	label.TextTransparency = 1
	label.TextStrokeTransparency = 1
	label.Parent = gui
	gui.Parent = model
	return { gui = gui, label = label, anchor = anchor, progress = 0 }
end

local function visibleSize(model: Model, origin: Vector3?): number?
	local size = model:GetAttribute("AsuraSizedFor")
	if not origin or type(size) ~= "number" or size < 2 or model:GetAttribute("AsuraDissolve") ~= nil then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and (root.Position - origin).Magnitude <= RANGE then
		return math.min(math.floor(size), 8) -- a boss counts every fighter sealed in with it, not just one party
	end
	return nil
end

function PartyScaleTag.Start(owner: LocalScript)
	local players = game:GetService("Players")
	local runService = game:GetService("RunService")
	local collection = game:GetService("CollectionService")
	local workspace = game:GetService("Workspace")
	local player = players.LocalPlayer
	local views: { [Model]: View } = {}
	local scanIn = 0

	local function discover(candidate: Instance, origin: Vector3)
		if candidate:IsA("Model") and not views[candidate] and candidate:IsDescendantOf(workspace)
			and visibleSize(candidate, origin) then
			local head = candidate:FindFirstChild("Head")
			local anchor = if head and head:IsA("BasePart") then head else candidate:FindFirstChild("HumanoidRootPart")
			if anchor and anchor:IsA("BasePart") then
				views[candidate] = makeView(candidate, anchor)
			end
		end
	end

	local step = runService.Heartbeat:Connect(function(dt: number)
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local origin = if root and root:IsA("BasePart") then root.Position else nil
		scanIn -= dt
		if origin and scanIn <= 0 then
			scanIn = SCAN_INTERVAL
			local world = workspace:FindFirstChild("AsurasPath")
			local entities = world and world:FindFirstChild("Entities")
			if entities then
				for _, candidate in entities:GetChildren() do
					discover(candidate, origin)
				end
			end
			for _, candidate in collection:GetTagged("AsuraEnemy") do
				discover(candidate, origin)
			end
		end
		for model, view in views do
			if not model:IsDescendantOf(workspace) or not view.anchor:IsDescendantOf(model) then
				view.gui:Destroy()
				views[model] = nil
				continue
			end
			local size = visibleSize(model, origin)
			view.progress = PartyScaleTag.fadeProgress(view.progress, size ~= nil, dt)
			if not size and view.progress == 0 then
				view.gui:Destroy()
				views[model] = nil
			else
				if size then view.label.Text = "Sized for " .. size end
				local opacity = PartyScaleTag.fadeOpacity(view.progress)
				view.label.TextTransparency = 1 - opacity
				view.label.TextStrokeTransparency = 1 - opacity * 0.9
			end
		end
	end)
	owner.Destroying:Once(function()
		step:Disconnect()
		for _, view in views do
			view.gui:Destroy()
		end
		table.clear(views)
	end)
end

return PartyScaleTag
