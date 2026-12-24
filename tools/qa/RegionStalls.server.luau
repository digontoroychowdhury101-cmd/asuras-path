--!nonstrict
-- Studio QA, Play only (tools/qa/boss_cost_take.py injects it): what stalls the game while a region's dressing is built (the snow refuge read
-- 42 fps on 20 Dec: nine long stalls, normal frames between them). Unmapped, never saved.
--   Call:Invoke("watch")        from now on: every server step over 45 ms, and each piece of dressing as it is placed
--   Call:Invoke("go", x, z)     the player to that spot, on the ground
--   Call:Invoke("read")         the stalls, each with the kinds placed first within the next second, and what the region has built
--   Call:Invoke("alone", key, precise)   one registry piece's model loaded and, if asked, its collision computed, nothing else going on: the
--                               longest server step during each
local Players, Run, Insert = game:GetService("Players"), game:GetService("RunService"), game:GetService("InsertService")
local Services = game:GetService("ServerScriptService"):WaitForChild("AsurasPath"):WaitForChild("Services")
local Characters = require(Services:WaitForChild("CharacterService"))
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Biome, Slice = require(Shared.BiomeDressing), require(Shared.SliceDressing)
local dressing = workspace:WaitForChild("Map_Overworld"):WaitForChild("BiomeDressing")
local slow, placed, kinds, began = {}, {}, {}, nil
local worst = 0

Run.Heartbeat:Connect(function(dt)
	worst = math.max(worst, dt)
	if began and dt > 0.045 then table.insert(slow, { os.clock() - began, dt * 1000 }) end
end)
dressing.DescendantAdded:Connect(function(d)
	local kind = d:GetAttribute("BiomePiece")
	if not began or not kind then return end
	table.insert(placed, os.clock() - began)
	if not kinds[kind] then kinds[kind] = os.clock() - began end
end)

local ops = {}
function ops.watch()
	table.clear(slow); table.clear(placed); table.clear(kinds)
	began = os.clock()
	local there = {}
	for _, f in dressing:GetChildren() do table.insert(there, f.Name) end
	return "watching; built before: " .. (if #there > 0 then table.concat(there, ", ") else "nothing")
end
function ops.go(player, x, z)
	local hit = assert(workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -6000, 0)), "no ground")
	player:RequestStreamAroundAsync(hit.Position, 10)
	Characters.GetEntity(player.UserId).Fighter.KOProtected = true
	Characters.Teleport(player.UserId, CFrame.lookAlong(hit.Position + Vector3.yAxis * 4, -Vector3.xAxis))
	return "at " .. tostring(hit.Position)
end
function ops.read()
	local out = {}
	for _, s in slow do
		local first, count = {}, 0
		for kind, at in kinds do if at >= s[1] - 0.02 and at < s[1] + 1 then table.insert(first, kind) end end
		for _, at in placed do if at >= s[1] - 0.02 and at < s[1] + 1 then count += 1 end end
		table.insert(out, string.format("%.0f ms ending at %.1f s | %d placed in the next second, first of their kind: %s", s[2], s[1], count, if #first > 0 then table.concat(first, " ") else "none"))
	end
	local order = {}
	for kind, at in kinds do table.insert(order, { kind, at }) end
	table.sort(order, function(a, b) return a[2] < b[2] end)
	for i, k in order do order[i] = string.format("%s@%.1f", k[1], k[2]) end
	return game:GetService("HttpService"):JSONEncode({ stalls = out, kindsInOrder = order, placed = #placed, seconds = math.round(os.clock() - began) })
end
local function step(fn)
	task.wait(1)
	worst = 0
	local t = os.clock()
	local ok, got = pcall(fn)
	local took = os.clock() - t
	task.wait(0.5)
	return ok, got, string.format("%.0f ms in all, longest server step %.0f ms%s", took * 1000, worst * 1000, if ok then "" else ", FAILED: " .. tostring(got))
end
function ops.alone(_, key, precise)
	local base = string.match(key, "^(.-)__")
	local entry = (Biome.Registry[base] or Slice.Registry[base])[key]
	local ok, model, said = step(function() return Insert:LoadAsset(tonumber(string.match(entry.Asset, "%d+"))) end)
	local out = { "load: " .. said }
	if ok and precise then
		local part
		for _, d in model:GetDescendants() do if d:IsA("MeshPart") and string.match(d.MeshId, "%d+") == string.match(entry.MeshId, "%d+") then part = d end end
		if not part then return out[1] .. " | no such mesh in the model" end
		local made, cooked, told = step(function()
			return game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri(part.MeshId), { CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
				RenderFidelity = part.RenderFidelity, FluidFidelity = part.FluidFidelity })
		end)
		table.insert(out, "collision computed: " .. told)
		if made then
			local _, _, put = step(function() part:ApplyMesh(cooked) end)
			table.insert(out, "put on the part: " .. put)
		end
	end
	return key .. " | " .. table.concat(out, " | ")
end

local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op, ...)
	return ops[op](Players:GetPlayers()[1], ...)
end
call.Parent = script
