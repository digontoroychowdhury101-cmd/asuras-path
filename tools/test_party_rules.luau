--!strict
-- M2-01 session party rules and server wiring.
local _fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Rules = require("../src/shared/PartyRules")

local A, B, C, D = 1001, 1002, 1003, 1004
local passed, failed = 0, 0

local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function rejects(result: Rules.Result, reason: string): boolean
	return not result.ok and result.reason == reason
end

local function fresh(): Rules.Store
	local result = Rules.create("alpha", A, 10)
	local party = assert(result.party)
	check("create succeeds", result.ok)
	check("leader starts alone", party.leaderId == A and #party.members == 1 and party.members[1] == A)
	return { alpha = party }
end

local function allow(): boolean
	return true
end

local store = fresh()
local calls: { { partyId: string, userId: number } } = {}
local function friendOfLeader(partyId: string, userId: number): boolean
	table.insert(calls, { partyId = partyId, userId = userId })
	return partyId == "alpha" and userId == B
end

check("friend joins", Rules.join(store, "alpha", B, friendOfLeader).ok)
check("both members in join order", table.concat(store.alpha.members, ",") == "1001,1002")
check("non-friend is rejected", rejects(Rules.join(store, "alpha", C, friendOfLeader), "not_friend"))
check("rejected join leaves the roster unchanged", table.concat(store.alpha.members, ",") == "1001,1002")
check("existing member cannot join again", rejects(Rules.join(store, "alpha", B, friendOfLeader), "in_party"))
check("predicate sees the requested party and user once per eligible attempt", #calls == 2
	and calls[1].partyId == "alpha" and calls[1].userId == B
	and calls[2].partyId == "alpha" and calls[2].userId == C)
check("third player joins", Rules.join(store, "alpha", C, allow).ok)
check("cap includes leader", #store.alpha.members == Rules.MAX_PARTY_SIZE and Rules.MAX_PARTY_SIZE == 3)
check("full party rejects a fourth player with permission", rejects(Rules.join(store, "alpha", D, allow), "full")
	and table.concat(store.alpha.members, ",") == "1001,1002,1003")
check("cannot join a missing party", rejects(Rules.join(store, "missing", D, allow), "no_party"))
check("member can leave", Rules.leave(store, "alpha", B).ok)
check("member leave preserves leader and order", store.alpha.leaderId == A and table.concat(store.alpha.members, ",") == "1001,1003")
check("leader can leave", Rules.leave(store, "alpha", A).ok)
check("party ends at one", store.alpha == nil)
check("cannot join an ended party", rejects(Rules.join(store, "alpha", D, allow), "no_party"))

store = fresh()
store.beta = assert(Rules.create("beta", C, 10).party)
check("rejects leaving another party", rejects(Rules.leave(store, "beta", A), "not_member")
	and #store.beta.members == 1 and store.beta.members[1] == C)
check("rejects leave from someone without a party", rejects(Rules.leave(store, "alpha", D), "not_member"))
check("existing member cannot join another party", rejects(Rules.join(store, "beta", A, allow), "in_party"))
check("cannot leave a missing party", rejects(Rules.leave(store, "missing", A), "no_party"))
check("party ends at zero", Rules.leave(store, "alpha", A).ok and store.alpha == nil)

store = fresh()
assert(Rules.join(store, "alpha", C, allow).ok)
assert(Rules.join(store, "alpha", D, allow).ok)
check("disconnect cleanup succeeds", Rules.removeOnDisconnect(store, C).ok)
check("disconnect removes member and preserves the leader", store.alpha.leaderId == A
	and table.concat(store.alpha.members, ",") == "1001,1004")
Rules.removeOnDisconnect(store, D)
check("disconnect ends party at one", store.alpha == nil)

store = fresh()
assert(Rules.join(store, "alpha", C, allow).ok)
assert(Rules.join(store, "alpha", B, allow).ok)
check("leader handoff keeps earliest joiner, even with higher id", Rules.leave(store, "alpha", A).ok
	and store.alpha.leaderId == C and table.concat(store.alpha.members, ",") == "1003,1002")
Rules.removeOnDisconnect(store, C)
check("successor disconnect ends party", store.alpha == nil)

local sourceOk, source = pcall(_fs.readFile, "src/server/Services/PartyService.luau")
check("PartyService source exists", sourceOk)
if sourceOk then
	local function has(fragment: string): boolean
		return string.find(source, fragment, 1, true) ~= nil
	end

	check("handler rejects missing and extra fields", has("local function handle") and has("if not fields[key]")
		and has("count ~= expected"))
	check("handler checks the payload and action types", has('type(payload) ~= "table"') and has('type(payload.action) ~= "string"'))
	check("handler validates party and altar key types", has("validPartyId(payload.partyId)")
		and has('type(value) == "string"') and has("#value >= 1") and has("#value <= MAX_PARTY_ID_LENGTH")
		and has("string.match(value, GUID_PATTERN)") and has('type(payload.altarKey) ~= "number"'))
	check("handler uses IntentProtocol budget", has("require(Shared.Shared.IntentProtocol)") and has("Budget.Take("))
	check("handler checks server root position against tagged altars", has('ALTAR_TAG = "AsuraAltar"')
		and has("CollectionService:GetTagged(ALTAR_TAG)") and has('"HumanoidRootPart"') and has(".Magnitude <= ALTAR_RADIUS"))
	check("altar join checks both roots at the same tagged altar", has("CollectionService:HasTag(altar.tagged, ALTAR_TAG)")
		and has("nearPart(leader, altar.part) and nearPart(player, altar.part)"))
	check("service cleans up on disconnect", has("Players.PlayerRemoving:Connect") and has("Rules.removeOnDisconnect"))
	check("service protects friendship checks with pcall", has("pcall(member.IsFriendsWithAsync, member, player.UserId)"))
	check("leave validates membership without requiring an altar", has('elseif action == "leave" and Rules.leave(parties, partyId, player.UserId).ok'))
	check("service has no invite recipient report", not has("GameInvitePromptClosed") and not has("recipientIds")
		and not has('action == "report"'))
	check("service has no save dependencies", not has("DataStore") and not has("SaveService"))
end

local mapSource = _fs.readFile("src/shared/InputMap.luau")
local controller = _fs.readFile("src/client/Controllers/PartyAltar.luau")
local KeyCode = setmetatable({}, { __index = function(_, name) return name end })
local InputMap = luau.load(mapSource, { environment = { Enum = { KeyCode = KeyCode } } })()
check("party keys differ from the Rest keys", InputMap.PartyPromptKey ~= InputMap.PromptKey
	and InputMap.PartyPromptPad ~= InputMap.PromptPad)
-- The pad button is a deliberate share with Sprint (orchestrator decision 4 Dec 2026, creator may overrule): every
-- pad button is bound, Sprint yields while a party prompt shows (InputController), and prompts are off while the
-- altar menu, dialogue or a cinematic is up (HudVisibility), so D-Left's menu step never meets a party prompt.
for _, binding in InputMap.Bindings do
	check("party keys differ from " .. binding.Command, not table.find(binding.Keys, InputMap.PartyPromptKey)
		and (binding.Command == "Sprint" or not table.find(binding.Pad, InputMap.PartyPromptPad)))
end
check("party key differs from menu navigation keys", InputMap.menuStep({ Name = InputMap.PartyPromptKey }) == nil)
check("party pad shares only Sprint's button", InputMap.PartyPromptPad == "DPadLeft")

if sourceOk then
	check("PartyService tags the prompt and applies the party binding",
		source:find("CollectionService:AddTag(prompt, InputMap.PartyPromptTag)", 1, true) ~= nil
		and source:find("InputMap.applyPrompt(prompt, true)", 1, true) ~= nil)
end
local addAt = controller:find("local function addPrompt", 1, true)
local bindAt = addAt and controller:find("InputMap.applyPrompt(instance, true)", addAt, true)
local refreshAt = addAt and controller:find("refreshPrompt(instance)", addAt, true)
check("PartyAltar binds tagged prompts before enabling them",
	controller:find("GetInstanceAddedSignal(InputMap.PartyPromptTag)", 1, true) ~= nil
	and bindAt ~= nil and refreshAt ~= nil and bindAt < refreshAt)

local partyPrompt = { Enabled = true }
local restPrompt = { Enabled = true }
InputMap.applyPrompt(partyPrompt, true)
InputMap.applyPrompt(partyPrompt) -- InputController re-applies the binding on PromptShown.
InputMap.applyPrompt(restPrompt)
check("re-applying prompt bindings keeps Party and Rest on different keys",
	partyPrompt.KeyboardKeyCode == InputMap.PartyPromptKey and restPrompt.KeyboardKeyCode == InputMap.PromptKey
	and partyPrompt.GamepadKeyCode == InputMap.PartyPromptPad and restPrompt.GamepadKeyCode == InputMap.PromptPad)
local visible = {
	{ Enabled = true, Key = restPrompt.KeyboardKeyCode, Pad = restPrompt.GamepadKeyCode },
	{ Enabled = true, Key = partyPrompt.KeyboardKeyCode, Pad = partyPrompt.GamepadKeyCode },
}
for _, device in { "Keyboard", "Gamepad", "Touch" } do
	local route, index = InputMap.routeInteract(device, visible, false)
	check(device .. " Interact still selects Rest with Party shown", route == "Prompt" and index == 1)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
