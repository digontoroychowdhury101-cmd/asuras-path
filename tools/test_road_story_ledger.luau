--!strict
-- Expansion M1-06: "The Chapter's ledger", road story with three doors (EX-18..21).
-- Covers all three doors, Weighed Words refusal and fallback, save/reload after every step,
-- server authority and skip refusals, Frostmere notice lines, stand-in lookup, objective card,
-- frozen data tables, and Bell errand preservation (full Bell suite lives in tools/test_quest_rules.luau).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Catalog = require("../src/shared/NarrativeCatalog")
local Dialogue = require("../src/shared/DialogueRules")
local Intent = require("../src/infrastructure/IntentProtocol")
local Progress = require("../src/shared/ProgressionRules")
local Camp = require("../src/shared/GraveRobberCamp")
local Overworld = require("../src/shared/Overworld")
local Schema = require("../src/shared/ProfileSchema")
local Store = require("../src/server/ProfileStore")

local env = { Vector3 = { new = function(x: number, y: number, z: number) return { X = x, Y = y, Z = z } end } }
setmetatable(env, { __index = getfenv() })
local Quest = luau.load(fs.readFile("src/shared/QuestRules.luau"), { debugName = "QuestRules", environment = env })() :: any
local Ending = luau.load(fs.readFile("src/shared/EndingRules.luau"), { debugName = "EndingRules", environment = env })() :: any
local Objectives = luau.load(fs.readFile("src/shared/Objectives.luau"), {
	debugName = "Objectives",
	environment = setmetatable({
		Vector3 = env.Vector3,
		require = function(path: string)
			if path == "./EndingRules" then return Ending end
			if path == "./Overworld" then return require("../src/shared/Overworld") end
			return require(path)
		end,
	}, { __index = getfenv() }),
})() :: any

local passed, failed = 0, 0
local function check(ok: boolean, message: string)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. message)
	end
end

local L = Quest.Ledger
local LF = L.Flags
local campDigger = "FrightenedDigger"
local handoverFlag = "LedgerFromDigger"

local function choiceFor(npcId: string, action: string): any
	local npc = Catalog.NPCs[npcId]
	if not npc then return nil end
	for _, node in npc.Nodes do
		for _, choice in node.Choices do
			if choice.Action == action then return choice end
		end
	end
	return nil
end

local function deepCopy(v: any): any
	if type(v) ~= "table" then return v end
	local out: { [any]: any } = {}
	for k, val in v do
		out[k] = deepCopy(val)
	end
	return out
end

local function fresh(arcaneQi: number?): any
	local p: any = Schema.Default(101)
	local qi = arcaneQi or 10
	p.souls = Store.DefaultSouls(nil)
	p.qiEssence = 0
	p.souls.essence = 0
	p.attributes.ArcaneQi = qi
	p.souls.attributes.ArcaneQi = qi
	p.souls.level = 1 + math.max(0, qi - 10)
	return p
end

local function reload(p: any): any
	check(Schema.Validate(p), "profile validates before simulated log-off")
	check(Store.ValidateSouls(p.souls), "souls state validates before simulated log-off")
	local copy = deepCopy(p)
	local migrated = Schema.Migrate(copy, 101)
	migrated.souls = Store.MigrateSouls(copy.souls, nil)
	check(migrated.schemaVersion == 4, "save schema stays version 4")
	check(Schema.Validate(migrated), "reloaded profile validates")
	check(Store.ValidateSouls(migrated.souls), "reloaded souls state validates")
	return migrated
end

local function countFlags(t: { [string]: boolean }?): number
	local n = 0
	for _ in t or {} do n += 1 end
	return n
end

-------------------------------------------------------------------------------------------------
-- a. Door 1 end to end: ask accepted, captain flag set, LedgerBreak sets LedgerBroken
-------------------------------------------------------------------------------------------------
do
	local p = fresh(10)
	check(L.stage(p.souls.world.story) == "Ask", "fresh story starts at Ask")
	check(L.ledgerNode(p.souls.world.story) == "LedgerAsk", "opening node before ending is LedgerAsk")
	local ok, why = Quest.apply("ledgerAccept", p)
	check(ok and why == nil, "ledgerAccept succeeds at Ask")
	check(p.souls.world.story[LF.Accepted] == true, "ledgerAccept sets LedgerAccepted")
	check(L.stage(p.souls.world.story) == "Accepted", "stage advances to Accepted")
	check(p.qiEssence == 0, "ledgerAccept pays nothing")

	p.souls.world.minibosses[Camp.Flag] = true
	ok, why = Quest.apply("ledgerBreak", p)
	check(ok and why == nil, "ledgerBreak succeeds with captain flag")
	check(p.souls.world.story[LF.Broken] == true, "ledgerBreak sets LedgerBroken")
	check(p.souls.world.story[LF.Released] == nil and p.souls.world.story[LF.Settled] == nil, "only Broken ending flag is set")
	check(L.stage(p.souls.world.story) == "Done", "stage reaches Done after Door 1")
	check(L.ledgerNode(p.souls.world.story) == "LedgerThanks", "digger node becomes LedgerThanks after Door 1")
	check(L.noticeFor("ledgerBreak") == L.Notices.Broken.Text and L.noticeFor("Broken") == L.Notices.Broken.Text, "Door 1 notice is the Broken line")
	check(p.qiEssence == 0 and next(p.inventory.Materials) == nil, "Door 1 pays no Essence or items")
end

