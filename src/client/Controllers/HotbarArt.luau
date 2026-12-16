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

function Art.ready(): boolean
	return Art.Ids.Rail ~= "" and Art.Ids.Selected ~= "" and Art.Ids.Locked ~= ""
end

return Art
