--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/InterfaceController
-- Vitals, encounter cues, altar interface and death presentation.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local simFolder = Shared:WaitForChild("Simulation")
local sharedFolder = Shared:WaitForChild("Shared")
local Weapons = require(simFolder:WaitForChild("WeaponSchema") :: ModuleScript) :: any
local Settings = require(sharedFolder:WaitForChild("CombatSettings") :: ModuleScript) :: any
local Bodies = require(sharedFolder:WaitForChild("BossBodies") :: ModuleScript) :: any
local World = require(sharedFolder:WaitForChild("WorldDefinitions") :: ModuleScript)
local EncounterRules = require(sharedFolder:WaitForChild("BossEncounterRules") :: ModuleScript)
local BossVoiceCues = require(sharedFolder:WaitForChild("BossVoiceCues") :: ModuleScript)
local WorldState = require(script.Parent:WaitForChild("WorldStateController") :: ModuleScript)
local CameraController = require(script.Parent:WaitForChild("CameraController") :: ModuleScript)
local InputController = require(script.Parent:WaitForChild("InputController") :: ModuleScript)
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local HudLayout = require(script.Parent:WaitForChild("HudLayout") :: ModuleScript)
local GiftCard = require(script.Parent:WaitForChild("GiftCard") :: ModuleScript)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local Style = require(script.Parent.CombatHudStyle)
local BossHud = require(script.Parent.BossHud)
local BossMusic = require(script.Parent.BossMusic)
local DeathStroke = require(script.Parent:WaitForChild("DeathStroke") :: ModuleScript)
local BossEffects = require(script.Parent.BossEffects)
local BossImpacts = require(script.Parent.BossImpacts)
local ShenPresentation = require(script.Parent.ShenPresentation)
require(script.Parent.BossCloth).start() -- skinned bosses: follows their tag for the life of the client
local BossAnimations = require(script.Parent.BossAnimations)
local DuoBars = require(script.Parent.DuoBars)
local VitalsTags = require(script.Parent.VitalsTags)
local Forge = require(script.Parent.HudForge)
local Visibility = require(script.Parent.HudVisibility)
local AltarAscension = require(script.Parent.AltarAscension)
local LevelPreview = require(sharedFolder:WaitForChild("LevelPreview") :: ModuleScript)
local Effects = require(sharedFolder:WaitForChild("EffectsPreference") :: ModuleScript)
local WorldMap = require(sharedFolder:WaitForChild("WorldMap") :: ModuleScript)
local Audio = require(script.Parent:WaitForChild("SpatialAudio") :: ModuleScript)

type WorldState = WorldState.WorldState
type Entity = WorldState.Entity
type Snapshot = WorldState.Snapshot
type CombatEvent = WorldState.CombatEvent
type Cue = WorldState.Cue
type CameraController = CameraController.CameraController
type InputController = InputController.InputController

local Controller = {}
Controller.__index = Controller

local INK = Style.Ink
local IVORY = Style.Ivory
local MUTED = Style.Muted
local BLOOD = Style.Blood
local EMBER = Style.Rally
local GOLD = Style.Gold
local TRACK = Style.Track
local EDGE = Style.Edge

-- The altar holds the cursor and combat keys while open, so it takes the same back keys as Respite,
-- the Codex and Lin (Roblox reserves Escape). Bound only while open; anything stacked over it closes it.
local ALTAR_BACK = "AsuraAltarBack"
local ALTAR_BACK_KEYS = { Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace }

local TITLE_FONT = Enum.Font.Garamond
local BODY_FONT = Enum.Font.Garamond
local NUMBER_FONT = Enum.Font.GothamMedium

local MATERIAL_NAME: { [string]: string } = { SpiritIronOre = "Spirit Iron Ore", StarfallShard = "Starfall Shard" }
local WEAPON_NAME: { [string]: string } = { Unarmed = "Iron Fist", Jian = "Jian Sword", Dao = "Dao Sabre", Guandao = "Guandao Glaive", None = "—" }
local REASONS: { [string]: string } = {
	["The glade is not ready"] = "The glade is still taking shape. Try the portal again shortly.",
	GourdEmpty = "The gourd is empty.",
	EnemiesNearby = "Cannot rest while enemies hunt you.",
	InBossFight = "The fog binds you to this fight.",
	ArenaOccupied = "Another warrior is facing this foe. Wait for the fog to lift.",
	BossFelled = "This foe has already fallen.",
	LakeStirring = "The lake already stirs. Go down to the water.",
	RelicFirst = "He rises only for whoever lifts his relic, in the temple above.",
	NotAtAltar = "Kneel at an Incense Altar first.",
	NoAltar = "There is no altar here.",
	TooFar = "Move closer to the altar.",
	NothingNearby = "Nothing to interact with.",
	WeaponLocked = "That weapon has not been earned.",
	NoOffhand = "No second weapon is carried.",
	AltarNotKindled = "That altar has not been kindled.",
	ShrineAsleep = "This shrine sleeps until its sovereign falls.",
	AlreadyHere = "You already rest here.",
	InsufficientStamina = "Too winded.",
	InsufficientQi = "Not enough Qi.",
	InDuel = "Not during a duel.",
	InColosseum = "The Colosseum forbids it.",
	GourdFull = "Your gourd is already full.",
	Unavailable = "Unavailable right now.",
}
-- Successes worth a line (most speak through their own cue).
local NOTICES: { [string]: string } = {
	RelicTaken = "Something answers from the lake below.",
	LakeHelped = "He rose for another's relic. Lift it yourself, and the win is yours.",
	SutraLearned = "The beads teach you the Sutra of Mending: chant it to heal. Something answers from the lake below.",
	BeadsTaken = "The beads teach you the Sutra of Mending: chant it to heal. Slot it from the Spells tab.",
}

-- When the boss victory banner rose (os.clock): a BossPaid payout written under it lands while it is still up.
local victoryAt = -math.huge

-- The payout line under the victory banner (or as a toast after it). Nothing when there is nothing to say.
local function paidLine(paid: { essence: number?, materials: string?, owed: boolean? }): string
	local essence = math.floor(tonumber(paid.essence) or 0)
	local materials = if type(paid.materials) == "string" then paid.materials else ""
	if essence <= 0 and materials == "" then return "" end
	local parts: { string } = {}
	if essence > 0 then table.insert(parts, string.format("+%d essence", essence)) end
	if materials ~= "" then table.insert(parts, materials) end
	local text = table.concat(parts, " · ")
	if paid.owed == true then text ..= " · owed from your first defeat" end
	return text
end

-------------------------------------------------------------------------------------------------
-- Instance helpers
-------------------------------------------------------------------------------------------------

local function make<T>(className: string, parent: Instance?, properties: { [string]: any }): T
	local instance = Instance.new(className :: any)
	for key, value in properties do
		(instance :: any)[key] = value
	end
	if parent then
		instance.Parent = parent
	end
	return instance :: any
end

local function label(parent: Instance, text: string, size: number, font: Enum.Font, color: Color3, properties: { [string]: any }?): TextLabel
	local result = make("TextLabel", parent, {
		Text = text,
		TextSize = size,
		Font = font,
		TextColor3 = color,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		TextStrokeTransparency = 0.6,
		TextStrokeColor3 = INK,
	}) :: TextLabel
	if properties then
		for key, value in properties do
			(result :: any)[key] = value
		end
	end
	return result
end

local function corner(parent: Instance, radius: number)
	make("UICorner", parent, { CornerRadius = UDim.new(0, radius) })
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	make("UIStroke", parent, { Color = color, Thickness = thickness, Transparency = transparency or 0 })
end

-- Altar buttons share the menu kit's hover / press / SFX juice.
local function button(parent: Instance, text: string, size: UDim2, callback: () -> ()): TextButton
	local result = UiKit.button(parent, text, "Secondary", callback)
	result.Size = size
	result.TextSize = 22
	return result
end

local function lerpColor(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, math.clamp(t, 0, 1))
end

-------------------------------------------------------------------------------------------------
-- Layered resource gauges
-------------------------------------------------------------------------------------------------

type Gauge = { Root: Frame, Fill: Frame }

local function setFill(widths: { [Frame]: number }, frame: Frame, fraction: number)
	if widths[frame] == fraction then return end
	widths[frame] = fraction
	local size = UDim2.fromScale(fraction, 1)
	if frame.Size ~= size then frame.Size = size end
end

local function setVisible(object: GuiObject, visible: boolean)
	if object.Visible ~= visible then object.Visible = visible end
end

local function setText(object: TextLabel, text: string)
	if object.Text ~= text then object.Text = text end
end

local function makeGauge(parent: Instance, name: string, x: number, y: number, width: number, height: number, color: Color3): Gauge
	local root = make("Frame", parent, {
		Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = TRACK, BorderSizePixel = 0, ClipsDescendants = true,
	}) :: Frame
	stroke(root, EDGE, 1, 0.4)
	local fill = make("Frame", root, {
		Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 3,
	}) :: Frame
	make("UIGradient", fill, { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(248, 241, 225)),
		ColorSequenceKeypoint.new(0.15, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(152, 138, 126)),
	}) })
	return { Root = root, Fill = fill }
end

-------------------------------------------------------------------------------------------------
-- Inward posture bar (fills from both ends toward the centre)
-------------------------------------------------------------------------------------------------

type PostureBar = { Frame: Frame, Left: Frame, Right: Frame, Notch: Frame, Ratio: number?, Broken: boolean? }

local function newPosture(parent: Instance, size: UDim2, position: UDim2, anchor: Vector2): PostureBar
	local frame = make("Frame", parent, {
		Name = "Posture",
		Size = size,
		Position = position,
		AnchorPoint = anchor,
		BackgroundColor3 = TRACK,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
	}) :: Frame
	local left = make("Frame", frame, { Name = "Left", Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0 }) :: Frame
	local right = make("Frame", frame, {
		Name = "Right",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = GOLD,
		BorderSizePixel = 0,
	}) :: Frame
	local notch = make("Frame", frame, {
		Name = "Notch",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 2, 1, 6),
		BackgroundColor3 = IVORY,
		BorderSizePixel = 0,
	}) :: Frame
	return { Frame = frame, Left = left, Right = right, Notch = notch }
