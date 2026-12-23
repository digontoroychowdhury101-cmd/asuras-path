--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/FoeTactics
-- How a foe with a `Tactics` list (WorldDefinitions) fights: which phrase it plays, which hand it shows, what opens
-- it and what it remembers of the player. Pure: AIService gives it the fight and an `Act` that moves the body,
-- and tools/foe_sim.luau runs it offline. A foe without the list, or with CombatSettings.FoeTactics off, never comes here.
-- Design: outputs/orchestration/evidence/combat/MONK_DESIGN.md.
local hasScript = pcall(function()
	return script.Parent
end)
local Combat: any = if hasScript then require(script.Parent.Parent.Simulation.CombatRules) else require("../simulation/CombatRules")

export type Habit = "Guard" | "Deflect" | "Dodge" | "Light" | "Heavy" | "Away"
export type Step = {
	Action: "Light" | "Heavy" | "WeaponArt" | "Running",
	Move: string?, -- which heavy
	Lead: number?, -- least seconds between the warning and the blow
	Hold: number?, -- up to this many seconds more, a different amount each time (the warning always tells the true moment)
	From: number, -- starts once the player is this near, in studs
}
export type Hand = "Listening" | "Reach"
export type Phrase = { Id: string, Steps: { string }, Weight: number, Lean: { [string]: number }? }
export type Spec = {
	Hover: number, -- studs kept from the player between phrases
	Rest: { number }, -- seconds between phrases, least and most
	Notice: number, -- seconds before it answers anything it sees
	Sight: number, -- seconds the player must have had it in view before it starts a blow
	Patience: number, -- seconds without that before it strikes all the same, with the longer warning a turned back gets (MobSpacing.RearLead)
	GiveUp: number, -- seconds it walks after a player before it drops the phrase
	Poise: number, -- its poise while a heavy of its own is under way
	Steps: { [string]: Step },
	Phrases: { Phrase },
	Opener: string, -- the first phrase of every fight: the one that shows what the fight is about
	Answer: string, -- the phrase after it turns a blow aside
	Chase: string, -- the phrase it runs the player down with
	Cover: string, -- the only phrase it may start while its partner is being punished,
	CoverAfter: number, -- and only once this many blows in a row have landed on that partner
	-- The hand it shows, whichever answers what the player has been throwing. Listening: turns lights, and a heavy breaks
	-- through. Reach: turns heavies, and a light goes under it. Chance, LeanLight, LeanHeavy: how often it shows one after a
	-- phrase. After: blocked lights before it listens, Tell seconds later. Reach: the most often it will reach. Hold: how long the
	-- hand stays; Keep: the same once a heavy has hurt it. Show: how long
	-- either hand is seen before it turns anything. Steady: posture it sheds by turning a blow.
	Hand: { Chance: number, LeanLight: number, LeanHeavy: number, Hold: { number }, Keep: { number }, OpenAfter: number, After: number, Tell: number, Reach: number, Show: number, Steady: number },
	-- Seconds it stands open. Countered: after the stagger, when a heavy met one of its own wind-ups.
	Open: { Dodged: number, Broken: number, Countered: number },
}
export type Mind = {
	Spec: Spec,
	Act: Act,
	Random: () -> number,
	Poise: number, -- the fighter's own poise, put back after each heavy
	Habits: { [string]: number },
	Phrase: Phrase?,
	Index: number,
	Last: string,
	Queued: string?, -- the phrase it plays next, whatever the weights say
	NextAt: number,
	DropAt: number,
	GuardAt: number, -- when its guard next goes up
	Hand: Hand,
	HandFrom: number,
	HandUntil: number,
	Hurry: boolean, -- start the phrase this tick, not at the next think
	Firm: boolean, -- the warned blow is one lights do not stop
	Landed: boolean, -- its last blow met the player's body or guard
	OpenUntil: number,
	OpenedFor: number,
	Hits: number,
	Backed: boolean, -- it has just slipped back out of a blow
	Seen: number, -- seconds the player has had it in view
	SeenAt: number, -- when that was last long enough
	Heard: boolean, -- the hand has opened to blocked lights since the last phrase (once is all, or a slow poker would hold it there)
	HitAt: number,
	Slip: boolean, -- a heavy has hurt it: it will step back as soon as it can, one hand out
	Countered: boolean, -- it will stand open once this stagger ends
	Struck: number, StruckAt: number, -- blows landed on it in a row
	AwayFor: number,
	Rush: boolean,
}
export type View = {
	Now: number,
	Dt: number,
	Self: any, -- Combat.Fighter
	Foe: any, -- Combat.Fighter
	Gap: number,
	Reach: number,
	Away: number, -- the player's speed directly away, studs a second
	InView: boolean, -- the player faces this foe
	Turn: "Open" | "Cover" | "Wait",
	Pending: boolean, -- a warned blow has not started yet
}
export type Act = {
	Attack: (step: Step, ready: number, hold: number) -> (),
	CanPay: (step: Step) -> boolean, -- a blow warned without the breath for it would start after its marker
	Cancel: () -> (),
	Guard: (up: boolean) -> (),
	Hand: (turns: ("Light" | "Heavy")?) -> (), -- the weight of blow its hand turns now
	Stance: (name: string?) -> (), -- what it is doing, for the client: Guard, Listening, Reach, Open or nil
	SlipBack: () -> (),
	Approach: () -> (),
	Hover: (distance: number) -> (),
	Hold: () -> (),
}

