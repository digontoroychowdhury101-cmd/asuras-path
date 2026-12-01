--!nonstrict
-- Local Luau runner; no Explorer location. Objective tracker resolver checks.
-- Minimal Vector3 shim: the resolver only constructs and passes positions through.
local Vector3 = { new = function(x, y, z)
	return { X = x, Y = y, Z = z }
end }

local Objectives = require("../src/shared/Objectives")

local function facts(overrides)
	local base = {
		Region = "Sanctuary",
		Altars = { Altar_SanctuaryBonfire = true },
		Bloodstain = nil,
		InBoss = false,
		InColosseum = false,
		BossFelled = false,
		Rested = false,
	}
	for key, value in overrides or {} do
		base[key] = value
	end
	return base
end

-- Parsing the replicated comma list.
local parsed = Objectives.parseAltars("Altar_MonasteryGate,Altar_SanctuaryBonfire")
assert(parsed.Altar_MonasteryGate and parsed.Altar_SanctuaryBonfire and not parsed.Altar_BambooShrine, "parse altars")
assert(next(Objectives.parseAltars(nil)) == nil and next(Objectives.parseAltars("")) == nil, "parse empty")

-- Brand-new player: rest at the pre-kindled bonfire first.
local first = Objectives.resolve(facts())
assert(first and first.Key == "FirstRest" and first.Target.Kind == "Altar" and first.Target.Id == "Altar_SanctuaryBonfire", "first rest")

-- After resting: head for the Ascension portal.
local ascend = Objectives.resolve(facts({ Rested = true }))
assert(ascend and ascend.Target.Kind == "Portal" and ascend.Key == "Ascend:Altar_MonasteryGate", "ascend")

-- Returning veteran (already past the gate) is never sent back to the bonfire tutorial.
local veteran = Objectives.resolve(facts({ Altars = { Altar_SanctuaryBonfire = true, Altar_MonasteryGate = true } }))
assert(veteran and veteran.Key == "Ascend:Altar_DesecratedCloister", "veteran skips first rest")

-- In the monastery: kindle the next altar in route order.
local monastery = Objectives.resolve(facts({ Region = "DesecratedMonastery", Rested = true }))
assert(monastery and monastery.Key == "Altar_MonasteryGate" and monastery.Target.Id == "Altar_MonasteryGate", "kindle gate")

-- Bloodstain outranks the route.
local stain = Vector3.new(1, 2, 3)
local reclaim = Objectives.resolve(facts({ Region = "BambooPass", Bloodstain = stain, Rested = true }))
assert(reclaim and reclaim.Key == "Bloodstain" and reclaim.Target.Position == stain, "bloodstain priority")
-- The card names the leg the marker stages (follow-up 14): the Well for a crypt stain, the return portal home.
local well = Objectives.resolve(facts({ Region = "Sanctuary", Bloodstain = stain, StainRegion = "SanctuaryDepths", Rested = true }))
assert(well and string.find(well.Detail, "Well of Descent", 1, true), "crypt stain names the Well, not the northern gate")
local gateStain = Objectives.resolve(facts({ Region = "Sanctuary", Bloodstain = stain, StainRegion = "BambooPass", Rested = true }))
assert(gateStain and string.find(gateStain.Detail, "northern gate", 1, true), "campaign stain still names the northern gate")
local homeStain = Objectives.resolve(facts({ Region = "SanctuaryDepths", Bloodstain = stain, StainRegion = "Sanctuary", Rested = true }))
assert(homeStain and string.find(homeStain.Detail, "return portal", 1, true), "Sanctuary stain from the crypt names the return portal")
-- Same key, new wording (Studio F14: a death moved the player home and the card kept the old leg).
assert(Objectives.changed(reclaim, gateStain), "the tracker redraws when only the bloodstain detail changes")
assert(not Objectives.changed(gateStain, Objectives.resolve(facts({ Region = "Sanctuary", Bloodstain = stain, StainRegion = "BambooPass", Rested = true }))), "an identical step does not redraw")
assert(Objectives.changed(nil, reclaim) and Objectives.changed(reclaim, nil) and not Objectives.changed(nil, nil), "appearing and clearing redraw")

