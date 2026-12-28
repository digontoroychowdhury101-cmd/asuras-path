--!strict
-- Shared authoring values. The server supplies the shrine baseline; each client blends its biome.
-- Boss fights use the arena biome's own combat treatment ("Combat:<Region>"), and the second
-- phase deepens it atmospherically ("Unbound:<Region>") without lowering the neutral fill floor.
local rgb = Color3.fromRGB
local Profiles = {}
local function profile(clock: number, ambient: Color3, outdoor: Color3, tint: Color3, mist: Color3,
	density: number, haze: number, exposure: number, rays: number, saturation: number): any
	return {
		Lighting = { ClockTime = clock, Ambient = ambient, OutdoorAmbient = outdoor, Brightness = 2,
			ExposureCompensation = exposure, EnvironmentDiffuseScale = 0.55, EnvironmentSpecularScale = 1,
			ColorShift_Top = tint, ColorShift_Bottom = rgb(16, 18, 25), ShadowSoftness = 0.24 },
		CB_Atmosphere = { Density = density, Haze = haze, Color = mist, Decay = ambient, Glare = 0.15, Offset = 0.1 },
		CB_ColorCorrection = { TintColor = tint, Saturation = saturation, Contrast = 0.2, Brightness = 0 },
		CB_SunRays = { Spread = 0.4, Intensity = rays },
		CB_Bloom = { Intensity = 0.15, Threshold = 2.2, Size = 24 },
	}
