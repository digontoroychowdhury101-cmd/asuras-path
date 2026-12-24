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
local steps = fs.readFile("assets/BOSS_STEP_SFX_UPLOADED.json") .. fs.readFile("assets/SFX_APPROVED_155_UPLOADED.json")
for _, cue in SfxCues.BossStep do
	local id, state = string.match(steps, '"cueKey": "' .. cue.Key .. '",%s*"assetId": "([^"]*)".-"moderationState": "(%a*)"')
	check(cue.Key .. " is in the boss-step ledger", id ~= nil)
	check(cue.Key .. " was Approved before it was wired", state == "Approved")
	check(cue.Key .. " carries its ledger id", Audio[cue.Key] == id and string.match(id or "", "^rbxassetid://%d+$") ~= nil)
end

-- The unique-sound batches of 12 Dec (sections 26-28): every row Approved before its id is wired, under its own key.
local ground = fs.readFile("assets/GROUND_STEP_SFX_UPLOADED.json")
local actions = fs.readFile("assets/ACTION_SFX_UPLOADED.json")
for name, text in { ground = ground, actions = actions } do
	local count = 0
	for key, id, state in string.gmatch(text, '"cueKey": "([%w_]+)",%s*"assetId": "([^"]*)".-"moderationState": "(%a*)"') do
		count += 1
		check(key .. " was Approved before it was wired", state == "Approved")
		check(key .. " carries its ledger id", Audio[key] == id and string.match(id, "^rbxassetid://%d+$") ~= nil)
	end
	check("the " .. name .. " ledger lists its batch", count == (if name == "ground" then 6 else 18))
end
for weapon, once in { CalamityBoneCleaver = "Odachi", HeavenPiercingGuandao = "Guandao" } do
	local light, heavy = Audio["Swing_" .. weapon], Audio["Swing_" .. weapon .. "_Heavy"]
	check(weapon .. " swings with its own light and heavy", light ~= nil and heavy ~= nil and light ~= heavy and light ~= Audio["Swing_" .. once])
end
local DEFENDERS = { "Unarmed", "Jian", "Dao", "Guandao", "Odachi", "TwinDaggers", "ChainScythe", "WarFan", "Catalyst",
	"PrayerOfTheDefiled", "CalamityBoneCleaver", "HeavenPiercingGuandao", "CorruptWanderingMonk", "CursedSwordsman",
	"GraveRobberDigger", "SaltRoadBandit", "StairDeserter", "SparringPhantom", "HollowBellWarden", "GraveRobberCaptain",
	"TollCaptain", "DeserterQuartermaster", "GrandmasterShen", "VenerableBaize", "SlumberingTitan", "SovereignWu",
	"TwinSentinels", "AzureWyrm" }
-- Breaks by body (24 Dec); whoever is not named keeps the shatter and the stumble.
local BODY = {
	GuardBreak = { Unarmed = "ClassLight", CorruptWanderingMonk = "ClassLight", CursedSwordsman = "ClassArmoured", StairDeserter = "ClassArmoured",
		DeserterQuartermaster = "ClassArmoured", HollowBellWarden = "ClassArmoured", GrandmasterShen = "Anselm", TwinSentinels = "ClassArmoured",
		VenerableBaize = "ClassBeast", AzureWyrm = "ClassBeast", SlumberingTitan = "ClassHeavy" },
	StanceBreak = { CorruptWanderingMonk = "ClassLight", SaltRoadBandit = "ClassLight", GraveRobberDigger = "ClassLight", CursedSwordsman = "ClassArmoured",
		StairDeserter = "ClassArmoured", DeserterQuartermaster = "ClassArmoured", HollowBellWarden = "ClassArmoured", GrandmasterShen = "Anselm",
		SovereignWu = "Hester", TwinSentinels = "ClassArmoured", VenerableBaize = "ClassBeast", AzureWyrm = "ClassBeast", SlumberingTitan = "ClassHeavy" },
}
local STOCK = { GuardBreak = Audio.GuardBreakShatter, StanceBreak = Audio.StanceBreakStumble }
for kind, bodies in BODY do
	for _, actor in DEFENDERS do
		local want = if bodies[actor] then Audio[kind .. "_" .. bodies[actor]] else STOCK[kind]
		check(kind .. "_" .. actor .. " plays the break of its body", want ~= nil and Audio[kind .. "_" .. actor] == want and (bodies[actor] == nil) == (want == STOCK[kind]))
	end
