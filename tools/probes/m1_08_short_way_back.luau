-- Studio Play probe for expansion card M1-08 ("A short way back to each new arena", acceptance 1). Not a test suite: inject it
-- as a temporary Script in ServerScriptService during a one-player Play (tools/qa/qa_inject.py), then read the script's "Log"
-- and "Done" attributes; "Stage" names the step in progress. The offline half is tools/test_short_way_back.luau.
--
-- For each new arena it stands the player at its altar's spawn, then walks the graded road to the camp with Humanoid:MoveTo,
-- holding sprint the way a player holds the key (re-asked whenever stamina is back to SprintMinimum, so stamina rules apply).
-- The clock is the sum of server Heartbeat steps while walking; the walk ends 20 studs from the arena's placement. It refuses
-- to run unless PersistenceService.IsMock, and it puts KOProtected back as it was. Studio throttles an unfocused window, so a
-- reading with an average under 25 studs/s is reported as suspect, not as a pass or a fail.
local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local function stage(s)
	script:SetAttribute("Stage", s)
	log("STAGE " .. s)
end
local function waitFor(fn, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = fn()
		if value ~= nil and value ~= false then return value end
		task.wait(0.2)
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

local held, koWas = nil, nil
local ok, err = pcall(function()
	local SSS, RS, Players, Run = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players"), game:GetService("RunService")
	local Services = SSS.AsurasPath.Services
	local Chars = require(Services.CharacterService)
	local AI = require(Services.AIService)
	local OverworldService = require(Services.OverworldService)
	local Overworld = require(RS.AsurasPath.Shared.Overworld)
	local Settings = require(RS.AsurasPath.Shared.CombatSettings)

	stage("setup")
	assert(require(Services.PersistenceService).IsMock, "refusing: the store is live, not Studio's mock")
	local p = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	local pe = assert(waitFor(function()
		if not p.Character then p:LoadCharacter() end
		local e = Chars.GetEntity(p.UserId)
		return if e and e.Root then e else nil
	end, 30), "no player entity")
	held, koWas = pe, pe.Fighter.KOProtected
	pe.Fighter.KOProtected = true

	local roads = Overworld.terrainData().Roads
	local function roadOf(key)
		for _, r in roads do if r.A .. ">" .. r.B == key then return r end end
		return nil
	end
	local function nearest(r, x, z)
		local best, bk = math.huge, 1
		for k, q in r.Points do
			local d = (q[1] - x) ^ 2 + (q[2] - z) ^ 2
			if d < best then best, bk = d, k end
		end
		return bk
	end
	local function ground(x, z) return Vector3.new(x, Overworld.heightAt(x, z) + 3, z) end

	local ROWS = {
		{ Id = "GraveRobberCaptain", Altar = "Altar_CanyonShoulder", Road = "B5_Canyon>M1_PassFoot" },
		{ Id = "DeserterQuartermaster", Altar = "Altar_CanyonShoulder", Road = "B5_Canyon>M1_PassFoot" },
		{ Id = "TollCaptain", Altar = "Altar_BasinCistern", Road = "Altar_BasinCistern>B6_DuneRuin" },
		-- The toll row is the tight one (about a second of margin), so it is walked three times.
		{ Id = "TollCaptain", Altar = "Altar_BasinCistern", Road = "Altar_BasinCistern>B6_DuneRuin" },
		{ Id = "TollCaptain", Altar = "Altar_BasinCistern", Road = "Altar_BasinCistern>B6_DuneRuin" },
	}
	check("the new altar stands in the world", workspace:FindFirstChild("IncenseAltar_Altar_CanyonShoulder", true) ~= nil)
	for _, row in ROWS do
		stage(row.Id)
		local altar, boss, r = Overworld.Altars[row.Altar], Overworld.Minibosses[row.Id], roadOf(row.Road)
		check(row.Id .. ": altar, arena and road known", altar ~= nil and boss ~= nil and r ~= nil)
		if not (altar and boss and r) then continue end
		local target = Vector3.new(boss.Placement.X, 0, boss.Placement.Z)
		-- The clock stops at first contact: the moment one of this camp's own foes (the captain's or a crew spawn) leaves Idle or
		-- Patrol for Alert, Engage or Combat, which a sighting does inside that foe's AI.SightRange (AIService: Alert first, Engage
		-- once suspicion fills). AIService.IsHunting would also count a road foe, or a camp still chasing from the last run, so
		-- the camp is sent home first. The walk also stops 10 studs from any foe, so an unseen arrival fails.
		local posts = { target }
		local camp = { [boss.Spawn] = true }
		for _, c in boss.Crew or {} do
			table.insert(posts, Vector3.new(c.Placement.X, 0, c.Placement.Z))
			camp[c.Spawn] = true
		end
		for spawnId in camp do AI.ResetMob(spawnId) end
		local function campHunting(fighting: boolean?): boolean
			for _, e in Chars.Entities() do
				local info = AI.GetAgent(e.Id)
				if info and info.SpawnId and camp[info.SpawnId] then
					local mode = AI.GetMode(e.Id)
					if (mode == "Alert" and not fighting) or mode == "Engage" or mode == "Combat" then return true end
				end
			end
			return false
		end
		local ka, kb = nearest(r, altar.Spawn.X, altar.Spawn.Z), nearest(r, target.X, target.Z)
		local path = {}
		local step = if kb >= ka then 1 else -1
		for k = ka, kb, step do table.insert(path, ground(r.Points[k][1], r.Points[k][2])) end
		table.insert(path, ground(target.X, target.Z))

		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.new(altar.Spawn.X, altar.Spawn.Y, altar.Spawn.Z))
		local region = Overworld.regionAt(altar.Placement.X, altar.Placement.Y, altar.Placement.Z)
		check(row.Id .. ": terrain written", waitFor(function()
			return OverworldService.Ready(row.Altar) and OverworldService.Ready(region or "All")
		end, 90) ~= nil)
		task.wait(1)
		pe.Root.Anchored = false

		local f, hum = pe.Fighter, pe.Humanoid
		local clock, travelled, lowStamina, i = 0, 0, f.Stamina, 1
		local last, lastMoveAt, stuckAt, stuckSince = pe.Root.Position, -math.huge, pe.Root.Position, 0
		local reason = nil
		while true do
			local dt = Run.Heartbeat:Wait()
			clock += dt
			local at = pe.Root.Position
			travelled += Vector3.new(at.X - last.X, 0, at.Z - last.Z).Magnitude
			last = at
			lowStamina = math.min(lowStamina, f.Stamina)
			if not f.Sprinting and f.State == "Idle" and f.Stamina >= Settings.Stamina.SprintMinimum then f.Sprinting = true end
			if campHunting() then break end
			local met = false
			for _, q in posts do if Vector3.new(at.X - q.X, 0, at.Z - q.Z).Magnitude <= 10 then met = true end end
			if met then reason = "reached the camp unseen"; break end
			local wp = path[i]
			if Vector3.new(at.X - wp.X, 0, at.Z - wp.Z).Magnitude < 6 and i < #path then
				i += 1
				lastMoveAt = -math.huge
			end
			if clock - lastMoveAt > 3 then
				hum:MoveTo(path[i])
				lastMoveAt = clock
			end
			if (at - stuckAt).Magnitude > 2 then stuckAt, stuckSince = at, clock end
			if clock - stuckSince > 5 then reason = "stuck at " .. tostring(at); break end
			if clock > 90 then reason = "over 90 s"; break end
		end
		hum:MoveTo(pe.Root.Position)
		f.Sprinting = false
		local speed = travelled / math.max(clock, 1e-3)
		log(string.format("%s from %s: %.1f s, %.0f studs, %.1f studs/s, lowest stamina %.0f, ended %s%s", row.Id, row.Altar, clock,
			travelled, speed, lowStamina, os.date("%H:%M:%S"), if reason then " (" .. reason .. ")" else ""))
		if speed < 25 and not reason then
			log("SUSPECT " .. row.Id .. ": average under 25 studs/s, likely an unfocused (throttled) window; rerun focused")
		else
			check(row.Id .. ": reached under 40 s", reason == nil and clock < 40, string.format("%.1f s", clock))
		end
		if not reason then
			-- The fight starts once: some foe of the camp hunts the player within 10 s of walking on toward the captain.
			local hunted, t0 = false, os.clock()
			while os.clock() - t0 < 10 do
				if campHunting(true) then hunted = true; break end
				hum:MoveTo(Vector3.new(boss.Placement.X, boss.Placement.Y, boss.Placement.Z))
				task.wait(0.5)
			end
			check(row.Id .. ": the camp's foes engage", hunted, string.format("%.1f s", os.clock() - t0))
			hum:MoveTo(pe.Root.Position)
		end
	end
end)
if held then held.Fighter.KOProtected = koWas; held.Fighter.Sprinting = false end
if not ok then failures += 1; log("ERROR " .. tostring(err)) end
log(string.format("DONE %d failure(s)", failures))
script:SetAttribute("Done", true)
