-- Studio Play probe for expansion card M4-02 (the Twin Sentinels: both kill orders, wipe and retry). Not a test suite:
-- paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau require
-- gets its own module copies, and this probe must share WorldService, AIService and BossDuo with the running server).
-- Read the result from the script's "Log" and "Done" attributes.
-- The probe changes only the live session's boss flags (WorldService.GetSession(pid).Bosses, never the saved profile) and
-- always puts them back. It never lets the second Twin fall, so no fight is won: nothing is awarded, dropped or saved.
-- A Twin is felled by outside damage (its Humanoid's health set to 0: a KO with no killer, so no mastery, ore or Essence).
-- A wipe is seeded: the one fighter counts as respawning for one gate tick, so WorldService resets the fight exactly as
-- for a fallen party, without a real death (no Essence lost, no bloodstain). The probe holds the Twins still and keeps
-- the player in a protected cinematic between steps, so neither side is hurt.
-- One player can check:
--   1. Zhao first: the Ox swears the oath once and is fully restored; the fight stays sealed (acceptance 1, first fall);
--   2. a wipe resets both fighters: the fight ends unrewarded, both Twins, their pair registration, their pending attacks
--      (a seeded Lightning Spear in flight) and the oath's handoff are gone (acceptance 3);
--   3. the same client retries: the gate opens again and two fresh Twins stand at full health, unsworn (acceptance 3);
--      the Ox first: Zhao swears the oath once and is fully restored (acceptance 1, the other order);
--   4. a near-simultaneous double fall: Zhao falls while the Ox is under a killing deathblow; no oath is sworn and the
--      Ox stays felled (acceptance 2; the seeded wipe then ends it before its execution would complete the fight);
--   5. counts before the first fight, during it and after the last cleanup: parts, sounds and emitters in the court's
--      grounds, sounds in the Workspace, Twin bodies, pair members and handoffs, and the Lua heap (acceptance 7). Roblox has
--      no API that counts RBXScriptConnections, so "connections" are read as the server's registrations for the fight;
--   6. after a retry each Twin has a new root part, and the client's bars bind to the new fighters (acceptance 6, server
--      side). The overhead tag is client-made; see the client snippet at the end of this header.
-- Only the two-player check proves: both kill orders and the clear paid once to each player; a wipe of two and a retry;
-- one player's death leaving the fight running for the other; a late flagged player kept outside.
-- Client snippet (acceptance 6, run in the Play client after a Twin streams out and back, or after a retry):
--   for _, g in game.Players.LocalPlayer.PlayerGui:GetDescendants() do
--     if g.Name == "DuoTag" then print(g.Adornee and g.Adornee:GetFullName(), g.Adornee and g.Adornee.Parent ~= nil) end
--   end
--   A tag whose Adornee has no parent points at an old root (the finding recorded on the card).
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