-- Boss fights and duels hide the tracker.
assert(Objectives.resolve(facts({ InBoss = true })) == nil, "hidden in boss")
assert(Objectives.resolve(facts({ InColosseum = true })) == nil, "hidden in colosseum")

-- All altars kindled: boss, then the Colosseum.
local all = {}
for _, altar in Objectives.Route do
	all[altar.Id] = true
end
local boss = Objectives.resolve(facts({ Region = "AshColosseum", Altars = all, Rested = true }))
assert(boss and boss.Key == "Boss" and boss.Target.Kind == "Point", "boss objective")
local duel = Objectives.resolve(facts({ Region = "AshColosseum", Altars = all, Rested = true, BossFelled = true }))
assert(duel and duel.Key == "Duel" and duel.Target == nil, "duel objective")

assert(Objectives.regionOf("Altar_BambooShrine") == "BambooPass" and Objectives.regionOf("nope") == nil, "regionOf")

local defeated = {}
for _, encounter in Objectives.Encounters do
 local active = Objectives.resolve(facts({Region=encounter.Region,Altars=all,Rested=true,Bosses=defeated}))
 assert(active and active.Key=="Boss:"..encounter.Id, "regional boss objective "..encounter.Id)
 defeated[encounter.Id]=true
end
-- Batch 22: six sovereigns lead home to Lin and the choice, never straight to PvP.
local five=table.clone(defeated);five.AzureWyrm=nil
local lastOne=Objectives.resolve(facts({Region="SkyCitadel",Altars=all,Rested=true,Bosses=five}))
assert(lastOne and lastOne.Key=="Boss:AzureWyrm", "five of six still points at the last sovereign")
local campaignDone=Objectives.resolve(facts({Region="SkyCitadel",Altars=all,Rested=true,Bosses=defeated}))
assert(campaignDone and campaignDone.Key=="Ending:Return" and campaignDone.Target.Kind=="Point" and campaignDone.Target.Position.Z==-2690, "citadel: take the bastion portal home")
local home=Objectives.resolve(facts({Region="Sanctuary",Altars=all,Rested=true,Bosses=defeated}))
assert(home and home.Key=="Ending:Return" and home.Target.Position.X==8 and home.Target.Position.Z==918, "sanctuary: Lin beside the bonfire")
local bamboo=Objectives.resolve(facts({Region="BambooPass",Altars=all,Rested=true,Bosses=defeated}))
assert(bamboo and bamboo.Target.Kind=="Altar" and bamboo.Target.Id=="Altar_BambooShrine", "other regions: travel from the local altar")
local crypt=Objectives.resolve(facts({Region="SanctuaryDepths",Altars=all,Rested=true,Bosses=defeated}))
assert(crypt and crypt.Target.Position.Z==1074, "crypt: return portal")
local remain=Objectives.resolve(facts({Region="Sanctuary",Altars=all,Rested=true,Bosses=defeated,Story={Released=true,Remained=true}}))
assert(remain and remain.Key=="Ending:Remain" and remain.Target==nil and string.find(remain.Detail,"optional",1,true), "remain: free roam, crossing still offered, duels optional")
local crossed=Objectives.resolve(facts({Region="AshColosseum",Altars=all,Rested=true,Bosses=defeated,Story={Released=true,Remained=true,Crossed=true}}))
assert(crossed and crossed.Key=="Postgame" and crossed.Target==nil and string.find(crossed.Detail,"optional",1,true), "crossed: postgame, duels optional")
local stained=Objectives.resolve(facts({Region="Sanctuary",Altars=all,Rested=true,Bosses=defeated,Bloodstain=Vector3.new(1,2,3)}))
assert(stained and stained.Key=="Bloodstain", "a bloodstain still comes first after six")
local seeded=Objectives.resolve(facts({Region="Sanctuary",Altars=all,Rested=true,Bosses=five,Story={Crossed=true}}))
assert(seeded and seeded.Key=="Boss:AzureWyrm", "story flags never count without six defeated-boss flags")
local revived=Objectives.parseAltars("GrandmasterShen,AzureWyrm")
assert(revived.GrandmasterShen and revived.AzureWyrm and not revived.TwinSentinels, "boss attribute flags parse")
-- Post-combat batch 1: the opening road. Facts are what the client publishes; progress is durable.
local GATE = { Altar_SanctuaryBonfire = true, Altar_MonasteryGate = true }
local CLOISTER = { Altar_SanctuaryBonfire = true, Altar_MonasteryGate = true, Altar_DesecratedCloister = true }
local AFFORD = { Tier = 0, Cost = 250, Material = "Spirit Iron Ore", Need = 1, Have = 1 }
local function road(o)
	local f = facts({ Region = "DesecratedMonastery", Rested = true, Altars = GATE, Opening = {}, Training = false, Essence = 500, Forge = table.clone(AFFORD), Bosses = {} })
	for k, v in o or {} do f[k] = v end
	return Objectives.resolve(f)
