--!nonstrict
-- Frostmere Ice Dragon slots (LANDMARK-BUILD-SPEC section 4): the snowHeroes() placements in src/shared/BiomeDressing.luau, against the real
-- Overworld. Checks the names and pieces, the lake radius, clearance from the IceMarker series and roads, the rib spine gaps, and the yaw
-- convention (a kit piece's front is its local +Z; each spine piece's head end points back toward the skull; the skull's jaw faces the
-- Altar_SnowRefuge > S4_LakeMargin approach).
-- Run: python3 tools/lune_compat.py tools/test_frostmere_dragon.luau   (plain Luau: work/bin/luau/luau tools/test_frostmere_dragon.luau)
local O = require("../src/shared/Overworld")
local B = require("../src/shared/BiomeDressing")

local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local function dist(x0: number, z0: number, x1: number, z1: number): number
	return math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
end
local function segDist(x0: number, z0: number, x1: number, z1: number, x: number, z: number): number
	local dx, dz = x1 - x0, z1 - z0
	local l2 = dx * dx + dz * dz
	local t = if l2 > 0 then math.clamp(((x - x0) * dx + (z - z0) * dz) / l2, 0, 1) else 0
	return dist(x, z, x0 + dx * t, z0 + dz * t)
end

-- A piece's head is its local +Z after the yaw: CFrame.Angles(0, yaw, 0) takes +Z to (sin yaw, cos yaw).
local function bearing(x0: number, z0: number, x1: number, z1: number): number
	return math.deg(math.atan2(x1 - x0, z1 - z0))
end
local function angleOff(yaw: number, x0: number, z0: number, x1: number, z1: number): number
	local d = math.abs(yaw - bearing(x0, z0, x1, z1)) % 360
	return if d > 180 then 360 - d else d
end

-- Ice markers: the same series snowHeroes() lays on S4_LakeMargin > S1_HeadwaterGorge (Start 70, Step 130, Off +6 / -6 alternating).
local function pointAt(path: any, d: number): (number, number, number, number)
	local pts, arc = path.Points, path.Arc
	d = math.clamp(d, 0, path.Length)
	local k = 2
	while k < #pts and arc[k] < d do
		k += 1
	end
	local p, q = pts[k - 1], pts[k]
	local t = (d - arc[k - 1]) / math.max(arc[k] - arc[k - 1], 1e-6)
	local dx, dz = q[1] - p[1], q[2] - p[2]
	local l = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
	return p[1] + dx * t, p[2] + dz * t, dx / l, dz / l
end
local iceMarkers = {}
do
	local path = B.pathOf("S4_LakeMargin>S1_HeadwaterGorge")
	local k, d = 0, 70
	while d <= path.Length do
		k += 1
		local px, pz, tx, tz = pointAt(path, d)
		local off = if k % 2 == 1 then 6 else -6
		table.insert(iceMarkers, { px - tz * off, pz + tx * off })
		d += 130
	end
