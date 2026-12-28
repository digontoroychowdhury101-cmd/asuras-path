--!nonstrict
-- Skarn's authored flight clips on the client (orchestrator 8 Dec 19:11: "Nothing may move him without a travel clip"). Runs the
-- real BossFlight contract: aloft he hovers or glides and banks into turns, the airborne edge plays take-off and landing, the
-- ground gait is forward only and paced to his paws, and an attack whose windup would freeze him (the Orbit's lap) starts late
-- so its first contact lands at speed 1. Then checks every server move has contacts and BossAnimations wires it.
-- It does not play the clips: the Studio upload and the recorded Play check do that.
-- Run from the project root: lune run tools/test_wyrm_flight.luau
local fs = require("@lune/fs") -- a direct @lune import also puts this suite in lune_compat --all (verify_all)
local Flight = require("../src/shared/BossFlight")
local Rules = require("../src/shared/BossAnimationRules")
local Catalog = require("../src/shared/BossAttackCatalog")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a: number, b: number, tolerance: number?): boolean return math.abs(a - b) <= (tolerance or 1e-6) end

local W = Flight.Looks.AzureWyrm
local SCALE = 5.8 -- BossRoster: Skarn's scale
local resting = W.FlapFor + 0.1 -- seconds into a fast run: the glide half of a flap-glide

-- 1. Aloft: hover, glide, bank, with hysteresis
check("aloft and still, he hovers", Flight.gait("AzureWyrm", true, 0, SCALE, 0, nil, nil) == "Hover")
check("aloft and slow, he still hovers", Flight.gait("AzureWyrm", true, W.GlideAt - 1, SCALE, 0, "Hover", nil) == "Hover")
check("a fast run starts on powered beats", Flight.gait("AzureWyrm", true, 60, SCALE, 0, "Hover", nil, 0, 0) == "FlyForward")
check("a fast run then rests on a glide (flap-glide)", Flight.gait("AzureWyrm", true, 60, SCALE, 0, "FlyForward", nil, 0, W.FlapFor + 0.1) == "Glide"
	and Flight.gait("AzureWyrm", true, 60, SCALE, 0, "Glide", nil, 0, W.FlapFor + W.GlideFor + 0.1) == "FlyForward")
check("the flap-glide works in whole beats", W.FlapFor % W.Beat == 0 and W.GlideFor % W.Beat == 0)
check("a slowing glide beats again, then hovers", Flight.gait("AzureWyrm", true, W.GlideStand + 1, SCALE, 0, "Glide", nil) == "FlyForward"
	and Flight.gait("AzureWyrm", true, W.GlideStand - 1, SCALE, 0, "Glide", nil) == "Hover")
-- powered flight (creator, 10 Dec): a cruise beats its wings; a fast run or a descent locks them into a glide
check("a level cruise flies on powered beats", Flight.gait("AzureWyrm", true, 30, SCALE, 0, "Hover", nil, 0) == "FlyForward")
check("a climb at cruise speed keeps beating", Flight.gait("AzureWyrm", true, 30, SCALE, 0, "FlyForward", nil, 12) == "FlyForward")
check("a descent glides at any travel speed", Flight.gait("AzureWyrm", true, 30, SCALE, 0, "FlyForward", nil, -(W.DiveVy + 1)) == "Glide")
check("a fast glide holds above its hold speed", Flight.gait("AzureWyrm", true, W.GlideFastHold + 1, SCALE, 0, "Glide", nil, 0, resting) == "Glide"
	and Flight.gait("AzureWyrm", true, W.GlideFastHold - 1, SCALE, 0, "Glide", nil, 0, resting) == "FlyForward")
check("forward flight hovers below its stand speed", Flight.gait("AzureWyrm", true, W.GlideStand - 1, SCALE, 0, "FlyForward", nil, 0) == "Hover")
check("an unregistered FlyForward falls back to the hover", Flight.Fallback.FlyForward == "Hover")
-- the Orbit's lap: 60 studs/s round a 200-stud circle is 0.3 rad/s, about 17 degrees a second. The creator saw this lap as
-- still wings (W29c2, 10 Dec: GlideBankRight for 38.8 of 90 s), so it now beats into the turn, then rests on a banked glide.
local lap = 60 / 200
check("the orbit's lap beats into its turn", Flight.gait("AzureWyrm", true, 60, SCALE, lap, "Glide", nil, 0, 0) == "FlyBankLeft"
	and Flight.gait("AzureWyrm", true, 60, SCALE, -lap, "Glide", nil, 0, 0) == "FlyBankRight")
