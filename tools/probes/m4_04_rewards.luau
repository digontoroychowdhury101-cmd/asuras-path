-- Studio Play probe for expansion card M4-04 (the Twin Sentinels: rewards and old profiles in both kill orders). Not a test
-- suite: paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau
-- require gets its own module copies, and this probe must share WorldService, AIService, PersistenceService and BossDuo
-- with the running server). Read the result from the script's "Log" and "Done" attributes. About 60 s.
--
-- Safety: the player's own profile is never paid.
--   * It runs only when PersistenceService is on Studio's in-memory mock (Config.Backend.StudioLiveData = false). On live
--     DataStores it stops before touching anything.
--   * Every reward commit WorldService makes goes through `Persistence.Engine` (WorldService.engine()). For each test the
--     probe points that field at its own ProfileStore engine on an in-memory table, holding a fresh test profile made the
--     way a new player's is (or a seeded legacy one), keyed by the player's id because the real clear pays the session's
--     UserId. Autosave, Persistence.Get/Transaction, the forge and the HUD use PersistenceService's own local engine,
--     which is never swapped, so they keep reading and saving the real (mock) profile.
--   * The queue is drained (WorldService.Flush) before every swap and before the swap back, so no commit straddles one.
--   * The live session's mirrors (boss flags, pending mastery and ore, unbanked Essence, gourd, discoveries) are copied
--     first and put back at the end, then WorldService.Refresh republishes the real record. A deep compare of the real
--     profile before and after must find no difference.
--   * It always restores the engine, the flags and the cue path, despawns the Twins and returns the player to the altar.
--
-- The Twins fall to the player's own unblockable blow (CharacterService.ApplyArea from the player: a Hit and a KO from
-- the player, so the damage ledger credits the clear and WorldService.onEvent pays Zhao's kill credit as in play). The
-- player stands in a protected cinematic and the Twins are held still, so neither side fights back. A wipe is seeded as in
-- m4_02_orders (the fighter counts as respawning for one gate tick: no real death, no bloodstain).
-- It checks (acceptance 7, with 1, 2 and 4 as far as one player can):
--   1. test profile A, Zhao first: one clear (4,000 Essence, 8 ore, 4 shards, 2 cores, the second gem, one remembrance,
--      the pair's flag) and Zhao's kill credit (250 mastery if the profile owns the weapon in hand, one ore), once; a
--      replayed defeat record pays nothing; the victor cannot reopen the court;
--   2. test profile B, Zhao falls and the party wipes: Zhao's kill credit is paid and no clear; the retry, Ox first, pays
--      the clear once;
--   3. test profile C, a migrated profile holding the retired Ash Pagoda General's spent token: the token is the pair's,
--      still spent, after the clear, no recipe can be forged, and a replayed record pays nothing;
--   4. the real profile is unchanged.
local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local function waitFor(fn, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = fn()
		if value ~= nil and value ~= false then return value end
		task.wait(0.1)
	until os.clock() >= deadline
	return nil
end
local failures = 0
local function check(name, condition, detail)
	if condition then
		log("PASS " .. name)
	else
		failures += 1
		log("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function deepDiff(a, b, path, diffs)
	if #diffs >= 12 then return end
	if type(a) ~= "table" or type(b) ~= "table" then
		if a ~= b then table.insert(diffs, path .. ": " .. tostring(a) .. " -> " .. tostring(b)) end
		return
	end
	-- lastSaveTime is stamped by every save, the 45 s autosave included, so it is left out of the compare.
	for k, v in a do if k ~= "lastSaveTime" then deepDiff(v, b[k], path .. "." .. tostring(k), diffs) end end
	for k, v in b do if k ~= "lastSaveTime" and a[k] == nil then table.insert(diffs, path .. "." .. tostring(k) .. ": nil -> " .. tostring(v)) end end
end

local s, Persistence, realEngine, mirror, realBefore, AI, Chars, WorldService, pid, home, originalCue, held, flagsBefore
local ok, err = pcall(function()
	local SSS, RS, Players, RunService = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"),
		game:GetService("Players"), game:GetService("RunService")
	local Services = SSS.AsurasPath.Services
	Persistence = require(Services.PersistenceService)
	local ProfileStore = require(Services.ProfileStore)
	Chars = require(Services.CharacterService)
	AI = require(Services.AIService)
	WorldService = require(Services.WorldService)
	local BossArenas = require(Services.BossArenas)
	local Duo = require(Services.BossDuo)
	local Shared = RS.AsurasPath
	local Schema = require(Shared.ProfileSchema)
	local World = require(Shared.Shared.WorldDefinitions)
	local Overworld = require(Shared.Shared.Overworld)
	local Armor = require(Shared.Shared.ArmorRules)
	local Inventory = require(Shared.Simulation.ArsenalInventory)
	local court = Overworld.Courts.TwinSentinels
	local gate = court.Gate
	local boss = World.Bosses.TwinSentinels

	-- Safety gate: Studio, on the in-memory mock, with the ProfileStore engine the server booted with.
	assert(RunService:IsStudio(), "run only in Studio Play")
	assert(Persistence.IsMock == true, "refusing: this Play uses live DataStores (Config.Backend.StudioLiveData is on)")
	realEngine = Persistence.Engine
	assert(getmetatable(realEngine) == ProfileStore, "Persistence.Engine is not the ProfileStore engine")
	check("safety: Studio Play on the in-memory mock", true)

	local player = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	pid = player.UserId
	local function standing()
		local e = Chars.GetEntity(pid)
		return if e and e.Fighter.State ~= "KO" and not e.Respawning and player.Character == e.Model then e else nil
	end
	assert(waitFor(function() return standing() ~= nil and not Chars.IsSettling(pid) end, 30), "no standing player entity")
	s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	check("the player is not in a boss fight or a duel", not WorldService.IsInBossFight(pid) and not Chars.IsInDuel(pid))
	check("the Twins are not already fighting", not AI.IsBossPresent(boss.Id))
	check("the court reports ready", waitFor(function() return BossArenas.ready(boss.Id) end, 90) == true)
	local altar = World.Altars.Altar_BambooShrine
	home = CFrame.new(altar.Spawn.X, altar.Spawn.Y, altar.Spawn.Z)

	-- Drain the queue to the real engine, then copy the real profile and the session's mirrors.
	local function drained() return not s.Processing and #s.Queue == 0 end
	WorldService.Flush(pid, 10)
	check("the session's queue is drained before the swap", waitFor(drained, 10) ~= nil)
	realBefore = Persistence.Get(pid)
	assert(realBefore, "no real profile")
	mirror = { Bosses = table.clone(s.Bosses), PendingMastery = table.clone(s.PendingMastery), PendingOre = s.PendingOre, Unbanked = s.Unbanked,
		Elixirs = s.Elixirs, ElixirsDirty = s.ElixirsDirty, Discoveries = table.clone(s.Discoveries), Minibosses = table.clone(s.Minibosses) }
	flagsBefore = table.clone(s.Bosses) -- a second copy, for the closing check (the restore puts mirror.Bosses itself back)

	-- Cues, counted as the game sends them (the wrapper only listens; restored at the end).
	local seen = {}
	originalCue = Chars.Cue
	Chars.Cue = function(kind, source, payload)
		seen[kind] = (seen[kind] or 0) + 1
		return originalCue(kind, source, payload)
	end
	local function cues(kind) return seen[kind] or 0 end

	-- Test profiles on in-memory ProfileStore engines.
	local function memoryEngine(memory, owner)
		local db = { UpdateAsync = function(_, key, fn)
			local value = fn(ProfileStore.Copy(memory[key]))
			if value ~= nil then memory[key] = ProfileStore.Copy(value) end
			return ProfileStore.Copy(value)
		end }
		return ProfileStore.new(db, Schema, { owner = owner, now = os.time, wait = task.wait, attempts = 1, leaseSeconds = 180 })
	end
	local function freshProfile(label)
		local engine = memoryEngine({}, "m4_04-" .. label)
		assert(engine:Load(pid), "test profile " .. label .. " did not load")
		assert(engine:RecordBossDefeat(pid, "GrandmasterShen", World.Bosses.GrandmasterShen.Essence))
		return engine
	end
	local function legacyProfile()
		local memory = {}
		local seed = memoryEngine(memory, "m4_04-legacy-seed")
		assert(seed:Load(pid)); assert(seed:RecordBossDefeat(pid, "GrandmasterShen", World.Bosses.GrandmasterShen.Essence)); assert(seed:Release(pid))
		local souls = memory["Player_" .. pid].profile.souls
		souls.inventory.remembrances.AshPagodaGeneral = { Id = "BossRemembrance_AshPagodaGeneral", Kind = "BossRemembrance", Boss = "AshPagodaGeneral" }
		souls.inventory.spentRemembrances.AshPagodaGeneral = true
		souls.inventory.weapons.HeavenPiercingGuandao = true
		souls.world.bosses.AshPagodaGeneral = true
		local engine = memoryEngine(memory, "m4_04-legacy")
		assert(engine:Load(pid), "legacy test profile did not load")
		return engine
	end
	-- Point WorldService's commits at a test engine, with the session mirroring that profile.
	local function use(engine)
		assert(waitFor(drained, 10), "queue busy before the swap")
		Persistence.Engine = engine
		local souls = engine:Souls(pid)
		s.Bosses = table.clone(souls.world.bosses)
		s.PendingMastery, s.PendingOre, s.Unbanked = {}, 0, 0
	end
	local function snap(engine)
		local p = engine:Get(pid)
		local m = p.inventory.Materials
		return { Essence = p.souls.essence, Ore = m.SpiritIronOre or 0, Shard = m.StarfallShard or 0, Core = m.DragoniteCore or 0,
			Lightning = m.CelestialLightningGem or 0, Gems = (m.CrimsonFireGem or 0) + (m.CelestialLightningGem or 0) + (m.AbyssalVoidGem or 0),
			Mastery = p.weaponMastery, Flag = p.souls.world.bosses.TwinSentinels == true, Defeated = p.defeatedBosses.TwinSentinels == true,
			Token = Inventory.owns(p.souls.inventory, "TwinSentinels"), Spent = p.souls.inventory.spentRemembrances.TwinSentinels == true,
			Weapons = p.inventory.Weapons, Profile = p }
	end
	local function settle()
		WorldService.Flush(pid, 10)
		return waitFor(drained, 10) ~= nil
	end

	local interact = Chars.GetHooks().Interact
	local function atGate()
		Chars.Teleport(pid, CFrame.new(gate.Outside.X, court.Floor + 4, gate.Placement.Z + 8))
		task.wait(0.6)
	end
	local function pair()
		local members = Duo.members(boss.Id)
		local z, o = Chars.GetEntity(members[1] or 0), Chars.GetEntity(members[2] or 0)
		if z and o and z.Fighter.State ~= "KO" and o.Fighter.State ~= "KO" then return { z, o } end
		return nil
	end
	local function calm()
		AI.Hold(boss.Id, Chars.Now() + 30)
		Chars.Cinematic(pid, 30)
		held = true
	end
	local function open()
		atGate()
		local opened, why = interact(pid)
		local twins = waitFor(pair, 15)
		if twins then calm() end
		return opened, why, twins
	end
	-- The player's own blow: retried while the target is briefly invulnerable (entry handoff, oath cinematic).
	local function strike(e)
		return waitFor(function()
			if e.Fighter.State ~= "KO" then Chars.ApplyArea(pid, e.Id, 1e6, 0, true) end
			return e.Fighter.State == "KO"
		end, 8) ~= nil
	end
	local function weaponInHand() local e = Chars.GetEntity(pid); return e and e.Fighter.Weapon or "?" end
	local function wipe(): boolean
		local e = Chars.GetEntity(pid)
		e.Respawning = true
		local reset = waitFor(function() return not WorldService.IsInBossFight(pid) end, 5)
		e.Respawning = false
		waitFor(function() return not AI.IsBossPresent(boss.Id) end, 5)
		return reset ~= nil
	end
	local function clearUp()
		if AI.IsBossPresent(boss.Id) then AI.DespawnBoss(boss.Id) end
		waitFor(function() return not AI.IsBossPresent(boss.Id) end, 5)
		task.wait(1)
	end
	local function masteryGain(a, b, weapon) return (b.Mastery[weapon] or 0) - (a.Mastery[weapon] or 0) end
	-- One kill order, start to finish; returns whether the fight was won once.
	local function clear(label, zhaoFirst)
		local defeats, oaths = cues("BossDefeated"), cues("BossEnrage")
		local opened, why, twins = open()
		check(label .. ": the court opens and both Twins stand", opened and twins ~= nil, why)
		if not twins then return false end
		local zhao, ox = twins[1], twins[2]
		local first, second = if zhaoFirst then zhao else ox, if zhaoFirst then ox else zhao
		check(label .. ": the first Twin falls to the player's blow", strike(first))
		check(label .. ": one oath, and the fight stays sealed", waitFor(function() return cues("BossEnrage") == oaths + 1 end, 3) ~= nil
			and WorldService.IsInBossFight(pid) and cues("BossDefeated") == defeats)
		task.wait(2.5) -- the oath's two-second cinematic
		calm()
		check(label .. ": the second Twin falls to the player's blow", strike(second))
		local won = waitFor(function() return not WorldService.IsInBossFight(pid) and cues("BossDefeated") == defeats + 1 end, 6) ~= nil
		check(label .. ": the fight is won once", won and cues("BossDefeated") == defeats + 1)
		check(label .. ": the victory's commits land", settle())
		return won
	end

	-- 1. Profile A: Zhao first.
	local A = freshProfile("A")
	use(A)
	local a0 = snap(A)
	check("A: a fresh test profile has no Twins flag, token or Iron Oath", not a0.Flag and not a0.Token
		and Armor.acquireRefusal(a0.Profile, "IronOath") == Armor.Sets.IronOath.Requirement)
	local weapon = weaponInHand()
	clear("A (Zhao first)", true)
	local a1 = snap(A)
	local expectMastery = if a0.Weapons[weapon] then 250 else 0
	log(string.format("A: weapon in hand %s, owned by the test profile: %s", weapon, tostring(a0.Weapons[weapon] ~= nil)))
	check("A: the clear pays 4,000 Essence once", a1.Essence - a0.Essence == 4000, a1.Essence - a0.Essence)
	check("A: the boss materials once, plus Zhao's ore (9 ore, 4 shards, 2 cores, the second gem)", a1.Ore - a0.Ore == 9 and a1.Shard - a0.Shard == 4
		and a1.Core - a0.Core == 2 and a1.Lightning - a0.Lightning == 1 and a1.Gems - a0.Gems == 1,
		string.format("ore %d shards %d cores %d gems %d", a1.Ore - a0.Ore, a1.Shard - a0.Shard, a1.Core - a0.Core, a1.Gems - a0.Gems))
	check("A: Zhao's kill credit pays mastery once", masteryGain(a0, a1, weapon) == expectMastery, masteryGain(a0, a1, weapon))
	check("A: one remembrance, unspent, and the pair's flag", a1.Token and not a1.Spent and a1.Flag and a1.Defeated)
	assert(A:RecordBossDefeat(pid, boss.Id, boss.Essence))
	local a2 = snap(A)
	check("A: a replayed defeat record pays nothing", a2.Essence == a1.Essence and a2.Shard == a1.Shard and a2.Ore == a1.Ore and a2.Gems == a1.Gems)
	atGate()
	local reopened, refusal = interact(pid)
	check("A: the victor cannot open the court again", reopened ~= true and not WorldService.IsInBossFight(pid), refusal)
	clearUp()

	-- 2. Profile B: Zhao falls, the party wipes, then the retry goes Ox first.
	local B = freshProfile("B")
	use(B)
	local b0 = snap(B)
	weapon = weaponInHand()
	local opened, why, twins = open()
	check("B: the court opens and both Twins stand", opened and twins ~= nil, why)
	assert(twins, "no Twins for profile B")
	check("B: Zhao falls to the player's blow", strike(twins[1]))
	-- The credit lands when WorldService handles the KO event, a moment after the blow, and may already be banked by its
	-- periodic flush (Studio, 4 Dec: an immediate read saw neither).
	local banked = 0
	waitFor(function()
		banked = snap(B).Ore - b0.Ore
		return (s.PendingOre == 1 and banked == 0) or (s.PendingOre == 0 and banked == 1)
	end, 6)
	check("B: Zhao's fall earns his kill credit (pending or banked)", (s.PendingOre == 1 and banked == 0) or (s.PendingOre == 0 and banked == 1),
		string.format("pending mastery %s ore %d, banked ore %d", tostring(s.PendingMastery[weapon]), s.PendingOre, banked))
	task.wait(2.5)
	calm()
	local defeats = cues("BossDefeated")
	check("B: the wipe ends the fight unrewarded", wipe() and cues("BossDefeated") == defeats and s.Bosses.TwinSentinels == nil)
	check("B: the wipe's commits land", settle())
	local b1 = snap(B)
	expectMastery = if b0.Weapons[weapon] then 250 else 0
	check("B: after the wipe, Zhao's mastery and ore are paid and no clear", b1.Ore - b0.Ore == 1 and masteryGain(b0, b1, weapon) == expectMastery
		and b1.Essence == b0.Essence and b1.Shard == b0.Shard and not b1.Flag and not b1.Token,
		string.format("ore %d mastery %d essence %d", b1.Ore - b0.Ore, masteryGain(b0, b1, weapon), b1.Essence - b0.Essence))
	clearUp()
	clear("B (retry, Ox first)", false)
	local b2 = snap(B)
	check("B: the retry pays the clear once (4,000 Essence, the boss materials, one remembrance)", b2.Essence - b1.Essence == 4000
		and b2.Ore - b1.Ore == 9 and b2.Shard - b1.Shard == 4 and b2.Core - b1.Core == 2 and b2.Gems - b1.Gems == 1 and b2.Token and b2.Flag,
		string.format("essence %d ore %d shards %d", b2.Essence - b1.Essence, b2.Ore - b1.Ore, b2.Shard - b1.Shard))
	check("B: the retry's Zhao kill pays mastery once more", masteryGain(b1, b2, weapon) == expectMastery, masteryGain(b1, b2, weapon))
	clearUp()

	-- 3. Profile C: a migrated profile with the legacy alias and a spent token.
	local C = legacyProfile()
	use(C)
	local c0 = snap(C)
	local cinv = c0.Profile.souls.inventory
	check("C: the old token loads as the pair's, spent", c0.Token and c0.Spent and cinv.remembrances.AshPagodaGeneral == nil)
	check("C: the forged guandao is kept and nothing can be forged", cinv.weapons.HeavenPiercingGuandao == true
		and Inventory.recipeState(cinv, "Thunderfall") == "Spent" and Inventory.recipeState(cinv, "HeavenPiercingGuandao") == "Spent")
	log(string.format("C: legacy flag kept %s; Iron Oath before the clear: %s", tostring(c0.Profile.defeatedBosses.AshPagodaGeneral == true),
		tostring(Armor.acquireRefusal(c0.Profile, "IronOath"))))
	clear("C (legacy, Zhao first)", true)
	local c1 = snap(C)
	local inv1 = c1.Profile.souls.inventory
	check("C: the clear neither renews nor un-spends the token", c1.Token and c1.Spent and Inventory.recipeState(inv1, "Thunderfall") == "Spent"
		and Inventory.recipeState(inv1, "HeavenPiercingGuandao") == "Spent" and inv1.spells.Thunderfall == nil)
	check("C: no forge after the clear", not C:Transaction(pid, function(p) assert(Inventory.forge(p.souls.inventory, "Thunderfall")) end))
	log(string.format("C: the first court clear paid %d Essence, %d shards, %d ore", c1.Essence - c0.Essence, c1.Shard - c0.Shard, c1.Ore - c0.Ore))
	assert(C:RecordBossDefeat(pid, boss.Id, boss.Essence))
	local c2 = snap(C)
	check("C: a replayed defeat record pays nothing", c2.Essence == c1.Essence and c2.Shard == c1.Shard and c2.Ore == c1.Ore and c2.Gems == c1.Gems)
	clearUp()

	check("the queue is drained before the swap back", waitFor(drained, 10) ~= nil)
	log(if failures == 0 then "PASS (before the restore check)" else string.format("FAIL %d checks (before the restore check)", failures))
end)
if not ok then log("ERROR " .. tostring(err)) end
-- Always: drain, put the real engine and the session back, end any fight, restore the cue path, return to the altar.
pcall(function()
	if s then waitFor(function() return not s.Processing and #s.Queue == 0 end, 10) end
	-- Put the session's mirrors back before the swap, with no yield between, so a periodic flush cannot bank the test's
	-- pending kill credit into the real profile.
	if s and mirror then
		s.Bosses, s.PendingMastery, s.PendingOre, s.Unbanked = mirror.Bosses, mirror.PendingMastery, mirror.PendingOre, mirror.Unbanked
		s.Elixirs, s.ElixirsDirty, s.Discoveries, s.Minibosses = mirror.Elixirs, mirror.ElixirsDirty, mirror.Discoveries, mirror.Minibosses
	end
	if Persistence and realEngine then Persistence.Engine = realEngine end
	local e = Chars and pid and Chars.GetEntity(pid)
	if e then e.Respawning = false end
	if held and Chars and pid then Chars.Cinematic(pid, 0) end
	if originalCue and Chars then Chars.Cue = originalCue end
	if AI and AI.IsBossPresent("TwinSentinels") then AI.DespawnBoss("TwinSentinels") end
	task.wait(1.5) -- WorldService resets the court on its next tick
	if s and mirror then
		s.Bosses, s.PendingMastery, s.PendingOre, s.Unbanked = mirror.Bosses, mirror.PendingMastery, mirror.PendingOre, mirror.Unbanked
		s.Elixirs, s.ElixirsDirty, s.Discoveries, s.Minibosses = mirror.Elixirs, mirror.ElixirsDirty, mirror.Discoveries, mirror.Minibosses
	end
	if WorldService and pid then WorldService.Refresh(pid) end
	if Chars and pid and home then Chars.Teleport(pid, home) end
end)
-- The real profile must be exactly as it was.
pcall(function()
	if not (Persistence and realEngine and realBefore and pid) then return end
	local restored = Persistence.Engine == realEngine
	local diffs = {}
	local now = Persistence.Get(pid)
	if now then deepDiff(realBefore, now, "profile", diffs) else table.insert(diffs, "no real profile after the probe") end
	check("restore: Persistence.Engine is the server's engine again", restored)
	check("restore: the real profile is unchanged (deep compare)", #diffs == 0, table.concat(diffs, "; "))
	local flagDiffs = {}
	if s and flagsBefore then deepDiff(flagsBefore, s.Bosses, "Bosses", flagDiffs) else table.insert(flagDiffs, "no session or no copy") end
	check("restore: the session's boss flags are back", #flagDiffs == 0, table.concat(flagDiffs, "; "))
end)
log(if ok and failures == 0 then "PASS" else string.format("FAIL %d checks%s", failures, if ok then "" else " (probe error)"))
script:SetAttribute("Done", true)
