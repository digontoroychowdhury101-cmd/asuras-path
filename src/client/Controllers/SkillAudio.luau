--!strict
-- Sound score for the signature spells. Every cue has its own Assets.Audio slot for its synthesized
-- master (tools/assets/build_skill_audio.py); until that is uploaded, a pitched owned sound stands
-- in. The caster hears the score flat (SoundService); everyone else hears it from the caster's root.
-- Sounds belong to the cast trove, so an interrupted cast falls silent with its visuals.
local SoundService = game:GetService("SoundService")
local Kit = require(script.Parent.SkillKit)
local Audio = require(script.Parent.SpatialAudio)
local Sfx = {}

-- cue = { stand-in key, stand-in pitch, volume }
local CUES: { [string]: { any } } = {
	NovaVoid = { "Wind", 0.7, 0.8 }, NovaRing = { "Bell", 1.6, 0.7 }, NovaSwoop = { "Glide", 1.2, 0.8 },
	NovaPlanet = { "BossDrone", 1.3, 0.8 }, NovaCharge = { "BulletJump", 0.6, 0.9 }, NovaBlast = { "ParryBass", 0.55, 1.2 },
	NovaInk = { "Clash", 1.4, 0.7 }, NovaColumn = { "Wind", 1.5, 1 }, NovaWhite = { "Bell", 0.8, 0.6 },
	SunTension = { "BossDrone", 0.8, 0.8 }, SunBoom = { "ParryBass", 0.9, 1 }, SunEmber = { "Blunt", 1.3, 0.7 },
	SunThorn = { "Clash", 0.7, 0.8 }, SunCharge = { "Glide", 0.7, 0.9 }, SunBlast = { "ParryBass", 0.5, 1.3 },
	SunEyes = { "Slide", 1.4, 0.8 }, SunGauntlet = { "Wind", 1.8, 0.8 }, SunPulse = { "Blunt", 0.8, 0.9 },
	MendClick = { "ShenBeadClick", 1.25, 0.6 }, MendHum = { "ShenBowedMetal", 0.55, 0.5 },
	PalmSnap = { "ShenAirTear", 1.7, 0.4 }, PalmClap = { "Skarn_BoltStrike", 1.45, 0.9 },
	MawIntake = { "ShenBreathIntake", 1.15, 0.5 }, MawBreath = { "Skarn_BreathRoar", 1.5, 0.6 },
	EmberGather = { "SunCharge", 1.3, 0.5 }, EmberRumble = { "Skarn_Rumble", 1.5, 0.5 }, EmberErupt = { "Cairn_BoulderBurst", 0.9, 1 },
	SurgeGather = { "ShenLowSweep", 0.8, 0.5 }, SurgeWave = { "SunBlast", 0.8, 0.8 },
	GraveStir = { "GraveDig", 0.8, 0.5 }, GraveTear = { "Cairn_RipHeave", 0.85, 0.9 },
	FissureLift = { "ShenTensionRise", 0.9, 0.5 }, FissureSplit = { "Skarn_GroundImpact", 0.9, 1 },
	DirgeHush = { "VesperChoir", 0.7, 0.35 }, DirgeToll = { "VesperBellGreat", 0.8, 0.8 },
	GaleDraw = { "ShenClothRustle", 1.3, 0.4 }, GaleRush = { "WuVanish", 1.25, 0.7 },
	CutDraw = { "ShenSteelAir", 1.3, 0.4 }, CutFly = { "Swing_WarFan", 0.9, 0.8 }, CutBite = { "Hit_WarFan", 1.1, 0.6 },
	AegisCall = { "ShenJadeChime", 0.7, 0.4 }, AegisBloom = { "BasinChimes", 0.9, 0.5 }, AegisBreak = { "GuardBreakShatter", 1.3, 0.8 },
	-- A thinking foe shows its next intent (cue FoeStance, FoeTactics); one key per foe, so a foe without its own stays quiet.
	Listen_CorruptWanderingMonk = { "ShenClothRustle", 0.8, 0.5 }, Reach_CorruptWanderingMonk = { "Swing_Unarmed", 0.7, 0.7 },
	Open_CorruptWanderingMonk = { "ShenScrape", 1.2, 0.7 },
	Last_CorruptWanderingMonk = { "VesperBellDistant", 0.75, 0.6 }, -- his guard falls for good
	-- His body while the music rests (Combat plays these from his model): beads on the rope, a foot on stone, his breath, and his breath once wounded.
	Rope_CorruptWanderingMonk = { "ShenBeadClick", 0.85, 0.45 }, Foot_CorruptWanderingMonk = { "AnselmFootfall", 1.15, 0.45 },
	Breath_CorruptWanderingMonk = { "ShenBreathIntake", 0.85, 0.4 }, BreathHurt_CorruptWanderingMonk = { "ShenGrowlExhale", 0.9, 0.55 },
	ClawTear = { "Hit_WarFan", 0.62, 0.9 }, MawSnap = { "Cairn_HammerBite", 1.35, 0.9 },
	PounceLand = { "Skarn_GroundImpact", 0.72, 1 },
	MendBloom = { "ShenJadeChime", 0.9, 0.9 }, MendPulse = { "ShenJadeChime", 1.25, 0.55 },
}