end
check("the IceMarker series lays markers on the lake ice path", #iceMarkers >= 10)

-- Roads: every segment of every road (Overworld.terrainData().Roads, as test_biome_dressing).
local roads = {}
for _, road in O.terrainData().Roads do
	for k = 2, #road.Points do
		table.insert(roads, { road.Points[k - 1][1], road.Points[k - 1][2], road.Points[k][1], road.Points[k][2] })
	end
end
local function roadDist(x: number, z: number): number
	local best = math.huge
	for _, s in roads do
		best = math.min(best, segDist(s[1], s[2], s[3], s[4], x, z))
	end
	return best
end
local function markerDist(x: number, z: number): number
	local best = math.huge
	for _, m in iceMarkers do
		best = math.min(best, dist(x, z, m[1], m[2]))
	end
	return best
end

-- The slots, keyed by their hero Id. Sizes are the kit's bounding box, X x Y(up) x Z.
local FIXED = {
	{ id = "Dragon_Skull", piece = "Frost_Dragon_Skull", size = { 64.51, 67.81, 193.98 } },
	{ id = "Dragon_RibArch_Tall_1", piece = "Frost_Dragon_RibArch_Tall", size = { 61.52, 55.41, 44.05 } },
	{ id = "Dragon_RibArch_Tall_2", piece = "Frost_Dragon_RibArch_Tall", size = { 61.52, 55.41, 44.05 } },
	{ id = "Dragon_RibArch_Broken", piece = "Frost_Dragon_RibArch_Broken", size = { 58.67, 41.8, 29.53 } },
	{ id = "Dragon_SpineTail_A", piece = "Frost_Dragon_SpineTail", size = { 20.75, 27.73, 133.91 } },
	{ id = "Dragon_SpineTail_B", piece = "Frost_Dragon_SpineTail", size = { 20.75, 27.73, 133.91 } },
}
local HEAVES = {
	{ id = "Dragon_IceHeave_01", piece = "Frost_Dragon_IceHeave_A", size = { 24.82, 7.64, 15.55 } },
	{ id = "Dragon_IceHeave_02", piece = "Frost_Dragon_IceHeave_A", size = { 24.82, 7.64, 15.55 } },
	{ id = "Dragon_IceHeave_03", piece = "Frost_Dragon_IceHeave_B", size = { 16.8, 5.91, 12.76 } },
	{ id = "Dragon_IceHeave_04", piece = "Frost_Dragon_IceHeave_B", size = { 16.8, 5.91, 12.76 } },
	{ id = "Dragon_IceHeave_05", piece = "Frost_Dragon_IceHeave_A", size = { 24.82, 7.64, 15.55 } },
	{ id = "Dragon_IceHeave_06", piece = "Frost_Dragon_IceHeave_B", size = { 16.8, 5.91, 12.76 } },
}

local built = B.build("Snowfields", true)
local byId: { [string]: any } = {}
for _, h in built.Heroes do
	if string.sub(h.Id, 1, 7) == "Dragon_" then
		byId[h.Id] = h
	end
end

-- (a) the six fixed slots and 4 to 6 heaved ice slots exist
local fixedFound, heaveFound = 0, 0
for _, s in FIXED do
	if byId[s.id] then fixedFound += 1 end
end
for _, s in HEAVES do
	if byId[s.id] then heaveFound += 1 end
end
check("(a) all 6 fixed dragon slots exist (" .. fixedFound .. "/6)", fixedFound == #FIXED)
check("(a) 4 to 6 IceHeave slots exist (" .. heaveFound .. ")", heaveFound >= 4 and heaveFound <= 6 and heaveFound == #HEAVES)
local totalDragon = 0
for _ in byId do totalDragon += 1 end
check("(a) no stray Dragon_ slots (" .. totalDragon .. " total)", totalDragon == #FIXED + #HEAVES)

-- (b) names, pieces and kit sizes
local namesOk = true
for _, s in FIXED do
	local h = byId[s.id]
	if h == nil or h.Piece ~= s.piece then namesOk = false; print("  name/piece " .. s.id) end
end
for _, s in HEAVES do
	local h = byId[s.id]
	if h == nil or h.Piece ~= s.piece then namesOk = false; print("  name/piece " .. s.id) end
end
check("(b) every slot carries its piece name", namesOk)
local sizesOk = true
for _, s in FIXED do
	local p = B.Pieces[s.piece]
	if p == nil or p.Size[1] ~= s.size[1] or p.Size[2] ~= s.size[2] or p.Size[3] ~= s.size[3] then sizesOk = false; print("  size " .. s.piece) end
end
for _, s in HEAVES do
	local p = B.Pieces[s.piece]
	if p == nil or p.Size[1] ~= s.size[1] or p.Size[2] ~= s.size[2] or p.Size[3] ~= s.size[3] then sizesOk = false; print("  size " .. s.piece) end
end
check("(b) kit sizes match the brief (38x52x62, 48x50x36, 40x40x30, 32x22x120, 28x14x24, 18x9x16)", sizesOk)

-- (c) every slot inside the frozen lake radius
local lake = O.TerrainDef.FrozenLake
local worstLake = 0
for _, h in byId do
	worstLake = math.max(worstLake, dist(h.X, h.Z, lake.X, lake.Z))
end
check(string.format("(c) every slot inside the lake radius %d (furthest %.1f studs from centre)", lake.R, worstLake), worstLake < lake.R)

-- (d) clearance from the IceMarker series and roads (slot centres, at least 12 studs)
local worstMarker, worstRoad = math.huge, math.huge
local clearOk = true
for _, s in FIXED do
	local h = byId[s.id]
	worstMarker = math.min(worstMarker, markerDist(h.X, h.Z))
	worstRoad = math.min(worstRoad, roadDist(h.X, h.Z))
	if markerDist(h.X, h.Z) < 12 or roadDist(h.X, h.Z) < 12 then clearOk = false; print("  clearance " .. s.id) end
end
for _, s in HEAVES do
	local h = byId[s.id]
	worstMarker = math.min(worstMarker, markerDist(h.X, h.Z))
	worstRoad = math.min(worstRoad, roadDist(h.X, h.Z))
	if markerDist(h.X, h.Z) < 12 or roadDist(h.X, h.Z) < 12 then clearOk = false; print("  clearance " .. s.id) end
end
check(string.format("(d) every slot at least 12 studs from IceMarkers (nearest %.1f) and roads (nearest %.1f)", worstMarker, worstRoad), clearOk)

-- (e) the rib arches form one continuous spine: adjacent gaps under 60 studs
local t1, t2, br = byId["Dragon_RibArch_Tall_1"], byId["Dragon_RibArch_Tall_2"], byId["Dragon_RibArch_Broken"]
local gap12, gap23 = dist(t1.X, t1.Z, t2.X, t2.Z), dist(t2.X, t2.Z, br.X, br.Z)
check(string.format("(e) RibArch gaps under 60 studs (Tall_1 to Tall_2 %.1f, Tall_2 to Broken %.1f)", gap12, gap23), gap12 < 60 and gap23 < 60)

-- (f) yaw: each spine piece's head end (local +Z) points back at the piece before it, toward the skull; the skull's jaw
-- faces the road point of Altar_SnowRefuge > S4_LakeMargin nearest the midpoint of the skull and the Refuge.
local skull = byId["Dragon_Skull"]
local chain = { { "Dragon_RibArch_Tall_1", "Dragon_Skull" }, { "Dragon_RibArch_Tall_2", "Dragon_RibArch_Tall_1" }, { "Dragon_RibArch_Broken", "Dragon_RibArch_Tall_2" },
	{ "Dragon_SpineTail_A", "Dragon_RibArch_Broken" }, { "Dragon_SpineTail_B", "Dragon_SpineTail_A" } }
local headOk, worstHead = true, 0
for _, c in chain do
	local piece, before = byId[c[1]], byId[c[2]]
	local off = angleOff(piece.Yaw, piece.X, piece.Z, before.X, before.Z)
	worstHead = math.max(worstHead, off)
	if off > 5 then headOk = false; print("  head " .. c[1] .. " off by " .. off) end
end
check(string.format("(f) every spine piece's head end points back toward the skull (worst %.1f deg)", worstHead), headOk)

local refuge = O.Nodes.Altar_SnowRefuge.Position
local mx, mz = (skull.X + refuge.X) / 2, (skull.Z + refuge.Z) / 2
local approach, bestD = nil, math.huge
for _, road in O.terrainData().Roads do
	if road.A .. ">" .. road.B == "Altar_SnowRefuge>S4_LakeMargin" then
		for _, p in road.Points do
			local d = dist(p[1], p[2], mx, mz)
			if d < bestD then approach, bestD = p, d end
		end
	end
end
check("(f) the Altar_SnowRefuge > S4_LakeMargin road exists", approach ~= nil)
-- The head turns on its neck toward the approach: no more than 45 degrees off the spine's line (away from Tall_1) and no more than 45 off
-- the approach point, so it reads as a turned head and still looks at the road.
local tall1 = byId["Dragon_RibArch_Tall_1"]
local jawOff = if approach then angleOff(skull.Yaw, skull.X, skull.Z, approach[1], approach[2]) else 999
local neckOff = angleOff(skull.Yaw, tall1.X, tall1.Z, skull.X, skull.Z)
check(string.format("(f) the skull turns toward the Refuge approach (off by %.1f deg) within 45 of its neck (off by %.1f)", jawOff, neckOff),
	jawOff <= 45 and neckOff <= 45)

-- (g) the frozen lake is a flat pad at 540: every slot stands on it, the rim holds 540, and the blend is gentle
local worstSlot = 0
for id, h in byId do
	local dh = math.abs(O.heightAt(h.X, h.Z) - 540)
	worstSlot = math.max(worstSlot, dh)
	if dh > 1 then print("  slot " .. id .. " ground " .. O.heightAt(h.X, h.Z)) end
end
check(string.format("(g) every dragon slot centre is at 540 +- 1 (worst %.2f)", worstSlot), worstSlot <= 1)
local lakeDef = O.TerrainDef.FrozenLake
local worstRim, worstFall, finite = 0, 0, true
for k = 0, 5 do
	local a = math.rad(k * 60 + 17)
	local c, s = math.cos(a), math.sin(a)
	local rim = O.heightAt(lakeDef.X + c * lakeDef.R, lakeDef.Z + s * lakeDef.R)
	local out = O.heightAt(lakeDef.X + c * (lakeDef.R + 80), lakeDef.Z + s * (lakeDef.R + 80))
	if out ~= out or math.abs(out) == math.huge then finite = false end
	worstRim = math.max(worstRim, math.abs(rim - 540))
	worstFall = math.max(worstFall, math.abs(out - rim) / 80)
end
check(string.format("(g) six rim points at R 300 are within 2 of 540 (worst %.2f)", worstRim), worstRim <= 2)
check(string.format("(g) six points at R 380 are finite and the R 300 to 380 slope is under 0.35 (worst %.3f)", worstFall), finite and worstFall < 0.35)

print(string.format("frostmere dragon: %d passed, %d failed", passed, failed))
print(string.format("  approach point (%.1f, %.1f), %.1f studs from the skull; nearest IceMarker %.1f; nearest road %.1f; Tall gaps %.1f / %.1f", approach[1], approach[2], dist(skull.X, skull.Z, approach[1], approach[2]), worstMarker, worstRoad, gap12, gap23))
if failed > 0 then error("frostmere dragon failed") end
