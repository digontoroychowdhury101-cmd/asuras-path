--!nonstrict
-- PBZ section 7 comparison (outputs/research/open-world-reference/PBZ_SECTION7_COMPARISON.md), canon-world's items:
-- 1, the Chapter Gravedigger's once-a-session call to kneel at the Ossuary Forecourt altar (Shared/ForecourtCue); and
-- 3a, the made line of toppled drums along the Twins' west wall leg (Overworld.courtDressing). Offline only: the caption
-- and the drums in the world are Studio queue item 14.
-- Run: python3 tools/lune_compat.py tools/test_route_cues.luau
local O = require("../src/shared/Overworld")
local Cue = require("../src/shared/ForecourtCue")
local Narrative = require("../src/shared/NarrativeCatalog")

local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function flat(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) end

-- 1. The forecourt cue.
local altar = O.Altars[Cue.Altar]
check("the cue's altar is a placed altar", altar ~= nil)
check("the altar is on the forecourt", Cue.inZone(altar.Placement))
check("the court's west door is on the forecourt", Cue.inZone({ X = Cue.Door.X, Y = altar.Placement.Y, Z = Cue.Door.Z }))
local digger = Narrative.NPCs.Gravedigger
check("the speaker is the gravedigger who stands there", Cue.Speaker == digger.Name)
check("the gravedigger stands on the forecourt", Cue.inZone(digger))
local terrace = O.Nodes.S1_GateTerrace.Position
check("the Gate Terrace is not the forecourt", terrace ~= nil and not Cue.inZone(terrace))
check("the Bamboo Shrine is not the forecourt", not Cue.inZone(O.Altars.Altar_BambooShrine.Placement))
check("high above the forecourt is not on it", not Cue.inZone({ X = Cue.Zone.X, Y = Cue.Zone.High + 1, Z = Cue.Zone.Z }))
check("the altar stays off the tracker's long route", table.find(O.LongRoute, Cue.Altar) == nil)

check("knelt: listed among others", Cue.knelt("Altar_BambooShrine," .. Cue.Altar .. ",Altar_SnowRefuge"))
check("knelt: not a longer id that starts the same", not Cue.knelt(Cue.Altar .. "East"))
check("knelt: no attribute yet", not Cue.knelt(nil))
local here = altar.Placement
check("due: on the forecourt, never knelt, not yet shown", Cue.due("Altar_BambooShrine", here, false))
check("not due once shown this session", not Cue.due("Altar_BambooShrine", here, true))
check("not due after kneeling there", not Cue.due(Cue.Altar, here, false))
check("not due off the forecourt", not Cue.due("Altar_BambooShrine", terrace, false))
check("not due with no character", not Cue.due("Altar_BambooShrine", nil, false))
for _, word in { "north", "south", "east", "west" } do
	check("the line carries no compass word: " .. word, not string.find(string.lower(Cue.Line), word, 1, true))
end

-- 3a. The Twins' made line.
local court = O.Courts.TwinSentinels
local drums = {}
for _, piece in O.courtDressing("TwinSentinels") do
	if piece.Name == "WayDrum" then table.insert(drums, piece) end
end
check("at least eight drums on the way", #drums >= 8)
for i = 2, #drums do
	local gap = flat(drums[i - 1].At, drums[i].At)
	check(string.format("drums %d-%d stand 20 to 30 apart (%.1f)", i - 1, i, gap), gap >= 20 and gap <= 30)
end
check("the line starts by the clue standards", flat(drums[1].At, court.Clue) <= 30)
local muster = court.Gate.Muster
local musterWest = { X = muster.Center.X - muster.Size.X / 2, Z = muster.Center.Z }
check("the line ends by the forecourt before the door", flat(drums[#drums].At, musterWest) <= 30)
local grounds = court.Gate.Grounds
for i, d in drums do
	local p = d.At
	local inX = math.abs(p.X - grounds.Center.X) < grounds.Size.X / 2 - 0.01
	local inZ = math.abs(p.Z - grounds.Center.Z) < grounds.Size.Z / 2 - 0.01
	check("drum " .. i .. " lies outside the court grounds", not (inX and inZ))
	local ground = O.heightAt(p.X, p.Z) + 2 - 0.15
	check("drum " .. i .. " rests on the ground", math.abs(p.Y - (ground + 1.9)) < 0.01)
	check("drum " .. i .. " is a cylinder no higher than 5", d.Shape == "Cylinder" and d.Size[2] <= 5 and d.Size[3] <= 5)
end
for id in O.Courts do
	if id ~= "TwinSentinels" then
		for _, piece in O.courtDressing(id) do
			check(id .. " has no way drums", piece.Name ~= "WayDrum")
		end
	end
end

print(string.format("route cues: %d passed, %d failed", passed, failed))
if failed > 0 then error("route cues regression failed") end
