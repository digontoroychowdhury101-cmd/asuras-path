--!strict
local Characters = require(script.Parent.CharacterService)
local Tactics = require(script.Parent.BossTactics)
local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local HandoffRules = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossHandoff)
local Narrative = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.NarrativeCatalog)
local Duo = {}
type Encounter = { Members: { number }, Enraged: boolean, Finished: boolean, Boss: World.BossDef, Paired: boolean? }

-- The last Twin's body names its partner for one shared finish (R-02). BossCinematics reads the same name.
local FINISH_PAIR = "AsuraFinishPair"
local LIES = "AsuraLies" -- a fallen Twin stays where he fell until his brother falls too (CharacterService, EnemyDissolve)
local encounters: { [string]: Encounter } = {}
-- The oath cut on a pair's court (NarrativeCatalog.Carvings, found by its Court): the enrage banner's second line, so the
-- survivor takes up the fallen one's moves under the words the player read at the gate. Nil for a boss without one.
local function oathLine(bossId: string): string?
	for _, carving in Narrative.Carvings do
		if carving.Court == bossId and carving.Oath then
			return carving.Oath
		end
	end
	return nil
end
function Duo.register(boss: World.BossDef, members: { number })
	encounters[boss.Id] = { Members = members, Enraged = false, Finished = false, Boss = boss }
end
function Duo.members(bossId: string): { number }
	local encounter = encounters[bossId]
	return if encounter then encounter.Members else {}
end
function Duo.alive(bossId: string): number?
	for _, id in Duo.members(bossId) do
		local e = Characters.GetEntity(id)
		if e and e.Fighter.State ~= "KO" then return id end
	end
	return nil
end
-- Any Twin still in the world, a corpse included. A killing blow landed outside the simulation step (an area hit) sets KO a
-- frame before its KO event arrives, so "nobody alive" alone must not read as the boss having gone away. The one who lies
-- by his brother (LIES) does not count: should the survivor vanish, the fight still resets.
function Duo.present(bossId: string): boolean
	for _, id in Duo.members(bossId) do
		local e = Characters.GetEntity(id)
		if e and not e.Model:GetAttribute(LIES) then return true end
	end
	return false
end
-- A Twin under a killing deathblow is already felled: its KO lands when the execution ends (CombatRules, the
-- DeathblowVictim exit). Expansion M4-02: two falls that close together complete the fight with no oath.
local function executed(id: number): boolean
	local e = Characters.GetEntity(id)
	return e ~= nil and e.Fighter.State == "DeathblowVictim" and (e.Fighter.PendingKO or e.Fighter.ActiveHP <= 0)
end
-- R-02 (O-D12): a fight with no oath was two falls at almost the same moment, so one finish shot covers both Twins.
-- The cue goes out once: at the first fall that proves it (its partner is mid-execution), or at the win if both fell at once.
local function pairFinish(encounter: Encounter, bossId: string, victim: number, partner: number)
	if encounter.Paired then return end -- a finish cue already went out for this fight
	encounter.Paired = true
	local body = Characters.GetEntity(victim)
	if body then body.Model:SetAttribute(FINISH_PAIR, partner) end
	Characters.Cue("BossFinish", victim, { boss = bossId, with = partner })
end

-- True when the encounter is won; the second value is the Twin who just swore the oath (the
-- caller opens the "Enrage" handoff for the participants). A survivor already being executed swears
-- nothing; its own KO completes the encounter.
function Duo.onKO(bossId: string, victim: number): (boolean, number?)
	local encounter = encounters[bossId]
	if not encounter or encounter.Finished then return false, nil end
	Tactics.reset(victim)
	local survivor = Duo.alive(bossId)
	if survivor then
		if #encounter.Members == 2 and not encounter.Enraged and not executed(survivor) then
			encounter.Enraged = true
			local e = Characters.GetEntity(survivor)
			local boss = encounter.Boss
			if e then
				local fallen = Characters.GetEntity(victim)
				if fallen then fallen.Model:SetAttribute(LIES, true) end
				Characters.RestoreFighter(survivor)
				Characters.Cinematic(survivor, 2)
				e.Model:SetAttribute("AsuraBossEnraged", true)
				e.Model:SetAttribute("AsuraAffinity", "Lightning+Iron")
				Tactics.enrage(survivor, if survivor == encounter.Members[1] and boss.Partner then boss.Partner.Attacks else boss.Phases[1].Attacks or {})
				Characters.Cue("BossEnrage", survivor, { boss = bossId, duration = 2, name = "Oath of the Fallen", affinity = "Lightning+Iron",
					members = encounter.Members, survivor = e.Model.Name, shot = HandoffRules.shot("Enrage"), line = oathLine(bossId) })
				return false, survivor
			end
		end
		if #encounter.Members == 2 and not encounter.Enraged and executed(survivor) then pairFinish(encounter, bossId, victim, survivor) end
		return false, nil
	end
	encounter.Finished = true
	for _, id in encounter.Members do
		local e = Characters.GetEntity(id)
		if e then e.Model:SetAttribute(LIES, nil) end
	end
	if #encounter.Members == 2 and not encounter.Enraged then
		pairFinish(encounter, bossId, victim, if encounter.Members[1] == victim then encounter.Members[2] else encounter.Members[1])
	end
	return true
end
-- One BossFinish per fight: the first sender claims it and later ones skip. A fight with no encounter (not a duo) is always free.
-- register() makes a fresh encounter, so a retry after a wipe claims again.
function Duo.claimFinish(bossId: string): boolean
	local encounter = encounters[bossId]
	if not encounter then return true end
	if encounter.Paired then return false end
	encounter.Paired = true
	return true
end
function Duo.forget(bossId: string)
	for _, id in Duo.members(bossId) do Tactics.reset(id) end
	encounters[bossId] = nil
end
return Duo