check("the orbit's lap rests on a banked glide", Flight.gait("AzureWyrm", true, 60, SCALE, lap, "FlyBankLeft", nil, 0, resting) == "GlideBankLeft"
	and Flight.gait("AzureWyrm", true, 60, SCALE, -lap, "FlyBankRight", nil, 0, resting) == "GlideBankRight")
check("a twitch of yaw does not bank him", Flight.gait("AzureWyrm", true, 60, SCALE, math.rad(W.BankAt - 2), "Glide", nil, 0, resting) == "Glide")
check("a bank holds through a slackening turn", Flight.gait("AzureWyrm", true, 60, SCALE, math.rad(W.BankHold + 1), "GlideBankLeft", nil, 0, resting) == "GlideBankLeft"
	and Flight.gait("AzureWyrm", true, 60, SCALE, math.rad(W.BankHold - 1), "GlideBankLeft", nil, 0, resting) == "Glide")
check("a slow turn beats round it", Flight.gait("AzureWyrm", true, 30, SCALE, lap, "FlyForward", nil, 0, 20) == "FlyBankLeft")
check("a diving turn glides", Flight.gait("AzureWyrm", true, 30, SCALE, lap, "FlyBankLeft", nil, -(W.DiveVy + 1), 0) == "GlideBankLeft")
check("a change between beating clips keeps the stroke", Flight.Beating.Hover and Flight.Beating.FlyForward and Flight.Beating.FlyBankLeft
	and Flight.Beating.FlyBankRight and Flight.Beating.Glide and Flight.Beating.GlideBankLeft and Flight.Beating.GlideBankRight) -- the glides beat too (creator, 11 Dec)

-- 2. The airborne edge
check("leaving the ground plays the take-off", Flight.gait("AzureWyrm", true, 0, SCALE, 0, nil, 0.2) == "Takeoff")
check("the take-off gives way to the hover", Flight.gait("AzureWyrm", true, 0, SCALE, 0, "Takeoff", W.Takeoff + 0.05) == "Hover")
check("touching down plays the landing", Flight.gait("AzureWyrm", false, 0, SCALE, 0, "Hover", 0.1) == "Land")
check("after the landing he stands", Flight.gait("AzureWyrm", false, 0, SCALE, 0, "Land", W.Land + 0.05) == nil)

-- 3. The ground: forward only, paws paced to the root
local walkSpeed = W.Ground.WalkForward * SCALE
check("on the ground and still, nothing plays", Flight.gait("AzureWyrm", false, 0.2, SCALE, 0, nil, nil) == nil)
local a1, r1 = Flight.gait("AzureWyrm", false, walkSpeed, SCALE, 0, nil, nil)
check("a walking pace walks at rate 1", a1 == "WalkForward" and near(r1, 1, 1e-6))
local a2, r2 = Flight.gait("AzureWyrm", false, 22.4, SCALE, 0, nil, nil) -- BossRoster: the server's top WalkSpeed for him
check("his top ground speed lopes inside the rate cap", a2 == "RunForward" and r2 < Rules.GaitRate.Max and r2 > Rules.GaitRate.Min)
check("the lope holds down past the walk threshold", Flight.gait("AzureWyrm", false, walkSpeed * 1.45, SCALE, 0, "RunForward", nil) == "RunForward"
	and Flight.gait("AzureWyrm", false, walkSpeed * 1.45, SCALE, 0, "WalkForward", nil) == "WalkForward")
check("a look not listed has no flight gait", Flight.gait("IronBull", true, 30, 1, 0, nil, nil) == nil)

