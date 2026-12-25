--!nonstrict
-- Lune test: the server's fight clock (CharacterService's simTime) beside the server's own. A stall may not leave it behind or ahead,
-- a blow announced for a moment lands at that moment, and a press counts the same with a stall as without one.
-- The whole of CharacterService runs here, its Heartbeat, its intents and its contacts; bodies, remotes and the engine are stand-ins.
-- Not modelled: physics (bodies stand still), and in which order the engine hands out packets and Heartbeats in one frame. Both orders run.
-- Run: python3 tools/lune_compat.py tools/test_fight_clock.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local Combat = require("../src/simulation/CombatRules")
local Buffer = require("../src/simulation/InputBuffer")
local Tempo = require("../src/simulation/Tempo")
local Strike = require("../src/simulation/StrikeGeometry")
local TICK = Tempo.TickSeconds
local PLAYER, FOE = 7, -1000001
local START = 1798000000.123

local passed, failed = 0, 0
local function check(ok, message)
	if ok then passed += 1 else failed += 1; print("FAIL " .. message) end
end

local function signal()
	local s = { Links = {} }
	function s:Connect(fn) table.insert(self.Links, fn); return { Disconnect = function() end } end
	function s:Fire(...) for _, fn in self.Links do fn(...) end end
	return s
end
local function holder(t) return setmetatable(t, { __index = { WaitForChild = function(self, n) return rawget(self, n) end } }) end
local function attributes(t)
	t.Attributes = {}
	function t:GetAttribute(n) return self.Attributes[n] end
	function t:SetAttribute(n, v) self.Attributes[n] = v end
	return t
end
local quiet = setmetatable({}, { __index = function() return function() end end })
local SOURCE = string.gsub(fs.readFile("src/server/CharacterService.luau"), "\r", "")
local opened = string.gsub(SOURCE, "\nreturn Service%s*$", "\nreturn Service, entities, eligibleFor\n")
assert(opened ~= SOURCE, "CharacterService's last line is not where it was")
local Lag = luau.load(fs.readFile("src/server/LagCompensation.luau"), { debugName = "LagCompensation", environment = {
	Vector3 = Vector3, CFrame = CFrame } })()

-- One running server. `real` is the server's own clock.
local function server(ping: number)
	local w = { real = START, stepClock = 0 }
	local heartbeat, intent = signal(), signal()
	local workspace = attributes({ GetServerTimeNow = function() return w.real end, Raycast = function() return {} end })
	function workspace:FindFirstChild() return { FindFirstChild = function() return {} end } end
	local simulation, shared = {}, {}
	for _, name in { "MoveSchema", "WeaponSchema", "CombatRules", "StrikeGeometry", "InputBuffer", "Tempo" } do simulation[name] = require("../src/simulation/" .. name) end
	for _, name in { "CombatSettings", "StrikeTrajectories", "BossBodies", "ContactCues", "AnimationCatalog" } do shared[name] = require("../src/shared/" .. name) end
	shared.IntentProtocol = require("../src/infrastructure/IntentProtocol")
	local services = {
		Players = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function() return {} end, GetPlayerByUserId = function() end },
		RunService = { Heartbeat = heartbeat, IsStudio = function() return false end }, Workspace = workspace,
		CollectionService = { GetTagged = function() return {} end, GetInstanceAddedSignal = function() return signal() end },
		ReplicatedStorage = holder({ AsurasPath = holder({ Config = require("../src/shared/Config"), Shared = holder(shared), Simulation = holder(simulation),
			Net = holder({ ActionIntent = { OnServerEvent = intent }, StateSnapshots = { FireAllClients = function() end, FireClient = function() end } }) }) }),
	}
	local siblings = holder({ LagCompensation = Lag, RecoveryRules = quiet, FighterAppearance = quiet, WeaponModels = quiet, ArmorSkin = quiet, EnemyAppearance = quiet })
	local Service, entities, eligibleFor = luau.load(opened, { debugName = "CharacterService", environment = {
		game = { GetService = function(_, n) return assert(services[n], n) end }, workspace = workspace, script = { Parent = siblings },
		require = function(m) return assert(m, "no such module") end, Vector3 = Vector3, CFrame = CFrame, Enum = roblox.Enum, Instance = roblox.Instance,
		Color3 = roblox.Color3, RaycastParams = { new = function() return {} end }, os = { clock = function() return w.real end }, warn = error } })()
	w.Service, w.workspace = Service, workspace

	local function body(id, kind, z, look)
		local at = Vector3.new(0, 3, z)
		local e = { Id = id, Kind = kind, Fighter = Combat.new(id, "Jian", START), History = Lag.newHistory(nil, nil), Buffer = Buffer.new(nil, nil),
			IntentLog = {}, Actions = { tokens = 1e9, time = 0 }, LastSeq = 0, Scratch = buffer.create(512), Packed = "", MirroredHealth = 100, WalkSpeed = 16, Pace = 1,
			JumpHeight = 7.2, AppliedDashSeq = 0, Connections = {}, RespawnAt = math.huge, DespawnAt = math.huge, LastMoveTo = Vector3.new(math.huge, 0, 0),
			MoveIssuedAt = 0, Style = "", Elo = 0, Boss = kind == "Enemy",
			Omni = { AimFor = 0, YawFor = 0, LastFace = 0, BladeScale = 1, Air = Strike.newAir() } }
		e.Fighter.MaxHP, e.Fighter.ActiveHP, e.Fighter.MaxPosture = 1e6, 1e6, 1e6
		e.Model = attributes({ Parent = true, GetScale = function() return 1 end, FindFirstChild = function() end, GetDescendants = function() return {} end })
		e.Humanoid = { Parent = true, HipHeight = 2, MaxHealth = 100, Health = 100, WalkSpeed = 16, JumpHeight = 7.2, AutoRotate = true,
			MoveTo = function() end, Move = function() end, MoveDirection = Vector3.zero, SetStateEnabled = function() end, GetState = function() end }
		e.Root = { Parent = true, Position = at, CFrame = CFrame.lookAt(at, at + Vector3.new(0, 0, look)), Size = Vector3.new(2, 2, 1), Anchored = false, AssemblyLinearVelocity = Vector3.zero }
		e.Eligible = eligibleFor(e)
		entities[id] = e
		return e
	end
	w.player, w.foe = body(PLAYER, "Player", 0, -1), body(FOE, "Enemy", -5, 1)
	w.player.Player = attributes({ UserId = PLAYER, Parent = true, GetNetworkPing = function() return ping end })
	w.intent = intent
	Service.Start()
	function w.beat(dt) heartbeat:Fire(dt) end
	return w
