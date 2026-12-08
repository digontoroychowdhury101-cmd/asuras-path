--!nonstrict
-- Court Landmark shells land off the boot path (perf-lag, 5e-2, 9 Dec 2026). BossArenas.dressCourt placed Wu's Starless
-- Observatory pieces through VesperholdKit.place inside WorldService.Start, and that call waits on LoadAsset and
-- CreateMeshPartAsync: the server boot took 15.6 s (5e-1: 0.49 s) and held AsuraReady. Each shell now lands on its own
-- thread. This loads the real BossArenas with a stub kit whose place() yields until the test resumes it, and checks:
--   * dressCourt returns, with every primitive built and visible, before any place() call resumes;
--   * a shell that lands on a live court is parented to it and hides its primitive (the primitive stays the collider);
--   * a shell that lands after its court was destroyed (Arenas.build replaces the folder) is destroyed, not parented;
--   * a place() that errors leaves the primitive visible and warns once;
--   * the kit is required on the shell's thread, not on dressCourt's.
-- Run from the project root: python3 tools/lune_compat.py tools/test_court_shells.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Instance, Vector3, CFrame, Enum, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Enum, roblox.Color3

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

-- Two plain pieces and two Landmark pieces for one court (the shape Overworld.courtDressing returns).
local function piece(name: string, landmark: string?): any
	return {
		Name = name, Size = { 8, 6, 8 }, At = { X = 0, Y = 3, Z = 0, Yaw = 0 }, Color = { 120, 110, 100 },
		Material = "Slate", Solid = true, Landmark = landmark,
	}
end
local PIECES = { piece("Plinth"), piece("PierA", "Observatory_Pier"), piece("Rim"), piece("PierB", "Observatory_RibBroken") }

-- The stub kit: place() parks its thread until the test resumes it with a result.
local parked: { { Co: thread, Name: string } } = {}
local kitRequiredOn: thread? = nil
local KIT_SOURCE = { Name = "VesperholdKit" }
local Kit = {}
function Kit.place(name: string, _foot: any, _scale: any, _opts: any)
	table.insert(parked, { Co = coroutine.running(), Name = name })
	local outcome = coroutine.yield()
	if outcome == "error" then error("asset load failed") end
	local shell = Instance.new("Model")
	shell.Name = name
	return shell
end

local warnings: { string } = {}
local spawned = 0
local env = {
	game = {
		GetService = function(_, n)
			if n == "ReplicatedStorage" then return { AsurasPath = { Shared = {} } } end
			return {}
		end,
	},
	script = { Parent = { VesperholdKit = KIT_SOURCE } },
	require = function(target)
		if target == KIT_SOURCE then
			kitRequiredOn = coroutine.running()
			return Kit
		end
		-- Every other dependency: only Overworld.courtDressing and Narrative.Carvings are reached by dressCourt.
		return setmetatable({ courtDressing = function() return PIECES end, Carvings = {} }, { __index = function() return {} end })
	end,
	Instance = Instance, Enum = Enum, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, typeof = typeof,
	warn = function(...) table.insert(warnings, table.concat({ ... }, " ")) end,
	-- A spawn that runs its function at once, as task.spawn does, so a yield inside it hands control straight back.
	task = {
		spawn = function(f, ...)
			spawned += 1
			local co = coroutine.create(f)
			local ok, err = coroutine.resume(co, ...)
			if not ok then error(err) end
			return co
		end,
	},
}
local source = fs.readFile("src/server/Services/BossArenas.luau")
local Arenas = luau.load(source, { debugName = "BossArenas", environment = setmetatable(env, { __index = _G }) })()
check("BossArenas exports dressCourt for this suite", type(Arenas.dressCourt) == "function")

local function resume(entry, outcome)
	local ok, err = coroutine.resume(entry.Co, outcome)
	if not ok then error(err) end
end
local function primitive(model, name) return model:FindFirstChild(name) end

