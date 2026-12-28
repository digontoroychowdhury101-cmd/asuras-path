--!strict
-- ModuleScript: StarterPlayerScripts/Controllers/LakeLight
-- What this player's own machine adds to the new look of Anselm's lake (Shared/LakeLook): the lights on the fight, a small one in each
-- lantern, dark still water, low mist at the rim and behind him, his six brothers in the water (LakeBrothers). EnvironmentController calls `step` five times a second with the name of the light.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
local Look = require(Shared:WaitForChild("LakeLook") :: ModuleScript) :: any
local Overworld = require(Shared:WaitForChild("Overworld") :: ModuleScript) :: any
local LakeRules = require(Shared:WaitForChild("ShenLakeRules") :: ModuleScript) :: any
local Assets = require(Shared:WaitForChild("PresentationAssets") :: ModuleScript) :: any
local Effects = require(Shared:WaitForChild("EffectsPreference") :: ModuleScript) :: any
local Brothers = require(script.Parent.LakeBrothers) :: any
local rgb = Color3.fromRGB

local Light = {}
Light.Reach = 560 -- studs from the ring: beyond it none of this is made. The temple's upper hall, from where he is seen rising, is 463 away
Light.Lamp = { Color = rgb(255, 168, 92), Range = 18, Glass = rgb(190, 96, 36) } -- Glass: in a fight; the fight's bright picture burnt its own colour out to yellow (engine still, 26 Dec 2026). Range: in the lantern itself; hung over the water it painted the lake orange (film 634), and reaching 30 it drew an orange bar on it (film 777)
-- The rock round the lake is mixed with grass, gravel and mud, and by lantern light their bright green and sand lay on it like a camouflage net
-- (films 1240 and before; four raters named the wall). In a fight, on this screen, the three have the drawn colour of the rock beside them: each tint
-- is that colour divided by the average of its own ground picture. Outside a fight, and for everybody else, nothing changes.
Light.Dye = { Grass = rgb(118, 116, 167), Ground = rgb(111, 115, 119), Mud = rgb(210, 241, 255) }
-- Where rock stands within Reach studs behind a lantern, its light runs along it, or the wall has no relief: a lamp Off studs before the rock, as high as the
-- flame, or the lake mirrors it within its Range. It is that lantern's: it goes out with it.
-- Off: at 8 the light lay evenly and ended round, two pale discs on the far shore (engine still, 26 Dec 2026); this close it fades from its middle on.
Light.Rake = { Reach = 140, Off = 4, Range = 44 }
-- The still lake shows a flame only as crumbs. So each lantern draws its own streak on the water, towards whoever looks: strongest where a mirror would show the
-- flame, broken across as ripples break it, which stand still with reduced effects. Past: how far beyond that place it runs, as a share; Long: studs at most; Up: over the water.
Light.Trail = { Wide = { 1.1, 3.2 }, Past = 1.4, Long = 75, Alpha = 0.6, Up = 0.2, Bars = 17 }
Light.Mist = { Rate = 2.5, Life = 16, Size = 34, Alpha = 0.95 }
Light.FadeIn = 2.4 -- seconds, as long as EnvironmentController takes for the rest
-- The ring's walls are not drawn, so a low mist rises off the water along one as the player comes near it: `From` studs away it starts.
-- It takes no lamp's light and stands outside the ring: beside the temple steps their lamps burnt it out white, and whoever stood at the edge
-- stood in it to the shoulders (film 1226). Rate and Alpha: looked at along the wall some fifteen puffs lie over one another.
Light.Wall = { From = 12, Full = 4, Rate = 12, Long = 26, Up = 2, Out = 4, Alpha = 0.8, Behind = 0.3, Pale = rgb(112, 122, 125) } -- Out: studs beyond the wall; Up: born over the water, or its surface cuts every puff along one straight line (film 1163); Behind: its share when the wall stands between him and his lens
-- A low bank of mist behind him, wherever the lens stands: his outline is read against it.
-- It floats: a puff that dips into the water is cut off there in a straight line, and lower it hides the warnings behind it (film 777).
-- Wide, thin and unlit: lit by his own lamps it was one white blob (film 777).
Light.Bank = { Away = 13, Up = 7, Size = Vector3.new(76, 3, 16), Rate = 16, Life = 3.6, Lit = 0 }
-- The quiet ground behind him while he rises (Light.behind): the fight's own thick air, but dull, and a darker bank. Before, he knelt against
-- green and brown rags of rock (film 1127), and in air as thick as the fight's but darker still did (1231): dark air covers nothing, and that
-- scene's lens is a long one. The six stay unseen as long: two of them stood beside him like cut-outs. In: seconds to come and to go.
Light.Behind = { In = 2, Air = { Color = rgb(103, 110, 90), Density = 0.5, Haze = 2.2 }, Bank = rgb(62, 74, 70), Thick = 0.1 }
-- Dark clouds that drift in the red water, flat on it: without them the red was one flat sheet of paint (film 777).
-- Never black: many lie over one another, and near black they were a hole in the floor (film 1103). However many, they end in this red.
Light.Stain = { Wide = 520, Rate = 9, Life = 15, Size = 46, Color = rgb(52, 3, 4) }
-- The first of them come out of the place where the bead of his rosary strikes the water, `At` studs before him and to his left (his scene's
-- own spot, AnselmScenes Drop), in the moment the red begins. Three sources run off from there, each its own way, length and bend, and leave
-- clouds behind them that spread: never a ring, never as wide on one side as on another. Way: degrees from where he looks, to his left.
Light.First = { At = { 2.4, 0.4 }, Long = 3.4, Rate = 11, Life = 8, From = 2.5, To = 21, Ways = { { Way = -28, Reach = 66, Bend = 17 }, { Way = 96, Reach = 39, Bend = -13 }, { Way = 214, Reach = 17, Bend = 6 } } }

-- The mist lies over the lake and thins towards the temple: thick, it parts him from the rock behind him, but it drowned the temple's red
-- doorway to a third (26 Dec 2026). So it is thin for whoever looks that way, from `Look` degrees off it on, wholly from the second number;
-- and up on the temple's side, `Along` studs from the ring's middle, where the shade is the setting's `Hall` too: grey-green stone gives nothing
-- back of a red light, so the towers stood black on black whatever its strength (film 1103).
Light.Open = { Density = 0.32, Haze = 1.3, Look = { 90, 45 }, Along = { 170, 300 } }

-- A thin pale line on the outer edge of his blade: red steel over red water is the weakest edge in the picture, and the player reads the blow
-- by it (Orchestrator, 26 Dec 2026). No lamp can do it, light on red steel is red. Points: from the gold to the tip, as shares of the blade's
-- size, from the sculpt's own weapon points; a body that is not listed has no line. Wide: studs at each point, uneven, gone at both ends.
Light.Edge = { Color = rgb(255, 240, 232), Clear = 0.1, Wide = { 0, 0.05, 0.1, 0.07, 0.12, 0.09, 0 }, Near = { 5, 9 }, Blades = {
	Shen1_Weapon_1 = { Vector3.new(-0.276, 0.280, -0.778), Vector3.new(-0.243, 0.094, -0.623), Vector3.new(-0.178, -0.060, -0.455), Vector3.new(-0.077, -0.243, -0.320), Vector3.new(0.058, -0.427, -0.197), Vector3.new(0.222, -0.496, 0.005), Vector3.new(0.410, -0.244, 0.443) },
	Shen2_Weapon_1 = { Vector3.new(-0.396, 0.505, -0.822), Vector3.new(-0.339, 0.221, -0.675), Vector3.new(-0.254, 0.030, -0.485), Vector3.new(-0.147, -0.163, -0.307), Vector3.new(-0.019, -0.360, -0.142), Vector3.new(0.137, -0.473, 0.059), Vector3.new(0.330, -0.321, 0.404) },
} :: { [string]: { Vector3 } } }

