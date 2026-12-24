--!strict
local hasScript = pcall(function() return script.Parent end)
local Ending: any = if hasScript then require(script.Parent.EndingRules) else require("./EndingRules")
local Overworld: any = if hasScript then require(script.Parent.Overworld) else require("./Overworld")
local Objectives = {}

export type Facts = {
	Region: string?,
	Bosses: { [string]: boolean }?,
	Altars: { [string]: boolean },
	Bloodstain: Vector3?,
	StainRegion: string?, -- region the bloodstain lies in (portal-aware guidance, #28)
	InBoss: boolean,
	InColosseum: boolean,
	BossFelled: boolean,
	ShenLakeActive: boolean?,
	-- True once the player has rested at any altar this session (teaches the rest loop first).
	Rested: boolean,
	Story: { [string]: boolean }?, -- saved story flags replicated in AsuraStory
	Errand: { Stage: string, Bell: Vector3 }?, -- Lady Lin's bell errand (QuestRules.stage) and where the bell hangs
	Ledger: { Stage: string }?, -- Chapter gravedigger's ledger road story (QuestRules.Ledger.stage)
	-- The opening road (nil until the server has published them; the route then reads as before).
	Opening: { [string]: boolean }?, -- durable milestones (ProgressionRules.milestones): Fought, Read, Forged
	Training: boolean?, -- the ten-step training is unfinished and not skipped
	Essence: number?, -- everything held, recorded and not yet recorded: Gao's conversation records the rest first
	Forge: { Tier: number, Cost: number, Material: string, Need: number, Have: number }?, -- the weapon in hand's next tier
	Power: number?, -- RegionGates.power(AsuraLevel, forge tier); nil keeps the route as before level bands
}

export type Target = { Kind: "Altar", Id: string } | { Kind: "Portal" } | { Kind: "Point", Position: Vector3 }

export type Objective = {
	Key: string,
	Title: string,
	Detail: string,
	Target: Target?,
}

type AltarInfo = { Id: string, Name: string, Region: string }

local ROUTE: { AltarInfo } = {
	{ Id = "Altar_SanctuaryBonfire", Name = "Primal Bonfire", Region = "Sanctuary" },
	{ Id = "Altar_MonasteryGate", Name = "Monastery Gate", Region = "DesecratedMonastery" },
	{ Id = "Altar_DesecratedCloister", Name = "Desecrated Cloister", Region = "DesecratedMonastery" },
	{ Id = "Altar_BambooShrine", Name = "Whispering Bamboo Shrine", Region = "BambooPass" },
	{ Id = "Altar_ColosseumAntechamber", Name = "Colosseum Antechamber", Region = "AshColosseum" },
}
-- Overworld cutover: the long route's altars in walking order after the lobby bonfire. The opening
-- road keeps its index contract (3 = first kindle, 4 and 5 end it), so Bell Terrace takes the Cloister's slot.
if Overworld.Active then
	ROUTE = { ROUTE[1] }
	for _, id in Overworld.LongRoute do
		local altar = Overworld.Altars[id]
		if altar then
			table.insert(ROUTE, { Id = id, Name = altar.Name, Region = altar.Region })
		end
	end
end
Objectives.Route = ROUTE

local function vec(p: any): Vector3 return Vector3.new(p.X, p.Y, p.Z) end
-- RegionGates.BossLevels, loaded the first time a Power fact arrives, so a caller without one never needs it.
local Gates: any = nil
local function bossLevel(id: string): number
	if not Gates then Gates = if hasScript then require(script.Parent.RegionGates) else require("./RegionGates") end
	return Gates.BossLevels[id]
end
-- Overworld: Shen sleeps until the relic in the Bellwood colossal temple's upper hall is taken, so the trail leads there (win-106).
local BOSS_APPROACH = if Overworld.Active then vec(Overworld.shenLake().Relic) else Vector3.new(0, 3, -1880)
local LAKE_APPROACH = if Overworld.Active then vec(Overworld.shenLake().StairToe) else BOSS_APPROACH
-- The Sanctuary's northern gate always delivers to this altar (WorldDefinitions.Sanctuary.PortalDestination).
local PORTAL_ARRIVAL = ROUTE[2]

-- Sanctuary wording (batch 07, #29): name the portal's real destination first, then the next leg.
function Objectives.portalDetail(altar: AltarInfo): string
	if altar.Id == PORTAL_ARRIVAL.Id then
		return "The northern gate opens on the " .. PORTAL_ARRIVAL.Name .. " · kneel at its altar"
	end
	local leg = if altar.Region == PORTAL_ARRIVAL.Region then "press on through the monastery" else "travel on"
	return "The northern gate opens on the " .. PORTAL_ARRIVAL.Name .. " · then " .. leg .. " to the " .. altar.Name
end

function Objectives.parseAltars(value: any): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if type(value) == "string" then
		for id in string.gmatch(value, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

function Objectives.regionOf(altarId: string): string?
	local expanded: { [string]: string } = { Altar_BellTerrace = "BambooPass", Altar_SanctuaryDepths = "SanctuaryDepths", Altar_CelestialPagoda = "CelestialPagoda", Altar_SkyCitadel = "SkyCitadel" }
	if expanded[altarId] and not Overworld.Active then return expanded[altarId] end
	for _, altar in ROUTE do
		if altar.Id == altarId then
			return altar.Region
		end
	end
	return nil
end

local ENCOUNTERS: { { Id: string, Name: string, Region: string, Position: Vector3 } } = {
	{ Id = "TwinSentinels", Name = "The Twin Sentinels", Region = "DesecratedMonastery", Position = Vector3.new(300, 3, -822) },
	{ Id = "VenerableBaize", Name = "Drust", Region = "BambooPass", Position = Vector3.new(0, 3, -1362) },
	{ Id = "GrandmasterShen", Name = "Anselm", Region = "AshColosseum", Position = BOSS_APPROACH },
	{ Id = "SlumberingTitan", Name = "Cairn", Region = "SanctuaryDepths", Position = Vector3.new(520, 3, 988) },
	{ Id = "SovereignWu", Name = "Hester", Region = "CelestialPagoda", Position = Vector3.new(0, 3, -2272) },
	{ Id = "AzureWyrm", Name = "Skarn", Region = "SkyCitadel", Position = Vector3.new(0, 3, -2722) },
}
if Overworld.Active then -- the inactive sovereigns are never named as a next objective
	ENCOUNTERS = { { Id = "GrandmasterShen", Name = "Anselm", Region = Overworld.shenLake().Region, Position = BOSS_APPROACH } }
end
Objectives.Encounters = ENCOUNTERS

-- The opening road, once the Monastery Gate is kindled: training, the lone monk, the inscription
-- (old map only), the Cloister, then home to Gao. Each step falls away on durable progress, so a
-- rejoin, a death or an out-of-order discovery resumes at the right place. Never a wall: any step can be
-- walked past, and the road ends for good at the Bamboo Shrine or the first sovereign.
local FIRST_MONK = Vector3.new(0, 3, -786) -- World spawn DM_Monk_Courtyard_A
local TRAINING = Vector3.new(15, 3, -705) -- World spawn DM_Sparring_Phantom
local INSCRIPTION: Vector3? = Vector3.new(13, 3, -740) -- NarrativeCatalog.Lore.Pillars: on the landing, out of every patrol's sight
local MONK_TITLE, MONK_LEG = "Fell the monk in the courtyard", "fell the monk in the courtyard"
local TRAINING_LEG, CLOISTER_ROAD, CLOISTER_LEG = "train at the landing", "Cross the ravine bridge", "cross the bridge to the "
if Overworld.Active then -- the glade teaches first, then the lone monk (Fo01) on the road to the Bell Terrace
	FIRST_MONK, TRAINING = vec(Overworld.Encounters.Groups[1].Spawns[1]), vec(Overworld.Training.Placement)
	-- No tablet stands on this road: the nearest is about 1,700 studs past the Bamboo Shrine, where the road ends. So no reading step.
	INSCRIPTION = nil
	MONK_TITLE, MONK_LEG = "Fell the monk on the road", "fell the monk on the Bell Terrace road"
	TRAINING_LEG, CLOISTER_ROAD, CLOISTER_LEG = "train in the glade", "Follow the road on from the glade", "follow the road to the "
end
local SMITH = Vector3.new(-86, 603, 899) -- NarrativeCatalog.NPCs.Gao
Objectives.Opening = table.freeze({ FirstMonk = FIRST_MONK, Training = TRAINING, Inscription = INSCRIPTION, Smith = SMITH })
local CLOISTER = ROUTE[3]

-- The last kindled altar in this region, from which Travel leaves it.
local function altarHere(facts: Facts): AltarInfo?
	local found: AltarInfo? = nil
	for _, altar in ROUTE do
		if altar.Region ~= "Sanctuary" and altar.Region == facts.Region and facts.Altars[altar.Id] then found = altar end
	end
	return found
end

local function inMonastery(facts: Facts, key: string, title: string, detail: string, leg: string, target: Target): Objective?
	if facts.Region == "Sanctuary" or facts.Region == nil then
		return { Key = "Ascend:" .. key, Title = "Climb the Ascension Stairs",
			Detail = "The northern gate opens on the " .. PORTAL_ARRIVAL.Name .. " · then " .. leg, Target = { Kind = "Portal" } }
	elseif facts.Region == PORTAL_ARRIVAL.Region then
		return { Key = key, Title = title, Detail = detail, Target = target }
	end
	return nil
end

local function smithStep(facts: Facts): Objective?
	local forge = facts.Forge
	local essence = facts.Essence or 0
	if not forge then return nil end
	if essence < forge.Cost or forge.Have < forge.Need then
		local short = string.format("+%d asks %d Essence and %d %s · you hold %d and %d", forge.Tier + 1, forge.Cost, forge.Need, forge.Material, essence, forge.Have)
		return inMonastery(facts, "ForgeShort", "Earn what Gao asks", short .. " · foes pay both", "foes pay what Gao asks",
			{ Kind = "Point", Position = FIRST_MONK })
	end
	local offer = string.format("+%d for %d Essence and %d %s · you hold enough", forge.Tier + 1, forge.Cost, forge.Need, forge.Material)
	if facts.Region == "Sanctuary" or facts.Region == nil then
		return { Key = "Forge", Title = "Reinforce with Master Smith Gao", Detail = offer .. " · his forge is west of the bonfire",
			Target = { Kind = "Point", Position = SMITH } }
	end
	local altar = altarHere(facts)
	return { Key = "ForgeHome", Title = "Return to Master Smith Gao",
		Detail = if altar then "Kneel at the " .. altar.Name .. " and Travel to the " .. ROUTE[1].Name .. " · " .. offer
			else "Rest at an altar and Travel to the " .. ROUTE[1].Name .. " · " .. offer,
		Target = if altar then { Kind = "Altar", Id = altar.Id } else nil }
end

-- Lady Lin's errand (QuestRules), once taken: the iron under the tongueless bell, then Gao. The bell hangs on the
-- opening road itself (encounter Fo01, between the Monastery Gate and Bell Terrace altars), so it leads that road.
local function bellStep(facts: Facts): Objective?
	local errand = facts.Errand
	if not errand then return nil end
	local home = facts.Region == "Sanctuary" or facts.Region == nil
	if errand.Stage == "Seek" then
		if home then
			return { Key = "BellRoad", Title = "Climb the Ascension Stairs",
				Detail = "The northern gate opens on the " .. PORTAL_ARRIVAL.Name .. " · the bell hangs on the road past it", Target = { Kind = "Portal" } }
		end
		return { Key = "Bell", Title = "Take the iron from under the bell",
			Detail = "A monk keeps the tongueless bell on the Bell Terrace road, past the glade · he will not step aside",
			Target = { Kind = "Point", Position = errand.Bell } }
	elseif errand.Stage == "Show" then
		if home then
			return { Key = "BellOre", Title = "Show the iron to Master Smith Gao", Detail = "His forge is west of the bonfire",
				Target = { Kind = "Point", Position = SMITH } }
		end
		local altar = altarHere(facts)
		return { Key = "BellOreHome", Title = "Bring the iron to Master Smith Gao",
			Detail = if altar then "Kneel at the " .. altar.Name .. " and Travel to the " .. ROUTE[1].Name else "Rest at an altar and Travel to the " .. ROUTE[1].Name,
			Target = if altar then { Kind = "Altar", Id = altar.Id } else nil }
	end
	return nil
end

-- Expansion M1-06: the Chapter gravedigger's road story (QuestRules.Ledger). Shows one step once accepted; nil before or after.
local function ledgerStep(facts: Facts): Objective?
	local ledger = facts.Ledger
	if not ledger or ledger.Stage ~= "Accepted" then return nil end
	local story = facts.Story or {}
	if story.CarryingRobbedBowl then
		return { Key = "LedgerBowl", Title = "Return the robbed bowl", Detail = "Lay the robbed bowl before the Chapter digger" }
	end
	if story.LedgerFromDigger then
		return { Key = "LedgerHandover", Title = "Return the ledger", Detail = "Take the ledger to the Chapter digger at the Frostmere ossuary" }
	end
	return {
		Key = "Ledger",
		Title = "Get the grave robbers' ledger",
		Detail = "Take the ledger at the Canyon Tomb camp, or bring the robbed bowl to the Frostmere digger",
		Target = nil,
	}
end

local function opening(facts: Facts): Objective?
	local done = facts.Opening
	if not done or not facts.Altars[PORTAL_ARRIVAL.Id] or facts.Altars[ROUTE[4].Id] or facts.Altars[ROUTE[5].Id] or next(facts.Bosses or {}) ~= nil then
		return nil
	end
	local kindled = facts.Altars[CLOISTER.Id] == true
	if done.Forged and kindled then return nil end
	if not kindled and not done.Forged then
		if facts.Training and not done.Fought then -- never sent back to train once past it: TutorialRules.hint covers the rest
			return inMonastery(facts, "Training", "Train with the Sparring Phantom", "It cannot kill you · skip from its card if you already know the way",
				TRAINING_LEG, { Kind = "Point", Position = TRAINING })
		elseif not done.Fought then
			return inMonastery(facts, "FirstMonk", MONK_TITLE, "Felled foes leave Essence and Spirit Iron Ore · Essence you carry falls where you die",
				MONK_LEG, { Kind = "Point", Position = FIRST_MONK })
		elseif INSCRIPTION and not done.Read then
			return inMonastery(facts, "FirstInscription", "Read the glowing inscription", "It stands on the landing · inscriptions pay Essence once and the Codex keeps them",
				"read the inscription on the landing", { Kind = "Point", Position = INSCRIPTION })
		end
	end
	if not kindled then
		local forge = facts.Forge
		local ready = not done.Forged and forge ~= nil and (facts.Essence or 0) >= forge.Cost and forge.Have >= forge.Need
		return inMonastery(facts, CLOISTER.Id, "Kindle the " .. CLOISTER.Name,
			CLOISTER_ROAD .. " · resting there moves your return point" .. (if ready then " · Gao can already reinforce your blade" else ""),
			CLOISTER_LEG .. CLOISTER.Name, { Kind = "Altar", Id = CLOISTER.Id })
	end
	return smithStep(facts)
end

-- Whether the tracker must redraw: a new step, or the same step with new wording (the bloodstain
-- card names a different leg after a death moves the player to another region; follow-up 14).
function Objectives.changed(shown: Objective?, latest: Objective?): boolean
	if shown == nil or latest == nil then return shown ~= latest end
	return shown.Key ~= latest.Key or shown.Title ~= latest.Title or shown.Detail ~= latest.Detail
end

-- Each live court's objective line, named here so nothing points at a court before its Requires boss falls.
local COURT_LINES: { [string]: { Title: string, Detail: string } } = {
	TwinSentinels = { Title = "Challenge the Twin Sentinels",
		Detail = "Their court stands on the high shelf east of the Bellwood · from the Bamboo Shrine, go east, then south along the court's west wall to its gate" },
	AzureWyrm = { Title = "Challenge Skarn, Wyrm of the Ashen Stair",
		Detail = "His storm crowns the summit east of the Abbot's peak · from the viewpoint above the White Pass, take the Storm Trail north and climb the cut stairs to the arch" },
	SovereignWu = { Title = "Challenge Hester, the Starless Oracle",
		Detail = "Her ruined observatory stands on the Amberfall Ravine plateau · from the Caravan Descent, take the road south to the shelf and climb the stair east to the west door" },
}

function Objectives.resolve(facts: Facts): Objective?
	if facts.InColosseum or facts.InBoss then
		return nil
	end
	if facts.Bloodstain then
		return {
			Key = "Bloodstain",
			Title = "Reclaim your lost essence",
			-- Name the leg the marker stages (RouteGuide): the Well for the crypt, the return portal home.
			Detail = if facts.Region == "Sanctuary" and facts.StainRegion == "SanctuaryDepths"
				then "Take the Well of Descent first · the marker then leads to your bloodstain"
				elseif facts.Region == "Sanctuary" and facts.StainRegion ~= nil and facts.StainRegion ~= "Sanctuary"
				then "Take the northern gate first · the marker then leads to your bloodstain"
				elseif facts.StainRegion == "Sanctuary" and (facts.Region == "SanctuaryDepths" or facts.Region == "SkyCitadel")
				then "Take the return portal first · the marker then leads to your bloodstain"
				elseif facts.StainRegion == "Sanctuary" and facts.Region ~= "Sanctuary" and altarHere(facts) ~= nil
				then "Kneel at the " .. (altarHere(facts) :: AltarInfo).Name .. " and Travel to the " .. ROUTE[1].Name .. " · the marker then leads to your bloodstain"
				else "Return to your bloodstain before you fall again",
			Target = if facts.StainRegion == "Sanctuary" and facts.Region ~= "Sanctuary" and altarHere(facts) ~= nil
				then { Kind = "Altar", Id = (altarHere(facts) :: AltarInfo).Id }
				else { Kind = "Point", Position = facts.Bloodstain },
		}
	end
	-- Six sovereigns at rest (batch 22): home to Lin, then the choice; PvP is never the conclusion.
	if facts.Bosses then
		local home = nil
		for _, id in { ROUTE[2].Id, ROUTE[3].Id, ROUTE[4].Id, ROUTE[5].Id, "Altar_SanctuaryDepths", "Altar_CelestialPagoda", "Altar_SkyCitadel" } do
			if not home and facts.Altars[id] and Objectives.regionOf(id) == facts.Region then home = id end
		end
		local ending = Ending.objective(Ending.stage(facts.Bosses, facts.Story), facts.Region, home)
		if ending then return ending end
	end
	-- New profiles start with the bonfire pre-kindled; still walk a newcomer through one rest.
	local bonfire = ROUTE[1]
	if not facts.Rested and not facts.Altars[ROUTE[2].Id] and (facts.Region == "Sanctuary" or facts.Region == nil) then
		return {
			Key = "FirstRest",
			Title = "Kneel at the " .. bonfire.Name,
			Detail = "Resting sets your respawn point and refills your gourd",
			Target = { Kind = "Altar", Id = bonfire.Id },
		}
	end
	local errand = bellStep(facts)
	if errand then return errand end
	local ledger = ledgerStep(facts)
	if ledger then return ledger end
	local road = opening(facts)
	if road then return road end
	for _, altar in ROUTE do
		if not facts.Altars[altar.Id] and (Overworld.Active or not facts.Bosses or altar.Region == facts.Region or facts.Region == "Sanctuary" or facts.Region == nil) then
			-- Level bands (LEVEL_BANDS_RESEARCH_2026-12-08.md, row 11): with the Bellwood kindled, a player strong enough for
			-- the Abbot is sent to him before the road leaves the Bellwood. Below his level, or with no Power fact, the route reads on.
			if Overworld.Active and altar.Region ~= "Forest" and altar.Region ~= "Sanctuary" and facts.Power ~= nil
				and facts.Bosses ~= nil and not facts.Bosses.GrandmasterShen and facts.Power >= bossLevel("GrandmasterShen") then
				break
			end
			if altar.Region == "Sanctuary" then
				return {
					Key = altar.Id,
					Title = "Kneel at the " .. altar.Name,
					Detail = "Resting sets your respawn point and refills your gourd",
					Target = { Kind = "Altar", Id = altar.Id },
				}
			elseif facts.Region == "Sanctuary" or facts.Region == nil then
				return {
					Key = "Ascend:" .. altar.Id,
					Title = "Climb the Ascension Stairs",
					Detail = Objectives.portalDetail(altar),
					Target = { Kind = "Portal" },
				}
			end
			return {
				Key = altar.Id,
				Title = "Kindle the " .. altar.Name,
				Detail = if altar.Id == PORTAL_ARRIVAL.Id then "The altar stands just ahead of the portal · rest to set your checkpoint"
					else "Fight your way forward: altars mark safe ground",
				Target = { Kind = "Altar", Id = altar.Id },
			}
		end
	end
	if facts.Bosses then
		local nextBoss = nil
		for _, boss in ENCOUNTERS do
			if not facts.Bosses[boss.Id] then
				nextBoss = nextBoss or boss
				if boss.Region == facts.Region then nextBoss = boss; break end
			end
		end
		if nextBoss then
			if Overworld.Active and nextBoss.Id == "GrandmasterShen" then
				if facts.ShenLakeActive then
					return { Key = "ShenLake", Title = "Descend to Bellwood Lake", Detail = "Step onto the stilled water to face Anselm",
						Target = { Kind = "Point", Position = LAKE_APPROACH } }
				end
				return { Key = "Boss:GrandmasterShen", Title = "Climb the Bellwood temple", Detail = "Take the Abbot's relic from the upper hall",
					Target = { Kind = "Point", Position = BOSS_APPROACH } }
			end
			local approach = nextBoss.Position
			-- The Well of Descent south of the plaza (SanctuaryRoutes.Marks.CryptDescent, batch 16).
			if nextBoss.Id == "SlumberingTitan" and facts.Region == "Sanctuary" then approach = Vector3.new(0, 605, 996) end
			return { Key = "Boss:" .. nextBoss.Id, Title = "Challenge " .. nextBoss.Name,
				Detail = "Traverse the arena mist in " .. string.gsub(nextBoss.Region, "(%l)(%u)", "%1 %2"), Target = { Kind = "Point", Position = approach } }
		end
		local court, rank = nil, math.huge
		if Overworld.Active then
			for id, candidate in Overworld.Courts do
				if candidate.Gate.Away then continue end -- on trial: no tracker line yet
				if facts.Bosses[id] or (candidate.Requires and not facts.Bosses[candidate.Requires]) then continue end
				local order = if candidate.Region == facts.Region then 0 else table.find(Overworld.RegionIds, candidate.Region) or math.huge
				if not court or order < rank or (order == rank and id < court.Id) then
					court, rank = candidate, order
				end
			end
		end
		if court then
			local lines = COURT_LINES[court.Id]
			return { Key = "Boss:" .. court.Id, Title = if lines then lines.Title else "Challenge the guardian of " .. court.Name,
				Detail = if lines then lines.Detail else "Its gate stands in " .. string.gsub(court.Region, "(%l)(%u)", "%1 %2"),
				Target = { Kind = "Point", Position = vec(court.Gate.Outside) } }
		end
	elseif not facts.BossFelled then
		return {
			Key = "Boss",
			Title = if Overworld.Active then "Climb the Bellwood temple" else "Pass the fog gate",
			Detail = if Overworld.Active then "Take what the Fallen Abbot left in the upper hall" else "Anselm awaits beyond the Ash Colosseum",
			Target = { Kind = "Point", Position = BOSS_APPROACH },
		}
	end
	return {
		Key = "Duel",
		Title = "Prove yourself in the Colosseum",
		Detail = "Travel to the Sanctuary and challenge a rival on the east balcony",
		Target = nil,
	}
end

return Objectives