-- 4. Deferred starts
local now = 50
check("the Orbit's 20 s lap defers its clip to one contact before the lap's end", near(Flight.deferredStart("AzureWyrm", "Orbit", now + 21, now) :: number, now + 20))
local _, speed, hold = Rules.startPlan(W.Contacts.Orbit[1], W.Contacts.Orbit[1])
check("a deferred clip starts on time at speed 1", near(speed, 1) and near(hold, 0))
check("a readable windup starts at once", Flight.deferredStart("AzureWyrm", "WingSweep", now + 1.15, now) == nil
	and Flight.deferredStart("AzureWyrm", "DescendingThunder", now + 1.6, now) == nil)
check("an unlisted look never defers", Flight.deferredStart("SlumberingTitan", "Strike", now + 30, now) == nil)
-- w35 (14 Dec): the 0.1 s fade snapped the wings from the gait's stroke; the deferred fade must be long and end before the dive
check("a deferred attack fades in long and ends before its contact", Flight.DeferFade >= 0.3 and Flight.DeferFade < W.Contacts.Orbit[1] * 0.5)

-- 5. The contract covers the server's moves (wyrm_export.py checks it against the clip manifest, outside this snapshot)
for _, move in Catalog.Wyrm do
	check("Skarn's " .. move.Id .. " has authored contacts", W.Contacts[move.Id] ~= nil)
end
check("each first contact sits on the move's windup or later", (function()
	for _, move in Catalog.Wyrm do
		local c = W.Contacts[move.Id]
		if c and c[1] + 1e-6 < math.min(move.Windup, 1.0) then return false end
	end
	return true
end)())

-- The server anchors him for the two sweeps he makes standing on his paws too: anchored alone is not aloft
do
	local s = Flight.standing(nil, "Tail", true)
	check("a tail sweep stands, though he is anchored", s and Flight.standing(false, "WingSweep", true))
	s = Flight.standing(s, nil, true)
	check("he still stands while the anchor outlives the move's name", s)
	check("and flies again as soon as a flying move follows", not Flight.standing(s, "Leap", true))
	check("a flight whose name is cleared first is still a flight", not Flight.standing(false, nil, true) and not Flight.standing(nil, nil, true))
	check("let go of, he is simply on the ground", not Flight.standing(true, nil, false))
end

-- 6. BossAnimations wires it
local client = fs.readFile("src/client/Controllers/BossAnimations.luau")
check("the gait layer asks BossFlight for a flying look", string.find(client, "Flight.gait(look, airborne", 1, true) ~= nil)
check("a beating clip after the take-off starts where the take-off's stroke ends", string.find(client, 'gait.Action == "Takeoff" and Flight.Beating[action :: string] then flying.TakeoffBeat', 1, true) ~= nil
	and W.TakeoffBeat > 0 and W.TakeoffBeat < W.Beat)
check("a dead wyrm anchored on the floor is not aloft (no hover over his corpse)", string.find(client, '(root.Anchored and state ~= "KO" and not gait.Standing)', 1, true) ~= nil and string.find(client, "Anchored and humanoid.Health", 1, true) == nil)
check("a flight clip loops unless it is an edge", string.find(client, 'action ~= "Takeoff" and action ~= "Land"', 1, true) ~= nil)
check("a flight gait never borrows a Strike", string.find(client, "local function flightClip", 1, true) ~= nil)
check("the gait layer passes his climb rate and travel time", string.find(client, "gait.EdgeAt then clock - gait.EdgeAt else nil, gait.Vy,", 1, true) ~= nil
	and string.find(client, "if gait.TravelSince then clock - gait.TravelSince else nil)", 1, true) ~= nil)
check("a change between beating clips carries the stroke's phase", string.find(client, "gait.Track.TimePosition % flying.Beat", 1, true) ~= nil
	and string.find(client, "if carry then track.TimePosition = carry end", 1, true) ~= nil)
check("a flight action falls back while its clip is missing", string.find(client, "Flight.Fallback[action :: string]", 1, true) ~= nil)
-- Skarn's clip-timed sounds (Shared.WyrmSounds; client WyrmSoundPlayer)
local Sounds = require("../src/shared/WyrmSounds")
check("a cue sounds when the clip passes its time", Sounds.crossed(1.1, 1.3, 1.2, 2.4) and not Sounds.crossed(1.2, 1.3, 1.2, 2.4)
	and not Sounds.crossed(0.5, 1.0, 1.2, 2.4))