end

local function setPosture(widths: { [Frame]: number }, bar: PostureBar, ratio: number, broken: boolean, showEmpty: boolean?)
	local r = math.clamp(ratio, 0, 1)
	if bar.Ratio ~= r or bar.Broken ~= broken then
		bar.Ratio, bar.Broken = r, broken
		local color = if broken then BLOOD elseif r < 0.6 then lerpColor(GOLD, EMBER, r / 0.6) else lerpColor(EMBER, BLOOD, (r - 0.6) / 0.4)
		setFill(widths, bar.Left, r * 0.5)
		setFill(widths, bar.Right, r * 0.5)
		if bar.Left.BackgroundColor3 ~= color then bar.Left.BackgroundColor3 = color end
		if bar.Right.BackgroundColor3 ~= color then bar.Right.BackgroundColor3 = color end
	end
	setVisible(bar.Frame, showEmpty == true or r > 0.005 or broken)
end

-------------------------------------------------------------------------------------------------
-- Construction
-------------------------------------------------------------------------------------------------

type TextBoundsCache = { Text: string?, Size: Vector2?, Height: number? }
type Telegraph = { Billboard: BillboardGui, Glyph: TextLabel }
type TelegraphPlayback = { Tween: Tween, Timeout: thread }

type Fields = {
	State: WorldState,
	Camera: CameraController,
	Input: InputController,
	Player: Player,
	Gui: ScreenGui,
	TouchHud: boolean,
	FillWidths: { [Frame]: number },
	HealthGauge: Gauge,
	Recoverable: Frame,
	LastRecoveryColor: Color3?,
	Deficit: Frame,
	StaminaGauge: Gauge,
	StaminaBroken: boolean,
	QiGauge: Gauge,
	QiText: TextLabel,
	MaxQi: number,
	LastQi: number?,
	LastMaxQi: number?,
	OwnPosture: PostureBar,
	HealthText: TextLabel,
	LastHealth: number?,
	LastHealthCeiling: number?,
	LevelText: TextLabel,
	WeaponName: TextLabel,
	LastWeapon: string?,
	OffhandName: TextLabel,
	ElixirText: TextLabel,
	LowElixirs: boolean,
	EssenceText: TextLabel,
	BossFrame: Frame,
	BossTitle: TextLabel,
	BossPhase: TextLabel,
	BossActive: Frame,
	BossRecoverable: Frame,
	BossPosture: PostureBar,
	BossEntity: number?,
	BossId: string?,
	BossMembers: { number },
	BossFallen: { number }?,
	BossScore: BossMusic.Score,
	ScoreHeld: boolean?, -- an entrance scene keeps the boss's score back until its roar
	FormOwed: any, -- the BossPhase data of a long change still running: its name and music come once it is over (ShowForm)
	MinibossSource: number?, -- the miniboss whose theme is playing
	Duo: DuoBars.View,
	Tags: VitalsTags.View,
	Vitals: Frame,
	Loadout: Frame,
	Billboard: BillboardGui,
	LockKanji: TextLabel,
	LastLockReady: boolean?,
	Deathblow: Frame,
	DeathblowKanji: TextLabel,
	DeathblowPrompt: TextLabel,
	LastDeathblowKey: string?,
	Toast: TextLabel,
	ToastUntil: number,
	ToastBounds: TextBoundsCache,
	Callout: TextLabel?,
	CalloutBounds: TextBoundsCache,
	Banner: TextLabel,
	BannerSub: TextLabel,
	BannerUntil: number,
	Oath: { Lines: { Sound }, Model: Model?, Cut: boolean }?, -- the scene of the Twins' oath, while it runs
	Altar: Frame,
	AltarTitle: TextLabel,
	AltarPages: { [string]: Frame },
	AltarId: string?,
	Ascension: AltarAscension.View,
	AltarStatus: TextLabel,
	TravelList: Frame,
	Death: Frame,
	DeathTitle: TextLabel,
	DeathSub: TextLabel,
	DeathDetail: TextLabel,
	DeathArt: any?, -- the Ash Stroke (DeathStroke); nil until its art is approved, and the plain screen shows
	DeathShown: boolean,
	-- Essence spilled by the current death; the EssenceLost cue can arrive before or after the KO.
	DeathSpilled: number,
	Veil: Frame,
	Telegraphs: { [Telegraph]: TelegraphPlayback },
	TelegraphPool: { Telegraph },
	Connections: { RBXScriptConnection },
	Disconnects: { () -> () },
	OnIntent: ((action: string, variant: string?) -> ())?,
	OnSummon: ((altarId: string) -> ())?, -- set by DialogueController: summon Lin's projection here
	OnDeathShown: (() -> ())?, -- set by DialogueController: the death screen ends any conversation
	Clock: number,
}

export type Interface = typeof(setmetatable({} :: Fields, Controller))

local function plate(gui: ScreenGui, name: string): Frame
	local size = HudLayout.Regions.Vitals.Size
	return make("Frame", gui, {
		Name = name, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -HudLayout.vitalsBottom(gui.AbsoluteSize.Y)),
		Size = UDim2.fromOffset(size[1], size[2]), BackgroundTransparency = 1, BorderSizePixel = 0,
	})
end

