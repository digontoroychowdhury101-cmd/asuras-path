--!strict
-- Client-only twilight pampas diorama for the real-time title screen.
-- Every part is authored in origin-local space (-Z forward, +Y up) so moving
-- the origin shifts the entire composition intact.

export type Scene = {
	Root: Folder,
	Home: CFrame,
	Focus: Vector3,
	Grass: { BasePart },
	Rest: { CFrame },
	Sway: { number },
	Effects: { Instance },
	Ribbons: { Ribbon },
}

-- One ribbon tail on the broken spear. Vectors are in the shaft's space; WindX/WindZ is where the wind is sampled.
-- A ribbon is a chain of points (spear space) that TitleMotion simulates; two Beams draw it through three knots.
export type Ribbon = {
	Beams: { Beam },
	Knots: { Attachment },
	Points: { Vector3 },
	Prev: { Vector3 },
	Rest: number,
	Downwind: Vector3,
	Side: Vector3,
	Up: Vector3,
	Length: number,
	Width: number,
	Phase: number,
	WindX: number,
	WindZ: number,
}

type SavedSky = {
	Instance: Instance,
	Parent: Instance?,
}

type SavedLighting = {
	Sky: Sky?,
	Properties: { [string]: any },
	Atmosphere: Atmosphere?,
	AtmosphereProps: { [string]: any }?,
	CreatedAtmosphere: boolean,
	ParkedSkies: { SavedSky },
	Watch: { RBXScriptConnection },
}

local TitleScene = {}
TitleScene.SWAY_BUDGET = 900 -- pampas and flower cards that lean in the wind
-- The wind blows along (0.8, 0, 0.6) in world XZ. TitleMotion leans the field and the ribbon along it.
TitleScene.WIND_DIR_X = 0.8
TitleScene.WIND_DIR_Z = 0.6
local WIND_DIR_X = TitleScene.WIND_DIR_X
local WIND_DIR_Z = TitleScene.WIND_DIR_Z

-- The engraved ASURA'S PATH wordmark (original art from tools/gen_title_wordmark.py, uploaded 4 Dec 2026). Letters and
-- ornament are separate layers, so the letters can take a silver-to-gold face and the flourishes bronze.
TitleScene.WordmarkFill = "rbxassetid://83288809464583"
TitleScene.WordmarkOrnament = "rbxassetid://76185029372030"
TitleScene.WordmarkAspect = 2048 / 382

-- Builds the wordmark in `parent`, held to its aspect inside `size`. It starts hidden: tween both layers'
-- ImageTransparency to 0 to show it.
function TitleScene.wordmark(parent: Instance, size: UDim2, position: UDim2?): (Frame, ImageLabel, ImageLabel)
	local frame = Instance.new("Frame")
	frame.Name = "Wordmark"
	frame.BackgroundTransparency = 1
	frame.Size = size
	frame.Position = position or UDim2.new()
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = TitleScene.WordmarkAspect
	aspect.Parent = frame
	local function layer(name: string, image: string, color: Color3, z: number): ImageLabel
		local label = Instance.new("ImageLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Image = image
		label.ImageColor3 = color
		label.ImageTransparency = 1
		label.ZIndex = z
		label.Parent = frame
		return label
	end
	local ornament = layer("Ornament", TitleScene.WordmarkOrnament, Color3.fromRGB(225, 195, 145), 1)
	local fill = layer("Fill", TitleScene.WordmarkFill, Color3.new(1, 1, 1), 2)
	-- Silver at the crown of each letter, warming to old gold at the foot: a chiselled face, not a glow.
	local face = Instance.new("UIGradient")
	face.Rotation = 90
	face.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(246, 243, 236)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(222, 210, 186)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 146, 98)),
	})
	face.Parent = fill
	frame.Parent = parent
	return frame, fill, ornament
end
-- The loading screen builds the field and starts its camera, then leaves them here running;
-- the title screen adopts them, so the player sees one continuous scene from first frame to menu.
TitleScene.Live = nil :: { Scene: Scene, Stop: () -> () }?

-- Turned 70 degrees so the low western sun rakes the field from front-left. At 55 it set right behind "PATH" on the
-- loading plate (Play check, 5 Dec); 70 puts it in open sky between the title and the torii.
-- High above the world: at y 2400 the overworld's own terrain showed through the haze.
local DEFAULT_ORIGIN = CFrame.new(0, 6000, -24000) * CFrame.Angles(0, math.rad(70), 0)
-- Eye height over the origin: just above the pampas tops, so the field reads as a sea, not a wall of stalks.
local CAMERA_LIFT = 7.5
local GROUND_Y = -4.5
local TORII_Z = -260
local LEAF_COUNT = 40
-- 16:9 framing at 70 deg vertical FOV puts NDC +1/3 (right rule-of-thirds line) at tan(35) * (16/9) / 3.
local RULE_OF_THIRDS_TAN = math.tan(math.rad(35)) * (16 / 9) / 3

-- Uploaded procedural leaf sprite from OverworldAmbience (win-80).
local LEAF_TEXTURE = "rbxassetid://138860325591751"
local ASH_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local EMBER_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

-- Single source of truth for Lighting save/restore; every key in LIGHTING_TARGET must appear here.
local LIGHTING_KEYS: { string } = {
	"ClockTime",
	"GeographicLatitude",
	"Brightness",
	"Ambient",
	"OutdoorAmbient",
	"ColorShift_Top",
	"ColorShift_Bottom",
	"ExposureCompensation",
	"FogStart",
	"FogEnd",
	"FogColor",
}

local LIGHTING_TARGET: { [string]: any } = {
	ClockTime = 17.55, -- sun about 6 degrees up, matching the sun in the sky panorama
	GeographicLatitude = 24,
	Brightness = 1.65,
	Ambient = Color3.fromRGB(64, 52, 62),
	OutdoorAmbient = Color3.fromRGB(118, 96, 104),
	ColorShift_Top = Color3.fromRGB(255, 198, 138),
	ColorShift_Bottom = Color3.fromRGB(56, 46, 58),
	ExposureCompensation = 0.05,
	FogStart = 420,
	FogEnd = 4200,
	FogColor = Color3.fromRGB(142, 128, 146),
}

local TITLE_SKY: { [string]: string } = {
	SkyboxFt = "rbxassetid://90006579443312",
	SkyboxBk = "rbxassetid://129993789962136",
	SkyboxLf = "rbxassetid://135055010883790",
	SkyboxRt = "rbxassetid://76910055950274",
	SkyboxUp = "rbxassetid://130009115981042",
	SkyboxDn = "rbxassetid://129601057919521",
}

local ATMOSPHERE_KEYS: { string } = {
	"Density",
	"Offset",
	"Color",
	"Decay",
	"Glare",
	"Haze",
}

local ATMOSPHERE_TARGET: { [string]: any } = {
	Density = 0.3,
	Offset = 0.05,
	Color = Color3.fromRGB(206, 178, 150),
	Decay = Color3.fromRGB(104, 112, 144),
	Glare = 0.35,
	Haze = 1.4,
}

local savedStates: { [Scene]: SavedLighting } = setmetatable({}, { __mode = "k" }) :: any

local function makePart(
	className: "Part",
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	castShadow: boolean,
	transparency: number?,
	shape: Enum.PartType?
): BasePart
	local part = Instance.new(className) :: BasePart
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = castShadow
	if transparency then
		part.Transparency = transparency
	end
	if shape and part:IsA("Part") then
		part.Shape = shape
	end
	return part
