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

-- Keys with variants: the player rotates through the uploaded ones.
WyrmSounds.Variants = table.freeze({
	WingBeat = { "Skarn_WingBeatA", "Skarn_WingBeatB", "Skarn_WingBeatC" },
	HitGrunt = { "Skarn_HitGruntA", "Skarn_HitGruntB", "Skarn_HitGruntC", "Skarn_HitGruntD" },
} :: { [string]: { string } })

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
	Orbit = { cue("Skarn_DiveScream", 1.0, 0.9) },
	StormVanish = { cue("Skarn_TakeoffBeat", 0.26, 0.8), cue("WingBeat", 0.77, 0.8), cue("Skarn_VanishWrap", 1.45, 0.8),
		cue("Skarn_VanishArrive", 2.68, 1.0) },
	Strike = { cue("Skarn_Bite", 0.5, 0.8) },
	PostureBreak = { cue("Skarn_PostureGroan", 0.08, 0.9) },
	Death = { cue("Skarn_DeathCry", 0.3, 1.0) },
	DeathblowVictim = { cue("Skarn_DeathblowCry", 0.12, 1.0, 0.16) },
	HitLightFront = { cue("HitGrunt", 0.08, 0.6) }, HitLightBack = { cue("HitGrunt", 0.08, 0.6) },
	HitLightLeft = { cue("HitGrunt", 0.08, 0.6) }, HitLightRight = { cue("HitGrunt", 0.08, 0.6) },
	Idle = { cue("Skarn_IdleBreath", 1.4, 0.35) },
} :: { [string]: { Cue } })

-- Did a track moving from `was` to `now` seconds (wrapping at `length` when it loops) pass `at`? Pure.
function WyrmSounds.crossed(was: number, now: number, at: number, length: number): boolean
	if now >= was then return at > was and at <= now end
	return (at > was and at <= length) or at <= now -- wrapped
end

return WyrmSounds