-- One light of a setting. It stands `Away` studs from him on the side `From`, as the player's lens sees it, and `Up` over him, and looks
-- at him. Point lights unless Angle is set: the edge of a cone shows on flat water.
export type Row = { From: "Behind" | "Front" | "Side" | "Over" | "Under" | "Left" | "Right" | "Blade", Color: Color3, Brightness: number, Range: number, Away: number, Up: number,
	Angle: number?, Casts: boolean?, Flicker: number?, Both: boolean?, Own: boolean?, Shaft: number? } -- Both: over the pair, not him; Own: at the player; Shaft: width in studs of the light seen in the air; Blade: `Away` before his glaive's blade, on the lens's side
export type Set = { Water: Color3, Mirror: number?, Clear: number?, Wave: number?, Lamp: number, Rake: number?, Mist: Color3, Lights: { Row },
	Stain: number?, Bank: Color3?, Thick: number?, Six: number?, Hall: Color3?, Bright: number?, Sky: Color3?, Far: Color3? } -- for a lens up at the temple: Hall the shade, Bright stops of exposure on top (without them the lions kept 67 % of today's contrast, film 1240), Sky the air, Far the water (from there the red of the fight is flat paint, film 1142); Wave: how much the red water shivers (0.06 is the map's own and would be taken for it); Stain: how dark the clouds in the water are; Bank, Thick: the mist behind him, its colour and how thick; Six: his brothers

local COLD, BONE, EMBER = rgb(190, 214, 255), rgb(214, 232, 222), rgb(255, 96, 50)
-- So short that it lights the steel and not the lake: in the red his blade was the first thing to go.
local BLADE: Row = { From = "Blade", Color = BONE, Brightness = 5, Range = 6, Away = 2.5, Up = 0 }
-- His own light goes where he goes: one lamp close at each shoulder from behind draws his edge, one close before him his face and his
-- blade. All three reach so short that they light him and not the lake: a lamp that reaches far lights the floor instead (film 766).
local function his(left: Color3, right: Color3, edge: number, front: number, far: number, ...: Row): { Row }
	return { { From = "Left", Color = left, Brightness = edge, Range = 12.5, Away = 5, Up = 5 }, { From = "Right", Color = right, Brightness = edge, Range = 12.5, Away = 5, Up = 5 },
		-- the lake mirrors a lamp at D * h / (e + h) from its foot (D to the lens, h and e the heights of lamp and lens): a Range that ends before that spot never glints
		{ From = "Front", Color = BONE, Brightness = front, Range = 11, Away = 6, Up = 4 },
		-- the player's own edge, half as strong as his: in the red his legs went into the lake (film 1103). Shorter than the way to where the lake would mirror the lamp, or it glints white at his feet
		{ From = "Left", Color = left, Brightness = edge / 2, Range = 9.5, Away = 5, Up = 5, Own = true }, { From = "Right", Color = right, Brightness = edge / 2, Range = 9.5, Away = 5, Up = 5, Own = true },
		-- far off and weak: shadows, and a breath of light on the water. So high that the lake mirrors it under the picture's lower edge: at 20 it glinted white between the two
		{ From = "Behind", Color = left, Brightness = far, Range = 60, Away = 14, Up = 38, Casts = true }, BLADE, ... }
end
-- In his second form the whole lake is red (the creator, 25 Dec 2026): the water itself, so it mirrors less there, or it would show the
-- cave's green. The engine lights the water's colour, so in a dark room a deep red is black (film 766): the colour is strong and the
-- room dim and reddish (EnvironmentProfiles), and between them it is deep, like blood thinned in black water, never paint.
-- shortcut: six settings until one is chosen (LakeLook.key); then the other five go, here and in EnvironmentProfiles.
Light.Sets = {
	["Lake:Walk"] = { Water = rgb(5, 12, 13), Lamp = 2, Mist = rgb(90, 112, 108), Lights = {}, Six = 1 },
	-- 1, chosen on the bench of 26 Dec 2026 (looks 36 and 23): thick air parts him from the rock, and his lamps are at a fifth, or his robe
	-- burns out. No colour in the first form's lamps: a warm one paints a brown disc on the water round him. In the second a low red lamp far
	-- behind him strikes sparks from the waves.
	-- The first form's water since 26 Dec 2026 (look 43 of film 1240, 4 of 10): it mirrors half and has a colour of its own, or its troughs show the dark
		-- ceiling as black flecks. The engine draws about a fifth of that colour in this shade: brighter than it looks here, never milky.
		-- A lighter round after it, set by numbers alone, was worse in the running game (1 of 10): so his lamps are nearly 43's again, the water is a little lighter
		-- than 43's (27 52 48), and Sky is worked out for the game's own cave picture (see EnvironmentProfiles). Not seen in the game yet.
		["Lake:Fight#1"] = { Water = rgb(50, 72, 68), Mirror = 0.55, Lamp = 2, Rake = 0.9, Mist = rgb(190, 208, 198), Lights = his(BONE, BONE, 1.9, 1.05, 2.2), Bank = rgb(150, 168, 160), Thick = 0.3, Six = 1, Hall = rgb(108, 128, 120), Bright = 1.15, Sky = rgb(181, 176, 150), Far = rgb(30, 46, 43) },
	["Lake:Unbound#1"] = { Water = rgb(205, 10, 10), Mirror = 0.62, Stain = 0.45, Lamp = 1, Mist = rgb(150, 70, 62), Lights = his(BONE, BONE, 2, 1, 0.2, { From = "Behind", Color = rgb(255, 74, 52), Brightness = 0.6, Range = 60, Away = 34, Up = 9 }), Bank = rgb(120, 42, 36), Thick = 0.1, Six = 1, Hall = rgb(190, 186, 166), Far = rgb(96, 6, 8) },
	-- 2, strong edge: hardly any light on the water, much on him
	["Lake:Fight#2"] = { Water = rgb(5, 10, 10), Lamp = 1.4, Mist = rgb(190, 208, 198), Lights = his(BONE, BONE, 10, 2, 0.4), Bank = rgb(196, 214, 204), Thick = 0.14, Six = 1 },
	["Lake:Unbound#2"] = { Water = rgb(235, 14, 12), Mirror = 0.55, Stain = 0.3, Lamp = 1, Mist = rgb(160, 74, 64), Lights = his(BONE, BONE, 10, 2, 0), Bank = rgb(168, 124, 118), Thick = 0.14, Six = 1 },
	-- 3, cold moon: the same in cold light, the far shore paler
	["Lake:Fight#3"] = { Water = rgb(4, 9, 12), Lamp = 1.4, Mist = rgb(170, 190, 206), Lights = his(COLD, COLD, 8, 1.6, 0.8), Bank = rgb(176, 198, 214), Thick = 0.18, Six = 1 },
	["Lake:Unbound#3"] = { Water = rgb(225, 12, 12), Mirror = 0.4, Stain = 0.6, Lamp = 1, Mist = rgb(150, 70, 62), Lights = his(COLD, COLD, 8, 1.6, 0.2), Bank = rgb(150, 120, 124), Thick = 0.18, Six = 1 },
	-- 4, lantern and moon: warm on one shoulder, cold on the other; in his second form both burn
	["Lake:Fight#4"] = { Water = rgb(5, 10, 10), Lamp = 2, Mist = rgb(186, 200, 188), Lights = his(rgb(255, 176, 104), COLD, 8, 1.6, 0.6), Bank = rgb(200, 206, 190), Thick = 0.18, Six = 1 },
	["Lake:Unbound#4"] = { Water = rgb(200, 12, 11), Mirror = 0.3, Stain = 0.6, Lamp = 1, Mist = rgb(150, 62, 52), Lights = his(EMBER, rgb(255, 176, 130), 8, 1.8, 0.2), Bank = rgb(176, 108, 92), Thick = 0.18, Six = 1 },
	-- 5, deepest: the darkest room that still shows its walls
	["Lake:Fight#5"] = { Water = rgb(4, 8, 8), Lamp = 1.8, Mist = rgb(150, 170, 160), Lights = his(BONE, BONE, 8, 1.8, 0.4), Bank = rgb(170, 190, 180), Thick = 0.18, Six = 1 },
	["Lake:Unbound#5"] = { Water = rgb(255, 20, 16), Mirror = 0.7, Stain = 0.45, Lamp = 1, Mist = rgb(120, 50, 46), Lights = his(BONE, BONE, 8, 1.8, 0), Bank = rgb(150, 104, 98), Thick = 0.18, Six = 1 },
	-- 6, thick air: more haze and more bank, for the most depth
	["Lake:Fight#6"] = { Water = rgb(5, 11, 11), Lamp = 1.8, Mist = rgb(200, 216, 206), Lights = his(BONE, BONE, 7, 1.6, 0.6), Bank = rgb(160, 178, 168), Thick = 0.2, Six = 1 },
	["Lake:Unbound#6"] = { Water = rgb(210, 12, 12), Mirror = 0.5, Stain = 0.75, Lamp = 1, Mist = rgb(176, 96, 88), Lights = his(BONE, COLD, 7, 1.6, 0.2), Bank = rgb(140, 92, 86), Thick = 0.2, Six = 1 },
} :: { [string]: Set }

