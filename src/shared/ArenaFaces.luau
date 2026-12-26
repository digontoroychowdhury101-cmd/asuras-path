--!strict
-- Which face of a boss arena the player enters by, and the perimeter and approach slab that follow from it. An arena
-- without an Entrance keeps the original layout: the opening on the +Z (north) face. Offsets are from the floor centre.
-- Plain numbers ({ x, y, z }), so the engine-free tests can check them; BossArenas builds the Parts.
local Faces = {}

export type Face = "+Z" | "-Z" | "+X" | "-X"
export type Piece = { Size: { number }, Offset: { number } }
type Dims = { X: number, Z: number }

Faces.Aperture = 26 -- the gap left in the entrance wall for the fog gate
Faces.WallHeight = 100

local NORMAL: { [string]: { number } } = { ["+Z"] = { 0, 1 }, ["-Z"] = { 0, -1 }, ["+X"] = { 1, 0 }, ["-X"] = { -1, 0 } }

-- The outward direction of the entrance face, as (x, z).
function Faces.normal(entrance: Face?): (number, number)
	local n = NORMAL[entrance or "+Z"]
	assert(n, "unknown arena entrance " .. tostring(entrance))
	return n[1], n[2]
end

-- The four perimeter walls, the entrance face split around the aperture. Listed -X, +X, -Z, +Z, as before.
function Faces.walls(size: Dims, entrance: Face?): { Piece }
	local open = entrance or "+Z"
	Faces.normal(open)
	local h, gap = Faces.WallHeight, Faces.Aperture
	local list: { Piece } = {}
	for _, face in { "-X", "+X", "-Z", "+Z" } do
		local nx, nz = NORMAL[face][1], NORMAL[face][2]
		local alongZ = nx ~= 0 -- an X face runs along Z
		local length = if alongZ then size.Z else size.X
		local out = if alongZ then nx * size.X / 2 else nz * size.Z / 2
		if face ~= open then
			table.insert(list, {
				Size = if alongZ then { 2, h, length } else { length, h, 2 },
				Offset = if alongZ then { out, 48, 0 } else { 0, 48, out },
			})
		else
			local half = (length - gap) / 2
			for _, side in { -1, 1 } do
				local along = side * (length + gap) / 4
				table.insert(list, {
					Size = if alongZ then { 2, h, half } else { half, h, 2 },
					Offset = if alongZ then { out, 48, along } else { along, 48, out },
				})
			end
		end
	end
	return list
end

-- Four whole walls, no aperture (a far arena, whose players are already on this side of the gate).
function Faces.closed(size: Dims): { Piece }
	local h = Faces.WallHeight
	return {
		{ Size = { 2, h, size.Z }, Offset = { -size.X / 2, 48, 0 } }, { Size = { 2, h, size.Z }, Offset = { size.X / 2, 48, 0 } },
		{ Size = { size.X, h, 2 }, Offset = { 0, 48, -size.Z / 2 } }, { Size = { size.X, h, 2 }, Offset = { 0, 48, size.Z / 2 } },
	}
end

-- A round arena's wall: `count` flat pieces, each turned by Yaw degrees, standing as far out as `closed` does. Whoever is stopped by one
-- is still inside `radius`.
function Faces.round(radius: number, count: number): { Piece & { Yaw: number } }
	local list, wide = {}, 2 * (radius + 1) * math.tan(math.pi / count) + 0.2
	for i = 1, count do
		local a = (i - 0.5) * 2 * math.pi / count
		table.insert(list, { Size = { 2, Faces.WallHeight, wide }, Offset = { math.cos(a) * radius, 48, math.sin(a) * radius }, Yaw = -math.deg(a) })
	end
	return list
end

-- The approach slab outside the opening: 30 wide, 40 deep, its top level with the floor's.
function Faces.approach(size: Dims, entrance: Face?): Piece
	local nx, nz = Faces.normal(entrance)
	if nx ~= 0 then
		return { Size = { 40, 4, 30 }, Offset = { nx * (size.X / 2 + 20), -2, 0 } }
	end
	return { Size = { 30, 4, 40 }, Offset = { 0, -2, nz * (size.Z / 2 + 20) } }
end

return Faces