local s, saved, AI, Chars, pid, home, originalCue, held
local ok, err = pcall(function()
	local SSS, RS, Players, Workspace = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"),
		game:GetService("Players"), game:GetService("Workspace")
	local Services = SSS.AsurasPath.Services
	Chars = require(Services.CharacterService)
	AI = require(Services.AIService)
	local WorldService = require(Services.WorldService)
	local BossArenas = require(Services.BossArenas)
	local Duo = require(Services.BossDuo)
	local Attacks = require(Services.BossAttackService)
	local Handoff = require(Services.EncounterHandoff)
	local World = require(RS.AsurasPath.Shared.WorldDefinitions)
	local Overworld = require(RS.AsurasPath.Shared.Overworld)
	local court = Overworld.Courts.TwinSentinels
	local gate, A = court.Gate, court.Arena
	local boss = World.Bosses.TwinSentinels
	local function inArena(p) return World.contains(A, p.X, p.Y, p.Z) end

	local player = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	pid = player.UserId
	local function standing()
		local e = Chars.GetEntity(pid)
		return if e and e.Fighter.State ~= "KO" and not e.Respawning and player.Character == e.Model then e else nil
	end
	assert(waitFor(function() return standing() ~= nil and not Chars.IsSettling(pid) end, 30), "no standing player entity")
	s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	saved = { Shen = s.Bosses.GrandmasterShen, Twins = s.Bosses.TwinSentinels }
	local altar = World.Altars.Altar_BambooShrine
	home = CFrame.new(altar.Spawn.X, altar.Spawn.Y, altar.Spawn.Z)
	check("the player is not in a boss fight or a duel", not WorldService.IsInBossFight(pid) and not Chars.IsInDuel(pid))
	check("the Twins are not already fighting", not AI.IsBossPresent(boss.Id))
	check("the court reports ready", waitFor(function() return BossArenas.ready(boss.Id) end, 90) == true)
	local door = Workspace:FindFirstChild("FogGate_" .. gate.Id, true)

	-- The boss cues the fight sends, counted as the game sends them (the wrapper only listens; restored at the end).
	local seen = {}
	originalCue = Chars.Cue
	Chars.Cue = function(kind, source, payload)
		seen[kind] = (seen[kind] or 0) + 1
		return originalCue(kind, source, payload)
	end
	local function cues(kind) return seen[kind] or 0 end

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
	-- The Twins stand still and the player is protected (a cinematic) until the next step re-applies it.
	local function calm()
		AI.Hold(boss.Id, Chars.Now() + 30)
		Chars.Cinematic(pid, 30)
		held = true
	end
	local function open()
		s.Bosses.GrandmasterShen, s.Bosses.TwinSentinels = true, nil
		atGate()
		local opened, why = interact(pid)
		local twins = waitFor(pair, 15)
		if twins then calm() end
		return opened, why, twins
	end
	local function fell(e) e.Humanoid.Health = 0 end
	local function wipe(): boolean
		local e = Chars.GetEntity(pid)
		e.Respawning = true
		local reset = waitFor(function() return not WorldService.IsInBossFight(pid) end, 5)
		e.Respawning = false
		waitFor(function() return not AI.IsBossPresent(boss.Id) end, 5)
		return reset ~= nil
	end
	local function census()
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character, Workspace.Terrain }
		local g = gate.Grounds
		local parts = Workspace:GetPartBoundsInBox(CFrame.new(g.Center.X, g.Center.Y, g.Center.Z), Vector3.new(g.Size.X, g.Size.Y, g.Size.Z), params)
		local sounds, emitters = 0, 0
		for _, part in parts do
			for _, d in part:GetDescendants() do
				if d:IsA("Sound") then sounds += 1 elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then emitters += 1 end
			end
		end
		local worldSounds = 0
		-- World ambience under Map_Overworld is left out: the landmark builder adds loops such as the Amberfall falls' roar
		-- up to about 70 s into Play, which a first run on Development v286 counted as a fight leftover.
		local map = Workspace:FindFirstChild("Map_Overworld")
		for _, d in Workspace:GetDescendants() do
			if d:IsA("Sound") and not (map and d:IsDescendantOf(map)) then worldSounds += 1 end
		end
		local bodies = 0
		for _, e in Chars.Entities() do
			if e.Kind == "Enemy" and e.Model and e.Model:GetAttribute("AsuraEncounter") == boss.Id then bodies += 1 end
		end
		return { Parts = #parts, Sounds = sounds, Emitters = emitters, WorldSounds = worldSounds, Bodies = bodies,
			Members = #Duo.members(boss.Id), Handoff = Handoff.window(boss.Id) ~= nil, HeapKB = math.floor(gcinfo()) }
	end
	local function show(label, c)
		log(string.format("COUNT %s: parts %d, sounds %d, emitters %d in the grounds; %d sounds in the Workspace; %d Twin bodies, %d pair members, handoff %s; heap %d KB",
			label, c.Parts, c.Sounds, c.Emitters, c.WorldSounds, c.Bodies, c.Members, tostring(c.Handoff), c.HeapKB))
	end
	local function gone(ids)
		for _, id in ids do
			if Chars.GetEntity(id) or AI.GetAgent(id) or Attacks.lastImpact(id) then return false end
		end
		return #Duo.members(boss.Id) == 0 and Handoff.window(boss.Id) == nil and not AI.IsBossPresent(boss.Id)
	end

	atGate()
	task.wait(1)
	local before = census()
	show("before the first fight", before)
	check("no Twin is standing before the fight", before.Bodies == 0 and before.Members == 0)

	-- 1. Zhao first.
	local opened, why, twins = open()
	check("with Shen's flag the gate opens and both Twins stand", opened and twins ~= nil and why == "FogTraversed", why)
	assert(twins, "no Twins")
	local zhao, ox = twins[1], twins[2]
	check("Zhao is first in the pair, the Ox second", zhao.Model.Name == boss.Name and ox.Model.Name == boss.Partner.Name,
		zhao.Model.Name .. " / " .. ox.Model.Name)
	show("during the first fight", census())
	local firstRoots = { zhao.Root, ox.Root }
	local firstIds = { zhao.Id, ox.Id }
	ox.Fighter.ActiveHP = ox.Fighter.MaxHP * 0.3 -- seeded: the Ox has been worn down
	local oaths, defeats = cues("BossEnrage"), cues("BossDefeated")
	fell(zhao)
	local sworn = waitFor(function() return cues("BossEnrage") > oaths end, 3)
	check("Zhao first: the Ox swears the oath", sworn ~= nil and ox.Model:GetAttribute("AsuraBossEnraged") == true
		and ox.Model:GetAttribute("AsuraAffinity") == "Lightning+Iron")
	check("Zhao first: the Ox is fully restored", ox.Fighter.ActiveHP >= ox.Fighter.MaxHP - 1e-3,
		string.format("%.0f / %.0f", ox.Fighter.ActiveHP, ox.Fighter.MaxHP))
	task.wait(2.5) -- the oath's two-second cinematic
	check("Zhao first: the oath is sworn once and the fight stays sealed", cues("BossEnrage") == oaths + 1 and cues("BossDefeated") == defeats
		and WorldService.IsInBossFight(pid) and door and door:GetAttribute("Sealed") == true)
	calm()

	-- 2. A wipe, with a Lightning Spear in flight.
	local spear
	for _, a in boss.Phases[1].Attacks do if a.Id == "LightningSpear" then spear = a end end
	Attacks.start(ox.Id, spear, pid, { [pid] = true }, Chars.Now() + 20) -- seeded: an attack pending far ahead
	check("a seeded attack is pending before the wipe", Attacks.lastImpact(ox.Id) ~= nil)
	local resets = cues("BossReset")
	check("a wipe ends the fight", wipe())
	check("the wipe sends one reset and no victory", cues("BossReset") == resets + 1 and cues("BossDefeated") == defeats
		and s.Bosses.TwinSentinels == nil)
	check("the wipe removes both Twins, their pair, their attacks and the oath's handoff", gone(firstIds))
	local back = waitFor(function()
		local e = standing()
		return e and not inArena(e.Root.Position)
	end, 5)
	check("after the wipe the player is put back outside the gate", back ~= nil)
	check("the door opens again", door and door:GetAttribute("Sealed") ~= true)

	-- 3. The same client retries; the Ox falls first.
	opened, why, twins = open()
	check("the same client retries: the gate opens again", opened and twins ~= nil, why)
	assert(twins, "no Twins on the retry")
	zhao, ox = twins[1], twins[2]
	check("the retry brings two fresh Twins", zhao.Id ~= firstIds[1] and ox.Id ~= firstIds[2])
	check("each fresh Twin stands on a new root part", zhao.Root ~= firstRoots[1] and ox.Root ~= firstRoots[2]
		and zhao.Root.Parent == zhao.Model and ox.Root.Parent == ox.Model)
	check("the fresh Twins are whole and unsworn", zhao.Fighter.ActiveHP >= zhao.Fighter.MaxHP - 1e-3 and ox.Fighter.ActiveHP >= ox.Fighter.MaxHP - 1e-3
		and zhao.Model:GetAttribute("AsuraBossEnraged") == nil and ox.Model:GetAttribute("AsuraBossEnraged") == nil)
	check("the fresh Twins have nothing pending", Attacks.lastImpact(zhao.Id) == nil and Attacks.lastImpact(ox.Id) == nil)
	zhao.Fighter.ActiveHP = zhao.Fighter.MaxHP * 0.25
	oaths = cues("BossEnrage")
	fell(ox)
	sworn = waitFor(function() return cues("BossEnrage") > oaths end, 3)
	check("Ox first: Zhao swears the oath", sworn ~= nil and zhao.Model:GetAttribute("AsuraBossEnraged") == true)
	check("Ox first: Zhao is fully restored", zhao.Fighter.ActiveHP >= zhao.Fighter.MaxHP - 1e-3,
		string.format("%.0f / %.0f", zhao.Fighter.ActiveHP, zhao.Fighter.MaxHP))
	task.wait(2.5)
	check("Ox first: the oath is sworn once and the fight stays sealed", cues("BossEnrage") == oaths + 1 and WorldService.IsInBossFight(pid))
	calm()
	local secondIds = { zhao.Id, ox.Id }
	check("a second wipe ends the fight", wipe() and gone(secondIds))

	-- 4. Zhao falls while the Ox is under a killing deathblow: no oath.
	opened, why, twins = open()
	check("a third entry opens", opened and twins ~= nil, why)
	assert(twins, "no Twins on the third entry")
	zhao, ox = twins[1], twins[2]
	local f = ox.Fighter
	-- Seeded execution: no executioner (so its KO would pay no one), and an end far ahead (so it cannot complete the fight).
	f.State, f.StateStart, f.StateEnd, f.PendingKO, f.ActiveHP, f.DeathblowPartner = "DeathblowVictim", Chars.Now(), Chars.Now() + 20, true, 1, 0
	oaths = cues("BossEnrage")
	fell(zhao)
	waitFor(function() return zhao.Fighter.State == "KO" end, 3)
	task.wait(1)
	check("double fall: no oath while the Ox is being executed", cues("BossEnrage") == oaths and ox.Model:GetAttribute("AsuraBossEnraged") == nil)
	check("double fall: the Ox stays felled", f.State == "DeathblowVictim" and f.PendingKO == true and f.ActiveHP <= 1,
		string.format("%s %s %.0f", f.State, tostring(f.PendingKO), f.ActiveHP))
	local thirdIds = { zhao.Id, ox.Id }
	check("a third wipe ends the fight before the execution would", wipe() and gone(thirdIds) and cues("BossDefeated") == defeats)

	-- 5. Counts after the last cleanup.
	atGate()
	task.wait(2)
	local after = census()
	show("after the last cleanup", after)
	check("after cleanup the grounds hold as many parts, sounds and emitters as before", after.Parts == before.Parts
		and after.Sounds == before.Sounds and after.Emitters == before.Emitters,
		string.format("%d/%d/%d vs %d/%d/%d", after.Parts, after.Sounds, after.Emitters, before.Parts, before.Sounds, before.Emitters))
	check("after cleanup the Workspace holds as many sounds as before", after.WorldSounds == before.WorldSounds,
		string.format("%d vs %d", after.WorldSounds, before.WorldSounds))
	check("after cleanup no Twin body, pair member or handoff remains", after.Bodies == 0 and after.Members == 0 and not after.Handoff)
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
end)
if not ok then log("ERROR " .. tostring(err)) end
-- Always: release the player, end any fight unrewarded, restore the cue path and the flags, return to the altar.
pcall(function()
	local e = Chars and pid and Chars.GetEntity(pid)
	if e then e.Respawning = false end
	if held and Chars and pid then Chars.Cinematic(pid, 0) end
	if originalCue and Chars then Chars.Cue = originalCue end
	if AI and AI.IsBossPresent("TwinSentinels") then AI.DespawnBoss("TwinSentinels") end
	task.wait(1.5) -- WorldService resets the court on its next tick
	if s and saved then s.Bosses.GrandmasterShen, s.Bosses.TwinSentinels = saved.Shen, saved.Twins end
	if Chars and pid and home then Chars.Teleport(pid, home) end
end)
script:SetAttribute("Done", true)