type Lit = { Row: Row, Part: Part, Light: Light, Placed: boolean }
type Trail = { Beam: Beam, Near: Attachment, Far: Attachment, Foot: Vector3, High: number, Burns: number? }
type Built = { Key: string, Rakes: { [number]: PointLight }, Trails: { Trail }, Drawn: number?, Up: number?, From: any, Folder: Folder, Walls: { ParticleEmitter }, Rim: ParticleEmitter, Bank: ParticleEmitter?, Stain: ParticleEmitter?, Stained: boolean?, First: { ParticleEmitter }?, FirstAt: number?, FirstFrom: CFrame?, Way: Vector3?, On: Vector3?, Red: number?, Carried: boolean?, Tip: Instance?, Base: Instance?, Honed: BasePart?, Edge: { Instance }, Aura: PointLight?, AuraRange: number, Lamps: { PointLight }, Lit: { Lit }, Since: number, Run: RBXScriptConnection }
local built: Built? = nil
local root: BasePart? = nil
local foe: BasePart? = nil
local fills: { Instance } = {}
local walls: { BasePart } = {}
local water: { [string]: any }? = nil -- what the water was before
local panes: { [BasePart]: { Lamp: number, Color: Color3, Tone: Color3 } } = {} -- the lanterns' glass: its own colour, and the one last written
local DARK_GLASS = rgb(16, 13, 10)
local dyed, undyed = 0, {} :: { [string]: Color3 } -- the ground's own tints
local turned: number? = nil -- Light.turn: Red
local dim = 0 -- Light.turn: Dim
local ground: Vector3? = nil -- Light.behind: where he rises
local grounded = 0 -- how much of that ground is there, 0 to 1
local held: number? = nil -- Light.behind: how clear the water was before it was made solid
type Shares = { [number]: number }
local given: { Lamps: Shares, Tear: Shares, Six: Shares, At: number } = { Lamps = {}, Tear = {}, Six = {}, At = 0 } -- At: when Tear was last named
local room: { [Instance]: { From: any, To: any } } = {} -- see Light.room
local cave: { [Instance]: Color3 } = {} -- see hideCave: what is changed there, and its own colour
local caveAt = 0
local brothers: any = nil -- they outlive a change of the light, or they would be gone in the moment they tear

local function anchor(parent: Instance, name: string, at: CFrame, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name, part.CFrame, part.Size, part.Transparency = name, at, size, 1
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Parent = parent
	return part
end

local function mist(parent: Instance, mid: Vector3, color: Color3): ParticleEmitter
	local M, round = Light.Mist, Overworld.shenLake().Arena.Radius
	local wide = if round then round * 2 + 110 else 290
	local part = anchor(parent, "Mist", CFrame.new(mid + Vector3.yAxis * 2), Vector3.new(wide, 1, wide))
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color = Assets.Textures.Smoke, ColorSequence.new(color)
	-- From the rim only: the middle, where the fight is, stays clear.
	e.Shape, e.ShapeStyle, e.ShapePartial = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Volume, 0.7
	e.Rate, e.Lifetime, e.Speed = M.Rate * (if Effects.reduced() then 0.4 else 1), NumberRange.new(M.Life * 0.7, M.Life), NumberRange.new(0.6, 1.8)
	e.Size = NumberSequence.new(M.Size * 0.6, M.Size)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, M.Alpha), NumberSequenceKeypoint.new(0.7, M.Alpha), NumberSequenceKeypoint.new(1, 1) })
	e.Rotation, e.RotSpeed, e.LightInfluence, e.LightEmission = NumberRange.new(0, 360), NumberRange.new(-3, 3), 1, 0
	e.Parent = part
	return e
end

-- The light seen in the air: OverworldAmbience's sunbeam, the soft smoke picture stretched along two wide beams, so no edge shows.
local function shaft(part: Part, row: Row)
	local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, foot.Position = Vector3.new(0, 40, 0), Vector3.new(0, -row.Up - 3, 0)
	top.Parent, foot.Parent = part, part
	for _, layer in { { 0.55, 0.86 }, { 1, 0.92 } } do
		local width, alpha = (row.Shaft :: number) * layer[1], layer[2]
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = top, foot, true, 8
		beam.Width0, beam.Width1 = width * 0.35, width
		beam.LightEmission, beam.LightInfluence, beam.Color = 1, 0, ColorSequence.new(row.Color)
		beam.Texture, beam.TextureMode, beam.TextureLength = Assets.Textures.Smoke, Enum.TextureMode.Stretch, 1
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, alpha), NumberSequenceKeypoint.new(0.75, alpha), NumberSequenceKeypoint.new(1, 1) })
		beam.Parent = part
	end
end

-- Where a light stands and what it looks at: he at `him`, the player at `own`, the lens at `eye`.
function Light.place(row: Row, him: Vector3, own: Vector3, eye: Vector3): (Vector3, Vector3)
	local on = if row.Own then own elseif row.Both then (him + own) / 2 else him
	local flat = Vector3.new(on.X - eye.X, 0, on.Z - eye.Z)
	local ahead = if flat.Magnitude > 0.5 then flat.Unit else Vector3.new(0, 0, -1)
	local way = if row.From == "Behind" or row.From == "Over" then ahead
		elseif row.From == "Side" then (Vector3.new(-ahead.Z, 0, ahead.X) - ahead * 0.35).Unit
		else -ahead
	if row.From == "Left" or row.From == "Right" then
		way = (ahead * 0.75 + Vector3.new(-ahead.Z, 0, ahead.X) * (if row.From == "Right" then 1 else -1)).Unit
	end
	return on + way * row.Away + Vector3.new(0, row.Up, 0), on
end

local function bank(parent: Instance, color: Color3, thick: number): ParticleEmitter
	local B = Light.Bank
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color = Assets.Textures.Smoke, ColorSequence.new(color)
	e.Shape, e.ShapeStyle, e.EmissionDirection = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, Enum.NormalId.Top
	e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = B.Rate * (if Effects.reduced() then 0.5 else 1), NumberRange.new(B.Life * 0.7, B.Life), NumberRange.new(0.3, 1.1), Vector2.new(30, 30)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6, 2), NumberSequenceKeypoint.new(1, 11, 2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 1 - thick), NumberSequenceKeypoint.new(0.65, 1 - thick), NumberSequenceKeypoint.new(1, 1) })
	e.Rotation, e.RotSpeed, e.LightInfluence, e.LightEmission = NumberRange.new(0, 360), NumberRange.new(-6, 6), B.Lit, 0
	e.LockedToPart = true -- it swings round behind him with the lens; left where it rose, it would hide him
	e.Parent = anchor(parent, "Bank", CFrame.new(), B.Size)
	return e
