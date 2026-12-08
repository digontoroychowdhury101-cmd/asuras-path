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

-- 1. Aloft: hover, glide, bank, with hysteresis
check("aloft and still, he hovers", Flight.gait("AzureWyrm", true, 0, SCALE, 0, nil, nil) == "Hover")
check("aloft and slow, he still hovers", Flight.gait("AzureWyrm", true, W.GlideAt - 1, SCALE, 0, "Hover", nil) == "Hover")
check("aloft and travelling, he glides", Flight.gait("AzureWyrm", true, 60, SCALE, 0, "Hover", nil) == "Glide")
check("a glide holds down to its stand speed", Flight.gait("AzureWyrm", true, W.GlideStand + 1, SCALE, 0, "Glide", nil) == "Glide"
	and Flight.gait("AzureWyrm", true, W.GlideStand - 1, SCALE, 0, "Glide", nil) == "Hover")
-- the Orbit's lap: 60 studs/s round a 200-stud circle is 0.3 rad/s, about 17 degrees a second
local lap = 60 / 200
check("the orbit's lap banks him into its turn", Flight.gait("AzureWyrm", true, 60, SCALE, lap, "Glide", nil) == "GlideBankLeft"
	and Flight.gait("AzureWyrm", true, 60, SCALE, -lap, "Glide", nil) == "GlideBankRight")
check("a twitch of yaw does not bank him", Flight.gait("AzureWyrm", true, 60, SCALE, math.rad(W.BankAt - 2), "Glide", nil) == "Glide")
check("a bank holds through a slackening turn", Flight.gait("AzureWyrm", true, 60, SCALE, math.rad(W.BankHold + 1), "GlideBankLeft", nil) == "GlideBankLeft"
	and Flight.gait("AzureWyrm", true, 60, SCALE, math.rad(W.BankHold - 1), "GlideBankLeft", nil) == "Glide")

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

-- 6. BossAnimations wires it
local client = fs.readFile("src/client/Controllers/BossAnimations.luau")
check("the gait layer asks BossFlight for a flying look", string.find(client, "Flight.gait(look, airborne", 1, true) ~= nil)
check("a flight clip loops unless it is an edge", string.find(client, 'action ~= "Takeoff" and action ~= "Land"', 1, true) ~= nil)
check("a flight gait never borrows a Strike", string.find(client, "local function flightClip", 1, true) ~= nil)
check("a long windup waits for its deferred start", string.find(client, "Flight.deferredStart(look, action, impact", 1, true) ~= nil)
check("an attack's contacts fall back to BossFlight", string.find(client, "Flight.contacts(look, action)", 1, true) ~= nil)
check("a reaction drops a waiting attack", string.find(client, 'if reaction or state == "KO" then pending[model] = nil end', 1, true) ~= nil)

print(string.format("test_wyrm_flight: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_wyrm_flight failed") end