end

-- Meshes rendered in Blender (tools/blender/ui/title_torii.py, title_ground.py), mapped in as
-- ReplicatedFirst.AsurasTitle.TitleKit (assets/models/AsuraTitleKit.rbxmx). Each MeshPart's CFrame is
-- its place in its frame: the field in the title origin's, the torii about its own ground centre.
-- Without the kit, the Part field and Part torii below stand in.
-- Grass takes the place's AsuraMeadow override, whose dark texture multiplies this tint. Low graphics quality
-- adds no sky fill or sun glare, so a darker tint left the field near-black there.
local GROUND_COLOR = Color3.fromRGB(200, 165, 115)
local FIELD_PIECES = { "SM_TitleGround_C", "SM_TitleGround_L", "SM_TitleGround_R" }

local function kitPiece(name: string): MeshPart?
	local here = script :: Instance?
	local kit = here and here.Parent and here.Parent:FindFirstChild("TitleKit")
	local piece = kit and kit:FindFirstChild(name)
	return if piece and piece:IsA("MeshPart") then piece else nil
end

local function placeKit(template: MeshPart, frame: CFrame, parent: Instance): MeshPart
	local part = template:Clone()
	part.CFrame = frame * template.CFrame
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = true
	part.Parent = parent
	return part
end

local function buildGround(origin: CFrame, parent: Instance)
	-- The rolling field: flat where the pampas stand, its far edge hidden behind a band of rises.
	local pieces: { MeshPart } = {}
	for _, name in FIELD_PIECES do
		local piece = kitPiece(name)
		if piece then
			table.insert(pieces, piece)
		end
	end
	if #pieces == #FIELD_PIECES then
		for _, template in pieces do
			local part = placeKit(template, origin, parent)
			part.Material, part.Color = Enum.Material.Grass, GROUND_COLOR
		end
		return
	end
	-- Kept at 2048 studs per horizontal axis (Roblox BasePart size limit) while reaching past the far ridge.
	local ground = makePart(
		"Part",
		"Plain",
		Vector3.new(2048, 4, 2048),
		origin * CFrame.new(0, GROUND_Y - 2, -900),
		GROUND_COLOR,
		Enum.Material.Grass,
		true
	)
	ground.Parent = parent
end

local function buildTorii(origin: CFrame, toriiX: number, parent: Instance): Vector3
	local moundTopY = GROUND_Y + 7.5
	local pillarHeight = 40
	local toriiRoot = origin * CFrame.new(toriiX, moundTopY, TORII_Z) * CFrame.Angles(0, math.rad(-14), 0)
	local focus = (toriiRoot * CFrame.new(0, pillarHeight * 0.5, 0)).Position

	-- The weathered granite torii on its own rise, as one mesh each.
	local toriiMesh, moundMesh = kitPiece("SM_TitleTorii"), kitPiece("SM_TitleMound")
	if toriiMesh and moundMesh then
		local mound = placeKit(moundMesh, origin, parent)
		mound.Material, mound.Color = Enum.Material.Grass, GROUND_COLOR
		placeKit(toriiMesh, toriiRoot, parent)
		return focus
	end

	local baseCf = origin * CFrame.new(toriiX, GROUND_Y, TORII_Z) * CFrame.Angles(0, math.rad(-14), 0)
	local moundColor = Color3.fromRGB(64, 54, 36)

	local crest = makePart(
		"Part",
		"ToriiRiseCrest",
		Vector3.new(44, 7.5, 28),
		baseCf * CFrame.new(0, 3.75, 0),
		moundColor,
		Enum.Material.Grass,
		true
	)
	crest.Parent = parent

	for level = 1, 3 do
		local height = level * 1.8
		local terrace = makePart(
			"Part",
			"ToriiRiseTerrace",
			Vector3.new(122 - level * 20, height, 114 - level * 21),
			baseCf * CFrame.new(0, height / 2, 0),
			GROUND_COLOR,
			Enum.Material.Grass,
			true
		)
		terrace.Parent = parent
	end

	local stone = Color3.fromRGB(74, 70, 64)
	local darkStone = Color3.fromRGB(58, 55, 51)
	local mossStone = Color3.fromRGB(62, 74, 56)

	local mossHeight = pillarHeight * 0.35
	local upperHeight = pillarHeight - mossHeight
	local halfSpan = 13.5

	for _, side in { -1, 1 } do
		local tag = if side < 0 then "Left" else "Right"
		local lean = math.rad(side * 2.2)
		local footCf = toriiRoot * CFrame.new(side * halfSpan, 0, 0) * CFrame.Angles(0, 0, lean)

		local plinth = makePart(
			"Part",
			"ToriiPlinth" .. tag,
			Vector3.new(5.4, 3.2, 5.4),
			toriiRoot * CFrame.new(side * halfSpan, 1.1, 0),
			darkStone,
			Enum.Material.Slate,
			true
		)
		plinth.Parent = parent

		-- Pillars split into a mossy lower 35% and dry upper 65% to avoid overlapping coplanar faces.
		local lower = makePart(
			"Part",
			"ToriiPillarMoss" .. tag,
			Vector3.new(3.8, mossHeight, 3.8),
			footCf * CFrame.new(0, mossHeight * 0.5, 0),
			mossStone,
			Enum.Material.Slate,
			true
		)
		lower.Parent = parent

		local upper = makePart(
			"Part",
			"ToriiPillarStone" .. tag,
			Vector3.new(3.2, upperHeight, 3.2),
			footCf * CFrame.new(0, mossHeight + upperHeight * 0.5, 0),
			stone,
			Enum.Material.Slate,
			true
		)
		upper.Parent = parent

		local collar = makePart(
			"Part",
			"ToriiCollar" .. tag,
			Vector3.new(4.1, 1.5, 4.1),
			footCf * CFrame.new(0, pillarHeight - 0.8, 0),
			darkStone,
			Enum.Material.Slate,
			true
		)
		collar.Parent = parent
	end

	-- Nuki tie beam and locking wedges.
	local nukiY = pillarHeight - 8.2
	local nuki = makePart(
		"Part",
		"ToriiNuki",
		Vector3.new(38, 2.5, 2.2),
		toriiRoot * CFrame.new(0, nukiY, 0),
		stone,
		Enum.Material.Slate,
		true
	)
	nuki.Parent = parent

	for _, side in { -1, 1 } do
		local wedge = makePart(
			"Part",
			if side < 0 then "ToriiKusabiLeft" else "ToriiKusabiRight",
			Vector3.new(1.2, 3.6, 2.6),
			toriiRoot * CFrame.new(side * (halfSpan - 0.5), nukiY, 0),
			darkStone,
			Enum.Material.Slate,
			true
		)
		wedge.Parent = parent
	end

	-- Central strut (gakuzuka) between nuki and lintel.
	local strut = makePart(
		"Part",
		"ToriiStrut",
		Vector3.new(2.8, 6.2, 2.0),
		toriiRoot * CFrame.new(0, nukiY + 4.3, 0),
		stone,
		Enum.Material.Slate,
		true
	)
	strut.Parent = parent

	-- Shimaki under-beam and main kasagi top beam.
	local shimaki = makePart(
		"Part",
		"ToriiShimaki",
		Vector3.new(40, 2.1, 3.4),
		toriiRoot * CFrame.new(0, pillarHeight + 0.4, 0),
		stone,
		Enum.Material.Slate,
		true
	)
	shimaki.Parent = parent

	local kasagi = makePart(
		"Part",
		"ToriiKasagi",
		Vector3.new(36, 3.0, 4.6),
		toriiRoot * CFrame.new(0, pillarHeight + 2.8, 0),
		darkStone,
		Enum.Material.Slate,
		true
	)
	kasagi.Parent = parent

	-- The fallback beam rises toward both ends.
	for _, side in { -1, 1 } do
		local flare = makePart(
			"Part",
			if side < 0 then "ToriiKasagiTipLeft" else "ToriiKasagiTipRight",
			Vector3.new(10.5, 2.5, 4.6),
			toriiRoot
				* CFrame.new(side * 22.2, pillarHeight + 3.9, 0)
				* CFrame.Angles(0, 0, math.rad(side * 14)),
			darkStone,
			Enum.Material.Slate,
			true
		)
		flare.Parent = parent
	end

	return focus