end
assert(road({ Training = true }).Key == "Training", "training first")
assert(road({ Training = true }).Target.Position == Objectives.Opening.Training, "training marks the phantom")
assert(road().Key == "FirstMonk", "a skipped or finished training moves on to the first real duel")
assert(road({ Training = true, Opening = { Fought = true } }).Key == "FirstInscription", "a player who walked past training and won is not sent back to it")
assert(string.find(road().Detail, "falls where you die", 1, true), "carried Essence taught where it first matters")
assert(road({ Opening = { Fought = true } }).Key == "FirstInscription", "then a useful discovery")
assert(road({ Opening = { Fought = true, Read = true } }).Key == "Altar_DesecratedCloister", "then the checkpoint across the bridge")
assert(road({ Opening = { Read = true } }).Key == "FirstMonk", "an inscription read out of order does not skip the duel")
assert(string.find(road({ Opening = { Fought = true, Read = true } }).Detail, "Gao can already", 1, true), "a ready upgrade is mentioned before the bridge")
assert(not string.find(road({ Opening = { Fought = true, Read = true }, Forge = { Tier = 0, Cost = 250, Material = "Spirit Iron Ore", Need = 1, Have = 0 } }).Detail, "Gao can already", 1, true), "not when it is not ready")
local atCloister = road({ Altars = CLOISTER, Opening = { Fought = true, Read = true } })
assert(atCloister.Key == "ForgeHome" and atCloister.Target.Kind == "Altar" and atCloister.Target.Id == "Altar_DesecratedCloister" and string.find(atCloister.Detail, "Travel to the Primal Bonfire", 1, true), "the way home is the local altar's Travel")
assert(string.find(atCloister.Detail, "250 Essence", 1, true), "the offer states the price")
local atHome = road({ Region = "Sanctuary", Altars = CLOISTER, Opening = { Fought = true, Read = true } })
assert(atHome.Key == "Forge" and atHome.Target.Position == Objectives.Opening.Smith, "home: the marker is Gao")
local short = road({ Altars = CLOISTER, Opening = { Fought = true, Read = true }, Essence = 120, Forge = { Tier = 0, Cost = 250, Material = "Spirit Iron Ore", Need = 1, Have = 0 } })
assert(short.Key == "ForgeShort" and string.find(short.Detail, "you hold 120 and 0", 1, true), "an unmet price is explained, with what is held")
assert(short.Target ~= nil, "an unmet price still points somewhere that pays it")
assert(road({ Region = "Sanctuary", Altars = CLOISTER, Opening = { Fought = true, Read = true }, Essence = 0 }).Target.Kind == "Portal", "short at home: back through the gate")
local forged = road({ Altars = CLOISTER, Opening = { Fought = true, Read = true, Forged = true } })
assert(not string.find(forged.Key, "Forge", 1, true) and forged.Key == "Boss:TwinSentinels", "forged: the campaign route resumes")
assert(road({ Opening = { Forged = true } }).Key == "Altar_DesecratedCloister", "forged early: the checkpoint is still next")
assert(road({ Region = "Sanctuary", Training = true }).Key == "Ascend:Training", "a rejoin at home resumes through the gate")
assert(road({ Region = "Sanctuary", Opening = {} }).Target.Kind == "Portal", "returned home mid-road: the marker is the gate")
assert(road({ Bloodstain = Vector3.new(1, 3, -800) }).Key == "Bloodstain", "the bloodstain still outranks the road")
local stainHome = road({ Bloodstain = Vector3.new(1, 603, 900), StainRegion = "Sanctuary", Altars = CLOISTER })
assert(stainHome.Target.Kind == "Altar" and string.find(stainHome.Detail, "Travel", 1, true), "a stain at home is reached through the altar's Travel, not across the void")
local veteran2 = road({ Altars = { Altar_MonasteryGate = true, Altar_DesecratedCloister = true, Altar_BambooShrine = true }, Opening = {} })
assert(not string.find(veteran2.Key, "Forge", 1, true) and veteran2.Key ~= "FirstMonk", "a veteran past the Bamboo Shrine never gets the opening road")
local sovereign = road({ Bosses = { TwinSentinels = true }, Opening = {} })
assert(sovereign.Key ~= "FirstMonk", "nor one who has felled a sovereign")
assert(road({ Altars = { Altar_SanctuaryBonfire = true }, Opening = {}, Region = "Sanctuary", Rested = false }).Key == "FirstRest", "first rest stays first")
assert(road({ Altars = { Altar_SanctuaryBonfire = true }, Opening = {}, Region = "Sanctuary", Rested = true }).Key == "Ascend:Altar_MonasteryGate", "then the gate")
-- Lady Lin's bell errand (QuestRules): Errand = { Stage, Bell } sits between the first rest and the opening road.
local BELL = Vector3.new(-2547, 84, -1611)
local function errand(stage, o)
	local f = { Errand = { Stage = stage, Bell = BELL } }
	for k, v in o or {} do f[k] = v end
	return f
