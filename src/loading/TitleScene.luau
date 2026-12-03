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
}

local TitleScene = {}
TitleScene.SWAY_BUDGET = 900
-- The loading screen builds the field and starts its camera, then leaves them here running;
-- the title screen adopts them, so the player sees one continuous scene from first frame to menu.
TitleScene.Live = nil :: { Scene: Scene, Stop: () -> () }?

-- Turned 55 degrees so the low western sun rakes the field from front-left instead of the side.
-- High above the world: at y 2400 the overworld's own terrain showed through the haze.
local DEFAULT_ORIGIN = CFrame.new(0, 6000, -24000) * CFrame.Angles(0, math.rad(55), 0)
-- Eye height over the origin: just above the pampas tops, so the field reads as a sea, not a wall of stalks.
local CAMERA_LIFT = 7.5
local GROUND_Y = -4.5
local TORII_Z = -260
local STATIC_GRASS_CAP = 260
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
	SkyboxFt = "rbxassetid://78317443933015",
	SkyboxBk = "rbxassetid://112651544331543",
	SkyboxLf = "rbxassetid://75342364133466",
	SkyboxRt = "rbxassetid://70599935022218",
	SkyboxUp = "rbxassetid://101458391918376",
	SkyboxDn = "rbxassetid://126656678824260",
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
	className: "Part" | "WedgePart",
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

local function buildGround(origin: CFrame, parent: Instance)
	-- Kept at 2048 studs per horizontal axis (Roblox BasePart size limit) while reaching past the far ridge.
	local ground = makePart(
		"Part",
		"Plain",
		Vector3.new(2048, 4, 2048),
		origin * CFrame.new(0, GROUND_Y - 2, -900),
		Color3.fromRGB(96, 78, 52),
		Enum.Material.Grass,
		true
	)
	ground.Parent = parent
end

