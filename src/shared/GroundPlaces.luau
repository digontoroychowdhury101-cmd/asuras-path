--!strict
-- GroundPlaces (Overworld.GroundFirst): the ground each small place, boss court and carved cave stands on. OverworldService sets
-- GroundReadySeconds_<area> on the map once the tiles under an area are written, so a place can rise as soon as its own ground is there.
local places: { [string]: { any } }
if script then
	local Shared = script.Parent
	places = {
		require(Shared.FindSites).Sites, require(Shared.HiddenWalls).Walls, require(Shared.OddCorners).Rooms, require(Shared.BowlMemories).Bowls,
		require(Shared.EasterEggs).sites(), require(Shared.WitnessBirds).Crows, require(Shared.ClearedGround).Scenes,
	} :: any
else
	places = {
		require("./FindSites").Sites, require("./HiddenWalls").Walls, require("./OddCorners").Rooms, require("./BowlMemories").Bowls,
		require("./EasterEggs").sites(), require("./WitnessBirds").Crows, require("./ClearedGround").Scenes,
	} :: any
end

local GroundPlaces = {}
local AROUND = 96 -- studs of ground round a small place, as for a shrine (OverworldTerrain SITE_MARGIN)

export type Box = { X0: number, Z0: number, X1: number, Z1: number }

local function round(x: number, z: number, hx: number, hz: number): Box
	return { X0 = x - hx, Z0 = z - hz, X1 = x + hx, Z1 = z + hz }
end

-- Area name -> box (world studs): Place_<id>, Court_<boss id>, Carve_<interior id>.
function GroundPlaces.boxes(bosses: { [string]: any }, biome: any): { [string]: Box }
	local out: { [string]: Box } = {}
	local function place(id: string, at: any)
		assert(out["Place_" .. id] == nil, "two places are called " .. id)
		out["Place_" .. id] = round(at.X, at.Z, AROUND, AROUND)
	end
	for _, list in places :: any do
		for _, entry in list do
			place(entry.Id, entry.Site or entry)
			if entry.Notice then place(entry.Id .. "Notice", entry.Notice) end -- OddCornerService noticeId
		end
	end
	for id, boss in bosses do
		if not boss.Inactive then
			out["Court_" .. id] = round(boss.Arena.Center.X, boss.Arena.Center.Z, boss.Arena.Size.X / 2 + AROUND, boss.Arena.Size.Z / 2 + AROUND)
		end
	end
	for _, specs in biome.Interiors do
		for _, spec in specs do
			if spec.Carve then
				local all: Box = { X0 = math.huge, Z0 = math.huge, X1 = -math.huge, Z1 = -math.huge }
				for _, b in biome.carveBoxes(spec) do
					local c, s = math.abs(math.cos(math.rad(b.Yaw))), math.abs(math.sin(math.rad(b.Yaw)))
					local hx, hz = (b.Size[1] * c + b.Size[3] * s) / 2, (b.Size[1] * s + b.Size[3] * c) / 2
					local one = round(b.Center[1], b.Center[3], hx, hz)
					all = { X0 = math.min(all.X0, one.X0), Z0 = math.min(all.Z0, one.Z0), X1 = math.max(all.X1, one.X1), Z1 = math.max(all.Z1, one.Z1) }
				end
				out["Carve_" .. spec.Id] = all
			end
		end
	end
	return out
end

return table.freeze(GroundPlaces)
