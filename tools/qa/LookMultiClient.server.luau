--!nonstrict
-- Unmapped Studio-only harness for Studio queue item 10 (the Respite appearance screen) with TWO real local clients.
-- Evidence type: observational Studio diagnostic. It drives the real LookIntent remote from client A (Open, Preview,
-- Cancel, Apply, one bad packet) and asks client B what it sees on A's character: the four look attributes
-- (src/server/FighterAppearance.luau:22) and A's AsuraAttire. Studio persistence is mocked, so nothing it applies is saved.
-- Launch (in memory only, never saved): inject this Script, LookMultiClient.client.luau as a LocalScript and a RemoteEvent
-- "LookQA" in ReplicatedStorage, then StudioTestService:ExecuteMultiplayerTestAsync(2, {}).
-- Results: "[LookQA] PASS|FAIL|INFO name {json}" lines, also returned through EndTest.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("LookQA", 15)
if not event then return end

local ATTRS = { Skin = "AsuraSkin", Hair = "AsuraHair", Wrap = "AsuraWrap", Accessory = "AsuraAccessory" }
local ready, seen, replies = {}, {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Seen" and type(data) == "table" then seen[p.UserId] = data
	elseif op == "Reply" and type(data) == "table" then table.insert(replies, data) end
end)

local result = { kind = "Observational Studio diagnostic: appearance screen, 2 local clients", checks = {}, info = {} }
local function check(ok, name, details)
	table.insert(result.checks, { name = name, passed = ok == true, details = details })
	print(string.format("[LookQA] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function info(name, details)
	table.insert(result.info, { name = name, details = details })
	print(string.format("[LookQA] INFO %s %s", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.1) until os.clock() > deadline
	return fn()
end
local function lookOf(model)
	local out = {}
	for slot, attr in ATTRS do out[slot] = model and model:GetAttribute(attr) or nil end
	return out
end
local function same(a, b)
	for slot in ATTRS do if a[slot] ~= b[slot] then return false end end
	return true
end
local function finish()
	local passed, total = 0, #result.checks
	for _, c in result.checks do if c.passed then passed += 1 end end
	result.passed, result.total = passed, total
	print(string.format("[LookQA] DONE %d/%d", passed, total))
	task.wait(1)
	pcall(function() STS:EndTest(Http:JSONEncode(result)) end)
end

local start = os.clock()
local okPlayers = untilTrue(function()
	local list = Players:GetPlayers()
	if #list < 2 then return false end
	for _, p in list do
		if not ready[p.UserId] or not p.Character or p.Character:GetAttribute("AsuraSkin") == nil then return false end
	end
	return true
end, 240)
info("boot", { seconds = math.floor((os.clock() - start) * 10) / 10, players = #Players:GetPlayers() })
if not okPlayers then
	check(false, "two clients joined with dressed characters within 240 s", nil)
	return finish()
end
local list = Players:GetPlayers()
table.sort(list, function(a, b) return a.UserId < b.UserId end)
local actor, watcher = list[1], list[2]
local base = lookOf(actor.Character)
local watcherBase = lookOf(watcher.Character)
info("start looks", { actor = base, watcher = watcherBase })

event:FireClient(watcher, "Watch", actor.UserId)
local function watcherSees(want, seconds)
	return untilTrue(function()
		local s = seen[watcher.UserId]
		return s ~= nil and s.look ~= nil and same(s.look, want)
	end, seconds)
end
local function act(packet) event:FireClient(actor, "Do", packet) end
check(watcherSees(base, 20), "B sees A's saved look before any change", { want = base, got = seen[watcher.UserId] })

-- Previews: each one rebuilds A's attire on the server; B must see it without anything being saved.
local deep = table.clone(base); deep.Skin = if base.Skin == "Skin_Deep" then "Skin_Tan" else "Skin_Deep"
act({ action = "Open" })
task.wait(1)
local attireBefore = seen[watcher.UserId] and seen[watcher.UserId].attire
act({ action = "Preview", look = deep })
local t = os.clock()
check(watcherSees(deep, 8), "B sees A's skin preview", { want = deep, got = seen[watcher.UserId], seconds = os.clock() - t })
check(same(lookOf(watcher.Character), watcherBase), "B's own look is untouched by A's preview", lookOf(watcher.Character))
info("A's attire as B sees it", { before = attireBefore, after = seen[watcher.UserId] and seen[watcher.UserId].attire })

act({ action = "Cancel" })
t = os.clock()
check(watcherSees(base, 8), "B sees A's look restored after Cancel", { want = base, got = seen[watcher.UserId], seconds = os.clock() - t })

-- Apply: two slots at once; B sees it and A's reply says ok.
local applied = table.clone(base); applied.Skin = "Skin_Light"; applied.Hair = if base.Hair == "Hair_Sweep" then "Hair_Crop" else "Hair_Sweep"
act({ action = "Open" })
task.wait(1)
act({ action = "Preview", look = applied })
task.wait(0.6)
table.clear(replies)
act({ action = "Apply", look = applied })
t = os.clock()
check(watcherSees(applied, 10), "B sees A's applied look", { want = applied, got = seen[watcher.UserId], seconds = os.clock() - t })
local applyOk = untilTrue(function() for _, r in replies do if r.kind == "Apply" then return true end end return false end, 10)
local applyReply = nil
for _, r in replies do if r.kind == "Apply" then applyReply = r end end
check(applyOk and applyReply ~= nil and applyReply.ok == true, "A's Apply is answered ok", applyReply)

-- A forged packet from A changes nothing anyone sees.
act({ action = "Apply", look = { Skin = "Skin_Gold", Hair = applied.Hair, Wrap = applied.Wrap, Accessory = applied.Accessory } })
act({ action = "Preview", look = { Skin = applied.Skin, Hair = applied.Hair, Wrap = applied.Wrap, Accessory = applied.Accessory, Strength = 99 } })
task.wait(2)
check(watcherSees(applied, 2) and same(lookOf(actor.Character), applied), "a forged look from A changes nothing", { server = lookOf(actor.Character), watcher = seen[watcher.UserId] })

-- Respawn stands in for a rejoin (mock persistence lives in this server): A's new body wears the applied look, for B too.
local old = actor.Character
actor:LoadCharacter()
untilTrue(function() return actor.Character ~= old and actor.Character ~= nil and actor.Character:GetAttribute("AsuraSkin") ~= nil end, 20)
event:FireClient(watcher, "Watch", actor.UserId)
t = os.clock()
check(same(lookOf(actor.Character), applied) and watcherSees(applied, 15), "A respawns in the applied look and B sees it", { server = lookOf(actor.Character), watcher = seen[watcher.UserId], seconds = os.clock() - t })
check(same(lookOf(watcher.Character), watcherBase), "B's own look never changed", lookOf(watcher.Character))
finish()