local Tactics = {} :: any
local NEVER = math.huge
local HELPLESS = { GuardBroken = true, StaminaBroken = true, StanceBroken = true, DeathblowAttacker = true, DeathblowVictim = true }

function Tactics.new(spec: Spec, act: Act, poise: number, random: () -> number, now: number): Mind
	return {
		Spec = spec, Act = act, Random = random, Poise = poise, Habits = {}, Phrase = nil, Index = 1, Last = "", Queued = spec.Opener,
		NextAt = now, DropAt = NEVER, GuardAt = now, Hand = "Listening" :: Hand, HandFrom = NEVER, HandUntil = -NEVER,
		Hurry = false, Firm = false, Landed = false,
		OpenUntil = -NEVER, OpenedFor = -NEVER, Hits = 0, Heard = false, HitAt = -NEVER, Slip = false, Countered = false,
		Struck = 0, StruckAt = -NEVER, Backed = false, Seen = 0, AwayFor = 0, Rush = false, SeenAt = now,
	}
end

-- A running light is a light: only a heavy or a weapon art has the weight to knock the guard away.
local function weighty(kind: string?): boolean
	return kind == "Heavy" or kind == "WeaponArt"
end

-- Half off its feet: it will not let another blow through its guard if it can help it.
local function shaken(self: any): boolean
	return self.Posture >= 0.5 * Combat.maxPosture(self)
end

local function between(mind: Mind, range: { number }): number
	return range[1] + (range[2] - range[1]) * mind.Random()
end

-- A fading memory: each new thing the player does pushes the older ones down.
local function remember(mind: Mind, habit: Habit)
	for name, value in mind.Habits do
		mind.Habits[name] = value * 0.8
	end
	mind.Habits[habit] = math.min(3, (mind.Habits[habit] or 0) + 1)
end

local function phraseById(spec: Spec, id: string): Phrase
	for _, phrase in spec.Phrases do
		if phrase.Id == id then return phrase end
	end
	error("Unknown phrase " .. id)
end

local function begin(mind: Mind, phrase: Phrase, now: number)
	mind.Phrase, mind.Index, mind.Last = phrase, 1, phrase.Id
	mind.DropAt, mind.Heard, mind.Backed = now + mind.Spec.GiveUp, false, false
end

local function shut(mind: Mind, self: any)
	mind.HandFrom, mind.HandUntil = NEVER, -NEVER
	mind.Act.Hand(nil)
end

local function lower(mind: Mind, self: any)
	shut(mind, self)
	if self.GuardHeld then mind.Act.Guard(false) end
	mind.GuardAt = NEVER
	mind.Act.Stance(nil)
end

-- The hand turns blows from `after` seconds on, for a while; no phrase starts until it has closed.
local function show(mind: Mind, hand: Hand, now: number, after: number, hold: { number })
	mind.Hand, mind.HandFrom = hand, now + after
	mind.HandUntil = mind.HandFrom + between(mind, hold)
	mind.NextAt = math.max(mind.NextAt, mind.HandUntil + 0.1)
end

