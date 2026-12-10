--!nonstrict
-- Map greybox audit (9 Dec 2026): dumps the authored world as JSON for tools/map_audit.py.
-- Run from the project root (plain Luau; prints to stdout):
--   work/bin/luau/luau.exe tools/map_audit_dump.luau > work/map-audit/world.json
-- Reads only: Overworld (regions, altars, route graph, landmarks, POIs, caches, lore, minibosses, encounters, rings,
-- arenas, courts, blockout), LandmarkLayout (kit landmarks), BiomeDressing.plan (four biomes) and SliceDressing.build
-- (the Bellwood slice) with each piece's size, the map greybox fixes (MapGreybox), and a heightAt grid.
local O = require("../src/shared/Overworld")
local Layout = require("../src/shared/LandmarkLayout")
local Biome = require("../src/shared/BiomeDressing")
local Slice = require("../src/shared/SliceDressing")
local Greybox = require("../src/shared/MapGreybox")

local GRID = 25

local function enc(v: any, depth: number, seen: { [any]: boolean }): string
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return "null" end
		return if v == math.floor(v) and math.abs(v) < 1e15 then string.format("%d", v) else string.format("%.3f", v)
	elseif t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", string.byte(c)) end) .. '"'
	elseif t == "boolean" then
		return tostring(v)
	elseif t == "table" then
		if seen[v] or depth > 7 then return "null" end
		seen[v] = true
		local out = {}
		if #v > 0 then
			for _, x in ipairs(v) do table.insert(out, enc(x, depth + 1, seen)) end
			seen[v] = nil
			return "[" .. table.concat(out, ",") .. "]"
		end
		local keys = {}
		for k in v do if type(k) == "string" or type(k) == "number" then table.insert(keys, k) end end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for _, k in keys do
			local x = v[k]
			if type(x) ~= "function" and type(x) ~= "userdata" then
				table.insert(out, enc(tostring(k), 0, {}) .. ":" .. enc(x, depth + 1, seen))
			end
		end
		seen[v] = nil
		return "{" .. table.concat(out, ",") .. "}"
	end
	return "null"
end

local function sizeOf(pieces, name)
	local p = pieces[name]
	if not p or not p.Size then return nil end
	local s = p.Size
	return { s.X or s[1], s.Y or s[2], s.Z or s[3] }
end

local props = {}
local function addProps(source, list, pieces)
	for _, p in list do
		local s = sizeOf(pieces, p.Piece)
		local k = p.Scale or 1
		table.insert(props, { Src = source, Piece = p.Piece, Kind = p.Kind, Class = p.Class, Landmark = p.Landmark == true,
			X = p.X, Y = p.Y, Z = p.Z, Yaw = p.Yaw or 0, SX = s and s[1] * k, SY = s and s[2] * k, SZ = s and s[3] * k })
	end
end
for _, id in Biome.Order do
	addProps(id, Biome.plan(id).Placements, Biome.Pieces)
end
addProps("ForestSlice", Slice.build().Placements, Slice.Pieces)

-- The map greybox fixes (MapGreybox): every block as a prop (drawn by the Blender greybox), and one MapFixes row per fix
-- (counted as a sight by map_audit.py) at the fix's centre with its overall height.
local fixes = {}
if Greybox.Enabled then
	for _, f in Greybox.Fixes do
		local top, base = -math.huge, Greybox.base(f, O.heightAt)
		for _, b in Greybox.place(f, O.heightAt) do
			table.insert(props, { Src = "MapGreybox", Piece = f.Id, Kind = "Greybox", Class = "Hero", Landmark = false,
				X = b.X, Y = b.Y - b.SY / 2, Z = b.Z, Yaw = b.Yaw, Tilt = b.Tilt, SX = b.SX, SY = b.SY, SZ = b.SZ })
			top = math.max(top, b.Y + b.SY / 2)
		end
		table.insert(fixes, { Id = f.Id, Item = f.Item, Region = f.Region, Leg = f.Leg, X = f.X, Y = base, Z = f.Z, Height = top - base })
	end
end

-- Carved roads as polylines, so legs are measured along the road rather than the straight node line.
local roads = {}
for _, r in O.terrainData().Roads do
	local pts = {}
	for _, q in r.Points do table.insert(pts, { math.floor(q[1] + 0.5), math.floor(q[2] + 0.5) }) end
	table.insert(roads, { A = r.A, B = r.B, Points = pts })
end

local F = O.Frame
local heights = {}
for z = F.MinZ, F.MaxZ, GRID do
	local row = {}
	for x = F.MinX, F.MaxX, GRID do table.insert(row, math.floor(O.heightAt(x, z) * 10 + 0.5) / 10) end
	table.insert(heights, row)
end

local world = {
	Frame = F, Grid = GRID, Heights = heights, Vesperhold = O.Vesperhold,
	Regions = O.Regions, Altars = O.Altars, Nodes = O.Nodes, Edges = O.Edges, LongRoute = O.LongRoute,
	Landmarks = O.Landmarks, KitLandmarks = Layout.Landmarks, POIs = O.POIs, Caches = O.Caches, Lore = O.Lore,
	Minibosses = O.Minibosses, Encounters = O.Encounters.Groups, Rings = O.Rings, Training = O.Training,
	Arenas = O.ReservedArenas, Courts = O.Courts, Barrier = O.Barrier, Blockout = O.Blockout, Props = props, MapFixes = fixes, Roads = roads,
}
print(enc(world, 0, {}))
