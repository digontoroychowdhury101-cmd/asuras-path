local function pointAt(path, d)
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

local function layout(O, B)
	local originX, originZ, yaw = -9072, -4110, -122
	local ca, sa = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	local function world(x, y, z)
		return { originX + ca * x + sa * z, y, originZ - sa * x + ca * z }
	end
	local function ground(x, z)
		local pos = world(x, 0, z)
		return O.heightAt(pos[1], pos[3])
	end

	local stone = { 0.58, 0.56, 0.52 }
	local carved = { 0.71, 0.68, 0.63 }
	local floor = { 0.48, 0.47, 0.44 }
	local shade = { 0.38, 0.37, 0.35 }
	local salt = { 0.77, 0.76, 0.71 }
	local rock = {
		{ 0.50, 0.48, 0.44 },
		{ 0.55, 0.52, 0.48 },
		{ 0.59, 0.57, 0.53 },
	}
	local parts = {}
	local function add(name, role, pos, size, color, walkable, angle, shape, pitch, roll)
		local part = {
			Name = name, Role = role, Pos = pos, Size = size, Color = color, Walkable = walkable,
			Yaw = angle, Shape = shape or "Block", Pitch = pitch, Roll = roll,
		}
		table.insert(parts, part)
		return part
	end
	local function box(name, role, x, z, bottom, top, width, depth, color, walkable, shape, angle, pitch, roll)
		return add(name, role, world(x, (bottom + top) / 2, z), { width, top - bottom, depth },
			color, walkable == true, yaw + (angle or 0), shape, pitch, roll)
	end
	local function footing(name, role, x, z, top, width, depth, color, walkable)
		local base = ground(x, z) - 3
		for _, dx in { -width / 2, 0, width / 2 } do
			for _, dz in { -depth / 2, 0, depth / 2 } do
				base = math.min(base, ground(x + dx, z + dz) - 3)
			end
		end
		return box(name, role, x, z, base, top, width, depth, color, walkable)
	end

	local frontLeft, frontRight, courtBack, courtFront = -66, 66, -32, -82
	local courtY, porticoY, cryptY = 157.8, 164.8, 160.6
	local doorWidth, doorHeight, doorZ = 11, 12, 12
	local site = {
		Centre = world(0, ground(0, 0), 0),
		Yaw = yaw,
		CliffLine = {},
		Approach = {},
		Stairs = {},
		RoadKey = "B5_Canyon>M1_PassFoot",
		RoadArc = 146,
		CourtY = courtY,
		PorticoY = porticoY,
		CryptY = cryptY,
	}
	local cliffLine = {
		{ -267, 126, 0 }, { -255, 108, 31 }, { -207, 67, 58 }, { -161, 33, 85 }, { -116, 12, 102 },
		{ -69, 1, 112 }, { -40, 1, 118 }, { 36, 1, 122 }, { 69, 0, 107 },
		{ 113, -4, 120 }, { 158, 9, 93 }, { 200, 34, 75 }, { 236, 62, 46 }, { 262, 100, 25 }, { 273, 120, 0 },
	}
	for _, knot in cliffLine do
		table.insert(site.CliffLine, world(knot[1], ground(knot[1], knot[2]), knot[2]))
	end

	for i = 1, #cliffLine - 1 do
		local a, b = cliffLine[i], cliffLine[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local length = math.sqrt(dx * dx + dz * dz)
		local x, z = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local angle = math.deg(math.atan2(-dz, dx))
		local low = math.min(ground(a[1], a[2]), ground(b[1], b[2]), ground(x, z)) - 12
		local crown = (ground(a[1], a[2]) + a[3] + ground(b[1], b[2]) + b[3]) / 2
		if i == 1 or i == #cliffLine - 1 then
			local inner = if i == 1 then b else a
			local uphill = angle + (if i == 1 then 90 else -90)
			box("EscarpmentTerrainTie_" .. i, "cliff", x, z + 11, low, ground(inner[1], inner[2]) + inner[3],
				26, length + 14, rock[2], false, "Wedge", uphill)
			continue
		end
		local middle = a[1] >= -69 and b[1] <= 69
		local first = if middle then 224 else low
		local seam = first + (crown - first) * 0.53
		box("EscarpmentBed_" .. i, "cliff", x, z + 21, first, seam + 1, length + 9, 42, rock[1], false, "Block", angle)
		box("EscarpmentShelf_" .. i, "cliff", x, z + 15, seam, seam + 5, length + 10, 38, rock[2], false, "Block", angle)
		box("EscarpmentCrown_" .. i, "cliff", x, z + 26, seam + 4, crown, length + 8, 37, rock[3], false, "Block", angle)
		if not middle then
			local gully = x + length * (if i % 2 == 0 then 0.17 else -0.20)
			local toeZ = z - (if i % 2 == 0 then 9 else 17)
			local grade = ground(gully, toeZ)
			box("GullySpur_" .. i, "cliff", gully, z + 2, grade - 6, math.min(seam + 8, grade + 58),
				16 + i % 3 * 7, 30, rock[2], false, "Wedge", angle + (if i % 2 == 0 then 18 else -19))
			box("FallenSlab_" .. i, "cliff", gully, toeZ, grade - 3, grade + 5,
				13 + i % 4 * 3, 12, rock[1], false, "Block", angle + 28, -13, 9)
		end
	end

	footing("RimSightlineShoulder", "cliff", -11, -101, ground(-11, -101) + 25, 13, 11, rock[2], false)
	footing("RimShoulderToe", "cliff", -4, -107, ground(-4, -107) + 9, 11, 13, rock[1], false)

	local path = B.pathOf(site.RoadKey)
	local rx, rz = pointAt(path, site.RoadArc)
	local gate = world(0, courtY, courtFront)
	site.Approach = {
		{ rx, O.heightAt(rx, rz) + 1, rz },
		{ -8875, 169.2, -4055 },
		{ -8914, 161.7, -4076 },
		{ -8950, 160.0, -4082 },
		gate,
	}
	for i = 1, #site.Approach - 1 do
		local a, b = site.Approach[i], site.Approach[i + 1]
		local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
		local run = math.sqrt(dx * dx + dz * dz)
		local angle = math.deg(math.atan2(dx, dz))
		local count = math.ceil(run / 11)
		for j = 1, count do
			local t = (j - 0.5) / count
			local x, y, z = a[1] + dx * t, a[2] + dy * t, a[3] + dz * t
			local thickness = math.max(4, y - O.heightAt(x, z) + 5)
			local pitch = math.atan2(-dy, run)
			local shift = math.sin(pitch) * thickness / (2 * run)
			add(string.format("ProcessionalRoad_%d_%d", i, j), "road",
				{ x - dx * shift, y - math.cos(pitch) * thickness / 2, z - dz * shift },
				{ 11, thickness, math.sqrt(run * run + dy * dy) / count + 1.5 },
				floor, true, angle, "Block", math.deg(pitch))
		end
	end
	site.RoadStart = "ProcessionalRoad_1_1"

	local court = footing("ForecourtDeck", "court", 0, (courtFront + courtBack) / 2, courtY,
		46, courtBack - courtFront, floor, true)
	site.Court = court.Name
	for _, side in { -1, 1 } do
		local suffix = if side < 0 then "_North" else "_South"
		for i = 1, 3 do
			local z = courtFront + i * 15 - 6
			footing("RetainingWall" .. suffix .. i, "wall", side * 23.5, z, courtY + 3, 4, 16, stone, false)
		end
		footing("OuterGatePier" .. suffix, "gate", side * 17, -79, courtY + (if side < 0 then 15 else 9),
			8, 9, stone, false)
		box("OuterGateBrokenLintel" .. suffix, "gate", side * 16, -79,
			courtY + (if side < 0 then 15 else 9), courtY + (if side < 0 then 18 else 11),
			if side < 0 then 10 else 8, 9, carved, false)
		box("BankedSalt" .. suffix, "salt", side * 21, -51, courtY - 1, courtY + 2.3,
			6, 21, salt, false, "Wedge", side * 90)
		box("BuriedSteps" .. suffix, "salt", side * 18, -28.5, courtY - 0.4, courtY + 2.9,
			8, 9, salt, false, "Wedge")
	end

	local function stair(name, x, z, width, count, tread, startY, endY)
		local riser = (endY - startY) / count
		local names = {}
		for i = 1, count do
			local stepName = string.format("%s_%02d", name, i)
			local top = startY + i * riser
			footing(stepName, "stair", x, z + (i - 0.5) * tread, top, width, tread, floor, true)
			table.insert(names, stepName)
		end
		table.insert(site.Stairs, { Names = names, StartY = startY })
	end
	stair("PorticoSteps", 0, courtBack, 38, 8, 3, courtY, porticoY)
	footing("PorticoDeck", "facade", 0, 2, porticoY, 42, 20, floor, true)
	footing("PorticoThreshold", "facade", 0, doorZ + 1, porticoY, doorWidth, 2, floor, true)
	for _, side in { -1, 1 } do
		local suffix = if side < 0 then "_North" else "_South"
		footing("CarvedWing" .. suffix, "facade", side * (frontRight + 23) / 2, 11.5, 224,
			frontRight - 23, 14, stone, false)
		footing("PorticoPier" .. suffix, "facade", side * 23, 0, 224, 9, 20, carved, false)
		footing("DoorSurround" .. suffix, "facade", side * (21 + doorWidth / 2) / 2, doorZ + 1,
			porticoY + doorHeight, 21 - doorWidth / 2, 2, shade, false)

		local x = side * 41
		footing("GuardianPlinth" .. suffix, "guardian", x, -1, 168, 21, 11, stone, false)
		box("GuardianReliefBacking" .. suffix, "guardian", x, 0, 168, 214, 18, 10, stone, false)
		box("GuardianRobe" .. suffix, "guardian", x, -5.5, 168, 202, 16, 6, carved, false)
		box("GuardianShoulders" .. suffix, "guardian", x, -5, 201, 205, 20, 7, carved, false)
		box("GuardianHead" .. suffix, "guardian", x, -5, 204, 214, 9, 7, carved, false)
		box("GuardianArm" .. suffix, "guardian", x - side * 8, -5, 191, 200, 5, 8, carved, false)

		for i = 1, 3 do
			local nx = side * (56 + (i - 1) * 4)
			local recessY = 166 + (i % 2) * 7
			box("BurialNiche" .. suffix .. i, "niche", nx, 4.45, recessY, recessY + 4, 2.6, 0.3, shade, false)
			box("NicheSill" .. suffix .. i, "carving", nx, 3.2, recessY - 0.7, recessY + 0.25, 3.5, 3.1, carved, false)
			box("NicheLintel" .. suffix .. i, "carving", nx, 3.2, recessY + 4, recessY + 4.8, 3.5, 3.1, carved, false)
			for _, jamb in { -1, 1 } do
				box("NicheJamb" .. suffix .. i .. "_" .. jamb, "carving", nx + jamb * 1.57, 3.2,
					recessY, recessY + 4, 0.55, 3.1, stone, false)
			end
		end
		box("DamagedFrieze" .. suffix, "carving", side * 52, 4.2, 217, 221,
			if side < 0 then 23 else 13, 2, carved, false, "Block", 0, 0, side * 4)
	end
	box("DoorLintel", "facade", 0, doorZ + 1, porticoY + doorHeight, porticoY + doorHeight + 3,
		42, 2, shade, false)
	box("RecessBack", "facade", 0, doorZ + 1, porticoY + doorHeight + 3, 224, 42, 2, shade, false)
	box("PorticoCeiling", "facade", 0, 2, 215, 219, 46, 20, shade, false)
	box("CarvedFrontageCrown", "facade", (frontLeft + frontRight) / 2, 7, 224, 230,
		frontRight - frontLeft, 23, carved, false)
	site.Frontage = "CarvedFrontageCrown"
	site.Door = { Floor = "PorticoThreshold", Lintel = "DoorLintel" }

	local function room(name, x, fromZ, toZ, width, level, height, southWallEnd)
		local z, depth = (fromZ + toZ) / 2, toZ - fromZ
		footing(name .. "Floor", "interior", x, z, level, width, depth, floor, true)
		footing(name .. "NorthWall", "interior", x - width / 2 - 1.5, z, level + height, 3, depth, shade, false)
		local sideEnd = southWallEnd or toZ
		footing(name .. "SouthWall", "interior", x + width / 2 + 1.5, (fromZ + sideEnd) / 2,
			level + height, 3, sideEnd - fromZ, shade, false)
		box(name .. "Ceiling", "interior", x, z, level + height, level + height + 3,
			width + 6, depth, stone, false)
	end
	room("Vestibule", 0, 14, 29, 16, porticoY, 15)
	room("BurialHall", 0, 29, 59, 38, porticoY, 20)
	for _, side in { -1, 1 } do
		for i, z in { 36, 46, 56 } do
			box(string.format("HallPier_%d_%d", side, i), "interior", side * 12.5, z,
				porticoY, porticoY + 20, 3.5, 4, carved, false)
		end
	end
	footing("HallRearBlindBay", "interior", -8.5, 60, porticoY + 20, 21, 2, shade, false)
	footing("HallRearReturn", "interior", 16.5, 60, porticoY + 20, 5, 2, shade, false)
	box("CryptStairLintel", "interior", 6, 60, porticoY + 11, porticoY + 20, 12, 2, stone, false)
	stair("CryptSteps", 6, 59, 12, 4, 2.5, porticoY, cryptY)
	footing("CryptStairNorthWall", "interior", -1.5, 65, 177, 3, 8, shade, false)
	footing("CryptStairSouthWall", "interior", 13.5, 65, 177, 3, 8, shade, false)
	box("CryptStairCeiling", "interior", 6, 65, 177, 180, 18, 8, stone, false)
	room("Crypt", 6, 69, 87, 18, cryptY, 11, 75)
	footing("CryptBackWall", "interior", 6, 88.5, cryptY + 11, 24, 3, shade, false)
	box("SarcophagusBase", "interior", 1, 81, cryptY, cryptY + 2.6, 5, 7, stone, false)
	box("CrackedSarcophagusLidA", "carving", 1, 79.1, cryptY + 2.6, cryptY + 3.5, 5.4, 3.2, carved, false)
	box("CrackedSarcophagusLidB", "carving", 1.2, 82.8, cryptY + 2.55, cryptY + 3.4,
		5.3, 3.2, carved, false, "Block", -8, 3)
	box("DiscoverySocket", "interior", 1.5, 79, cryptY + 3.5, cryptY + 4.2, 1.3, 1.3, shade, false)
	footing("ShortcutSill", "interior", 26, 80, cryptY, 22, 10, floor, true)
	footing("ShortcutRoofPier", "wall", 22, 86, cryptY + 11, 8, 4, stone, false)
	footing("ShortcutNorthWall", "wall", 23, 73.5, cryptY + 11, 13, 3, shade, false)
	box("ShortcutLintel", "interior", 22, 80, cryptY + 10, cryptY + 11, 8, 11, stone, false)
	footing("CanyonExitLedge", "court", 50, 80, cryptY, 26, 9, floor, true)
	site.Crypt, site.Shortcut = "CryptFloor", "CanyonExitLedge"

	local cameras = {}
	local function avatar(name, x, z, level, angle)
		add("AvatarStandIn_" .. name, "avatar", { x, level + 2.75, z }, { 2, 5.5, 1.2 },
			{ 0.23, 0.24, 0.25 }, false, angle)
	end
	local function camera(name, eye, aim, figure)
		cameras[name] = { Eye = eye, Aim = aim }
		avatar(name, figure[1], figure[3], figure[2], yaw)
	end
	camera("OppositeRim", { -8850, O.heightAt(-8850, -3997) + 6.2, -3997 }, world(0, 197, 1),
		{ -8860, O.heightAt(-8860, -3999), -3999 })
	camera("LastBend", { -8950, 166.2, -4082 }, world(0, 179, 9), { -8958, 159.66, -4079.5 })
	camera("StairFoot", world(8, courtY + 6.2, -46), world(-2, 182, 4), world(6, courtY, -40))
	camera("Portico", world(13, porticoY + 6.2, -6), world(1, porticoY + 6, 15), world(11, porticoY, 2))
	avatar("Door", originX + sa * 12.5, originZ + ca * 12.5, porticoY, yaw)

	return { Parts = parts, Cameras = cameras, Site = site }
end

return layout
