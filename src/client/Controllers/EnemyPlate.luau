--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/EnemyPlate
-- One overhead enemy plate for EnemyBars: attack warning (icon + closing ring + cue text), name,
-- health bar with damage trail and diamond caps, a centre-out posture bar and, on a guard, its knots.
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local Sakura = require(script.Parent:WaitForChild("SakuraKit") :: ModuleScript)
local Icons = require(script.Parent:WaitForChild("MoveIcons") :: ModuleScript)
local KnotPips = require(script.Parent:WaitForChild("KnotPips") :: ModuleScript)
local Settings = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("CombatSettings") :: ModuleScript) :: any

local Plate = {}
local C = Sakura.Colors

-- Customization ------------------------------------------------------------------------------
local HEIGHT = 3.4 -- studs above the root part
local WIDTH = 150 -- health bar width (px)
-- The ring turns gold this long before impact: the deflect window from the combat rules plus a
-- reaction lead (TIMING_CONTRACT: cue = DeflectWindow + ReactionLead). A press counts for a
-- reaction time from the lead to the lead plus the window: 0.17 to 0.27 s, around ordinary
-- reaction. A cue at the window's own start would leave 0.10 s, too short to react to.
Plate.ReactionLead = 0.17
local PARRY_WINDOW = Settings.Posture.DeflectWindow + Plate.ReactionLead
local CLASS_TEXT: { [string]: string } = { Light = "SLASH", Heavy = "HEAVY", Perilous = "PERILOUS" }

export type Plate = {
	Gui: BillboardGui, Name: TextLabel, Fill: Frame, Trail: Frame, Posture: Frame, Track: Frame, PostureTrack: Frame, Warn: Frame, Ring: Frame, RingStroke: UIStroke,
	Cue: TextLabel, Icon: CanvasGroup?, IconKind: string, Trailing: number, Raw: string, Class: string, Start: number, Impact: number, Counter: string?,
	Adornee: BasePart?, Mode: string, Lift: number, Knots: KnotPips.Row, OpenMark: TextLabel, MarkShown: string,
	FillRatio: number, TrailRatio: number, PostureRatio: number, PostureColor: Color3, NameColor: Color3,
	DeferredTelegraphTime: number?, WarningShown: boolean, RingScale: number, RingColor: Color3, RingThickness: number, CueText: string, CueColor: Color3,
}

function Plate.build(gui: ScreenGui, entity: any, range: number): Plate
	local billboard = HudKit.make("BillboardGui", gui, {
		Name = "EnemyPlate", Size = UDim2.fromOffset(WIDTH + 30, 88), StudsOffsetWorldSpace = Vector3.new(0, HEIGHT, 0),
		AlwaysOnTop = true, LightInfluence = 0, MaxDistance = range * 1.5, ResetOnSpawn = false, Adornee = entity.Root,
		Enabled = false, SizeOffset = Vector2.zero,
	}) :: BillboardGui
	local warn = HudKit.make("Frame", billboard, {
		Name = "Warn", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 17), Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = C.Ink, BackgroundTransparency = 0.1, Visible = false,
	}) :: Frame
	HudKit.make("UICorner", warn, { CornerRadius = UDim.new(1, 0) })
	local ring = HudKit.make("Frame", warn, {
		Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
	}) :: Frame
	HudKit.make("UICorner", ring, { CornerRadius = UDim.new(1, 0) })
	local ringStroke = HudKit.make("UIStroke", ring, { Color = C.Ivory, Thickness = 2 }) :: UIStroke
	local cue = HudKit.label(billboard, "", 13, Enum.Font.GothamBold, C.Ivory, {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, 20, 0, 17), Size = UDim2.fromOffset(90, 16),
		TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.2, Visible = false,
	})
	local name = HudKit.label(billboard, entity.Name, 14, Enum.Font.Garamond, C.Ivory, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 34), Size = UDim2.fromOffset(WIDTH, 15), TextStrokeTransparency = 0.25, Visible = false,
	})
	local track = HudKit.make("Frame", billboard, {
		Name = "Health", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 51), Size = UDim2.fromOffset(WIDTH, 9),
		BackgroundColor3 = C.Track, BorderSizePixel = 0, Visible = false,
	}) :: Frame
	HudKit.make("UIStroke", track, { Color = C.Ink, Thickness = 1.5 })
	local trail = HudKit.make("Frame", track, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Blossom, BorderSizePixel = 0 }) :: Frame
	local fill = HudKit.make("Frame", track, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Crimson, BorderSizePixel = 0 }) :: Frame
	HudKit.make("UIGradient", fill, { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 120, 130), Color3.fromRGB(140, 10, 26)) })
	for _, x in { 0, 1 } do Sakura.diamond(track, 10, UDim2.fromScale(x, 0.5), C.Gold, C.Ink) end
	local postureTrack = HudKit.make("Frame", billboard, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 65), Size = UDim2.fromOffset(WIDTH * 0.75, 4),
		BackgroundColor3 = C.Ink, BackgroundTransparency = 0.3, BorderSizePixel = 0, Visible = false,
	}) :: Frame
	local posture = HudKit.make("Frame", postureTrack, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Gold, BorderSizePixel = 0,
	}) :: Frame
	-- "OPEN" beside the posture bar while the foe can neither guard nor deflect: the recoil after a
	-- deflected blow or a dodged swing's recovery, the window for a free counter. Steady, never flashing.
	local openMark = HudKit.label(billboard, "OPEN", 10, Enum.Font.GothamBold, C.Ivory, {
		Name = "Open", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, WIDTH * 0.375 + 4, 0, 67), Size = UDim2.fromOffset(70, 12),
		TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.2, Visible = false,
	})
	-- A guard's knots sit under the posture bar, where the eye already is when the stance breaks.
	local knots = KnotPips.build(billboard, UDim2.new(0.5, 0, 0, 72), Vector2.new(0.5, 0), 10, C.Crimson, C.Gold)
	return {
		Gui = billboard, Name = name, Fill = fill, Trail = trail, Posture = posture, Track = track, PostureTrack = postureTrack, Warn = warn, Ring = ring, RingStroke = ringStroke,
		Cue = cue, Icon = nil, IconKind = "", Trailing = 1, Raw = "", Class = "", Start = 0, Impact = 0, Counter = nil,
		Adornee = entity.Root, Mode = "Hidden", Lift = 0, Knots = knots, OpenMark = openMark, MarkShown = "",
		FillRatio = 1, TrailRatio = 1, PostureRatio = 0, PostureColor = C.Gold, NameColor = C.Ivory,
		DeferredTelegraphTime = nil, WarningShown = false, RingScale = 1, RingColor = C.Ivory, RingThickness = 2, CueText = "", CueColor = C.Ivory,
	}
