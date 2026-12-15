--!strict
-- Writes a road-stop hero's site for its Blender script: the art frame, every placed collider box and the ground, all relative to the
-- frame, in the fix's own box coordinates (x, z, any Yaw). Args: fix Id, then the grid's x0 z0 nx nz (step 4).
--   work/bin/luau/luau.exe tools/blender/aqueduct/fort_site.luau -a A4_TollFort -150 -80 71 41 > assets/source/aqueduct/parts/a4_site.json
--   work/bin/luau/luau.exe tools/blender/aqueduct/fort_site.luau -a B1_NorthRimShrine -80 -80 41 41 > assets/source/aqueduct/parts/b1_site.json
local O = require("../../../src/shared/Overworld")
local G = require("../../../src/shared/MapGreybox")
local K = require("../../../src/shared/AqueductKit")
local id, x0, z0, nx, nz = ...
x0, z0, nx, nz = tonumber(x0) or -150, tonumber(z0) or -80, tonumber(nx) or 71, tonumber(nz) or 41
local f
for _, x in G.Fixes do if x.Id == (id or "A4_TollFort") then f = x end end
assert(f, "no fix " .. tostring(id))
local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
local e = K.plan(f, O.heightAt)[1]
local frame = e.Y - e.SY / 2
local out = { "{", string.format('"frame": %.3f, "base": %.3f, "surface": %.1f,', frame, G.base(f, O.heightAt), G.Surface), '"boxes": [' }
for i, p in G.place(f, O.heightAt) do
	local b = f.Boxes[i]
	local lo, hi = math.huge, -math.huge
	for _, c in G.corners(f, b) do
		local h = O.heightAt(c[1], c[2])
		lo, hi = math.min(lo, h), math.max(hi, h)
	end
	table.insert(out, string.format('{"i": %d, "x": %g, "z": %g, "sx": %g, "sz": %g, "tilt": %g, "y0": %.3f, "y1": %.3f, "lo": %.3f, "hi": %.3f}%s',
		i, b[1], b[3], b[4], b[6], b[7] or 0, p.Y - p.SY / 2 - frame, p.Y + p.SY / 2 - frame, lo - frame, hi - frame, if i < #f.Boxes then "," else ""))
end
table.insert(out, string.format('], "grid": {"x0": %d, "z0": %d, "step": 4, "nx": %d, "nz": %d, "h": [', x0, z0, nx, nz))
local rows = {}
for j = 0, nz - 1 do
	local row = {}
	for i = 0, nx - 1 do
		local lx, lz = x0 + 4 * i, z0 + 4 * j -- box coordinates, turned to the world as MapGreybox.corners does
		table.insert(row, string.format("%.2f", O.heightAt(f.X + lx * c + lz * s, f.Z - lx * s + lz * c) - frame))
	end
	table.insert(rows, "[" .. table.concat(row, ",") .. "]")
end
table.insert(out, table.concat(rows, ",\n") .. "]}}")
print(table.concat(out, "\n"))
