--!strict
local Characters = require(script.Parent.CharacterService)
local Tactics = require(script.Parent.BossTactics)
local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local HandoffRules = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossHandoff)
local Duo = {}
type Encounter = { Members: { number }, Enraged: boolean, Finished: boolean, Boss: World.BossDef }
local encounters: { [string]: Encounter } = {}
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
-- frame before its KO event arrives, so "nobody alive" alone must not read as the boss having gone away.
function Duo.present(bossId: string): boolean
	for _, id in Duo.members(bossId) do
		if Characters.GetEntity(id) then return true end
	end
	return false
end
-- A Twin under a killing deathblow is already felled: its KO lands when the execution ends (CombatRules, the
-- DeathblowVictim exit). Expansion M4-02: two falls that close together complete the fight with no oath.
local function executed(id: number): boolean
	local e = Characters.GetEntity(id)
	return e ~= nil and e.Fighter.State == "DeathblowVictim" and (e.Fighter.PendingKO or e.Fighter.ActiveHP <= 0)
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
				Characters.RestoreFighter(survivor)
				Characters.Cinematic(survivor, 2)
				e.Model:SetAttribute("AsuraBossEnraged", true)
				e.Model:SetAttribute("AsuraAffinity", "Lightning+Iron")
				Tactics.enrage(survivor, if survivor == encounter.Members[1] and boss.Partner then boss.Partner.Attacks else boss.Phases[1].Attacks or {})
				Characters.Cue("BossEnrage", survivor, { boss = bossId, duration = 2, name = "Oath of the Fallen", affinity = "Lightning+Iron",
					members = encounter.Members, survivor = e.Model.Name, shot = HandoffRules.shot("Enrage") })
				return false, survivor
			end
		end
		return false, nil
	end
	encounter.Finished = true
	return true
end
function Duo.forget(bossId: string)
	for _, id in Duo.members(bossId) do Tactics.reset(id) end
	encounters[bossId] = nil
end
return Duo
