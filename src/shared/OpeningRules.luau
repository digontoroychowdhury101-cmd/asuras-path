--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/OpeningRules
-- The new opening, first slice (creator interview, 14 Dec): the player is loaned an endgame kit, fights the Bell
-- Warden at the Gateway Glade, both fall, a silver-white thread lifts the player, and they wake at the Glade with
-- nothing. Pure data and rules; OpeningService runs it, OpeningController shows it.
-- The loan lives in server memory only: wrap() answers the loaned player's hooks from the loan and refuses every
-- hook that writes the save, so nothing of it reaches the profile.
local Rules = {}

-- The switch. OFF until the creator has seen the opening, so today's prologue and tutorial stay as they are.
-- In Studio, the workspace attribute AsuraNewOpening = true turns it on for one Play.
Rules.Enabled = false
Rules.Attribute = "AsuraNewOpening"
-- The player attribute that names the beat on screen (Cutscene, Duel, Fall, Thread, Wake; nil when none). Not
-- "AsuraOpening": WorldService mirrors the milestone string there for every player ("" for a newcomer).
Rules.Beat = "AsuraOpeningBeat"
Rules.Flag = "OpeningDone" -- souls.world.story, written once after the loan is gone
Rules.FriendName = "The Bell Warden"

-- Seconds per beat. The duel ends at Duel.Max, or once a fighter is held at the floor after Duel.Min.
Rules.Cutscene = 8
Rules.Duel = { Min = 40, Max = 90 }
Rules.Fall = 3
Rules.Thread = 4.5
Rules.Wake = 4
Rules.Lift = 9 -- studs the thread lifts the body

-- Every on-screen line, 12 words or fewer (tested).
Rules.Lines = table.freeze({
	Cutscene = table.freeze({ "The Bell Warden. Your oldest friend.", "He guards the first chain. You came to cut it." }),
	Duel = "Only one of you was meant to walk away.",
	Fall = "Neither of you does.",
	Thread = "A thread holds you.",
	Wake = "Everything is gone. Walk.",
	Skip = "Skip",
})

-- Onboarding funnel numbers (opening_onboarding.md); the old training steps move up by TrainingOffset while the
-- switch is on, so each funnel stays in order.
Rules.Funnel = table.freeze({ LoanOn = 4, CutsceneEnd = 8, DuelStart = 9, DuelEnd = 10, ThreadWake = 11 })
Rules.TrainingOffset = 19

-- The loaned kit: an endgame build, never saved.
Rules.Loan = table.freeze({
	Main = "Jian", Off = "Dao", Reinforce = 10, Armor = "IronOath", ArmorLevel = 5, Mastery = 5000,
	Attributes = table.freeze({ Vigor = 60, Endurance = 45, Strength = 55, Dexterity = 55, ArcaneQi = 30 }),
})
-- Hooks that write the save or change the kit: refused while loaned.
Rules.Refused = table.freeze({ "Rest", "Heal", "Interact", "LevelUp", "Swap", "Travel", "Skip" })

-- Ground (X, Z) at the Gateway Glade: the duel faces up the shelf toward the Bellwood, well clear of the Sparring
-- Phantom's ring (64+ studs) so the tutorial never touches the fighters. Each player in a server gets a lane.
Rules.Arena = table.freeze({ X = -2200, Z = -1480, FaceZ = -1600, Gap = 14, Lane = 40 })
Rules.WakeAt = table.freeze({ X = -2192, Z = -1414 }) -- beside the Glade altar, facing the same way

function Rules.enabled(attribute: any): boolean
	return Rules.Enabled or attribute == true
end

-- A newcomer (nothing kindled past the Primal Bonfire) who has not finished the opening.
function Rules.due(souls: any): boolean
	local world = souls and souls.world
	if type(world) ~= "table" or (world.story and world.story[Rules.Flag]) then return false end
	for id in world.altars or {} do
		if id ~= "Altar_SanctuaryBonfire" then return false end
	end
	return next(world.bosses or {}) == nil
end

-- The record view ProfileStore.DeriveStats reads for the loan (the Colosseum's rankedStats builds one the same way).
function Rules.loanView(): any
	local loan = Rules.Loan
	return {
		attributes = table.clone(loan.Attributes),
		inventory = { mainhand = loan.Main, reinforcement = { [loan.Main] = loan.Reinforce } },
		rpg = { Weapons = {}, Mastery = { [loan.Main] = loan.Mastery }, Armor = { [loan.Armor] = { Level = loan.ArmorLevel } }, ArmorSet = loan.Armor },
		world = nil,
	}
end

function Rules.duelOver(elapsed: number, playerFloored: boolean, friendFloored: boolean): boolean
	return elapsed >= Rules.Duel.Max or (elapsed >= Rules.Duel.Min and (playerFloored or friendFloored))
end

-- Hooks for CharacterService: `loanOf(userId)` returns the loan (with its Stats) or nil. Players without a loan get
-- the base hooks unchanged.
function Rules.wrap(base: any, loanOf: (number) -> any?): any
	local wrapped = table.clone(base)
	local stats, loadout, canEquip = base.Stats, base.Loadout, base.CanEquip
	wrapped.Stats = function(userId: number): any
		local loan = loanOf(userId)
		if loan then return loan.Stats end
		return if stats then stats(userId) else nil
	end
	wrapped.Loadout = function(userId: number): (string?, string?)
		if loanOf(userId) then return Rules.Loan.Main, Rules.Loan.Off end
		if loadout then return loadout(userId) end
		return nil, nil
	end
	wrapped.CanEquip = function(userId: number, weapon: string): boolean
		if loanOf(userId) then return weapon == Rules.Loan.Main or weapon == Rules.Loan.Off end
		return canEquip == nil or canEquip(userId, weapon) == true
	end
	for _, name in Rules.Refused do
		local original = base[name]
		if original then
			wrapped[name] = function(userId: number, ...: any): (boolean, string)
				if loanOf(userId) then return false, "Opening" end
				return original(userId, ...)
			end
		end
	end
	return wrapped
end

return Rules
