--!nonstrict
-- Studio-only client half of tools/qa/TitanFightCheck.server.luau (Combat Systems, 10 Dec 2026). Once the Titan is in the
-- world, holds the camera behind the player looking at him, so a recording shows his size against the player and each
-- attack as the player would face it. A test client still sits at the title, so its screens are hidden; the player list
-- (the account name) is hidden too. In the move phase it walks the player in a circle round him. Nothing is saved.
-- In the answer phase the server sends hop orders (TitanFightQA_Hop: server times): at each, a jump, the double jump at its
-- peak and a glide, with the movement controller's own numbers (CombatSettings.Movement, MovementMath.doubleJump).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
if not Run:IsStudio() then return end
local player = Players.LocalPlayer

local function titan(): Model?
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("AsuraEncounter") == "SlumberingTitan" and d:FindFirstChildOfClass("Humanoid") then return d end
	end
	return nil
end
local model
repeat task.wait(1); model = if RS:GetAttribute("TitanFightQA_Status") then titan() else nil until model
local root = model:WaitForChild("HumanoidRootPart")
pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
local camera = workspace.CurrentCamera
local walking = false
Run:BindToRenderStep("TitanFightQACamera", Enum.RenderPriority.Last.Value + 1, function()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if gui then for _, g in gui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled = false end end end
	local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (me and root.Parent) then return end
	camera.CameraType = Enum.CameraType.Scriptable
	local away = (me.Position - root.Position) * Vector3.new(1, 0, 1)
	local back = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	-- 34 studs behind the player and 14 up, looking between the player's head and his chest: both in frame, his height read
	camera.CFrame = CFrame.lookAt(me.Position + back * 34 + Vector3.yAxis * 14, me.Position:Lerp(root.Position, 0.45) + Vector3.yAxis * 10)
	-- The move phase: walk a circle round him at 24 studs, steering back toward that radius
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	local walk = RS:GetAttribute("TitanFightQA_Status") == "run:move"
	if humanoid and walk then
		local out = Vector3.new(-back.Z, 0, back.X) + back * math.clamp((24 - away.Magnitude) / 8, -1, 1)
		humanoid:Move(out.Unit)
	elseif humanoid and walking then
		humanoid:Move(Vector3.zero) -- the phase is over: stand still again
	end
	walking = walk
end)

local Movement = require(RS:WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("CombatSettings")).Movement
local function hop(glide: number)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and me) then return end
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	repeat Run.PreSimulation:Wait() until me.AssemblyLinearVelocity.Y <= 0 -- the jump's peak
	local v = me.AssemblyLinearVelocity
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall) -- as MovementController does for its double jump
	me.AssemblyLinearVelocity = Vector3.new(v.X, Movement.DoubleJumpUp, v.Z)
	task.wait(0.05)
	repeat Run.PreSimulation:Wait() until me.AssemblyLinearVelocity.Y <= 0
	local untilT = os.clock() + glide
	while os.clock() < untilT and humanoid.FloorMaterial == Enum.Material.Air do
		v = me.AssemblyLinearVelocity
		me.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, -Movement.GlideFallSpeed), v.Z) -- MovementMath.glide's fall cap
		Run.PreSimulation:Wait()
	end
end
RS:GetAttributeChangedSignal("TitanFightQA_Hop"):Connect(function()
	local order = game:GetService("HttpService"):JSONDecode(RS:GetAttribute("TitanFightQA_Hop") or "{}")
	for _, at in order.at or {} do
		task.wait(math.max(0, at - workspace:GetServerTimeNow()))
		hop(order.glide or 0.45)
		while player.Character and player.Character:FindFirstChildOfClass("Humanoid").FloorMaterial == Enum.Material.Air do task.wait() end
	end
end)
