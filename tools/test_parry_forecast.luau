--!nonstrict
-- Lune test: the blades may only be shown meeting (ParryClash.sure, on the player's machine) when the server then calls it a parry. The server is the real
-- CharacterService out of test_fight_clock's stand-ins; the press goes down at every moment round the blow, at any place of the fight's clock between two ticks.
-- Not modelled: a way to the server that is longer than half the ping it reports, beyond one frame.
-- Run: python3 tools/lune_compat.py tools/test_parry_forecast.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local LUNE = { ["@lune/fs"] = fs, ["@lune/luau"] = luau, ["@lune/roblox"] = require("@lune/roblox") }
local Tempo = require("../src/simulation/Tempo")
local Combat = require("../src/simulation/CombatRules")
local Schema = require("../src/simulation/MoveSchema")
local Posture = require("../src/shared/CombatSettings").Posture
local TICK = Tempo.TickSeconds
local function between(path, from, to)
	local text = string.gsub(fs.readFile(path), "\r", "")
	local a = assert(string.find(text, from, 1, true), path .. ": no " .. from)
	return string.sub(text, a, assert(string.find(text, to, a, true), path .. ": no " .. to) - 1)
end
local sure = luau.load("local Rules, Tempo = ...\n" .. between("src/client/Controllers/ParryClash.luau", "local SURE, GRACE = ", "-- After every other writer of joints") .. "\nreturn sure", { debugName = "sure" })(Combat, Tempo)
local PLAYER, FOE = 7, -1000001
local counted = nil -- when the server says the swing met the player
local watched = setmetatable({ resolveHit = function(attacker, defender, now, contact, ...) counted = contact.At; return Combat.resolveHit(attacker, defender, now, contact, ...) end }, { __index = Combat })
local server = luau.load(between("tools/test_fight_clock.luau", "local fs = ", "-- The frames of a run") .. "\nreturn server", { debugName = "server", environment = { require = function(m) return LUNE[m] or if string.match(m, "CombatRules$") then watched else require(m) end } })()

local passed, failed = 0, 0
local function check(ok, message)
	if ok then passed += 1 else failed += 1; print("FAIL " .. message) end
end

-- The foe swings every 1.2 s; the n-th swing is answered `answers[n]` ms before it counts. Returns one row for each: the press, the blow's moment, was it parried.
-- The first swing goes unanswered: it shows how long after its button the swing counts.
local function fight(ping, fps, late, phase, answers, head)
	local w = server(ping)
	w.real += phase
	if head then w.player.Fighter.Injuries.Head = head end
	local rows, row, takes, nextAt, sent, seq = {}, nil, nil, w.Service.Now() + 0.25, true, 0
	w.Service.OnStep(function(now)
		if row and not takes and counted then takes = counted - row.Begun end
		if now < nextAt or #rows > #answers then return end
		nextAt = now + 1.2
		counted, sent = nil, false
		row = { Begun = now, Parried = false }
		if #rows > 0 then row.Moment = now + takes; row.Press = row.Moment - answers[#rows] / 1000; row.Early = answers[#rows] end
		table.insert(rows, row)
		w.Service.PushIntent(FOE, "Light")
	end)
	w.Service.Subscribe(function(event) if event.Kind == "DeflectSpark" then row.Parried = true end end)
	local function receive()
		if row and row.Press and not sent and row.Press + ping / 2 <= w.real then
			sent = true
			seq += 1
			w.player.LastSeq = seq - 1
			w.intent:Fire(w.player.Player, { seq = seq, action = "Deflect", time = row.Press })
		end
	end
	for _ = 1, math.ceil((#answers + 1.3) * 1.2 * fps) do
		w.real += 1 / fps
		if not late then receive() end
		w.beat(1 / fps)
		if late then receive() end
		if row and row.Moment and counted then row.Off = counted - row.Moment end
	end
	table.remove(rows, 1)
	return rows
end

local base = Posture.DeflectWindow
local EDGES = { -18, -10, -6, -3, 0, 3, 5, 7, 12, 30, 50, 65, 80, 88, 92, 96, 99, 102, 105, 108, 111, 115 } -- ms before the blow: close together where the answer turns
for _, ping in { 0.03, 0.15, 0.3 } do
	for _, fps in { 60, 30 } do
		local lies, first, real, dark, blind, off = 0, "", 0, 0, 0, 0
		for step = 0, 2 do
			local phase = (step + 0.37) / 3 * TICK
			for _, late in { false, true } do
				for _, r in fight(ping, fps, late, phase, EDGES) do
					local shown = sure(r.Press, r.Moment, 0, base, ping)
					off = math.max(off, math.abs(r.Off or 9))
					if r.Parried then real += 1; if not shown then dark += 1; if r.Early >= 7 and r.Early <= 80 then blind += 1 end end end
					if shown and not r.Parried then lies += 1; first = string.format("%d ms before it, phase %.1f ms%s", r.Early, phase * 1000, if late then ", after the beat" else "") end
				end
			end
		end
		local name = string.format("%d ms ping, %d a second", ping * 1000, fps)
		check(off < 1e-3, string.format("%s: a swing counted %.1f ms beside its moment", name, off * 1000))
		check(lies == 0, string.format("%s: shown and denied %d times, once %s", name, lies, first))
		check(real > 40 and (ping > 0.16 or blind == 0), string.format("%s: %d of %d parries in the middle of the window not shown", name, blind, real))
		print(string.format("  %s: %d parried, %d of them at the edges without the picture", name, real, dark))
	end
end
-- A hurt head narrows the server's window; the forecast narrows with it.
do
	local span, lies, wide = Schema.headDeflectWindow("Severe"), 0, 0
	for _, r in fight(0.06, 60, false, 0.004, { 40, 55, 65, 70, 75, 80, 85, 90, 100 }, "Severe") do
		if not r.Parried and sure(r.Press, r.Moment, 0, span, 0.06) then lies += 1 end
		if not r.Parried and sure(r.Press, r.Moment, 0, base, 0.06) then wide += 1 end
	end
	check(lies == 0 and wide > 0, string.format("with a hurt head: shown and denied %d times (with the whole window %d)", lies, wide))
end
-- The third quick press only guards, whatever its time.
check(not sure(-0.05, 0, Posture.DeflectChainMax + 1, base, 0.06), "a press out of a quick row is shown as a parry")
check(sure(-0.05, 0, 0, base, 0.06), "a plain parry is not shown")

-- One source for the moment: ParryClash and the boss's clip take the server's warning as it is, and only while it names the tick that counts.
do
	local lands = between("src/client/Controllers/ParryClash.luau", "local function lands(", "-- Whether the server will call this press")
	check(string.find(lands, 'GetAttribute("AsuraTrueMoment") ~= true and Workspace:GetAttribute("AsuraAnselmStrings") ~= true then return nil', 1, true) ~= nil, "without Combat's switch the picture still guesses")
	-- His first form only, for now: the second one's warning names a moment before the tick that counts, and would show a parry that is then denied.
	local switch, phase = true, 1
	local env = {
		Workspace = { GetAttribute = function(_, name) return if name == "AsuraAnselmStrings" then switch else nil end },
		Weapons = { get = function() return {} end, findMove = function(_, id) return { Kind = if id == "Guandao_Heavy" then "Heavy" else "Light" } end },
	}
	local when = luau.load("local HELD = Weapons.get('Guandao')\n" .. lands .. "\nreturn lands", { debugName = "lands", environment = env })()
	local foe = { Actor = { GetAttribute = function(_, name) return if name == "AsuraBossPhase" then phase else "Heavy|Guandao_Heavy|12.5" end } }
	local at, heavy = when(foe)
	check(at == 12.5 and heavy == true, "his first form's blow is not met")
	phase = nil
	check(when(foe) == 12.5, "without a form written on him he counts as the first")
	phase = 2
	check(when(foe) == nil, "his second form's blow is met by the moment of today's mind")
	phase, switch = 1, nil
	check(when(foe) == nil, "with Combat's switch off a moment is given")
	check(string.find(lands, "TickSeconds", 1, true) == nil and string.find(lands, "then tonumber(text) else nil", 1, true) ~= nil, "the picture adds something of its own to the warned moment")
end

-- Every body of a first form that holds its weapon by BossRigs' Grip has its points in ParryClash.STEEL: without them no blade ever meets it, and nothing says so.
do
	local V3 = LUNE["@lune/roblox"].Vector3
	local steel = luau.load(between("src/client/Controllers/ParryClash.luau", "local STEEL", "local UPPER") .. "\nreturn STEEL", { environment = { Vector3 = V3 } })()
	local bodies = 0
	for template, def in require("./rig_scene").load("src/shared/BossRigs.luau", {}).ByTemplate do
		if not def.Grip or not string.find(template, "_P1%f[^%d]") then continue end
		bodies += 1
		local row = steel[template]
		check(row ~= nil and #row == 4, template .. ": no row in ParryClash.STEEL, his blade never meets the player's sword")
		if not row then continue end
		-- the point down the wood lies on the line his hands hold: a row of another body's weapon shows here
		local line, near = def.Grip.Line, math.huge
		for n = 2, #line do
			local a, b, q = line[n - 1], line[n], row[3]
			local u, from = V3.new(b.X - a.X, b.Y - a.Y, b.Z - a.Z), V3.new(q.X - a.X, q.Y - a.Y, q.Z - a.Z)
			near = math.min(near, (from - u * math.clamp(from:Dot(u) / u:Dot(u), 0, 1)).Magnitude)
		end
		check(near <= 0.05, string.format("%s: the point down the wood lies %.2f off the haft his hands hold", template, near))
	end
	check(bodies >= 2, "fewer than two such bodies found: this asks nothing")
end

print(string.format("test_parry_forecast: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_parry_forecast failed") end