check("a cue sounds across a loop's wrap", Sounds.crossed(2.35, 0.05, 0.0, 2.4) and Sounds.crossed(2.3, 0.1, 2.38, 2.4)
	and not Sounds.crossed(2.3, 0.1, 1.2, 2.4))
local beatsOk = true
for _, name in { "Hover", "FlyForward", "FlyBankLeft", "FlyBankRight", "Glide", "GlideBankLeft", "GlideBankRight" } do
	local beat = false
	for _, c in Sounds.Cues[name] do if c.Key == "WingBeat" and math.abs(c.At % 2.4 - 1.2) < 1e-6 then beat = true end end
	beatsOk = beatsOk and beat
end
check("every beating clip's wing-beat sounds mid-downstroke (1.2 s of the 2.4 s beat)", beatsOk)
-- the action clips' airborne strokes and paw landings each sound, inside the clip (15 Dec; lengths from wyrm_clips.py)
local strokesOk = true
for name, want in { StormVanish = { 4.3, 2, 0 }, HeavenlyBreathRun = { 6.85, 3, 1 }, AzureTail = { 2.4, 1, 1 }, DescendingThunder = { 4.0, 0, 1 },
	Orbit = { 4.8, 0, 1 } } do -- the Orbit's strokes are DiveBeat variants (checked below); its dive lands at 2.267 s
	local beats, lands = 0, 0
	for _, c in Sounds.Cues[name] do
		strokesOk = strokesOk and c.At >= 0 and c.At < want[1]
		if c.Key == "WingBeat" or c.Key == "Skarn_WingBeatCruise" or c.Key == "Skarn_TakeoffBeat" then beats += 1 end
		if c.Key == "Skarn_LandImpact" then lands += 1 end
	end
	strokesOk = strokesOk and beats == want[2] and lands == want[3]
end
check("the action clips' wing strokes and landings sound inside their clips", strokesOk)
local keysOk = true
for _, cues in Sounds.Cues do for _, c in cues do
	keysOk = keysOk and (Sounds.Variants[c.Key] ~= nil or string.sub(c.Key, 1, 6) == "Skarn_")
end end
check("every cue names one of Skarn's own slots (no borrowed sound)", keysOk)
-- His steps, lope landings and dive beats (approved 18 Dec): varied, timed to the take's peak, silent until uploaded
math.randomseed(7)
local varied = true
for _, live in { Sounds.Variants.Footfall, Sounds.Variants.DiveBeat, Sounds.Variants.LopeLand } do
	local last, used, n = nil, {}, 0
	for _ = 1, 400 do
		local k = Sounds.pick(live, last, math.random())
		varied = varied and k ~= last and table.find(live, k) ~= nil
		if not used[k] then used[k] = true; n += 1 end
		last = k
	end
	varied = varied and n == #live
end
check("a step, lope landing or dive beat never plays the same take twice in a row, and every take plays", varied)
check("one uploaded take plays every time; none uploaded plays nothing (today's sound stays)",
	Sounds.pick({ "Skarn_Footfall_2" }, "Skarn_Footfall_2", 0.9) == "Skarn_Footfall_2" and Sounds.pick({}, nil, 0.5) == nil)
check("a take starts its lead early so its peak meets the plant", math.abs(Sounds.startAt(0.3, "Skarn_Footfall_3", 1.1, true) - 0.183) < 1e-9
	and math.abs(Sounds.startAt(0, "Skarn_LopeLand_2", 0.7, true) - 0.544) < 1e-9 and Sounds.startAt(0.05, "Skarn_DiveBeat_1", 4.8, false) == 0)
local plants = true
for name, want in { WalkForward = { Footfall = { 0, 0.3, 0.567, 0.833 } }, RunForward = { LopeLand = { 0 }, Footfall = { 0.333, 0.367 } },
	Orbit = { DiveBeat = { 0.37, 1.1, 1.53 } } } do
	for key, times in want do
		local got = {}
		for _, c in Sounds.Cues[name] do if c.Key == key then table.insert(got, c.At) end end
		plants = plants and #got == #times
		for i, t in times do plants = plants and got[i] ~= nil and math.abs(got[i] - t) < 1e-6 end
	end