local function buildVitals(gui: ScreenGui): (Gauge, Frame, Frame, Gauge, PostureBar, TextLabel, Gauge, TextLabel, TextLabel)
	local frame = plate(gui, "Vitals")
	-- A dark wash under the plate, faded at both sides, so ivory figures hold over snow and sky without a panel edge.
	Forge.wash(frame, "Vignette", UDim2.fromOffset(-40, 0), UDim2.new(1, 80, 1, 0), 0.42)
	local h = VitalsTags.Health
	local health = Forge.trough(frame, "Health", h.X, h.Y, h.W, h.H, BLOOD, true)
	for _, split in { 0.25, 0.5, 0.75 } do
		make("Frame", health.Root, {
			Position = UDim2.fromScale(split, 0), Size = UDim2.fromOffset(1, 3),
			BackgroundColor3 = IVORY, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 5,
		})
	end
	local regain = make("Frame", health.Root, { Name = "Recoverable", Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = EMBER, BorderSizePixel = 0, ZIndex = 2 }) :: Frame
	local deficit = make("Frame", health.Root, { Name = "Deficit", AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.Scar,
		BorderSizePixel = 0, ZIndex = 2, ClipsDescendants = true, Visible = false }) :: Frame
	for x = 0, h.W, 7 do
		make("Frame", deficit, { Position = UDim2.new(1, -x, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(1, h.H + 6), Rotation = 35, BackgroundColor3 = Forge.Color.Lacquer, BorderSizePixel = 0, ZIndex = 2 })
	end
	local healthText = label(frame, "", 15, NUMBER_FONT, IVORY, {
		Name = "HealthValue", Position = UDim2.fromOffset(h.X + h.W - 110, 6), Size = UDim2.fromOffset(110, 17),
		TextXAlignment = Enum.TextXAlignment.Right, TextScaled = true, TextStrokeTransparency = 0.5,
	})
	make("UITextSizeConstraint", healthText, { MinTextSize = 12, MaxTextSize = 15 })
	-- Stamina (bone) and Qi (jade) share one thin line under the health trough, split at its centre.
	local half = (h.W - 16) / 2
	local stamina = Forge.trough(frame, "Stamina", h.X, h.Y + h.H + 9, half, 5, Forge.Color.Bone)
	local qi = Forge.trough(frame, "Qi", h.X + h.W - half, h.Y + h.H + 9, half, 5, Forge.Color.Jade)
	local qiText = label(frame, "", 13, NUMBER_FONT, Forge.Color.Jade, {
		Name = "QiValue", Position = UDim2.fromOffset(h.X + h.W - 90, h.Y + h.H + 18), Size = UDim2.fromOffset(90, 15),
		TextXAlignment = Enum.TextXAlignment.Right, TextScaled = true,
	})
	make("UITextSizeConstraint", qiText, { MinTextSize = 11, MaxTextSize = 13 })
	-- Posture: a straw hairline centred over the health trough, filling inward from both ends.
	local posture = newPosture(frame, UDim2.fromOffset(240, 3), UDim2.fromOffset(h.X + (h.W - 240) / 2, h.Y - 9), Vector2.zero)
	posture.Frame.BackgroundColor3 = Forge.Color.Lacquer
	posture.Notch.Rotation = 45
	posture.Notch.Size = UDim2.fromOffset(5, 5)
	posture.Notch.BackgroundColor3 = Forge.Color.Gilt
	local level = label(frame, "Lv. 1", 13, NUMBER_FONT, MUTED, {
		Name = "Level", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(h.X + h.W / 2, 98), Size = UDim2.fromOffset(70, 16),
	})
	return health, regain, deficit, stamina, posture, healthText, qi, qiText, level
end

local function buildLoadout(gui: ScreenGui): (TextLabel, TextLabel, TextLabel, TextLabel)
	local frame = plate(gui, "Loadout")
	frame.ZIndex = 2
	local h = VitalsTags.Health
	local weapon = label(frame, "", 19, TITLE_FONT, IVORY, {
		Name = "Weapon", Position = UDim2.fromOffset(h.X, 4), Size = UDim2.fromOffset(168, 20),
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local offhand = label(frame, "", 12, NUMBER_FONT, MUTED, {
		Name = "Offhand", Position = UDim2.fromOffset(h.X + 172, 8), Size = UDim2.fromOffset(100, 16),
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	Forge.gourd(frame, "Gourd", UDim2.fromOffset(h.X - 2, 94), 20)
	local elixir = label(frame, "FLASK —", 13, NUMBER_FONT, GOLD, {
		Name = "Flask", Position = UDim2.fromOffset(h.X + 14, 98), Size = UDim2.fromOffset(150, 16), TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	make("UITextSizeConstraint", elixir, { MinTextSize = 11, MaxTextSize = 13 })
	local essence = label(frame, "", 13, NUMBER_FONT, Forge.Color.Bone, {
		Name = "Essence", Position = UDim2.fromOffset(h.X + h.W - 150, 98), Size = UDim2.fromOffset(150, 16), TextXAlignment = Enum.TextXAlignment.Right, TextScaled = true,
	})
	make("UITextSizeConstraint", essence, { MinTextSize = 11, MaxTextSize = 13 })
	return weapon, offhand, elixir, essence
end

local function buildBoss(gui: ScreenGui): (Frame, TextLabel, TextLabel, Frame, Frame, PostureBar)
	local frame = make("Frame", gui, {
		Name = "BossBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 74),
		Size = UDim2.new(0.5, 0, 0, 96),
		BackgroundTransparency = 1,
		Visible = false,
	}) :: Frame
	make("UISizeConstraint", frame, { MaxSize = Vector2.new(900, 96), MinSize = Vector2.new(300, 96) })
	Forge.wash(frame, "Header", UDim2.fromOffset(-40, -6), UDim2.new(1, 80, 0, 64), 0.5)
	-- The name in Garamond over the bar's left end, the phase on the right.
	local title = label(frame, "", 22, Forge.TitleFont, IVORY, {
		Name = "BossName", Position = UDim2.fromOffset(26, 0), Size = UDim2.new(0.7, -26, 0, 26), TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.55,
	})
	local phase = label(frame, "", 13, NUMBER_FONT, Forge.Color.Muted, {
		Position = UDim2.fromScale(0.7, 0), Size = UDim2.new(0.3, 0, 0, 24), TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	make("UITextSizeConstraint", title, { MinTextSize = 13, MaxTextSize = 22 })
	make("UITextSizeConstraint", phase, { MinTextSize = 10, MaxTextSize = 13 })
	local casing = make("Frame", frame, {
		Name = "Casing", Position = UDim2.fromOffset(-3, 31), Size = UDim2.new(1, 6, 0, 16),
		BackgroundColor3 = Forge.Color.Lacquer, BackgroundTransparency = 0.1, BorderSizePixel = 0,
	}) :: Frame
	Forge.rim(casing, Forge.Color.Bronze, 0.3)
	Forge.hairline(casing, "Reach", UDim2.new(0, -60, 0.5, 0), UDim2.new(0, 56, 0, 1), Forge.Color.Bronze, "left")
	Forge.hairline(casing, "ReachRight", UDim2.new(1, 4, 0.5, 0), UDim2.new(0, 56, 0, 1), Forge.Color.Bronze, "right")
	Forge.wheel(casing, "Seal", UDim2.new(0, -6, 0.5, 0), 26, Forge.Color.Bronze, 6)
	Forge.chisel(casing, UDim2.new(1, 4, 0.5, 0), 20)
	local posture = newPosture(frame, UDim2.new(0.48, 0, 0, 3), UDim2.new(0.5, 0, 0, 62), Vector2.new(0.5, 0))
	posture.Frame.BackgroundColor3 = Forge.Color.Lacquer
	posture.Notch.Rotation = 45
	posture.Notch.Size = UDim2.fromOffset(5, 5)
	posture.Notch.BackgroundColor3 = Forge.Color.Gilt
	local track = make("Frame", frame, {
		Name = "Health",
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 10),
		BackgroundColor3 = Forge.Color.Trough,
		BorderSizePixel = 0,
	}) :: Frame
	local recoverable = make("Frame", track, { Name = "Recoverable", Size = UDim2.fromScale(1, 1), BackgroundColor3 = EMBER, BorderSizePixel = 0 }) :: Frame
	local active = make("Frame", track, { Name = "Active", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 2 }) :: Frame
	make("UIGradient", active, { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(214, 92, 76)), ColorSequenceKeypoint.new(0.3, Forge.Color.Cinnabar), ColorSequenceKeypoint.new(1, Forge.Color.CinnabarDeep),
	}) })
	return frame, title, phase, active, recoverable, posture
end

local function buildLockBillboard(gui: ScreenGui): (BillboardGui, TextLabel)
	local billboard = make("BillboardGui", gui, {
		Name = "LockOn",
		Size = UDim2.fromOffset(140, 150),
		StudsOffset = Vector3.new(0, 1.6, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Enabled = false,
		ResetOnSpawn = false,
	}) :: BillboardGui
	local reticle = make("Frame", billboard, {
		Name = "Reticle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.62),
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = IVORY,
		BackgroundTransparency = 0.1,
	}) :: Frame
	corner(reticle, 5)
	stroke(reticle, BLOOD, 2)
	local kanji = label(billboard, "!", 72, TITLE_FONT, BLOOD, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.62),
		Size = UDim2.fromOffset(100, 100),
		TextStrokeTransparency = 0.2,
		Visible = false,
	})
	return billboard, kanji
end

local function buildDeathblow(gui: ScreenGui): (Frame, TextLabel, TextLabel)
	local frame = make("Frame", gui, {
		Name = "Deathblow",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}) :: Frame
	local kanji = label(frame, "EXECUTE", 80, TITLE_FONT, BLOOD, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromOffset(480, 480),
		TextTransparency = 0.82,
		TextStrokeTransparency = 1,
	})
	local prompt = label(frame, "", 26, TITLE_FONT, IVORY, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.7),
		Size = UDim2.fromOffset(520, 34),
	})
	return frame, kanji, prompt
end

local function buildDeath(gui: ScreenGui): (Frame, TextLabel, TextLabel, TextLabel)
	local frame = make("Frame", gui, {
		Name = "Death",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 20,
	}) :: Frame
	local title = label(frame, "YOU FELL", 84, TITLE_FONT, Color3.fromRGB(168, 24, 26), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.new(0.9, 0, 0, 100),
		TextScaled = true,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		ZIndex = 21,
	})
	make("UITextSizeConstraint", title, { MinTextSize = 36, MaxTextSize = 84 })
	local sub = label(frame, "SPIRIT SEVERED", 26, BODY_FONT, IVORY, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.new(0.85, 0, 0, 34),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		ZIndex = 21,
	})
	local detail = label(frame, "", 18, BODY_FONT, MUTED, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.58),
		Size = UDim2.new(0.85, 0, 0, 52),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		ZIndex = 21,
	})
	return frame, title, sub, detail
end

