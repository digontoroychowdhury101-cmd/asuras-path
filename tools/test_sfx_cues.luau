--!strict
-- The five ElevenLabs cues wired on 8 Dec 2026 (outputs/research/sfx-auditions-2026-12/SFX_AUDITIONS.md section 7):
-- their ids match the upload ledger, the footstep slices match the measured regions, and each trigger is in place.
local fs = require("@lune/fs")
local SfxCues = require("../src/shared/SfxCues")
local ThreatCode = require("../src/shared/ThreatCode")
local Foot = require("../src/simulation/FootStep")
local Audio = require("../src/shared/PresentationAssets").Audio :: { [string]: string }

local passed, failed = 0, 0
local function check(label: string, ok: any)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. label)
	end
end

-- Ids. Rows are read by pattern (the Lune shim has no JSON decoder); each row lists cueKey and assetId first.
local KEYS = { Deathblow = true, TelegraphDeflect = true, StepsStone = true, StepsSnow = true, StormHeightWind = true }
local ledger = fs.readFile("assets/SFX_AUDITIONS_UPLOADED.json")
local rows = 0
for key, id, state in string.gmatch(ledger, '"cueKey": "(%w+)",%s*"assetId": "([^"]*)".-"moderationState": "(%a*)"') do
	rows += 1
	check(key .. " is one of the five wired cues", KEYS[key])
	check(key .. " was Approved before it was wired", state == "Approved")
	check(key .. " carries its ledger id", Audio[key] == id and string.match(id, "^rbxassetid://%d+$") ~= nil)
end
check("the ledger lists the five uploads", rows == 5)

-- Boss footfalls: each BossStep key carries its own ledger id, and only once Approved.
local steps = fs.readFile("assets/BOSS_STEP_SFX_UPLOADED.json")
for _, cue in SfxCues.BossStep do
	local id, state = string.match(steps, '"cueKey": "' .. cue.Key .. '",%s*"assetId": "([^"]*)".-"moderationState": "(%a*)"')
	check(cue.Key .. " is in the boss-step ledger", id ~= nil)
	check(cue.Key .. " was Approved before it was wired", state == "Approved")
	check(cue.Key .. " carries its ledger id", Audio[cue.Key] == id and string.match(id or "", "^rbxassetid://%d+$") ~= nil)
end