-- The hand that would have turned what the player has been throwing.
local function guess(mind: Mind): Hand
	local lights, heavies = mind.Habits.Light or 0, mind.Habits.Heavy or 0
	return if heavies > 0 and mind.Random() < math.min(mind.Spec.Hand.Reach, heavies / (heavies + lights)) then "Reach" else "Listening"
end

-- Between phrases it stands behind its guard.
local function rest(mind: Mind, now: number, free: number?)
	mind.Phrase, mind.GuardAt = nil, now
	mind.NextAt = now + between(mind, mind.Spec.Rest)
	local hand = mind.Spec.Hand
	if mind.Random() < hand.Chance + hand.LeanLight * (mind.Habits.Light or 0) + hand.LeanHeavy * (mind.Habits.Heavy or 0) then
		show(mind, guess(mind), now, math.max(hand.OpenAfter, (free or now) - now + hand.Show), hand.Hold)
	end
end

local function open(mind: Mind, self: any, seconds: number, now: number)
	lower(mind, self)
	mind.Phrase, mind.Hits = nil, 0
	local opened = Combat.openFor(self, now, seconds)
	mind.Act.Cancel()
	if opened then
		mind.OpenUntil, mind.GuardAt, mind.NextAt = now + seconds, now + seconds, now + seconds -- the opening is the player's; the turn after it is its own
		mind.Act.Stance("Open")
	end
end

-- Broken posture or a finish: whatever it had begun is dropped.
function Tactics.stop(mind: Mind, self: any, now: number)
	lower(mind, self)
	mind.Act.Cancel()
	mind.Phrase, mind.Slip, mind.Countered, mind.Hits, mind.Rush, mind.Hurry = nil, false, false, 0, false, false
	mind.GuardAt, mind.NextAt, mind.Backed, mind.Seen, mind.SeenAt = now, now + mind.Spec.Rest[1], false, 0, now
	self.PoiseArmor = mind.Poise
end

-- Its player is gone, or it has turned to another: what it had begun and what it had learned go with the old one. A swing
-- still winding up stops in the air, so it never comes round on someone who was not warned.
function Tactics.forget(mind: Mind, self: any, now: number)
	Tactics.stop(mind, self, now)
	table.clear(mind.Habits)
	mind.Last, mind.Queued, mind.NextAt = "", mind.Spec.Opener, now
	if self.State == "Startup" then open(mind, self, mind.Spec.Notice, now) end
end

-- The player has run off: guard down and after them. It means to meet them with the knee.
function Tactics.pursue(mind: Mind, self: any, now: number)
	lower(mind, self)
	mind.Act.Cancel()
	mind.Phrase, mind.Slip, mind.Rush, mind.Hurry = nil, false, false, false
	mind.GuardAt = now
	self.PoiseArmor = mind.Poise
	mind.Backed, mind.Queued = false, mind.Spec.Chase
	remember(mind, "Away")
end

