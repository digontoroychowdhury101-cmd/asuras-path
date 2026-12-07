--!strict
-- Region thresholds (R5; outputs/orchestration/LEVEL_BANDS_2026-12-08.md). A pair of sealing pillars stands where each main road
-- crosses a region border. Each pillar carries two sigils, one facing each approach. A sigil judges the region its viewer is walking
-- into: gold and closed when the viewer's AsuraLevel meets that region's band minimum, ember and broken below it. It only advises:
-- nothing blocks a road, and no pillar stands near the Shen barrier or a boss gate.
-- Pure data and maths over Overworld, shared by the server builder, the client sigils and the tests.
local hasScript = pcall(function() return script.Parent end)
local Overworld: any = if hasScript then require(script.Parent.Overworld) else require("./Overworld")

local RegionGates = {}

RegionGates.Spread = 15 -- each pillar's centre stands this far either side of the road's centre line
RegionGates.Inset = 6 -- the pair stands this far inside the region being entered, so it reads as that region's door
RegionGates.Clearance = 30 -- no pillar within this of a barrier node or a boss gate
RegionGates.Faces = { "Gold", "Ember" }

-- The Bellwood-to-Amberfall main road runs underground (the gully cave, then the amber cave), so its pair stands at the amber
-- cave's surface mouth, the first open ground in Amberfall, facing along the market street.
RegionGates.Underground = {
	{ Edge = "F6_GullyCave>G1_AmberCave", From = "Forest", To = "GoldenRavine", At = "G1_MouthSurface", Toward = "Altar_RavineOverlook" },
}

local function regionXZ(x: number, z: number): string?
	for _, id in Overworld.RegionIds do
		local b = Overworld.Regions[id].Bounds
		if math.abs(x - b.Center.X) <= b.Size.X / 2 and math.abs(z - b.Center.Z) <= b.Size.Z / 2 then
			return id
		end
	end
	return nil
end
RegionGates.regionXZ = regionXZ

-- Power (LEVEL_BANDS_RESEARCH_2026-12-08.md, Q1): AsuraLevel plus the forge tier of the weapon in hand, one tier worth one level.
-- Sigils, gate markers and the objective tracker all read power and these boss numbers, so a retune is one value here.
function RegionGates.power(level: number?, tier: number?): number
	return (level or 1) + (tier or 0)
end

RegionGates.BossLevels = table.freeze({ GrandmasterShen = 6, TwinSentinels = 8, SovereignWu = 9, AzureWyrm = 10 })

-- "Gold" when the viewer's power meets the band minimum, "Ember" below. Without a tier the level alone counts, as before the forge
-- was counted. A region without a band (the Ash Colosseum) never warns.
function RegionGates.state(level: number?, regionId: string, tier: number?): string
	local region = Overworld.Regions[regionId]
	local band = region and region.LevelBand
	if not band then
		return "Gold"
	end
	return if RegionGates.power(level, tier) >= band.Min then "Gold" else "Ember"
end

local cache: { any }? = nil

-- One crossing per main road that changes region: the border point and the road's heading from the old region into the new.
function RegionGates.crossings(): { any }
	if cache then
		return cache
	end
	local out = {}
	for _, r in Overworld.terrainData().Roads do
		if r.Kind == "main" then
			local pts = r.Points
			for k = 2, #pts do
				local ax, az, bx, bz = pts[k - 1][1], pts[k - 1][2], pts[k][1], pts[k][2]
				local from, to = regionXZ(ax, az), regionXZ(bx, bz)
				if from and to and from ~= to then
					local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
					local dx, dz = (bx - ax) / len, (bz - az) / len
					-- Bisect the segment for the border, then step Inset into the new region.
					local lo, hi = 0, 1
					for _ = 1, 24 do
						local mid = (lo + hi) / 2
						if regionXZ(ax + (bx - ax) * mid, az + (bz - az) * mid) == from then lo = mid else hi = mid end
					end
					table.insert(out, { Id = from .. "_" .. to, Edge = r.A .. ">" .. r.B, From = from, To = to,
						X = ax + (bx - ax) * hi + dx * RegionGates.Inset, Z = az + (bz - az) * hi + dz * RegionGates.Inset, DirX = dx, DirZ = dz })
				end
			end
		end
	end
	for _, u in RegionGates.Underground do
		local a, b = Overworld.Nodes[u.At].Position, Overworld.Nodes[u.Toward].Position
		local len = math.sqrt((b.X - a.X) ^ 2 + (b.Z - a.Z) ^ 2)
		local dx, dz = (b.X - a.X) / len, (b.Z - a.Z) / len
		table.insert(out, { Id = u.From .. "_" .. u.To, Edge = u.Edge, From = u.From, To = u.To,
			X = a.X + dx * RegionGates.Inset, Z = a.Z + dz * RegionGates.Inset, DirX = dx, DirZ = dz })
	end
	table.sort(out, function(p, q) return p.Id < q.Id end)
	cache = out
	return out
end

-- Two pillars per crossing, left (-1) and right (+1) of the road. Yaw turns the pillar's local -Z (its "Ahead" sigil) toward the new
-- region; its +Z ("Behind") sigil faces back into the old one.
function RegionGates.pillars(): { any }
	local out = {}
	for _, c in RegionGates.crossings() do
		local yaw = math.deg(math.atan2(-c.DirX, -c.DirZ))
		for _, side in { -1, 1 } do
			local x, z = c.X - c.DirZ * side * RegionGates.Spread, c.Z + c.DirX * side * RegionGates.Spread
			table.insert(out, { Id = string.format("Seal_%s_%s", c.Id, if side < 0 then "L" else "R"), Crossing = c, Side = side,
				X = x, Z = z, Y = Overworld.heightAt(x, z), Yaw = yaw, Ahead = c.To, Behind = c.From })
		end
	end
	return out
end

-- Every place a pillar must keep clear of: the Shen barrier's node and gate, and the lake gate.
function RegionGates.keepClear(): { { Id: string, X: number, Z: number } }
	local out = {}
	local node = Overworld.Nodes[Overworld.BarrierNode]
	if node then
		table.insert(out, { Id = Overworld.BarrierNode, X = node.Position.X, Z = node.Position.Z })
	end
	local gate = Overworld.Barrier.Gate
	table.insert(out, { Id = gate.Id, X = gate.Placement.X, Z = gate.Placement.Z })
	local lake = Overworld.shenLake().Gate
	table.insert(out, { Id = lake.Id, X = lake.Placement.X, Z = lake.Placement.Z })
	return out
end

return RegionGates