end
for _, takes in { Sounds.Variants.Footfall, Sounds.Variants.LopeLand, Sounds.Variants.DiveBeat } do
	for _, k in takes do plants = plants and (Sounds.Lead[k] or -1) >= 0 and Sounds.Lead[k] < 0.2 end
end
check("the walk's four paw plants, the lope's landing and fore plants and the dive's strokes each sound", plants)
check("the boss sync plays Skarn's sounds", string.find(client, 'WyrmSoundPlayer.step(model)', 1, true) ~= nil)
check("a light hit leaves the flying beat running", string.find(client, 'local flinch = flying ~= nil and reacted[model] == "Hitstun"', 1, true) ~= nil
	and string.find(client, 'not (flying and string.find(entry.Key, "_HitLight", 1, true))', 1, true) ~= nil)
check("a long windup waits for its deferred start", string.find(client, "Flight.deferredStart(look, action, impact", 1, true) ~= nil)
check("a deferred start fades in over DeferFade", string.find(client, "play(model, due.Action, due.Kind, due.Impact, nil, Flight.DeferFade)", 1, true) ~= nil
	and string.find(client, "track:Play(fade or 0.1, 1,", 1, true) ~= nil)
check("an attack's contacts fall back to BossFlight", string.find(client, "Flight.contacts(look, action)", 1, true) ~= nil)
check("a reaction drops a waiting attack", string.find(client, 'if reaction or state == "KO" then%s+pending%[model%] = nil') ~= nil)

-- StormVanish sends no Telegraph (no damage, no warning), so its depart cue must start his authored clip (w29q, 11 Dec 2026:
-- the 4.3 s vanish never played; the rise ran on Hover and the arrival on Land).
local cues = fs.readFile("src/client/Controllers/InterfaceController.luau")
local attacks = fs.readFile("src/server/Services/BossAttackService.luau")
check("the StormVanish depart cue starts his clip", string.find(cues, 'or (cue.Kind == "BossTeleport" and data.stage == "depart") or', 1, true) ~= nil)
-- The Orbit's lap sends no Telegraph: its BossOrbit cue (impact = the lap's finish) must reach the clip, or the dive
-- Telegraph is taken as the first contact and the strike pose plays 2.5 s after he lands (w29s, 11 Dec 2026).
check("the Orbit's lap cue defers its clip onto the lap's end", string.find(cues, 'or cue.Kind == "BossOrbit") then', 1, true) ~= nil
	and string.find(cues, 'data.move, data.kind, data.impact or data.finish, data.ends)', 1, true) ~= nil
	and string.find(attacks, 'Characters.Cue("BossOrbit", id, { move = a.Id, start = now, finish = current.Impact', 1, true) ~= nil)
local deferred = Flight.deferredStart("AzureWyrm", "Orbit", now + 20, now) :: number
check("the dive cue then retimes the playing clip to the strike", near(deferred, now + 19)
	and Rules.contactFor(Flight.contacts("AzureWyrm", "Orbit") :: { number }, 1.3) == 2)
-- A first play froze on frame 0 for 0.45-1.0 s while the clip downloaded, and its contact landed that late (w29s): every
-- boss preloads this phase's attacks as well as the next phase's.
check("this phase's attack clips are preloaded", string.find(client, "for _, action in Rules.slots(look, phase) do queue(phase, action) end", 1, true) ~= nil
	and string.find(client, 'or model:GetAttribute("AsuraBossPhases") ~= 2 or', 1, true) == nil)
check("only StormVanish sends a depart teleport", select(2, string.gsub(attacks, '"BossTeleport", current, w, root, current.Impact, "depart"', "")) == 1
	and select(2, string.gsub(fs.readFile("src/server/Services/BossTactics.luau"), 'stage = "depart"', "")) == 0)

print(string.format("test_wyrm_flight: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_wyrm_flight failed") end
