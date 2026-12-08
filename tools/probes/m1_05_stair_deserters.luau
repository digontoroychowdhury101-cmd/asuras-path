-- Studio Play probe for expansion card M1-05 (stair deserters and the quartermaster, acceptance 5).
-- Not a test suite: paste this as the Source of a temporary Script in ServerScriptService during a one-player Play
-- (an execute_luau require gets its own module copies). Read the result from the script's "Log" and "Done" attributes.
--
-- Carries the O-01 fair-probe fixes (tools/probes/m1_03_grave_robbers.luau and m1_04_salt_road.luau):
--   * Before every finish, the probe opens the fight as a player does: at least one real Light strike through
--     Chars.PushIntent, verifying the foe leaves Patrol/Idle and enters Combat/Engage (logged with AI.IsHunting).
--   * The probe breaks posture when the player is Idle and the foe is open. It queues Heavy during StanceBroken
--     and checks for a knot drop or KO. It retries if the window closes or an ordinary foe survives.
--   * On any failure, the full state trace (mode, hunting, fighter state, knots, player state) is flushed to Log.
--
-- Checks: post raised and streaming atomically, ground under the four rows (terrain-only RaycastParams: hit, normal and
-- height error), cost caps (<= 250 parts, <= 4 sounds, <= 1 steady light, no Neon, no flashing), locked toll book
-- before the quartermaster falls, the quartermaster's fast string (three or more chained cuts seen), both deserters
-- KO on real strikes (100 Essence each), quartermaster rounds 1 and 2 KO on real finishes (2, 1, KO; 150 a kill; 1000
-- once; flag DeserterQuartermaster saved), toll book read sets the discovery once and pays 0 Essence.
local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local function waitFor(fn, seconds, interval)
	local deadline = os.clock() + seconds
	repeat
		local value = fn()
		if value ~= nil and value ~= false then return value end
		task.wait(interval or 0.2)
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
local releaseFoes = {}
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
		log("NOTE this profile already holds " .. Post.Flag .. "; the 1000 check expects none and the locked ledger is skipped")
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
	local function faceFoe(e)
		local g = e.Root.Position
		local look = e.Root.CFrame.LookVector
		local spot = g + Vector3.new(look.X, 0, look.Z).Unit * 2.5
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(spot, g))
	end

	local trace = {}
	local function snap(e, id, step)
		table.insert(trace, string.format("  [%s] mode %s hunting %s fighter %s knots %s HP %.1f player %s",
			step, tostring(AI.GetMode(id)), tostring(AI.IsHunting(pid)), e.Fighter.State,
			tostring(e.Model:GetAttribute("KnotsLeft")), e.Fighter.ActiveHP, pe.Fighter.State))
	end
	local function flushTrace(label)
		log("TRACE " .. label)
		for _, line in trace do log(line) end
	end
	local BLOCKED = { StanceBroken = true, DeathblowVictim = true, DeathblowAttacker = true, KO = true }
	local OPEN = { Idle = true, Recovery = true, Blocking = true, Guard = true, Walking = true }
	local CONTACT = { Hit = true, CounterHit = true, Armored = true, Block = true, KO = true }
	local function playerIdle()
		return pe.Fighter.State == "Idle"
	end
	local function engaged(id)
		local mode = AI.GetMode(id)
		return mode == "Engage" or mode == "Combat" or mode == "StanceBroken"
	end
	-- Knot captains answer a Light pressed from their neutral (queue item 18r: 0 of 48 landed), so against them the
	-- probe presses only in their Recovery. Set CAPTAIN_OPENING to "Open" to use the ordinary foes' open states.
	local CAPTAIN_OPENING = "Recovery"
	local function foeOpen(e)
		if CAPTAIN_OPENING == "Recovery" and e.Model:GetAttribute("KnotsLeft") ~= nil then
			return e.Fighter.State == "Recovery"
		end
		return OPEN[e.Fighter.State] == true
	end
	local function openFight(e, id, label)
		for strike = 1, 4 do
			-- Strike in the foe's open frames: in its Startup or Active its swing lands first and the Light never connects.
			if not waitFor(function()
				return playerIdle() and (foeOpen(e) or e.Fighter.State == "KO")
			end, 8, 0) then
				snap(e, id, label .. " player and foe never open for a Light")
				return false
			end
			faceFoe(e)
			local function who(x) return x == pid and "P" or (x == id and "F" or tostring(x)) end
			local t0 = os.clock()
			local seen = {}
			local contact = false
			local disconnect = Chars.Subscribe(function(event)
				if event.Source == pid and event.Target == id and CONTACT[event.Kind] then
					contact = true
				end
				if ((event.Source == id and event.Target == pid) or (event.Source == pid and event.Target == id)) and #seen < 8 then
					table.insert(seen, string.format("%s>%s %s@+%.2f", who(event.Source), who(event.Target), event.Kind, os.clock() - t0))
				end
			end)
			local d0 = (e.Root.Position - pe.Root.Position).Magnitude
			local foeAtPush = e.Fighter.State
			local pushed = Chars.PushIntent(pid, "Light")
			local lastFoe = foeAtPush
			local opened = pushed and waitFor(function()
				-- The foe's state changes show an answer that raises no event (a wind-up or a dodge).
				if e.Fighter.State ~= lastFoe and #seen < 12 then
					lastFoe = e.Fighter.State
					table.insert(seen, string.format("F:%s@+%.2f", lastFoe, os.clock() - t0))
				end
				return contact and (engaged(id) or e.Fighter.State == "KO")
			end, 2, 0)
			disconnect()
			snap(e, id, string.format("%s strike %d (queued=%s, contact=%s, reach %.1f to %.1f studs, foe at push %s, events [%s])", label, strike, tostring(pushed),
				tostring(contact), d0, (e.Root.Position - pe.Root.Position).Magnitude, foeAtPush, table.concat(seen, " ")))
			if opened then return true end
		end
		return false
	end

	-- O-01: a real Light opens the fight. Reposition, break and queue Heavy without yielding across a readiness check.
	local function finish(e, id, label)
		local reason
		for attempt = 1, 3 do
			local step = string.format("%s attempt %d/3", label, attempt)
			log(step)
			snap(e, id, step)
			local before = e.Model:GetAttribute("KnotsLeft")
			if not openFight(e, id, step) then
				reason = "no Light contact with the foe in combat"
				continue
			end
			if e.Fighter.State == "KO" then return "Fall", nil, "Light" end
			if before ~= nil and e.Model:GetAttribute("KnotsLeft") == before - 1 then
				log("NOTE " .. step .. ": the opening Light took one knot")
				return "Rise", nil, "Opener"
			end
			local ready = waitFor(function()
				return playerIdle() and engaged(id) and (OPEN[e.Fighter.State] or e.Fighter.State == "StanceBroken")
			end, 8, 0)
			snap(e, id, step .. " ready")
			if not ready then
				reason = "player and foe never became ready together"
				continue
			end
			faceFoe(e)
			if before == nil and e.Fighter.ActiveHP > e.Fighter.MaxHP * 0.5 then
				-- Ordinary foes have no knots and survive a full-health deathblow (60% of max). Wear them to half
				-- health first, as a real fight would (Combat Systems, 8 Dec).
				e.Fighter.ActiveHP = e.Fighter.MaxHP * 0.5
				log("NOTE " .. step .. ": worn to half health before the break")
			end
			if e.Fighter.State ~= "StanceBroken" then
				Combat.addPosture(e.Fighter, Combat.maxPosture(e.Fighter) + 1, Chars.Now(), nil, pid)
			end
			snap(e, id, step .. " broken")
			if e.Fighter.State ~= "StanceBroken" then
				reason = "posture break did not land"
				continue
			end

			local deathblow = false
			local disconnect = Chars.Subscribe(function(event)
				if event.Source == pid and event.Target == id and event.Kind == "Deathblow" then
					deathblow = true
				end
			end)
			local queued = waitFor(function()
				if e.Fighter.State ~= "StanceBroken" then return "Closed" end
				if playerIdle() then
					faceFoe(e)
					if Chars.PushIntent(pid, "Heavy") then return "Queued" end
				end
				return nil
			end, 4, 0)
			snap(e, id, step .. " Heavy " .. tostring(queued))
			if queued ~= "Queued" then
				disconnect()
				reason = "stance window closed or player could not queue Heavy"
				continue
			end

			local outcome = waitFor(function()
				local state = e.Fighter.State
				if not deathblow then
					return if state ~= "StanceBroken" then "Missed" else nil
				end
				if state == "KO" then return "Fall" end
				if before ~= nil and e.Model:GetAttribute("KnotsLeft") == before - 1 then
					return if before == 1 then "Fall" else "Rise"
				end
				-- Ordinary foes have no knot roster. A 60%-HP deathblow can leave them standing.
				return if state ~= "DeathblowVictim" then "Survived" else nil
			end, 6, 0)
			disconnect()
			snap(e, id, step .. " after the Heavy (" .. tostring(outcome) .. ")")
			if outcome == "Rise" or outcome == "Fall" then return outcome, nil, "Deathblow" end
			reason = if outcome == "Survived" then "foe survived the deathblow" else "Heavy did not finish the broken foe"
		end
		return nil, reason
	end

	-- Reset queued attacks, then park inactive foes above sight and melee range until their turn.
	local function holdFoe(spawnId)
		local id = AI.SpawnMob(spawnId)
		local e = id and Chars.GetEntity(id)
		if e and e.Fighter.State ~= "KO" then
			AI.ResetMob(spawnId)
			local anchored = e.Root.Anchored
			releaseFoes[spawnId] = function()
				if Chars.GetEntity(id) == e and e.Root.Parent then
					AI.ResetMob(spawnId)
					e.Root.Anchored = anchored
				end
			end
			e.Root.Anchored = true
			Chars.Teleport(id, e.Model:GetPivot() + Vector3.new(0, 160, 0))
		end
	end
	local function releaseFoe(spawnId)
		local release = releaseFoes[spawnId]
		if release then
			release()
			releaseFoes[spawnId] = nil
		end
	end

	local captainId = assert(spawnFresh(site.Spawn), "no quartermaster to check during the crew fights")
	local sightRange = World.Mobs[Post.Captain].AI.SightRange
	-- Split the deserters outward from their own homes. Leave the quartermaster live for the sight check.
	local captainHome = Vector3.new(site.Placement.X, site.Placement.Y, site.Placement.Z)
	for _, crew in site.Crew do holdFoe(crew.Spawn) end
	for _, crew in site.Crew do
		releaseFoe(crew.Spawn)
		local id = spawnFresh(crew.Spawn)
		local e = id and Chars.GetEntity(id)
		check(crew.Spawn .. " stands on the shoulder", e ~= nil)
		if e then
			local home = Vector3.new(crew.Placement.X, crew.Placement.Y, crew.Placement.Z)
			local delta = home - captainHome
			local away = Vector3.new(delta.X, 0, delta.Z).Unit
			local fight = captainHome + away * (sightRange + 12)
			local fightSpot = Vector3.new(fight.X, Overworld.heightAt(fight.X, fight.Z) + Post.FloorLift + 3, fight.Z)
			check(crew.Spawn .. " stages inside its home leash",
				(fightSpot - home).Magnitude < World.Mobs[crew.Mob].AI.LeashRange - 8, (fightSpot - home).Magnitude)
			Chars.Teleport(id, CFrame.lookAt(fightSpot, fightSpot + away))
			faceFoe(e)
			AI.ResetMob(site.Spawn)
			local nearest, farthestFromHome, joined = math.huge, 0, false
			disconnectStep = Chars.OnStep(function()
				if e.Root.Parent and e.Fighter.State ~= "KO" then
					farthestFromHome = math.max(farthestFromHome, (e.Root.Position - home).Magnitude)
				end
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
			local result, why, method = finish(e, id, crew.Spawn)
			if result and method ~= "Deathblow" then why = (if why then why .. " / " else "") .. "fell by " .. tostring(method) .. ", not a deathblow" end
			local fell = result == "Fall" and method == "Deathblow" and waitFor(function() return e.Fighter.State == "KO" end, 8) ~= nil
			task.wait(1)
			check(crew.Spawn .. " falls on a real finish and pays 100 Essence", fell and total() - before == 100, -- P-02: MountainAscent pays x2.5
				string.format("state=%s gained=%d%s", tostring(e.Fighter.State), total() - before, if why then " / " .. why else ""))
			disconnectStep()
			disconnectStep = nil
			check(crew.Spawn .. " stays inside its home leash", farthestFromHome > 0
				and farthestFromHome <= World.Mobs[crew.Mob].AI.LeashRange, string.format("%.1f studs", farthestFromHome))
			check(crew.Spawn .. " is fought beyond the quartermaster's sight without drawing him in",
				nearest < math.huge and nearest > sightRange and not joined, string.format("%.1f studs, joined=%s", nearest, tostring(joined)))
			if failures > failedBefore then flushTrace(crew.Spawn) end
			if not fell then holdFoe(crew.Spawn) end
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

	-- The quartermaster: two knots, 150 a kill, 1000 once, flag DeserterQuartermaster saved.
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
			faceFoe(e)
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
			local result, method
			result, why, method = finish(e, id, string.format("quartermaster %d finish %d", round, step))
			if result and method ~= "Deathblow" then -- a knot or fall must come from a deathblow, not the opening Light
				table.insert(sequence, "by " .. tostring(method))
				break
			end
			table.insert(sequence, if result == "Fall" then "KO" else tostring(e.Model:GetAttribute("KnotsLeft")))
			if not result then break end
			if result == "Fall" then fell = true break end
			waitFor(function() return not BLOCKED[e.Fighter.State] end, 8)
		end
		local fellInTime = fell and waitFor(function() return e.Fighter.State == "KO" end, 8) ~= nil
		local seq = table.concat(sequence, ",")
		check("quartermaster " .. round .. " goes through its knots to a fall", fellInTime and seq == "2,1,KO", seq .. (if why then " / " .. why else ""))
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
for _, release in releaseFoes do pcall(release) end
if held then
	pcall(function()
		held.Root.Anchored = false
		held.Fighter.KOProtected = false
	end)
end
if not ok then log("ERROR " .. tostring(err)) end
script:SetAttribute("Done", true)