end
-- Offer and a missing Errand change nothing: same Key, Title, Detail and Target as the old behaviour.
for _, case in {
	{ Region = "Sanctuary", Rested = false },
	{ Region = "Sanctuary", Rested = true },
	{ Region = "DesecratedMonastery", Rested = true, Altars = GATE },
	{ Region = "DesecratedMonastery", Rested = true, Altars = CLOISTER, Opening = { Fought = true, Read = true }, Essence = 500, Forge = table.clone(AFFORD) },
	{ Region = "BambooPass", Rested = true, Altars = GATE, Bloodstain = Vector3.new(1, 2, 3) },
} do
	local plain = Objectives.resolve(facts(case))
	local withOffer = Objectives.resolve(facts({ Errand = { Stage = "Offer", Bell = BELL }, Region = case.Region, Rested = case.Rested, Altars = case.Altars,
		Opening = case.Opening, Essence = case.Essence, Forge = case.Forge, Bloodstain = case.Bloodstain }))
	assert(plain ~= nil and withOffer ~= nil, "errand: Offer leaves a step in place")
	assert(plain.Key == withOffer.Key and plain.Title == withOffer.Title and plain.Detail == withOffer.Detail and plain.Target == withOffer.Target
		or (plain.Target ~= nil and withOffer.Target ~= nil and plain.Target.Kind == withOffer.Target.Kind and plain.Target.Id == withOffer.Target.Id), "errand: Offer matches the old result for " .. plain.Key)
end
assert(Objectives.resolve(facts({ Region = "Sanctuary", Rested = true, Errand = nil })).Key == "Ascend:Altar_MonasteryGate", "errand: nil Errand keeps the old route")

