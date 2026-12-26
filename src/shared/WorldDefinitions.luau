--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/WorldDefinitions
-- Story Mode world manifest. Engine-free data (plain numbers, yaw in degrees) so the manifest is
-- validated identically by the server, the client and the local Luau runner.

local hasScript = pcall(function() return script.Parent end)
local Roster: any
if hasScript then Roster = require(script.Parent.BossRoster) else Roster = require("./BossRoster") end

type AttackKind = "PerilousSweep" | "PerilousThrust" | "PerilousCut" | "PerilousGrab" | "Shockwave" | "Barrage" | "Gravity" | "Ritual" | "Leap" | "Breath" | "Tail" | "ShieldCharge" | "Hurl" | "Pattern"
type Motion = "Pillar" | "Aerial" | "Lunge" | "Teleport"
export type BossAttack = {
	Id: string, Kind: AttackKind, Windup: number, Radius: number, Damage: number, Posture: number,
	Height: number?, Speed: number?, Repeats: number?, Interval: number?, Duration: number?,
	Count: number?, Motion: Motion?, Element: string?, Unblockable: boolean?,
	Depart: number?, -- BossAttackCatalog: seconds into the windup a Lunge's root leaves
	Parts: { [number]: any }?, -- Pattern: its Spot and Lane parts (BossHazards)
}
type GapCloser = { Range: number, Delay: number, Cooldown: number, Motion: Motion, Depart: number? }

