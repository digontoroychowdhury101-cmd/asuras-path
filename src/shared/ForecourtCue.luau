--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/ForecourtCue
-- PBZ section 7 comparison, item 1 (outputs/research/open-world-reference/PBZ_SECTION7_COMPARISON.md). An altar becomes the
-- respawn point only when the player kneels at it (WorldService restAt), so a player who walks past the Ossuary Forecourt
-- altar into the court and falls wakes far back at the Bamboo Shrine. The first time in a session that a player stands on
-- the forecourt without ever having knelt at that altar, the Chapter Gravedigger calls them to it. Read by
-- Controllers/ForecourtCue.client for the local player only: no remote, no server state, and the rest rule is unchanged.
local hasScript = pcall(function() return script.Parent end)
local Overworld: any = if hasScript then require(script.Parent.Overworld) else require("./Overworld")

local Cue = {}

Cue.Altar = "Altar_OssuaryForecourt"
Cue.Attribute = "AsuraAltars" -- on the player, set by WorldService: comma-joined ids of every altar this player has knelt at
Cue.Speaker = "Chapter Gravedigger" -- NarrativeCatalog.NPCs.Gravedigger, who stands on the forecourt
Cue.Line = "Kneel at our flame before you go in. Whoever falls in that court wakes where they last knelt."
Cue.Show = 7 -- seconds on screen, then a one-second fade
Cue.CheckEvery = 0.5
Cue.LogTag = "[ForecourtCue]"

-- The forecourt: a circle on the ground around the altar and the court's west door (the -X face of the reserved ring),
-- reaching 24 studs past each, and a band of height around the altar. The digger's spot is inside; the Gate Terrace is not.
local altar = Overworld.Altars[Cue.Altar].Placement
local ring = Overworld.ReservedArenas.VenerableBaize.Arena
Cue.Door = table.freeze({ X = ring.Center.X - ring.Size.X / 2, Z = ring.Center.Z })
local dx, dz = Cue.Door.X - altar.X, Cue.Door.Z - altar.Z
Cue.Zone = table.freeze({
	X = (altar.X + Cue.Door.X) / 2,
	Z = (altar.Z + Cue.Door.Z) / 2,
	Radius = math.sqrt(dx * dx + dz * dz) / 2 + 24,
	Low = altar.Y - 20,
	High = altar.Y + 40,
})

type Point = { X: number, Y: number, Z: number }

function Cue.inZone(p: Point): boolean
	local z = Cue.Zone
	local x, y = p.X - z.X, p.Z - z.Z
	return p.Y >= z.Low and p.Y <= z.High and x * x + y * y <= z.Radius * z.Radius
end

-- Has this player ever knelt at the forecourt altar? The attribute is a comma list of altar ids.
function Cue.knelt(value: any): boolean
	if type(value) ~= "string" then return false end
	for id in string.gmatch(value, "[^,]+") do
		if id == Cue.Altar then return true end
	end
	return false
end

-- Show the line now? Once a session, never after the player has knelt there, and only on the forecourt.
function Cue.due(altars: any, p: Point?, shown: boolean): boolean
	return not shown and p ~= nil and not Cue.knelt(altars) and Cue.inZone(p)
end

return table.freeze(Cue)