end

-- Painted pampas clumps (original art from tools/gen_pampas_cards.py, uploaded 3 Dec 2026).
local PAMPAS_CARDS = {
	"rbxassetid://109795924543852",
	"rbxassetid://80317881841325",
	"rbxassetid://115303296971526",
	"rbxassetid://139970158321375",
	"rbxassetid://94507215643779",
}

-- A flat card turned to the lens with one SurfaceGui. `sink` lowers it into the ground by that fraction of its height,
-- so a wide card's lifted edge keeps its stems rooted when the wind leans it.
local function makeCard(
	origin: CFrame, name: string, x: number, z: number, width: number, height: number,
	yaw: number, lightInfluence: number, sink: number
): (BasePart, SurfaceGui)
	local centre = Vector3.new(x, GROUND_Y + height * (0.48 - sink), z)
	local facing = CFrame.lookAt(centre, Vector3.new(0, centre.Y, 0)) * CFrame.Angles(0, yaw, 0)
	local card = makePart("Part", name, Vector3.new(width, height, 0.05), origin * facing, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, 1)
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Clump"
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 40
	surface.LightInfluence = lightInfluence
	surface.Brightness = 1.15
	surface.Parent = card
	return card, surface
end

local function makeClumpCard(
	origin: CFrame, name: string, x: number, z: number, size: number,
	yaw: number, id: string, lightInfluence: number
): (BasePart, ImageLabel)
	local centre = Vector3.new(x, GROUND_Y + size * 0.48, z)
	local facing = CFrame.lookAt(centre, Vector3.new(0, centre.Y, 0)) * CFrame.Angles(0, yaw, 0)
	local card = makePart("Part", name, Vector3.new(size, size, 0.05), origin * facing, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, 1)
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Clump"
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 40
	surface.LightInfluence = lightInfluence
	surface.Brightness = 1.15
	surface.Parent = card
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = id
	image.Parent = surface
	return card, image
end

-- The jian stands whole at 19 studs on the path's left verge, right of the sun's glare, where its guard reads against the
-- hazy ranges. No pampas or flower card nearer the lens may stand across it.
local JIAN_SPOT = Vector2.new(1.5, -19)
local function hidesJian(x: number, z: number, width: number): boolean
	local depth = -z
	if depth >= -JIAN_SPOT.Y + 1 then
		return false
	end
	return math.abs(x / depth - JIAN_SPOT.X / -JIAN_SPOT.Y) < 0.1 + width * 0.5 / depth
end

