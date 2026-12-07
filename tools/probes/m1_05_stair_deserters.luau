-- Studio Play probe for expansion card M1-05 (stair deserters and the quartermaster, acceptance 5).
-- Not a test suite: paste this as the Source of a temporary Script in ServerScriptService during a one-player Play
-- (an execute_luau require gets its own module copies). Read the result from the script's "Log" and "Done" attributes.
--
-- Carries the O-01 fair-probe fixes (tools/probes/m1_03_grave_robbers.luau and m1_04_salt_road.luau):
--   * Before every finish, the probe opens the fight as a player does: at least one real Light strike through
--     Chars.PushIntent, verifying the foe leaves Patrol/Idle and enters Combat/Engage (logged with AI.IsHunting).
--   * The probe waits, with a timeout, until the player is Idle and the foe is open (Idle/Recovery/Blocking/
--     Guard/Walking, not mid-swing or StanceBroken/DeathblowVictim/DeathblowAttacker), breaks its posture, checks
--     StanceBroken, then pushes Heavy only while the player can act and checks that the knot count dropped.
--   * On any failure, the full state trace (mode, hunting, fighter state, knots, player state) is flushed to Log.
--
-- Checks: post raised and streaming atomically, ground under the four rows (terrain-only RaycastParams: hit, normal and
-- height error), cost caps (<= 250 parts, <= 4 sounds, <= 1 steady light, no Neon, no flashing), locked toll book
-- before the quartermaster falls, the quartermaster's fast string (three or more chained cuts seen), both deserters
-- KO on real strikes (40 Essence each), quartermaster rounds 1 and 2 KO on real finishes (2, 1, KO; 60 a kill; 400
-- once; flag DeserterQuartermaster saved), toll book read sets the discovery once and pays 0 Essence.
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

