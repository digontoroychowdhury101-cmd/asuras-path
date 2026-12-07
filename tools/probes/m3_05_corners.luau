-- Paste into a temporary server Script during one-player Play so it shares the live service modules.
-- Read the Log and Done attributes. The fishers' float discovery stays in the probe's stand-in.
local out = {}
local failures = 0
local function log(line)
	table.insert(out, line)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local function check(name, condition, detail)
	if not condition then failures += 1 end
	log((if condition then "PASS " else "FAIL ") .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
end
local function waitFor(fn, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = fn()
		if value then return value end
		task.wait(0.2)
	until os.clock() >= deadline
	return nil
end

local restoreReadFind, restorePlayer
local ok, err = pcall(function()
	local Players = game:GetService("Players")
	local Services = game:GetService("ServerScriptService").AsurasPath.Services
	local Kit = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.OddCorners)
	local Chars = require(Services.CharacterService)
	local World = require(Services.WorldService)
	local Corners = require(Services.OddCornerService)
	local room = assert(Kit.byId("FisherFloats"))
	local p = assert(waitFor(function()
		local players = Players:GetPlayers()
		return if #players == 1 then players[1] else nil
	end, 45), "run with one player")
	local pid = p.UserId
	local pe = assert(waitFor(function()
		local entity = Chars.GetEntity(pid)
		return if entity and entity.Root then entity else nil
	end, 30), "no player entity")
	local session = assert(waitFor(function() return World.GetSession(pid) end, 30), "no world session")
	local gui = assert(p:FindFirstChildOfClass("PlayerGui"))
	assert(not gui:FindFirstChild("OddCornerNote") and Corners.Progress(p, room.Id).Count == 0,
		"start away from the floats with no note open")

	local root, body, fighter = pe.Root, pe.Model, pe.Fighter
	local pivot, anchored, protected = body:GetPivot(), root.Anchored, fighter.KOProtected
	local velocity, spin = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
	restorePlayer = function()
		fighter.KOProtected = protected
		if root.Parent and body.Parent then
			local moved, problem = pcall(body.PivotTo, body, pivot)
			root.Anchored = anchored
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = velocity, spin
			if not moved then log("ERROR restoring position: " .. tostring(problem)) end
		end
		local note = gui:FindFirstChild("OddCornerNote")
		if note then note:Destroy() end
	end
	root.Anchored = true
	fighter.KOProtected = true

	local site = room.Site
	local frame = CFrame.new(site.X, site.Floor, site.Z) * CFrame.Angles(0, math.rad(site.Yaw), 0)
	local function stand(x, z, tx, tz)
		local from = (frame * CFrame.new(x, 3, z)).Position
		local toward = (frame * CFrame.new(tx, 3, tz)).Position
		body:PivotTo(CFrame.lookAt(from, toward))
		task.wait(0.35)
	end
	stand(0, -site.Foot[2]/2 - 8, 0, 0)
	local model = assert(waitFor(function() return Corners.Model(room.Id) end, 120), "ice hut did not stream in")
	check("ice hut streams atomically", model.ModelStreamingMode == Enum.ModelStreamingMode.Atomic)
	local parts, lights, sounds, effects = 0, 0, 0, 0
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			parts += 1
			if child.Material == Enum.Material.Neon then effects += 1 end
		elseif child:IsA("Light") then lights += 1
		elseif child:IsA("Sound") then sounds += 1
		elseif child:IsA("ParticleEmitter") or child:IsA("Beam") or child:IsA("Fire") or child:IsA("Smoke") then effects += 1 end
	end
	check("part budget and no effects", parts == #room.Parts and parts <= 150 and lights == 0 and sounds == 0 and effects == 0,
		string.format("%d parts, %d lights, %d sounds, %d effects", parts, lights, sounds, effects))

	local original = World.ReadFind
	local flags = {}
	local writes, calls = 0, 0
	restoreReadFind = function() World.ReadFind = original end
	World.ReadFind = function(userId, id, after)
		if userId ~= pid or id ~= room.Id then return original(userId, id, after) end
		assert(after == nil, "unexpected prerequisite on the float discovery")
		calls += 1
		if flags[id] then return "Known" end
		flags[id] = true
		writes += 1
		return "Read"
	end
	local beforeFlag = session.Discoveries[room.Id]
	local banked, carried, unbanked = p:GetAttribute("AsuraEssence"), p:GetAttribute("AsuraUnbanked"), session.Unbanked
	local function press(name)
		local prop = assert(Kit.prop(room, name))
		local part = assert(model:FindFirstChild(name))
		assert(part:FindFirstChildOfClass("ProximityPrompt"), "missing prompt on " .. name)
		local target = frame:PointToObjectSpace(part.Position)
		stand(prop.Stand[1], prop.Stand[2], target.X, target.Z)
		return Corners.Press(p, room.Id, name) -- the Triggered handler calls the same server path
	end
	local order = room.Puzzle.Order
	check("first lift starts the order", press(order[1]) == "Step")
	check("a wrong lift resets quietly", press(order[3]) == "Reset" and Corners.Progress(p, room.Id).Count == 0
		and gui:FindFirstChild("OddCornerNote") == nil and calls == 0)
	local function solve()
		check("first lift counts", press(order[1]) == "Step")
		check("second lift counts", press(order[2]) == "Step")
		return press(order[3])
	end
	check("ordered lifts read the room", solve() == "Read")
	local note = gui:FindFirstChild("OddCornerNote")
	local line = note and note:FindFirstChild("Line", true)
	check("the room shows its line", line and line.Text == room.Line)
	check("the stand-in sets the flag once", flags[room.Id] and writes == 1 and calls == 1)
	check("repeat solve is known with one write total", solve() == "Known" and writes == 1 and calls == 2)
	check("no live discovery or Essence moved", session.Discoveries[room.Id] == beforeFlag and session.Unbanked == unbanked
		and p:GetAttribute("AsuraEssence") == banked and p:GetAttribute("AsuraUnbanked") == carried)
end)

if restoreReadFind then restoreReadFind() end
if restorePlayer then
	local restored, problem = pcall(restorePlayer)
	if not restored then log("ERROR restoring player: " .. tostring(problem)) end
end
if not ok then log("ERROR " .. tostring(err)) end
log(string.format("%d failed checks", failures))
script:SetAttribute("Done", true)
