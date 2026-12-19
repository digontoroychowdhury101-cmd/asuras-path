--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/HotbarArt
-- Hotbar direction A, Bell Rail (docs/reference/ui-systems-2026-12-10/HOTBAR_DIRECTIONS.md): a rendered cast-bronze rail
-- with octagon sockets, posts, finials and key tabs, plus the gilt lip for a pressed slot and the barred hasp for an
-- "Off" one. Sprites: tools/blender/ui/hotbar_directions.py --game, cropped by work/hotbar-art/game/sprites.py.
-- Until all three ids are set (after the creator's upload yes) the forged Frame bar stays exactly as it is.
local Art = {}

Art.Ids = { -- Bell Rail v2d, assets/HOTBAR_ART_UPLOADED.json (Selected unchanged since v2c)
	Rail = "rbxassetid://136665306884024",
	Selected = "rbxassetid://94229279732002",
	Locked = "rbxassetid://94117092421980",
}

-- The render's 58-unit slot pitch lands on the bar's 60 px step; render slot 0 sits at (56, 32), the bar's at (26, 26).
local S = 60 / 58
Art.Scale = S
Art.Rail = { X = 26 - 74 * S, Y = 26 - 58 * S, W = 554 * S, H = 122 * S } -- render region x -6..524, z -20..78, padded 12 a side for the sprite's outer shadow
Art.Overlay = 60 * S -- the selected and locked sprites, centred on the slot
Art.Well = 37 * S -- the octagon well the glyph, shade and timer sit in
Art.Tab = { Y = 26 + 34 * S, W = 29.6 * S, H = 10.4 * S } -- the key tab's lacquer face, under the slot centre

-- Painted icons (19 Dec, assets/HOTBAR_ICONS_UPLOADED.json): one per hotbar skill kind and per SpellSchema id.
-- An empty or missing id keeps MoveIcons' drawn glyph (a spell then shows its school symbol).
Art.Icons = {
	Light = "rbxassetid://90284974556010",
	Heavy = "rbxassetid://133539131461209",
	Guard = "rbxassetid://118770063992603",
	Dash = "rbxassetid://102238188506007",
	WeaponArt = "rbxassetid://72172594555645",
	Heal = "rbxassetid://115022823586308",
	AbbotDirge = "rbxassetid://103350119437818",
	BlackflameSurge = "rbxassetid://129717187136375",
	BlazingSunAwakening = "rbxassetid://136457257173289",
	CelestialSupernova = "rbxassetid://89703021144549",
	DragonsMaw = "rbxassetid://94250459156687",
	EmberCataclysm = "rbxassetid://128967495655476",
	FissureSlam = "rbxassetid://78164683429459",
	GaleStep = "rbxassetid://71018150419886",
	GraveTendrils = "rbxassetid://112365107904593",
	HeavenlyLightningSpear = "rbxassetid://115177618473052",
	JadeAegis = "rbxassetid://90009373151933",
	SutraOfMending = "rbxassetid://91261181305398",
	ThunderclapPalm = "rbxassetid://118833680414818",
	Thunderfall = "rbxassetid://111854121917979",
	WindSlash = "rbxassetid://81427116551097",
}

function Art.icon(kind: string?): string?
	local id = if kind then Art.Icons[kind] else nil
	return if id and id ~= "" then id else nil
end

function Art.ready(): boolean
	return Art.Ids.Rail ~= "" and Art.Ids.Selected ~= "" and Art.Ids.Locked ~= ""
end

return Art
