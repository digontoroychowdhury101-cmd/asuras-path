--!nonstrict
-- The new hit looks stay behind AsuraNewHitLooks: unset, every hit, parry, spell and rage draws today's shapes; set, each
-- goes to HitLooks once and draws none of them. Looks themselves are seen in tools/qa/vfx_preview/hits.luau.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local V3 = require("@lune/roblox").Vector3
local C3 = require("@lune/roblox").Color3
local passed, failed = 0, 0
local function check(name, ok) if ok then passed += 1 else failed += 1; print("  FAIL " .. name) end end
local on, old, new, ash = false, 0, {}, false
local hits = { on = function() return on end }
for _, name in { "hit", "parry", "surge", "ground", "vanish", "deathblow" } do hits[name] = function(...) table.insert(new, { name, ... }) end end
local geometry = setmetatable({}, { __index = function() return function() old += 1 end end })
local function load(name)
	local parent = { SanguineGeometry = geometry, HitLooks = hits, BladeSmear = { on = function() return false end }, CombatSurfaces = { bloodless = function() return ash end } }
	return luau.load(fs.readFile("src/client/Controllers/" .. name .. ".luau"), { debugName = name, environment = { script = { Parent = parent },
		require = function(m) return m end, Vector3 = V3, Color3 = C3, CFrame = require("@lune/roblox").CFrame } })()
