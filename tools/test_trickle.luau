--!nonstrict
-- Trickle (perf-lag, 8 Dec 2026): Vesperhold, built off-world, is parented over several frames so no frame sends clients
-- more than about Trickle.Batch new instances. Studio queue 12: the castle, parented in one assignment, reached the client
-- as about 3,600 instances in one frame (a 121 to 168 ms frame). This checks the batching, that the finished tree is
-- unchanged, and that OverworldService builds both Vesperhold pieces off-world and trickles them in.
-- Run from the project root: python3 tools/lune_compat.py tools/test_trickle.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Instance = roblox.Instance

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local T = luau.load(fs.readFile("src/server/Services/Trickle.luau"), { debugName = "Trickle" })()

-- A castle-shaped tree: a big Model of sections, one section a Model with a PrimaryPart, and small kit models.
local function castle()
	local root = Instance.new("Model")
	root.Name = "Vesperhold"
	for s = 1, 6 do
		local section = Instance.new("Model")
		section.Name = "Section" .. s
		section.Parent = root
		for k = 1, 30 do
			local kit = Instance.new("Model")
			kit.Name = "Kit" .. k
			for p = 1, 4 do
				local part = Instance.new("Part")
				part.Name = "P" .. p
				part.Parent = kit
				if p == 1 then kit.PrimaryPart = part end
			end
			kit.Parent = section
		end
		local big = Instance.new("Part")
		big.Name = "Core"
		big.Parent = section
		section.PrimaryPart = big
	end
	return root
end
local function paths(root)
	local out = {}
	for _, d in root:GetDescendants() do
		local name, at = d.Name, d.Parent
		while at and at ~= root do name, at = at.Name .. "." .. name, at.Parent end
		table.insert(out, d.ClassName .. " " .. name)
	end
	table.sort(out)
	return table.concat(out, "\n")
end

check("batch is 200 instances", T.Batch == 200)

-- 1. A large tree arrives over several frames, none carrying more than Batch new instances.
local world = Instance.new("Folder")
world.Name = "Snowfields"
local tree = castle()
local expected = paths(tree)
local total = #tree:GetDescendants() + 1
local perFrame, last = {}, 0
T.Wait = function()
	local now = #world:GetDescendants()
	table.insert(perFrame, now - last)
	last = now
end
local frames = T.into(tree, world)
table.insert(perFrame, #world:GetDescendants() - last)
local worst = 0
for _, n in perFrame do worst = math.max(worst, n) end
check("the castle-sized tree takes several frames", frames >= math.floor(total / T.Batch) and frames == #perFrame - 1)
check("no frame carries more than Batch instances", worst <= T.Batch)
check("every instance arrives", #world:GetDescendants() == total)
check("the finished tree is the same tree", paths(tree) == expected and tree.Parent == world)
local primaries = true
for _, section in tree:GetChildren() do
	primaries = primaries and section.PrimaryPart ~= nil and section.PrimaryPart.Name == "Core"
	for _, kit in section:GetChildren() do
		if kit:IsA("Model") then primaries = primaries and kit.PrimaryPart ~= nil and kit.PrimaryPart.Name == "P1" end
	end
end
check("every Model keeps its PrimaryPart", primaries)

-- 2. A small tree is parented whole, with no wait.
local small = Instance.new("Model")
for i = 1, 20 do Instance.new("Part").Parent = small end
local waited = 0
T.Wait = function() waited += 1 end
check("a small tree arrives whole", T.into(small, world) == 0 and waited == 0 and small.Parent == world)

-- 3. OverworldService builds Vesperhold off-world and trickles both pieces in.
local src = fs.readFile("src/server/Services/OverworldService.luau")
check("the March is built off-world and trickled", string.find(src, 'require(script.Parent.GothicMarch).build(Instance.new("Folder"), gateFrame)', 1, true) ~= nil
	and string.find(src, "Trickle.into(march, folders.Snowfields)", 1, true) ~= nil)
check("the castle is built off-world and trickled", string.find(src, 'require(script.Parent.GothicCitadel).build(Instance.new("Folder"), gateFrame)', 1, true) ~= nil
	and string.find(src, "Trickle.into(castle, folders.Snowfields)", 1, true) ~= nil)
check("nothing builds Vesperhold straight into the region", string.find(src, "build(folders.Snowfields, gateFrame)", 1, true) == nil)
check("Trickle is mapped in the Rojo tree", string.find(fs.readFile("default.project.json"), '"src/server/Services/Trickle.luau"', 1, true) ~= nil)

print(string.format("trickle: %d passed, %d failed", passed, failed))
if failed > 0 then error("trickle failed") end
