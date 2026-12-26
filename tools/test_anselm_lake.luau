--!nonstrict
-- His Split Lake (AnselmStrings.Moves): one cut straight down, and three crooked furrows that burst out of the water after it. Thrown by the real service at a
-- player who does as each check says. Behind AsuraAnselmStrings: only his new mind throws it.
local lake = require("../src/shared/LandmarkLayout").Landmarks.Bellwood.Basin.ShenLake
lake.Across, lake.Along, lake.Width, lake.Depth = -20, 325, 330, 330
local Sim = require("./an_sim")
local P = require("./an_players")
local boss = Sim.World.Bosses.GrandmasterShen
local Strings = require("../src/shared/AnselmStrings")
local V3 = require("./rig_scene").V3
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end
local ROW, TICK = Strings.Moves.SplitLake, 1 / 60
local HELD = 4 * TICK -- a contact waits this long at most here for a press that is still on its way (CharacterService)
check("the sign is long enough for a blow this heavy", ROW.Windup >= 1.3, ROW.Windup)
check("neither the blade nor the water takes more than a quarter of a level 6 life", math.max(ROW.Damage, ROW.Opens.Damage) * 4 <= 118, ROW.Opens.Damage)

-- act(fight, player, him, t): t seconds after the blade lands, nil before the warning.
local function throw(act, more)
	more = more or {}
	local out, first, seen = { Tells = {}, Cancelled = 0 }, nil, 0
	out.Record = Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = 1, Seconds = 7, Stats = Sim.level(6), Both = true, Immortal = true, Apart = more.Apart or 20, At = 0,
		Alone = { Foe = 1, Move = ROW }, Attributes = { AsuraAnselmStrings = true, AsuraAnselmNew = Sim.New }, Policy = function(fight, player, now)
			local _, foe = next(fight.Foes)
			for i = seen + 1, #fight.Cues do
				local cue = fight.Cues[i]
				seen = i
				if cue.Kind == "Telegraph" then
					table.insert(out.Tells, { At = cue.At, Data = cue.Data, Him = foe.E.Root.Position, Look = foe.E.Root.CFrame.LookVector, You = player.Root.Position })
					if cue.Data.pulse == 1 then first = cue.Data.impact end
				elseif cue.Kind == "BossHazardCancel" and cue.Data.move == "SplitLake" then out.Cancelled += 1 end
			end
			out.First, out.Began = first, fight.Began
			local t = if first then now - first else nil
			act(fight, player, foe.E, t, out)
			if t and t > 1.2 and not out.State then out.State = foe.E.Fighter.State end
		end })
	out.Lake, out.Blade = {}, {}
	for _, c in out.Record.Contacts do table.insert(if c.At + out.Began - out.First > 0.2 then out.Lake else out.Blade, c) end
	return out
end
-- Stands so many studs from him, `angle` degrees off the way the lake was split (before that: off his look).
local function stand(fight, player, him, out, studs, angle, up)
	local look = if out.Way then out.Way else him.Root.CFrame.LookVector
	local s, c = math.sin(math.rad(angle)), math.cos(math.rad(angle))
	local p = him.Root.Position
	-- to the right of a look x, z: -z, x
	player.Root.Position = V3.new(p.X + (look.X * c - look.Z * s) * studs, player.Stand + (up or 0), p.Z + (look.Z * c + look.X * s) * studs)
end
local function way(out) -- the way of the middle furrow, once told
	local tell = out.Tells[2]
	if tell and not out.Way then
		local x, z = tell.Data.x - tell.Data.ox, tell.Data.z - tell.Data.oz
		local m = math.sqrt(x * x + z * z)
		out.Way = V3.new(x / m, 0, z / m)
	end
	return out.Way
end
-- Whoever is struck by it: seconds after the blade.
local function struck(out) return out.Lake[1] and out.Lake[1].Lost > 0 and out.Lake[1].At + out.Began - out.First or nil end

