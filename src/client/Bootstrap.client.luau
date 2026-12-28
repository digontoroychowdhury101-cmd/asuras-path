--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/AsurasPathClient
-- Asura's Path master client entry. Mounts the replication mirror and the presentation stack in
-- dependency order (WorldState -> Camera -> Input -> GameFeel -> Interface -> Colosseum), binds a
-- single render step after the camera, connects the server replication and account receivers, and
-- owns the outgoing ActionIntent sequence.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath", 15)
assert(Shared, "AsurasPath shared folder did not replicate")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local timeout: number = Config.Runtime.DependencyTimeoutSeconds
local parent = script.Parent
assert(parent, "Client bootstrap has no parent")
local root = parent:WaitForChild("AsurasPath", timeout)
assert(root, "Client controller folder did not replicate")
local controllers = root:WaitForChild("Controllers", timeout)
assert(controllers, "Client controllers did not replicate")

local WorldState = require(controllers:WaitForChild("WorldStateController", timeout) :: ModuleScript)
local Camera = require(controllers:WaitForChild("CameraController", timeout) :: ModuleScript)
local Input = require(controllers:WaitForChild("InputController", timeout) :: ModuleScript)
local Movement = require(controllers:WaitForChild("MovementController", timeout) :: ModuleScript)
local Environment = require(controllers:WaitForChild("EnvironmentController", timeout) :: ModuleScript)
local Weather = require(controllers:WaitForChild("WeatherController", timeout) :: ModuleScript)
local Soundscape = require(controllers:WaitForChild("SoundscapeController", timeout) :: ModuleScript)
local GameFeel = require(controllers:WaitForChild("GameFeelController", timeout) :: ModuleScript)
local Sanguine = require(controllers:WaitForChild("SanguineController", timeout) :: ModuleScript)
local Interface = require(controllers:WaitForChild("InterfaceController", timeout) :: ModuleScript)
local Colosseum = require(controllers:WaitForChild("ColosseumController", timeout) :: ModuleScript)
local Objective = require(controllers:WaitForChild("ObjectiveController", timeout) :: ModuleScript)
local ControlsCard = require(controllers:WaitForChild("ControlsCard", timeout) :: ModuleScript)
local SpellController = require(controllers:WaitForChild("SpellController", timeout) :: ModuleScript)
local Dialogue = require(controllers:WaitForChild("DialogueController", timeout) :: ModuleScript)
local Wagers = require(controllers:WaitForChild("WagerController", timeout) :: ModuleScript)
local Mastery = require(controllers:WaitForChild("MasteryEffects", timeout) :: ModuleScript)
local Prologue = require(controllers:WaitForChild("PrologueController", timeout) :: ModuleScript)
local Opening = require(controllers:WaitForChild("OpeningController", timeout) :: ModuleScript)
local EndingScene = require(controllers:WaitForChild("EndingController", timeout) :: ModuleScript)
local PauseMenu = require(controllers:WaitForChild("PauseMenu", timeout) :: ModuleScript)
local SakuraHud = require(controllers:WaitForChild("SakuraHud", timeout) :: ModuleScript)
local WorldMapView = require(controllers:WaitForChild("WorldMapController", timeout) :: ModuleScript)
local CoreGuiPolicy = require(controllers:WaitForChild("CoreGuiPolicy", timeout) :: ModuleScript)
local CombatHud = require(controllers:WaitForChild("CombatHud", timeout) :: ModuleScript)
local ThreatMarks = require(controllers:WaitForChild("ThreatMarks", timeout) :: ModuleScript)
local Tutorial = require(controllers:WaitForChild("TutorialController", timeout) :: ModuleScript)
local Handoff = require(controllers:WaitForChild("EncounterHandoffController", timeout) :: ModuleScript)
local CreatureMotion = require(controllers:WaitForChild("CreatureMotion", timeout) :: ModuleScript)
local DeviceLayout = require(controllers:WaitForChild("DeviceLayout", timeout) :: ModuleScript)
local LandscapeBudget = require(controllers:WaitForChild("LandscapeBudget", timeout) :: ModuleScript)
local FoliageWind = require(controllers:WaitForChild("FoliageWind", timeout) :: ModuleScript)
local ShenLake = require(controllers:WaitForChild("ShenLakeController", timeout) :: ModuleScript)
local BossGrip = require(controllers:WaitForChild("BossGrip", timeout) :: ModuleScript)
local ParryClash = require(controllers:WaitForChild("ParryClash", timeout) :: ModuleScript)
local TitleScreen = require(controllers:WaitForChild("TitleScreen", timeout) :: ModuleScript)
local Creation = require(controllers:WaitForChild("CharacterCreation", timeout) :: ModuleScript)
local LedgerPanel = require(controllers:WaitForChild("LedgerPanel", timeout) :: ModuleScript)
local PartyStrip = require(controllers:WaitForChild("PartyStrip", timeout) :: ModuleScript)
local GroundFx = require(controllers:WaitForChild("GroundFx", timeout) :: ModuleScript)
local FlaskFx = require(controllers:WaitForChild("FlaskFx", timeout) :: ModuleScript)
local StingerPlayer = require(controllers:WaitForChild("StingerPlayer", timeout) :: ModuleScript)
local ContactFx = require(controllers:WaitForChild("ContactFx", timeout) :: ModuleScript)
local HeavyFx = require(controllers:WaitForChild("HeavyFx", timeout) :: ModuleScript)
local FirmLook = require(controllers:WaitForChild("FirmLook", timeout) :: ModuleScript)
local SkarnStorm = require(Shared:WaitForChild("Shared", timeout):WaitForChild("SkarnStorm", timeout) :: ModuleScript)
local Overworld = require(Shared:WaitForChild("Shared", timeout):WaitForChild("Overworld", timeout) :: ModuleScript)
local Effects = require(Shared:WaitForChild("Shared"):WaitForChild("EffectsPreference") :: ModuleScript) :: any

