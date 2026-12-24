--!strict
-- Runs in ReplicatedFirst without waiting for the shared HUD kit. The loading screen is the title's
-- 3D field: it builds the twilight scene (AsurasTitle.TitleScene) and starts its camera at once, shows
-- the name and status over it, and leaves the scene running in TitleScene.Live for the title menu.
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local IVORY = Color3.fromRGB(245, 237, 222)
local MUTED = Color3.fromRGB(190, 177, 155)
local BRONZE = Color3.fromRGB(225, 195, 145)
local ERROR = Color3.fromRGB(237, 155, 139)
local SERVER_GRACE = 20
local SERVER_GIVE_UP = 90 -- seconds before a server that never readied is reported as failed
local TIPS = {
	"Tap Guard just as a blow lands to deflect and crack your enemy's posture.",
	"Rest at an incense altar to set your checkpoint and refill your gourd.",
	"If you fall, reclaim your essence from your bloodstain.",
	"Break an enemy's posture, then use Heavy to deal a Deathblow.",
}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local gui = Instance.new("ScreenGui")
gui.Name = "AsurasPathLoading"
gui.DisplayOrder = 100
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false

-- A lacquer wash under the left third keeps the type legible over the bright horizon.
local wash = Instance.new("Frame")
wash.Name = "Wash"
wash.Size = UDim2.fromScale(0.62, 1)
wash.BackgroundColor3 = Color3.fromRGB(14, 13, 12)
wash.BorderSizePixel = 0
wash.Parent = gui
local washFade = Instance.new("UIGradient")
washFade.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.3),
	NumberSequenceKeypoint.new(0.6, 0.72),
	NumberSequenceKeypoint.new(1, 1),
})
washFade.Parent = wash

-- The veil is opaque until the field is built, then lifts to reveal it.
local background = Instance.new("Frame")
background.Name = "Veil"
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = Color3.fromRGB(14, 13, 12)
background.BorderSizePixel = 0
background.Parent = gui

local grade = Instance.new("UIGradient")
-- Lacquer black lifting faintly toward a warm dusk at the lower edge, the colour the title screen opens on.
grade.Rotation = 90
grade.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 150, 150)),
	ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 170)),
})
grade.Parent = background

local plate = Instance.new("Frame")
plate.Name = "TitlePlate"
plate.AnchorPoint = Vector2.new(0, 0.5)
plate.Position = UDim2.fromScale(0.10, 0.48)
plate.Size = UDim2.new(0.80, 0, 0, 164)
plate.BackgroundTransparency = 1
plate.Parent = background
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(900, 164)
limit.Parent = plate

local function caption(name: string, value: string, y: number, height: number, low: number, high: number, font: Enum.Font, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name, label.Text, label.Font, label.TextColor3 = name, value, font, color
	label.BackgroundTransparency = 1
	label.Position, label.Size = UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, height)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped, label.TextScaled = true, true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MinTextSize, fit.MaxTextSize = low, high
	fit.Parent = label
	label.Parent = plate
	return label
end

-- The engraved wordmark, shared with the title menu. The spaced Garamond line stays only as a fallback.
local titleFolder = ReplicatedFirst:WaitForChild("AsurasTitle", 5)
local sceneModule = titleFolder and titleFolder:FindFirstChild("TitleScene")
local okWordmark, SceneLib = false, nil :: any
if sceneModule and sceneModule:IsA("ModuleScript") then
	okWordmark, SceneLib = pcall(require, sceneModule)
end
if okWordmark and SceneLib and SceneLib.wordmark then
	local _, fill, ornament = SceneLib.wordmark(plate, UDim2.new(0.76, 0, 0, 86))
	fill.ImageTransparency, ornament.ImageTransparency = 0, 0
else
	caption("Title", "A\u{2009}S\u{2009}U\u{2009}R\u{2009}A\u{2009}'\u{2009}S\u{2009}\u{2009}\u{2009}P\u{2009}A\u{2009}T\u{2009}H", 0, 86, 30, 72, Enum.Font.Garamond, IVORY)
end

local function engravedLine(parent: Instance, name: string, position: UDim2, size: UDim2, transparency: number): Frame
	local line = Instance.new("Frame")
	line.Name, line.Position, line.Size = name, position, size
	line.BackgroundColor3, line.BackgroundTransparency, line.BorderSizePixel = BRONZE, transparency, 0
	line.Parent = parent
	return line
end

local rule = engravedLine(plate, "TitleRule", UDim2.fromOffset(0, 93), UDim2.new(0.76, 0, 0, 1), 0.5)
engravedLine(rule, "KnifeEdge", UDim2.fromOffset(0, 0), UDim2.fromOffset(54, 2), 0)
local status = caption("Status", "Preparing your fighter", 107, 28, 13, 16, Enum.Font.Gotham, MUTED)
local tip = caption("Hint", TIPS[1], 0, 42, 13, 16, Enum.Font.Gotham, MUTED)
tip.Parent = background
tip.AnchorPoint, tip.Position, tip.Size = Vector2.new(0, 1), UDim2.fromScale(0.10, 0.88), UDim2.new(0.80, 0, 0, 42)
local tipLimit = Instance.new("UISizeConstraint")
tipLimit.MaxSize = Vector2.new(640, 42)
tipLimit.Parent = tip

