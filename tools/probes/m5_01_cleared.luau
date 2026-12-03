-- Studio Play probe for expansion card M5-01 ("Cleared ground at the Warden's graves"). Not a test suite: paste this as
-- the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau require gets its own
-- module copies, and this probe must share WorldService with the running server). Read the result from the script's
-- "Log" and "Done" attributes; "Stage" names the step in progress. The offline half is tools/test_cleared_ground.luau.
-- It changes only the live session's flag (WorldService.GetSession(pid).Minibosses.HollowBellWarden, never the saved
-- record) and always puts it back as it was.
--
-- What it checks on the server:
--   1. without the flag in the session, the player's AsuraGuardsCleared attribute does not name it;
--   2. with the flag, the attribute names it (the client's gate);
--   3. the Forest's ground is written, and the terrain under each group's centre is within 1.2 studs of the group's floor;
--   4. nothing of the scene exists on the server (it is the client's alone), and no scene part stands within the fight;
--   5. with the flag taken out again the attribute drops it; at the end the flag and the attribute are as they were.
-- The scene itself is client-side. While Stage reads "shown", the client output should hold the line
--   [ClearedGround] shown HollowBellWarden
-- and this client snippet (execute_luau in the Play client) should print "parts 43 lights 1 smoke 1 solid 0 query 0":
--   local m = workspace:FindFirstChild("ClearedGround") and workspace.ClearedGround:FindFirstChild("WardenGraves")
--   local p, l, s, solid, query = 0, 0, 0, 0, 0
--   for _, d in (m and m:GetDescendants() or {}) do
--     if d:IsA("BasePart") then p += 1; if d.CanCollide then solid += 1 end; if d.CanQuery then query += 1 end
--     elseif d:IsA("PointLight") then l += 1 elseif d:IsA("Smoke") then s += 1 end
--   end
--   print(string.format("parts %d lights %d smoke %d solid %d query %d", p, l, s, solid, query))
-- While Stage reads "hidden", the same snippet should print "parts 0 ...".
-- Visual checks for the loop (stills): V1 from the probe's standing spot, the censer, the kneeling monk and the porter
-- sit on the ground (no float, nothing buried past the knees) at the grave field's edge; V2 the ember's light is steady
-- over 10 s and nothing moves; V3 from the Warden's spawn, the scene sits outside the graves and the fence posts.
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

local FLAG = "HollowBellWarden"
local held, s, had, restore, koWas = nil, nil, nil, false, nil
local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local Services = SSS.AsurasPath.Services
	local Chars = require(Services.CharacterService)
	local WorldService = require(Services.WorldService)
	local Kit = require(RS.AsurasPath.Shared.ClearedGround)
	local Overworld = require(RS.AsurasPath.Shared.Overworld)
	local scene = assert(Kit.byId("WardenGraves"), "no WardenGraves scene")

	stage("setup")
	local p = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	local pid = p.UserId
	local pe = assert(waitFor(function()
		if not p.Character then p:LoadCharacter() end
		local e = Chars.GetEntity(pid)
		return if e and e.Root then e else nil
	end, 30), "no player entity")
	s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	held = pe
	koWas = pe.Fighter.KOProtected
	pe.Fighter.KOProtected = true
	had = s.Minibosses[FLAG]
	restore = true
	log(string.format("NOTE the session's flag before the probe: %s", tostring(had)))
	local function attr()
		return p:GetAttribute(Kit.Attribute)
	end
	local function named()
		return Kit.parseCleared(attr())[FLAG] == true
	end

	-- 1. Without the flag.
	s.Minibosses[FLAG] = nil
	WorldService.Refresh(pid)
	task.wait(0.3)
	check("without the flag the attribute does not name it", type(attr()) == "string" and not named(), attr())
	check("so the client's gate stays shut", not Kit.shown(scene, Kit.parseCleared(attr())))

	-- 2. With the flag.
	s.Minibosses[FLAG] = true
	WorldService.Refresh(pid)
	task.wait(0.3)
	check("with the flag the attribute names it", named(), attr())
	check("so the client's gate opens", Kit.shown(scene, Kit.parseCleared(attr())))

	-- Stand the player 14 studs beyond the scene, away from the fight, facing it.
	local guard = Overworld.Minibosses[scene.Guard].Placement
	local ux, uz = scene.Site.X - guard.X, scene.Site.Z - guard.Z
	local l = math.sqrt(ux * ux + uz * uz)
	local floor = scene.Groups[1].Floor
	local from = Vector3.new(scene.Site.X + ux / l * 14, floor + 3, scene.Site.Z + uz / l * 14)
	pe.Root.Anchored = true
	pe.Model:PivotTo(CFrame.lookAt(from, Vector3.new(scene.Site.X, from.Y, scene.Site.Z)))

	-- 3. The ground.
	local map = workspace:FindFirstChild(Kit.MapRoot)
	check("the Forest's ground is written", waitFor(function()
		return map and (map:GetAttribute("RegionReadySeconds_" .. scene.Region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil)
	end, 120) ~= nil)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { p.Character }
	for _, group in scene.Groups do
		local x, z = Kit.groupAt(scene, group)
		local hit = waitFor(function() return workspace:Raycast(Vector3.new(x, group.Floor + 8, z), Vector3.new(0, -20, 0), params) end, 20)
		local gap = if hit then group.Floor - hit.Position.Y else math.huge
		check(group.Name .. ": terrain under its centre, within 1.2 studs of its floor", hit ~= nil and hit.Instance:IsA("Terrain")
			and math.abs(gap) <= 1.2, string.format("floor %.2f, ground %s, %s", group.Floor, if hit then string.format("%.2f", hit.Position.Y) else "none",
				if hit then hit.Instance:GetFullName() else "-"))
		local d = math.sqrt((x - guard.X) ^ 2 + (z - guard.Z) ^ 2)
		check(group.Name .. ": outside the fight radius", d >= scene.Fight + 2, string.format("%.1f", d))
	end

	-- 4. The client builds it; the server holds none of it.
	stage("shown")
	log("NOTE the client output should now hold: " .. Kit.LogTag .. " shown " .. FLAG)
	task.wait(8)
	check("no part of the scene exists on the server (the client's ClearedGround folder is local)", workspace:FindFirstChild("ClearedGround") == nil)

	-- 5. Taken out again: the attribute drops it, the client takes the scene down.
	s.Minibosses[FLAG] = nil
	WorldService.Refresh(pid)
	task.wait(0.3)
	check("with the flag taken out the attribute drops it", not named(), attr())
	stage("hidden")
	task.wait(6)
end)
if restore and s then
	pcall(function()
		s.Minibosses[FLAG] = had
		local WorldService = require(game:GetService("ServerScriptService").AsurasPath.Services.WorldService)
		WorldService.Refresh(s.UserId)
		task.wait(0.3)
		local Kit = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.ClearedGround)
		local now = Kit.parseCleared(s.Player:GetAttribute(Kit.Attribute))[FLAG] == true
		check("the flag and the attribute are back as they were", (s.Minibosses[FLAG] == had) and (now == (had == true)), tostring(had))
	end)
end
if held then
	pcall(function()
		held.Root.Anchored = false
		held.Fighter.KOProtected = koWas == true
	end)
end
if not ok then log("ERROR " .. tostring(err)) end
log(if failures == 0 and ok then "PASS" else string.format("FAIL %d checks", failures))
script:SetAttribute("Stage", "done")
script:SetAttribute("Done", true)