local net = Shared:WaitForChild("Net", timeout)
assert(net, "Network folder did not replicate")
local actionRemote = net:WaitForChild("ActionIntent", timeout) :: RemoteEvent
local snapshotRemote = net:WaitForChild("StateSnapshots", timeout) :: RemoteEvent
local shopRemote = net:WaitForChild("ShopIntent", timeout) :: RemoteEvent
assert(actionRemote and snapshotRemote and shopRemote, "Combat remotes did not replicate")

local RENDER_STEP = "AsuraClient"
local MAX_SEQUENCE = 2147483647

local player = Players.LocalPlayer
local sequence = 0
local alive = true
local connections: { RBXScriptConnection } = {}

-- Outgoing intents carry a strictly increasing sequence and the client's server-clock press time;
-- the server reconciles that time against its own tick inside the lag-compensation window.
local function send(action: string, variant: string?, x: number?, z: number?, held: boolean?, time: number?): number
	if not alive then
		return 0
	end
	sequence = if sequence >= MAX_SEQUENCE then 1 else sequence + 1
	local packet: { [string]: any } = {
		seq = sequence,
		action = action,
		time = time or Workspace:GetServerTimeNow(),
	}
	if variant ~= nil then
		packet.variant = string.sub(variant, 1, 32)
	end
	if x ~= nil and z ~= nil then
		packet.x = math.clamp(x, -1, 1)
		packet.z = math.clamp(z, -1, 1)
	end
	if held ~= nil then
		packet.held = held
	end
	actionRemote:FireServer(packet)
	return sequence
end

-- Replication mirror first: every presentation controller reads fighters through it.
local state = WorldState.new(net)
local camera = Camera.new(state)
local movement = Movement.new(state, camera)
local input = Input.new(state, camera, send, movement)
local feel = GameFeel.new(state, camera)
local weather = Weather.new(state)
local environment = Environment.new(state, weather)
local soundscape = Soundscape.new(state, movement, weather, camera)
local ui = Interface.new(state, camera, input)
ui.TitleActive = true -- the loading screen's field is already up; the title clears this when it closes
local sanguine = Sanguine.new(state, ui) -- VFX-place visuals only; existing gameplay/camera/HUD stay authoritative.
local spells = SpellController.new(state, ui, net, camera)
local colosseum = Colosseum.new(state, input, ui, net)
local dialogue = Dialogue.new(camera,input,ui,state)
local ending = EndingScene.new(camera, input, ui) -- batch 22: the crossing, after the server records it
local wagers = Wagers.new(ui)
local mastery = Mastery.new(state,camera,ui)
local objective = Objective.new(state, ui)
local controls = ControlsCard.new(input, ui)
local pause = PauseMenu.new(camera, input, ui, shopRemote, controls, spells.Panel.Root)
local worldMap = WorldMapView.new(input, ui, state) -- M map; sets ui.OpenMap for a Respite entry
local sakura = SakuraHud.new(state, ui, pause, controls, worldMap)
local combatHud = CombatHud.new(state, camera, input, ui)
local threatMarks = ThreatMarks.new(state)
local tutorial = Tutorial.new(state, camera, movement, input, ui) -- sets ui.OnTraining (Respite: replay training)
local handoff = Handoff.new(state, camera, input, ui, function(action: string, variant: string?) send(action, variant) end) -- boss cutscene lock + skip
local creatures = CreatureMotion.new(state) -- procedural gait/wings/tail for creature bosses
-- Batch 25: touch/desktop HUD placement, safe-area insets, 44-pt touch targets, controller route to Respite.
local landscape = LandscapeBudget.new()
local foliageWind = FoliageWind.new(weather)
local shenLake = ShenLake.new(camera) -- Shen's lake trial: the crack, the gathering wind, the storm he waits in (win-106)
local devices = DeviceLayout.new(ui, input, { input.TouchGui, dialogue.View.Gui },
	{ Window = spells.Panel.Window, Hint = spells.Panel.Hint }, pause)