end
-- The Shrine at golden hour (lobby rebuild 2026-10-21): low sun in the west, warm haze over the sea of
-- clouds under the Sanctuary skybox, and enough neutral fill to read floors, faces and the pale statue.
-- Real aerial perspective separates the carved courtyard, the sacred terrace and the remote peaks.
-- Future / Realistic lighting is baked into default.project.json (the runtime cannot change it).
Profiles.Sanctuary = profile(17.4, rgb(60, 70, 92), rgb(105, 117, 139), rgb(255, 245, 226), rgb(250, 215, 185), 0.38, 2.2, -0.12, 0.12, 0.05)
Profiles.Sanctuary.Lighting.Brightness, Profiles.Sanctuary.Lighting.EnvironmentDiffuseScale = 2.2, 0.65
Profiles.Sanctuary.Lighting.ColorShift_Bottom = rgb(32, 40, 53)
Profiles.Sanctuary.CB_Atmosphere.Decay, Profiles.Sanctuary.CB_Atmosphere.Glare, Profiles.Sanctuary.CB_Atmosphere.Offset = rgb(120, 130, 165), 0.35, 0.2
Profiles.Sanctuary.CB_ColorCorrection.TintColor, Profiles.Sanctuary.CB_ColorCorrection.Contrast = rgb(255, 246, 236), 0.15
Profiles.Sanctuary.CB_SunRays.Spread = 0.45
Profiles.Sanctuary.CB_Bloom = { Intensity = 0.25, Threshold = 2.0, Size = 24 }
Profiles.DesecratedMonastery = profile(15, rgb(38, 43, 52), rgb(67, 73, 83), rgb(206, 220, 238), rgb(143, 155, 170), 0.4, 2.5, -0.22, 0.015, -0.45)
Profiles.BambooPass = profile(15.3, rgb(81, 87, 80), rgb(121, 128, 116), rgb(255, 246, 230), rgb(188, 193, 181), 0.31, 1.55, 0.02, 0.045, -0.26)
Profiles.BambooPass.Lighting.EnvironmentDiffuseScale = 0.65
Profiles.BambooPass.Lighting.ColorShift_Bottom = rgb(28, 35, 32)
Profiles.BambooPass.CB_ColorCorrection.TintColor = rgb(255, 246, 231)
Profiles.BambooPass.CB_ColorCorrection.Contrast = 0.08
-- Night stays night (ashen sky), but walking it needs crypt-level fill: at 27/47 fill, -0.3 exposure and
-- 3.8 haze the road, court and arena walls read near-black at character height (Studio F17).
Profiles.AshColosseum = profile(0.15, rgb(52, 45, 50), rgb(88, 76, 80), rgb(217, 191, 184), rgb(84, 74, 80), 0.42, 2.8, -0.12, 0, -0.4)
-- The Sunken Crypt (batch 19) reads by pale, cool fill and its lanterns instead of near-black mist.
Profiles.SanctuaryDepths = profile(0, rgb(48, 56, 64), rgb(74, 86, 94), rgb(186, 214, 224), rgb(72, 94, 102), 0.4, 2.6, -0.12, 0, -0.28)
Profiles.CelestialPagoda = profile(17.5, rgb(46, 34, 39), rgb(81, 61, 65), rgb(245, 208, 190), rgb(153, 111, 108), 0.4, 2.4, -0.08, 0.08, -0.22)
Profiles.SkyCitadel = profile(18.4, rgb(31, 38, 57), rgb(64, 75, 101), rgb(211, 219, 250), rgb(123, 139, 182), 0.38, 2.5, -0.1, 0.06, -0.26)
-- The overworld's five biomes (ticket 08 minimum; weather and time of day are ticket 11). Each is a distinct
-- daylight: Bellwood humid green-gold, Amberfall warm dry haze, Saltreach bright and dry, Frostmere cold
-- blue-white, Ashen Stair cool grey. Fill stays well above the combat floor; the mist thins with altitude.
-- Bellwood pilot (canon-world item 2, creator video 10 Dec; look card in captures/studio-look-card): blue-violet sky fill so shade
-- reads cool against the warm sun, a positive, gentler grade, softer shadows. Starting values from 02_world_look.md, tuned on the card.
-- The cool sits in OutdoorAmbient only: caves and interiors get Ambient alone, and a cool Ambient flooded the Underhall blue (11 Dec).
Profiles.Forest = profile(14.6, rgb(78, 92, 70), rgb(150, 165, 210), rgb(255, 244, 214), rgb(190, 200, 160), 0.34, 1.9, 0, 0.07, -0.08)
Profiles.Forest.Lighting.EnvironmentDiffuseScale, Profiles.Forest.Lighting.ShadowSoftness = 0.9, 0.4
Profiles.Forest.CB_ColorCorrection.Contrast, Profiles.Forest.CB_ColorCorrection.Brightness = 0.1, 0.02
Profiles.GoldenRavine = profile(16.2, rgb(96, 80, 62), rgb(150, 128, 100), rgb(255, 230, 190), rgb(224, 190, 140), 0.3, 2, 0.02, 0.1, 0)
-- Saltreach (win-123): a cool sky fill gives the spec's blue shadows and crisper shade under a hard noon sun; the old warm
-- fill was the highest of any biome and flattened the ground.
Profiles.AridBasin = profile(12.6, rgb(84, 88, 98), rgb(128, 134, 148), rgb(255, 248, 232), rgb(232, 222, 200), 0.18, 1.2, 0.08, 0.05, -0.1)
Profiles.AridBasin.Lighting.ShadowSoftness = 0.12
Profiles.AridBasin.Lighting.EnvironmentDiffuseScale = 0.65
Profiles.AridBasin.CB_ColorCorrection.Contrast = 0.24
Profiles.Snowfields = profile(11.8, rgb(86, 98, 118), rgb(150, 164, 186), rgb(235, 239, 246), rgb(220, 227, 237), 0.3, 1.6, 0.05, 0.04, -0.2)
Profiles.MountainAscent = profile(13.4, rgb(76, 80, 88), rgb(124, 130, 142), rgb(226, 230, 238), rgb(172, 178, 188), 0.34, 1.9, -0.02, 0.03, -0.3)
-- C3 fault F: the biome mist above swallowed everything past ~600 studs in a teal wash. Clear overworld air is now thin
-- (Density <= 0.06), neutral blue-grey (Color / Decay per biome, no green or teal cast) with a raised Offset so far ridges and the
-- summit temple (5,000-7,000 studs out) read as silhouettes. Weather states and dusk still add on top (applyWeather / applyTime).
-- Only the five overworld biomes change; the lobby and combat profiles keep their values.
local air: { [string]: { number } } = {
	-- density, haze, mist colour, decay colour
	Forest = { 0.05, 0.4, 0xB0BECC, 0x5C6A7A },
	GoldenRavine = { 0.05, 0.5, 0xC0C0C6, 0x6E6E76 },
	AridBasin = { 0.055, 0.5, 0xC8CCD0, 0x76787C }, -- a little more aerial perspective hides ground tiling past ~400 studs
	Snowfields = { 0.05, 0.4, 0xD5DBE5, 0x838892 },
	MountainAscent = { 0.04, 0.4, 0xB0B8C6, 0x626A7A },
}
for region, v in air do
	local a = (Profiles :: any)[region].CB_Atmosphere
	a.Density, a.Haze, a.Offset = v[1], v[2], 0.35
	a.Color, a.Decay = rgb(v[3] // 0x10000, (v[3] // 0x100) % 0x100, v[3] % 0x100), rgb(v[4] // 0x10000, (v[4] // 0x100) % 0x100, v[4] % 0x100)
end

-- Combat readability floor: every fight keeps this much neutral fill and this little mist, so
-- actors, weapons and the arena edge read at play distance without any attack effect active.
Profiles.Floor = table.freeze({ Ambient = 60, Outdoor = 95, Exposure = -0.1, Density = 0.34, Haze = 2.2 })
function Profiles.luminance(c: Color3): number
	return (0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B) * 255
end
-- Warm a colour toward blood red while keeping its luminance (phase two must not get darker).
local function crimson(c: Color3, amount: number): Color3
	local shifted = Color3.new(c.R * (1 + 0.6 * amount), c.G * (1 - 0.35 * amount), c.B * (1 - 0.3 * amount))
	local scale = Profiles.luminance(c) / math.max(Profiles.luminance(shifted), 1e-3)
	return Color3.new(math.min(shifted.R * scale, 1), math.min(shifted.G * scale, 1), math.min(shifted.B * scale, 1))
end
local function unbound(base: any): any
	local l, a, c = base.Lighting, base.CB_Atmosphere, base.CB_ColorCorrection
	local p = profile(l.ClockTime, crimson(l.Ambient, 0.5), crimson(l.OutdoorAmbient, 0.4), crimson(l.ColorShift_Top, 0.55),
		crimson(a.Color, 0.7), math.min(a.Density + 0.03, Profiles.Floor.Density), math.min(a.Haze + 0.3, Profiles.Floor.Haze),
		l.ExposureCompensation, 0, c.Saturation + 0.12)
	p.CB_ColorCorrection.Contrast = 0.24
	return p
end

-- Per-biome fight treatment: same palette family as the exploration profile, raised fill, thinner
-- mist. Fill/Brazier colour the arena lanterns (ArenaLighting); night arenas stay night.
local combat: { [string]: any } = {
	Sanctuary = profile(17.4, rgb(100, 104, 119), rgb(143, 150, 166), rgb(255, 225, 190), rgb(250, 215, 185), 0.32, 2, 0.02, 0.12, 0.05),
	DesecratedMonastery = profile(14.5, rgb(66, 72, 82), rgb(112, 118, 128), rgb(218, 226, 238), rgb(150, 160, 172), 0.3, 1.8, -0.05, 0.02, -0.3),
	BambooPass = profile(15.5, rgb(62, 76, 70), rgb(110, 126, 114), rgb(226, 238, 226), rgb(166, 186, 170), 0.28, 1.6, -0.02, 0.05, -0.15),
	AshColosseum = profile(0.15, rgb(80, 70, 72), rgb(122, 108, 108), rgb(232, 206, 198), rgb(92, 80, 84), 0.3, 1.8, 0, 0, -0.3),
	SanctuaryDepths = profile(0, rgb(66, 80, 90), rgb(100, 118, 128), rgb(196, 222, 230), rgb(64, 88, 96), 0.32, 2, -0.02, 0, -0.22),
	CelestialPagoda = profile(17.3, rgb(76, 62, 66), rgb(124, 104, 106), rgb(248, 220, 204), rgb(166, 128, 124), 0.3, 1.8, 0, 0.06, -0.12),
	SkyCitadel = profile(17.8, rgb(62, 70, 92), rgb(110, 120, 150), rgb(222, 228, 252), rgb(136, 150, 190), 0.28, 1.8, -0.02, 0.05, -0.15),
	Forest = profile(14.4, rgb(86, 100, 78), rgb(130, 146, 118), rgb(250, 240, 214), rgb(186, 198, 162), 0.28, 1.6, 0, 0.06, -0.05),
	GoldenRavine = profile(16, rgb(104, 88, 70), rgb(154, 132, 104), rgb(252, 230, 196), rgb(220, 188, 142), 0.26, 1.7, 0.02, 0.08, 0),
	AridBasin = profile(12.8, rgb(108, 102, 92), rgb(170, 160, 142), rgb(252, 246, 232), rgb(230, 220, 200), 0.2, 1.2, 0.06, 0.04, -0.08),
	Snowfields = profile(12, rgb(90, 102, 122), rgb(152, 166, 188), rgb(228, 233, 242), rgb(220, 225, 234), 0.26, 1.5, 0.04, 0.04, -0.15),
	MountainAscent = profile(13.6, rgb(80, 84, 92), rgb(128, 134, 146), rgb(224, 228, 238), rgb(172, 178, 188), 0.28, 1.6, 0, 0.03, -0.2),
}
combat.Sanctuary.CB_Atmosphere.Decay = rgb(120, 130, 165)
combat.Sanctuary.CB_Atmosphere.Offset, combat.Sanctuary.CB_Atmosphere.Glare = 0.2, 0.35
local arenas: { [string]: { Fill: Color3, Brazier: Color3 } } = {
	Sanctuary = { Fill = rgb(255, 236, 214), Brazier = rgb(255, 170, 96) },
	DesecratedMonastery = { Fill = rgb(214, 224, 240), Brazier = rgb(255, 161, 84) },
	BambooPass = { Fill = rgb(226, 240, 222), Brazier = rgb(255, 176, 104) },
	AshColosseum = { Fill = rgb(246, 226, 210), Brazier = rgb(255, 150, 76) },
	SanctuaryDepths = { Fill = rgb(206, 230, 240), Brazier = rgb(255, 168, 110) },
	CelestialPagoda = { Fill = rgb(255, 232, 214), Brazier = rgb(255, 160, 96) },
	SkyCitadel = { Fill = rgb(220, 228, 255), Brazier = rgb(255, 172, 112) },
	Forest = { Fill = rgb(236, 244, 222), Brazier = rgb(255, 176, 104) },
	GoldenRavine = { Fill = rgb(255, 240, 214), Brazier = rgb(255, 168, 96) },
	AridBasin = { Fill = rgb(250, 244, 228), Brazier = rgb(255, 172, 100) },
	Snowfields = { Fill = rgb(226, 238, 252), Brazier = rgb(255, 176, 112) },
	MountainAscent = { Fill = rgb(232, 236, 242), Brazier = rgb(255, 170, 104) },
}
Profiles.UnboundBrazier = rgb(255, 64, 72)
local byKey: { [string]: any } = {}
for region, values in combat do
	byKey["Combat:" .. region] = values
	byKey["Unbound:" .. region] = unbound(values)
end
-- Light B (orchestrator, 20 Dec, W49b cards): exposure 0.45 and mist and cloud at 70% lift a mid-grey card from 93/81 to
-- 113/101 (sun/camera face); the base exposure left the camera face under 90.
local wyrmStorm = profile(13.6, rgb(72, 82, 100), rgb(112, 124, 143), rgb(216, 230, 250),
	rgb(96, 109, 126), 0.27, 1.65, 0.45, 0, -0.23)
wyrmStorm.Lighting.Brightness = 1.18
wyrmStorm.Lighting.EnvironmentDiffuseScale = 0.65
wyrmStorm.Lighting.EnvironmentSpecularScale = 0.45
wyrmStorm.CB_Atmosphere.Offset, wyrmStorm.CB_Atmosphere.Glare = 0.32, 0
wyrmStorm.CB_ColorCorrection.Contrast = 0.12
wyrmStorm.CB_Bloom.Intensity = 0.08
byKey["Combat:AzureWyrm"] = wyrmStorm
-- The vault of Anselm's lake in its new look (LakeLook, off): drowned green shade under warm lanterns, from the colours Voss's chat found
-- for it on 24 Dec. No sun: every highlight and shadow comes from the lamps (LakeLight), so the shade itself may be darker than Floor.
-- `clear`: studs from the lens that stay free of mist, so the fighters are crisp and only the wall behind them sinks into it.
local function drowned(shade: Color3, mist: Color3, density: number, haze: number, exposure: number, clear: number): any
	local p = profile(12, shade, shade, rgb(240, 246, 242), mist, density, haze, exposure, 0, 0)
	p.CB_Atmosphere.StartDistance = clear
	p.Lighting.Brightness, p.Lighting.EnvironmentDiffuseScale, p.Lighting.ShadowSoftness = 0, 1, 0.35
	p.CB_Atmosphere.Decay, p.CB_Atmosphere.Offset, p.CB_Atmosphere.Glare = rgb(96, 84, 60), 0.3, 0
	p.CB_ColorCorrection.Contrast = 0.12
	p.CB_Bloom = { Intensity = 0.3, Threshold = 1.8, Size = 32 }
	return p
end
byKey["Lake:Walk"] = drowned(rgb(50, 64, 62), rgb(34, 48, 48), 0.24, 1.2, 0.2, 60)
-- Far air takes the colour of the sky picture times the mist's. The films that chose these had borrowed our six dark cave views (LakeLook.Faces);
-- the game still has the flat teal picture, about 2.7 times as bright there, so in its first stills (26 Dec 2026) all behind the fight was one pale
-- haze. The first form's mist is worked out for the teal picture: with it look 43 of film 1240 comes back. When Faces arrive it must be chosen again;
-- the red ones and settings 2 to 6 still are as in the films.
-- The temple stands 450 studs from the ring and must stay readable: at 0.26 it was (film 634), so the dark comes from the mist's colour.
-- shortcut: six settings stand side by side until one is chosen (LakeLook.key); then the other five go, here and in LakeLight.Sets.
for n, forms in {
	{ { rgb(62, 74, 70), rgb(127, 134, 114), 0.47, 0.12, 1.9 }, { rgb(92, 44, 42), rgb(190, 64, 52), 0.46, 0.15, 1.8 } }, -- thick air: the bench's choice, 26 Dec 2026
	{ { rgb(40, 50, 49), rgb(120, 142, 134), 0.34, 0 }, { rgb(86, 40, 40), rgb(104, 38, 34), 0.34, 0 } }, -- strong edge
	{ { rgb(40, 50, 60), rgb(122, 142, 158), 0.34, 0.05 }, { rgb(88, 40, 40), rgb(92, 34, 32), 0.33, 0 } }, -- cold moon
	{ { rgb(42, 50, 49), rgb(126, 144, 134), 0.33, 0 }, { rgb(74, 36, 36), rgb(96, 34, 28), 0.33, 0.05 } }, -- lantern and moon
	{ { rgb(38, 48, 48), rgb(84, 104, 98), 0.32, 0.1 }, { rgb(68, 40, 42), rgb(70, 26, 26), 0.32, 0.1 } }, -- deepest
	{ { rgb(46, 56, 54), rgb(152, 174, 164), 0.36, 0 }, { rgb(76, 38, 40), rgb(124, 58, 54), 0.36, 0 } }, -- thick air
} do
	for form, name in { "Lake:Fight#", "Lake:Unbound#" } do
		local v: any = forms[form]
		byKey[name .. n] = drowned(v[1], v[2], v[3], v[5] or 1, v[4], 45)
	end
end
Profiles.WyrmApex = table.freeze({
	Cover = 0.96, Density = 0.81, Cloud = rgb(70, 81, 97), WindGain = 1.7, -- light B: 70% of rgb(100, 116, 138)
	Sea = rgb(181, 197, 218), Lightning = rgb(176, 180, 188), LightningCore = rgb(242, 245, 250), -- white-hot core, iron-grey arcs, never blue (BOSS_SHEETS 6)
	Hush = 0.2, -- stops of exposure lost while his weather hangs still: a grey card's camera face goes from 101 to about 93 (from the two
	-- card readings of light B; not measured itself), and the limit is 90
})
-- Far arenas (Overworld.Courts[..].Look, AsuraFarArenas): one night sea of ice, the same light in the fight and out of it, so
-- walking in changes nothing. As bright as any fight (Profiles.Floor) and as misty as the floor allows: the plate has
-- an edge with nothing beyond it, which must not show. Phase two turns it crimson like every other.
local frostSea = profile(0.4, rgb(84, 98, 124), rgb(122, 138, 168), rgb(214, 226, 248), rgb(128, 146, 176), 0.34, 2.2, 0.05, 0, -0.2)
frostSea.CB_ColorCorrection.Contrast = 0.14
byKey["Far:FrostSea"], byKey["Unbound:FrostSea"] = frostSea, unbound(frostSea)
function Profiles.far(look: string, encounter: boolean, phase: number): string
	return (if encounter and phase >= 2 then "Unbound:" else "Far:") .. look
