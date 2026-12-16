--!nonstrict
-- The new opening's first slice (OpeningRules, OpeningService, OpeningController), offline:
--   1. the switch is off by default, so today's prologue and tutorial run unchanged;
--   2. every on-screen line is 12 words or fewer;
--   3. only a newcomer who has not finished it is due;
--   4. the loan derives endgame stats far above a new character's;
--   5. the duel ends at 90 s, or after 40 s once a fighter is held at the floor;
--   6. the loan never reaches the save: every hook answered for a loaned player leaves the profile byte-equal and
--      opens no transaction, while other players keep the base hooks;
--   7. the wiring: the story flag is the service's only write and comes after the loan is gone, the tutorial ignores
--      a player inside the opening, the funnel moves training up only while the switch is on, the client and server
--      start it, and default.project.json places the three files;
--   8. the grey-box choice before the duel (lower the blade once, then the cut; replays offer only the cut).
-- Run from the project root: python3 tools/lune_compat.py tools/test_opening_rules.luau
local fs = require("@lune/fs")
local Rules = require("../src/shared/OpeningRules")
local Store = require("../src/server/ProfileStore")

local passed, failed = 0, 0
local function check(name: string, ok: any)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
-- A byte-exact dump of a table with sorted keys, so two profiles compare as text.
local function dump(v: any): string
	if type(v) ~= "table" then return type(v) .. ":" .. tostring(v) end
	local keys = {}
	for k in v do table.insert(keys, k) end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local out = {}
	for _, k in keys do table.insert(out, tostring(k) .. "=" .. dump(v[k])) end
	return "{" .. table.concat(out, ",") .. "}"
end

-- 1. the switch
check("switch off by default", Rules.Enabled == false)
check("off without the Studio attribute", not Rules.enabled(nil) and not Rules.enabled(false) and not Rules.enabled("true"))
check("Studio attribute turns it on", Rules.enabled(true))

-- 2. lines
local lines = { Rules.Lines.Duel, Rules.Lines.Fall, Rules.Lines.Thread, Rules.Lines.Wake, Rules.Lines.Skip }
for _, l in Rules.Lines.Cutscene do table.insert(lines, l) end
local W = Rules.Lines.Warden
for _, l in { W.StepIn, W.Lowered[1], W.Lowered[2], W.Cut, W.Last } do table.insert(lines, l) end
for _, l in lines do
	local words = 0
	for _ in string.gmatch(l, "%S+") do words += 1 end
	check("12 words or fewer: " .. l, words >= 1 and words <= 12)
end

-- 3. who is due
local fresh = Store.DefaultSouls("Altar_SanctuaryBonfire")
check("a newcomer is due", Rules.due(fresh))
local done = Store.DefaultSouls("Altar_SanctuaryBonfire"); done.world.story[Rules.Flag] = true
check("finished: not due", not Rules.due(done))
local kindled = Store.DefaultSouls("Altar_SanctuaryBonfire"); kindled.world.altars.Altar_MonasteryGate = true
check("kindled past the Primal Bonfire: not due", not Rules.due(kindled))
local fought = Store.DefaultSouls("Altar_SanctuaryBonfire"); fought.world.bosses.GrandmasterShen = true
check("a sovereign down: not due", not Rules.due(fought))
check("no record: not due", not Rules.due(nil))

-- 4. the loaned kit
local base, loan = Store.DeriveStats(fresh), Store.DeriveStats(Rules.loanView())
check("loan HP well above a new character's", loan.MaxHP >= base.MaxHP * 1.3)
check("loan stamina above", loan.MaxStamina > base.MaxStamina)
check("loan wears armour", loan.Protection > 0 and loan.PostureCapacity > base.PostureCapacity)
check("loan hits harder", loan.StrengthScale > base.StrengthScale and loan.DexterityScale > base.DexterityScale)
check("loan has the signature finisher", loan.SignatureFinisher == true)
for name, value in Rules.Loan.Attributes do
	check("loan attribute in range: " .. name, value >= 10 and value <= Store.AttributeMax)
end
check("loan reinforcement within the cap", Rules.Loan.Reinforce <= Store.ReinforceMax)

-- 5. the duel's end
check("duel runs before 40 s", not Rules.duelOver(39, true, true))
check("duel ends at 90 s", Rules.duelOver(90, false, false))
check("duel ends after 40 s at the floor", Rules.duelOver(41, false, true) and Rules.duelOver(41, true, false))
check("duel goes on after 40 s above the floor", not Rules.duelOver(60, false, false))

