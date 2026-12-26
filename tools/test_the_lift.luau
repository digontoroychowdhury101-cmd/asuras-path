--!nonstrict
-- Expansion card M2-04, "The Lift" (DESIGN.md EX-43). The offline half of its acceptance:
--   1. the server holds the down timer and the lifted-once flag, and checks the lifter's range (the pure LiftRules, then
--      the real LiftService against stub CharacterService, PartyService and Roblox instances, and the real
--      CharacterService.HoldRespawn on stub entities);
--   2. carried Essence still drops where the player fell, and the Lift restores health only (the real
--      WorldService onPlayerDeath: the death and the stain are recorded at the knockout either way; a lifted player gets
--      no gourd refill and no region reset; a returning player gets both, when they return);
--   3. the timer, the once-per-fight rule and giving up. The Play probe is tools/probes/m2_04_lift.luau; the two-player
--      check is owed in Studio.
-- Run from the project root: python3 tools/lune_compat.py tools/test_the_lift.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Rules = require("../src/shared/LiftRules")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function read(path: string): string
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end

-------------------------------------------------------------------------------------------------
-- 1. LiftRules: who can be held down, the timer, the hold, the range and the once-per-fight flag
-------------------------------------------------------------------------------------------------

local A, B, C = 1001, 1002, 1003
local here = Vector3.new(0, 3, 0)
local function member(id: number, x: number, party: string?): Rules.Member
	return { userId = id, partyId = party or "alpha", position = Vector3.new(x, 3, 0), alive = true,
		inDuel = false, inBossFight = false, leaving = false }
end
local function fallen(id: number): Rules.Member
	local m = member(id, 0)
	m.alive, m.position = false, nil
	return m
end

check("the card's numbers", Rules.DOWN_SECONDS == 20 and Rules.HEALTH == 0.5 and Rules.NEAR == 60
	and Rules.REACH >= Rules.PROMPT_DISTANCE and Rules.HOLD_SECONDS > Rules.HOLD_SLACK)

do
	local state = Rules.new()
	check("a friend at 60 studs holds the fallen player down", Rules.fall(state, fallen(A), here, true, { fallen(A), member(B, 60) }, 100) ~= nil)
	local down = state.downs[A]
	check("the down timer ends 20 s after the fall, on the server clock", down ~= nil and down.endsAt == 120 and down.partyId == "alpha")
	check("a second knockout while down is not a second down", Rules.fall(state, fallen(A), here, true, { member(B, 1) }, 101) == nil
		and state.downs[A] == down)
end

local refused: { { name: string, victim: Rules.Member?, friend: Rules.Member?, grounded: boolean? } } = {
	{ name = "a friend at 60.01 studs is too far", friend = member(B, 60.01) },
	{ name = "a stranger does not count", friend = member(B, 1, "beta") },
	{ name = "a friend in a duel does not count", friend = (function() local m = member(B, 1); m.inDuel = true; return m end)() },
	{ name = "a friend in a boss fight does not count", friend = (function() local m = member(B, 1); m.inBossFight = true; return m end)() },
	{ name = "a friend who is leaving does not count", friend = (function() local m = member(B, 1); m.leaving = true; return m end)() },
	{ name = "a friend who is down does not count", friend = (function() local m = member(B, 1); m.alive = false; return m end)() },
	{ name = "a player with no party falls as before", victim = (function() local m = fallen(A); m.partyId = nil; return m end)() },
	{ name = "a knockout in a duel is never held", victim = (function() local m = fallen(A); m.inDuel = true; return m end)() },
	{ name = "a knockout in a boss fight is never held", victim = (function() local m = fallen(A); m.inBossFight = true; return m end)() },
	{ name = "a leaving player is never held", victim = (function() local m = fallen(A); m.leaving = true; return m end)() },
	{ name = "a fall with no ground under it (the void) is never held", grounded = false },
}
for _, case in refused do
	local state = Rules.new()
	local victim = case.victim or fallen(A)
	local friend = case.friend or member(B, 1)
	check(case.name, Rules.fall(state, victim, here, if case.grounded == nil then true else case.grounded, { victim, friend }, 0) == nil
		and next(state.downs) == nil)
end
do
	local state = Rules.new()
	check("the fallen player never counts as their own friend", Rules.fall(state, fallen(A), here, true, { member(A, 0) }, 0) == nil)
end

