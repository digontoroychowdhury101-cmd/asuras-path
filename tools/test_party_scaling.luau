--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Scaling = require("../src/shared/PartyScaling")
local Combat = require("../src/simulation/CombatRules")

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function close(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

for size, health in { 1, 1.6, 2.1 } do
	check("health multiplier for " .. size, Scaling.healthMultiplier(size) == health)
	local posture = Scaling.postureMultiplier(size)
	check("posture multiplier for " .. size, posture == ({ 1, 1.25, 1.45 })[size]
		and (size == 1 or posture < health))
end
for _, sample in { { 0, 1 }, { 4, 3 }, { -2, 1 }, { 0 / 0, 1 }, { 2.9, 2 } } do
	check("clamp " .. tostring(sample[1]), Scaling.size(sample[1]) == sample[2])
end
check("startup blocks rescaling", not Scaling.canRescale("Startup"))
check("active blocks rescaling", not Scaling.canRescale("Active"))
check("KO blocks rescaling", not Scaling.canRescale("KO"))
check("recovery allows rescaling", Scaling.canRescale("Recovery"))
check("idle allows rescaling", Scaling.canRescale("Idle"))

local base = { MaxHP = 100, PostureCapacity = 80 }
local fighter = { MaxHP = 100, PostureCapacity = 80, ActiveHP = 45, RecoverableHP = 25,
	PermanentDeficit = 10, Posture = 20, State = "Idle", KOProtected = true }
check("size two changes stats from base", Scaling.apply(fighter, base, 2)
	and fighter.MaxHP == 160 and fighter.PostureCapacity == 100)
check("active health fraction is preserved", close(fighter.ActiveHP / fighter.MaxHP, 0.45))
check("recoverable health fraction is preserved", close(fighter.RecoverableHP / fighter.MaxHP, 0.25))
check("permanent deficit fraction is preserved", close(fighter.PermanentDeficit / fighter.MaxHP, 0.1))
check("posture fraction is preserved", close(fighter.Posture / fighter.PostureCapacity, 0.25))
check("same size reports no change", not Scaling.apply(fighter, base, 2))
check("size three uses base stats", Scaling.apply(fighter, base, 3)
	and fighter.MaxHP == 210 and fighter.PostureCapacity == 116)
check("size one restores exact base caps", Scaling.apply(fighter, base, 1)
	and fighter.MaxHP == 100 and fighter.PostureCapacity == 80)
check("2 to 3 to 1 keeps the original resources", close(fighter.ActiveHP, 45)
	and close(fighter.RecoverableHP, 25) and close(fighter.PermanentDeficit, 10) and close(fighter.Posture, 20))
fighter.State = "KO"
local before = table.clone(fighter)
local changed = Scaling.apply(fighter, base, 3)
for key, value in before do
	changed = changed or fighter[key] ~= value
end
check("KO fighter is untouched", not changed)

local packetMaxHP = 65535 / 16
local packetMaxPosture = 65535 / 100

local function fighterAt(stats: Scaling.Base): Combat.Fighter
	local target = Combat.new(1, "Jian", 0)
	target.MaxHP, target.ActiveHP = stats.MaxHP, stats.MaxHP
	target.PostureCapacity, target.Posture = stats.PostureCapacity, stats.PostureCapacity
	return target
end

-- Bosses (creator, 14 Dec 2026): +50% of base health for every fighter beyond the first.
check("boss step is half of base health (two players 1.5x)", Scaling.BOSS_STEP == 0.5)
for _, sample in { { 1, 1 }, { 2, 1.5 }, { 3, 2.0 }, { 4, 2.5 }, { 8, 4.5 } } do
	check("boss health multiplier for " .. sample[1], close(Scaling.bossHealthMultiplier(sample[1]), sample[2]))
end
for _, sample in { { 0, 1 }, { 9, 8 }, { -2, 1 }, { 0 / 0, 1 }, { 2.9, 2 } } do
	check("boss clamp " .. tostring(sample[1]), Scaling.bossSize(sample[1]) == sample[2])
end

local shen = { MaxHP = 900, PostureCapacity = 240 }
local shenFighter = fighterAt(shen)
for _, sample in { { 2, 1350, 288 }, { 3, 1800, 336 }, { 1, 900, 240 } } do
	Scaling.applyBoss(shenFighter, shen, sample[1])
	check("Shen with " .. sample[1] .. " fighters", close(shenFighter.MaxHP, sample[2])
		and close(shenFighter.PostureCapacity, sample[3]))
end

local ironOx = { MaxHP = 1600, PostureCapacity = 460 }
local oxFighter = fighterAt(ironOx)
for _, sample in { { 2, 2400 }, { 3, 3200 }, { 8, packetMaxHP } } do -- eight fighters (4.5x) stop at the packet limit
	Scaling.applyBoss(oxFighter, ironOx, sample[1])
	check(`Iron Ox keeps the whole rise with {sample[1]} fighters`, close(oxFighter.MaxHP, sample[2])
		and oxFighter.MaxHP <= packetMaxHP)
	check(`Iron Ox posture fits and rises less than health with {sample[1]} fighters`,
		oxFighter.PostureCapacity <= packetMaxPosture and oxFighter.PostureCapacity > 460
			and oxFighter.PostureCapacity / 460 < oxFighter.MaxHP / 1600)
end
check("eight fighters hold Iron Ox posture at the packet limit", oxFighter.PostureCapacity == packetMaxPosture)
local oxSnapshot = Combat.unpack(Combat.pack(oxFighter, 0))
check("packet round-trips an Iron Ox at the health limit", oxSnapshot ~= nil and oxSnapshot.MaxHP == packetMaxHP and oxSnapshot.ActiveHP == packetMaxHP)
for _, boss in { { 1600, 384 }, { 1250, 300 }, { 1100, 264 }, { 1000, 240 } } do
	local bossBase = { MaxHP = boss[1], PostureCapacity = boss[2] }
	for size = 2, 3 do
		local bossFighter = fighterAt(bossBase)
		Scaling.applyBoss(bossFighter, bossBase, size)
		check(string.format("%d-HP boss gains exactly %d%% with %d fighters", boss[1], (size - 1) * 50, size),
			close(bossFighter.MaxHP, math.min(boss[1] * (1 + 0.5 * (size - 1)), 65535 / 16)))
		check(string.format("%d-HP boss posture rises less than health with %d fighters", boss[1], size),
			bossFighter.PostureCapacity / boss[2] < bossFighter.MaxHP / boss[1])
	end
end

local edge = { MaxHP = 4000, PostureCapacity = 300 }
local edgeBoss = fighterAt(edge)
Scaling.applyBoss(edgeBoss, edge, 8)
check("boss health stops at the packet limit", edgeBoss.MaxHP == packetMaxHP)
local snapshot = Combat.unpack(Combat.pack(edgeBoss, 0))
check("packet round-trips health at its limit", snapshot ~= nil
	and snapshot.MaxHP == packetMaxHP and snapshot.ActiveHP == packetMaxHP)
local postureEdge = { MaxHP = 100, PostureCapacity = packetMaxPosture }
local edgeFighter = fighterAt(postureEdge)
Scaling.apply(edgeFighter, postureEdge, 1)
local edgeSnapshot = Combat.unpack(Combat.pack(edgeFighter, 0))
check("packet round-trips posture at its limit", edgeSnapshot ~= nil
	and edgeSnapshot.PostureCapacity == packetMaxPosture and edgeSnapshot.Posture == packetMaxPosture)

local warden = { MaxHP = 480, PostureCapacity = 190 }
local wardenFighter = fighterAt(warden)
Scaling.apply(wardenFighter, warden, 3)
check("size three Warden keeps its full health multiplier", wardenFighter.MaxHP == 1008)

for _, offset in { -1, 0, 1 } do
	local boundary = { MaxHP = packetMaxHP + offset, PostureCapacity = packetMaxPosture + offset }
	local target = fighterAt(boundary)
	for _, size in { 2, 3, 1 } do
		Scaling.apply(target, boundary, size)
		check(`fit preserves or raises base caps at offset {offset}, size {size}`,
			target.MaxHP >= boundary.MaxHP and target.PostureCapacity >= boundary.PostureCapacity)
		check(`fit adds no scaling beyond the limits at offset {offset}, size {size}`,
			target.MaxHP <= math.max(boundary.MaxHP, packetMaxHP)
				and target.PostureCapacity <= math.max(boundary.PostureCapacity, packetMaxPosture))
	end
	check("size one restores the exact base at offset " .. offset,
		target.MaxHP == boundary.MaxHP and target.PostureCapacity == boundary.PostureCapacity)
end

local A, B, C, D, E = 1001, 1002, 1003, 1004, 1005
local origin = { X = 0, Y = 0, Z = 0 }
local function member(id: number, x: number, party: string?): Scaling.Member
	return { userId = id, position = { X = x, Y = 0, Z = 0 }, partyId = party,
		alive = true, inDuel = false, leaving = false }
end

local a = member(A, 0, "party")
local b = member(B, 40, "party")
local c = member(C, 41, "party")
local d = member(D, 0, nil)
local e = member(E, 0, "other")
local function resolve(name: string, roster: { Scaling.Member }, wantSize: number, wantRecipients: { number }, killerId: number?)
	local size, recipients = Scaling.resolve(origin, killerId or A, roster)
	check(name .. " size", size == wantSize)
	local matches = #recipients == #wantRecipients
	for _, id in wantRecipients do
		matches = matches and table.find(recipients, id) ~= nil
	end
	check(name .. " recipients", matches)
end

check("radius is 40 studs", Scaling.RADIUS == 40)
resolve("one solo", { d }, 1, { D }, D)
resolve("strangers do not form a party", { a, d, e }, 1, { A })
resolve("exactly 40 counts and 41 is out", { a, b, c, d, e }, 2, { A, B })
c.position = { X = 0, Y = 0, Z = 30 }
resolve("three party members", { a, b, c, d }, 3, { A, B, C })
resolve("largest party sizes the foe even when a stranger kills", { a, b, c, d }, 3, { D }, D)
resolve("duplicate roster entries count once", { a, b, a, b }, 2, { A, B })
c.position = { X = 28, Y = 28, Z = 28 }
resolve("range uses all three axes", { a, b, c }, 2, { A, B })
c.position = origin
c.inDuel = true
resolve("duelling member only counts toward size", { a, b, c }, 3, { A, B })
c.inDuel, c.leaving = false, true
resolve("leaving member", { a, b, c }, 2, { A, B })
c.leaving, c.alive = false, false
resolve("dead member", { a, b, c }, 2, { A, B })
a.position, a.alive, a.inDuel, a.leaving = nil, false, true, true
resolve("killer is always included once", { a, a, b }, 1, { A, B })
resolve("missing killer is credited once", { b }, 1, { A })

do
	local source = fs.readFile("src/server/Services/AIService.luau")
	local first = assert(string.find(source, "local function scalingMembers(", 1, true))
	local after = assert(string.find(source, "\nlocal function update(agent:", first, true))
	local phaseStart = assert(string.find(source, "local function applyPhase(", 1, true))
	local phaseEnd = assert(string.find(source, "\nlocal function beginTransition(", phaseStart, true))
	local positions = { [A] = origin, [B] = { X = 40, Y = 0, Z = 0 }, [C] = { X = 50, Y = 0, Z = 0 } }
	local players, bodies = {}, {}
	for id, position in positions do
		local player = { UserId = id, Parent = true }
		table.insert(players, player)
		bodies[id] = { Player = player, Model = { Parent = true }, Root = { Position = position },
			Fighter = { State = "Idle" }, Respawning = false }
	end
	local attributes, scriptedAttack = {}, false
	local function enemy(id: number)
		local agent = { Id = id, ScaleBase = base, ScaleSize = 1, NextScaleAt = 0, TransitionEnd = math.huge }
		local body = { Root = { Position = origin }, Model = { SetAttribute = function(_, key, value) attributes[id .. key] = value end },
			Fighter = { MaxHP = 100, PostureCapacity = 80, ActiveHP = 50, RecoverableHP = 0,
				PermanentDeficit = 0, Posture = 0, State = "Idle" } }
		bodies[id] = body
		return agent, body
	end
	local function attribute(id: number): number?
		return attributes[id .. "AsuraSizedFor"]
	end
	local update, applyPhase = luau.load("local partyMembers\n" .. string.sub(source, first, after)
		.. string.sub(source, phaseStart, phaseEnd)
		.. "\nreturn function(...) partyMembers = nil; updatePartyScale(...) end, applyPhase", { environment = {
		PartyScaling = Scaling,
		SCALE_INTERVAL = 0.25,
		PartyService = { PartyIdOf = function() return "party" end },
		Players = { GetPlayers = function() return players end },
		BossAttacks = { lastImpact = function() return if scriptedAttack then 99 else nil end },
		BossAppearance = { phase = function() end },
		BossTactics = { stance = function() return 1 end },
		Characters = {
			GetEntity = function(id) return bodies[id] end,
			ForceWeapon = function() end,
			ApplyStats = function(id, stats)
				local target = bodies[id].Fighter
				target.ActiveHP = (target.ActiveHP / target.MaxHP) * stats.MaxHP
				target.MaxHP, target.PostureCapacity = stats.MaxHP, stats.PostureCapacity
			end,
		},
	} })()

	local agent, foe = enemy(-1)
	foe.Fighter.State = "Startup"
	update(agent, foe, 0)
	check("AI holds a two-player join in Startup", attribute(-1) == nil and foe.Fighter.MaxHP == 100)
	foe.Fighter.State = "Active"
	update(agent, foe, 0.1)
	check("AI still holds the join in Active", attribute(-1) == nil and foe.Fighter.MaxHP == 100)
	foe.Fighter.State = "Recovery"
	update(agent, foe, 0.11)
	check("AI applies the join on the first Recovery step", attribute(-1) == 2
		and foe.Fighter.MaxHP == 160 and foe.Fighter.ActiveHP == 80)
	bodies[B].Root.Position = positions[C]
	update(agent, foe, 0.2)
	check("AI throttles roster reads between windows", attribute(-1) == 2 and foe.Fighter.MaxHP == 160)
	foe.Fighter.State = "Startup"
	update(agent, foe, 0.3)
	foe.Fighter.State = "Recovery"
	update(agent, foe, 0.31)
	check("AI applies the leave at the next Recovery and clears the tag", attribute(-1) == nil and foe.Fighter.MaxHP == 100)

	local boss, body = enemy(-2)
	local duo, partner = enemy(-3)
	local phases = { {}, { Stats = { MaxHP = 200, PostureCapacity = 100 } }, { Stats = {} } }
	boss.Boss, duo.Boss = { Phases = phases }, { Phases = phases }
	boss.Allowed, duo.Allowed = { [A] = true, [B] = true }, { [A] = true, [B] = true }
	scriptedAttack = true
	update(boss, body, 0)
	check("AI holds scaling during a scripted boss attack even in Idle", attribute(-2) == nil and body.Fighter.MaxHP == 100)
	scriptedAttack = false
	update(boss, body, 0.01)
	update(duo, partner, 0.01)
	check("AI uses the boss roster beyond mob range and gives both duo actors +50%", attribute(-2) == 2 and attribute(-3) == 2
		and close(body.Fighter.MaxHP, 150) and close(partner.Fighter.MaxHP, 150) and close(body.Fighter.PostureCapacity, 96))
	body.Fighter.RecoverableHP, body.Fighter.PermanentDeficit = 24, 12
	applyPhase(boss, boss.Boss, 2, body)
	check("boss phase reapplies the size from the new base and keeps the active fraction", attribute(-2) == 2
		and close(body.Fighter.MaxHP, 300) and close(body.Fighter.PostureCapacity, 120) and close(body.Fighter.ActiveHP, 150))
	check("boss phase does not compound carried health resources",
		close(body.Fighter.RecoverableHP, 24) and close(body.Fighter.PermanentDeficit, 12))
	applyPhase(boss, boss.Boss, 3, body)
	check("phase omitting caps inherits the previous base instead of compounding", close(body.Fighter.MaxHP, 300)
		and close(body.Fighter.PostureCapacity, 120))
	boss.Allowed[C] = true
	for id = 1006, 1007 do
		local player = { UserId = id, Parent = true }
		bodies[id] = { Player = player, Model = { Parent = true }, Root = { Position = origin },
			Fighter = { State = "Idle" }, Respawning = false }
		boss.Allowed[id] = true
	end
	update(boss, body, 0.3)
	check("five boss fighters give +200% and a tag for 5", attribute(-2) == 5 and close(body.Fighter.MaxHP, 600))
	for id = 1006, 1007 do boss.Allowed[id] = nil end
	boss.Allowed[C] = nil
	bodies[B].Fighter.State = "KO"
	update(boss, body, 0.6)
	update(duo, partner, 0.6)
	check("fallen boss participant drops both actors back to their own base", attribute(-2) == nil and attribute(-3) == nil
		and body.Fighter.MaxHP == 200 and partner.Fighter.MaxHP == 100)
end

-- Run the real WorldService KO handler and the party kill listener, both subscribed to KO events.
local source = fs.readFile("src/server/Services/WorldService.luau")
local first = string.find(source, "-- M2-03: a mob kill also pays", 1, true)
local after = first and string.find(source, "\nlocal function onBossDefeated(", first, true)
check("WorldService mob reward wiring exists", first ~= nil and after ~= nil)
check("WorldService subscribes the party kill listener", string.find(source, "Characters.Subscribe(onPartyKill)", 1, true) ~= nil)
if first and after then
	local safe = 9007199254740991
	local function session(userId: number, essence: number, ore: number)
		local attributes = {}
		return { UserId = userId, Player = { Parent = true, SetAttribute = function(_, key, value) attributes[key] = value end },
			Unbanked = essence, PendingOre = ore, PendingMastery = {}, Leaving = false, Attributes = attributes }
	end
	local sessions = { [A] = session(A, 0, 0), [B] = session(B, 20, 2), [C] = session(C, safe - 1, safe),
		[D] = session(D, 0, 0), [E] = session(E, 0, 0) }
	local here = require("@lune/roblox").Vector3.zero -- the game's bodies stand at Vector3s
	local target = -1
	local bodies = { [target] = { Root = { Position = here } } }
	for id in sessions do
		bodies[id] = { Root = { Position = here }, Fighter = { State = "Idle", Weapon = "Jian" }, Model = { Parent = true } }
	end
	local agent = { Kind = "Mob", Essence = 15, Definition = "TestMob" }
	local handlers = luau.load(string.sub(source, first, after) .. "\nreturn { onEvent, onPartyKill }", { environment = {
		PartyScaling = Scaling,
		PartyService = { PartyIdOf = function(id) return if id == D then nil else "party" end },
		Characters = { GetEntity = function(id) return bodies[id] end, GetFighter = function(id) return bodies[id].Fighter end,
			IsInDuel = function() return false end },
		AI = { GetAgent = function() return agent end, Earned = function(_, id) return id ~= D end }, -- D did no damage; the 10% rule: test_damage_share
		World = { Mobs = {} }, sessions = sessions, MAX_SAFE_INTEGER = safe,
	} })()
	local function onEvent(event)
		for _, handler in handlers do
			handler(event)
		end
	end
	sessions[E].Leaving = true
	onEvent({ Kind = "KO", Target = target, Source = A })
	check("killer receives own Essence and ore", sessions[A].Unbanked == 15 and sessions[A].PendingOre == 1
		and sessions[A].Attributes.AsuraUnbanked == 15)
	check("party member receives their own full Essence and ore", sessions[B].Unbanked == 35 and sessions[B].PendingOre == 3
		and sessions[B].Attributes.AsuraUnbanked == 35)
	check("both party rewards cap at the safe integer", sessions[C].Unbanked == safe and sessions[C].PendingOre == safe
		and sessions[C].Attributes.AsuraUnbanked == safe)
	check("strangers and departing sessions receive nothing", sessions[D].Unbanked == 0 and sessions[D].PendingOre == 0
		and sessions[E].Unbanked == 0 and sessions[E].PendingOre == 0)
	check("only the killer earns mastery", sessions[A].PendingMastery.Jian == 30
		and next(sessions[B].PendingMastery) == nil and next(sessions[C].PendingMastery) == nil)
	agent.Essence = 0
	onEvent({ Kind = "KO", Target = target, Source = A })
	check("zero-Essence mobs pay nothing", sessions[A].Unbanked == 15 and sessions[A].PendingOre == 1
		and sessions[A].PendingMastery.Jian == 30 and sessions[B].Unbanked == 35 and sessions[B].PendingOre == 3)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
