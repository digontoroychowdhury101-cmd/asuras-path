--!strict
-- Rules for the ElevenLabs cues wired on 8 Dec 2026 (outputs/research/sfx-auditions-2026-12/SFX_AUDITIONS.md section 7).
-- Pure data and functions, so tools/test_sfx_cues.luau can pin them; the client controllers do the playing.
local SfxCues = {}

-- Footsteps. Each upload is one take of several steps; a landing plays one step, chosen at random, never the same
-- step twice running. Regions are seconds into the clip, measured from the uploaded file (SFX_AUDITIONS_UPLOADED.json).
SfxCues.StepRegions = table.freeze({
	StepsStone = table.freeze({ { 0.0, 0.306 }, { 0.556, 0.967 }, { 1.217, 1.518 }, { 1.768, 2.062 }, { 2.312, 2.56 }, { 2.81, 3.121 } }),
	StepsSnow = table.freeze({ { 0.0, 0.534 }, { 0.784, 1.258 }, { 1.508, 2.081 }, { 2.331, 2.93 }, { 3.18, 3.574 }, { 3.824, 4.433 }, { 4.683, 5.122 } }),
	-- Section 26 (12 Dec 2026): ledger assets/GROUND_STEP_SFX_UPLOADED.json.
	StepsDirt = table.freeze({ { 0.0, 0.622 }, { 0.872, 1.718 }, { 1.968, 2.566 }, { 2.816, 3.528 }, { 3.778, 4.203 }, { 4.453, 5.178 }, { 5.428, 6.159 }, { 6.409, 6.828 } }),
	StepsGrass = table.freeze({ { 0.0, 0.837 }, { 1.087, 1.471 }, { 1.721, 2.589 }, { 2.839, 3.498 }, { 3.748, 4.596 }, { 4.846, 5.954 }, { 6.204, 6.797 } }),
	StepsSand = table.freeze({ { 0.0, 0.24 }, { 0.49, 0.814 }, { 1.064, 1.45 }, { 1.7, 2.104 }, { 2.354, 2.643 }, { 2.893, 3.384 }, { 3.634, 3.983 }, { 4.233, 4.585 }, { 4.835, 5.189 } }),
	StepsMud = table.freeze({ { 0.0, 0.358 }, { 0.608, 1.083 }, { 1.333, 1.679 }, { 1.929, 2.328 }, { 2.578, 2.812 }, { 3.062, 3.375 }, { 3.625, 4.227 }, { 4.477, 4.731 }, { 4.981, 5.62 } }),
	StepsWood = table.freeze({ { 0.0, 0.407 }, { 0.657, 1.066 }, { 1.316, 1.85 }, { 2.1, 2.701 }, { 2.951, 3.499 }, { 3.749, 4.305 }, { 4.555, 5.116 }, { 5.366, 5.926 }, { 6.176, 6.694 } }),
	StepsWater = table.freeze({ { 0.0, 0.663 }, { 0.913, 1.521 }, { 1.771, 2.422 }, { 2.672, 3.355 }, { 3.605, 4.262 }, { 4.512, 5.215 }, { 5.465, 6.142 }, { 6.392, 6.875 }, { 7.125, 7.834 }, { 8.084, 8.663 } }),
} :: { [string]: { { number } } })

-- Floor material (Enum.Material name) to footstep clip (section 26). A floor with no clip, or a clip with no regions yet,
-- plays nothing of ours and keeps Roblox's default.
local SURFACE: { [string]: string } = { Snow = "StepsSnow", Glacier = "StepsSnow",
	Ground = "StepsDirt", Grass = "StepsGrass", LeafyGrass = "StepsGrass", Sand = "StepsSand", Mud = "StepsMud",
	Wood = "StepsWood", WoodPlanks = "StepsWood", Water = "StepsWater" }
for _, stone in { "Rock", "Slate", "Concrete", "Cobblestone", "Brick", "Basalt", "Granite", "Marble", "Pavement", "Limestone",
	"Sandstone", "Asphalt", "Salt" } do
	SURFACE[stone] = "StepsStone"
end
function SfxCues.stepKey(material: string): string?
	local key = SURFACE[material]
	return if key and SfxCues.StepRegions[key] then key else nil
end

-- A part's AsuraStepSurface attribute (a material name, e.g. "Water" on the stilled lake's Glass floor) wins over its material.
function SfxCues.surfaceOf(attribute: any, material: string): string
	return if type(attribute) == "string" and attribute ~= "" then attribute else material
end

-- Your own jump and landing (section 28). A landing sounds only after MinAir seconds airborne, so steps and kerbs stay quiet.
SfxCues.Body = table.freeze({ Jump = "Jump_Player", Land = "Land_Player", Drink = "HealDrink", Heal = "HealLand",
	Volume = 0.7, MinAir = 0.3 })

