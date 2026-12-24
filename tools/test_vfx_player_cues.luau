--!nonstrict
-- The player-side cues the VFX kit draws from: the Pull/Launch connect cue (WeaponEffects), the pillar points on SpellRelease
-- and the burn attributes (SpellEffects), the ward and elixir records the rules keep (CombatRules) and the WardBreak,
-- HealDrink, HealComplete and HealInterrupted cues sent from them (CharacterService). The real WeaponEffects, SpellEffects and
-- CombatRules run on stub entities; the CharacterService functions are cut out of its source and run against them.
-- What is checked is each payload's shape (field types, finite numbers), that it appears exactly when the thing happens, and
-- that damage, state and the event list are what they were. Nothing is drawn and no client is involved: not a Studio run.
-- Run from the project root: python3 tools/lune_compat.py tools/test_vfx_player_cues.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local Combat = require("../src/simulation/CombatRules")
local Spells = require("../src/simulation/SpellSchema")
local SpellRules = require("../src/simulation/SpellRules")
local Settings = require("../src/shared/CombatSettings")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else "")) end
end
local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end
local function near(a: any, b: number): boolean
	return finite(a) and math.abs(a - b) < 1e-6
end
-- The keys of a table, sorted and joined, to compare a payload's whole shape.
local function keysOf(t: any): string
	local list = {}
	for key in t do table.insert(list, tostring(key)) end
	table.sort(list)
	return table.concat(list, ",")
end
local function ofKind(list: any, kind: string): { any }
	local found = {}
	for _, cue in list do
		if cue.Kind == kind then table.insert(found, cue) end
	end
	return found
end
local function model()
	local attrs, sets = {}, {}
	local m = { Attrs = attrs, Sets = sets }
	function m:SetAttribute(key, value) attrs[key] = value; table.insert(sets, key) end
	function m:GetAttribute(key) return attrs[key] end
	return m
end
local function root(at: any, look: any?)
	return { Position = at, CFrame = CF.new(at), AssemblyLinearVelocity = V3.new(0, 0, 0), AssemblyMass = 10, Parent = {}, Look = look }
end

-------------------------------------------------------------------------------------------------
-- 1. Pull and Launch: the connect cue, on the real WeaponEffects
-------------------------------------------------------------------------------------------------
local wCues, wEntities, wArts, wMade, steps = {}, {}, {}, {}, {}
local wNow = 0 -- the server clock (Characters.Now): the time of the step that is running
local outcomes: { [number]: string } = {}
local wCombat = { isInvulnerable = function(f: any) return f.Invulnerable == true end }
local wChars = {
	OnEntityRemoved = function() return function() end end,
	OnStep = function(fn) table.insert(steps, fn); return function() end end,
	Subscribe = function() return function() end end,
	Now = function() return wNow end,
	Entities = function() return wEntities end,
	Cue = function(kind, id, data) table.insert(wCues, { Kind = kind, Source = id, Data = data }) end,
	ResolveWeaponHit = function(_, targetId) return outcomes[targetId] or "Hit" end,
}
local wMagic = { ReleaseArt = function(e, effect, now) table.insert(wArts, { e.Id, effect, now }) end }
local wGeometry = {
	endpoint = function(origin, direction, distance) return origin + direction * distance end,
	targets = function(source, _, _)
		local list = {}
		for id, e in wEntities do
			if e ~= source and e.Targetable then table.insert(list, e) end
		end
		table.sort(list, function(a, b) return a.Id < b.Id end)
		return list
	end,
}
local wGame = { GetService = function()
	return { AddItem = function() end, WaitForChild = function() return { Shared = { CombatSettings = Settings }, Simulation = { CombatRules = wCombat } } end }
end }
local WeaponEffects = Scene.load("src/server/Services/WeaponEffects.luau", {
	game = wGame, task = { delay = function() end },
	Instance = { new = function(kind) local made = { Class = kind }; table.insert(wMade, made); return made end },
	Enum = { ActuatorRelativeTo = { World = 1 } },
	script = { Parent = { CharacterService = wChars, MagicService = wMagic, SpellGeometry = wGeometry } },
})
WeaponEffects.Start()
local function tick(now: number, dt: number) wNow = now; steps[1](now, dt) end

local PULL = { Id = "ChainScytheHeavy", Effect = "Pull", Reach = 10, Timing = { StartupSeconds = 0.3, TotalSeconds = 1.1 } }
local LAUNCH = { Id = "TwinDaggersHeavy", Effect = "Launch", Reach = 10, Timing = { StartupSeconds = 0.3, TotalSeconds = 1.1 } }
local startCount = 0
-- A fresh attacker at the origin facing -Z, mid-move; `foes` are { id, z, boss, invulnerable } rows. Returns the attacker and foes by id.
local function arena(move: any, foes: { any }, state: string?)
	table.clear(wEntities); table.clear(wCues); table.clear(wArts); table.clear(wMade); table.clear(outcomes)
	startCount += 1
	local attacker = { Id = 1, Boss = false, Root = root(V3.new(0, 0, 0)),
		Fighter = { Move = move, State = state or "Active", MoveStart = 50 + startCount, ReachBonus = 0 } }
	wEntities[1] = attacker
	local byId = {}
	for _, row in foes do
		local foe = { Id = row[1], Boss = row[3] == true, Targetable = true, Root = root(V3.new(0, 2, row[2])),
			Fighter = { Invulnerable = row[4] == true } }
		wEntities[row[1]] = foe
		byId[row[1]] = foe
	end
	return attacker, byId
