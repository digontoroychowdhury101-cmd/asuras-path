-- Studio Play probe for expansion card M3-04 ("Odd corners: the kit and the first three", acceptance 4). Not a test
-- suite: paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau
-- require gets its own module copies). Read the result from the script's "Log" and "Done" attributes.
-- It picks the first room this profile has not solved (the bell hut first), stands the player outside its door until
-- the room streams in (its region's terrain first), checks the budget, that nothing glows, that the footing sits in
-- the ground and that the step in at the door is a stride. Then, through the prompts' own server path, it makes one
-- wrong step (the state resets, nothing saves; only the bowl store shows notes), solves the room (the flag saves once,
-- the line shows, no Essence moves; the bell hut's chime starts silent and eases up), and solves it again (Known,
-- nothing more saved).
-- If every room is already solved in this profile it logs SKIP and checks only that a repeat solve saves nothing.
-- The player is anchored while it is moved; the anchor is always released, even if the probe errors.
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
	local Corners = require(Services.OddCornerService)
	local Kit = require(RS.AsurasPath.Shared.OddCorners)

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

	local room
	for _, candidate in Kit.Rooms do
		if not s.Discoveries[candidate.Id] then
			room = candidate
			break
		end
	end
	local repeatOnly = room == nil
	if repeatOnly then
		room = Kit.Rooms[1]
		log("SKIP every room is already solved in this profile; checking that a repeat solve of " .. room.Id .. " saves nothing")
	else
		log("NOTE solving " .. room.Id .. " (" .. room.Region .. ")")
	end
	local at = room.Site

	local function frameOf()
		return CFrame.new(at.X, at.Floor, at.Z) * CFrame.Angles(0, math.rad(at.Yaw), 0)
	end
	-- Stands the player at (lx, lz) in the room's frame, the root 3 over the floor, facing (tx, ty, tz).
	local function standAt(lx, lz, tx, ty, tz)
		local frame = frameOf()
		local from = (frame * CFrame.new(lx, 3, lz)).Position
		local toward = (frame * CFrame.new(tx, ty, tz)).Position
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(from, Vector3.new(toward.X, from.Y, toward.Z)))
		task.wait(0.35)
	end
	local function listed(id)
		return select(2, string.gsub("," .. (p:GetAttribute("AsuraDiscoveries") or "") .. ",", "," .. id .. ",", ""))
	end
	local function essence()
		return (p:GetAttribute("AsuraEssence") or 0) + (p:GetAttribute("AsuraUnbanked") or 0)
	end
	local function noteLine()
		local gui = p:FindFirstChildOfClass("PlayerGui")
		local note = gui and gui:FindFirstChild("OddCornerNote")
		local line = note and note:FindFirstChild("Line", true)
		return if line then line.Text else nil
	end
	local function rowOf(name)
		for _, row in room.Parts do
			if row.Name == name then return row end
		end
		return nil
	end
	local function press(name)
		local prop = Kit.prop(room, name)
		local row = rowOf(name)
		standAt(prop.Stand[1], prop.Stand[2], row.At[1], row.At[2], row.At[3])
		return Corners.Press(p, room.Id, name) -- the prompt's Triggered handler calls this
	end

	-- Stream in from the road side of the door.
	local D = at.Foot[2]
	standAt(0, -D / 2 - 8, 0, 3, 0)
	local model = waitFor(function() return Corners.Model(room.Id) end, 120)
	check(room.Id .. ": raised near the player", model ~= nil)
	if not model then return end
	local count, sounds, glow = 0, 0, false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			count += 1
			glow = glow or d.Material == Enum.Material.Neon
		elseif d:IsA("Sound") then sounds += 1
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Fire") then glow = true end
	end
	check(room.Id .. ": within budget", count == #room.Parts and count <= Kit.MaxParts and sounds <= Kit.MaxSounds,
		string.format("%d parts, %d sounds", count, sounds))
	check(room.Id .. ": streams atomically", model.ModelStreamingMode == Enum.ModelStreamingMode.Atomic)
	check(room.Id .. ": nothing glows or emits", not glow)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, p.Character }
	local seated, worst = true, 0
	for _, corner in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local origin = (frameOf() * CFrame.new(corner[1] * at.Foot[1] / 2 * 0.9, 0.5, corner[2] * D / 2 * 0.9)).Position
		local hit = workspace:Raycast(origin, Vector3.new(0, -8, 0), params)
		local depth = if hit then origin.Y - hit.Position.Y else math.huge
		worst = math.max(worst, depth)
		seated = seated and hit ~= nil and hit.Instance:IsA("Terrain") and depth <= 3.5
	end
	check(room.Id .. ": the footing sits in the ground", seated, string.format("deepest ground %.2f below the floor", worst))
	local stride = -math.huge
	for _, lx in { -2.5, 0, 2.5 } do
		local origin = (frameOf() * CFrame.new(lx, 4, -D / 2 - 1.5)).Position
		local hit = workspace:Raycast(origin, Vector3.new(0, -12, 0), params)
		stride = math.max(stride, if hit then at.Floor - hit.Position.Y else math.huge)
	end
	check(room.Id .. ": the step in at the door is a stride", stride <= Kit.MaxStep + 0.3, string.format("%.2f studs", stride))

	local before = essence()
	local foundBefore = listed(room.Id)
	local puzzle = room.Puzzle
	-- One wrong step: the state resets and nothing saves. An Order room stays quiet; in the bowl store, taking a bowl
	-- says which one is carried, and the wrong bowl on the stand says it does not sit right.
	local wrong
	if puzzle.Kind == "Order" then
		wrong = press(puzzle.Order[2])
	else
		local other = if puzzle.Take[1] ~= puzzle.Match then puzzle.Take[1] else puzzle.Take[2]
		local took = press(other)
		check(room.Id .. ": taking a bowl says which one is carried", took == "Step" and noteLine() == Kit.prop(room, other).Carry, noteLine())
		wrong = press(puzzle.Into)
	end
	local state = Corners.Progress(p, room.Id)
	check(room.Id .. ": a wrong step resets", wrong == "Reset" and state.Count == 0 and state.Held == nil and listed(room.Id) == foundBefore, wrong)
	check(room.Id .. ": the wrong step's note", noteLine() == puzzle.Wrong, noteLine())

	-- Solve it.
	local onPart = if room.Sound then model:FindFirstChild(room.Sound.On) else nil
	local voice = if onPart then onPart:FindFirstChildOfClass("Sound") else nil
	local result
	local steps = if puzzle.Kind == "Order" then puzzle.Order else { puzzle.Match, puzzle.Into }
	for k, name in steps do
		result = press(name)
		if k < #steps then
			check(room.Id .. ": step " .. k .. " counts", result == "Step", result)
		end
	end
	if repeatOnly then
		check(room.Id .. ": a repeat solve is Known", result == "Known", result)
	else
		check(room.Id .. ": the solve reads", result == "Read", result)
	end
	if voice then
		local samples = { voice.Volume }
		for _ = 1, math.ceil((Kit.Chime.Ramp + 0.3) / 0.1) do
			task.wait(0.1)
			table.insert(samples, voice.Volume)
		end
		local rising = true
		for k = 2, #samples do
			if samples[k] < samples[k - 1] - 1e-6 then rising = false end
		end
		check(room.Id .. ": the chime starts silent and eases up", samples[1] <= Kit.Chime.Peak * 0.1 and rising, table.concat(samples, ","))
		check(room.Id .. ": the chime settles at the quiet peak", math.abs(voice.Volume - Kit.Chime.Peak) < 1e-3, voice.Volume)
	end
	task.wait(1) -- the flag commits through the save queue
	check(room.Id .. ": the flag is set once", s.Discoveries[room.Id] == true and listed(room.Id) == 1, listed(room.Id))
	check(room.Id .. ": its line shows", noteLine() == room.Line, noteLine())
	check(room.Id .. ": pays no Essence", essence() == before, essence() - before)

	-- Solve it again: Known, nothing more saved.
	task.wait(0.4)
	local again
	for _, name in steps do
		again = press(name)
	end
	check(room.Id .. ": a second solve saves nothing more", again == "Known" and listed(room.Id) == 1, again)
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