-- 6. the loan never reaches the save
local profile = { souls = Store.DefaultSouls("Altar_SanctuaryBonfire"), Essence = 0 }
local transactions = 0
local function write(fn) transactions += 1; fn(profile) end
local baseHooks = {
	Stats = function(_id) return base end,
	Loadout = function(_id) return "Jian", "Unarmed" end,
	CanEquip = function(_id, weapon) return weapon == "Jian" end,
	Rest = function(_id) write(function(p) p.souls.world.activeAltar = "Altar_MonasteryGate" end); return true, "Rested" end,
	Heal = function(_id) write(function(p) p.souls.inventory.elixirs.charges -= 1 end); return true, "Healed" end,
	Interact = function(_id) write(function(p) p.souls.world.altars.Altar_MonasteryGate = true end); return true, "Kindled" end,
	LevelUp = function(_id, attribute) write(function(p) p.souls.attributes[attribute] += 1 end); return true, "Levelled" end,
	Swap = function(_id) write(function(p) p.souls.inventory.mainhand = "Unarmed" end); return true, "Swapped" end,
	Travel = function(_id, altar) write(function(p) p.souls.world.activeAltar = altar end); return true, "Travelled" end,
	Skip = function(_id) write(function(p) p.souls.world.tutorial.Skipped = true end); return true, "Skipped" end,
	RespawnPoint = function(_id) return nil end,
}
local loans = { [1] = { Stats = loan } }
local hooks = Rules.wrap(baseHooks, function(id) return loans[id] end)
local before = dump(profile)
check("loaned Stats come from the loan", hooks.Stats(1) == loan)
local main, off = hooks.Loadout(1)
check("loaned Loadout is the loan's", main == Rules.Loan.Main and off == Rules.Loan.Off)
check("loaned CanEquip: loan weapons only", hooks.CanEquip(1, "Jian") and hooks.CanEquip(1, "Dao") and not hooks.CanEquip(1, "Odachi"))
for _, name in Rules.Refused do
	local ok, reason = hooks[name](1, if name == "LevelUp" then "Vigor" elseif name == "Travel" then "Altar_MonasteryGate" else nil)
	check("loaned " .. name .. " refused", ok == false and reason == "Opening")
end
check("loan: no transaction opened", transactions == 0)
check("loan: profile byte-equal before and after", dump(profile) == before)
check("RespawnPoint untouched", hooks.RespawnPoint == baseHooks.RespawnPoint)
-- after the loan ends the same player gets the base hooks again
loans[1] = nil
check("after the loan: base Stats", hooks.Stats(1) == base)
local ok = hooks.Heal(1)
check("after the loan: saving hooks run again", ok == true and transactions == 1)
check("other players keep the base hooks", hooks.CanEquip(2, "Jian") and not hooks.CanEquip(2, "Dao") and hooks.Stats(2) == base)
local bare = Rules.wrap({}, function() return nil end)
check("a missing CanEquip still allows every weapon", bare.CanEquip(2, "Odachi") == true and bare.Rest == nil)

-- 7. wiring
local service = fs.readFile("src/server/Services/OpeningService.luau")
local _, writes = string.gsub(service, "Persistence%.Transaction", "")
check("the story flag is the service's only write", writes == 1)
local cleared, flagged = string.find(service, "loans%[id%] = nil", 1), string.find(service, "Persistence%.Transaction", 1)
check("the flag is written after the loan is gone", cleared and flagged and cleared < flagged)
check("a replay writes no flag", string.find(service, "if not run.Replay then", 1, true) ~= nil)
check("both fighters held above 0 HP", string.find(service, "KOProtected = on", 1, true) ~= nil)
check("hooks wrapped only once a loan begins", string.find(service, "if not base then", 1, true) ~= nil)
local tutorial = fs.readFile("src/server/Services/TutorialService.luau")
local _, guards = string.gsub(tutorial, "GetAttribute%(Opening%.Beat%)", "")
check("tutorial ignores a player inside the opening", guards == 2)
-- 15 Dec: the beat once shared "AsuraOpening" with WorldService's milestone mirror ("" for a newcomer, truthy), which
-- hid every player's HUD and stopped two tutorial steps counting, even with the switch off.
local world = fs.readFile("src/server/Services/WorldService.luau")
local mirror = string.match(world, 'SetAttribute%("([%w_]+)", Progression%.milestones')
check("the milestone mirror is found", mirror ~= nil)
check("the beat attribute is not the milestone mirror's", Rules.Beat ~= mirror, mirror)
for _, path in { "src/server/Services/TutorialService.luau", "src/server/Services/OpeningService.luau", "src/client/Controllers/OpeningController.luau" } do
	check(path .. " reads the beat only through OpeningRules.Beat", string.find(fs.readFile(path), 'Attribute%a*%("' .. (mirror or "AsuraOpening") .. '"%)') == nil)