export type Vec3 = { X: number, Y: number, Z: number }
export type Placement = { X: number, Y: number, Z: number, Yaw: number }
-- Entrance: a boss arena's open face (ArenaFaces); unset means +Z (north).
-- Radius: a round place (Anselm's wide ring); Size is then the square round it.
export type Bounds = { Center: Vec3, Size: Vec3, Radius: number?, Entrance: ("+Z" | "-Z" | "+X" | "-X")? }
export type RegionId = "Sanctuary" | "DesecratedMonastery" | "BambooPass" | "AshColosseum" | "SanctuaryDepths" | "CelestialPagoda" | "SkyCitadel" | "Forest" | "GoldenRavine" | "AridBasin" | "Snowfields" | "MountainAscent"
export type WeaponType = "Unarmed" | "Jian" | "Dao" | "Guandao" | "Catalyst" | "PrayerOfTheDefiled" | "CalamityBoneCleaver" | "HeavenPiercingGuandao"

export type Stats = {
	MaxHP: number?,
	MaxStamina: number?,
	PostureCapacity: number?,
	StrengthScale: number?,
	DexterityScale: number?,
	PoiseArmor: number?,
	ReachBonus: number?,
	HeavyMove: string?, -- a heavy from the weapon's Alternates, thrown in place of the weapon's own (CombatRules)
}

export type AIProfile = {
	SightRange: number,
	FieldOfView: number,
	HearingRange: number,
	AlertTime: number,
	SearchTime: number,
	Aggression: number,
	DeflectChance: number,
	GuardChance: number,
	ReactionTime: number,
	TimingJitter: number,
	PatrolRadius: number,
	LeashRange: number,
	ComboContinueChance: number,
	HeavyChance: number,
	ArtChance: number,
	StrafeChance: number,
	RetreatStamina: number,
	PostureGuard: number,
	ThinkRate: number,
}

export type Region = {
	Id: RegionId,
	Name: string,
	Bounds: Bounds,
	MapFolder: string,
	Greybox: { Color: { number }, Material: string },
	Ambience: string,
	-- Region-scoped view of World.Altars keyed without the "Altar_" prefix, e.g.
	-- World.Regions.DesecratedMonastery.Altars.MonasteryGate. Filled from World.Altars at load.
	Altars: { [string]: Altar },
}

export type Altar = {
	Id: string,
	Name: string,
	Region: RegionId,
	Mark: string?, -- layout mark of its pocket when a region has more than one altar (default "Altar")
	Placement: Placement,
	Spawn: Placement,
	Radius: number,
	Starting: boolean,
	-- Where the rest pocket's departure path leads (batch 07); the walk from Spawn to Exit and the
	-- pocket around the altar must stay free of solid geometry (MonasterySurvey checks both).
	Exit: Placement?,
}

export type MobDef = {
	Id: string,
	Name: string,
	Weapon: WeaponType,
	Stats: Stats,
	AI: AIProfile,
	Tactics: any?, -- FoeTactics.Spec: how it fights; nil, AIService's own dice
	Essence: number,
	BodyColor: { number },
	-- Optional foes (the Monastery's Hollow-Bell Warden): a telegraphed signature shockwave thrown
	-- when its target is within Range, and a one-time reward kept under its own profile flag
	-- (world.minibosses), apart from the sovereign bosses and their arsenal.
	Signature: Signature?,
	-- A foe with more than one signature (the grave-robber captain's low sweep and thrown salt). AIService picks one
	-- whose range holds the target. The client plays a signature clip only for the single Signature above.
	Signatures: { Signature }?,
	Reward: { Flag: string, Essence: number, ElixirCapacity: boolean, Banner: string }?,
	-- Body scale (Characters.ScaleEnemy: rig, skin, clips and hurtboxes together); nil is 1.
	Scale: number?,
	-- Guards only (GuardRoster): how many finishes it takes to kill; nil is 1, the ordinary rule.
	Knots: number?,
	-- Expansion M5-04 (D11): a foe with a Reward that stays down for players holding its Reward.Flag (AIService). It rises
	-- only while a player without the flag stands within Near studs of its post, and goes down again once none is within
	-- Settle and it is not fighting one. nil: it rises for everyone, as before.
	StaysDown: { Near: number, Settle: number }?,
}

export type MobSpawn = {
	Id: string,
	Mob: string,
	Region: RegionId,
	Placement: Placement,
	Patrol: { Placement },
}

export type Shockwave = {
	Windup: number,
	Radius: number,
	Damage: number,
	Posture: number,
	Unblockable: boolean,
	Answer: string?,
	-- How far above the foe's standing height the wave reaches (nil is 6). A low sweep reaches 2.5, so a jump clears it.
	Reach: number?,
	-- Thrown: the wave lands where the target stands, followed until AIService THROW_LOCK (0.35 s) before impact.
	Thrown: boolean?,
	-- HalfWidth: a linear forward thrust corridor (length Radius, half-width HalfWidth along aim direction, locked at THROW_LOCK).
	HalfWidth: number?,
	-- The landing look the client plays (nil: the earth-rupture ring and camera kick). "Salt": a small pale puff; "Thrust": pole whoosh only.
	Kind: string?,
}

export type Signature = {
	Id: string,
	Range: number,
	MinRange: number?, -- nearer than this the foe does not use it (nil is 0)
	IntervalMin: number,
	IntervalMax: number,
	Shockwave: Shockwave,
	-- For a foe without its own Signature clip (the grave-robber captain): an existing authored attack clip
	-- (AnimationCatalog character set and key, and the WeaponSchema move it was timed on), seated so its contact
	-- frame lands at the impact.
	Clip: { Character: string, Key: string, Move: string }?,
}

export type BossPhase = {
	Attacks: { BossAttack }?,
	AttackInterval: number?,
	MixUp: { Jitter: number, Feint: number, Flourish: number }?, -- BossEncounterRules.pickMove and friends: moves in no fixed order, on no fixed beat
	AnimationSet: string?,
	GapCloser: GapCloser?,
	Index: number,
	Name: string,
	Weapon: WeaponType,
	-- Enter this phase when HP falls to this fraction of max (nil for the opening phase).
	HPFraction: number?,
	-- Enter this phase on the first Deathblow received in the previous phase.
	OnDeathblow: boolean,
	Stats: Stats,
	AI: AIProfile,
	Transition: { Duration: number, Reveal: number?, Shockwave: Shockwave, BodyColor: { number } }?,
	Special: { IntervalMin: number, IntervalMax: number, Shockwave: Shockwave }?,
	-- Once in this phase, at or below AtHP of max HP (and only once enraged, with Enraged), the boss opens with Move instead of
	-- his rotation (BossTactics; Combat 19 Dec, for a desperation move). The phase change resets it.
	Once: { AtHP: number, Move: BossAttack, Enraged: boolean? }?,
}

export type BossDef = {
	Archetype: string?, Scale: number?, Victory: string?, Affinity: string?,
	Partner: { Name: string, Weapon: WeaponType, Stats: Stats, Attacks: { BossAttack }, Affinity: string, Scale: number }?,
	Id: string,
	Name: string,
	Title: string,
	Region: RegionId,
	Arena: Bounds,
	Spawn: Placement,
	FogGate: string,
	Inactive: boolean?,
	Essence: number,
	Phases: { BossPhase },
	BodyColor: { number },
}

export type FogGate = {
	Id: string,
	Boss: string,
	Placement: Placement,
	Size: Vec3,
	-- Crossing into this volume (inside the arena) starts the encounter.
	Trigger: Bounds,
	-- A trigger smaller than the arena: everybody inside Field is taken along when somebody reaches it (Anselm's wide ring), or has
	-- come Meet.Wander studs through Field. The gate closes then; the boss strikes, and shows his health, only once somebody is
	-- Near studs from him, has struck him, or Seconds have gone by.
	Field: Bounds?,
	Meet: { Near: number, Seconds: number, Wander: number }?,
	-- Where trapped fighters are returned when they leave the arena, and where outsiders are ejected to.
	Inside: Placement,
	Outside: Placement,
	-- No wall or mist prompt: the encounter opens only once summoned (Shen's lake trial, ShenLakeRules).
	Summons: boolean?,
	-- A court's gate (World.CourtGates, expansion M4-01): a shut door the server opens, only once the court is ready.
	Court: boolean?,
	-- The boss a player must have felled before the gate admits them.
	Requires: string?,
	-- A court's forecourt before the door (its party goes in together) and its grounds out to the outer walls.
	Muster: Bounds?,
	Grounds: Bounds?,
	-- A far arena (AsuraFarArenas): Placement and Outside stay in the world, all else lies in Place, off the map; a group arrives at Threshold.
	Away: boolean?,
	Threshold: Placement?,
	Place: Bounds?,
}

-- Layout anchors for the Shrine of the Ascendant, the sky lobby above the sea of clouds. The
-- SanctuaryService builds around these points; the Colosseum ring and the bonfire altar read them.
export type SanctuaryLayout = {
	Origin: Vec3, -- Plaza centre at flagstone level
	PlazaRadius: number,
	PlinthHeight: number,
	Loggia: Vec3, -- West alcove centre (Blacksmith)
	Promenade: Vec3, -- East balcony centre (Colosseum ring)
	StairSteps: number,
	StairRise: number,
	StairRun: number,
	StairWidth: number,
	PortalDestination: string, -- Altar the Ascension Gateway delivers to
	CloudRadius: number,
}

local World = {}

local function v(x: number, y: number, z: number): Vec3
	return { X = x, Y = y, Z = z }
end

local function at(x: number, y: number, z: number, yaw: number?): Placement
	return { X = x, Y = y, Z = z, Yaw = yaw or 0 }
end

local function profile(overrides: { [string]: number }): AIProfile
	local base: AIProfile = {
		SightRange = 60,
		FieldOfView = 110,
		HearingRange = 28,
		AlertTime = 0.9,
		SearchTime = 6,
		Aggression = 0.6,
		DeflectChance = 0.3,
		GuardChance = 0.4,
		ReactionTime = 0.24,
		TimingJitter = 0.035,
		PatrolRadius = 12,
		LeashRange = 100,
		ComboContinueChance = 0.65,
		HeavyChance = 0.2,
		ArtChance = 0.06,
		StrafeChance = 0.35,
		RetreatStamina = 20,
		PostureGuard = 0.8,
		ThinkRate = 10,
	}
	local writable = base :: any
	for key, value in overrides do
		assert(writable[key] ~= nil, "Unknown AI profile field " .. key)
		writable[key] = value
	end
	return base
end

local SANCTUARY_ORIGIN = v(0, 600, 900)
local PLINTH_HEIGHT = 1.2

World.Sanctuary = {
	Origin = SANCTUARY_ORIGIN,
	PlazaRadius = 46,
	PlinthHeight = PLINTH_HEIGHT,
	Loggia = v(SANCTUARY_ORIGIN.X - 84, SANCTUARY_ORIGIN.Y, SANCTUARY_ORIGIN.Z),
	Promenade = v(SANCTUARY_ORIGIN.X + 94, SANCTUARY_ORIGIN.Y, SANCTUARY_ORIGIN.Z),
	StairSteps = 20,
	StairRise = 1,
	StairRun = 2,
	StairWidth = 30, -- monumental sanctuary: open procession into the sacred terrace
	PortalDestination = "Altar_MonasteryGate",
	CloudRadius = 1200,
} :: SanctuaryLayout

World.Regions = {
	Sanctuary = {
		Id = "Sanctuary",
		Name = "The Shrine of the Ascendant",
		-- Extends north past the Ascension gate to take in the colossus terrace (SanctuaryColossus).
		Bounds = { Center = v(SANCTUARY_ORIGIN.X, SANCTUARY_ORIGIN.Y + 200, SANCTUARY_ORIGIN.Z - 250), Size = v(600, 800, 920) },
		-- Built at runtime by SanctuaryService as Workspace.Sanctuary; its presence suppresses greybox.
		MapFolder = "Sanctuary",
		Greybox = { Color = { 120, 112, 104 }, Material = "Slate" },
		Ambience = "SkyShrine",
		Altars = {},
	},
	DesecratedMonastery = {
		Id = "DesecratedMonastery",
		Name = "Desecrated Monastery",
		Bounds = { Center = v(0, 40, -900), Size = v(400, 200, 440) },
		MapFolder = "Map_DesecratedMonastery",
		Greybox = { Color = { 74, 66, 60 }, Material = "Slate" },
		Ambience = "TempleBells",
		Altars = {},
	},
	BambooPass = {
		Id = "BambooPass",
		Name = "Bamboo Pass",
		-- 400 wide (batch 17): the frost ridge and the bamboo thicket that walls the pass.
		Bounds = { Center = v(0, 40, -1400), Size = v(400, 200, 560) },
		MapFolder = "Map_BambooPass",
		Greybox = { Color = { 68, 92, 58 }, Material = "Grass" },
		Ambience = "WindReeds",
		Altars = {},
	},
	AshColosseum = {
		Id = "AshColosseum",
		Name = "Ash Colosseum",
		Bounds = { Center = v(0, 40, -1900), Size = v(360, 200, 440) },
		MapFolder = "Map_AshColosseum",
		Greybox = { Color = { 58, 54, 52 }, Material = "Basalt" },
		Ambience = "EmberCrowd",
		Altars = {},
	},
} :: { [RegionId]: Region }

World.RegionOrder = { "Sanctuary", "DesecratedMonastery", "BambooPass", "AshColosseum" } :: { RegionId }

World.Altars = {
	-- First-time players kneel here: the spawn stands before the bonfire, facing the staircase (-Z).
	Altar_SanctuaryBonfire = {
		Id = "Altar_SanctuaryBonfire",
		Name = "Primal Bonfire",
		Region = "Sanctuary",
		Placement = at(SANCTUARY_ORIGIN.X, SANCTUARY_ORIGIN.Y + PLINTH_HEIGHT, SANCTUARY_ORIGIN.Z),
		Spawn = at(SANCTUARY_ORIGIN.X, SANCTUARY_ORIGIN.Y + 3, SANCTUARY_ORIGIN.Z + 20, 0),
		Radius = 9,
		Starting = true,
	},
	Altar_MonasteryGate = {
		Id = "Altar_MonasteryGate",
		Name = "Monastery Gate",
		Region = "DesecratedMonastery",
		Placement = at(0, 0, -720),
		Spawn = at(0, 3, -728, 0),
		Radius = 9,
		Starting = false,
		Exit = at(0, 3, -764), -- through the gatehouse's open centre bay into the courtyard
	},
	Altar_DesecratedCloister = {
		Id = "Altar_DesecratedCloister",
		Name = "Desecrated Cloister",
		Region = "DesecratedMonastery",
		Placement = at(60, 0, -1010),
		Spawn = at(60, 3, -1018, 0),
		Radius = 9,
		Starting = false,
		Exit = at(6, 3, -1012), -- out of the west gateway onto the south road
	},
	-- Batches 17-18: both altars stand in authored pockets (BambooPassLayout / AshColosseumLayout
	-- marks). The shrine used to sit on Baize's arena wall with its spawn inside the arena.
	Altar_BambooShrine = {
		Id = "Altar_BambooShrine",
		Name = "Whispering Bamboo Shrine",
		Region = "BambooPass",
		Placement = at(-36, 0.2, -1328),
		Spawn = at(-29, 3.2, -1333, 306),
		Radius = 9,
		Starting = false,
		Exit = at(-6, 3.2, -1352), -- toward Baize's mouth
	},
	-- The Foundry wing's safe pocket (route batch), between the Cloister and the shrine.
	Altar_BellTerrace = {
		Id = "Altar_BellTerrace",
		Name = "Bell Terrace",
		Region = "BambooPass",
		Mark = "AltarBell",
		Placement = at(-169, 20.2, -1228),
		Spawn = at(-164, 23.2, -1235, 180),
		Radius = 9,
		Starting = false,
		Exit = at(-150, 23.2, -1272), -- out to the landing and the Bell Walk
	},
	Altar_ColosseumAntechamber = {
		Id = "Altar_ColosseumAntechamber",
		Name = "Colosseum Antechamber",
		Region = "AshColosseum",
		Placement = at(0, 3, -1736),
		Spawn = at(0, 6, -1744, 0),
		Radius = 9,
		Starting = false,
		Exit = at(0, 6, -1766), -- out through the antechamber's south door
	},
} :: { [string]: Altar }

for id, altar in World.Altars do
	local short = string.gsub(id, "^Altar_", "")
	local region = World.Regions[altar.Region]
	assert(region ~= nil, "Altar region missing " .. id)
	assert(region.Altars[short] == nil, "Duplicate region altar name " .. short)
	region.Altars[short] = altar
end

World.Mobs = {
	CorruptWanderingMonk = {
		Id = "CorruptWanderingMonk",
		Name = "Oath-Bound Monk",
		Weapon = "Unarmed",
		-- His heavy is the Hanging Palm (WeaponSchema's Unarmed Alternates) in place of the elbow: contact at 1.100 s
		-- where the elbow's is at 0.283 s, so a deflect pressed on the elbow's beat is early. Same damage and reach.
		Stats = { MaxHP = 85, MaxStamina = 90, PostureCapacity = 80, StrengthScale = 0.9, DexterityScale = 0.9, PoiseArmor = 0.1,
			HeavyMove = "Unarmed_HangingPalm" },
		AI = profile({
			SightRange = 55,
			HearingRange = 26,
			Aggression = 0.55,
			DeflectChance = 0.2,
			GuardChance = 0.45,
			ReactionTime = 0.28,
			PatrolRadius = 14,
			LeashRange = 90,
			ComboContinueChance = 0.6,
			HeavyChance = 0.25,
			ArtChance = 0.05,
			StrafeChance = 0.3,
		}),
		Tactics = {
			Hover = 9,
			Rest = { 1.0, 2.0 },
			Notice = 0.28,
			Sight = 0.45,
			Patience = 1.5,
			GiveUp = 1.6,
			Poise = 0.5,
			Steps = {
				Bead = { Action = "Light", Lead = 0.5, From = 5 },
				ShortHand = { Action = "Heavy", Move = "Unarmed_RaisedElbow", From = 5.6, Hold = 0.25 },
				QuickHand = { Action = "Heavy", Move = "Unarmed_RaisedElbow", From = 7.5, Poise = 0.95 },
				LongHand = { Action = "Heavy", Move = "Unarmed_HangingPalm", From = 9 },
				LastHand = { Action = "Heavy", Move = "Unarmed_HangingPalm", From = 9, Lead = 1.7 }, -- 0.6 s with his chest bare, then the long hand
				Sunder = { Action = "WeaponArt", Lead = 0.6, From = 6 },
				Knee = { Action = "Running", Lead = 0.45, From = 10 },
			},
			Phrases = {
				{ Id = "Beads", Steps = { "Bead", "Bead" }, Weight = 3, Lean = { Heavy = 1.5, Dodge = 1 } },
				{ Id = "ShortHand", Steps = { "ShortHand" }, Weight = 3, Lean = { Light = 1.5 } },
				{ Id = "LongHand", Steps = { "LongHand" }, Weight = 2, Lean = { Light = 1, Deflect = 0.5 } },
				{ Id = "BeadsLongHand", Steps = { "Bead", "LongHand" }, Weight = 1, Lean = { Deflect = 1.5 } },
				{ Id = "Sunder", Steps = { "Sunder" }, Weight = 0.5, Lean = { Guard = 1 } },
				{ Id = "Knee", Steps = { "Knee" }, Weight = 0.5, Lean = { Away = 5 } },
				{ Id = "Answer", Steps = { "QuickHand" }, Weight = 0 }, -- only ever played after a turned blow
				{ Id = "LastHand", Steps = { "LastHand" }, Weight = 0 }, -- and only once a life
			},
			Opener = "LongHand",
			Answer = "Answer",
			Chase = "Knee",
			Cover = "LongHand",
			CoverAfter = 3,
			Hand = { Chance = 0.3, LeanLight = 0.08, LeanHeavy = 0.25, Hold = { 0.6, 1.1 }, Keep = { 1.4, 2.2 }, OpenAfter = 0.45, After = 1, Tell = 0.3, Reach = 0.8, Show = 0.3, Steady = 80 },
			Open = { Dodged = 0.9, Broken = 0.5, Countered = 0.6, Enough = 0.33 },
			Leap = 2, -- his knee flies: he reaches whom it hits, instead of striking the air five studs short of them
			Room = { Given = 3, Off = 35, Rest = 7.5, Step = 3.5 },
			Last = { Health = 0.3, Phrase = "LastHand" },
		},
		Essence = 45,
		BodyColor = { 112, 84, 60 },
	},
	CursedSwordsman = {
		Id = "CursedSwordsman",
		Name = "Unrelieved Guard",
		Weapon = "Dao",
		Scale = 1.2, -- the dead pagoda guard looms a head over the player
		-- Lv1 tuning (2026-11-02 group trace): one unread chain at Dexterity 1.0 (the Dao's scaling) and combo
		-- 0.75 took 40-80 of a fresh player's 100 HP in under a second.
		Stats = { MaxHP = 120, MaxStamina = 110, PostureCapacity = 110, StrengthScale = 1.0, DexterityScale = 0.85, PoiseArmor = 0.2 },
		AI = profile({
			SightRange = 65,
			FieldOfView = 100,
			HearingRange = 30,
			Aggression = 0.7,
			DeflectChance = 0.4,
			GuardChance = 0.35,
			ReactionTime = 0.22,
			PatrolRadius = 10,
			LeashRange = 110,
			ComboContinueChance = 0.55,
			HeavyChance = 0.2,
			ArtChance = 0.08,
			StrafeChance = 0.4,
		}),
		Essence = 80,
		BodyColor = { 46, 50, 62 },
	},
	-- Optional Monastery miniboss: the grave-keeper of the desecrated cemetery, a hulking monk under
	-- a cracked bronze bell, sweeping a crescent-moon spade (Guandao moveset, its own mesh). Its
	-- signature, the Hollow Toll, rings the bell with the spade haft: an unblockable shockwave the
	-- player must leave or Air Glide over. It never leaves the grave field; leashed or rested, it
	-- walks home whole. The first defeat adds a gourd charge and 400 Essence (Reward).
	HollowBellWarden = {
		Id = "HollowBellWarden",
		Name = "Hollow-Bell Warden",
		Weapon = "Guandao",
		Scale = 1.35, -- the bell-crowned giant stands about 7 studs, head and bell over the swordsman
		Stats = { MaxHP = 480, MaxStamina = 160, PostureCapacity = 190, StrengthScale = 1.15, DexterityScale = 0.85, PoiseArmor = 0.45 },
		AI = profile({
			SightRange = 40,
			FieldOfView = 140,
			HearingRange = 24,
			Aggression = 0.6,
			DeflectChance = 0.3,
			GuardChance = 0.3,
			ReactionTime = 0.26,
			PatrolRadius = 4,
			LeashRange = 70,
			ComboContinueChance = 0.6,
			HeavyChance = 0.3,
			ArtChance = 0.1,
			StrafeChance = 0.25,
		}),
		Essence = 60,
		BodyColor = { 92, 84, 76 },
		Signature = {
			Id = "HollowToll",
			Range = 12,
			IntervalMin = 10,
			IntervalMax = 15,
			Shockwave = { Windup = 1.1, Radius = 13, Damage = 26, Posture = 40, Unblockable = true, Answer = "Clear" },
		},
		Reward = { Flag = "HollowBellWarden", Essence = 400, ElixirCapacity = true, Banner = "THE HOLLOW BELL FALLS SILENT" },
		-- M5-04 (D11): beaten, he stays down for that player. He rises when a player without the flag comes within 150
		-- studs (well past his 40-stud sight, so he stands before anyone sees him) and goes down again past 200, the
		-- cleared scene's own drop ring (ClearedGround Kit.Drop).
		StaysDown = { Near = 150, Settle = 200 },
	},
	-- Expansion M1-03 (GuardRoster, CaptainAndCrew): the Salt Compact's dig captain at the Canyon Tomb forecourt
	-- (Overworld.Minibosses, GraveRobberCamp). Two knots. Its lesson is the low sweep (a jump or a dodge clears it);
	-- its second perilous move is a handful of salt thrown where the target stands (dodge it). The Guandao moveset
	-- and the plain Guandao model stand in for its pick-staff until M1-07. Default guard reward (D7): 60 a kill, 400 once.
	-- Both D7 Essence amounts are bases. ProgressionRules applies the guard's spawn-region multiplier.
	GraveRobberCaptain = {
		Id = "GraveRobberCaptain",
		Name = "Grave-Robber Captain",
		Weapon = "Guandao",
		Scale = 1.1,
		Knots = 2,
		Stats = { MaxHP = 360, MaxStamina = 140, PostureCapacity = 160, StrengthScale = 1.05, DexterityScale = 0.9, PoiseArmor = 0.3 },
		AI = profile({
			-- It watches its open grave, not the road, so the crew meets a walker first.
			SightRange = 30,
			FieldOfView = 120,
			HearingRange = 14,
			Aggression = 0.6,
			DeflectChance = 0.3,
			GuardChance = 0.3,
			ReactionTime = 0.26,
			PatrolRadius = 3,
			LeashRange = 60,
			ComboContinueChance = 0.55,
			HeavyChance = 0.3,
			ArtChance = 0.06,
			StrafeChance = 0.3,
		}),
		Essence = 60,
		BodyColor = { 120, 100, 76 },
		Signatures = {
			{
				Id = "LowSweep",
				Range = 8,
				IntervalMin = 6,
				IntervalMax = 9,
				Shockwave = { Windup = 0.9, Radius = 9, Damage = 22, Posture = 30, Unblockable = true, Answer = "Dodge", Reach = 2.5 },
				Clip = { Character = "HollowBellWarden", Key = "Heavy", Move = "Guandao_Heavy" }, -- the Warden's Guandao arc
			},
			{
				Id = "ThrownSalt",
				Range = 20,
				MinRange = 9,
				IntervalMin = 8,
				IntervalMax = 12,
				Shockwave = { Windup = 1.0, Radius = 6, Damage = 12, Posture = 45, Unblockable = true, Answer = "Dodge", Thrown = true,
					Kind = "Salt" },
				Clip = { Character = "CorruptWanderingMonk", Key = "Light1", Move = "Unarmed_L1" }, -- a lead-hand flick for the throw
			},
		},
		Reward = { Flag = "GraveRobberCaptain", Essence = 400, ElixirCapacity = false, Banner = "THE GRAVE-ROBBER CAPTAIN FALLS" },
	},
	-- The captain's crew (M1-03): a common foe with one knot that swings a short blade (Dao) in place of a spade.
	GraveRobberDigger = {
		Id = "GraveRobberDigger",
		Name = "Grave-Robber Digger",
		Weapon = "Dao",
		Stats = { MaxHP = 95, MaxStamina = 95, PostureCapacity = 85, StrengthScale = 0.9, DexterityScale = 0.85, PoiseArmor = 0.1 },
		AI = profile({
			SightRange = 45,
			FieldOfView = 110,
			HearingRange = 26,
			Aggression = 0.55,
			DeflectChance = 0.15,
			GuardChance = 0.35,
			ReactionTime = 0.3,
			PatrolRadius = 3,
			LeashRange = 60,
			ComboContinueChance = 0.5,
			HeavyChance = 0.25,
			ArtChance = 0.04,
			StrafeChance = 0.3,
		}),
		Essence = 40,
		BodyColor = { 140, 122, 96 },
	},
	-- Expansion M1-04 (GuardRoster, CaptainAndCrew): unpaid Compact caravan-guard captain holding the Basin Cistern
	-- to Dune Ruin road (Overworld.Minibosses, SaltRoadCamp). Two knots. Its lesson is the long toll-pole thrust
	-- (Answer = "Deflect", Unblockable = false, linear corridor HalfWidth = 2.5): a timed deflect or held block
	-- stops it, and a dodge or late sidestep clears the lane. The Guandao moveset and plain Guandao model stand in
	-- for its bell-tipped toll-pole until M1-07. Default guard reward (D7): 60 a kill, 400 once, flag TollCaptain.
	TollCaptain = {
		Id = "TollCaptain",
		Name = "Toll Captain",
		Weapon = "Guandao",
		Scale = 1.1,
		Knots = 2,
		Stats = { MaxHP = 380, MaxStamina = 140, PostureCapacity = 165, StrengthScale = 1.05, DexterityScale = 0.95, PoiseArmor = 0.3 },
		AI = profile({
			-- Stands behind the stopped cart, so the two bandits ahead of the toll bar meet an approaching walker first.
			SightRange = 30,
			FieldOfView = 120,
			HearingRange = 14,
			Aggression = 0.62,
			DeflectChance = 0.35,
			GuardChance = 0.35,
			ReactionTime = 0.25,
			PatrolRadius = 3,
			LeashRange = 60,
			ComboContinueChance = 0.55,
			HeavyChance = 0.3,
			ArtChance = 0.06,
			StrafeChance = 0.3,
		}),
		Essence = 60,
		BodyColor = { 112, 92, 70 },
		Signatures = {
			{
				Id = "TollThrust",
				Range = 14,
				IntervalMin = 6,
				IntervalMax = 9,
				Shockwave = { Windup = 0.85, Radius = 14, HalfWidth = 2.5, Damage = 24, Posture = 36, Unblockable = false,
					Answer = "Deflect", Kind = "Thrust" },
				Clip = { Character = "HollowBellWarden", Key = "Running", Move = "Guandao_Running" }, -- borrowed Guandao thrust stand-in until M1-07
			},
		},
		Reward = { Flag = "TollCaptain", Essence = 400, ElixirCapacity = false, Banner = "THE TOLL CAPTAIN FALLS" },
	},
	-- The toll captain's crew (M1-04): unpaid caravan guard, a common foe with one knot fighting with a short Dao.
	SaltRoadBandit = {
		Id = "SaltRoadBandit",
		Name = "Salt-Road Bandit",
		Weapon = "Dao",
		Stats = { MaxHP = 100, MaxStamina = 95, PostureCapacity = 85, StrengthScale = 0.9, DexterityScale = 0.9, PoiseArmor = 0.1 },
		AI = profile({
			SightRange = 45,
			FieldOfView = 115,
			HearingRange = 26,
			Aggression = 0.58,
			DeflectChance = 0.18,
			GuardChance = 0.35,
			ReactionTime = 0.3,
			PatrolRadius = 3,
			LeashRange = 60,
			ComboContinueChance = 0.5,
			HeavyChance = 0.25,
			ArtChance = 0.04,
			StrafeChance = 0.3,
		}),
		Essence = 40,
		BodyColor = { 134, 114, 88 },
	},
	-- Expansion M1-05 (GuardRoster, VowKeeper): the deserter quartermaster, still counting a toll for a garrison that
	-- marched away, holding the shoulder southwest of Climb_GuardPost_PassFoot (Overworld.Minibosses, StairDeserterPost).
	-- Two knots. Its lesson is deflect timing on a fast string: the Jian's four light cuts, chained without a gap
	-- (ComboContinueChance = 1, ThinkRate = 9, PostureGuard = 1, no heavy, no art). Every cut is deflectable, and a clean deflect
	-- breaks the chain into Blockstun and builds posture. It is plain AI tuning on an existing moveset, so AIService, the
	-- cues and every existing foe are untouched. The Jian stands in for its garrison sword until M1-07.
	-- Default guard reward (D7): 60 a kill, 400 once, flag DeserterQuartermaster.
	DeserterQuartermaster = {
		Id = "DeserterQuartermaster",
		Name = "Quartermaster Seln",
		Weapon = "Jian",
		Scale = 1.06,
		Knots = 2,
		Stats = { MaxHP = 340, MaxStamina = 145, PostureCapacity = 88, StrengthScale = 1.0, DexterityScale = 1.05, PoiseArmor = 0.25 },
		AI = profile({
			SightRange = 28,
			FieldOfView = 120,
			HearingRange = 12,
			Aggression = 0.78,
			DeflectChance = 0.22,
			GuardChance = 0.16,
			ReactionTime = 0.25,
			PatrolRadius = 3,
			LeashRange = 45,
			ComboContinueChance = 1,
			ThinkRate = 9,
			PostureGuard = 1,
			HeavyChance = 0,
			ArtChance = 0,
			StrafeChance = 0.18,
		}),
		Essence = 60,
		BodyColor = { 97, 104, 112 },
		Reward = { Flag = "DeserterQuartermaster", Essence = 400, ElixirCapacity = false, Banner = "THE QUARTERMASTER FALLS" },
	},
	-- The quartermaster's two pass hands (M1-05): common foes with one knot fighting with a short Dao.
	StairDeserter = {
		Id = "StairDeserter",
		Name = "Stair Deserter",
		Weapon = "Dao",
		Stats = { MaxHP = 110, MaxStamina = 95, PostureCapacity = 80, StrengthScale = 0.9, DexterityScale = 0.88, PoiseArmor = 0.1 },
		AI = profile({
			SightRange = 38,
			FieldOfView = 125,
			HearingRange = 20,
			Aggression = 0.52,
			DeflectChance = 0.12,
			GuardChance = 0.26,
			ReactionTime = 0.31,
			PatrolRadius = 3,
			LeashRange = 45,
			ComboContinueChance = 0.32,
			HeavyChance = 0.25,
			ArtChance = 0,
			StrafeChance = 0.26,
		}),
		Essence = 40,
		BodyColor = { 111, 110, 103 },
	},
	-- Opening training partner (batch 10, TutorialService): waits on the Monastery Gate landing,
	-- notices only someone who walks up to it, stays on the landing, strikes gently, uses its
	-- unblockable Sundering Qi Palm (the perilous lesson) and breaks posture readily. No Essence.
	SparringPhantom = {
		Id = "SparringPhantom",
		Name = "Sparring Phantom",
		Weapon = "Unarmed",
		Stats = { MaxHP = 140, MaxStamina = 90, PostureCapacity = 60, StrengthScale = 0.35, DexterityScale = 0.35, PoiseArmor = 0 },
		AI = profile({
			SightRange = 11,
			FieldOfView = 360,
			HearingRange = 6,
			Aggression = 0.45,
			DeflectChance = 0.05,
			GuardChance = 0.3,
			ReactionTime = 0.4,
			PatrolRadius = 3,
			LeashRange = 24,
			ComboContinueChance = 0.3,
			HeavyChance = 0.3,
			ArtChance = 0.35,
			StrafeChance = 0.2,
		}),
		Essence = 0,
		BodyColor = { 150, 168, 160 },
	},
} :: { [string]: MobDef }

local function patrol(x: number, z: number, radius: number): { Placement }
	return {
		at(x + radius, 3, z),
		at(x, 3, z + radius),
		at(x - radius, 3, z),
		at(x, 3, z - radius),
	}
end

-- `floor` (batches 17-21): the authored floor height the foe stands on (default the ground, 0).
local function spawn(id: string, mob: string, region: RegionId, x: number, z: number, yaw: number, radius: number, floor: number?): MobSpawn
	local y = 3 + (floor or 0)
	local points = patrol(x, z, radius)
	for _, point in points do
		point.Y = y
	end
	return { Id = id, Mob = mob, Region = region, Placement = at(x, y, z, yaw), Patrol = points }
end

World.Spawns = {
	spawn("DM_Sparring_Phantom", "SparringPhantom", "DesecratedMonastery", 15, -705, 200, 3),
	-- Courtyard (batch 10, #15): one monk waits alone inside the gatehouse for a readable duel; the
	-- pair guards the way south at the far end, beyond its sight (55) from that duel, as a group.
	spawn("DM_Monk_Courtyard_A", "CorruptWanderingMonk", "DesecratedMonastery", 0, -786, 180, 6),
	spawn("DM_Monk_Courtyard_B", "CorruptWanderingMonk", "DesecratedMonastery", -14, -852, 180, 5),
	spawn("DM_Monk_Courtyard_C", "CorruptWanderingMonk", "DesecratedMonastery", 14, -852, 180, 5),
	spawn("DM_Monk_Hall_A", "CorruptWanderingMonk", "DesecratedMonastery", -70, -900, 90, 8),
	spawn("DM_Monk_Hall_B", "CorruptWanderingMonk", "DesecratedMonastery", 78, -920, 270, 8),
	spawn("DM_Swordsman_Bridge", "CursedSwordsman", "DesecratedMonastery", 0, -960, 180, 6),
	spawn("DM_Monk_Cloister", "CorruptWanderingMonk", "DesecratedMonastery", 40, -1060, 180, 10),
	spawn("DM_Swordsman_Cloister", "CursedSwordsman", "DesecratedMonastery", 90, -1080, 220, 8),
	-- Optional miniboss (stable id): the clearing by the toppled pagoda in the grave field.
	spawn("DM_Warden_Graves", "HollowBellWarden", "DesecratedMonastery", -90, -1024, 90, 4),
	-- Batches 17-21: stable ids, now placed on the authored routes (two Bamboo swordsmen stood
	-- inside Baize's arena); each fights only inside its layout zone (CampaignZones).
	spawn("BP_Swordsman_Trail_A", "CursedSwordsman", "BambooPass", 6, -1212, 180, 6),
	spawn("BP_Monk_Trail", "CorruptWanderingMonk", "BambooPass", 0, -1272, 180, 8, 12),
	-- Route batch: the Foundry wing. Yard pair apart so each can be drawn alone; the hall and the walk one apiece; the kiln guards its cache.
	spawn("BP_Monk_Yard", "CorruptWanderingMonk", "BambooPass", -72, -1185, 90, 6),
	spawn("BP_Swordsman_Yard", "CursedSwordsman", "BambooPass", -112, -1188, 90, 5),
	spawn("BP_Swordsman_Hall", "CursedSwordsman", "BambooPass", -97, -1241, 0, 5, 6),
	spawn("BP_Monk_Walk", "CorruptWanderingMonk", "BambooPass", -92, -1272, 90, 4, 20),
	-- Backs to the stair: one tends the kiln's mouth, one watches the cliff, so a careful player can draw them one at a time (they used to look straight at the stair foot together).
	spawn("BP_Swordsman_Kiln", "CursedSwordsman", "BambooPass", -150, -1325, 0, 3, 10),
	spawn("BP_Monk_Kiln", "CorruptWanderingMonk", "BambooPass", -184, -1322, 90, 3, 10),
	spawn("BP_Swordsman_Grove_A", "CursedSwordsman", "BambooPass", 124, -1310, 180, 6, 18),
	spawn("BP_Swordsman_Grove_B", "CursedSwordsman", "BambooPass", 124, -1372, 180, 6, 18),
	spawn("BP_Monk_Ridge", "CorruptWanderingMonk", "BambooPass", 0, -1632, 180, 8),
	spawn("AC_Swordsman_Gate_A", "CursedSwordsman", "AshColosseum", -18, -1790, 180, 6),
	spawn("AC_Swordsman_Gate_B", "CursedSwordsman", "AshColosseum", 20, -1846, 180, 6),
	spawn("SD_Swordsman_Nave", "CursedSwordsman", "SanctuaryDepths", 492, 1004, 90, 6),
	spawn("SD_Monk_Ossuary", "CorruptWanderingMonk", "SanctuaryDepths", 382, 932, 180, 6),
	spawn("CP_Monk_Gallery", "CorruptWanderingMonk", "CelestialPagoda", -88, -2200, 270, 6, -6),
	spawn("CP_Swordsman_Rafter", "CursedSwordsman", "CelestialPagoda", 0, -2228, 90, 4, -6),
	spawn("SC_Monk_Bridge", "CorruptWanderingMonk", "SkyCitadel", 0, -2604, 180, 3, -20),
	spawn("SC_Swordsman_Gate", "CursedSwordsman", "SkyCitadel", 0, -2645, 180, 4, -10),
} :: { MobSpawn }

World.Bosses = {
	GrandmasterShen = {
		Id = "GrandmasterShen",
		Name = "Anselm",
		Title = "The Fallen Abbot",
		Region = "AshColosseum",
		Arena = { Center = v(0, 20, -1960), Size = v(120, 60, 130) },
		Spawn = at(0, 3, -1995, 180),
		FogGate = "Gate_AshColosseum",
		Essence = 4000,
		BodyColor = { 210, 196, 168 },
		Phases = {
			{
				Index = 1,
				Name = "Chained Vow",
				Weapon = "Guandao", -- the supplied sculpt carries the guandao in both forms (BossArmaments)
				MixUp = { Jitter = 0.35, Feint = 0.2, Flourish = 0.14 },
				HPFraction = nil,
				OnDeathblow = false,
				Stats = {
					MaxHP = 900,
					MaxStamina = 220,
					PostureCapacity = 240,
					StrengthScale = 1.4,
					DexterityScale = 1.6,
					PoiseArmor = 0.3,
					ReachBonus = 0,
				},
				AI = profile({
					SightRange = 200,
					FieldOfView = 360,
					HearingRange = 200,
					AlertTime = 0.2,
					Aggression = 0.75,
					DeflectChance = 0.75,
					GuardChance = 0.6,
					ReactionTime = 0.16,
					TimingJitter = 0.02,
					PatrolRadius = 0,
					LeashRange = 1000,
					ComboContinueChance = 0.85,
					HeavyChance = 0.2,
					ArtChance = 0.12,
					StrafeChance = 0.5,
					RetreatStamina = 40,
					PostureGuard = 0.7,
					ThinkRate = 15,
				}),
				Transition = nil,
				Special = nil,
			},
			{
				Index = 2,
				MixUp = { Jitter = 0.45, Feint = 0.28, Flourish = 0.08 },
				Name = "The Sundered Host",
				Weapon = "Guandao",
				HPFraction = 0.5,
				OnDeathblow = true,
				Stats = {
					PostureCapacity = 280,
					StrengthScale = 1.8,
					DexterityScale = 1.7,
					PoiseArmor = 0.65,
					ReachBonus = 0, -- the same visible glaive as phase 1; his scale (BossRoster) already meets the blade's reach
				},
				AI = profile({
					SightRange = 200,
					FieldOfView = 360,
					HearingRange = 200,
					AlertTime = 0.1,
					Aggression = 0.9,
					DeflectChance = 0.35,
					GuardChance = 0.25,
					ReactionTime = 0.2,
					TimingJitter = 0.03,
					PatrolRadius = 0,
					LeashRange = 1000,
					ComboContinueChance = 0.9,
					HeavyChance = 0.3,
					ArtChance = 0.25,
					StrafeChance = 0.25,
					RetreatStamina = 25,
					PostureGuard = 0.9,
					ThinkRate = 15,
				}),
				Transition = {
					Duration = 2.4,
					Reveal = 0.9, -- seconds in: the phase 2 body replaces phase 1 at the shared handoff pose (shen_clips.py)
					Shockwave = { Windup = 1.6, Radius = 22, Damage = 28, Posture = 45, Unblockable = true },
					BodyColor = { 120, 22, 24 },
				},
				Special = {
					IntervalMin = 12,
					IntervalMax = 18,
					Shockwave = { Windup = 0.9, Radius = 16, Damage = 22, Posture = 38, Unblockable = true },
				},
			},
		},
	},
} :: { [string]: BossDef }

World.FogGates = {
	Gate_AshColosseum = {
		Id = "Gate_AshColosseum",
		Boss = "GrandmasterShen",
		Placement = at(0, 10, -1893, 0),
		Size = v(26, 20, 1.5),
		Trigger = { Center = v(0, 10, -1905), Size = v(30, 20, 14) },
		Inside = at(0, 3, -1910, 180),
		Outside = at(0, 3, -1880, 0),
	},
} :: { [string]: FogGate }
-- Courts' gates (Overworld.Courts, expansion M4-01): registered apart from the fog gates, filled by Overworld.apply.
World.CourtGates = {} :: { [string]: FogGate }

Roster.apply(World, profile)
local Armaments: any
if hasScript then Armaments = require(script.Parent.BossArmaments) else Armaments = require("./BossArmaments") end
Armaments.apply(World)
-- Replacement overworld: inert until Overworld.Active is set (ticket 08 cutover).
local Overworld: any
if hasScript then Overworld = require(script.Parent.Overworld) else Overworld = require("./Overworld") end
if Overworld.Active then
	Overworld.apply(World)
	-- The Hollow-Bell Warden and the training Sparring Phantom keep their spawn ids and mobs (so the reward
	-- flag stays claimed and the tutorial finds its home) on the new ground.
	for _, moved in { Overworld.Minibosses.HollowBellWarden, Overworld.Training } do
		for index, entry in World.Spawns do
			if entry.Id == moved.Spawn then
				local at = moved.Placement -- placement Y is heightAt; the voxel surface is 2 above it and a root stands 3 above the floor
				World.Spawns[index] = spawn(entry.Id, entry.Mob, moved.Region, at.X, at.Z, at.Yaw, moved.Radius, at.Y + 2)
			end
		end
	end
	-- Guards built after the cutover (expansion M1-03 on): a new spawn for each Overworld.Minibosses row that has
	-- no old spawn to move, and one for each of its Crew. Same floor convention.
	local guardIds: { string } = {}
	for id in Overworld.Minibosses do
		if id ~= "HollowBellWarden" then
			table.insert(guardIds, id)
		end
	end
	table.sort(guardIds)
	for _, id in guardIds do
		local guard = Overworld.Minibosses[id]
		local p = guard.Placement
		table.insert(World.Spawns, spawn(guard.Spawn, id, guard.Region, p.X, p.Z, p.Yaw, guard.Radius, p.Y + 2))
		for _, crew in guard.Crew or {} do
			local c = crew.Placement
			table.insert(World.Spawns, spawn(crew.Spawn, crew.Mob, guard.Region, c.X, c.Z, c.Yaw, crew.Radius, c.Y + 2))
		end
	end
	-- Ordinary encounters (ticket 09): the existing archetypes on the authored fighting ground, same floor convention.
	for _, spot in Overworld.EncounterSpots do
		local p = spot.Placement
		table.insert(World.Spawns, spawn(spot.Spawn, spot.Mob, spot.Region, p.X, p.Z, p.Yaw, spot.Radius, p.Y + 2))
	end
	-- Old-corridor mobs go with their regions; the colosseum's old gate guards fall outside the domain box.
	local kept: { MobSpawn } = {}
	for _, entry in World.Spawns do
		local region = World.Regions[entry.Region]
		local p = entry.Placement
		local c, size = if region then region.Bounds.Center else nil, if region then region.Bounds.Size else nil
		if c and size and math.abs(p.X - c.X) <= size.X * 0.5 and math.abs(p.Y - c.Y) <= size.Y * 0.5 and math.abs(p.Z - c.Z) <= size.Z * 0.5 then
			table.insert(kept, entry)
		end
	end
	World.Spawns = kept
end

-------------------------------------------------------------------------------------------------
-- Queries
-------------------------------------------------------------------------------------------------

function World.contains(bounds: Bounds, x: number, y: number, z: number): boolean
	local c, s = bounds.Center, bounds.Size
	return math.abs(x - c.X) <= s.X * 0.5 and math.abs(y - c.Y) <= s.Y * 0.5 and math.abs(z - c.Z) <= s.Z * 0.5
		and (not bounds.Radius or (x - c.X) ^ 2 + (z - c.Z) ^ 2 <= bounds.Radius ^ 2)
end

World.awayAt = Overworld.awayAt :: any -- the far court whose place holds a point (nil with AsuraFarArenas off)
function World.regionAt(x: number, y: number, z: number): RegionId?
	local away = Overworld.awayAt and Overworld.awayAt(x, y, z) -- a far arena belongs to its court's region
	if away then return away.Region end
	for _, id in World.RegionOrder do
		if World.contains(World.Regions[id].Bounds, x, y, z) then
			return id
		end
	end
	return nil
end

function World.startingAltar(): Altar
	for _, altar in World.Altars do
		if altar.Starting then
			return altar
		end
	end
	error("World manifest has no starting altar")
end

function World.spawnsIn(region: RegionId): { MobSpawn }
	local result: { MobSpawn } = {}
	for _, entry in World.Spawns do
		if entry.Region == region then
			table.insert(result, entry)
		end
	end
	return result
end

-- Spawn rows made while the server runs (expansion M2-06's robber crews). They live apart from the frozen World.Spawns,
-- so neither the boot spawn nor a rest's RespawnRegion ever raises them; only their owner does, through AI.SpawnMob.
World.DynamicSpawns = {} :: { [string]: MobSpawn }

function World.registerSpawn(entry: MobSpawn)
	assert(World.Mobs[entry.Mob], "registerSpawn: unknown mob " .. tostring(entry.Mob))
	assert(World.DynamicSpawns[entry.Id] == nil and World.spawnById(entry.Id) == nil, "registerSpawn: duplicate spawn id " .. entry.Id)
	World.DynamicSpawns[entry.Id] = entry
end

function World.unregisterSpawn(id: string)
	World.DynamicSpawns[id] = nil
end

function World.spawnById(id: string): MobSpawn?
	for _, entry in World.Spawns do
		if entry.Id == id then
			return entry
		end
	end
	return World.DynamicSpawns[id]
end

-- Phase that should be active at an HP fraction and deathblow count (monotonic: never regresses).
function World.phaseFor(boss: BossDef, current: number, hpFraction: number, deathblows: number): number
	local phase = current
	for index = current + 1, #boss.Phases do
		local candidate = boss.Phases[index]
		local byHealth = candidate.HPFraction ~= nil and hpFraction <= candidate.HPFraction
		local byDeathblow = candidate.OnDeathblow and deathblows > 0
		if byHealth or byDeathblow then
			phase = index
		else
			break
		end
	end
	return phase
end

-------------------------------------------------------------------------------------------------
-- Manifest validation (runs at load on every peer)
-------------------------------------------------------------------------------------------------

local WEAPONS = { Unarmed = true, Jian = true, Dao = true, Guandao = true, Catalyst = true, PrayerOfTheDefiled=true, CalamityBoneCleaver=true, HeavenPiercingGuandao=true }

local function inside(bounds: Bounds, p: Placement | Vec3): boolean
	return World.contains(bounds, p.X, p.Y, p.Z)
end

local function validateProfile(ai: AIProfile, label: string)
	for _, key in { "Aggression", "DeflectChance", "GuardChance", "ComboContinueChance", "HeavyChance", "ArtChance", "StrafeChance", "PostureGuard" } do
		local value = (ai :: any)[key]
		assert(type(value) == "number" and value >= 0 and value <= 1, label .. " " .. key .. " must be 0..1")
	end
	assert(ai.FieldOfView > 0 and ai.FieldOfView <= 360, label .. " FieldOfView")
	assert(ai.ReactionTime >= 0.1, label .. " ReactionTime below human-fair floor")
	assert(ai.ThinkRate >= 1 and ai.ThinkRate <= 30, label .. " ThinkRate")
end

do
	for id, region in World.Regions do
		assert(region.Id == id, "Region id mismatch " .. id)
		assert(table.find(World.RegionOrder, id) ~= nil, "Region missing from order " .. id)
	end
	local starting = 0
	for id, altar in World.Altars do
		assert(altar.Id == id, "Altar id mismatch " .. id)
		local region = World.Regions[altar.Region]
		assert(region ~= nil, "Altar region missing " .. id)
		assert(inside(region.Bounds, altar.Placement) and inside(region.Bounds, altar.Spawn), "Altar outside region " .. id)
		if altar.Starting then
			starting += 1
		end
	end
	assert(starting == 1, "Exactly one starting altar required")
	for id, mob in World.Mobs do
		assert(mob.Id == id and WEAPONS[mob.Weapon], "Invalid mob " .. id)
		-- Only the training partner gives nothing; every hostile mob must pay out.
		assert(mob.Essence > 0 or id == "SparringPhantom", "Mob essence " .. id)
		validateProfile(mob.AI, id)
		local sig = mob.Signature
		if sig then
			assert(sig.Range > 0 and sig.IntervalMin > 0 and sig.IntervalMax >= sig.IntervalMin, "Mob signature " .. id)
			assert(sig.Shockwave.Windup >= 0.65 and sig.Shockwave.Radius > 0, "Mob signature shockwave " .. id)
		end
		for _, each in mob.Signatures or {} do
			assert(mob.Signature == nil, "Mob has both Signature and Signatures " .. id)
			assert(each.Range > (each.MinRange or 0) and each.IntervalMin > 0 and each.IntervalMax >= each.IntervalMin, "Mob signature " .. id)
			local wave = each.Shockwave
			assert(wave.Windup >= 0.65 and wave.Radius > 0 and (wave.Reach == nil or wave.Reach > 0)
				and (wave.HalfWidth == nil or wave.HalfWidth > 0), "Mob signature shockwave " .. id)
		end
		assert(mob.Scale == nil or (mob.Scale >= 0.8 and mob.Scale <= 1.6), "Mob scale " .. id)
		if mob.Reward then
			assert(mob.Reward.Flag == id and mob.Reward.Essence >= 0, "Mob reward " .. id)
		end
	end
	local seen: { [string]: boolean } = {}
	for _, entry in World.Spawns do
		assert(not seen[entry.Id], "Duplicate spawn " .. entry.Id)
		seen[entry.Id] = true
		assert(World.Mobs[entry.Mob] ~= nil, "Spawn references unknown mob " .. entry.Id)
		local region = World.Regions[entry.Region]
		assert(region and inside(region.Bounds, entry.Placement), "Spawn outside region " .. entry.Id)
		for _, point in entry.Patrol do
			assert(inside(region.Bounds, point), "Patrol point outside region " .. entry.Id)
		end
	end
	for id, boss in World.Bosses do
		assert(boss.Id == id, "Boss id mismatch " .. id)
		local region = World.Regions[boss.Region]
		local far = World.CourtGates[boss.FogGate]
		assert(region and (inside(region.Bounds, boss.Arena.Center) or (far and far.Away)), "Boss arena outside region " .. id)
		assert(inside(boss.Arena, boss.Spawn), "Boss spawn outside arena " .. id)
		local gate = World.FogGates[boss.FogGate] or World.CourtGates[boss.FogGate]
		assert(boss.Inactive or (gate and gate.Boss == id), "Boss fog gate mismatch " .. id)
		assert(#boss.Phases >= 1 and boss.Phases[1].Stats.MaxHP ~= nil, "Boss opening phase needs MaxHP " .. id)
		for index, phase in boss.Phases do
			for _, attack in phase.Attacks or {} do
				assert(attack.Windup >= 0.65 and attack.Radius > 0 and attack.Damage >= 0, "Invalid boss attack " .. attack.Id)
			end
			assert(phase.Index == index and WEAPONS[phase.Weapon], "Boss phase order " .. id)
			validateProfile(phase.AI, id .. ".Phase" .. index)
			if index > 1 then
				assert(phase.HPFraction ~= nil or phase.OnDeathblow, "Later phase needs a trigger " .. id)
			end
		end
	end
	local gates = table.clone(World.FogGates)
	for id, gate in World.CourtGates do
		assert(gates[id] == nil and gate.Court == true, "Court gate is also a fog gate " .. id)
		assert(World.Bosses[gate.Boss] ~= nil and not World.Bosses[gate.Boss].Inactive and World.Bosses[gate.Boss].FogGate == id,
			"Court gate's boss is not live " .. id)
		gates[id] = gate
	end
	for id, gate in gates do
		assert(gate.Id == id and World.Bosses[gate.Boss] ~= nil, "Fog gate boss missing " .. id)
		local arena = World.Bosses[gate.Boss].Arena
		assert(inside(arena, gate.Trigger.Center) and inside(arena, gate.Inside), "Fog gate trigger/inside must lie in the arena " .. id)
		assert(not inside(arena, gate.Outside), "Fog gate outside point must lie outside the arena " .. id)
	end
end

local function deepFreeze(value: any)
	if type(value) ~= "table" or table.isfrozen(value) then
		return
	end
	for _, child in value do
		deepFreeze(child)
	end
	table.freeze(value)
end
do
	local layout = World.Sanctuary
	assert(World.Altars[layout.PortalDestination] ~= nil, "Sanctuary portal destination missing")
	local region = World.Regions.Sanctuary
	for _, point in { layout.Origin, layout.Loggia, layout.Promenade } do
		assert(inside(region.Bounds, point), "Sanctuary layout point outside its region")
	end
	assert(layout.StairSteps >= 1 and layout.StairRise > 0 and layout.StairRun > 0 and layout.StairWidth > 0, "Invalid staircase")
end

deepFreeze(World.Sanctuary)
deepFreeze(World.Regions)
deepFreeze(World.RegionOrder)
deepFreeze(World.Altars)
deepFreeze(World.Mobs)
deepFreeze(World.Spawns)
deepFreeze(World.Bosses)
-- Every live boss's FogGate id resolves through World.FogGates, a court's included (its lookups and the boss checks stay
-- one path), while iterating World.FogGates still yields only the fog gates: Shen's lake stays the one fog gate.
setmetatable(World.FogGates, { __index = World.CourtGates })
deepFreeze(World.FogGates)
deepFreeze(World.CourtGates)

return table.freeze(World)