-- The timer.
do
	local state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	check("at 19.99 s the player is still down", #Rules.expire(state, 19.99) == 0 and state.downs[A] ~= nil)
	local ended = Rules.expire(state, 20)
	check("at 20 s the timer ends the down state once", #ended == 1 and ended[1] == A and state.downs[A] == nil
		and #Rules.expire(state, 21) == 0)
end

-- Giving up.
do
	local state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	check("the fallen player can give up", Rules.giveUp(state, A) and state.downs[A] == nil)
	check("giving up twice does nothing", not Rules.giveUp(state, A))
	check("a player who is not down cannot give up", not Rules.giveUp(state, C))
	check("giving up spends no Lift", not state.lifted[A])
end

-- The hold and the range.
do
	local state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	check("a friend 10.01 studs from the body cannot start a hold", not Rules.beginHold(state, A, member(B, Rules.REACH + 0.01), 1))
	check("a stranger beside the body cannot start a hold", not Rules.beginHold(state, A, member(C, 1, "beta"), 1))
	local self = member(A, 0)
	check("the fallen player cannot lift themselves", not Rules.beginHold(state, A, self, 1))
	local friend = member(B, Rules.REACH)
	check("a friend at 10 studs can start a hold", Rules.beginHold(state, A, friend, 1))
	check("a second friend waits while the first holds", not Rules.beginHold(state, A, member(C, 1), 1.1))
	check("the hold cannot finish before the server's 1.5 s (less the slack)",
		not Rules.finish(state, A, friend, 1 + Rules.HOLD_SECONDS - Rules.HOLD_SLACK - 0.01) and state.downs[A] ~= nil)
	check("another player cannot finish someone else's hold", not Rules.finish(state, A, member(C, 1), 3))
	check("the hold finishes on time and lifts", Rules.finish(state, A, friend, 1 + Rules.HOLD_SECONDS - Rules.HOLD_SLACK))
	check("a Lift ends the down state and sets the lifted flag", state.downs[A] == nil and state.lifted[A] == true)
	check("a lifted player is not lifted twice", not Rules.finish(state, A, friend, 4))
end
do
	-- The server clock owns the hold, whichever order the release and the trigger arrive in.
	local state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	local friend = member(B, 3)
	Rules.beginHold(state, A, friend, 2)
	Rules.endHold(state, A, B, 2.5)
	check("a hold released after 0.5 s does not lift, even if the trigger comes later", not Rules.finish(state, A, friend, 9))
	Rules.beginHold(state, A, friend, 10)
	Rules.endHold(state, A, B, 11.5)
	check("a full hold lifts when its release arrives before the trigger", Rules.finish(state, A, friend, 11.5))
end
do
	-- Range is re-checked while the hold runs.
	local state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	local friend = member(B, 3)
	Rules.beginHold(state, A, friend, 1)
	check("a friend still in reach keeps the hold", #Rules.recheck(state, { friend }) == 0 and state.downs[A].lifter == B)
	friend.position = Vector3.new(Rules.REACH + 0.5, 3, 0)
	local dropped = Rules.recheck(state, { friend })
	check("walking out of reach drops the hold", #dropped == 1 and dropped[1] == A and state.downs[A].lifter == nil)
	friend.position = Vector3.new(3, 3, 0)
	check("a dropped hold cannot finish", not Rules.finish(state, A, friend, 5) and state.downs[A] ~= nil)
	Rules.beginHold(state, A, friend, 5)
	friend.alive = false
	check("a friend knocked out mid-hold drops it", #Rules.recheck(state, { friend }) == 1)
	friend.alive = true
	Rules.beginHold(state, A, friend, 6)
	check("a friend who left the server drops the hold", #Rules.recheck(state, {}) == 1)
	Rules.beginHold(state, A, friend, 6.2)
	friend.position = Vector3.new(Rules.REACH + 1, 3, 0)
	check("finishing re-checks the range itself", not Rules.finish(state, A, friend, 8))
	check("no hold starts once the timer has run out", not Rules.beginHold(state, A, member(B, 1), 20))
	check("no hold finishes once the timer has run out", (function()
		Rules.beginHold(state, A, member(B, 1), 19)
		return not Rules.finish(state, A, member(B, 1), 20.5)
	end)())
end
do
	-- A friend who lets go early frees the body (review round 1: one early release locked out every other friend).
	local state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5), member(C, 5) }, 0)
	local b, c = member(B, 3), member(C, 2)
	Rules.beginHold(state, A, b, 1)
	Rules.endHold(state, A, B, 1.4)
	check("an early release drops the hold", state.downs[A].lifter == nil)
	check("an early release that stays in reach is not a hold", #Rules.recheck(state, { b, c }) == 0)
	check("after B lets go early, C can start a hold", Rules.beginHold(state, A, c, 2))
	check("and C's full hold lifts", Rules.finish(state, A, c, 3.6) and state.downs[A] == nil and state.lifted[A] == true)

	state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	Rules.beginHold(state, A, b, 1)
	Rules.endHold(state, A, B, 1.4)
	check("B can hold again after letting go early", Rules.beginHold(state, A, b, 2))
	check("a trigger from the early release does not lift", not Rules.finish(state, A, b, 2.5))
	check("B's second, full hold lifts", Rules.finish(state, A, b, 3.5))

	-- A full hold let go before its trigger still lifts, unless another friend has started holding since.
	state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	Rules.beginHold(state, A, b, 1)
	Rules.endHold(state, A, B, 2.5)
	check("a full hold let go keeps its claim for the trigger", state.downs[A].lifter == B and state.downs[A].holdEnd == 2.5)
	check("a new friend takes over a released hold", Rules.beginHold(state, A, c, 2.6) and state.downs[A].lifter == C)
	check("the earlier friend's late trigger then does nothing", not Rules.finish(state, A, b, 2.7))
	check("the new friend's full hold lifts", Rules.finish(state, A, c, 4.1))
end
do
	-- One body at a time per lifter.
	local state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	Rules.fall(state, fallen(C), Vector3.new(4, 3, 0), true, { member(B, 5) }, 0)
	local friend = member(B, 2)
	Rules.beginHold(state, A, friend, 1)
	Rules.beginHold(state, C, friend, 1.2)
	check("starting a second hold drops the first", state.downs[A].lifter == nil and state.downs[C].lifter == B)
end

-- No one left to lift.
do
	local state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	check("a friend anywhere in the server keeps the player down", #Rules.forsaken(state, { member(B, 500) }) == 0 and state.downs[A] ~= nil)
	local gone = member(B, 5)
	gone.alive = false
	local ended = Rules.forsaken(state, { gone })
	check("with every friend down or gone, the player returns at once", #ended == 1 and ended[1] == A and state.downs[A] == nil)
end

-- Once per fight.
do
	local state = Rules.new()
	local friend = member(B, 2)
	Rules.fall(state, fallen(A), here, true, { friend }, 0)
	Rules.beginHold(state, A, friend, 1)
	Rules.finish(state, A, friend, 3)
	check("a lifted player who falls again in the same fight is not held", Rules.fall(state, fallen(A), here, true, { friend }, 10) == nil)
	Rules.combat(state, A, true, 10)
	Rules.combat(state, A, false, 11)
	Rules.combat(state, A, false, 30.99)
	check("19.99 s out of combat is still the same fight", state.lifted[A] == true)
	Rules.combat(state, A, true, 31)
	Rules.combat(state, A, false, 32)
	Rules.combat(state, A, false, 51.99)
	check("combat again restarts the count", state.lifted[A] == true)
	Rules.combat(state, A, false, 52)
	check("20 s out of combat ends the fight and allows a new Lift", state.lifted[A] == nil
		and Rules.fall(state, fallen(A), here, true, { friend }, 53) ~= nil)
	Rules.giveUp(state, A)
	Rules.beginHold(state, A, friend, 54) -- not down: refused
	state.lifted[A] = true
	Rules.returned(state, A)
	check("waking at the altar ends the fight too", state.lifted[A] == nil and state.calmSince[A] == nil)
end
do
	local state = Rules.new()
	Rules.fall(state, fallen(A), here, true, { member(B, 5) }, 0)
	Rules.beginHold(state, A, member(B, 1), 1)
	Rules.forget(state, B)
	check("a lifter who leaves loses the hold", state.downs[A].lifter == nil)
	state.lifted[A] = true
	Rules.forget(state, A)
	check("a fallen player who leaves is forgotten", state.downs[A] == nil and state.lifted[A] == nil)
end

-------------------------------------------------------------------------------------------------
-- 2. LiftService: the real service against stubs
-------------------------------------------------------------------------------------------------

local function signal()
	local s = { links = {} }
	function s:Connect(fn)
		local link = { fn = fn, Connected = true }
		table.insert(self.links, link)
		function link.Disconnect() link.Connected = false end
		return link
	end
	function s:Fire(...)
		for _, link in table.clone(self.links) do
			if link.Connected then link.fn(...) end
		end
	end
	return s
end

local created: { any } = {}
local function fakeInstance(class: string): any
	local attributes, tags = {}, {}
	local inst: any = { ClassName = class, Name = class, Destroyed = false, children = {}, tags = tags }
	function inst:SetAttribute(key, value) attributes[key] = value end
	function inst:GetAttribute(key) return attributes[key] end
	function inst:Destroy()
		self.Destroyed = true
		self.Parent = nil
		for _, child in self.children do child:Destroy() end
	end
	function inst:FindFirstChild(name)
		for _, child in self.children do if child.Name == name and not child.Destroyed then return child end end
		return nil
	end
	function inst:WaitForChild(name) return self:FindFirstChild(name) end
	function inst:IsA(name) return name == class end
	if class == "ProximityPrompt" then
		inst.PromptButtonHoldBegan, inst.PromptButtonHoldEnded, inst.Triggered = signal(), signal(), signal()
	elseif class == "RemoteEvent" then
		inst.OnServerEvent = signal()
	end
	return setmetatable(inst, { __newindex = function(t, k, v)
		if k == "Parent" and type(v) == "table" and v.children then table.insert(v.children, t) end
		rawset(t, k, v)
	end })
end
local Instance = { new = function(class: string)
	local inst = fakeInstance(class)
	table.insert(created, inst)
	return inst
end }

local now = 1000
local players: any = { list = {} }
players.PlayerRemoving = signal()
function players:GetPlayers() return table.clone(self.list) end
function players:GetPlayerByUserId(id)
	for _, p in self.list do if p.UserId == id then return p end end
	return nil
end
local entities: { [number]: any } = {}
local parties: { [number]: string? } = {}
local duels: { [number]: boolean } = {}
local bossFights: { [number]: boolean } = {}
local combat: { [number]: boolean } = {}
local holds: { { id: number, at: number, spawn: any } } = {}
local stepListeners, spawnListeners = {}, {}
local refuseWake = false
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) local e = entities[id]; return if e and not e.gone then e else nil end,
	Entities = function() return entities end,
	IsInDuel = function(id) return duels[id] == true end,
	HoldRespawn = function(id, at, spawn)
		local e = entities[id]
		if not e or e.Fighter.State ~= "KO" or duels[id] or e.Respawning or refuseWake then return false end
		table.insert(holds, { id = id, at = at, spawn = spawn })
		return true
	end,
	OnStep = function(fn) table.insert(stepListeners, fn); return function() table.remove(stepListeners, table.find(stepListeners, fn)) end end,
	OnCharacterSpawned = function(fn) table.insert(spawnListeners, fn); return function() table.remove(spawnListeners, table.find(spawnListeners, fn)) end end,
}
local Party = { PartyIdOf = function(id) return parties[id] end }
local net = fakeInstance("Folder")
net.Name = "Net"
local promptTag = nil
local SharedRoot = fakeInstance("Folder")
SharedRoot.Shared = { LiftRules = Rules, InputMap = { applyPrompt = function(prompt) prompt.KeyboardKeyCode = "Z" end } }
net.Parent = SharedRoot
local worldRoot = fakeInstance("Folder")
worldRoot.Name = "AsurasPath"
local voidBelow = false
local Workspace = fakeInstance("Workspace")
worldRoot.Parent = Workspace
local groundY = 0
function Workspace:Raycast(origin, _direction, _params)
	return if voidBelow then nil else { Position = Vector3.new(origin.X, groundY, origin.Z) }
end
local services = {
	Players = players, Workspace = Workspace,
	ReplicatedStorage = { WaitForChild = function(_, name) assert(name == "AsurasPath"); return SharedRoot end },
	CollectionService = { AddTag = function(_, inst, tag) promptTag = tag; inst.tags[tag] = true end },
	RunService = { IsStudio = function() return true end },
}
local scriptParent = {}
function scriptParent:WaitForChild(name)
	return ({ CharacterService = Characters, PartyService = Party })[name]
end
local warnings: { string } = {}
local source = read("src/server/Services/LiftService.luau")
local Lift = luau.load(source, { debugName = "LiftService", environment = {
	game = { GetService = function(_, name) return assert(services[name], name) end },
	script = { Parent = scriptParent },
	require = function(value) return assert(value, "unmapped LiftService dependency") end,
	Instance = Instance, Vector3 = Vector3, CFrame = CFrame,
	RaycastParams = { new = function() return {} end },
	Enum = { RaycastFilterType = { Exclude = "Exclude" } },
	warn = function(message) table.insert(warnings, tostring(message)) end,
} })()

local function join(id: number, x: number, party: string?): any
	local p = fakeInstance("Player")
	p.UserId, p.DisplayName, p.Parent = id, "Player" .. id, players
	table.insert(players.list, p)
	parties[id] = party
	entities[id] = { Id = id, Respawning = false, Root = { Position = Vector3.new(x, 3, 0) },
		Fighter = { State = "Idle", ActiveHP = 200, MaxHP = 200, RecoverableHP = 0, Qi = 40, MaxQi = 100 } }
	return p
end
local function place(id: number, x: number) entities[id].Root.Position = Vector3.new(x, 3, 0) end
local function step(t: number)
	now = t
	for _, fn in table.clone(stepListeners) do fn(now, 0.1) end
end
local function knockOut(id: number): (boolean, () -> number)
	entities[id].Fighter.State = "KO"
	entities[id].Fighter.ActiveHP = 0
	entities[id].Fighter.Qi = 25
	local count = 0
	local held = Lift.Fell(id, entities[id].Root.Position, function() count += 1 end)
	return held, function() return count end
end
local function spawned(id: number)
	-- CharacterService's onCharacter: the fresh body is fully restored before the spawn listeners run.
	local f = entities[id].Fighter
	f.State, f.ActiveHP, f.RecoverableHP, f.Qi = "Idle", f.MaxHP, 0, f.MaxQi
	for _, fn in table.clone(spawnListeners) do fn(id, "Player") end
end
local function promptFor(id: number): any
	for _, inst in created do
		if inst.ClassName == "ProximityPrompt" and inst:GetAttribute("AsuraLiftFor") == id and not inst.Destroyed then return inst end
	end
	return nil
end
local function lastHold(): any return holds[#holds] end

check("Fell is refused before Start", not Lift.Fell(A, here, function() end))
Lift.Start({
	InBossFight = function(id) return bossFights[id] == true end,
	Leaving = function(id) return players:GetPlayerByUserId(id) == nil end,
	InCombat = function(id) return combat[id] == true end,
})
local remote = net:FindFirstChild("LiftRemote")
check("Start makes Net.LiftRemote when the place lacks it", remote ~= nil and remote.ClassName == "RemoteEvent")

local pa, pb, pc = join(A, 0, "alpha"), join(B, 6, "alpha"), join(C, 3, "beta")

-- Solo (no party friend near): nothing changes.
do
	parties[A] = nil
	local held, returns = knockOut(A)
	check("a knockout with no party is not held: WorldService keeps its own 3.5 s return", not held and #holds == 0
		and pa:GetAttribute("AsuraDownEnds") == nil and promptFor(A) == nil)
	step(now + 30)
	check("and the service never runs that return", returns() == 0)
	spawned(A)
	parties[A] = "alpha"
end

-- Held down, then the timer runs out.
local held, returns = knockOut(A)
local fellAt = now
check("a knockout with a party friend near is held down", held and Lift.IsDown(A))
check("CharacterService holds the respawn past the down timer, with no wake point", #holds == 1 and lastHold().id == A
	and lastHold().at > fellAt + Rules.DOWN_SECONDS and lastHold().spawn == nil)
check("the fallen player's client gets the timer's end", pa:GetAttribute("AsuraDownEnds") == fellAt + Rules.DOWN_SECONDS)
local prompt = promptFor(A)
check("a Lift prompt stands where the player fell", prompt ~= nil and prompt.Parent ~= nil
	and (prompt.Parent.CFrame.Position - here).Magnitude < 2 and prompt.Parent.Anchored == true and prompt.Parent.CanCollide == false)
check("the prompt is a held interact, tagged so only party clients keep it", prompt and prompt.HoldDuration == Rules.HOLD_SECONDS
	and prompt.MaxActivationDistance == Rules.PROMPT_DISTANCE and prompt.Enabled ~= false and prompt.ActionText == "Lift"
	and prompt.KeyboardKeyCode == "Z" and prompt:GetAttribute("AsuraLiftParty") == "alpha" and promptTag ~= nil and prompt.tags[promptTag])
step(fellAt + 19.9)
check("at 19.9 s the player is still down and nothing has returned", Lift.IsDown(A) and returns() == 0 and #holds == 1)
step(fellAt + 20)
check("at 20 s the player returns to the altar", not Lift.IsDown(A) and returns() == 1 and #holds == 2
	and lastHold().id == A and lastHold().at == now and lastHold().spawn == nil)
check("the prompt and the timer are gone", promptFor(A) == nil and prompt.Destroyed and pa:GetAttribute("AsuraDownEnds") == nil)
step(fellAt + 25)
check("the return runs once", returns() == 1)
spawned(A)

-- Giving up through the remote.
now += 5
held, returns = knockOut(A)
remote.OnServerEvent:Fire(pa, "GiveUp")
remote.OnServerEvent:Fire(pa, { action = 5 })
remote.OnServerEvent:Fire(pa, nil)
check("malformed give-up packets are ignored", Lift.IsDown(A) and returns() == 0)
remote.OnServerEvent:Fire(pb, { action = "GiveUp" })
check("a friend cannot give up for the fallen player", Lift.IsDown(A) and returns() == 0)
remote.OnServerEvent:Fire(pa, { action = "GiveUp" })
check("the fallen player gives up and returns to the altar at once", not Lift.IsDown(A) and returns() == 1
	and lastHold().id == A and lastHold().at == now and lastHold().spawn == nil and promptFor(A) == nil)
remote.OnServerEvent:Fire(pa, { action = "GiveUp" })
check("a second give-up does nothing", returns() == 1)
spawned(A)

-- The Lift.
now += 5
held, returns = knockOut(A)
prompt = promptFor(A)
local holdsBefore = #holds
prompt.PromptButtonHoldBegan:Fire(pc)
now += 2
prompt.Triggered:Fire(pc)
check("a stranger beside the body cannot lift", Lift.IsDown(A) and #holds == holdsBefore)
place(B, 9)
prompt.PromptButtonHoldBegan:Fire(pb)
now += 0.5
prompt.Triggered:Fire(pb)
check("a trigger 0.5 s into the hold does not lift (the server times the hold)", Lift.IsDown(A) and #holds == holdsBefore)
place(B, 11)
step(now + 0.1)
now += 1.5
prompt.Triggered:Fire(pb)
check("a friend who stepped out of reach mid-hold does not lift", Lift.IsDown(A) and #holds == holdsBefore)
place(B, 9)
duels[B] = true
prompt.PromptButtonHoldBegan:Fire(pb)
now += 1.6
prompt.Triggered:Fire(pb)
check("a friend in a duel cannot lift", Lift.IsDown(A) and #holds == holdsBefore)
duels[B] = nil
prompt.PromptButtonHoldBegan:Fire(pb)
now += 1.0
step(now)
now += 0.6
prompt.PromptButtonHoldEnded:Fire(pb)
prompt.Triggered:Fire(pb)
check("a friend in reach who held 1.6 s lifts the fallen player", not Lift.IsDown(A) and #holds == holdsBefore + 1)
local wake = lastHold()
check("the Lift wakes the player where they fell, now", wake.id == A and wake.at == now and wake.spawn ~= nil
	and (wake.spawn.Position - here).Magnitude <= 4)
check("a Lift runs no altar return (no gourd refill, no region reset)", returns() == 0)
check("the prompt and the timer are gone after a Lift", promptFor(A) == nil and pa:GetAttribute("AsuraDownEnds") == nil)
spawned(A)
local f = entities[A].Fighter
check("the lifted player wakes at half health", f.ActiveHP == f.MaxHP * 0.5, f.ActiveHP)
check("the Lift restores health only: Qi stays as it was at the fall", f.Qi == 25, f.Qi)
check("the lifted-once flag is set", Lift.WasLifted(A))
step(now + Rules.DOWN_SECONDS + 5)
check("no late return after a Lift", returns() == 0)

-- Once per fight.
combat[A] = true
step(now + 1)
holdsBefore = #holds
local again = knockOut(A)
check("a second knockout in the same fight is not held", not again and #holds == holdsBefore and promptFor(A) == nil)
spawned(A) -- WorldService's own return wakes them at the altar
check("waking at the altar ends the fight", not Lift.WasLifted(A))
do
	-- Lifted again, then calm for 20 s.
	now += 5
	knockOut(A)
	prompt = promptFor(A)
	prompt.PromptButtonHoldBegan:Fire(pb)
	now += 1.5
	prompt.Triggered:Fire(pb)
	spawned(A)
	check("a new fight allows a new Lift", Lift.WasLifted(A))
	combat[A] = true
	step(now + 1)
	combat[A] = false
	local calmFrom = now + 0.1
	step(calmFrom)
	step(calmFrom + 19.8)
	check("under 20 s out of combat the Lift is still spent", Lift.WasLifted(A))
	step(calmFrom + 20.1)
	check("20 s out of combat ends the fight", not Lift.WasLifted(A))
	held = knockOut(A)
	check("after the calm a knockout is held again", held and Lift.IsDown(A))
	Lift.GiveUp(pa)
	spawned(A)
end

-- Nobody left to lift.
do
	now += 5
	held, returns = knockOut(A)
	entities[B].Fighter.State = "KO"
	step(now + 0.2)
	check("when the last friend falls too, the player returns at once", not Lift.IsDown(A) and returns() == 1)
	entities[B].Fighter.State = "Idle"
	spawned(A)
end

-- Duel, boss fight, void.
do
	now += 5
	duels[A] = true
	check("a knockout in a duel is never held", not knockOut(A))
	duels[A] = nil
	spawned(A)
	bossFights[A] = true
	check("a knockout in a boss fight is never held", not knockOut(A))
	bossFights[A] = nil
	spawned(A)
	voidBelow = true
	check("a fall into the void is never held", not knockOut(A))
	voidBelow = false
	spawned(A)
end

-- CharacterService wakes the player on its own (the fallback past the timer): the return still runs once.
do
	now += 5
	held, returns = knockOut(A)
	spawned(A)
	check("a body woken by the fallback ends the down state and returns once", held and not Lift.IsDown(A) and returns() == 1
		and promptFor(A) == nil and pa:GetAttribute("AsuraDownEnds") == nil)
end

-- Leaving while down.
do
	now += 5
	held, returns = knockOut(A)
	local marker = promptFor(A)
	local count = #holds
	table.remove(players.list, table.find(players.list, pa))
	pa.Parent = nil
	players.PlayerRemoving:Fire(pa)
	check("a held player who leaves takes the altar return (the gourd refill is saved as on a solo knockout)",
		not Lift.IsDown(A) and returns() == 1 and marker.Destroyed)
	table.insert(players.list, pa)
	pa.Parent = players
	spawned(A)
	now += 5
	held, returns = knockOut(A)
	Lift.Leaving(A) -- WorldService's PlayerRemoving, before its flush
	table.remove(players.list, table.find(players.list, pa))
	pa.Parent = nil
	players.PlayerRemoving:Fire(pa)
	check("WorldService's leaving call and the service's own handler run the return once", held and returns() == 1)
	table.insert(players.list, pa)
	pa.Parent = players
	spawned(A)
	Lift.Leaving(A)
	check("Leaving for a player who is not down does nothing", not Lift.IsDown(A))
end

-- A body already waking elsewhere cannot be lifted (review round 1).
do
	now += 5
	held, returns = knockOut(A)
	local prompt = promptFor(A)
	entities[A].Respawning = true
	prompt.PromptButtonHoldBegan:Fire(pb)
	now += 1.6
	prompt.Triggered:Fire(pb)
	check("a respawning body is not lifted and stays down for its return", Lift.IsDown(A) and not Lift.WasLifted(A) and returns() == 0)
	entities[A].Respawning = false
	spawned(A)
	check("its wake at the altar runs the return once, at full health", returns() == 1 and not Lift.IsDown(A)
		and entities[A].Fighter.ActiveHP == entities[A].Fighter.MaxHP)
	-- CharacterService refusing the Lift's wake after the rules agreed: treated as the altar return.
	now += 5
	held, returns = knockOut(A)
	prompt = promptFor(A)
	prompt.PromptButtonHoldBegan:Fire(pb)
	now += 1.6
	refuseWake = true
	prompt.Triggered:Fire(pb)
	refuseWake = false
	check("a refused wake runs the altar return and spends no Lift", not Lift.IsDown(A) and returns() == 1 and not Lift.WasLifted(A)
		and promptFor(A) == nil and pa:GetAttribute("AsuraDownEnds") == nil)
	spawned(A)
	check("and the body that wakes keeps full health", entities[A].Fighter.ActiveHP == entities[A].Fighter.MaxHP)
end

-- A knockout in mid-air: the prompt and the wake point stand on the ground below (review round 1).
do
	now += 5
	place(A, 0)
	entities[A].Root.Position = Vector3.new(0, 15, 0)
	held, returns = knockOut(A)
	local prompt = promptFor(A)
	check("the prompt stands on the ground under a mid-air knockout", held and prompt ~= nil
		and (prompt.Parent.CFrame.Position - Vector3.new(0, 3, 0)).Magnitude < 0.01)
	place(B, 9)
	prompt.PromptButtonHoldBegan:Fire(pb)
	now += 1.6
	prompt.Triggered:Fire(pb)
	check("a friend on the ground beside it is in reach, and the wake is on the ground", not Lift.IsDown(A)
		and (lastHold().spawn.Position - Vector3.new(0, 3, 0)).Magnitude < 0.01)
	spawned(A)
	place(A, 0)
	spawned(A) -- back at the altar: a fresh fight
end

-- The Studio probe's unseen friend.
do
	now += 5
	parties[A] = nil
	check("the probe friend is off by default", not knockOut(A))
	spawned(A)
	check("the probe friend turns on in Studio", Lift.ProbeFriend(A, true))
	held, returns = knockOut(A)
	step(now + 1)
	check("with the probe friend a solo knockout is held and stays held", held and Lift.IsDown(A))
	check("the probe lift wakes the player where they fell", Lift.ProbeLift(A) and not Lift.IsDown(A) and returns() == 0
		and lastHold().spawn ~= nil)
	spawned(A)
	check("the probe lift leaves half health", entities[A].Fighter.ActiveHP == 100)
	Lift.ProbeFriend(A, false)
	parties[A] = "alpha"
	services.RunService.IsStudio = function() return false end
	check("probe hooks refuse outside Studio", not Lift.ProbeFriend(A, true) and not Lift.ProbeLift(A))
	services.RunService.IsStudio = function() return true end
end

-- A marker that cannot be raised leaves the knockout as before.
do
	now += 5
	spawned(A) -- a wake at the altar: a fresh fight after the probe's Lift
	check("the probe's Lift is cleared by waking at the altar", not Lift.WasLifted(A))
	local make = Instance.new
	Instance.new = function(class) if class == "ProximityPrompt" then error("no prompts today") end return make(class) end
	local count = #holds
	held = knockOut(A)
	Instance.new = make
	check("a Lift marker that fails to build leaves the knockout as before", not held and not Lift.IsDown(A) and #holds == count
		and pa:GetAttribute("AsuraDownEnds") == nil and #warnings == 1)
	table.clear(warnings)
	spawned(A)
end

now += 5
held, returns = knockOut(A)
Lift.Destroy()
check("Destroy sends a held player to the altar with the return, and clears the timer", held and returns() == 1
	and pa:GetAttribute("AsuraDownEnds") == nil and promptFor(A) == nil and not Lift.IsDown(A))
check("Destroy disconnects the step and spawn listeners", #stepListeners == 0 and #spawnListeners == 0)
check("Fell is refused after Destroy", not Lift.Fell(A, here, function() end))
check("the service warned about nothing", #warnings == 0, table.concat(warnings, " | "))

-------------------------------------------------------------------------------------------------
-- 3. CharacterService.HoldRespawn on stub entities
-------------------------------------------------------------------------------------------------

local characterSource = read("src/server/CharacterService.luau")
do
	local first = string.find(characterSource, "\nfunction Service.HoldRespawn(", 1, true)
	local _, last = string.find(characterSource, "\nend\n", first or 1, true)
	check("CharacterService has HoldRespawn", first ~= nil and last ~= nil)
	if first and last then
		local stubs: { [number]: any } = {}
		local Service = {}
		luau.load(string.sub(characterSource, first, last), { debugName = "HoldRespawn", environment = { Service = Service, entities = stubs } })()
		local function entity(state: string, kind: string?): any
			return { Kind = kind or "Player", Fighter = { State = state }, Duel = nil, Respawning = false, RespawnAt = 3.5, SpawnOverride = nil }
		end
		stubs[1] = entity("KO")
		local spot = CFrame.new(1, 2, 3)
		check("HoldRespawn moves a downed player's respawn", Service.HoldRespawn(1, 20) and stubs[1].RespawnAt == 20 and stubs[1].SpawnOverride == nil)
		check("HoldRespawn can wake them at a given spot", Service.HoldRespawn(1, 21, spot) and stubs[1].RespawnAt == 21 and stubs[1].SpawnOverride == spot)
		stubs[1].SpawnOverride = spot
		Service.HoldRespawn(1, 22)
		check("a hold without a spot keeps an override set elsewhere", stubs[1].SpawnOverride == spot)
		stubs[2] = entity("Idle")
		check("HoldRespawn refuses a standing player", not Service.HoldRespawn(2, 20) and stubs[2].RespawnAt == 3.5)
		stubs[3] = entity("KO")
		stubs[3].Duel = "match"
		check("HoldRespawn refuses a duel, so duel outcomes are untouched", not Service.HoldRespawn(3, 20) and stubs[3].RespawnAt == 3.5)
		stubs[4] = entity("KO")
		stubs[4].Respawning = true
		check("HoldRespawn refuses a respawn already under way", not Service.HoldRespawn(4, 20))
		stubs[5] = entity("KO", "Enemy")
		check("HoldRespawn refuses an enemy", not Service.HoldRespawn(5, 20))
		check("HoldRespawn refuses an unknown id", not Service.HoldRespawn(6, 20))
	end
	check("handleDefeat still starts the 3.5 s respawn only when no hold is set",
		has(characterSource, "if e.RespawnAt == math.huge then\n\t\te.RespawnAt = now + Settings.Respawn.PlayerDelay"))
end

-------------------------------------------------------------------------------------------------
-- 4. WorldService onPlayerDeath: Essence drops where the player fell; the return waits for the altar
-------------------------------------------------------------------------------------------------

local worldSource = read("src/server/Services/WorldService.luau")
local deathFirst = string.find(worldSource, "\nlocal function onPlayerDeath(", 1, true)
local _, deathLast = string.find(worldSource, "\nend\n", deathFirst or 1, true)
check("WorldService keeps onPlayerDeath", deathFirst ~= nil and deathLast ~= nil)
local function death(liftAnswer: boolean?, liftFails: boolean?, far: any)
	local log = { recorded = nil, stain = nil, delays = {}, resets = 0, shelters = 0, returned = nil, fellAt = nil }
	local fall = Vector3.new(40, 12, -7)
	local session = { UserId = A, Unbanked = 120, Elixirs = 1, MaxElixirs = 4, ElixirsDirty = false, ActiveAltar = "Home", Region = "Bellwood" }
	local store = { busy = {} }
	function store:RecordDeath(_userId, region, x, y, z, unbanked)
		log.recorded = { region = region, x = x, y = y, z = z, unbanked = unbanked }
		return true, nil, unbanked
	end
	local env = {
		Characters = { GetEntity = function() return { Root = { Position = fall } } end, Cue = function() end },
		Recovery = { claimDeath = function() return true end },
		World = { regionAt = function() return "Bellwood" end, startingAltar = function() return nil end,
			Altars = { Home = { Region = "Bellwood", Placement = { X = 1, Z = 2 }, Spawn = { X = 1, Z = 2 }, Radius = 10 } } },
		Overworld = { awayAt = function() return far end }, -- the far court he fell in, if any
		toCFrame = function(p) return { Position = Vector3.new(p.X, p.Y or 0, p.Z) } end,
		PreStream = { start = function(_player, _from, at) log.loads = at end },
		destroyStain = function() end,
		enqueue = function(s, _name, fn) assert(fn(store)) end,
		souls = function() return { world = { bloodstain = { x = 40, y = 12, z = -7 } } } end,
		placeStain = function(_s, stain) log.stain = stain end,
		Settings = { Respawn = { PlayerDelay = 3.5 } },
		task = { delay = function(seconds, fn) table.insert(log.delays, { seconds = seconds, fn = fn }) end },
		AI = { RespawnRegion = function() log.resets += 1 end, Shelter = function() log.shelters += 1 end },
		running = true, ALTAR_SHELTER = 4, pcall = pcall,
		lift = if liftAnswer == nil then nil else { Fell = function(userId, position, back)
			if liftFails then error("lift broke") end
			log.fellAt = position
			log.returned = back
			return liftAnswer
		end },
	}
	local onPlayerDeath = luau.load(string.sub(worldSource, deathFirst, deathLast) .. "\nreturn onPlayerDeath",
		{ debugName = "onPlayerDeath", environment = env })()
	onPlayerDeath(session)
	return log, session
end
if deathFirst and deathLast then
	for _, case in { { name = "no Lift service", answer = nil }, { name = "not held", answer = false }, { name = "Lift failing", answer = false, fails = true } } do
		local log, s = death(case.answer, case.fails)
		check(case.name .. ": the Essence drops where the player fell", log.recorded and log.recorded.x == 40 and log.recorded.z == -7
			and log.recorded.unbanked == 120 and log.stain ~= nil and s.Unbanked == 0)
		check(case.name .. ": the gourd refills and the region resets after 3.5 s, as before", s.Elixirs == 4 and s.ElixirsDirty
			and #log.delays == 1 and log.delays[1].seconds == 3.5 and log.resets == 0)
		if #log.delays == 1 then log.delays[1].fn() end
		check(case.name .. ": the region reset and the altar shelter run once", log.resets == 1 and log.shelters == 1)
	end
	local log, s = death(true)
	check("held: the Essence still drops where the player fell, at the knockout", log.recorded and log.recorded.x == 40
		and log.stain ~= nil and s.Unbanked == 0)
	check("held: the Lift is told where the player fell", log.fellAt == Vector3.new(40, 12, -7))
	check("held: no gourd refill and no region reset while down", s.Elixirs == 1 and not s.ElixirsDirty and #log.delays == 0 and log.resets == 0)
	if log.returned then log.returned() end
	check("held, then returned to the altar: the gourd refills and the region resets then", s.Elixirs == 4 and s.ElixirsDirty
		and log.resets == 1 and log.shelters == 1)
	local lifted, ls = death(true)
	check("held, then lifted (the return never runs): no refill, no reset, the Essence stays dropped", ls.Elixirs == 1 and lifted.resets == 0
		and lifted.stain ~= nil and ls.Unbanked == 0)
	check("on the map nothing is loaded ahead", log.loads == nil and lifted.loads == nil)
	local away = death(false, false, { Gate = { Outside = { X = 500, Y = 60, Z = 900 } } })
	check("fallen in a far arena: the Essence waits outside its gate, and the altar loads under the death screen", away.recorded
		and away.recorded.x == 500 and away.recorded.y == 60 and away.recorded.z == 900 and away.loads ~= nil and away.loads.X == 1 and away.loads.Z == 2)
end

-------------------------------------------------------------------------------------------------
-- 5. Wiring and project checks
-------------------------------------------------------------------------------------------------

local project = read("default.project.json")
check("LiftRules, LiftService, the Lift LocalScript and Net.LiftRemote are mapped", has(project, '"$path": "src/shared/LiftRules.luau"')
	and has(project, '"$path": "src/server/Services/LiftService.luau"') and has(project, '"$path": "src/client/Controllers/Lift.client.luau"')
	and string.find(project, '"LiftRemote": {%s*"$className": "RemoteEvent"') ~= nil)
check("WorldService starts the Lift in a pcall and stops it with its own disconnectors", has(worldSource, 'FindFirstChild("LiftService")')
	and string.find(worldSource, "local liftStarted, liftProblem = pcall%(") ~= nil and has(worldSource, "table.insert(disconnectors, service.Destroy)"))
check("WorldService's leaving handler gives a held player the altar return before its flush",
	string.find(worldSource, "destroyStain%(s%)\n\t\tif lift then pcall%(lift%.Leaving, player%.UserId%) end[^\n]*\n\t\tflush%(s%)") ~= nil)
check("Bootstrap is not touched", not has(read("src/server/Bootstrap.server.luau"), "Lift"))
-- The harness slices (tools/test_progression_runtime.py, tools/test_boss_runtime.py) never see the Lift's names.
local function mentionsLift(text: string): boolean
	return string.find(text, "%f[%w]lift%f[%W]") ~= nil or string.find(text, "Lift", 1, true) ~= nil
end
local onEventFirst = string.find(worldSource, "local function onEvent(", 1, true)
local onEventLast = string.find(worldSource, "\nlocal function onBossDefeated(", 1, true)
check("the progression harness slice (onEvent) does not mention the Lift", onEventFirst and onEventLast
	and not mentionsLift(string.sub(worldSource, onEventFirst, onEventLast)))
local bossFirst = string.find(worldSource, "local function lakeGate", 1, true)
local bossLast = string.find(worldSource, "-- Event wiring", 1, true)
check("the boss harness slice does not mention the Lift", bossFirst and bossLast
	and not mentionsLift(string.sub(worldSource, bossFirst, bossLast)))
local client = read("src/client/Controllers/Lift.client.luau")
for name, text in { LiftService = source, LiftRules = read("src/shared/LiftRules.luau"), Lift_client = client } do
	check(name .. " uses the task library only", not string.find(text, "%f[%w_.:]wait%(") and not string.find(text, "%f[%w_.:]spawn%(")
		and not string.find(text, "%f[%w_.:]delay%("))
end
check("the client keeps the prompt only for the fallen player's party friends", has(client, "AsuraLiftFor") and has(client, "AsuraLiftParty")
	and has(client, '"PartyId"') and has(client, "prompt.Enabled = mine ~= nil and"))
check("the client sends the give-up as a table with one action", has(client, 'FireServer({ action = "GiveUp" })'))
check("nothing in the client tweens or blinks", not has(client, "TweenService") and not has(client, "Heartbeat"))

print(string.format("M2-04 the Lift: %d passed, %d failed", passed, failed))
process.exit(if failed == 0 then 0 else 1)
