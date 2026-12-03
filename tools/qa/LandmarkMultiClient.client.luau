--!nonstrict
-- win-134 two-player Play check, client half (temporary, in memory only). Reports what this client has streamed and
-- built at the station the server placed it on. See LandmarkQA.server.luau.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local event = RS:WaitForChild("LandmarkQA", 120)
if not event then return end
local player = Players.LocalPlayer
local Shared = RS:WaitForChild("AsurasPath"):WaitForChild("Shared")
local BD = require(Shared.BiomeDressing)
local O = require(Shared.Overworld)

local function at() return player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character.HumanoidRootPart.Position end
local function posOf(d) return if d:IsA("Model") then d:GetPivot().Position else d.Position end
local function pieces(radius, prefixes)
	local here, out = at(), {}
	for _, d in workspace:GetDescendants() do
		if (d:IsA("Model") or d:IsA("BasePart")) and d:GetAttribute("BiomePiece") and (posOf(d) - here).Magnitude < radius then
			for _, pre in prefixes do if string.sub(d.Name, 1, #pre) == pre then table.insert(out, d) break end end
		end
	end
	return out
end
local function meshCount(d)
	local n = if d:IsA("MeshPart") then 1 else 0
	for _, m in d:GetDescendants() do if m:IsA("MeshPart") then n += 1 end end
	return n
end

local checks = {}
function checks.chasm()
	local tiles, other, noMesh = 0, {}, 0
	for _, d in pieces(500, { "Chasm_", "BrokenLanding_ChasmLip" }) do
		if meshCount(d) == 0 then noMesh += 1 end
		if string.sub(d.Name, 1, 12) == "Chasm_Chain_" and string.match(d.Name, "_%d%d$") then tiles += 1 else table.insert(other, d.Name) end
	end
	table.sort(other)
	return { chainTiles = tiles, others = other, withoutMesh = noMesh }
end
function checks.roar()
	local here = at()
	for _, d in workspace:GetDescendants() do
		if d:IsA("Sound") and d.Name == "WaterfallRoar" then
			return { found = true, playing = d.IsPlaying, volume = d.Volume, group = d.SoundGroup and d.SoundGroup:GetFullName() or "none",
				maxDistance = d.RollOffMaxDistance, distance = if d.Parent:IsA("BasePart") then (d.Parent.Position - here).Magnitude else -1 }
		end
	end
	return { found = false }
end
function checks.sword()
	local tagged = CS:GetTagged("AsuraNightNeon")
	local out = { tagged = #tagged }
	local part = tagged[1]
	if not part then return out end
	out.dayMaterial, out.before = part:GetAttribute("DayMaterial"), part.Material.Name
	local module = player.PlayerScripts:FindFirstChild("OverworldAmbience", true)
	local Ambience = require(module)
	local a = Ambience.new()
	a:Update(1, at(), { Lanterns = 1 })
	out.night, out.nightColor = part.Material.Name, tostring(part.Color)
	a:Update(1, at(), { Lanterns = 0.3 })
	out.hysteresis = part.Material.Name -- 0.3 sits between OFF 0.25 and ON 0.35: stays Neon
	a:Update(1, at(), { Lanterns = 0 })
	out.day = part.Material.Name
	a:Destroy()
	return out
end
function checks.nave()
	local out = {}
	for _, name in { "P3NaveFront", "P3NaveArcadeN", "P3NaveArcadeS" } do
		local found
		for _, d in workspace:GetDescendants() do
			if d.Name == name and d:GetAttribute("BiomePiece") then found = d break end
		end
		if found then
			local cf, size
			if found:IsA("Model") then cf, size = found:GetBoundingBox() else cf, size = found.CFrame, found.Size end
			out[name] = string.format("bottom %.1f meshes %d", cf.Y - size.Y / 2, meshCount(found))
		else
			out[name] = "missing"
		end
	end
	return out
end
function checks.street()
	local polylines = {}
	for _, key in { "B3_KilnWorks>B4_SaltPan", "G4_FarSide>B1_CaravanDescent", "G1_MouthSurface>Altar_RavineOverlook" } do
		table.insert(polylines, BD.pathOf(key).Points)
	end
	local faces, other, total = 0, 0, 0
	for _, d in pieces(700, { "Market_", "Village_", "Bazaar_" }) do
		local cf = if d:IsA("Model") then d:GetPivot() else d.CFrame
		local best, bx, bz = math.huge, 0, 0
		for _, pts in polylines do
			for k = 2, #pts do
				local ax, az = pts[k - 1][1], pts[k - 1][2]
				local dx, dz = pts[k][1] - ax, pts[k][2] - az
				local t = math.clamp(((cf.X - ax) * dx + (cf.Z - az) * dz) / math.max(dx * dx + dz * dz, 1e-9), 0, 1)
				local q = (ax + dx * t - cf.X) ^ 2 + (az + dz * t - cf.Z) ^ 2
				if q < best then best, bx, bz = q, ax + dx * t, az + dz * t end
			end
		end
		total += 1
		if math.sqrt(best) >= 3 then
			local lv = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z).Unit
			local to = Vector3.new(bx - cf.X, 0, bz - cf.Z).Unit
			if math.deg(math.acos(math.clamp(lv:Dot(to), -1, 1))) < 60 then faces += 1 else other += 1 end
		end
	end
	return { built = total, facesRoad = faces, notFacing = other }
end
function checks.whitepass()
	local pts = BD.pathOf("S5_WhitePass>M1_WhitePassFoot").Points
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local seq = {}
	for k = 2, #pts do
		local p0, p1 = Vector3.new(pts[k - 1][1], 0, pts[k - 1][2]), Vector3.new(pts[k][1], 0, pts[k][2])
		local m = math.max(1, math.floor((p1 - p0).Magnitude / 5))
		for j = 0, m - 1 do table.insert(seq, p0 + (p1 - p0) * (j / m)) end
	end
	local ys, regs, miss, maxDev, border = {}, {}, 0, 0, nil
	for i, p in seq do
		local hit = workspace:Raycast(Vector3.new(p.X, 1400, p.Z), Vector3.new(0, -1200, 0), params)
		if hit then
			ys[i] = hit.Position.Y
			maxDev = math.max(maxDev, math.abs(hit.Position.Y - O.heightAt(p.X, p.Z)))
			regs[i] = O.regionAt(p.X, hit.Position.Y + 3, p.Z)
			if i > 1 and regs[i - 1] and regs[i] ~= regs[i - 1] and not border then border = i end
		else
			miss += 1
		end
	end
	local drop = nil
	if border and ys[border - 3] and ys[border + 3] then drop = ys[border + 3] - ys[border - 3] end
	return { samples = #seq, miss = miss, maxDevFromHeightAt = maxDev, borderDrop = drop }
end

event.OnClientEvent:Connect(function(op, station)
	if op ~= "Report" then return end
	local ok, data = pcall(checks[station])
	local here = at()
	event:FireServer("Report", { station = station, ok = ok, data = data, at = here and string.format("%.0f,%.0f,%.0f", here.X, here.Y, here.Z) })
end)
repeat task.wait(0.5) until player.Character and player.Character:FindFirstChild("HumanoidRootPart")
event:FireServer("Ready")