local function buildPampas(
	origin: CFrame,
	rng: Random,
	toriiX: number,
	parent: Instance,
	grass: { BasePart },
	rest: { CFrame },
	sway: { number }
)
	local function addSway(part: BasePart, weight: number): boolean
		if #grass >= TitleScene.SWAY_BUDGET then
			part:Destroy()
			return false
		end
		part.Parent = parent
		table.insert(grass, part)
		table.insert(rest, part.CFrame)
		table.insert(sway, weight)
		return true
	end

	local function spawnClump(cx: number, cz: number, minH: number, maxH: number): boolean
		-- One painted card per clump (tools/gen_pampas_cards.py): leaves, stems and feather heads in a
		-- single alpha image, turned to the lens so the flat card never shows its edge.
		if #grass + 1 > TitleScene.SWAY_BUDGET then
			return false
		end
		local size = rng:NextNumber(minH, maxH) / 0.9 -- the painted heads reach 90% of the card
		local yaw = math.rad(rng:NextNumber(-12, 12))
		local id = PAMPAS_CARDS[rng:NextInteger(1, #PAMPAS_CARDS)]
		if hidesJian(cx, cz, size) then
			return true
		end
		local card, image = makeClumpCard(origin, "PampasCard", cx, cz, size, yaw, id, 0.35)
		image.ImageColor3 = Color3.fromRGB(255, 246, 232):Lerp(Color3.fromRGB(236, 214, 196), rng:NextNumber(0, 1))
		return addSway(card, rng:NextNumber(0.6, 0.9))
	end

	-- Near band: big soft heads close to the lens frame the lower third and fall into the near blur.
	-- A channel stays open along the sightline to the torii.
	for _ = 1, 46 do
		local z = -rng:NextNumber(14, 56)
		local halfW = -z * 1.15
		local x = rng:NextNumber(-halfW, halfW)
		local sightline = toriiX * (z / TORII_Z)
		if math.abs(x - sightline) > 5 - z * 0.1 then
			if not spawnClump(x, z, 7, 12) then
				return
			end
		end
	end

	-- Foreground lower-third curtain: dense and tall, leaving a gentler sightline channel toward the torii.
	for _ = 1, 108 do
		local z = -rng:NextNumber(58, 110)
		local halfW = math.max(12, -z * 1.15)
		local x = rng:NextNumber(-halfW, halfW)
		local minH, maxH = 6.0, 11.0
		-- Keep the immediate foreground directly in front of the lens slightly lower so the torii stays unobstructed.
		if z > -16 and x > 0 and x < 12 then
			minH, maxH = 4.8, 6.8
		end
		if not spawnClump(x, z, minH, maxH) then
			return
		end
	end

	-- Midfield sweep tapering in height and density.
	for _ = 1, 42 do
		local z = -rng:NextNumber(42, 145)
		local halfW = -z * 0.95
		local x = rng:NextNumber(-halfW, halfW)
		local t = (-z - 42) / 103
		local minH = 5.5 - 2.8 * t
		local maxH = 8.2 - 4.2 * t
		if not spawnClump(x, z, minH, maxH) then
			return
		end
	end

	-- Sparse low tufts approaching the torii mound.
	for _ = 1, 24 do
		local z = -rng:NextNumber(150, 248)
		local x = toriiX + rng:NextNumber(-140, 65)
		if not spawnClump(x, z, 1.5, 3.0) then
			return
		end
	end
end

-- Painted flower clumps (original art from tools/gen_flower_cards.py, uploaded 4 Dec 2026), in generator
-- order with two variants of each species.
local FLOWER_CARDS = {
	{ Species = "higanbana", Id = "rbxassetid://102044674224154" },
	{ Species = "higanbana", Id = "rbxassetid://92619420137653" },
	{ Species = "kikyo", Id = "rbxassetid://96374742887851" },
	{ Species = "kikyo", Id = "rbxassetid://137291746786074" },
	{ Species = "hagi", Id = "rbxassetid://104286058344197" },
	{ Species = "hagi", Id = "rbxassetid://98133447973466" },
	{ Species = "ominaeshi", Id = "rbxassetid://127213566928401" },
	{ Species = "ominaeshi", Id = "rbxassetid://125883770185083" },
	{ Species = "cosmos", Id = "rbxassetid://104775411037037" },
	{ Species = "cosmos", Id = "rbxassetid://83111732892534" },
}

-- The drift centres and radii are measured in the flat part of the field. The last nine fill the ground the first
-- pass left bare (creator, 5 Dec: "more flowers, there is empty space"): the left foreground under the menu, the path's
-- edges, the ground just before the lens, the right foreground, both flanks of the midfield and the far band either side of the torii mound.
--
-- The drifts are listed near to far: the instance cap trims the list's tail, so the lens edge fills first and the far
-- band (flowers about ten pixels tall) gives up cards. The first six pack the foreground edge to edge (creator, 6 Dec:
-- "add more surrounding flowers, need to really fill up the foreground"), taller than the field so they rise into the
-- bottom of the frame.
local FLOWER_DRIFTS = {
	{ X = -24, Depth = 15, Width = 10, Length = 5, Count = 11, Size = 7.0, Species = { "kikyo", "hagi" } },
	{ X = -6, Depth = 14, Width = 8, Length = 4, Count = 9, Size = 7.0, Species = { "cosmos", "kikyo" } },
	{ X = 26, Depth = 16, Width = 8, Length = 5, Count = 9, Size = 7.5, Species = { "higanbana" } },
	{ X = -40, Depth = 24, Width = 12, Length = 7, Count = 11, Size = 7.5, Species = { "cosmos", "higanbana" } },
	{ X = -2, Depth = 23, Width = 7, Length = 6, Count = 9, Size = 8.0, Species = { "hagi", "ominaeshi" } },
	{ X = 40, Depth = 26, Width = 10, Length = 8, Count = 10, Size = 8.0, Species = { "higanbana", "cosmos" } },
	{ X = -14, Depth = 12, Width = 8, Length = 4, Count = 6, Size = 5, Species = { "cosmos", "kikyo" } },
	{ X = 17, Depth = 13, Width = 6, Length = 4, Count = 5, Size = 5, Species = { "higanbana", "hagi" } },
	{ X = -34, Depth = 18, Width = 12, Length = 8, Count = 10, Size = 5.5, Species = { "kikyo", "hagi" } },
	{ X = -8, Depth = 20, Width = 7, Length = 7, Count = 9, Size = 7.5, Species = { "kikyo" } },
	{ X = 22, Depth = 22, Width = 10, Length = 10, Count = 12, Size = 9.5, Species = { "higanbana" } },
	{ X = 1, Depth = 26, Width = 6, Length = 10, Count = 10, Size = 9, Species = { "cosmos", "kikyo" } },
	{ X = -30, Depth = 32, Width = 15, Length = 11, Count = 12, Size = 6.2, Species = { "hagi", "cosmos" } },
	{ X = 62, Depth = 38, Width = 22, Length = 16, Count = 14, Size = 8.0, Species = { "higanbana", "cosmos" } },
	{ X = 13, Depth = 40, Width = 7, Length = 15, Count = 10, Size = 6.8, Species = { "kikyo", "higanbana" } },
	{ X = -30, Depth = 45, Width = 16, Length = 14, Count = 12, Size = 6.4, Species = { "hagi", "kikyo" } },
	{ X = 34, Depth = 45, Width = 18, Length = 20, Count = 18, Size = 7.8, Species = { "higanbana", "hagi" } },
	{ X = -16, Depth = 56, Width = 22, Length = 25, Count = 20, Size = 6.6, Species = { "kikyo", "hagi" } },
	{ X = 6, Depth = 58, Width = 10, Length = 14, Count = 10, Size = 6, Species = { "ominaeshi", "cosmos" } },
	{ X = -62, Depth = 75, Width = 22, Length = 20, Count = 12, Size = 6.0, Species = { "cosmos", "higanbana" } },
	{ X = 98, Depth = 76, Width = 26, Length = 26, Count = 11, Size = 7.0, Species = { "ominaeshi", "higanbana" } },
	{ X = 7, Depth = 84, Width = 26, Length = 31, Count = 19, Size = 7.0, Species = { "cosmos" } },
	{ X = -76, Depth = 86, Width = 30, Length = 30, Count = 12, Size = 5.8, Species = { "cosmos", "hagi" } },
	{ X = 58, Depth = 91, Width = 25, Length = 30, Count = 15, Size = 7.6, Species = { "higanbana", "ominaeshi" } },
	{ X = 152, Depth = 108, Width = 30, Length = 30, Count = 8, Size = 5.4, Species = { "cosmos", "ominaeshi" } },
	{ X = -43, Depth = 112, Width = 34, Length = 35, Count = 11, Size = 5.4, Species = { "hagi", "kikyo" } },
	{ X = -55, Depth = 130, Width = 34, Length = 30, Count = 12, Size = 5.0, Species = { "ominaeshi", "kikyo" } },
	{ X = 28, Depth = 132, Width = 32, Length = 38, Count = 13, Size = 6.2, Species = { "ominaeshi", "cosmos" } },
	{ X = -120, Depth = 140, Width = 34, Length = 30, Count = 10, Size = 4.6, Species = { "higanbana", "hagi" } },
	{ X = 107, Depth = 143, Width = 35, Length = 38, Count = 11, Size = 5.7, Species = { "hagi", "higanbana" } },
	{ X = -96, Depth = 172, Width = 50, Length = 40, Count = 12, Size = 4.6, Species = { "higanbana", "kikyo" } },
	{ X = 3, Depth = 188, Width = 55, Length = 39, Count = 11, Size = 4.8, Species = { "kikyo", "ominaeshi" } },
	{ X = 148, Depth = 188, Width = 39, Length = 29, Count = 7, Size = 4.4, Species = { "cosmos" } },
	{ X = 205, Depth = 214, Width = 45, Length = 35, Count = 8, Size = 3.8, Species = { "higanbana", "cosmos" } },
	{ X = -30, Depth = 226, Width = 60, Length = 30, Count = 12, Size = 3.6, Species = { "hagi", "ominaeshi" } },
	{ X = -19, Depth = 263, Width = 41, Length = 39, Count = 5, Size = 3.1, Species = { "ominaeshi" } },
	{ X = 209, Depth = 273, Width = 29, Length = 36, Count = 5, Size = 3.4, Species = { "hagi" } },
}

-- A card is a Part, a SurfaceGui and one image per clump. Several clumps share a card past the near band, so the field
-- holds about twice the clumps of one-clump cards for the same instance and SurfaceGui count (low-end phones).
local FLOWER_INSTANCE_CAP = 1240
local FLOWER_CLUMP_CAP = 900

local function clumpsPerCard(depth: number): number
	return if depth < 14 then 1 elseif depth < 40 then 2 else 3
end

local function buildFlowers(
	origin: CFrame,
	rng: Random,
	toriiX: number,
	parent: Instance,
	grass: { BasePart },
	rest: { CFrame },
	sway: { number }
)
	local cardsBySpecies: { [string]: { string } } = {}
	for _, card in FLOWER_CARDS do
		if card.Id ~= "rbxassetid://0" then
			local ids = cardsBySpecies[card.Species] or {}
			table.insert(ids, card.Id)
			cardsBySpecies[card.Species] = ids
		end
	end
	if next(cardsBySpecies) == nil then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "Flowers"
	folder.Parent = parent
	local instances, clumps = 0, 0
	for _, drift in FLOWER_DRIFTS do
		local primary = cardsBySpecies[drift.Species[1]]
		local secondary = cardsBySpecies[drift.Species[2] or ""]
		if not (primary or secondary) then
			continue
		end
		for _ = 1, drift.Count do
			local angle = rng:NextNumber(0, 2 * math.pi)
			local radius = math.sqrt(1 - math.sqrt(rng:NextNumber()))
			local depth = drift.Depth + math.sin(angle) * drift.Length * radius
			local x = drift.X + math.cos(angle) * drift.Width * radius
			local height = drift.Size * rng:NextNumber(0.74, 1.21)
			-- Under the menu and the loading hint the field stays lower and a little thinner.
			if x < -depth * RULE_OF_THIRDS_TAN then
				if rng:NextNumber() < 0.15 then
					continue
				end
				height *= 0.88
			end
			local k = clumpsPerCard(depth)
			local width = height * (1 + 0.42 * (k - 1))
			if instances + 2 + k > FLOWER_INSTANCE_CAP or clumps + k > FLOWER_CLUMP_CAP or #grass >= TitleScene.SWAY_BUDGET then
				return
			end
			local pathX = toriiX * depth / -TORII_Z
			local pathHalfWidth = 3.5 + depth * 0.035
			if math.abs(x - pathX) < pathHalfWidth + width * 0.3 or hidesJian(x, -depth, width) then
				continue
			end
			local moundX = (x - toriiX) / 88
			local moundZ = (-depth - TORII_Z) / 61
			if moundX * moundX + moundZ * moundZ < 1 then
				continue
			end
			local yaw = math.rad(rng:NextNumber(-12, 12))
			local card, surface = makeCard(origin, "FlowerCard", x, -depth, width, height, yaw, 0, if k > 1 then 0.06 else 0)
			for j = 1, k do
				local ids = if rng:NextNumber() < 0.3 then secondary or primary else primary or secondary
				local scale = if k == 1 then 1 else rng:NextNumber(0.72, 1)
				local share = scale * height / width
				local image = Instance.new("ImageLabel")
				image.Name = "Clump" .. j
				image.BackgroundTransparency = 1
				image.AnchorPoint = Vector2.new(0.5, 1)
				image.Size = UDim2.fromScale(share, scale)
				image.Position = UDim2.fromScale(math.clamp((j - 0.5) / k + rng:NextNumber(-0.07, 0.07), share / 2, 1 - share / 2), 1)
				image.ZIndex = rng:NextInteger(1, 3)
				image.Image = (ids :: { string })[rng:NextInteger(1, #(ids :: { string }))]
				image.Parent = surface
			end
			card.Parent = folder
			table.insert(grass, card)
			table.insert(rest, card.CFrame)
			table.insert(sway, rng:NextNumber(0.7, 0.95))
			instances += 2 + k
			clumps += k
		end
	end
end

local function buildAutumnLeaves(origin: CFrame, rng: Random, parent: Instance)
	local crimson = Color3.fromRGB(150, 40, 30)
	local amber = Color3.fromRGB(205, 130, 40)

	for i = 1, LEAF_COUNT do
		local z = -rng:NextNumber(4.5, 34)
		local halfW = math.max(5, -z * 0.85)
		local x = rng:NextNumber(-halfW, halfW)
		local y = GROUND_Y + rng:NextNumber(0.06, 0.35)
		local color = crimson:Lerp(amber, rng:NextNumber(0, 1))
		local size = Vector3.new(rng:NextNumber(0.24, 0.46), rng:NextNumber(0.03, 0.06), rng:NextNumber(0.32, 0.58))
		local cf = origin
			* CFrame.new(x, y, z)
			* CFrame.Angles(math.rad(rng:NextNumber(-16, 16)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-16, 16)))

		local leaf = makePart("Part", "AutumnLeaf" .. i, size, cf, color, Enum.Material.SmoothPlastic, false)
		leaf.Parent = parent
	end
end

-- A broken spear and a rusted jian stand in the foreground (creator, 5 Dec: "a rusted sword sticking out ... half broken
-- spear with a red ribbon attached to the top that also sways and moves with the wind"; then "much larger and ... at the
-- forefront of the screen"). Both are Blender hero meshes in the TitleKit (tools/blender/ui/title_relics.py), stood upright
-- about their ground entry and leaned here. The spear rises out of the bottom edge right of the torii, 10 studs out; the
-- jian stands whole on the path's left verge at 19, its face to the lens. Each ribbon is a chain of points knotted at
-- the spear's RibbonKnot, drawn as two Beams joined smoothly at its middle; TitleMotion simulates the chain in the same
-- wind the flowers feel, a few property writes a frame and no new instances. Without the kit meshes nothing is drawn: a
-- Part stand-in read as a toy at this size.
-- Old dried oxblood, darker and greyer toward the frayed tail (creator, 6 Dec: "too vibrant, it should be a more sordid
-- red colour and also longer").
local RIBBON_RED = Color3.fromRGB(64, 18, 17)
TitleScene.RIBBON_RED = RIBBON_RED
local RIBBON_TAIL = Color3.fromRGB(46, 23, 20)
local RIBBON_POINTS = 9
-- Heroic scale: the spear rises from the bottom edge to two-fifths of the way down the frame; the jian's hilt clears the
-- skyline.
local SPEAR_SCALE, JIAN_SCALE = 1.4, 1.7
local SPEAR_AT = CFrame.new(8.5, GROUND_Y, -10) * CFrame.Angles(0, math.rad(25), 0) * CFrame.Angles(math.rad(-4), 0, math.rad(-7))
local JIAN_AT = CFrame.new(JIAN_SPOT.X, GROUND_Y, JIAN_SPOT.Y) * CFrame.Angles(0, math.rad(12), 0) * CFrame.Angles(math.rad(6), 0, math.rad(7))
local RIBBONS = {
	{ Offset = 0.12, Length = 9.5, Width = 0.34, Phase = 0 },
	{ Offset = -0.12, Length = 7.5, Width = 0.26, Phase = 2.1 },
}

-- Beyond the hero pair the field is an old battleground: the same two meshes, smaller with distance, stand leaning and
-- sunk in the grass from 26 to 110 studs out, their tips just breaking the skyline on the way to the torii. Each was
-- placed in screen space (x is where its foot lands across a 1914-pixel frame) clear of the menu, the torii column
-- and the path. Lean is degrees about the forward and side axes; Sink buries the foot.
local FALLEN = {
	{ Mesh = "SM_TitleRelic_Spear", X = -30.3, Depth = 30, Scale = 1.4, Yaw = 40, LeanX = 6, LeanZ = -16, Sink = 1.5 },
	{ Mesh = "SM_TitleRelic_Jian", X = -18, Depth = 26, Scale = 1.4, Yaw = -20, LeanX = -5, LeanZ = 10, Sink = 0.8 },
	{ Mesh = "SM_TitleRelic_Spear", X = -11, Depth = 46, Scale = 1.3, Yaw = 75, LeanX = 10, LeanZ = 22, Sink = 2 },
	{ Mesh = "SM_TitleRelic_Jian", X = 11.5, Depth = 64, Scale = 1.3, Yaw = 30, LeanX = 4, LeanZ = -8, Sink = 0.8 },
	{ Mesh = "SM_TitleRelic_Spear", X = 32.4, Depth = 40, Scale = 1.35, Yaw = -35, LeanX = -6, LeanZ = -14, Sink = 1.2 },
	{ Mesh = "SM_TitleRelic_Jian", X = 46.3, Depth = 30, Scale = 1.4, Yaw = 160, LeanX = 8, LeanZ = -24, Sink = 1.5 },
	{ Mesh = "SM_TitleRelic_Spear", X = -98.9, Depth = 80, Scale = 1.2, Yaw = 95, LeanX = 4, LeanZ = 28, Sink = 1 },
	{ Mesh = "SM_TitleRelic_Spear", X = 66, Depth = 110, Scale = 1.3, Yaw = 10, LeanX = -4, LeanZ = 8, Sink = 1 },
}

local function buildRelics(origin: CFrame, parent: Instance): { Ribbon }
	local spearMesh, jianMesh = kitPiece("SM_TitleRelic_Spear"), kitPiece("SM_TitleRelic_Jian")
	if not (spearMesh and jianMesh) then
		return {}
	end
	local folder = Instance.new("Folder")
	folder.Name = "Relics"
	folder.Parent = parent
	-- A cloned MeshPart scales by Size; its offset from the ground entry and its RibbonKnot scale with it.
	local function placeScaled(template: MeshPart, at: CFrame, scale: number): MeshPart
		local part = placeKit(template, at, folder)
		part.Size = template.Size * scale
		part.CFrame = at * CFrame.new(template.CFrame.Position * scale) * template.CFrame.Rotation
		for _, child in part:GetChildren() do
			if child:IsA("Attachment") then
				child.Position *= scale
			end
		end
		return part
	end
	local spear = placeScaled(spearMesh, origin * SPEAR_AT, SPEAR_SCALE)
	placeScaled(jianMesh, origin * JIAN_AT, JIAN_SCALE)
	for _, fallen in FALLEN do
		local mesh = if fallen.Mesh == "SM_TitleRelic_Spear" then spearMesh else jianMesh
		local at = CFrame.new(fallen.X, GROUND_Y - fallen.Sink, -fallen.Depth)
			* CFrame.Angles(0, math.rad(fallen.Yaw), 0)
			* CFrame.Angles(math.rad(fallen.LeanX), 0, math.rad(fallen.LeanZ))
		local part = placeScaled(mesh, origin * at, fallen.Scale)
		part.Name = "Fallen" .. fallen.Mesh:sub(4)
		-- Only the hero spear carries ribbons.
		local knot = part:FindFirstChild("RibbonKnot")
		if knot then
			knot:Destroy()
		end
	end

	local knot = spear:FindFirstChild("RibbonKnot")
	if not (knot and knot:IsA("Attachment")) then
		return {}
	end
	-- Ribbon frames, in the spear's own space so the step loop only adds vectors.
	local knotWorld = knot.WorldPosition
	-- The field's wind is in the title origin's frame. The ribbon takes it a little more across the frame than the
	-- flowers do (an eddy round the shaft), so it flies across the lens rather than toward it.
	local wind = origin:VectorToWorldSpace(Vector3.new(0.95, 0, 0.3).Unit)
	local side = origin:VectorToWorldSpace(Vector3.new(-0.3, 0, 0.95).Unit)
	local downwind = spear.CFrame:VectorToObjectSpace(wind)
	local sideLocal = spear.CFrame:VectorToObjectSpace(side)
	local upLocal = spear.CFrame:VectorToObjectSpace(Vector3.yAxis)
	local ribbons: { Ribbon } = {}
	-- The chain starts hanging half downwind; TitleMotion settles it before the first frame.
	local hang = (downwind - upLocal).Unit
	for i, spec in RIBBONS do
		local rootLocal = spear.CFrame:PointToObjectSpace(knotWorld + side * spec.Offset)
		local rest = spec.Length / (RIBBON_POINTS - 1)
		local points, prev = {}, {}
		for j = 1, RIBBON_POINTS do
			points[j] = rootLocal + hang * rest * (j - 1)
			prev[j] = points[j]
		end
		local knots: { Attachment } = {}
		for j, name in { "Root", "Mid", "Tip" } do
			local knot = Instance.new("Attachment")
			knot.Name = "Ribbon" .. name .. i
			knot.CFrame = CFrame.fromMatrix(points[1 + (j - 1) * (RIBBON_POINTS - 1) // 2], hang, sideLocal:Cross(hang))
			knot.Parent = spear
			knots[j] = knot
		end
		local beams: { Beam } = {}
		for j = 1, 2 do
			local beam = Instance.new("Beam")
			beam.Name = "Ribbon" .. i .. (if j == 1 then "Head" else "Tail")
			beam.Attachment0 = knots[j]
			beam.Attachment1 = knots[j + 1]
			local from = RIBBON_RED:Lerp(RIBBON_TAIL, (j - 1) * 0.5)
			beam.Color = ColorSequence.new(from, RIBBON_RED:Lerp(RIBBON_TAIL, j * 0.5))
			beam.Transparency = NumberSequence.new(0)
			beam.LightInfluence = 1
			beam.Width0 = spec.Width * (if j == 1 then 1 else 0.75)
			beam.Width1 = spec.Width * (if j == 1 then 0.75 else 0.42)
			beam.Segments = 12
			beam.FaceCamera = true
			beam.Parent = spear
			beams[j] = beam
		end
		table.insert(ribbons, {
			Beams = beams,
			Knots = knots,
			Points = points,
			Prev = prev,
			Rest = rest,
			Downwind = downwind,
			Side = sideLocal,
			Up = upLocal,
			Length = spec.Length,
			Width = spec.Width,
			Phase = spec.Phase,
			WindX = knotWorld.X,
			WindZ = knotWorld.Z,
		})
	end
	return ribbons
end

local function buildEmitters(origin: CFrame, parent: Instance)
	-- Wind blows along (+0.8, +0.6) in XZ, so emitters sit upwind (-X, -Z) and above the lens.
	local driftDir = origin:VectorToWorldSpace(Vector3.new(0.8, 0, 0.6))

	local function makeAnchor(name: string, localOffset: Vector3, size: Vector3): BasePart
		local anchor = makePart(
			"Part",
			name,
			size,
			origin * CFrame.new(localOffset),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.SmoothPlastic,
			false,
			1
		)
		anchor.Parent = parent
		return anchor
	end

	local leafAnchor = makeAnchor("LeafEmitterPart", Vector3.new(-22, 14, -26), Vector3.new(34, 10, 34))
	local leaves = Instance.new("ParticleEmitter")
	leaves.Name = "DriftingLeaves"
	leaves.Texture = LEAF_TEXTURE
	leaves.Rate = 7
	leaves.Speed = NumberRange.new(2.5, 4.5)
	leaves.RotSpeed = NumberRange.new(-120, 120)
	leaves.Rotation = NumberRange.new(0, 360)
	leaves.Lifetime = NumberRange.new(10, 15)
	leaves.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(1, 0.36),
	})
	leaves.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.05),
		NumberSequenceKeypoint.new(0.88, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	leaves.Color = ColorSequence.new(Color3.fromRGB(168, 46, 32), Color3.fromRGB(220, 148, 48))
	leaves.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.65),
		NumberSequenceKeypoint.new(0.5, -0.55),
		NumberSequenceKeypoint.new(0.75, 0.6),
		NumberSequenceKeypoint.new(1, 0),
	})
	leaves.Acceleration = driftDir * 6 + Vector3.new(0, -0.85, 0)
	leaves.Drag = 0.45
	leaves.SpreadAngle = Vector2.new(35, 35)
	leaves.LightEmission = 0
	leaves.LightInfluence = 1
	leaves.LockedToPart = false
	leaves.Parent = leafAnchor

	local ashAnchor = makeAnchor("AshEmitterPart", Vector3.new(-26, 12, -30), Vector3.new(40, 14, 40))
	local ash = Instance.new("ParticleEmitter")
	ash.Name = "FineAsh"
	ash.Texture = ASH_TEXTURE
	ash.Rate = 1.2
	ash.Speed = NumberRange.new(0.8, 1.8)
	ash.RotSpeed = NumberRange.new(-40, 40)
	ash.Lifetime = NumberRange.new(10, 16)
	ash.Size = NumberSequence.new(0.08, 0.15)
	ash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.45),
		NumberSequenceKeypoint.new(0.85, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	ash.Color = ColorSequence.new(Color3.fromRGB(168, 162, 160))
	ash.Acceleration = driftDir * 1.8 + Vector3.new(0, -0.3, 0)
	ash.Drag = 0.35
	ash.SpreadAngle = Vector2.new(45, 45)
	ash.LightEmission = 0
	ash.LightInfluence = 0.8
	ash.LockedToPart = false
	ash.Parent = ashAnchor

	local emberAnchor = makeAnchor("EmberEmitterPart", Vector3.new(-18, 6, -24), Vector3.new(30, 8, 30))
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "WarmEmbers"
	embers.Texture = EMBER_TEXTURE
	embers.Rate = 1
	embers.Speed = NumberRange.new(0.9, 2.0)
	embers.Lifetime = NumberRange.new(6, 10)
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.18, 0.14),
		NumberSequenceKeypoint.new(0.82, 0.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 174, 78), Color3.fromRGB(232, 92, 36))
	embers.Acceleration = driftDir * 2.0 + Vector3.new(0, 0.25, 0)
	embers.Drag = 0.25
	embers.SpreadAngle = Vector2.new(40, 40)
	embers.LightEmission = 0.6
	embers.LightInfluence = 0.2
	embers.LockedToPart = false
	embers.Parent = emberAnchor

	-- Strong wind (creator, 5 Dec): petals torn from the drifts and pampas fluff stream across the lens, low and fast.
	local function windStream(name: string, texture: string, localOffset: Vector3, size: Vector3): ParticleEmitter
		local stream = Instance.new("ParticleEmitter")
		stream.Name = name
		stream.Texture = texture
		stream.EmissionDirection = Enum.NormalId.Top
		stream.SpreadAngle = Vector2.new(25, 25)
		stream.Acceleration = driftDir * 9 + Vector3.new(0, -0.4, 0)
		stream.Drag = 0.3
		stream.LightEmission = 0
		stream.LockedToPart = false
		stream.Parent = makeAnchor(name .. "Part", localOffset, size)
		return stream
	end

	local petals = windStream("WindPetals", LEAF_TEXTURE, Vector3.new(-46, 4, -40), Vector3.new(30, 8, 70))
	petals.Rate = 12
	petals.Speed = NumberRange.new(3, 6)
	petals.Lifetime = NumberRange.new(5, 8)
	petals.Rotation = NumberRange.new(0, 360)
	petals.RotSpeed = NumberRange.new(-260, 260)
	petals.Size = NumberSequence.new(0.16, 0.22)
	petals.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.3, -0.5),
		NumberSequenceKeypoint.new(0.6, 0.5),
		NumberSequenceKeypoint.new(1, -0.4),
	})
	petals.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.08, 0),
		NumberSequenceKeypoint.new(0.85, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	-- Spider-lily red, kikyō violet and cosmos pink, the drifts' own colours.
	petals.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(214, 52, 38)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 120, 214)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(236, 176, 190)),
	})
	petals.LightInfluence = 0.4

	local fluff = windStream("PampasFluff", ASH_TEXTURE, Vector3.new(-50, 6, -60), Vector3.new(30, 10, 90))
	fluff.Rate = 9
	fluff.Speed = NumberRange.new(4, 7)
	fluff.Lifetime = NumberRange.new(4, 7)
	fluff.Size = NumberSequence.new(0.25, 0.4)
	fluff.Squash = NumberSequence.new(-0.6)
	fluff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0.45),
		NumberSequenceKeypoint.new(0.8, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	fluff.Color = ColorSequence.new(Color3.fromRGB(240, 226, 200))
	fluff.LightInfluence = 0.6
end

local function applyLighting(lighting: Lighting): SavedLighting
	local savedProps: { [string]: any } = {}
	for _, key in LIGHTING_KEYS do
		savedProps[key] = (lighting :: any)[key]
	end
	for _, key in LIGHTING_KEYS do
		(lighting :: any)[key] = LIGHTING_TARGET[key]
	end

	local parkedSkies: { SavedSky } = {}
	for _, child in lighting:GetChildren() do
		if child:IsA("Sky") then
			table.insert(parkedSkies, { Instance = child, Parent = child.Parent })
			child.Parent = nil
		end
	end

	-- Qwantani Sunset (Pure Sky) by Greg Zaal and Jarod Guest, Poly Haven, CC0, with ranges of misty
	-- mountains rendered into it under its own light (tools/blender/ui/title_ranges.py). Rotated so its
	-- sun sits where Lighting's sun sets (assets/source/title_sky/SOURCES.md, tools/hdri_to_roblox_sky.py).
	local sky = Instance.new("Sky")
	sky.Name = "AsuraTitleSky"
	for face, id in TITLE_SKY do
		(sky :: any)[face] = id
	end
	sky.StarCount = 0
	sky.MoonTextureId = ""
	sky.SunAngularSize = 6
	sky.Parent = lighting

	local existingAtmos = lighting:FindFirstChildOfClass("Atmosphere")
	local createdAtmosphere = false
	local atmosProps: { [string]: any }? = nil
	local atmos: Atmosphere
	if existingAtmos then
		atmos = existingAtmos
		local snapshot: { [string]: any } = {}
		for _, key in ATMOSPHERE_KEYS do
			snapshot[key] = (atmos :: any)[key]
		end
		atmosProps = snapshot
		for _, key in ATMOSPHERE_KEYS do
			(atmos :: any)[key] = ATMOSPHERE_TARGET[key]
		end
	else
		createdAtmosphere = true
		atmos = Instance.new("Atmosphere")
		atmos.Name = "AsuraTitleAtmosphere"
		for _, key in ATMOSPHERE_KEYS do
			(atmos :: any)[key] = ATMOSPHERE_TARGET[key]
		end
		atmos.Parent = lighting
	end

	return {
		Properties = savedProps,
		Atmosphere = atmos,
		AtmosphereProps = atmosProps,
		CreatedAtmosphere = createdAtmosphere,
		ParkedSkies = parkedSkies,
		Watch = {},
		Sky = sky,
	}
end

local function buildPostEffects(camera: Camera?, focusDistance: number): { Instance }
	local effects: { Instance } = {}

	local sunRays = Instance.new("SunRaysEffect")
	sunRays.Name = "AsuraTitleSunRays"
	sunRays.Intensity = 0.06
	sunRays.Spread = 0.6
	if camera then
		sunRays.Parent = camera
	end
	table.insert(effects, sunRays)

	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "AsuraTitleDOF"
	dof.FocusDistance = focusDistance
	dof.InFocusRadius = 180
	dof.FarIntensity = 0.25
	dof.NearIntensity = 0.12 -- the relics stand 10 and 19 studs out; heavier near blur smeared them
	if camera then
		dof.Parent = camera
	end
	table.insert(effects, dof)

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "AsuraTitleBloom"
	bloom.Intensity = 0.85
	bloom.Size = 24
	bloom.Threshold = 1.15
	if camera then
		bloom.Parent = camera
	end
	table.insert(effects, bloom)

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "AsuraTitleGrade"
	grade.TintColor = Color3.fromRGB(255, 244, 232)
	grade.Contrast = 0.08
	grade.Saturation = -0.05
	grade.Brightness = 0
	if camera then
		grade.Parent = camera
	end
	table.insert(effects, grade)

	return effects
end

function TitleScene.build(origin: CFrame?): Scene
	local ws = game:GetService("Workspace")
	local lighting = game:GetService("Lighting")
	local originCf = origin or DEFAULT_ORIGIN
	local rng = Random.new(20261203)

	local root = Instance.new("Folder")
	root.Name = "AsuraTitleScene"

	local groundFolder = Instance.new("Folder")
	groundFolder.Name = "Ground"
	groundFolder.Parent = root

	local toriiFolder = Instance.new("Folder")
	toriiFolder.Name = "Torii"
	toriiFolder.Parent = root

	local grassFolder = Instance.new("Folder")
	grassFolder.Name = "PampasGrass"
	grassFolder.Parent = root

	local leafFolder = Instance.new("Folder")
	leafFolder.Name = "AutumnLeaves"
	leafFolder.Parent = root

	local emitterFolder = Instance.new("Folder")
	emitterFolder.Name = "Emitters"
	emitterFolder.Parent = root

	local grass: { BasePart } = {}
	local rest: { CFrame } = {}
	local sway: { number } = {}

	-- Placing the torii at +ruleOfThirdsX lets Home look straight down -Z while the gate holds the right third.
	local toriiOffset = math.abs(TORII_Z) * RULE_OF_THIRDS_TAN
	buildGround(originCf, groundFolder)
	local focus = buildTorii(originCf, toriiOffset, toriiFolder)
	buildPampas(originCf, rng, toriiOffset, grassFolder, grass, rest, sway)
	buildAutumnLeaves(originCf, rng, leafFolder)
	buildFlowers(originCf, rng, toriiOffset, root, grass, rest, sway)
	local ribbons = buildRelics(originCf, root)
	buildEmitters(originCf, emitterFolder)

	local camPos = originCf.Position + originCf.UpVector * CAMERA_LIFT
	local camRight = originCf.RightVector
	local home = CFrame.lookAt(camPos, focus - camRight * toriiOffset, originCf.UpVector)

	local saved = applyLighting(lighting)
	root.Parent = ws
	local focusDistance = (focus - camPos).Magnitude
	local effects = buildPostEffects(ws.CurrentCamera, focusDistance)


	local scene: Scene = {
		Root = root,
		Home = home,
		Focus = focus,
		Grass = grass,
		Rest = rest,
		Sway = sway,
		Effects = effects,
		Ribbons = ribbons,
	}
	savedStates[scene] = saved
	-- The server's Sky, Atmosphere and Lighting values replicate in the first seconds. Left beside the title's until
	-- the next once-a-second refresh, they relit the field from a daylight sky: a cyan band along the far ground and a
	-- teal torii from about 5 s to 10 s (PLAYCHECK, ninth pass). They are parked or overridden as soon as they arrive.
	local pending = false
	local function reassert()
		if pending or savedStates[scene] == nil then return end
		pending = true
		task.defer(function()
			pending = false
			TitleScene.refresh(scene)
		end)
	end
	table.insert(saved.Watch, lighting.ChildAdded:Connect(function(child)
		if child:IsA("Sky") or child:IsA("Atmosphere") then reassert() end
	end))
	table.insert(saved.Watch, lighting.Changed:Connect(function(property)
		if LIGHTING_TARGET[property] ~= nil then reassert() end
	end))
	return scene
end

-- The loading screen builds the field before the server's own state has replicated. When the
-- server's Lighting or Atmosphere arrive, they become the values restored on destroy and the
-- title's are put back. TitleMotion calls this
-- about once a second while the field is up.
function TitleScene.refresh(scene: Scene)
	local saved = savedStates[scene]
	if not saved then
		return
	end
	local lighting = game:GetService("Lighting")
	for _, key in LIGHTING_KEYS do
		local current = (lighting :: any)[key]
		if current ~= LIGHTING_TARGET[key] then
			saved.Properties[key] = current;
			(lighting :: any)[key] = LIGHTING_TARGET[key]
		end
	end
	-- An Atmosphere or Sky that replicated after the title built its own is parked until destroy.
	for _, child in lighting:GetChildren() do
		if (child:IsA("Atmosphere") and child ~= saved.Atmosphere) or child:IsA("Sky") and child.Name ~= "AsuraTitleSky" then
			table.insert(saved.ParkedSkies, { Instance = child, Parent = child.Parent })
			child.Parent = nil
		end
	end
	local atmos = saved.Atmosphere
	if atmos and atmos.Parent and saved.AtmosphereProps then
		for _, key in ATMOSPHERE_KEYS do
			local current = (atmos :: any)[key]
			if current ~= ATMOSPHERE_TARGET[key] then
				saved.AtmosphereProps[key] = current;
				(atmos :: any)[key] = ATMOSPHERE_TARGET[key]
			end
		end
	end
end

function TitleScene.destroy(scene: Scene)
	if scene.Root then
		scene.Root:Destroy()
	end
	if scene.Effects then
		for _, effect in scene.Effects do
			effect:Destroy()
		end
		table.clear(scene.Effects)
	end

	local saved = savedStates[scene]
	if not saved then
		return
	end
	savedStates[scene] = nil
	for _, connection in saved.Watch do
		connection:Disconnect()
	end
	if saved.Sky then
		saved.Sky:Destroy()
	end

	local lighting = game:GetService("Lighting")
	for _, key in LIGHTING_KEYS do
		(lighting :: any)[key] = saved.Properties[key]
	end

	if saved.Atmosphere then
		if saved.CreatedAtmosphere then
			saved.Atmosphere:Destroy()
		elseif saved.AtmosphereProps then
			for _, key in ATMOSPHERE_KEYS do
				(saved.Atmosphere :: any)[key] = saved.AtmosphereProps[key]
			end
		end
	end

	for _, entry in saved.ParkedSkies do
		entry.Instance.Parent = entry.Parent
	end
end

return TitleScene