-- What a combat event taught it. `role` says whether this foe dealt the event's blow or took it; `kind` is the blow's move kind.
function Tactics.event(mind: Mind, self: any, event: string, role: "Dealt" | "Took", kind: string?, now: number)
	local light = not weighty(kind)
	if role == "Dealt" then -- its own blow met the player
		if event == "Block" or event == "GuardBreak" then
			remember(mind, "Guard")
		elseif event == "DeflectSpark" then
			remember(mind, "Deflect")
			rest(mind, now, self.RecoilUntil)
			mind.GuardAt = self.RecoilUntil
		elseif event == "Evade" then
			remember(mind, "Dodge")
		end
		-- A blow that landed or was guarded leaves no gap; one that missed does.
		mind.Landed = event == "Block" or event == "GuardBreak" or event == "Hit" or event == "CounterHit"
		return
	end
	if event == "DeflectSpark" then -- its hand turned the player's blow: it answers at once
		remember(mind, if self.Turning == "Heavy" then "Heavy" else "Light") -- the turned player's move is already gone
		lower(mind, self)
		self.Posture = math.max(0, self.Posture - mind.Spec.Hand.Steady)
		mind.Hits, mind.Hurry = 0, true
		begin(mind, phraseById(mind.Spec, mind.Spec.Answer), now)
	elseif event == "Block" then
		remember(mind, if light then "Light" else "Heavy")
		if not light then
			mind.Slip = true -- a heavy it is not reaching for always breaks its guard; then it steps back
			open(mind, self, mind.Spec.Open.Broken, now)
			return
		end
		mind.Hits = if now - mind.HitAt < 1.5 then mind.Hits + 1 else 1
		mind.HitAt = now
		if mind.HandFrom == NEVER and (shaken(self) or (mind.Hits >= mind.Spec.Hand.After and not mind.Heard)) then
			local due = mind.NextAt
			show(mind, "Listening", now, mind.Spec.Hand.Tell, mind.Spec.Hand.Hold)
			if mind.Heard then mind.NextAt = due end -- only the first puts off its own next phrase
			mind.Heard = true
		end
	elseif event == "GuardBreak" then
		lower(mind, self)
		mind.Phrase, mind.OpenUntil, mind.GuardAt = nil, self.StateEnd, self.StateEnd
	elseif event == "Hit" or event == "CounterHit" then
		remember(mind, if light then "Light" else "Heavy")
		mind.Act.Cancel() -- a warned blow it can no longer throw is dropped, never thrown late
		mind.Phrase, mind.Hurry = nil, false
		mind.Slip = mind.Slip or not light
		mind.Struck = if now - mind.StruckAt < 1 then mind.Struck + 1 else 1
		mind.StruckAt = now
		if now < mind.OpenUntil then return end
		if light and self.Turning == "Heavy" then -- under the reaching hand: it falls forward over it
			open(mind, self, mind.Spec.Open.Dodged, now)
			return
		end
		mind.Countered = event == "CounterHit" and not light
		shut(mind, self)
		mind.Act.Stance(nil)
		mind.GuardAt = now + mind.Spec.Notice
		mind.NextAt = math.max(mind.NextAt, self.StateEnd + mind.Spec.Rest[1])
	end
end

-- Every server tick, fighting or running in: how long the player has had it in view.
function Tactics.look(mind: Mind, view: View)
	mind.Seen = if view.InView then mind.Seen + view.Dt else 0
	if mind.Seen >= mind.Spec.Sight then mind.SeenAt = view.Now end
end

-- Every server tick while it fights.
function Tactics.tick(mind: Mind, view: View)
	local now, spec, act = view.Now, mind.Spec, mind.Act
	local self: any, foe: any = view.Self, view.Foe
	local phrase = mind.Phrase
	local swinging = (self.State == "Startup" or self.State == "Active") and self.Move and self.Move.Kind ~= "Light"
	self.PoiseArmor = if swinging or (view.Pending and mind.Firm) then math.max(spec.Poise, mind.Poise) else mind.Poise

	-- A committed blow the player dodged leaves it open for longer than its own recovery.
	if self.State == "Recovery" and Combat.dodgedOpen(self) and mind.OpenedFor ~= self.MoveStart then
		mind.OpenedFor = self.MoveStart
		open(mind, self, spec.Open.Dodged, now)
		return
	end
	if view.Away > 6 and view.Gap > view.Reach then
		mind.AwayFor += view.Dt
		if mind.AwayFor >= 0.4 then
			mind.AwayFor = 0
			remember(mind, "Away")
		end
	end
	Tactics.look(mind, view)
	if now < mind.OpenUntil then return end

	if mind.Countered and self.State ~= "Hitstun" then
		mind.Countered = false
		open(mind, self, spec.Open.Countered, now)
		return
	end
	if mind.Slip and (self.State == "Idle" or self.State == "Blocking") then
		mind.Slip = false
		lower(mind, self)
		act.SlipBack()
		self.Posture *= 0.5 -- the step back is a breath
		mind.Phrase, mind.Backed = nil, true
		mind.GuardAt, mind.NextAt = now, now + spec.Rest[1]
		show(mind, guess(mind), now, spec.Hand.Show, spec.Hand.Keep) -- the hand is out as it steps
		act.Stance(mind.Hand)
		return
	end
	if self.State == "Recovery" and mind.Landed and self.Move and self.Move.Kind ~= "Light" then
		mind.Landed = false
		rest(mind, now)
	end
	if now >= mind.GuardAt and not self.GuardHeld and not view.Pending and not (phrase and mind.Index > 1)
		and (self.State == "Idle" or self.State == "Recovery" or Combat.lightHitstunDefendable(self, now)) then
		act.Guard(true)
	end

	if self.State == "Blocking" or self.State == "Blockstun" then
		local handOpen = now >= mind.HandFrom and now < mind.HandUntil
		act.Hand(if not handOpen then nil elseif mind.Hand == "Reach" then "Heavy" else "Light")
		act.Stance(if now >= mind.HandFrom - spec.Hand.Show and now < mind.HandUntil then mind.Hand else "Guard")
		if now >= mind.HandUntil and mind.HandFrom < NEVER then
			mind.HandFrom, mind.Hits = NEVER, 0
		end
	elseif self.State ~= "Hitstun" and self.State ~= "Dashing" then
		act.Stance(nil)
	end

	if mind.Hurry and self.State == "Idle" then
		mind.Hurry = false
		Tactics.think(mind, view)
	end
