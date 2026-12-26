--!nonstrict
-- Expansion M4-01: the Twin Sentinels' court on the reserved Forest site (decision D9). The archived duo returns behind a
-- shut gate that only the server opens, and only for a player who has felled Grandmaster Shen. Offline checks: the site
-- survey, the Bellwood overlap, registration, the fight's fit, the dressing, the objective, WorldService's real gate
-- functions (cut from source) on stub players, and AIService.SetBossTargets on both partners. Not a Studio run: the Play
-- probe is tools/probes/m4_01_court.luau.
-- Run: python3 tools/lune_compat.py tools/test_twins_court.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local O = require("../src/shared/Overworld")
local L = require("../src/shared/LandmarkLayout")
local World = require("../src/shared/WorldDefinitions")
local Bodies = require("../src/shared/BossBodies")
local Catalog = require("../src/shared/BossAttackCatalog")
local Weapons = require("../src/simulation/WeaponSchema")
local BossRules = require("../src/shared/BossEncounterRules")
local LakeRules = require("../src/shared/ShenLakeRules")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function src(path: string): string return fs.readFile(path) end
local function has(path: string, text: string): boolean return string.find(src(path), text, 1, true) ~= nil end
local function count(t) local n = 0 for _ in t do n += 1 end return n end
local function flat(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) end

local court = O.Courts and O.Courts.TwinSentinels
check("the court is data in Overworld", court ~= nil)
if not court then
	print(string.format("twins court: %d passed, %d failed", passed, failed))
	error("twins court regression failed")
end
local A, gate, F = court.Arena, court.Gate, court.Floor
local crown = O.Courts.AzureWyrm
local c, hx, hz = A.Center, A.Size.X / 2, A.Size.Z / 2
local ring = O.CourtRing
local notes = {}