gui.Parent = playerGui
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- The field's sky, ground material and textures stream in after it is built. Shown at once, it opened on
-- a default blue sky, then a sky-coloured sheen along the far ground until the roughness maps arrived.
local FIELD_PRELOAD_CAP = 8 -- seconds; past this the veil lifts on whatever has arrived
local fieldPending = true

local function preloadField(scene: any)
	local started = os.clock()
	local function left(): number return FIELD_PRELOAD_CAP - (os.clock() - started) end
	-- The ground's material override lives in MaterialService, which replicates after ReplicatedFirst runs.
	while not game:IsLoaded() and left() > 0 do task.wait(0.1) end
	local content: { Instance } = { scene.Root }
	local sky = game:GetService("Lighting"):FindFirstChild("AsuraTitleSky")
	if sky then table.insert(content, sky) end
	local MaterialService = game:GetService("MaterialService")
	for _, material in { Enum.Material.Grass, Enum.Material.Slate } do
		local variant = MaterialService:FindFirstChild(MaterialService:GetBaseMaterialOverride(material), true)
		if variant then table.insert(content, variant) end
	end
	local done = false
	task.spawn(function()
		pcall(function() ContentProvider:PreloadAsync(content) end)
		done = true
	end)
	while not done and left() > 0 do task.wait(0.1) end
end

-- Build the field behind the veil. If anything fails, the veil simply stays, as the old plate did.
local function raiseField()
	local folder = ReplicatedFirst:WaitForChild("AsurasTitle", 10)
	if not folder then return end
	local okScene, TitleScene = pcall(require, folder:WaitForChild("TitleScene", 10) :: ModuleScript)
	local okMotion, TitleMotion = pcall(require, folder:WaitForChild("TitleMotion", 10) :: ModuleScript)
	if not (okScene and okMotion) then return end
	while not workspace.CurrentCamera do task.wait() end
	local built, scene = pcall(TitleScene.build)
	if not built then warn("Title field failed to build: " .. tostring(scene)); return end
	local stop = TitleMotion.start(scene, workspace.CurrentCamera)
	TitleScene.Live = { Scene = scene, Stop = stop }
	preloadField(scene)
	if not gui.Parent then return end
	TweenService:Create(background, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
end
task.spawn(function()
	local ok, err = pcall(raiseField)
	if not ok then warn("Title field failed: " .. tostring(err)) end
	fieldPending = false
end)

-- On ready, the loading text fades while the title menu fades in over the same field.
local function dissolve()
	local fade = TweenInfo.new(0.7, Enum.EasingStyle.Sine)
	for _, item in gui:GetDescendants() do
		if item:IsA("TextLabel") then
			TweenService:Create(item, fade, { TextTransparency = 1 }):Play()
		elseif item:IsA("ImageLabel") then
			TweenService:Create(item, fade, { ImageTransparency = 1 }):Play()
		elseif item:IsA("Frame") and item.BackgroundTransparency < 1 then
			TweenService:Create(item, fade, { BackgroundTransparency = 1 }):Play()
		end
	end
	task.delay(0.75, function() gui:Destroy() end)
end

-- Workspace.AsuraGroundFirst: the picture lifts only once this device itself has ground under the fighter, or after GROUND_GRACE.
local GROUND_GRACE = 15 -- seconds
local bodySince: number? = nil
local function standing(root: Instance): boolean
	if workspace:GetAttribute("AsuraGroundFirst") ~= true then return true end
	bodySince = bodySince or os.clock()
	if os.clock() - (bodySince :: number) > GROUND_GRACE then return true end
	if player.GameplayPaused or not root:IsA("BasePart") then return false end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character :: Instance }
	return workspace:Raycast(root.Position, Vector3.new(0, -24, 0), params) ~= nil
end

local started = os.clock()
local alive = true
script.Destroying:Once(function()
	alive = false
	gui:Destroy()
end)
while alive do
	local hud = playerGui:FindFirstChild("AsuraHUD")
	local character = player.Character
	if not fieldPending and player:GetAttribute("AsuraClientReady") == true and hud and hud:FindFirstChild("Vitals")
		and character and character:FindFirstChild("HumanoidRootPart") and standing(character.HumanoidRootPart) then
		dissolve()
		break
	end
	local elapsed = os.clock() - started
	local serverUp = workspace:GetAttribute("AsuraReady") == true
	-- A fresh server can take longer than the grace to build the world (Studio Play often does):
	-- say so plainly, and call it a failure only well past that.
	if not serverUp and elapsed > SERVER_GRACE and elapsed <= SERVER_GIVE_UP then
		status.Text = "The world is still being built" .. string.rep(".", math.floor(elapsed) % 4)
		status.TextColor3 = IVORY
	elseif not serverUp and elapsed > SERVER_GIVE_UP then
		status.Text = if RunService:IsStudio() then "Server failed to start. Check Studio Output." else "Server is not responding. Try rejoining."
		status.TextColor3 = ERROR
	else
		status.Text = if elapsed > 60 then "Still connecting to the game" else "Preparing your fighter" .. string.rep(".", math.floor(elapsed) % 4)
		status.TextColor3 = IVORY
	end
	tip.Text = TIPS[math.floor(elapsed / 6) % #TIPS + 1]
	task.wait(0.1)
end
