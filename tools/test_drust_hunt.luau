--!nonstrict
-- Drust hunts (Services.DrustHunt, 24 Dec 2026; Workspace attribute AsuraDrustHunt, off). His real mind, blows and leaps against stand-in players who
-- stand, run, hide beside the sister or press against his flank; he walks and turns by CharacterService's rules for his body. No Studio, no clip:
-- whether half a second of stillness is seen, and whether he feels like a tiger, only play can tell.
local Scene = require("./rig_scene")
local Bodies = require("../src/shared/BossBodies")
local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local Weapons = require("../src/simulation/WeaponSchema")
local Clips = require("../src/shared/BossAnimationRules")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end
local boss = World.Bosses.VenerableBaize
local BOSS, SPEED, TURN, RAMP = -7, 33.6, math.rad(boss.NeutralTurnRate), boss.MotionRamp
local HOME = boss.Arena.Center
local FLOOR = boss.Spawn.Y

local now, on, cues, entities, seed = 100, true, {}, {}, 0
local heard, columns = nil, false -- what BossAttackService listens with; whether his arena's columns are built
local function dice() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
local Characters = { Now = function() return now end, GetEntity = function(id) return entities[id] end, Entities = function() return entities end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, At = now }) end, ApplyArea = function() return "Hit" end,
	ApplyBossAttack = function() return "Hit" end, BrakeEnd = function() return nil end, Subscribe = function(f) heard = f end, SetGuard = function() end, BrakeTo = function() end, Teleport = function() end }
Characters.SetPace = function(id, pace) if entities[id] then entities[id].Pace = pace end end
Characters.MoveTo = function(id, at) entities[id].Goal = at end
Characters.StopMoving = function(id) entities[id].Goal = nil end
Characters.Face = function(id, at) entities[id].Aim, entities[id].AimAt = at, now end
local Workspace = { Name = "Workspace", Raycast = function(_, from, way)
	return if columns and way.Y == -5 then { Position = from + way / 2 } else nil end, Blockcast = function() return nil end, GetAttribute = function(_, k) return if k == "AsuraDrustHunt" then on else nil end }
local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace, ReplicatedStorage = { AsurasPath = {
	Shared = { CombatSettings = require("../src/shared/CombatSettings"), BossTypes = {}, BossBodies = Bodies, BossEncounterRules = Rules, WorldDefinitions = World, Overworld = Overworld, BossAttackCatalog = Catalog, EclipseRules = {} },
	Simulation = { CombatRules = {}, WeaponSchema = Weapons } } } }
local parent = { CharacterService = Characters, EncounterHandoff = { defer = function(_, impact) return impact end } }
local env = { game = { GetService = function(_, name) return services[name] end }, script = { Parent = parent }, workspace = Workspace, Workspace = Workspace,
	math = setmetatable({ random = dice }, { __index = math }) }
parent.BossMotion = Scene.load("src/server/Services/BossMotion.luau", env)
parent.BossHazards = Scene.load("src/server/Services/BossHazards.luau", env)
parent.BossAttackService = Scene.load("src/server/Services/BossAttackService.luau", env)
local Hunt = Scene.load("src/server/Services/DrustHunt.luau", env)

local function flat(a, b) return V3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
local function actor(id, position, body)
	local attributes = { AsuraEncounter = if id == BOSS then "VenerableBaize" else nil, AsuraBody = body }
	local e
	local model = { Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end,
		GetScale = function() return if id == BOSS then boss.Scale else 1 end, GetDescendants = function() return {} end, IsA = function(_, c) return c == "Model" end }
	function model:PivotTo(cf) e.Root.Position, e.Root.CFrame = cf.Position, cf end
	local root = { Position = position, CFrame = CF.new(position), AssemblyLinearVelocity = V3.zero, Size = V3.new(2, 2, 1), Anchored = false }
	function root:SetNetworkOwner() end
	e = { Id = id, Kind = if id == BOSS then "Enemy" else "Player", Fighter = { State = "Idle", ActiveHP = 1000, MaxHP = 1000, Weapon = if id == BOSS then "Unarmed" else "Jian", ReachBonus = 0 },
		Model = model, Humanoid = { HipHeight = 3 }, Root = root, Moved = now }
	entities[id] = e
	return e