-------------------------------------------------------------------------------------------------
-- b. Door 2 end to end: ArcaneQi 11 refused, ArcaneQi 12 passes, LedgerRelease sets LedgerReleased
-------------------------------------------------------------------------------------------------
do
	local p = fresh(11)
	check((Quest.apply("ledgerAccept", p)), "Door 2: accept succeeds")
	local ok, why = Quest.apply("ledgerPersuade", p)
	check(not ok and type(why) == "string", "ArcaneQi 11 is refused")
	check(type(why) == "string" and string.find(why, "11", 1, true) ~= nil and string.find(why, "12", 1, true) ~= nil, "Weighed Words refusal names 11 and 12")
	check(countFlags(p.souls.world.story) == 1 and p.souls.world.story[LF.Accepted] == true, "refused Door 2 sets no flag")

	p.attributes.ArcaneQi = 12
	check(not (Quest.apply("ledgerRelease", p)), "high ArcaneQi at the Chapter does not skip the camp handover")
	ok, why = Quest.apply("ledgerPersuade", p)
	check(ok and why == nil, "retry at ArcaneQi 12 succeeds")
	check(p.souls.world.story[handoverFlag] == true and countFlags(p.souls.world.story) == 2
		and L.stage(p.souls.world.story) == "Accepted", "camp handover sets only its step flag")
	ok, why = Quest.apply("ledgerRelease", p)
	check(ok and why == nil, "Chapter completes Door 2 after the handover")
	check(p.souls.world.story[LF.Released] == true, "ledgerRelease sets LedgerReleased")
	check(L.stage(p.souls.world.story) == "Done", "stage reaches Done after Door 2")
	check(L.ledgerNode(p.souls.world.story) == "LedgerThanks", "digger node becomes LedgerThanks after Door 2")
	check(L.noticeFor("ledgerRelease") == L.Notices.Released.Text and L.noticeFor("Released") == L.Notices.Released.Text, "Door 2 notice is the Released line")
	check(p.qiEssence == 0 and next(p.inventory.Materials) == nil, "Door 2 pays nothing")
end

-------------------------------------------------------------------------------------------------
-- c. Door 3 end to end: refused before bowl, ledgerBowl sets CarryingRobbedBowl, LedgerSettle sets LedgerSettled
-------------------------------------------------------------------------------------------------
do
	local p = fresh(10)
	check((Quest.apply("ledgerAccept", p)), "Door 3: accept succeeds")
	local ok, why = Quest.apply("ledgerSettle", p)
	check(not ok and type(why) == "string", "ledgerSettle refused before bowl")
	check(p.souls.world.story[LF.Settled] == nil and L.stage(p.souls.world.story) == "Accepted", "refused Door 3 sets no flag")

	ok, why = Quest.apply("ledgerBowl", p)
	check(ok and why == nil, "ledgerBowl succeeds")
	check(p.souls.world.story[LF.Bowl] == true and L.stage(p.souls.world.story) == "Accepted", "ledgerBowl sets CarryingRobbedBowl only")
	local dupOk = Quest.apply("ledgerBowl", p)
	check(not dupOk, "second ledgerBowl is refused")

	ok, why = Quest.apply("ledgerSettle", p)
	check(ok and why == nil, "ledgerSettle succeeds with CarryingRobbedBowl")
	check(p.souls.world.story[LF.Settled] == true, "ledgerSettle sets LedgerSettled")
	check(L.stage(p.souls.world.story) == "Done", "stage reaches Done after Door 3")
	check(L.noticeFor("ledgerSettle") == L.Notices.Settled.Text and L.noticeFor("Settled") == L.Notices.Settled.Text, "Door 3 notice is the Settled line")
	check(p.qiEssence == 0 and next(p.inventory.Materials) == nil, "Door 3 pays nothing")

	local early = fresh(10)
	check(not (Quest.apply("ledgerBowl", early)), "early bowl pickup is refused")
	check(countFlags(early.souls.world.story) == 0 and early.qiEssence == 0, "early bowl pickup grants no flags or Essence")
	check(L.stage(early.souls.world.story) == "Ask", "early bowl stays at Ask")
	check(not (Quest.apply("ledgerSettle", early)), "cannot settle before accepting")
	check((Quest.apply("ledgerAccept", early)), "accepting after an early pickup attempt works")
	check((Quest.apply("ledgerBowl", early)) and (Quest.apply("ledgerSettle", early)), "retrying pickup after acceptance allows settling")
end

-------------------------------------------------------------------------------------------------
-- d. A failed check: refused with number, sets no flag, other doors still work afterwards
-------------------------------------------------------------------------------------------------
do
	local p1 = fresh(9)
	check((Quest.apply("ledgerAccept", p1)), "fallback Door 1: accept")
	local before = countFlags(p1.souls.world.story)
	local ok, why = Quest.apply("ledgerPersuade", p1)
	check(not ok and type(why) == "string" and string.find(why :: string, "9", 1, true) ~= nil and string.find(why :: string, "12", 1, true) ~= nil, "ArcaneQi 9 refusal shows 9 and 12")
	check(countFlags(p1.souls.world.story) == before, "failed Weighed Words check sets no flag")
	p1.souls.world.minibosses[Camp.Flag] = true
	check((Quest.apply("ledgerBreak", p1)), "Door 1 still opens after failed Door 2 check")
	check(p1.souls.world.story[LF.Broken] == true and p1.souls.world.story[LF.Released] == nil, "Door 1 ending recorded cleanly")

	local p3 = fresh(8)
	check((Quest.apply("ledgerAccept", p3)), "fallback Door 3: accept")
	ok, why = Quest.apply("ledgerPersuade", p3)
	check(not ok and type(why) == "string" and string.find(why :: string, "8", 1, true) ~= nil, "ArcaneQi 8 refusal shows 8")
	check(not (Quest.apply("ledgerBreak", p3)), "unmet Door 1 refusal leaves Door 3 open")
	check((Quest.apply("ledgerBowl", p3)) and (Quest.apply("ledgerSettle", p3)), "Door 3 still opens after failed Door 2 and Door 1 checks")
	check(p3.souls.world.story[LF.Settled] == true, "Door 3 ending recorded cleanly")
end