end
check("the player's posture breaks by armour", Audio.StanceBreak_CinnabarGuard == Audio.StanceBreak_ClassArmoured and Audio.StanceBreak_IronOath == Audio.StanceBreak_ClassArmoured
	and Audio.StanceBreak_AshenPilgrim == nil)
check("Marshal Voss breaks as himself, before the Twins' shared slot", Audio.StanceBreak_Voss ~= nil and Audio.StanceBreak_Bulwark == nil
	and string.find(fs.readFile("src/client/Controllers/GameFeelController.luau"), "table.insert(chain,1,kind..\"_\"..who)", 1, true) ~= nil)
for _, foe in { "CorruptWanderingMonk", "CursedSwordsman", "DeserterQuartermaster", "GraveRobberCaptain", "GraveRobberDigger", "HollowBellWarden", "SaltRoadBandit", "SparringPhantom", "StairDeserter", "TollCaptain" } do
	check(foe .. " blocks and dodges with its own sound", Audio["Block_" .. foe] ~= nil and Audio["Dodge_" .. foe] ~= nil)
end
check("the stock StanceBreak sound is untouched (the named cue's fallback)", Audio.StanceBreak == "rbxassetid://100901454652715")

-- Footstep slices: the same regions as the ledger, in order, inside the clip, never overlapping.
for key, regions in SfxCues.StepRegions do
	local seconds, listed = string.match(ledger .. ground, '"cueKey": "' .. key .. '".-"seconds": ([%d.]+).-"regions": (%b[])')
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
for material, key in { Ground = "StepsDirt", Grass = "StepsGrass", LeafyGrass = "StepsGrass", Sand = "StepsSand", Mud = "StepsMud",
	Wood = "StepsWood", WoodPlanks = "StepsWood", Water = "StepsWater" } do
	check(material .. " plays " .. key, SfxCues.stepKey(material) == key)
end
for _, material in { "Plastic", "SmoothPlastic", "Glass", "Metal", "Neon" } do
	check(material .. " keeps the default sound", SfxCues.stepKey(material) == nil)
end
check("a part's AsuraStepSurface wins over its material (the stilled lake: Glass marked Water)",
	SfxCues.stepKey(SfxCues.surfaceOf("Water", "Glass")) == "StepsWater" and SfxCues.surfaceOf(nil, "Glass") == "Glass"
		and SfxCues.surfaceOf("", "Rock") == "Rock")
check("Footsteps reads the surface attribute before the material",
	string.find(fs.readFile("src/client/Controllers/Footsteps.luau"), 'SfxCues.surfaceOf(hit.Instance:GetAttribute("AsuraStepSurface"), hit.Material.Name)', 1, true) ~= nil)

-- Your jump and landing: a jump always sounds; a landing only after MinAir airborne, never from standing.
check("a jump plays Jump_Player", SfxCues.bodyKey("Jumping", 0, 10) == "Jump_Player")
check("a landing after a real fall plays Land_Player", SfxCues.bodyKey("Landed", 10, 10 + SfxCues.Body.MinAir) == "Land_Player")
check("a kerb-sized drop lands quietly", SfxCues.bodyKey("Landed", 10, 10 + SfxCues.Body.MinAir * 0.5) == nil)
check("a landing with no fall behind it is quiet", SfxCues.bodyKey("Landed", 0, 10) == nil)
check("running plays nothing of the body's", SfxCues.bodyKey("Running", 10, 20) == nil)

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
	SfxCues.MarkGap == 0.3 and has("src/client/Controllers/ThreatMarks.luau", "view.Clock - last < SfxCues.MarkGap"))
check("a mark that comes back while it fades is heard again",
	has("src/client/Controllers/ThreatMarks.luau", "sound(view, entity, root, mark, answer)"))
check("a Deathblow event plays Deathblow in place of the generic hit",
	has("src/client/Controllers/GameFeelController.luau", 'or (kind=="Deathblow" and playSlice(self,"Deathblow",1.0,point))'))
check("ActorPose reports landings, never on a release",
	has("src/client/Controllers/ActorPose.luau", "if not release then\n\t\tsounded(self, leftWas, rightWas)")
		and has("src/client/Controllers/ActorPose.luau", "SfxCues.landed(was, foot)"))
