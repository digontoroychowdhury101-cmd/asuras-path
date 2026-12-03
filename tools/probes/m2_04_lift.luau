-- Studio Play probe for expansion card M2-04 ("The Lift"). Not a test suite: paste this as the Source of a temporary
-- Script in ServerScriptService during a one-player Play (an execute_luau require gets its own module copies, and this
-- probe must share LiftService with WorldService). Read the result from the script's "Log" and "Done" attributes.
-- Run it on a test profile: each knockout forfeits any earlier bloodstain, as a real death does, and the probe drops
-- one seeded Essence where the player falls.
-- One player can check:
--   1. a knockout with no party friend near is not held and wakes at the altar after PlayerDelay, as before;
--   2. with LiftService's Studio-only unseen friend (ProbeFriend): the player is held down, the server timer and the
--      Lift prompt exist, the body is not respawned at PlayerDelay, giving up wakes them at the altar at once,
--      and the 20 s timer wakes them at the altar on its own;
--   3. ProbeLift (the unseen friend's completed hold, through LiftRules): the player wakes where they fell at half
--      health, the Essence stays dropped where they fell, and a second knockout in the same fight is not held.
-- Only the two-player check proves: the prompt shows on the friend's client and not on the fallen player's or a
-- stranger's; the friend's real held interact (Z / ButtonX, 1.5 s) lifts; walking out of 10 studs mid-hold cancels it;
-- the fallen player's card counts down and its button gives up through Net.LiftRemote; and the friend falling too
-- returns the first player at once.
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

local Lift, pid, player
local ok, err = pcall(function()
	local SSS, RS, Players, Workspace = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"),
		game:GetService("Players"), game:GetService("Workspace")
	local Services = SSS.AsurasPath.Services
	local Chars = require(Services.CharacterService)
	local WorldService = require(Services.WorldService)
	local Party = require(Services.PartyService)
	local Settings = require(RS.AsurasPath.Shared.CombatSettings)
	local Rules = require(RS.AsurasPath.Shared.LiftRules)
	Lift = require(Services.LiftService)

	player = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	pid = player.UserId
	assert(waitFor(function()
		local e = Chars.GetEntity(pid)
		return e ~= nil and e.Fighter.State ~= "KO" and not Chars.IsSettling(pid)
	end, 30), "no standing player entity")
	local s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	check("the player is in no party (the solo check needs that)", Party.PartyIdOf(pid) == nil, Party.PartyIdOf(pid))
	check("Net.LiftRemote exists", RS.AsurasPath.Net:FindFirstChild("LiftRemote") ~= nil)
	check("the player is not in a boss fight or a duel", not WorldService.IsInBossFight(pid) and not Chars.IsInDuel(pid))

	local function altarSpawn(): Vector3?
		local resolver = Chars.GetHooks().RespawnPoint
		local point = resolver and resolver(pid)
		return point and point.Position
	end
	local function standing()
		local e = Chars.GetEntity(pid)
		return if e and e.Fighter.State ~= "KO" and not e.Respawning and player.Character == e.Model then e else nil
	end
	-- Knock the player out where they stand and return the fall position, the old body and the clock.
	local function knockOut()
		local e = assert(waitFor(standing, 15), "the player is not standing before the knockout")
		task.wait(1) -- let the spawn placement settle
		e = assert(standing(), "the player fell over before the knockout")
		e.Fighter.KOProtected = false
		s.Unbanked += 1 -- one Essence, so the drop is visible
		local fall = e.Root.Position
		local body = e.Model
		e.Humanoid.Health = 0
		assert(waitFor(function() local f = Chars.GetFighter(pid); return f == nil or f.State == "KO" end, 3), "no knockout")
		return fall, body, os.clock()
	end
	local function woke(body)
		-- Wait out CharacterService's spawn settle too: a fresh body can sit at a displaced point for up to ~2 s before
		-- it is restored to its spawn (seen in Studio, v283), so reading its position earlier measures the wrong place.
		return waitFor(function()
			local e = standing()
			return if e and e.Model ~= body and not Chars.IsSettling(pid) then e else nil
		end, 30)
	end
	local function liftPrompt()
		local root = Workspace:FindFirstChild("AsurasPath")
		local folder = root and root:FindFirstChild("Lifts")
		for _, d in (if folder then folder:GetDescendants() else {}) do
			if d:IsA("ProximityPrompt") and d:GetAttribute("AsuraLiftFor") == pid then return d end
		end
		return nil
	end

	-- 1. Solo, nobody near: as before.
	local fall, body, at = knockOut()
	task.wait(0.3)
	check("a solo knockout is not held", not Lift.IsDown(pid) and player:GetAttribute("AsuraDownEnds") == nil and liftPrompt() == nil)
	local e = woke(body)
	local took = os.clock() - at
	check("it wakes at the altar after PlayerDelay", e ~= nil and took >= Settings.Respawn.PlayerDelay - 0.3
		and took <= Settings.Respawn.PlayerDelay + 3, string.format("%.2f s", took))
	local home = altarSpawn()
	check("at the altar", e ~= nil and home ~= nil and (e.Root.Position - home).Magnitude <= 12,
		e and home and string.format("%.1f studs", (e.Root.Position - home).Magnitude))
	local stain = player:GetAttribute("AsuraBloodstain")
	check("the Essence dropped where the player fell", typeof(stain) == "Vector3" and (stain - fall).Magnitude <= 8,
		if typeof(stain) == "Vector3" then string.format("%.1f studs", (stain - fall).Magnitude) else stain)

	-- 2. Held down with the unseen friend; give up.
	check("the probe friend turns on", Lift.ProbeFriend(pid, true))
	fall, body, at = knockOut()
	task.wait(0.3)
	local ends = player:GetAttribute("AsuraDownEnds")
	check("with a friend near, the knockout is held down", Lift.IsDown(pid))
	check("the server timer ends 20 s on", typeof(ends) == "number" and math.abs(ends - (Chars.Now() - 0.3 + Rules.DOWN_SECONDS)) < 1,
		if typeof(ends) == "number" then string.format("%.2f", ends - Chars.Now()) else ends)
	local prompt = liftPrompt()
	check("a Lift prompt stands where the player fell", prompt ~= nil
		and prompt.HoldDuration == Rules.HOLD_SECONDS and (prompt.Parent.Position - fall).Magnitude <= 2)
	task.wait(Settings.Respawn.PlayerDelay + 1.5)
	check("the body is not respawned at PlayerDelay", Lift.IsDown(pid) and standing() == nil)
	at = os.clock()
	check("giving up is accepted", Lift.GiveUp(player))
	e = woke(body)
	took = os.clock() - at
	check("giving up wakes the player at the altar at once", e ~= nil and took <= 3 and home ~= nil
		and (e.Root.Position - home).Magnitude <= 12, string.format("%.2f s", took))
	check("the timer and the prompt are gone", player:GetAttribute("AsuraDownEnds") == nil and liftPrompt() == nil)

	-- 2b. The timer runs out.
	fall, body, at = knockOut()
	task.wait(0.3)
	check("held down again", Lift.IsDown(pid))
	e = woke(body)
	took = os.clock() - at
	check("the 20 s timer wakes the player at the altar", e ~= nil and took >= Rules.DOWN_SECONDS - 0.5
		and took <= Rules.DOWN_SECONDS + 3 and (e.Root.Position - home).Magnitude <= 12, string.format("%.2f s", took))

	-- 3. The Lift, then once per fight.
	fall, body, at = knockOut()
	task.wait(1)
	check("held down for the Lift", Lift.IsDown(pid))
	check("the probe friend's hold completes", Lift.ProbeLift(pid))
	e = woke(body)
	check("the lifted player wakes where they fell", e ~= nil and (e.Root.Position - fall).Magnitude <= 6,
		e and string.format("%.1f studs", (e.Root.Position - fall).Magnitude))
	task.wait(0.3)
	check("at half health", e ~= nil and math.abs(e.Fighter.ActiveHP - e.Fighter.MaxHP * Rules.HEALTH) < 1
		and math.abs(e.Humanoid.Health - e.Humanoid.MaxHealth * Rules.HEALTH) < 1,
		e and string.format("%.1f / %.1f", e.Fighter.ActiveHP, e.Fighter.MaxHP))
	stain = player:GetAttribute("AsuraBloodstain")
	check("the Essence stays dropped where the player fell", typeof(stain) == "Vector3" and (stain - fall).Magnitude <= 8)
	check("the Lift is spent for this fight", Lift.WasLifted(pid))
	fall, body, at = knockOut()
	task.wait(0.3)
	check("a second knockout in the same fight is not held", not Lift.IsDown(pid) and liftPrompt() == nil)
	e = woke(body)
	took = os.clock() - at
	check("it wakes at the altar after PlayerDelay", e ~= nil and took <= Settings.Respawn.PlayerDelay + 3
		and (e.Root.Position - home).Magnitude <= 12, string.format("%.2f s", took))
	check("waking at the altar ends the fight", not Lift.WasLifted(pid))
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
end)
if not ok then log("ERROR " .. tostring(err)) end
-- Always release the player.
pcall(function()
	if Lift and pid then
		Lift.ProbeFriend(pid, false)
		if Lift.IsDown(pid) and player then Lift.GiveUp(player) end
	end
end)
script:SetAttribute("Done", true)
