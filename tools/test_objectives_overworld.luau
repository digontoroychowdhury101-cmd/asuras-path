--!nonstrict
-- Ticket 07: the Objectives route once Overworld.Active is set ends at Grandmaster Shen and never names an inactive boss.
-- Run via: python3 tools/test_objectives.py test_objectives_overworld (inlines Objectives; no-op while the flag is false).
local Vector3 = { new = function(x, y, z)
	return { X = x, Y = y, Z = z }
end }
local Objectives = require("../src/shared/Objectives")
local Overworld = require("../src/shared/Overworld")

if not Overworld.Active then
	print("Objectives overworld route: skipped (Overworld.Active is false)")
	return
end
local function facts(overrides)
	local base = { Region = "MountainAscent", Bosses = {}, Altars = { Altar_SanctuaryBonfire = true }, InBoss = false, InColosseum = false, BossFelled = false, Rested = true }
	for key, value in overrides do base[key] = value end
	return base
end
local altars = { Altar_SanctuaryBonfire = true }
for _, a in Objectives.Route do altars[a.Id] = true end
local step = Objectives.resolve(facts({ Altars = altars }))
assert(step and step.Key == "Boss:GrandmasterShen", "route ends at Shen")
assert(step.Title == "Climb the Bellwood temple", "the active objective directs players to the upper hall")
local stilled = Objectives.resolve(facts({ Region = "Forest", Altars = altars, ShenLakeActive = true }))
assert(stilled and stilled.Key == "ShenLake" and stilled.Target.Position.X == Overworld.shenLake().StairToe.X,
	"the objective leads back to the water after the relic is taken")
assert(Objectives.Route[2].Id == Overworld.Gateway and Objectives.Route[#Objectives.Route].Id == "Altar_ColosseumAntechamber", "long route order")
local newcomer = Objectives.resolve(facts({ Region = "Sanctuary", Altars = { Altar_SanctuaryBonfire = true } }))
assert(newcomer and newcomer.Key == "Ascend:" .. Overworld.Gateway, "newcomer climbs to the glade")
local mid = Objectives.resolve(facts({ Region = "Forest", Altars = { Altar_SanctuaryBonfire = true, Altar_MonasteryGate = true, Altar_BellTerrace = true, Altar_BambooShrine = true, Altar_DesecratedCloister = true } }))
assert(mid and mid.Key == "Altar_RavineOverlook", "next altar in route order across regions")
-- Level bands (row 13): with the Bellwood kindled, power at Shen's level names him before the road out; below it, or with no
-- power, the next altar; once he is felled, the road again.
local bellwood = { Altar_SanctuaryBonfire = true, Altar_MonasteryGate = true, Altar_BellTerrace = true, Altar_BambooShrine = true, Altar_DesecratedCloister = true }
local ready = Objectives.resolve(facts({ Region = "Forest", Altars = bellwood, Power = 6 }))
assert(ready and ready.Key == "Boss:GrandmasterShen", "power 6 with the Bellwood kindled: Shen")
local early = Objectives.resolve(facts({ Region = "Forest", Altars = bellwood, Power = 5 }))
assert(early and early.Key == "Altar_RavineOverlook", "power 5: the next altar")
local felled = Objectives.resolve(facts({ Region = "Forest", Altars = bellwood, Power = 9, Bosses = { GrandmasterShen = true } }))
assert(felled and felled.Key == "Altar_RavineOverlook", "Shen felled: the next altar")
local unfinished = Objectives.resolve(facts({ Region = "Forest", Altars = { Altar_SanctuaryBonfire = true, Altar_MonasteryGate = true, Altar_BellTerrace = true, Altar_BambooShrine = true }, Power = 9 }))
assert(unfinished and unfinished.Key == "Altar_DesecratedCloister", "a Bellwood altar unkindled: it comes first, whatever the power")
for _, e in Objectives.Encounters do assert(e.Id == "GrandmasterShen", "inactive boss " .. e.Id) end
-- win-106: Shen sleeps on the Bellwood lake until the relic in the colossal temple's upper hall is taken; the trail leads there.
for _, e in Objectives.Encounters do
	local r = Overworld.shenLake().Relic
	assert(e.Region == "Forest" and e.Position.X == r.X and e.Position.Y == r.Y and e.Position.Z == r.Z, "Shen's encounter is the Bellwood relic")
end
assert(Objectives.regionOf("Altar_BellTerrace") == "Forest")
-- The opening road (24 Dec): each step's marker stands on the stretch from the glade to the Bell Terrace. It once sent a new
-- player to a tablet 2,813 studs from the first monk, past the shrine where this road ends, with the words "on the landing".
local gate, terrace = Overworld.Altars.Altar_MonasteryGate.Placement, Overworld.Altars.Altar_BellTerrace.Placement
local function studs(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) end
local stretch = studs(gate, terrace)
local AT_GATE = { Altar_SanctuaryBonfire = true, Altar_MonasteryGate = true }
local FORGE = { Tier = 0, Cost = 250, Material = "Spirit Iron Ore", Need = 1, Have = 0 }
local seen = {}
for _, case in {
	{ Key = "Training", Training = true, Opening = {} },
	{ Key = "FirstMonk", Opening = {} },
	{ Key = "Altar_BellTerrace", Opening = { Fought = true } },
	{ Key = "Altar_BellTerrace", Opening = { Fought = true, Read = true } },
	{ Key = "ForgeShort", Opening = { Fought = true }, Altars = { Altar_SanctuaryBonfire = true, Altar_MonasteryGate = true, Altar_BellTerrace = true } },
} do
	local r = Objectives.resolve(facts({ Region = "Forest", Altars = case.Altars or AT_GATE, Opening = case.Opening, Training = case.Training, Essence = 0, Forge = FORGE }))
	assert(r and r.Key == case.Key, "opening road: expected " .. case.Key .. ", got " .. tostring(r and r.Key))
	local at = if r.Target.Kind == "Altar" then Overworld.Altars[r.Target.Id].Placement else r.Target.Position
	assert(studs(at, gate) <= stretch and studs(at, terrace) <= stretch + 60, "opening road: the marker leaves the road at " .. r.Key)
	for _, old in { "landing", "courtyard", "ravine" } do
		assert(not string.find(string.lower(r.Title .. " " .. r.Detail), old, 1, true), r.Key .. " still names the old map's " .. old)
	end
	seen[r.Key] = at
end
local monk = Overworld.Encounters.Groups[1].Spawns[1]
assert(monk.Id == "Fo01_A" and seen.FirstMonk.X == monk.X and seen.FirstMonk.Z == monk.Z, "the monk step marks the monk himself")
print("Objectives overworld route: all checks passed")