end

-- True while an attack warning is (or is about to be) on screen.
function Plate.warning(plate: Plate, now: number): boolean
	local remaining = plate.Impact - now
	return remaining > -0.12 and remaining < 3
end

local function drawTelegraph(plate: Plate, now: number)
	local remaining = plate.Impact - now
	local shown = Plate.warning(plate, now)
	if shown ~= plate.WarningShown then
		plate.WarningShown = shown
		plate.Warn.Visible, plate.Cue.Visible = shown, shown
	end
	if not shown then return end
	local perilous = plate.Class == "Perilous"
	local kind = if perilous then "Perilous" elseif plate.Class == "Heavy" then "Heavy" else "Light"
	if kind ~= plate.IconKind then
		if plate.Icon then (plate.Icon :: CanvasGroup):Destroy() end
		plate.Icon = if perilous then nil else Icons.draw(plate.Warn, kind, 28)
		plate.IconKind = kind
		plate.Warn.BackgroundColor3 = if perilous then C.Crimson else C.Ink
		local bang = plate.Warn:FindFirstChild("Bang")
		if perilous and not bang then
			HudKit.label(plate.Warn, "!", 22, Enum.Font.GothamBlack, C.Ivory, { Name = "Bang", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		elseif bang and not perilous then
			bang:Destroy()
		end
	end
	local lead = math.max(plate.Impact - plate.Start, 0.05)
	local closing = math.clamp(remaining / lead, 0, 1)
	local ringScale = 1 + closing * 1.6
	if ringScale ~= plate.RingScale then
		plate.RingScale = ringScale
		plate.Ring.Size = UDim2.fromScale(ringScale, ringScale)
	end
	local window = remaining <= PARRY_WINDOW
	local ringColor = if window then C.Gold elseif perilous then C.Crimson else C.Ivory
	if ringColor ~= plate.RingColor then
		plate.RingColor = ringColor
		plate.RingStroke.Color = ringColor
	end
	local thickness = if window then 3 else 2
	if thickness ~= plate.RingThickness then
		plate.RingThickness = thickness
		plate.RingStroke.Thickness = thickness
	end
	local cueText = if perilous then string.upper(plate.Counter or "Dodge") .. "!" elseif window then "PARRY!" else CLASS_TEXT[plate.Class] or "ATTACK"
	if cueText ~= plate.CueText then
		plate.CueText = cueText
		plate.Cue.Text = cueText
	end
	local cueColor = if perilous then C.Crimson elseif window then C.Gold else C.Ivory
	if cueColor ~= plate.CueColor then
		plate.CueColor = cueColor
		plate.Cue.TextColor3 = cueColor
	end
end

-- Reads the NPC's published attack ("class|move|impactTime") and animates the warning ring.
function Plate.telegraph(plate: Plate, model: Model, now: number)
	local raw = model:GetAttribute("AsuraTelegraph")
	if type(raw) == "string" and raw ~= plate.Raw then
		plate.Raw = raw
		local class, _, impact = string.match(raw, "^(%a+)|([^|]*)|([%d%.]+)$")
		if class and tonumber(impact) then
			plate.Class, plate.Start, plate.Impact, plate.Counter = class, now, tonumber(impact) :: number, nil
		end
	elseif raw == nil and plate.Raw ~= "" then -- the attack was called off: its countdown goes too
		plate.Raw, plate.Impact = "", 0
	end
	if plate.DeferredTelegraphTime == nil then drawTelegraph(plate, now) end
end

-- Focus keeps only the warning, and Compact hides the name.
function Plate.mode(plate: Plate, mode: string, lift: number)
	local enabled = mode ~= "Hidden"
	local now = plate.DeferredTelegraphTime
	plate.DeferredTelegraphTime = nil
	if enabled and now then drawTelegraph(plate, now) end
	if lift ~= plate.Lift then
		plate.Lift = lift
		plate.Gui.SizeOffset = Vector2.new(0, lift / plate.Gui.Size.Y.Offset) -- +Y raises the plate
	end
	local previous = plate.Mode
	if mode ~= previous then
		local name = mode == "Full"
		if name ~= (previous == "Full") then
			plate.Name.Visible = name
		end
		local bars = name or mode == "Compact"
		if bars ~= (previous == "Full" or previous == "Compact") then
			plate.Track.Visible, plate.PostureTrack.Visible = bars, bars
		end
		-- Update the plate before enabling it so it shows the current warning immediately.
		if enabled ~= (previous ~= "Hidden") then
			plate.Gui.Enabled = enabled
		end
		plate.Mode = mode
	end
end

return table.freeze(Plate)
