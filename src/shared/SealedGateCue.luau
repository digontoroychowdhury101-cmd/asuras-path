--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/SealedGateCue
-- The wayfinding route study's last pass (outputs/research/wayfinding-pbz/ROUTE_STUDY.md section 8): in the reference, the
-- hero says the way is shut and to look elsewhere the moment the player reaches the barrier, and the way round comes into
-- view seconds later. Ours is one caption at a court door that is still barred for this player, naming where the way
-- round lies. It shows once a session per door, the first time a player who has not felled the door's Requires boss
-- stands outside it. Read by Controllers/SealedGateCue.client for the local player only: no remote, no server state.
-- The door's rule stays the server's (WorldService.openGate answers CourtSealed and shows the court's Sealed line).
-- The line is a caption with no speaker; voice it only if a later voice batch has credits to spare.
local hasScript = pcall(function() return script.Parent end)
local Overworld: any = if hasScript then require(script.Parent.Overworld) else require("./Overworld")

local Cue = {}

Cue.Attribute = "AsuraBosses" -- on the player, set by WorldService: comma-joined ids of the bosses this player has felled
Cue.Show = 8 -- seconds on screen, then a one-second fade
Cue.CheckEvery = 0.5
Cue.LogTag = "[SealedGateCue]"
Cue.Reach = 30 -- studs from the door's outside stand, measured flat
Cue.Below, Cue.Above = 10, 30 -- the band of height around that stand

-- One line per barred court door, keyed by the court id. The compass word in Line must lie within 45 degrees of the bearing
-- from the door to where it points (tools/test_direction_words.luau holds the phrase and its leg).
Cue.Lines = table.freeze({
	TwinSentinels = table.freeze({
		-- Points at the Bellwood temple's upper hall (Overworld.shenLake().Relic), where the Abbot's card sends the player.
		Line = "Barred from the far side, and barred while the Abbot stands. His temple is in the Bellwood, back to the west.",
	}),
})

type Point = { X: number, Y: number, Z: number }
export type Door = { Court: string, Requires: string, Line: string, Stand: Point, Face: Point }

-- The doors the cue covers, from the court data: the gate's outside stand and its door face.
local doors: { Door } = {}
for id, entry in Cue.Lines do
	local court = Overworld.Courts[id]
	local gate = court and court.Gate
	assert(gate and gate.Requires and gate.Outside, "SealedGateCue: " .. id .. " has no barred gate")
	table.insert(doors, table.freeze({ Court = id, Requires = gate.Requires, Line = entry.Line, Stand = gate.Outside, Face = gate.Placement }))
end
table.sort(doors, function(a, b) return a.Court < b.Court end)
Cue.Doors = table.freeze(doors)

-- Felled boss ids from the attribute's comma list.
function Cue.felled(value: any): { [string]: boolean }
	local out = {}
	if type(value) == "string" then
		for id in string.gmatch(value, "[^,%s]+") do
			out[id] = true
		end
	end
	return out
end

-- Standing outside this door: within Reach of its stand, inside the height band, and on the stand's side of the door face.
function Cue.near(door: Door, p: Point): boolean
	local s, f = door.Stand, door.Face
	local dx, dz = p.X - s.X, p.Z - s.Z
	if dx * dx + dz * dz > Cue.Reach * Cue.Reach or p.Y < s.Y - Cue.Below or p.Y > s.Y + Cue.Above then
		return false
	end
	local ox, oz = s.X - f.X, s.Z - f.Z -- from the door face out to the stand
	return (p.X - f.X) * ox + (p.Z - f.Z) * oz > 0
end

-- The door whose line is due now, if any: barred for this player, not yet shown this session, and the player outside it.
function Cue.due(bosses: any, p: Point?, shown: { [string]: boolean }): Door?
	if p == nil then return nil end
	local felled = Cue.felled(bosses)
	for _, door in Cue.Doors do
		if not shown[door.Court] and not felled[door.Requires] and Cue.near(door, p) then
			return door
		end
	end
	return nil
end

return table.freeze(Cue)
