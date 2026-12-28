--!nonstrict
-- One attack, several different cuts (a row with Cuts and Ends; BossAttackService): his Unbroken Glaive (AnselmStrings.Moves), thrown by the real service at a
-- player who does as each check says. Behind AsuraAnselmStrings: only his new mind throws it.
local fs = require("@lune/fs")
local lake = require("../src/shared/LandmarkLayout").Landmarks.Bellwood.Basin.ShenLake
lake.Across, lake.Along, lake.Width, lake.Depth = -20, 325, 330, 330
local Sim = require("./an_sim")
local P = require("./an_players")
local boss = Sim.World.Bosses.GrandmasterShen
local Strings = require("../src/shared/AnselmStrings")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local Settings = require("../src/shared/CombatSettings")
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end
local function done()
	print(string.format("%d passed, %d failed", passed, failed))
	if failed > 0 then error("test_anselm_cuts failed") end
end
local OWN = Strings.Moves.UnbrokenGlaive
check("the row is there", OWN ~= nil and OWN.Cuts ~= nil and OWN.Ends ~= nil)
if not OWN or not OWN.Cuts then done() end
do -- Only the endings that have a clip: up and down, and one of them for every place.
	local names, places = {}, {}
	for _, one in OWN.Ends do table.insert(names, one.Id); for place in one.When do places[place] = (places[place] or 0) + 1 end end
	table.sort(names)
	check("he ends it upwards or downwards", table.concat(names, " ") == "Down Up", table.concat(names, " "))
	check("whatever they do there is an ending, and two for whoever stays", places.Air and places.Back and places.Behind and places.Front == 2)
end
-- What the service can do beyond that (a bound after whoever backs away, a strike behind him) waits for two more clips: tried here on a row of the test's own.
local ROW = table.clone(OWN)
ROW.Ends = { table.clone(OWN.Ends[1]), table.clone(OWN.Ends[2]),
	{ Id = "Bound", When = { Back = true }, Recovery = 0.9, Turned = 0.9,
		Cuts = { { At = 1.55, Arc = 80, Radius = 10, Height = 8, Damage = 24, Posture = 24, Step = 16, Rise = 6, Crouch = 0.3, Leads = 0.6 } } },
	{ Id = "Butt", When = { Behind = true }, Recovery = 0.6, Turned = 0.6,
		Cuts = { { At = 1.1, Arc = 90, Radius = 8, Height = 8, Damage = 12, Posture = 8, Light = true, Back = true }, { At = 1.75, Arc = 300, Radius = 11.5, Height = 8, Damage = 24, Posture = 24, Step = 4 } } } }
ROW.Ends[2].When = { Front = true }
local TICK, EPS = 1 / 60, 1e-6

