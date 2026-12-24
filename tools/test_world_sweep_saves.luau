--!nonstrict
-- The once-a-second pass over the players (WorldService.sweepSessions). Progress is saved before any story extra runs,
-- and one player's fault costs neither them their save nor the players after them their turn. The Abbot's flashback is
-- switched off. The real functions are cut from WorldService and run here.
-- Run from the project root: python3 tools/lune_compat.py tools/test_world_sweep_saves.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Kit = require("../src/shared/AbbotFlashback")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else "")) end
end
local world = (fs.readFile("src/server/Services/WorldService.luau"):gsub("\r\n", "\n"))
local function body(head: string): string
	local first = assert(string.find(world, head, 1, true), head)
	return string.sub(world, first, assert(string.find(world, "\nend\n", first, true)) + 4)
end

-- A world with the real pass, the real flashback step and stand-ins that can be told to fail.
type Setup = { [string]: any }
local function build(setup: Setup)
	local w = { Log = {}, Warned = {}, Cast = 0, Read = 0, sessions = {} }
	local function step(name: string)
		return function(s: any)
			table.insert(w.Log, name .. s.UserId)
			if setup.Fail == name and (setup.Who == nil or setup.Who == s.UserId) then error((setup.Say or "test fault") .. " in " .. name) end
		end
	end
	local Flashback = setmetatable({ due = function() return setup.Due == true end, stageCast = function() w.Cast += 1 end,
		Enabled = if setup.Enabled ~= nil then setup.Enabled else Kit.Enabled }, { __index = Kit })
	local env = setmetatable({
		sessions = w.sessions, FLUSH_INTERVAL = 20, Flashback = Flashback, warn = function(text) table.insert(w.Warned, text) end,
		entityPosition = function(id) if setup.Fail == "position" and setup.Who == id then error("no body") end; return { X = 0, Y = 0, Z = 0 } end,
		World = { regionAt = function() return "Here" end }, discover = step("discover"), hearth = step("hearth"),
		flush = function(s) s.LastFlush = setup.Clock; step("save")(s) end,
		WorldService = { ReadFind = function() w.Read += 1; return "Read" end },
	}, { __index = _G })
	local source = body("local function flashback(")
		.. (if string.find(world, "local function guarded(", 1, true) then body("local function guarded(") else "")
		.. body("local function sweepSessions(") .. "\nreturn sweepSessions"
	w.Sweep = luau.load(source, { environment = env })()
	for id = 1, 3 do
		w.sessions[id] = { UserId = id, Leaving = false, LastFlush = 0, Bosses = { [Kit.Boss] = true }, Discoveries = {}, Region = "",
			Player = { SetAttribute = function(_, name) if name == Kit.Attribute then w["Told" .. id] = name end end } }
	end
	return w
end
local function saved(w: any): string
	local out = ""
	for _, line in w.Log do if string.sub(line, 1, 4) == "save" then out ..= string.sub(line, 5) end end
	return out
end

do
	local w = build({ Clock = 100 })
	local ok, problem = pcall(w.Sweep, 100)
	check("an ordinary pass runs", ok, problem)
	check("every player is saved", saved(w) == "123", saved(w))
	for id = 1, 3 do
		local save, extra = table.find(w.Log, "save" .. id), table.find(w.Log, "discover" .. id)
		check("player " .. id .. ": saved before any story extra", save and extra and save < extra, table.concat(w.Log, " "))
		check("player " .. id .. ": the extras still run", extra and table.find(w.Log, "hearth" .. id) ~= nil)
	end
	table.clear(w.Log); w.Sweep(110)
	check("not saved again before the interval", saved(w) == "", saved(w))
	w.sessions[2].Leaving = true; table.clear(w.Log); w.Sweep(200)
	check("a leaving player is left alone", saved(w) == "13", saved(w))
end
for _, name in { "discover", "hearth", "position", "save" } do
	local setup: Setup = { Clock = 100, Fail = name, Who = 1 }
	local w = build(setup)
	local ok, problem = pcall(w.Sweep, 100)
	check(name .. " fails for one player: the pass goes on", ok, problem)
	check(name .. " fails for one player: everyone is saved", saved(w) == "123", saved(w))
	check(name .. " fails for one player: the others get their extras", table.find(w.Log, "hearth2") and table.find(w.Log, "hearth3"))
	check(name .. " fails: it is reported", #w.Warned >= 1 and string.find(w.Warned[1], "1", 1, true) ~= nil, w.Warned[1])
	local before = #w.Warned
	for clock = 101, 145 do setup.Clock = clock; pcall(w.Sweep, clock) end -- long enough for two more saves
	if name == "save" then check("the failing save was tried again", select(2, string.gsub(saved(w), "1", "")) >= 3, saved(w)) end
	check(name .. " fails every second: reported once, not every second", #w.Warned == before and before >= 1, #w.Warned)
	if name == "discover" then
		check("one extra fails: the same player's other extras still run", table.find(w.Log, "hearth1") ~= nil)
		setup.Say = "another fault"; w.Sweep(146)
		check("a different fault in the same step is reported too", #w.Warned == before + 1, #w.Warned)
		setup.Fail = nil; w.Sweep(147); setup.Fail = name; w.Sweep(148)
		check("a fault that comes back after the step worked is reported again", #w.Warned == before + 2, #w.Warned)
	end
end
do -- the fault that was live: beaten Anselm, scene unseen, standing by the temple stair
	local w = build({ Clock = 100, Due = true })
	local ok, problem = pcall(w.Sweep, 100)
	check("at the temple stair: no error", ok and #w.Warned == 0, problem or w.Warned[1])
	check("at the temple stair: everyone is saved", saved(w) == "123", saved(w))
	for clock = 101, 110 do pcall(w.Sweep, clock) end
	check("the flashback is off: no cast, nothing marked seen, no player told", Kit.Enabled == false and w.Cast == 0 and w.Read == 0
		and w.Told1 == nil and w.Told2 == nil)
end
do -- the switch still works, so the scene can come back
	local w = build({ Clock = 100, Due = true, Enabled = true })
	w.Sweep(100)
	check("switched on: it waits first", w.Read == 0 and w.Cast == 3, w.Read)
	for clock = 101, 105 do w.Sweep(clock) end
	check("switched on: then it plays", w.Told1 == Kit.Attribute and #w.Warned == 0, w.Warned[1])
end
do
	local step = assert(string.find(world, "sweepSessions(os.clock())", 1, true), "the step calls the pass")
	local gates = assert(string.find(world, "\t\t\tupdateGates()", 1, true))
	check("a fault in the gates cannot stop the saves either: the pass comes first in the step", step < gates)
end
print(string.format("world sweep saves: %d passed, %d failed", passed, failed))
if failed > 0 then error("world sweep saves failed") end