end
local function speed(e: any): number return e.Root.AssemblyLinearVelocity.Y end

do -- a pull on an ordinary foe
	local attacker, foes = arena(PULL, { { 2, -5 } })
	tick(100, 1 / 60)
	local cues = ofKind(wCues, "WeaponEffect")
	check("Pull: exactly one connect cue and nothing else", #cues == 1 and #wCues == 1, #wCues)
	local c = cues[1]
	local d = c and c.Data or {}
	check("Pull: the cue is from the attacker", c ~= nil and c.Source == 1)
	check("Pull: effect, move id and target id", d.effect == "Pull" and d.move == "ChainScytheHeavy" and d.target == 2)
	check("Pull: the target's place at connect, finite numbers", finite(d.x) and finite(d.y) and finite(d.z) and near(d.x, 0) and near(d.y, 2) and near(d.z, -5))
	check("Pull: a foe is pulled to the attacker, not the attacker to the foe", d.pulledSelf == false)
	check("Pull: the server time is the step's", near(d.at, 100))
	check("Pull: the exact field set", keysOf(d) == "at,effect,move,pulledSelf,target,x,y,z", keysOf(d))
	check("Pull: the same two bodies as before (a velocity constraint and its attachment) were made, on the foe",
		#wMade == 2 and wMade[1].Parent == foes[2].Root and wMade[2].Parent == foes[2].Root)
	check("Pull: no art released and no lift", #wArts == 0 and near(speed(foes[2]), 0))
	tick(100.02, 1 / 60)
	check("Pull: the same swing does not cue again", #ofKind(wCues, "WeaponEffect") == 1)
end

do -- a pull on a boss draws the attacker in
	local attacker, foes = arena(PULL, { { 3, -6, true } })
	tick(200, 1 / 60)
	local cue = ofKind(wCues, "WeaponEffect")[1]
	local d = cue and cue.Data or {}
	check("boss Pull: one cue with pulledSelf true", cue ~= nil and #wCues == 1 and d.pulledSelf == true and d.target == 3)
	check("boss Pull: the position is still the boss's own", near(d.x, 0) and near(d.y, 2) and near(d.z, -6))
	check("boss Pull: the attacker is the one moved, as before", #wMade == 2 and wMade[1].Parent == attacker.Root and foes[3].Root.AssemblyLinearVelocity.Y == 0)
end

do -- a launch
	local _, foes = arena(LAUNCH, { { 4, -4 } })
	tick(300, 1 / 60)
	local cue = ofKind(wCues, "WeaponEffect")[1]
	local d = cue and cue.Data or {}
	check("Launch: one cue naming Launch, its move and the foe", cue ~= nil and #wCues == 1 and d.effect == "Launch" and d.move == "TwinDaggersHeavy" and d.target == 4)
	check("Launch: pulledSelf is false and the exact field set", d.pulledSelf == false and keysOf(d) == "at,effect,move,pulledSelf,target,x,y,z")
	check("Launch: the position is read before the lift", near(d.y, 2) and near(d.z, -4))
	check("Launch: the foe is lifted 40 as before, and nothing was pulled", near(speed(foes[4]), 40) and #wMade == 0)
end

do -- no connect, no cue
	local _, foes = arena(PULL, { { 5, -5 } })
	outcomes[5] = "Blocked"
	tick(400, 1 / 60)
	check("a blocked Pull sends no connect cue and pulls nobody", #wCues == 0 and #wMade == 0, #wCues)
	arena(LAUNCH, { { 6, -5 } })
	outcomes[6] = "Whiff"
	tick(410, 1 / 60)
	check("a Launch that does not connect sends no cue and lifts nobody", #wCues == 0)
	_, foes = arena(LAUNCH, { { 7, 5 } }) -- behind an attacker facing -Z
	tick(420, 1 / 60)
	check("a foe behind the attacker is not reached: no cue", #wCues == 0 and near(speed(foes[7]), 0))
	_, foes = arena(PULL, { { 8, -5, false, true } })
	tick(430, 1 / 60)
	check("an invulnerable foe is skipped: no cue", #wCues == 0 and #wMade == 0)
	_, foes = arena(PULL, { { 9, -5, false, true }, { 10, -7 } })
	tick(440, 1 / 60)
	local cue = ofKind(wCues, "WeaponEffect")[1]
	check("the first foe that can be struck is the one named", cue ~= nil and cue.Data.target == 10 and #wCues == 1)
	_, foes = arena(PULL, { { 11, -5 } }, "Startup")
	tick(450, 1 / 60)
	check("during startup only the telegraph goes out, no connect cue", #ofKind(wCues, "WeaponEffect") == 0 and #ofKind(wCues, "SpellStartup") == 1)
	arena({ Id = "WindMove", Effect = "WindSlash", Reach = 10, Timing = { StartupSeconds = 0.3, TotalSeconds = 1 } }, { { 12, -5 } })
	tick(460, 1 / 60)
	arena({ Id = "WindMove", Effect = "WindSlash", Reach = 10, Timing = { StartupSeconds = 0.3, TotalSeconds = 1 } }, { { 13, -5 } }, "Startup")
	tick(470, 1 / 60)
	table.clear(wCues)
	wEntities[1].Fighter.State = "Hitstun"
	tick(470.1, 1 / 60); tick(470.2, 1 / 60)
	local off = ofKind(wCues, "SpellInterrupted")
	check("an art struck out of its startup is called off once", #off == 1 and off[1].Data.spell == "WindSlash" and #wArts == 0)
	arena({ Id = "WindMove", Effect = "WindSlash", Reach = 10, Timing = { StartupSeconds = 0.3, TotalSeconds = 1 } }, { { 12, -5 } })
	tick(480, 1 / 60)
	check("any other effect still goes to the art release and sends no connect cue", #wArts == 1 and wArts[1][2] == "WindSlash" and #wCues == 0)
end

-------------------------------------------------------------------------------------------------
-- 2. SpellEffects: pillar points on SpellRelease, and the burn attributes
-------------------------------------------------------------------------------------------------
local sCues, applied, bodies = {}, {}, {}
local sChars = {
	GetActor = function(id) return bodies[id] end,
	IsHostile = function() return true end,
	ApplyArea = function(source, target, damage, posture, unblockable) table.insert(applied, { source, target, damage, posture, unblockable }); return "Hit" end,
	Cue = function(kind, id, data) table.insert(sCues, { Kind = kind, Source = id, Data = data }) end,
	Entities = function() return bodies end,
}
local sGeometry = {
	endpoint = function(origin, direction, distance) return origin + direction * distance end,
	aim = function(_, _, direction) return direction end,
	ground = function(origin) return origin end,
	teleport = function() end,
	segment = function() return 0 end, shaped = function() return false end, touch = function(e) return e.Root.Position end,
	targets = function(source, origin, range)
		local list, at = {}, {}
		for _, e in bodies do
			if e ~= source and e.Fighter.State ~= "KO" and (e.Root.Position - origin).Magnitude <= range then table.insert(list, e); at[e] = e.Root.Position end
		end
		table.sort(list, function(a, b) return a.Id < b.Id end)
		return list, at
	end,
}
local sGame = { GetService = function()
	return { WaitForChild = function() return { Simulation = { SpellSchema = Spells, SpellRules = SpellRules, CombatRules = Combat } } end }
end }
local SpellEffects = Scene.load("src/server/Services/SpellEffects.luau", {
	game = sGame, script = { Parent = { CharacterService = sChars, SpellGeometry = sGeometry } },
})
local function body(id: number, at: any)
	local b = { Id = id, Model = model(), Fighter = Combat.new(id, "Jian", 0), Root = root(at) }
	bodies[id] = b
	return b
end
local function reset()
	SpellEffects.clear()
	table.clear(bodies); table.clear(sCues); table.clear(applied)
end
local EMBER = Spells.get("EmberCataclysm")
local function burnKeys(b: any): (any, any) return b.Model.Attrs.BurnUntil, b.Model.Attrs.BurnStacks end

do -- pillars: the points the jobs will use, in order
	reset()
	local caster = body(1, V3.new(0, 0, 0))
	body(2, V3.new(10, 0, -5))
	body(3, V3.new(-8, 0, -9))
	SpellEffects.release(caster, "EmberCataclysm", 1, 1000)
	local release = ofKind(sCues, "SpellRelease")[1]
	local d = release and release.Data or {}
	check("pillars: one SpellRelease from the caster", #sCues == 1 and release ~= nil and release.Source == 1)
	check("pillars: every old field is still there", d.spell == "EmberCataclysm" and d.position ~= nil and d.destination ~= nil and d.direction ~= nil and d.travel == 0)
	check("pillars: the exact field set is the old one plus points", keysOf(d) == "destination,direction,points,position,spell,travel", keysOf(d))
	local points = d.points or {}
	check("pillars: one point for each pulse", type(points) == "table" and #points == EMBER.Pulses, #points)
	local want = { { 10, 0, -5 }, { -8, 0, -9 }, { 10, 0, -5 } } -- the foes in turn, as the jobs pick them
	for n, p in points do
		check("pillar " .. n .. ": x, y, z and at are finite numbers and nothing else", finite(p.x) and finite(p.y) and finite(p.z) and finite(p.at) and keysOf(p) == "at,x,y,z", keysOf(p))
		check("pillar " .. n .. ": on the foe it will strike", near(p.x, want[n][1]) and near(p.y, want[n][2]) and near(p.z, want[n][3]))
		check("pillar " .. n .. ": erupts n delays after the release, in server time", near(p.at, 1000 + n * EMBER.Delay), p.at)
	end
	-- The jobs really do pulse at those places and times, in that order.
	table.clear(sCues)
	local seen = {}
	for _, p in points do
		SpellEffects.step(p.at, 1 / 60)
		for _, cue in ofKind(sCues, "SpellPulse") do table.insert(seen, cue.Data.position) end
		table.clear(sCues)
	end
	local same = #seen == #points
	for n, at in seen do same = same and near(at.X, points[n].x) and near(at.Z, points[n].z) end
	check("pillars: each job pulses at its point, at its time, in order", same, #seen)
end

do -- pillars with nobody in range: the points are the aim point
	reset()
	local caster = body(1, V3.new(0, 0, 0))
	SpellEffects.release(caster, "EmberCataclysm", 1, 50)
	local d = sCues[1].Data
	local ok = type(d.points) == "table" and #d.points == EMBER.Pulses
	for n, p in d.points or {} do
		ok = ok and near(p.x, d.destination.X) and near(p.z, d.destination.Z) and near(p.at, 50 + n * EMBER.Delay)
	end
	check("pillars: with no foe every point is the destination", ok)
	reset()
	caster = body(1, V3.new(0, 0, 0))
	SpellEffects.release(caster, "GraveTendrils", 1, 70)
	check("a second pillar spell carries points too", type(sCues[1].Data.points) == "table" and #sCues[1].Data.points == Spells.get("GraveTendrils").Pulses)
end

do -- every other shape leaves the cue exactly as it was
	for _, id in { "ThunderclapPalm", "HeavenlyLightningSpear", "DragonsMaw", "JadeAegis", "AbbotDirge", "FissureSlam", "Thunderfall", "CelestialSupernova", "WindSlash" } do
		reset()
		local caster = body(1, V3.new(0, 0, 0))
		SpellEffects.release(caster, id, 1, 10)
		local release = ofKind(sCues, "SpellRelease")[1]
		check(id .. ": SpellRelease keeps its five fields and gains no points", release ~= nil and keysOf(release.Data) == "destination,direction,position,spell,travel"
			and release.Data.points == nil and release.Data.spell == id, release and keysOf(release.Data))
	end
end

do -- burn: applied, stacked, refreshed, ended
	reset()
	local caster = body(1, V3.new(0, 0, 0))
	local victim = body(2, V3.new(10, 0, -5))
	local bystander = body(3, V3.new(400, 0, 0))
	SpellEffects.release(caster, "EmberCataclysm", 1, 2000)
	local points = sCues[1].Data.points
	SpellEffects.step(1999, 1 / 60)
	check("burn: nothing before a pillar lands", victim.Model.Attrs.BurnUntil == nil and #applied == 0)
	local times = { points[1].at, points[2].at, points[3].at }
	SpellEffects.step(times[1], 1 / 60)
	local u, s = burnKeys(victim)
	check("burn: the first pillar sets the end (4 s on) and one stack", near(u, times[1] + 4) and s == 1, tostring(u) .. "/" .. tostring(s))
	SpellEffects.step(times[2], 1 / 60)
	u, s = burnKeys(victim)
	check("burn: the second pillar refreshes the end and stacks to two", near(u, times[2] + 4) and s == 2, tostring(u) .. "/" .. tostring(s))
	SpellEffects.step(times[3], 1 / 60)
	u, s = burnKeys(victim)
	check("burn: the third refreshes again and stacks to three", near(u, times[3] + 4) and s == 3, tostring(u) .. "/" .. tostring(s))
	check("burn: the stack count is a whole number and the end is finite", s == math.floor(s) and finite(u))
	local hits = 0
	for _, a in applied do if a[3] ~= 0 then hits += 1 end end
	check("burn: the three strikes dealt their own damage, as before", hits == 3 and #applied == 3, #applied)
	-- The damage ticks run one second after the last strike, at stacks x 2, unchanged.
	table.clear(applied)
	local t = times[3]
	for _ = 1, 3 do
		t += 1
		SpellEffects.step(t, 1 / 60)
	end
	local ticks = true
	for _, a in applied do ticks = ticks and a[1] == 1 and a[2] == 2 and a[3] == 6 and a[4] == 0 and a[5] == true end
	check("burn: one damage tick a second at stacks x 2, unblockable, as before", #applied == 3 and ticks, #applied)
	u, s = burnKeys(victim)
	check("burn: still lit while it runs", u ~= nil and s == 3)
	check("burn: a body nothing burned never has the attributes touched", #bystander.Model.Sets == 0 and #caster.Model.Sets == 0)
	SpellEffects.step(times[3] + 4.5, 1 / 60)
	u, s = burnKeys(victim)
	check("burn: when it ends both attributes are cleared to nil", u == nil and s == nil)
	check("burn: and it is not set again", #applied == 3)
end

do -- a KO ends the burn at once
	reset()
	local caster = body(1, V3.new(0, 0, 0))
	local victim = body(2, V3.new(10, 0, -5))
	SpellEffects.release(caster, "EmberCataclysm", 1, 3000)
	local first = sCues[1].Data.points[1].at
	SpellEffects.step(first, 1 / 60)
	check("burn (KO case): lit first", victim.Model.Attrs.BurnStacks == 1)
	victim.Fighter.State = "KO"
	SpellEffects.step(first + 0.05, 1 / 60)
	check("burn (KO case): a knocked-out body is cleared on the next step", victim.Model.Attrs.BurnUntil == nil and victim.Model.Attrs.BurnStacks == nil)
end

do -- the rules' own infusion burn, with and without a spell burn
	reset()
	local caster = body(1, V3.new(0, 0, 0))
	local foe = body(2, V3.new(10, 0, -5))
	foe.Fighter.BurnRate, foe.Fighter.BurnUntil, foe.Fighter.BurnSource = 2, 4004, 1
	SpellEffects.step(4001, 1 / 60)
	local u, s = burnKeys(foe)
	check("infusion burn: its end is replicated, with one stack (the rules keep none)", u == 4004 and s == 1, tostring(u) .. "/" .. tostring(s))
	check("infusion burn: no damage comes from here", #applied == 0)
	SpellEffects.step(4004, 1 / 60)
	u, s = burnKeys(foe)
	check("infusion burn: cleared once it has run out", u == nil and s == nil)
	foe.Fighter.BurnRate, foe.Fighter.BurnUntil = 0, 9999
	SpellEffects.step(4005, 1 / 60)
	check("a burn with no rate is not a burn", foe.Model.Attrs.BurnUntil == nil)
	-- With a spell burn on the same body the later end and the higher stack count are shown.
	foe.Fighter.BurnRate, foe.Fighter.BurnUntil = 2, 5100
	SpellEffects.release(caster, "EmberCataclysm", 1, 5000)
	local points = sCues[#sCues].Data.points
	SpellEffects.step(points[1].at, 1 / 60)
	SpellEffects.step(points[2].at, 1 / 60)
	u, s = burnKeys(foe)
	check("both burns on one body: the later end wins", u == 5100 and s == 2, tostring(u) .. "/" .. tostring(s))
	foe.Fighter.BurnUntil = 0
	SpellEffects.step(points[2].at + 0.01, 1 / 60)
	u, s = burnKeys(foe)
	check("when the infusion ends the spell burn alone is shown", near(u, points[2].at + 4) and s == 2)
end

-------------------------------------------------------------------------------------------------
-- 3. CombatRules: the records a ward and an elixir leave on the fighter, and nothing else changed
-------------------------------------------------------------------------------------------------
local TICK = Settings.Tempo.TickSeconds
do
	local f = Combat.new(1, "Jian", 0)
	check("a new fighter has no ward or drink record", f.WardBreakAt == 0 and f.WardBreakKind == "" and f.HealDoneAt == 0 and f.HealCutAt == 0)
	-- Ward against a stance break.
	f.WardUntil = 50
	local events = {}
	local broke = Combat.addPosture(f, 1e6, 10, events, 2)
	check("ward vs stance break: still absorbed as before (no break, no posture, no event)", broke == false and f.Posture == 0 and #events == 0 and f.State == "Idle")
	check("ward vs stance break: spent and recorded", f.WardUntil == 0 and f.WardBreakAt == 10 and f.WardBreakKind == "Posture")
	broke = Combat.addPosture(f, 1e6, 11, events, 2)
	check("the next break goes through, and leaves the record alone", broke == true and f.State == "StanceBroken" and #events == 1 and events[1].Kind == "StanceBreak" and f.WardBreakAt == 10)
	-- Ward against a lethal hit.
	local g = Combat.new(2, "Jian", 0)
	g.WardUntil = 50
	local before = g.ActiveHP
	local dealt = Combat.applyDamage(g, before + 10, "Heavy", 20)
	check("ward vs lethal hit: absorbed as before (no damage, returns 0)", dealt == 0 and g.ActiveHP == before)
	check("ward vs lethal hit: spent and recorded", g.WardUntil == 0 and g.WardBreakAt == 20 and g.WardBreakKind == "Lethal")
	-- Not consumed: a small hit, an expired ward, no ward.
	local h = Combat.new(3, "Jian", 0)
	h.WardUntil = 50
	local hp = h.ActiveHP
	Combat.applyDamage(h, 1, "Light", 30)
	check("a hit that does not kill leaves the ward and the record alone", h.WardUntil == 50 and h.WardBreakAt == 0 and h.ActiveHP < hp)
	h.WardUntil = 5
	Combat.applyDamage(h, 1e6, "Heavy", 30)
	check("an expired ward absorbs nothing and records nothing", h.WardBreakAt == 0 and h.ActiveHP <= 0)
	local k = Combat.new(4, "Jian", 0)
	Combat.addPosture(k, 1e6, 10, {}, 2)
	check("no ward: no record", k.WardBreakAt == 0 and k.WardBreakKind == "")
	-- Shrine rest clears a ward without it absorbing: no record.
	local r = Combat.new(5, "Jian", 0)
	r.WardUntil = 50
	Combat.restore(r, 10, false)
	check("a shrine rest clears the ward without recording a break", r.WardUntil == 0 and r.WardBreakAt == 0)
end

do -- the elixir
	local f = Combat.new(1, "Jian", 0)
	f.ActiveHP -= 50
	local ok, reason = Combat.tryHeal(f, 10, nil)
	check("tryHeal still starts the drink as before", ok == true and reason == "Heal" and f.State == "Recovery" and near(f.StateEnd, 10 + Settings.Elixir.DrinkDuration) and f.PendingHeal > 0)
	local hp = f.ActiveHP
	local t = 10
	local events = {}
	while f.PendingHeal > 0 and t < 12 do
		t += TICK
		Combat.step(f, t, TICK, events)
	end
	check("the drink lands once, near the end of its Recovery, and heals", f.ActiveHP > hp and f.HealDoneAt > 10 and f.HealDoneAt <= 10 + Settings.Elixir.DrinkDuration + TICK and f.HealCutAt == 0)
	check("the landing adds no combat event", #events == 0)
	-- Interrupted: struck out of the drink.
	local g = Combat.new(2, "Jian", 0)
	g.ActiveHP -= 50
	Combat.tryHeal(g, 10, nil)
	local before = g.ActiveHP
	g.State = "Hitstun"
	Combat.step(g, 10 + TICK, TICK, {})
	check("a cancelled drink heals nothing and is recorded", g.ActiveHP == before and g.PendingHeal == 0 and near(g.HealCutAt, 10 + TICK) and g.HealDoneAt == 0)
	-- Refused: nothing started, nothing recorded.
	local full = Combat.new(3, "Jian", 0)
	ok, reason = Combat.tryHeal(full, 10, nil)
	check("a refused drink leaves no record", ok == false and reason == "FullHealth" and full.HealDoneAt == 0 and full.HealCutAt == 0)
end

do -- the Dash event is untouched (the wire change it would need is not made)
	local f = Combat.new(1, "Jian", 0)
	local events = {}
	local grant = Combat.tryDash(f, "Dash", 10, 1, 0, events)
	check("a Dash still emits one event carrying its distance only", grant ~= nil and #events == 1 and events[1].Kind == "Dash"
		and keysOf(events[1]) == "Kind,Source,Target,Value" and near(events[1].Value, f.DashDistance), events[1] and keysOf(events[1]))
	local codes = 0
	for _ in Combat.EventCodes do codes += 1 end
	check("the event codes are the eighteen they were", codes == 18 and Combat.EventCodes.Dash == 14 and Combat.EventCodes.Evade == 18, codes)
end

-------------------------------------------------------------------------------------------------
-- 4. CharacterService: WardBreak, HealDrink, HealComplete, HealInterrupted (functions cut from its source)
-------------------------------------------------------------------------------------------------
local service = fs.readFile("src/server/CharacterService.luau")
local function section(first: string, after: string): string
	local start = assert(string.find(service, first, 1, true), first)
	return string.sub(service, start, assert(string.find(service, after, start + #first, true), after) - 1)
end
local cCues, cEntities = {}, {}
local env = {
	Service = { Cue = function(kind, id, data) table.insert(cCues, { Kind = kind, Source = id, Data = data }) end },
	entities = cEntities, Combat = Combat, simTime = 0,
	alive = function(e) return e.Alive ~= false end,
	setmetatable = setmetatable, table = table, math = math,
}
local cut = luau.load(section("local reportedMarks", "local function flushEvents(")
	.. section("function Service.TryHeal", "function Service.Cinematic")
	.. "\nreturn reportMarks", { debugName = "CharacterService marks and TryHeal", environment = env })()
local reportMarks, tryHeal = cut, env.Service.TryHeal

local function entity(id: number, fighter: any)
	local e = { Id = id, Fighter = fighter, Model = model(), Root = root(V3.new(1, 2, 3)) }
	cEntities[id] = e
	return e
end

do -- reportMarks
	local f = Combat.new(1, "Jian", 0)
	local e = entity(1, f)
	e.Model.Attrs.JadeAegisUntil = 99
	reportMarks(e)
	check("a fresh fighter: no cue and the ward attribute is left alone", #cCues == 0 and e.Model.Attrs.JadeAegisUntil == 99)
	f.WardUntil = 50
	Combat.addPosture(f, 1e6, 10, {}, 2)
	reportMarks(e)
	local c = cCues[1]
	local d = c and c.Data or {}
	check("WardBreak: one cue from the warded fighter", #cCues == 1 and c.Kind == "WardBreak" and c.Source == 1, #cCues)
	check("WardBreak: at is the server time it absorbed, reason names what it stopped", near(d.at, 10) and d.reason == "Posture" and keysOf(d) == "at,reason", keysOf(d))
	check("WardBreak: the replicated ward attribute is cleared in the same step", e.Model.Attrs.JadeAegisUntil == 0)
	reportMarks(e)
	check("WardBreak: sent once, not every tick", #cCues == 1)
	f.WardUntil = 60
	Combat.applyDamage(f, f.ActiveHP + 5, "Heavy", 20)
	reportMarks(e)
	check("WardBreak: a second ward breaking is a second cue, reason Lethal", #cCues == 2 and cCues[2].Data.reason == "Lethal" and near(cCues[2].Data.at, 20))
	check("only WardBreak cues so far: no drink cue came with it", #ofKind(cCues, "HealComplete") == 0 and #ofKind(cCues, "HealInterrupted") == 0)

	-- a drink that lands
	table.clear(cCues)
	local g = Combat.new(2, "Jian", 0)
	g.ActiveHP -= 50
	local ge = entity(2, g)
	Combat.tryHeal(g, 10, nil)
	local t = 10
	while g.PendingHeal > 0 and t < 12 do
		t += TICK
		Combat.step(g, t, TICK, {})
		reportMarks(ge)
	end
	check("HealComplete: exactly one cue when the heal lands, and no other", #cCues == 1 and cCues[1].Kind == "HealComplete" and cCues[1].Source == 2, #cCues)
	check("HealComplete: at is the server time it landed; the only field", cCues[1] ~= nil and near(cCues[1].Data.at, g.HealDoneAt) and keysOf(cCues[1].Data) == "at")
	reportMarks(ge)
	check("HealComplete: not repeated", #cCues == 1)

	-- a drink cut short
	table.clear(cCues)
	local h = Combat.new(3, "Jian", 0)
	h.ActiveHP -= 50
	local he = entity(3, h)
	Combat.tryHeal(h, 10, nil)
	h.State = "Hitstun"
	Combat.step(h, 10 + TICK, TICK, {})
	reportMarks(he)
	check("HealInterrupted: one cue when a started drink is cancelled, and no HealComplete", #cCues == 1 and cCues[1].Kind == "HealInterrupted" and cCues[1].Source == 3, #cCues)
	check("HealInterrupted: at is the server time; the only field", cCues[1] ~= nil and near(cCues[1].Data.at, 10 + TICK) and keysOf(cCues[1].Data) == "at")
	-- a new body for the same id is new: its record starts clean
	table.clear(cCues)
	local fresh = Combat.new(3, "Jian", 0)
	he.Fighter = fresh
	reportMarks(he)
	check("a respawned fighter starts with nothing to report", #cCues == 0)
end

do -- TryHeal
	table.clear(cCues)
	local f = Combat.new(4, "Jian", 0)
	f.ActiveHP -= 50
	entity(4, f)
	env.simTime = 77
	local ok, reason = tryHeal(4, nil)
	local c = cCues[1]
	local d = c and c.Data or {}
	check("TryHeal: still returns the rules' answer", ok == true and reason == "Heal")
	check("HealDrink: one cue from the drinker", #cCues == 1 and c.Kind == "HealDrink" and c.Source == 4, #cCues)
	check("HealDrink: at, completeAt and duration are finite and consistent", finite(d.at) and finite(d.completeAt) and finite(d.duration) and near(d.at, 77)
		and near(d.duration, Settings.Elixir.DrinkDuration) and near(d.completeAt, 77 + Settings.Elixir.DrinkDuration), d.completeAt)
	check("HealDrink: the exact field set", keysOf(d) == "at,completeAt,duration", keysOf(d))
	check("HealDrink: completeAt is when the Recovery it started ends", near(d.completeAt, f.StateEnd))
	-- refused cases send nothing
	table.clear(cCues)
	local full = Combat.new(5, "Jian", 0)
	entity(5, full)
	ok, reason = tryHeal(5, nil)
	check("a refused drink (full health) sends no HealDrink", ok == false and reason == "FullHealth" and #cCues == 0)
	ok, reason = tryHeal(404, nil)
	check("a drink for nobody sends no cue", ok == false and reason == "Unavailable" and #cCues == 0)
	cEntities[4].Alive = false
	ok, reason = tryHeal(4, nil)
	check("a drink for a body that has gone sends no cue", ok == false and reason == "Unavailable" and #cCues == 0)
end

do -- where the call sits in the tick, and that the event batch is as it was
	local call = string.find(service, "applyLocomotion(e)\r\n\t\t\treportMarks(e)\r\n\t\t\tmirrorHealth(e)", 1, true)
		or string.find(service, "applyLocomotion(e)\n\t\t\treportMarks(e)\n\t\t\tmirrorHealth(e)", 1, true)
	check("reportMarks runs once a tick for each live body, after applyLocomotion", call ~= nil)
	check("the event batch record has its old fields only", string.find(service, "k = Combat.EventCodes[event.Kind],", 1, true) ~= nil
		and string.find(service, "m = if presentation then table.clone(presentation) else nil,", 1, true) ~= nil)
	local drink = fs.readFile("src/server/Services/WorldService.luau")
	check("the drink in WorldService is unchanged: it keeps the charge and the HealRefused cue", string.find(drink, 'Characters.Cue("HealRefused", s.UserId, { reason = reason, charges = s.Elixirs })', 1, true) ~= nil)
end

-------------------------------------------------------------------------------------------------
-- 5. DashDetail: the dodge's kind, heading and untouchable time, as a cue beside the unchanged Dash event
-------------------------------------------------------------------------------------------------
do
	local service = fs.readFile("src/server/CharacterService.luau")
	local first = assert(string.find(service, 'elseif action == "Roll" or action == "Dash" then', 1, true))
	local after = assert(string.find(service, 'elseif action == "Deflect" then', first, true))
	local dashCues = {}
	local dodge = luau.load("return function(action, f, e, now, dirX, dirZ, frameEvents, pressTime)\nif false then\n"
		.. string.sub(service, first, after - 1) .. "\nend\nreturn false, \"NotADodge\"\nend", { debugName = "CharacterService dodge", environment = {
		Combat = Combat, Strike = { airSpend = function() end }, applyDash = function() end, math = math,
		Service = { Cue = function(kind, id, data) table.insert(dashCues, { Kind = kind, Source = id, Data = data }) end },
	} })()
	local function entity(f) return { Id = f.Id, Fighter = f, Omni = { Air = {} } } end
	for _, kind in { "Dash", "Roll" } do
		table.clear(dashCues)
		local f = Combat.new(1, "Jian", 0)
		local events = {}
		local ok = dodge(kind, f, entity(f), 10, 1, 0, events, 10)
		local d = dashCues[1] and dashCues[1].Data
		check(kind .. ": accepted, one DashDetail from the dodger", ok == true and #dashCues == 1 and dashCues[1].Kind == "DashDetail" and dashCues[1].Source == 1)
		if not d then continue end
		check(kind .. ": names its kind and the server time", d.kind == kind and near(d.at, 10))
		check(kind .. ": finite distance, duration and heading", finite(d.distance) and d.distance > 0 and finite(d.duration) and d.duration > 0
			and finite(d.dirX) and finite(d.dirZ) and near(d.dirX, f.DashDirX) and near(d.dirZ, f.DashDirZ))
		check(kind .. ": the untouchable window is the one the rules granted", near(d.iframeStart, f.IFrameStart)
			and near(d.iframeDuration, f.IFrameEnd - f.IFrameStart) and d.iframeDuration > 0, d.iframeDuration)
		check(kind .. ": the Dash event beside it is unchanged", #events == 1 and events[1].Kind == "Dash" and near(events[1].Value, d.distance))
	end
	-- Repeated dodges wear the window away; the cue then says 0, never a negative time.
	table.clear(dashCues)
	local f = Combat.new(1, "Jian", 0)
	local e = entity(f)
	local t, least = 10, math.huge
	for _ = 1, 12 do
		f.Stamina = f.MaxStamina
		local before = #dashCues
		dodge("Dash", f, e, t, 1, 0, {}, t)
		if #dashCues > before then
			local d = dashCues[#dashCues].Data
			check("a chained dodge's untouchable time is finite and never negative", finite(d.iframeDuration) and d.iframeDuration >= 0, d.iframeDuration)
			least = math.min(least, d.iframeDuration)
		end
		t += 0.3
		Combat.step(f, t, 0.3, {})
	end
	check("chained dodges were granted and their window shrank", #dashCues >= 3 and least < dashCues[1].Data.iframeDuration, #dashCues)
	-- A refused dodge sends nothing.
	table.clear(dashCues)
	local tired = Combat.new(2, "Jian", 0)
	tired.Stamina = 0
	local ok = dodge("Dash", tired, entity(tired), 10, 1, 0, {}, 10)
	check("a refused dodge sends no DashDetail", ok == false and #dashCues == 0, #dashCues)
end

print(string.format("vfx player cues: %d passed, %d failed (payload shapes and timing only; nothing drawn, no client)", passed, failed))
if failed > 0 then error("vfx player cue checks failed") end