end

local function stain(parent: Instance, mid: Vector3, dark: number): ParticleEmitter
	local S = Light.Stain
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color = Assets.Textures.Smoke, ColorSequence.new(S.Color)
	e.Orientation, e.EmissionDirection, e.SpreadAngle = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top, Vector2.zero
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Volume
	e.Rate, e.Lifetime, e.Speed = 0, NumberRange.new(S.Life * 0.7, S.Life), NumberRange.new(0.01)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, S.Size * 0.6, S.Size * 0.2), NumberSequenceKeypoint.new(1, S.Size, S.Size * 0.3) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 1 - dark), NumberSequenceKeypoint.new(0.7, 1 - dark), NumberSequenceKeypoint.new(1, 1) })
	e.Rotation, e.RotSpeed, e.LightInfluence, e.LightEmission = NumberRange.new(0, 360), NumberRange.new(-4, 4), 0, 0
	e.Parent = anchor(parent, "Stain", CFrame.new(mid + Vector3.yAxis * 0.08), Vector3.new(S.Wide, 0.1, S.Wide))
	return e
end

-- How far source `i` of the first clouds has run, `share` 0 to 1 of its time: before him and to his left, in studs. Quick at first, then slower.
function Light.run(i: number, share: number): (number, number)
	local w, s = Light.First.Ways[i], 1 - (1 - share) ^ 2.2
	local way, along, aside = math.rad(w.Way), w.Reach * s, w.Bend * math.sin(s * 3.6 + i) - w.Bend * math.sin(i)
	return math.cos(way) * along - math.sin(way) * aside, math.sin(way) * along + math.cos(way) * aside
end
local function firstClouds(parent: Instance, him: CFrame, top: number, dark: number): { ParticleEmitter }
	local F, out = Light.First, {}
	local ahead = Vector3.new(him.LookVector.X, 0, him.LookVector.Z).Unit
	local at = Vector3.new(him.X, top, him.Z) + ahead * F.At[1] - ahead:Cross(Vector3.yAxis) * F.At[2]
	for i, w in F.Ways do
		local e = stain(parent, at, dark)
		e.Name, e.Lifetime, e.Rate = "First", NumberRange.new(F.Life * 0.6, F.Life), F.Rate * (0.4 + 0.6 * w.Reach / F.Ways[1].Reach)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, F.From, 1), NumberSequenceKeypoint.new(0.4, F.To * 0.7, F.To * 0.3), NumberSequenceKeypoint.new(1, F.To, F.To * 0.35) })
		local part = e.Parent :: BasePart
		part.CFrame, part.Size = CFrame.lookAt(part.Position, part.Position + ahead), Vector3.new(5, 0.1, 3)
		out[i] = e
	end
	return out
end

-- How near `at` is to each of the four walls of the ring round `mid`, 0 to 1, and the place on that wall beside it.
-- A round ring has one wall, `radius` out on his side.
function Light.walls(at: Vector3, mid: Vector3, size: Vector3, radius: number?): { { At: CFrame, Share: number } }
	local W, out = Light.Wall, {}
	if radius then
		local off = Vector3.new(at.X - mid.X, 0, at.Z - mid.Z)
		local way = if off.Magnitude > 0.1 then off.Unit else Vector3.xAxis
		local foot = mid + way * radius
		return { { At = CFrame.lookAt(foot, foot + way), Share = math.clamp((W.From - (radius - off.Magnitude)) / (W.From - W.Full), 0, 1) } }
	end
	for _, way in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local half = math.abs(way.X) * size.X / 2 + math.abs(way.Z) * size.Z / 2
		local off = Vector3.new(at.X - mid.X, 0, at.Z - mid.Z)
		local foot = mid + off + way * (half - off:Dot(way))
		table.insert(out, { At = CFrame.lookAt(foot, foot + way), Share = math.clamp((W.From - (half - off:Dot(way))) / (W.From - W.Full), 0, 1) })
	end
	return out
end

local function wallMist(parent: Instance, color: Color3): ParticleEmitter
	local W = Light.Wall
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color = Assets.Textures.Smoke, ColorSequence.new(color)
	e.Shape, e.ShapeStyle, e.EmissionDirection = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, Enum.NormalId.Top
	e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = 0, NumberRange.new(1.3, 2.4), NumberRange.new(0.8, 2.6), Vector2.new(25, 25)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3, 1), NumberSequenceKeypoint.new(1, 8, 2.5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, W.Alpha), NumberSequenceKeypoint.new(0.6, W.Alpha), NumberSequenceKeypoint.new(1, 1) })
	e.Rotation, e.RotSpeed, e.LightInfluence, e.LightEmission = NumberRange.new(0, 360), NumberRange.new(-14, 14), 0, 0
	e.Parent = anchor(parent, "WallMist", CFrame.new(), Vector3.new(W.Long, 1.5, 1))
	return e
end

local function wallMists(mists: { ParticleEmitter }, at: Vector3, eye: Vector3)
	local lake = Overworld.shenLake()
	local size = lake.Arena.Size
	for i, wall in Light.walls(at, Vector3.new(lake.Arena.Center.X, lake.StillTop + 0.5, lake.Arena.Center.Z), Vector3.new(size.X, 0, size.Z), lake.Arena.Radius) do
		local e = mists[i]
		local behind = (eye - wall.At.Position):Dot(wall.At.LookVector) > 0
		e.Rate = Light.Wall.Rate * wall.Share * (if behind then Light.Wall.Behind else 1) * (if Effects.reduced() then 0.5 else 1);
		(e.Parent :: BasePart).CFrame = wall.At + Vector3.yAxis * Light.Wall.Up + wall.At.LookVector * Light.Wall.Out
	end
end

-- The wide ring's wall is never drawn, whatever the light: while it holds, torn mist rises from it beside whoever comes near, and
-- nowhere else. Its own thing, so it does not wait for the new look.
local edge: { Folder: Folder, Mists: { ParticleEmitter }, Own: BasePart, Run: RBXScriptConnection }? = nil
function Light.edge(own: BasePart?)
	local arena = Overworld.shenLake().Arena
	if own and arena.Radius and Workspace:GetAttribute(LakeRules.StateAttribute) == "Fight"
		and Vector3.new(own.Position.X - arena.Center.X, 0, own.Position.Z - arena.Center.Z).Magnitude < arena.Radius + 20 then
		if edge then edge.Own = own; return end
		local folder = Instance.new("Folder")
		folder.Name = "AsuraLakeEdge"
		local made = { Folder = folder, Mists = { wallMist(folder, Light.Wall.Pale) }, Own = own } :: any
		folder.Parent = Workspace
		made.Run = RunService.Heartbeat:Connect(function()
			local camera = Workspace.CurrentCamera
			if camera and made.Own.Parent then wallMists(made.Mists, made.Own.Position, camera.CFrame.Position) end
		end)
		edge = made
	elseif edge then
		edge.Run:Disconnect()
		edge.Folder:Destroy()
		edge = nil
	end
end

-- One handle for whoever draws the change of his form (his scene, Effects). Call it as often as you like, with the fields you own; the
-- others stay as they are, so two may use it at once:
--   Red   0 to 1: how far the water is red. It never runs back; if nobody says it, it turns by itself in Light.FadeIn seconds
--   Dim   0 to 1: how dark the room grows. Shade, air and lamps only: the exposure would take the gold of the floor warnings with it
--   Lamps, Tear, Six: a share for each lantern (1 burns) and for the brother under it (0 whole to 1 torn; 1 seen to 0 gone), in the order
--         of LakeLook.lanterns; whoever is left out stays as he is
-- turn(nil) lets go of Red and Dim. The shares hold until he is back in his first form.
-- Whoever is not named in Tear tears by himself with the red, one after the other. A scene that wants them whole at first says so: 0 for
-- all six. If it is skipped or breaks off, those left behind tear Light.Loose seconds after its last word on Tear.
export type Turn = { Red: number?, Dim: number?, Lamps: Shares?, Tear: Shares?, Six: Shares? }
Light.Loose = 4
Light.Dark = { Room = 0.9, Own = 0.6 } -- what Dim takes at the most: from the room and the lanterns, from his own light
local function letGo() -- he is whole again, or nobody is here
	turned, dim = nil, 0
	given = { Lamps = {}, Tear = {}, Six = {}, At = 0 }