-- 0. Whoever the blade itself strikes reels while the middle furrow bursts under them: it does not strike them too.
for _, studs in { 9, 11 } do
	local out = throw(function(fight, player, him, t, o) if t and t <= 0 then stand(fight, player, him, o, studs, 0) end end, { Apart = studs })
	check("the blade strikes at " .. studs, #out.Blade == 1 and out.Blade[1].Lost > 0, #out.Blade)
	check("and the water not at once after it, at " .. studs, #out.Lake == 0, #out.Lake)
end
-- Whoever dodges the blade has the furrows still to get out of.
do
	local out = throw(function(fight, player, him, t, o)
		if t and t <= 0 then stand(fight, player, him, o, 11, 0) end
		if t and t > -0.1 and t < 0.1 then player.Fighter.InvulnerableUntil = fight.Characters.Now() + 0.05 end
	end, { Apart = 11 })
	check("a dodged blade spares nobody the water", #out.Lake >= 1, #out.Blade .. " " .. #out.Lake)
end
-- 1. Whoever stays where he stood.
do
	local out = throw(function() end)
	check("a blade 12 studs long does not reach 20", #out.Blade == 0)
	check("the middle one bursts 0.45 s after the blade, under whoever stands still", struck(out) and struck(out) >= 0.45 - TICK and struck(out) <= 0.45 + HELD + TICK, struck(out))
	check("and once only", #out.Lake == 1, #out.Lake)
	local tell = out.Tells[2]
	check("told once, as the blade lands", #out.Tells == 2 and math.abs(tell.At - out.First) <= 2 * TICK, #out.Tells)
	check("told with every furrow, as a thing beside his body", tell and tell.Data.kind == "Pattern" and tell.Data.stray and #tell.Data.parts == 9)
	check("each is seen 0.4 s and more before it bursts", tell ~= nil and (function() for _, part in tell.Data.parts do if part.t - tell.At < 0.4 then return false end end return true end)())
	check("he stands open while the water goes on", out.State == "Recovery" or out.State == "Idle", out.State)
end
-- 2. What is marked is what hurts, to the stud: a player set down everywhere round him, then the same place asked of the marks.
do
	local wrong, hurt, whole = 0, 0, 0
	for angle = -90, 90, 15 do
		for studs = 6, 62, 8 do
			local out = throw(function(fight, player, him, t, out)
				if t and way(out) then stand(fight, player, him, out, studs, angle) end
			end)
			local tell, p = out.Tells[2], nil
			p = V3.new(tell.Him.X, 0, tell.Him.Z)
			local s, c = math.sin(math.rad(angle)), math.cos(math.rad(angle))
			local x, z = p.X + (out.Way.X * c - out.Way.Z * s) * studs, p.Z + (out.Way.Z * c + out.Way.X * s) * studs
			local inside, near = nil, math.huge
			for _, part in tell.Data.parts do
				local along = math.clamp((x - part.x) * part.dx + (z - part.z) * part.dz, 0, part.length)
				local d = math.sqrt((x - part.x - part.dx * along) ^ 2 + (z - part.z - part.dz * along) ^ 2)
				near = math.min(near, math.abs(d - part.width))
				if d <= part.width then inside = math.min(inside or math.huge, part.t - out.First) end
			end
			if near < 0.6 then continue end -- on the very edge of a mark: he may still be stepping
			whole += 1
			local at = struck(out)
			if inside then hurt += 1 end
			if (inside ~= nil) ~= (at ~= nil) or at and (at < inside - TICK or at > inside + HELD + TICK) then wrong += 1; print("  at", angle, studs, inside, at) end
			if studs == 6 then check("beside the shaft none of them begins, " .. angle, at == nil) end
		end
	end
	check("it hurts where it is marked, when it is marked, and nowhere else", wrong == 0 and hurt >= 8 and whole - hurt >= 20, wrong .. " of " .. whole .. ", " .. hurt .. " inside")
end
-- 3. The answers.
do
	local function side(stop) -- walks sideways from the first sight of the furrows (0.25 s), and stops after so many studs
		return throw(function(fight, player, him, t, out)
			if not t or t < 0.25 or not way(out) then return end
			out.From = out.From or player.Root.Position
			local gone = (player.Root.Position - out.From).Magnitude
			if gone < stop then fight.Characters.MoveTo(player.Id, V3.new(player.Root.Position.X - out.Way.Z * 8, player.Root.Position.Y, player.Root.Position.Z + out.Way.X * 8)) else fight.Characters.StopMoving(player.Id) end
		end, { Apart = 16 })
	end
	local on = side(99)
	check("whoever just walks on sideways walks into the second", struck(on) and struck(on) > 0.7, struck(on))
	local out = throw(function(fight, player, him, t, out) if t and t > 0.3 and way(out) then stand(fight, player, him, out, 24, 18) end end)
	check("between two of them nothing happens", struck(out) == nil, struck(out))
	out = throw(function(fight, player, him, t, out) if t and t > 0 and way(out) then stand(fight, player, him, out, 24, 0, 16 + him.Root.Position.Y - player.Stand) end end)
	check("well over it nothing happens", struck(out) == nil)
	out = throw(function(fight, player, him, t, out) if t and t > 0 and way(out) then stand(fight, player, him, out, 24, 0, 10 + him.Root.Position.Y - player.Stand) end end)
	check("10 studs over his middle is not enough", struck(out) ~= nil)
	-- Aimed when the blade lands, not when he begins.
	out = throw(function(fight, player, him, t, out) if out.First and t < -0.03 then stand(fight, player, him, out, 24, 25) end end)
	local tell = out.Tells[2]
	local x, z = tell.You.X - tell.Him.X, tell.You.Z - tell.Him.Z
	local off = math.deg(math.acos(math.clamp((x * way(out).X + z * way(out).Z) / math.sqrt(x * x + z * z), -1, 1)))
	check("the middle one goes where they stand as the blade lands", off < 3, off)
	out = throw(function(fight, player, him, t, out) if out.First and t < -0.03 then stand(fight, player, him, out, 14, 175) end end)
	tell = out.Tells[2]
	check("never out of his back", way(out).X * tell.Look.X + way(out).Z * tell.Look.Z >= 0.49, way(out).X * tell.Look.X + way(out).Z * tell.Look.Z)
end
-- 4. Met by a parry the blade never reaches the lake.
do
	local pressed
	local out = throw(function(fight, player, him, t, out)
		fight.Characters.Face(player.Id, him.Root.Position)
		if t and t >= -0.05 and not pressed then
			pressed = true
			local d = him.Root.Position - player.Root.Position
			fight.Characters.PushIntent(player.Id, "Deflect", nil, d.X, d.Z)
		end
	end, { Apart = 8 })
	check("the blade can be parried", out.Blade[1] and out.Blade[1].Outcome == "Deflected", out.Blade[1] and out.Blade[1].Outcome)
	check("then the water stays shut, and everybody is told", #out.Lake == 0 and out.Cancelled == 1, #out.Lake .. " " .. out.Cancelled)
	out = throw(function() end, { Apart = 9 })
	check("unanswered, the blade strikes and the water does not begin before 8 studs", #out.Blade == 1 and out.Blade[1].Lost > 0, #out.Blade)
end
-- Whoever leaves the fight between the blade and the water is out of it (AIService.SetBossTargets empties his list in place).
do
	local out = throw(function(fight, player, him, t, out)
		if not t or t < 0.1 or not way(out) then return end
		fight.Agents[him.Id].Allowed[player.Id] = nil
		stand(fight, player, him, out, 24, 0)
	end, { Apart = 16 })
	check("whoever has left is not struck by the water", struck(out) == nil, struck(out))
end
-- 5. His own mind throws it.
do
	local thrown = 0
	for seed = 1, 6 do
		local r = Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = 90, Stats = Sim.level(6), Both = true, Immortal = true, Attributes = { AsuraAnselmStrings = true, AsuraAnselmNew = Sim.New },
			Policy = P.make("BacksAndDodges", Sim) })
		for _, l in r.Listed do if l.Id == "SplitLake" then thrown += 1 end end
	end
	check("whoever keeps away meets it", thrown >= 3, thrown)
	print(thrown .. " thrown in 6 x 90 s at somebody who backs away")
end
print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then error("test_anselm_lake failed") end