-- Startup beats are fractions of the windup (a negative beat is seconds before the release, so a
-- riser always lands on the hit); release beats are seconds after the release cue.
local SCORES: { [string]: { [string]: { { any } } } } = {
	Nova = {
		Startup = { { "NovaVoid", 0 }, { "NovaRing", 0.26 }, { "NovaSwoop", 0.34 }, { "NovaPlanet", 0.45 }, { "NovaCharge", -0.75 } },
		Release = { { "NovaBlast", 0 }, { "NovaColumn", 0.22 }, { "NovaInk", 0.36 }, { "NovaInk", 0.47 } },
	},
	Sun = {
		Startup = { { "SunTension", 0 }, { "SunBoom", 0.33 }, { "SunEmber", 0.42 }, { "SunThorn", 0.8 }, { "SunCharge", -0.75 } },
		Release = { { "SunBlast", 0 }, { "SunEyes", 3.55 }, { "SunGauntlet", 5.45 } },
	},
	Sutra = {
		Startup = { { "MendClick", 0 }, { "MendHum", 0 } },
		Release = { { "MendBloom", 0 }, { "MendClick", 0.8 }, { "MendClick", 1.6 } },
	},
}

-- The everyday spells' own masters (the gap2 batch) are named by spell; each takes over from its stand-in once uploaded.
local OWNED: { [string]: string } = { PalmSnap = "ThunderclapPalmCast", PalmClap = "ThunderclapPalmImpact", MawIntake = "DragonsMawCast", MawBreath = "DragonsMawImpact",
	EmberGather = "EmberCataclysmCast", EmberErupt = "EmberCataclysmImpact", SurgeGather = "BlackflameSurgeCast", SurgeWave = "BlackflameSurgeImpact",
	GraveStir = "GraveTendrilsCast", GraveTear = "GraveTendrilsImpact", FissureLift = "FissureSlamCast", FissureSplit = "FissureSlamImpact",
	DirgeHush = "AbbotDirgeCast", DirgeToll = "AbbotDirgeImpact", GaleDraw = "GaleStepCast", GaleRush = "GaleStepImpact",
	CutDraw = "WindSlashCast", CutFly = "WindSlashImpact", AegisCall = "JadeAegisCast", AegisBloom = "JadeAegisImpact" }
local function master(cue: string): string? -- this cue's own uploaded sound, if it has one yet
	local slot = OWNED[cue] or cue
	return if Audio.id(slot) ~= "" then slot else nil
end

