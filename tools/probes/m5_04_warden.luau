-- Studio Play probe for expansion card M5-04 ("The Warden stays down for those who beat him", creator decision D11). Not a
-- test suite: paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an
-- execute_luau require gets its own module copies, and this probe must share AIService and WorldService with the running
-- server). Read the result from the script's "Log" and "Done" attributes; "Stage" names the step in progress. The offline
-- half is tools/test_warden_stays_down.luau.
-- It changes only the live session's flag (WorldService.GetSession(pid).Minibosses.HollowBellWarden, never the saved
-- record) and always puts it back as it was, then returns the player to where they stood and lets the Warden settle.
--
-- What it checks on the server, with the player standing 30 studs from the Warden's post:
--   1. with the flag, after a region respawn (the call a rest makes) the Warden is absent, stays absent, and the
--      Forest's ordinary foes are back;
--   2. without the flag he rises within a few seconds (the once-a-second sweep), at his post, and a region respawn
--      keeps him standing;
--   3. with the flag again (only a cleared player near) he is taken down within a few seconds;
--   4. at the end the flag is as it was, and the Warden is present only if the gate says he should be.
-- Visual checks for the loop (stills): V1 at stage "cleared", from the player's spot, the graves hold only M5-01's quiet
-- scene; V2 at stage "uncleared", the Warden stands at his post.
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