-- Seek: home goes through the gate, anywhere else points at the bell.
local seekHome = Objectives.resolve(facts(errand("Seek", { Region = "Sanctuary", Rested = true })))
assert(seekHome.Key == "BellRoad" and seekHome.Target.Kind == "Portal", "errand Seek at home: through the gate")
local seekNil = Objectives.resolve(facts(errand("Seek", { Region = nil, Rested = true })))
assert(seekNil.Key == "BellRoad" and seekNil.Target.Kind == "Portal", "errand Seek with no region: through the gate")
local seekAway = Objectives.resolve(facts(errand("Seek", { Region = "DesecratedMonastery", Rested = true, Altars = GATE })))
assert(seekAway.Key == "Bell" and seekAway.Target.Kind == "Point" and seekAway.Target.Position == BELL, "errand Seek in the field: the bell")
assert(Objectives.resolve(facts(errand("Seek", { Region = "BambooPass", Rested = true }))).Key == "Bell", "errand Seek in any other region: the bell")

-- Show: home marks Gao; away marks the region's last kindled altar, or nothing.
local showHome = Objectives.resolve(facts(errand("Show", { Region = "Sanctuary", Rested = true })))
assert(showHome.Key == "BellOre" and showHome.Target.Kind == "Point" and showHome.Target.Position == Objectives.Opening.Smith, "errand Show at home: Gao")
local showAltar = Objectives.resolve(facts(errand("Show", { Region = "DesecratedMonastery", Rested = true, Altars = CLOISTER })))
assert(showAltar.Key == "BellOreHome" and showAltar.Target.Kind == "Altar" and showAltar.Target.Id == "Altar_DesecratedCloister", "errand Show with a kindled altar: that altar")
assert(string.find(showAltar.Detail, "Travel to the Primal Bonfire", 1, true), "errand Show names the Travel home")
local showNone = Objectives.resolve(facts(errand("Show", { Region = "DesecratedMonastery", Rested = true, Altars = { Altar_SanctuaryBonfire = true } })))
assert(showNone.Key == "BellOreHome" and showNone.Target == nil and string.find(showNone.Detail, "Rest at an altar", 1, true), "errand Show with no altar here: no marker")
local showOther = Objectives.resolve(facts(errand("Show", { Region = "BambooPass", Rested = true, Altars = GATE })))
assert(showOther.Key == "BellOreHome" and showOther.Target == nil, "errand Show: an altar in another region does not count")

-- Done falls through to the opening road and the smith step.
local doneRoad = Objectives.resolve(facts({ Errand = { Stage = "Done", Bell = BELL }, Region = "DesecratedMonastery", Rested = true, Altars = GATE, Opening = {}, Training = false, Essence = 500, Forge = table.clone(AFFORD), Bosses = {} }))
assert(doneRoad.Key == "FirstMonk", "errand Done: the opening road resumes")
local doneSmith = Objectives.resolve(facts({ Errand = { Stage = "Done", Bell = BELL }, Region = "Sanctuary", Rested = true, Altars = CLOISTER, Opening = { Fought = true, Read = true }, Essence = 500, Forge = table.clone(AFFORD), Bosses = {} }))
assert(doneSmith.Key == "Forge" and doneSmith.Target.Position == Objectives.Opening.Smith, "errand Done: the smith step resumes")

-- Precedence: boss and colosseum return nothing, the bloodstain wins, the first rest comes first.
for _, stage in { "Seek", "Show" } do
	assert(Objectives.resolve(facts(errand(stage, { InBoss = true, Rested = true }))) == nil, "errand " .. stage .. ": nothing inside a boss arena")
	assert(Objectives.resolve(facts(errand(stage, { InColosseum = true, Rested = true }))) == nil, "errand " .. stage .. ": nothing inside the colosseum")
	local stained = Objectives.resolve(facts(errand(stage, { Region = "DesecratedMonastery", Rested = true, Altars = GATE, Bloodstain = stain })))
	assert(stained.Key == "Bloodstain", "errand " .. stage .. ": the bloodstain still wins")
	local unrested = Objectives.resolve(facts(errand(stage, { Region = "Sanctuary", Rested = false })))
	assert(unrested.Key == "FirstRest", "errand " .. stage .. ": the first rest still comes first")
end

print("Objectives: all checks passed (including six encounter routes)")