end
function Light.turn(state: Turn?)
	if not state then
		if built then built.Red = math.max(built.Red or 0, turned or 0) end
		turned, dim = nil, 0
		return
	end
	turned, dim = state.Red or turned, math.clamp(state.Dim or dim, 0, 1)
	for name, into in { Lamps = given.Lamps, Tear = given.Tear, Six = given.Six } do
		for i, share in (state :: any)[name] or {} do into[i] = math.clamp(share, 0, 1) end
	end
	if state.Tear then given.At = os.clock() end
end
function Light.redden(share: number?) Light.turn(if share then { Red = share } else nil) end
-- How far each brother is torn when the lake is `red` of the way.
function Light.tears(red: number, now: number): { number }
	local out, loose = {}, math.clamp(now - given.At - Light.Loose, 0, 1)
	for i = 1, 6 do
		local own, set = math.clamp((red * 7 - (i - 1)) / 2, 0, 1), given.Tear[i]
		out[i] = if set then math.max(set, own * loose) else own
	end
	return out
end
-- How much of each brother is there: what `turn` says of him, and nothing where somebody comes to walk over the picture.
local kneel: { Vector3 }? = nil -- Look.brothers(), asked once: the ring stands as the game loaded it
function Light.seen(people: { Vector3 }): { number }
	local out, places = {}, kneel or Look.brothers()
	kneel = places
	for i, at in places do
		local near = math.huge
		for _, p in people do near = math.min(near, Vector3.new(p.X - at.X, 0, p.Z - at.Z).Magnitude) end
		out[i] = (given.Six[i] or 1) * math.clamp((near - Look.Brother.Near) / (Look.Brother.Far - Look.Brother.Near), 0, 1)
	end
	return out
end
-- How much of the blade's line and lamp is there for a lens this near: seen large, the line is a thick white squiggle and the lamp burns out his
-- robe (film 1231). `far`: studs to the blade; a lens of 40 degrees sees it as large as the game's own of 70 from half as far.
function Light.near(far: number, view: number): number
	local as = far * math.tan(math.rad(view / 2)) / math.tan(math.rad(35))
	return math.clamp((as - Light.Edge.Near[1]) / (Light.Edge.Near[2] - Light.Edge.Near[1]), 0, 1)
end
function Light.heart(i: number): Vector3? -- Brothers.heart for this player's lens
	local camera = Workspace.CurrentCamera
	return if brothers and camera then Brothers.heart(brothers, i, camera.CFrame.Position) else nil
end
-- The room's shade and air have one writer here, or Dim and EnvironmentController's own fade would pull at the same colours: it hands over
-- what a profile says of one thing and fades only what comes back.
local SHADE = { Lighting = { "Ambient", "OutdoorAmbient", "ExposureCompensation" }, CB_Atmosphere = { "Color", "Density", "Haze" } }
-- How open the air is for a lens (Light.Open), 0 to 1, and how much of that is because it stands up on the temple's side.
function Light.open(eye: Vector3, look: Vector3, mid: Vector3, temple: Vector3): (number, number)
	local function share(value: number, range: { number }): number
		local x = math.clamp((value - range[1]) / (range[2] - range[1]), 0, 1)
		return x * x * (3 - 2 * x)
	end
	local flat = Vector3.new(1, 0, 1)
	local way, to, ahead = ((temple - mid) * flat).Unit, (temple - eye) * flat, look * flat
	local up = share(((eye - mid) * flat):Dot(way), Light.Open.Along)
	if to.Magnitude < 1 or ahead.Magnitude < 0.01 then return up, up end
	return math.max(up, share(math.deg(math.acos(math.clamp(ahead.Unit:Dot(to.Unit), -1, 1))), Light.Open.Look)), up
end
function Light.room(name: string, target: Instance, values: any): any
	if not SHADE[name] or not built then return values end -- too far off for this file to run
	local rest, from, to = table.clone(values), {}, {}
	for _, key in SHADE[name] do
		if values[key] then from[key], to[key], rest[key] = (target :: any)[key], values[key], nil end
	end
	room[target] = { From = from, To = to }
	return rest
end
export type Water = { WaterReflectance: number, WaterTransparency: number, WaterColor: Color3, WaterWaveSize: number, WaterWaveSpeed: number }
local function still(key: string): Water
	local set: Set = Light.Sets[key]
	return { WaterReflectance = set.Mirror or 1, WaterTransparency = set.Clear or 0.12, WaterColor = set.Water, WaterWaveSize = set.Wave or 0, WaterWaveSpeed = if set.Wave then 3 else 0 }
end
-- `from`: the water that stood there before, for the way back out of the red; the way into it always starts at the first form's.
function Light.water(key: string, share: number, from: Water?): Water
	local new = still(key)
	local old = if string.find(key, "Unbound", 1, true) then still((string.gsub(key, "Unbound", "Fight"))) else from or new
	local function mix(a: number, b: number): number return a + (b - a) * share end
	return { WaterReflectance = mix(old.WaterReflectance, new.WaterReflectance), WaterTransparency = mix(old.WaterTransparency, new.WaterTransparency),
		WaterColor = old.WaterColor:Lerp(new.WaterColor, share), WaterWaveSize = mix(old.WaterWaveSize, new.WaterWaveSize), WaterWaveSpeed = mix(old.WaterWaveSpeed, new.WaterWaveSpeed) }
end
-- A scene that shows him rise (AnselmScene). `at`: the place he rises at; the mist stands behind it wherever the lens goes, comes and goes
-- softly, and only while nobody fights. `solid`: nothing under the water is seen, or his body shows through it like glass. Call it again to
-- change either; nil lets go of both. The water has to be asked for here: `pour` would take a value set from outside for the map's own.
function Light.behind(at: CFrame?, solid: boolean?)
	local terrain: any = Workspace.Terrain
	ground = if at then at.Position else nil
	if at and solid then
		held = held or terrain.WaterTransparency
		terrain.WaterTransparency = 0
	elseif held then
		terrain.WaterTransparency = if water and built then still(built.Key).WaterTransparency else held
		held = nil
	end
end
local function pour(b: Built?) -- the stilled lake only; ShenLakeController leaves alone what is neither its own nor the map's
	local terrain: any = Workspace.Terrain
	if b then
		local by = if string.find(b.Key, "Unbound", 1, true) then turned else nil
		local share, far = math.clamp(by or math.max((os.clock() - b.Since) / Light.FadeIn, b.Red or 0), 0, 1), Light.Sets[b.Key].Far
		local new = Light.water(b.Key, share, b.From)
		if far then new.WaterColor = new.WaterColor:Lerp(far, share * (b.Up or 0)) end
		if held then new.WaterTransparency = 0 end
		if not water then
			local was = {} :: { [string]: any }
			for name in new :: any do was[name] = terrain[name] end
			was.WaterTransparency = held or was.WaterTransparency
			water = was
		end
		for name, value in new :: any do if terrain[name] ~= value then terrain[name] = value end end
	elseif water then
		for name, value in water do terrain[name] = value end
		water = nil
	end
end

