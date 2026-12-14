-- Shen lake trial probe (server, tools/qa/shen_lake_take.py fills MODE): "water", "sample", "report". canon-world, 12 Dec 2026.
local MODE = "__MODE__"
local RS, Players = game:GetService("ReplicatedStorage"), game:GetService("Players")
local O = require(RS.AsurasPath.Shared.Overworld)
local lake = O.shenLake()
local A, top = lake.Arena, lake.StillTop
local function shen()
	for _, m in workspace:GetDescendants() do
		if m:IsA("Model") and m:GetAttribute("AsuraEncounter") == "GrandmasterShen" and m:FindFirstChildOfClass("Humanoid") then return m end
	end
end
local function inArena(p) return math.abs(p.X - A.Center.X) <= A.Size.X / 2 and math.abs(p.Z - A.Center.Z) <= A.Size.Z / 2 end
if MODE == "water" then
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.IgnoreWater = Enum.RaycastFilterType.Include, { workspace.Terrain }, false
	local wmin, wmax, wn, dry = 1e9, -1e9, 0, {}
	for i = -4, 4 do for j = -4, 4 do
		local x, z = A.Center.X + i * A.Size.X / 9, A.Center.Z + j * A.Size.Z / 9
		local h = workspace:Raycast(Vector3.new(x, top + 80, z), Vector3.new(0, -260, 0), params)
		if h and h.Material == Enum.Material.Water then wn += 1; wmin = math.min(wmin, h.Position.Y); wmax = math.max(wmax, h.Position.Y)
		else table.insert(dry, string.format("(%d,%d)=%s@%.1f", i, j, h and h.Material.Name or "none", h and h.Position.Y or 0)) end
	end end
	local still = workspace:FindFirstChild("GrandmasterShenStillwater", true)
	return string.format("StillTop %.2f | water hits %d/81 Y %.2f..%.2f | floor %s top %.2f collide %s | lake %s | dry %s",
		top, wn, wmin, wmax, still and still:GetFullName() or "MISSING", still and still.Position.Y + still.Size.Y / 2 or 0,
		tostring(still and still.CanCollide), tostring(workspace:GetAttribute("AsuraShenLake")), table.concat(dry, " "))
elseif MODE == "sample" then
	_G.LAKE = { rows = {}, run = true }
	task.spawn(function()
		local t0 = os.clock()
		while _G.LAKE.run and os.clock() - t0 < 240 do
			local row = { t = os.clock() - t0, lake = workspace:GetAttribute("AsuraShenLake") }
			for key, m in { P = (Players:GetPlayers()[1] or {}).Character, S = shen() } do
				local hum = m and m:FindFirstChildOfClass("Humanoid")
				local root = hum and hum.RootPart
				if root then
					row[key] = { y = root.Position.Y - hum.HipHeight - root.Size.Y / 2, x = root.Position.X, z = root.Position.Z,
						st = hum:GetState().Name, fl = hum.FloorMaterial.Name, inA = inArena(root.Position), anc = root.Anchored, hp = hum.Health, v = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude }
				end
			end
			table.insert(_G.LAKE.rows, row)
			task.wait(0.1)
		end
	end)
	return "sampling"
elseif MODE == "report" then
	_G.LAKE.run = false
	local out = {}
	for _, key in { "P", "S" } do
		local n, ground, lo, hi, states, floors, out_, below, vmax, fast = 0, 0, 1e9, -1e9, {}, {}, 0, 0, 0, 0
		local xmin, xmax, zmin, zmax = 1e9, -1e9, 1e9, -1e9
		for _, r in _G.LAKE.rows do
			local s = r[key]
			if not s or r.lake ~= "Fight" then continue end
			n += 1
			vmax = math.max(vmax, s.v or 0); if (s.v or 0) > 30 then fast += 1 end
			states[s.st] = (states[s.st] or 0) + 1
			floors[s.fl] = (floors[s.fl] or 0) + 1
			if not s.inA then out_ += 1 end
			if s.y < top - 0.5 then below += 1 end
			if s.fl ~= "Air" then ground += 1; lo = math.min(lo, s.y - top); hi = math.max(hi, s.y - top) end
			xmin, xmax, zmin, zmax = math.min(xmin, s.x - A.Center.X), math.max(xmax, s.x - A.Center.X), math.min(zmin, s.z - A.Center.Z), math.max(zmax, s.z - A.Center.Z)
		end
		local function list(t) local l = {} for k, v in t do table.insert(l, k .. "=" .. v) end return table.concat(l, ",") end
		table.insert(out, string.format("%s: vmax %.0f fast>30 %d, fight rows %d, grounded %d feet-StillTop %.2f..%.2f, below-0.5 %d, outside arena %d, x %.0f..%.0f z %.0f..%.0f (half %.0f/%.0f) | states %s | floor %s",
			key, vmax, fast, n, ground, lo, hi, below, out_, xmin, xmax, zmin, zmax, A.Size.X / 2, A.Size.Z / 2, list(states), list(floors)))
	end
	local rows = {}
	for i, r in _G.LAKE.rows do
		if i % 5 == 1 then
			local p, s = r.P, r.S
			table.insert(rows, string.format("%.1f %s P %s S %s", r.t, tostring(r.lake),
				p and string.format("%.2f %s %s %s", p.y - top, p.st, p.fl, p.inA and "in" or "OUT") or "-",
				s and string.format("%.2f %s %s %s%s", s.y - top, s.st, s.fl, s.inA and "in" or "OUT", s.anc and " anc" or "") or "-"))
		end
	end
	return table.concat(out, "\n") .. "\n" .. table.concat(rows, "\n")
end
