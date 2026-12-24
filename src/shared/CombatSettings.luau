--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/CombatSettings
-- Asura's Path combat tuning. Durations and rates here are real-time values; frame data in
-- WeaponSchema is authored at baseline and scaled through Simulation/Tempo.

export type InjuryTier = "None" | "Impaired" | "Injured" | "Severe"
export type InjuryRegion = "Head" | "Torso" | "LeftArm" | "RightArm" | "LeftLeg" | "RightLeg"
export type InjuryGroup = "Head" | "Torso" | "Arm" | "Leg"
export type Range = { Min: number, Max: number }
export type Thresholds = { Impaired: number, Injured: number, Severe: number }

local function freeze(value: any)
	if type(value) ~= "table" or table.isfrozen(value) then
		return
	end
	for _, child in value do
		freeze(child)
	end
	table.freeze(value)
end

local Settings = {
	SchemaVersion = 2,

	Tempo = {
		Scalar = 1.4,
		TickRate = 60,
		TickSeconds = 1 / 60,
		Telegraph = {
			HeavyMinSeconds = 0.210,
			LightTargetSeconds = 0.085,
		},
	},

	Health = {
		MaxHP = 100,
		Layers = { "ActiveHP", "RecoverableHP", "PermanentDeficit" },
		-- Fraction of each hit's damage that becomes RecoverableHP debt rather than a clean loss.
		RecoverableFraction = {
			Chip = 1.0,
			Light = 0.6,
			Heavy = 0.35,
			RunningAttack = 0.4,
			WeaponArt = 0.25,
			Bleed = 0.0,
			Deathblow = 0.0,
		},
		-- Fraction of each hit's damage that permanently lowers effective max HP until a shrine rest.
		PermanentFraction = {
			Chip = 0.0,
			Light = 0.0,
			Heavy = 0.08,
			RunningAttack = 0.05,
			WeaponArt = 0.12,
			Bleed = 0.5,
			Deathblow = 0.25,
		},
		MaxPermanentDeficit = 60,
		MinEffectiveMaxHP = 40,
		Rally = {
			Window = 3.0,
			ReturnRatio = 0.85,
			DecayDelay = 3.0,
			DecayRate = 8.0,
			DeflectBonus = 4.0,
		},
		Shrine = {
			RestoresActiveHP = true,
			ClearsRecoverableHP = true,
			ClearsPermanentDeficit = true,
			ClearsInjuries = true,
			RestDuration = 1.6,
		},
	},

	Bleed = {
		Max = 100,
		DecayRate = 6.0,
		DecayDelay = 1.5,
		-- Buildup per hit = BaseDamage * move.Bleed * weapon.BleedMultiplier * BuildupScale.
		BuildupScale = 3.0,
		ProcDamageFraction = 0.15,
		ResetOnProc = true,
	},

	Posture = {
		MaxPosture = 100,
		DecayRate = 14.0,
		GuardingDecayMultiplier = 0.35,
		DecayDelay = 0.9,
		LowHealthDecayScale = { AtFullHP = 1.0, AtZeroHP = 0.35 },
		DeflectWindow = 0.10,
		DeflectWindowMin = 0.060,
		DeflectRecovery = 0.20,
		-- Presses closer together than this chain. At 0.30 a blind rhythm of three presses a second sat just
		-- outside it: every press opened a full window, 37% of contacts were deflected and 5% got through, which
		-- beat holding the guard. At 0.40 that rhythm deflects nothing and lets a quarter through, and the best
		-- blind rhythm left (one press every 0.4 s) trades its 29% of deflects for a quarter of contacts taken.
		DeflectSpamLockout = 0.40,
		DeflectSpamDecay = 0.45,
		DeflectReflectScale = 0.6,
		DeflectMinimumReflect = 8,
		-- What a heavy thrown into a reaching hand (FoeTactics) costs its thrower at least: near half a new player's posture.
		TurnedHeavyReflect = 45,
		DeflectChainFloor = 0.030,
		-- Rapid presses past this chain open no deflect window at all: the press only guards. Tapping Guard is
		-- then never better than holding it. A pause longer than DeflectSpamLockout, or a success, clears the chain.
		DeflectChainMax = 2,
		PerilousDeflectChainMax = 1, -- a perilous strike needs the first press or one quick correction; a third rapid press never deflects it
		DeflectSelfScale = 0.35,
		BlockScale = 1.0,
		BlockDamageScale = 0.0,
		UnblockableBlockScale = 1.6,
		StanceBreakThreshold = 100,
		StanceBreakResetValue = 0,
		HitScale = 0.5,
	},

	Stamina = {
		Max = 100,
		RegenRate = 32.0,
		RegenDelay = 0.45,
		GuardRegenMultiplier = 0.5,
		BrokenRegenMultiplier = 1.5,
		BreakThreshold = 0,
		RecoverToFraction = 0.6,
		SprintCostPerSecond = 9.0,
		SprintMinimum = 5.0,
		Costs = {
			Light = 3.5,
			Heavy = 9.0,
			Roll = 6.0,
			Dash = 6.0,
			RunningAttack = 6.0,
			WeaponArt = 12.0,
			DeflectSuccess = 0.0,
			DeflectMiss = 12.0,
			Block = 12.0,
			Feint = 4.0,
			Heal = 0.0,
		},
		LightRange = { Min = 3.0, Max = 4.0 },
		HeavyRange = { Min = 8.0, Max = 10.0 },
	},

	Qi = {
		Max = 100,
		Initial = 100,
		GainOnHit = 8,
		GainOnDeflect = 15,
		GainOnDeathblow = 25,
		DecayRate = 0,
		PassiveRegen = 2,
		ClearOnShrine = false,
	},

	Stun = {
		StaminaBroken = 1.4,
		GuardBroken = 1.4,
		StanceBroken = 2.5,
		HitstunLight = 0.28,
		HitstunHeavy = 0.48,
		-- Combat recovery Stage 2 (TIMING_CONTRACT §5.5): this far into a light hitstun the defender may deflect
		-- or raise a guard, but not attack, dodge or heal until the hitstun ends. A light string stays safe from
		-- counter-attacks yet every link can be answered defensively by anticipation. Heavy hitstun is unchanged.
		LightDefendCancel = 0.10,
		Blockstun = 0.18,
		DeflectRecoil = 0.32,
		DeathblowAttacker = 1.1,
		DeathblowVictim = 1.6,
	},

	Deathblow = {
		DamageFraction = 0.6,
		MinimumDamage = 30,
		Range = 5.0,
		FacingDot = 0.2,
		InvulnerableToOthers = true,
		ClearsPosture = true,
	},

	Counter = {
		HitMultiplier = 1.25,
		PostureMultiplier = 1.25,
	},

	-- THE SWITCH for the player's rhythm: each light lands one beat after the last, an unlocked guard turns to face a foe, and
	-- a heavy shoves the foe it strikes. Players only. In Studio `/monk flow` turns it on for one fight.
	Flow = {
		Enabled = false,
		Beat = { Light = 0.20, Medium = 0.25, Heavy = 0.45, Colossal = 0.45, Unarmed = 0.20 }, -- s from one contact to the next, by WeightClass, or by the weapon's own Id
		LightWait = 0.25, -- s an early light waits, so a steady hand still finds a slow weapon's beat (every other press: Input.BufferWindow)
		Shove = 2, -- studs
	},

	Feint = {
		-- Seconds after Startup begins during which a Heavy or Weapon Art may be feinted.
		Window = 0.15,
		Kinds = { Heavy = true, WeaponArt = true },
	},

	-- Rapid Roll/Dash spam shortens distance and i-frames; a landed strike or a quiet gap resets it.
	Backdash = {
		SpamWindow = 1.2,
		DecayPerUse = 0.18,
		MinDistanceScale = 0.45,
		IFrameDecayPerUse = 0.25,
		MinIFrameScale = 0.0,
		CancelFraction = 0.6,
		-- A dodge whose i-frames absorb a committed attack (anything but a light: heavy, running attack, weapon
		-- art, perilous strike, area pulse, boss attack) is paid once: its stamina back, the spam decay cleared
		-- and a little Qi. The attacker is also open to a counter-hit from the dodger until that move ends.
		-- An area or boss contact counts only if it carries damage and posture (a burn tick does not), and one
		-- source pays the same dodger at most once every SourceGap seconds (a lingering hazard ticks faster).
		CleanEvade = { StaminaRefund = 6.0, Qi = 5, SourceGap = 1.0 },
	},

	Elixir = {
		HealFraction = 0.4,
		DrinkDuration = 0.9,
		BaseCharges = 3,
		MaxCharges = 8,
	},

	-- Attribute-derived poise: armor >= LightThreshold shrugs off light hitstun, >= HeavyThreshold every hit.
	Poise = {
		LightThreshold = 0.5,
		HeavyThreshold = 0.9,
		PostureReduction = 0.5,
	},

	Respawn = {
		PlayerDelay = 3.5,
		EnemyCorpseTime = 4.0,
		DuelResetDelay = 3.0,
	},

	Enemy = {
		ThinkRate = 10,
		AggroRange = 60,
		LeashRange = 140,
		ReactionTime = 0.22,
		DeflectChance = 0.45,
		HeavyChance = 0.2,
		ArtChance = 0.1,
		Aggression = 0.65,
		ComboContinueChance = 0.7,
		TimingJitter = 0.035,
	},

	Movement = {
		SlideBoost = 1.4,
		SlideFriction = 14,
		SlideMaxSpeed = 95,
		SlideMinSpeed = 8,
		SlideHipDrop = 0.6,
		SlideGroundGrace = 0.16,
		BulletSpeed = 75,
		DoubleJumpUp = 50,
		DoubleJumpForward = 25,
		GlideFallSpeed = 6,
		GlideDuration = 3.5,
		GlideSteering = 4,
		WalkSpeed = 16 * 1.4,
		SprintSpeed = 24 * 1.4,
		DashDistance = 14,
		DashDuration = 0.22,
		RollDistance = 11,
		RollDuration = 0.36,
		RollInvulnerable = { Start = 0.04, Finish = 0.24 },
		DashInvulnerable = { Start = 0.0, Finish = 0.10 },
	},

	-- One facing rule for players, enemies, bosses and grounded duels (StrikeGeometry, post-F26 step 2).
	-- Seconds are already at the 1.4x tempo; frame data is unchanged.
	Tracking = {
		-- Degrees per second an attacker may turn while winding up or recovering.
		StartupTurnRate = 240,
		-- Tracking stops this long before the first active frame, so a late sidestep makes it whiff.
		CommitLeadSeconds = 9 / 60,
		-- AI aims where its target will be this far ahead (steady circling is read, reversals are not).
		AimLeadSeconds = 0.1,
		-- Locked on, a strike still goes at another foe when the move input points within FlankCone degrees
		-- of it and it stands within FlankReach studs. Circling or backing off the target redirects nothing.
		FlankCone = 40,
		FlankReach = 13,
		-- Degrees a player's combo follow-up may turn from the last swing: LinkTurnLight for a weightless
		-- weapon, less LinkTurnPerWeight per point of weapon weight, never under LinkTurnMin. Light weapons
		-- carry a string from foe to foe; heavy ones hold their line. Enemies keep the shared turn rate.
		LinkTurnLight = 90,
		LinkTurnPerWeight = 15,
		LinkTurnMin = 30,
		-- Settle (8 Dec 2026, Studio item 19b): a swing with no windup turn keeps the line of its press, and a body
		-- still carried by a dash leaves that line behind (a light missed a foe 6.6 studs away, inside its 8.0 reach).
		-- The press notes the foe it is pointed at: the nearest in angle within SettleCone degrees of the line and no
		-- further than the move's reach plus SettleCarry studs (a dash covers 6.4 in a light's 0.10 s windup). At the
		-- first active frame the line turns by the angle the body's own travel moved that spot through, at most
		-- SettleMaxTurn degrees. The spot is where the foe stood at the press: a foe that left it is not followed.
		-- Only a swing pressed during a dash or within SettleAfterDash seconds of its end settles (the body brakes and
		-- its position reaches the server a little late); two fighters strafing or walking together keep the pressed line.
		SettleCone = 20,
		SettleCarry = 6.5,
		SettleMaxTurn = 60,
		SettleAfterDash = 9 / 60,
		-- Airborne: one light attack and one dodge per airtime; heavier moves wait for the ground.
		AerialAttacks = 1,
		AirDodges = 1,
		LandingRecoverySeconds = 10 / 60,
		-- Feet this far above the floor count as airborne (a step or slope edge does not).
		AirborneClearance = 1.2,
	},

	Input = {
		-- Queue lifetime counted from server receipt (combat recovery Stage 2, TIMING_CONTRACT §3). It was counted
		-- from the rewound press time, so a press that arrived >= 100 ms after it was made expired unexecuted.
		BufferWindow = 0.10,
		-- Absolute execute-by limit from the accepted press time: rewind cap (0.15) + queue lifetime (0.10).
		ExecuteBy = 0.25,
		BufferCapacity = 16,
		DuplicateWindow = 0.033,
		Priority = {
			Deflect = 100,
			Roll = 85,
			Dash = 80,
			WeaponArt = 70,
			Heavy = 60,
			RunningAttack = 55,
			Light = 40,
			Block = 30,
			Heal = 20,
			Equip = 10,
		},
	},

	Injury = {
		Tiers = { "None", "Impaired", "Injured", "Severe" } :: { InjuryTier },
		TierIndex = { None = 0, Impaired = 1, Injured = 2, Severe = 3 } :: { [InjuryTier]: number },
		Regions = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" } :: { InjuryRegion },
		Group = {
			Head = "Head",
			Torso = "Torso",
			LeftArm = "Arm",
			RightArm = "Arm",
			LeftLeg = "Leg",
			RightLeg = "Leg",
		} :: { [InjuryRegion]: InjuryGroup },
		-- Accumulated trauma coefficient (0..1) at which each tier begins.
		Thresholds = {
			Head = { Impaired = 0.20, Injured = 0.45, Severe = 0.75 },
			Torso = { Impaired = 0.30, Injured = 0.60, Severe = 0.90 },
			Arm = { Impaired = 0.25, Injured = 0.55, Severe = 0.85 },
			Leg = { Impaired = 0.25, Injured = 0.55, Severe = 0.85 },
		} :: { [InjuryGroup]: Thresholds },
		RecoveryPerSecond = {
			Head = 0.010,
			Torso = 0.008,
			Arm = 0.008,
			Leg = 0.008,
		} :: { [InjuryGroup]: number },
		RecoveryDelay = 6.0,
		-- Once a region reaches this tier, natural recovery stops at its threshold; only a shrine clears it.
		PersistentTier = "Injured" :: InjuryTier,
		BluntHeadConcussionScale = 1.5,
		-- Penalty ranges: Impaired uses Min, Severe uses Max, Injured interpolates the midpoint.
		Penalties = {
			Arm = {
				StaminaCostIncrease = { Min = 0.30, Max = 0.50 },
				DamageReduction = { Min = 0.20, Max = 0.35 },
			},
			Leg = {
				SpeedReduction = { Min = 0.15, Max = 0.30 },
				DashDistanceReduction = { Min = 0.15, Max = 0.30 },
			},
			Head = {
				DeflectWindowReduction = { Min = 0.10, Max = 0.30 },
				PostureDecayReduction = { Min = 0.15, Max = 0.45 },
				VisionBlur = { Min = 0.20, Max = 0.75 },
				EyeVignette = { Min = 0.15, Max = 0.60 },
			},
			Torso = {
				StaminaRegenReduction = { Min = 0.10, Max = 0.30 },
				MaxPostureReduction = { Min = 0.05, Max = 0.15 },
			},
		},
	},
	Colosseum = {
		-- Studio sessions open the ranked queue without the release gate or a Workspace override.
		-- Studio runs on mock persistence (Config.Backend.StudioLiveData = false), so test duels
		-- never touch live ratings. Live servers still require Config.Features.Matchmaking and
		-- Config.Release.RankedIntegrationPassed. Set Workspace attribute AsuraColosseumQA = false
		-- in Studio to rehearse the sealed-league path.
		RankedInDevelopment = true,
	},
}

freeze(Settings)
return Settings
