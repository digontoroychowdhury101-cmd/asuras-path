--!strict
-- Skarn's clip-timed sounds: clip name -> cues at seconds into the clip (the shared notes' skarn-sfx-cues.md; voice from
-- docs/canon/BOSS_SHEETS.md sheet 6). Key is a PresentationAssets.Audio slot; a slot without an uploaded id plays nothing,
-- never a borrowed sound (orchestrator, 10 Dec). Offset: seconds into the file, where a take's hit is late (DeathblowCry b).
local WyrmSounds = {}

export type Cue = { Key: string, At: number, Volume: number, Offset: number?, Loop: boolean? }
local function cue(key: string, at: number, volume: number, offset: number?): Cue
	return { Key = key, At = at, Volume = volume, Offset = offset }
end
-- a bed that loops for as long as its clip plays (the GlideWind upload is a seamless loop)
local function bed(key: string, volume: number): Cue
	return { Key = key, At = 0, Volume = volume, Loop = true }
end

-- Keys with variants: the player picks an uploaded take at random, never the one it played last.
WyrmSounds.Variants = table.freeze({
	WingBeat = { "Skarn_WingBeatA", "Skarn_WingBeatB" },
	HitGrunt = { "Skarn_HitGruntA", "Skarn_HitGruntB", "Skarn_HitGruntC" },
	Footfall = { "Skarn_Footfall_1", "Skarn_Footfall_2", "Skarn_Footfall_3", "Skarn_Footfall_4" },
	LopeLand = { "Skarn_LopeLand_1", "Skarn_LopeLand_2" },
	DiveBeat = { "Skarn_DiveBeat_1", "Skarn_DiveBeat_2", "Skarn_DiveBeat_3" },
} :: { [string]: { string } })

-- Seconds from a take's start to its peak, so the peak meets the plant or stroke (measured from the approved files in
-- outputs/research/sfx-auditions-2026-12/auditions/dec17/final, numbered in final_picks.json's rank order). A cue
-- of a variant key starts this much before its time.
WyrmSounds.Lead = table.freeze({
	Skarn_Footfall_1 = 0.026, Skarn_Footfall_2 = 0.007, Skarn_Footfall_3 = 0.117, Skarn_Footfall_4 = 0.008,
	Skarn_LopeLand_1 = 0.001, Skarn_LopeLand_2 = 0.156,
	Skarn_DiveBeat_1 = 0.124, Skarn_DiveBeat_2 = 0.062, Skarn_DiveBeat_3 = 0.110,
} :: { [string]: number })