-------------------------------------------------------------------------------------------------
-- e. Log-off after each step: deep-copy + migrate/validate, finish from the copy
-------------------------------------------------------------------------------------------------
do
	-- Door 1 with log-off after accept and after captain defeat.
	local p = fresh(10)
	check((Quest.apply("ledgerAccept", p)), "log-off D1: accept")
	local afterAccept = reload(p)
	p.souls.world.story[LF.Accepted] = false -- mutate old reference to prove isolation
	check(afterAccept.souls.world.story[LF.Accepted] == true and L.stage(afterAccept.souls.world.story) == "Accepted", "log-off after accept keeps progress")

	afterAccept.souls.world.minibosses[Camp.Flag] = true
	local afterCaptain = reload(afterAccept)
	check(afterCaptain.souls.world.minibosses[Camp.Flag] == true, "log-off after captain keeps miniboss flag")
	check((Quest.apply("ledgerBreak", afterCaptain)), "finish Door 1 from reloaded copy")
	local afterDone = reload(afterCaptain)
	check(afterDone.souls.world.story[LF.Broken] == true and L.stage(afterDone.souls.world.story) == "Done", "log-off after Door 1 keeps Done")
	check(L.ledgerNode(afterDone.souls.world.story) == "LedgerThanks", "reloaded Done opens LedgerThanks")

	-- Door 2 with log-off after accept and after ending.
	local p2 = fresh(12)
	check((Quest.apply("ledgerAccept", p2)), "log-off D2: accept")
	local p2r = reload(p2)
	check(p2r.attributes.ArcaneQi == 12, "reloaded copy preserves ArcaneQi")
	check((Quest.apply("ledgerPersuade", p2r)), "camp handover succeeds from reloaded copy")
	local afterHandover = reload(p2r)
	check(afterHandover.souls.world.story[handoverFlag] == true and afterHandover.souls.world.story[LF.Accepted] == true
		and afterHandover.souls.world.story[LF.Released] == nil, "log-off after handover keeps the step without the ending")
	check((Quest.apply("ledgerRelease", afterHandover)), "finish Door 2 from reloaded copy")
	local p2Done = reload(afterHandover)
	check(p2Done.souls.world.story[LF.Released] == true and L.stage(p2Done.souls.world.story) == "Done", "log-off after Door 2 keeps Done")

	-- Door 3 with log-off after accept, after bowl, and after ending.
	local p3 = fresh(10)
	check((Quest.apply("ledgerAccept", p3)), "log-off D3: accept")
	local p3a = reload(p3)
	check((Quest.apply("ledgerBowl", p3a)), "log-off D3: bowl on copy")
	local p3b = reload(p3a)
	check(p3b.souls.world.story[LF.Bowl] == true and p3b.souls.world.story[LF.Accepted] == true, "log-off after bowl keeps both flags")
	check((Quest.apply("ledgerSettle", p3b)), "finish Door 3 from reloaded copy")
	local p3Done = reload(p3b)
	check(p3Done.souls.world.story[LF.Settled] == true and L.stage(p3Done.souls.world.story) == "Done", "log-off after Door 3 keeps Done")
end

-------------------------------------------------------------------------------------------------
-- f. Client skipping a door is refused; wrong role and unknown step refused
-------------------------------------------------------------------------------------------------
do
	-- Every gate met, but ask not accepted: all three doors refused.
	local skipper = fresh(20)
	skipper.souls.world.minibosses[Camp.Flag] = true
	skipper.souls.world.story[LF.Bowl] = true
	for _, step in { "ledgerBreak", "ledgerPersuade", "ledgerRelease", "ledgerSettle" } do
		local ok, why = Quest.apply(step, skipper)
		check(not ok and type(why) == "string", step .. " before LedgerAccept is refused")
	end
	check(L.stage(skipper.souls.world.story) == "Ask", "skipped doors leave stage at Ask")

	-- Doors with unmet gates after accept are refused.
	local unmet = fresh(10)
	check((Quest.apply("ledgerAccept", unmet)), "unmet: accept")
	for _, step in { "ledgerBreak", "ledgerRelease", "ledgerSettle" } do
		local ok = Quest.apply(step, unmet)
		check(not ok, step .. " with unmet gate is refused")
	end
	check(L.stage(unmet.souls.world.story) == "Accepted", "unmet gates leave stage at Accepted")

	-- Stand-in ending without the ask is refused (same rule via Quest.Actions + Quest.apply).
	local standinSkip = fresh(15)
	standinSkip.souls.world.minibosses[Camp.Flag] = true
	check(Quest.matchesNpc(Quest.Actions.LedgerBreak.Npc, L.Digger.Standin), "stand-in matches Digger role")
	check(not (Quest.apply(Quest.Actions.LedgerBreak.Step, standinSkip)), "stand-in cannot close Door 1 without LedgerAccept")

	-- Unknown step name refused.
	local ok, why = Quest.apply("ledgerSkip", unmet)
	check(not ok and why == "Choice unavailable", "unknown step is refused")

	-- Wrong role / wrong NPC refused.
	for _, actionName in { "LedgerAccept", "LedgerBreak", "LedgerRelease", "LedgerSettle" } do
		local entry = Quest.Actions[actionName]
		check(entry ~= nil and entry.Npc == "Digger", actionName .. " uses Digger role")
		check(Quest.matchesNpc(entry.Npc, "Gravedigger"), actionName .. " accepts Gravedigger")
		check(Quest.matchesNpc(entry.Npc, "ChapterDigger"), actionName .. " accepts ChapterDigger")
		check(not Quest.matchesNpc(entry.Npc, "Lin"), actionName .. " refuses Lin")
		check(not Quest.matchesNpc(entry.Npc, "Gao"), actionName .. " refuses Gao")
		check(not Quest.matchesNpc(entry.Npc, "Hermit"), actionName .. " refuses Hermit")
		check(not Quest.matchesNpc(entry.Npc, "Digger"), actionName .. " refuses literal role name")
	end
	check(not Quest.matchesNpc(Quest.Actions.QuestAccept.Npc, "Gravedigger"), "Bell action refuses Gravedigger")
	check(not Quest.matchesNpc(Quest.Actions.QuestShow.Npc, "ChapterDigger"), "Bell show refuses ChapterDigger")

	-- Server wiring checks.
	local actionsSrc = fs.readFile("src/server/Services/DialogueActions.luau")
	local serviceSrc = fs.readFile("src/server/Services/DialogueService.luau")
	local worldSrc = fs.readFile("src/server/Services/NarrativeWorld.luau")
	check(string.find(actionsSrc, "Quest.matchesNpc(quest.Npc,npc)", 1, true) ~= nil, "DialogueActions.step checks role via Quest.matchesNpc")
	check(string.find(actionsSrc, 'Quest.matchesNpc("Digger",npc)', 1, true) ~= nil, "DialogueActions.opening routes both diggers")
	check(string.find(serviceSrc, 'if Quest.matchesNpc("Digger",npc) and Actions.ledgerSpeaker(player,root)~=npc then return end', 1, true) ~= nil,
		"DialogueService.Open checks the stand-in selector")
	check(string.find(serviceSrc, 'Quest.Ledger.noticeFor(quest.Step)', 1, true) ~= nil
		and string.find(serviceSrc, 'title="FROSTMERE"', 1, true) ~= nil, "DialogueService sends Frostmere notice via Result remote")
	check(string.find(worldSrc, 'n.Unplaced', 1, true) ~= nil, "NarrativeWorld skips Unplaced NPCs")
