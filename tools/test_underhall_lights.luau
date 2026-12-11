--!nonstrict
-- The Titan's Underhall lights (src/server/Services/UnderhallLights). ArenaLighting skips the hall (the Titan is not in
-- World.Bosses), and its centre - 20 floor rule would have buried braziers at Y 142 under the Y 154 floor, so this
-- module places its lights from UnderhallLayout. Offline plan checks; the look is Studio's.
-- Run: python3 tools/lune_compat.py tools/test_underhall_lights.luau
local Layout = require("../src/shared/UnderhallLayout")
local Lights = require("../src/server/Services/UnderhallLights")
local Overworld = require("../src/shared/Overworld")

local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function dist(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2) end
local function near(a: number, b: number) return math.abs(a - b) < 1e-6 end

local floor = Lights.floorY(Layout)
check("the floor is the hall's drawn floor, Y 154", near(floor, Layout.Origin[2] + Layout.FloorTop) and near(floor, 154))
local centre, half = Lights.hall(Layout)
local top = centre.Y + half.Y

local plan = Lights.plan(Layout)
local count = { Spot = 0, Sconce = 0, Fill = 0 }
for _, l in plan do count[l.Kind] = (count[l.Kind] or 0) + 1 end
check("one oculus spot, 8 sconces and a 3 x 3 fill grid", count.Spot == 1 and count.Sconce == 8 and count.Fill == 9 and #plan == 18)

-- 1. Nothing buried, nothing above the ceiling, nothing outside the hall.
for i, l in plan do
	local p = l.Position
	check(l.Kind .. " " .. i .. " is above the floor", p.Y > floor + 1)
	check(l.Kind .. " " .. i .. " is under the hall top", p.Y < top - 1)
	check(l.Kind .. " " .. i .. " is inside the hall's walls", math.abs(p.X - centre.X) < half.X and math.abs(p.Z - centre.Z) < half.Z)
	-- No green cast: green is never the strongest channel.
	local c = l.Color
	check(l.Kind .. " " .. i .. " has no green cast", c[2] < math.max(c[1], c[3]))
	check(l.Kind .. " " .. i .. " has a usable range and brightness", l.Range > 0 and l.Range <= 60 and l.Brightness > 0)
end

-- Orchestrator ruling 11 Dec: sconce brightness 4 at range 44 (wall luma 16 from the pass 2 camera); 5 flattened the floor pool.
for i, l in plan do
	if l.Kind == "Sconce" then check("sconce " .. i .. " is brightness 4, range 44, no shadows", l.Brightness == 4 and l.Range == 44 and l.Shadows == false) end
end

-- 2. The sconces: floor + 14, against the four walls, two each, facing into the hall.
local perWall = {}
for _, l in Lights.sconces(Layout) do
	local p, f = l.Position, l.Face
	check("sconce at floor + 14", near(p.Y, floor + 14))
	local dx, dz = half.X - math.abs(p.X - centre.X), half.Z - math.abs(p.Z - centre.Z)
	local wall = if dx < dz then (if p.X < centre.X then "W" else "E") else (if p.Z < centre.Z then "N" else "S")
	perWall[wall] = (perWall[wall] or 0) + 1
	check("sconce sits " .. Lights.Sconce.Inset .. " studs in from its wall", near(math.min(dx, dz), Lights.Sconce.Inset))
	local inward = (centre.X - p.X) * f.X + (centre.Z - p.Z) * f.Z
	check("sconce faces into the hall", inward > 0 and near(f.X * f.X + f.Z * f.Z, 1))
	check("sconce is warm firelight", l.Color[1] > l.Color[3])
end
check("two sconces on each wall", perWall.N == 2 and perWall.S == 2 and perWall.E == 2 and perWall.W == 2)

-- 3. The fills: floor + 18 on a 3 x 3 lattice, neutral.
local fills = Lights.fills(Layout)
local xs, zs = {}, {}
for _, l in fills do
	check("fill at floor + 18", near(l.Position.Y, floor + 18))
	xs[string.format("%.3f", l.Position.X)] = true
	zs[string.format("%.3f", l.Position.Z)] = true
	local c = l.Color
	check("fill is neutral (channels within 30)", math.max(c[1], c[2], c[3]) - math.min(c[1], c[2], c[3]) <= 30)
end
local nx, nz = 0, 0
for _ in xs do nx += 1 end
for _ in zs do nz += 1 end
check("fills form a 3 x 3 lattice", nx == 3 and nz == 3)
local titan = Overworld.ReservedArenas.SlumberingTitan.Arena
check("the fill box is the Titan's fight box", Lights.Fill.Box[1] == titan.Size.X and Lights.Fill.Box[2] == titan.Size.Z
	and near(titan.Center.X, Layout.Origin[1]) and near(titan.Center.Z, Layout.Origin[3]))

-- 4. The oculus spot: hung in the oculus's column, aimed at the dais, the dais inside its reach.
local spot = Lights.spot(Layout)
local o, oc = Layout.Origin, Layout.Oculus
check("the spot hangs under the oculus", near(spot.Position.X, o[1] + oc[1]) and near(spot.Position.Z, o[3] + oc[3]))
local dais = Lights.dais(Layout)
check("the dais is 74 studs along +Z from the origin, on the floor", near(dais.Z, o[3] + 74) and near(dais.Y, floor))
check("the spot aims at the dais seat", near(spot.Aim.X, dais.X) and near(spot.Aim.Z, dais.Z) and spot.Aim.Y > floor)
check("the dais is inside the spot's range", dist(spot.Position, spot.Aim) < spot.Range * 0.85)
check("the spot points down", spot.Aim.Y < spot.Position.Y)
check("the spot is a cool daylight shaft", spot.Color[3] >= spot.Color[1] and spot.Shadows == true)

-- 5. Reach over the fight box at chest height: the worst point's share of its nearest light's range
-- (ArenaLightPlan.Reach 0.85 is the arenas' bar). The hall's edges outside the fight are left dim on purpose.
local bx, bz = titan.Size.X / 2, titan.Size.Z / 2
local worst, at = 0, nil
local x = titan.Center.X - bx
while x <= titan.Center.X + bx + 1e-6 do
	local z = titan.Center.Z - bz
	while z <= titan.Center.Z + bz + 1e-6 do
		local p = { X = x, Y = floor + 3, Z = z }
		local best = math.huge
		for _, l in plan do
			if l.Kind ~= "Spot" then best = math.min(best, dist(l.Position, p) / l.Range) end
		end
		if best > worst then worst, at = best, p end
		z += 6
	end
	x += 6
end
print(string.format("worst floor reach %.2f of range at (%.0f, %.0f)", worst, at.X, at.Z))
check("every point of the fight floor is within 0.85 of its nearest light's range", worst <= 0.85)

print(string.format("underhall lights: %d passed, %d failed", passed, failed))
if failed > 0 then error("underhall lights regression failed") end
