--!nonstrict
-- Set LUNE_COMPAT_VERBOSE=1 to see each finding when using the compatibility runner.
local O = require("../src/shared/Overworld")
local Biome = require("../src/shared/BiomeDressing")
local Slice = require("../src/shared/SliceDressing")
local Layout = require("../src/shared/LandmarkLayout")

local step, speed = 10, 22.4
local T, B = O.TerrainDef, O.Blockout
local function key(a, b) return a .. ">" .. b end
local function distance(x, z) return math.sqrt(x * x + z * z) end
local function xyz(p) return string.format("(%.1f, %.1f, %.1f)", p.X, p.Y, p.Z) end
local function point(x, y, z) return { X = x, Y = y, Z = z } end
local function lerp(a, b, t)
	return point(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t)
end
local function project(x, z, a, b)
	local dx, dz = b.X - a.X, b.Z - a.Z
	local t = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / math.max(dx * dx + dz * dz, 1e-6), 0, 1)
	return distance(x - a.X - dx * t, z - a.Z - dz * t), t
end

-- Overworld.luau:749-809. The audit checks this copy against the live terrain cache.
local Overworld = O
local function roadPoints(a: any, b: any, length: number, straight: boolean?): { any }
	local dx, dz = b.X - a.X, b.Z - a.Z
	local d = math.sqrt(dx * dx + dz * dz)
	local target = if straight then d else math.max(length, d * 1.06)
	local nx, nz = -dz / d, dx / d
	local steps = math.max(8, math.ceil(target / 30))
	local function build(amp: number): ({ any }, number)
		local pts, total = {}, 0
		for k = 0, steps do
			local t = k / steps
			local off = amp * math.sin(3 * math.pi * t) * math.min(1, t * 6, (1 - t) * 6)
			pts[k + 1] = { a.X + dx * t + nx * off, a.Z + dz * t + nz * off }
			if k > 0 then
				total += math.sqrt((pts[k + 1][1] - pts[k][1]) ^ 2 + (pts[k + 1][2] - pts[k][2]) ^ 2)
			end
		end
		return pts, total
	end
	local lo, hi = 0, d * 0.6
	for _ = 1, 16 do
		local mid = (lo + hi) / 2
		local _, total = build(mid)
		if total < target then lo = mid else hi = mid end
	end
	local pts, total = build((lo + hi) / 2)
	-- Grade follows the base ground (smoothed, pinned to both node heights, never steeper than MaxGrade):
	-- roads that cross then agree on one elevation instead of averaging two interpolated lines.
	local n, grade = #pts, Overworld.TerrainDef.Road.MaxGrade
	local y, s, fromStart = {}, { 0 }, { 0 }
	for k, p in pts do
		y[k] = Overworld.baseAt(p[1], p[2])
		if k > 1 then
			s[k] = math.sqrt((p[1] - pts[k - 1][1]) ^ 2 + (p[2] - pts[k - 1][2]) ^ 2)
			fromStart[k] = fromStart[k - 1] + s[k]
		end
	end
	local e0, e1 = a.Y - y[1], b.Y - y[n]
	for k = 1, n do
		local t = fromStart[k] / total
		y[k] += e0 * (1 - t) + e1 * t
	end
	for _ = 1, 30 do
		local prev = y[1]
		for k = 2, n - 1 do
			local cur = y[k]
			y[k] = (prev + 2 * cur + y[k + 1]) / 4
			prev = cur
		end
	end
	-- Reachable cone from both pinned ends, so the slope limit below cannot move an end.
	local function clampAt(k: number, v: number): number
		local sa, sb = fromStart[k], total - fromStart[k]
		return math.clamp(v, math.max(a.Y - grade * sa, b.Y - grade * sb), math.min(a.Y + grade * sa, b.Y + grade * sb))
	end
	y[1], y[n] = a.Y, b.Y
	for k = 2, n do y[k] = clampAt(k, math.clamp(y[k], y[k - 1] - grade * s[k], y[k - 1] + grade * s[k])) end
	for k = n - 1, 1, -1 do y[k] = clampAt(k, math.clamp(y[k], y[k + 1] - grade * s[k + 1], y[k + 1] + grade * s[k + 1])) end
	for k, p in pts do p[3] = y[k] end
	return pts