end
-- `p` with its light sunk by `share` (0..1). Only the exposure moves, so everything keeps its contrast to everything else.
function Profiles.hushed(p: any, share: number): any
	if share <= 0 then return p end
	local out = table.clone(p)
	out.Lighting = table.clone(p.Lighting)
	out.Lighting.ExposureCompensation -= Profiles.WyrmApex.Hush * share
	return out
end
Profiles.Biomes = table.freeze(table.clone(combat))

function Profiles.get(key: string): any
	return byKey[key] or (Profiles :: any)[key]
end
function Profiles.arena(region: string?): { Fill: Color3, Brazier: Color3 }
	return arenas[region or ""] or arenas.Sanctuary
end
-- `arena` is the boss arena's region; the fight's look follows the arena, not the camera's spot.
function Profiles.resolve(region: string?, encounter: boolean, phase: number, arena: string?): string
	if encounter then
		local biome = arena or region
		local id = if biome and combat[biome] then biome else "Sanctuary"
		return (if phase >= 2 then "Unbound:" else "Combat:") .. id
	end
	return if region and type((Profiles :: any)[region]) == "table" and combat[region] then region else "Sanctuary"
end
function Profiles.isUnbound(key: string): boolean
	return string.sub(key, 1, 8) == "Unbound:"
end
-- The ashen night skybox: the Colosseum itself and every second phase.
function Profiles.nightSky(key: string): boolean
	return Profiles.isUnbound(key) or key == "AshColosseum" or key == "Combat:AshColosseum" or string.sub(key, 1, 4) == "Far:"
end
-- Which skybox a profile uses: the ashen night set, the Shrine's golden hour, or the place default.
function Profiles.skyFor(key: string): string?
	if Profiles.nightSky(key) then return "Night" end
	if key == "Sanctuary" or key == "Combat:Sanctuary" then return "Sunset" end
	return nil
end
-- Drifting ash belongs to the Colosseum only (it competes with telegraphs elsewhere).
function Profiles.ashFall(key: string): boolean
	return key == "AshColosseum" or key == "Combat:AshColosseum" or key == "Unbound:AshColosseum"
end
function Profiles.acoustics(region: string, position: Vector3): string
	if region == "SanctuaryDepths" or region == "AshColosseum" then return "Cloister" end
	-- Amberfall's chasm: the sheltered floor and ledges below the rims (rims about Y 290) ring like a ravine.
	if region == "GoldenRavine" and position.Y < 285 and position.X > -6200 and position.X < -5780 and position.Z < -1550 and position.Z > -3950 then
		return "Ravine"
	end
	if region == "DesecratedMonastery" then
		if position.Z < -940 and position.Z > -985 then return "Ravine" end
		if position.Z < -990 or (position.Z < -870 and position.Z > -940) then return "Cloister" end
	end
	return "Open"
end

-------------------------------------------------------------------------------------------------
-- Overworld composition (ticket 11). Pure: no engine services, no requires. The client weather
-- controller supplies region weights (Overworld.blendAt), the world time and the flags; the single Lighting
-- owner (EnvironmentController) applies the result. Priority: boss > shelter > weather > time > biome.
-- Glare ceilings and the fill floors are enforced last, so no combination can blind or black out a player.
-------------------------------------------------------------------------------------------------