local function buildTorii(origin: CFrame, toriiX: number, parent: Instance): Vector3
	local moundTopY = GROUND_Y + 7.5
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

	-- Four broad wedges ease the rise into the plain without hard steps.
	local slopeSpecs = {
		{ name = "RiseFront", size = Vector3.new(44, 7.5, 42), cf = CFrame.new(0, 3.75, 35) * CFrame.Angles(0, math.pi, 0) },
		{ name = "RiseBack", size = Vector3.new(44, 7.5, 42), cf = CFrame.new(0, 3.75, -35) },
		{ name = "RiseLeft", size = Vector3.new(28, 7.5, 46), cf = CFrame.new(-45, 3.75, 0) * CFrame.Angles(0, math.rad(90), 0) },
		{ name = "RiseRight", size = Vector3.new(28, 7.5, 46), cf = CFrame.new(45, 3.75, 0) * CFrame.Angles(0, math.rad(-90), 0) },
	}
	for _, spec in slopeSpecs do
		local wedge = makePart("WedgePart", spec.name, spec.size, baseCf * spec.cf, moundColor, Enum.Material.Grass, true)
		wedge.Parent = parent
	end

	local toriiRoot = origin * CFrame.new(toriiX, moundTopY, TORII_Z) * CFrame.Angles(0, math.rad(-14), 0)
	local stone = Color3.fromRGB(74, 70, 64)
	local darkStone = Color3.fromRGB(58, 55, 51)
	local mossStone = Color3.fromRGB(62, 74, 56)

	local pillarHeight = 40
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

	-- Upturned kasagi eaves from angled WedgeParts.
	for _, side in { -1, 1 } do
		local flare = makePart(
			"WedgePart",
			if side < 0 then "ToriiKasagiTipLeft" else "ToriiKasagiTipRight",
			Vector3.new(4.6, 3.4, 10.5),
			toriiRoot
				* CFrame.new(side * 22.2, pillarHeight + 4.2, 0)
				* CFrame.Angles(0, math.rad(side * -90), 0)
				* CFrame.Angles(math.rad(-14), 0, 0),
			darkStone,
			Enum.Material.Slate,
			true
		)
		flare.Parent = parent
	end

	return (toriiRoot * CFrame.new(0, pillarHeight * 0.5, 0)).Position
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
		-- 5 swaying parts per clump: 3 stalks + plume body + translucent tip.
		if #grass + 5 > TitleScene.SWAY_BUDGET then
			return false
		end

		local clumpHeight = rng:NextNumber(minH, maxH)
		local yawBase = rng:NextNumber(0, math.pi * 2)
		local stalkTone = rng:NextNumber(0, 1)
		local stalkColor = Color3.fromRGB(92, 78, 46):Lerp(Color3.fromRGB(118, 98, 58), stalkTone)
		local plumeColor = Color3.fromRGB(205, 180, 128):Lerp(Color3.fromRGB(232, 214, 170), rng:NextNumber(0, 1))
		local tipColor = plumeColor:Lerp(Color3.fromRGB(242, 228, 192), 0.45)

		local heroTopLocal = Vector3.new(cx, GROUND_Y + clumpHeight, cz)
		local heroLeanX, heroLeanZ = 0, 0

		for i = 1, 3 do
			local h = clumpHeight * rng:NextNumber(0.82, 1.04)
			local thick = math.clamp(h * 0.028, 0.10, 0.28)
			local angle = yawBase + (i - 1) * (math.pi * 2 / 3) + rng:NextNumber(-0.35, 0.35)
			local spread = rng:NextNumber(0.15, 0.55)
			local sx = cx + math.cos(angle) * spread
			local sz = cz + math.sin(angle) * spread
			local tilt = math.rad(rng:NextNumber(3, 11))
			local tx = math.sin(angle) * tilt
			local tz = -math.cos(angle) * tilt

			-- Block parts keep length along Size.Y so UpVector matches TitleMotion's base pivot formula.
			local cf = origin * CFrame.new(sx, GROUND_Y, sz) * CFrame.Angles(tx, angle, tz) * CFrame.new(0, h * 0.5, 0)
			local stalk = makePart("Part", "Stalk", Vector3.new(thick, h, thick), cf, stalkColor, Enum.Material.SmoothPlastic, false)
			if not addSway(stalk, rng:NextNumber(0.4, 0.6)) then
				return false
			end
			if i == 1 then
				heroTopLocal = Vector3.new(sx, GROUND_Y + h * 0.72, sz)
				heroLeanX, heroLeanZ = tx, tz
			end
		end

		local plumeLen = math.clamp(clumpHeight * rng:NextNumber(0.42, 0.52), 1.0, 5.2)
		local plumeWide = math.clamp(clumpHeight * rng:NextNumber(0.06, 0.085), 0.3, 0.8)
		local plumeCf = origin
			* CFrame.new(heroTopLocal.X, heroTopLocal.Y, heroTopLocal.Z)
			* CFrame.Angles(heroLeanX * 0.8, yawBase, heroLeanZ * 0.8)
			* CFrame.new(0, plumeLen * 0.42, 0)

		local plume = makePart(
			"Part",
			"Plume",
			Vector3.new(plumeWide, plumeLen, plumeWide),
			plumeCf,
			plumeColor,
			Enum.Material.Fabric,
			false,
			0.06,
			Enum.PartType.Ball
		)
		if not addSway(plume, rng:NextNumber(0.9, 0.96)) then
			return false
		end

		local tipLen = plumeLen * 0.58
		local tipWide = plumeWide * 0.78
		local tipCf = plumeCf * CFrame.new(0, plumeLen * 0.34, 0)
		local tip = makePart(
			"Part",
			"PlumeTip",
			Vector3.new(tipWide, tipLen, tipWide),
			tipCf,
			tipColor,
			Enum.Material.Fabric,
			false,
			rng:NextNumber(0.15, 0.35),
			Enum.PartType.Ball
		)
		return addSway(tip, rng:NextNumber(0.95, 1.0))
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