end

-- Overworld.luau road loop (win-128 deck rule: stone decks straight, rope-bridge routes ungraded). Structure builders run separately.
local deck = {}
for _, br in O.Blockout.Bridges do
	for _, k in br.Edges do
		local p, q = k:match("^(.-)>(.+)$")
		deck[k], deck[q .. ">" .. p] = br.Kind, br.Kind
	end
end
local function gradedPoints(e)
	local a, b = O.Nodes[e.A], O.Nodes[e.B]
	if T.Overlaid[e.A .. ">" .. e.B] then return nil end
	local carried = deck[e.A .. ">" .. e.B]
	if e.Kind ~= "shortcut" and carried ~= "rope" and not T.Underground[e.A] and not T.Underground[e.B] and not T.Scramble[e.A] and not T.Scramble[e.B] then
		local pts = roadPoints(a.Position, b.Position, e.Length, carried == "stone")
		local run = 0
		for k = 2, #pts do run += math.sqrt((pts[k][1] - pts[k - 1][1]) ^ 2 + (pts[k][2] - pts[k - 1][2]) ^ 2) end
		if math.abs(b.Position.Y - a.Position.Y) / run <= T.Road.MaxGrade then return pts, run end
	end
	return nil
end

-- Same footprint as onBed in test_overworld_terrain.luau.
local function onBed(x: number, z: number): boolean
	for _, r in B.Ramps do
		if r.Bed then
			local dx, dz = r.B.X - r.A.X, r.B.Z - r.A.Z
			local len = math.sqrt(dx * dx + dz * dz)
			local along = ((x - r.A.X) * dx + (z - r.A.Z) * dz) / len
			local side = math.abs((x - r.A.X) * dz - (z - r.A.Z) * dx) / len
			if along >= 0 and along <= len and side <= r.Width / 2 + 1 + r.Bed then return true end
		end
	end
	return false
end

local function sample(points, useGround)
	local out, run = {}, 0
	for i, a in points do
		if i == 1 then
			out[1] = lerp(a, a, 0)
			out[1].S = 0
		else
			local b = points[i - 1]
			local length = distance(a.X - b.X, a.Z - b.Z)
			local count = math.max(1, math.ceil(length / step))
			for j = 1, count do
				local p = lerp(b, a, j / count)
				p.S = run + length * j / count
				table.insert(out, p)
			end
			run += length
		end
	end
	for _, p in out do
		local h, _, channel, chasm = O.sampleAt(p.X, p.Z)
		p.Ground, p.Channel, p.Chasm = h, channel, chasm
		if useGround then p.Y = h end
		p.Delta = p.Y - h
		p.OnBed = onBed(p.X, p.Z)
		p.Region = O.regionAt(p.X, p.Y, p.Z) or "outside"
		p.Water = h < O.Frame.WaterY and chasm == 0
	end
	return out
end

local terrain = O.terrainData()
for _, pad in terrain.Pads do
	assert(not T.RoadOnly[pad.Id], "Road-only waypoint has a pad: " .. pad.Id)