-- DayLength is real seconds per 24 world hours; the server publishes the epoch, clients derive the hour.
Profiles.Clock = table.freeze({ DayLength = 1800, StartHour = 14.5, SlotLength = 300, Ramp = 0.2 })
-- Exploration never reads darker than this (luminance 0..255), even at midnight in rain; fights use Floor.
Profiles.Night = table.freeze({ Ambient = 44, Outdoor = 72 })
-- Sunrise/sunset strength at full dusk factor: fill and sun brightness cut, exposure drop, extra fog density and haze.
-- win-80: no dusk exposure cut (Exposure 0): with the moonlight blend the sunset hour under the canopy was the darkest moment of the day.
Profiles.Horizon = table.freeze({ Fill = 0.2, Sun = 0.3, Exposure = 0, Density = 0.07, Haze = 0.8 })
-- Golden hour (2B, sun low and up): warm back-rim share and lift of the outdoor fill, sun-ray target and spread.
Profiles.Golden = table.freeze({ Rim = 0.5, Lift = 0.06, Rays = 0.12, Spread = 0.6, Warm = rgb(255, 180, 120) })
-- Moonlight (win-80): at full night the fill blends to these and exposure rises by Exposure, so the overworld reads as blue moonlight
-- (path, trunks, silhouettes) instead of the old ~48/255 black under the canopy. Still dimmer than day; the sun is gone.
-- win-86: the creator still found night "just too dark"; fill ~100 and +0.42 exposure read the ground. The sky fill (~125)
-- stays under the dimmest noon sky fill (Ashen Stair ~129), so night never out-shines day.
Profiles.Moon = table.freeze({ Ambient = rgb(84, 100, 142), Outdoor = rgb(106, 126, 170), Exposure = 0.42, Top = rgb(150, 175, 235) })
Profiles.Glare = table.freeze({ Bloom = 0.35, Threshold = 1.8, Rays = 0.12, Atmosphere = 0.4, Brightness = 2.4 })