-- Footstep slices: the same regions as the ledger, in order, inside the clip, never overlapping.
for key, regions in SfxCues.StepRegions do
	local seconds, listed = string.match(ledger, '"cueKey": "' .. key .. '".-"seconds": ([%d.]+).-"regions": (%b[])')
	check(key .. " has regions in the ledger", seconds ~= nil and listed ~= nil)
	local i = 0
	for a, b in string.gmatch(listed or "", "%[([%d.]+), ([%d.]+)%]") do
		i += 1
		local region = regions[i]
		check(key .. " slice " .. i .. " matches the ledger", region and region[1] == tonumber(a) and region[2] == tonumber(b))
	end
	check(key .. " has every ledger slice and no more", i == #regions and i >= 6)
	local clip = tonumber(seconds) or 0
	for index, region in regions do
		check(key .. " slice " .. index .. " lies inside the clip", region[1] >= 0 and region[2] > region[1] and region[2] <= clip)
		check(key .. " slice " .. index .. " follows the one before", index == 1 or region[1] > regions[index - 1][2])
	end
end

-- Surfaces.
check("snow and glacier play the snow steps", SfxCues.stepKey("Snow") == "StepsSnow" and SfxCues.stepKey("Glacier") == "StepsSnow")
for _, material in { "Rock", "Slate", "Concrete", "Cobblestone", "Brick", "Basalt", "Granite", "Marble", "Pavement", "Limestone", "Sandstone", "Asphalt", "Salt" } do
	check(material .. " plays the stone steps", SfxCues.stepKey(material) == "StepsStone")
end
for _, material in { "Grass", "Wood", "WoodPlanks", "Mud", "Sand", "Ground", "LeafyGrass", "Water", "Plastic" } do
	check(material .. " keeps the default sound", SfxCues.stepKey(material) == nil)
end

-- Step choice: always in range, never the same slice twice running.
local repeats, outside = 0, 0
for count = 2, 7 do
	for last = 1, count do
		for r = 0, 99 do
			local index = SfxCues.pickStep(count, last, r / 100)
			if index == last then repeats += 1 end
			if index < 1 or index > count then outside += 1 end
		end
	end
end
check("a step slice never repeats", repeats == 0)
check("a step slice is always one of the take's", outside == 0)
check("a first step can be any slice", SfxCues.pickStep(6, nil, 0) == 1 and SfxCues.pickStep(6, nil, 0.999) == 6)

-- Landings, on FootStep itself: a walk lands feet; a teleport and a release seat them without a sound.
local plant = Foot.new()
local function frame(x: number, vx: number, release: boolean?): number
	local leftWas, rightWas = plant.Left.Swinging, plant.Right.Swinging
	Foot.update(plant, { LeftX = x - 0.5, LeftZ = 0, LeftYaw = 0, LeftGround = 0, RightX = x + 0.5, RightZ = 0, RightYaw = 0,
		RightGround = 0, VX = vx, VZ = 0, Scale = 1, Release = release == true }, 1 / 60)
	local landed = 0
	if SfxCues.landed(leftWas, plant.Left) then landed += 1 end
	if SfxCues.landed(rightWas, plant.Right) then landed += 1 end
	return landed
end
local walked = 0
local x = 0
for _ = 1, 240 do
	x += 16 / 60
	walked += frame(x, 16)
end
check("a four-second walk lands feet", walked >= 6)
local function settle()
	for _ = 1, 120 do frame(x, 0) end
end
settle()
plant.Left.Swinging = true -- caught mid-swing by a teleport
check("a teleport seats the feet without a landing", frame(x + 40, 0) == 0)
x += 40
settle()
plant.Right.Swinging = true -- caught mid-swing by a dodge
check("a release seats the feet without a landing", frame(x + 1, 16, true) == 0)

-- The Storm Crown wind.
local crown = SfxCues.Crown
check("the crown wind is the uploaded loop at 0.30 with a 2-3 s fade",
	crown.Key == "StormHeightWind" and crown.Gain == 0.30 and crown.Fade >= 2 and crown.Fade <= 3)
check("the crown's centre has the wind", SfxCues.onCrown(-6400, -8250, 1640, -6400, 1643, -8250))
check("the rim has the wind", SfxCues.onCrown(-6400, -8250, 1640, -6400 + 261, 1641, -8250))
check("past the rim has none", not SfxCues.onCrown(-6400, -8250, 1640, -6400 + 263, 1641, -8250))
check("the Storm Trail below has none", not SfxCues.onCrown(-6400, -8250, 1640, -6400, 1640 - 21, -8250))

-- Triggers, read from the source.
local function has(path: string, text: string): boolean
	return string.find(fs.readFile(path), text, 1, true) ~= nil
end
check("the Deflect mark sounds TelegraphDeflect", ThreatCode.Marks.Deflect.SoundKey == "TelegraphDeflect")
check("an enemy sounds a mark at most once per MarkGap",
	SfxCues.MarkGap == 0.3 and has("src/client/Controllers/ThreatMarks.luau", "now - last >= SfxCues.MarkGap"))
check("a Deathblow event plays Deathblow in place of the generic hit",
	has("src/client/Controllers/GameFeelController.luau", 'local impact=(kind=="Deathblow" and playSlice(self,"Deathblow",1.0,point))'))
check("ActorPose reports landings, never on a release",
	has("src/client/Controllers/ActorPose.luau", "if onPlant and not release then")
		and has("src/client/Controllers/ActorPose.luau", "SfxCues.landed(leftWas, plant.Left)")
		and has("src/client/Controllers/ActorPose.luau", "SfxCues.landed(rightWas, plant.Right)"))
check("Footsteps takes the landing hook and plays one slice",
	has("src/client/Controllers/Footsteps.luau", "ActorPose.OnPlant = Footsteps.plant")
		and has("src/client/Controllers/Footsteps.luau", "NumberRange.new(slice[1], slice[2])"))
check("SpatialAudio plays a slice when given a region",
	has("src/client/Controllers/SpatialAudio.luau", "s.PlaybackRegionsEnabled, s.PlaybackRegion = true, region"))
check("Soundscape starts the footsteps and runs the crown wind",
	has("src/client/Controllers/SoundscapeController.luau", "Footsteps.start(state, camera)")
		and has("src/client/Controllers/SoundscapeController.luau", "crownWind(self, position)"))

-- Boss footfalls: a Footfall marker asks for its boss's step once per foot; nobody else's step comes from a marker.
local titan, baize = SfxCues.BossStep.SlumberingTitan, SfxCues.BossStep.VenerableBaize
check("a Titan Footfall marker requests CairnFootfall", SfxCues.bossFootfall("SlumberingTitan", true, "L", nil, 10) == titan
	and titan.Key == "CairnFootfall")
check("a Baize Footfall marker requests DrustPaw", SfxCues.bossFootfall("VenerableBaize", true, "R", nil, 10) == baize
	and baize.Key == "DrustPaw")
check("the same foot inside the gap steps once (crossfading gait clips)",
	SfxCues.bossFootfall("SlumberingTitan", true, "L", 10, 10 + SfxCues.FootfallGap * 0.5) == nil)
check("the same foot after the gap steps again", SfxCues.bossFootfall("SlumberingTitan", true, "L", 10, 10 + SfxCues.FootfallGap) == titan)
check("the other foot is not held by the first", SfxCues.bossFootfall("SlumberingTitan", true, "R", nil, 10) == titan)
check("a non-boss model never steps from a marker (ActorPose plants it)", SfxCues.bossFootfall("SlumberingTitan", false, "L", nil, 10) == nil)
check("an unlisted boss plays nothing rather than a wrong sound", SfxCues.bossFootfall("AzureWyrm", true, "L", nil, 10) == nil
	and SfxCues.bossFootfall("SovereignWu", true, "L", nil, 10) == nil)
check("a marker value that names no foot plays nothing", SfxCues.bossFootfall("SlumberingTitan", true, "X", nil, 10) == nil)
check("Drust's paw markers step, each paw on its own bone", SfxCues.bossFootfall("VenerableBaize", true, "LH", nil, 10) == baize
	and SfxCues.FootBone.LF == "L_ForePaw" and SfxCues.FootBone.RH == "R_HindPaw")
local v1, p1 = SfxCues.bossStepMix(titan, 3)
local v2, p2 = SfxCues.bossStepMix(titan, 6)
check("the Titan at roster scale plays its take as cut", v1 == titan.Volume and p1 == 1)
check("a doubled Titan plays louder and lower", v2 > v1 and v2 <= 1.4 and p2 < p1)
check("bosses never get an ActorPose plant, so a marker is their only step",
	has("src/client/Controllers/FighterAnimations.luau", "entity.Boss or not entity.Snapshot"))
check("Footsteps hooks Footfall once per track",
	has("src/client/Controllers/Footsteps.luau", "if watch.Tracks[played] then return end")
		and has("src/client/Controllers/Footsteps.luau", 'GetMarkerReachedSignal("Footfall")'))

print(string.format("sfx cues: %d passed, %d failed", passed, failed))
if failed > 0 then error("sfx cues regression failed") end