end
-- One tick of his walk as CharacterService does it: at most 18 studs and 70 degrees a second, easing in, and he turns onto his path before he walks it.
local function stride(e, dt)
	if e.Root.Anchored or e.Fighter.State ~= "Idle" then e.Moved = now; return end
	local look, at = e.Root.CFrame.LookVector, e.Root.Position
	local way = if e.Goal then V3.new(e.Goal.X - at.X, 0, e.Goal.Z - at.Z) else V3.zero
	local aim = if e.Aim and now - e.AimAt <= 0.25 then e.Aim - at elseif way.Magnitude > 0.5 then way else nil
	local yaw = math.atan2(-look.X, -look.Z)
	if aim then
		local off = (math.atan2(-aim.X, -aim.Z) - yaw + math.pi) % (2 * math.pi) - math.pi
		yaw += math.clamp(off, -TURN * dt, TURN * dt)
	end
	if way.Magnitude <= 0.5 or look:Dot(way.Unit) < 0.5 then e.Moved = now; way = V3.zero end
	local speed = math.min(boss.MoveSpeedCap, 22.4 * (e.Pace or 1)) * math.clamp((now - e.Moved) / RAMP, 0, 1)
	e.Root.Position = at + (if way.Magnitude > 0 then way.Unit * math.min(speed * dt, way.Magnitude) else V3.zero)
	e.Root.CFrame = CF.new(e.Root.Position) * CF.Angles(0, yaw, 0)
