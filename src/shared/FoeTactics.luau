--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/FoeTactics
-- How a foe with a `Tactics` list (WorldDefinitions) fights: which phrase it plays, when it raises the listening hand,
-- what opens it and what it remembers of the player. Pure: AIService gives it the fight and an `Act` that moves the body,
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
export type Choice = { Hold: number, Reach: number, Slip: number } -- weights
export type Phrase = { Id: string, Steps: { string }, Weight: number, Lean: { [string]: number }? }
export type Spec = {
	Hover: number, -- studs kept from the player between phrases
	Rest: { number }, -- seconds between phrases, least and most
	Notice: number, -- seconds before it answers anything it sees
	GiveUp: number, -- seconds it walks after a player before it drops the phrase
	Poise: number, -- its poise while a heavy of its own is under way
	Steps: { [string]: Step },
	Phrases: { Phrase },
	Answer: string, -- the phrase after it turns a blow aside
	Chase: string, -- the phrase after it slips a string of heavies
	Cover: string, -- the only phrase it may start while its partner is being punished
	Hand: { Chance: number, LeanLight: number, Hold: { number }, OpenAfter: number, After: number, Tell: number, Steady: number }, -- After: blocked lights before it opens, Tell seconds later; Steady: posture it sheds by turning a blow
	Open: { Dodged: number, Broken: number, Baited: number },
	-- What it does about a heavy it sees winding up while it guards, `Notice` seconds in: hold (the heavy breaks its guard),
	-- reach for it (turns the heavy, and a feint leaves it open) or slip back. New: none has beaten it yet. Wise: the last one
	-- broke its guard. Fooled: the last one was a feint.
	WindUp: { New: Choice, Wise: Choice, Fooled: Choice },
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
	HandFrom: number,
	HandUntil: number,
	Hurry: boolean, -- start the phrase this tick, not at the next think
	Firm: boolean, -- the warned blow is one lights do not stop
	Landed: boolean, -- its last blow met the player's body or guard
	OpenUntil: number,
	OpenedFor: number,
	Hits: number,
	Backed: boolean, -- it has just slipped back out of a blow
	Seen: number, -- seconds the player has had it in view; no blow starts before Notice
	WindAt: number, WindReady: number, -- a heavy it has seen start: when it notices, and when that blow is ready to land
	Heard: boolean, -- the hand has opened to blocked lights since the last phrase (once is all, or a slow poker would hold it there)
	HitAt: number,
	Slip: boolean,
	SeenMove: number,
	ReachAt: number,
	ReachEnd: number,
	Lesson: string, -- New, Wise or Fooled (Spec.WindUp)
	SlipAt: number,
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
	CanPay: (step: Step) -> boolean,
	Cancel: () -> (),
	Guard: (up: boolean) -> (),
	Hand: (open: boolean) -> (),
	Stance: (name: string?) -> (), -- what it is doing, for the client: Guard, Listening, Reach, Open or nil
	SlipBack: () -> (),
	Approach: () -> (),
	Hover: (distance: number) -> (),
	Hold: () -> (),
}

local Tactics = {} :: any
local NEVER = math.huge

