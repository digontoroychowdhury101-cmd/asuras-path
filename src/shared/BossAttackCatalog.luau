--!strict
type AttackKind = "PerilousSweep" | "PerilousThrust" | "PerilousCut" | "PerilousGrab" | "Shockwave" | "Barrage" | "Gravity" | "Ritual" | "Leap" | "Breath" | "Tail" | "ShieldCharge" | "Hurl" | "Pattern"
type Motion = "Pillar" | "Aerial" | "Lunge" | "Teleport" | "Orbit"
type BossAttack = {
	Id: string, Kind: AttackKind, Windup: number, Radius: number, Damage: number, Posture: number,
	Height: number?, Speed: number?, Repeats: number?, Interval: number?, Duration: number?,
	Count: number?, Pulses: { number }?, Arc: number?, Motion: Motion?, Element: string?, Unblockable: boolean?, DisplayName: string?, Fan: boolean?, Rise: number?,
	AerialHeight: number?, OrbitRadius: number?, OrbitHeight: number?, Laps: number?, HalfWidth: number?, Gust: number?,
	Parts: { [number]: any }?, -- Pattern: its Spot and Lane parts (BossHazards)
	Recovery: number?, -- seconds the boss stays open after the last blow (Wyrm moves default to 1.35, others to none; BossAttackService.spent)
	-- Seconds into the windup at which a Lunge's root leaves (the travel clip's feet leave the ground); until then it holds
	-- still. Scaled with the windup when the impact is moved, as the client phase-locks the clip. Nil: it lerps from the start.
	Depart: number?,
	-- A running charge (ShieldCharge with Depart): up to Run studs are run on the ground before the bound, at RunSpeed
	-- studs per second, so its reach is Radius + Run while the bound itself stays within Radius (BossMotion.begin).
	-- RunSpeed must stay inside the look's run cycle (BossAnimationRules.Locomotion x scale x GaitRate.Max) or the feet slide.
	Run: number?, RunSpeed: number?,
	Each: number?, -- Barrage: seconds between one shot leaving the hand and the next (absent: all at once)
	Front: number?, -- a beast's claw or bite: its hit is a ring of this radius centred on the front of the body it wears
}
type GapCloser = { Range: number, Delay: number, Cooldown: number, Motion: Motion, Depart: number? }
local function move(id: string, kind: AttackKind, radius: number, damage: number, windup: number, options: { [string]: any }?): BossAttack
	local result: any = { Id = id, Kind = kind, Radius = radius, Damage = damage, Posture = damage * 1.6, Windup = windup, Unblockable = kind ~= "Barrage" and kind ~= "ShieldCharge" and kind ~= "Hurl" }
	for key, value in options or {} do result[key] = value end
	return result :: BossAttack