local function buildStaticGrass(origin: CFrame, rng: Random, parent: Instance)
	local baseColor = Color3.fromRGB(84, 78, 46)
	local warmColor = Color3.fromRGB(96, 86, 48)
	local darkColor = Color3.fromRGB(70, 66, 38)

	for i = 1, math.min(240, STATIC_GRASS_CAP) do
		local z: number
		local h: number
		local w: number
		if i <= 150 then
			z = -rng:NextNumber(5, 55)
			h = rng:NextNumber(1.4, 3.2)
			w = rng:NextNumber(0.5, 1.2)
		else
			z = -rng:NextNumber(56, 230)
			h = rng:NextNumber(0.9, 2.2)
			w = rng:NextNumber(0.8, 1.8)
		end
		local x = rng:NextNumber(-(-z * 1.15), -z * 1.15)
		local tone = rng:NextNumber(0, 1)
		local color = if tone < 0.5 then darkColor:Lerp(baseColor, tone * 2) else baseColor:Lerp(warmColor, (tone - 0.5) * 2)
		local cf = origin
			* CFrame.new(x, GROUND_Y + h * 0.45, z)
			* CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-8, 8)))

		local blade = makePart("WedgePart", "GroundTuft", Vector3.new(w, h, rng:NextNumber(1.2, 2.6)), cf, color, Enum.Material.Grass, false)
		blade.Parent = parent
	end
end

local function buildFarTempleRidge(origin: CFrame, parent: Instance)
	local ridgeColor = Color3.fromRGB(74, 74, 82)
	local templeColor = Color3.fromRGB(88, 90, 98)
	local ridgeZ = -600

	local ridgeParts = {
		{ x = -220, y = 18, z = ridgeZ - 12, sx = 340, sy = 46, sz = 130, ry = 8 },
		{ x = -90, y = 26, z = ridgeZ, sx = 240, sy = 62, sz = 110, ry = -4 },
		{ x = 80, y = 14, z = ridgeZ - 24, sx = 320, sy = 38, sz = 120, ry = 175 },
		{ x = 310, y = 22, z = ridgeZ - 18, sx = 360, sy = 54, sz = 135, ry = -165 },
	}
	for idx, r in ridgeParts do
		local cf = origin * CFrame.new(r.x, GROUND_Y + r.y, r.z) * CFrame.Angles(0, math.rad(r.ry), 0)
		local mass = makePart("WedgePart", "FarRidge" .. idx, Vector3.new(r.sx, r.sy, r.sz), cf, ridgeColor, Enum.Material.Slate, false, 0.08)
		mass.Parent = parent
	end

	-- Hazy tiered temple perched left of centre to counterbalance the torii on the right third.
	local templeBase = origin * CFrame.new(-118, GROUND_Y + 52, ridgeZ + 6) * CFrame.Angles(0, math.rad(12), 0)
	local terrace = makePart("Part", "TempleTerrace", Vector3.new(44, 8, 30), templeBase * CFrame.new(0, 0, 0), templeColor, Enum.Material.Slate, false, 0.2)
	terrace.Parent = parent

	local tiers = {
		{ y = 9, w = 32, h = 11, d = 22, eaveW = 46, eaveH = 5.5, eaveD = 32 },
		{ y = 22, w = 22, h = 9, d = 16, eaveW = 34, eaveH = 5.0, eaveD = 24 },
		{ y = 33, w = 13, h = 7, d = 10, eaveW = 22, eaveH = 4.5, eaveD = 16 },
	}
	for idx, tier in tiers do
		local core = makePart("Part", "TempleTier" .. idx, Vector3.new(tier.w, tier.h, tier.d), templeBase * CFrame.new(0, tier.y, 0), templeColor, Enum.Material.Slate, false, 0.2)
		core.Parent = parent

		local roofY = tier.y + tier.h * 0.5 + tier.eaveH * 0.45
		local frontEave = makePart(
			"WedgePart",
			"TempleEaveF" .. idx,
			Vector3.new(tier.eaveW, tier.eaveH, tier.eaveD * 0.5),
			templeBase * CFrame.new(0, roofY, tier.eaveD * 0.25) * CFrame.Angles(0, math.pi, 0),
			templeColor,
			Enum.Material.Slate,
			false,
			0.2
		)
		frontEave.Parent = parent

		local backEave = makePart(
			"WedgePart",
			"TempleEaveB" .. idx,
			Vector3.new(tier.eaveW, tier.eaveH, tier.eaveD * 0.5),
			templeBase * CFrame.new(0, roofY, -tier.eaveD * 0.25),
			templeColor,
			Enum.Material.Slate,
			false,
			0.2
		)
		backEave.Parent = parent

		for _, side in { -1, 1 } do
			local wing = makePart(
				"WedgePart",
				"TempleFlare" .. idx .. (if side < 0 then "L" else "R"),
				Vector3.new(tier.eaveD * 0.6, tier.eaveH * 0.85, 7),
				templeBase * CFrame.new(side * (tier.eaveW * 0.5 + 2.4), roofY + 0.6, 0) * CFrame.Angles(0, math.rad(side * -90), 0),
				templeColor,
				Enum.Material.Slate,
				false,
				0.2
			)
			wing.Parent = parent
		end
	end

	local finial = makePart("Part", "TempleSpire", Vector3.new(1.8, 10, 1.8), templeBase * CFrame.new(0, 44, 0), templeColor, Enum.Material.Slate, false, 0.22)
	finial.Parent = parent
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

		local leaf = makePart("WedgePart", "AutumnLeaf" .. i, size, cf, color, Enum.Material.SmoothPlastic, false)
		leaf.Parent = parent
	end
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
	leaves.Rate = 3
	leaves.Speed = NumberRange.new(1.2, 2.4)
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
	leaves.Acceleration = driftDir * 2.4 + Vector3.new(0, -0.85, 0)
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

	-- Qwantani Sunset (Pure Sky) by Greg Zaal and Jarod Guest, Poly Haven, CC0. Rotated so its sun sits
	-- where Lighting's sun sets (assets/source/title_sky/SOURCES.md, tools/hdri_to_roblox_sky.py).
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
		Sky = sky,
	}