local function hone(b: Built, blade: BasePart)
	for _, made in b.Edge do made:Destroy() end
	table.clear(b.Edge)
	b.Honed = blade
	local last: Attachment? = nil
	for i, share in Light.Edge.Blades[blade.Name] or {} do
		local at = Instance.new("Attachment")
		at.Name, at.Position, at.Parent = "LakeEdge", share * blade.Size, blade
		table.insert(b.Edge, at)
		if last then
			local line = Instance.new("Beam")
			line.Attachment0, line.Attachment1, line.Width0, line.Width1 = last, at, Light.Edge.Wide[i - 1], Light.Edge.Wide[i]
			line.Color, line.Transparency = ColorSequence.new(Light.Edge.Color), NumberSequence.new(1)
			line.FaceCamera, line.LightInfluence, line.LightEmission, line.ZOffset, line.Segments = true, 0, 0.3, 0.05, 1
			line.Parent = at
			table.insert(b.Edge, line)
		end
		last = at
	end
end

-- How strongly each bar of a lantern's streak shows, from its foot outwards. `peak`: where in it the flame itself would be mirrored, 0 to 1.
function Light.trail(seed: number, now: number, peak: number): { number }
	local bars, last = {}, Light.Trail.Bars - 1
	for k = 0, last do
		local t = k / last
		local swell = if t < peak then 0.35 + 0.65 * t / peak else (1 - t) / (1 - peak)
		bars[k + 1] = if k == 0 or k == last then 0 else swell * math.clamp(0.55 + 1.5 * math.noise(k * 2.3, now * 0.35, seed * 7.1), 0.05, 1)
	end
	return bars
end

local function trails(b: Built, lit: number, lens: Vector3, now: number)
	local draw = not b.Drawn or now - b.Drawn > 0.1
	if draw then b.Drawn = now end
	for i, one in b.Trails do
		local burns, off, over = lit * (given.Lamps[i] or 1) * (1 - Light.Dark.Room * dim), (lens - one.Foot) * Vector3.new(1, 0, 1), lens.Y - one.Foot.Y
		local away = off.Magnitude
		one.Beam.Enabled = water ~= nil and b.Key ~= "Lake:Walk" and burns > 0.02 and away > 12 and over > 0 -- only a stilled lake mirrors
		if not one.Beam.Enabled then continue end
		local spot = away * one.High / (one.High + over)
		local long = math.max(math.min(spot * Light.Trail.Past, Light.Trail.Long, away - 6), 4)
		one.Near.Position, one.Far.Position = off.Unit * 1.5, off.Unit * long
		if not draw and one.Burns == burns then continue end
		one.Burns = burns
		local keys = {}
		for k, alpha in Light.trail(i, if Effects.reduced() then 0 else now, math.clamp(spot / long, 0.15, 0.85)) do table.insert(keys, NumberSequenceKeypoint.new((k - 1) / (Light.Trail.Bars - 1), 1 - alpha * Light.Trail.Alpha * burns)) end
		one.Beam.Transparency = NumberSequence.new(keys)
	end
end

local function run(b: Built, dt: number)
	local own, camera = root, Workspace.CurrentCamera
	if not own or not own.Parent or not camera then return end
	local set, now, rise = Light.Sets[b.Key], os.clock(), math.min((os.clock() - b.Since) / Light.FadeIn, 1)
	b.Rim.Rate = Light.Mist.Rate * (if Effects.reduced() then 0.4 else 1)
	local lit = if b.Carried then 1 else rise -- the lamps burned already: a change of form does not put them out and light them again
	for i, lamp in b.Lamps do
		local burns = lit * (given.Lamps[i] or 1) * (1 - Light.Dark.Room * dim) * (1 + 0.08 * math.noise(now * 0.9, i * 7.3))
		lamp.Brightness = set.Lamp * burns
		if b.Rakes[i] then b.Rakes[i].Brightness = (set.Rake or 0) * burns end
	end
	for pane, one in panes do -- the glass glows of itself, so a lantern that goes out needs it dark too
		local tone = DARK_GLASS:Lerp(if b.Key == "Lake:Walk" then one.Color else one.Color:Lerp(Light.Lamp.Glass, lit), given.Lamps[one.Lamp] or 1)
		if one.Tone ~= tone then one.Tone, pane.Color = tone, tone end
	end
	trails(b, lit, camera.CFrame.Position, now)
	local thin, up = 0, 0
	if b.Key ~= "Lake:Walk" then
		local lake, lens = Overworld.shenLake(), camera.CFrame
		thin, up = Light.open(lens.Position, lens.LookVector, Vector3.new(lake.Arena.Center.X, 0, lake.Arena.Center.Z), Vector3.new(lake.Relic.X, 0, lake.Relic.Z))
	end
	b.Up = up
	local place = if b.Key == "Lake:Walk" then ground else nil
	grounded = math.clamp(grounded + (if place then dt else -dt) / Light.Behind.In, 0, 1)
	local quiet = grounded * grounded * (3 - 2 * grounded)
	for target: any, shade in room do
		for key, to in shade.To do
			local air = if b.Key == "Lake:Walk" then (Light.Behind.Air :: any)[key] else nil
			if type(to) == "number" then
				local full = shade.From[key] + (to - shade.From[key]) * rise
				local want = if key == "ExposureCompensation" then full + (set.Bright or 0) * up else full + (math.min(full, Light.Open[key]) - full) * thin
				if air then want += (air - want) * quiet end
				if math.abs(target[key] - want) > 0.002 then target[key] = want end
			else
				local want = shade.From[key]:Lerp(to, rise)
				local high = if key == "Color" then set.Sky else set.Hall
				if high then want = want:Lerp(high, up) end
				if air then want = want:Lerp(air, quiet) end
				want = Color3.new():Lerp(want, 1 - Light.Dark.Room * dim)
				if target[key] ~= want then target[key] = want end
			end
		end
	end
	-- the game's own small light on the player (OverworldAmbience) glints white in the still water at his feet, and his two lamps here replace it
	local aura = own:FindFirstChild("AsuraQiAura")
	if aura and aura:IsA("PointLight") and aura ~= b.Aura and b.Key ~= "Lake:Walk" then b.Aura, b.AuraRange, aura.Range = aura, aura.Range, 0 end
	local him = if foe and foe.Parent then foe.Position else own.Position
	if water and (turned or now - b.Since < Light.FadeIn + 0.3) then pour(b) end -- `step` keeps it once it rests
	if #b.Walls > 0 and b.Key ~= "Lake:Walk" then wallMists(b.Walls, own.Position, camera.CFrame.Position) end
	local torn = if string.find(b.Key, "Unbound", 1, true) then math.clamp(turned or math.max(rise, b.Red or 0), 0, 1) else 0
	if b.Stain then
		if torn > 0 and torn < 0.7 and not b.First then -- whoever comes when it is red already does not see it begin
			b.First, b.FirstAt = firstClouds(b.Folder, if foe and foe.Parent then foe.CFrame else own.CFrame, Overworld.shenLake().StillTop + 0.1, set.Stain :: number), now
			b.FirstFrom = ((b.First :: any)[1].Parent :: BasePart).CFrame
		end
		for i, e in if b.First and b.FirstFrom then b.First else {} do
			local share = (now - (b.FirstAt :: number)) / Light.First.Long
			if share >= 1 then e.Enabled = false; continue end
			local ahead, left = Light.run(i, share);
			(e.Parent :: BasePart).CFrame = (b.FirstFrom :: CFrame) * CFrame.new(-left, 0, -ahead)
		end
		b.Stain.Rate = Light.Stain.Rate * math.clamp(torn * 2 - 1, 0, 1)
		if torn > 0.7 and not b.Stained then b.Stained = true; b.Stain:Emit(Light.Stain.Rate * 8) end -- or the lake would take fifteen seconds to darken
	end
	if brothers and set.Six then
		local people = {}
		for _, player in Players:GetPlayers() do
			local body = player.Character and player.Character.PrimaryPart
			if body then table.insert(people, body.Position) end
		end
		local seen = Light.seen(people)
		for i in seen do seen[i] *= 1 - quiet end
		Brothers.step(brothers, camera.CFrame.Position, Light.tears(torn, now), seen, set.Six, now)
	end
	if place and not b.Bank then b.Bank = bank(b.Folder, Light.Behind.Bank, Light.Behind.Thick) end
	if b.Bank and not set.Bank and not place then
		b.Bank.Rate = 0 -- let go: what is left of it fades where it stands
	elseif b.Bank then
		local on = place or him
		local at = Light.place({ From = "Behind", Away = Light.Bank.Away, Up = 0 } :: any, on, own.Position, camera.CFrame.Position)
		local want, share = Vector3.new(at.X - on.X, 0, at.Z - on.Z).Unit, 1 - math.exp(-3 * dt)
		local way = (b.Way or want):Lerp(want, share) -- round him, never through him
		way = if way.Magnitude > 0.05 then way.Unit else want
		b.Way, b.On = way, (b.On or on):Lerp(on, share)
		on = Vector3.new(b.On.X, Overworld.shenLake().StillTop + Light.Bank.Up, b.On.Z) + way * Light.Bank.Away;
		(b.Bank.Parent :: BasePart).CFrame = CFrame.lookAt(on, on + way)
		b.Bank.Rate = Light.Bank.Rate * (if Effects.reduced() then 0.5 else 1)
	end
	for i, one in b.Lit do
		local row = one.Row
		local to, on = Light.place(row, him, own.Position, camera.CFrame.Position)
		local near = 1
		if row.From == "Blade" then
			local tip, base = b.Tip, b.Base
			if not tip or not base or not tip:IsDescendantOf(Workspace) or not base:IsDescendantOf(Workspace) then
				local body = if foe then foe.Parent else nil
				tip, base = if body then body:FindFirstChild("BladeTip", true) else nil, if body then body:FindFirstChild("BladeBase", true) else nil
				b.Tip, b.Base = tip, base
			end
			if not tip or not base or not tip:IsA("Attachment") or not base:IsA("Attachment") then one.Light.Brightness = 0; continue end
			local lens = camera.CFrame.Position
			near = Light.near(math.min((tip.WorldPosition - lens).Magnitude, (base.WorldPosition - lens).Magnitude), camera.FieldOfView)
			local blade = tip.Parent
			if blade and blade:IsA("BasePart") then
				if b.Honed ~= blade then hone(b, blade) end
				local clear = 1 - (1 - Light.Edge.Clear) * (1 - blade.Transparency) * (1 - blade.LocalTransparencyModifier) * near * (if b.Carried then 1 else rise)
				for _, line in b.Edge do if line:IsA("Beam") then line.Transparency = NumberSequence.new(clear) end end
			end
			on = tip.WorldPosition:Lerp(base.WorldPosition, 0.4)
			to = on + (camera.CFrame.Position - on).Unit * row.Away
		end
		-- eased, so a quick turn of the lens does not whip the shadows round
		local at = if row.From == "Blade" then to -- a blow is quicker than that
			elseif one.Placed and (one.Part.Position - to).Magnitude < 60 then one.Part.Position:Lerp(to, 1 - math.exp(-4 * dt)) else to
		one.Placed = true
		one.Part.CFrame = if row.Shaft then CFrame.new(at) else CFrame.lookAt(at, on)
		one.Light.Brightness = row.Brightness * near * (if b.Carried then 1 else rise) * (1 - Light.Dark.Own * dim) * (1 + (row.Flicker or 0) * 2 * math.noise(now * 3.1, i * 5.7))
	end
