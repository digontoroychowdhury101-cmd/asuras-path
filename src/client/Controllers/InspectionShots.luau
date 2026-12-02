--!strict
-- Camera plans for the item inspection stage: which presets an item gets, in what order, how each one moves,
-- and the rules that sort a model's parts into those presets. Pure data and rules, no Roblox services, so the
-- offline suite (tools/test_inspection.luau) can run them. Reference timings: outputs/research/inspection/VIDEO_ANALYSIS.md.
local Shots = {}

export type Shot = { Name: string, Yaw: number, Pitch: number, Fov: number, Duration: number, Settle: string }

-- Yaw and pitch are degrees offset from the stage's own orbit. Distance is never stored: each shot fits its parts.
-- Settle "InOut" is a sine ease for part moves; "Out" is a quartic ease for the pull-back to the overview.
local LENS = 44 -- reference lens: moderate, 40 to 50 degrees vertical
local PART_MOVE = 0.8
local RESET_MOVE = 0.7

local function shot(name: string, yaw: number, pitch: number, duration: number, settle: string): Shot
	return { Name = name, Yaw = yaw, Pitch = pitch, Fov = LENS, Duration = duration, Settle = settle }
end

local WEAPON: { [string]: Shot } = {
	Whole = shot("Whole", 20, -9, RESET_MOVE, "Out"),
	Blade = shot("Blade", -11, -4, PART_MOVE, "InOut"),
	Collar = shot("Collar", -18, -10, PART_MOVE, "InOut"),
	Guard = shot("Guard", -26, -18, PART_MOVE, "InOut"),
	Grip = shot("Grip", 27, -7, PART_MOVE, "InOut"),
	Pommel = shot("Pommel", 29, -4, PART_MOVE, "InOut"),
}
local WEAPON_ORDER = { "Whole", "Blade", "Collar", "Guard", "Grip", "Pommel" }

local ARMOR: { [string]: Shot } = {
	Whole = shot("Whole", -17, -4, RESET_MOVE, "Out"),
	Torso = shot("Torso", 12, -7, PART_MOVE, "InOut"),
	Arms = shot("Arms", -30, -10, PART_MOVE, "InOut"),
	Legs = shot("Legs", 16, -19, PART_MOVE, "InOut"),
}
local ARMOR_ORDER = { "Whole", "Torso", "Arms", "Legs" }

-- Items with no part presets get the overview only.
local ITEM: { [string]: Shot } = {
	Whole = shot("Whole", 20, -9, RESET_MOVE, "Out"),
}
local ITEM_ORDER = { "Whole" }

-- First match wins, so the specific pieces are checked before the broad ones.
local RULES: { [string]: { { slot: string, words: { string } } } } = {
	Weapon = {
		{ slot = "Pommel", words = { "Pommel", "Counterweight" } },
		{ slot = "Collar", words = { "Collar", "Habaki", "Ferrule", "Bolster" } },
		{ slot = "Guard", words = { "Guard", "Mouth" } },
		{ slot = "Grip", words = { "Grip", "Binding", "Staff", "ChainLink", "WeightedChain" } },
		{ slot = "Blade", words = { "Blade", "HonedEdge", "PointFacet", "ShadowSai", "Rib", "FocusJade", "Censer" } },
	},
	Armor = {
		{ slot = "Torso", words = { "Torso" } },
		{ slot = "Arms", words = { "Arm", "Hand" } },
		{ slot = "Legs", words = { "Leg", "Foot" } },
	},
}

-- Drag and arrow sensitivity, and the zoom range. Zoom above 1 pulls the camera back.
Shots.ArrowStep = math.pi / 10
Shots.ZoomMin = 0.32
Shots.ZoomMax = 2.8
Shots.ZoomDepth = 0.35
Shots.WheelBase = 1.14
Shots.ZoomButton = 1.28
local YAW_PER_PIXEL = 0.009
local PITCH_PER_PIXEL = 0.006
local PITCH_LIMIT = 1

-- The shot table and its order for an item kind. Unknown kinds are treated as items.
function Shots.order(kind: string): { string }
	if kind == "Armor" then return ARMOR_ORDER end
	if kind == "Weapon" then return WEAPON_ORDER end
	return ITEM_ORDER
end

function Shots.lens(kind: string, name: string): Shot
	local table_ = if kind == "Armor" then ARMOR elseif kind == "Weapon" then WEAPON else ITEM
	return table_[name] or ITEM.Whole
end

-- The slot a part belongs to, or nil. `key` is the part name for weapons and the AsuraBone attribute for armour.
function Shots.slotOf(kind: string, key: string): string?
	local rules = RULES[kind]
	if not rules then return nil end
	for _, rule in rules do
		for _, word in rule.words do
			if string.find(key, word, 1, true) then return rule.slot end
		end
	end
	return nil
end

-- Orbit by a pointer delta in pixels. Returns the new yaw and pitch.
function Shots.drag(yaw: number, pitch: number, dx: number, dy: number): (number, number)
	return yaw - dx * YAW_PER_PIXEL, math.clamp(pitch - dy * PITCH_PER_PIXEL, -PITCH_LIMIT, PITCH_LIMIT)
end

function Shots.zoom(zoom: number, factor: number): number
	return math.clamp(zoom * factor, Shots.ZoomMin, Shots.ZoomMax)
end

-- The camera offset for a zoom level, along the fit camera's view axis, in studs.
function Shots.depth(zoom: number): number
	return (zoom - 1) * Shots.ZoomDepth
end

return table.freeze(Shots)