-- M4-01 survey, from Bamboo Shrine to the gate approach.
local shrineRoute = {
	{ -2600, -3600 }, { -2560, -3550 }, { -2500, -3490 }, { -2470, -3430 }, { -2430, -3370 }, { -2370, -3380 },
	{ -2310, -3430 }, { -2280, -3370 }, { -2250, -3330 }, { -2190, -3330 }, { -2130, -3330 }, { -2070, -3270 },
	{ -2050, -3210 }, { -2050, -3150 }, { -2050, -3090 }, { -2050, -3030 }, { -2030, -2980 }, { -1970, -2980 },
	{ -1900, -2980 },
}
local function closestOnShrineRoute(x: number, z: number)
	local nearest, leg, px, pz = math.huge, 0, 0, 0
	for i = 1, #shrineRoute - 1 do
		local a, b = shrineRoute[i], shrineRoute[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
		local qx, qz = a[1] + t * dx, a[2] + t * dz
		local distance = math.sqrt((x - qx) ^ 2 + (z - qz) ^ 2)
		if distance < nearest then nearest, leg, px, pz = distance, i, qx, qz end
	end
	return nearest, leg, px, pz
end

-- 1. Survey: the ground before the court's pads (sampleAt with them left out), and the terrace the pads make.
do
	local D = O.terrainData()
	local without, mine = {}, 0
	for _, p in D.Pads do
		if type(p.Id) == "string" and string.sub(p.Id, 1, 19) == "Court_TwinSentinels" then mine += 1 else table.insert(without, p) end
	end
	check("the court's three pads are in the terrain", mine == 3)
	local lo, hi, sum, n = math.huge, -math.huge, 0, 0
	for x = c.X - hx, c.X + hx, 20 do
		for z = c.Z - hz, c.Z + hz, 20 do
			local h = O.sampleAt(x, z, without)
			lo, hi, sum, n = math.min(lo, h), math.max(hi, h), sum + h, n + 1
		end
	end
	local centre = O.sampleAt(c.X, c.Z, without)
	table.insert(notes, string.format("survey before the pads: centre %.1f, %.1f..%.1f, mean %.1f over %d x %d", centre, lo, hi, sum / n, A.Size.X, A.Size.Z))
	check("the floor sits near the site's own centre height", math.abs(court.PadY - centre) < 3)
	check("fill under the terrace at most 75 studs", court.PadY - lo <= 75)
	check("cut into the east slope at most 40 studs", hi - court.PadY <= 40)
	local level = true
	for x = c.X - hx - 6, c.X + hx + 6, 6 do
		for z = c.Z - hz - 6, c.Z + hz + 6, 6 do
			level = level and math.abs(O.heightAt(x, z) - court.PadY) < 0.05
		end
	end
	check("the terrace is level at PadY out to the walls' pad margin", level)
	local wayLevel = true
	for _, p in court.Pads do
		for x = p.X - p.HX, p.X + p.HX, 5 do
			for z = p.Z - p.HZ, p.Z + p.HZ, 5 do wayLevel = wayLevel and math.abs(O.heightAt(x, z) - court.PadY) < 0.05 end
		end
	end
	check("forecourt and way are level at PadY", wayLevel)
	check("pad two under the floor (voxel surface)", court.PadY == F - 2)
	local _, clueLeg, routeX, routeZ = closestOnShrineRoute(court.Clue.X, court.Clue.Z)
	local walk = { { routeX, routeZ } }
	for i = clueLeg + 1, #shrineRoute do table.insert(walk, shrineRoute[i]) end
	table.insert(walk, { gate.Placement.X, gate.Placement.Z + ring })
	local worstGrade = 0
	for i = 1, #walk - 1 do
		local a, b = walk[i], walk[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local length = math.sqrt(dx * dx + dz * dz)
		local n = math.ceil(length / 4)
		local last = O.heightAt(a[1], a[2])
		for k = 1, n do
			local h = O.heightAt(a[1] + dx * k / n, a[2] + dz * k / n)
			worstGrade = math.max(worstGrade, math.abs(h - last) / (length / n))
			last = h
		end
	end
	table.insert(notes, string.format("Bamboo Shrine route from clue to gate: steepest grade %.3f", worstGrade))
	check("clue to gate stays at or below grade 0.35", worstGrade <= 0.35)
	-- Every solid piece's foot stays within a stud of the ground under it (the far stair's tiers sit on the cut slope).
	local worstFoot, worstName = 0, ""
	for _, piece in O.courtDressing("TwinSentinels") do
		if piece.Solid then
			local foot = piece.At.Y - piece.Size[2] / 2
			for _, dx in { -0.5, 0.5 } do
				for _, dz in { -0.5, 0.5 } do
					local surface = O.heightAt(piece.At.X + dx * piece.Size[1], piece.At.Z + dz * piece.Size[3]) + 2
					if foot - surface > worstFoot then worstFoot, worstName = foot - surface, piece.Name end
				end
			end
		end
	end
	table.insert(notes, string.format("solid dressing feet: worst %.2f over the surface (%s)", worstFoot, worstName))
	check("no solid dressing floats more than a stud", worstFoot <= 1)
	local inset = math.huge
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do inset = math.min(inset, O.edgeInset(c.X + sx * (hx + ring + 6), c.Z + sz * (hz + ring + 6))) end
	end
	table.insert(notes, string.format("world-edge inset at the outer wall corners: %.0f", inset))
	check("the outer walls stand clear of the world edge's rise (inset >= 40)", inset >= 40)
end

-- 2. Bellwood and reserved-site clearance.
do
	local bw = L.Landmarks.Bellwood
	local tb = bw.TerrainBox
	local x0, x1 = c.X - hx - ring - 6, c.X + hx + ring + 6
	local z0, z1 = c.Z - hz - ring - 30, c.Z + hz + ring + 6
	for _, p in court.Pads do z1 = math.max(z1, p.Z + p.HZ) end
	local dx = math.max(tb.X0 - x1, x0 - tb.X1, 0)
	local dz = math.max(tb.Z0 - z1, z0 - tb.Z1, 0)
	local gap = math.sqrt(dx * dx + dz * dz)
	local ellipse = math.huge
	for x = x0, x1, 20 do
		for z = z0, z1, 20 do ellipse = math.min(ellipse, L.basinEllipse(bw, x, z, bw.Basin.Thick + 300)) end
	end
	local temple = L.templeSpot(bw, bw.Basin.ColossalTemple)
	local towers = L.gateSpot(bw)
	table.insert(notes, string.format("Bellwood: TerrainBox gap %.0f, basin ellipse min %.2f, temple foot %.0f, gate towers %.0f",
		gap, ellipse, flat(temple, c), flat(towers, c)))
	check("court, forecourt and way 1000+ studs clear of the Bellwood TerrainBox", gap >= 1000)
	check("outside the basin with a 300-stud pad", ellipse >= 1)
	check("2000+ studs from the colossal temple and the gate towers", flat(temple, c) >= 2000 and flat(towers, c) >= 2000)
	local clue = court.Clue
	local clueDX = math.max(tb.X0 - clue.X, clue.X - tb.X1, 0)
	local clueDZ = math.max(tb.Z0 - clue.Z, clue.Z - tb.Z1, 0)
	check("the clue is 1000+ studs clear of the Bellwood TerrainBox", math.sqrt(clueDX * clueDX + clueDZ * clueDZ) >= 1000)
	-- Nothing else stands on the site.
	local clear = true
	local function away(p) return p.X < x0 - 20 or p.X > x1 + 20 or p.Z < z0 - 20 or p.Z > z1 + 20 end
	for _, a in O.Altars do clear = clear and away(a.Placement) end
	for _, nd in O.Nodes do clear = clear and away(nd.Position) end
	for _, p in O.POIs do clear = clear and away(p.Position) end
	for _, s in O.EncounterSpots do clear = clear and away(s.Placement) end
	for _, m in O.Minibosses do clear = clear and away(m.Placement) end
	check("no altar, node, POI, encounter or miniboss on the court's footprint", clear)
end

-- R-03. The Bamboo Shrine route marker and its footing.
do
	local clue = court.Clue
	check("R-03 the clue anchor is within 4 studs of the Bamboo Shrine route", closestOnShrineRoute(clue.X, clue.Z) <= 4)
	local grounds = gate.Grounds
	local wallHX, wallHZ = grounds.Size.X / 2, grounds.Size.Z / 2
	local grounded = math.abs(clue.Y - (O.heightAt(clue.X, clue.Z) + 2)) <= 1
	local outside = math.abs(clue.X - grounds.Center.X) > wallHX or math.abs(clue.Z - grounds.Center.Z) > wallHZ
	local oldClear, routeClear = true, true
	local pieces, worstFoot = {}, 0
	for _, piece in O.courtDressing("TwinSentinels") do
		local name = piece.Name
		if name == "ClueStandard" or name == "ClueCloth" or name == "WheelStone" then
			pieces[name] = (pieces[name] or 0) + 1
			local at, size = piece.At, piece.Size
			local yaw = math.rad(at.Yaw)
			local cs, sn = math.cos(yaw), math.sin(yaw)
			local ex = (math.abs(cs) * size[1] + math.abs(sn) * size[3]) / 2
			local ez = (math.abs(sn) * size[1] + math.abs(cs) * size[3]) / 2
			local radius = math.sqrt(size[1] ^ 2 + size[3] ^ 2) / 2
			outside = outside and (math.abs(at.X - grounds.Center.X) > wallHX + ex or math.abs(at.Z - grounds.Center.Z) > wallHZ + ez)
			oldClear = oldClear and flat(at, { X = -1790, Z = -2766 }) >= 30 + radius
			routeClear = routeClear and closestOnShrineRoute(at.X, at.Z) >= 5 + radius
			if name ~= "ClueCloth" then
				local foot = at.Y - size[2] / 2
				for _, corner in { { 0, 0 }, { -0.5, -0.5 }, { -0.5, 0.5 }, { 0.5, -0.5 }, { 0.5, 0.5 } } do
					local dx, dz = corner[1] * size[1], corner[2] * size[3]
					local surface = O.heightAt(at.X + dx * cs + dz * sn, at.Z - dx * sn + dz * cs) + 2
					worstFoot = math.max(worstFoot, math.abs(foot - surface))
				end
			end
		end
	end
	table.insert(notes, string.format("Bamboo Shrine clue: largest footing-to-surface gap %.2f studs", worstFoot))
	check("R-03 two standards, two cloths and one wheel stone", pieces.ClueStandard == 2 and pieces.ClueCloth == 2 and pieces.WheelStone == 1)
	check("R-03 the clue anchor and solid feet are within a stud of written ground", grounded and worstFoot <= 1)
	check("R-03 the clue and its pieces are outside the outer walls' footprint", outside)
	check("R-03 the old clue spot is clear for 30 studs", oldClear)
	check("R-03 the clue pieces leave 5 studs clear beside the route centreline", routeClear)
end

-- 3. Registration: one live boss on the court, its gate, trigger, bounds and both spawns together.
do
	local tw = World.Bosses.TwinSentinels
	check("the Twin Sentinels are live in the Forest", tw.Inactive == nil and tw.Region == "Forest" and tw.Region == court.Region)
	check("their fight is the court's", tw.Arena == court.Arena and tw.Spawn == court.Spawn and tw.FogGate == gate.Id)
	check("the court gate is a court gate, never a fog gate", World.CourtGates[gate.Id] == gate and rawget(World.FogGates, gate.Id) == nil)
	check("a boss's FogGate id still resolves through World.FogGates", World.FogGates[tw.FogGate] == gate)
	check("the gate asks for Shen", gate.Court == true and gate.Requires == "GrandmasterShen" and court.Requires == gate.Requires and gate.Boss == "TwinSentinels")
	check("Shen's lake stays the one fog gate", count(World.FogGates) == 1 and World.FogGates.Gate_BellwoodLake ~= nil and World.FogGates.Gate_AshColosseum == nil)
	local wyrm = World.Bosses.AzureWyrm
	check("one court gate per court", count(World.CourtGates) == count(O.Courts))
	check("the Azure Wyrm is live at the open Storm Crown", wyrm.Inactive == nil and wyrm.Arena == crown.Arena
		and crown.OpenRim == true and crown.Arena.OpenSky == true and wyrm.FogGate == crown.Gate.Id)
	check("the Storm Crown gate is only registered as a court gate", World.CourtGates[crown.Gate.Id] == crown.Gate
		and World.FogGates[crown.Gate.Id] == crown.Gate and rawget(World.FogGates, crown.Gate.Id) == nil)
	local others = 0
	for id, boss in World.Bosses do
		if id ~= "GrandmasterShen" and not O.Courts[id] then
			others += 1
			check(id .. " stays archived", boss.Inactive == true)
		end
	end
	check("every boss without a court stays archived", others == count(World.Bosses) - count(O.Courts) - 1)
	local function inArena(p) return World.contains(A, p.X, p.Y, p.Z) end
	local tc, ts = gate.Trigger.Center, gate.Trigger.Size
	check("trigger inside the court", inArena({ X = tc.X - ts.X / 2, Y = tc.Y, Z = tc.Z - ts.Z / 2 }) and inArena({ X = tc.X + ts.X / 2, Y = tc.Y, Z = tc.Z + ts.Z / 2 - 0.01 }))
	check("Inside is in the court, Outside is not", inArena(gate.Inside) and not inArena(gate.Outside))
	check("the gate stands on the north wall line", gate.Placement.Z == c.Z + hz and math.abs(gate.Placement.X - c.X) < 1e-6)
	check("both spawns stand in the court on its floor", inArena(court.Spawn) and inArena(court.PartnerSpawn) and court.Spawn.Y == F + 3 and court.PartnerSpawn.Y == F + 3)
	check("Inside and Outside stand on the floor", gate.Inside.Y == F + 3 and gate.Outside.Y == F + 3)
	local home = CF.new(court.Spawn.X, court.Spawn.Y, court.Spawn.Z) * CF.Angles(0, math.rad(court.Spawn.Yaw), 0)
	local ox = (home * CF.new(16, 0, 0)).Position
	check("the Iron Ox spawns on PartnerSpawn (Spawn * 16 studs)", math.abs(ox.X - court.PartnerSpawn.X) < 1e-3 and math.abs(ox.Z - court.PartnerSpawn.Z) < 1e-3)
	check("AIService still places the partner 16 studs off", has("src/server/Services/AIService.luau", "home * CFrame.new(16, 0, 0)"))
	check("the reserved site record matches the court", O.ReservedArenas.TwinSentinels.Arena.Center.X == c.X and O.ReservedArenas.TwinSentinels.Arena.Size.Z == A.Size.Z)
	-- C-03 (D17): AR02's 240 x 280, grown south so the gate face, forecourt and way did not move.
	local R = O.ReservedArenas.TwinSentinels.Arena
	check("C-03 the court is 240 x 280 on its own fill spacing of 70", A.Size.X == 240 and A.Size.Z == 280 and A.FillSpacing == 70)
	check("C-03 the reserved box is the court's whole footprint", R.Center.X == c.X and R.Center.Z == c.Z and R.Size.X == A.Size.X and R.Size.Z == A.Size.Z)
	check("C-03 the gate face stayed at Z -3000", c.Z + hz == -3000 and gate.Placement.Z == -3000)
	check("C-03 the grounds run to the outer walls' backs", gate.Grounds.Center.Z == c.Z and gate.Grounds.Size.X == A.Size.X + 2 * (ring + 6)
		and gate.Grounds.Size.Z == A.Size.Z + 2 * (ring + 6))
	local pad
	for _, p in court.Pads do if p.Id == "Arena" then pad = p end end
	check("C-03 the arena pad runs 2 past the outer walls' backs", pad and pad.Z == c.Z and pad.HX == hx + ring + 8 and pad.HZ == hz + ring + 8)
end

-- 4. Fit: both fighters, the Iron Charge, the lunges against each wall and the camera boom.
do
	local margin = 12 -- BossMotion.clamp keeps every lunge aim this far inside the arena
	check("BossMotion clamps 12 inside the arena", has("src/server/Services/BossMotion.luau", "c.X - s.X / 2 + 12, c.X + s.X / 2 - 12"))
	local bx0, bx1, bz0, bz1 = c.X - hx + margin, c.X + hx - margin, c.Z - hz + margin, c.Z + hz - margin
	local function inClamp(x, z) return x >= bx0 and x <= bx1 and z >= bz0 and z <= bz1 end
	local charge
	for _, move in Catalog.Ox or Catalog.Bull or {} do if move.Id == "IronCharge" then charge = move end end
	if not charge then
		for _, list in Catalog do
			if type(list) == "table" then for _, move in list do if type(move) == "table" and move.Id == "IronCharge" then charge = move end end end
		end
	end
	local reach = if charge then charge.Radius else 28
	check("the Iron Charge is the 28-stud shield charge (9 Dec bound cap)", charge ~= nil and reach == 28)
	local fits = true
	for _, sp in { court.Spawn, court.PartnerSpawn } do
		for k = 0, 7 do
			local a = k * math.pi / 4
			fits = fits and inClamp(sp.X + math.cos(a) * reach, sp.Z + math.sin(a) * reach)
		end
	end
	check("a full charge from either spawn, any heading, ends unclamped", fits)
	check("the charge fits across the court both ways with the clamp", (bx1 - bx0) >= 2 * reach and (bz1 - bz0) >= 2 * reach)
	-- A lunge on a player pinned at the clamp edge: Zhao's close-in and the Ox's flank stay inside the walls.
	local stop = Weapons.get("Guandao").Light[1].Reach * 0.6
	local gap = 2.5 * (1.2 + 1.7)
	local body = 4 -- a scaled Twin's half width, generous
	local worst = math.huge
	local edges = { { c.X, bz1 }, { c.X, bz0 }, { bx0, c.Z }, { bx1, c.Z }, { bx0, bz0 }, { bx1, bz1 }, { bx0, bz1 }, { bx1, bz0 } }
	for _, e in edges do
		local px, pz = e[1], e[2]
		local zx, zz = Bodies.closeIn(c.X, c.Z, px, pz, stop)
		local fx, fz = Bodies.flank(c.X + 5, c.Z - 3, px, pz, stop, zx, zz, gap)
		for _, p in { { zx, zz }, { fx, fz } } do
			local inside = math.min(p[1] - (c.X - hx), (c.X + hx) - p[1], p[2] - (c.Z - hz), (c.Z + hz) - p[2])
			worst = math.min(worst, inside)
		end
	end
	table.insert(notes, string.format("lunge ends against the walls: nearest %.1f inside", worst))
	check("every wall lunge ends with the body inside the walls", worst - body >= 0)
	check("BossMotion still flanks through Bodies.flank", has("src/server/Services/BossMotion.luau", "Bodies.flank(at.X, at.Z, aim.X, aim.Z, stop, o.X, o.Z, Motion.duoGap(e, partner))"))
	-- The camera: a player at the clamp edge with the boom at full length outward meets no solid dressing.
	local camera = src("src/client/Controllers/CameraController.luau")
	local maxBoom = tonumber(string.match(camera, "local MIN_DISTANCE, MAX_DISTANCE = %d+, (%d+)"))
	check("camera boom length read", maxBoom ~= nil)
	check("the boom (+ shoulder) clears to the solid dressing", maxBoom ~= nil and margin + ring >= maxBoom + 2)
end

-- 5. Dressing: primitives and kit parts only, nothing solid in a fight lane, inlays flush.
do
	local list = O.courtDressing("TwinSentinels")
	local again = O.courtDressing("TwinSentinels")
	check("the dressing is deterministic", #list == #again and #list > 40)
	local solidOut, inlayOk, wayClear, meshes = true, true, true, 0
	local cheeks = {}
	local way
	for _, p in court.Pads do if p.Id == "Way" then way = p end end
	local laneX0, laneX1 = way.X - way.HX, way.X + way.HX
	for _, piece in list do
		local x, z, sx, sz = piece.At.X, piece.At.Z, piece.Size[1], piece.Size[3]
		local yaw = math.rad(piece.At.Yaw or 0)
		local ex = math.abs(math.cos(yaw)) * sx / 2 + math.abs(math.sin(yaw)) * sz / 2
		local ez = math.abs(math.sin(yaw)) * sx / 2 + math.abs(math.cos(yaw)) * sz / 2
		if piece.Solid then
			-- Only the door's cheeks stand inside the Ring (they close the walk between the fight box and the outer walls);
			-- nothing solid stands in the fight box itself.
			local outside = x + ex <= c.X - hx - ring + 1e-6 or x - ex >= c.X + hx + ring - 1e-6
				or z + ez <= c.Z - hz - ring + 1e-6 or z - ez >= c.Z + hz + ring - 1e-6
			local clearOfBox = x + ex <= c.X - hx + 1e-6 or x - ex >= c.X + hx - 1e-6 or z + ez <= c.Z - hz + 1e-6 or z - ez >= c.Z + hz - 1e-6
			if piece.Name == "GateCheek" then
				table.insert(cheeks, { X0 = x - ex, X1 = x + ex, Z0 = z - ez, Z1 = z + ez, Y0 = piece.At.Y - piece.Size[2] / 2, Y1 = piece.At.Y + piece.Size[2] / 2 })
				if not clearOfBox then solidOut = false; print("  cheek in the fight box") end
			elseif not outside then solidOut = false; print("  solid in the court: " .. piece.Name) end
			-- The way and forecourt lane in front of the gate stay open.
			if x + ex > laneX0 and x - ex < laneX1 and z - ez < way.Z + way.HZ and z + ez > way.Z - way.HZ then
				wayClear = false; print("  solid on the way: " .. piece.Name)
			end
			if math.abs(x - gate.Placement.X) - ex < 13 and z > gate.Placement.Z and z - ez < gate.Outside.Z + 12 then
				wayClear = false; print("  solid in the gate mouth: " .. piece.Name)
			end
		end
		if piece.Inlay then
			inlayOk = inlayOk and not piece.Solid and piece.Size[2] <= 0.1 + 1e-6 and math.abs(piece.At.Y - piece.Size[2] / 2 - (F + 1)) < 0.05
		end
		if piece.Mesh or piece.MeshId then meshes += 1 end
	end
	check("every solid piece but the door's cheeks stands Ring outside the fight box", solidOut)
	-- The cheeks fill the Ring from the door's edge (13 off its centre) to past the north walls' opening (22), both
	-- sides, from the fight box's edge to the walls' inner face, and stand as tall as the door: the corridor between the
	-- fight box and the outer walls has no way in from the forecourt.
	local gx, gz = gate.Placement.X, gate.Placement.Z
	local closed = #cheeks == 2
	for _, k in cheeks do
		local d0, d1 = math.min(math.abs(k.X0 - gx), math.abs(k.X1 - gx)), math.max(math.abs(k.X0 - gx), math.abs(k.X1 - gx))
		closed = closed and d0 <= 13 + 1e-6 and d1 >= 22 and k.Z0 <= gz + 1e-6 and k.Z1 >= gz + ring - 1e-6
			and k.Y0 <= F + 1 and k.Y1 >= F + 1 + 30
	end
	check("the door's cheeks close the corridor behind the piers on both sides", closed and cheeks[1] and cheeks[2] and (cheeks[1].X0 - gx) * (cheeks[2].X0 - gx) < 0)
	check("the way and the gate mouth stay walkable", wayClear)
	check("inlays are flush on the slab and never collide", inlayOk)
	check("no new meshes: primitives and existing kit parts", meshes == 0)
	local arenas = src("src/server/Services/BossArenas.luau")
	check("non-solid dressing is decorative (no collision, query or touch)", string.find(arenas, "AsuraDecorative", 1, true) ~= nil
		and string.find(arenas, "p.CanCollide, p.CanQuery, p.CanTouch = piece.Solid, piece.Solid, false", 1, true) ~= nil)
	check("kit parts come from the existing lobby kit", string.find(arenas, "\"AsuraLobbyKit\", piece.Kit", 1, true) ~= nil)
	check("the court's walls stay shut whether sealed or not", string.find(arenas, "p.CanCollide = sealed or shut[gateId] == true", 1, true) ~= nil)
	-- the court gate (20 Dec): an unseen solid wall with a faint veil; sealing it changes only its Sealed flag, never its collision
	local ws = src("src/server/Services/WorldService.luau")
	local b0, b1 = string.find(ws, "local function buildGate", 1, true), string.find(ws, "local function setGate", 1, true)
	local build = string.sub(ws, b0 or 1, (b1 or 1) - 1)
	local court = string.sub(build, string.find(build, "if gate.Court then", 1, true) or 1)
	check("non-court gates (Shen's barrier) keep the ForceField wall", string.find(build, "wall.Material = Enum.Material.ForceField", 1, true) ~= nil
		and (string.find(build, "wall.Material = Enum.Material.ForceField", 1, true) or 0) < (string.find(build, "if gate.Court then", 1, true) or 0))
	check("the court gate is unseen but solid to bodies and queries", string.find(court, "wall.Transparency, wall.CastShadow = 1, false", 1, true) ~= nil
		and string.find(court, "wall.CanCollide, wall.CanQuery = true, true", 1, true) ~= nil and string.find(court, "Metal", 1, true) == nil)
	check("the veil is built only from uploaded kit assets", string.find(court, "assets.Textures.Smoke", 1, true) ~= nil
		and string.find(court, "assets.Audio.CourtVeilHush", 1, true) ~= nil and string.find(court, "rbxassetid", 1, true) == nil)
	local s0 = string.find(ws, "local function setGate", 1, true) or 1
	local setter = string.sub(ws, s0, (string.find(ws, "\nend\n", s0, true) or s0))
	check("sealed or open, a court gate's collision never changes (only its Sealed flag)", string.find(setter,
		"if wall:GetAttribute(\"Court\") then\n\t\twall:SetAttribute(\"Sealed\", sealed)\n\t\treturn\n\tend\n\twall.CanCollide = sealed", 1, true) ~= nil)
	check("biome scatter keeps off the court's pads", has("src/shared/BiomeDressing.luau", "for _, court in Overworld.Courts or {} do"))
end

do
	local workspace = Scene.Instance.new("Folder")
	local map = Scene.Instance.new("Folder")
	map.Name, map.Parent = "Map_Overworld", workspace
	local world = table.clone(World)
	local services = { ReplicatedStorage = { AsurasPath = { Shared = {
		WorldDefinitions = world, Overworld = O, BossBodies = Bodies, ArenaFaces = require("../src/shared/ArenaFaces"),
		NarrativeCatalog = require("../src/shared/NarrativeCatalog"),
	} } } }
	local arenas = Scene.load("src/server/Services/BossArenas.luau", {
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { RegionDecor = { han = function() return nil end } } },
		workspace = workspace,
	})
	check("the Storm Crown needs its floor before it is ready", not arenas.ready(crown.Id))
	arenas.build(workspace)
	local folder = workspace:FindFirstChild("BossArenas")
	local twinsWalls, crownWalls = 0, 0
	for _, part in folder:GetChildren() do
		if part.Name ~= "AshPerimeter" then continue end
		if math.abs(part.Position.X - c.X) <= hx then twinsWalls += 1 end
		if math.abs(part.Position.X - crown.Arena.Center.X) <= crown.Arena.Size.X / 2 then crownWalls += 1 end
	end
	check("the Storm Crown builds no perimeter walls", crownWalls == 0)
	check("the Twins still build five perimeter walls", twinsWalls == 5)
	check("the Storm Crown waits for its region terrain", not arenas.ready(crown.Id))
	map:SetAttribute("RegionReadySeconds_" .. crown.Region, 1)
	map:SetAttribute("RegionReadySeconds_" .. court.Region, 1)
	check("the Storm Crown becomes ready without walls", arenas.ready(crown.Id))
	check("the Twins become ready with walls", arenas.ready(court.Id))

	local openRim = table.clone(World.Bosses.AzureWyrm)
	openRim.Arena = table.clone(openRim.Arena)
	openRim.Arena.OpenSky = nil
	local openSky = table.clone(World.Bosses.TwinSentinels)
	openSky.Arena = table.clone(openSky.Arena)
	openSky.Arena.OpenSky = true
	world.Bosses = { AzureWyrm = openRim, TwinSentinels = openSky }
	arenas.build(workspace)
	check("either flag alone allows a wall-free arena to be ready", workspace:FindFirstChild("BossArenas"):FindFirstChild("AshPerimeter") == nil
		and arenas.ready(crown.Id) and arenas.ready(court.Id))
end

-- 6. The objective: only after Shen falls, at the court's gate.
do
	local function loadModule(path: string, env: any)
		return luau.load(src(path), { debugName = path, environment = env })()
	end
	local Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
	local Ending = loadModule("src/shared/EndingRules.luau", { Vector3 = Vector3 })
	local Objectives = loadModule("src/shared/Objectives.luau", { Vector3 = Vector3, require = function(path: string)
		if path == "./EndingRules" then return Ending end
		if path == "./Overworld" then return O end
		error("unexpected require " .. path)
	end })
	local altars = { Altar_SanctuaryBonfire = true }
	for _, a in Objectives.Route do altars[a.Id] = true end
	local function facts(bosses, region)
		return { Region = region or "Forest", Bosses = bosses, Altars = altars, InBoss = false, InColosseum = false, BossFelled = false, Rested = true }
	end
	local before = Objectives.resolve(facts({}))
	check("before Shen the trail leads to Shen", before and before.Key == "Boss:GrandmasterShen")
	local after = Objectives.resolve(facts({ GrandmasterShen = true }))
	check("after Shen it names the Twin Sentinels", after and after.Key == "Boss:TwinSentinels" and after.Title == "Challenge the Twin Sentinels")
	check("it points at the court's gate", after and after.Target and after.Target.Kind == "Point" and after.Target.Position.X == gate.Outside.X
		and after.Target.Position.Z == gate.Outside.Z)
	local done = Objectives.resolve(facts({ GrandmasterShen = true, TwinSentinels = true }))
	-- Courts are offered in region order (Golden Ravine before Mountain Ascent): the Starless Observatory, then the Storm Crown.
	local obs = O.Courts.SovereignWu
	check("after the Twins it points to the Starless Observatory", done and done.Key == "Boss:SovereignWu" and done.Target.Kind == "Point"
		and done.Target.Position.X == obs.Gate.Outside.X and done.Target.Position.Y == obs.Gate.Outside.Y
		and done.Target.Position.Z == obs.Gate.Outside.Z)
	local next = Objectives.resolve(facts({ GrandmasterShen = true, TwinSentinels = true, SovereignWu = true }))
	check("after the Observatory it points to the Storm Crown", next and next.Key == "Boss:AzureWyrm" and next.Target.Kind == "Point"
		and next.Target.Position.X == crown.Gate.Outside.X and next.Target.Position.Y == crown.Gate.Outside.Y
		and next.Target.Position.Z == crown.Gate.Outside.Z)
	local atCrown = Objectives.resolve(facts({ GrandmasterShen = true }, crown.Region))
	check("the local court takes priority when both are open", atCrown and atCrown.Key == "Boss:AzureWyrm")
	local allFelled = Objectives.resolve(facts({ GrandmasterShen = true, TwinSentinels = true, SovereignWu = true, AzureWyrm = true }))
	check("after every court it moves on", allFelled and allFelled.Key == "Duel")
	check("Encounters still name Shen only", #Objectives.Encounters == 1 and Objectives.Encounters[1].Id == "GrandmasterShen")
end

-- 7. WorldService's real gate functions (lakeGate .. Event wiring, then openGate) on stub players.
local G = { relics = {}, held = {}, told = {}, found = {} }
do
	local source = src("src/server/Services/WorldService.luau")
	local first = string.find(source, "local function lakeGate", 1, true)
	local last = string.find(source, "-- Event wiring", 1, true)
	assert(first and last, "WorldService gate slice not found")
	local now = 100
	local actors, sessions, fights, sealed = {}, {}, {}, {}
	local log = { Teleports = {}, Spawned = nil, Targets = nil, Loot = nil, Despawned = 0, Fired = {}, Ready = false, Present = false }
	local function player(id: number)
		local attributes = {}
		return { UserId = id, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end }
	end
	local Characters = {
		GetEntity = function(id) return actors[id] or (if id == -99 then log.Waiting else nil) end,
		IsInDuel = function() return false end,
		Teleport = function(id, cf) actors[id].Root.Position = cf.Position; table.insert(log.Teleports, { Id = id, At = cf.Position }) end,
		Cue = function() end,
		CueTo = function(p, kind, source, data) table.insert(G.told, { Id = p.UserId, Kind = kind, Source = source, Data = data }) end,
		Now = function() return now end,
		RefreshProgression = function() end,
	}
	local AI = {
		SpawnBoss = function(id, list) log.Spawned = { Id = id, List = table.clone(list) }; log.Present = true; return -99 end,
		PreviewBoss = function(id) -- the wide ring (AsuraWideLake): he waits in the middle until somebody is near
			if id ~= "GrandmasterShen" then return nil end
			local at = World.Bosses[id].Spawn
			log.Waiting = { Root = { Position = V3.new(at.X, at.Y, at.Z) }, Fighter = { State = "Idle", ActiveHP = 1, MaxHP = 1 } }
			log.Present = true
			return -99
		end,
		DespawnBoss = function() log.Despawned += 1; log.Present = false end,
		IsBossPresent = function() return log.Present end,
		GetBossEntity = function() return if log.Present then -99 else nil end,
		SetBossTargets = function(id, list) local l = table.clone(list); table.sort(l); log.Targets = { Id = id, List = l } end,
	}
	local env = {
		World = World, Overworld = O, BossRules = BossRules, LakeRules = LakeRules, Characters = Characters, AI = AI,
		BossArenas = { ready = function() return log.Ready end, loot = function(at) log.Loot = at end, still = function() end, sink = function(on) log.Sunk = on end },
		EncounterHandoff = { forget = function() end, release = function() end, begin = function(key, _, list, _, seconds) table.insert(G.held, { Key = key, List = list, Seconds = seconds }) end },
		Scenes = { on = function() return G.scenes == true end, Wake = { Id = "SceneAnselmWake", Length = 25.6 } },
		WorldService = { ReadFind = function(id, name) local k = name .. id; local seen = G.found[k]; G.found[k] = true; return if seen then "Known" else "Read" end },
		Workspace = { SetAttribute = function() end, GetServerTimeNow = function() return now end },
		sessions = sessions, fights = fights, relicPrompts = G.relics, connections = {}, hasTelemetry = false, Telemetry = {},
		lake = { State = "Dormant", Since = 0, Summoners = {} }, LAKE_RELIC_DISTANCE = 14, running = true,
		Vector3 = V3, os = { clock = function() return now end }, task = { spawn = function(f) if G.scenes then f() end end, delay = function(_, f) G.later = f end },
		setGate = function(id, v) sealed[id] = v end,
		toCFrame = function(p) return { Position = V3.new(p.X, p.Y, p.Z) } end,
		inBounds = function(b, p) return World.contains(b, p.X, p.Y, p.Z) end,
		entityPosition = function(id) return actors[id] and actors[id].Root.Position end,
		session = function(id) return sessions[id] end,
		publish = function() end, flush = function() end, souls = function() return nil end,
		enqueue = function(_, _, run) run(G.store or { RecordBossDefeat = function() return true end }) end,
	}
	local api = luau.load(string.sub(source, first, last - 1) .. "\nreturn { traverseGate = traverseGate, updateGates = updateGates, endFight = endFight, admits = admits, courtReady = courtReady, takeRelic = takeRelic }",
		{ debugName = "WorldService gates", environment = env })()
	-- openGate: the court's lore line on a refusal.
	local o0 = string.find(source, "local dialogueRemote", 1, true)
	local o1 = string.find(source, "-- An optional foe's", 1, true)
	check("openGate sits outside the harness slices", o0 ~= nil and o1 ~= nil and o0 > last)
	local remote = { FireClient = function(_, p, payload) table.insert(log.Fired, { Player = p, Payload = payload }) end }
	local net = { FindFirstChild = function(_, name) return if name == "DialogueIntent" then remote else nil end }
	local openGate = luau.load(string.sub(source, o0, o1 - 1) .. "\nreturn openGate", { debugName = "WorldService openGate", environment = {
		traverseGate = api.traverseGate, admits = api.admits, courtReady = api.courtReady, sessions = sessions, Overworld = O, Characters = Characters, Players = { GetPlayerByUserId = function(_, id) return sessions[id] and sessions[id].Player end },
		Shared = { FindFirstChild = function(_, name) return if name == "Net" then net else nil end } } })()

	function G.setup(ids: { number }, flagged: { [number]: boolean })
		table.clear(actors); table.clear(sessions); table.clear(fights); table.clear(sealed); table.clear(log.Teleports); table.clear(log.Fired)
		log.Spawned, log.Targets, log.Loot, log.Present = nil, nil, nil, false
		for _, id in ids do
			actors[id] = { Id = id, Fighter = { State = "Idle" }, Respawning = false, Root = { Position = V3.new(gate.Outside.X, gate.Outside.Y, gate.Outside.Z) } }
			sessions[id] = { UserId = id, Player = player(id), Bosses = if flagged[id] then { GrandmasterShen = true } else {}, Unpaid = {}, Fight = nil, Discoveries = setmetatable({}, { __index = function(_, name) return G.found[name .. id] end }) }
		end
	end
	function G.put(id: number, p: any, dx: number?, dz: number?) actors[id].Root.Position = V3.new(p.X + (dx or 0), p.Y, p.Z + (dz or 0)) end
	function G.at(id: number) return actors[id].Root.Position end
	G.api, G.log, G.sessions, G.fights, G.sealed, G.open, G.actors, G.lake = api, log, sessions, fights, sealed, openGate, actors, env.lake
end
do
	local api, log, S = G.api, G.log, G.sessions
	local function near(p, q) return math.abs(p.X - q.X) < 1e-6 and math.abs(p.Z - q.Z) < 1e-6 end
	check("Shen's gate admits anyone, as before", api.admits({ Bosses = {} }, World.FogGates.Gate_BellwoodLake))

	-- Refusals: traverseGate keeps a court shut with a code that has a REASONS toast (test_boss_encounters); openGate
	-- answers which it is: no flag is sealed (whatever the readiness), a flag before the court is ready is settling.
	G.setup({ 1, 2 }, { [1] = true })
	local ok, why = api.traverseGate(2, gate)
	check("without Shen's flag the gate stays shut", not ok and why == "Unavailable" and log.Spawned == nil and near(G.at(2), gate.Outside))
	ok, why = api.traverseGate(1, gate)
	check("a court not yet ready stays shut", not ok and why == "Unavailable" and log.Spawned == nil and near(G.at(1), gate.Outside))
	ok, why = G.open(2, gate)
	check("openGate: no flag is CourtSealed", not ok and why == "CourtSealed")
	ok, why = G.open(1, gate)
	check("openGate: a flag before the court is ready is CourtSettling", not ok and why == "CourtSettling")
	table.clear(log.Fired)
	G.log.Ready = true
	ok, why = G.open(2, gate)
	check("ready or not, no flag stays shut", not ok and why == "CourtSealed" and log.Spawned == nil)
	table.clear(log.Fired)
	G.put(1, gate.Outside, 0, 40)
	ok, why = api.traverseGate(1, gate)
	check("too far from the gate is refused first", not ok and why == "TooFar")
	G.put(1, gate.Outside)

	-- The lore line: a court refusal speaks through the dialogue toast; other refusals do not.
	G.open(2, gate)
	check("a sealed refusal shows the court's line", #log.Fired == 1 and log.Fired[1].Payload.action == "Refused" and log.Fired[1].Payload.message == court.Lines.Sealed)
	G.log.Ready = false
	G.open(1, gate)
	check("a settling refusal shows its line", #log.Fired == 2 and log.Fired[2].Payload.message == court.Lines.Settling)
	G.log.Ready = true
	G.put(1, gate.Outside, 0, 40)
	G.open(1, gate)
	check("a plain refusal (too far) keeps its reason code only", #log.Fired == 2)
	G.put(1, gate.Outside)
	-- The line follows the real refusal: a fallen or respawning player without the flag hears no court line.
	G.actors[2].Fighter.State = "KO"
	ok, why = G.open(2, gate)
	check("a fallen unflagged player gets Unavailable, no court line", not ok and why == "Unavailable" and #log.Fired == 2)
	G.actors[2].Fighter.State = "Idle"
	G.actors[2].Respawning = true
	G.log.Ready = false
	ok, why = G.open(1, gate)
	check("a flagged player at an unready court hears settling", not ok and why == "CourtSettling" and #log.Fired == 3)
	ok, why = G.open(2, gate)
	check("a respawning player gets Unavailable, no court line", not ok and why == "Unavailable" and #log.Fired == 3)
	G.actors[2].Respawning = false
	G.log.Ready = true
	table.clear(log.Fired)
	check("no line in the lore says what the code does", string.find(court.Lines.Sealed, "flag", 1, true) == nil and string.find(court.Lines.Sealed, "the Abbot", 1, true) ~= nil)

	-- Entry: the flagged player is moved through, the fight starts, the door seals, the Twins get only them.
	ok, why = api.traverseGate(1, gate)
	check("with Shen's flag the gate opens", ok and why == "FogTraversed")
	check("both Twins spawn for the entrant alone", log.Spawned and log.Spawned.Id == "TwinSentinels" and #log.Spawned.List == 1 and log.Spawned.List[1] == 1)
	check("the entrant stands inside, the fight sealed", near(G.at(1), gate.Inside) and G.sealed[gate.Id] == true and S[1].Fight == gate.Id)
	ok, why = api.traverseGate(1, gate)
	check("a second press in the fight is refused", not ok and why == "InBossFight")
	-- A player without the flag who gets inside (dropped door, teleport) is put back at the gate and never targeted.
	G.put(2, A.Center)
	api.updateGates()
	check("an unflagged intruder is ejected to the gate", near(G.at(2), gate.Outside) and S[2].Fight == nil)
	check("the Twins' targets stay the court's fighters", log.Targets and log.Targets.Id == "TwinSentinels" and #log.Targets.List == 1 and log.Targets.List[1] == 1)

	-- Victory: back out through the gate, the flag set, loot on the court floor; the gate then refuses as felled.
	api.endFight(gate.Id, true)
	check("victors leave by the gate", near(G.at(1), gate.Outside) and G.sealed[gate.Id] == false and S[1].Fight == nil)
	check("the victory records the Twins", S[1].Bosses.TwinSentinels == true)
	check("loot falls on the court floor", log.Loot and math.abs(log.Loot.Y - court.Spawn.Y) < 1e-6)
	ok, why = api.traverseGate(1, gate)
	check("a victor is refused as felled", not ok and why == "BossFelled")

	-- A party at the door: two flagged players and an unflagged third all stand in the forecourt outside. One presses
	-- Open; both flagged players go in together and the Twins target both; the third stays outside and is never targeted.
	G.setup({ 1, 2, 3 }, { [1] = true, [2] = true })
	local muster = gate.Muster
	check("the court has a forecourt muster, outside the fight box, holding the gate's Outside", muster ~= nil
		and World.contains(muster, gate.Outside.X, gate.Outside.Y, gate.Outside.Z) and muster.Center.Z - muster.Size.Z / 2 >= c.Z + hz - 1e-6)
	G.put(1, gate.Outside)
	G.put(2, gate.Outside, 9, 4)
	G.put(3, gate.Outside, -9, 4)
	local outside3 = G.at(3)
	check("all three stand outside the court before the press", not World.contains(A, G.at(2).X, G.at(2).Y, G.at(2).Z)
		and not World.contains(A, outside3.X, outside3.Y, outside3.Z))
	ok = api.traverseGate(1, gate)
	check("the press takes both flagged players from the forecourt", ok and log.Spawned and #log.Spawned.List == 2 and table.find(log.Spawned.List, 1) ~= nil
		and table.find(log.Spawned.List, 2) ~= nil and table.find(log.Spawned.List, 3) == nil)
	check("both flagged players now stand inside, in the fight", World.contains(A, G.at(1).X, G.at(1).Y, G.at(1).Z) and World.contains(A, G.at(2).X, G.at(2).Y, G.at(2).Z)
		and S[1].Fight == gate.Id and S[2].Fight == gate.Id and not near(G.at(1), G.at(2)))
	check("the unflagged third is left where they stood", near(G.at(3), outside3) and S[3].Fight == nil)
	api.updateGates()
	check("SetBossTargets gets the two fighters only", log.Targets and #log.Targets.List == 2 and log.Targets.List[1] == 1 and log.Targets.List[2] == 2)
	check("the unflagged third, waiting in the forecourt, is not moved", near(G.at(3), outside3) and S[3].Fight == nil)
	ok, why = api.traverseGate(3, gate)
	check("the unflagged third's own press is refused while the court is held", not ok and why == "ArenaOccupied")
	-- The corridor between the fight box and the outer walls: a non-fighter there is put out, a fighter is put back in.
	local east = { X = c.X + hx + ring / 2, Y = gate.Outside.Y, Z = c.Z }
	check("the corridor point lies outside the fight box", not World.contains(A, east.X, east.Y, east.Z))
	G.put(3, east)
	api.updateGates()
	check("a non-fighter in the corridor during a fight is put out at the gate", near(G.at(3), gate.Outside) and S[3].Fight == nil)
	G.put(2, east)
	api.updateGates()
	check("a fighter in the corridor is put back inside", near(G.at(2), gate.Inside) and S[2].Fight == gate.Id)
	check("the Twins still target both fighters, never the corridor walker", log.Targets and #log.Targets.List == 2 and log.Targets.List[2] == 2)
	G.actors[1].Fighter.State, G.actors[2].Fighter.State = "KO", "KO"
	api.updateGates()

	-- A flagged player already inside when a fight starts (the reset of a fight) joins it; an unflagged one does not.
	G.setup({ 1, 2, 3 }, { [1] = true, [3] = true })
	G.put(3, A.Center, 10, 0)
	G.put(2, A.Center, -10, 0)
	ok = api.traverseGate(1, gate)
	check("flagged players inside join, unflagged ones do not", ok and log.Spawned and #log.Spawned.List == 2 and table.find(log.Spawned.List, 3) ~= nil
		and table.find(log.Spawned.List, 2) == nil)
	api.updateGates()
	check("SetBossTargets gets those two fighters only", log.Targets and #log.Targets.List == 2 and log.Targets.List[1] == 1 and log.Targets.List[2] == 3)
	check("the unflagged player inside is ejected", near(G.at(2), gate.Outside) and S[2].Fight == nil)
	-- Wipe: the fight resets and the Twins despawn.
	G.actors[1].Fighter.State, G.actors[3].Fighter.State = "KO", "KO"
	local despawned = log.Despawned
	api.updateGates()
	check("a wipe resets the court", G.fights[gate.Id] == nil and log.Despawned == despawned + 1 and G.sealed[gate.Id] == false)

	-- No fight: anyone inside the court is put back at the gate; a walk-in to the trigger never starts a fight unready
	-- or unflagged.
	G.setup({ 1, 2 }, { [1] = true })
	api.updateGates() -- arm both outside
	G.log.Ready = false
	G.put(1, gate.Trigger.Center)
	G.put(2, gate.Trigger.Center, 4, 0)
	api.updateGates()
	check("an unready court starts no fight and ejects the walkers", log.Spawned == nil and near(G.at(1), gate.Outside) and near(G.at(2), gate.Outside))
	G.log.Ready = true
	api.updateGates()
	G.put(1, gate.Trigger.Center)
	G.put(2, gate.Trigger.Center, 4, 0)
	api.updateGates()
	check("a ready court takes the flagged walker only", log.Spawned and #log.Spawned.List == 1 and log.Spawned.List[1] == 1)
	api.updateGates()
	check("the unflagged walker is put out on the next tick", near(G.at(2), gate.Outside) and G.sessions[2].Fight == nil)
	-- With no fight, the corridor is put out like the court; the forecourt is not.
	G.setup({ 1, 2 }, { [1] = true })
	G.put(2, { X = c.X - hx - ring / 2, Y = gate.Outside.Y, Z = c.Z + 40 })
	G.put(1, gate.Outside, 6, 2)
	local waiting = G.at(1)
	api.updateGates()
	check("no fight: the west corridor is put out at the gate", near(G.at(2), gate.Outside) and log.Spawned == nil)
	check("no fight: the forecourt is left alone", near(G.at(1), waiting))
	-- Shen's lake path is untouched: an unflagged player is never asked for a Requires boss there.
	check("the lake gate has no Requires", World.FogGates.Gate_BellwoodLake.Requires == nil and World.FogGates.Gate_BellwoodLake.Court == nil)
end

do
	local api, log = G.api, G.log
	local crownGate = crown.Gate
	local center = crown.Arena.Center
	local x = center.X + crown.Arena.Size.X / 2 + 45
	local fallY = crown.Floor - crown.FallBelow
	local health, deaths = 100, 0
	G.setup({ 1, 2 }, { [1] = true, [2] = true })
	-- At the door, on the gate's threshold in front of the veil, where the prompt is used: Gate.Outside stands at the foot
	-- of the kit_03 stair (orchestrator 18:27, 8 Dec), 37 studs out, beyond traverseGate's 28-stud reach.
	local door = { X = crownGate.Placement.X, Y = crownGate.Inside.Y, Z = crownGate.Placement.Z + 12 }
	G.put(1, door)
	G.put(2, door, 8)
	G.actors[1].Humanoid = setmetatable({}, {
		__index = function() return health end,
		__newindex = function(_, key, value)
			assert(key == "Health" and value == 0, "expected the humanoid death path")
			health, deaths = value, deaths + 1
		end,
	})
	log.Ready = true
	check("the Storm Crown fight starts", api.traverseGate(1, crownGate))
	table.clear(log.Teleports)
	G.put(1, { X = x, Y = crown.Floor, Z = center.Z })
	api.updateGates()
	check("a Storm Crown fighter can cross the fight bounds toward the rim", #log.Teleports == 0 and health == 100)
	G.put(1, { X = x, Y = fallY, Z = center.Z })
	api.updateGates()
	check("the Storm Crown fall threshold is exclusive", #log.Teleports == 0 and health == 100)
	G.put(1, { X = center.X, Y = fallY - 1, Z = center.Z })
	api.updateGates()
	api.updateGates()
	check("a fall triggers humanoid death once while KO is pending", deaths == 1 and health == 0 and #log.Teleports == 0)
	G.actors[1].Fighter.State = "KO"
	api.updateGates()
	check("the normal KO cleanup leaves the other Wyrm fighter in combat", G.sessions[1].Fight == nil
		and G.sessions[1].Player:GetAttribute("AsuraEncounter") == nil and G.fights[crownGate.Id] ~= nil
		and log.Targets.Id == crown.Id and #log.Targets.List == 1 and log.Targets.List[1] == 2)
	table.clear(log.Teleports)
	G.put(2, { X = center.X, Y = center.Y + crown.Arena.Size.Y / 2 + 1, Z = center.Z })
	api.updateGates()
	check("above the Storm Crown bounds still returns a fighter to the gate", #log.Teleports == 1
		and G.at(2) == V3.new(crownGate.Inside.X, crownGate.Inside.Y, crownGate.Inside.Z))
end

-- 7b. Expansion R-04 (O-D11): a victor (the TwinSentinels flag) re-enters the court only while helping a friend's fight.
-- "Helping" is the fight's own roster: a victor goes in only with at least one non-victor who is admitted and ready.
do
	local api, log, S = G.api, G.log, G.sessions
	local Store = require("../src/server/ProfileStore")
	local Profiles = require("../src/shared/ProfileSchema")
	local function near(p, q) return math.abs(p.X - q.X) < 1e-6 and math.abs(p.Z - q.Z) < 1e-6 end
	local function victors(ids: { number }, flagged: { [number]: boolean }, victor: { [number]: boolean })
		G.setup(ids, flagged)
		for id in victor do S[id].Bosses.TwinSentinels = true end
		G.log.Ready = true
	end

	-- (1) Victor alone: kept out, no Twins.
	victors({ 1 }, { [1] = true }, { [1] = true })
	local ok, why = api.traverseGate(1, gate)
	check("R-04: a victor alone is refused as felled", not ok and why == "BossFelled" and log.Spawned == nil and near(G.at(1), gate.Outside))
	ok, why = G.open(1, gate)
	check("R-04: openGate keeps a lone victor out too", not ok and log.Spawned == nil and S[1].Fight == nil)
	victors({ 1 }, { [1] = true }, { [1] = true })
	api.updateGates()
	G.put(1, gate.Trigger.Center)
	api.updateGates()
	check("R-04: a lone victor walking to the trigger starts nothing", log.Spawned == nil and G.fights[gate.Id] == nil)
	G.put(1, A.Center)
	api.updateGates()
	check("R-04: a lone victor inside the court is put back at the gate", near(G.at(1), gate.Outside) and S[1].Fight == nil and log.Spawned == nil)

	-- (1b) A win under a tenth of the damage is not paid: that one may go back, alone or with another, until it is.
	victors({ 1 }, { [1] = true }, { [1] = true })
	S[1].Unpaid.TwinSentinels = true
	ok = api.traverseGate(1, gate)
	check("unpaid: the gate takes them in alone and the Twins rise", ok and log.Spawned ~= nil and S[1].Fight == gate.Id)
	api.endFight(gate.Id, true)
	check("unpaid: a win of their own settles it", S[1].Bosses.TwinSentinels == true and S[1].Unpaid.TwinSentinels == nil)
	log.Spawned = nil
	ok, why = api.traverseGate(1, gate)
	check("unpaid: and then the gate is shut to them again", not ok and why == "BossFelled" and log.Spawned == nil)
	victors({ 1, 2 }, { [1] = true, [2] = true }, { [1] = true, [2] = true })
	S[2].Unpaid.TwinSentinels = true
	ok = api.traverseGate(2, gate)
	check("unpaid: a paid victor may go in beside them, as beside any friend", ok and log.Spawned and #log.Spawned.List == 2 and S[1].Fight == gate.Id and S[2].Fight == gate.Id)
	victors({ 1 }, { [1] = true }, { [1] = true })
	S[1].Unpaid.TwinSentinels = true
	api.updateGates(); G.put(1, gate.Trigger.Center); api.updateGates()
	check("unpaid: walking to the trigger starts it as well", log.Spawned ~= nil and S[1].Fight == gate.Id)

	-- (2) Victor with an unflagged friend: both in, the fight runs. Friend presses, victor waits in the forecourt.
	victors({ 1, 2 }, { [1] = true, [2] = true }, { [1] = true })
	G.put(1, gate.Outside, 6, 2)
	ok, why = api.traverseGate(2, gate)
	check("R-04: the friend's press takes the waiting victor in too", ok and log.Spawned and #log.Spawned.List == 2
		and table.find(log.Spawned.List, 1) ~= nil and table.find(log.Spawned.List, 2) ~= nil)
	check("R-04: both stand inside the sealed fight", World.contains(A, G.at(1).X, G.at(1).Y, G.at(1).Z) and World.contains(A, G.at(2).X, G.at(2).Y, G.at(2).Z)
		and S[1].Fight == gate.Id and S[2].Fight == gate.Id and G.sealed[gate.Id] == true)
	api.updateGates()
	check("R-04: the Twins target both", log.Targets and #log.Targets.List == 2 and log.Targets.List[1] == 1 and log.Targets.List[2] == 2)
	-- The victor may press first, with the friend waiting.
	victors({ 1, 2 }, { [1] = true, [2] = true }, { [1] = true })
	G.put(2, gate.Outside, 8, 3)
	ok, why = api.traverseGate(1, gate)
	check("R-04: a victor's press with a friend waiting opens the fight for both", ok and log.Spawned and #log.Spawned.List == 2 and S[1].Fight == gate.Id and S[2].Fight == gate.Id)
	-- Walking in to the trigger: victor and friend together start it; the victor never starts it alone.
	victors({ 1, 2 }, { [1] = true, [2] = true }, { [1] = true })
	api.updateGates()
	G.put(1, gate.Trigger.Center)
	G.put(2, gate.Trigger.Center, 4, 0)
	api.updateGates()
	check("R-04: a victor and a friend walking in together start the fight", log.Spawned and #log.Spawned.List == 2 and table.find(log.Spawned.List, 1) ~= nil)
	-- A friend who is not admitted (no Shen flag) is no helper: the victor stays out.
	victors({ 1, 2 }, { [1] = true }, { [1] = true })
	G.put(2, gate.Outside, 8, 3)
	ok, why = api.traverseGate(1, gate)
	check("R-04: a friend without Shen's flag does not open the court to a victor", not ok and log.Spawned == nil and near(G.at(1), gate.Outside))
	-- Another victor is no friend either.
	victors({ 1, 2 }, { [1] = true, [2] = true }, { [1] = true, [2] = true })
	G.put(2, gate.Outside, 8, 3)
	ok = api.traverseGate(1, gate)
	check("R-04: two victors together are still kept out", not ok and log.Spawned == nil and S[2].Fight == nil)
	-- A downed friend is no helper.
	victors({ 1, 2 }, { [1] = true, [2] = true }, { [1] = true })
	G.put(2, gate.Outside, 8, 3)
	G.actors[2].Fighter.State = "KO"
	ok = api.traverseGate(1, gate)
	check("R-04: a downed friend does not count", not ok and log.Spawned == nil)

	-- (3) No second reward: the real store pays the victor nothing beyond the repeat rule; the friend gets the first clear.
	local data: { [string]: any } = {}
	local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
		local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
	end }
	local store = Store.new(db, Profiles, { owner = "r04", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
	assert(store:Load(1)); assert(store:Load(2))
	assert(store:RecordBossDefeat(1, "TwinSentinels", World.Bosses.TwinSentinels.Essence, true)) -- the victor's own first clear, earlier
	local before = store:Souls(1).essence
	local friendBefore = store:Souls(2).essence
	victors({ 1, 2 }, { [1] = true, [2] = true }, { [1] = true })
	G.store = store
	G.put(1, gate.Outside, 6, 2)
	ok = api.traverseGate(2, gate)
	assert(ok)
	api.endFight(gate.Id, true)
	G.store = nil
	check("R-04: the victor's Essence does not move on a repeat win", store:Souls(1).essence == before)
	check("R-04: the victor's flag stays set and nothing is owed", store:Souls(1).world.bosses.TwinSentinels == true and next(store:Souls(1).world.unpaidBosses or {}) == nil)
	check("R-04: the friend still earns the first clear", store:Souls(2).essence == friendBefore + World.Bosses.TwinSentinels.Essence
		and store:Souls(2).world.bosses.TwinSentinels == true)
	check("R-04: both leave by the gate", near(G.at(1), gate.Outside) and near(G.at(2), gate.Outside))
	ok, why = api.traverseGate(1, gate)
	check("R-04: after the win the victor alone is kept out again", not ok and why == "BossFelled")
end

-- 7c. Anselm's lake keeps the same rule (24 Dec): his victor may fight beside a friend who has yet to fell him, never alone.
do
	local api, log, S = G.api, G.log, G.sessions
	local lakeGate = World.FogGates.Gate_BellwoodLake
	-- 9 took the relic and waits on the shore: with no summoner left the lake goes back to sleep (tickLake).
	local function walkIn(ids: { number }, victor: { [number]: boolean }, state: string)
		local all = table.clone(ids)
		table.insert(all, 9)
		G.setup(all, victor)
		G.lake.State, G.lake.Summoners = state, { [9] = true }
		for _, id in all do G.put(id, lakeGate.Outside) end
		api.updateGates()
		for i, id in ids do G.put(id, lakeGate.Trigger.Center, i * 4, 0) end
		api.updateGates()
	end
	walkIn({ 1 }, { [1] = true }, "Stilled")
	check("lake: a victor alone is not sent to a relic that is no use to him", S[1].Player:GetAttribute("AsuraResult") == nil)
	check("lake: a victor alone on the water starts nothing", log.Spawned == nil and S[1].Fight == nil and G.lake.State == "Stilled")
	G.put(9, lakeGate.Trigger.Center, -4, 0)
	api.updateGates()
	if lakeGate.Meet then api.updateGates() end -- the wide ring (AsuraWideLake): he comes nearer first, the blows begin a look later
	check("lake: the friend steps on and both fight", log.Spawned and log.Spawned.Id == "GrandmasterShen" and #log.Spawned.List == 2
		and S[1].Fight == lakeGate.Id and S[9].Fight == lakeGate.Id and G.lake.State == "Fight")
	walkIn({ 1, 2 }, { [1] = true, [2] = true }, "Stilled")
	check("lake: two victors start nothing", log.Spawned == nil and G.lake.State == "Stilled")
	-- Whoever has him on record without the reward may be the one who wakes the lake again; the road to the Twins stays open to them.
	walkIn({}, { [9] = true }, "Stilled")
	check("lake: a paid victor does not hold the lake awake", next(G.lake.Summoners) == nil)
	G.setup({ 9 }, { [9] = true })
	S[9].Unpaid.GrandmasterShen = true
	G.lake.State, G.lake.Summoners = "Stilled", { [9] = true }
	G.put(9, lakeGate.Outside); api.updateGates()
	check("lake: an unpaid one does", G.lake.Summoners[9] == true)
	G.put(9, lakeGate.Trigger.Center); api.updateGates()
	check("lake: and fights him alone", log.Spawned and log.Spawned.Id == "GrandmasterShen" and S[9].Fight == lakeGate.Id)
	check("lake: with the Twins' gate open to them all the while", api.admits(S[9], gate))
	walkIn({ 1, 2 }, { [1] = true }, "Dormant")
	check("lake: nothing starts on the sleeping lake", log.Spawned == nil)

	-- 9 lifted the relic, 2 never did (24 Dec): 2 alone on the water starts nothing and is told why, once.
	walkIn({ 2 }, {}, "Stilled")
	check("lake: without the relic nobody starts the fight alone", log.Spawned == nil and S[2].Fight == nil and G.lake.State == "Stilled")
	check("lake: they are told what he waits for", S[2].Player:GetAttribute("AsuraResult") == "!RelicFirst")
	S[2].Player:SetAttribute("AsuraResult", "")
	api.updateGates()
	check("lake: and only once", S[2].Player:GetAttribute("AsuraResult") == "")
	G.put(9, lakeGate.Trigger.Center, -4, 0)
	api.updateGates()
	if lakeGate.Meet then api.updateGates() end -- the wide ring (AsuraWideLake): he comes nearer first, the blows begin a look later
	check("lake: once the relic's holder steps on, both fight", log.Spawned and #log.Spawned.List == 2 and S[2].Fight == lakeGate.Id and S[9].Fight == lakeGate.Id)

	-- The win is the holder's. The helper is paid once, and the courts stay shut for them.
	local Store = require("../src/server/ProfileStore")
	local Profiles = require("../src/shared/ProfileSchema")
	local data: { [string]: any } = {}
	local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
		local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
	end }
	local store = Store.new(db, Profiles, { owner = "lake", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
	assert(store:Load(2)); assert(store:Load(9))
	local pay, id = World.Bosses.GrandmasterShen.Essence, "GrandmasterShen"
	local function held(user: number) local souls = store:Souls(user); return souls.essence, souls.world.bosses[id] == true, souls.inventory.remembrances[id] ~= nil end
	local start, startHolder = held(2), held(9)
	G.store = store
	api.endFight(lakeGate.Id, true)
	local essence, won, token = held(9)
	check("lake: the holder has the win, the pay and the remembrance", essence == startHolder + pay and won and token and S[9].Bosses[id] == true)
	essence, won, token = held(2)
	check("lake: the helper is paid", essence == start + pay)
	check("lake: the helper is told how to win for themselves, the holder is not", S[2].Player:GetAttribute("AsuraResult") == "LakeHelped" and S[9].Player:GetAttribute("AsuraResult") == nil)
	check("lake: but it is not their win", not won and not token and not S[2].Bosses[id] and store:Get(2).defeatedBosses[id] == nil)
	check("lake: the Twins' gate stays shut for the helper and opens for the holder", not api.admits(S[2], gate) and api.admits(S[9], gate))
	check("lake: the helper's mark is in the story, not among the beads", store:Souls(2).world.story["Helped" .. id] == true and next(store:Souls(2).world.minibosses) == nil)
	check("lake: the save with the mark is valid", Store.ValidateSouls(store:Souls(2)))
	assert(store:RecordBossDefeat(2, id, pay, true, true))
	check("lake: helping again pays nothing", held(2) == start + pay)
	assert(store:RecordBossDefeat(2, id, pay, true))
	essence, won, token = held(2)
	check("lake: a win of their own later is a win, without the same pay again", essence == start + pay and won and token)
	assert(store:Load(3))
	local before = held(3)
	assert(store:RecordBossDefeat(3, id, pay, false, true))
	check("lake: who did next to nothing is not paid for helping, and nothing is owed", held(3) == before and next(store:Souls(3).world.unpaidBosses) == nil
		and store:Souls(3).world.story["Helped" .. id] == nil)
	G.store = nil

	-- A holder who wanders off locks nobody out: the relic lies on the altar again while he waits, and everyone lifts their own.
	local altar = { FindFirstChild = function() return nil end }
	local anchor = { Parent = altar, Position = V3.new(0, 0, 0), IsA = function() return true end }
	local prompt = { Parent = anchor, Enabled = false, IsDescendantOf = function() return true end }
	G.relics[prompt] = true
	G.setup({ 2, 9 }, {})
	G.lake.State, G.lake.Summoners = "Dormant", {}
	G.put(2, anchor.Position); G.put(9, anchor.Position)
	prompt.Enabled = true
	check("lake: the first relic wakes him", api.takeRelic(9, prompt) and G.lake.State == "Summoning" and G.lake.Summoners[9] and not prompt.Enabled)
	local function key(id: number) return S[id].Player:GetAttribute("AsuraLakeKey") == true end
	check("lake: only whoever lifted it is led down to the water", key(9) and not key(2))
	check("lake: nobody lifts it while he rises", not api.takeRelic(2, prompt))
	G.lake.Since = -1000
	api.updateGates()
	check("lake: it lies there again once the lake is still", G.lake.State == "Stilled" and prompt.Enabled)
	local since = G.lake.Since
	check("lake: the next player lifts their own, and the lake stays as it is", api.takeRelic(2, prompt) and G.lake.Summoners[2] and G.lake.Summoners[9]
		and G.lake.State == "Stilled" and G.lake.Since == since)
	check("lake: twice is once", select(2, api.takeRelic(2, prompt)) == "LakeStirring")
	G.put(2, lakeGate.Outside)
	api.updateGates()
	G.put(2, lakeGate.Trigger.Center)
	api.updateGates()
	if lakeGate.Meet then api.updateGates() end
	check("lake: and may then fight alone", log.Spawned and #log.Spawned.List == 1 and S[2].Fight == lakeGate.Id and not prompt.Enabled)
	check("lake: by then both are led there", key(9) and key(2))
	api.endFight(lakeGate.Id, true)
	check("lake: asleep again, it leads nobody", G.lake.State == "Dormant" and not key(9) and not key(2))
	for _, path in { "ObjectiveController.luau", "FateThreadController.client.luau" } do
		check("lake: " .. path .. " reads the lake only for a player with the key", string.find(src("src/client/Controllers/" .. path), 'if player:GetAttribute%("AsuraLakeKey"%) then [wW]orkspace:GetAttribute%(LakeRules%.StateAttribute%) else nil') ~= nil)
	end
	check("lake: without the switch nobody is shown the awakening", (function() for _, t in G.told do if t.Kind == "BossWakes" then return false end end return true end)())
	-- With AnselmScenes on: each is shown it once, on lifting their own relic, and only they are held.
	check("lake: without it what stands in the lake waits until the lake is still", G.log.Sunk == nil)
	G.scenes = true
	local function lift(id: number, state: string)
		G.setup({ 2, 9 }, {})
		G.held, G.told = {}, {}
		G.lake.State, G.lake.Summoners = state, {}
		G.put(2, anchor.Position); G.put(9, anchor.Position)
		prompt.Enabled = true
		return api.takeRelic(id, prompt)
	end
	check("lake: whoever wakes him sees him rise, alone", lift(9, "Dormant") and #G.told == 1 and G.told[1].Id == 9 and G.told[1].Kind == "BossWakes" and G.told[1].Source == -99
		and G.told[1].Data.shot == 25.6 and #G.held == 1 and #G.held[1].List == 1 and G.held[1].List[1] == 9 and G.held[1].Key ~= "GrandmasterShen")
	check("lake: and what stands in it goes down as the relic is lifted, not in the middle of the scene", G.log.Sunk == true)
	check("lake: it counts as seen only when it has run its time", next(G.found) == nil and (G.later() or next(G.found) ~= nil))
	check("lake: whoever comes later sees it too", lift(2, "Stilled") and #G.told == 1 and G.told[1].Id == 2)
	S[2].Wake.Missed = true; G.later()
	check("lake: one that broke off comes again", lift(2, "Stilled") and #G.told == 1 and not S[2].Wake.Missed)
	local early = G.later -- it breaks off, and they see the next one before the first one's time is up
	S[2].Wake.Missed = true; G.lake.Summoners, prompt.Enabled = {}, true; api.takeRelic(2, prompt); early()
	check("lake: the one that broke off is never counted by the next", #G.told == 2 and not S[2].Wake.Missed and G.found.SceneAnselmWake2 == nil)
	G.setup({ 9 }, {}); G.later()
	check("lake: nor does it count for whoever left in the middle", G.found.SceneAnselmWake2 == nil)
	check("lake: nobody sees it twice", lift(9, "Dormant") and #G.told == 0 and #G.held == 0)
	G.found, G.scenes = {}, nil
	G.relics[prompt] = nil
	G.setup({}, {})
	G.lake.State, G.lake.Summoners = "Dormant", {}
end

-- 8. Both partners keep one roster: the real AIService.SetBossTargets on a two-member duo (bb4ac22: each Twin rescales
-- from its own Allowed, so the two must match or they show different sizes).
do
	local source = src("src/server/Services/AIService.luau")
	local first = string.find(source, "function AIService.SetBossTargets(", 1, true)
	local _, last = string.find(source, "\nend\r?\n", first or 1)
	local agents, AIS = {}, {}
	luau.load(string.sub(source, first, last), { debugName = "AIService.SetBossTargets", environment = { AIService = AIS, agents = agents, table = table,
		BossDuo = { members = function(id) return if id == "TwinSentinels" then { -10, -11 } else {} end } } })()
	agents[-10], agents[-11] = { Target = 0 }, { Target = 3 }
	local function same(a, b)
		for k in a do if not b[k] then return false end end
		for k in b do if not a[k] then return false end end
		return true
	end
	AIS.SetBossTargets("TwinSentinels", G.log.Targets and G.log.Targets.List or { 1, 3 })
	local zhao, ox = agents[-10].Allowed, agents[-11].Allowed
	check("Zhao and the Ox hold the same fighters", zhao and ox and same(zhao, ox) and zhao[1] and count(zhao) >= 1)
	AIS.SetBossTargets("TwinSentinels", { 1 })
	check("a fighter leaving drops from both", same(agents[-10].Allowed, agents[-11].Allowed) and count(agents[-10].Allowed) == 1 and agents[-11].Target == 0)
	check("each keeps its own table, rewritten in place", agents[-10].Allowed == zhao and agents[-11].Allowed == ox)
	check("party scale reads Allowed", has("src/server/Services/AIService.luau", "local allowed = agent.Allowed"))
	check("the fight syncs both every tick", has("src/server/Services/WorldService.luau", "AI.SetBossTargets(fight.BossId, remaining)"))
end

-- 9. Wiring outside the slices.
do
	local world = src("src/server/Services/WorldService.luau")
	check("court gates get an Open prompt", string.find(world, "for _, gate in World.CourtGates do", 1, true) ~= nil
		and string.find(world, "\"Open\", \"The Court Gate\"", 1, true) ~= nil)
	check("Interact reaches court gates", string.find(world, "for _, gates in { World.FogGates, World.CourtGates } do", 1, true) ~= nil)
	check("updateGates runs the court gates", string.find(world, "for id, gate in World.CourtGates or {} do gates[id] = gate end", 1, true) ~= nil)
	check("the court door stays solid", string.find(world, "if wall:GetAttribute(\"Court\") then", 1, true) ~= nil)
	check("BossArenas reports readiness", string.find(src("src/server/Services/BossArenas.luau"), "function Arenas.ready(bossId: string): boolean", 1, true) ~= nil)
	check("no court braziers inside the fight", has("src/server/Services/ArenaLighting.luau", "if not lake and not court then"))
	check("Twins strike and shock from the court floor", has("src/server/Services/BossAttackService.luau", "if gate and (gate.Summons or gate.Court) then return boss.Spawn.Y - 3 end")
		and has("src/server/Services/AIService.luau", "if boss and gate and (gate.Summons or gate.Court) then boss.Spawn.Y elseif boss then 3"))
	check("the retired monastery builder stays retired", not string.find(world, "MonasteryGrounds.build", 1, true))
end

for _, line in notes do print("  " .. line) end
print(string.format("twins court: %d passed, %d failed", passed, failed))
if failed > 0 then error("twins court regression failed") end