end

local function glaze() -- the lanterns stream in, each in its own time
	local arenas = Workspace:FindFirstChild("AsuraArenaLighting")
	local stand = arenas and arenas:FindFirstChild("AnselmLanterns")
	local here = {}
	for _, pane in if stand then stand:GetDescendants() else {} do
		here[pane] = true
		if panes[pane] or not pane:IsA("BasePart") or not string.match(pane.Name, "Glow$") then continue end
		local nearest, reach = 1, math.huge
		for i, flame in Look.flames() do
			local off = (flame - pane.Position).Magnitude
			if off < reach then nearest, reach = i, off end
		end
		panes[pane] = { Lamp = nearest, Color = pane.Color, Tone = pane.Color }
	end
	for pane, one in panes do -- streamed out: it gets its own colour back, and is met as new when it returns
		if not here[pane] then pane.Color = one.Color; panes[pane] = nil end
	end
end
local function dye(share: number)
	if share == dyed then return end
	local terrain: any = Workspace.Terrain
	for name, tone in Light.Dye do
		local material = (Enum.Material :: any)[name]
		if dyed == 0 then undyed[name] = terrain:GetMaterialColor(material) end
		terrain:SetMaterialColor(material, if share == 0 then undyed[name] else undyed[name]:Lerp(tone, share))
	end
	dyed = share
end

