-- Studio Play probe for expansion card M3-02 ("Five easter eggs from the lore's props", acceptance 5). Not a test suite:
-- paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau
-- require gets its own module copies). Read the result from the script's "Log" and "Done" attributes.
-- For each egg it moves the player in front of it, waits for the site to stream in (its region's terrain first),
-- checks the budget and that the footing sits in the ground, touches it through the prompt's own server path, and
-- checks the discovery flag is set once, the line shows and no Essence moves. The flat bell's ring is sampled: it starts
-- silent, eases up and settles at the quiet peak, a half-tone flat. Then it reads each roadside notice, which saves
-- nothing. A profile that already found an egg gets a NOTE and the "stays found" checks instead.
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
	local Eggs = require(Services.EasterEggService)
	local Kit = require(RS.AsurasPath.Shared.EasterEggs)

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
	-- Stands the player at (lx, lz) in a site's frame, facing into it.
	local function standAt(at, lx, lz)
		local frame = frameOf(at)
		local from = (frame * CFrame.new(lx, 3, lz)).Position
		local toward = (frame * CFrame.new(lx, 3, lz + 1)).Position
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(from, toward))
		task.wait(0.3)
	end
	local function listed(id)
		return select(2, string.gsub("," .. (p:GetAttribute("AsuraDiscoveries") or "") .. ",", "," .. id .. ",", ""))
	end
	local function essence()
		return (p:GetAttribute("AsuraEssence") or 0) + (p:GetAttribute("AsuraUnbanked") or 0)
	end
	local function noteLine()
		local gui = p:FindFirstChildOfClass("PlayerGui")
		local note = gui and gui:FindFirstChild("EasterEggNote")
		local line = note and note:FindFirstChild("Line", true)
		return if line then line.Text else nil
	end
	local function rowOf(parts, name)
		for _, row in parts do
			if row.Name == name then return row end
		end
		return nil
	end
	-- Budget, nothing that glows, and the footing seated in the ground (corner rays meet terrain under its top).
	local function inspect(siteId, at, parts)
		local model = waitFor(function() return Eggs.Model(siteId) end, 120)
		check(siteId .. ": raised near the player", model ~= nil)
		if not model then return nil end
		local count, sounds, glow = 0, 0, false
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				count += 1
				glow = glow or d.Material == Enum.Material.Neon
			elseif d:IsA("Sound") then sounds += 1
			elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") then glow = true end
		end
		check(siteId .. ": within budget", count == #parts and count <= Kit.MaxParts and sounds <= Kit.MaxSounds,
			string.format("%d parts, %d sounds", count, sounds))
		check(siteId .. ": nothing glows or emits", not glow)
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
		check(siteId .. ": the footing sits in the ground", seated, string.format("deepest ground %.2f below the floor", worst))
		return model
	end

	for _, egg in Kit.Eggs do
		local at = egg.Site
		standAt(at, 0, -at.Foot[2] / 2 - 10) -- on the road side first, so the site streams in
		local model = inspect(egg.Id, at, egg.Parts)
		if model then
			local prop = model:FindFirstChild(egg.Prop)
			local prompt = prop and prop:FindFirstChildOfClass("ProximityPrompt")
			check(egg.Id .. ": the prop carries its prompt", prompt ~= nil and prompt.ActionText == egg.Action and prompt.ObjectText == egg.Object)
			local row = rowOf(egg.Parts, egg.Prop)
			standAt(at, row.At[1], -at.Foot[2] / 2 - 1)
			check(egg.Id .. ": the prop is in reach on foot", prop ~= nil and (pe.Root.Position - prop.Position).Magnitude <= Kit.TouchDistance,
				prop and (pe.Root.Position - prop.Position).Magnitude)
			local before = essence()
			local already = s.Discoveries[egg.Id] == true
			local ring = if egg.Sound then prop:FindFirstChildOfClass("Sound") else nil
			if egg.Sound then
				check(egg.Id .. ": the ring is silent before the touch, a half-tone flat", ring ~= nil and ring.Volume == 0
					and math.abs(ring.PlaybackSpeed - Kit.Bell.Pitch) < 1e-4)
			end
			local result = Eggs.Touch(p, egg.Id) -- the prompt's Triggered handler calls this
			if already then
				log("NOTE this profile already found " .. egg.Id .. "; checking that it stays found")
				check(egg.Id .. ": a touch is Known", result == "Known", result)
			else
				check(egg.Id .. ": the first touch reads", result == "Read", result)
			end
			if ring then
				local samples = { ring.Volume }
				for _ = 1, math.ceil((Kit.Bell.Ramp + 0.3) / 0.1) do
					task.wait(0.1)
					table.insert(samples, ring.Volume)
				end
				local rising = true
				for k = 2, #samples do
					if samples[k] < samples[k - 1] - 1e-6 then rising = false end
				end
				check(egg.Id .. ": the ring starts silent and eases up", samples[1] <= Kit.Bell.Peak * 0.1 and rising,
					table.concat(samples, ","))
				check(egg.Id .. ": the ring settles at the quiet peak", math.abs(ring.Volume - Kit.Bell.Peak) < 1e-3, ring.Volume)
				check(egg.Id .. ": the bell is ringing", ring.IsPlaying)
			end
			task.wait(1) -- the flag commits through the save queue
			check(egg.Id .. ": the flag is set once", s.Discoveries[egg.Id] == true and listed(egg.Id) == 1, listed(egg.Id))
			check(egg.Id .. ": its line shows", noteLine() == egg.Line, noteLine())
			check(egg.Id .. ": a second touch saves nothing more", Eggs.Touch(p, egg.Id) == "Known" and listed(egg.Id) == 1)
			check(egg.Id .. ": pays no Essence", essence() == before, essence() - before)
		end
	end

	for _, egg in Kit.Eggs do
		local clue = Kit.clueId(egg)
		local at = egg.Clue.Site
		standAt(at, 0, -at.Foot[2] / 2 - 10)
		local model = inspect(clue, at, egg.Clue.Parts)
		if model then
			standAt(at, 0, -at.Foot[2] / 2 - 1)
			local before, flags = essence(), p:GetAttribute("AsuraDiscoveries")
			check(clue .. ": the notice reads", Eggs.Read(p, egg.Id) == "Read")
			check(clue .. ": its line shows", noteLine() == egg.Clue.Line, noteLine())
			check(clue .. ": saves nothing and pays nothing", essence() == before and p:GetAttribute("AsuraDiscoveries") == flags)
		end
	end

	local all = true
	for _, egg in Kit.Eggs do
		all = all and s.Discoveries[egg.Id] == true and listed(egg.Id) == 1
	end
	check("all five flags are set", all)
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
