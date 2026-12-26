--!strict
local Rules = {}
Rules.ThrustWindow = 0.1
Rules.MinimumWarning = 0.65
Rules.PhaseTimelineAttribute = "AsuraBossPhaseTimeline"
Rules.PhaseCover = table.freeze({
	VenerableBaize = table.freeze({ Begin = 0.12, Closed = 0.56, Open = 0.99, Ends = 1.19 }),
})
Rules.PhaseReveal = table.freeze({ VenerableBaize = 0.76, SovereignWu = 0.55 } :: { [string]: number })
local phasePrewarm = table.freeze({ GrandmasterShen = true, VenerableBaize = true, SovereignWu = true } :: { [string]: boolean })

function Rules.nextPhaseToWarm(look: string, phase: number): number?
	return if phase == 1 and phasePrewarm[look] then 2 else nil
end

export type PhaseTimeline = { Phase: number, Start: number, Reveal: number, Ends: number }

-- A single replicated value keeps the phase and all three server times together for stream-in.
function Rules.phaseTimeline(phase: number, start: number, reveal: number, duration: number): string
	return string.format("%d|%.6f|%.6f|%.6f", phase, start, start + reveal, start + duration)
end

function Rules.readPhaseTimeline(value: any): PhaseTimeline?
	if type(value) ~= "string" then return nil end
	local p, s, r, e = string.match(value, "^(%d+)|([%d.]+)|([%d.]+)|([%d.]+)$")
	local phase, start, reveal, ends = tonumber(p), tonumber(s), tonumber(r), tonumber(e)
	if not phase or not start or not reveal or not ends or start >= reveal or reveal >= ends then return nil end
	return { Phase = phase, Start = start, Reveal = reveal, Ends = ends }
end

-- The actor attribute selects the form. The clock only seeks within that form's clip.
function Rules.phaseTrackTime(timeline: PhaseTimeline, phase: number, now: number): number?
	if now >= timeline.Ends then return nil end
	if phase == timeline.Phase then return math.max(0, now - timeline.Reveal) end
	return math.clamp(now - timeline.Start, 0, timeline.Reveal - timeline.Start)
end

function Rules.scoreChange(current: string?, requested: string, loaded: boolean): "Start" | "Keep" | "Crossfade"
	if not current then return "Start" end
	return if current ~= requested and loaded then "Crossfade" else "Keep"
end
-- The score has its own table, apart from phasePrewarm: a boss on it has a second-act track (BossMusic_<id>_P2). The Twins
-- are on it for the survivor's enrage, though they have no phase-2 form for the animation code to warm.
local scoreSecondAct = table.freeze({ GrandmasterShen = true, VenerableBaize = true, SovereignWu = true, TwinSentinels = true } :: { [string]: boolean })
-- The Sound names BossMusic looks for in SoundService: the theme, and the second-act track once the intensity reaches 2.
function Rules.scoreTracks(bossId: string, intensity: number): (string, string?)
	local base = "BossMusic_" .. bossId
	return base, if intensity >= 2 and scoreSecondAct[bossId] then base .. "_P2" else nil
end
-- The id the minibosses' shared theme plays under. A boss with no authored theme falls back to the drone loop; a
-- miniboss fight with none stays as quiet as it was before it had a theme.
Rules.MinibossScore = "Miniboss"
function Rules.scoreNeedsTheme(bossId: string): boolean
	return bossId == Rules.MinibossScore
end
-- A stinger's duck: a volume `decibels` down.
function Rules.duckVolume(level: number, decibels: number): number
	return level * 10 ^ (-math.max(decibels, 0) / 20)
end
-- Server: who has been told a miniboss's fight is on. True the first time an entity is named, so each player gets one cue.
function Rules.scoreAnnounce(told: { [number]: boolean }, entityId: number): boolean
	if told[entityId] then return false end
	told[entityId] = true
	return true