local function build(key: string, carried: boolean): Built
	local set = Light.Sets[key]
	local folder = Instance.new("Folder")
	folder.Name = "AsuraLakeLight"
	local lamps: { PointLight } = {}
	for _, foot in Look.lanterns() do
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Brightness, lamp.Range, lamp.Shadows = Light.Lamp.Color, 0, Light.Lamp.Range, false
		lamp.Parent = anchor(folder, "LanternLight", foot * CFrame.new(0, Look.Lantern.Flame, 0), Vector3.one * 0.1)
		table.insert(lamps, lamp)
	end
	local rakes: { [number]: PointLight } = {}
	if set.Rake then
		local rock = RaycastParams.new()
		rock.FilterType, rock.FilterDescendantsInstances, rock.IgnoreWater = Enum.RaycastFilterType.Include, { Workspace.Terrain }, true
		for i, foot in Look.lanterns() do
			local hit = Workspace:Raycast(foot * Vector3.new(0, Look.Lantern.Flame, 0), -foot.LookVector * Light.Rake.Reach, rock)
			if not hit then continue end
			local lamp = Instance.new("PointLight")
			lamp.Color, lamp.Brightness, lamp.Range, lamp.Shadows = Light.Lamp.Color, 0, Light.Rake.Range, false
			lamp.Parent = anchor(folder, "RockLight", CFrame.new(hit.Position + foot.LookVector * Light.Rake.Off), Vector3.one * 0.1)
			rakes[i] = lamp
		end
	end
	local top, streaks = Overworld.shenLake().StillTop, {} :: { Trail }
	for _, foot in Look.lanterns() do
		local on = Vector3.new(foot.Position.X, top + Light.Trail.Up, foot.Position.Z)
		local part = anchor(folder, "LanternTrail", CFrame.new(on), Vector3.one * 0.1)
		local near, far, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		near.Parent, far.Parent = part, part
		beam.Attachment0, beam.Attachment1, beam.Width0, beam.Width1, beam.Segments = near, far, Light.Trail.Wide[1], Light.Trail.Wide[2], Light.Trail.Bars * 2
		beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = "rbxassetid://139546609674187", Enum.TextureMode.Stretch, 1, 0 -- soft at its sides
		beam.Color, beam.FaceCamera, beam.LightInfluence, beam.LightEmission, beam.Enabled = ColorSequence.new(Light.Lamp.Glass), true, 0, 1, false
		beam.Parent = part
		table.insert(streaks, { Beam = beam, Near = near, Far = far, Foot = on, High = foot.Position.Y + Look.Lantern.Flame - top })
	end
	local list: { Lit } = {}
	for _, row in set.Lights do
		local part = anchor(folder, row.From .. "Light", CFrame.new(), Vector3.one * 0.1)
		local light: any = Instance.new(if row.Angle then "SpotLight" else "PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = row.Color, 0, row.Range, row.Casts == true
		if row.Angle then light.Face, light.Angle = if row.Shaft then Enum.NormalId.Bottom else Enum.NormalId.Front, row.Angle end
		light.Parent = part
		if row.Shaft then shaft(part, row) end
		table.insert(list, { Row = row, Part = part, Light = light, Placed = false })
	end
	local lake = Overworld.shenLake()
	local mid = Vector3.new(lake.Arena.Center.X, lake.StillTop, lake.Arena.Center.Z)
	local rim = mist(folder, mid, set.Mist)
	local walled: { ParticleEmitter } = {}
	for _ = 1, if lake.Arena.Radius then 0 else 4 do table.insert(walled, wallMist(folder, set.Mist)) end -- a round ring's is Light.edge
	local low = if set.Bank then bank(folder, set.Bank, set.Thick or 0.18) else nil
	local clouds = if set.Stain then stain(folder, mid, set.Stain) else nil
	folder.Parent = Workspace
	-- The nine lights over the ring reach every corner without a shadow and flatten it; LandscapeBudget keeps a doused one off.
	for _, fill in CollectionService:GetTagged("AsuraArenaFill") do
		local part = fill.Parent
		if part and part:IsA("BasePart") and (part.Position - mid).Magnitude < (lake.Arena.Radius or 120) + 40 and fill:GetAttribute("AsuraDoused") == nil then
			fill:SetAttribute("AsuraDoused", true)
			table.insert(fills, fill)
		end
	end
	local terrain = Workspace.Terrain
	local from = if water then { WaterReflectance = terrain.WaterReflectance, WaterTransparency = terrain.WaterTransparency, WaterColor = terrain.WaterColor, WaterWaveSize = terrain.WaterWaveSize, WaterWaveSpeed = terrain.WaterWaveSpeed } else nil
	local b = { Key = key, From = from, Folder = folder, Lamps = lamps, Rakes = rakes, Trails = streaks, Lit = list, Edge = {}, AuraRange = 0, Walls = walled, Rim = rim, Bank = low, Stain = clouds, Since = os.clock(), Carried = carried } :: any
	b.Run = RunService.Heartbeat:Connect(function(dt: number) run(b, dt) end)
	return b
end

-- The four walls that close his ring are drawn as pale glass (BossArenas "StormPerimeter"). Here they are only not drawn: they still hold,
-- and Light.Wall says so.
local function hideWalls(hidden: boolean)
	if hidden and #walls < 4 then
		table.clear(walls)
		local arenas = Workspace:FindFirstChild("BossArenas", true)
		for _, part in if arenas then arenas:GetChildren() else {} do
			if part.Name == "StormPerimeter" and part:IsA("BasePart") then table.insert(walls, part) end
		end
	end
	for _, wall in walls do wall.LocalTransparencyModifier = if hidden then 1 else 0 end
	if not hidden then table.clear(walls) end
end

-- Some lights of the cave work against this one: the pale beam from its ceiling draws a straight bar over the temple, and the teal
-- stones in the shallows pull the eye from him like small neon signs. On this screen the beam goes, and in a fight the stones do too (before
-- it they are as today: they belong to the view from the tunnel). The veins stay, muted amber (the
-- creator's word, 15 Dec 2026): they glow by themselves, so in this darker room they stood 22 to 68 times over the rock, today 7
-- (film 777). At half their colour the thick air behind him hid them wholly, at 1.2 they were bright lines again (film 1142).
Light.Vein = 0.8
Light.Wisp = { Rate = 3, Lamp = rgb(150, 160, 164) } -- pale puffs a second where a stone with a lamp stood, and its lamp's light then
type Lamp = { Light: PointLight, Color: Color3, Mist: ParticleEmitter }
local stones: { [BasePart]: Lamp | false } = {} -- false: a stone without a lamp, it only goes
function Light.pale(list: { [BasePart]: Lamp | false }, share: number) -- 0 the stones as they are, 1 gone, a torn wisp and pale light instead
	for stone, lamp in list do
		stone.LocalTransparencyModifier = share
		if lamp then
			lamp.Light.Color = lamp.Color:Lerp(Light.Wisp.Lamp, share)
			lamp.Mist.Rate = Light.Wisp.Rate * share * (if Effects.reduced() then 0.5 else 1)
		end
	end
end
local function hideCave(hidden: boolean)
	if hidden and os.clock() - caveAt > 2 then -- again and again: they stream in
		caveAt = os.clock()
		local lights = Workspace:FindFirstChild("HollowLights", true)
		for _, item in if lights then lights:GetDescendants() else {} do
			if cave[item] then continue end
			if item:IsA("Beam") and string.find(item.Name, "IrisShaft", 1, true) then
				cave[item], item.LocalTransparencyModifier = Color3.new(), 1
			elseif item:IsA("BasePart") and item.Name == "Glowstone" then
				cave[item], stones[item] = item.Color, false
				local lamp = item:FindFirstChildOfClass("PointLight")
				if lamp then
					local puffs = wallMist(item, Light.Wall.Pale)
					local at = puffs.Parent :: BasePart
					at.CFrame, at.Size = CFrame.new(item.Position.X, Overworld.shenLake().StillTop + Light.Wall.Up, item.Position.Z), Vector3.new(9, 1.5, 5)
					stones[item] = { Light = lamp, Color = lamp.Color, Mist = puffs }
				end
			elseif item:IsA("BasePart") and string.sub(item.Name, 1, 4) == "Vein" then
				cave[item] = item.Color
				item.Color = Color3.new():Lerp(item.Color, Light.Vein)
			end
		end
	elseif not hidden and next(cave) then
		Light.pale(stones, 0)
		for _, lamp in stones do if lamp then (lamp.Mist.Parent :: BasePart):Destroy() end end
		table.clear(stones)
		for item: any, color in cave do
			item.LocalTransparencyModifier = 0
			if item:IsA("BasePart") then item.Color = color end
		end
		table.clear(cave)
		caveAt = 0
	end
end

local function dark()
	if built then
		built.Run:Disconnect()
		for _, made in built.Edge do made:Destroy() end
		if built.Aura then built.Aura.Range = built.AuraRange end
		built.Folder:Destroy()
		built = nil
	end
end

function Light.clear()
	Light.behind(nil)
	grounded = 0
	pour(nil)
	letGo()
	table.clear(room)
	hideWalls(false)
	hideCave(false)
	dye(0)
	for pane, one in panes do pane.Color = one.Color end
	table.clear(panes)
	for _, fill in fills do fill:SetAttribute("AsuraDoused", nil) end
	table.clear(fills)
	if brothers then Brothers.clear(brothers); brothers = nil end
	dark()
end

-- `key`: the light's name (LakeLook.key), nil when the new look is off here. `own` and `him`: the player's and the boss's root.
function Light.step(key: string?, own: BasePart?, him: BasePart?)
	root, foe = own, him
	local mid = if key then Overworld.shenLake().Arena.Center else nil
	if not key or not own or (own.Position - Vector3.new(mid.X, mid.Y, mid.Z)).Magnitude > Light.Reach then
		if built then Light.clear() end
		return
	end
	local before = built
	if before and before.Key ~= key then
		if not string.find(key, "Unbound", 1, true) then letGo() end -- a red cut short by a death is not the next fight's
		dark()
	end
	if not built then built = build(key, before ~= nil and before.Key ~= "Lake:Walk") end
	local b = built :: Built
	hideWalls(true)
	hideCave(true)
	local fight = if key == "Lake:Walk" then 0 elseif b.Carried then 1 else math.min((os.clock() - b.Since) / Light.FadeIn, 1)
	Light.pale(stones, fight)
	dye(fight)
	glaze()
	local flat = LakeRules.walkable(tostring(Workspace:GetAttribute(LakeRules.StateAttribute))) and (water ~= nil or Workspace.Terrain.WaterWaveSize == 0) -- `water`: the waves are this look's own
	pour(if flat then b else nil)
	if flat and Look.Six and not brothers then
		brothers = Brothers.new(Workspace, Look.brothers()) -- only a stilled lake mirrors
	elseif brothers and not flat then
		Brothers.clear(brothers)
		brothers = nil
	end
end

return Light
