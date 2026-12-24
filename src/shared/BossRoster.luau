--!strict
-- Appends the campaign without a circular dependency on WorldDefinitions.
local hasScript = pcall(function() return script.Parent end)
local Attacks: any
local EncounterRules
if hasScript then
	Attacks = require(script.Parent.BossAttackCatalog)
	EncounterRules = require(script.Parent.BossEncounterRules)
else
	Attacks = require("./BossAttackCatalog")
	EncounterRules = require("./BossEncounterRules")
end
local Roster = {}
local function vec(x: number, y: number, z: number): any return { X = x, Y = y, Z = z } end
local function at(x: number, z: number): any return { X = x, Y = 3, Z = z, Yaw = 180 } end
function Roster.apply(world: any, profile: ({ [string]: number }) -> any)
	-- Bounds (centre z, depth) and the incense altar's authored pocket {placement, spawn yaw, exit}
	-- per region (batches 19-21: SunkenCryptLayout, CelestialPagodaLayout, SkyCitadelLayout marks).
	-- The Pagoda and Citadel bounds now reach north to take in the cloud stair and the summit bridge.
	local regions = {
		{ "SanctuaryDepths", "Sanctuary Depths", 520, 900, 360, { 455, 15, 1046 }, { 455, 1038, 0 }, { 455, 1022 } },
		{ "CelestialPagoda", "Celestial Pagoda Rafters", 0, -2330, 420, { -46, 0, -2268 }, { -38, -2268, 270 }, { -10, -2272 } },
		{ "SkyCitadel", "Sky Citadel", 0, -2760, 440, { -40, 0, -2690 }, { -32, -2690, 270 }, { -10, -2712 } },
	}
	for _, entry in regions do
		local id, name, x, z, depth = entry[1] :: string, entry[2] :: string, entry[3] :: number, entry[4] :: number, entry[5] :: number
		local p, s, e = entry[6] :: { number }, entry[7] :: { number }, entry[8] :: { number }
		world.Regions[id] = { Id = id, Name = name, Bounds = { Center = vec(x, 40, z), Size = vec(360, 200, depth) },
			MapFolder = "Map_" .. id, Greybox = { Color = { 47, 48, 62 }, Material = "Slate" }, Ambience = "StarlessWind", Altars = {} }
		table.insert(world.RegionOrder, id)
		local altarId = "Altar_" .. id
		local altar = { Id = altarId, Name = name .. " Incense", Region = id, Placement = { X = p[1], Y = p[2], Z = p[3], Yaw = 0 },
			Spawn = { X = s[1], Y = p[2] + 3, Z = s[2], Yaw = s[3] }, Radius = 12, Starting = false, Exit = { X = e[1], Y = p[2] + 3, Z = e[2], Yaw = 0 } }
		world.Altars[altarId] = altar
		world.Regions[id].Altars[id] = altar
	end
	-- A side courtyard leaves the authored monastery route intact.
	world.Regions.DesecratedMonastery.Bounds.Size.X = 900
	local ai = profile({ SightRange = 220, FieldOfView = 360, HearingRange = 200, LeashRange = 1000,
		AlertTime = 0.15, Aggression = 0.85, PatrolRadius = 0, ThinkRate = 15, ComboContinueChance = 0.8 })
	local function phase(index: number, name: string, animationSet: string, weapon: string, hp: number, moves: any, motion: string): any
		return { Index = index, Name = name, Weapon = weapon, HPFraction = if index == 2 then 0.5 else nil,
			OnDeathblow = index == 2, Stats = { MaxHP = hp, MaxStamina = 260, PostureCapacity = hp * 0.24,
				StrengthScale = 1.6, DexterityScale = 1.5, PoiseArmor = 0.5 }, AI = table.clone(ai),
			AnimationSet = animationSet, Attacks = moves, AttackInterval = if index == 2 then 2.2 else 3.2,
			GapCloser = { Range = 40, Delay = 2.5, Cooldown = 7, Motion = motion },
			Transition = if index == 2 then { Duration = 2.8, BodyColor = { 80, 110, 160 },
				Shockwave = { Windup = 1.8, Radius = 32, Damage = 24, Posture = 40, Unblockable = true } } else nil }
	end
	-- unboundMoves: a phase 2 of his own (Combat 19 Dec); nil keeps phase 1's list, as every boss has today.
	local function boss(id: string, name: string, title: string, region: string, x: number, z: number, hp: number, weapon: string, moves: any, archetype: string, scale: number, motion: string, unboundMoves: any?)
		local gateId = "Gate_" .. id
		local unbound = phase(2, "Vow Unmade", "Unbound", weapon, hp, unboundMoves or moves, motion)
		unbound.Transition.Reveal = EncounterRules.PhaseReveal[id]
		world.Bosses[id] = { Id = id, Name = name, Title = title, Region = region, Archetype = archetype, Scale = scale,
			Arena = { Center = vec(x, 36, z), Size = vec(180, 100, 180) }, Spawn = at(x, z - 25), FogGate = gateId,
			Essence = hp * 4, BodyColor = { 140, 154, 178 }, Victory = "LEGEND FELLED",
			Phases = { phase(1, "Chained Vow", "Ancient Oath", weapon, hp, moves, motion), unbound } }
		world.FogGates[gateId] = { Id = gateId, Boss = id, Placement = { X = x, Y = 12, Z = z + 90, Yaw = 0 }, Size = vec(26, 24, 2),
			Trigger = { Center = vec(x, 10, z + 78), Size = vec(24, 20, 12) }, Inside = at(x, z + 70), Outside = at(x, z + 108) }
	end
	boss("VenerableBaize", "Drust", "The Blood-Rimed Mute", "BambooPass", 0, -1470, 1100, "Unarmed", Attacks.Baize, "Beast", 1.5, "Pillar")
	boss("SlumberingTitan", "Cairn", "The Unwoken Colossus", "SanctuaryDepths", 520, 880, 1600, "Unarmed", Attacks.Titan, "Colossus", 5.8, "Lunge")
	boss("SovereignWu", "Hester", "The Starless Oracle", "CelestialPagoda", 0, -2380, 1250, "Catalyst", Attacks.Wu, "Sorcerer", 1.2, "Teleport")
	boss("TwinSentinels", "Marshal Voss", "The Twin Sentinels: Marshal Voss and the Horned Bulwark", "DesecratedMonastery", 300, -930, 1000, "Guandao", Attacks.Zhao, "Duo", 1.2, "Lunge")
	-- Scale 5.8: the skinned template is 9.51 studs nose to tail at scale 1, so Skarn is about 55 studs long, 8-10 player
	-- heights (creator 5 Dec 2026: at 2.2 "he is far too small"). Hurtboxes, hull and motion read the model scale.
	boss("AzureWyrm", "Skarn", "Wyrm of the Ashen Stair", "SkyCitadel", 0, -2830, 1600, "Unarmed", Attacks.Wyrm, "Dragon", 5.8, "Aerial")
	-- Hester's spells in no fixed order, never the same twice running. She has no clip for a feint, so both chances stay 0.
	for _, phase in world.Bosses.SovereignWu.Phases do phase.MixUp = { Jitter = 0.3, Feint = 0, Flourish = 0 } end
	-- Her stance, 140 and not 300 (Firm, 24 Dec 2026): blows no longer knock her out of a spell, and nobody broke her any more. At 140 a player who
	-- strikes her in her warnings breaks her as often as before, and one who only throws heavies still wins 4 fights in 100 (simulated, 120 each, one player;
	-- a party's bar grows with it: 168, 196, 224).
	for _, phase in world.Bosses.SovereignWu.Phases do phase.Stats.PostureCapacity = 140 end
	local wyrm = world.Bosses.AzureWyrm
	local opening = wyrm.Phases[1]
	wyrm.Phases = { opening }
	opening.AI.SightRange, opening.AI.HearingRange = 650, 650
	opening.GapCloser = nil
	-- Skarn as the weather itself: the form AIService gives him instead while Workspace.AsuraSkarnStorm is on. His moves with the storm's numbers
	-- (BossAttackCatalog.WyrmStorm) and more life. Only the form: his court is still moved to its place in the world after this.
	local storm = table.clone(opening)
	storm.Attacks, storm.Stats = Attacks.WyrmStorm, table.clone(opening.Stats)
	storm.Stats.MaxHP, storm.Stats.BleedCap = 2000, 100 -- without the cap one burst of bleeding took 300 of him
	wyrm.Storm = storm
	local duo = world.Bosses.TwinSentinels
	duo.Phases = { duo.Phases[1] }
	-- The Titan is one supplied sculpt, so one form: the KO ends the fight (Titan imported the way Shen was, 3 Dec 2026).
	-- It fights with its own stone fists (Unarmed, creator 3 Dec 2026), spaced from its body by BossBodies.bodyFight.
	local titan = world.Bosses.SlumberingTitan
	titan.Phases = { titan.Phases[1] }
	-- No gap closer: the shared Lunge anchored him and slid him about 77 studs with his legs at rest (Studio 22d,
	-- 8 Dec 2026). He walks the whole way; WorldTremor is his answer at range (orchestrator 15:55).
	titan.Phases[1].GapCloser = nil
	-- Walking time between specials: his moves outlast the 3.2 s beat (WorldTremor holds him about 10.65 s, MagmaWake 6 until its burn became 1 s on 11 Dec),
	-- so they ran back to back and the attack flag stood on 94% of his walk (Studio clip, 8 Dec 2026). Rest is the seconds
	-- of free walking after an attack ENDS before the next may start (BossTactics.step, Combat Systems 8 Dec 20:10).
	titan.Phases[1].Rest = 3
	-- RunForward plants the feet at 3.008 studs/s x scale 3 = 9.02 studs/s, so the cap of 11 plays it at 1.22: about 2.7
	-- steps a second. At 17.1 (playback 1.9, the planted-foot ceiling) his short legs took 4.1 steps a second and he
	-- scurried (Titan session's clips-live rerun, 9 Dec). His turn clips cover 45-105 deg/s (75 at playback 1, clamped
	-- 0.6-1.4); faster, the feet slide (CharacterService, Combat 9 Dec).
	-- Scale 5.8 (creator 10 Dec 2026, "Yes, double him" to about twice as tall, around 25 studs): crown about 25 studs, antler
	-- tips about 30, back column about 34. Hull, hurtboxes, gait and deathblow reach read the model scale. The mass pass
	-- (creator: he should "move slow" with heavy steps): RunForward plants at 1.984 x 5.8 = 11.5 studs/s, so a cap of 11.5
	-- plays it at 1.0; his turn clips cover 27-63 deg/s (45 at playback 1), so he turns at 60.
	titan.MoveSpeedCap = 11.5
	titan.TurnRate = 60
	-- Planted: his clips plant his feet, so he has no dash, back-step or strafe to play; he closes or holds his ground (AIService).
	titan.Planted = true
	-- Colossal: his root rides far above a player's, so his melee is measured and swept on the ground (AIService, CharacterService);
	-- he walks no further than his attacks aim, as his hull does not fit the Underhall's pillar strip; and a foe in cover he
	-- cannot reach gets a special that reaches it (BossTactics; orchestrator's ruling, 10 Dec 2026).
	titan.Colossal = true
	-- Baize's gallop plants its paws at 6.5 studs/s x scale 1.5 = 9.75, so to 18.5 studs/s at playback 1.9; uncapped he ran
	-- 22.4 when far off and the paws slid. 18 keeps them on the ground (playback 1.85).
	-- His turn clips step at 50 deg/s and play at 0.6-1.4 (BossAnimationRules.TurnRates), so they cover 30-70 deg/s; the
	-- skin's 220 skated his paws on every fast turn (Titan, take 4). He turns at 70 outside his attacks only, and keeps his
	-- strafe and back-step (not Planted); his windups keep the turn they had.
	world.Bosses.VenerableBaize.MoveSpeedCap = 18
	world.Bosses.VenerableBaize.NeutralTurnRate = 70
	-- Film 7 (Titan, 20 Dec): with the client fades at 0.05/0.1 his paws still slid 1.1-2.0 studs in the first 0.25-0.4 s of every
	-- turn and walk start, so the server eases him to full speed and turn rate over 0.3 s (CharacterService MotionRamp).
	world.Bosses.VenerableBaize.MotionRamp = 0.3
	-- and brakes to a stand over 0.35 s, the length of his authored stop step (orchestrator 20 Dec, Titan's walk table option c).
	world.Bosses.VenerableBaize.StopRamp = 0.35
	-- His far arena (AsuraFarArenas) is 453 studs from corner to corner; at 220 he would lose sight of whoever runs there.
	for _, p in world.Bosses.VenerableBaize.Phases do p.AI.SightRange, p.AI.HearingRange = 480, 480 end
	-- The Bull fights with his own boss-only maul and tower shield (post-F26 step 6, D1).
	-- Shown as the Horned Bulwark. The id, weapon id and "Bull" clip prefix still refer to the Bull.
	duo.Partner = { Name = "The Horned Bulwark", Weapon = "IronBullMaul", Stats = { MaxHP = 1600, MaxStamina = 320, PostureCapacity = 460, PoiseArmor = 0.9,
		ReachBonus = -1 }, -- his blows are swept at the chest now (AIService) and end where the maul does (measured, 24 Dec 2026)
		Attacks = Attacks.Bull, Affinity = "Iron", Scale = 1.7 }
	duo.Affinity = "Lightning"
	-- Their Pursuit clips plant the feet until 0.6 s and bound onto the 1 s contact; other gap closers keep the glide until
	-- their owners opt in.
	for _, p in duo.Phases do
		if p.GapCloser then p.GapCloser.Depart = 0.6 end
	end
	local shen = world.Bosses.GrandmasterShen
	shen.Archetype, shen.Victory = "Duelist", "GREAT FOE VANQUISHED"
	shen.Scale = 1.3 -- the sculpt's blade tip (6.8 rig studs) then reaches the guandao's standoff (0.75 x 10.5) instead of stopping short of the body
	for i, p in shen.Phases do
		p.Attacks, p.AttackInterval, p.AnimationSet = if i == 1 then Attacks.Shen else Attacks.Chimera, 3, if i == 1 then "DisciplinedMaster" else "DemonicChimera"
		p.GapCloser = { Range = 36, Delay = 2.5, Cooldown = 7, Motion = "Lunge" }
	end
	shen.Phases[2].Special = nil
end
return Roster