end

local function choose(mind: Mind): Phrase
	local total, weights = 0, {}
	for index, phrase in mind.Spec.Phrases do
		local weight = phrase.Weight
		for habit, lean in phrase.Lean or {} do
			weight += lean * (mind.Habits[habit] or 0)
		end
		if phrase.Id == mind.Last or not mind.Act.CanPay(mind.Spec.Steps[phrase.Steps[1]]) then weight = 0 end
		weights[index] = weight
		total += weight
	end
	local roll = mind.Random() * total
	for index, phrase in mind.Spec.Phrases do
		roll -= weights[index]
		if roll <= 0 and weights[index] > 0 then return phrase end
	end
	return mind.Spec.Phrases[1]
end

-- At the foe's think rate while it fights: feet, and the start of each blow.
function Tactics.think(mind: Mind, view: View)
	local now, self, spec, act = view.Now, view.Self, mind.Spec, mind.Act
	mind.Rush = false
	-- It never starts a blow into a heavy it has had time to see coming; it keeps its guard up, and the heavy breaks it.
	local foe = view.Foe
	local coming = foe.Move ~= nil and weighty(foe.Move.Kind) and (foe.State == "Startup" or foe.State == "Active") and now >= foe.MoveStart + spec.Notice
	local clear = (mind.Seen >= spec.Sight or now - mind.SeenAt >= spec.Patience) and view.Turn ~= "Wait" and not coming
	if view.Pending then
		mind.Rush = true
		act.Approach()
		return
	end
	if self.State ~= "Idle" and self.State ~= "Blocking" then
		if self.State == "Startup" then act.Approach() else act.Hold() end
		return
	end
	if not mind.Phrase and not mind.Slip and now >= mind.NextAt and clear then
		local queued = mind.Queued
		begin(mind, if view.Turn == "Cover" then phraseById(spec, spec.Cover) elseif queued then phraseById(spec, queued) else choose(mind), now)
	end
	local phrase = mind.Phrase
	if phrase and view.Turn == "Cover" and phrase.Id ~= spec.Cover then -- stepping in for its partner, it brings the slow blow and nothing else
		if mind.Index > 1 then
			rest(mind, now)
			return
		end
		phrase = phraseById(spec, spec.Cover)
		begin(mind, phrase, now)
	end
	if phrase and phrase.Id == spec.Answer and mind.Index == 1 and view.Gap > spec.Steps[phrase.Steps[1]].From + 1.5 then
		phrase = phraseById(spec, spec.Chase) -- too far for a fist: it runs the player down instead
		begin(mind, phrase, now)
	end
	if not phrase then
		act.Hover(spec.Hover)
		return
	end
	local step = spec.Steps[phrase.Steps[mind.Index]]
	if not step or now >= mind.DropAt then
		rest(mind, now)
		return
	end
	if view.Gap <= step.From and clear and act.CanPay(step) then
		-- The time to answer counts from when the player can act again.
		local ready = math.max(Combat.defendableAt(foe, now), if Combat.recoiling(foe, now) then foe.RecoilUntil else now,
			if HELPLESS[foe.State] then foe.StateEnd else now)
		lower(mind, self) -- it walks in behind its guard and drops it to strike
		if phrase.Id == mind.Queued then mind.Queued = nil end -- struck on the way in, it still owes this phrase
		mind.Firm, mind.Landed = step.Action ~= "Light", false
		act.Attack(step, ready, (step.Hold or 0) * mind.Random())
		mind.Index += 1
		mind.DropAt = now + spec.GiveUp + 2
	else
		mind.Rush = true
		act.Approach()
	end
end

return table.freeze(Tactics)