-- 1. dressCourt returns before any shell lands.
local folder = Instance.new("Folder")
local mainThread = coroutine.running()
local model = Arenas.dressCourt(folder, "Wu")
check("dressCourt returned a court model in the folder", model ~= nil and model.Parent == folder and model.Name == "WuCourt")
check("both Landmark pieces asked the kit, on their own threads", #parked == 2 and spawned == 2)
check("dressCourt returned while both place() calls were still parked",
	#parked == 2 and coroutine.status(parked[1].Co) == "suspended" and coroutine.status(parked[2].Co) == "suspended")
check("the kit was required on a shell thread, not dressCourt's", kitRequiredOn ~= nil and kitRequiredOn ~= mainThread)
local allBuilt = true
for _, p in PIECES do
	local part = primitive(model, p.Name)
	if not part or part.Transparency ~= 0 then allBuilt = false end
end
check("every primitive is built and visible before its shell lands", allBuilt)
check("no shell is in the court before place() resumes", model:FindFirstChild("Observatory_Pier") == nil)

-- 2. A shell that lands on a live court.
resume(parked[1], "ok")
local pierA = primitive(model, "PierA")
check("a landed shell is parented to its court", model:FindFirstChild("Observatory_Pier") ~= nil)
check("a landed shell hides its primitive", pierA.Transparency == 1 and pierA.CastShadow == false)
check("the hidden primitive stays in the court as the collider", pierA.Parent == model and pierA.CanCollide == true)
check("the other primitive stays visible while its shell is still loading", primitive(model, "PierB").Transparency == 0)

-- 3. A shell that lands after the court was destroyed (Arenas.build destroys and rebuilds the folder).
folder:Destroy()
resume(parked[2], "ok")
check("the court was destroyed before the late shell landed", model.Parent == nil)
check("a shell that lands after a rebuild is not parented to the dead court", model:FindFirstChild("Observatory_RibBroken") == nil)
local lateShell = nil
for _, d in folder:GetDescendants() do if d.Name == "Observatory_RibBroken" then lateShell = d end end
check("and not left anywhere in the old folder", lateShell == nil)

-- 4. A place() that errors: the primitive stays visible and the error is reported once.
table.clear(parked)
local folder2 = Instance.new("Folder")
local model2 = Arenas.dressCourt(folder2, "Wu")
check("a second court asks the kit again for its two shells", #parked == 2)
resume(parked[1], "error")
check("a failed shell leaves its primitive visible", primitive(model2, "PierA").Transparency == 0)
check("a failed shell warns once, naming the piece", #warnings == 1 and string.find(warnings[1], "Observatory_Pier", 1, true) ~= nil)
resume(parked[2], "ok")
check("the court's other shell still lands", model2:FindFirstChild("Observatory_RibBroken") ~= nil)

-- 6. No kit beside BossArenas (as in suites that build every arena): no thread is started, the primitives stay visible.
local bare = table.clone(env)
bare.script, bare.task = { Parent = {} }, nil
local ArenasBare = luau.load(source, { debugName = "BossArenas (no kit)", environment = setmetatable(bare, { __index = _G }) })()
local okBare, model3 = pcall(ArenasBare.dressCourt, Instance.new("Folder"), "Wu")
check("with no kit, dressCourt builds the court without a task library", okBare and model3 ~= nil and model3:FindFirstChild("PierA") ~= nil)
check("with no kit, the Landmark primitives stay visible", okBare and model3:FindFirstChild("PierA").Transparency == 0)

-- 5. The source keeps the kit call off dressCourt's thread.
local body = string.match(source, "local function dressCourt%(.-\nend\n")
check("dressCourt itself no longer calls the kit", body ~= nil and string.find(body, "LandmarkKit.place", 1, true) == nil
	and string.find(body, "LandmarkKit =", 1, true) == nil
	and string.find(body, "landShell(model, p, piece.Landmark, foot, scale)", 1, true) ~= nil)
check("landShell runs on task.spawn", string.find(string.match(source, "local function landShell%(.-\nend\n") or "", "task.spawn(function()", 1, true) ~= nil)

print(string.format("test_court_shells: %d passed, %d failed", passed, failed))
if failed > 0 then
	require("@lune/process").exit(1)
end