end
local Catalog = {
	-- Recovery, both forms: from the last blow to the end of the clip's follow-through, so he is open while he is seen to recover.
	Shen = {
		-- The id FlowingJian stays stable for clips, tests and saves; four curved cuts of the guandao, each one deflected.
		-- 17 studs, as far as its light runs: at 14 a player who only walked backwards was out of all four (measured, 24 Dec 2026).
		move("FlowingJian", "PerilousCut", 17, 15, 0.8, { Repeats = 4, Interval = 0.65, Arc = 130, Recovery = 0.75, Motion = "Lunge", DisplayName = "Flowing Glaive" }),
		-- Parry timing is the point of these two: the blade hangs too long, and the second cut comes early.
		move("HesitantMoon", "PerilousCut", 14, 20, 1.3, { Arc = 140, Motion = "Lunge", Recovery = 0.85, DisplayName = "Hesitant Moon" }),
		move("WheelOfHeaven", "PerilousCut", 14, 16, 1.35, { Pulses = { 0, 0.38 }, Arc = 170, MaxRange = 14, Recovery = 0.85, DisplayName = "Wheel of Heaven" }),
		move("PrayerBeads", "Barrage", 90, 12, 1.1, { Count = 7, Speed = 34, Fan = true, Rise = 5, DisplayName = "Prayer Beads" }),
		move("AbbotSweep", "PerilousSweep", 10, 24, 1, { Arc = 180, MaxRange = 10, Recovery = 0.95, DisplayName = "Abbot's Sweep" }),
	},
	Chimera = {
		move("BloodWave", "Shockwave", 90, 30, 1.1, { Speed = 38, Height = 4, Element = "Blood", DisplayName = "Blood Wave" }),
		move("GuandaoSkyfall", "Leap", 28, 35, 1.5, { Motion = "Aerial", Speed = 45, Height = 4, Recovery = 1.1, DisplayName = "Guandao Skyfall" }),
		-- His claw reaches 4.3 studs ahead (measured, 24 Dec 2026), and only ahead: 12 all round him seized players behind his back. Nothing ever
		-- attaches to a player.
		move("CrimsonEmbrace", "PerilousGrab", 7, 40, 1.2, { Arc = 140, Motion = "Lunge", Recovery = 1.2, DisplayName = "Crimson Embrace" }),
		move("RendingArc", "PerilousCut", 14, 20, 0.9, { Pulses = { 0, 0.42, 1.05 }, Arc = 160, MaxRange = 14, Recovery = 0.65, DisplayName = "Rending Arc" }),
		move("PhantomDrift", "PerilousCut", 15, 26, 1, { Arc = 150, Motion = "Lunge", Recovery = 1.0, DisplayName = "Phantom Drift" }),
	},
	Baize = {
		move("MeteorPounce", "Leap", 100, 32, 2.1, { Motion = "Pillar", Speed = 32, Height = 9, Duration = 2.6, Element = "Frost" }),
		-- Front: with the switch AsuraTrueBlows on, the blow lands that many studs round the front of his body, where the paw
		-- and the mouth are, not in a circle round all of him (BossAttackService.start; 24 Dec 2026).
		move("FeralClaws", "PerilousSweep", 18, 23, 0.9, { Front = 5.5 }),
		move("RidgeMaw", "PerilousGrab", 13, 38, 1.15, { Front = 3.5 }),
	},
	Titan = {
		-- Windups are his mass-pass clips' contacts (Titan session's bake, 10 Dec 2026): heavier and slower than the first set.
		-- Hold: he is let go 5.1 s after the start (his clip's length) while the rings travel on (BossAttackService, Combat 9 Dec).
		-- Heights and the burn's length are what the answer can clear (Combat, 11 Dec Studio answer check, v580): a ring 5 high is
		-- jumped (7.2), where 11 caught a double jump and glide; a 1 s burn 4 high is jumped and glided over (about 1.7 s above 4),
		-- where 4 s at 9 hit 6 times and 1.6 s left no margin.
		move("WorldTremor", "Shockwave", 240, 34, 2.15, { Repeats = 2, Interval = 1.6, Speed = 30, Height = 5, Element = "Earth", Hold = 5.1 }),
		-- The grab is measured in 3D from his root: 22 at scale 3, so 43 at 5.8 (22 x 5.8 / 3), or it would end inside his own body.
		move("CryptHand", "PerilousGrab", 43, 48, 2.25),
		move("MagmaWake", "Ritual", 135, 25, 2.65, { Duration = 1, Height = 4, Element = "Magma" }),
	},
	-- Cairn's rock magic (Titan session's draft, orchestrator's ruling 10 Dec 2026), at scale 5.8. Not in his fight until each move's
	-- clip, rock and effect exist: BossRoster adds this list to his phases then. MinRange and MaxRange gate each move on the ground
	-- distance to his foe (BossTactics).
	TitanRock = {
		-- One flat blade at shin height. Height 4 is its top above the floor: a standard jump (7.2) clears it with 3.2 to spare.
		move("SlabSweep", "PerilousSweep", 32, 40, 2.3, { Arc = 150, Height = 4, Element = "Earth", MaxRange = 30, DisplayName = "Clear the Board" }),
		-- The hammer comes down at most 22 studs ahead (Travel), on the circle marked when the cue goes out.
		move("CairnMaul", "Leap", 14, 45, 2.6, { Travel = 22, Element = "Earth", Counter = "Evade", MaxRange = 34, DisplayName = "The Lid Comes Down" }),
		-- Windup is the release. The stone lands Flight seconds later where its target stood then, and never follows. A pillar
		-- in its path takes it instead: a radius-8 burst there for Burst damage only (BossAttackService).
		move("HeaveStone", "Hurl", 10, 30, 3, { Flight = 1, Travel = 120, Burst = 15, Element = "Earth", MinRange = 34, DisplayName = "Pass the Bowl" }),
	},
	-- Firm: warned, they are not stopped by a single heavy blow (BossAttackService). Without it a player of heavies let her finish none.
	Wu = {
		-- One spear after another, as her five chimes: a beat to deflect or dash. All at once they came as one blow from the north or
		-- south and as a stance break from the west, because they started along the world's X; Fan lays them across her aim (24 Dec 2026).
		-- Measured in the simulator: a dash brings the player nearer until the next can't be dodged (2% unhurt), a deflect answers each (42%).
		move("SoulSpears", "Barrage", 140, 19, 1.25, { Count = 5, Speed = 36, Each = 0.65, Fan = true, Rise = 8, Counter = "Deflect Each", Element = "Void", Firm = true }),
		move("StarlessSingularity", "Gravity", 32, 18, 1.8, { Duration = 4, Height = 10, Element = "Void", Firm = true }),
		-- The banner says GLIDE OVER IT: a glide stays above 9 for about a second and this burned for 3.5. Now as the Titan's MagmaWake.
		move("BloodflameRitual", "Ritual", 130, 27, 2.5, { Duration = 1, Height = 4, Element = "Bloodflame", Firm = true }),
	},
	-- The Twins' Recovery: one stands in his follow-through while the other may already press, so a right answer earns a blow.
	Zhao = {
		-- Depart: the travel clips hold their feet planted until then and land on the contact (TRAVEL_CLIPS.md, 9 Dec).
		-- Bound caps (orchestrator, 9 Dec): each bound flies 0.4 s, so at about 50 studs/s it travels 20 at most. The
		-- thrust's lane runs to its capped aim (Travel); the quickstep's Radius is its lane and travel cap together.
		move("LightningSpear", "PerilousThrust", 30, 24, 0.8, { Motion = "Lunge", Repeats = 3, Interval = 0.7, Element = "Lightning", Depart = 0.4, Travel = 20, Recovery = 0.75 }),
		move("ThunderQuickstep", "ShieldCharge", 20, 26, 1, { Motion = "Lunge", Depart = 0.6, Recovery = 0.75 }),
	},
	Bull = {
		-- A 0.55 s bound from 0.95 s, 7 studs high (AerialHeight sets a Lunge's hop; the clip is authored to it).
		-- Radius 28 (was 50, orchestrator 9 Dec): the bound flies 0.55 s, so 28 studs is about 50 studs/s. At 44 he read
		-- catapulted in the 9 Dec recording. Radius is the lane and the travel cap together, so no hit outreaches the body.
		move("IronCharge", "ShieldCharge", 28, 35, 1.5, { Motion = "Lunge", Element = "Iron", Depart = 0.95, AerialHeight = 7, Recovery = 0.75, Run = 15.2, RunSpeed = 16 }),
		move("ColossalHammer", "Shockwave", 65, 34, 1.8, { Speed = 26, Height = 7, Element = "Iron" }),
	},
	Wyrm = {
		-- Recovery 2.5 (Combat Systems, TIMING_CONTRACT 5.6, row 17 of the Placidusax study): after the dive he holds its heading
		-- and can be hit for 2.5 s from the strike; tunable to 3.0 after a Studio fight.
		-- OrbitRadius 180 (w38, 16 Dec 2026): at 200 his wingtips passed 5 studs from the crown's standing pillars (test_wyrm_orbit_lap).
		-- Crouch (orchestrator, 11 Dec 2026): seconds he gathers on the ground before a ground-to-air move leaves it, inside the
		-- move's own window, so the telegraph and the hit keep their times; Skarn only, absent (0) for every other boss.
		move("Orbit", "Leap", 24, 34, 1.3, { Motion = "Orbit", AerialHeight = 0, OrbitRadius = 180, OrbitHeight = 50, Laps = 1, Speed = 60, Height = 8,
			Element = "Thunder", Recovery = 2.5, Crouch = 0.35 }),
		-- radius 34: at scale 5.8 the tail tip lies about 35 studs behind the root, so the swipe hurts where it is seen
		move("AzureTail", "Tail", 34, 32, 1.15, { Arc = 360, Height = 7, Element = "Thunder" }),
		move("WingSweep", "PerilousSweep", 45, 24, 1.15, { Arc = 210, Height = 8, Gust = 40, Element = "Thunder" }),
		move("DescendingThunder", "Leap", 10, 16, 1.2, { Count = 7, Interval = 0.24, Height = 10, Element = "Thunder" }),
		move("StormVanish", "Leap", 180, 0, 1.5, { Duration = 1.2, OrbitHeight = 52, Element = "Thunder", Crouch = 0.35 }),
		move("HeavenlyBreathRun", "Breath", 180, 36, 2, { Motion = "Aerial", AerialHeight = 0, OrbitHeight = 30,
			Arc = 100, Duration = 3, HalfWidth = 7, Height = 10, Element = "Thunder", Crouch = 0.35 }),
	},
}
return Catalog