function Sfx.play(cast: any, cue: string, volume: number?)
	local spec = CUES[cue]
	if not spec then return end
	local owned = master(cue)
	local root = cast.Entity.Root
	local parent: Instance = if cast.Own or not (root and root.Parent) then SoundService else root
	local s = Audio.play(owned or spec[1], parent, spec[3] * (volume or 1), false, if owned then 1 else spec[2])
	if s then
		if owned == "DragonsMawImpact" then s.TimePosition = 0.26 end -- its peak comes this late (LEAD below); the breath starts on it
		Kit.add(cast.Trove, s)
	end
end

-- Spells with no show of their own get one Cast at startup and one Impact at release (gap batch 2, 20 Dec).
local OWN = table.freeze({ ThunderclapPalm = true, HeavenlyLightningSpear = true, DragonsMaw = true, EmberCataclysm = true,
	BlackflameSurge = true, GraveTendrils = true, JadeAegis = true, GaleStep = true, AbbotDirge = true, FissureSlam = true,
	Thunderfall = true, WindSlash = true })

-- Seconds from an Impact's start to its loudest moment, where that is late: the Impact fires this much before release so
-- the peak lands on the hit (orchestrator 20 Dec). A spell with no lead fires its Impact at release.
local LEAD = table.freeze({ DragonsMaw = 0.26 })
local led = setmetatable({}, { __mode = "k" }) -- parent -> spell whose Impact already fired early

local function play(key: string, parent: Instance): Sound?
	if Audio.id(key) == "" then return nil end -- silent until its batch is uploaded; no pitched stand-in
	return Audio.play(key, parent, 1, false, 1, "ClipLength")
end

function Sfx.spell(spell: string, phase: string, parent: Instance, releaseIn: number?): Sound?
	if not OWN[spell] then return nil end
	if phase ~= "Startup" then
		if led[parent] == spell then led[parent] = nil; return nil end -- fired early by its lead
		return play(spell .. "Impact", parent)
	end
	local lead = LEAD[spell]
	if lead and releaseIn then
		led[parent] = spell
		task.delay(math.max(0, releaseIn - lead), function()
			if led[parent] == spell then play(spell .. "Impact", parent) end -- not after an interrupt
		end)
	end
	return play(spell .. "Cast", parent)
end

-- The cast at `parent` was interrupted: an Impact waiting on its lead never fires.
function Sfx.quiet(parent: Instance)
	led[parent] = nil
end

local STANCES: { [string]: string } = { Listening = "Listen", Reach = "Reach", Open = "Open" }
-- A foe's own sound ("Breath", "Rope", "Listen"), at its body. One without that key stays quiet.
function Sfx.foe(entity: any, what: string)
	if entity.Root then
		Sfx.play({ Entity = entity, Own = false, Trove = Kit.trove() }, what .. "_" .. tostring(entity.Model:GetAttribute("AsuraDefinition")))
	end
end
function Sfx.stance(entity: any, stance: any)
	local prefix = STANCES[tostring(stance)]
	if prefix then Sfx.foe(entity, prefix) end
end

function Sfx.score(cast: any, spell: string, phase: string)
	for _, beat in SCORES[spell][phase] do
		local at = beat[2]
		if phase == "Startup" then at = if at < 0 then cast.Windup + at else cast.Windup * at end
		if at >= 0 then Kit.after(cast.Trove, at, function() Sfx.play(cast, beat[1]) end) end
	end
end

-- Fetches the everyday spells' sounds, so a quick spell's first cast is not silent (a cold clip loads 0.8 s late).
local EVERYDAY = { "Palm", "Maw", "Ember", "Surge", "Grave", "Fissure", "Dirge", "Gale", "Cut", "Aegis" }
function Sfx.preload()
	local keys = {}
	for cue, spec in CUES do
		for _, name in EVERYDAY do
			if cue:sub(1, #name) == name then table.insert(keys, master(cue) or spec[1]) end
		end
	end
	for spell in OWN do
		for _, slot in { spell .. "Cast", spell .. "Impact" } do
			if Audio.id(slot) ~= "" and not table.find(keys, slot) then table.insert(keys, slot) end
		end
	end
	Audio.preload(keys)
end

return table.freeze(Sfx)