-- The key a humanoid state change plays, or nil. `airborne` is os.clock() when the jump or fall began (0 when grounded).
function SfxCues.bodyKey(state: string, airborne: number, now: number): string?
	if state == "Jumping" then return SfxCues.Body.Jump end
	if state == "Landed" and airborne > 0 and now - airborne >= SfxCues.Body.MinAir then return SfxCues.Body.Land end
	return nil
end

-- The grave robbers' digging: a clip's "Dig" marker (section 28).
SfxCues.Dig = table.freeze({ Key = "GraveDig", Volume = 0.6, RollOffMax = 60 })

-- A clip's "Sfx" marker plays the uploaded sound its Value names at the actor's root, heard out to a boss's range (Cairn's
-- rock clips, 20 Dec: RockGrow, HammerBite, RipHeave on Titan's baked times).
SfxCues.ClipSfx = table.freeze({ Volume = 0.8, RollOffMin = 20, RollOffMax = 220 })
SfxCues.Step = table.freeze({
	OwnVolume = 0.8, OtherVolume = 0.5, -- your own steps sit over other fighters'
	RollOffMin = 4, RollOffMax = 45, -- and nobody's are played from further than RollOffMax
	PitchMin = 0.93, PitchMax = 1.07,
	PerCharacter = 2, Total = 8, -- steps sounding at once
	Margin = 0.15, -- seconds a voice outlives its slice
})

-- A step slice index in 1..count that differs from `last` whenever count > 1. `roll` is a number in [0, 1).
function SfxCues.pickStep(count: number, last: number?, roll: number): number
	if count <= 1 then return 1 end
	if last and last >= 1 and last <= count then
		local index = 1 + math.floor(roll * (count - 1))
		return if index >= last then index + 1 else index
	end
	return 1 + math.floor(roll * count)
end

-- FootStep seats a foot at its swing's target when the swing completes. A teleport or a release also seats it, but
-- at the neutral point, so only a seat on the target counts as a landing.
function SfxCues.landed(wasSwinging: boolean, foot: { Swinging: boolean, X: number, Z: number, ToX: number, ToZ: number }): boolean
	return wasSwinging and not foot.Swinging and foot.X == foot.ToX and foot.Z == foot.ToZ
end