function Controller.new(state: WorldState, camera: CameraController, input: InputController): Interface
	local player = Players.LocalPlayer
	local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
		Name = "AsuraHUD",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10,
	}) :: ScreenGui
	local health, recoverable, deficit, stamina, ownPosture, healthText, qi, qiText, levelText = buildVitals(gui)
	local weaponName, offhand, elixir, essence = buildLoadout(gui)
	local bossFrame, bossTitle, bossPhase, bossActive, bossRecoverable, bossPosture = buildBoss(gui)
	local billboard, lockKanji = buildLockBillboard(gui)
	local deathblow, deathblowKanji, deathblowPrompt = buildDeathblow(gui)
	local death, deathTitle, deathSub, deathDetail = buildDeath(gui)
	-- Full-screen veil for portal transitions (above the HUD, below nothing interactive).
	local veil = make("Frame", gui, {
		Name = "PortalVeil",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = IVORY,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 50,
		Visible = false,
	}) :: Frame
	-- Kept to the centre band between the side columns (HudLayout.Toast; F08: the gourd refusal ran
	-- under the training card) and wrapped onto a second line rather than clipped.
	local toast = label(gui, "", 22, BODY_FONT, IVORY, {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -HudLayout.Toast.Bottom),
		Size = UDim2.fromOffset(0, HudLayout.Toast.Height),
		TextScaled = true,
		TextWrapped = true,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	make("UISizeConstraint", toast, { MaxSize = Vector2.new(HudLayout.Toast.MaxWidth, HudLayout.Toast.Height) })
	make("UITextSizeConstraint", toast, { MinTextSize = 14, MaxTextSize = 22 })
	local function sizeToast()
		local rect = HudLayout.toastRect(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
		toast.Size = UDim2.fromOffset(rect.W, rect.H)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(sizeToast)
	sizeToast()
	local banner = label(gui, "", 27, TITLE_FONT, IVORY, {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.22),
		Size = UDim2.new(0.84, 0, 0, 42),
		TextScaled = true,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	make("UITextSizeConstraint", banner, { MinTextSize = 14, MaxTextSize = 27 })
	local bannerSub = label(gui, "", 16, BODY_FONT, MUTED, {
		Name = "BannerSub",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.22, 24),
		Size = UDim2.new(0.8, 0, 0, 24),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})

	local fields: Fields = {
		State = state,
		Camera = camera,
		Input = input,
		Player = player,
		Gui = gui,
		TouchHud = false,
		FillWidths = {},
		HealthGauge = health,
		Recoverable = recoverable,
		Deficit = deficit,
		StaminaGauge = stamina,
		StaminaBroken = false,
		QiGauge = qi,
		QiText = qiText,
		MaxQi = 100,
		OwnPosture = ownPosture,
		HealthText = healthText,
		LevelText = levelText,
		WeaponName = weaponName,
		OffhandName = offhand,
		ElixirText = elixir,
		LowElixirs = false,
		EssenceText = essence,
		BossFrame = bossFrame,
		BossTitle = bossTitle,
		BossPhase = bossPhase,
		BossActive = bossActive,
		BossRecoverable = bossRecoverable,
		BossPosture = bossPosture,
		BossEntity = nil,
		BossId = nil, BossMembers = {}, BossFallen = nil :: { number }?, BossScore = BossMusic.new(), Duo = DuoBars.new(bossFrame, gui),
		Tags = VitalsTags.build(gui:FindFirstChild("Vitals") :: Frame), Vitals = gui:FindFirstChild("Vitals") :: Frame, Loadout = gui:FindFirstChild("Loadout") :: Frame,
		Billboard = billboard,
		LockKanji = lockKanji,
		Deathblow = deathblow,
		DeathblowKanji = deathblowKanji,
		DeathblowPrompt = deathblowPrompt,
		Toast = toast,
		ToastUntil = 0,
		ToastBounds = {},
		Callout = nil,
		CalloutBounds = {},
		Banner = banner,
		BannerSub = bannerSub,
		BannerUntil = 0,
		Altar = (nil :: any) :: Frame,
		AltarTitle = (nil :: any) :: TextLabel,
		AltarPages = {},
		AltarId = nil,
		Ascension = (nil :: any) :: AltarAscension.View,
		AltarStatus = (nil :: any) :: TextLabel,
		TravelList = (nil :: any) :: Frame,
		Death = death,
		Veil = veil,
		DeathTitle = deathTitle,
		DeathSub = deathSub,
		DeathDetail = deathDetail,
		DeathArt = if DeathStroke.ready() then DeathStroke.new(death, deathDetail) else nil,
		DeathShown = false,
		DeathSpilled = 0,
		Telegraphs = {},
		TelegraphPool = {},
		Connections = {},
		Disconnects = {},
		OnIntent = nil,
		OnSummon = nil,
		OnDeathShown = nil,
		Clock = 0,
	}
	local self = setmetatable(fields, Controller)
	self:BuildAltar()
	local added: RBXScriptConnection?
	local ancestry: RBXScriptConnection?
	local bounds: RBXScriptConnection?
	local function watchCallout()
		local function bind(child: Instance)
			if self.Callout or child.Name ~= "CombatCallout" or not child:IsA("TextLabel") or child.Parent ~= gui then return end
			if added then
				added:Disconnect()
				added = nil
			end
			self.Callout = child
			self.CalloutBounds.Height = nil
			bounds = child:GetPropertyChangedSignal("TextBounds"):Connect(function()
				self.CalloutBounds.Height = nil
			end)
			ancestry = child.AncestryChanged:Connect(function()
				if child.Parent == gui then return end
				if ancestry then ancestry:Disconnect() end
				if bounds then bounds:Disconnect() end
				ancestry, bounds, self.Callout = nil, nil, nil
				watchCallout()
			end)
		end
		local child = gui:FindFirstChild("CombatCallout")
		if child and child:IsA("TextLabel") then bind(child) else added = gui.ChildAdded:Connect(bind) end
	end
	watchCallout()
	table.insert(self.Disconnects, function()
		if added then added:Disconnect() end
		if ancestry then ancestry:Disconnect() end
		if bounds then bounds:Disconnect() end
	end)
	table.insert(self.Connections, toast:GetPropertyChangedSignal("TextBounds"):Connect(function()
		self.ToastBounds.Height = nil
	end))
	-- Panels are authored at 1080p; scale them with the viewport so phones stay legible and
	-- large displays don't shrink the HUD to a corner.
	local vitalsBase = HudLayout.Regions.Vitals.Base
	for name, base in { Vitals = vitalsBase, Loadout = vitalsBase, AltarMenu = 0.8 } do
		local panel = gui:FindFirstChild(name)
		if panel and panel:IsA("GuiObject") then
			local floor = if name == "AltarMenu" then nil else HudLayout.Regions.Vitals.MinScale -- loadout shares the vitals plate
			table.insert(self.Disconnects, HudKit.bindScale(panel, base, floor))
		end
	end
	local function watchAttributes(update: () -> (), ...: string)
		for _, name in { ... } do
			table.insert(self.Connections, player:GetAttributeChangedSignal(name):Connect(update))
		end
		update()
	end
	watchAttributes(function()
		local normalized = player:GetAttribute("AsuraColosseum") and player:GetAttribute("AsuraArenaNormalized") == true
		self.MaxQi = if normalized then 130 else math.max(1, tonumber(player:GetAttribute("AsuraMaxQi")) or 100)
	end, "AsuraColosseum", "AsuraArenaNormalized", "AsuraMaxQi")
	watchAttributes(function()
		local elixirs = tonumber(player:GetAttribute("AsuraElixirs")) or 0
		local maximum = tonumber(player:GetAttribute("AsuraElixirsMax")) or 0
		setText(elixir, VitalsTags.flask(elixirs, maximum))
		self.LowElixirs = maximum > 0 and elixirs <= 1 and elixirs ~= 0
		if not self.LowElixirs then
			local color = if elixirs == 0 then MUTED else GOLD
			if elixir.TextColor3 ~= color then elixir.TextColor3 = color end
		end
		local transparency = if maximum > 0 then 0 else 0.4
		if elixir.TextTransparency ~= transparency then elixir.TextTransparency = transparency end
	end, "AsuraElixirs", "AsuraElixirsMax")
	watchAttributes(function()
		local name = player:GetAttribute("AsuraOffhand")
		setText(offhand, if type(name) == "string" and name ~= "None" then "Off: " .. (WEAPON_NAME[name] or name) else "")
	end, "AsuraOffhand")
	watchAttributes(function()
		-- One total: a death spills the whole purse, saved and unsaved alike, so no part of it may read as banked.
		local unsaved = tonumber(player:GetAttribute("AsuraUnbanked")) or 0
		local saved = tonumber(player:GetAttribute("AsuraEssence")) or 0
		setText(essence, string.format("%d ESSENCE", saved + unsaved))
	end, "AsuraEssence", "AsuraUnbanked")
	watchAttributes(function()
		setText(levelText, string.format("Lv. %d", tonumber(player:GetAttribute("AsuraLevel")) or 1))
	end, "AsuraLevel")

	table.insert(self.Disconnects, state:OnCue(function(cue: Cue)
		self:OnCue(cue)
	end))
	table.insert(self.Disconnects, state:OnEvent(function(event: CombatEvent)
		self:OnEvent(event)
	end))
	table.insert(self.Connections, player:GetAttributeChangedSignal("AsuraResult"):Connect(function()
		local result = player:GetAttribute("AsuraResult")
		if type(result) == "string" then
			local failed = string.sub(result, 1, 1) == "!"
			local text = if failed then REASONS[string.sub(result, 2)] else NOTICES[result]
			-- The beads teach a scroll: the card tells it, and the line is left with the lake.
			if (result == "SutraLearned" or result == "BeadsTaken") and GiftCard.give({ spell = "SutraOfMending" }) then
				text = if result == "SutraLearned" then NOTICES.RelicTaken else nil
			end
			if text then
				self:ShowToast(text)
			end
		end
	end))
	table.insert(self.Connections, player:GetAttributeChangedSignal("AsuraRegion"):Connect(function()
		local region = player:GetAttribute("AsuraRegion")
		local definition = if type(region) == "string" then World.Regions[region :: any] else nil
		if definition then
			self:ShowBanner(string.upper(definition.Name), "", 3)
		end
	end))
	-- A newly found place gets its name and a stinger. The first published value is the saved profile.
	local found: { [string]: boolean }? = nil
	local function discoveries()
		local raw = player:GetAttribute("AsuraDiscoveries")
		if type(raw) ~= "string" then return end
		local now: { [string]: boolean } = {}
		for id in string.gmatch(raw, "[^,]+") do now[id] = true end
		local new = WorldMap.newDiscoveries(found, now)
		found = now
		if #new > 0 then
			local id = new[#new]
			local Kit = require(sharedFolder:WaitForChild("HearthScene") :: ModuleScript)
			local function showDiscovery()
				self:ShowBanner(string.upper(WorldMap.placeName(id)), "Discovered", 3)
				-- A musical stinger, not combat: it plays on the Music bus (a voice line ducks it) at its own pitch.
				Audio.group(Audio.play("Discovery", SoundService, 0.40, false, 1), "Music")
			end
			if id == Kit.Id then
				task.spawn(function()
					local deadline = os.clock() + 75
					while self.Gui.Parent do
						local playing = player:GetAttribute(Kit.PlayingAttribute)
						local currentTime = os.clock()
						if playing == false or (playing == nil and currentTime >= deadline) then
							showDiscovery()
							return
						end
						if currentTime >= deadline + Kit.MaxSeconds then return end
						task.wait(0.1)
					end
				end)
			else
				showDiscovery()
			end
		end
	end
	discoveries()
	table.insert(self.Connections, player:GetAttributeChangedSignal("AsuraDiscoveries"):Connect(discoveries))
	return self
end

-------------------------------------------------------------------------------------------------
-- Incense Altar menu
-------------------------------------------------------------------------------------------------

function Controller.Intent(self: Interface, action: string, variant: string?)
	local callback = self.OnIntent
	if callback then
		callback(action, variant)
	end
end

function Controller.ShowPage(self: Interface, page: string)
	for name, frame in self.AltarPages do
		frame.Visible = name == page
	end
	if page == "Travel" then
		self:RefreshTravel()
	elseif page == "Level" then
		self:RefreshLevel()
	end
end

function Controller.BuildAltar(self: Interface)
	local frame = make("Frame", self.Gui, {
		Name = "AltarMenu",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 60, 0.5, 0),
		Size = UDim2.fromOffset(380, 440),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.12,
		Visible = false,
		ZIndex = 5,
	}) :: Frame
	make("UIScale", frame, { Scale = 0.8 })
	corner(frame, 6)
	stroke(frame, EDGE, 2)
	make("UIPadding", frame, {
		PaddingLeft = UDim.new(0, 18),
		PaddingRight = UDim.new(0, 18),
		PaddingTop = UDim.new(0, 14),
	})
	local title = label(frame, "Incense Altar", 30, TITLE_FONT, IVORY, {
		Size = UDim2.new(1, 0, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	label(frame, "RESTING SITE", 16, TITLE_FONT, EMBER, {
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local function page(name: string): Frame
		local container = make("Frame", frame, {
			Name = name,
			Position = UDim2.fromOffset(0, 70),
			Size = UDim2.new(1, 0, 1, -84),
			BackgroundTransparency = 1,
			Visible = false,
		}) :: Frame
		make("UIListLayout", container, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
		self.AltarPages[name] = container
		return container
	end

	-- Resting already set the checkpoint and refilled the flask (server restAt); the menu only
	-- offers deliberate next steps. Lin is summoned on request, never forced open by resting.
	local main = page("Main")
	self.AltarStatus = label(main, "Rested  ·  checkpoint set  ·  flask refilled", 16, BODY_FONT, MUTED, {
		Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0,
	})
	button(main, "Ascension", UDim2.new(1, 0, 0, 46), function()
		self:ShowPage("Level")
	end).LayoutOrder = 1
	button(main, "Summon Lady Lin", UDim2.new(1, 0, 0, 46), function()
		local altarId, summon = self.AltarId, self.OnSummon
		if altarId and summon then summon(altarId) end
	end).LayoutOrder = 2
	button(main, "Travel", UDim2.new(1, 0, 0, 46), function()
		self:ShowPage("Travel")
	end).LayoutOrder = 3
	button(main, "Leave", UDim2.new(1, 0, 0, 46), function()
		self:CloseAltar()
	end).LayoutOrder = 4

	local level = page("Level")
	self.Ascension = AltarAscension.build(level, function(attribute: string)
		self:Intent("LevelUp", attribute)
	end)
	button(level, "Back", UDim2.new(1, 0, 0, 40), function()
		self:ShowPage("Main")
	end).LayoutOrder = 10

	local travel = page("Travel")
	local list = make("ScrollingFrame", travel, {
		Name = "List",
		Size = UDim2.new(1, 0, 1, -52),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		LayoutOrder = 1,
	}) :: ScrollingFrame
	make("UIListLayout", list, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	self.TravelList = list
	button(travel, "Back", UDim2.new(1, 0, 0, 40), function()
		self:ShowPage("Main")
	end).LayoutOrder = 2

	self.Altar = frame
	self.AltarTitle = title
end

function Controller.RefreshLevel(self: Interface)
	AltarAscension.refresh(self.Ascension, self.Player)
end

function Controller.RefreshTravel(self: Interface)
	for _, child in self.TravelList:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local raw = self.Player:GetAttribute("AsuraAltars")
	local current = self.AltarId
	local index = 0
	for id in string.gmatch(if type(raw) == "string" then raw else "", "[^,]+") do
		local altar = World.Altars[id]
		if altar then
			index += 1
			local region = World.Regions[altar.Region]
			local entry = button(self.TravelList, altar.Name .. "   —   " .. region.Name, UDim2.new(1, -8, 0, 40), function()
				self:Intent("Travel", id)
			end)
			entry.TextSize = 17
			entry.LayoutOrder = index
			if id == current then
				entry.AutoButtonColor = false
				entry.TextColor3 = MUTED
				entry.Text = altar.Name .. "   (here)"
			end
		end
	end
end

function Controller.OpenAltar(self: Interface, altarId: string)
	local altar = World.Altars[altarId]
	self.AltarId = altarId
	self.AltarTitle.Text = if altar then altar.Name else "Incense Altar"
	self.Altar.Visible = true
	self.Input:SetMenu(true, "Altar")
	self:ShowPage("Main")
	-- Back steps out of Ascension/Travel first, then leaves the altar.
	ContextActionService:BindActionAtPriority(ALTAR_BACK, function(_: string, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			if self.AltarPages.Main.Visible then self:CloseAltar() else self:ShowPage("Main") end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 2, table.unpack(ALTAR_BACK_KEYS))
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = self.AltarPages.Main:FindFirstChildWhichIsA("TextButton", true)
	end
	-- Spring the altar in from the left; the authored UIScale (0.8) is the rest size.
	local scale = self.Altar:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = 0.72
		TweenService:Create(scale, UiKit.Motion.Open, { Scale = 0.8 }):Play()
	end
	self.Altar.Position = UDim2.new(0, 60 - UiKit.Motion.SlidePixels * 2, 0.5, 0)
	TweenService:Create(self.Altar, UiKit.Motion.Open, { Position = UDim2.new(0, 60, 0.5, 0) }):Play()
	UiKit.play("Open")
end

function Controller.CloseAltar(self: Interface)
	if not self.Altar.Visible then
		return
	end
	self.Altar.Visible = false
	self.AltarId = nil
	ContextActionService:UnbindAction(ALTAR_BACK)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(self.Altar) then GuiService.SelectedObject = nil end
	self.Input:SetMenu(false, "Altar")
	UiKit.play("Close")
end

-------------------------------------------------------------------------------------------------
-- Transient text
-------------------------------------------------------------------------------------------------

function Controller.ShowToast(self: Interface, text: string, seconds: number?)
	if not Visibility.of(self).Notices then return end -- nothing stale outlives the death screen
	setText(self.Toast, text)
	self.Toast.TextTransparency = 0
	self.Toast.TextStrokeTransparency = 0.6
	self.ToastUntil = os.clock() + (seconds or 2.4)
end

local function textHeight(label: TextLabel, size: Vector2, cache: TextBoundsCache): number
	local height = cache.Height
	local text = label.Text
	if height == nil or cache.Size ~= size or cache.Text ~= text then
		local measured = label.TextBounds.Y
		cache.Height, cache.Size, cache.Text = measured, size, text
		return measured
	end
	return height
end

-- The toast yields to the combat callout. Both labels share the same screen inset.
function Controller.YieldToast(self: Interface)
	local toast = self.Toast
	if toast.TextTransparency >= 1 then
		return
	end
	local callout = self.Callout
	local toastSize = toast.AbsoluteSize
	local scale = toastSize.Y / math.max(HudLayout.Toast.Height, 1)
	local current = toast.Position.Y.Offset + HudLayout.Toast.Bottom -- pixels already shifted, unscaled
	local shift = if self.TouchHud then 0 else HudLayout.Toast.Bottom - HudLayout.toastBottom(self.Gui.AbsoluteSize.Y)
	if callout and callout.Parent == self.Gui and callout.Text ~= "" and callout.TextTransparency < 0.5 then
		local calloutSize = callout.AbsoluteSize
		local bottom = callout.AbsolutePosition.Y + (calloutSize.Y + textHeight(callout, calloutSize, self.CalloutBounds)) / 2
		local slotTop = toast.AbsolutePosition.Y - current * scale + (toastSize.Y - textHeight(toast, toastSize, self.ToastBounds)) / 2
		shift += HudLayout.toastShift(slotTop + shift * scale, bottom) / math.max(scale, 1e-3)
	end
	if math.abs(shift - current) > 0.5 then toast.Position = UDim2.new(0.5, 0, 1, -HudLayout.Toast.Bottom + shift) end
end

function Controller.ShowBanner(self: Interface, title: string, subtitle: string, duration: number)
	if not Visibility.of(self).Notices then return end
	-- The region a player spawns into announces itself while the title is still up; the title owns the screen.
	if self.TitleActive == true or self.CreationOpen == true then return end
	self.Banner.TextColor3 = IVORY
	self.Banner.Position = UDim2.fromScale(0.5, 0.22)
	self.BannerSub.Position = UDim2.fromScale(0.5, 0.27)
	local constraint = self.Banner:FindFirstChildOfClass("UITextSizeConstraint")
	if constraint then constraint.MaxTextSize = 27 end
	self.Banner.Text = title
	self.BannerSub.Text = subtitle
	self.Banner.TextTransparency = 0
	self.BannerSub.TextTransparency = 0
	self.Banner.TextStrokeTransparency = 0.5
	self.BannerSub.TextStrokeTransparency = 0.6
	self.BannerUntil = os.clock() + duration
end

local function buildTelegraph(): Telegraph
	local billboard = make("BillboardGui", nil, {
		Name = "Telegraph", AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false,
	}) :: BillboardGui
	local glyph = label(billboard, "!", 40, TITLE_FONT, IVORY, {
		Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0.1,
	})
	return { Billboard = billboard, Glyph = glyph }
end

function Controller.Telegraph(self: Interface, entity: Entity, class: string, impact: number)
	local root = entity.Root
	if not root then
		return
	end
	local perilous = class == "Perilous"
	local telegraph = table.remove(self.TelegraphPool) or buildTelegraph()
	local billboard, glyph = telegraph.Billboard, telegraph.Glyph
	local size = if perilous then 110 else 50
	billboard.Size = UDim2.fromOffset(size, size)
	billboard.StudsOffset = Vector3.new(0, if entity.Boss then 5.5 else 4, 0)
	billboard.Adornee = root
	glyph.TextSize = if perilous then 96 else 40
	glyph.TextColor3 = if perilous then BLOOD else IVORY
	glyph.TextTransparency = 0
	billboard.Parent = self.Gui
	local remaining = math.max(impact - workspace:GetServerTimeNow(), 0.15) + 0.25
	local tween = TweenService:Create(glyph, TweenInfo.new(remaining, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1 })
	tween:Play()
	local timeout = task.delay(remaining, function()
		self.Telegraphs[telegraph] = nil
		billboard.Parent = nil
		billboard.Adornee = nil
		tween:Cancel()
		tween:Destroy()
		if #self.TelegraphPool < 4 then
			table.insert(self.TelegraphPool, telegraph)
		else
			billboard:Destroy()
		end
	end)
	self.Telegraphs[telegraph] = { Tween = tween, Timeout = timeout }
end

-------------------------------------------------------------------------------------------------
-- Cues and events
-------------------------------------------------------------------------------------------------

function Controller.ShowDeath(self: Interface)
	-- A Colosseum defeat is not a death: no essence is spilled and the duel result is shown instead.
	if self.DeathShown or type(self.Player:GetAttribute("AsuraColosseum")) == "string" then
		return
	end
	self.DeathShown = true
	self:CloseAltar()
	if self.OnDeathShown then self.OnDeathShown() end
	-- Clear anything mid-flight so the death screen stands alone.
	self.Toast.TextTransparency, self.Toast.TextStrokeTransparency, self.ToastUntil = 1, 1, 0
	self.Banner.TextTransparency, self.BannerSub.TextTransparency, self.BannerUntil = 1, 1, 0
	local frame = self.Death
	frame.Visible = true
	frame.BackgroundTransparency = 1
	self:DeathNote(self.DeathSpilled)
	if self.DeathArt and DeathStroke.on() then self.DeathArt:Play(); return end
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Sine)
	TweenService:Create(frame, info, { BackgroundTransparency = 0.05 }):Play()
	TweenService:Create(self.DeathTitle, TweenInfo.new(2.2, Enum.EasingStyle.Sine), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
	TweenService:Create(self.DeathSub, TweenInfo.new(2.8, Enum.EasingStyle.Sine), { TextTransparency = 0.1 }):Play()
	TweenService:Create(self.DeathDetail, TweenInfo.new(3.2, Enum.EasingStyle.Sine), { TextTransparency = 0.2 }):Play()
end

-- Loss, wake point and recovery goal, in that order.
function Controller.DeathNote(self: Interface, spilled: number)
	self.DeathSpilled = spilled
	local altarId = self.Player:GetAttribute("AsuraActiveAltar")
	local altar = if type(altarId) == "string" then World.Altars[altarId] else nil
	local lines = {}
	if spilled > 0 then table.insert(lines, string.format("%d essence spilled — reclaim it from your bloodstain", spilled)) end
	if altar then
		local wake = "You will wake at " .. altar.Name
		table.insert(lines, if self.DeathArt and DeathStroke.on() then '<font color="#E1C391">' .. wake .. "</font>" else wake)
	end
	self.DeathDetail.Text = table.concat(lines, "\n")
end

function Controller.HideDeath(self: Interface)
	if not self.DeathShown then
		return
	end
	self.DeathShown = false
	self.DeathSpilled = 0
	if self.DeathArt then self.DeathArt:Stop() end
	local info = TweenInfo.new(1.2, Enum.EasingStyle.Sine)
	TweenService:Create(self.Death, info, { BackgroundTransparency = 1 }):Play()
	for _, text in { self.DeathTitle, self.DeathSub, self.DeathDetail } do
		TweenService:Create(text, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	task.delay(1.25, function()
		if not self.DeathShown then
			self.Death.Visible = false
		end
	end)
end

-- Fades to the portal's light, holds while the server moves the fighter, then fades back in.
function Controller.Transition(self: Interface, fade: number, destination: string)
	local veil = self.Veil
	veil.Visible = true
	veil.BackgroundTransparency = 1
	self:CloseAltar()
	TweenService:Create(veil, TweenInfo.new(fade, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
	task.delay(fade + 0.35, function()
		local out = TweenService:Create(veil, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
		out.Completed:Connect(function()
			if veil.BackgroundTransparency >= 0.99 then
				veil.Visible = false
			end
		end)
		out:Play()
		if destination ~= "" then
			self:ShowBanner(string.upper(destination), "Arrived · the altar ahead is your checkpoint", 2.6)
		end
	end)
end

function Controller.OnEvent(self: Interface, event: CombatEvent)
	if event.Kind == "KO" and event.Target == self.State.LocalId then
		self:ShowDeath()
		self.MinibossSource = nil
		BossMusic.stop(self.BossScore)
	elseif event.Kind == "KO" and event.Target == self.MinibossSource then
		self:MinibossScore("KO", event.Target)
	elseif event.Kind == "StanceBreak" and event.Target == self.State.LocalId then
		self:ShowToast("Posture broken!")
	end
end

-- The minibosses' shared theme: it starts on the first MinibossEngaged while no boss fight is on, and ends on that
-- foe's MinibossDisengaged or KO (BossEncounterRules.minibossScore).
-- Boss lines and vocal sounds for this cue (BossVoiceCues). A key with no uploaded id plays nothing.
function Controller.BossVoice(self: Interface, cue: Cue, data: any)
	local beat = BossVoiceCues.beat(cue.Kind, data)
	if not beat or data.scene then return end -- a long change says its line itself (AnselmScene)
	local boss = tostring(data.boss or self.BossId or "")
	local oath = if data.oath then { Lines = {} :: { Sound }, Cut = false } else nil
	if oath then self.Oath = oath end
	local function twin(id: number?): string?
		local entity = if id then self.State:Get(id) else nil
		return if entity then BossVoiceCues.twinOf(entity.Model:GetAttribute("AsuraLookKey")) else nil
	end
	local function say(keys: { string }, id: number?, delay: number)
		for _, key in keys do
			local answer = BossVoiceCues.Answers[key]
			for _, line in { { key, delay }, if answer then { answer.Key, delay + answer.Delay } else nil } do
				task.delay(line[2], function()
					local entity = if id then self.State:Get(id) else nil
					if not entity or not entity.Root or not entity.Root.Parent or (oath and oath.Cut) then return end
					local sound = Audio.play(line[1], entity.Root, 1, false, 1, "ClipLength")
					if oath and sound then table.insert(oath.Lines, sound) end
				end)
			end
		end
	end
	local members = if type(data.members) == "table" then data.members else self.BossMembers
	if boss == "TwinSentinels" and cue.Kind == "BossEnrage" then -- the fallen twin's last words, then the survivor's oath
		local fallen = if members[1] == cue.Source then members[2] else members[1]
		say(BossVoiceCues.pick(boss, "Fall", twin(fallen)), fallen, 0)
		say(BossVoiceCues.pick(boss, "Oath", twin(cue.Source)), cue.Source, if data.oath then BossVoiceCues.OathAt[twin(cue.Source) or ""] or 0 else tonumber(data.duration) or 2)
	elseif boss == "TwinSentinels" and beat == "Victory" then -- whichever twin still stands
		for _, id in members do
			local entity = self.State:Get(id)
			if entity and not (entity.Snapshot and entity.Snapshot.State == "KO") then say(BossVoiceCues.pick(boss, beat, twin(id)), id, 0); break end
		end
	else
		say(BossVoiceCues.pick(boss, beat, if boss == "TwinSentinels" then twin(cue.Source) else data.phase), cue.Source, 0)
	end
end

-- The oath's clip starts once he has turned to his fallen brother and looked at him: what is left of his last swing would hold his feet.
function Controller.Swear(self: Interface, model: Model, delay: number, act: () -> ())
	local oath = self.Oath -- BossVoice began it with this cue
	if oath then oath.Model = model end
	-- his blade upright while he turns, where he has such a stance: held out in guard it went through his kneeling brother (film 730)
	if not BossAnimations.present(model, "IdleNeutral", 0) then BossAnimations.play(model, "Idle") end
	task.delay(delay, function() if model.Parent and not (oath and oath.Cut) then act() end end)
end

-- The oath's words at the foot of its scene, on EncounterHandoffController's shade, large enough to read on a phone; EndOath puts the banner back.
function Controller.OathWords(self: Interface)
	self.Banner.Position, self.BannerSub.Position = UDim2.fromScale(0.5, 0.75), UDim2.fromScale(0.5, 0.79)
	self.BannerSub.TextSize, self.BannerSub.TextColor3, self.BannerSub.Size, self.BannerSub.TextWrapped = 28, IVORY, UDim2.new(0.66, 0, 0, 72), true
	self.Banner.TextStrokeTransparency, self.BannerSub.TextStrokeTransparency = 0.3, 0.3
end

-- The oath's scene is over: its words go with it. Cut short, so do his line and his gesture.
function Controller.EndOath(self: Interface, cut: boolean)
	local oath = self.Oath
	if not oath then return end
	self.Oath, self.BannerUntil = nil, 0
	for _, word in { self.Banner, self.BannerSub } do word.TextTransparency, word.TextStrokeTransparency = 1, 1 end
	self.BannerSub.TextSize, self.BannerSub.TextColor3, self.BannerSub.Size, self.BannerSub.TextWrapped = 16, MUTED, UDim2.new(0.8, 0, 0, 24), false
	if not cut then return end
	oath.Cut = true
	for _, sound in oath.Lines do Audio.stop(sound) end
	if oath.Model and oath.Model.Parent then BossAnimations.play(oath.Model, "Idle") end
end
-- The scene's roar, its skip or its end: the held score starts, if the fight is still on.
function Controller.ReleaseScore(self: Interface)
	self.ScoreHeld = nil
	if self.BossId and self.BossFrame.Visible then BossMusic.set(self.BossScore, self.BossId, if self.FormOwed then tonumber(self.FormOwed.phase) or 2 else 1) end
end

-- The new form's name and its music: with the cue, or after a long change, unless the fight ended meanwhile.
function Controller.ShowForm(self: Interface, data: any)
	self.FormOwed = nil
	if data.scene and not self.BossId then return end
	self.BossPhase.Text = tostring(data.name or "")
	self:ShowBanner(string.upper(tostring(data.name or "")), tostring(data.line or ""), math.max(2.4, if data.scene then 0 else (tonumber(data.shot) or 0) - 0.4)) -- an oath's words stand until the line is spoken; EndOath takes them away
	BossMusic.set(self.BossScore, self.BossId or "", tonumber(data.phase) or 2)
end

function Controller.MinibossScore(self: Interface, kind: string, source: number)
	local playing, change = EncounterRules.minibossScore(self.MinibossSource, self.BossId ~= nil, kind, source)
	self.MinibossSource = playing
	if change == "Start" then
		BossMusic.set(self.BossScore, EncounterRules.MinibossScore, 1)
	elseif change == "Stop" then
		BossMusic.stop(self.BossScore)
	end
end

function Controller.OnCue(self: Interface, cue: Cue)
	local own = self.State.LocalId
	local data = cue.Data
	local isBossCue = string.sub(cue.Kind, 1, 4) == "Boss" or cue.Kind == "FogGateSealed"
	local ownEncounter = self.Player:GetAttribute("AsuraEncounter")
	if isBossCue then
		local participants = data.participants
		local entity = self.State:Get(cue.Source)
		local encounter = data.boss or (entity and entity.Model:GetAttribute("AsuraEncounter"))
		local included = type(participants) == "table" and table.find(participants, own) ~= nil
		local involved = encounter ~= nil and (encounter == self.BossId or encounter == ownEncounter)
		if cue.Kind == "BossParticipantLeft" then involved = cue.Source == own end
		if cue.Kind == "BossPaid" then involved = true end -- sent only to the player it paid (CharacterService.CueTo)
		if not included and not involved then return end
		self:BossVoice(cue, data)
	end
	local sourceEntity = self.State:Get(cue.Source)
	if isBossCue or (sourceEntity and sourceEntity.Model:GetAttribute("AsuraEncounter") == self.BossId and self.BossId ~= nil) then
		if not ShenPresentation.cue(cue, sourceEntity, self.State) then BossEffects.cue(cue, self.State); BossImpacts.cue(cue, self.State) end -- his authored effect replaces the generic one for that cue
		-- Skarn's StormVanish deals no damage, so it sends no Telegraph: its depart cue starts his authored clip (w29q, 11 Dec
		-- 2026: the rise ran on the gait's Hover and the arrival on Land, and DescendingThunder's tail held the take-off edge).
		-- His Orbit's lap sends no Telegraph either: its start cue defers the clip onto the lap's end, so the dive Telegraph that
		-- follows lands the strike contact (w29s: taken as the first contact, the strike pose came 2.5 s after he landed).
		if sourceEntity and not data.stray and (cue.Kind == "Telegraph" or cue.Kind == "BossSwing" or cue.Kind == "BossPhase" or cue.Kind == "BossEnrage"
			or (cue.Kind == "BossTeleport" and data.stage == "depart") or cue.Kind == "BossOrbit") then
			local function act()
				BossAnimations.action(sourceEntity.Model, cue.Kind == "BossPhase" or cue.Kind == "BossEnrage",
					if data.run then data.move .. "Run" else data.move, data.kind, data.impact or data.finish, data.ends)
			end
			if type(data.oath) == "number" then self:Swear(sourceEntity.Model, data.oath, act)
			else act() end
		end
	end
	if cue.Kind == "AltarRest" and cue.Source == own then
		local altarId = tostring(data.altar or "")
		self:ShowBanner("ALTAR KINDLED", tostring(data.name or ""), 2.5)
		self:OpenAltar(altarId)
	elseif cue.Kind == "AltarTravel" and cue.Source == own then
		self:ShowToast("You walk the incense road.")
	elseif cue.Kind == "LevelUp" and cue.Source == own then
		local attribute = tostring(data.attribute or "")
		self:ShowToast((LevelPreview.Labels[attribute] or attribute) .. " deepens.")
		task.delay(0.6, function()
			if self.Altar.Visible then
				self:RefreshLevel()
			end
		end)
	elseif cue.Kind == "LevelRefused" and cue.Source == own then
		self:ShowToast(if data.reason == "Not enough essence" then "Not enough essence." else "Cannot grow further.")
	elseif cue.Kind == "EssenceLost" and cue.Source == own then
		self:DeathNote(tonumber(data.amount) or 0)
	elseif cue.Kind == "EssenceRecovered" and cue.Source == own then
		self:ShowToast(string.format("Essence reclaimed  +%d", tonumber(data.amount) or 0))
	elseif cue.Kind == "MinibossEngaged" or cue.Kind == "MinibossDisengaged" then
		self:MinibossScore(cue.Kind, cue.Source)
	elseif cue.Kind == "BossIntro" or cue.Kind == "FogGateSealed" then
		self.MinibossSource = nil -- the boss's score replaces a miniboss's (BossMusic.set)
		self.BossEntity = cue.Source
		self.BossId = tostring(data.boss or "")
		if type(data.members) == "table" then self.BossMembers = data.members
		elseif #self.BossMembers == 0 then self.BossMembers = { cue.Source } end
		local boss = World.Bosses[self.BossId :: string]
		self.BossTitle.Text = Forge.tracked(if boss then boss.Name else tostring(data.title or ""))
		BossHud.decorate(self.BossFrame, if boss then boss.Title else "", if boss then math.max(#boss.Phases, #self.BossMembers) else 1)
		if DuoBars.bind(self.Duo, self.BossMembers, DuoBars.lockKey(self.Input.Device)) and boss then
			self.BossTitle.Text = Forge.tracked(string.match(boss.Title, "^([^:]+)") or boss.Name) -- each member is named on its own row
		end
		self.BossPhase.Text = tostring(data.name or "")
		if cue.Kind == "BossIntro" then self.BossQuiet = data.quiet == true end -- he only walks yet: his bar comes with BossRoused
		self.BossFrame.Visible = not self.BossQuiet
		if data.arrival then self.ScoreHeld = true end -- Skarn's arrival: his score waits for the roar (EncounterHandoffController)
		if not self.ScoreHeld then BossMusic.set(self.BossScore, self.BossId :: string, 1) end
	elseif cue.Kind == "BossRoused" then
		self.BossQuiet = false
		if cue.Source == self.BossEntity then self.BossFrame.Visible = true end
	elseif cue.Kind == "BossPhase" or cue.Kind == "BossEnrage" then
		if data.scene then self.FormOwed = data else self:ShowForm(data) end
		if data.survivor and #self.Duo.Rows == 0 then self.BossTitle.Text = Forge.tracked(tostring(data.survivor)) end
		if data.oath then self:OathWords() end
		if data.shot == nil then self.Camera:BossShot(cue.Source, tonumber(data.duration) or 2.4) end -- handoff shots: EncounterHandoffController
	elseif cue.Kind == "BossFinish" then
		self.Camera:BossShot(cue.Source, 1.3, true, tonumber(data.with))
	elseif cue.Kind == "BossKneel" then
		self:ShowToast("Ankles shattered — strike the head!")
	elseif cue.Kind == "BossGrab" and data.target == own then
		self.Camera:BossShot(cue.Source, tonumber(data.duration) or 1.2)
	elseif cue.Kind == "BossDefeated" then
		self:ShowBanner(tostring(data.banner or "GREAT FOE VANQUISHED"), "", 4)
		victoryAt = os.clock()
		self.Banner.TextColor3 = GOLD
		self.Banner.ZIndex, self.BannerSub.ZIndex = 20, 20
		self.Banner.Position = UDim2.fromScale(0.5, 0.45)
		self.BannerSub.Position = UDim2.fromScale(0.5, 0.51)
		local victoryVeil = self.Gui:FindFirstChild("VictoryVeil")
		if victoryVeil then victoryVeil:Destroy() end
		local veil = make("Frame", self.Gui, { Name = "VictoryVeil", Position = UDim2.fromScale(0, 0.36), Size = UDim2.fromScale(1, 0.22),
			BackgroundColor3 = INK, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 19 }) :: Frame
		TweenService:Create(veil, TweenInfo.new(4), { BackgroundTransparency = 1 }):Play()
		task.delay(4.2, function() veil:Destroy() end)
		self.Banner.TextSize = 44
		local constraint = self.Banner:FindFirstChildOfClass("UITextSizeConstraint")
		if constraint then constraint.MaxTextSize = 44 end
		HudKit.cue(HudKit.Sounds.Objective, 0.8, 0.7)
		HudKit.cue(HudKit.Sounds.Tick, 0.65, 1.4)
		-- The bars close now, but whoever just fell still has a Death clip to play.
		local fallen = self.BossFallen or {}
		for _, id in self.BossMembers or {} do table.insert(fallen, id) end
		self.BossFallen = fallen
		task.delay(6, function() if self.BossFallen == fallen then self.BossFallen = nil end end)
		self.BossEntity, self.BossId, self.BossMembers = nil, nil, {}
		self.BossFrame.Visible = false
		DuoBars.clear(self.Duo)
		BossMusic.stop(self.BossScore)
		task.delay(12, BossAnimations.prune) -- the corpse is removed after EnemyCorpseTime
		ShenPresentation.clear()
	elseif cue.Kind == "BossPaid" then
		-- The earner's payout, a second or more after the victory: under the banner while it is up, else a toast.
		local paid = if type(data.paid) == "table" then data.paid else {}
		local text = paidLine(paid)
		if text ~= "" then
			if os.clock() - victoryAt < 4 then self.BannerSub.Text = text else self:ShowToast(text) end
		end
	elseif cue.Kind == "BossReset" or cue.Kind == "BossParticipantLeft" then
		BossAnimations.prune()
		ShenPresentation.clear()
		self.BossEntity, self.BossId, self.BossMembers = nil, nil, {}
		self.BossFrame.Visible = false
		DuoBars.clear(self.Duo)
		BossMusic.stop(self.BossScore)
	elseif cue.Kind == "PortalTransit" and cue.Source == own then
		local fade = tonumber(data.fade) or 0.5
		self:Transition(fade, tostring(data.name or ""))
		task.delay(fade + 0.2, function() -- arrival faces the checkpoint; bring the view round with it
			local body = self.State:Own()
			if body and body.Root then self.Camera:Face(body.Root.CFrame.LookVector) end
		end)
	elseif cue.Kind == "HealRefused" and cue.Source == own then
		self:ShowToast(if data.reason == "AtCeiling" then "At your lowered ceiling · gourd kept · rest restores maximum health"
			else string.format("Health is full · gourd kept (%d left)", tonumber(data.charges) or 0))
	elseif cue.Kind == "RavineReturn" and cue.Source == own then
		self:ShowToast("The ravine mist carries you back to the bridge.")
	elseif cue.Kind == "MistReturn" and cue.Source == own then
		self:ShowToast("The mist carries you back to " .. tostring(data.place or "safe ground") .. ".")
	elseif cue.Kind == "SanctuaryCatch" and cue.Source == own then
		self:ShowToast("The clouds return you to the bonfire.")
	elseif cue.Kind == "RouteOpened" and cue.Source == own then
		self:ShowToast("The bar lifts. The ridge stairs lie open back to the Bamboo Gate.")
	elseif cue.Kind == "WeaponReinforced" and cue.Source == own then
		local weapon = tostring(data.weapon or "")
		self:ShowBanner("WEAPON REINFORCED", string.format("%s  +%d", WEAPON_NAME[weapon] or weapon, tonumber(data.level) or 0), 2.6)
	elseif cue.Kind == "MaterialFound" and cue.Source == own and GiftCard.give(data) then
		return -- a chest or a forged remembrance: one card for each thing it gave
	elseif cue.Kind == "MaterialFound" and cue.Source == own then
		self:ShowToast(data.message or string.format("+%d %s  ·  Master Smith Gao forges with it", tonumber(data.count) or 1, tostring(MATERIAL_NAME[tostring(data.material)] or data.material)), if data.message then 6 else nil)
	elseif cue.Kind == "GourdRefilled" and cue.Source == own then
		self:ShowToast(string.format("Gourd refilled  (x%d)", tonumber(data.charges) or 0))
	elseif cue.Kind == "MinibossReward" and cue.Source == own then
		-- An optional foe's one-time reward (WorldService.grantMinibossReward): its banner, the Essence, and the gourd's new charge.
		local gain = string.format("+%d essence", tonumber(data.essence) or 0)
		self:ShowBanner(tostring(data.banner or "FOE VANQUISHED"),
			if data.gourd then string.format("%s  ·  gourd +1  (x%d)", gain, tonumber(data.max) or 0) else gain, 4)
		self.Banner.TextColor3 = GOLD
		HudKit.cue(HudKit.Sounds.Objective, 0.8, 0.7)
	elseif cue.Kind == "Telegraph" then
		local entity = self.State:Get(cue.Source)
		if entity and type(data.impact) == "number" then
			if entity.Boss and not data.stray then self:Telegraph(entity, tostring(data.class or "Heavy"), data.impact) end -- mobs: EnemyBars; stray: a bolt of the sky, his body does nothing
			-- Perilous counters are named by CombatCallouts.warn (top callout priority), not a toast.
		end
	end
end

-------------------------------------------------------------------------------------------------
-- Per-frame refresh
-------------------------------------------------------------------------------------------------

function Controller.UpdateVitals(self: Interface, snapshot: Snapshot)
	local widths = self.FillWidths
	local maxHP = math.max(snapshot.MaxHP, 1)
	local deficit = math.clamp(snapshot.PermanentDeficit / maxHP, 0, 1)
	local active = math.clamp(snapshot.ActiveHP / maxHP, 0, 1 - deficit)
	local recoverable = math.clamp(snapshot.RecoverableHP / maxHP + active, active, 1 - deficit)
	setFill(widths, self.HealthGauge.Fill, active)
	setFill(widths, self.Recoverable, recoverable)
	local recoveryColor = if snapshot.RallyActive then lerpColor(EMBER, GOLD, 0.5 + Effects.flash(0.5) * math.sin(self.Clock * 6)) else EMBER
	if self.LastRecoveryColor ~= recoveryColor then
		self.LastRecoveryColor = recoveryColor
		self.Recoverable.BackgroundColor3 = recoveryColor
	end
	setFill(widths, self.Deficit, deficit)
	setVisible(self.Deficit, deficit > 0)
	local stamina = math.clamp(snapshot.Stamina / math.max(snapshot.MaxStamina, 1), 0, 1)
	setFill(widths, self.StaminaGauge.Fill, stamina)
	local staminaBroken = snapshot.State == "StaminaBroken"
	if self.StaminaBroken ~= staminaBroken then
		self.StaminaBroken = staminaBroken
		self.StaminaGauge.Fill.BackgroundColor3 = if staminaBroken then MUTED else Style.Bone
	end
	local maxQi = self.MaxQi
	local qi = math.floor(snapshot.Qi)
	if self.LastQi ~= qi or self.LastMaxQi ~= maxQi then
		self.LastQi, self.LastMaxQi = qi, maxQi
		self.QiText.Text = string.format("%d / %d", math.floor(snapshot.Qi), maxQi)
	end
	setFill(widths, self.QiGauge.Fill, math.clamp(snapshot.Qi / maxQi, 0, 1))
	setPosture(widths, self.OwnPosture, snapshot.Posture / math.max(snapshot.PostureCapacity, 1), snapshot.State == "StanceBroken", true)
	local health, ceiling = math.floor(snapshot.ActiveHP + 0.5), math.floor(maxHP - snapshot.PermanentDeficit + 0.5)
	if self.LastHealth ~= health or self.LastHealthCeiling ~= ceiling then
		self.LastHealth, self.LastHealthCeiling = health, ceiling
		self.HealthText.Text = string.format("%d / %d", health, ceiling)
	end
	if self.LastWeapon ~= snapshot.Weapon then
		self.LastWeapon = snapshot.Weapon
		setText(self.WeaponName, Weapons.get(snapshot.Weapon).Name)
	end
	VitalsTags.update(self.Tags, snapshot, self.Clock)
end

function Controller.UpdateLock(self: Interface, own: Entity?, ownSnapshot: Snapshot?)
	local target = self.Camera:LockedEntity()
	local snapshot = target and target.Snapshot
	if not target or not target.Root or not snapshot or not Visibility.of(self).Combat then
		if self.Billboard.Enabled then self.Billboard.Enabled = false end
		setVisible(self.Deathblow, false)
		return
	end
	if self.Billboard.Adornee ~= target.Root then self.Billboard.Adornee = target.Root end
	local offset = Vector3.new(0, if target.Boss then 3 else 1.6, 0)
	if self.Billboard.StudsOffset ~= offset then self.Billboard.StudsOffset = offset end
	if not self.Billboard.Enabled then self.Billboard.Enabled = true end
	local distance = if own and own.Root then Bodies.deathblowDistance((target.Root :: BasePart).Parent, (target.Root :: BasePart).Position, (own.Root :: BasePart).Position) else math.huge
	local ready = snapshot.State == "StanceBroken" and distance <= Settings.Deathblow.Range + 0.5
		and ownSnapshot ~= nil and ownSnapshot.State ~= "KO"
	setVisible(self.LockKanji, snapshot.State == "StanceBroken")
	if self.LastLockReady ~= ready then
		self.LastLockReady = ready
		self.LockKanji.TextTransparency = if ready then 0 else 0.55
	end
	setVisible(self.Deathblow, ready)
	if ready then
		local pulse = 0.5 + 0.5 * math.sin(self.Clock * 7)
		self.DeathblowKanji.TextTransparency = 0.7 + 0.15 * pulse
		local key = self.Input:Label("Heavy")
		if self.LastDeathblowKey ~= key then
			self.LastDeathblowKey = key
			setText(self.DeathblowPrompt, if key ~= "" then string.format("DEATHBLOW   [%s]", key) else "DEATHBLOW   [HEAVY]")
		end
	end
end

function Controller.UpdateBoss(self: Interface)
	local fallen = self.BossFallen
	if fallen then
		for _, id in fallen do
			local entity = self.State:Get(id)
			if entity then
				BossAnimations.sync(entity.Model, entity.Snapshot and entity.Snapshot.State, entity.Snapshot)
				ShenPresentation.sync(entity.Model, entity.Snapshot and entity.Snapshot.State)
			end
		end
	end
	if self.BossEntity == nil then return end
	for _, id in self.BossMembers do
		local entity = self.State:Get(id)
		if entity then
			BossAnimations.sync(entity.Model, entity.Snapshot and entity.Snapshot.State, entity.Snapshot)
			ShenPresentation.sync(entity.Model, entity.Snapshot and entity.Snapshot.State)
		end
	end
	if #self.Duo.Rows > 0 then
		DuoBars.update(self.Duo, self.State, self.Camera:LockedEntity(), not Visibility.of(self).Boss)
		return
	end
	local active, recoverable, posture, broken = BossHud.values(self.BossFrame, self.State, self.BossMembers)
	local widths = self.FillWidths
	setFill(widths, self.BossActive, active)
	setFill(widths, self.BossRecoverable, recoverable)
	setPosture(widths, self.BossPosture, posture, broken)
end

function Controller.Update(self: Interface, dt: number)
	self.Clock += dt
	local now = os.clock()
	local own = self.State:Own()
	local snapshot = own and own.Snapshot
	if snapshot then
		self:UpdateVitals(snapshot)
		if snapshot.State == "KO" then
			self:ShowDeath()
		elseif self.DeathShown then
			self:HideDeath()
		end
	end
	self:UpdateLock(own, snapshot)
	self:UpdateBoss()
	local layers = Visibility.of(self)
	setVisible(self.Vitals, layers.Vitals)
	setVisible(self.Loadout, layers.Vitals)
	setVisible(self.BossFrame, self.BossEntity ~= nil and not self.BossQuiet and layers.Boss)
	if self.LowElixirs then
		local color = lerpColor(EMBER, BLOOD, 0.5 + Effects.flash(0.5) * math.sin(self.Clock * 5))
		if self.ElixirText.TextColor3 ~= color then self.ElixirText.TextColor3 = color end
	end

	if self.Altar.Visible then
		local altar = if self.AltarId then World.Altars[self.AltarId] else nil
		local root = own and own.Root
		if not altar or not root then
			self:CloseAltar()
		else
			local p = altar.Placement
			if (root.Position - Vector3.new(p.X, p.Y, p.Z)).Magnitude > altar.Radius + 6 then
				self:CloseAltar()
			end
		end
	end

	if now > self.ToastUntil and self.Toast.TextTransparency < 1 then
		self.Toast.TextTransparency = math.min(1, self.Toast.TextTransparency + dt * 2)
		self.Toast.TextStrokeTransparency = math.max(self.Toast.TextTransparency, 0.6)
	end
	self:YieldToast()
	GiftCard.update(self, dt)
	if now > self.BannerUntil and self.Banner.TextTransparency < 1 then
		local fade = math.min(1, self.Banner.TextTransparency + dt * 1.2)
		self.Banner.TextTransparency = fade
		self.BannerSub.TextTransparency = fade
		self.Banner.TextStrokeTransparency = math.max(fade, 0.5)
		self.BannerSub.TextStrokeTransparency = math.max(fade, 0.6)
	end
end

function Controller.Destroy(self: Interface)
	BossMusic.stop(self.BossScore)
	BossAnimations.clear()
	ShenPresentation.clear()
	GiftCard.clear()
	for _, disconnect in self.Disconnects do
		disconnect()
	end
	table.clear(self.Disconnects)
	for _, connection in self.Connections do
		connection:Disconnect()
	end
	table.clear(self.Connections)
	for _, playback in self.Telegraphs do
		task.cancel(playback.Timeout)
		playback.Tween:Cancel()
		playback.Tween:Destroy()
	end
	table.clear(self.Telegraphs)
	for _, telegraph in self.TelegraphPool do telegraph.Billboard:Destroy() end
	table.clear(self.TelegraphPool)
	ContextActionService:UnbindAction(ALTAR_BACK)
	self.Input:SetMenu(false, "Altar")
	self.Gui:Destroy()
end

return Controller