ui.OnPrologue = function() if Opening.on() then task.spawn(Opening.request, "Replay") else task.spawn(Prologue.Play, ui, input, camera, true) end end -- Respite: replay opening
Opening.Start(ui, camera)
-- Respite: appearance. The customisation screen previews and saves through LookIntent. It loads on
-- first use, so a place missing the screen, its rules or its remote boots normally and still gets
-- the first-run screen here.
ui.OnAppearance = function()
	task.spawn(function()
		local loaded, Customise = pcall(function(): any
			return require(controllers:WaitForChild("CharacterCustomise", 5) :: ModuleScript)
		end)
		local lookRemote = net:WaitForChild("LookIntent", 5) :: RemoteEvent?
		if loaded and lookRemote then
			Customise.Open(ui, input, camera, lookRemote)
		else
			warn("[Asura] customisation screen unavailable: " .. tostring(if loaded then "no LookIntent remote" else Customise))
			Creation.Open(ui, input, camera, shopRemote)
		end
	end)
end
local restoreCoreGui = CoreGuiPolicy.start(state) -- default health bar and player list off
local stopLedgerPanel = LedgerPanel.start()
local stopPartyStrip = PartyStrip.start(state, ui.Gui) -- the other party members beside the vitals
local stopGroundFx = GroundFx.start(state) -- dust from every planted foot, the player's jumps and landings
local stopFlaskFx = FlaskFx.start(state) -- the healing flask: jade mist while drinking, motes when the heal lands
local stopStingers = StingerPlayer.start(state, ui) -- the 22 musical stingers on boss beats and the player's big moments
local stopContactFx = ContactFx.start() -- each hit and guarded blow by its named combat cue (CUE_NAMES.md)
local stopHeavyFx = HeavyFx.start(state) -- the Chain Scythe's chain, and the dust under a foe the Twin Daggers launch
local stopFirmLook = FirmLook.start(state) -- a boss no single blow will stop (AsuraFirm)
local stopStorm = SkarnStorm.listen(state, Vector3.new(Overworld.Courts.AzureWyrm.Arena.Center.X, Overworld.Courts.AzureWyrm.Floor, Overworld.Courts.AzureWyrm.Arena.Center.Z)) -- the wind and rain of his fight (AsuraStorm)
local SpatialAudio = require(controllers:WaitForChild("SpatialAudio", timeout) :: ModuleScript)
weather:Conduct("AzureWyrm", function(at: Vector3) -- asked every frame of his fight: the drops, and how quiet the music and the wind's bed are
	local storm = SkarnStorm.here(at)
	if storm then SpatialAudio.hush(storm.Quiet) end
	return storm
end)
ui.OnIntent = function(action: string, variant: string?)
	send(action, variant)
end

-- Account receiver: camera preferences arrive with the profile sync and with settings results.
local function applySettings(profile: any)
	if type(profile) ~= "table" or type(profile.settings) ~= "table" then
		return
	end
	local settings = profile.settings
	if type(settings.fov) == "number" then
		camera.Fov = math.clamp(settings.fov, Config.Camera.MinFOV, Config.Camera.MaxFOV)
	end
	if type(settings.sensitivity) == "number" then
		camera.Sensitivity = math.clamp(settings.sensitivity, Config.Camera.SensitivityMin, Config.Camera.SensitivityMax)
	end
	if type(settings.comfort) == "table" then
		Effects.set(Effects.sanitize(settings.comfort)) -- reduced effects/motion/flashes and text size (batch 25)
	end
end

table.insert(connections, shopRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then
		return
	end
	applySettings(payload.profile)
end))

-- The server may finish booting after this script starts; request the profile once it is ready.
local function requestProfile()
	shopRemote:FireServer({ action = "GetProfile" })
end
if Workspace:GetAttribute("AsuraReady") == true then
	requestProfile()
else
	local pending: RBXScriptConnection? = nil
	pending = Workspace:GetAttributeChangedSignal("AsuraReady"):Connect(function()
		if Workspace:GetAttribute("AsuraReady") == true then
			if pending then
				pending:Disconnect()
			end
			requestProfile()
		end
	end)
	table.insert(connections, pending :: RBXScriptConnection)