end
-- Client: whose theme is playing (a miniboss's entity id, or nil) after a MinibossEngaged or MinibossDisengaged cue or a
-- KO of `source`, and what the score does. A boss's theme, or the first miniboss's, is never replaced.
function Rules.minibossScore(playing: number?, bossFight: boolean, kind: string, source: number): (number?, "Start" | "Stop" | "Keep")
	if kind == "MinibossEngaged" then
		if bossFight or playing ~= nil then return playing, "Keep" end
		return source, "Start"
	end
	if playing ~= nil and playing == source then return nil, "Stop" end
	return playing, "Keep"
end

Rules.AttackKinds = table.freeze({ PerilousSweep = true, PerilousThrust = true, PerilousCut = true, PerilousGrab = true,
	Shockwave = true, Barrage = true, Gravity = true, Ritual = true, Leap = true, Breath = true, Tail = true, ShieldCharge = true, Hurl = true, Pattern = true })
-- The class a boss warning carries. It names the guard rule CombatRules.applyBossAttack keeps: a held guard stops
-- Barrage, ShieldCharge and Hurl (HeaveStone, orchestrator yes 11 Dec) and nothing else, so those three warn as Heavy and
-- every other kind as Perilous.
function Rules.warning(kind: string): string
	return if kind == "Barrage" or kind == "ShieldCharge" or kind == "Hurl" then "Heavy" else "Perilous"
end
-- With Workspace's AsuraRedWord on, only these shout PERILOUS: he is at your body, and neither a held guard nor a deflect saves you. All 32 boss
-- attacks shouted it, so it warned of nothing (24 Dec 2026). The rest are spelled out the first CounterHintCount times, without the word.
function Rules.perilous(kind: any): boolean
	return kind == "PerilousGrab" or kind == "PerilousSweep" or kind == "Tail"
end
-- These keep their order for good, in ivory and without the word: they kill a newcomer more often than any that shouts it (18 deaths in 100
-- casts): 28, 20 and 19, sixty fights each at the boss's own level, 24 Dec 2026.
Rules.Kept = table.freeze({ LightningSpear = true, SoulSpears = true, MeteorPounce = true })
function Rules.classify(kind: string): (boolean, string)
	if kind == "PerilousSweep" or kind == "Tail" then return true, "Double Jump" end
	if kind == "PerilousThrust" or kind == "PerilousCut" then return true, "Deflect" end
	if kind == "PerilousGrab" then return true, "Slide Dash" end
	if kind == "Gravity" then return false, "Bullet Jump" end
	if kind == "Shockwave" or kind == "Leap" or kind == "Ritual" or kind == "Breath" then return true, "Air Glide" end
	return false, "Evade"
end
-- How each named counter is performed, as TutorialRules.text templates of live key captions; the
-- first few boss warnings of each kind carry this hint (#13).
Rules.CounterKeys = table.freeze({ ["Air Glide"] = "{Jump} {Jump}, hold {Jump}", ["Double Jump"] = "{Jump} then {Jump} in the air",
	Deflect = "tap {Guard} on impact", ["Slide Dash"] = "{Slide} away, then {Dash}", ["Bullet Jump"] = "{Slide} + {Jump}", Evade = "{Dash} through it",
	["Deflect Each"] = "tap {Guard} as each one arrives",
	["Step Out"] = "leave the marks, or {Dash} clear", ["Run Under"] = "run to him, or {Jump} {Jump} and glide",
	Catch = "tap {Guard} as it lands" })
Rules.CounterHintCount = 3
-- What the warning banner tells the player to do. A counter's own name read as the boss's move on the banner
-- ("PERILOUS — AIR GLIDE" under a boss that neither flies nor glides: Studio c19 critique, 9 Dec 2026), so the banner
-- gives the order. The names above stay the ids the rules, the plates and the tutorial key on.
Rules.CounterCall = table.freeze({ ["Air Glide"] = "GLIDE OVER IT", ["Double Jump"] = "JUMP TWICE", Deflect = "DEFLECT IT",
	["Slide Dash"] = "SLIDE AWAY", ["Bullet Jump"] = "SLIDE-JUMP OUT", Evade = "DASH THROUGH",
	["Deflect Each"] = "DEFLECT EACH ONE", ["Step Out"] = "STEP OUT", ["Run Under"] = "RUN UNDER HIM", Catch = "DEFLECT IT OR MOVE" })
-- When a move's nth strike (from 0) lands after its impact: its own broken rhythm, else an even beat.
function Rules.pulseOffset(attack: any, n: number): number
	if attack.Pulses then return attack.Pulses[n + 1] or attack.Pulses[#attack.Pulses] end
	return n * (attack.Interval or 0.7)
end
function Rules.pulseCount(attack: any): number
	return if attack.Pulses then #attack.Pulses else attack.Repeats or 1
end
-- A curved cut reaches the arc in front of him, not a line. Pure: forward and offset are flat vectors as x, z.
function Rules.cutHit(fx: number, fz: number, dx: number, dz: number, radius: number, arc: number): boolean
	local d = math.sqrt(dx * dx + dz * dz)
	if d > radius then return false end
	if d < 2 then return true end
	return (fx * dx + fz * dz) / d >= math.cos(math.rad(arc) * 0.5)
end
-- Where they are when he chooses how a movement of several cuts ends (a row's Ends): over him, behind him, going away from him, or still before
-- him. Places alone, never a key. fx, fz: his look; dx, dz, up: from him to them; gone: studs they have come further off since his last cut but one.
Rules.Aloft, Rules.Gone = 4, 4
function Rules.place(fx: number, fz: number, dx: number, dz: number, up: number, gone: number, reach: number): string
	if up >= Rules.Aloft then return "Air" end
	local d = math.sqrt(dx * dx + dz * dz)
	if d > 0.1 and (fx * dx + fz * dz) / d < math.cos(math.rad(100)) then return "Behind" end
	return if gone >= Rules.Gone or d > reach then "Back" else "Front"
end
-- One of the endings for that place, by luck, but never the same one a third time running. past: the ways his movements ended, the last one last.
function Rules.ending(ends: { any }, place: string, past: { string }, luck: number): any
	local list = {}
	for _, one in ends do if one.When[place] then table.insert(list, one) end end
	local n = #past
	if #list > 1 and n > 1 and past[n] == past[n - 1] then
		for i, one in list do if one.Id == past[n] then table.remove(list, i); break end end
	end
	return list[1 + math.floor(math.min(luck, 0.999999) * #list)]
end
-- The next move, in no fixed order: r in [0, 1), never the same move twice running when there is another.
function Rules.pickMove(moves: { any }, last: string?, r: number): number
	local total = 0
	for _, move in moves do
		if move.Id ~= last or #moves == 1 then total += move.Weight or 1 end
	end
	local at = r * total
	for index, move in moves do
		if move.Id ~= last or #moves == 1 then
			at -= move.Weight or 1
			if at < 0 then return index end
		end
	end
	return #moves
end
-- The beat between moves: base +- jitter of itself, r in [0, 1).
function Rules.mixInterval(base: number, jitter: number, r: number): number
	return base * (1 + jitter * (r * 2 - 1))
end
-- What he does when his next move comes due. A feint is never followed by a feint, so one always ends in a real, fully warned attack.
function Rules.mixChoice(mix: { Feint: number, Flourish: number }, justFeinted: boolean, r: number): string
	if justFeinted then return "Attack" end
	if r < mix.Feint then return "Feint" end
	if r < mix.Feint + mix.Flourish then return "Flourish" end
	return "Attack"
end
Rules.FeintMoves = table.freeze({ Feint = { Length = 1.05, Contact = 0.52 }, Flourish = { Length = 1.6, Contact = 0.6 } })
function Rules.impact(now: number, windup: number): number
	return now + math.max(Rules.MinimumWarning, windup)
end
function Rules.tightDeflect(pressedAt: number, impactAt: number): boolean
	local delta = impactAt - pressedAt
	return delta >= 0 and delta <= Rules.ThrustWindow + 1e-9
end
-- Swept annulus: remains correct when a frame steps across a fast moving ring.
function Rules.waveHit(distance: number, height: number, elapsed: number, previous: number, speed: number, radius: number, clearance: number): boolean
	return height <= clearance and distance <= radius and distance >= math.max(0, previous * speed - 3)
		and distance <= math.min(radius, elapsed * speed + 3)
end
function Rules.segmentHit(px: number, pz: number, ax: number, az: number, bx: number, bz: number, width: number): boolean
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((px - ax) * dx + (pz - az) * dz) / math.max(dx * dx + dz * dz, 0.001), 0, 1)
	return (px - ax - dx * t)^2 + (pz - az - dz * t)^2 <= width^2
end
function Rules.shouldClose(distance: number, farSince: number, now: number, range: number, delay: number): boolean
	return distance > range and now - farSince >= delay
end
function Rules.enrage(alive: number, alreadyEnraged: boolean): boolean
	return alive == 1 and not alreadyEnraged
end
-- Twin Sentinels (post-F26 Step 4). Studio: after their lunges both Twins stood 3-4 studs from the
-- player and 3 from each other, and the opening landed Zhao's thrust and the Bull's charge in the same
-- frame with two different counters. A Twin crowding the player or its partner re-spaces before its
-- next swing; only one Twin's perilous attack is pending at a time, so one counter is asked at once.
Rules.DuoCrowd = 0.7 -- fraction of the engage stop / partner gap below which a Twin steps back out
Rules.DuoPerilousGap = 0.9 -- seconds after the partner's last perilous impact (= BossHandoff.Lead)
function Rules.crowded(toTarget: number, stop: number, toPartner: number?, gap: number): boolean
	return toTarget < stop * Rules.DuoCrowd or (toPartner ~= nil and toPartner < gap * Rules.DuoCrowd)
end
function Rules.perilousClear(impact: number, partnerLast: number?): boolean
	return partnerLast == nil or impact >= partnerLast + Rules.DuoPerilousGap - 1e-9
end
function Rules.lifecycle(living: number, defeated: boolean, entityPresent: boolean): string
	if defeated then return "Victory" end
	if living == 0 or not entityPresent then return "Reset" end
	return "Sealed"
end
function Rules.loot(essence: number, count: number): { { X: number, Z: number, Amount: number } }
	local drops = {}
	for i = 1, count do
		local angle = (i - 1) * math.pi * 2 / count
		table.insert(drops, { X = math.cos(angle) * 7, Z = math.sin(angle) * 7,
			Amount = math.floor(essence / count) + (if i <= essence % count then 1 else 0) })
	end
	return drops
end
return table.freeze(Rules)
