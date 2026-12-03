-- Studio Play probe for expansion card M3-03 ("Witness birds", acceptance 4). Not a test suite: paste this as the
-- Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau require gets its own
-- module copies). Read the result from the script's "Log" and "Done" attributes.
-- It visits all six posts (each must stream in near the player, stay within budget, carry the Listen prompt and sit in
-- the ground), then hears one pair: the first story this profile has not found and this Play has heard neither half of.
-- One half must set nothing; the other must set the story's flag once, tell the client which line was heard, and move
-- no Essence. A profile that has found every story gets a NOTE and the "stays found" checks; if every story already has
-- a half heard in this Play, it logs a NOTE and skips the pair.
-- The crow itself is client-side: look at it by hand (it sits on the perch, looks about, and shows the heard line).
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
local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local Services = SSS.AsurasPath.Services
	local Chars = require(Services.CharacterService)
	local WorldService = require(Services.WorldService)
	local Crows = require(Services.WitnessBirdService)
	local Kit = require(RS.AsurasPath.Shared.WitnessBirds)

	local p = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	local pid = p.UserId
	local pe = assert(waitFor(function()
		if not p.Character then p:LoadCharacter() end
		local e = Chars.GetEntity(pid)
		return if e and e.Root then e else nil
	end, 30), "no player entity")
	local s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	held = pe
	pe.Fighter.KOProtected = true

	local function frameOf(at)
		return CFrame.new(at.X, at.Floor, at.Z) * CFrame.Angles(0, math.rad(at.Yaw), 0)
	end
	-- Stands the player at (lx, lz) in a post's frame, facing it.
	local function standAt(at, lx, lz)
		local frame = frameOf(at)
		local from = (frame * CFrame.new(lx, 3, lz)).Position
		local toward = (frame * CFrame.new(0, 3, 0)).Position
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(from, Vector3.new(toward.X, from.Y, toward.Z)))
		task.wait(0.3)
	end
	local function listed(id)
		return select(2, string.gsub("," .. (p:GetAttribute("AsuraDiscoveries") or "") .. ",", "," .. id .. ",", ""))
	end
	local function essence()
		return (p:GetAttribute("AsuraEssence") or 0) + (p:GetAttribute("AsuraUnbanked") or 0)
	end

	-- Every post: streamed in, within budget, the prompt on the Post, the footing seated in the ground.
	for _, crow in Kit.Crows do
		local at = crow.Site
		standAt(at, 0, -12) -- on the road side
		local model = waitFor(function() return Crows.Model(crow.Id) end, 120)
		check(crow.Id .. ": its post rises near the player", model ~= nil)
		if model then
			local count, sounds, glow = 0, 0, false
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					count += 1
					glow = glow or d.Material == Enum.Material.Neon
				elseif d:IsA("Sound") then sounds += 1
				elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") then glow = true end
			end
			check(crow.Id .. ": the post is light (no crow, no sound on the server)", count == #Kit.postRows(crow) and count <= Kit.MaxPostParts
				and sounds == 0, string.format("%d parts, %d sounds", count, sounds))
			check(crow.Id .. ": nothing glows or emits", not glow)
			local post = model:FindFirstChild(Kit.Prop)
			local prompt = post and post:FindFirstChildOfClass("ProximityPrompt")
			check(crow.Id .. ": the Post carries the Listen prompt", prompt ~= nil and prompt.ActionText == "Listen"
				and prompt.MaxActivationDistance == Kit.ListenDistance)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { model, p.Character }
			local seated, worst = true, 0
			for _, corner in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				local origin = (frameOf(at) * CFrame.new(corner[1] * at.Foot[1] / 2 * 0.9, 0.5, corner[2] * at.Foot[2] / 2 * 0.9)).Position
				local hit = workspace:Raycast(origin, Vector3.new(0, -8, 0), params)
				local depth = if hit then origin.Y - hit.Position.Y else math.huge
				worst = math.max(worst, depth)
				seated = seated and hit ~= nil and hit.Instance:IsA("Terrain") and depth <= 3.5
			end
			-- Qasr Melh's two posts stand on the street's paving, which is terrain too.
			check(crow.Id .. ": the footing sits in the ground", seated, string.format("deepest ground %.2f below the floor", worst))
		end
	end

	-- Hear one pair: an unfound story neither of whose halves this Play session has heard yet (an earlier run or a hand
	-- Listen may have heard one). Failing that, a found story with neither half heard, to check that it stays found.
	local function fresh(candidate)
		return not Crows.Heard(p, candidate.Halves[1]) and not Crows.Heard(p, candidate.Halves[2])
	end
	local story, known = nil, false
	for _, candidate in Kit.Stories do
		if not s.Discoveries[candidate.Id] and fresh(candidate) then
			story = candidate
			break
		end
	end
	if not story then
		for _, candidate in Kit.Stories do
			if fresh(candidate) then
				story, known = candidate, true
				break
			end
		end
		if story then
			log("NOTE no unfound story is fresh in this session; checking that " .. story.Id .. " stays found")
		end
	end
	if not story then
		log("NOTE every story has a half already heard in this Play session; the pair checks are skipped (stop Play and run again)")
	else
		local first, second = Kit.byId(story.Halves[1]), Kit.byId(story.Halves[2])
		local before = essence()
		local function listenAt(crow)
			standAt(crow.Site, 0, -12)
			waitFor(function() return Crows.Model(crow.Id) end, 120)
			standAt(crow.Site, 0, -3)
			local heardBefore = p:GetAttribute(Kit.HeardAttribute)
			local result = Crows.Listen(p, crow.Id) -- the prompt's Triggered handler calls this
			check(crow.Id .. ": the client is told which line was heard", Kit.parseHeard(p:GetAttribute(Kit.HeardAttribute)) == crow.Id
				and p:GetAttribute(Kit.HeardAttribute) ~= heardBefore)
			return result
		end
		standAt(first.Site, 0, -(Kit.ListenDistance + 10))
		check(first.Id .. ": from too far nothing is heard", Crows.Listen(p, first.Id) == "TooFar" or Crows.Model(first.Id) == nil)
		local a = listenAt(first)
		check(first.Id .. ": the first half is heard", a == "Half", a)
		task.wait(1)
		if not known then
			check(story.Id .. ": one half sets nothing", s.Discoveries[story.Id] == nil and listed(story.Id) == 0)
		end
		check(first.Id .. ": the server remembers the half", Crows.Heard(p, first.Id))
		local b = listenAt(second)
		check(second.Id .. ": the second half completes the story", b == (if known then "Known" else "Read"), b)
		task.wait(1) -- the flag commits through the save queue
		check(story.Id .. ": the flag is set once", s.Discoveries[story.Id] == true and listed(story.Id) == 1, listed(story.Id))
		check(story.Id .. ": hearing it again saves nothing more", Crows.Listen(p, second.Id) == "Known" and listed(story.Id) == 1)
		check(story.Id .. ": pays no Essence", essence() == before, essence() - before)
	end
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
end)
if held then
	pcall(function()
		held.Root.Anchored = false
		held.Fighter.KOProtected = false
	end)
end
if not ok then log("ERROR " .. tostring(err)) end
script:SetAttribute("Done", true)