end

local function destroy()
	if not alive then
		return
	end
	alive = false
	for _, step in { RENDER_STEP, "AsuraSteer", "AsuraUnsteer" } do RunService:UnbindFromRenderStep(step) end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	ending:Destroy()
	devices:Destroy()
	landscape:Destroy()
	foliageWind:Destroy()
	shenLake:Destroy()
	dialogue:Destroy();wagers:Destroy();mastery:Destroy()
	spells:Destroy()
	sakura:Destroy()
	worldMap:Destroy()
	combatHud:Destroy()
	ThreatMarks.destroy(threatMarks)
	tutorial:Destroy()
	handoff:Destroy(); creatures:Destroy()
	restoreCoreGui()
	stopLedgerPanel()
	stopPartyStrip()
	stopGroundFx()
	stopFlaskFx()
	stopStingers()
	stopHeavyFx(); stopFirmLook(); stopStorm()
	stopContactFx()
	pause:Destroy()
	controls:Destroy()
	objective:Destroy()
	colosseum:Destroy()
	ui:Destroy()
	soundscape:Destroy(); environment:Destroy(); weather:Destroy()
	feel:Destroy()
	sanguine:Destroy()
	input:Destroy()
	movement:Destroy()
	camera:Destroy()
	state:Destroy()
	player:SetAttribute("AsuraClientReady", false)
end

table.insert(connections, script.Destroying:Connect(destroy))
table.insert(connections, RunService.PreSimulation:Connect(function(dt: number)
	if alive then
		movement:Step(math.min(dt, Config.Movement.MaxFrameDelta))
		feel:PostAnimate(math.min(dt, Config.Movement.MaxFrameDelta)) -- the Animator has written this frame's pose; physics has not run
		movement:PostAnimate() -- the jump spin on an AnimationConstraint waist, on top of that pose
		BossGrip.step() -- a boss's polearm back in his fists while two clips mix
		ParryClash.step(state, camera, sanguine.Context) -- the sword meets that polearm in a perfect parry
	end
end))

-- Roblox's controls read the camera's heading at Input: locked on, they read one turned to the foe.
RunService:BindToRenderStep("AsuraSteer", Enum.RenderPriority.Input.Value - 1, function() if alive then camera:Steer() end end)
RunService:BindToRenderStep("AsuraUnsteer", Enum.RenderPriority.Input.Value + 1, function() if alive then camera:Unsteer() end end)

-- One ordered frame after the engine camera: input -> dash execution -> camera -> feel -> HUD.
RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	if not alive then
		return
	end
	local frame = math.min(dt, Config.Movement.MaxFrameDelta)
	input:Step(frame)
	spells:Step()
	state:Step(frame)
	camera:Update(frame)
	feel:Update(frame)
	sanguine:Update(frame)
	if not ui.TitleActive then weather:Update(frame); environment:Update(frame) end -- the title lights its own field
	soundscape:Update(frame)
	ui:Update(frame)
	colosseum:Update(frame)
 wagers:Update()
	objective:Update(frame)
	controls:Update(frame)
	worldMap:Update(frame)
	sakura:Update(frame)
	combatHud:Update(frame)
	ThreatMarks.update(threatMarks, frame)
	tutorial:Update(frame)
	handoff:Update()
	ending:Update(frame)
	creatures:Update(frame)
end)

task.defer(function() local ok, err = pcall(function() require(controllers:WaitForChild("PartyAltar", timeout) :: ModuleScript).Start(script) end) if not ok then warn("[Asura] Party altar startup failed: " .. tostring(err)) end end)
player:SetAttribute("AsuraClientReady", true)
-- The opening: the title, then (for a newcomer) the appearance screen, then the prologue's veil.
task.spawn(function()
	local cover = TitleScreen.Run(ui, input, function()
		pause:OpenSettings(true)
		return pause.Window.Root
	end)
	local deadline = os.clock() + 8
	while player:GetAttribute("AsuraAltars") == nil and os.clock() < deadline do task.wait(0.1) end
	if Prologue.isNewcomer(player:GetAttribute("AsuraAltars")) then
		task.delay(0.4, TitleScreen.release, cover)
		Creation.Open(ui, input, camera, shopRemote)
	else
		task.delay(0.4, TitleScreen.release, cover, 0.2)
	end
	ui.OpeningNext = Opening.on() -- the new opening follows the cards, so they skip their handoff banner
	Prologue.Play(ui, input, camera)
	if ui.OpeningNext then Opening.request("Begin") end -- the server runs it only for a newcomer who has not seen it
end)
print("[Asura's Path] Client ready: camlock, game feel, Souls HUD and Colosseum online.")