-- Boss footfalls (creator, 10 Dec: the Titan's "steps should be heavy"). A boss clip's "Footfall" marker plays that boss's
-- step at the foot its value names (FootBone: "L"/"R" for bipeds, "LF"/"RF"/"LH"/"RH" for Drust's paws). A key plays nothing until its take is uploaded (Audio.id is empty), and a boss
-- not listed plays nothing; Skarn flies. Bosses never get an ActorPose plant (FighterAnimations skips entity.Boss), so a
-- marker is their only step. BaseScale is the roster scale: a bigger body plays louder and lower from the same take.
SfxCues.BossStep = table.freeze({
	SlumberingTitan = table.freeze({ Key = "CairnFootfall", Volume = 0.9, BaseScale = 3, RollOffMax = 160, Shake = 0.2, ShakeReach = 60 }),
	VenerableBaize = table.freeze({ Key = "DrustPaw", Volume = 0.6, BaseScale = 1.5, RollOffMax = 80 }),
	-- Feet: these clips carry no Footfall markers, so a step is read from the moving foot itself (footLanded).
	-- Anselm's second form floats, so only his first walks.
	GrandmasterShen = table.freeze({ Key = "AnselmFootfall", Volume = 0.5, BaseScale = 1.3, RollOffMax = 80, Feet = true, Phase = 1 }),
	GeneralZhao = table.freeze({ Key = "SentinelFootfall", Volume = 0.6, BaseScale = 1.2, RollOffMax = 90, Feet = true }),
	IronBull = table.freeze({ Key = "SentinelFootfall", Volume = 0.7, BaseScale = 1.2, RollOffMax = 100, Feet = true }),
} :: { [string]: any })
SfxCues.FootBone = table.freeze({ L = "L_Foot", R = "R_Foot", LF = "L_ForePaw", RF = "R_ForePaw", LH = "L_HindPaw", RH = "R_HindPaw" })
SfxCues.FootPart = table.freeze({ L = "LeftFoot", R = "RightFoot" }) -- the same feet on a jointed R15 body
SfxCues.FootfallGap = 0.15 -- one foot steps at most once in this time, so two gait clips crossfading never double a step

-- The cue a Footfall marker plays, or nil. `last` is when that foot last stepped (os.clock), `now` the time now.
function SfxCues.bossFootfall(look: any, boss: boolean, side: any, last: number?, now: number): any?
	if not boss or type(look) ~= "string" or SfxCues.FootBone[side] == nil then return nil end
	if last and now - last < SfxCues.FootfallGap then return nil end
	return SfxCues.BossStep[look]
end

-- True on the frame a foot comes to rest: it has dropped LIFT from its last peak, stopped falling, and is NEAR its lowest.
-- `height` is the foot's height over the root in rig studs (studs / scale); `foot` is that foot's own state.
local LIFT, FALLING, NEAR = 0.1, 0.24, 0.08 -- studs, studs per second, studs (tools/animation: every Twin and Anselm gait)
function SfxCues.footLanded(foot: { Peak: number?, Last: number?, Low: number? }, height: number, dt: number): boolean
	local last = foot.Last or height
	local low = math.min((foot.Low or height) + 0.02 * dt, height) -- forgets an old crouch in a few seconds
	local peak = math.max(foot.Peak or height, height)
	foot.Last, foot.Low, foot.Peak = height, low, peak
	if peak - height > LIFT and height > last - FALLING * dt and height < low + NEAR then
		foot.Peak = height
		return true
	end
	return false
end

-- Seconds each boss move's sound starts before its impact, so its loudest point lands on the hit (measured, 20 Dec 2026,
-- SFX_AUDITIONS.md). A move not listed starts at the impact.
SfxCues.SwingLead = table.freeze({
	Swing_GrandmasterShen_PhantomDrift = 0.296, Swing_GrandmasterShen_RendingArc = 0.330,
	Swing_GrandmasterShen_WheelOfHeaven = 0.276, Swing_GrandmasterShen_HesitantMoon = 0.389,
	Swing_SlumberingTitan_CryptHand = 0.109, Swing_SlumberingTitan_MagmaWake = 0.126, Swing_SlumberingTitan_WorldTremor = 0.108,
	Swing_SovereignWu_BloodflameRitual = 0.111, Swing_SovereignWu_SoulSpears = 0.310, Swing_SovereignWu_StarlessSingularity = 0.166,
	Swing_TwinSentinels_LightningSpear = 0.003, Swing_TwinSentinels_ThunderQuickstep = 0.527,
	Swing_TwinSentinels_ColossalHammer = 0.098, Swing_TwinSentinels_IronCharge = 0.179,
	Swing_VenerableBaize_FeralClaws = 0.169, Swing_VenerableBaize_RidgeMaw = 0.147, -- his pounce opens with its thud: no lead
} :: { [string]: number })

-- A move that lands again under one warning mark sounds again, these many seconds after the first (the catalog's Interval or Pulses).
-- Wheel of Heaven is not here: its one file holds both of its whooshes.
SfxCues.SwingAgain = table.freeze({ Swing_SlumberingTitan_WorldTremor = { 1.6 }, Swing_TwinSentinels_LightningSpear = { 0.7, 1.4 },
	Swing_GrandmasterShen_RendingArc = { 0.42, 1.05 } } :: { [string]: { number } })

-- The sound a boss's warning mark (AsuraTelegraph, "class|move|impact") calls for, and when to start it. Pure.
function SfxCues.bossSwing(actor: string?, mark: any): (string?, number?)
	local move, impact = string.match(if type(mark) == "string" then mark else "", "^%a+|([%w_]+)|([%d%.]+)$")
	if not actor or not move then return nil, nil end
	local key = "Swing_" .. actor .. "_" .. move
	return key, (tonumber(impact) :: number) - (SfxCues.SwingLead[key] or 0)
end

-- Volume and playback speed for a body at `scale`, relative to the cue's roster scale.
function SfxCues.bossStepMix(cue: any, scale: number): (number, number)
	local size = math.clamp(scale / cue.BaseScale, 0.5, 3)
	return math.clamp(cue.Volume * math.sqrt(size), 0, 1.4), size ^ -0.25
end

-- The Storm Crown's summit wind: a 2D bed on the Ambience bus that eases in and out at the summit's edge. Reach is the
-- fight box's half width plus the 42-stud margin to the rim; Below keeps the Storm Trail's ledges outside it.
SfxCues.Crown = table.freeze({ Key = "StormHeightWind", Gain = 0.30, Fade = 2.5, Reach = 262, Below = 20 })
function SfxCues.onCrown(centreX: number, centreZ: number, floor: number, x: number, y: number, z: number): boolean
	local dx, dz = x - centreX, z - centreZ
	return y >= floor - SfxCues.Crown.Below and dx * dx + dz * dz <= SfxCues.Crown.Reach * SfxCues.Crown.Reach
end

-- Combat cues. Deathblow plays once on its own combat event in place of the generic hit; TelegraphDeflect is the
-- Deflect threat mark's sound (ThreatCode), and one enemy sounds it at most once in MarkGap seconds.
SfxCues.DeathblowKey = "Deathblow"
SfxCues.DeathblowVolume = 1.0
SfxCues.MarkGap = 0.3

return table.freeze(SfxCues)