local held -- the probe's player entity, released after the run even if it errors
local disconnectStep, disconnectEvent
local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local Services = SSS.AsurasPath.Services
	local AI = require(Services.AIService)
	local Chars = require(Services.CharacterService)
	local WorldService = require(Services.WorldService)
	local PostService = require(Services.StairDeserterPostService)
	local Post = require(RS.AsurasPath.Shared.StairDeserterPost)
	local Settings = require(RS.AsurasPath.Shared.CombatSettings)
	local World = require(RS.AsurasPath.Shared.WorldDefinitions)
	local Overworld = require(RS.AsurasPath.Shared.Overworld)
	local Combat = require(RS:FindFirstChild("CombatRules", true) :: ModuleScript)

	local p = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	local pid = p.UserId
	local pe
	pe = assert(waitFor(function()
		if not p.Character then p:LoadCharacter() end
		local e = Chars.GetEntity(pid)
		return if e and e.Root then e else nil
	end, 30), "no player entity")
	held = pe
	local s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")

	-- Approach from the south, up the Pass Foot shoulder (local -Z of the post frame, facing the toll box).
	local site = Overworld.Minibosses.DeserterQuartermaster
	local rx, rz = Post.toWorld(0, -30)
	local ground = Overworld.heightAt(rx, rz) + Post.FloorLift
	pe.Model:PivotTo(CFrame.lookAt(Vector3.new(rx, ground + 4, rz), Vector3.new(Post.Frame.X, ground + 4, Post.Frame.Z)))
	pe.Fighter.KOProtected = true

	local post = waitFor(function() return PostService.Model() end, 60)
	check("the post is raised near the Ashen Stair", post ~= nil)
	if post then
		local parts, sounds, lights = 0, 0, 0
		local neon, particles = false, false
		for _, d in post:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				if d.Material == Enum.Material.Neon then neon = true end
			elseif d:IsA("Sound") then
				sounds += 1
			elseif d:IsA("Light") then
				lights += 1
			elseif d:IsA("ParticleEmitter") then
				particles = true
			end
		end
		check("the post is within part and sound budget", parts <= Post.MaxParts and sounds <= Post.MaxSounds,
			string.format("%d parts, %d sounds", parts, sounds))
		check("the post has at most one steady light and nothing flashing", lights <= 1 and not neon and not particles,
			string.format("%d lights, neon=%s, particles=%s", lights, tostring(neon), tostring(particles)))
		check("the post streams as one Atomic model", post.ModelStreamingMode == Enum.ModelStreamingMode.Atomic and post.Parent ~= nil)
		local note = post:FindFirstChild(Post.LedgerPart)
		check("the toll ledger carries its prompt", note ~= nil and note:FindFirstChildOfClass("ProximityPrompt") ~= nil)
	end

	-- Ground under the four rows: a downward terrain-only ray from 40 studs above each authored point.
	do
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { terrain }
		params.IgnoreWater = true
		local boxX, boxZ = Post.toWorld(Post.Box.At[1], Post.Box.At[2])
		local spots = { { "toll box", boxX, Overworld.heightAt(boxX, boxZ), boxZ } }
		table.insert(spots, { site.Spawn, site.Placement.X, site.Placement.Y, site.Placement.Z })
		for _, crew in site.Crew do table.insert(spots, { crew.Spawn, crew.Placement.X, crew.Placement.Y, crew.Placement.Z }) end
		for _, spot in spots do
			local hit = workspace:Raycast(Vector3.new(spot[2], spot[3] + 40, spot[4]), Vector3.new(0, -80, 0), params)
			log(string.format("NOTE ground %s: hit %s normal %s", spot[1], tostring(hit and hit.Position), tostring(hit and hit.Normal)))
			check(spot[1] .. " stands on terrain (normal Y >= " .. Post.MinNormalY .. ", height within 4 studs)",
				hit ~= nil and hit.Normal.Y >= Post.MinNormalY and math.abs(hit.Position.Y - spot[3]) <= 4,
				hit and string.format("y %.2f normal %.3f", hit.Position.Y, hit.Normal.Y))
		end
	end

	-- The toll ledger through the prompt's own path (StairDeserterPostService.Read): step up to the toll box first.
	local function readAtNote()
		local note = post and post:FindFirstChild(Post.LedgerPart)
		if not note then return "NoPage" end
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(note.Position + Vector3.new(3, 2.5, 0), note.Position))
		task.wait(0.3)
		return PostService.Read(p)
	end
	local playerGui = p:FindFirstChildOfClass("PlayerGui")
	local already = s.Minibosses[Post.Flag] == true
	local knewNote = s.Discoveries[Post.Discovery] == true
	if knewNote then
		log("NOTE this profile has already read the toll ledger; readings expect Known, not a first find")
	end
	if already then
		log("NOTE this profile already holds " .. Post.Flag .. "; the 400 check expects none and the locked ledger is skipped")
	else
		check("before the quartermaster falls the toll ledger is locked", readAtNote() == "Locked"
			and (playerGui == nil or playerGui:FindFirstChild(Post.Discovery) == nil))
	end

	local function total()
		return (p:GetAttribute("AsuraEssence") or 0) + (p:GetAttribute("AsuraUnbanked") or 0)
	end
	local function spawnFresh(spawnId)
		return waitFor(function()
			local id = AI.SpawnMob(spawnId)
			local e = id and Chars.GetEntity(id)
			if e and e.Fighter.State ~= "KO" then
				AI.ResetMob(spawnId)
				return id
			end
			return nil
		end, 30)
	end
	local function stand(e)
		local g = e.Root.Position
		local spot = g + e.Root.CFrame.LookVector * 2.5
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(spot, Vector3.new(g.X, spot.Y, g.Z)))
		task.wait(0.3)
	end

	-- O-01 fair-probe deathblow helper: opens with a real Light through Chars.PushIntent, waits until player is Idle
	-- and foe is open (not mid-swing), breaks posture, verifies StanceBroken, pushes Heavy while player can act,
	-- and confirms knot drop or KO.
	local trace = {}
	local function snap(e, id, step)
		local line = string.format("  [%s] mode %s hunting %s fighter %s knots %s player %s", step, tostring(AI.GetMode(id)),
			tostring(AI.IsHunting(pid)), tostring(e.Fighter.State), tostring(e.Model:GetAttribute("KnotsLeft")),
			tostring(pe.Fighter.State))
		table.insert(trace, line)
		return line
	end
	local function flushTrace(label)
		log("TRACE " .. label)
		for _, line in trace do log(line) end
	end
	local BLOCKED = { StanceBroken = true, DeathblowVictim = true, DeathblowAttacker = true, KO = true }
	local OPEN = { Idle = true, Recovery = true, Blocking = true, Guard = true, Walking = true }
	local function playerIdle()
		return pe.Fighter.State == "Idle"
	end
	local function openFight(e, id, label)
		for attempt = 1, 4 do
			waitFor(playerIdle, 4)
			stand(e)
			Chars.PushIntent(pid, "Light")
			local mode = waitFor(function()
				local m = AI.GetMode(id)
				return if m ~= nil and m ~= "Patrol" and m ~= "Idle" then m else nil
			end, 2)
			snap(e, id, label .. " strike " .. attempt)
			if mode then return mode end
		end
		return nil
	end
	local function finish(e, id, label)
		local knotsBefore = e.Model:GetAttribute("KnotsLeft")
		local mode = openFight(e, id, label)
		if knotsBefore ~= nil and (e.Model:GetAttribute("KnotsLeft") or knotsBefore) < knotsBefore then
			log(string.format("NOTE %s: the opening Light was the quiet opener (%s to %s)", label, tostring(knotsBefore),
				tostring(e.Model:GetAttribute("KnotsLeft"))))
		end
		log(string.format("%s before the finish: mode %s hunting %s", label, tostring(mode or AI.GetMode(id)), tostring(AI.IsHunting(pid))))
		if not mode then return nil, "never left Patrol or Idle" end
		if e.Fighter.State == "KO" then return "Fall" end
		local before = e.Model:GetAttribute("KnotsLeft")
		if before ~= nil and before <= 0 then return "Fall" end
		local ready = waitFor(function() return playerIdle() and OPEN[e.Fighter.State] == true end, 8)
			or (e.Fighter.State == "StanceBroken" and playerIdle())
		snap(e, id, label .. " ready")
		if not ready then return nil, "foe never became breakable: " .. tostring(e.Fighter.State) end
		stand(e)
		if e.Fighter.State ~= "StanceBroken" then
			Combat.addPosture(e.Fighter, Combat.maxPosture(e.Fighter) + 1, Chars.Now(), nil, pid)
		end
		snap(e, id, label .. " broken")
		if e.Fighter.State ~= "StanceBroken" then return nil, "posture break did not land: " .. tostring(e.Fighter.State) end
		local deadline, pushedAt = os.clock() + 6, 0
		local function done()
			return e.Fighter.State == "KO" or (before ~= nil and (e.Model:GetAttribute("KnotsLeft") or before) < before)
		end
		repeat
			if e.Fighter.State == "StanceBroken" and playerIdle() and os.clock() - pushedAt > 1.5 then
				stand(e)
				Chars.PushIntent(pid, "Heavy")
				pushedAt = os.clock()
			end
			task.wait(0.1)
		until done() or os.clock() >= deadline
		snap(e, id, label .. " after the Heavy")
		if not done() then return nil, "the Heavy did not take a knot: " .. tostring(e.Fighter.State) end
		return if e.Fighter.State == "KO" or (e.Model:GetAttribute("KnotsLeft") or 1) <= 0 then "Fall" else "Rise"
	end

	local captainId = assert(spawnFresh(site.Spawn), "no quartermaster to check during the crew fights")
	local sightRange = World.Mobs[Post.Captain].AI.SightRange
	-- Stage each deserter on the west shoulder, inside its leash and beyond the quartermaster's sight.
	local fightX, fightZ = Post.toWorld(-29, 16)
	local fightSpot = Vector3.new(fightX, Overworld.heightAt(fightX, fightZ) + Post.FloorLift + 3, fightZ)
	local away = Vector3.new(fightX - site.Placement.X, 0, fightZ - site.Placement.Z).Unit
	for _, crew in site.Crew do
		local id = spawnFresh(crew.Spawn)
		local e = id and Chars.GetEntity(id)
		check(crew.Spawn .. " stands on the shoulder", e ~= nil)
		if e then
			Chars.Teleport(id, CFrame.lookAt(fightSpot, fightSpot + away))
			stand(e)
			AI.ResetMob(site.Spawn)
			local nearest, joined = math.huge, false
			disconnectStep = Chars.OnStep(function()
				local captainEntity = Chars.GetEntity(captainId)
				if not captainEntity then return end
				local delta = pe.Root.Position - captainEntity.Root.Position
				nearest = math.min(nearest, Vector3.new(delta.X, 0, delta.Z).Magnitude)
				local mode = AI.GetMode(captainId)
				joined = joined or mode == "Engage" or mode == "Combat"
			end)
			local before = total()
			trace = {}
			local failedBefore = failures
			snap(e, id, "spawned")
			local result, why = finish(e, id, crew.Spawn)
			local fell = result == "Fall" and waitFor(function() return e.Fighter.State == "KO" end, 8) ~= nil
			task.wait(1)
			check(crew.Spawn .. " falls on a real finish and pays 100 Essence", fell and total() - before == 100, -- P-02: MountainAscent pays x2.5
				string.format("state=%s gained=%d%s", tostring(e.Fighter.State), total() - before, if why then " / " .. why else ""))
			disconnectStep()
			disconnectStep = nil
			check(crew.Spawn .. " is fought beyond the quartermaster's sight without drawing him in",
				nearest < math.huge and nearest > sightRange and not joined, string.format("%.1f studs, joined=%s", nearest, tostring(joined)))
			if failures > failedBefore then flushTrace(crew.Spawn) end
		end
	end

	local function deflectOpener(e, id)
		pe.Root.Anchored = false
		pe.Fighter.KOProtected = false
		local g = e.Root.Position
		local look = e.Root.CFrame.LookVector
		local spot = g + Vector3.new(look.X, 0, look.Z).Unit * 5.5
		spot = Vector3.new(spot.X, Overworld.heightAt(spot.X, spot.Z) + Post.FloorLift + 3, spot.Z)
		Chars.Teleport(pid, CFrame.lookAt(spot, Vector3.new(g.X, spot.Y, g.Z)))

		local pressed, spark = false, false
		disconnectEvent = Chars.Subscribe(function(event)
			if pressed and event.Kind == "DeflectSpark" and event.Source == pid and event.Target == id then
				spark = true
			end
		end)
		disconnectStep = Chars.OnStep(function(now)
			local f = e.Fighter
			local move = f.Move
			if pressed or not playerIdle() or f.State ~= "Startup" or not move or move.ComboIndex ~= 1 then return end
			local impact = f.MoveStart + move.Timing.StartupSeconds
			if now >= impact - Settings.Posture.DeflectWindow * 0.6 and now < impact then
				pressed = Chars.PushIntent(pid, "Deflect")
			end
		end)
		waitFor(function() return spark end, 12)
		disconnectStep()
		disconnectEvent()
		disconnectStep, disconnectEvent = nil, nil
		check("pre-pressing deflect before cut 1 produces a deflect outcome on the quartermaster", spark,
			string.format("pressed=%s foe=%s player=%s", tostring(pressed), e.Fighter.State, pe.Fighter.State))
	end

	-- The quartermaster: two knots, 60 a kill, 400 once, flag DeserterQuartermaster saved.
	local reward = 1000 -- P-02: MountainAscent pays x2.5
	for round = 1, 2 do
		local id = spawnFresh(site.Spawn)
		local e = id and Chars.GetEntity(id)
		check("quartermaster " .. round .. " stands beside the toll box", e ~= nil)
		if not e then break end
		check("quartermaster " .. round .. " has two knots", e.Model:GetAttribute("KnotsLeft") == 2, e.Model:GetAttribute("KnotsLeft"))
		local before = total()
		trace = {}
		local failedBefore = failures
		snap(e, id, "spawned")
		if round == 1 then
			deflectOpener(e, id)
			pe.Fighter.KOProtected = true
			-- The lesson: stand in front of the quartermaster unarmed of intent and watch it chain its cuts. The player is
			-- KOProtected, so the string runs; three links in a row mean a real fast string (a deflect would break it).
			stand(e)
			local deepest = 0
			local deadline = os.clock() + 25
			repeat
				local move = e.Fighter.Move
				if move and move.ComboIndex and move.ComboIndex > deepest then deepest = move.ComboIndex end
				task.wait(0.05)
			until deepest >= 3 or os.clock() >= deadline
			check("the quartermaster chains three or more cuts in one string", deepest >= 3, deepest)
			waitFor(function() return pe.Fighter.State == "Idle" end, 6)
		end
		local sequence = { tostring(e.Model:GetAttribute("KnotsLeft")) }
		local fell, why = false, nil
		for step = 1, 3 do
			local result
			result, why = finish(e, id, string.format("quartermaster %d finish %d", round, step))
			table.insert(sequence, if result == "Fall" then "KO" else tostring(e.Model:GetAttribute("KnotsLeft")))
			if not result then break end
			if result == "Fall" then fell = true break end
			waitFor(function() return not BLOCKED[e.Fighter.State] end, 8)
		end
		local fellInTime = fell and waitFor(function() return e.Fighter.State == "KO" end, 8) ~= nil
		local seq = table.concat(sequence, ",")
		local descending = true
		for i = 2, #sequence do
			local a, b = tonumber(sequence[i - 1]), tonumber(sequence[i])
			if sequence[i] ~= "KO" and (a == nil or b == nil or b >= a) then descending = false end
		end
		check("quartermaster " .. round .. " goes through its knots to a fall", fellInTime and descending, seq .. (if why then " / " .. why else ""))
		log("NOTE quartermaster " .. round .. " knots after each finish: " .. seq)
		check("quartermaster " .. round .. " falls", e.Fighter.State == "KO", e.Fighter.State)
		if failures > failedBefore then flushTrace("quartermaster " .. round) end
		task.wait(3) -- the reward commits through the save queue
		local gained = total() - before
		local expected = 150 + (if round == 1 and not already then reward else 0)
		check(string.format("quartermaster %d pays %d", round, expected), gained == expected, gained)
		check("quartermaster " .. round .. ": the DeserterQuartermaster flag is held", s.Minibosses[Post.Flag] == true)
		if round == 1 then
			local essence = total()
			local read = readAtNote()
			check("after the quartermaster falls the toll ledger reads", read == (if knewNote then "Known" else "Read"), read)
			local gui = playerGui and playerGui:FindFirstChild(Post.Discovery)
			check("the toll book opens in the reader's PlayerGui", gui ~= nil and gui:IsA("BillboardGui"))
			task.wait(2)
			local listed = select(2, string.gsub("," .. (p:GetAttribute("AsuraDiscoveries") or "") .. ",", "," .. Post.Discovery .. ",", ""))
			check(if knewNote then "the discovery is still held once" else "reading the toll ledger sets the discovery once",
				s.Discoveries[Post.Discovery] == true and listed == 1, listed)
			check("reading the toll ledger pays nothing", total() == essence, total() - essence)
			check("a second reading is known, not a second find", readAtNote() == "Known" and select(2, string.gsub(
				"," .. (p:GetAttribute("AsuraDiscoveries") or "") .. ",", "," .. Post.Discovery .. ",", "")) == 1)
		end
	end
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
end)
if disconnectStep then disconnectStep() end
if disconnectEvent then disconnectEvent() end
if held then
	pcall(function()
		held.Root.Anchored = false
		held.Fighter.KOProtected = false
	end)
end
if not ok then log("ERROR " .. tostring(err)) end
script:SetAttribute("Done", true)