function Tactics.new(spec: Spec, act: Act, poise: number, random: () -> number, now: number): Mind
	return {
		Spec = spec, Act = act, Random = random, Poise = poise, Habits = {}, Phrase = nil, Index = 1, Last = "", Queued = nil,
		NextAt = now + spec.Rest[1], DropAt = NEVER, GuardAt = now, HandFrom = NEVER, HandUntil = -NEVER,
		Hurry = false, Firm = false, Landed = false,
		OpenUntil = -NEVER, OpenedFor = -NEVER, Hits = 0, Heard = false, HitAt = -NEVER, Slip = false, SeenMove = -NEVER,
		ReachAt = NEVER, ReachEnd = NEVER, Lesson = "New", SlipAt = NEVER, Backed = false, Seen = 0, WindAt = NEVER, WindReady = 0, AwayFor = 0, Rush = false,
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
	mind.DropAt, mind.Heard = now + mind.Spec.GiveUp, false
end

local function shut(mind: Mind, self: any)
	mind.HandFrom, mind.HandUntil, mind.ReachAt, mind.ReachEnd, mind.SlipAt, mind.WindAt = NEVER, -NEVER, NEVER, NEVER, NEVER, NEVER
	self.TurnHeavy = false
	mind.Act.Hand(false)
end

local function lower(mind: Mind, self: any)
	shut(mind, self)
	if self.GuardHeld then mind.Act.Guard(false) end
	mind.GuardAt = NEVER
	mind.Act.Stance(nil)
end

-- The hand opens `after` seconds from now, for a while; no phrase starts until it has closed.
local function listen(mind: Mind, now: number, after: number)
	mind.HandFrom = now + after
	mind.HandUntil = mind.HandFrom + between(mind, mind.Spec.Hand.Hold)
	mind.NextAt = math.max(mind.NextAt, mind.HandUntil + 0.1)
end

-- Between phrases it stands behind its guard.
local function rest(mind: Mind, now: number)
	mind.Phrase, mind.GuardAt = nil, now
	mind.NextAt = now + between(mind, mind.Spec.Rest)
	local hand = mind.Spec.Hand
	if mind.Random() < hand.Chance + hand.LeanLight * (mind.Habits.Light or 0) then
		listen(mind, now, hand.OpenAfter)
	end
end

local function open(mind: Mind, self: any, seconds: number, now: number)
	lower(mind, self)
	mind.Act.Cancel()
	mind.Phrase, mind.Slip, mind.Hits = nil, false, 0
	if Combat.openFor(self, now, seconds) then
		mind.OpenUntil, mind.GuardAt, mind.NextAt = now + seconds, now + seconds, now + seconds + mind.Spec.Rest[1]
		mind.Act.Stance("Open")
	end
end

-- Broken posture, a finish or a lost target: it starts afresh.
function Tactics.stop(mind: Mind, self: any, now: number)
	lower(mind, self)
	mind.Act.Cancel()
	mind.Phrase, mind.Slip, mind.Hits, mind.Rush, mind.Hurry = nil, false, 0, false, false
	mind.GuardAt, mind.NextAt = now, now + mind.Spec.Rest[1]
	self.PoiseArmor = mind.Poise
end

-- The player has run off: guard down and after them. It means to meet them with the knee.
function Tactics.pursue(mind: Mind, self: any, now: number)
	lower(mind, self)
	mind.Act.Cancel()
	mind.Phrase, mind.Slip, mind.Rush, mind.Hurry = nil, false, false, false
	mind.GuardAt = now
	self.PoiseArmor = mind.Poise
	if mind.Backed then -- it was the foe that stepped back: it comes in behind its guard
		mind.Backed = false
	else
		mind.Queued = mind.Spec.Chase
		remember(mind, "Away")
	end
end

-- What a combat event taught it. `role` says whether this foe dealt the event's blow or took it; `kind` is the blow's move kind.
function Tactics.event(mind: Mind, self: any, event: string, role: "Dealt" | "Took", kind: string?, now: number)
	local light = not weighty(kind)
	if role == "Dealt" then -- its own blow met the player
		if event == "Block" or event == "GuardBreak" then
			remember(mind, "Guard")
		elseif event == "DeflectSpark" then
			remember(mind, "Deflect")
			rest(mind, now)
			mind.GuardAt = self.RecoilUntil
		elseif event == "Evade" then
			remember(mind, "Dodge")
		end
		-- A blow that landed or was guarded leaves no gap; one that missed does.
		mind.Landed = event == "Block" or event == "GuardBreak" or event == "Hit" or event == "CounterHit"
		return
	end
	if event == "DeflectSpark" then -- its hand turned the player's blow: it answers at once
		remember(mind, if mind.ReachAt < NEVER then "Heavy" else "Light")
		lower(mind, self)
		self.Posture = math.max(0, self.Posture - mind.Spec.Hand.Steady)
		mind.Hits, mind.Hurry = 0, true
		begin(mind, phraseById(mind.Spec, mind.Spec.Answer), now)
	elseif event == "Block" then
		remember(mind, if light then "Light" else "Heavy")
		if not light then
			mind.Lesson = "Wise"
			open(mind, self, mind.Spec.Open.Broken, now)
			return
		end
		mind.Hits = if now - mind.HitAt < 1.5 then mind.Hits + 1 else 1
		mind.HitAt = now
		if mind.HandFrom == NEVER and (shaken(self) or (mind.Hits >= mind.Spec.Hand.After and not mind.Heard)) then
			local due = mind.NextAt
			listen(mind, now, mind.Spec.Hand.Tell)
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
		if now < mind.OpenUntil then return end
		shut(mind, self)
		mind.GuardAt = now + mind.Spec.Notice
		mind.NextAt = math.max(mind.NextAt, self.StateEnd + mind.Spec.Rest[1])
		mind.Slip = not light and (mind.Habits.Heavy or 0) >= 2
	end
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
	mind.Seen = if view.InView then mind.Seen + view.Dt else 0
	if now < mind.OpenUntil then return end

	if now >= mind.SlipAt and self.State == "Blocking" then
		lower(mind, self)
		mind.Slip = true
	end
	if mind.Slip and self.State == "Idle" then
		mind.Slip, mind.SlipAt = false, NEVER
		act.SlipBack()
		mind.Phrase, mind.Backed = nil, true
		mind.NextAt = now + spec.Rest[1]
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
		act.Hand(handOpen)
		-- It sees a heavy wind up and reaches for it, whether or not the blow comes.
		local move = foe.Move
		if foe.State == "Startup" and move and weighty(move.Kind) and foe.MoveStart ~= mind.SeenMove
			and view.Gap <= move.Reach + foe.ReachBonus + 4 then
			mind.SeenMove = foe.MoveStart
			mind.WindAt, mind.WindReady = foe.MoveStart + spec.Notice, foe.MoveStart + move.Timing.StartupSeconds - 0.05
		end
		if now >= mind.WindAt then
			mind.WindAt = NEVER
			local choice = (spec.WindUp :: any)[mind.Lesson]
			local roll = mind.Random() * (choice.Hold + choice.Reach + choice.Slip)
			-- Once a heavy has broken it, it always goes for the next while shaken: the moment to feint.
			if roll < choice.Reach or (mind.Lesson ~= "New" and shaken(self)) then
				mind.ReachAt = math.max(now, mind.WindReady)
				mind.ReachEnd = mind.ReachAt + 0.15
			elseif roll < choice.Reach + choice.Slip then
				mind.SlipAt = now
			end
		end
		if now >= mind.ReachEnd then
			mind.Lesson = "Fooled"
			open(mind, self, spec.Open.Baited, now)
			return
		end
		self.TurnHeavy = now >= mind.ReachAt
		act.Hand(handOpen or self.TurnHeavy)
		act.Stance(if now >= mind.ReachAt then "Reach" elseif handOpen then "Listening" else "Guard")
		if now >= mind.HandUntil and mind.HandFrom < NEVER then
			mind.HandFrom, mind.Hits = NEVER, 0
		end
	elseif self.State ~= "Hitstun" then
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
	if view.Pending then
		mind.Rush = true
		act.Approach()
		return
	end
	if self.State ~= "Idle" and self.State ~= "Blocking" then
		if self.State == "Startup" then act.Approach() else act.Hold() end
		return
	end
	-- It never drops its guard into a heavy it has already seen coming.
	local threatened = view.Foe.State == "Startup" and view.Foe.MoveStart == mind.SeenMove and now >= mind.SeenMove + spec.Notice
	if not mind.Phrase and now >= mind.NextAt and mind.ReachAt == NEVER and not threatened and mind.Seen >= spec.Notice and view.Turn ~= "Wait" then
		local queued = mind.Queued
		mind.Queued = nil
		begin(mind, if view.Turn == "Cover" then phraseById(spec, spec.Cover) elseif queued then phraseById(spec, queued) else choose(mind), now)
	end
	local phrase = mind.Phrase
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
	if view.Gap <= step.From and mind.Seen >= spec.Notice and not threatened and view.Turn ~= "Wait" then
		local foe = view.Foe
		local ready = math.max(Combat.defendableAt(foe, now), if Combat.recoiling(foe, now) then foe.RecoilUntil else now)
		lower(mind, self) -- it walks in behind its guard and drops it to strike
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
