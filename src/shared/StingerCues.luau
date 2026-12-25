--!strict
-- Which stinger plays on which signal (outputs/research/vfx-standards/specs/AUDIO.md section 4.2). Boss stingers are keyed
-- by boss id, never by fight order. StingerPlayer plays what these return, 2D on the Music bus.
-- Lead: seconds from the file's start to its peak (stingers/leads.json, for the uploaded take). A Telegraph or a spell
-- startup knows when its shape lands, so the stinger starts at shape - lead; every other signal is the moment itself and
-- the stinger starts at once, its own build (the lead) running into the hit.
local Cues = {}

Cues.Intro = { -- BossIntro
	GrandmasterShen = "Stinger_Intro_Shen", VenerableBaize = "Stinger_Intro_Baize", SlumberingTitan = "Stinger_Intro_Titan",
	SovereignWu = "Stinger_Intro_Wu", TwinSentinels = "Stinger_Intro_Twins", AzureWyrm = "Stinger_Intro_Wyrm",
}
Cues.Phase = { -- BossPhase; the Twins' second phase is their BossEnrage
	GrandmasterShen = "Stinger_Phase_Shen", VenerableBaize = "Stinger_Phase_Baize", SovereignWu = "Stinger_Phase_Wu",
}
Cues.Enrage = { TwinSentinels = "Stinger_Enrage_Twins" } -- BossEnrage
-- Telegraph: the boss's signature moves, by move id, with the seconds from the Telegraph's landing to the shape the
-- stinger's peak lands on (the Singularity collapses 4 s after it opens).
Cues.Signature = {
	GrandmasterShen = { Key = "Stinger_Sig_Shen", Moves = { BloodWave = 0, GuandaoSkyfall = 0 } },
	VenerableBaize = { Key = "Stinger_Sig_Baize", Moves = { MeteorPounce = 0 } },
	SlumberingTitan = { Key = "Stinger_Sig_Titan", Moves = { WorldTremor = 0, MagmaWake = 0 } },
	SovereignWu = { Key = "Stinger_Sig_Wu", Moves = { StarlessSingularity = 4, BloodflameRitual = 0 } },
	TwinSentinels = { Key = "Stinger_Sig_Bull", Moves = { ColossalHammer = 0 } },
	AzureWyrm = { Key = "Stinger_Sig_Wyrm", Moves = { Orbit = 0, HeavenlyBreathRun = 0 } },
}
Cues.Ultimate = { CelestialSupernova = "Stinger_Ult_Supernova", BlazingSunAwakening = "Stinger_Ult_BlazingSun" } -- own SpellStartup, peak on release
Cues.Own = { -- the local player's own moments
	Deathblow = "Stinger_Deathblow", -- CombatEvent Deathblow by the player
	SignatureFinisher = "Stinger_SignatureFinisher", -- cue SignatureFinisher by the player
	BossDefeated = "Stinger_BossVictory", -- the player's boss fight won
	MinibossReward = "Stinger_MinibossReward", -- the player's miniboss reward
}
-- Keys registered with no signal yet; each names the event it waits on. Empty today: every key above has a trigger.
Cues.Waiting = {} :: { [string]: string }
Cues.Lead = {
	Stinger_Intro_Shen = 0.689, Stinger_Intro_Wu = 0.44, Stinger_Intro_Twins = 1.14, Stinger_Intro_Wyrm = 0.42,
	Stinger_Phase_Wu = 0.58, Stinger_Enrage_Twins = 0.34, Stinger_Sig_Wyrm = 0.06, Stinger_MinibossReward = 0.04,
	Stinger_Ult_Supernova = 4.705, Stinger_Ult_BlazingSun = 5.105,
} :: { [string]: number } -- unlisted keys peak within 20 ms of their start
-- A boss's own effect sounds, fetched on the first cue of the player's fight: Wu's first blink played 0.8 s late
-- with cold clips (Wu take, 20 Dec).
Cues.Preload = {
	SovereignWu = { "WuTeleportGather", "WuVanish", "WuArrive", "WuTeleportGather_P2", "WuVanish_P2", "WuArrive_P2" },
} :: { [string]: { string } }
Cues.Volume = 0.7 -- spec 6.1: stingers sit under the theme's level, AudioGain on top
-- Every perilous warning in the player's own fight is heard (orchestrator, 20 Dec, after Shen take shen10d: RendingArc
-- was seen 0.9 s ahead but not heard under the score). One shared sting, TelegraphPerilous, Lead seconds
-- before the first pulse's impact, 2D off the Music bus; the score drops DuckDb at once, holds Hold and comes back over
-- Release (about 0.6 s in all).
-- TelegraphPerilous (creator yes 20 Dec): a doubled dry clapper crack and a short dissonant bronze cluster, 0.2 s, replacing the
-- TelegraphDeflect placeholder that read as a parry
Cues.Perilous = table.freeze({ Key = "TelegraphPerilous", Lead = 0.5, Volume = 1.2, DuckDb = 7, Hold = 0.3, Release = 0.3 })
-- each later cut of a multi-cut move (FlowingJian, WheelOfHeaven, RendingArc, LightningSpear): the same sting, lighter, no duck
Cues.PerilousLater = table.freeze({ Key = "TelegraphPerilous", Lead = 0.5, Volume = 0.8 })
-- The blows a Perilous Telegraph is to be heard for. The first one of a move of several names them all (`cuts`, server times), so each
-- later sting has its full lead; `told` holds, per attacker, the last blow so named, and the later pulses' own Telegraphs then add nothing.
-- Without `cuts` (an older server, a player who came in the middle) every Telegraph speaks for its own blow.
export type Blow = { At: number, First: boolean }
function Cues.blows(told: { [number]: number }, source: number, data: { [string]: any }): { Blow }
	local impact, pulse = tonumber(data.impact), tonumber(data.pulse) or 1
	if not impact then return {} end
	if pulse > 1 then
		return if told[source] and impact <= told[source] + 0.1 then {} else { { At = impact, First = false } }
	end
	told[source] = nil
	if type(data.cuts) ~= "table" or #data.cuts < 2 then return { { At = impact, First = true } } end
	local list = {}
	for n, at in ipairs(data.cuts) do
		if type(at) == "number" then
			table.insert(list, { At = at, First = n == 1 })
			told[source] = at
		end
	end
	return list
