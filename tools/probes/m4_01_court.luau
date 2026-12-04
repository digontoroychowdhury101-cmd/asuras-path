-- Studio Play probe for expansion card M4-01 (the Twin Sentinels' court on the reserved Forest site). Not a test suite:
-- paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau require
-- gets its own module copies, and this probe must share WorldService and AIService with the running server). Read the
-- result from the script's "Log" and "Done" attributes.
-- The probe changes only the live session's boss flags (WorldService.GetSession(pid).Bosses, never the saved profile)
-- and always puts them back; the fight it starts is reset by despawning the Twins, so nothing is awarded or saved.
-- One player can check:
--   1. the court is built: floor, walls, the bronze door (solid, Court), the dressing and the route clue, and it reports
--      ready once the Forest's ground is written;
--   2. the player walks from the nearest altar, the Whispering Bamboo Shrine, to the gate, the route the objective names
--      (a walk; a teleport only if a leg stalls, and the log says so). Nearest by walking, not only by the crow: a
--      shortest-path search over the terrain (grade at most 0.35, the walled court excluded; work/m4_01/route2.luau,
--      and route3.luau for the 240 x 280 court of C-03) gives 1,258 studs from the Bamboo Shrine (938 straight); the
--      200 x 200 court's search gave 1,284 against 1,886 from the Gateway Glade and 1,980 from the Bell Terrace. The legs
--      below are route3's waypoints: north-east off the shrine's shelf, east along z -3330 past the far stair, north up
--      the court's west wall at x -2050, then east along its north face to the door. The leg near
--      (-2500, -3490) passes about 100 studs from the Fo05 pair;
--   3. without Shen's flag the Interact key at the gate is refused (CourtSealed) and nothing spawns; placed inside the
--      court with no fight, the player is put back outside the gate;
--   4. with Shen's flag the gate opens: the player stands inside, the fight is sealed and both Twins spawn at the same
--      size (each rescales from its own Allowed roster, which WorldService keeps equal through SetBossTargets).
-- Only the two-player check proves: two flagged players standing at the door go in together on one press, both Twins
-- target and scale for two; a friend without Shen's flag standing beside them stays outside and is never targeted.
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