end
local combat, magic = load("SanguineCombat"), load("SanguineMagic")
local ctx = {}
function ctx:Group() return {} end
function ctx:Emit() old += 1 end
local at, way = V3.new(0, 3, 0), V3.new(0, 0, -1)
local calls = {
	hit = function() combat.hit(ctx, at, true, false, way) end,
	block = function() combat.hit(ctx, at, false, true, way) end,
	parry = function() combat.parry(ctx, at, way) end,
	rage = function() magic.phase(ctx, at, 9) end,
	death = function() magic.death(ctx, at) end,
	foeground = function() magic.impact(ctx, at, 9) end,
	cast = function() magic.spell(ctx, at, nil, "CrimsonFlame", false) end,
	thrownback = function() magic.spell(ctx, at, nil, nil, true, true) end,
}
local goes = { hit = "hit", block = "hit", parry = "parry", rage = "surge", death = "surge", thrownback = "parry" }
for name, call in calls do
	on, old, new = false, 0, {}
	call()
	check(name .. " draws today's look with the switch unset", old > 0 and #new == 0)
	on, old, new = true, 0, {}
	call()
	check(name .. " draws only the new look with it set", old == 0 and #new == (if goes[name] then 1 else 0) and (not goes[name] or new[1][1] == goes[name]))
end
on, new = true, {}
combat.hit(ctx, at, false, true, way)
check("a block says it is one, and which way the blow came", new[1][6] == true and new[1][4] == way)
combat.hit(ctx, at, false, nil)
check("a hit with no direction still draws", new[2][4] ~= nil and new[2][6] == false)
local source = string.gsub(fs.readFile("src/client/Controllers/HitLooks.luau"), "\r\n", "\n")
on, old, new, ash = false, 0, {}, true
combat.deathblow(ctx, at, way)
check("without blood the finishing blow is light and dust, with no old spark under it", old == 0 and #new == 1 and new[1][1] == "deathblow")
ash = false
do -- a blow that lands is always shown: with every group taken the oldest blow gives way, and nothing else does
	local from = assert(string.find(source, "local function room", 1, true))
	local room = luau.load(string.sub(source, from, assert(string.find(source, "\nend\n", from, true)) + 4) .. "return room")()
	local full = { Groups = {}, Names = {} }
	function full:Group(name)
		local n = 0
		for _ in self.Groups do n += 1 end
		if n >= 4 then return nil end
		local group = { Name = name }
		self.Groups[group] = { Until = 100 + n }
		return group
	end
	function full:Drop(group) self.Groups[group] = nil end
	local parry = full:Group("ParryLook")
	local first = room(full)
	for _ = 1, 2 do room(full) end
	local fifth = room(full)
	check("with no room left a new blow takes the oldest one's place", fifth ~= nil and full.Groups[first] == nil and full.Groups[parry] ~= nil)
	for group in table.clone(full.Groups) do full:Drop(group) end
	for _ = 1, 4 do full:Group("ParryLook") end
	check("a blow never pushes out anything but a blow", room(full) == nil)
end
do -- impact frames: Hits.frames, read out of the shipped file and run on a clock
	local R = require("@lune/roblox")
	local clock, switch, calm, step, left, looks = 0, true, false, nil, 0, {}
	local yes = {} -- when a large flash was allowed; the real count is EffectsPreference's (test_photosensitivity)
	local camera = { CFrame = R.CFrame.lookAt(V3.new(0, 6, 12), V3.new(0, 3, 0)), FieldOfView = 70 }
	local function part(_, name, color, size, cframe) local p = R.Instance.new("Part"); p.Name, p.Color, p.Size, p.CFrame = name, color, size, cframe; p.Parent = left; return p end
	local env = { Hits = {}, rgb = C3.fromRGB, BONE = C3.fromRGB(255, 240, 216), GOLD = C3.new(1, 0.7, 0.3), EMBER = C3.new(0.8, 0.4, 0.1), ASH = C3.new(0.1, 0.1, 0.1), TEX = { Streak = "torn" },
		Vector2 = R.Vector2, Vector3 = V3, Color3 = C3, CFrame = R.CFrame, Instance = R.Instance, Enum = R.Enum, ColorSequence = R.ColorSequence,
		between = function(a, b) return (a + b) / 2 end, either = function() return 1 end,
		Workspace = { CurrentCamera = camera, GetAttribute = function(_, name) return if name == "AsuraImpactFrames" then switch else nil end },
		Comfort = { reducedFlashes = function() return calm end, mayFlash = function() table.insert(yes, clock); return #yes <= 3 end },
		RunService = { RenderStepped = { Connect = function(_, f) step = f; return { Disconnect = function() step = nil end } end } },
		alone = function() left = R.Instance.new("Folder"); return { Trove = { left }, Bag = { Folder = left } } end,
		Kit = { part = part, add = function(t, item) table.insert(t, item); return item end, clean = function(t) for _, item in t do if item == left then item:Destroy() else item:Disconnect() end end end },
		Fx = { arrived = function() return true end, strip = function(host) table.insert(looks, host); return { Beam = {} } end, lens = function() end } }
	local a = assert(string.find(source, "local PICTURES", 1, true))
	local _, b = string.find(source, "\nend\n", assert(string.find(source, "function Hits.frames", a, true)), true)
	local frames = luau.load(string.sub(source, a, b) .. "return Hits.frames", { environment = env })()
	local one, two = R.Instance.new("Model"), R.Instance.new("Model")
	-- how long each picture stood, in pictures drawn on the screen, at so many a second
	local function play(kind: string, rate: number, at: any?)
		looks, yes = {}, {}
		frames(kind, at or V3.new(0, 4, 0), V3.new(1, 0.3, -1).Unit, one, two)
		local stood, last, seconds = {}, nil, 0
		while step do
			local sheet = left:FindFirstChild("Sheet")
			if sheet ~= last then table.insert(stood, { Dark = sheet.Color.R < 0.2, Whole = sheet.Transparency == 0, N = 0, Bodies = 0, Shape = nil }); last = sheet end
			local now = stood[#stood]
			now.N += 1
			now.Bodies = 0
			for _, d in sheet:GetChildren() do if d.ClassName == "Highlight" then now.Bodies += 1; now.Shape = d.FillColor.R < 0.2 end end
			clock += 1 / rate; seconds += 1 / rate
			step(1 / rate)
			assert(seconds < 3, "it never ends")
		end
		return stood, seconds
	end
	switch = false
	check("no impact frame while the switch is off", #play("Great", 60) == 0)
	switch, calm = true, true
	check("and none with Reduced flashes", #play("Great", 60) == 0)
	calm = false
	check("nor for a blow behind the player's view", #play("Parry", 60, V3.new(0, 6, 40)) == 0)
	local parry, heavy, great, long = play("Parry", 60), play("Heavy", 60), nil, nil
	great, long = play("Great", 60)
	check("one picture for a parry and a heavy blow, only round the blow", #parry == 1 and #heavy == 1 and not parry[1].Whole and not heavy[1].Whole)
	check("three for a great one, over the whole screen, and a quarter of a second for all of it", #great == 3 and great[1].Whole and great[3].Whole and long < 0.25, long)
	check("dark, pale, dark: one way up and one way back", great[1].Dark and not great[2].Dark and great[3].Dark)
	local seen = true
	for _, p in { parry[1], heavy[1], great[1], great[2], great[3] } do seen = seen and p.Bodies == 2 and p.Shape ~= p.Dark end
	check("both bodies stand out against every picture, so whoever strikes stays in sight", seen)
	local slow = play("Great", 12)
	check("on a slow PC every picture is still drawn once", #slow == 3 and slow[1].N >= 1 and slow[2].N >= 1 and slow[3].N >= 1)
	check("and nothing is left", step == nil and left.Parent == nil and #left:GetChildren() == 0)
	env.Comfort.mayFlash = function() return false end
	check("with three large flashes in this second already, none is drawn", #play("Great", 60) == 0 and #looks == 0)
end
-- Young children play this: nothing a blow draws is the colour of blood. Ember and brown are fine, a red with little else in it is not.
local bloody = {}
for _, part in { { "local function husk", "function Hits.parry" }, { "function Hits.bleed", "\nend\n" }, { "function Hits.rally", "\nend\n" } } do
	local a = assert(string.find(source, part[1], 1, true), part[1])
	local text = string.sub(source, a, assert(string.find(source, part[2], a, true)))
	if string.find(text, "CRIMSON", 1, true) then table.insert(bloody, part[1] .. " CRIMSON") end
	for r, g, b in string.gmatch(text, "rgb%((%d+), (%d+), (%d+)%)") do
		if tonumber(r) > 60 and tonumber(r) > 2.6 * math.max(tonumber(g), tonumber(b)) then table.insert(bloody, part[1] .. " " .. r .. "," .. g .. "," .. b) end
	end
end
check("no blow, bleed or rally is drawn in blood red " .. table.concat(bloody, "; "), #bloody == 0)
check("the old spray and stain stop when the new looks are on", string.find(fs.readFile("src/client/Controllers/GameFeelController.luau"), "not shown and not Hits.on() then self.Vfx:blood", 1, true) ~= nil)
-- The camera's answer to a blow that lands near the player (Hits.landing), read out of the shipped file.
local from, to = string.find(source, "local BLOWS", 1, true), string.find(source, "\nreturn table.freeze(Hits)", 1, true)
local landing = luau.load("local Hits = {}\n" .. string.sub(source, from, to) .. "\nreturn Hits.landing", { environment = { Vector3 = V3, typeof = require("@lune/roblox").typeof or typeof } })()
local function boss(kind, x, cue) return landing({ Kind = cue or "BossStrike", Data = { kind = kind, x = x, y = 0, z = 0, radius = 20 } }, V3.new(0, 0, 0)) end
local near, hard = boss("Tail", 2)
local far, soft = boss("Tail", 30)
check("a boss's blow beside you pushes the camera, less from further off", near ~= nil and far ~= nil and hard > soft and soft > 0 and hard <= 1)
check("one across the arena does not", (boss("Tail", 90)) == nil)
check("a wave that runs 240 studs shakes nobody 150 away", (landing({ Kind = "BossHazard", Data = { kind = "Shockwave", x = 150, y = 0, z = 0, radius = 240 } }, V3.new(0, 0, 0))) == nil)
check("a ritual or a breath is no single blow", (boss("Ritual", 2, "BossHazard")) == nil and (boss("Breath", 2, "BossHazard")) == nil)
local function skarn(stage, move) return (landing({ Kind = "BossHazard", Data = { kind = "Leap", move = move, stage = stage, x = 1, y = 0, z = 0, radius = 20 } }, V3.new(0, 0, 0))) ~= nil end
check("Skarn's warning mark moves nothing, his blow does, his approved thunder never", not skarn("mark", "Orbit") and skarn("strike", "Orbit") and not skarn("strike", "DescendingThunder"))
local function spell(kind, id) return (landing({ Kind = kind, Data = { spell = id, position = V3.new(1, 0, 0) } }, V3.new(0, 0, 0))) ~= nil end
check("a thrown line kicks once, as it leaves the hand", spell("SpellRelease", "FissureSlam") and not spell("SpellPulse", "FissureSlam"))
check("every other spell kicks when it lands, not at the release", spell("SpellPulse", "EmberCataclysm") and not spell("SpellRelease", "EmberCataclysm"))
check("the two sky spells keep their own shake", not spell("SpellPulse", "CelestialSupernova") and not spell("SpellPulse", "BlazingSunAwakening"))
check("a cue with nothing in it is ignored", (landing({ Kind = "BossStrike" }, V3.new(0, 0, 0))) == nil)
-- Every look for real, undrawn: the viewer's own jobs run on the shim from the cue to the last ember, and nothing is left behind.
local function sources(folder)
	return setmetatable({}, { __index = function(_, name) local ok, text = pcall(fs.readFile, folder .. "/" .. name .. ".luau"); return if ok then text else nil end })
end
local JOBS = {
	{ "hits", { LIST = { "launch", "dodge", "slip", "essence", "finisher", "turning", "tatters", "snatch", "rift", "bleed", "burning" } } }, { "hits", {} },
	{ "hits", { LIST = { "deathblow", "thrust", "heavythrust", "blunt", "heavyblunt", "notice", "winded", "opened", "fallen", "rally", "bead", "LevelUp", "EssenceRecovered", "MaterialFound", "HealComplete" } } }, { "arts", { LIST = { "Unarmed", "Jian", "Dao", "Guandao", "Odachi" } } }, { "arts", { LIST = { "TwinDaggers", "ChainScythe", "Catalyst", "IronBullMaul", "SeventhClapper" } } },
	{ "boss_impacts", { MOVE = "WorldTremor" } }, { "boss_impacts", { MOVE = "HeaveStone" } }, { "boss_impacts", { MOVE = "MeteorPounce" } }, { "boss_impacts", { MOVE = "Encase" } },
	{ "wu", {} }, { "wyrm", {} }, { "wyrm", { MOVES = { { "Arrival", 14, 360, 0.3 } } } },
}
for _, entry in JOBS do
	local job, settings = entry[1], entry[2]
	local left: string? = nil
	local ok, err = pcall(function()
		local run = luau.load(fs.readFile("tools/qa/vfx_preview/" .. job .. ".luau"), { debugName = job, environment = settings })()
		luau.load(fs.readFile("tools/qa/vfx_preview/preview.luau"), { debugName = "preview", environment = { __JOB = function(w) return run(w) + 2 end, __CAM = { 0, 6, 14, 0, 3, 0 }, require = function() return require("./roblox_shim") end,
			__SOURCES = { Shared = sources("src/shared"), Simulation = sources("src/simulation"), Controllers = sources("src/client/Controllers") },
			print = function(line) left = left or string.match(line, "^LEFT (%d+)$") end } })()
	end)
	local label = job .. " " .. (settings.MOVE or (settings.LIST and "small looks") or (settings.MOVES and settings.MOVES[1][1]) or "")
	if not ok then print("  " .. label .. ": " .. tostring(err)) end
	check(label .. " plays to its end and leaves nothing (" .. tostring(left) .. ")", ok and left == "0")
end

print(string.format("hit looks: %d passed, %d failed", passed, failed))
if failed > 0 then error("failed") end