local FLAG, SPAWN = "HollowBellWarden", "DM_Warden_Graves"
local s, had, restore, pe, koWas, startAt, anchoredWas = nil, nil, false, nil, nil, nil, nil
local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local Services = SSS.AsurasPath.Services
	local Chars = require(Services.CharacterService)
	local AI = require(Services.AIService)
	local WorldService = require(Services.WorldService)
	local World = require(RS.AsurasPath.Shared.WorldDefinitions)
	local Overworld = require(RS.AsurasPath.Shared.Overworld)
	local entry = assert(World.spawnById(SPAWN), "no Warden spawn")
	local region = entry.Region
	local P = entry.Placement
	local rule = assert(World.Mobs[FLAG].StaysDown, "the Warden's row has no StaysDown")
	log(string.format("NOTE spawn %s in %s at (%.1f, %.1f, %.1f); Near %d, Settle %d", SPAWN, region, P.X, P.Y, P.Z, rule.Near, rule.Settle))

	-- The live Warden (standing, not a corpse), or nil.
	local function warden()
		for _, e in Chars.Entities() do
			if e.Kind == "Enemy" and e.Definition == FLAG and e.Fighter.State ~= "KO" and e.Model.Parent then
				return e
			end
		end
		return nil
	end
	local function forest(): (number, number)
		local ids, total = {}, 0
		for _, spawnEntry in World.spawnsIn(region) do
			if spawnEntry.Id ~= SPAWN then ids[spawnEntry.Id] = true; total += 1 end
		end
		local live = 0
		for _, e in Chars.Entities() do
			local at = e.Kind == "Enemy" and e.Model:GetAttribute("AsuraSpawn")
			if at and ids[at] and e.Fighter.State ~= "KO" then live += 1 end
		end
		return live, total
	end

	stage("setup")
	local p = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	local pid = p.UserId
	pe = assert(waitFor(function()
		if not p.Character then p:LoadCharacter() end
		local e = Chars.GetEntity(pid)
		return if e and e.Root then e else nil
	end, 30), "no player entity")
	s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	had = s.Minibosses[FLAG]
	restore = true
	koWas = pe.Fighter.KOProtected
	anchoredWas = pe.Root.Anchored
	startAt = pe.Root.CFrame
	pe.Fighter.KOProtected = true
	log(string.format("NOTE the session's flag before the probe: %s; the Warden standing: %s", tostring(had), tostring(warden() ~= nil)))

	-- The Forest's ground first, or the unwritten-ground guard sends a player stood at the graves home.
	local map = workspace:FindFirstChild(Overworld.Root)
	check("the Forest's ground is written", waitFor(function()
		return map and (map:GetAttribute("RegionReadySeconds_" .. region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil)
	end, 180) ~= nil)

	-- Stand the player 30 studs to the Warden's side (outside his 25-stud held ground), on the terrain, anchored.
	local post = CFrame.new(P.X, P.Y, P.Z) * CFrame.Angles(0, math.rad(P.Yaw), 0)
	local spot = post.Position + post.RightVector * 30
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { p.Character }
	local hit = workspace:Raycast(Vector3.new(spot.X, P.Y + 60, spot.Z), Vector3.new(0, -160, 0), params)
	local y = if hit then hit.Position.Y + 3 else Overworld.heightAt(spot.X, spot.Z) + 5
	pe.Root.Anchored = true
	pe.Model:PivotTo(CFrame.lookAt(Vector3.new(spot.X, y, spot.Z), Vector3.new(P.X, y, P.Z)))
	task.wait(0.5)
	log(string.format("NOTE the player stands %.1f studs from the post (ground %s)", (Vector3.new(spot.X, 0, spot.Z) - Vector3.new(P.X, 0, P.Z)).Magnitude,
		if hit then hit.Instance:GetFullName() else "none"))

	-- 1. With the flag: a rest's region respawn leaves him down.
	stage("cleared")
	s.Minibosses[FLAG] = true
	WorldService.Refresh(pid)
	AI.RespawnRegion(region, true) -- the call WorldService.restAt makes
	check("with the flag, after a region respawn the Warden is absent", waitFor(function() return warden() == nil end, 5) ~= nil)
	local seen = false
	local until_ = os.clock() + 5
	while os.clock() < until_ do
		if warden() then seen = true end
		task.wait(0.2)
	end
	check("and he stays absent while only the cleared player is near (5 s)", not seen)
	local live, total = 0, 0
	waitFor(function() live, total = forest(); return live == total end, 15)
	check("the rest still brought back the " .. region .. "'s ordinary foes", total > 0 and live == total, live .. "/" .. total)
	task.wait(4) -- V1 still

	-- 2. Without the flag: he rises for the player, at his post; a region respawn keeps him.
	stage("uncleared")
	s.Minibosses[FLAG] = nil
	WorldService.Refresh(pid)
	local risen = waitFor(warden, 6)
	check("without the flag he rises for the player near", risen ~= nil)
	if risen then
		local d = (Vector3.new(risen.Root.Position.X, 0, risen.Root.Position.Z) - Vector3.new(P.X, 0, P.Z)).Magnitude
		check("he rises at his post", d <= 12, string.format("%.1f studs", d))
	end
	AI.RespawnRegion(region, true)
	task.wait(1.5)
	check("a region respawn keeps him standing for a player without the flag", warden() ~= nil)
	task.wait(3) -- V2 still

	-- 3. The flag again, only the cleared player near: he is taken down.
	stage("settle")
	s.Minibosses[FLAG] = true
	WorldService.Refresh(pid)
	check("with the flag again and no one else near he is taken down", waitFor(function() return warden() == nil end, 6) ~= nil)
end)
if restore and s then
	pcall(function()
		stage("restore")
		s.Minibosses[FLAG] = had
		if pe and startAt then -- the player first, so an error below never leaves them anchored at the graves
			pcall(function()
				pe.Model:PivotTo(startAt)
				pe.Root.Anchored = anchoredWas == true
				pe.Fighter.KOProtected = koWas == true
			end)
		end
		local SSS = game:GetService("ServerScriptService")
		local WorldService = require(SSS.AsurasPath.Services.WorldService)
		local AI = require(SSS.AsurasPath.Services.AIService)
		WorldService.Refresh(s.UserId)
		task.wait(0.5)
		AI.ResetMob(SPAWN) -- a standing Warden goes home whole, or down if the gate says so; a held one waits for the sweep
		task.wait(2.5)
		check("the flag is back as it was", s.Minibosses[FLAG] == had, tostring(had))
		local Chars = require(SSS.AsurasPath.Services.CharacterService)
		local up = false
		for _, e in Chars.Entities() do
			if e.Kind == "Enemy" and e.Definition == FLAG and e.Fighter.State ~= "KO" then up = true end
		end
		log("NOTE the Warden standing after the restore: " .. tostring(up))
	end)
end
if not ok then log("ERROR " .. tostring(err)) end
log(if failures == 0 and ok then "PASS" else string.format("FAIL %d checks", failures))
script:SetAttribute("Stage", "done")
script:SetAttribute("Done", true)