-- 1. The row. What is warned how long before, how even the beat is, what it costs.
local CHOSEN = 0.07
check("its first sign is no shorter than today's shortest", ROW.Windup >= 0.8, ROW.Windup)
local fixed = ROW.Cuts[#ROW.Cuts].At
local places = {}
for _, ending in ROW.Ends do
	local times = {}
	for _, one in ROW.Cuts do table.insert(times, one.At) end
	for _, one in ending.Cuts do table.insert(times, one.At) end
	for i = 2, #times do check(ending.Id .. ": a parry is over before the next cut can be read", times[i] - times[i - 1] >= 0.55 - EPS, times[i] - times[i - 1]) end
	for i = 4, #times do
		local a, b, c = times[i - 2] - times[i - 3], times[i - 1] - times[i - 2], times[i] - times[i - 1]
		check(ending.Id .. ": never three gaps alike", math.max(a, b, c) - math.min(a, b, c) > 0.05)
	end
	check(ending.Id .. " is told 0.45 s ahead or more", ending.Cuts[1].At - fixed - CHOSEN >= 0.45 - TICK, ending.Cuts[1].At - fixed)
	check(ending.Id .. " leaves him open, and longer once its last cut is parried", ending.Recovery >= 0.6 and ending.Turned >= 0.6)
	check(ending.Id .. ": only its last cut may be a heavy one", not ending.Cuts[#ending.Cuts].Light)
	for i, one in ending.Cuts do if i < #ending.Cuts then check(ending.Id .. ": a cut in the middle is light", one.Light == true) end end
	for place in ending.When do places[place] = (places[place] or 0) + 1 end
end
for _, one in ROW.Cuts do check("a cut in the middle is light and one step long", one.Light == true and one.Step <= 4) end
check("an ending for every place, two for whoever stays before him", places.Air and places.Behind and places.Back and (places.Front or 0) >= 2)

-- 2. Where they are, and which ending that is. Places alone.
check("before him", Rules.place(0, 1, 2, 8, 0, 0, 17) == "Front")
check("a jump is no reason to say in the air", Rules.place(0, 1, 0, 8, 3.9, 0, 17) == "Front")
check("in the air", Rules.place(0, 1, 0, -8, 6, 9, 17) == "Air")
check("behind him", Rules.place(0, 1, 0, -5, 0, 0, 17) == "Behind")
check("beside him is not behind him", Rules.place(0, 1, 6, 0, 0, 0, 17) == "Front")
check("going away", Rules.place(0, 1, 0, 12, 0, 4.5, 17) == "Back")
check("out of reach", Rules.place(0, 1, 0, 18, 0, 0, 17) == "Back")
do
	local past, most, run, seen = {}, 0, 0, {}
	for i = 1, 400 do
		local one = Rules.ending(ROW.Ends, "Front", past, (i * 0.6180339887) % 1)
		run = if past[#past] == one.Id then run + 1 else 1
		most = math.max(most, run)
		seen[one.Id] = (seen[one.Id] or 0) + 1
		table.insert(past, one.Id)
		if #past > 2 then table.remove(past, 1) end
	end
	check("before him both endings come, and none three times running", most == 2 and (seen.Up or 0) > 150 and (seen.Down or 0) > 150, most .. " " .. tostring(seen.Up) .. " " .. tostring(seen.Down))
end

-- 3. The blow itself. act(fight, player, him, t): t seconds after the first cut lands (nil before the warning).
local function throw(seed, act, more)
	more = more or {}
	local out = { Cuts = {}, Look = {}, At = {}, Tells = {}, Strikes = {}, Him = nil }
	local first
	out.Record = Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = 9, Stats = Sim.level(6), Both = true, Immortal = more.Immortal ~= false, Apart = more.Apart or 7, At = 0, Alone = { Foe = 1, Move = more.Row or ROW },
		Policy = function(fight, player, now)
			local _, foe = next(fight.Foes)
			local him = foe.E
			out.Him, out.Player = him, player
			for i = (out.Seen or 0) + 1, #fight.Cues do
				local cue = fight.Cues[i]
				if cue.Kind == "Telegraph" then
					table.insert(out.Tells, { At = cue.At, Data = cue.Data })
					if cue.Data.pulse == 1 then first = cue.Data.impact; out.First = first end
				elseif cue.Kind == "BossStrike" then table.insert(out.Strikes, { At = cue.At, Data = cue.Data }) end
				out.Seen = i
			end
			local t = if first then now - first else nil
			if t then table.insert(out.Look, { T = t, Yaw = him.Root.Yaw, X = him.Root.Position.X, Y = him.Root.Position.Y, Z = him.Root.Position.Z, Posture = him.Fighter.Posture, Next = him.Model:GetAttribute("AsuraNextCut"), State = player.Fighter.State, StateStart = player.Fighter.StateStart }) end
			act(fight, player, him, t, out)
		end })
	return out
end
local function still() end
local function at(out, t) -- what was seen first at or after t
	for _, one in out.Look do if one.T >= t - EPS then return one end end
	return out.Look[#out.Look]
end
local function ended(out) for _, tell in out.Tells do if tell.Data.ends then return tell.Data.ends, tell end end end
local function put(player, him, x, z, up) -- x to his left, z before him, by his look now
	local s, c = math.sin(him.Root.Yaw), math.cos(him.Root.Yaw)
	local look = him.Root.CFrame.LookVector
	local p = him.Root.Position
	player.Root.Position = p * 1 + look * z + look:Cross(player.Root.Position * 0 + Sim.V3(0, 1, 0)) * -x + Sim.V3(0, player.Stand - p.Y + (up or 0), 0)
end
if not Sim.V3 then local V3 = require("./rig_scene").V3; Sim.V3 = function(x, y, z) return V3.new(x, y, z) end end

local ends = {}
for seed = 1, 8 do
	local out = throw(seed, still)
	local name, tell = ended(out)
	local at3 = if name == "Up" then 1.1 elseif name == "Down" then 1.37 else nil
	ends[name or "none"] = (ends[name or "none"] or 0) + 1
	check(seed .. ": whoever stands still meets one of the two", at3 ~= nil, name)
	if not at3 then continue end
	local hits = {}
	for _, c in out.Record.Contacts do if c.Lost > 0 then table.insert(hits, c) end end
	check(seed .. ": three cuts, each strikes once", #hits == 3 and #out.Strikes == 3, #hits .. " " .. #out.Strikes)
	for i, due in { 0, 0.55, at3 } do
		check(seed .. ": cut " .. i .. " lands at its time", out.Strikes[i] and math.abs(out.Strikes[i].At - out.First - due) <= TICK + EPS, out.Strikes[i] and out.Strikes[i].At - out.First)
	end
	if #hits == 3 then
		check(seed .. ": each has its own weight", math.abs(hits[2].Lost / hits[1].Lost - 14 / 12) < 0.02 and math.abs(hits[3].Lost / hits[1].Lost - 2) < 0.02, hits[1].Lost .. " " .. hits[2].Lost .. " " .. hits[3].Lost)
	end
	-- Whoever a cut in the middle strikes can answer the next: light, 0.28 s; the last one 0.48 s.
	local function stagger(from)
		local first, last
		for _, one in out.Look do if one.T >= from and one.State == "Hitstun" then first = first or one.T; last = one.T elseif first and one.T > last + TICK * 1.5 then break end end
		return if first then last - first + TICK else 0
	end
	local a, b = stagger(0), stagger(at3)
	check(seed .. ": a cut in the middle staggers lightly", math.abs(a - Settings.Stun.HitstunLight) <= 2 * TICK, a)
	check(seed .. ": the last one as every boss's blow", math.abs(b - Settings.Stun.HitstunHeavy) <= 2 * TICK, b)
	-- The ending is told late, and told whole.
	check(seed .. ": the first warning names the two fixed cuts and no more", #out.Tells[1].Data.cuts == 2 and out.Tells[1].Data.ends == nil and math.abs(out.Tells[1].Data.cuts[2] - out.First - 0.55) < EPS)
	check(seed .. ": every warning says that he moves", out.Tells[1].Data.moves and out.Tells[2].Data.moves and tell.Data.moves)
	for i, one in out.Tells do -- the mark lies where he stands as the blade lands, not where he set out
		local stood = at(out, one.Data.impact - out.First)
		check(seed .. ": and is told as his landing place", one.Data.lx == one.Data.cx and one.Data.lz == one.Data.cz and not one.Data.back)
		check(seed .. ": the mark of cut " .. i .. " lies where he strikes", math.sqrt((stood.X - one.Data.cx) ^ 2 + (stood.Z - one.Data.cz) ^ 2) < 0.75, math.sqrt((stood.X - one.Data.cx) ^ 2 + (stood.Z - one.Data.cz) ^ 2))
	end
	check(seed .. ": the second cut is warned with its own shape", out.Tells[2].Data.pulse == 2 and out.Tells[2].Data.arc == 120)
	check(seed .. ": the ending is told once, within 0.1 s of the cut before it", #out.Tells == 3 and tell.At - out.First - 0.55 <= 0.1 + EPS and tell.At - out.First > 0.55, tell.At - out.First)
	check(seed .. ": and 0.45 s before it lands", tell.Data.impact - tell.At >= 0.45 - TICK and math.abs(tell.Data.impact - out.First - at3) < EPS, tell.Data.impact - tell.At)
	-- His way is the clip's: his feet stand in every other moment. Seconds after the first cut, and studs.
	local way = if name == "Up" then { { -0.78, 0.15, 0 }, { 0.15, 0.45, 1.2 }, { 0.45, 1.1, 0 }, { 1.1, 1.4, 1.1 } }
		else { { -0.78, 0.15, 0 }, { 0.15, 0.45, 1.2 }, { 0.45, 1.27, 0 }, { 1.27, 1.43, 0.7 } }
	for _, span in way do
		local p, q = at(out, span[1] + (if span[3] == 0 then 2 * TICK else 0)), at(out, span[2] + (if span[3] == 0 then 0 else 2 * TICK))
		local gone = math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2)
		check(seed .. ": his step from " .. span[1], math.abs(gone - span[3]) <= 0.1, gone)
	end
	local free = nil
	for _, one in out.Look do if one.T > at3 then free = one.T end end
	check(seed .. ": then he is open", free - at3 >= (if name == "Up" then 0.6 else 0.9) - 2 * TICK, free - at3)
end
check("both endings came", ends.Up and ends.Down)

-- 4. The ending goes by where they are.
local function walk(player, him, speed) -- straight away from him
	local d = player.Root.Position - him.Root.Position
	player.Root.Position += Sim.V3(d.X, 0, d.Z).Unit * speed / 60
end
for seed = 1, 4 do
	local back = throw(seed, function(_, p, him, t) if t and t > 0.05 then walk(p, him, 22.4) end end)
	check(seed .. ": the bound for whoever backs away", ended(back) == "Bound", ended(back))
	local go, land = at(back, 0.62), at(back, 1.55)
	local far, high = math.sqrt((go.X - land.X) ^ 2 + (go.Z - land.Z) ^ 2), 0
	for _, one in back.Look do high = math.max(high, one.Y - go.Y) end
	check(seed .. ": one bound of 16 studs at most, off the ground", far > 8 and far <= 16.05 and high > 4, far .. " " .. high)
	local sent = false
	local through = throw(seed, function(_, p, him, t) if t and t > 0.5 and not sent then sent = true; put(p, him, 0, -5) end end)
	check(seed .. ": the butt end for whoever has gone through him", ended(through) == "Butt", ended(through))
	local hits, spun = 0, at(through, 0.6).Yaw - at(through, 1.09).Yaw
	for _, c in through.Record.Contacts do if c.Lost > 0 and c.At > 0 then hits += 1 end end
	check(seed .. ": the warning says it strikes behind him, that cut's alone", through.Tells[3].Data.back == true and not through.Tells[2].Data.back and not through.Tells[4].Data.back and through.Tells[4].Data.lx ~= nil)
	check(seed .. ": without a turn, and it strikes behind him", math.abs(spun) < 0.02 and #through.Strikes == 4 and #through.Strikes[3].Data.hits == 1, spun .. " " .. #through.Strikes)
	local air = throw(seed, function(_, p, him, t) if t and t > 0.1 then put(p, him, 0, 6, 11) end end)
	check(seed .. ": the high cut for whoever hangs in the air", ended(air) == "Up" and #air.Strikes[3].Data.hits == 1, ended(air))
	check(seed .. ": and only that one reaches so high", #air.Strikes[2].Data.hits == 0)
	-- Not by the key: the same fight, with and without a press as he chooses.
	local pressed = throw(seed, function(fight, _, _, t) if t and t >= 0.55 and t < 0.63 then fight.Characters.PushIntent(1, "Deflect") end end)
	check(seed .. ": a key changes nothing", ended(pressed) == ended(throw(seed, still)))
end

-- 4b. The blow reaches as far as the blade: 2.5 studs past the farthest place of its point (Bosses' clips, studs from his middle) at most. And he begins it only
-- from where every cut of it meets whoever stands still.
do
	local POINT = { UnbrokenGlaive = { 7, 8.5, Up = 6.8, Down = 8.4 }, SplitLake = { 7.6 }, RisingLake = { 6.1, 7.1, 7.1 }, TurningStaff = { 4, 6.9 }, TurningTide = { 6.4, 6.6, 7.2 } }
	local far = {}
	for _, blow in Strings.Forms[1] do if blow.Move then far[blow.Move] = blow end end
	for id, points in POINT do
		local move, blow = Strings.Moves[id], far[id]
		check(id .. " is there and waits for its name", move and blow and blow.New)
		if not move or not blow then continue end
		for i, cut in move.Cuts do check(id .. " " .. i .. " hurts nobody the blade is far from", cut.Radius <= points[i] + 2.5 + EPS, cut.Radius) end
		for _, one in move.Ends or {} do check(id .. " " .. one.Id .. " hurts nobody the blade is far from", one.Cuts[1].Radius <= points[one.Id] + 2.5 + EPS, one.Cuts[1].Radius) end
		check(id .. " shows itself 0.8 s or more", move.Windup >= 0.8, move.Windup)
		for i = 2, #move.Cuts do check(id .. ": time to answer cut " .. i, move.Cuts[i].At - move.Cuts[i - 1].At >= 0.55 - EPS) end
		if id == "SplitLake" then continue end
		for seed = 1, 3 do
			local out = throw(seed, function(_, p, him, t) if not t then put(p, him, 0, blow.To) end end, { Row = move, Apart = blow.To })
			for i, strike in out.Strikes do
				local cut = move.Cuts[i]
				check(id .. " " .. seed .. ": from as far as he begins it, cut " .. i .. (if cut and cut.Back then " goes past them" else " meets them"), #strike.Data.hits == (if cut and cut.Back then 0 else 1), blow.To)
			end
			check(id .. " " .. seed .. ": all its cuts came", #out.Strikes == #move.Cuts + (if move.Ends then 1 else 0), #out.Strikes)
		end
	end
	-- The blade of a cut with Aim comes by to his right, so he turns that much past them.
	local function off(out, t)
		local one = at(out, t)
		local p = out.Player.Root.Position
		return math.deg((one.Yaw - math.atan2(p.X - one.X, p.Z - one.Z)) % (2 * math.pi) - math.pi) -- a body with no turn looks along -Z
	end
	local a, b = throw(2, still), throw(2, still, { Row = Strings.Moves.RisingLake })
	check("the three cuts: straight, 15 degrees past them, straight", math.abs(off(a, -0.02)) < 2 and math.abs(off(a, 0.53) - 15) < 2 and math.abs(off(a, 1.05)) < 2, string.format("%.1f %.1f %.1f", off(a, -0.02), off(a, 0.53), off(a, 1.05)))
	check("the rising one: 22 degrees past them, then straight", math.abs(off(b, -0.02) - 22) < 2 and math.abs(off(b, 0.53)) < 2, string.format("%.1f %.1f", off(b, -0.02), off(b, 0.53)))
	-- A Walk goes by its own times, through the last cut and on.
	local tide = Strings.Moves.TurningTide
	local out = throw(1, function(_, p, him, t) if t then put(p, him, 0, 12) end end, { Row = tide })
	for i, part in tide.Walk do
		local from, to = at(out, part.From), at(out, part.Till + TICK)
		local gone = math.sqrt((from.X - to.X) ^ 2 + (from.Z - to.Z) ^ 2)
		check("he walks part " .. i .. " of it as the clip does", math.abs(gone - part.Step) < 0.2, gone)
	end
	-- Every mark lies where he strikes and looks where he strikes, with a Walk, an Aim and the butt end too.
	local function strays(out) -- studs, degrees
		local studs, turn = 0, 0
		for i, one in out.Tells do
			local stood = at(out, one.Data.impact - out.First)
			studs = math.max(studs, math.sqrt((stood.X - one.Data.cx) ^ 2 + (stood.Z - one.Data.cz) ^ 2))
			turn = math.max(turn, math.abs(math.deg((one.Data.yaw - stood.Yaw - (if one.Data.back then 0 else math.pi) + math.pi) % (2 * math.pi) - math.pi))) -- a body with no turn looks along -Z
		end
		return studs, turn
	end
	for _, id in { "UnbrokenGlaive", "RisingLake", "TurningStaff", "TurningTide" } do
		local studs, turn = strays(throw(1, function(_, p, him, t) if not t then put(p, him, 0, 12) end end, { Row = Strings.Moves[id], Apart = 12 }))
		check(id .. ": every mark lies where he strikes", studs < 0.75, studs)
		check(id .. ": and looks where he strikes", turn < 2, turn)
	end
	do -- they stand behind him as he begins
		local out = throw(1, function(_, p, him, t) if not t then put(p, him, 0, -5) end end, { Row = Strings.Moves.TurningStaff, Apart = 5 })
		local one = out.Tells[1].Data
		check("begun with his back to them, the butt end is told where it strikes", math.abs(math.deg((one.yaw - at(out, 0).Yaw + math.pi) % (2 * math.pi) - math.pi)) < 2 and #out.Strikes[1].Data.hits == 1, math.deg(one.yaw - at(out, 0).Yaw))
	end
	-- The butt end is for whoever stands behind him, and says so.
	local staff = throw(1, function(_, p, him, t) if t and t < 0.05 then put(p, him, 0, -5) end end, { Row = Strings.Moves.TurningStaff })
	check("the butt end strikes whoever stands behind him", staff.Strikes[1] and #staff.Strikes[1].Data.hits == 1)
	check("and its warning lies there", staff.Tells[1].Data.back == true and math.abs(math.deg((staff.Tells[1].Data.yaw - at(staff, -0.7).Yaw + math.pi) % (2 * math.pi) - math.pi)) < 2 and not staff.Tells[2].Data.back)
end

-- 5. How far he comes round between two cuts, and that he stands by his aim at the end.
do
	local moved = false
	local out = throw(3, function(_, p, him, t) if t and t > 0.02 and not moved then moved = true; put(p, him, 0, -6) end end)
	local function apart(a, b) return math.deg(math.abs((a - b + math.pi) % (2 * math.pi) - math.pi)) end
	local from, to = at(out, 0.0).Yaw, at(out, 0.54).Yaw
	check("no more than 110 degrees between two cuts", apart(from, to) <= 110.5 and apart(from, to) > 95, apart(from, to))
	local side = throw(3, function(_, p, him, t) if t then put(p, him, 0.4, 7) end end) -- always a little further round
	local last = if ended(side) == "Down" then 1.37 else 1.1
	for _, span in { { -0.18, -0.02 }, { 0.37, 0.53 }, { last - 0.18, last - 0.02 } } do
		check("he stands by his aim for the last 0.2 s, " .. span[2], apart(at(side, span[1]).Yaw, at(side, span[2]).Yaw) < 0.1, apart(at(side, span[1]).Yaw, at(side, span[2]).Yaw))
	end
	check("and follows before that", apart(at(side, 0.1).Yaw, at(side, 0.3).Yaw) > 5)
end

-- 6. What a parry costs him, and which one earns the longer opening. When: seconds after the first cut at which each press comes.
local function parry(seed, which)
	local open, costs, due, last, pressedAt = nil, {}, { 0, 0.55 }, 0, {}
	local out = throw(seed, function(fight, p, him, t, o)
		if not t then return end
		local _, tell = ended(o)
		if tell and not due[3] then due[3] = tell.Data.impact - o.First end
		for i, one in due do
			if which[i] and not pressedAt[i] and t >= one - 0.05 then pressedAt[i] = true; fight.Characters.PushIntent(1, "Deflect", nil, him.Root.Position.X - p.Root.Position.X, him.Root.Position.Z - p.Root.Position.Z) end
		end
	end)
	for _, c in out.Record.Contacts do if c.Outcome == "Deflected" then table.insert(costs, c.At) end end
	open = out.Look[#out.Look].T - due[3]
	return out, #costs, open, due[3]
end
for seed = 1, 4 do
	local out, n = parry(seed, { true, true, true })
	check(seed .. ": all three can be parried", n == 3, n)
	local function paid(t) return at(out, t + 0.05).Posture - at(out, t - 0.05).Posture end
	local _, _, open, third = parry(seed, { true, true, true })
	check(seed .. ": a middle parry costs him 20, the last one 60", math.abs(paid(0) - 20) < 1.5 and math.abs(paid(0.55) - 20) < 1.5 and math.abs(paid(third) - 60) < 1.5, string.format("%.1f %.1f %.1f", paid(0), paid(0.55), paid(third)))
	local _, _, early = parry(seed, { true, true })
	local _, _, late = parry(seed, { false, false, true })
	local want = if third < 1.2 then 0.6 else 0.9
	check(seed .. ": the longer opening is for the last cut", math.abs(open - 2 * want) < 0.4 and open - early > want - 0.1 and late - early > want - 0.1, string.format("%.2f %.2f %.2f", open, early, late))
end

-- The cut after the one now due stands on his model as soon as it is fixed, parried or not: whoever turns his blade aside is shown where it goes from there.
do
	local function named(out, t) -- which cut, and when it lands, seconds after the first
		local what = at(out, t).Next
		if what == nil then return nil end
		local move, which, when = string.match(what, "^(%w+)|(%d+)|([%d%.]+)$")
		return if move == "UnbrokenGlaive" then tonumber(which) else -1, tonumber(when) - out.First
	end
	for seed = 1, 4 do
		for _, met in { false, true } do
			local out, _, _, third = parry(seed, if met then { true, true, true } else {})
			local who = seed .. (if met then ", parried: " else ": ")
			for _, t in { -0.7, 0.02, 0.5 } do
				local which, when = named(out, t)
				check(who .. "the second cut is named at " .. t, which == 2 and math.abs(when - 0.55) < 0.002, which)
			end
			check(who .. "nothing is named while its ending is open", named(out, 0.55 + TICK) == nil, named(out, 0.55 + TICK))
			local which, when = named(out, 0.55 + 0.1)
			check(who .. "the ending is named within 0.1 s of the cut before it", which == 3 and math.abs(when - third) < 0.002, which)
			check(who .. "nothing after the last cut", named(out, third + 0.05) == nil and named(out, 9) == nil, named(out, third + 0.05))
		end
		local sent = false
		local out = throw(seed, function(_, p, him, t) if t and t > 0.5 and not sent then sent = true; put(p, him, 0, -5) end end)
		local which, when = named(out, 1.2)
		check(seed .. ": and the cut after the butt end", which == 4 and math.abs(when - 1.75) < 0.002, which)
	end
	local out = throw(1, function(fight, _, _, t) if t and t > 0.1 and t < 0.12 then fight.Modules.BossAttackService.cancel((next(fight.Foes))) end end)
	check("broken off, nothing is named any more", named(out, 0.05) == 2 and named(out, 0.2) == nil, named(out, 0.2))
end

-- 7. A dodge is paid back once for the whole movement.
do
	local paid = 0
	for seed = 1, 6 do
		local due, went = { 0, 0.55 }, {}
		local out = throw(seed, function(fight, p, him, t, o)
			if not t then return end
			local _, tell = ended(o)
			if tell and not due[3] then due[3] = tell.Data.impact - o.First end
			for i, one in due do if not went[i] and t >= one - 0.05 then went[i] = true; local to = him.Root.Position - p.Root.Position; fight.Characters.PushIntent(1, "Dash", nil, to.X + to.Z / 2, to.Z - to.X / 2) end end -- aslant past him, from ten studs before him to ten beside him: within his reach for the next cut
			if p.Fighter.EvadePaid and p.Fighter.EvadePaidAt ~= o.Paid then o.Paid = p.Fighter.EvadePaidAt; o.Times = (o.Times or 0) + 1 end
		end, { Apart = 8 })
		local evaded = 0
		for _, c in out.Record.Contacts do if c.Outcome == "Whiff" then evaded += 1 end end
		if evaded >= 2 then paid += 1; check(seed .. ": " .. evaded .. " cuts dodged, one paid back", out.Times == 1, out.Times) end
	end
	check("somebody did dodge two cuts of one movement", paid > 0)
end

-- 8. Nothing of theirs stops him before the last cut, and his other rows are as they were.
do
	local thrown, struck, whole = 0, 0, 0
	for seed = 1, 8 do
		local began = nil
		local r = Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = 90, Stats = Sim.level(6), Both = true, Apart = 28, At = 0, Attributes = { AsuraAnselmStrings = true, AsuraAnselmNew = Sim.New }, Immortal = true,
			Policy = function(fight, p, now)
				local _, foe = next(fight.Foes)
				local him, listed = foe.E, foe.Listed
				him.Fighter.ActiveHP, him.Fighter.Posture = him.Fighter.MaxHP, 0
				local d = him.Root.Position - p.Root.Position
				local mine = listed and listed.Id == "UnbrokenGlaive" and not listed.End
				p.Goal = if math.sqrt(d.X * d.X + d.Z * d.Z) > (if mine then 6 else 8) then him.Root.Position else nil -- whoever sticks to him is only ever thrown back
				fight.From = fight.From or now
				for i = (fight.Read or 0) + 1, #fight.Cues do
					local cue = fight.Cues[i]
					fight.Read = i
					if cue.Data.move ~= "UnbrokenGlaive" then continue end
					if cue.Kind == "Telegraph" and cue.Data.pulse == 1 then began = nil; fight.Late = now >= fight.From + 86; if not fight.Late then thrown += 1 end -- one begun later would not be over at 90
					elseif cue.Kind == "Telegraph" then began = if cue.Data.ends then cue.Data.impact else began
					elseif cue.Kind == "BossStrike" and began and cue.At >= began - EPS then began = nil; if not fight.Late then whole += 1 end end
				end
				if mine then
					if now > listed.Start + 0.1 then fight.Characters.PushIntent(1, "Heavy", nil, d.X, d.Z) end
				end
			end })
		for _, b in r.Mine do if b.Lost > 0 and b.Outcome ~= "Blocked" then struck += 1 end end
	end
	print(thrown .. " thrown, " .. struck .. " blows, " .. whole .. " to the end")
	check("his mind throws it, and no heavy blow ends it", thrown >= 8 and struck >= thrown / 2 and whole == thrown, thrown .. " thrown, " .. struck .. " blows, " .. whole .. " to the end")
	for _, id in { "FlowingJian", "WheelOfHeaven" } do
		local move
		for _, one in Catalog.Shen do if one.Id == id then move = one end end
		local out = throw(5, still, { Row = move, Apart = 6 })
		check(id .. " is as it was", #out.Strikes == Rules.pulseCount(move) and #out.Tells[1].Data.cuts == Rules.pulseCount(move) and out.Tells[#out.Tells].Data.ends == nil and out.Tells[2].Data.arc == move.Arc)
	end
end
do -- His stance: with his mind on it lasts longer, in both forms; without it, and his life either way, as it was.
	local had = { {}, {} }
	for i, on in { false, true } do
		Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = 1, Seconds = 12, Stats = Sim.level(6), Both = true, Immortal = true, Life = 0.4, Apart = 28, At = 0, Attributes = { AsuraAnselmStrings = on, AsuraAnselmNew = Sim.New }, Policy = function(fight)
			local _, foe = next(fight.Foes)
			had[if fight.Record.Second then 2 else 1][i] = { foe.E.Fighter.PostureCapacity, foe.E.Fighter.MaxHP }
		end })
	end
	for form = 1, 2 do
		local row = boss.Phases[form].Stats
		check("his stance, form " .. form, had[form][1][1] == row.PostureCapacity and math.abs(had[form][2][1] - row.PostureCapacity * 1.7) < 0.01, had[form][1][1] .. " " .. had[form][2][1])
		check("and not his life, form " .. form, had[form][1][2] == had[form][2][2], had[form][1][2] .. " " .. had[form][2][2])
	end
end
done()