WyrmSounds.Cues = table.freeze({
	Hover = { cue("WingBeat", 1.2, 0.8), cue("WingBeat", 3.6, 0.8) },
	FlyForward = { cue("WingBeat", 1.2, 0.7) },
	FlyBankLeft = { cue("WingBeat", 1.2, 0.7) },
	FlyBankRight = { cue("WingBeat", 1.2, 0.7) },
	Glide = { bed("Skarn_GlideWind", 0.45), cue("WingBeat", 1.2, 0.45) },
	GlideBankLeft = { bed("Skarn_GlideWind", 0.45), cue("WingBeat", 1.2, 0.45) },
	GlideBankRight = { bed("Skarn_GlideWind", 0.45), cue("WingBeat", 1.2, 0.45) },
	-- The action clips' own strokes and paw landings (15 Dec, measured from the bake: work/wyrm_anim/sfx): each cue starts
	-- so its take's peak meets the fastest fall of the stroke or the first paw down (WingBeat a peaks 0.20 s in, WingBeatCruise
	-- a 0.16, TakeoffBeat b 0.27; LandImpact a hits at 0.02 and 0.145, hind then fore).
	Takeoff = { cue("Skarn_TakeoffCrouch", 0, 0.6), cue("Skarn_TakeoffBeat", 0.35, 0.9) }, -- the beat mid-downstroke (0.10-0.60 s)
	Land = { cue("Skarn_LandFlare", 0, 0.6), cue("Skarn_LandImpact", 0.08, 0.9) },
	DescendingThunder = { cue("Skarn_Roar", 1.15, 1.0), cue("Skarn_LandImpact", 3.11, 0.5) }, -- fore paws down at 3.13
	HeavenlyBreathRun = { cue("Skarn_TakeoffBeat", 0.16, 0.8), cue("WingBeat", 1.17, 0.4), cue("Skarn_BreathInhale", 1.2, 0.7),
		cue("Skarn_BreathRoar", 1.45, 1.0), cue("WingBeat", 2.97, 0.7), cue("Skarn_LandImpact", 5.65, 0.8) },
	WingSweep = { cue("Skarn_WingSweepWhoosh", 0.9, 0.9) },
	AzureTail = { cue("Skarn_TailWhip", 1.0, 0.9), cue("Skarn_WingBeatCruise", 1.17, 0.6), cue("Skarn_LandImpact", 1.81, 0.5) },
	-- Paw plants and dive strokes from the bake (18 Dec, work/wyrm_anim/sfx): the walk sets a paw down at 0, 0.30, 0.57 and
	-- 0.83 s; the lope lands its hind pair at 0 and its fore pair at 0.33 and 0.37; the Orbit's downstrokes are fastest at
	-- 0.37 (the pitch-over), 1.10 and 1.53 (the dive).
	WalkForward = { cue("Footfall", 0, 0.6), cue("Footfall", 0.3, 0.6), cue("Footfall", 0.567, 0.6), cue("Footfall", 0.833, 0.6) },
	RunForward = { cue("LopeLand", 0, 0.9), cue("Footfall", 0.333, 0.6), cue("Footfall", 0.367, 0.45) },
	-- The Orbit's dive lands at 2.267 s (19 Dec, the bake's on-ground edge; LandImpact's hind thump peaks 0.02 s in): the
	-- fight lands through its attacks, not the gait's Land. StormVanish's touchdown is VanishArrive's.
	Orbit = { cue("DiveBeat", 0.37, 0.8), cue("Skarn_DiveScream", 1.0, 0.9), cue("DiveBeat", 1.1, 0.8), cue("DiveBeat", 1.53, 0.7),
		cue("Skarn_LandImpact", 2.25, 1.0) },
	StormVanish = { cue("Skarn_TakeoffBeat", 0.26, 0.8), cue("WingBeat", 0.77, 0.8), cue("Skarn_VanishWrap", 1.45, 0.8),
		cue("Skarn_VanishArrive", 2.68, 1.0) },
	-- His entrance (wyrm_arrival.py): two sleeping breaths, thunder in the throat as the eye opens, the in-breath as he rears; the
	-- take-off's, landing's and roar's cues sit where those clips' own do.
	Arrival = { cue("Skarn_IdleBreath", 0.35, 0.9), cue("Skarn_Rumble", 2.9, 0.9), cue("Skarn_BreathInhale", 4.5, 0.7), cue("Skarn_WingBeatCruise", 5.4, 0.7),
		cue("Skarn_TakeoffCrouch", 6.1, 0.7), cue("Skarn_TakeoffBeat", 6.45, 1.0), cue("Skarn_LandFlare", 7.3, 0.6), cue("Skarn_LandImpact", 7.63, 1.1),
		cue("Skarn_BreathInhale", 7.95, 0.8), cue("Skarn_Roar", 8.65, 1.2) },
	Strike = { cue("Skarn_Bite", 0.5, 0.8) },
	PostureBreak = { cue("Skarn_PostureGroan", 0.08, 0.9) },
	Death = { cue("Skarn_DeathCry", 0.3, 1.0) },
	DeathblowVictim = { cue("Skarn_DeathblowCry", 0.12, 1.0, 0.16) },
	HitLightFront = { cue("HitGrunt", 0.08, 0.6) }, HitLightBack = { cue("HitGrunt", 0.08, 0.6) },
	HitLightLeft = { cue("HitGrunt", 0.08, 0.6) }, HitLightRight = { cue("HitGrunt", 0.08, 0.6) },
	Idle = { cue("Skarn_IdleBreath", 1.4, 0.35) },
} :: { [string]: { Cue } })

-- The take a variant plays next: random among `live`, never `last` while another is live. nil when none is live. Pure.
function WyrmSounds.pick(live: { string }, last: string?, roll: number): string?
	if #live == 0 then return nil end
	local i = if last then table.find(live, last) else nil
	local index = 1 + math.floor(roll * (if i and #live > 1 then #live - 1 else #live))
	return live[if i and #live > 1 and index >= i then index + 1 else index]
end

-- When a cue playing `take` starts: its time less the take's lead, wrapped into a looping clip. Pure.
function WyrmSounds.startAt(at: number, take: string, length: number, looped: boolean): number
	local t = at - (WyrmSounds.Lead[take] or 0)
	return if looped and length > 0 then t % length else math.max(t, 0)
end

-- Did a track moving from `was` to `now` seconds (wrapping at `length` when it loops) pass `at`? Pure.
function WyrmSounds.crossed(was: number, now: number, at: number, length: number): boolean
	if now >= was then return at > was and at <= now end
	return (at > was and at <= length) or at <= now -- wrapped
end

return WyrmSounds