end
local roads, byKey, allSamples, graphKeys = terrain.Roads, {}, {}, {}
for _, road in roads do byKey[key(road.A, road.B)] = road end
local checked = 0
for _, e in O.Edges do
	local id = key(e.A, e.B)
	graphKeys[id] = true
	local live = byKey[id]
	local pts, length = gradedPoints(e)
	assert((pts ~= nil) == (live ~= nil), "Road selection differs for " .. id)
	if not live then continue end
	assert(#pts == #live.Points and length == live.Length, "Road length differs for " .. id)
	local points = {}
	for i, p in pts do
		local actual = live.Points[i]
		assert(p[1] == actual[1] and p[2] == actual[2] and p[3] == actual[3], "Road points differ for " .. id)
		points[i] = point(p[1], p[3], p[2])
	end
	live = { Points = points, Samples = sample(points, false) }
	byKey[id] = live
	checked += 1
	for _, p in live.Samples do table.insert(allSamples, { Point = p, Edge = id }) end
end
assert(checked == #roads, "Some live roads have no matching graph edge")

local function nearest(x, z)
	local best, hit = math.huge, nil
	for _, entry in allSamples do
		local p = entry.Point
		local d = (x - p.X) ^ 2 + (z - p.Z) ^ 2
		if d < best then best, hit = d, entry end
	end
	return math.sqrt(best), hit
end

local structures = {}
local function addStructure(kind, def)
	local a, b = def.A, def.B
	if def.Kind == "stone" then
		a = point(a.X, O.heightAt(a.X, a.Z) + 1, a.Z)
		b = point(b.X, O.heightAt(b.X, b.Z) + 1, b.Z)
	elseif kind == "lift" then
		a = point(a.X, O.heightAt(a.X, a.Z), a.Z)
		b = point(b.X, O.heightAt(b.X, b.Z), b.Z)
	end
	table.insert(structures, { Kind = kind, Id = def.Id, A = a, B = b, Width = def.Width or 12, Edges = def.Edges })
end
for _, def in B.Bridges do addStructure("bridge", def) end
for _, def in B.Ramps do addStructure("ramp", def) end
for _, def in B.Lifts do addStructure("lift", def) end

local function carriedBy(e)
	local out = {}
	local id, reverse = key(e.A, e.B), key(e.B, e.A)
	for _, s in structures do
		if table.find(s.Edges, id) or (not graphKeys[reverse] and table.find(s.Edges, reverse)) then
			table.insert(out, s)
		end
	end
	return out
end

local function hasDeck(p, carriers)
	for _, s in carriers do
		if s.Kind == "lift" then continue end
		local d, t = project(p.X, p.Z, s.A, s.B)
		if d <= s.Width / 2 and math.abs(p.Y - lerp(s.A, s.B, t).Y) <= 6 then return true end
	end
	return false
end

-- Adjacent flags form one span. The count includes isolated samples.
local function spans(samples, flag, show)
	local first, current, peak, count = nil, nil, nil, 0
	for i = 1, #samples + 1 do
		local p = samples[i]
		local label, magnitude
		if p then label, magnitude = flag(p) end
		if current and current ~= label then
			show(current, samples[first], samples[i - 1], peak, i - first)
			first, current, peak = nil, nil, nil
		end
		if label then
			count += 1
			if not first then first, current, peak = i, label, p end
			local _, old = flag(peak)
			if magnitude and magnitude > old then peak = p end
		end
	end
	return count
end

local function pointAt(samples, s)
	if s <= 0 then return samples[1] end
	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		if s <= b.S and b.S > a.S then return lerp(a, b, (s - a.S) / (b.S - a.S)) end
	end
	return samples[#samples]
end

local function material(p)
	if not O.materialAt then return "unavailable" end
	local _, name = O.surfaceAt(p.X, p.Z)
	return O.Paint[name] or name
end

local totals = { Float = 0, Supported = 0, Buried = 0, Water = 0, Unexpected = 0, Boundary = 0, Missing = 0, Placeholder = 0, Gate = 0, Pin = 0 }
local function auditProfile(id, label, samples, e, carriers)
	local isRoad = label == "road"
	local maxGrade, gradeAt, maxGround, groundAt = 0, samples[1], 0, samples[1]
	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		local run = b.S - a.S
		if run == 0 or (isRoad and (a.OnBed or b.OnBed)) then continue end
		local grade, groundGrade = math.abs(b.Y - a.Y) / run, math.abs(b.Ground - a.Ground) / run
		if grade > maxGrade then maxGrade, gradeAt = grade, b end
		if groundGrade > maxGround then maxGround, groundAt = groundGrade, b end
	end
	print(string.format("ROUTE %s [%s] %.1f studs, %d samples, max line grade %.1f%% at %s, max ground grade %.1f%% at %s",
		id, label, samples[#samples].S, #samples, maxGrade * 100, xyz(gradeAt), maxGround * 100, xyz(groundAt)))

	local expected = { [e.Region] = true, [O.Nodes[e.A].Region] = true, [O.Nodes[e.B].Region] = true }
	spans(samples, function(p)
		-- The ramp profile checks the slab against the ground here.
		if isRoad and p.OnBed then return nil end
		if p.Delta > 6 then
			local kind = if isRoad and not hasDeck(p, carriers) then "unsupported float" else "supported float"
			return kind, p.Delta
		elseif p.Delta < -4 then
			return "buried", -p.Delta
		end
		return nil
	end, function(kind, a, b, peak, count)
		if isRoad and kind == "unsupported float" then totals.Float += count end
		if isRoad and kind == "supported float" then totals.Supported += count end
		if isRoad and kind == "buried" then totals.Buried += count end
		print(string.format("  HEIGHT %s %d samples %.1f studs %s to %s, peak %+.1f at %s (ground %.1f, chasm %.2f)",
			kind, count, b.S - a.S, xyz(a), xyz(b), peak.Delta, xyz(peak), peak.Ground, peak.Chasm))
	end)
	totals.Water += spans(samples, function(p)
		if p.Water then return if p.Y <= O.Frame.WaterY then "in water" else "above water" end
		return nil
	end, function(kind, a, b, _, count)
		print(string.format("  WATER %s %d samples %.1f studs %s to %s", kind, count, b.S - a.S, xyz(a), xyz(b)))
	end)
	totals.Unexpected += spans(samples, function(p)
		if not expected[p.Region] then return p.Region end
		return nil
	end, function(region, a, b, _, count)
		print(string.format("  REGION %s unexpected for %s, %d samples %s to %s", region, e.Region, count, xyz(a), xyz(b)))
	end)

	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		if a.Region == b.Region then continue end
		local lo, hi = 0, 1
		for _ = 1, 12 do
			local mid = (lo + hi) / 2
			local p = lerp(a, b, mid)
			if (O.regionAt(p.X, p.Y, p.Z) or "outside") == a.Region then lo = mid else hi = mid end
		end
		local at = a.S + (b.S - a.S) * (lo + hi) / 2
		local s0, s1 = math.max(0, at - 15), math.min(samples[#samples].S, at + 15)
		local left, right = pointAt(samples, s0), pointAt(samples, s1)
		local h0, h1 = O.heightAt(left.X, left.Z), O.heightAt(right.X, right.Z)
		local maxJump, prev = 0, h0
		for j = 1, 6 do
			local p = pointAt(samples, s0 + (s1 - s0) * j / 6)
			local h = O.heightAt(p.X, p.Z)
			maxJump, prev = math.max(maxJump, math.abs(h - prev)), h
		end
		totals.Boundary += 1
		print(string.format("  BORDER %s -> %s at %s, ground %+.1f over %.1f studs, largest 5-stud step %.1f, %s -> %s",
			a.Region, b.Region, xyz(lerp(a, b, (lo + hi) / 2)), h1 - h0, s1 - s0, maxJump, material(left), material(right)))
	end
end

local function reportPrimitive(s)
	local best, hit = math.huge, nil
	for _, entry in allSamples do
		local p = entry.Point
		local d
		if s.Kind == "lift" then
			d = math.min(distance(p.X - s.A.X, p.Z - s.A.Z), distance(p.X - s.B.X, p.Z - s.B.Z))
		else
			d = project(p.X, p.Z, s.A, s.B)
		end
		if d < best then best, hit = d, entry end
	end
	if best <= 60 then
		print(string.format("PRIMITIVE %s %s %s to %s, %.1f studs from %s", s.Kind, s.Id, xyz(s.A), xyz(s.B), best, hit.Edge))
	end
end

local function reportJoins(id, a, b, carriers)
	for _, s in carriers do
		if s.Kind == "lift" then return end
	end
	-- The shelf ramps join the rope deck at shared endpoints. The rim approaches are open ground.
	local unused, current, run, walk = table.clone(carriers), a, 0, 0
	local function add(p)
		local d = distance(p.X - current.X, p.Z - current.Z)
		run += d
		walk += distance(d, p.Y - current.Y)
		current = p
	end
	while #unused > 0 do
		local best, reverse, closest = nil, false, math.huge
		for i, s in unused do
			for j, p in { s.A, s.B } do
				local d = distance(p.X - current.X, p.Z - current.Z)
				if d < closest then best, reverse, closest = i, j == 2, d end
			end
		end
		local s = table.remove(unused, best)
		local first, last = if reverse then s.B else s.A, if reverse then s.A else s.B
		print(string.format("  JOIN %s to %s, %.1f studs %s -> %s", id, s.Id, closest, xyz(current), xyz(first)))
		add(first)
		add(last)
	end
	print(string.format("  JOIN %s to node, %.1f studs %s -> %s", id, distance(b.X - current.X, b.Z - current.Z), xyz(current), xyz(b)))
	add(b)
	print(string.format("  CROSSING %s, %.1f horizontal studs, %.1f studs along slopes and straight rim approaches", id, run, walk))
end

local mainProfiles = {}
for _, e in O.Edges do
	local id = key(e.A, e.B)
	local a, b = O.Nodes[e.A].Position, O.Nodes[e.B].Position
	local carriers, road = carriedBy(e), byKey[id]
	if road then
		auditProfile(id, "road", road.Samples, e, carriers)
		if e.Kind == "main" then mainProfiles[id] = road.Samples end
	elseif e.Kind == "main" or e.Kind == "alternate" then
		totals.Missing += 1
		print(string.format("NO ROAD %s [%s] %s to %s%s", id, e.Kind, xyz(a), xyz(b),
			if T.Underground[e.A] or T.Underground[e.B] then " (underground exclusion)" else ""))
		auditProfile(id, "direct terrain trace", sample({ a, b }, true), e, {})
	elseif #carriers == 0 then
		print(string.format("NO %s ROAD OR MAPPED CROSSING %s %s to %s", string.upper(e.Kind), id, xyz(a), xyz(b)))
	end
	for _, s in carriers do
		if s.Kind == "lift" then
			local da, ra = nearest(s.A.X, s.A.Z)
			local db, rb = nearest(s.B.X, s.B.Z)
			print(string.format("  LIFT %s %s station %s -> %s, %.1f studs skipped, road offsets %.1f (%s) and %.1f (%s)", id,
				s.Id, xyz(s.A), xyz(s.B), distance(s.B.X - s.A.X, s.B.Z - s.A.Z), da, ra.Edge, db, rb.Edge))
		else
			auditProfile(id, s.Kind .. " " .. s.Id, sample({ s.A, s.B }, false), e, {})
		end
	end
	if #carriers > 1 then reportJoins(id, a, b, carriers) end
end
for _, p in B.Portals do
	local pos = point(p.X, O.heightAt(p.X, p.Z), p.Z)
	local d, hit = nearest(p.X, p.Z)
	print(string.format("PORTAL %s %s faces %s, %.1f studs from %s (arch)", p.Id, xyz(pos), p.Faces, d, hit.Edge))
end
for _, s in structures do
	reportPrimitive(s)
	if #s.Edges == 0 then
		print(string.format("UNMAPPED %s %s %s to %s", s.Kind, s.Id, xyz(s.A), xyz(s.B)))
	end
end

local biomeRegistry, sliceRegistry = {}, {}
local function merge(into, modules, replace)
	for _, module in modules do
		for name, def in module do
			if replace or into[name] == nil then into[name] = def end
		end
	end
end
merge(biomeRegistry, {
	require("../src/shared/HeroKitRegistry"), require("../src/shared/AmberfallKitRegistry"),
	require("../src/shared/SaltreachKitRegistry"), require("../src/shared/FrostmereKitRegistry"),
	require("../src/shared/AshenKitRegistry"), require("../src/shared/RoutesKitRegistry"), require("../src/shared/PrecinctsKitRegistry"),
}, true)
merge(sliceRegistry, {
	require("../src/shared/SliceKitRegistry"), require("../src/shared/BellwoodKitRegistry"),
	require("../src/shared/BellwoodFarKitRegistry"), require("../src/shared/HeroKitRegistry"),
	require("../src/shared/VesperholdKitRegistry"), require("../src/shared/RoutesKitRegistry"),
}, false)
local function registered(def, name)
	local reg = biomeRegistry[name] or sliceRegistry[name]
	if not reg then return false end
	for _, sub in def.Subs do
		local entry = reg[name .. "__" .. sub.Name]
		if not entry or type(entry.MeshId) ~= "string" or entry.MeshId == "" then return false end
	end
	return true
end

local anchors, footprints = {}, {}
local function anchor(p) table.insert(anchors, p) end
local function footprint(p, radius)
	table.insert(footprints, { X = p.X, Z = p.Z, Radius = radius })
end
local function marker(p)
	if p.Kind == "Interior" or p.Kind == "Scatter" then return false end
	local name = string.lower(p.Id .. " " .. p.Piece)
	return p.Landmark or string.find(name, "shrine", 1, true) or string.find(name, "waystone", 1, true)
		or string.find(name, "pillar", 1, true) or string.find(name, "fragment", 1, true)
		or string.find(name, "colossal", 1, true) or string.find(name, "statuehead", 1, true)
end
local function footprintRadius(def, scale)
	return math.max(def.Radius or 0, distance(def.Size[1], def.Size[3]) / 2) * (scale or 1)
end
local function inspectPlacements(region, placements, pieces)
	for _, p in placements do
		local def = pieces[p.Piece]
		footprint(p, footprintRadius(def, p.Scale))
		if marker(p) then anchor(p) end
		if pieces ~= Biome.Pieces then continue end
		local d, hit = nearest(p.X, p.Z)
		local name = Biome.Slots[p.Piece] or def.Key or p.Piece
		local hero = if def.Key then Slice.Pieces[p.Piece] else nil
		if d <= 60 and not Biome.Assets[p.Piece] and not registered(def, name) and not (hero and registered(hero, p.Piece)) then
			totals.Placeholder += 1
			print(string.format("PLACEHOLDER %s/%s (%s) %s %.1f studs from %s near %s", region, p.Id, p.Piece, xyz(p),
				d, hit.Edge, xyz(hit.Point)))
		end
		local nameForGate = string.lower(p.Piece .. " " .. p.Id)
		if p.Road and d > 40 and (string.find(nameForGate, "gate", 1, true) or string.find(nameForGate, "door", 1, true)) then
			totals.Gate += 1
			print(string.format("OFF-ROAD GATE %s/%s %s %.1f studs from %s near %s", region, p.Id, xyz(p), d, hit.Edge, xyz(hit.Point)))
		end
	end
end
for _, region in Biome.Order do inspectPlacements(region, Biome.plan(region).Placements, Biome.Pieces) end
inspectPlacements("Forest", Slice.build().Placements, Slice.Pieces)

local function pin(id, p, category)
	local d, hit = nearest(p.X, p.Z)
	if d > 250 then
		totals.Pin += 1
		print(string.format("OFF-ROAD PIN %s %s %s %.1f studs from %s near %s", category, id, xyz(p), d, hit.Edge, xyz(hit.Point)))
	end
end
local function sortedKeys(t)
	local keys = {}
	for k in t do table.insert(keys, k) end
	table.sort(keys)
	return keys
end
for _, id in sortedKeys(O.Landmarks) do
	if T.RoadOnly[id] then continue end
	local entry = O.Landmarks[id]
	pin(id, entry.Position, "landmark")
	anchor(entry.Position)
	for _, box in entry.Silhouette do
		footprint(point(entry.Position.X + box[1], 0, entry.Position.Z + box[3]), distance(box[4], box[6]) / 2)
	end
end
for _, id in sortedKeys(Layout.Landmarks) do
	if T.RoadOnly[id] then continue end
	local entry = Layout.Landmarks[id]
	pin(id, entry.Origin, "layout landmark")
	anchor(entry.Origin)
	footprint(entry.Origin, entry.FootprintRadius)
end
for _, p in O.POIs do
	if T.RoadOnly[p.Id] then continue end
	pin(p.Id, p.Position, (if p.Hidden then "hidden " else "") .. p.Level)
	if p.Kind == "Temple" then anchor(p.Position) end
end
for _, a in O.Altars do anchor(a.Placement); footprint(a.Placement, 22) end
for _, e in O.EncounterSpots do footprint(e.Placement, 25) end
for _, s in B.Shelters do footprint(s, distance(s.W + 3, s.D + 3) / 2) end
for _, p in B.Portals do footprint(p, 13) end
footprint(B.ReturnGate, 13)
for _, s in structures do
	if s.Kind == "lift" then footprint(s.A, 9); footprint(s.B, 9) end
end

-- GothicMarch.dressMarch places these waystones in Vesperhold's local frame.
local gate = O.Vesperhold
for _, p in { { 8, 574 }, { -47, 292 } } do
	local angle = math.rad(gate.Yaw)
	local x = gate.X + math.cos(angle) * p[1] + math.sin(angle) * p[2]
	local z = gate.Z - math.sin(angle) * p[1] + math.cos(angle) * p[2]
	local here = point(x, O.heightAt(x, z), z)
	anchor(here)
	footprint(here, 4)
end

local function uncovered(p)
	for _, a in anchors do
		if (p.X - a.X) ^ 2 + (p.Y - a.Y) ^ 2 + (p.Z - a.Z) ^ 2 <= 150 ^ 2 then return nil end
	end
	return "gap"
end

local choices = {
	Forest = { { "Waystone", "Bell_Shrine_Roadside", 0.65 } },
	GoldenRavine = { { "Waystone", "Amber_Cairn", 1.5 }, { "Pillar", "Amber_Lantern_Stone", 1 } },
	AridBasin = { { "Fragment", "Basin_Statue_Head", 0.35 }, { "Pillar", "Salt_Pillar_Shrine_A", 0.7 }, { "Waystone", "Salt_Cairn", 1.5 } },
	Snowfields = { { "Waystone", "Frost_Cairn", 0.65 }, { "Pillar", "Snow_Ruin_Pillar", 1 } },
	MountainAscent = { { "Waystone", "Mtn_Wind_Cairn", 0.8 }, { "Pillar", "Snow_Ruin_Pillar", 1 } },
}
local function flatAndClear(x, z, r, h)
	for _, f in footprints do
		if (x - f.X) ^ 2 + (z - f.Z) ^ 2 < (r + f.Radius) ^ 2 then return false end
	end
	for _, s in structures do
		if s.Kind ~= "lift" and project(x, z, s.A, s.B) < r + s.Width / 2 then return false end
	end
	for i = 0, 7 do
		local angle = i * math.pi / 4
		local y, _, channel, chasm = O.sampleAt(x + math.cos(angle) * r, z + math.sin(angle) * r)
		if math.abs(y - h) > 1.2 or y <= O.Frame.WaterY or channel >= 0.5 or chasm >= 0.01 then return false end
	end
	return true
end

local proposals, proposedByRegion = 0, {}
local function proposal(samples, a, b, target)
	local start, stop = math.max(a.S, target - 150), math.min(b.S, target + 150)
	local best, score = nil, math.huge
	for i = 2, #samples - 1 do
		local p = samples[i]
		if p.S < start or p.S > stop or p.Water or math.abs(p.Delta) > 4 then continue end
		local prev, after = samples[i - 1], samples[i + 1]
		local dx, dz = after.X - prev.X, after.Z - prev.Z
		local run = distance(dx, dz)
		if run == 0 then continue end
		for _, offset in { 22, -22, 28, -28, 17, -17 } do
			local x, z = math.round(p.X - dz / run * offset), math.round(p.Z + dx / run * offset)
			local y, _, channel, chasm = O.sampleAt(x, z)
			if y <= O.Frame.WaterY or channel >= 0.5 or chasm >= 0.01 then continue end
			local region = O.regionAt(x, y, z)
			local types = choices[region]
			if not types or O.vesperholdWeight(x, z) > 0 then continue end
			local choice = types[(proposedByRegion[region] or 0) % #types + 1]
			local name, piece, scale = choice[1], choice[2], choice[3]
			local def = Biome.Pieces[piece] or Slice.Pieces[piece]
			local r = footprintRadius(def, scale)
			local checkR = math.ceil(r)
			local candidateScore = math.abs(p.S - target) + math.abs(math.abs(offset) - 22) / 4
			if candidateScore >= score or not flatAndClear(x, z, checkR, y) then continue end
			local d = math.huge
			for _, road in byKey do
				for k = 2, #road.Points do
					d = math.min(d, (project(x, z, road.Points[k - 1], road.Points[k])))
				end
			end
			if d < 15 or d > 30 or d - r <= T.Road.Half then continue end
			best = { X = x, Y = y, Z = z, Radius = r, Kind = name, Piece = piece, Scale = scale,
				Flat = checkR, Off = d, S = p.S, Edge = p.Edge, Region = region,
				Yaw = math.round(math.deg(math.atan2(p.X - x, p.Z - z))) }
			score = candidateScore
		end
	end
	return best
end

local function auditCourse(nodes, label, seen)
	local samples, run = {}, 0
	local function gaps()
		local ranked = {}
		spans(samples, uncovered, function(_, a, b)
			table.insert(ranked, { A = a, B = b, Length = b.S - a.S })
		end)
		table.sort(ranked, function(a, b) return a.Length > b.Length end)
		for _, gap in ranked do
			local a, b = gap.A, gap.B
			print(string.format("GAP %s %.1f studs %.1fs %s %s -> %s %s", label, gap.Length, gap.Length / speed,
				a.Edge, xyz(a), b.Edge, xyz(b)))
			if gap.Length < 650 then continue end
			local count = math.max(1, math.round(gap.Length / 750))
			local first = a.S + (gap.Length - (count - 1) * 750) / 2
			local previous = nil
			for i = 1, count do
				local target = if previous then previous + 750 else first + (i - 1) * 750
				local p = proposal(samples, a, b, target)
				if p then
					proposals += 1
					proposedByRegion[p.Region] = (proposedByRegion[p.Region] or 0) + 1
					previous = p.S
					footprint(p, p.Radius)
					print(string.format('  at("Route%s_%02d", "%s", %d, %d, %d, { Scale = %g, Ground = true, Flat = %d }), -- %s %s, %.1f off, Y %.1f',
						p.Kind, proposals, p.Piece, p.X, p.Z, p.Yaw, p.Scale, p.Flat, p.Region, p.Edge, p.Off, p.Y))
				else
					previous = nil
					for _, q in samples do
						if q.S >= target then
							print(string.format("  NO FLAT CLEAR SITE within 150 studs of %s %s", q.Edge, xyz(q)))
							break
						end
					end
				end
			end
		end
		samples, run = {}, 0
	end
	for i = 2, #nodes do
		local id = key(nodes[i - 1], nodes[i])
		local profile = mainProfiles[id]
		seen[id] = true
		if not profile then
			gaps()
			print("COVERAGE BREAK " .. id .. " has no graded road")
			continue
		end
		for j, original in profile do
			if j == 1 and #samples > 0 then continue end
			local p = table.clone(original)
			p.S, p.Edge = run + p.S, id
			table.insert(samples, p)
		end
		run += profile[#profile].S
	end
	gaps()
end

local coveredEdges = {}
auditCourse(O.LongRoute, "LongRoute", coveredEdges)
auditCourse({ "Altar_BambooShrine", "S1_HeadwaterGorge", "Altar_SnowRefuge", "S5_WhitePass", "M1_WhitePassFoot", "Altar_MountainRefuge" },
	"Frostmere branch", coveredEdges)
for _, e in O.Edges do
	if e.Kind == "main" then assert(coveredEdges[key(e.A, e.B)], "Add main edge to coverage: " .. key(e.A, e.B)) end
end

print(string.format("Summary: %d graded roads, %d road samples, %d missing main/alternate roads, %d unsupported float, %d supported float, %d buried, %d water, %d unexpected region samples, %d borders, %d placeholders, %d off-road gates, %d off-road pins, %d proposed rows.",
	#roads, #allSamples, totals.Missing, totals.Float, totals.Supported, totals.Buried, totals.Water, totals.Unexpected, totals.Boundary,
	totals.Placeholder, totals.Gate, totals.Pin, proposals))