end
-- "DEFLECT EACH ONE" (Hester's Soul Spears; orchestrator, 24 Dec): each spear flying at you sounds the parry mark's cue once, Lead
-- seconds before it arrives. Her BossProjectile cues also come while a spear still hangs at her hand, so it must have moved first.
Cues.Arrival = table.freeze({ SoulSpears = table.freeze({ Key = "TelegraphDeflect", Speed = 36, Lead = 0.5, Reach = 3, Volume = 1 }) })
export type Flight = { [string]: { X: number, Y: number, Z: number, Told: boolean } }
local function apart(ax: number, ay: number, az: number, bx: number, by: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2 + (az - bz) ^ 2)
end
function Cues.arrives(flight: Flight, data: { [string]: any }, x: number, y: number, z: number): any
	local cue = Cues.Arrival[tostring(data.move)]
	if not cue or data.state ~= "fly" or type(data.x) ~= "number" or type(data.y) ~= "number" or type(data.z) ~= "number" then return nil end
	local id = tostring(data.attack) .. ":" .. tostring(data.index)
	local spear = flight[id]
	if not spear then
		flight[id] = { X = data.x, Y = data.y, Z = data.z, Told = false }
		return nil
	end
	if spear.Told or apart(data.x, data.y, data.z, spear.X, spear.Y, spear.Z) < 0.5 then return nil end
	if apart(data.x, data.y, data.z, x, y, z) > cue.Speed * cue.Lead + cue.Reach then return nil end
	spear.Told = true
	return cue
end
Cues.Gap = 3 -- one play per event: a key heard again inside this many seconds (a repeat Telegraph pulse) is skipped

-- The key and the shape's server time (nil: at once) for a boss cue in the player's own fight.
function Cues.boss(kind: string, boss: string, data: { [string]: any }): (string?, number?)
	if kind == "BossIntro" then return if data.arrival then nil else Cues.Intro[boss], nil end -- an arrival plays it on the roar (SkarnScene)
	if kind == "BossPhase" then return if data.scene then nil else Cues.Phase[boss], nil end -- a long change plays it as the fight goes on (AnselmScene)
	if kind == "BossEnrage" then return Cues.Enrage[boss], nil end
	if kind == "BossDefeated" then return Cues.Own.BossDefeated, nil end
	if kind == "Telegraph" then
		local sig = Cues.Signature[boss]
		local offset = sig and sig.Moves[tostring(data.move)]
		local landing = tonumber(data.land) or tonumber(data.impact)
		if offset and landing then return sig.Key, landing + offset end
	end
	return nil, nil
end

return Cues