local s, saved, AI, Chars, pid, home
local ok, err = pcall(function()
	local SSS, RS, Players, Workspace = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"),
		game:GetService("Players"), game:GetService("Workspace")
	local Services = SSS.AsurasPath.Services
	Chars = require(Services.CharacterService)
	AI = require(Services.AIService)
	local WorldService = require(Services.WorldService)
	local BossArenas = require(Services.BossArenas)
	local World = require(RS.AsurasPath.Shared.WorldDefinitions)
	local Overworld = require(RS.AsurasPath.Shared.Overworld)
	local court = Overworld.Courts.TwinSentinels
	local gate, A = court.Gate, court.Arena
	local function v(p) return Vector3.new(p.X, p.Y, p.Z) end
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
	check("the player is not in a boss fight or a duel", not WorldService.IsInBossFight(pid) and not Chars.IsInDuel(pid))
	check("the Twin Sentinels are live on the court", World.Bosses.TwinSentinels.Inactive == nil and World.CourtGates[gate.Id] == gate)
	check("the Twins are not already fighting", not AI.IsBossPresent("TwinSentinels"))

	-- 1. Built and ready.
	local ready = waitFor(function() return BossArenas.ready("TwinSentinels") end, 90)
	check("the court reports ready", ready == true, Workspace:FindFirstChild("Map_Overworld")
		and Workspace.Map_Overworld:GetAttribute("RegionReadySeconds_Forest"))
	local door = Workspace:FindFirstChild("FogGate_" .. gate.Id, true)
	check("the bronze door stands, solid, marked Court", door ~= nil and door:IsA("BasePart") and door.CanCollide and door.Transparency == 0
		and door:GetAttribute("Court") == true and (door.Position - v(gate.Placement)).Magnitude < 0.1)
	local dressing = Workspace:FindFirstChild("TwinSentinelsCourt", true)
	local standards = 0
	for _, d in (if dressing then dressing:GetChildren() else {}) do
		if d.Name == "ClueStandard" then standards += 1 end
	end
	check("the court's dressing and the route clue are built", dressing ~= nil and #dressing:GetChildren() >= #Overworld.courtDressing("TwinSentinels")
		and standards == 2)
	local floor = Workspace:FindFirstChild("TwinSentinelsFloor", true)
	check("the floor slab tops out a stud over the ground", floor ~= nil and math.abs(floor.Position.Y + floor.Size.Y / 2 - (court.Floor + 1)) < 0.05)
	local function raycastDown(x, z, top)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { Workspace.Terrain }
		top = top or court.Floor + 80
		local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(top + 100), 0), params)
		return hit and hit.Position.Y
	end
	local groundAtClue, groundAtGate = raycastDown(court.Clue.X, court.Clue.Z), raycastDown(gate.Outside.X, gate.Outside.Z)
	-- R-03: the clue stands on the shrine route's own slope west of the court, not on the court terrace, so its ground is
	-- checked against the written surface (heightAt + 2), the gate's against the court floor.
	check("the terrain is written at the clue and level at the gate", groundAtClue ~= nil and groundAtGate ~= nil
		and math.abs(groundAtClue - (Overworld.heightAt(court.Clue.X, court.Clue.Z) + 2)) <= 2.5 and math.abs(groundAtGate - court.Floor) <= 2.5,
		string.format("clue %s gate %s", tostring(groundAtClue), tostring(groundAtGate)))

	-- 2. From the nearest altar to the gate, on foot.
	local altar = World.Altars.Altar_BambooShrine
	home = CFrame.new(altar.Spawn.X, altar.Spawn.Y, altar.Spawn.Z)
	Chars.Teleport(pid, home)
	task.wait(1.5)
	local e = assert(standing(), "the player fell at the altar")
	check("the player starts at the Bamboo Shrine altar", (e.Root.Position - home.Position).Magnitude <= 12)
	local legs = { { -2600, -3600 }, { -2560, -3550 }, { -2500, -3490 }, { -2470, -3430 }, { -2430, -3370 }, { -2370, -3380 },
		{ -2310, -3430 }, { -2280, -3370 }, { -2250, -3330 }, { -2190, -3330 }, { -2130, -3330 }, { -2070, -3270 },
		{ -2050, -3210 }, { -2050, -3150 }, { -2050, -3090 }, { -2050, -3030 }, { -2030, -2980 }, { -1970, -2980 },
		{ gate.Outside.X, gate.Outside.Z }, { gate.Outside.X, gate.Placement.Z + 8 } }
	local walked, stalls, started = true, 0, os.clock()
	for _, leg in legs do
		local ground = raycastDown(leg[1], leg[2], 600) or court.Floor
		local point = Vector3.new(leg[1], ground + 3, leg[2])
		local arrived = waitFor(function()
			local now = standing()
			if not now then return nil end
			now.Humanoid:MoveTo(point) -- re-issued: a MoveTo lapses after 8 seconds
			return (Vector3.new(now.Root.Position.X, 0, now.Root.Position.Z) - Vector3.new(point.X, 0, point.Z)).Magnitude <= 5
		end, 30)
		if not arrived then
			walked, stalls = false, stalls + 1
			assert(standing(), "the player fell on the way")
			log(string.format("NOTE the walk stalled before %.0f, %.0f; teleporting on", point.X, point.Z))
			Chars.Teleport(pid, CFrame.new(point))
			task.wait(1)
		end
	end
	log(string.format("NOTE altar to gate: %d legs in %.0f s, %d stalls", #legs, os.clock() - started, stalls))
	check("the player walks from the Bamboo Shrine to the gate", walked)
	e = assert(standing(), "the player fell at the gate")
	check("the player stands at the gate, outside the court", not inArena(e.Root.Position)
		and (e.Root.Position - v(gate.Placement)).Magnitude <= 20, string.format("%.1f studs", (e.Root.Position - v(gate.Placement)).Magnitude))

	-- 3. Without Shen's flag.
	s.Bosses.GrandmasterShen, s.Bosses.TwinSentinels = nil, nil
	local interact = Chars.GetHooks().Interact
	local opened, why = interact(pid)
	check("without Shen's flag the gate is refused", not opened and why == "CourtSealed", why)
	task.wait(1)
	check("nothing spawns and the player stays outside", not AI.IsBossPresent("TwinSentinels") and not inArena(standing().Root.Position)
		and not WorldService.IsInBossFight(pid))
	Chars.Teleport(pid, CFrame.new(A.Center.X, court.Floor + 4, A.Center.Z))
	local putBack = waitFor(function()
		local now = standing()
		return now and not inArena(now.Root.Position) and (now.Root.Position - v(gate.Outside)).Magnitude <= 6
	end, 5)
	check("placed inside with no fight, the player is put back at the gate", putBack ~= nil)
	check("and no fight began", not AI.IsBossPresent("TwinSentinels") and not WorldService.IsInBossFight(pid))

	-- 4. With Shen's flag.
	s.Bosses.GrandmasterShen = true
	Chars.Teleport(pid, CFrame.new(gate.Outside.X, court.Floor + 4, gate.Placement.Z + 8))
	task.wait(1)
	opened, why = interact(pid)
	check("with Shen's flag the gate opens", opened and why == "FogTraversed", why)
	e = standing()
	check("the player stands inside, the fight sealed", e ~= nil and inArena(e.Root.Position) and WorldService.IsInBossFight(pid)
		and door and door:GetAttribute("Sealed") == true)
	local twins = waitFor(function()
		local found = {}
		for _, entity in Chars.Entities() do
			if entity.Model and entity.Model:GetAttribute("AsuraEncounter") == "TwinSentinels" and entity.Fighter.State ~= "KO" then
				table.insert(found, entity)
			end
		end
		return if #found == 2 then found else nil
	end, 15)
	check("both Twins spawn", twins ~= nil, twins and #twins)
	if twins then
		for _, t in twins do
			check(t.Model.Name .. " stands in the court on its floor", inArena(t.Root.Position)
				and math.abs(t.Root.Position.Y - court.Spawn.Y) <= 8, string.format("%.1f, %.1f, %.1f", t.Root.Position.X, t.Root.Position.Y, t.Root.Position.Z))
		end
		task.wait(4) -- past the intro handoff and a party-scale refresh
		-- AIService's party scale marks a boss sized for two or more with AsuraSizedFor (nil for one fighter).
		local a, b = twins[1].Model:GetAttribute("AsuraSizedFor"), twins[2].Model:GetAttribute("AsuraSizedFor")
		check("Zhao and the Ox are sized for the same party (one fighter)", a == b and a == nil, tostring(a) .. " vs " .. tostring(b))
	end
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
end)
if not ok then log("ERROR " .. tostring(err)) end
-- Always end the fight unrewarded, restore the flags and return the player to the altar.
pcall(function()
	if AI and AI.IsBossPresent("TwinSentinels") then AI.DespawnBoss("TwinSentinels") end
	task.wait(1.5) -- WorldService resets the court on its next tick
	if s and saved then s.Bosses.GrandmasterShen, s.Bosses.TwinSentinels = saved.Shen, saved.Twins end
	if Chars and pid and home then Chars.Teleport(pid, home) end
end)
script:SetAttribute("Done", true)
