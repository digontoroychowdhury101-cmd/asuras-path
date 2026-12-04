--!nonstrict
-- Titan Underhall shell: Play-session view for QA (Studio only; nothing is saved or published).
-- Client half of tools/qa/underhall_play_view.py (injected as a LocalScript). Usage and the shot list are in that docstring.
-- 1. Enters the world the way a player does: a real mouse click on "Begin Journey" (VirtualInputManager). That button's
--    Activated fires the menu choice (src/client/Controllers/TitleScreen.luau:86, :135), then Title.Run returns and
--    Bootstrap.client.luau:270-282 opens Creation for a newcomer and Prologue.Play. The script clicks "Enter the Path"
--    (CharacterCreation Confirm), clicks "Understood" when it appears, and skips the prologue with Space.
-- 2. Fires Ready to the server (UnderhallPlayView.server.luau), which moves the player into the hall.
-- 3. For each ReplicatedStorage UnderhallShot change, sets that named camera preset on the Last render step, after the
--    game camera. Hides the HUD and the player's body while a preset is on; "" releases the camera.
-- Early-returns outside Studio.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Workspace = game:GetService("Workspace")

if not RunService:IsStudio() then return end
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local remote = ReplicatedStorage:WaitForChild("UnderhallPlayView", 900)
if not remote then return end

local BIND = "UnderhallPlayView"
-- Eye and look points are relative to the hall origin (Roblox axes). South is -Z (the entrance side), north is +Z.
local SHOTS = {
	nave = { eye = Vector3.new(0, 9, -112), look = Vector3.new(0, 24, 60), fov = 70 }, -- from the south end, looking north up the nave
	oculus = { eye = Vector3.new(-8, 4, 44), look = Vector3.new(-8, 66, 72), fov = 70 }, -- looking up through the oculus to the lip
	haunch = { eye = Vector3.new(96, 10, -46), look = Vector3.new(131, 34, -20.4), fov = 70 }, -- east wall, the haunch join
	dais = { eye = Vector3.new(0, 9, 62), look = Vector3.new(0, 10, -112), fov = 70 }, -- dais area, back toward the entrance
}

local function log(text: string)
	print("[UnderhallPlayView] " .. text)
end

-- A real click at the centre of a GUI object, with the topbar inset added for GUIs that do not ignore it.
local function clickGui(object: GuiObject)
	local screen = object:FindFirstAncestorWhichIsA("ScreenGui")
	local inset = GuiService:GetGuiInset()
	local offset = if screen and not screen.IgnoreGuiInset then Vector2.new(inset.X, inset.Y) else Vector2.zero
	local at = object.AbsolutePosition + object.AbsoluteSize / 2 + offset
	VirtualInputManager:SendMouseMoveEvent(at.X, at.Y, game)
	task.wait(0.15)
	VirtualInputManager:SendMouseButtonEvent(at.X, at.Y, 0, true, game, 1)
	task.wait(0.08)
	VirtualInputManager:SendMouseButtonEvent(at.X, at.Y, 0, false, game, 1)
end

local function findButton(root: Instance, text: string): TextButton?
	for _, d in root:GetDescendants() do
		if d:IsA("TextButton") and d.Text == text and d.Visible and d.AbsoluteSize.X > 0 then
			return d
		end
	end
	return nil
end

local function pressSpace()
	VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
	task.wait(0.05)
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
end