-- Density/Haze add to the biome, Rays/Fill/Wind multiply, Sat adds, Tint lerps by Amount (all scaled by the state's weight).
local weather: { [string]: any } = {
	Clear = { Density = 0, Haze = 0, Rays = 1, Fill = 1, Sat = 0, Wind = 1, Tint = rgb(255, 255, 255), Amount = 0 },
	Overcast = { Density = 0.06, Haze = 0.5, Rays = 0.2, Fill = 0.94, Sat = -0.1, Wind = 1.1, Tint = rgb(205, 212, 222), Amount = 0.35 },
	Rain = { Density = 0.14, Haze = 1, Rays = 0, Fill = 0.9, Sat = -0.18, Wind = 1.5, Tint = rgb(190, 200, 214), Amount = 0.5, Precip = "Rain" },
	Snow = { Density = 0.18, Haze = 1.1, Rays = 0.1, Fill = 1, Sat = -0.25, Wind = 0.8, Tint = rgb(226, 234, 248), Amount = 0.4, Precip = "Snow" },
	Dust = { Density = 0.1, Haze = 1.5, Rays = 0.35, Fill = 0.95, Sat = -0.1, Wind = 1.8, Tint = rgb(236, 208, 164), Amount = 0.45, Precip = "Dust" },
	-- Gloam (8 Dec; creator's brief section 11): Amberfall's cooler alternate look. A still, sunless spell when the gorge's distance turns
	-- cyan-blue (Mist, Decay) and its shadows cold blue (Shadow), while the grade tint stays pale so paths, foes and hit tells keep their
	-- colour. No precipitation and no particles of its own; the only magic is lavender light at the ravine's holy sites (Profiles.Gloam).
	Gloam = { Density = 0.03, Haze = 0.7, Rays = 0.3, Fill = 0.95, Sat = -0.04, Wind = 0.6, Tint = rgb(196, 222, 238), Amount = 0.4,
		Mist = rgb(112, 170, 214), Decay = rgb(74, 108, 150), Shadow = rgb(30, 48, 78) },
	Storm = { Density = 0.16, Haze = 1.1, Rays = 0, Fill = 0.78, Sat = -0.22, Wind = 1.9, Tint = rgb(172, 184, 204), Amount = 0.55, Precip = "Rain" },
	Fog = { Density = 0.3, Haze = 1.4, Rays = 0, Fill = 1, Sat = -0.2, Wind = 0.4, Tint = rgb(206, 212, 216), Amount = 0.45 },
}
-- Storm and Fog fall only with Profiles.Living on. The dice step 0.133 of the way round this list each slot, so its order is the
-- weather's story: clear, overcast, rain, storm (or snow), fog, clear, one round in about 38 minutes.
Profiles.WeatherStates = table.freeze({ "Clear", "Overcast", "Rain", "Storm", "Snow", "Dust", "Gloam", "Fog" })
-- Lavender light at Amberfall's holy sites while Gloam holds (OverworldAmbience, by ambience().Lavender). Sites are altar or node ids.
Profiles.Gloam = table.freeze({ Color = rgb(184, 156, 240), Range = 36, Brightness = 1.3, Lift = 8,
	Sites = table.freeze({ "Altar_RavineOverlook", "G5_MonasteryRim", "G3_Grotto" }) })
Profiles.Weather = weather
-- Odds per slot. Bellwood is the humid windward side; Amberfall and the Saltreach sit in the rain shadow (no rain).
-- What each state adds to the cloud deck (Profiles.clouds): cover, density, colour.
local deckWeather: { [string]: any } = {
	Clear = { 0, 0, rgb(255, 255, 255) }, Overcast = { 0.12, 0.15, rgb(206, 211, 220) }, Rain = { 0.18, 0.3, rgb(150, 156, 168) },
	Snow = { 0.14, 0.2, rgb(214, 220, 232) }, Dust = { -0.08, -0.1, rgb(240, 216, 182) }, Gloam = { 0.06, 0.08, rgb(170, 196, 224) },
	Storm = { 0.24, 0.42, rgb(104, 110, 124) }, Fog = { 0.1, 0.1, rgb(212, 216, 220) },
}
local climate: { [string]: { [string]: number } } = {
	Forest = { Clear = 0.4, Overcast = 0.25, Rain = 0.35 },
	GoldenRavine = { Clear = 0.5, Overcast = 0.2, Dust = 0.15, Gloam = 0.15 }, -- Gloam: the cool alternate look, Amberfall only
	AridBasin = { Clear = 0.6, Overcast = 0.05, Dust = 0.35 },
	Snowfields = { Clear = 0.3, Overcast = 0.2, Snow = 0.5 },
	MountainAscent = { Clear = 0.3, Overcast = 0.3, Snow = 0.4 },
}
Profiles.Climate = climate

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Weather that comes, stays and leaves (creator, 24 Dec 2026; evidence/cloud-gpu/WEATHER_PLAN.md). One switch, off: the old one-minute
-- blend and the old climate then hold exactly. Windows are seconds after a slot begins: clouds and wind first, then the light, then the
-- drops; leaving, the drops stop first and the clouds open last. All of it follows from the shared clock, so a late joiner is in step.
Profiles.Living = {
	Enabled = false,
	Close = { 0, 40 }, Open = { 35, 90 }, Light = { 20, 65 }, Start = { 45, 90 }, Stop = { 0, 35 },
	Wet = { 45, 105 }, Dry = { 35, 215 }, -- the ground: soaked a minute after the first drops, dry three minutes after the last (inside one slot)
	Fall = { Rain = 0.6, Storm = 1, Snow = 1, Dust = 1 } :: { [string]: number }, -- share of WeatherController's full rate
	FogSight = 0.4, -- share of an ordinary foe's sight that full fog takes (Combat, 24 Dec); hearing, bosses and a fight already begun keep theirs
	Ease = 1 / 8, -- the most a share may move per second for one player (a border at a sprint, a teleport)
	Strike = { From = 60, Every = 26, Within = 14 }, -- one strike per Every seconds, somewhere in the first Within: 12 to 40 s apart
	Climate = {
		Forest = { Clear = 0.34, Overcast = 0.18, Rain = 0.2, Storm = 0.16, Fog = 0.12 },
		Snowfields = { Clear = 0.28, Overcast = 0.18, Snow = 0.42, Fog = 0.12 },
		MountainAscent = { Clear = 0.24, Overcast = 0.24, Storm = 0.14, Snow = 0.26, Fog = 0.12 }, -- Skarn's mountain: the most storms with the least rain
	} :: { [string]: { [string]: number } },
}
local Living = Profiles.Living

-- Added on top of the deep wood along a sunken lane (compose input.Lane). The 16 Dec take sank trunks and ferns to near-black at
-- noon: the lane lifts the shade fill and exposure, and its haze is pale, so the second and third rows of trunks fade lighter than the first.
Profiles.LaneMist = table.freeze({ Density = 0.08, Haze = 0.6, Color = rgb(190, 200, 190), Decay = rgb(150, 164, 152),
	OutdoorAmbient = rgb(150, 168, 150), Exposure = 0.2, Saturation = -0.08, Tint = rgb(222, 234, 236) }) -- cooler, damper grade (16 Dec: slopes read warm lawn)
Profiles.DeepWood = {
	CB_Atmosphere = { Density = 0.42, Haze = 1.6, Color = rgb(160, 168, 172), Decay = rgb(84, 94, 98) },
	-- The dim comes from the mist and softer sun, not from the fill: at 96/108/104 fill, 0.6 sky light, -0.25 exposure and +0.18
	-- contrast whole trees crushed to flat black (stills, 12 Dec); the reference keeps shade a lit grey-green with bark readable.
	Lighting = { BrightnessReduction = 0.18, ExposureCompensation = -0.05, ShadowSoftness = 0.8,
		OutdoorAmbient = rgb(132, 148, 134), EnvironmentDiffuseScale = 0.9,
		ColorShift_Top = rgb(220, 228, 210), ColorShift_Bottom = rgb(58, 70, 60) },
	CB_ColorCorrection = { Saturation = -0.15, Contrast = 0.02, Brightness = 0.01, TintColor = rgb(232, 240, 230) },
	CB_SunRays = { Intensity = 0.12, Spread = 0.6 },
}

-- Glade-relative coordinates keep the composer independent of the world layout.
function Profiles.canopyWeight(x: number, z: number, forestWeight: number, basinWeight: number): number
	return forestWeight * smooth((math.sqrt(x * x + z * z) - 110) / 120) * (1 - basinWeight)
end

function Profiles.wyrmApexWeight(position: Vector3, center: Vector3): number
	local dx, dz = position.X - center.X, position.Z - center.Z
	local distance = math.sqrt(dx * dx + dz * dz)
	return smooth((700 - distance) / 350) * smooth((position.Y - 1100) / 420)
end
-- Hester's court, where the stars come back for whoever has laid her to rest (WeatherController): whole inside the ring of ribs,
-- gone 340 studs out and well below the shelf.
function Profiles.starWeight(position: Vector3, center: Vector3): number
	local dx, dz = position.X - center.X, position.Z - center.Z
	return smooth((340 - math.sqrt(dx * dx + dz * dz)) / 180) * smooth((position.Y - center.Y + 120) / 80)
end
local function lum(c: Color3): number
	return Profiles.luminance(c)
end
local function scaled(c: Color3, k: number): Color3
	return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
end
-- Raise a colour to at least `floor` luminance (never darkens it).
local function lift(c: Color3, floor: number): Color3
	local l = lum(c)
	if l >= floor then return c end
	if l < 1 then return Color3.new(floor / 255, floor / 255, floor / 255) end
	return scaled(c, floor / l)
end

-- Integer hash (exact in doubles) so every client and the server roll the same weather for a slot.
local function roll(region: string, slot: number): string
	local seed = 0
	for i = 1, #region do seed = (seed * 31 + string.byte(region, i)) % 1000003 end
	local x = (slot * 73856093 + seed * 19349663) % 2147483647
	x = (x * 48271) % 2147483647
	local r, odds, acc = x / 2147483647, (if Living.Enabled then Living.Climate[region] else nil) or climate[region], 0
	for _, state in Profiles.WeatherStates do
		acc += if odds then odds[state] or 0 else 0
		if r <= acc then return state end
	end
	return "Clear"
end

function Profiles.hourAt(t: number): number
	return (Profiles.Clock.StartHour + math.max(t, 0) / Profiles.Clock.DayLength * 24) % 24
end

-- State weights for one region at world time t (sums to 1): the previous slot's state fades into this slot's.
function Profiles.weatherMix(region: string, t: number): { [string]: number }
	local length = Profiles.Clock.SlotLength
	local slot = math.floor(math.max(t, 0) / length)
	local s = smooth((math.max(t, 0) / length - slot) / Profiles.Clock.Ramp)
	local mix: { [string]: number } = {}
	local now, before = roll(region, slot), roll(region, math.max(slot - 1, 0))
	mix[now] = s
	mix[before] = (mix[before] or 0) + (1 - s)
	return mix
end

-- The same across a margin: region weights (Overworld.blendAt) times each region's mix.
function Profiles.weatherBlend(weights: { [string]: number }, t: number): { [string]: number }
	local mix: { [string]: number } = {}
	for region, w in weights do
		for state, share in Profiles.weatherMix(region, t) do
			mix[state] = (mix[state] or 0) + w * share
		end
	end
	return mix
end

-- The living weather: this slot's state, the one before it and the seconds since the change.
local function change(region: string, t: number): (string, string, number)
	local length = Profiles.Clock.SlotLength
	local slot = math.floor(math.max(t, 0) / length)
	return roll(region, slot), roll(region, math.max(slot - 1, 0)), math.max(t, 0) - slot * length
end
local function window(u: number, w: { number }): number
	return smooth((u - w[1]) / (w[2] - w[1]))
end
local function living(region: string, t: number): { Sky: { [string]: number }, Light: { [string]: number }, Fall: { [string]: number }, Wet: number }
	local now, before, u = change(region, t)
	local function mix(s: number): { [string]: number }
		local out = { [now] = s }
		out[before] = (out[before] or 0) + (1 - s)
		return out
	end
	local closing = deckWeather[now][1] >= deckWeather[before][1]
	local fall: { [string]: number } = {}
	for _, state in { before, now } do
		local kind = weather[state].Precip
		if kind and not fall[kind] then
			local from = if weather[before].Precip == kind then Living.Fall[before] else 0
			local to = if weather[now].Precip == kind then Living.Fall[now] else 0
			fall[kind] = from + (to - from) * window(u, if to >= from then Living.Start else Living.Stop)
		end
	end
	local wetNow, wetBefore = weather[now].Precip == "Rain", weather[before].Precip == "Rain"
	local wet = if wetNow then (if wetBefore then 1 else window(u, Living.Wet)) elseif wetBefore then 1 - window(u, Living.Dry) else 0
	return { Sky = mix(window(u, if closing then Living.Close else Living.Open)), Light = mix(window(u, Living.Light)), Fall = fall, Wet = wet }
end

-- What the weather is at a place (region weights from Overworld.blendAt): state shares for the sky and for the light, 0..1 of each kind
-- falling, and how wet the ground is. nil while the switch is off.
function Profiles.weatherAt(weights: { [string]: number }, t: number): any?
	if not Living.Enabled then return nil end
	local out: any = { Sky = {}, Light = {}, Fall = {}, Wet = 0 }
	for region, w in weights do
		local at = living(region, t)
		for _, part in { "Sky", "Light", "Fall" } do
			for key, share in (at :: any)[part] do out[part][key] = (out[part][key] or 0) + w * share end
		end
		out.Wet += w * at.Wet
	end
	return out
end

-- One player's weather, moved from what they saw toward what is, by `step` at most in its fastest share: nothing jumps at a border or after
-- a teleport, and shares that sum to 1 still do.
function Profiles.toward(seen: any?, is: any, step: number): any
	if not seen then return is end
	local out: any = { Wet = seen.Wet + math.clamp(is.Wet - seen.Wet, -step, step) }
	for _, part in { "Sky", "Light", "Fall" } do
		local keys: { [string]: boolean }, far = {}, 0
		for _, side in { seen[part], is[part] } do
			for key in side do keys[key] = true end
		end
		for key in keys do far = math.max(far, math.abs((is[part][key] or 0) - (seen[part][key] or 0))) end
		local k = if far > step then step / far else 1
		out[part] = {}
		for key in keys do
			local a, b = seen[part][key] or 0, is[part][key] or 0
			local v = if k == 1 then b else a + (b - a) * k
			if v > 1e-4 then out[part][key] = v end
		end
	end
	return out
end

-- The storm's strikes over `region` in (from, to], the same for every player: the world time of each and its place as 0..1 across and along
-- the region's box.
function Profiles.strikes(region: string, from: number, to: number): { { Time: number, U: number, V: number } }
	local out = {}
	if not Living.Enabled then return out end
	local S = Living.Strike
	local function dice(cell: number, salt: number): number -- squared twice, or two salts would only ever differ by a constant
		local prime = 67108859
		local h = (cell * 8 + salt) * 48271 % prime
		h = (h * h + cell + salt * 16807) % prime
		return h * h % prime / prime
	end
	for cell = math.max(math.floor(from / S.Every), 0), math.floor(to / S.Every) do
		local at = (cell + dice(cell, 1) * S.Within / S.Every) * S.Every
		if at > from and at <= to then
			local now, before, u = change(region, at)
			if now == "Storm" and (before == "Storm" or u >= S.From) then
				table.insert(out, { Time = at, U = dice(cell, 2), V = dice(cell, 3) })
			end
		end
	end
	return out
end

-- Weighted average of whole profiles (every profile() has the same shape; numbers and colours only).
local function average(entries: { { P: any, W: number } }): any
	local out: any = {}
	for name, values in entries[1].P do
		local group: any = {}
		for prop, v in values do
			if type(v) == "number" then
				local sum = 0
				for _, e in entries do sum += e.W * e.P[name][prop] end
				group[prop] = sum
			else
				local r, g, b = 0, 0, 0
				for _, e in entries do
					local c = e.P[name][prop]
					r += e.W * c.R; g += e.W * c.G; b += e.W * c.B
				end
				group[prop] = Color3.new(r, g, b)
			end
		end
		out[name] = group
	end
	return out
end

-- Real sun position, dimmer cool night, warm horizon light at dawn and dusk. Returns the daylight factor.
local function applyTime(p: any, hour: number): number
	local s = math.sin(math.pi * 2 * (hour - 6) / 24)
	local d = smooth((s + 0.3) / 0.6)
	local dusk = math.clamp(1 - math.abs(s) / 0.3, 0, 1)
	local l, a, c, r = p.Lighting, p.CB_Atmosphere, p.CB_ColorCorrection, p.CB_SunRays
	local function night(col: Color3): Color3
		return Color3.new(col.R * 0.5, col.G * 0.58, col.B * 0.8):Lerp(col, d)
	end
	l.ClockTime = hour
	-- Horizon hours (dusk peaks at sunrise/sunset, continuous in the sun height so nothing snaps): low warm sun, less
	-- fill and brightness, sharper long shadows, coloured thicker air. guard() still applies the fill floors and glare caps.
	local H = Profiles.Horizon
	local dim = 1 - H.Fill * dusk
	l.Ambient, l.OutdoorAmbient = scaled(night(l.Ambient), dim), scaled(night(l.OutdoorAmbient), dim)
	l.Brightness *= (0.65 + 0.35 * d) * (1 - H.Sun * dusk)
	l.ExposureCompensation += 0.1 * (1 - d) - H.Exposure * dusk
	l.ShadowSoftness *= 1 - 0.4 * dusk
	-- Moonlight follows the sun height: half at sunset, full once the sun is ~9 deg down, almost none at early dawn.
	local M, moon = Profiles.Moon, smooth((0.15 - s) / 0.3)
	l.Ambient, l.OutdoorAmbient = l.Ambient:Lerp(M.Ambient, moon), l.OutdoorAmbient:Lerp(M.Outdoor, moon)
	l.ExposureCompensation += M.Exposure * moon
	l.ColorShift_Top = l.ColorShift_Top:Lerp(M.Top, moon):Lerp(rgb(255, 176, 120), 0.65 * dusk)
	a.Density += 0.05 * (1 - d) + H.Density * dusk
	a.Haze += H.Haze * dusk
	a.Color = a.Color:Lerp(rgb(60, 72, 110), 0.5 * (1 - d)):Lerp(rgb(255, 178, 128), 0.55 * dusk)
	a.Decay = a.Decay:Lerp(rgb(255, 130, 84), 0.45 * dusk)
	c.TintColor = c.TintColor:Lerp(rgb(190, 205, 240), 0.5 * (1 - d)):Lerp(rgb(255, 214, 182), 0.25 * dusk)
	r.Intensity *= d * (1 + 0.6 * dusk)
	-- Golden hour (2B): looking into the low sun the understory went muddy (cool, dim fill). While the sun is low and still
	-- up, warm the outdoor fill toward a back-rim colour at the same luminance, lift it slightly, and ramp wider rays; 0 after sunset.
	local Gd = Profiles.Golden
	local golden = smooth(dusk / 0.6) * smooth(s / 0.08)
	local o = l.OutdoorAmbient
	local rim = scaled(Gd.Warm, lum(o) / lum(Gd.Warm))
	l.OutdoorAmbient = scaled(o:Lerp(rim, Gd.Rim * golden), 1 + Gd.Lift * golden)
	r.Spread += (Gd.Spread - r.Spread) * golden
	r.Intensity += (Gd.Rays * d - r.Intensity) * golden
	return d
end

-- Mix is already region-blended and sums to 1. Returns the precipitation shares and the wind gain.
local function applyWeather(p: any, mix: { [string]: number }, comfort: boolean): ({ [string]: number }, number)
	local l, a, c, r = p.Lighting, p.CB_Atmosphere, p.CB_ColorCorrection, p.CB_SunRays
	local precip: { [string]: number } = {}
	local gain = 0
	for _, state in Profiles.WeatherStates do
		local w = mix[state] or 0
		if w > 0 then
			local m = weather[state]
			a.Density += m.Density * w
			a.Haze += m.Haze * w
			r.Intensity *= 1 - w + m.Rays * w
			l.Ambient, l.OutdoorAmbient = scaled(l.Ambient, 1 - w + m.Fill * w), scaled(l.OutdoorAmbient, 1 - w + m.Fill * w)
			c.Saturation += m.Sat * w
			if m.Amount > 0 then
				l.ColorShift_Top = l.ColorShift_Top:Lerp(m.Tint, m.Amount * w)
				c.TintColor = c.TintColor:Lerp(m.Tint, m.Amount * w)
				a.Color = a.Color:Lerp(m.Tint, m.Amount * w)
			end
			-- the hue only: the air keeps the hour's brightness, so a Gloam night stays night
			if m.Mist then a.Color = a.Color:Lerp(scaled(m.Mist, lum(a.Color) / lum(m.Mist)), w) end
			if m.Decay then a.Decay = a.Decay:Lerp(m.Decay, w) end
			if m.Shadow then l.ColorShift_Bottom = l.ColorShift_Bottom:Lerp(m.Shadow, w) end
			gain += m.Wind * w
			if m.Precip then precip[m.Precip] = (precip[m.Precip] or 0) + w * (if comfort then 0.35 else 1) end
		end
	end
	return precip, if gain > 0 then gain else 1
end

local function guard(p: any, comfort: boolean)
	local G = Profiles.Glare
	local l, a, r, b = p.Lighting, p.CB_Atmosphere, p.CB_SunRays, p.CB_Bloom
	l.Ambient, l.OutdoorAmbient = lift(l.Ambient, Profiles.Night.Ambient), lift(l.OutdoorAmbient, Profiles.Night.Outdoor)
	l.Brightness = math.min(l.Brightness, G.Brightness)
	r.Intensity = math.min(r.Intensity * (if comfort then 0.5 else 1), G.Rays)
	b.Intensity = math.min(b.Intensity * (if comfort then 0.6 else 1), G.Bloom)
	b.Threshold = math.max(b.Threshold, G.Threshold)
	a.Glare = math.min(a.Glare, G.Atmosphere)
end

-- The hour of a sky that folds down to midnight by `stars` (0..1), the short way round the dial.
local function folded(time: number, stars: number): number
	local hour = Profiles.hourAt(time)
	return if stars > 0 then (hour + ((12 - hour) % 24 - 12) * stars) % 24 else hour
end
-- input: { Weights = Overworld.blendAt(...) or nil outside the overworld, Time = world seconds, Mix = weather mix,
--          Sky and Fall = weatherAt's (living weather only), Sheltered, Comfort, Vesperhold, Basin, Canopy, Lane, Cavern, WyrmApex, Stars (0..1 weights), Boss = { Phase, Arena } }.
-- Returns the Lighting-child profile (nil = not the open overworld: lobby and domain keep their own path) and
-- { Hour, Daylight, Precip = { Rain/Snow/Dust = 0..1 }, WindGain }.
function Profiles.compose(input: any): (any?, any)
	if input.Boss then
		-- A fight keeps its arena treatment untouched: no clock, weather or glare change under the readability floor.
		local key = Profiles.resolve(nil, true, input.Boss.Phase or 1, input.Boss.Arena)
		return Profiles.get(key), { Key = key, Precip = {}, WindGain = 1, Hour = nil, Daylight = 1 }
	end
	if not input.Weights then return nil, { Precip = {}, WindGain = 1, Daylight = 1 } end
	local entries = {}
	for region, w in input.Weights do
		if w > 0 then table.insert(entries, { P = (Profiles :: any)[region], W = w }) end
	end
	local p = average(entries)
	local stars = input.Stars or 0 -- her sky: midnight, and the weather clears
	local hour = folded(input.Time, stars)
	local daylight = applyTime(p, hour)
	-- Roofed shelter suppresses weather: no precipitation and no weather grading, the clock still applies.
	local mix = if input.Sheltered or stars > 0.5 then { Clear = 1 } else (input.Mix or { Clear = 1 })
	local density, haze = p.CB_Atmosphere.Density, p.CB_Atmosphere.Haze
	local precip, gain = applyWeather(p, mix, input.Comfort == true)
	if input.Fall and not (input.Sheltered or stars > 0.5) then -- the living weather: drops and wind keep their own time, not the light's
		precip, gain = {}, 0
		for kind, share in input.Fall do precip[kind] = share * (if input.Comfort then 0.35 else 1) end
		for state, w in input.Sky do gain += weather[state].Wind * w end
	end
	local ridge = input.Vesperhold or 0
	if ridge > 0 then
		local fog = p.CB_Atmosphere
		fog.Density += 0.11 * ridge
		fog.Haze += 0.64 * ridge
		fog.Color = fog.Color:Lerp(rgb(165, 172, 182), 0.67 * ridge)
		fog.Decay = fog.Decay:Lerp(rgb(85, 89, 97), 0.65 * ridge)
		local light = p.Lighting
		light.Brightness *= 1 - 0.32 * ridge
		light.ExposureCompensation -= 0.21 * ridge
		light.EnvironmentSpecularScale *= 1 - 0.32 * ridge
		p.CB_ColorCorrection.Saturation -= 0.29 * ridge
		p.CB_SunRays.Intensity *= 1 - 0.85 * ridge
		-- Storm grade: darker overcast, a faint red cast in the key light and grade, cold shadows, denser banks of haze.
		light.Brightness *= 1 - 0.18 * ridge
		light.ColorShift_Top = light.ColorShift_Top:Lerp(rgb(150, 72, 74), 0.35 * ridge)
		light.ColorShift_Bottom = light.ColorShift_Bottom:Lerp(rgb(18, 24, 38), 0.5 * ridge)
		p.CB_ColorCorrection.TintColor = p.CB_ColorCorrection.TintColor:Lerp(rgb(208, 176, 178), 0.4 * ridge)
		p.CB_ColorCorrection.Contrast += 0.08 * ridge
		fog.Density += 0.05 * ridge
		fog.Decay = fog.Decay:Lerp(rgb(96, 62, 66), 0.2 * ridge)
	end
	-- Hidden Bellwood basin (LandmarkLayout.basinWeight, 0 elsewhere): the hall and gate towers read as black silhouettes under noon
	-- rain, so lift fill and exposure a little and split the grade warm (key, tint) / cool (shadows). Weighted, so it eases at the rim.
	local basin = input.Basin or 0
	if basin > 0 then
		local light, grade = p.Lighting, p.CB_ColorCorrection
		-- mac-93 Play: saturation and a strong warm tint turned the storm sky olive, so the grade stays near-neutral; the accent lights warm the facades.
		light.ExposureCompensation += 0.2 * basin
		light.OutdoorAmbient, light.Ambient = scaled(light.OutdoorAmbient, 1 + 0.35 * basin), scaled(light.Ambient, 1 + 0.2 * basin)
		light.ColorShift_Top = light.ColorShift_Top:Lerp(rgb(255, 200, 150), 0.2 * basin)
		light.ColorShift_Bottom = light.ColorShift_Bottom:Lerp(rgb(70, 100, 150), 0.4 * basin)
		grade.Brightness += 0.03 * basin
		grade.Contrast += 0.06 * basin
		grade.TintColor = grade.TintColor:Lerp(rgb(250, 240, 228), 0.08 * basin)
	end
	local canopy = input.Canopy or 0
	if canopy > 0 then
		local wood = Profiles.DeepWood
		local fog, air = p.CB_Atmosphere, wood.CB_Atmosphere
		-- Blend the clear air so rain still adds its full mist under the trees.
		fog.Density += (air.Density - density) * canopy
		fog.Haze += (air.Haze - haze) * canopy
		fog.Color = fog.Color:Lerp(air.Color, canopy)
		fog.Decay = fog.Decay:Lerp(air.Decay, canopy)
		local light, target = p.Lighting, wood.Lighting
		light.Brightness *= 1 - target.BrightnessReduction * canopy
		light.ExposureCompensation += (target.ExposureCompensation - light.ExposureCompensation) * canopy
		light.ShadowSoftness += (target.ShadowSoftness - light.ShadowSoftness) * canopy
		light.OutdoorAmbient = light.OutdoorAmbient:Lerp(target.OutdoorAmbient, canopy)
		light.EnvironmentDiffuseScale += (target.EnvironmentDiffuseScale - light.EnvironmentDiffuseScale) * canopy
		light.ColorShift_Top = light.ColorShift_Top:Lerp(target.ColorShift_Top, canopy)
		light.ColorShift_Bottom = light.ColorShift_Bottom:Lerp(target.ColorShift_Bottom, canopy)
		local grade, tint = p.CB_ColorCorrection, wood.CB_ColorCorrection
		grade.Saturation += (tint.Saturation - grade.Saturation) * canopy
		grade.Contrast += (tint.Contrast - grade.Contrast) * canopy
		grade.Brightness += (tint.Brightness - grade.Brightness) * canopy
		grade.TintColor = grade.TintColor:Lerp(tint.TintColor, canopy)
		local rays = p.CB_SunRays
		rays.Intensity += (wood.CB_SunRays.Intensity - rays.Intensity) * canopy
		rays.Spread += (wood.CB_SunRays.Spread - rays.Spread) * canopy
	end
	local lane = input.Lane or 0 -- a sunken lane's woodland (Overworld.laneWood): thicker depth haze, so far trunks fade out
	if lane > 0 then
		local mist, fog, light = Profiles.LaneMist, p.CB_Atmosphere, p.Lighting
		fog.Density += mist.Density * lane
		fog.Haze += mist.Haze * lane
		fog.Color = fog.Color:Lerp(mist.Color, lane)
		fog.Decay = fog.Decay:Lerp(mist.Decay, lane)
		light.OutdoorAmbient = light.OutdoorAmbient:Lerp(mist.OutdoorAmbient, lane)
		light.ExposureCompensation += mist.Exposure * lane
		p.CB_ColorCorrection.Saturation += mist.Saturation * lane
		p.CB_ColorCorrection.TintColor = p.CB_ColorCorrection.TintColor:Lerp(mist.Tint, lane)
	end
	-- The Hollow (creator 2026-11-23): a vault roofs the colossal basin, so inside it is a cave at every hour (input.Cavern = the basin
	-- weight once the server flags workspace AsuraCavern). The vault's shadow would black out sun and sky (mac-97 Studio check), so
	-- EnvironmentController turns GlobalShadows off and swaps in a black sky; this grade then lights the stone with a steady teal-grey
	-- fill at a fixed noon clock, a warm key over teal shadows to match the amber veins and glowstones, low contrast so dark basalt
	-- does not crush, and a thin teal haze that hides the far wall.
	local cave = input.Cavern or 0
	if cave > 0 then
		local light, fog, grade = p.Lighting, p.CB_Atmosphere, p.CB_ColorCorrection
		local toNoon = (12 - light.ClockTime + 12) % 24 - 12 -- shortest way round the dial
		light.ClockTime = (light.ClockTime + toNoon * cave) % 24
		light.Ambient = light.Ambient:Lerp(rgb(150, 158, 162), cave)
		light.OutdoorAmbient = light.OutdoorAmbient:Lerp(rgb(150, 158, 162), cave)
		light.Brightness += (1 - light.Brightness) * cave
		light.ExposureCompensation += (0.3 - light.ExposureCompensation) * cave
		light.EnvironmentDiffuseScale += (1 - light.EnvironmentDiffuseScale) * cave
		light.EnvironmentSpecularScale += (0.6 - light.EnvironmentSpecularScale) * cave
		light.ColorShift_Top = light.ColorShift_Top:Lerp(rgb(255, 184, 110), 0.6 * cave)
		light.ColorShift_Bottom = light.ColorShift_Bottom:Lerp(rgb(48, 130, 138), 0.6 * cave)
		fog.Density += (0.25 - fog.Density) * cave
		fog.Haze += (1.2 - fog.Haze) * cave
		fog.Offset += (1 - fog.Offset) * cave
		fog.Color = fog.Color:Lerp(rgb(60, 84, 90), cave)
		fog.Decay = fog.Decay:Lerp(rgb(150, 110, 70), cave)
		p.CB_SunRays.Intensity *= 1 - cave
		p.CB_Bloom.Intensity += (0.35 - p.CB_Bloom.Intensity) * cave
		grade.Contrast += (0.04 - grade.Contrast) * cave
		grade.Brightness += (0.02 - grade.Brightness) * cave
		grade.Saturation += (0.06 - grade.Saturation) * cave
		grade.TintColor = grade.TintColor:Lerp(rgb(255, 246, 236), cave)
	end
	local summit = input.WyrmApex or 0
	if summit > 0 then
		p = average({ { P = p, W = 1 - summit }, { P = wyrmStorm, W = summit } })
		p.Lighting.ClockTime = hour
		gain += (Profiles.WyrmApex.WindGain - gain) * summit
	end
	guard(p, input.Comfort == true)
	return p, { Hour = hour, Daylight = daylight, Precip = precip, WindGain = gain }
end

-- Living sky (win-80): one volumetric cloud deck (Terrain.Clouds, owned by WeatherController) over the whole overworld.
-- Cover/Density per biome: the dry Saltreach is the clearest, the Ashen Stair the heaviest; weather adds cover and greys it,
-- dust thins and warms it. The Vesperhold ridge blends to its storm deck by weight. nil outside the overworld.
local deck: { [string]: { number } } = {
	-- Studio win-80: the engine draws almost nothing below ~0.55 cover and a closed lid near 0.9; 0.68 / 0.45 is broken cumulus.
	Forest = { 0.67, 0.45 }, GoldenRavine = { 0.62, 0.4 }, AridBasin = { 0.57, 0.34 }, Snowfields = { 0.67, 0.48 }, MountainAscent = { 0.72, 0.52 },
}
Profiles.RidgeDeck = table.freeze({ Density = 0.82, Color = rgb(88, 90, 99) })
function Profiles.clouds(input: any): { Cover: number, Density: number, Color: Color3 }?
	if not input.Weights then return nil end
	local cover, density = 0, 0
	for region, w in input.Weights do
		local d = deck[region] or deck.Forest
		cover += d[1] * w; density += d[2] * w
	end
	local color = rgb(255, 255, 255)
	for state, w in input.Mix or { Clear = 1 } do
		local m = deckWeather[state]
		if m and w > 0 then
			cover += m[1] * w; density += m[2] * w
			if Living.Enabled then -- the weighted mean; the older chain of blends depends on the table's order, and so jumped at borders
				color = Color3.new(color.R + (m[3].R - 1) * w, color.G + (m[3].G - 1) * w, color.B + (m[3].B - 1) * w)
			else
				color = color:Lerp(m[3], w)
			end
		end
	end
	local ridge = input.Vesperhold or 0
	if ridge > 0 then
		local mix = input.Mix or {}
		local storm = 0.86 + 0.12 * ((mix.Overcast or 0) + (mix.Snow or 0))
		cover += (storm - cover) * ridge
		density += (Profiles.RidgeDeck.Density - density) * ridge
		color = color:Lerp(Profiles.RidgeDeck.Color, ridge)
	end
	local summit = input.WyrmApex or 0
	local maxCover = if ridge > 0 then 0.98 else 0.92
	if summit > 0 then
		local storm = Profiles.WyrmApex
		cover = math.min(cover, maxCover) * (1 - summit) + storm.Cover * summit
		density += (storm.Density - density) * summit
		color = color:Lerp(storm.Cloud, summit)
		maxCover = math.max(maxCover, storm.Cover)
	end
	cover *= 1 - 0.7 * (input.Stars or 0) -- below about 0.55 the deck draws almost nothing, so the stars show
	return { Cover = math.clamp(cover, 0, maxCover), Density = math.clamp(density, 0, 1), Color = color }
end

-- Ambient life (win-80): 0..1 rates per kind for OverworldAmbience. Motes are sunlit pollen and dust, Leaves fall from the
-- canopy, Fireflies come out after dusk, Glitter is diamond dust in cold clear sun. Rain and snow ground the motes and
-- fireflies; a roof stops leaves and glitter; comfort keeps 40%. nil outside the overworld.
-- win-86 night glow: Spores are bioluminescent motes rising off the forest floor, Wisps cold spirit-lights over snow and ash.
local life: { [string]: { [string]: number } } = {
	Forest = { Motes = 1, Leaves = 0.85, Fireflies = 1, Spores = 1 },
	GoldenRavine = { Motes = 0.8, Leaves = 1, Fireflies = 0.6, Spores = 0.6 },
	AridBasin = { Motes = 0.45, Wisps = 0.5 }, -- win-90: pale spirit-lights over the salt pan at night
	Snowfields = { Glitter = 1, Wisps = 1 },
	MountainAscent = { Motes = 0.25, Glitter = 0.6, Wisps = 0.6 },
}
Profiles.AmbienceKinds = table.freeze({ "Motes", "Leaves", "Fireflies", "Glitter", "Wisps", "Spores" })
function Profiles.ambience(input: any): { [string]: number }?
	if not input.Weights then return nil end
	local hour = folded(input.Time or 0, input.Stars or 0)
	local s = math.sin(math.pi * 2 * (hour - 6) / 24)
	local day = smooth((s + 0.15) / 0.4)
	local dark = smooth((-s + 0.02) / 0.25)
	local mix = input.Mix or { Clear = 1 }
	local wet = math.clamp((mix.Rain or 0) + (mix.Storm or 0) + (mix.Snow or 0), 0, 1)
	local clear = mix.Clear or 0
	local out: { [string]: number } = {}
	for _, kind in Profiles.AmbienceKinds do
		local base = 0
		for region, w in input.Weights do
			local r = life[region]
			base += (if r then r[kind] or 0 else 0) * w
		end
		local v = base
		if kind == "Motes" then v *= day * (clear + 0.4 * (mix.Overcast or 0) + 0.6 * (mix.Dust or 0) + 0.2 * (mix.Gloam or 0)) -- gold motes fade in Gloam
		elseif kind == "Leaves" then v *= 1 - 0.3 * wet
		elseif kind == "Fireflies" then v *= dark * (1 - wet) * (1 - (mix.Dust or 0))
		elseif kind == "Glitter" then v *= day * clear * (1 - (mix.Snow or 0)) -- diamond dust needs clear cold sun; in snowfall it read as big star flakes
		elseif kind == "Wisps" then v *= dark * (1 - 0.5 * ((mix.Rain or 0) + (mix.Storm or 0))) -- spirits keep to the snow and the salt pan
		elseif kind == "Spores" then v *= dark * (1 - 0.8 * wet) end
		if input.Sheltered and (kind == "Leaves" or kind == "Glitter") then v = 0 end
		if input.Comfort then v *= 0.4 end
		out[kind] = math.clamp(v, 0, 1)
	end
	-- Lantern lights: on from deep dusk to dawn in every region and weather; comfort keeps them (light, not motion).
	out.Lanterns = smooth((-s + 0.12) / 0.3)
	out.Amber = math.clamp(input.Weights.GoldenRavine or 0, 0, 1) -- leaf tint share (Amberfall turns the leaves amber)
	out.Lavender = math.clamp(mix.Gloam or 0, 0, 1) -- the holy sites' lavender light (light, not motion: comfort keeps it)
	return out
end

return table.freeze(Profiles)
