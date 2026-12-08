--!nonstrict
-- Ticket 18: PerfBudget with fakes (plain Luau). Run: work/bin/luau/luau.exe tools/test_perf_budget.luau
local Perf = require("../src/server/Services/PerfBudget")

local passed, failed = 0, 0
local function check(name, ok)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local function make(over)
	local state = { attrs = {}, warns = {}, logs = {}, counts = 0, waits = {}, spawned = 0, hbLinks = 0, hbLive = 0, mem = 50, parts = 100 }
	local hbFn
	local env = {
		folder = { SetAttribute = function(_, k, v) state.attrs[k] = v end },
		warn = function(s) table.insert(state.warns, s) end,
		log = function(s) table.insert(state.logs, s) end,
		memory = function() return state.mem end,
		entities = function() return { entities = 7, p95StepMs = 4 } end,
		terrain = function() return { Total = 10, Done = 4, Failed = 0 } end,
		count = function() state.counts += 1; return { Instances = 900, Regions = { Forest = state.parts } } end,
		heartbeat = { Connect = function(_, fn)
			hbFn = fn; state.hbLinks += 1; state.hbLive += 1
			return { Disconnect = function() state.hbLive -= 1 end }
		end },
		task = { spawn = function(fn) state.spawned += 1; state.loop = fn end, wait = function(s) table.insert(state.waits, s); if #state.waits >= 3 then state.perf.Alive = false end end },
	}
	for k, v in over or {} do env[k] = v end
	local perf = Perf.new(env)
	state.perf = perf
	state.beat = function(dt) hbFn(dt) end
	return perf, state
end

-- 1. Publishes attributes; heartbeat Hz comes from beats since the last sample.
do
	local perf, s = make()
	perf:Start()
	for _ = 1, 60 do s.beat(1 / 60) end
	perf:Sample()
	check("hz published", s.attrs.HeartbeatHz == 60)
	check("memory + counts published", s.attrs.Mem_TerrainVoxels == 50 and s.attrs.Instances_Map == 900 and s.attrs.Parts_Forest == 100)
	check("terrain + entities published", s.attrs.TerrainDone == 4 and s.attrs.Entities == 7 and s.attrs.StepP95Ms == 4)
end

-- 2. Cadence: counts every COUNT_EVERY samples, log every LOG_EVERY samples.
do
	local perf, s = make()
	for _ = 1, Perf.LOG_EVERY do perf:Sample() end
	check("counts cadence", s.counts == math.ceil(Perf.LOG_EVERY / Perf.COUNT_EVERY))
	check("one log line per LOG_EVERY", #s.logs == 1 and s.logs[1]:find("hb=", 1, true) ~= nil)
end

-- 2b. Overworld.Stats().Failed is the error text: published as 1, never fed to round() as a string.
do
	local perf, s = make({ terrain = function() return { Total = 10, Done = 4, Failed = "boom" } end })
	perf:Sample()
	check("string Failed becomes 1", s.attrs.TerrainFailed == 1)
end

-- 3. Breach warns once per key; Min budget (heartbeat) and per-region parts budget both apply.
do
	local perf, s = make()
	perf:Start()
	s.mem = 250; s.parts = 9000
	for _ = 1, 3 do s.beat(1 / 30) end
	for _ = 1, 4 do perf:Sample() end
	local voxel, hz, parts = 0, 0, 0
	for _, w in s.warns do
		if w:find("Mem_TerrainVoxels", 1, true) then voxel += 1 end
		if w:find("HeartbeatHz", 1, true) then hz += 1 end
		if w:find("Parts_Forest", 1, true) then parts += 1 end
	end
	check("voxel breach once", voxel == 1)
	check("heartbeat breach once", hz == 1)
	check("region parts breach once", parts == 1)
	local quiet, q = make()
	quiet:Sample(); quiet:Sample()
	check("no breach, no warn", #q.warns == 0)
end

-- 4. Loop yields only through task.wait(PERIOD); Stop ends it and disconnects the heartbeat link.
do
	local perf, s = make()
	perf:Start(); perf:Start()
	check("start idempotent", s.spawned == 1 and s.hbLinks == 1)
	s.loop()
	check("waits via task.wait at PERIOD", #s.waits == 3 and s.waits[1] == Perf.PERIOD)
	local p2, s2 = make()
	p2:Start()
	p2:Stop()
	check("stop disconnects", s2.hbLive == 0 and not p2.Alive and #p2.Links == 0)
	s2.loop()
	check("loop exits after stop", #s2.waits == 0 and not next(s2.attrs))
end

-- 5. PerfBudget.count walks one region or root at a time, tallies render load, yields per walk,
--    and keeps scan frames out of HeartbeatHz.
do
	local SUPER = {
		Part = { "BasePart" },
		MeshPart = { "BasePart", "MeshPart" },
		PointLight = { "Light" },
		SpotLight = { "Light" },
		Folder = {},
		Model = {},
	}
	local walks, events = {}, {}
	local function node(class, name, kids, props)
		local n = { Name = name, Kids = kids or {}, ClassName = class }
		for k, v in props or {} do n[k] = v end
		function n:IsA(c)
			if c == class then return true end
			for _, s in SUPER[class] do if s == c then return true end end
			return false
		end
		function n:GetChildren() return self.Kids end
		function n:GetDescendants()
			walks[self.Name] = (walks[self.Name] or 0) + 1
			table.insert(events, "walk")
			local out = {}
			local function rec(x) for _, k in x.Kids do table.insert(out, k); rec(k) end end
			rec(self)
			return out
		end
		return n
	end

	local forest = node("Folder", "Forest", {
		node("Part", "a"),
		node("MeshPart", "b"),
		node("Model", "m", {
			node("MeshPart", "c"),
			node("PointLight", "l", {}, { Shadows = true, Enabled = true }),
		}),
	})
	local lake = node("Folder", "Lake", {
		node("Part", "d"),
		node("SpotLight", "s", {}, { Shadows = true, Enabled = false }),
	})
	local map = node("Folder", "Map_Overworld", { forest, lake })
	local sanctuary = node("Model", "Sanctuary", {
		node("MeshPart", "e"),
		node("PointLight", "p", {}, { Shadows = false, Enabled = true }),
	})
	local arena = node("Folder", "AsuraArenaLighting", {
		node("Part", "anchor", {
			node("PointLight", "f", {}, { Shadows = true, Enabled = true }),
		}),
	})
	local roots = { Map = map, Sanctuary = sanctuary, Arena = arena }

	local c = Perf.count(roots, function() table.insert(events, "yield") end)
	check("the whole map is never walked", walks.Map_Overworld == nil)
	check("each region and root walked once", walks.Forest == 1 and walks.Lake == 1 and walks.Sanctuary == 1 and walks.AsuraArenaLighting == 1)
	check("map instances equal a full walk (9)", c.Instances == 9)
	check("region parts", c.Regions.Forest == 3 and c.Regions.Lake == 1)
	check("map render load", c.Roots.Map.MeshParts == 2 and c.Roots.Map.Lights == 2 and c.Roots.Map.ShadowLights == 1)
	check("sanctuary tallied", c.Roots.Sanctuary ~= nil and c.Roots.Sanctuary.Instances == 2 and c.Roots.Sanctuary.MeshParts == 1 and c.Roots.Sanctuary.ShadowLights == 0)
	check("arena tallied", c.Roots.Arena ~= nil and c.Roots.Arena.Lights == 1 and c.Roots.Arena.ShadowLights == 1)
	check("a yield follows every walk", table.concat(events, ",") == "walk,yield,walk,yield,walk,yield,walk,yield")

	-- Big regions yield inside the walk too (5e-1: Snowfields' 12k instances landed in one frame).
	local savedChunk = Perf.CHUNK
	check("chunk default keeps a frame small", savedChunk == 2000)
	Perf.CHUNK = 2
	table.clear(events)
	local chunked = Perf.count({ Map = node("Folder", "Map_Overworld", { forest }) }, function() table.insert(events, "yield") end)
	check("a region over CHUNK yields every CHUNK instances", table.concat(events, ",") == "walk,yield,yield,yield")
	check("chunked tally equals one pass", chunked.Regions.Forest == 3 and chunked.Roots.Map.MeshParts == 2 and chunked.Roots.Map.ShadowLights == 1 and chunked.Instances == 6)
	-- Edges: a region of exactly CHUNK items yields once; an empty region once; a CHUNK under 1 still finishes.
	Perf.CHUNK = 5
	table.clear(events)
	Perf.count({ Map = node("Folder", "Map_Overworld", { forest }) }, function() table.insert(events, "yield") end)
	check("a region of exactly CHUNK instances yields once", table.concat(events, ",") == "walk,yield")
	table.clear(events)
	local empty = Perf.count({ Map = node("Folder", "Map_Overworld", { node("Folder", "Empty") }) }, function() table.insert(events, "yield") end)
	check("an empty region walks once and yields once", table.concat(events, ",") == "walk,yield" and empty.Regions.Empty == 0)
	Perf.CHUNK = 0
	table.clear(events)
	local zero = Perf.count({ Map = node("Folder", "Map_Overworld", { forest }) }, function() table.insert(events, "yield") end)
	check("a CHUNK of 0 is treated as 1 and finishes", #events == 6 and zero.Regions.Forest == 3)
	Perf.CHUNK = savedChunk

	local none = Perf.count({})
	check("missing roots are fine", none.Instances == 0 and next(none.Roots) == nil)

	local perf, s
	perf, s = make({
		count = function()
			s.beat(2)
			s.beat(2)
			return Perf.count(roots)
		end,
	})
	perf:Start()
	for _ = 1, 60 do s.beat(1 / 60) end
	perf:Sample()
	s.beat(5)
	for _ = 1, 60 do s.beat(1 / 60) end
	perf:Sample()
	check("scan frames stay out of HeartbeatHz", s.attrs.HeartbeatHz == 60)
	check(
		"render load published",
		s.attrs.Instances_Map == 9
			and s.attrs.MeshParts_Map == 2
			and s.attrs.ShadowLights_Map == 1
			and s.attrs.Instances_Sanctuary == 2
			and s.attrs.Lights_Sanctuary == 1
			and s.attrs.ShadowLights_Arena == 1
			and s.attrs.CountMs ~= nil
	)
	check("no breach warnings on scan sample", #s.warns == 0)
end

print(string.format("perf budget: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_perf_budget failed") end