end

-------------------------------------------------------------------------------------------------
-- g. Notice lines: one non-empty line per door, all differ, Who = Frostmere townsfolk, once per ending
-------------------------------------------------------------------------------------------------
do
	local broken = L.noticeFor("Broken")
	local released = L.noticeFor("Released")
	local settled = L.noticeFor("Settled")
	check(type(broken) == "string" and #broken > 0, "Broken notice is non-empty")
	check(type(released) == "string" and #released > 0, "Released notice is non-empty")
	check(type(settled) == "string" and #settled > 0, "Settled notice is non-empty")
	check(broken ~= released and broken ~= settled and released ~= settled, "all three notice lines differ")
	check(L.Notices.Broken.Who == "Frostmere townsfolk"
		and L.Notices.Released.Who == "Frostmere townsfolk"
		and L.Notices.Settled.Who == "Frostmere townsfolk", "each notice names Frostmere townsfolk")
	check(L.noticeFor("ledgerAccept") == nil and L.noticeFor("ledgerBowl") == nil
		and L.noticeFor("accept") == nil and L.noticeFor(nil) == nil and L.noticeFor("Unknown") == nil, "non-ending steps give no notice")

	-- Refused door gives no notice; second call after ending is refused and gives nothing new.
	local p = fresh(12)
	check((Quest.apply("ledgerAccept", p)), "notice lifecycle: accept")
	local refused = Quest.apply("ledgerBreak", p)
	check(not refused, "refused door returns false so server sends no notice")
	check((Quest.apply("ledgerPersuade", p)) and L.noticeFor("ledgerPersuade") == nil, "camp handover gives no ending notice")
	local won = Quest.apply("ledgerRelease", p)
	check(won and L.noticeFor("ledgerRelease") == released, "winning door triggers its notice")
	p.souls.world.minibosses[Camp.Flag] = true
	p.souls.world.story[LF.Bowl] = true
	for _, step in { "ledgerAccept", "ledgerBowl", "ledgerBreak", "ledgerPersuade", "ledgerRelease", "ledgerSettle" } do
		local again = Quest.apply(step, p)
		check(not again, step .. " after ending is refused and produces nothing new")
	end
	check(p.souls.world.story[LF.Released] == true and p.souls.world.story[LF.Broken] == nil and p.souls.world.story[LF.Settled] == nil,
		"ending flags stay locked to the completed door")
end

-------------------------------------------------------------------------------------------------
-- h. Stand-in: diggerFor lookup and catalog structure
-------------------------------------------------------------------------------------------------
do
	check(L.diggerFor(function() return false end) == "ChapterDigger", "unreachable primary falls back to ChapterDigger")
	check(L.diggerFor(function() return true end) == "Gravedigger", "reachable primary picks Gravedigger")
	local probed = ""
	L.diggerFor(function(id: string) probed = id; return true end)
	check(probed == "Gravedigger", "diggerFor checks Primary id")

	local primary = Catalog.NPCs.Gravedigger
	local standin = Catalog.NPCs.ChapterDigger
	check(primary ~= nil and standin ~= nil, "both Gravedigger and ChapterDigger exist in NarrativeCatalog")
	local forecourt = Overworld.TerrainDef.Frostmere.Pads[3]
	check(forecourt.Id == "Forecourt", "placement checks use the Frostmere forecourt")
	local function clearOf(id: string, npc: any, placements: any): boolean
		for otherId, other in placements do
			if otherId ~= id and (npc.X - other.X)^2 + (npc.Z - other.Z)^2 < 24^2 then return false end
		end
		return true
	end
	check(primary.Start == "LedgerAsk" and standin.Start == "LedgerAsk", "both diggers open on LedgerAsk")
	check(primary.Nodes.LedgerAsk.Text ~= standin.Nodes.LedgerAsk.Text, "stand-in has original ask text")
	check(primary.Nodes.LedgerAccepted.Text ~= standin.Nodes.LedgerAccepted.Text, "stand-in has original accepted text")
	check(primary.Nodes.LedgerThanks.Text ~= standin.Nodes.LedgerThanks.Text, "stand-in has original thanks text")
	for _, id in { "Gravedigger", "ChapterDigger" } do
		local npc = Catalog.NPCs[id]
		check(npc.Unplaced ~= true and npc.X ~= 0 and npc.Y ~= 0 and npc.Z ~= 0, id .. " is placed")
		check(math.abs(npc.X - forecourt.X) <= forecourt.HX and math.abs(npc.Z - forecourt.Z) <= forecourt.HZ,
			id .. " stands in the Frostmere ossuary forecourt")
		check(math.abs(npc.Y - 1.8 - (Overworld.heightAt(npc.X, npc.Z) + 2)) < 0.1, id .. " feet rest on the written terrain")
		check(clearOf(id, npc, Catalog.NPCs) and clearOf(id, npc, Catalog.Lore), id .. " has 24 studs of clearance from NPCs and lore")
		for nodeName, node in npc.Nodes do
			for idx, choice in node.Choices do
				local resolved = Dialogue.choose(id, nodeName, idx)
				check(resolved ~= nil and (choice.Close or Dialogue.node(id, resolved.Next) ~= nil), id .. "." .. nodeName .. " choice " .. idx .. " resolves")
			end
		end
	end
end

-------------------------------------------------------------------------------------------------
-- i. Bell errand unchanged (full suite in tools/test_quest_rules.luau)
-------------------------------------------------------------------------------------------------
do
	local p = fresh(10)
	check(Quest.stage(nil) == "Offer", "Bell stage still starts at Offer")
	check(Quest.Actions.QuestAccept.Npc == "Lin" and Quest.Actions.QuestAccept.Step == "accept", "Bell QuestAccept unchanged")
	check(Quest.Actions.QuestShow.Npc == "Gao" and Quest.Actions.QuestShow.Step == "show", "Bell QuestShow unchanged")
	check(Quest.Actions.QuestClose.Npc == "Lin" and Quest.Actions.QuestClose.Step == "close", "Bell QuestClose unchanged")
	check((Quest.apply("accept", p)) and (Quest.apply("lift", p)) and p.qiEssence == Quest.Reward.Qi, "Bell accept + lift still pay unchanged reward")
	-- Completing the ledger story never disturbs Bell flags or stage.
	check((Quest.apply("ledgerAccept", p)) and (Quest.apply("ledgerBowl", p)) and (Quest.apply("ledgerSettle", p)), "ledger runs alongside Bell")
	check(Quest.stage(p.souls.world.story) == "Show" and p.qiEssence == Quest.Reward.Qi, "ledger leaves Bell stage and Essence untouched")
end

-------------------------------------------------------------------------------------------------
-- j. Weighed Words at the camp, with a flag gate at the Chapter.
-------------------------------------------------------------------------------------------------
do
	local digger = Catalog.NPCs[campDigger]
	local persuade = choiceFor(campDigger, "LedgerPersuade")
	local action = Quest.Actions.LedgerPersuade
	check(digger ~= nil and digger.Unplaced ~= true and (digger.X - Camp.Frame.X)^2 + (digger.Z - Camp.Frame.Z)^2 < 80^2,
		"the frightened digger stands at the Canyon Tomb camp")
	check(persuade ~= nil and persuade.Label == "ArcaneQi 12: name the bowl" and persuade.Requires ~= nil
		and persuade.Requires.Kind == "Attribute" and persuade.Requires.Name == "ArcaneQi" and persuade.Requires.Min == 12,
		"camp digger owns the Weighed Words label and Requires")
	check(action ~= nil and Quest.matchesNpc(action.Npc, campDigger)
		and not Quest.matchesNpc(action.Npc, "Gravedigger") and not Quest.matchesNpc(action.Npc, "ChapterDigger"),
		"only the camp digger can take the Weighed Words step")
	for _, id in { "Gravedigger", "ChapterDigger" } do
		local choices = Catalog.NPCs[id].Nodes.LedgerAsk.Choices
		check(#choices == 5, id .. " LedgerAsk has 5 choices")
		check(choices[1].Action == "LedgerAccept" and choices[1].Requires == nil, id .. " ask choice has no Requires")
		check(choices[2].Action == "LedgerBreak" and choices[2].Requires ~= nil
			and choices[2].Requires.Kind == "Flag" and choices[2].Requires.Set == "GraveRobberCaptain", id .. " Door 1 Requires captain flag")
		check(choices[2].Label == "I took this ledger from the captain", id .. " offers to hand over the captain's ledger")
		check(choices[3].Action == "LedgerRelease" and choices[3].Requires ~= nil and choices[3].Requires.Kind == "Flag"
			and choices[3].Requires.Set == handoverFlag and choiceFor(id, "LedgerPersuade") == nil, id .. " Door 2 uses the camp handover flag")
		check(choices[4].Action == "LedgerSettle" and choices[4].Requires ~= nil
			and choices[4].Requires.Kind == "Flag" and choices[4].Requires.Set == "CarryingRobbedBowl", id .. " Door 3 Requires bowl flag")
		check(choices[5].Close == true, id .. " Farewell closes dialogue")
	end
end

-------------------------------------------------------------------------------------------------
-- k. Frozen: Quest.Ledger tables cannot be written
-------------------------------------------------------------------------------------------------
do
	check(not pcall(function() (L :: any).Words = 99 end), "Quest.Ledger is frozen")
	check(not pcall(function() (L.Flags :: any).Accepted = "x" end), "Quest.Ledger.Flags is frozen")
	check(not pcall(function() (L.Digger :: any).Primary = "x" end), "Quest.Ledger.Digger is frozen")
	check(not pcall(function() (L.Notices :: any).Broken = "x" end), "Quest.Ledger.Notices is frozen")
	check(not pcall(function() (L.Notices.Broken :: any).Text = "x" end), "Notices.Broken is frozen")
	check(not pcall(function() (L.Notices.Released :: any).Who = "x" end), "Notices.Released is frozen")
	check(not pcall(function() (L.Notices.Settled :: any).Text = "x" end), "Notices.Settled is frozen")
	check(not pcall(function() (Quest.Actions.LedgerBreak :: any).Npc = "Lin" end), "LedgerBreak action is frozen")
end

-------------------------------------------------------------------------------------------------
-- Objective card: one step at a time, Ask/Done/nil fall through, Bell and Bloodstain outrank it
-------------------------------------------------------------------------------------------------
do
	local function objFacts(overrides: { [string]: any }?): any
		local f: any = {
			Region = "Sanctuary",
			Altars = { Altar_SanctuaryBonfire = true },
			InBoss = false,
			InColosseum = false,
			BossFelled = false,
			Rested = true,
		}
		for k, v in overrides or {} do f[k] = v end
		return f
	end
	local plain = Objectives.resolve(objFacts())
	local atAsk = Objectives.resolve(objFacts({ Ledger = { Stage = "Ask" } }))
	local atDone = Objectives.resolve(objFacts({ Ledger = { Stage = "Done" } }))
	check(plain ~= nil and atAsk ~= nil and atAsk.Key == plain.Key, "Ledger Ask leaves existing objective unchanged")
	check(atDone ~= nil and atDone.Key == plain.Key, "Ledger Done falls through to existing objective")

	local active = Objectives.resolve(objFacts({ Ledger = { Stage = "Accepted" } }))
	check(active ~= nil and active.Key == "Ledger" and active.Title == "Get the grave robbers' ledger", "Accepted shows single ledger step")
	check(active ~= nil and string.find(active.Detail, "Canyon Tomb", 1, true) ~= nil
		and string.find(active.Detail, "Frostmere", 1, true) ~= nil and active.Target == nil, "Accepted detail names Canyon Tomb and Frostmere with no Target")
	local function fromSavedFlags(soulRecord: any): any
		local flags = {}
		for flag, on in soulRecord.world.story do
			if on then table.insert(flags, flag) end
		end
		table.sort(flags)
		local story = Objectives.parseAltars(table.concat(flags, ","))
		return Objectives.resolve(objFacts({ Story = story, Ledger = { Stage = L.stage(story) } }))
	end
	local profile = fresh(12)
	check((Quest.apply("ledgerAccept", profile)), "objective journey accepts the ledger errand")
	local accepted = fromSavedFlags(profile.souls)
	check(accepted ~= nil and accepted.Detail == "Take the ledger at the Canyon Tomb camp, or bring the robbed bowl to the Frostmere digger"
		and accepted.Target == nil, "accepted flags show the Canyon Tomb step")
	check((Quest.apply("ledgerPersuade", profile)), "objective journey receives the ledger from the frightened digger")
	local handover = fromSavedFlags(profile.souls)
	check(handover ~= nil and handover.Detail == "Take the ledger to the Chapter digger at the Frostmere ossuary"
		and handover.Target == nil, "handover flags show the Frostmere ledger turn-in")
	check(Objectives.changed(accepted, handover), "the handover updates the visible objective")
	local rejoined = reload(profile)
	local restored = fromSavedFlags(rejoined.souls)
	check(restored ~= nil and restored.Detail == "Take the ledger to the Chapter digger at the Frostmere ossuary",
		"reloading the persisted handover flags restores the Frostmere step")
	local bowlProfile = fresh(10)
	check((Quest.apply("ledgerAccept", bowlProfile)) and (Quest.apply("ledgerBowl", bowlProfile)), "objective journey takes the robbed bowl")
	local bowl = fromSavedFlags(bowlProfile.souls)
	check(bowl ~= nil and bowl.Detail == "Lay the robbed bowl before the Chapter digger"
		and bowl.Target == nil, "bowl flags show the bowl turn-in")
	check((Quest.apply("ledgerBowl", rejoined)), "a player with the ledger can also take the bowl")
	local both = fromSavedFlags(reload(rejoined).souls)
	check(both ~= nil and both.Detail == "Lay the robbed bowl before the Chapter digger", "the bowl takes precedence after reload when both flags are set")
	local withBell = Objectives.resolve(objFacts({
		Errand = { Stage = "Seek", Bell = env.Vector3.new(0, 0, 0) },
		Ledger = { Stage = "Accepted" },
	}))
	check(withBell ~= nil and withBell.Key == "BellRoad", "Bell errand still runs before Ledger step")
	check(Objectives.resolve(objFacts({ InBoss = true, Ledger = { Stage = "Accepted" } })) == nil, "Ledger step hides in boss fight")
end

-- Drive the prompt's server callback using the camp service and a saved profile fixture.
do
	local vector = roblox.Vector3
	local instance = roblox.Instance
	local site = instance.new("Folder")
	site:SetAttribute("SiteReady_Spawn_" .. Overworld.Minibosses[Camp.Captain].Spawn, true)
	local character = instance.new("Model")
	local root = instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Position = vector.new(Camp.Frame.X, Camp.Frame.Y + Camp.FloorLift + 3, Camp.Frame.Z)
	root.Parent = character
	local player = { UserId = 101, Character = character }
	local profile = fresh(10)
	profile.qiEssence, profile.souls.essence = 75, 75
	local refreshes = 0
	local calls = 0
	local actions = {
		near = function(who: any, position: any, reach: number): boolean
			return who == player and (root.Position - position).Magnitude <= reach
		end,
		quest = function(who: any, step: string, valid: () -> boolean): (boolean, string?)
			calls += 1
			if who ~= player or not valid() then return false, "Too far away" end
			return Quest.apply(step, profile)
		end,
		refresh = function(userId: number)
			if userId == player.UserId then refreshes += 1 end
		end,
	}
	local modules = {
		Overworld = Overworld,
		GraveRobberCamp = Camp,
		InputMap = { applyPrompt = function() end },
		PresentationAssets = {},
		WorldService = { RegisterInteractable = function() return function() end end },
		DialogueActions = actions,
		QuestRules = Quest,
	}
	local serverModules = setmetatable({ WaitForChild = function(_, name) return name end }, {
		__index = function(_, name) return name end,
	})
	local shared = { Shared = serverModules, FindFirstChild = function() return nil end }
	local services = {
		Workspace = { WaitForChild = function() return site end },
		ReplicatedStorage = { AsurasPath = shared, WaitForChild = function() return shared end },
		Players = {
			GetPlayers = function() return { player } end,
			PlayerRemoving = { Connect = function() return { Disconnect = function() end } end },
		},
	}
	local campService = luau.load(fs.readFile("src/server/Services/GraveRobberCampService.luau"), {
		environment = setmetatable({
			game = { GetService = function(_, name) return (services :: any)[name] end },
			script = { Parent = serverModules },
			require = function(name) return (modules :: any)[name] end,
			Instance = instance, Vector3 = vector, CFrame = roblox.CFrame, Color3 = roblox.Color3,
			Enum = roblox.Enum, task = task, warn = print,
		}, { __index = getfenv() }),
	})()
	campService.Start()
	task.wait(0.1)
	local model = campService.Model()
	local bowl = model and model:FindFirstChild("GraveBowl")
	local prompt = bowl and bowl:FindFirstChildOfClass("ProximityPrompt")
	check(prompt ~= nil, "the opened grave's bowl has a server prompt")
	if prompt then
		root.Position = bowl.Position + vector.new(0, 3, 0)
		prompt.Triggered:Fire(player)
		check(countFlags(profile.souls.world.story) == 0 and refreshes == 0, "nearby pickup before acceptance grants nothing")
		check((Quest.apply("ledgerAccept", profile)), "bowl prompt path accepts the story")
		profile = reload(profile)
		local beforeFar = calls
		root.Position = bowl.Position + vector.new(prompt.MaxActivationDistance + 30, 3, 0)
		prompt.Triggered:Fire(player)
		check(calls == beforeFar and profile.souls.world.story[LF.Bowl] == nil and refreshes == 0, "distant pickup is refused at the server boundary")
		root.Position = bowl.Position + vector.new(0, 3, 0)
		prompt.Triggered:Fire(player)
		local flags = profile.souls.world.story
		check(flags[LF.Bowl] == true and flags[LF.Accepted] == true and countFlags(flags) == 2 and refreshes == 1, "nearby pickup sets only CarryingRobbedBowl")
		check(profile.qiEssence == 75 and profile.souls.essence == 75, "the bowl prompt grants no Essence")
		profile = reload(profile)
		prompt.Triggered:Fire(player)
		check(profile.souls.world.story[LF.Bowl] == true and countFlags(profile.souls.world.story) == 2 and refreshes == 1,
			"pickup is set-only across reload and repeat")
		check((Quest.apply("ledgerSettle", profile)), "the Chapter accepts the bowl after reload")
		profile = reload(profile)
		check(profile.souls.world.story[LF.Bowl] == true and profile.souls.world.story[LF.Settled] == true,
			"reload after settling keeps the bowl and ending flags")
	end
	campService.Destroy()
end

-- Run the server selector against a live prompt and the same actor reach check used by dialogue.
do
	local instance, vector = roblox.Instance, roblox.Vector3
	local world = instance.new("Folder")
	local primary = instance.new("Model")
	primary.Name = L.Digger.Primary
	primary.Parent = world
	local torso = instance.new("Part")
	local primaryNpc = Catalog.NPCs[L.Digger.Primary]
	torso.Position = vector.new(primaryNpc.X, primaryNpc.Y, primaryNpc.Z)
	torso.Parent = primary
	primary.PrimaryPart = torso
	local talk = instance.new("ProximityPrompt")
	talk.MaxActivationDistance = 12
	talk.Enabled = true
	talk.Parent = torso
	local actor = { Root = { Position = torso.Position }, Fighter = { State = "Idle" } }
	local player = { UserId = 101 }
	local bystander = { UserId = 102 }
	local profile = fresh(12)
	local signal = function()
		local listener: ((...any) -> ())? = nil
		return {
			Connect = function(_, callback)
				listener = callback
				return { Disconnect = function() listener = nil end }
			end,
			Fire = function(_, ...)
				if listener then listener(...) end
			end,
		}
	end
	local calls: { { Player: any, Packet: any } } = {}
	local broadcasts: { any } = {}
	local remote = {
		OnServerEvent = signal(),
		FireClient = function(_, target, packet)
			table.insert(calls, { Player = target, Packet = packet })
		end,
		FireAllClients = function(_, packet)
			table.insert(broadcasts, packet)
		end,
	}
	local keys = setmetatable({}, { __index = function(_, name) return name end })
	local services = {
		ReplicatedStorage = { AsurasPath = { Shared = keys, Net = { WaitForChild = function(_, name)
			assert(name == "DialogueIntent")
			return remote
		end } } },
		Players = { PlayerRemoving = signal() },
		RunService = { Heartbeat = signal() },
	}
	local modules: { [string]: any } = {
		NarrativeCatalog = Catalog,
		DialogueRules = Dialogue,
		IntentProtocol = Intent,
		EndingRules = Ending,
		QuestRules = Quest,
		ProgressionRules = Progress,
		WorldDefinitions = {},
		NarrativeWorld = { build = function() return world, {} end },
		PersistenceService = {
			Get = function(id) return if id == player.UserId then profile else nil end,
			Transaction = function(id, apply)
				assert(id == player.UserId)
				apply(profile)
				return true
			end,
		},
		CharacterService = { GetActor = function() return actor end, RefreshProgression = function() end },
		AIService = { IsHunting = function() return false end },
		WorldService = { IsInBossFight = function() return false end, Flush = function() end, Refresh = function() end },
	}
	local environment = setmetatable({
		game = { GetService = function(_, name) return (services :: any)[name] end },
		script = { Parent = keys },
		require = function(name) return modules[name] end,
		Vector3 = vector,
		warn = print,
	}, { __index = getfenv() })
	local function loadService(name: string): any
		return luau.load(fs.readFile("src/server/Services/" .. name .. ".luau"), { environment = environment, debugName = name })()
	end
	local actions = loadService("DialogueActions")
	modules.DialogueActions = actions
	check(actions.ledgerSpeaker(player, world) == L.Digger.Primary, "server picks an in-reach primary")
	actor.Root.Position += vector.new(13, 0, 0)
	check(actions.ledgerSpeaker(player, world) == L.Digger.Standin, "server picks the stand-in outside primary prompt reach")
	actor.Root.Position = torso.Position
	talk.Enabled = false
	check(actions.ledgerSpeaker(player, world) == L.Digger.Standin, "server picks the stand-in if the primary prompt is disabled")
	primary.Parent = nil
	check(actions.ledgerSpeaker(player, world) == L.Digger.Standin, "server picks the stand-in if the primary figure is missing")
	primary.Parent = world
	talk.Enabled = true

	local service = loadService("DialogueService")
	service.Start()
	local function lastDialogue(): any
		for index = #calls, 1, -1 do
			local call = calls[index]
			if call.Player == player and call.Packet.action == "Dialogue" then return call.Packet end
		end
		return nil
	end
	local function choose(dialogue: any, action: string): any
		local node = dialogue and Dialogue.node(dialogue.npc, dialogue.node)
		for index, choice in if node then node.Choices else {} do
			if choice.Action == action then
				local packet = { action = "Choose", index = index, revision = dialogue.revision }
				remote.OnServerEvent:Fire(player, packet)
				return packet
			end
		end
		return nil
	end
	local function offersAccept(dialogue: any): boolean
		local node = dialogue and Dialogue.node(dialogue.npc, dialogue.node)
		for _, choice in if node then node.Choices else {} do
			if choice.Action == "LedgerAccept" then return true end
		end
		return false
	end
	-- Both NPC dialogue points are within 18 studs here, but the primary's Speak prompt reaches only 12.
	actor.Root.Position = torso.Position + vector.new(-16, 0, 0)
	service.Open(player, L.Digger.Primary)
	check(#calls == 0, "DialogueService.Open refuses the primary outside Speak prompt reach")
	service.Open(player, L.Digger.Standin)
	local standby = lastDialogue()
	check(standby ~= nil and standby.npc == L.Digger.Standin, "DialogueService.Open opens the stand-in when the primary is unreachable")

	for _, npc in { L.Digger.Primary, L.Digger.Standin } do
		profile = fresh(12)
		actor.Root.Position = if npc == L.Digger.Primary then torso.Position else torso.Position + vector.new(-16, 0, 0)
		service.Open(player, npc)
		check(choose(lastDialogue(), "LedgerAccept") ~= nil and profile.souls.world.story[LF.Accepted] == true, npc .. " accepts through DialogueService")
		local accepted = lastDialogue()
		local node = accepted and Dialogue.node(npc, accepted.node)
		local returnsToAsk = false
		for _, choice in if node then node.Choices else {} do
			local nextNode = choice.Next and Dialogue.node(npc, choice.Next)
			for _, nextChoice in if nextNode then nextNode.Choices else {} do
				if nextChoice.Action == "LedgerAccept" then returnsToAsk = true end
			end
		end
		check(node ~= nil and not offersAccept(accepted) and not returnsToAsk, npc .. " cannot offer acceptance again from the accepted panel")
		service.Open(player, npc)
		local reopened = lastDialogue()
		check(accepted ~= nil and reopened ~= nil and reopened.npc == npc and reopened.revision ~= accepted.revision and not offersAccept(reopened),
			npc .. " hides acceptance when reopened after accepting")
	end

	for _, door in {
		{ Action = "LedgerBreak", Outcome = LF.Broken, Notice = L.Notices.Broken.Text },
		{ Action = "LedgerRelease", Outcome = LF.Released, Notice = L.Notices.Released.Text },
		{ Action = "LedgerSettle", Outcome = LF.Settled, Notice = L.Notices.Settled.Text },
	} do
		player.UserId += 10
		profile = fresh(12)
		profile.souls.world.story[LF.Accepted] = true
		profile.souls.world.minibosses[Camp.Flag] = door.Outcome == LF.Broken
		profile.souls.world.story[LF.Handover] = door.Outcome == LF.Released
		profile.souls.world.story[LF.Bowl] = door.Outcome == LF.Settled
		table.clear(calls)
		table.clear(broadcasts)
		service.Open(player, L.Digger.Standin)
		local packet = choose(lastDialogue(), door.Action)
		check(packet ~= nil and profile.souls.world.story[door.Outcome] == true, door.Action .. " records the ending through DialogueService")
		if packet then remote.OnServerEvent:Fire(player, packet) end
		service.Open(player, L.Digger.Standin)
		local noticeCount, bystanderCalls = 0, 0
		local notice
		for _, call in calls do
			if call.Player == bystander then bystanderCalls += 1 end
			if call.Packet.title == "FROSTMERE" or call.Packet.message == door.Notice then
				noticeCount += 1
				notice = call
			end
		end
		check(noticeCount == 1 and notice ~= nil and notice.Packet.action == "Result"
			and notice.Packet.title == "FROSTMERE" and notice.Packet.message == door.Notice,
			door.Action .. " sends exactly one Frostmere notice across choice, replay and reopen")
		check(notice ~= nil and notice.Player == player and bystanderCalls == 0 and #broadcasts == 0,
			door.Action .. " sends the notice to the finishing player alone")
	end
	service.Destroy()
end

print(string.format("%s road story ledger: %d passed, %d failed", if failed == 0 then "PASS" else "FAIL", passed, failed))
assert(failed == 0, "road story ledger regression")
