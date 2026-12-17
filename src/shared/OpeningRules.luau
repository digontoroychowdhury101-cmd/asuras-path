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
Rules.Foe = "AsuraOpeningFoe" -- player attribute: the Warden's entity id while he stands, for the duel's lock-on
-- Stand-in look until the Warden's own body is uploaded: this mob's robes and mesh (look only; his clips stay the Jian's).
Rules.StandIn = "CorruptWanderingMonk"
-- The fall: live Death clips (AnimationCatalog.Characters) held on their last frame through the lift. No get-up clip exists
-- yet, so the wake starts standing under the white veil.
Rules.FallClips = table.freeze({ Player = "CursedSwordsman", Warden = Rules.StandIn })
-- The player's own fall and get-up (getup_clip.py pair 2, round 3; uploaded 17 Dec, sha 0fab3b55 / a78ee219). Emptied,
-- the player falls on FallClips.Player and the wake starts standing, as before.
Rules.PlayerClips = table.freeze({ Fall = "rbxassetid://78171547068762", GetUp = "rbxassetid://118637350008926" })
Rules.DuelShoulder = 2.4 -- the lock-on's own shoulder, widened for the duel so the Warden shows past the player

-- Seconds per beat. The duel ends at Duel.Max, or once a fighter is held at the floor after Duel.Min.
Rules.Cutscene = 8
Rules.Duel = { Min = 40, Max = 90 }
Rules.Fall = 3
Rules.Thread = 4.5
Rules.Wake = 4
Rules.Lift = 9 -- studs the thread lifts the body

-- Every on-screen line, 12 words or fewer (tested).
Rules.Lines = table.freeze({
	-- No chain is on screen yet: it waits for the Warden's own body and prop (an upload question).
	Cutscene = table.freeze({ "The Bell Warden. Your oldest friend.", "He guards the first chain. You came to cut it." }),
	Duel = "Only one of you was meant to walk away.",
	Fall = "Neither of you does.",
	Thread = "A thread holds you.",
	Wake = "Everything is gone. Walk.",
	Skip = "Skip",
	-- The Warden's lines before and inside the duel (BELL_WARDEN_BEATS.md); grey-box, not voiced or shown yet.
	Warden = table.freeze({
		StepIn = "Not this one. You don't know what they hold shut.",
		Lowered = table.freeze({ "Good. Go home.", "No. Not you too." }),
		Cut = "Then I stop you. Forgive me.",
		Last = "You always were the stubborn one.",
	}),
})

-- Grey-box (creator away, orchestrator's provisional calls of 16 Dec): the chain, the friend stepping in and the
-- choice, before the duel. Not wired to the service or the screen yet: the chain prop, voice and clips wait for uploads.
-- Seconds per timed beat; "Choice" waits for the player.
Rules.PreDuel = table.freeze({ Chain = 4, StepIn = 4, Lowered = 6, Cut = 3 })
Rules.Choices = table.freeze({ Cut = "Cut", Lower = "Lower" })

-- What the choice offers. Lowering the blade plays once, on the first run only: after it, and on every replay, only
-- the cut is left.
function Rules.choices(replay: boolean, lowered: boolean): { string }
	if replay or lowered then return { Rules.Choices.Cut } end
	return { Rules.Choices.Cut, Rules.Choices.Lower }
end

-- The beat after `beat` (nil = not started). `input` is nil when a timed beat runs out, or the player's pick at
-- "Choice"; a pick the choice does not offer is ignored. Returns the next beat and whether the blade has been lowered.
function Rules.preDuel(beat: string?, input: any, replay: boolean, lowered: boolean): (string, boolean)
	if beat == nil then return "Chain", lowered end
	if beat == "Chain" then return "StepIn", lowered end
	if beat == "StepIn" then return "Choice", lowered end
	if beat == "Lowered" then return "Choice", lowered end -- the chain pulls the hand back to the hilt
	if beat == "Cut" then return "Duel", lowered end
	if beat == "Choice" and table.find(Rules.choices(replay, lowered), input) then
		if input == Rules.Choices.Lower then return "Lowered", true end
		return "Cut", lowered
	end
	return beat, lowered
end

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

-- Authored shots for the cinematic beats: (eye, focus) from the player's root `p` at the shot's start, `d` the level
-- unit facing toward the Warden (Arena.Gap ahead), `t` 0..1 through the shot. The player never stands between the eye
-- and the Warden (tested). There is no bell at the Glade yet, so the Warden's shot looks up the road to the Bellwood.
function Rules.shot(name: string, p: Vector3, d: Vector3, t: number): (Vector3, Vector3)
	local side, up = Vector3.new(-d.Z, 0, d.X), Vector3.yAxis
	local f = p + d * Rules.Arena.Gap
	if name == "Warden" then -- line 1: the Warden alone, from in front of the player, a slow push in
		return f - d * (10 - 2.5 * t) + side * 3 + up * 1.4, f + up * 1.6
	elseif name == "Pair" then -- line 2: both in profile, squared off, a slow dolly in
		local m = (p + f) / 2
		return m + side * (17 - 3 * t) + up * 2.2, m + up * 1.2
	elseif name == "Fall" then -- above and to the side, low enough that both bodies show as the dark comes
		return p + up * 6.5 - side * 8 - d * 5, p + d * 2.5
	end
	-- "Thread": beside the body at its own height, following it up the thread as it lifts (the body stays in frame)
	return p - side * 10 - d * 4 + up * 1.5, p + up * (1.5 + (Rules.Lift + 3) * t)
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