end

-- The frames of a run: `fps` a second for `seconds`, with { at, length } stalls: the frame that begins then lasts that long.
local function frames(fps, seconds, stalls)
	local list, t, n = {}, 0, 1
	while t < seconds do
		local dt = 1 / fps
		if stalls[n] and t >= stalls[n][1] then dt = stalls[n][2]; n += 1 end
		t += dt
		table.insert(list, dt)
	end
	return list
end

-------------------------------------------------------------------------------------------------
-- 1. The two clocks
-------------------------------------------------------------------------------------------------
local function clocks(fps, stalls, seconds)
	local w = server(0.06)
	local out = { backwards = 0, worst = 0, last = 0, ticks = 0, uneven = 0 }
	local ended = stalls[#stalls]
	local before = w.Service.Now()
	w.Service.OnStep(function(now)
		if now <= before then out.backwards += 1 end
		if math.abs(now - before - TICK) > 1e-6 then out.uneven += 1 end
		before = now
		out.ticks += 1
	end)
	local clear, done = nil, 0
	for _, dt in frames(fps, seconds, stalls) do
		w.real += dt
		w.beat(dt)
		if dt > 0.04 then done = w.real; clear = nil end
		local apart = w.real - w.Service.Now()
		out.last = apart
		if math.abs(apart) <= TICK + 1e-4 then clear = clear or w.real - done else clear = nil end
	end
	out.clear = clear or math.huge -- seconds from the last stall's end until the clocks stay within one tick
	return out, w, ended
end

for _, fps in { 30, 60 } do
	for _, length in { 0.05, 0.12, 0.15, 0.2, 0.3, 0.6 } do
		for _, case in { { "one", 1, 0 }, { "six at once", 6, 0 }, { "six, half a second apart", 6, 0.5 } } do
			local stalls = {}
			for n = 1, case[2] do table.insert(stalls, { 1 + (n - 1) * (length + case[3]), length }) end
			local out = clocks(fps, stalls, 1 + case[2] * (length + case[3]) + 2)
			local name = string.format("%d a second, %s of %d ms", fps, case[1], length * 1000)
			check(out.clear <= 1, string.format("%s: %.0f ms apart two seconds later", name, out.last * 1000))
			check(out.backwards == 0, name .. ": the fight's clock ran backwards")
			check(out.uneven == 0 or length * case[2] > 1, name .. ": " .. out.uneven .. " ticks were skipped or doubled")
		end
	end
end

-- Hours: adding a sixtieth to a large number is never exact, and the engine's frame time is not the clock's.
do
	local w = server(0.06)
	table.clear(w.player.Model); -- nobody is on the floor: only the clock runs
	w.player.Model.Parent, w.foe.Model.Parent = nil, nil
	w.player.Kind = "Enemy"
	local worst = 0
	for n = 1, 3 * 3600 * 60 do
		local dt = 1 / 60 + (n % 7 - 3) * 0.0004
		w.real += dt
		w.beat(dt * 1.00002)
		worst = math.max(worst, math.abs(w.real - w.Service.Now()))
	end
	check(worst <= TICK + 1e-4, string.format("three hours: %.1f ms apart at the worst", worst * 1000))
end

-------------------------------------------------------------------------------------------------
-- 2. A blow and the press that answers it
-------------------------------------------------------------------------------------------------
-- A foe warns a blow every 1.6 s, `WARNING` ahead, as BossAttackService does it. The player sees the announced moment on the server's
-- clock and presses deflect `offset` away from it; the press travels for half of `ping`. Returns one row for each blow.
local WARNING = 0.65
local ANSWER = { Hit = true, CounterHit = true, Block = true, DeflectSpark = true, Whiff = true, KO = true, GuardBreak = true, StanceBreak = true, Evade = true }
local function fight(fps, stalls, ping, offsets, late, kind, again)
	local w = server(ping)
	local S = w.Service
	local rows, packets, seq = {}, {}, 0
	local live, nextAt = nil, S.Now() + 0.5
	S.OnStep(function(now)
		if live and now >= live.Impact then
			live.Landed = now
			live.LandedReal = w.real
			live.Contacts += 1
			if kind == "Swing" then S.PushIntent(FOE, "Light") else S.ApplyBossAttack(FOE, PLAYER, 5, 5, kind) end
			live = nil
		end
		if not live and now >= nextAt then
			nextAt = now + 1.6
			live = { Impact = (S :: any).Now(true) + WARNING, Said = w.real, Contacts = 0, Results = {} }
			table.insert(rows, live)
			local offset = offsets[(#rows - 1) % #offsets + 1]
			live.Offset = offset
			local press = live.Impact + offset
			if kind == "Swing" then press += Combat.selectMove(w.foe.Fighter, "Light", now).Timing.StartupSeconds end
			if offset < math.huge then table.insert(packets, { Press = press, Arrives = press + ping / 2 }) end
			if offset < math.huge and again then table.insert(packets, { Press = press + again, Arrives = press + again + ping / 2 }) end
		end
	end)
	S.Subscribe(function(event)
		if event.Target == PLAYER or event.Source == PLAYER then
			local row = rows[#rows]
			if row and ANSWER[event.Kind] then table.insert(row.Results, event.Kind) end
		end
	end)
	local function receive()
		while packets[1] and packets[1].Arrives <= w.real do
			local p = table.remove(packets, 1)
			seq += 1
			w.player.LastSeq = seq - 1
			w.intent:Fire(w.player.Player, { seq = seq, action = "Deflect", time = p.Press })
		end
	end
	for _, dt in frames(fps, 50, stalls) do
		w.real += dt
		if not late then receive() end
		w.beat(dt)
		if late then receive() end
	end
	return rows, w
end

-- Seconds from the blow to the press: too early, three good ones, too late, and none at all.
local OFFSETS = { -0.16, -0.085, -0.05, -0.02, 0.05, math.huge }
local function stalled(length, every)
	local list = {}
	for n = 1, math.floor(48 / every) do table.insert(list, { n * every, length }) end
	return list
end
-- What came of each kind of press, as one line; and the blows that landed never or twice, or later than their promise, or were warned too shortly.
local function told(rows, kind)
	local of, faults = {}, { lost = 0, late = 0, short = 0 }
	table.remove(rows) -- the last may still be on its way
	for _, r in rows do
		local key = tostring(r.Offset)
		of[key] = of[key] or {}
		of[key][table.concat(r.Results, "+")] = true
		if r.Contacts ~= 1 or #r.Results ~= 1 then faults.lost += 1 end
		if not r.Landed or math.abs(r.Landed - r.Impact) > TICK + 1e-4 then faults.late += 1 end
		if r.Impact - r.Said < WARNING - 2 * TICK - 1e-3 then faults.short += 1 end
	end
	local line = {}
	for _, offset in OFFSETS do
		local results = {}
		for result in of[tostring(offset)] or {} do table.insert(results, result) end
		table.sort(results)
		table.insert(line, string.format("%+.0f ms %s", offset * 1000, table.concat(results, " or ")))
	end
	return table.concat(line, "; "), faults
end
for _, kind in { "Barrage", "PerilousCut", "Swing" } do
	for _, ping in { 0.02, 0.063, 0.152 } do
		for _, late in { false, true } do
			local calm = told(fight(60, {}, ping, OFFSETS, late, kind))
			for _, case in { { 60, 0.15, 0.61 }, { 60, 0.2, 0.83 }, { 60, 0.3, 1.27 }, { 60, 0.6, 2.9 }, { 30, 0.12, 0.61 }, { 30, 0.2, 0.83 }, { 30, 0.6, 2.9 } } do
				local rows = fight(case[1], stalled(case[2], case[3]), ping, OFFSETS, late, kind)
				local line, faults = told(rows)
				local name = string.format("%s, %.0f ms ping, %d a second, a stall of %d ms every %.2f s%s", kind, ping * 1000, case[1], case[2] * 1000, case[3],
					if late then ", packets after the beat" else "")
				check(line == calm, name .. ":\n       " .. line .. "\n  not  " .. calm)
				check(faults.lost == 0, name .. ": " .. faults.lost .. " blows did not count exactly once")
				check(faults.late == 0, name .. ": " .. faults.late .. " blows did not land at the moment they were announced for")
				check(faults.short == 0, name .. ": " .. faults.short .. " warnings were cut short on the players' clock")
			end
		end
	end
end

-- Two presses in one stall: the second does not throw away the first, whose tick has not come yet.
for _, again in { 0.12, 0.15 } do
	for _, late in { false, true } do
		local calm = told(fight(60, {}, 0.063, OFFSETS, late, "Barrage", again))
		for _, length in { 0.15, 0.2, 0.24, 0.3, 0.6 } do
			local line = told(fight(60, stalled(length, length * 4 + 0.03), 0.063, OFFSETS, late, "Barrage", again))
			check(line == calm, string.format("pressed twice, %.2f s apart, stalls of %d ms%s:\n       %s\n  not  %s", again, length * 1000, if late then ", packets after the beat" else "", line, calm))
		end
	end
end
-- One blow, the packets of one player around it ({ seconds from the blow, action, held }), and one stall. Returns what came of the blow.
local function bout(ping, late, sent, stall)
	local w = server(ping)
	local S = w.Service
	local blow, landed, results, seq = w.real + 0.8, false, {}, 0
	S.OnStep(function(now)
		if not landed and now >= blow - 1e-6 then landed = true; S.ApplyBossAttack(FOE, PLAYER, 5, 5, "Barrage") end
	end)
	S.Subscribe(function(event)
		if ANSWER[event.Kind] then table.insert(results, event.Kind) end
	end)
	local function receive()
		while sent[seq + 1] and blow + sent[seq + 1][1] + ping / 2 <= w.real do
			seq += 1
			local p = sent[seq]
			w.player.LastSeq = seq - 1
			w.intent:Fire(w.player.Player, { seq = seq, action = p[2], held = p[3], x = 1, z = 0, time = blow + p[1] })
		end
	end
	for _, dt in frames(60, 1.8, if stall then { { 0.8 + stall[1], stall[2] } } else {}) do
		w.real += dt
		if not late then receive() end
		w.beat(dt)
		if late then receive() end
	end
	return table.concat(results, "+")
end
-- A dodge keeps its reach over the blow, and a guard that is let go after the blow has met it.
for _, case in {
	{ "a step 120 ms before the blow", { { -0.12, "Dash" } } }, { "a step 150 ms before the blow", { { -0.15, "Dash" } }, 0.152 },
	{ "a guard let go 30 ms after the blow", { { -0.7, "Block", true }, { 0.03, "Block", false } } },
	{ "a guard let go 100 ms after the blow", { { -0.7, "Block", true }, { 0.1, "Block", false } } },
	{ "a guard let go 200 ms before the blow", { { -0.7, "Block", true }, { -0.2, "Block", false } } },
} do
	for _, ping in if case[3] then { case[3] } else { 0.063, 0.152 } do
		for _, late in { false, true } do
			local calm = bout(ping, late, case[2])
			for _, length in { 0.15, 0.3, 0.6 } do
				local other, of = 0, 0
				for at = -length, 0.1, 0.06 do
					of += 1
					if bout(ping, late, case[2], { at, length }) ~= calm then other += 1 end
				end
				-- Packets handed out after the beat reach the fight up to six ticks behind it, which a dodge at the edge of its reach cannot make good.
				local most = if late and case[2][1][2] == "Dash" then of * 0.4 else 0
				check(other <= most, string.format("%s, %d ms ping%s, stalls of %d ms: not %s in %d of %d", case[1], ping * 1000, if late then ", packets after the beat" else "", length * 1000, calm, other, of))
			end
		end
	end
end
-- A cut pressed while still reeling waits as long as it would have without the stall: the way to the server is not counted against it.
-- And without a stall every press runs in the first beat after it came, however near the server.
local function cut(ping, late, reels, fps, stall, phase)
	local w = server(ping)
	for _, dt in frames(fps, 1, {}) do w.real += dt; w.beat(dt) end
	local press = w.real + 0.05 + phase
	local f = w.player.Fighter
	if reels then f.State, f.StateStart, f.StateEnd = "Hitstun", w.real, press + reels end
	local swung, seen, sent, came = nil, 0, false, 0
	local function receive()
		if sent or w.real < press + ping / 2 then return end
		sent, came, w.player.LastSeq = true, w.real, 0
		w.intent:Fire(w.player.Player, { seq = 1, action = "Light", time = press })
	end
	for _, dt in frames(fps, 1.5, if stall then { { 0.01, stall } } else {}) do
		w.real += dt
		if not late then receive() end
		w.beat(dt)
		if late then receive() end
		if f.State == "Startup" and not swung then swung, seen = f.StateStart, w.real end
	end
	return if swung then swung - press else math.huge, if swung then seen - came else math.huge
end
for _, ping in { 0.063, 0.152 } do
	for _, reels in { 0.08, 0.1 } do
		for _, stall in { 0.15, 0.3 } do
			local calm = cut(ping, false, reels, 60, nil, 0)
			local after = cut(ping, false, reels, 60, stall, 0)
			check(math.abs(after - calm) <= TICK + 1e-4, string.format("a cut pressed %d ms before he is free, %d ms ping, a stall of %d ms: begun after %.3f s, not %.3f", reels * 1000, ping * 1000, stall * 1000, after, calm))
		end
	end
end
for _, fps in { 60, 30 } do
	for _, late in { false, true } do
		for _, ping in { 0.01, 0.03, 0.063 } do
			local waited = 0
			for phase = 0, 0.04, 0.005 do
				local _, since = cut(ping, late, nil, fps, nil, phase)
				if since > (if late then 1 / fps else 0) + 1e-4 then waited += 1 end
			end
			check(waited == 0, string.format("no stall, %d a second, %d ms ping%s: %d of 9 presses waited longer than the next beat", fps, ping * 1000, if late then ", packets after the beat" else "", waited))
		end
	end
end

-------------------------------------------------------------------------------------------------

-- 3. A foe who warns while the fight makes good a stall: the players' clock is ahead, and the warning is counted from there. The real AIService.
do
	local Sim = require("./foe_sim")
	local Players = require("./foe_players")
	local SOURCE = fs.readFile("src/server/Services/AIService.luau")
	for _, mob in { "CorruptWanderingMonk", "CursedSwordsman" } do
		local least = {}
		for _, behind in { 0, 0.3 } do
			least[behind] = {}
			for seed = 1, 4 do
				local r = Sim.fight({ Source = SOURCE, New = true, Mob = mob, Count = 2, Seed = seed, Seconds = 40, Trace = true, Policy = Players.make("Mixed", Sim, seed),
					Setup = function(f)
						local plain = f.Characters.Now
						f.Characters.Now = function(seen) return plain() + (if seen then behind else 0) end
					end })
				for _, line in r.Log do
					if line[2] == "Cue" and line[3] == "Telegraph" and line[5].impact then
						local move = tostring(line[5].move)
						least[behind][move] = math.min(least[behind][move] or math.huge, line[5].impact - 100 - line[1] - behind)
					end
				end
			end
		end
		local seen = 0
		for move, lead in least[0] do
			local late = least[0.3][move]
			if late then
				seen += 1
				check(late >= math.min(lead, 0.25) - TICK - 1e-3, string.format("%s, %s: warned %.2f s ahead on the players' clock, %.2f without a stall", mob, move, late, lead))
			end
		end
		check(seen > 0, mob .. " warned nothing")
	end
end

print(string.format("test_fight_clock: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_fight_clock failed") end
