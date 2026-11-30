local O = require("../../src/shared/Overworld")
local B = require("../../src/shared/BiomeDressing")
local layout = require("./canyon_tomb_layout")
local result = layout(O, B)
local site = result.Site
local failures = 0
local function check(condition, name, details)
	print((if condition then "PASS " else "FAIL ") .. name .. " | " .. details)
	if not condition then
		failures += 1
	end
end

local function formatPoint(p)
	return string.format("(%.2f, %.2f, %.2f)", p[1], p[2], p[3])
end

local function distance(a, b)
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2)
end

local function polylineLength(points)
	local total = 0
	for i = 2, #points do
		total += distance(points[i - 1], points[i])
	end
	return total
end

local function geometry(part)
	local yaw, pitch, roll = math.rad(part.Yaw), math.rad(part.Pitch or 0), math.rad(part.Roll or 0)
	local ca, sa = math.cos(yaw), math.sin(yaw)
	local cp, sp = math.cos(pitch), math.sin(pitch)
	local cr, sr = math.cos(roll), math.sin(roll)
	local function rotate(x, y, z)
		local u, v, w = cr * x - sr * y, sr * x + cr * y, z
		local depth = sp * v + cp * w
		return { ca * u + sa * depth, cp * v - sp * w, -sa * u + ca * depth }
	end
	local axes = { rotate(1, 0, 0), rotate(0, 1, 0), rotate(0, 0, 1) }
	local half = { part.Size[1] / 2, part.Size[2] / 2, part.Size[3] / 2 }
	local function point(x, y, z)
		local p = rotate(x, y, z)
		return { part.Pos[1] + p[1], part.Pos[2] + p[2], part.Pos[3] + p[3] }
	end
	return { Part = part, Point = point, Axes = axes, Half = half }
end

-- Intersect a world-space vertical line with the part's oriented bounding box.
local function column(g, x, z)
	local p = g.Part.Pos
	local low, high = -math.huge, math.huge
	for i, axis in g.Axes do
		local offset = (x - p[1]) * axis[1] + (z - p[3]) * axis[3]
		if math.abs(axis[2]) < 1e-6 then
			if math.abs(offset) > g.Half[i] + 1e-6 then
				return nil
			end
		else
			local a = (-g.Half[i] - offset) / axis[2]
			local b = (g.Half[i] - offset) / axis[2]
			low = math.max(low, math.min(a, b))
			high = math.min(high, math.max(a, b))
		end
	end
	if low <= high + 1e-6 then
		return p[2] + low, p[2] + high
	end
	return nil
end

local all, byName, walkable = {}, {}, {}
local lower, upper = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
local avatarCount, cliffHeight = 0, 0
for _, part in result.Parts do
	local g = geometry(part)
	assert(not byName[part.Name], "Duplicate part name " .. part.Name)
	assert(math.min(table.unpack(part.Size)) > 0, "Invalid size " .. part.Name)
	table.insert(all, g)
	byName[part.Name] = g
	if part.Walkable then
		table.insert(walkable, g)
	end
	if part.Role == "avatar" and math.abs(part.Size[2] - 5.5) < 1e-6 then
		avatarCount += 1
	elseif part.Role == "cliff" then
		cliffHeight = math.max(cliffHeight, part.Size[2])
	end
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				local p = g.Point(x * g.Half[1], y * g.Half[2], z * g.Half[3])
				for i = 1, 3 do
					lower[i] = math.min(lower[i], p[i])
					upper[i] = math.max(upper[i], p[i])
				end
			end
		end
	end
end