-- Title, then Creation (newcomers only), then the prologue veil. Ends with Ready once the character exists.
local function enterWorld()
	log("waiting for the title")
	local began = false
	local deadline = os.clock() + 300
	while os.clock() < deadline and not began do
		local title = gui:FindFirstChild("AsuraTitle")
		local begin = if title and title.Enabled then findButton(title, "Begin Journey") else nil
		if begin and begin.TextTransparency <= 0.05 then
			task.wait(0.6) -- let the menu finish fading in
			log("clicking Begin Journey")
			clickGui(begin)
			began = true
		else
			task.wait(0.25)
		end
	end
	if not began then
		log("no title seen; continuing from the current state")
	end

	local last: { [string]: number } = {}
	local quiet = 0
	local limit = os.clock() + 240
	while os.clock() < limit do
		local creation = gui:FindFirstChild("AsuraCreation")
		local confirm = if creation then findButton(creation, "Enter the Path") else nil
		local understood = findButton(gui, "Understood")
		if confirm and os.clock() - (last.confirm or 0) > 2 then
			last.confirm = os.clock()
			log("clicking Enter the Path")
			clickGui(confirm)
		end
		if understood and os.clock() - (last.understood or 0) > 2 then
			last.understood = os.clock()
			log("clicking Understood")
			clickGui(understood)
		end
		if gui:FindFirstChild("AsuraPrologue") and os.clock() - (last.skip or 0) > 4 then
			last.skip = os.clock()
			pressSpace()
		end
		local busy = gui:FindFirstChild("AsuraTitle") or gui:FindFirstChild("AsuraCreation") or gui:FindFirstChild("AsuraPrologue")
		quiet = if busy then 0 else quiet + 1
		if quiet >= 8 then
			break
		end
		task.wait(0.25)
	end

	local characterBy = os.clock() + 60
	repeat
		task.wait(0.25)
	until (player.Character and player.Character:FindFirstChild("HumanoidRootPart")) or os.clock() > characterBy
	remote:FireServer("Ready")
	log("Ready sent; waiting for the hall")
end

-- Camera presets. `current` is the preset on screen; `hidden` lists GUIs and billboards turned off for the shot.
local current, currentName, origin = nil, nil, nil
local bound = false
local hidden: { Instance } = {}

local function hideWorld()
	for _, child in gui:GetChildren() do
		if child:IsA("ScreenGui") and child.Enabled then
			child.Enabled = false
			table.insert(hidden, child)
		end
	end
	local character = player.Character
	if character then
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 1
			elseif d:IsA("BillboardGui") and d.Enabled then
				d.Enabled = false
				table.insert(hidden, d)
			end
		end
	end
end

local function release()
	current, currentName = nil, nil
	if bound then
		bound = false
		RunService:UnbindFromRenderStep(BIND)
	end
	for _, item in hidden do
		if item.Parent and item:IsA("ScreenGui") then item.Enabled = true end
		if item.Parent and item:IsA("BillboardGui") then item.Enabled = true end
	end
	table.clear(hidden)
	local character = player.Character
	if character then
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") then d.LocalTransparencyModifier = 0 end
		end
	end
	pcall(function() player.ReplicationFocus = nil end)
	local cam = Workspace.CurrentCamera
	if cam then cam.CameraType = Enum.CameraType.Custom end
	log("camera released to the player")
end

local function step()
	local shot = current
	local cam = Workspace.CurrentCamera
	if not shot or not origin or not cam then return end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = shot.fov
	cam.CFrame = CFrame.lookAt(origin + shot.eye, origin + shot.look)
	hideWorld()
end

local function apply(name: any)
	if name == nil or name == "" then
		if currentName then release() end
		return
	end
	local shot = SHOTS[name]
	if not shot then
		log("unknown shot " .. tostring(name))
		return
	end
	current, currentName = shot, name
	if not bound then
		bound = true
		-- Stream around the camera while the preset is on (client-writable; the server asks for the hall stream).
		pcall(function() player.ReplicationFocus = Workspace.CurrentCamera end)
		RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, step)
	end
	task.delay(0.3, function()
		if currentName == name then
			remote:FireServer("Live", name)
			log("shot live: " .. name)
		end
	end)
end

ReplicatedStorage:GetAttributeChangedSignal("UnderhallShot"):Connect(function()
	if ReplicatedStorage:GetAttribute("UnderhallReady") == true then
		apply(ReplicatedStorage:GetAttribute("UnderhallShot"))
	end
end)

enterWorld()

local waitHall = os.clock() + 1800
repeat
	task.wait(0.5)
until ReplicatedStorage:GetAttribute("UnderhallReady") == true or os.clock() > waitHall
if ReplicatedStorage:GetAttribute("UnderhallReady") ~= true then
	log("the hall never reported ready; check UnderhallStatus")
	return
end
origin = ReplicatedStorage:GetAttribute("UnderhallOrigin")
log("in the hall; presets: nave, oculus, haunch, dais")
apply(ReplicatedStorage:GetAttribute("UnderhallShot"))
