-- Prints the terrain under Amberfall's Cliff Monastery in its kit frame (LandmarkLayout.AmberfallMonastery) as JSON, for the Blender
-- generator's chasm context and for fitting the halls to the wall (win-115):
--   python3 tools/lune_compat.py tools/amberfall_wall_profile.luau > work/win-115/wall.json
-- Grid: kit x (along the wall) X0..X1 step DX, kit y (out of the wall) Y0..Y1 step DY; values are heightAt - Origin.Y.
local L = require("../src/shared/LandmarkLayout")
local O = require("../src/shared/Overworld")

local lm = L.Landmarks.AmberfallMonastery
local X0, X1, DX, Y0, Y1, DY = -240, 240, 8, -120, 360, 4
local rows = {}
for kx = X0, X1, DX do
	local row = {}
	for ky = Y0, Y1, DY do
		local p = L.kitToWorld(lm, { kx, ky, 0 })
		table.insert(row, string.format("%.1f", O.heightAt(p.X, p.Z) - lm.Origin.Y))
	end
	table.insert(rows, "[" .. table.concat(row, ",") .. "]")
end
-- The landmark's terrain seats too, so the context render shows the spire the game will write.
local seats = {}
for _, s in lm.Seats or {} do
	table.insert(seats, string.format('{"kit":[%g,%g,%g],"size":[%g,%g,%g],"mat":"%s","shape":"%s"}', s.Kit[1], s.Kit[2], s.Kit[3],
		s.Size[1], s.Size[2], s.Size[3], s.Material, s.Shape or "Block"))
end
print(string.format('{"x0":%d,"x1":%d,"dx":%d,"y0":%d,"y1":%d,"dy":%d,"h":[%s],"seats":[%s]}', X0, X1, DX, Y0, Y1, DY,
	table.concat(rows, ","), table.concat(seats, ",")))
