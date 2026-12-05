--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Rules = require("../src/shared/WitnessRules")
local Progress = require("../src/shared/ProgressionRules")
local Catalog = require("../src/shared/NarrativeCatalog")
local services = "src/server/Services/"
local actionsSource = fs.readFile(services .. "DialogueActions.luau"):gsub("\r\n", "\n")
local dialogueSource = fs.readFile(services .. "DialogueService.luau"):gsub("\r\n", "\n")
local Vector3 = roblox.Vector3
local Quest = luau.load(fs.readFile("src/shared/QuestRules.luau"), { environment = { Vector3 = Vector3 } })()

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local A, B, C = 1001, 1002, 1003
local origin = Vector3.new(0, 0, 0)
local function member(id: number, x: number): Rules.Member
	return {
		userId = id, position = Vector3.new(x, 0, 0), partyId = "alpha",
		alive = true, inDuel = false, leaving = false, hunted = false,
	}
end

local first, second, third = member(A, 0), member(B, 60), member(C, 1)
local function eligible(other: Rules.Member): { number }
	return Rules.witnesses(A, origin, { first, other })
end
check("60 studs is in range and the reader is excluded", table.concat(eligible(second), ",") == tostring(B))
second.position = Vector3.new(60.01, 0, 0)
check("60.01 studs is out of range", #eligible(second) == 0)
second.position = nil
check("a member without a position is excluded", #eligible(second) == 0)
second.position = origin
second.partyId = "beta"
check("a stranger is excluded", #eligible(second) == 0)
second.partyId = "alpha"
local unavailable: { { name: string, change: (Rules.Member) -> () } } = {
	{ name = "dead", change = function(m) m.alive = false end },
	{ name = "dueling", change = function(m) m.inDuel = true end },
	{ name = "leaving", change = function(m) m.leaving = true end },
	{ name = "hunted", change = function(m) m.hunted = true end },
}
for _, state in unavailable do
	local other = member(B, 1)
	state.change(other)
	check(state.name .. " members are excluded", #eligible(other) == 0)
end
first.partyId = nil
check("a reader with no party has no witnesses", #eligible(second) == 0)
first.partyId = "alpha"
check("three-member party returns two sorted unique witnesses",
	table.concat(Rules.witnesses(A, origin, { third, second, first, second }), ",") == "1002,1003")

local active: { any } = {}
local profiles: { [number]: any } = {}
local players: any = {}
function players:GetPlayers()
	return table.clone(active)
end
function players:GetPlayerByUserId(id: number)
	for _, player in active do
		if player.UserId == id then return player end
	end
	return nil
end
local removing: ((any) -> ())? = nil
players.PlayerRemoving = {
	Connect = function(_, fn)
		removing = fn
		return { Disconnect = function() removing = nil end }
	end,
}
local floor = {}
local function join(id: number, x: number, partyId: string?): any
	local root = { Position = Vector3.new(x, 0, 0), IsA = function(_, class) return class == "BasePart" end }
	local humanoid = { Health = 100 }
	local character = {
		FindFirstChild = function(_, name) return if name == "HumanoidRootPart" then root else nil end,
		FindFirstChildOfClass = function(_, class) return if class == "Humanoid" then humanoid else nil end,
		IsDescendantOf = function(_, parent) return parent == floor end,
	}
	local player = {
		UserId = id, DisplayName = "Player " .. id, Parent = players, Character = character,
		root = root, humanoid = humanoid, partyId = partyId, session = { Leaving = false },
	}
	table.insert(active, player)
	profiles[id] = profiles[id] or { qiEssence = 0, inventory = { LoreEntries = {}, Materials = {} }, souls = { world = { story = {} } } }
	return player
end
local reader = join(A, 0, "alpha")
local witness = join(B, 60, "alpha")
local far = join(C, 60.01, "alpha")
local world = {
	Flush = function() end,
	GetSession = function(id) local p = players:GetPlayerByUserId(id); return p and p.session end,
	IsInBossFight = function(id) local p = players:GetPlayerByUserId(id); return p ~= nil and p.session.Fight ~= nil end,
}
local beforeTransaction: (() -> ())? = nil
local pending: { [number]: boolean } = {}
local actionModules = {
	PersistenceService = {
		Get = function(id) return profiles[id] end,
		Transaction = function(id: number, update: (any) -> any)
			if pending[id] then return false, "Profile is busy" end
			pending[id] = true
			if beforeTransaction then beforeTransaction() end
			local success, result = pcall(update, profiles[id])
			pending[id] = nil
			return success, result
		end,
	},
	CharacterService = {}, AIService = {}, WorldService = world, ShopService = {}, LootService = {},
}
local actualActions = luau.load(actionsSource, { environment = {
	game = { GetService = function()
		return { AsurasPath = { Shared = {
			ProgressionRules = Progress, NarrativeCatalog = Catalog, EndingRules = {}, QuestRules = Quest,
		} } }
	end },
	script = { Parent = actionModules },
	require = function(value) return assert(value, "unmapped action dependency") end,
} })()
local shareCount = 0
actualActions.OnShared(function() shareCount += 1 end)
local subscribed = false
local calls: { { player: any, kind: string, id: string } } = {}
local refreshed: { number } = {}
local notices: { { player: any, packet: any } } = {}
local beforeWrite: (() -> ())? = nil
local actions = { share = actualActions.share }
function actions.OnShared(listener)
	assert(not subscribed, "duplicate witness subscription")
	subscribed = true
	local disconnect = actualActions.OnShared(listener)
	return function()
		disconnect()
		subscribed = false
	end
end
function actions.lore(player: any, id: string, valid: () -> boolean): (boolean, string?)
	table.insert(calls, { player = player, kind = "Lore", id = id })
	if beforeWrite then beforeWrite() end
	return actualActions.lore(player, id, valid)
end
function actions.quest(player: any, id: string, valid: () -> boolean): (boolean, string?)
	table.insert(calls, { player = player, kind = "Step", id = id })
	if beforeWrite then beforeWrite() end
	return actualActions.quest(player, id, valid)
end
function actions.refresh(id: number)
	table.insert(refreshed, id)
end
local remote = {
	FireClient = function(_, player, packet)
		table.insert(notices, { player = player, packet = packet })
	end,
}
local function get(id: number): any
	return players:GetPlayerByUserId(id)
end
local serverModules = {
	DialogueActions = actions,
	PersistenceService = actionModules.PersistenceService,
	PartyService = { PartyIdOf = function(id) local p = get(id); return p and p.partyId end },
	CharacterService = {
		IsInDuel = function(id) local p = get(id); return p ~= nil and p.inDuel == true end,
		GetEntity = function(id)
			local player = get(id)
			return player and { Player = player, Model = player.Character, Root = player.actorRoot or player.root,
				Humanoid = player.humanoid, Fighter = { State = player.state or "Idle" }, Respawning = player.respawning }
		end,
	},
	WorldService = world,
	AIService = { IsHunting = function(id) local p = get(id); return p ~= nil and p.hunted == true end },
}
local sharedModules = {
	WitnessRules = Rules, QuestRules = Quest,
	NarrativeCatalog = Catalog,
}
local gameMock = {
	GetService = function(_, name)
		if name == "Players" then return players end
		assert(name == "ReplicatedStorage", name)
		return { AsurasPath = { Shared = sharedModules, Net = { WaitForChild = function(_, key)
			assert(key == "DialogueIntent", key)
			return remote
		end } } }
	end,
}
local Service = luau.load(fs.readFile("src/server/Services/WitnessService.luau"), {
	environment = {
		task = task, game = gameMock, workspace = floor, script = { Parent = serverModules },
		require = function(value) return assert(value, "unmapped witness dependency") end,
	},
})()
Service.Start()
check("Start subscribes to shared actions and player removal", subscribed and removing ~= nil)

local function fire(player: any, kind: string, id: string)
	actions.share(player, kind, id)
end
local function clearEvidence()
	table.clear(calls)
	table.clear(refreshed)
	table.clear(notices)
end
local function read(player: any, id: string)
	-- Model the direct read before the server emits its success event.
	Progress.discover(profiles[player.UserId], id, Catalog.Lore[id].Qi)
	fire(player, "Lore", id)
end

reader.actorRoot = { Position = Vector3.new(200, 0, 0) }
local beforeLore = shareCount
read(reader, "Pillars")
check("the lore write emits no extra share", shareCount == beforeLore + 1)
check("the shared lore action targets only the nearby witness of the reader's current root and uses the validated id",
	#calls == 1 and calls[1].player == witness and calls[1].kind == "Lore" and calls[1].id == "Pillars")
check("the witness has their own LoreEntries flag and Essence",
	profiles[B].inventory.LoreEntries.Pillars == true and profiles[B].qiEssence == 100)
check("the far witness gets no flag or Essence",
	not profiles[C].inventory.LoreEntries.Pillars and profiles[C].qiEssence == 0)
far.root.Position = Vector3.new(140, 0, 0)
check("the witness gets a Result notice without a dialogue node",
	#notices == 1 and notices[1].player == witness and notices[1].packet.action == "Result"
	and notices[1].packet.message:find(reader.DisplayName, 1, true) ~= nil
	and notices[1].packet.message:find(sharedModules.NarrativeCatalog.Lore.Pillars.Title, 1, true) ~= nil
	and notices[1].packet.node == nil and notices[1].packet.view == nil)
check("only the witness view is refreshed", #refreshed == 1 and refreshed[1] == B)
read(reader, "Pillars")
check("a repeated success skips the witness action and notice", #calls == 1 and #notices == 1)
read(witness, "Pillars")
check("a direct read and repeated sharing pay each player once per tablet",
	profiles[A].qiEssence == 100 and profiles[B].qiEssence == 100)

assert(removing)(witness)
table.remove(active, assert(table.find(active, witness)))
witness.Parent = nil
witness = join(B, 1, "alpha")
far.root.Position = Vector3.new(2, 0, 0)
clearEvidence()
read(reader, "Pillars")
check("a rejoined witness with the tablet gets no action, notice, refresh or extra Essence",
	#calls == 1 and calls[1].player == far and #notices == 1 and notices[1].player == far
	and #refreshed == 1 and refreshed[1] == C and profiles[B].qiEssence == 100)
check("a witness missing the tablet gets a write and notice",
	profiles[C].inventory.LoreEntries.Pillars == true and profiles[C].qiEssence == 100
	and #notices == 1 and notices[1].player == far)
far.root.Position = Vector3.new(140, 0, 0)
clearEvidence()
profiles[B].inventory.LoreEntries.Pillars = nil
fire(reader, "Lore", "Pillars")
check("skipping an owned tablet still marks it seen for this session", #calls == 0 and #notices == 0 and #refreshed == 0)
profiles[B].inventory.LoreEntries.Pillars = true

clearEvidence()
beforeWrite = function() witness.partyId = "beta" end
fire(reader, "Lore", "Feast")
beforeWrite = nil
check("the write callback rejects a party change after selection",
	#calls == 1 and not profiles[B].inventory.LoreEntries.Feast and #notices == 0)
witness.partyId = "alpha"
beforeWrite = function() witness.root.Position = Vector3.new(61, 0, 0) end
fire(reader, "Lore", "Feast")
beforeWrite = nil
check("the write callback rejects movement after selection",
	#calls == 2 and not profiles[B].inventory.LoreEntries.Feast and #notices == 0)
witness.root.Position = origin
clearEvidence()
witness.session.Fight = {}
fire(reader, "Lore", "Feast")
witness.session.Fight = nil
check("a witness already in a boss fight is excluded", #calls == 0 and #notices == 0 and #refreshed == 0)
witness.state = "KO"
fire(reader, "Lore", "Feast")
witness.state = nil
check("a witness already KO is excluded", #calls == 0 and #notices == 0 and #refreshed == 0)

beforeTransaction = function() witness.session.Fight = {} end
fire(reader, "Lore", "Feast")
beforeTransaction = nil
check("entering a boss fight before the transaction callback refuses the witness write",
	#calls == 1 and not profiles[B].inventory.LoreEntries.Feast and #notices == 0 and #refreshed == 0)
witness.session.Fight = nil
clearEvidence()
beforeTransaction = function() witness.state = "KO" end
fire(reader, "Lore", "Feast")
beforeTransaction = nil
check("becoming KO before the transaction callback refuses the witness write",
	#calls == 1 and not profiles[B].inventory.LoreEntries.Feast and #notices == 0 and #refreshed == 0)
witness.state = nil

clearEvidence()
beforeTransaction = function() task.wait(0.05) end
read(reader, "Feast")
check("the healthy witness has a pending transaction before the duplicate share", pending[B] == true and #notices == 0)
fire(reader, "Lore", "Feast")
task.wait(0.6)
beforeTransaction = nil
check("a pending write reserves the tablet and a healthy witness can retry after a refusal",
	#calls == 1 and #notices == 1 and profiles[B].inventory.LoreEntries.Feast and profiles[B].qiEssence == 225)

clearEvidence()
fire(reader, "Step", "show")
check("a witness missing the preceding step is skipped without a notice or refresh",
	#calls == 1 and calls[1].player == witness and calls[1].id == "show"
	and #notices == 0 and #refreshed == 0 and not profiles[B].souls.world.story[Quest.Flags.Shown])
clearEvidence()
local beforeStep = shareCount
fire(reader, "Step", "accept")
check("the quest write emits no extra share", shareCount == beforeStep + 1)
check("a shared step writes only the witness's flag",
	#calls == 1 and calls[1].player == witness and calls[1].id == "accept"
	and profiles[B].souls.world.story[Quest.Flags.Accepted] == true
	and profiles[A].souls.world.story[Quest.Flags.Accepted] == nil)
check("a shared step refreshes the witness and sends only their notice",
	#refreshed == 1 and refreshed[1] == B and #notices == 1 and notices[1].player == witness
	and notices[1].packet.action == "Result" and notices[1].packet.node == nil)
clearEvidence()
beforeWrite = function() error("simulated save failure") end
fire(reader, "Step", "lift")
beforeWrite = nil
check("a thrown quest action leaves the reader alone and sends no notice",
	#calls == 1 and #notices == 0 and #refreshed == 0 and not profiles[B].souls.world.story[Quest.Flags.Lifted])

clearEvidence()
local beforeLiftQi = profiles[B].qiEssence
fire(reader, "Step", "lift")
check("the shared lift applies the bell step and reward to the witness",
	#calls == 1 and calls[1].id == "lift" and #notices == 1 and profiles[B].souls.world.story[Quest.Flags.Lifted]
	and not profiles[A].souls.world.story[Quest.Flags.Lifted] and profiles[B].qiEssence == beforeLiftQi + Quest.Reward.Qi
	and profiles[B].inventory.Materials[Quest.Reward.Material] == Quest.Reward.Count)

clearEvidence()
fire(reader, "Step", "accept")
check("a recorded step is skipped for the current witness session", #calls == 0)
assert(removing)(witness)
table.remove(active, assert(table.find(active, witness)))
witness.Parent = nil
witness = join(B, 1, "alpha")
fire(reader, "Step", "accept")
check("PlayerRemoving clears the once set and preserves the saved step",
	#calls == 1 and calls[1].player == witness and profiles[B].souls.world.story[Quest.Flags.Accepted] == true
	and #notices == 0 and #refreshed == 0)

fire(reader, "Step", "show")
check("the witness can take the next step after rejoining", profiles[B].souls.world.story[Quest.Flags.Shown] == true)
Service.Destroy()
check("Destroy disconnects both subscriptions", not subscribed and removing == nil)
Service.Start()
clearEvidence()
fire(reader, "Step", "show")
check("Destroy clears the session's once set", #calls == 1 and calls[1].player == witness)

do
	local firstReader = join(2001, 500, "beta")
	local firstWitness = join(2002, 501, "beta")
	local secondReader = join(2003, 510, "gamma")
	local secondWitness = join(2004, 511, "gamma")
	clearEvidence()
	beforeTransaction = function() task.wait(0.05) end
	read(firstReader, "Founder")
	check("the first party's write is pending when the other party shares",
		pending[firstWitness.UserId] == true and #notices == 0)
	read(secondReader, "Pillars")
	check("both parties reach their saves before either save finishes",
		pending[firstWitness.UserId] == true and pending[secondWitness.UserId] == true and #notices == 0)
	task.wait(0.6)
	beforeTransaction = nil
	check("concurrent shares in different parties write and notify each witness once",
		profiles[firstWitness.UserId].inventory.LoreEntries.Founder == true
		and profiles[secondWitness.UserId].inventory.LoreEntries.Pillars == true
		and #calls == 2 and #notices == 2 and #refreshed == 2)
end

do
	-- Two shared receivers in this fixture make both profiles contend for the lock.
	local firstReader = join(3001, 600, "delta")
	local secondReader = join(3002, 700, "delta")
	local firstWitness = join(3003, 650, "delta")
	local secondWitness = join(3004, 651, "delta")
	clearEvidence()
	beforeTransaction = function() task.wait(0.05) end
	read(firstReader, "Founder")
	check("the same-party shares overlap an in-flight save to a shared witness",
		pending[firstWitness.UserId] == true and #notices == 0)
	read(secondReader, "Pillars")
	task.wait(0.6)
	beforeTransaction = nil
	for _, receiver in { firstWitness, secondWitness } do
		local profile = profiles[receiver.UserId]
		check(receiver.DisplayName .. " gets both concurrent tablets and each reward once",
			profile.inventory.LoreEntries.Founder == true and profile.inventory.LoreEntries.Pillars == true
			and profile.qiEssence == Catalog.Lore.Founder.Qi + Catalog.Lore.Pillars.Qi)
	end
	check("same-party concurrent shares send one refresh and notice per witness and tablet", #notices == 4 and #refreshed == 4)
end
Service.Destroy()

do
	local readPrompt: ((any, string) -> ())? = nil
	local liftPrompt: ((any) -> ())? = nil
	local choose: ((any, any) -> ())? = nil
	local reply: any = nil
	local failAction = false
	local function connect()
		return { Disconnect = function() end }
	end
	local dialogueRemote = {
		OnServerEvent = { Connect = function(_, fn) choose = fn; return connect() end },
		FireClient = function(_, _, packet) reply = packet end,
	}
	local catalog = sharedModules.NarrativeCatalog
	local globals = {
		Vector3 = Vector3,
		game = { GetService = function(_, name)
			if name == "Players" then return players end
			if name == "RunService" then return { Heartbeat = { Connect = connect } } end
			assert(name == "ReplicatedStorage")
			return { AsurasPath = { Shared = {
				NarrativeCatalog = catalog, QuestRules = Quest,
				DialogueRules = require("../src/shared/DialogueRules"),
				IntentProtocol = require("../src/infrastructure/IntentProtocol"),
				WorldDefinitions = {}, EndingRules = { stage = function() return "Bound" end, linNode = function() return "Greeting" end },
			}, Net = { WaitForChild = function() return dialogueRemote end } } }
		end },
		script = { Parent = {
			AIService = serverModules.AIService,
			WorldService = { Flush = function() end },
			DialogueActions = {
				near = function() return true end, view = function() return {} end,
				opening = function() return "BellOffer" end, refresh = function() end,
				lore = function() return not failAction end,
				choose = function(_, npc, action, quest)
					assert(npc == "Lin" and Quest.Actions[action] == quest and quest.Step == "accept")
					return not failAction
				end,
				followup = actualActions.followup,
				lift = function() return { action = if failAction then "Refused" else "Result" } end,
				share = actualActions.share,
			},
			NarrativeWorld = { build = function(_, lore, lift)
				readPrompt, liftPrompt = lore, lift
				return { Destroy = function() end }, {}
			end },
		} },
		require = function(value) return assert(value, "unmapped dialogue dependency") end,
	}
	local Dialogue = luau.load(dialogueSource, { environment = globals })()
	Dialogue.Start()
	local events: { { player: any, kind: string, id: string } } = {}
	actualActions.OnShared(function() error("simulated listener failure") end)
	local disconnect = actualActions.OnShared(function(player, kind, id)
		table.insert(events, { player = player, kind = kind, id = id })
	end)
	assert(readPrompt)(reader, "Pillars")
	check("the lore hook preserves the reader's packet and shares the validated lore id",
		reply.action == "Lore" and #events == 1 and events[1].player == reader and events[1].kind == "Lore"
		and events[1].id == "Pillars")
	Dialogue.Open(reader, "Lin")
	assert(choose)(reader, { action = "Choose", index = 1, revision = reply.revision })
	check("the errand hook preserves the next node and reports the validated NPC step",
		reply.node == "BellAccepted" and #events == 2 and events[2].kind == "Step" and events[2].id == "accept")
	assert(liftPrompt)(reader)
	check("the bell hook reports the successful lift",
		reply.action == "Result" and #events == 3 and events[3].kind == "Step" and events[3].id == "lift")
	failAction = true
	assert(readPrompt)(reader, "Pillars")
	Dialogue.Open(reader, "Lin")
	assert(choose)(reader, { action = "Choose", index = 1, revision = reply.revision })
	assert(liftPrompt)(reader)
	check("refused lore, quest and bell actions do not emit an event", #events == 3)
	disconnect()
	failAction = false
	assert(readPrompt)(reader, "Pillars")
	check("the hook disconnect removes the listener", #events == 3)
	Dialogue.Destroy()
end

do
	local called = false
	local disconnect: () -> ()
	actualActions.OnShared(function()
		disconnect()
		error("simulated listener failure")
	end)
	disconnect = actualActions.OnShared(function() called = true end)
	actualActions.share(reader, "Lore", "Pillars")
	check("dispatch uses a snapshot even when a listener disconnects and throws", called)

	local beforeClear = shareCount
	actualActions.clearShared()
	actualActions.share(reader, "Lore", "Pillars")
	check("clearShared removes all listeners", shareCount == beforeClear)
end

local function requireCount(source: string): number
	local _, count = source:gsub("require%(", "")
	return count
end
for name, source in { DialogueService = dialogueSource, DialogueActions = actionsSource } do
	local path = services .. name .. ".luau"
	-- The compatibility runner cannot spawn processes. Its baseline is the count from git show HEAD.
	local baseline = 10
	local exec = (process :: any).exec
	if exec then
		local head = exec("git", { "show", "HEAD:" .. path })
		assert(head.ok, head.stderr)
		baseline = requireCount(head.stdout)
	end
	check(name .. " has the same require count as HEAD", requireCount(source) == baseline)
end

local _, lineCount = dialogueSource:gsub("\n", "")
if dialogueSource:sub(-1) ~= "\n" then lineCount += 1 end
check("DialogueService stays at 149 lines and under 150", lineCount == 149 and lineCount < 150)

local shareCall = "Actions%s*%.%s*share%s*%("
local _, shareSites = dialogueSource:gsub(shareCall, "")
check("DialogueService has exactly three share call sites", shareSites == 3)
for _, name in { "lore", "quest", "step", "lift" } do
	-- Module functions start at column one. Their closing end is unindented and nested ends are indented.
	local body = actionsSource:match("\nfunction Actions%." .. name .. "%([^\n]*\n(.-)\nend\n")
	check("Actions." .. name .. " does not share from its body", body ~= nil and body:find(shareCall) == nil)
end

print(string.format("M2-05 witness: %d passed, %d failed", passed, failed))
process.exit(if failed == 0 then 0 else 1)