local cliffLength = polylineLength(site.CliffLine)
check(cliffLength >= 400 and cliffLength <= 650, "cliff length",
	string.format("%.2f studs along wall polyline, %d surveyed knots", cliffLength, #site.CliffLine))
local frontage = byName[site.Frontage].Part.Size[1]
check(frontage >= 100 and frontage <= 160, "carved frontage", string.format("%.2f studs", frontage))
local approach, court = polylineLength(site.Approach), byName[site.Court].Part.Size[3]
check(approach + court >= 120 and approach + court <= 220, "approach plus court",
	string.format("%.2f studs (%.2f approach + %.2f court), approach descends %.2f",
		approach + court, approach, court, site.Approach[1][2] - site.Approach[#site.Approach][2]))

local function top(g)
	return g.Point(0, g.Half[2], 0)[2]
end

local maxRiser, minTread, stairCount = 0, math.huge, 0
local checkedStairs = {}
for _, flight in site.Stairs do
	local last = flight.StartY
	for _, name in flight.Names do
		local g = byName[name]
		assert(g.Part.Role == "stair" and g.Part.Walkable and not checkedStairs[name], "Invalid stair entry " .. name)
		maxRiser = math.max(maxRiser, math.abs(top(g) - last))
		minTread = math.min(minTread, g.Part.Size[3])
		last = top(g)
		stairCount += 1
		checkedStairs[name] = true
	end
end
for _, g in all do
	assert(g.Part.Role ~= "stair" or checkedStairs[g.Part.Name], "Unmeasured stair " .. g.Part.Name)
end
check(stairCount > 0 and maxRiser <= 1.2 + 1e-6 and minTread >= 2, "stairs",
	string.format("%d steps in %d flights, max riser %.2f, min tread %.2f studs",
		stairCount, #site.Stairs, maxRiser, minTread))
local lintel = byName[site.Door.Lintel]
local door = lintel.Part.Pos[2] - lintel.Half[2] - top(byName[site.Door.Floor])
check(door >= 10 and door <= 14, "door clearance", string.format("%.2f studs", door))

-- A part can bear on terrain or on a part with a continuous support path to terrain.
local samples = { -0.98, -0.50, 0, 0.50, 0.98 }
local maxBurial, maxRawGap, maxCliffRelief = 0, 0, 0
local deepestPart = ""
local supported, contact = {}, {}
for _, g in all do
	local part = g.Part
	contact[g] = {}
	local nearTerrain = math.huge
	for _, x in samples do
		for _, z in samples do
			local p = g.Point(x * g.Half[1], -g.Half[2], z * g.Half[3])
			-- A wedge has a flat base, but its raised top is represented by the box envelope.
			local bottom, highest = column(g, p[1], p[3])
			local ground = O.heightAt(p[1], p[3])
			local delta = bottom - ground
			nearTerrain = math.min(nearTerrain, delta)
			if part.Role == "cliff" then
				maxCliffRelief = math.max(maxCliffRelief, highest - ground)
			elseif -delta > maxBurial then
				maxBurial, deepestPart = -delta, part.Name
			end
			table.insert(contact[g], { p[1], bottom, p[3] })
		end
	end
	if part.Role ~= "cliff" then
		maxRawGap = math.max(maxRawGap, nearTerrain)
	end
	supported[g] = nearTerrain <= 2
end
local changed = true
while changed do
	changed = false
	for _, g in all do
		if not supported[g] then
			for _, other in all do
				if supported[other] and other.Part.Shape == "Block" then
					for _, p in contact[g] do
						local base, surface = column(other, p[1], p[3])
						if base and base < p[2] - 0.05 and surface >= p[2] - 0.10 then
							supported[g], changed = true, true
							break
						end
					end
				end
				if supported[g] then
					break
				end
			end
		end
	end
end

local floating = {}
for _, g in all do
	if g.Part.Role ~= "cliff" and not supported[g] then
		table.insert(floating, g.Part.Name)
	end
end
check(#floating == 0 and maxBurial <= 40, "terrain and structural support",
	string.format("%d unsupported parts (2-stud terrain tolerance), max supported base above terrain %.2f, max burial %.2f (%s), max cliff relief %.2f, tallest cliff piece %.2f%s",
		#floating, maxRawGap, maxBurial, deepestPart, maxCliffRelief, cliffHeight,
		if #floating == 0 then "" else ", unsupported: " .. table.concat(floating, ", ")))

local function rectangle(g)
	local x, z, y = g.Half[1], g.Half[3], g.Half[2]
	return { g.Point(-x, y, -z), g.Point(x, y, -z), g.Point(x, y, z), g.Point(-x, y, z) }
end

local function side(p, a, b)
	return (b[1] - a[1]) * (p[3] - a[3]) - (b[3] - a[3]) * (p[1] - a[1])
end

local function overlap(a, b)
	local polygon = a
	for i, start in b do
		local finish = b[i % #b + 1]
		local clipped = {}
		for j, p in polygon do
			local q = polygon[j % #polygon + 1]
			local dp, dq = side(p, start, finish), side(q, start, finish)
			if dp >= -1e-6 then
				table.insert(clipped, p)
			end
			if (dp >= -1e-6) ~= (dq >= -1e-6) then
				local t = dp / (dp - dq)
				table.insert(clipped, { p[1] + (q[1] - p[1]) * t, 0, p[3] + (q[3] - p[3]) * t })
			end
		end
		polygon = clipped
	end
	return polygon
end

local function topAt(g, x, z)
	local normal = g.Axes[2]
	local p = g.Point(0, g.Half[2], 0)
	return p[2] - ((x - p[1]) * normal[1] + (z - p[3]) * normal[3]) / normal[2]
end

local function connected(a, b)
	local shared = overlap(a.Footprint, b.Footprint)
	local clear = {}
	local function clearAt(x, z)
		local first, second = topAt(a, x, z), topAt(b, x, z)
		return math.abs(first - second) <= 1.2 + 1e-6 and O.heightAt(x, z) < math.min(first, second)
	end
	for i, p in shared do
		local q = shared[i % #shared + 1]
		local steps = math.max(1, math.ceil(distance(p, q)))
		for j = 0, steps do
			local x = p[1] + (q[1] - p[1]) * j / steps
			local z = p[3] + (q[3] - p[3]) * j / steps
			if clearAt(x, z) then
				table.insert(clear, { x, 0, z })
			end
		end
	end
	for i, p in clear do
		for j = i + 1, #clear do
			local q = clear[j]
			if distance(p, q) >= 2 and clearAt((p[1] + q[1]) / 2, (p[3] + q[3]) / 2) then
				return true
			end
		end
	end
	return false
end

for _, g in walkable do
	g.Footprint = rectangle(g)
end
local start = byName[site.RoadStart]
local queue, previous = { start }, { [start] = start }
local index = 1
while index <= #queue do
	local from = queue[index]
	index += 1
	for _, to in walkable do
		if not previous[to] and connected(from, to) then
			previous[to] = from
			table.insert(queue, to)
		end
	end
end

local function routeTo(goal)
	local node = byName[goal]
	local chain = {}
	while node and node ~= start do
		table.insert(chain, 1, node.Part.Name)
		node = previous[node]
	end
	if node then
		table.insert(chain, 1, start.Part.Name)
		return chain
	end
	return {}
end

local route, exit = routeTo(site.Crypt), routeTo(site.Shortcut)
local minClearance, lowest = math.huge, ""
for _, name in route do
	local g = byName[name]
	for _, x in { -1, 0, 1 } do
		for _, z in samples do
			local p = g.Point(x, g.Half[2], z * g.Half[3])
			local clearance = p[2] - O.heightAt(p[1], p[3])
			if clearance < minClearance then
				minClearance, lowest = clearance, name
			end
		end
	end
end
check(#route > 0 and #exit > #route and minClearance >= 0, "road to crypt and shortcut",
	string.format("BFS on oriented walkable top footprints (overlap or shared stair edge >= 2 studs, rise <= 1.2), %d/%d surfaces reached, %d to crypt, %d to exit, min centre-strip terrain clearance %.2f (%s)",
		#queue, #walkable, #route, #exit, minClearance, lowest))
if #route > 0 then
	local checkpoints = { site.RoadStart, site.Court, site.Door.Floor, "VestibuleFloor", "BurialHallFloor", site.Crypt, site.Shortcut }
	local seen = {}
	for _, name in exit do
		seen[name] = true
	end
	local reached = {}
	for _, name in checkpoints do
		if seen[name] then
			table.insert(reached, name)
		end
	end
	print("Route " .. table.concat(reached, " -> "))
end

local function obstruction(eye, aim, targetPart)
	local steps = math.ceil(distance(eye, aim) * 2)
	for i = 1, steps - 1 do
		local t = i / steps
		local x, y, z = eye[1] + (aim[1] - eye[1]) * t,
			eye[2] + (aim[2] - eye[2]) * t, eye[3] + (aim[3] - eye[3]) * t
		if O.heightAt(x, z) > y then
			return "terrain"
		end
		for _, g in all do
			if g.Part.Role ~= "avatar" and g.Part.Name ~= targetPart then
				local low, high = column(g, x, z)
				if low and low < y and high > y then
					return g.Part.Name
				end
			end
		end
	end
	return "clear"
end

local rim = result.Cameras.OppositeRim.Eye
local guardiansVisible = 0
for _, name in { "GuardianHead_North", "GuardianHead_South" } do
	local head = byName[name]
	if obstruction(rim, head.Point(0, 0, -head.Half[3] - 0.2), name) == "clear" then
		guardiansVisible += 1
	end
end
local threshold = byName[site.Door.Floor]
local doorTarget = threshold.Point(0, threshold.Half[2] + door / 2, -threshold.Half[3])
local rimDoor = obstruction(rim, doorTarget)
local bendDoor = obstruction(result.Cameras.LastBend.Eye, doorTarget)
local footDoor = obstruction(result.Cameras.StairFoot.Eye, doorTarget)
local porticoDoor = obstruction(result.Cameras.Portico.Eye, doorTarget)
check(guardiansVisible == 2 and rimDoor ~= "clear" and bendDoor == "clear" and footDoor == "clear" and porticoDoor == "clear",
	"sampled sightlines", string.format("OppositeRim %d/2 guardian heads, door occluded by %s, door from LastBend %s, StairFoot %s, Portico %s",
		guardiansVisible, rimDoor, bendDoor, footDoor, porticoDoor))

check(avatarCount >= 5, "avatar stand-ins", string.format("%d figures at 5.50 studs", avatarCount))
check(#result.Parts < 600, "part count", string.format("%d parts", #result.Parts))
print("Site " .. formatPoint(site.Centre) .. ", bbox " .. formatPoint(lower) .. " to " .. formatPoint(upper))
for _, name in { "OppositeRim", "LastBend", "StairFoot", "Portico" } do
	local cam = result.Cameras[name]
	print(string.format("Camera %s Eye %s Aim %s", name, formatPoint(cam.Eye), formatPoint(cam.Aim)))
end
print(string.format("%d failed checks", failures))
assert(failures == 0, "Canyon Tomb blockout checks failed")
