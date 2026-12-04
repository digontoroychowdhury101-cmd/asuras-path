--!nonstrict
-- win-134 Ashen climb two-player Play check, client half (temporary, in memory only). Reports what this client has
-- streamed and built at the station the server holds it on. See AshenMultiClient.server.luau.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local event = RS:WaitForChild("AshenQA", 120)
if not event then return end
local player = Players.LocalPlayer

local function at() return player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character.HumanoidRootPart.Position end
local function posOf(d) return if d:IsA("Model") then d:GetPivot().Position else d.Position end
local function meshCount(d)
	local n = if d:IsA("MeshPart") then 1 else 0
	for _, m in d:GetDescendants() do if m:IsA("MeshPart") then n += 1 end end
	return n
end
local function named(name)
	for _, d in workspace:GetDescendants() do
		if d.Name == name and (d:IsA("Model") or d:IsA("BasePart")) then return d end
	end
	return nil
end
local function propReport(name)
	local m = named(name)
	if not m then return { found = false } end
	local parts, prompt = 0, false
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then parts += 1 end
		if d:IsA("ProximityPrompt") then prompt = true end
	end
	return { found = true, parts = parts, prompt = prompt, distance = math.floor((posOf(m) - at()).Magnitude) }
end

local checks = {}
function checks.chasm()
	local tiles, anchors, rocks, other, noMesh = 0, 0, 0, {}, 0
	local here = at()
	for _, d in workspace:GetDescendants() do
		if (d:IsA("Model") or d:IsA("BasePart")) and d:GetAttribute("BiomePiece") and (posOf(d) - here).Magnitude < 500 then
			local n = d.Name
			if string.sub(n, 1, 6) == "Chasm_" or string.sub(n, 1, 22) == "BrokenLanding_ChasmLip" then
				if meshCount(d) == 0 then noMesh += 1 end
				if string.sub(n, 1, 12) == "Chasm_Chain_" and string.match(n, "_%d%d$") then tiles += 1
				elseif string.find(n, "Anchor") then anchors += 1
				elseif string.find(n, "Rock") then rocks += 1
				else table.insert(other, n) end
			end
		end
	end
	table.sort(other)
	return { chainTiles = tiles, anchors = anchors, rocks = rocks, others = other, withoutMesh = noMesh }
end
function checks.rope() return propReport("CrowRopeStair") end
function checks.roll() return propReport("CrowRollStair") end
function checks.deng() return propReport("BowlMemoryDeng") end

event.OnClientEvent:Connect(function(op, station)
	if op ~= "Report" then return end
	local ok, data = pcall(checks[station])
	local here = at()
	event:FireServer("Report", { station = station, ok = ok, data = data, at = here and string.format("%.0f,%.0f,%.0f", here.X, here.Y, here.Z) })
end)
repeat task.wait(0.5) until player.Character and player.Character:FindFirstChild("HumanoidRootPart")
event:FireServer("Ready")