end
local telemetry = fs.readFile("src/server/Services/Telemetry.luau")
check("funnel: training moves up only while on", string.find(telemetry, "if Opening.enabled(workspace:GetAttribute(Opening.Attribute)) then n + Opening.TrainingOffset else n", 1, true) ~= nil)
check("funnel: opening steps logged", string.find(telemetry, "function Telemetry.openingStep", 1, true) ~= nil)
local funnelSteps = {}
for _, n in Rules.Funnel do table.insert(funnelSteps, n) end
table.sort(funnelSteps)
check("opening funnel sits below training", funnelSteps[#funnelSteps] <= Rules.TrainingOffset)
local server = fs.readFile("src/server/Bootstrap.server.luau")
check("server starts it", string.find(server, "WaitForChild(\"OpeningService\", 10)", 1, true) ~= nil)
local client = fs.readFile("src/client/Bootstrap.client.luau")
check("client starts it", string.find(client, "Opening.Start(ui, camera)", 1, true) ~= nil)
check("the byte-equal snapshot leaves out only the save stamp", string.find(service, "record.lastSaveTime = nil", 1, true) ~= nil and string.find(service, "table.clone(Persistence.Get(userId))", 1, true) ~= nil)
check("cinematic beats hide the HUD, the duel shows it", string.find(fs.readFile("src/client/Controllers/OpeningController.luau"), 'local wanted = beat ~= nil and beat ~= "Duel"', 1, true) ~= nil)
check("client asks to begin after the cards", string.find(client, "if ui.OpeningNext then Opening.request(\"Begin\") end", 1, true) ~= nil)
check("Respite replays it while on", string.find(client, "Opening.request, \"Replay\"", 1, true) ~= nil)
check("prologue skips its banner when the opening follows", string.find(fs.readFile("src/client/Controllers/PrologueController.luau"), "if story and not ui.OpeningNext then", 1, true) ~= nil)
local project = fs.readFile("default.project.json")
for _, path in { "src/shared/OpeningRules.luau", "src/server/Services/OpeningService.luau", "src/client/Controllers/OpeningController.luau" } do
	check("project places " .. path, string.find(project, '"$path": "' .. path .. '"', 1, true) ~= nil)
end

-- 8. Staging (15 Dec, the first sample hid the Warden behind the player in every shot): each authored shot frames who it
-- is for, the player never stands between the eye and the Warden, and the duel shows only the fight's HUD.
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
-- shot builds Vector3s, which this runtime only has through the shim, so the shots run from a copy loaded with it.
local Shots = (require("@lune/luau") :: any).load(fs.readFile("src/shared/OpeningRules.luau"), { debugName = "OpeningRules",
	environment = { Vector3 = Vector3, table = table, math = math, type = type, next = next, pairs = pairs } })()
-- In shot: `degrees` across and at most 24 up or down (52-degree vertical field; 33 across fits a 4:3 screen).
local function within(eye: Vector3, focus: Vector3, point: Vector3, degrees: number): boolean
	local forward = (focus - eye).Unit
	local right = forward:Cross(Vector3.new(0, 1, 0)).Unit
	local up, v = right:Cross(forward), point - eye
	local ahead = v:Dot(forward)
	return ahead > 0 and math.deg(math.atan(math.abs(v:Dot(right)) / ahead)) <= degrees
		and math.deg(math.atan(math.abs(v:Dot(up)) / ahead)) <= math.min(degrees, 24)
end
local function blocks(eye: Vector3, target: Vector3, body: Vector3): boolean -- body (a 1.5-stud capsule) on the sightline
	local line = target - eye
	local along = (body - eye):Dot(line.Unit)
	if along <= 0 or along >= line.Magnitude then return false end
	return ((body - eye) - line.Unit * along).Magnitude < 1.5
end
local framed = true
for _, d in { Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(0.6, 0, 0.8) } do
	local p = Vector3.new(-2200, 120, -1473)
	local f = p + d * Rules.Arena.Gap
	for _, t in { 0, 0.5, 1 } do
		local eye, focus = Shots.shot("Warden", p, d, t)
		framed = framed and within(eye, focus, f + Vector3.new(0, 1, 0), 20)
		for _, h in { 0, 1.5, 3 } do framed = framed and not blocks(eye, f + Vector3.new(0, 1.5, 0), p + Vector3.new(0, h, 0)) end
		eye, focus = Shots.shot("Pair", p, d, t)
		for _, q in { p, f } do for _, h in { -3, 2 } do framed = framed and within(eye, focus, q + Vector3.new(0, h, 0), 33) end end
		eye, focus = Shots.shot("Thread", p, d, t)
		framed = framed and within(eye, focus, p + Vector3.new(0, Rules.Lift * t, 0), 24)
	end
	local eye, focus = Shots.shot("Fall", p, d, 0)
	for _, q in { p, p + d * 5 } do for _, h in { -3, 2 } do framed = framed and within(eye, focus, q + Vector3.new(0, h, 0), 33) end end -- both bodies
end
check("shots frame their subject and the player never hides the Warden", framed)
local controller = fs.readFile("src/client/Controllers/OpeningController.luau")
for _, needle in { 'film("Warden"', 'film("Pair"', 'film("Fall"', 'film("Thread"', 'ui.OpeningDuel = beat == "Duel"', 'skip.Visible = beat ~= nil and beat ~= "Wake"', "Fate.Color", "Fate.Width", "Fate.Light" } do
	check("controller: " .. needle, string.find(controller, needle, 1, true) ~= nil)
end
check("the road's fate thread hides through the opening", string.find(fs.readFile("src/client/Controllers/FateThreadController.client.luau"), "player:GetAttribute(Opening.Beat) ~= nil", 1, true) ~= nil)
check("the duel uses the game's lock-on on the Warden", string.find(controller, "camera:SetLock(id)", 1, true) ~= nil and string.find(service, "player:SetAttribute(Rules.Foe, run.Friend)", 1, true) ~= nil)
check("the stand-in wears the borrowed look, not a bare white rig", string.find(service, "dress(run.Friend)", 1, true) ~= nil and string.find(service, "BodyColor", 1, true) == nil)
check("the fall is lit, not black", string.find(controller, "lantern(root.Position", 1, true) ~= nil)
check("both fall on live Death clips and hold limp through the lift", string.find(controller, 'slump(player.Character, "Player")', 1, true) ~= nil
	and string.find(controller, 'slump(warden and warden.Model, "Warden")', 1, true) ~= nil and string.find(controller, "t.TimePosition = t.Length - 0.04", 1, true) ~= nil and string.find(controller, "AdjustSpeed", 1, true) == nil)
check("the thread hangs from the chest, the sword out of the hand", string.find(controller, '"UpperTorso"', 1, true) ~= nil and string.find(controller, "sword(false)", 1, true) ~= nil)
check("the duel widens the lock-on's own shoulder and gives it back", string.find(controller, "camera.Shoulder = Rules.DuelShoulder", 1, true) ~= nil and string.find(controller, "camera.Shoulder = math.sign(camera.Shoulder)", 1, true) ~= nil)
check("the thread has no colour of its own", string.find(controller, "Color3.fromRGB", 1, true) == nil)
check("the Qi plate shows the loan's maximum, then the player's", select(2, string.gsub(service, 'SetAttribute%("AsuraMaxQi"', "")) == 2)
check("the wake restores the player's own body (no duel ceiling left)", string.find(service, "Characters.RestoreFighter(id)", 1, true) ~= nil)

-- 8. the grey-box choice before the duel: lowering the blade is honoured once, then the hand goes back to the hilt;
--    a replay offers only the cut; a pick the choice does not offer, or junk from the wire, changes nothing.
local function run(replay: boolean, inputs: { any }): ({ string }, boolean)
	local seen, beat, lowered = {}, nil, false
	local i = 1
	for _ = 1, 20 do
		local input = nil
		if beat == "Choice" then input = inputs[i]; i += 1 end
		beat, lowered = Rules.preDuel(beat, input, replay, lowered)
		if seen[#seen] ~= beat then table.insert(seen, beat) end
		if beat == "Duel" then break end
	end
	return seen, lowered
end
local first, lowered = run(false, { nil, "Lower", "Lower", "Cut" })
check("first run: lower once, forced back, then the cut", table.concat(first, ",") == "Chain,StepIn,Choice,Lowered,Choice,Cut,Duel" and lowered)
check("first run: the cut straight away", table.concat((run(false, { "Cut" })), ",") == "Chain,StepIn,Choice,Cut,Duel")
check("replay: lowering is not offered", table.concat((run(true, { "Lower", "Cut" })), ",") == "Chain,StepIn,Choice,Cut,Duel")
check("choices", #Rules.choices(false, false) == 2 and #Rules.choices(false, true) == 1 and #Rules.choices(true, false) == 1)
for _, junk in { 1, "cut", "Skip", {}, true } do
	check("junk pick ignored: " .. tostring(junk), Rules.preDuel("Choice", junk, false, false) == "Choice")
end
check("every timed beat has a length", Rules.PreDuel.Chain > 0 and Rules.PreDuel.StepIn > 0 and Rules.PreDuel.Lowered > 0 and Rules.PreDuel.Cut > 0)
check("the grey-box is not wired to players yet", string.find(service, "preDuel", 1, true) == nil and string.find(controller, "preDuel", 1, true) == nil)

print(string.format("test_opening_rules: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_opening_rules failed") end