end

-- Three hazed ranges of peaks. Each peak is a prism of two WedgeParts whose crest runs away from the
-- camera, so its silhouette is a true peak rather than a flat-topped slab. Parts, not Terrain: the
-- game streams with Opportunistic stream-out, which strips client Terrain this far from the player.
local function buildPeaks(origin: CFrame, parent: Instance)
	local rng = Random.new(17)
	local function peak(x: number, z: number, width: number, height: number, length: number, color: Color3, material: Enum.Material)
		local base = origin * CFrame.new(x, GROUND_Y + height * 0.5 - 6, z) * CFrame.Angles(0, math.rad(90 + rng:NextNumber(-24, 24)), 0)
		local size = Vector3.new(length, height, width * 0.5)
		for _, cf in { base * CFrame.new(0, 0, -width * 0.25), base * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, -width * 0.25) } do
			makePart("WedgePart", "Peak", size, cf, color, material, false).Parent = parent
		end
	end
	for i = 1, 7 do
		peak(-900 + i * 230 + rng:NextNumber(-60, 60), -1150 - rng:NextNumber(0, 120), rng:NextNumber(260, 420), rng:NextNumber(50, 110), 160,
			Color3.fromRGB(74, 60, 44), Enum.Material.Grass)
	end
	for i = 1, 7 do
		peak(-1300 + i * 330 + rng:NextNumber(-80, 80), -1750 - rng:NextNumber(0, 160), rng:NextNumber(420, 640), rng:NextNumber(170, 330), 200,
			Color3.fromRGB(62, 60, 72), Enum.Material.Slate)
	end
	for i = 1, 6 do
		peak(-1800 + i * 520 + rng:NextNumber(-120, 120), -2700 - rng:NextNumber(0, 220), rng:NextNumber(700, 1000), rng:NextNumber(380, 640), 260,
			Color3.fromRGB(88, 92, 112), Enum.Material.Rock)
	end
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
	dof.NearIntensity = 0.35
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

	local backdropFolder = Instance.new("Folder")
	backdropFolder.Name = "Backdrop"
	backdropFolder.Parent = root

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
	buildStaticGrass(originCf, rng, grassFolder)
	buildFarTempleRidge(originCf, backdropFolder)
	buildPeaks(originCf, backdropFolder)
	buildAutumnLeaves(originCf, rng, leafFolder)
	buildEmitters(originCf, emitterFolder)

	local camPos = originCf.Position + originCf.UpVector * CAMERA_LIFT
	local camRight = originCf.RightVector
	local home = CFrame.lookAt(camPos, focus - camRight * toriiOffset, originCf.UpVector)

	local saved = applyLighting(lighting)
	root.Parent = ws
	for _, item in backdropFolder:GetChildren() do
		if string.sub(item.Name, 1, 8) == "FarRidge" then item:Destroy() end -- the peaks replace the boxy ridge
	end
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
	}
	savedStates[scene] = saved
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