end
-- `seconds` of the fight from the start: he stands 30 studs from the arena's middle, the players where `places` says ({x, z} from it).
-- `play(id, e, him, t)` returns a player's velocity. Every warning and every tick are kept.
local function fight(seconds, places, play, phase, each)
	table.clear(cues); table.clear(entities); Hunt.reset(BOSS); parent.BossMotion.cancel(BOSS); parent.BossAttackService.cancel(BOSS)
	now += 100
	local him = actor(BOSS, V3.new(HOME.X, FLOOR, HOME.Z), if phase == 2 then "BaizeSculpt" else "BaizeP1Sculpt")
	local allowed = {}
	for i, at in places do actor(i, V3.new(HOME.X + at[1], FLOOR, HOME.Z + at[2])); allowed[i] = true end
	local from = now
	local r = { Blows = {}, Idle = 0, Longest = 0, Path = 0, High = 0, From = from }
	local since, form = from, 1
	while now - from < seconds do
		now += 1 / 60
		for i in places do
			local p = entities[i]
			p.Root.Position += play(i, p, him, now - from) / 60
		end
		local before, count = him.Root.Position, #cues
		if each then each(him, now - from) end
		local is = if type(phase) == "function" then phase(now - from) else phase or 1
		if is ~= form then form = is; parent.BossAttackService.cancel(BOSS); Hunt.reset(BOSS) end -- AIService.beginTransition wipes his memory
		local look = him.Root.CFrame.LookVector
		local mine = Hunt.step(BOSS, boss, is, allowed, now)
		stride(him, 1 / 60)
		r.Mine = mine
		r.Most = math.max(r.Most or 0, math.deg(math.acos(math.clamp(look:Dot(him.Root.CFrame.LookVector), -1, 1))) * 60)
		local moved = flat(him.Root.Position, before)
		r.Path += moved
		r.High = math.max(r.High, him.Root.Position.Y - FLOOR)
		for i = count + 1, #cues do
			local c = cues[i]
			if c.Kind == "Telegraph" then
				local prey = c.Data.target and entities[c.Data.target]
				table.insert(r.Blows, { Move = c.Data.move, At = now - from, Impact = c.Data.impact - from, Prey = c.Data.target, Held = c.Data.impact - now > 2.2,
					Gap = prey and flat(prey.Root.Position, him.Root.Position), Stand = him.Root.Position, Still = 0, Warned = c.Data.impact - now, X = c.Data.x, Z = c.Data.z })
				r.Longest = math.max(r.Longest, now - since)
			elseif c.Kind == "BossStrike" then since = now
			elseif c.Kind == "ShockwaveLock" then r.Blows[#r.Blows].X, r.Blows[#r.Blows].Z = c.Data.x, c.Data.z end
		end
		local b = r.Blows[#r.Blows]
		if b and b.Move == "Pounce" and now - from < b.Impact - 0.52 then b.Still = math.max(b.Still, flat(him.Root.Position, b.Stand)) end
	end
	r.Him = him
	return r
end
local function stand() return V3.zero end
local function kind(r, name) local n = 0; for _, b in r.Blows do if b.Move == name then n += 1 end end return n end

-- 1. Against somebody who only stands: he circles first, then freezes and springs, again and again.
do
	seed = 1
	local r = fight(120, { { 0, 40 } }, stand)
	check("he begins with a circle: no blow in the first three seconds", r.Blows[1] and r.Blows[1].At >= 3 and r.Blows[1].At < 6.5, r.Blows[1] and r.Blows[1].At)
	check("his first blow is the pounce", r.Blows[1] and r.Blows[1].Move == "Pounce")
	local still, far, near = 0, 0, 99
	for _, b in r.Blows do if b.Move == "Pounce" then still, far, near = math.max(still, b.Still), math.max(far, b.Gap), math.min(near, b.Gap) end end
	check("he stands dead still from the warning until he springs", still < 0.05, still)
	check("he springs from 18 to 34 studs", near >= 18 and far <= 34, near .. " " .. far)
	check("he comes at them ten times a minute or more", kind(r, "Pounce") >= 14, kind(r, "Pounce"))
	check("never eight seconds from his last blow to his next warning", r.Longest < 8, r.Longest)
	check("he is on the move: more than 340 studs a minute, though he claws after every leap", r.Path / 2 > 340, r.Path / 2)
	check("he springs high", r.High > 6, r.High)
	local gaps, same, last = {}, 0, nil
	for i = 2, #r.Blows do
		local g = r.Blows[i].At - r.Blows[i - 1].At
		if last and math.abs(g - last) < 0.05 then same += 1 end
		last = g; table.insert(gaps, g)
	end
	check("no beat to count by: hardly ever the same wait twice running", same <= #gaps * 0.15, same .. " of " .. #gaps)
end
-- 2. The held freeze: never among the first two, never two in a row, about one in four over a long time.
do
	seed = 7
	local r = fight(600, { { 0, 40 } }, stand)
	local n, held, pair, before, early = 0, 0, 0, false, false
	for _, b in r.Blows do
		if b.Move ~= "Pounce" then continue end
		n += 1
		if b.Held then held += 1; if before then pair += 1 end; if n <= 2 then early = true end end
		before = b.Held
	end
	check("the held freeze comes, but not among the first two and never twice running", held > 0 and pair == 0 and not early, held .. " of " .. n .. ", pairs " .. pair)
	check("about one in four is held", held / n > 0.15 and held / n < 0.35, held / n)
end
-- 3. Beside the sister he leaps at nobody in his first form; there his claws run into his bite. In the second she shelters nobody.
do
	seed = 3
	local r = fight(60, { { 5, 3 } }, stand)
	check("first form, beside her: no pounce", kind(r, "Pounce") == 0, kind(r, "Pounce"))
	check("but claws and bite", kind(r, "FeralClaws") >= 5 and kind(r, "RidgeMaw") >= 5, kind(r, "FeralClaws") .. " " .. kind(r, "RidgeMaw"))
	local chained = true
	for i, b in r.Blows do if b.Move == "FeralClaws" and r.Blows[i + 1] and (r.Blows[i + 1].Move ~= "RidgeMaw" or r.Blows[i + 1].At - b.Impact > 0.1) then chained = false end end
	check("the bite follows the claws at once", chained)
	-- in a string too no blow is warned for less than today (claws 0.9 s, bite 1.15 s: the floors of test_boss_phase_pieces)
	local least = { FeralClaws = 99, RidgeMaw = 99 }
	for form = 1, 2 do
		seed = 41
		for _, b in fight(90, { { 0, 20 } }, stand, form).Blows do if least[b.Move] then least[b.Move] = math.min(least[b.Move], b.Warned) end end
	end
	check("no blow of a string is warned for less than today", least.FeralClaws >= 0.9 - 1e-6 and least.RidgeMaw >= 1.15 - 1e-6 and least.RidgeMaw < 99, least.FeralClaws .. " " .. least.RidgeMaw)
	r = fight(60, { { 5, 3 } }, stand, 2)
	check("second form: he springs at whoever stands beside her", kind(r, "Pounce") >= 4, kind(r, "Pounce"))
	-- who runs to her while his mark follows them: it stays outside
	seed = 5
	local worst = 99
	r = fight(90, { { 0, 30 } }, function(_, p, him, t)
		local to = V3.new(HOME.X - p.Root.Position.X, 0, HOME.Z - p.Root.Position.Z)
		local warned = him.Model:GetAttribute("AsuraBossAttack") == "PerilousThrust"
		if warned then return if to.Magnitude > 2 then to.Unit * SPEED else V3.zero end
		return if to.Magnitude < 30 then to.Unit * -SPEED else V3.zero
	end)
	for _, b in r.Blows do if b.Move == "Pounce" then worst = math.min(worst, math.sqrt((b.X - HOME.X) ^ 2 + (b.Z - HOME.Z) ^ 2)) end end
	check("a mark that follows somebody to her stops outside her place, all of it", kind(r, "Pounce") > 3 and worst >= 19.9, worst)
end
-- 4. Pressed against his flank, wherever he turns: he springs away, comes round in the air and freezes again.
do
	seed = 11
	local jumps, least, off = 0, 99, 0
	local was, up = nil, false
	local r = fight(60, { { 60, 0 } }, function(_, p, him)
		local side = him.Root.CFrame.RightVector
		local to = him.Root.Position + side * 8 - p.Root.Position
		return if to.Magnitude > 0.6 then V3.new(to.X, 0, to.Z).Unit * SPEED else V3.zero
	end, 2, function(him, t)
		local flying = t > 4 and him.Root.Anchored and him.Model:GetAttribute("AsuraBossAttack") == nil
		if flying and not up then was = him.Root.Position end
		if up and not flying and was then
			jumps += 1
			least = math.min(least, flat(was, him.Root.Position))
			local to = entities[1].Root.Position - him.Root.Position
			off = math.max(off, math.deg(math.acos(math.clamp(him.Root.CFrame.LookVector:Dot(V3.new(to.X, 0, to.Z).Unit), -1, 1))))
		end
		up = flying
	end)
	check("he springs away from whoever presses his flank", jumps >= 5, jumps)
	check("a good leap each time, and he stays in his arena", least >= 12 and flat(r.Him.Root.Position, HOME) < boss.Arena.Size.X, least)
	check("he lands with his face toward them", off < 75, off)
end
-- 5. Two of them take turns as his prey.
do
	seed = 13
	local r = fight(90, { { 0, 40 }, { 12, 44 } }, stand)
	local turns, n, last = 0, 0, nil
	for _, b in r.Blows do if b.Move == "Pounce" then n += 1; if last and b.Prey ~= last then turns += 1 end; last = b.Prey end end
	check("two players: he never springs at the same one twice running", n > 5 and turns == n - 1, turns .. " of " .. n)
	-- one rests beside her: the other is hunted all the same, and the one who rests is still visited
	seed = 13
	r = fight(90, { { 5, 3 }, { 0, 45 } }, stand)
	local leapt, visited = 0, 0
	for _, b in r.Blows do if b.Move == "Pounce" and b.Prey == 2 then leapt += 1 elseif b.Move == "FeralClaws" and flat(b.Stand, HOME) < 25 then visited += 1 end end
	check("whoever rests beside her does not keep him from the other", leapt >= 4 and visited >= 4, leapt .. " " .. visited)
end
-- 6. First form: every circle bends back to her, he goes out only as far as he must, and nobody left means he hands back.
do
	seed = 17
	local out = 0
	local r = fight(60, { { 0, 60 } }, stand)
	for _, b in r.Blows do if b.Move == "Pounce" then out = math.max(out, flat(b.Stand, HOME)) end end
	check("he springs from no further than 45 studs from her", kind(r, "Pounce") >= 5 and out <= 47, out)
	r = fight(60, { { 0, 100 } }, stand)
	check("whoever keeps far off is hunted too: no free place in his arena", kind(r, "Pounce") >= 4, kind(r, "Pounce"))
	entities[1].Fighter.State = "KO"
	parent.BossAttackService.cancel(BOSS)
	check("with nobody left to hunt the ordinary mind has him", Hunt.step(BOSS, boss, 1, { [1] = true }, now) == false)
end
-- 7. A stun in the middle of a leap: he comes down free, not hanging in the air.
do
	seed = 11
	local stunned = nil
	local r = fight(30, { { 60, 0 } }, function(_, p, him)
		local to = him.Root.Position + him.Root.CFrame.RightVector * 8 - p.Root.Position
		return if to.Magnitude > 0.6 then V3.new(to.X, 0, to.Z).Unit * SPEED else V3.zero
	end, 2, function(him, t)
		if not stunned and him.Root.Anchored and him.Root.Position.Y > FLOOR + 2 and him.Model:GetAttribute("AsuraBossAttack") == nil then stunned = t; him.Fighter.State = "Hitstun" end
		if stunned and t > stunned + 0.1 and t < stunned + 0.2 then him.Free = him.Free ~= false and not him.Root.Anchored end
		if stunned and t > stunned + 0.5 then him.Fighter.State = "Idle" end
	end)
	check("a stun ends his leap and he is free to fall", stunned and r.Him.Free == true, stunned)
	check("and he hunts on afterwards", #r.Blows > 2 and r.Blows[#r.Blows].At > (stunned or 0) + 2)
	-- the switch goes off, or the fight ends, while he is up: BossTactics clears his memory, and that ends the flight
	seed = 11
	local up = nil
	fight(20, { { 60, 0 } }, function(_, p, him)
		local to = him.Root.Position + him.Root.CFrame.RightVector * 8 - p.Root.Position
		return if to.Magnitude > 0.6 then V3.new(to.X, 0, to.Z).Unit * SPEED else V3.zero
	end, 2, function(him)
		if up == nil and him.Root.Anchored and him.Root.Position.Y > FLOOR + 2 and him.Model:GetAttribute("AsuraBossAttack") == nil then Hunt.reset(BOSS); up = him.Root.Anchored end
	end)
	check("cleared in the middle of a leap, he does not stay hanging", up == false, up)
end
-- 8. His second form: he goes back and stands over her once, his first leap from there comes alone, and from then on they come in pairs.
do
	seed = 19
	local spot, still, since = nil, 0, 0
	local r = fight(70, { { 0, 40 } }, stand, function(t) return if t < 12 then 1 else 2 end, function(him, t)
		if t > 12 and t < 18 and not him.Model:GetAttribute("AsuraBossAttack") and flat(him.Root.Position, HOME) < 10 then
			if spot and flat(spot, him.Root.Position) < 0.01 then still = math.max(still, t - since) else spot, since = him.Root.Position, t end
		end
	end)
	check("his second form begins with him standing over her, still, for a second and a half", still >= 1.4 and still < 2.5, still)
	local leaps = {}
	for i, b in r.Blows do if b.At > 12 and b.Move == "Pounce" then b.Since = b.At - (if r.Blows[i - 1] then r.Blows[i - 1].Impact else 0); table.insert(leaps, b) end end
	check("his first leap after it comes from beside her, with the long warning", leaps[1] and flat(leaps[1].Stand, HOME) < 12 and leaps[1].Warned > 1.9, leaps[1] and flat(leaps[1].Stand, HOME))
	check("and alone: the next one has the long warning again", leaps[2] and leaps[2].Warned > 1.9, leaps[2] and leaps[2].Warned)
	local pairs_, broken = 0, 0
	for i = 2, #leaps do
		if leaps[i].Warned < 1.6 then
			pairs_ += 1
			local gap = leaps[i].Since -- his last bite out of the first leap, then away and up again
			if leaps[i - 1].Warned < 1.6 or gap > 2.6 or gap < 1.2 then broken += 1 end
		end
	end
	check("from then on they come in pairs: the second follows within 2.6 s of his last bite, warned for 1.55", pairs_ >= 3 and broken == 0, pairs_ .. " " .. broken)
	-- whoever deflects the first ends the pair
	seed = 19
	local met = {}
	r = fight(70, { { 0, 40 } }, stand, 2, function(him, t)
		local b = him and cues[#cues]
		if b and b.Kind == "BossStrike" and not met[b] then met[b] = true; heard({ Kind = "DeflectSpark", Source = 1, Target = BOSS }) end
	end)
	local second = 0
	for _, b in r.Blows do if b.Move == "Pounce" and b.Warned < 1.6 then second += 1 end end
	check("a deflect ends the pair", kind(r, "Pounce") > 5 and second == 0, second .. " of " .. kind(r, "Pounce"))
	-- in company the second is for the other one
	seed = 23
	r = fight(80, { { 0, 40 }, { 14, 44 } }, stand, 2)
	local other, n, before = 0, 0, nil
	for _, b in r.Blows do
		if b.Move ~= "Pounce" then continue end
		if b.Warned < 1.6 and before then n += 1; if b.Prey ~= before.Prey then other += 1 end end
		before = b
	end
	check("in company the second leap is for the other one", n >= 4 and other == n, other .. " of " .. n)
end
-- 9. The great leap: from the nearest column that stands clear of them, up no faster than he could, and at most once in twenty seconds.
do
	columns, seed = true, 29
	local fastest, before, far, tall, top = 0, nil, 99, 0, nil
	local r = fight(120, { { 0, 60 } }, stand, 1, function(him, t)
		if him.Model:GetAttribute("AsuraBossAttack") == "Leap" then
			if before then fastest = math.max(fastest, (him.Root.Position - before).Magnitude * 60) end
			before = him.Root.Position
			tall = math.max(tall, before.Y - FLOOR)
			if before.Y - FLOOR > 25 and not top then top = before end
			if top then far = math.min(far, flat(top, entities[1].Root.Position)) end
		else before = nil end
	end)
	local great, last, apart = {}, nil, 999
	for _, b in r.Blows do if b.Move == "MeteorPounce" then table.insert(great, b); if last then apart = math.min(apart, b.At - last) end; last = b.At end end
	check("the great leap comes, the first after 18 s, then at most every 20", #great >= 3 and #great <= 6 and great[1].At >= 18 and apart >= 20, #great .. " " .. apart)
	check("he goes up onto a column", tall > 28, tall)
	check("never faster than a body could", fastest < 170, fastest)
	check("he comes round to it, no snap", r.Most < 420, r.Most)
	check("it is warned for two seconds and more", great[1] and great[1].Warned >= 2.4, great[1] and great[1].Warned)
	local rest = 99
	for i, b in r.Blows do if b.Move == "MeteorPounce" and r.Blows[i + 1] then rest = math.min(rest, r.Blows[i + 1].At - b.Impact) end end
	check("and leaves him open while his wave runs out", rest >= 3, rest)
	local ring = (function() for _, a in Catalog.BaizeHunt do if a.Id == "MeteorPounce" then return a end end end)()
	check("his wave hits as far as it is drawn (Combat, 24 Dec)", (ring.Duration or ring.Radius / ring.Speed) >= ring.Radius / ring.Speed - 1e-6, ring.Duration)
	columns = false
	r = fight(60, { { 0, 60 } }, stand)
	check("where no column is built he does not try", kind(r, "MeteorPounce") == 0, kind(r, "MeteorPounce"))
end
-- 10. His clips (Boss rigs' times): which step he takes round his prey, and the clips of each leap, run together at the server's moments.
do
	-- somebody who keeps his distance: backs off and round from whoever is near, and never leaves the middle of the arena
	local function wary(_, e, him)
		local off, back = flat(e.Root.Position, him.Root.Position), flat(e.Root.Position, HOME)
		local away, mid = V3.new(e.Root.Position.X - him.Root.Position.X, 0, e.Root.Position.Z - him.Root.Position.Z), V3.new(HOME.X - e.Root.Position.X, 0, HOME.Z - e.Root.Position.Z)
		if off > 28 or off < 0.1 then return V3.zero end
		local way = away.Unit + (if back > 50 then mid.Unit * 2 else V3.zero)
		return if way.Magnitude > 0.1 then way.Unit * 20 else V3.zero
	end
	for form = 1, 2 do
		seed = 40 + form
		local lists, wrong, quick, seen, last, steps, sideways, slid = {}, nil, nil, {}, nil, 0, 0, 0
		local before = nil
		local r = fight(150, { { 0, 40 } }, wary, form, function(him)
			local gait, stamp = him.Model:GetAttribute("AsuraBossGait"), him.Model:GetAttribute("AsuraBossClips")
			if stamp ~= last then last = stamp; table.insert(lists, { At = now, Steps = Clips.readSequence(stamp or "") }) end
			local at, look = him.Root.Position, him.Root.CFrame.LookVector
			if before and gait then
				seen[gait] = true
				local v = V3.new((at.X - before.X) * 60, 0, (at.Z - before.Z) * 60)
				local to = V3.new(entities[1].Root.Position.X - at.X, 0, entities[1].Root.Position.Z - at.Z)
				local right = V3.new(-look.Z, 0, look.X)
				local most = if string.sub(gait, 1, 5) == "Stalk" then Clips.Stalk.VenerableBaize[gait][form] * 1.4 elseif string.sub(gait, 1, 7) == "TurnOut" then 1.6 else 2.8
				if v.Magnitude > most + 0.05 then quick = gait .. " " .. v.Magnitude end
				if string.sub(gait, 1, 5) == "Stalk" and to.Magnitude > 1 then
					steps += 1
					if (right:Dot(to) > 0) ~= (gait == "StalkLeft") then wrong = (wrong or 0) + 1 end -- he circles to his left: his prey is on his right hand
					if v.Magnitude > 1 then sideways += 1; if look:Dot(v.Unit) < 0.7 then slid += 1 end end
				end
			end
			before = at
		end)
		check("form " .. form .. ": he stalks both ways round, turning out of it and in again", seen.StalkLeft and seen.StalkRight and (seen.TurnOutLeft or seen.TurnOutRight) and (seen.TurnInLeft or seen.TurnInRight),
			(function() local l = {}; for k in seen do table.insert(l, k) end; return table.concat(l, " ") end)())
		check("form " .. form .. ": his prey is on the side the clip looks to", steps > 300 and (wrong or 0) <= steps * 0.02, tostring(wrong) .. " of " .. steps)
		check("form " .. form .. ": never faster than his paws can go", quick == nil, quick)
		check("form " .. form .. ": he walks the way his body points", sideways > 200 and slid <= sideways * 0.02, slid .. " of " .. sideways)
		local whole, bad, froze = 0, nil, 0
		for _, b in r.Blows do
			if b.Move ~= "Pounce" then continue end
			local list = nil
			for _, l in lists do if math.abs(l.At - (r.From + b.At)) < 0.04 and #l.Steps > 0 then list = l.Steps end end
			local n, by = {}, {}
			for _, s in list or {} do table.insert(n, s.Name); by[s.Name] = s end
			local hit, at, from = r.From + b.Impact, nil, nil
			if not (by.Pounce and by.Catch) or math.abs(by.Catch.At - hit) > 0.02 or math.abs(by.Pounce.At - (hit - 0.5)) > 0.02 or math.abs(by.Pounce.Rate - 1.1) > 0.02 then bad = table.concat(n, " "); continue end
			for _, s in list :: any do -- each clip begins where the one before it leaves off: Freeze stands for Coil at 0.35 and CoilLanded at 0.3
				local where = if s.Name == "CoilLanded" then s.From + 0.05 elseif s.Name == "Freeze" then 0.35 else s.From
				if at and s.Name == "Pounce" and math.abs(from + s.At - at - 1.1) > 0.06 then bad = "Pounce out of " .. from + s.At - at end
				if at and s.Name == "Freeze" and math.abs(from + s.At - at - 0.35) > 0.06 then bad = "Freeze out of " .. from + s.At - at end
				if s.Name == "Freeze" then froze += 1 end
				if s.Name ~= "Catch" then at, from = s.At, where end
				if s.Name == "Freeze" then at = nil end
			end
			whole += 1
		end
		check("form " .. form .. ": every leap has its clips, each on the last pose of the one before", bad == nil and whole >= 10, tostring(bad) .. " " .. whole)
		check("form " .. form .. ": the held stillness breathes", froze >= 1, froze)
	end
	-- the second of a pair, on somebody who stands: he loads out of his landing, with no step and no stand between
	seed = 13
	local before, pairs_, out = "", 0, 0
	fight(60, { { 0, 40 } }, stand, 2, function(him)
		local stamp = him.Model:GetAttribute("AsuraBossClips") or ""
		if stamp ~= before then
			if string.sub(before, 1, 10) == "SpringAway" and string.find(stamp, "Pounce", 1, true) then
				pairs_ += 1
				if string.sub(stamp, 1, 10) == "CoilLanded" then out += 1 end
			end
			before = stamp
		end
	end)
	check("a second leap loads out of his landing", pairs_ >= 3 and out >= pairs_ * 0.8, out .. " of " .. pairs_)
	-- what is left of a list never stays on him: not while he walks off after his stand over her, and not after a landing; but the landing plays
	local function trail(seconds, places, play, form)
		local bad, cut, springs, swaps, last, gait, down, at, old, since = nil, 0, 0, 0, "", nil, nil, nil, "", 0
		local r = fight(seconds, places, play, form, function(him)
			local stamp, step = him.Model:GetAttribute("AsuraBossClips") or "", him.Model:GetAttribute("AsuraBossGait")
			local on = nil
			for _, s in Clips.readSequence(stamp) do if s.At <= now then on = s end end
			if on and now - on.At < 0.05 then on = nil end -- the last step of the flight itself is no walk
			local pace = if at then flat(him.Root.Position, at) * 60 else 0
			if on and pace > 3 and (on.Name == "Vigil" or on.Name == "CoilLanded" or on.Name == "Caught") then bad = on.Name .. " at " .. math.floor(pace) end
			if string.sub(last, 1, 10) == "SpringAway" and stamp ~= last then
				down = Clips.readSequence(last)[2].At
				if stamp == "" and now < down + 0.28 then cut += 1 end
				springs += 1
			end
			if step ~= gait then -- one step for less than 0.3 s between two others of the same kind (a short turn that ends in his leap is none), or out again on the same way round
				if (step == old and now - since < 0.3 and (step or stamp == "")) or (step and gait and string.sub(step, 1, 7) == "TurnOut" and string.sub(gait, 1, 5) == "Stalk" and string.sub(step, 8) == string.sub(gait, 6)) then swaps += 1 end
				old, since = gait, now
			end
			last, gait, at = stamp, step, him.Root.Position
		end)
		return bad, cut, springs, swaps, r
	end
	seed = 23
	local bad = trail(20, { { 0, 95 } }, stand, function(t) return if t < 2 then 1 else 2 end)
	check("he does not walk off in the pose of his stand over her", bad == nil, bad)
	seed = 29
	local bad2, cut, springs = trail(90, { { 0, 30 }, { 0, -30 } }, function(i, p, him, t) return if i == 1 then V3.zero else V3.new(math.sin(t) * 20, 0, 0) end, 2)
	check("and a landing is never cut off nor walked in", bad2 == nil and cut == 0 and springs >= 5, tostring(bad2) .. " " .. cut .. " of " .. springs)
	-- in the open, in a corner, and along the wall after somebody who runs up and down it
	local edge = boss.Arena.Size.X / 2 - 4
	for name, c in { open = { { 0, 40 }, 0 }, corner = { { edge, edge }, 0 }, wall = { { edge, 0 }, 14 } } do
		local n, blows = 0, 0
		for form = 1, 2 do for k = 1, 2 do
			seed = 100 + k
			local _, _, _, swaps, r = trail(60, { c[1] }, function(_, _, _, t) return V3.new(0, 0, c[2] * math.cos(t / 3)) end, form)
			n, blows = n + swaps, blows + #r.Blows
		end end
		check("he does not flicker between two steps (" .. name .. ")", n <= 3, n .. " in four minutes, " .. blows .. " blows")
	end
	-- turned aside he reels instead of standing
	seed = 19
	local met, reeled = {}, 0
	fight(40, { { 0, 40 } }, stand, 1, function(him)
		local b = cues[#cues]
		if b and b.Kind == "BossStrike" and not met[b] then met[b] = true; heard({ Kind = "DeflectSpark", Source = 1, Target = BOSS }) end
		if string.sub(him.Model:GetAttribute("AsuraBossClips") or "", 1, 6) == "Caught" and not met[him.Model:GetAttribute("AsuraBossClips")] then
			met[him.Model:GetAttribute("AsuraBossClips")] = true
			reeled += 1
		end
	end)
	check("a deflected leap ends in the long stagger's clip", reeled >= 3, reeled)
	local him = entities[BOSS]
	Hunt.reset(BOSS)
	check("and nothing of it stays on him when the hunt ends", him.Model:GetAttribute("AsuraBossClips") == nil and him.Model:GetAttribute("AsuraBossGait") == nil and him.Pace == 1)
end
-- 10b. He runs on out of a leap nobody turned aside, and snaps back at whoever strikes on and on.
do
	local function after(r, move) -- what follows this blow, and how soon after its hit
		local n, atOnce, bad = 0, 0, nil
		for i, b in r.Blows do
			local next = r.Blows[i + 1]
			if b.Move ~= move or not next then continue end
			n += 1
			if next.At - b.Impact <= 0.25 then atOnce += 1 elseif not bad then bad = next.Move .. " after " .. next.At - b.Impact end
		end
		return n, atOnce, bad
	end
	seed = 43
	local r = fight(90, { { 0, 40 } }, stand)
	local n, atOnce, bad = after(r, "Pounce")
	check("out of every leap nobody turned aside he runs on into his claws", n > 5 and atOnce == n, atOnce .. " of " .. n .. " " .. tostring(bad))
	seed = 47
	r = fight(90, { { 0, 40 } }, stand, 2)
	local strings, whole = 0, 0
	for i, b in r.Blows do
		local claw, bite = r.Blows[i + 1], r.Blows[i + 2]
		if b.Move ~= "Pounce" or not bite then continue end
		strings += 1
		if claw.Move == "FeralClaws" and bite.Move == "RidgeMaw" and bite.At - claw.Impact < 0.1 then whole += 1 end
	end
	check("in his second form the bite follows as well", strings > 5 and whole == strings, whole .. " of " .. strings)
	seed = 53
	local met = {}
	r = fight(90, { { 0, 40 } }, stand, 1, function()
		local b = cues[#cues]
		if b and b.Kind == "BossStrike" and not met[b] then met[b] = true; heard({ Kind = "DeflectSpark", Source = 1, Target = BOSS }) end
	end)
	n, atOnce = after(r, "Pounce")
	check("a deflect spares them the claws: he stands open", n > 5 and atOnce == 0, atOnce .. " of " .. n)
	local function struck(share) -- beside her, struck for this much of his life after each of his blows
		seed = 59
		local seen = {}
		return fight(60, { { 5, 3 } }, stand, 1, function(him)
			local b = cues[#cues]
			if b and b.Kind == "BossStrike" and not seen[b] then seen[b] = true; him.Fighter.ActiveHP -= share * him.Fighter.MaxHP end
		end)
	end
	n, atOnce = after(struck(0.03), "RidgeMaw") -- beside her every claw leads into a bite: that bite is the last of its string, the snap comes after it
	check("struck hard in his opening he snaps back at once, every other bite", n > 5 and math.abs(atOnce - n / 2) <= 1, atOnce .. " of " .. n)
	n, atOnce = after(struck(0.02), "RidgeMaw")
	check("a light blow or two is not enough", n > 3 and atOnce == 0, atOnce .. " of " .. n)
	r = struck(0.03)
	local row, most, least = 0, 0, 99
	for i, b in r.Blows do
		local before = r.Blows[i - 1]
		row = if before and b.At - before.Impact <= 0.25 then row + 1 else 0
		most = math.max(most, row)
		if row > 0 and b.Move == "RidgeMaw" then least = math.min(least, b.Warned) end
	end
	check("never twice running: after it he stands open", most <= 2, most)
	check("and it is warned for as long as any bite in a string", least >= 1.15 - 1e-6 and least < 99, least)
end
-- 11. Off: he is today's Drust.
on = false
check("switched off, or for any other boss, it takes nobody", not Hunt.on(boss) and (function() on = true; local other = Hunt.on(World.Bosses.SlumberingTitan); on = false; return not other end)())
print(string.format("drust hunt: %d passed, %d failed", passed, failed))
if failed > 0 then error("drust hunt suite failed") end