check("a step on the stilled lake leaves rings, for players and for a boss",
	select(2, string.gsub(fs.readFile("src/client/Controllers/Footsteps.luau"), "ripple%(", "")) == 3
		and has("src/server/Services/BossArenas.luau", 'still:SetAttribute("AsuraStepSurface", "Water")'))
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
-- Anselm and the Twins have no markers: a step is read from the foot. This foot lifts 0.3 studs, hangs, and comes down once a second.
do
	local foot, hits = {}, {}
	for frame = 0, 60 * 4 - 1 do
		local t = (frame / 60) % 1
		local height = if t < 0.2 then t / 0.2 * 0.3 elseif t < 0.3 then 0.3 elseif t < 0.4 then 0.3 - (t - 0.3) * 1.5
			elseif t < 0.45 then 0.15 elseif t < 0.55 then 0.15 - (t - 0.45) * 1.5 else 0
		if SfxCues.footLanded(foot, height, 1 / 60) then table.insert(hits, t) end
	end
	check("a walking foot lands once a stride, when it is down and not where it hangs", #hits == 4 and hits[1] > 0.45 and hits[1] < 0.6)
	local still, count = {}, 0
	for frame = 1, 600 do if SfxCues.footLanded(still, 0.02 * math.sin(frame / 20), 1 / 60) then count += 1 end end
	check("a standing boss makes no steps", count == 0)
end
check("Anselm steps only while he walks: his second form floats", SfxCues.BossStep.GrandmasterShen.Phase == 1)
-- A boss special's sound comes from its warning mark, early enough for its peak to meet the hit.
local swingKey, swingAt = SfxCues.bossSwing("TwinSentinels", "Perilous|ThunderQuickstep|100.527")
check("ThunderQuickstep's sound starts 0.527 s before its impact", swingKey == "Swing_TwinSentinels_ThunderQuickstep"
	and math.abs((swingAt or 0) - 100) < 1e-6)
for key, again in SfxCues.SwingAgain do
	local move = string.match(key, "_([^_]+)$")
	local source = fs.readFile("src/shared/BossAttackCatalog.luau")
	check(move .. " sounds on every beat the catalog lands", string.find(source, string.format('move("%s"', move), 1, true) ~= nil
		and (string.find(source, string.format("Pulses = { 0, %s }", table.concat(again, ", ")), 1, true) ~= nil
			or string.find(source, string.format('move%%("%s"[^\n]-Repeats = %d, Interval = %.1f,', move, #again + 1, again[1])) ~= nil and math.abs(again[#again] - again[1] * #again) < 1e-6))
end
check("no mark, no sound", SfxCues.bossSwing("TwinSentinels", nil) == nil and SfxCues.bossSwing(nil, "Heavy|X|1.000") == nil)
for key in SfxCues.SwingLead do check(key .. " is a sound the game holds", (Audio[key] or "") ~= "") end
check("GameFeel plays boss specials from the mark and drops one called off",
	has("src/client/Controllers/GameFeelController.luau", "\n watchBossSwings(self)")
		and has("src/client/Controllers/GameFeelController.luau", 'if model:GetAttribute("AsuraBossAttack")==nil then return end'))
check("bosses never get an ActorPose plant, so a marker is their only step",
	has("src/client/Controllers/FighterAnimations.luau", "entity.Boss or not entity.Snapshot"))
check("Footsteps plays a clip's Sfx marker sound at a boss's range",
	has("src/client/Controllers/Footsteps.luau", 'GetMarkerReachedSignal("Sfx")') and SfxCues.ClipSfx.RollOffMax >= 120)
for _, key in { "Cairn_RockGrow", "Cairn_HammerBite", "Cairn_RipHeave" } do check(key .. " is uploaded for Cairn's Sfx markers", (Audio[key] or "") ~= "") end
check("Footsteps plays the flask, the heal, and the robbers' Dig marker",
	has("src/client/Controllers/Footsteps.luau", 'kind == "HealDrink" then SfxCues.Body.Drink else SfxCues.Body.Heal')
		and has("src/client/Controllers/Footsteps.luau", 'GetMarkerReachedSignal("Dig")')
		and SfxCues.Dig.Key == "GraveDig" and SfxCues.Body.Drink == "HealDrink" and SfxCues.Body.Heal == "HealLand")
check("Footsteps hooks Footfall once per track",
	has("src/client/Controllers/Footsteps.luau", "if watch.Tracks[played] then return end")
		and has("src/client/Controllers/Footsteps.luau", 'GetMarkerReachedSignal("Footfall")'))

print(string.format("sfx cues: %d passed, %d failed", passed, failed))
if failed > 0 then error("sfx cues regression failed") end
