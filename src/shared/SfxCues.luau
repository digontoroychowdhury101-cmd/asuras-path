--!strict
-- Rules for the ElevenLabs cues wired on 8 Dec 2026 (outputs/research/sfx-auditions-2026-12/SFX_AUDITIONS.md section 7).
-- Pure data and functions, so tools/test_sfx_cues.luau can pin them; the client controllers do the playing.
local SfxCues = {}

-- Footsteps. Each upload is one take of several steps; a landing plays one step, chosen at random, never the same
-- step twice running. Regions are seconds into the clip, measured from the uploaded file (SFX_AUDITIONS_UPLOADED.json).
SfxCues.StepRegions = table.freeze({
	StepsStone = table.freeze({ { 0.0, 0.306 }, { 0.556, 0.967 }, { 1.217, 1.518 }, { 1.768, 2.062 }, { 2.312, 2.56 }, { 2.81, 3.121 } }),
	StepsSnow = table.freeze({ { 0.0, 0.534 }, { 0.784, 1.258 }, { 1.508, 2.081 }, { 2.331, 2.93 }, { 3.18, 3.574 }, { 3.824, 4.433 }, { 4.683, 5.122 } }),
} :: { [string]: { { number } } })

-- Floor material (Enum.Material name) to footstep clip. Any other floor plays nothing of ours and keeps Roblox's default.
local SNOW = { Snow = true, Glacier = true }
local STONE = { Rock = true, Slate = true, Concrete = true, Cobblestone = true, Brick = true, Basalt = true, Granite = true,
	Marble = true, Pavement = true, Limestone = true, Sandstone = true, Asphalt = true, Salt = true }
function SfxCues.stepKey(material: string): string?
	return if SNOW[material] then "StepsSnow" elseif STONE[material] then "StepsStone" else nil
end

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
} :: { [string]: any })
SfxCues.FootBone = table.freeze({ L = "L_Foot", R = "R_Foot", LF = "L_ForePaw", RF = "R_ForePaw", LH = "L_HindPaw", RH = "R_HindPaw" })
SfxCues.FootfallGap = 0.15 -- one foot steps at most once in this time, so two gait clips crossfading never double a step

-- The cue a Footfall marker plays, or nil. `last` is when that foot last stepped (os.clock), `now` the time now.
function SfxCues.bossFootfall(look: any, boss: boolean, side: any, last: number?, now: number): any?
	if not boss or type(look) ~= "string" or SfxCues.FootBone[side] == nil then return nil end
	if last and now - last < SfxCues.FootfallGap then return nil end
	return SfxCues.BossStep[look]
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
