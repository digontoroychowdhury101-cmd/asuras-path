--!nonstrict
-- Test helper (not a test): hester_sim.luau with her second form and the Starless Eclipse (EclipseRules, BossAttackService, BossTactics), and with
-- the player's spells run by the game's own SpellEffects, SpellGeometry and SpellRules. She runs the game's own source, cut out by section marks.
-- Not modelled: animation, camera and what is on screen, network delay (so no press grace, and `escaped` never helps), a second player.
-- The court is a flat box: its edge stops a player, nothing else does.
-- The pull is added to the player's own walk (18 studs a second toward the centre). In the game the server writes it as his velocity and his own
-- machine moves him, so the real pull may be weaker or stronger.
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
-- Whoever measures in the wide ring sets its size before it asks for this file. It is round, and his own gate has counted before the fight begins (AsuraWideLake).
if require("../src/shared/LandmarkLayout").Landmarks.Bellwood.Basin.ShenLake.Width == 330 then require("../src/shared/Overworld").shenLake().Arena.Radius = 165 end
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local Combat = require("../src/simulation/CombatRules")
local Weapons = require("../src/simulation/WeaponSchema")
local Schema = require("../src/simulation/MoveSchema")
local Tempo = require("../src/simulation/Tempo")
local Strike = require("../src/simulation/StrikeGeometry")
local Buffer = require("../src/simulation/InputBuffer")
local Spells = require("../src/simulation/SpellRules")
local SpellSchema = require("../src/simulation/SpellSchema")
local Settings = require("../src/shared/CombatSettings")
local World = require("../src/shared/WorldDefinitions")
local BossRules = require("../src/shared/BossEncounterRules")
local Eclipse = require("./an_eclipse_rules")
local Trajectories = require("../src/shared/StrikeTrajectories")
local Shared = {
	WorldDefinitions = World, BossEncounterRules = BossRules, CombatSettings = Settings, EclipseRules = Eclipse,
	BossTypes = require("../src/shared/BossTypes"), BossAttackCatalog = require("../src/shared/BossAttackCatalog"),
	BossBodies = require("../src/shared/BossBodies"), BossHandoff = require("../src/shared/BossHandoff"),
	MobSpacing = require("../src/shared/MobSpacing"), GuardRoster = require("../src/shared/GuardRoster"),
	ThreatCode = require("../src/shared/ThreatCode"), BossTargeting = require("../src/shared/BossTargeting"),
	PartyScaling = require("../src/shared/PartyScaling"), DamageShare = require("../src/shared/DamageShare"),
	BossAnimationRules = require("../src/shared/BossAnimationRules"), NarrativeCatalog = { Carvings = {} },
}
pcall(function() Shared.AnselmStrings = require("../src/shared/AnselmStrings") end)
local Bodies = Shared.BossBodies
local Progression = require("../src/shared/ProgressionRules")

local TICK = Tempo.TickSeconds
local GRACE = 2 * TICK -- seconds the game holds a touch on a player before it is judged (CharacterService.graceFor: half the ping and a tick), as measured in real runs
local LAG = 0.06 -- seconds from the press of a dash to the body's first step as the server sees it: their own machine makes the step (start; never measured with a real key)
local SLIDE_ENDS = { Hitstun = true, StanceBroken = true, GuardBroken = true, DeathblowVictim = true, KO = true, Blockstun = true }
local GRAVITY, JUMP = 196.2, math.sqrt(2 * 196.2 * 7.2) -- default.project.json, Humanoid.JumpHeight 7.2
local TURN = math.rad(220) -- BossSkin sets AsuraTurnRate from BossRigs.TurnRate on a skinned body
local Sim = { Eclipse = Eclipse, Spells = Spells, SpellSchema = SpellSchema, Combat = Combat, Weapons = Weapons, Settings = Settings, World = World, Rules = BossRules, TICK = TICK, V = -1001, B = -1002, Vector3new = Vector3.new,
	New = "Unbroken Split Lights Trailing Second Rising TurningStaff TurningTide Staff Wheel" } -- AsuraAnselmNew: everything of his that is built, whether it has its picture yet or not

local cache = {}
local function read(path)
	cache[path] = cache[path] or fs.readFile(path)
	return cache[path]
end
local HEM, CLOSED, hems = Eclipse.hem, Eclipse.Closed, {}
-- EclipseRules' own reckoning over another track, given as the text of its table.
local function hemOf(track)
	if not hems[track] then
		local text, n = string.gsub(read("tools/an_eclipse_rules.luau"), "local HEM = [^\n]*", "local HEM = " .. track)
		assert(n == 1, "HEM not found")
		hems[track] = luau.load(text, { debugName = "EclipseRules" })().hem
	end
	return hems[track]
end
Sim.hemOf = hemOf
local function between(text, from, to)
	local a = assert(string.find(text, from, 1, true), "AIService mark missing: " .. from)
	local b = assert(string.find(text, to, a, true), "AIService mark missing: " .. to)
	return string.sub(text, a, b - 1)
end
local function patched(name, patches)
	local text = read("src/server/Services/" .. name .. ".luau")
	for _, p in patches or {} do
		if p[1] == name then
			local a, b = string.find(text, p[2], 1, true)
			assert(a, "patch text not found in " .. name .. ": " .. p[2])
			text = string.sub(text, 1, a - 1) .. p[3] .. string.sub(text, b + 1)
		end
	end
	return text
end

-- How a Humanoid carries a foe's body, read from the running game (26 December, 20 rows a second): it turns into the way it walks at AUTO times the angle
-- still missing, each second, and gains or loses speed at GAIN studs a second in a second. So a foe's dash is a jolt of about 3 studs: his legs brake it.
local AUTO, GAIN = 7.8, 850
local function brain(env, patches)
	local source = patched("AIService", patches)
	for name, value in string.gmatch(source, "\nlocal ([A-Z_]+) = ([%d%.]+)") do env[name] = tonumber(value) end
	local chunk = between(source, "local Telegraph = {}", "AIService.Telegraph = table.freeze(Telegraph)")
		.. between(source, "local function flat(v: Vector3)", "-- A thrown wave follows its target until")
		.. "\nlocal function updatePartyScale() end\nlocal function updateSignature() return false end\nlocal function perceive() return Characters.GetEntity(1), nil end\n"
		.. between(source, "local function update(agent: Agent, now: number)", "local function newAgent(")
		.. between(source, "local function onEvent(event: Combat.Event", "local function onRemoved(")
		.. "\nreturn { update = update, applyPhase = applyPhase, onEvent = onEvent }"
	return luau.load(chunk, { debugName = "AIService", environment = env })()
end

local function rng(seed)
	local state = seed % 2147483647
	if state <= 0 then state += 2147483646 end
	local self = {}
	function self:NextNumber(a, b)
		state = state * 48271 % 2147483647
		local u = state / 2147483647
		return if a then a + (b - a) * u else u
	end
	return self
end
Sim.rng = rng
function Sim.gauss(r, mean, sd)
	return mean + sd * math.sqrt(-2 * math.log(math.max(r:NextNumber(), 1e-9))) * math.cos(2 * math.pi * r:NextNumber())
end


local Lag = luau.load(fs.readFile("src/server/LagCompensation.luau"), { debugName = "LagCompensation", environment = { Vector3 = Vector3, CFrame = CFrame } })()
local ANY = setmetatable({}, { __index = function(_, k) return setmetatable({ Name = k }, { __index = function(_, j) return j end }) end })

-- RegionGates.BossLevels: the level each fight expects, points split three to two between Vigor and Dexterity, blade unforged.
function Sim.level(level, vigorPoints)
	local points = level - 1
	local vigor = vigorPoints or math.round(points * 0.6)
	local s = Progression.stats({ Vigor = 10 + vigor, Endurance = 10, Strength = 10, Dexterity = 10 + points - vigor, ArcaneQi = 10 }, 0)
	return { MaxHP = 100 + s.HPBonus, MaxStamina = 100 + s.StaminaBonus, PostureCapacity = 100 + s.PostureBonus, StrengthScale = s.StrengthScale, DexterityScale = s.DexterityScale, SpellScale = s.SpellScale }
end
-- Level 9 with four of its eight points in Vigor (124 health) and four in ArcaneQi: the caster.
function Sim.caster(level, arcane)
	local points = level - 1
	local s = Progression.stats({ Vigor = 10 + points - arcane, Endurance = 10, Strength = 10, Dexterity = 10, ArcaneQi = 10 + arcane }, 0)
	return { MaxHP = 100 + s.HPBonus, MaxStamina = 100 + s.StaminaBonus, PostureCapacity = 100 + s.PostureBonus, StrengthScale = s.StrengthScale, DexterityScale = s.DexterityScale,
		SpellScale = s.SpellScale, MaxQi = s.MaxQi }
end

local ROOT = {}
ROOT.__index = function(root, key)
	if key ~= "CFrame" then return nil end
	local x, z = Strike.look(root.Yaw)
	return { LookVector = Vector3.new(x, 0, z), Position = root.Position, PointToWorldSpace = function(_, v)
		local c, s = math.cos(root.Yaw), math.sin(root.Yaw)
		return root.Position + Vector3.new(c * v.X + s * v.Z, v.Y, c * v.Z - s * v.X)
	end }
end

local function profile(shapeKey, scale)
	local list, reach = {}, 0
	local from = if shapeKey then Bodies.Shapes[shapeKey].Capsules else Lag.HumanoidProfile.Capsules
	for _, c in from do
		local a = if shapeKey then Vector3.new(c.A[1], c.A[2], c.A[3]) else c.A
		local b = if shapeKey then Vector3.new(c.B[1], c.B[2], c.B[3]) else c.B
		table.insert(list, { Region = c.Region, A = a * scale, B = b * scale, Radius = c.Radius * scale })
		reach = math.max(reach, (a * scale).Magnitude + c.Radius * scale, (b * scale).Magnitude + c.Radius * scale)
	end
	return list, reach
end

local function body(id, weapon, x, z, scale, floor, shapeKey)
	local attributes = {}
	local e
	local stand = 3 * scale
	local capsules, reach = profile(shapeKey, scale)
	-- For a long body: the spots a standing player's level blade can touch, in the body's own frame, as { x, z, half chord }.
	local spots = nil
	if shapeKey then
		spots = {}
		local level = 3.6 - stand
		for _, c in capsules do
			for i = 0, 6 do
				local p = c.A:Lerp(c.B, i / 6)
				local r = c.Radius + 0.3
				if math.abs(p.Y - level) < r - 0.2 then table.insert(spots, { p.X, p.Z, math.sqrt(r * r - (p.Y - level) ^ 2) }) end
			end
		end
	end
	e = {
		Id = id, Kind = if id > 0 then "Player" else "Enemy", Fighter = Combat.new(id, weapon, 0), Pace = 1, LastFace = 0, YawFor = -1, Yaw = 0, Aim = 0, Scale = scale,
		VY = 0, Doubled = false, Gliding = false, GlideTime = 0, Stand = floor + stand, Buffer = Buffer.new(), Air = Strike.newAir(), Capsules = capsules, BodyReach = reach, Spots = spots, History = { Profile = { Capsules = capsules, Shaped = shapeKey ~= nil } },
		Root = setmetatable({ Position = Vector3.new(x, floor + stand, z), Yaw = 0, AssemblyLinearVelocity = Vector3.zero, Size = Vector3.new(2, 2, 1) * scale, Anchored = false, Parent = true,
			AssemblyMass = 10, SetNetworkOwner = function() end }, ROOT),
		Humanoid = { HipHeight = 2 * scale },
		Model = { Parent = true, Attributes = attributes, GetAttribute = function(_, k) return attributes[k] end, IsA = function(_, k) return k == "Model" end,
			SetAttribute = function(_, k, v) attributes[k] = v end, GetScale = function() return scale end, FindFirstChild = function() return nil end, Name = tostring(id),
			PivotTo = function(_, at) e.Root.Position = at.Position; e.Root.Yaw = Strike.yaw(at.LookVector.X, at.LookVector.Z) or e.Root.Yaw end },
	}
	return e
end

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function facingDot(from, to)
	local d = flat(to.Root.Position - from.Root.Position)
	if d.Magnitude < 1e-5 then return 0 end
	local x, z = Strike.look(from.Root.Yaw)
	return (d.X * x + d.Z * z) / d.Magnitude
end

-- CharacterService.weaponSegment and armRoot, on the committed yaw.
local function segment(e, move, progress, at)
	local cf = CFrame.new(at) * CFrame.Angles(0, e.Yaw, 0)
	local ax, ay, az, bx, by, bz
	if e.Blade then ax, ay, az, bx, by, bz = Trajectories.segment(e.Blade, progress, e.Fighter.ReachBonus, e.Scale)
	else ax, ay, az, bx, by, bz = Strike.segment(move, progress, e.Fighter.ReachBonus) end
	local arm = if e.Blade then cf:PointToWorldSpace(Vector3.new(Trajectories.arm(e.Scale))) else nil
	return cf:PointToWorldSpace(Vector3.new(ax, ay, az)), cf:PointToWorldSpace(Vector3.new(bx, by, bz)), arm
end
local function touches(e, other, move, now)
	local f = e.Fighter
	local to = flat(other.Root.Position - e.Root.Position)
	if to.Magnitude > move.Reach + f.ReachBonus + move.Lunge + other.BodyReach + 3 then return nil end
	local progress = Combat.activeProgress(f, now)
	if not progress then return nil end
	local previous = math.max(0, progress - TICK / math.max(move.Timing.ActiveSeconds, TICK))
	local at = e.Root.Position
	local before = if e.SweepFor == f.MoveStart and e.SweepAt and (e.SweepAt - at).Magnitude < 6 then e.SweepAt else at
	local a0, b0, m0 = segment(e, move, previous, before)
	local a1, b1, m1 = segment(e, move, progress, at)
	local radius = if f.Weapon == "Unarmed" then 0.55 else 0.3
	local root = CFrame.new(other.Root.Position) * CFrame.Angles(0, other.Root.Yaw, 0)
	local region, best, least = nil, math.huge, math.huge
	for pass = 1, 2 do
		if pass == 2 and (region or not m0) then break end
		for _, c in other.Capsules do
			local hit, fraction, _, gap
			if pass == 1 then hit, fraction, _, gap = Lag.sweptCapsuleVsCapsule(a0, b0, a1, b1, radius, c, root, root)
			else hit, fraction, _, gap = Lag.sweptCapsuleVsCapsule(m0, a0, m1, a1, radius, c, root, root) end
			if hit and (fraction < best - 1e-9 or (math.abs(fraction - best) <= 1e-9 and gap < least)) then region, best, least = c.Region, fraction, gap end
		end
	end
	return region
end

-- Does a blow begun `gap` studs (root to root, flat) from her, aimed at her, touch her with her hem `hem` studs up and his feet `up` studs up?
function Sim.touchesAt(moveId, hem, gap, up)
	local you, her = body(1, "Jian", 0, 0, 1, 0), body(-1, "Catalyst", 0, 0, 1.2, 0)
	you.Root.Position = Vector3.new(0, 3 + (up or 0), 0)
	her.Root.Position = Vector3.new(0, her.Stand + hem, -gap)
	her.Root.Yaw = math.pi
	local move = Weapons.get("Jian").Moves[moveId]
	you.Fighter.State, you.Fighter.Move, you.Fighter.MoveStart = "Active", move, 0
	you.Yaw = Strike.yaw(0, -1)
	you.Blade = Trajectories.forFighter(moveId, nil)
	you.Root.Yaw = you.Yaw
	local from = move.Timing.StartupSeconds
	for t = from, from + move.Timing.ActiveSeconds + TICK, TICK do
		if touches(you, her, move, t) then return true end
	end
	return false
end

-- What a player on the ground can strike of a foe: the way to it, and the gap as if to a man of Anselm's build (root to root). nil: out of reach.
function Sim.near(player, foe)
	local p, r = player.Root.Position, foe.Root.Position
	if foe.Spots then
		if r.Y > foe.Stand + 2.5 then return nil end
		local cf = CFrame.new(Vector3.new(r.X, 0, r.Z)) * CFrame.Angles(0, foe.Root.Yaw, 0)
		local l = cf:PointToObjectSpace(Vector3.new(p.X, 0, p.Z))
		local best, bx, bz = math.huge, 0, 0
		for _, s in foe.Spots do
			local d = math.sqrt((s[1] - l.X) ^ 2 + (s[2] - l.Z) ^ 2) - s[3]
			if d < best then best, bx, bz = d, s[1], s[2] end
		end
		local w = cf:PointToWorldSpace(Vector3.new(bx, 0, bz))
		local dx, dz = w.X - p.X, w.Z - p.Z
		local m = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
		return dx / m, dz / m, math.max(best, 0) + 1.56
	end
	local dx, dz = r.X - p.X, r.Z - p.Z
	local m = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
	return dx / m, dz / m, math.max(0, m - 1.2 * foe.Scale) + 1.56
end

local function foesOf(boss)
	if boss.Id == "AzureWyrm" then return { { Boss = boss, Scale = boss.Scale, Look = "AzureWyrm", Body = "WyrmSculpt", X = 0 } } end
	if boss.Id == "SovereignWu" then return { { Boss = boss, Scale = boss.Scale, Look = "SovereignWu", X = 0 } } end
	if not boss.Partner then return { { Boss = boss, Scale = boss.Scale, Look = boss.Id, X = 0 } } end
	local list = { { Boss = boss, Scale = boss.Scale, Look = "GeneralZhao", X = 0 } }
	local partner, opening = boss.Partner, boss.Phases[1] -- AIService.spawnBoss
	local other, phase = table.clone(boss), table.clone(opening)
	phase.Weapon, phase.Stats, phase.Attacks = partner.Weapon, partner.Stats, partner.Attacks
	phase.AI = table.clone(opening.AI)
	phase.AI.Aggression, phase.AI.GuardChance, phase.AI.DeflectChance = 0.5, 0.95, 0.05
	phase.AttackInterval = 4
	for k, v in partner.Phase or {} do phase[k] = v end -- trials only: a field set on the partner alone
	other.Phases, other.Partner = { phase }, nil
	table.insert(list, { Boss = other, Scale = partner.Scale, Look = "IronBull", X = -16 }) -- home * CFrame.new(16, 0, 0), home turned 180
	return list
end

-- opts: { Key ("TwinSentinels" or "AzureWyrm"), Seed, Policy, Seconds?, Stats?, Boss? (a patched definition), Patches? ({file, from, to}), Trace?, Immortal?,
--   Alone? = { Foe = n, Move = attack } (cast once, no brain), Solo? = n (only that foe is there), Apart?, At? (player's bearing from the foe, degrees, 0 = in front), Oath? }
--   Hester only: Switch? (AsuraHesterEclipse on), Life? (share of her life she begins with), Both? (from her first form on, through the real change of form),
--   Offhand?, Full? (the player is whole again as night falls), Deep? (so is she: nobody kills her in the attack, and all he deals is counted), Stop? (end when the day is back),
--   Off? (how far from the middle she may begin, 60). Trials: Hem? (another track for her hem, as in EclipseRules), Closed? (the end of the opening), HalfAir? (a light in a jump
--   counts for half: health, bleeding and stance)
function Sim.fight(opts)
	local began = 1798000000 + opts.Seed * 97 + opts.Seed * 0.618034 % 1 -- as CharacterService's simTime: exact ticks from the server's time of day, so never on the whole ones
	Eclipse.hem = if opts.Hem then hemOf(opts.Hem) else HEM -- the services, the players and the tables all ask this one table
	Eclipse.Closed = opts.Closed or CLOSED
	local WORKSPACE = { GetAttribute = function(_, key) return if key == Eclipse.Switch then opts.Switch elseif key == "AsuraBossChase" then opts.Chase else (opts.Attributes or {})[key] end } -- no other switch is on
	local now = began
	local boss = opts.Boss or World.Bosses[opts.Key]
	local wyrm = boss.Id == "AzureWyrm"
	local caster = boss.Id == "SovereignWu"
	local form = if caster and not opts.Both then opts.Form or 2 else 1
	local floor = boss.Spawn.Y - 3
	local cx, cz = boss.Arena.Center.X, boss.Arena.Center.Z
	local grace = opts.Grace or GRACE
	local entities, agents, events, contacts, pending, foes = {}, {}, {}, {}, {}, {}
	local rnd = rng(opts.Seed * 7919 + 17)
	local record = { Took = 0, Dealt = 0, Listed = {}, Swings = {}, By = {}, Moves = {}, Won = false, Log = {}, Breaks = 0, Deathblows = 0, Cued = 0, Swung = 0, OffCue = 0, Off = {},
		Contacts = {}, Falls = {}, Air = 0, Dead = {}, Reach = 0, Blows = {}, Mine = {}, Acts = {}, Bleeds = 0, Staggered = 0, Locked = {}, Drinks = 0, DealtTo = {}, Blinks = 0, Spells = {}, Casts = {}, Burnt = 0, LastArea = 0, GatherOut = 0, Warned = 0, Open = 0, Neither = 0, LongNeither = 0 }
	local fight = { Sim = Sim, Entities = entities, Agents = agents, Record = record, Rng = rng(opts.Seed * 104729 + 31), Now = now, Began = began, Lights = {}, Cues = {}, Boss = boss, Foes = foes, Flyer = wyrm, Switch = opts.Switch, Caster = caster, Busy = {} }
	local function log(...) if opts.Trace then table.insert(record.Log, { now - began, ... }) end end
	local Characters = {}
	fight.Characters = Characters
	local hears = {}
	function Characters.Subscribe(fn) if boss.Id == "GrandmasterShen" then table.insert(hears, fn) end; return function() end end -- BossAttackService: a parry that earns the longer opening. Not for Skarn, whose sky listens too
	local function fromMiddle() return flat(entities[1].Root.Position - Vector3.new(cx, 0, cz)).Magnitude end

	local function close(id)
		local foe = foes[id]
		local i = foe.Listed
		if i and not i.End then
			i.End = now; i.Broken = foe.E.Fighter.State; foe.Last = i
			if i.Broken == "Hitstun" or i.Broken == "GuardBroken" or i.Broken == "StanceBroken" or i.Broken == "DeathblowVictim" then i.Cancelled = if now < i.Impact then "Warning" else "Running" end
		end
	end
	local function blow(id, source) -- a blow is live this tick: it ends the openings after earlier listed attacks
		for other, foe in foes do
			local last = foe.Last or foe.Listed
			for _, l in { foe.Last, foe.Listed } do
				if l and l ~= source and l.LastBlow and now > l.LastBlow + 1e-6 then
					if not l.NextBlow then l.NextBlow, l.Punish = now, record.Dealt - l.DealtAt end
					if other == id and not l.NextOwn then l.NextOwn = now end
				end
			end
		end
		if source then source.LastBlow, source.DealtAt = now, record.Dealt end
		do -- every blow of his: when, which, from where
			local e, you, last = foes[id].E, entities[1], record.Blows[#record.Blows]
			if not (last and last.At == now - began) then
				local d = e.Root.Position - you.Root.Position
				table.insert(record.Blows, { At = now - began, Id = if source then source.Id else e.Fighter.Move and e.Fighter.Move.Id or "?", Cue = (if source then source.Start else foes[id].SwingCue or now) - began,
					Listed = source ~= nil, Angle = math.atan2(d.X, d.Z), Gap = math.sqrt(d.X * d.X + d.Z * d.Z), Up = e.Root.Position.Y - e.Stand, Dot = facingDot(you, e), Form = agents[id].Phase })
			end
		end
	end

	function Characters.Now() return now end
	function Characters.GetEntity(id) return entities[id] end
	function Characters.Entities() return entities end
	function Characters.IsHostile(a, b) return (a > 0) ~= (b > 0) end
	-- Behind: how many seconds too early the game writes down a player's press, as version 855 does after its server has stalled.
	function Characters.PushIntent(id, action, variant, dx, dz) return Buffer.push(entities[id].Buffer, action, if id > 0 then now - (opts.Behind or 0) else now, variant, dx, dz, now) end
	function Characters.SetGuard(id, held)
		if not held then Buffer.discard(entities[id].Buffer, "Block") end
		return (Combat.setGuard(entities[id].Fighter, held, now))
	end
	function Characters.SetSprint(id, on) return Combat.setSprint(entities[id].Fighter, on, now) end
	function Characters.MoveTo(id, point) -- as the server's: a new order only once the goal has moved 0.75 studs, or after 4 s
		local e = entities[id]
		if not e.Goal or (point - e.Goal).Magnitude > 0.75 or now - (e.Ordered or 0) > 4 then e.Goal, e.Ordered = point, now end
	end
	function Characters.StopMoving(id) entities[id].Goal = nil end
	function Characters.BrakeEnd() return nil end
	function Characters.SetPace(id, pace) entities[id].Pace = math.clamp(pace, 0, 2) end
	function Characters.GetActor(id) return entities[id] end
	function Characters.CueTo() end
	function Characters.Tint() end
	function Characters.Teleport(id, at) entities[id].Model:PivotTo(at) end
	function Characters.RestoreFighter(id)
		local e = entities[id]
		if e.Fighter.State == "KO" then return end
		Combat.restore(e.Fighter, now, true)
		e.Fighter.State, e.Fighter.StateStart, e.Fighter.StateEnd = "Idle", now, math.huge
		Buffer.clear(e.Buffer)
	end
	function Characters.Cue(kind, id, data)
		local foe = foes[id]
		if not foe then -- the player's own: a spell of his
			if kind == "SpellHit" then
				local s = record.Spells[data.spell] or { Hits = 0, Dealt = 0 }
				record.Spells[data.spell] = s
				s.Hits += 1; s.Dealt += record.LastArea
			end
			if kind ~= "SpellPulse" then log("Cue", kind, id, data and data.spell) end
			return
		end
		if kind == "Telegraph" and data.move == "Shockwave" then -- the change of form: a round of 32 studs about her
			data = table.clone(data); data.ox, data.oz = data.x, data.z
			table.insert(fight.Cues, { At = now, Kind = kind, Source = id, Data = data })
			return
		end
		if kind == "BossEclipse" then
			table.insert(fight.Cues, { At = now, Kind = kind, Source = id, Data = data })
			if data.stage == "night" then
				local you = entities[1].Fighter
				if opts.Full then you.ActiveHP, you.PermanentDeficit, you.RecoverableHP, you.Posture = you.MaxHP, 0, 0, 0 end
				if opts.Deep then foe.E.Fighter.ActiveHP, foe.E.Fighter.PermanentDeficit = foe.E.Fighter.MaxHP, 0 end
				record.Night = { Began = now, At = now - began, Angle = data.angle, HP = foe.E.Fighter.ActiveHP, Dealt = record.Dealt, Health = you.ActiveHP, Out = record.GatherOut, Waited = record.GatherOut < Eclipse.Begin, Air = 0,
					Spells = record.SinceDue or 0, Sword = {}, Marks = {}, Unsafe = now }
				record.Nights = (record.Nights or 0) + 1
				fight.Night = record.Night
			else
				foe.Listed.Spent = true
				blow(id, foe.Listed)
				local p = entities[1].Root.Position
				record.Night.Burns = Eclipse.burns(Eclipse.angle(record.Night.Angle, Eclipse.Burst), p.X - cx, p.Z - cz)
				record.Night.Named = #data.hits > 0
				record.Night.Then = entities[1].Fighter.ActiveHP
			end
			log("Cue", kind, id, data.stage, if data.hits then #data.hits else string.format("%.0f from the middle", fromMiddle()))
			return
		end
		if kind == "HuntingLight" then table.insert(fight.Lights, { At = now, Data = data }); return end -- Anselm's (AnselmLights)
		if kind ~= "BossProjectile" then table.insert(fight.Cues, { At = now, Kind = kind, Source = id, Data = data }) end -- ten a second for each spear; foe.Listed.Spears keeps them
		local swing = (kind == "BossSwing" or kind == "Telegraph") and data.impact and not BossRules.AttackKinds[data.kind or ""] and not BossRules.FeintMoves[data.move]
		if kind == "Telegraph" and BossRules.AttackKinds[data.kind] and (data.pulse == 1 or data.stage) then
			close(id)
			foe.Listed = { Foe = id, Id = data.move, Kind = data.kind, Start = now, Impact = data.impact, Results = {}, Took = 0, Blows = 0, Oath = record.Oath ~= nil,
				From = Vector3.new(data.ox, 0, data.oz), Aim = Vector3.new(data.x, 0, data.z), Radius = data.radius }
			foe.Kept = foe.Kept or {}; foe.Kept[data.move] = foe.Listed
			if caster and form + (if record.Second then 1 else 0) == 2 and data.kind ~= "Eclipse" and data.move ~= "Pursuit" and boss.Phases[2].Once and foe.E.Fighter.ActiveHP <= foe.E.Fighter.MaxHP * boss.Phases[2].Once.AtHP then record.SinceDue = (record.SinceDue or 0) + 1 end
			if caster then for _, a in boss.Phases[1].Attacks do if a.Id == data.move then foe.Listed.Count = a.Count end end end
			table.insert(record.Listed, foe.Listed)
			table.insert(record.Acts, { At = data.impact - began, Foe = id, Id = data.move })
		elseif swing then
			record.Cued += 1
			foe.SwingDue, foe.SwingCue, foe.Told = data.impact, now, data.impact
		elseif kind == "BossStrike" then
			blow(id, (foe.Kept or {})[data.move] or foe.Listed)
			foe.Listed.Blows += 1
			if foe.Listed.Blows >= (foe.Listed.Id == "LightningSpear" and 3 or 1) then foe.Listed.Spent = true end
		elseif kind == "BossHazard" and wyrm then
			if data.stage == "strike" then
				blow(id, foe.Listed)
				foe.Listed.Blows += 1
				if foe.Listed.Id ~= "DescendingThunder" or foe.Listed.Blows >= 7 then foe.Listed.Spent = true end
			elseif data.stage == "sweep" then foe.Listed.Sweeping = now + (data.duration or 3) end
		elseif kind == "BossHazard" then
			if data.kind == "Leap" or data.kind == "Shockwave" then foe.Listed.Speed = data.speed end
		elseif kind == "BossProjectile" then
			foe.Listed.Spears = foe.Listed.Spears or {}
			local spears = foe.Listed.Spears
			spears[data.index] = { P = Vector3.new(data.x, data.y, data.z), At = now, Hit = data.state == "hit" }
			local left = 0
			for _, one in spears do if not one.Hit then left += 1 end end
			if left == 0 and #spears == foe.Listed.Count then foe.Listed.Spent = true end
		elseif kind == "BossTeleport" and data.stage == "gather" then
			record.Blinks += 1
			record.GatherOut = fromMiddle()
		elseif kind == "BossPhase" then
			record.Form = true
		elseif kind == "BossEnrage" then
			record.Oath = { At = now - began, Who = id, HP = foe.E.Fighter.ActiveHP }
		elseif kind == "BossOrbit" then
			close(id)
			record.Laps = record.Laps or {}
			table.insert(record.Laps, { Start = data.start, Finish = data.finish })
		end
		log("Cue", kind, id, data and (data.move or data.boss), data and data.stage, data and data.impact and data.impact - began, data and data.counter)
	end
	function Characters.CallOff(ids)
		for i = #pending, 1, -1 do if table.find(ids, pending[i][2].Id) then table.remove(pending, i) end end
		for i = #contacts, 1, -1 do if table.find(ids, contacts[i].Target) then table.remove(contacts, i) end end
	end
	function Characters.Cinematic(id, duration)
		Combat.cinematic(entities[id].Fighter, now, duration)
		Buffer.clear(entities[id].Buffer)
		if id < 0 then entities[id].Goal = nil end
	end
	function Characters.DeathblowTarget(id)
		local e = entities[id]
		for _, other in entities do
			if (other.Id > 0) ~= (e.Id > 0) and Combat.canDeathblow(e.Fighter, other.Fighter, (other.Root.Position - e.Root.Position).Magnitude, facingDot(e, other), now) then return other end
		end
		return nil
	end
	function Characters.Steer(id, on) if entities[id] then entities[id].Steered = on or nil end end
	function Characters.ForceWeapon(id, weapon) Combat.forceWeapon(entities[id].Fighter, weapon) end
	function Characters.ApplyStats(id, stats, refill) Combat.applyStats(entities[id].Fighter, stats, refill) end
	function Characters.Face(id, point)
		local e = entities[id]
		local f = e.Fighter
		if f.State == "Dashing" or f.State == "Active" or Schema.isStunned(f.State) or Schema.isLocked(f.State) then return end
		local dt = math.clamp(now - e.LastFace, TICK, 0.25)
		e.LastFace = now
		local wanted = Strike.yaw(point.X - e.Root.Position.X, point.Z - e.Root.Position.Z)
		if not wanted then return end
		local step = Strike.turnStep(f.State, now - f.StateStart, if f.Move then f.Move.Timing.StartupSeconds else 0, dt)
		if id < 0 then step = math.min(step, TURN * dt) end
		e.Root.Yaw = Strike.turn(e.Root.Yaw, wanted, step)
	end
	local function Kept(foe, kind)
		local l = foe.Listed
		for _, k in foe.Kept or {} do if k.Kind == kind and (l.Kind ~= kind or k.Start > l.Start) then l = k end end
		return l
	end
	local function hurt(name, source, target, resolve)
		local before = target.Fighter.ActiveHP
		local pressed, state, startup = target.Fighter.DeflectPressedAt, target.Fighter.State, if source.Fighter.Move then source.Fighter.Move.Timing.StartupSeconds else 0
		local gap = flat(target.Root.Position - source.Root.Position).Magnitude
		local outcome = resolve()
		local lost = before - target.Fighter.ActiveHP
		if target.Id < 0 then table.insert(record.Mine, { At = now - began, Id = name, Outcome = outcome, Lost = lost, Start = source.Fighter.MoveStart, Form = agents[target.Id].Phase, Gap = gap, Side = facingDot(target, source), State = state, Kind = if source.Fighter.Move then source.Fighter.Move.Kind else "?" }) end
		if target.Id > 0 then
			table.insert(record.Contacts, { At = now - began, Foe = source.Id, Id = name, Gap = gap, Told = foes[source.Id].Told, Now = now, Pressed = pressed, Begun = source.Fighter.MoveStart + startup, Dot = facingDot(target, source), Outcome = outcome, State = state, Lost = lost, Oath = record.Oath ~= nil, Broke = target.Fighter.State == "StanceBroken" and state ~= "StanceBroken",
				Cue = (if (foes[source.Id].Kept or {})[name] then foes[source.Id].Kept[name].Start else foes[source.Id].SwingCue or now) - began, Ready = target.Ready })
			if lost > 0 then
				record.Took += lost
				record.By[name] = (record.By[name] or 0) + lost
				record.LastHit, record.LastFoe, record.LastDot = name, source.Id, facingDot(target, source)
			end
			if opts.Immortal then local f = target.Fighter; f.ActiveHP, f.PermanentDeficit, f.RecoverableHP, f.Posture = f.MaxHP, 0, 0, 0 end
		else
			record.Dealt += lost
			record.DealtTo[target.Id] = (record.DealtTo[target.Id] or 0) + lost
		end
		log("Contact", source.Id, target.Id, name, outcome, string.format("%.1f", lost), string.format("%.0f", target.Fighter.Posture))
		return outcome, lost
	end
	function Characters.ApplyArea(sourceId, targetId, damage, posture, unblockable)
		local source, target = entities[sourceId], entities[targetId]
		if target.Fighter.State == "KO" then return "Ignored" end
		local listed = if sourceId < 0 then foes[sourceId].Listed else nil
		local name = if sourceId > 0 then "Spell" elseif listed and not listed.End then listed.Id else "ChangeOfForm"
		local outcome, lost = hurt(name, source, target, function()
			return Combat.applyArea(source.Fighter, target.Fighter, now, damage, posture, unblockable, facingDot(target, source) >= 0.15, events)
		end)
		if listed then listed.Results[outcome] = (listed.Results[outcome] or 0) + 1; listed.Took += lost end
		if sourceId > 0 then
			record.LastArea = lost
			if posture == 0 then record.Burnt += lost end
		end
		return outcome
	end
	-- Judged below, GRACE seconds after it touched, as CharacterService.resolveBossContacts does. `escaped` is not asked: nobody here sees himself in shelter.
	function Characters.ApplyBossAttack(sourceId, targetId, damage, posture, kind, above, _escaped, cut)
		table.insert(contacts, { Source = sourceId, Target = targetId, Damage = damage, Posture = posture, Kind = kind, Above = above, Cut = cut,
			Listed = if cut and cut.Met then { Id = "HuntingLight", Start = now, Results = {}, Took = 0, LastBlow = 0 } else Kept(foes[sourceId], kind) or { Id = "ChangeOfForm", Start = now, Results = {}, Took = 0, LastBlow = 0 } })
		return "Queued"
	end

	function Characters.Jump(id)
		local e = entities[id]
		if e.Root.Position.Y <= e.Stand + 0.01 then
			if e.Fighter.State == "Idle" or e.Fighter.State == "Blocking" then e.VY, e.Doubled, e.GlideTime = JUMP, false, 0; return true end
		elseif not e.Doubled and not Schema.isStunned(e.Fighter.State) then
			e.VY, e.Doubled = Settings.Movement.DoubleJumpUp, true
			return true
		end
		return false
	end
	function Characters.Glide(id, on) entities[id].Gliding = on end
	local cooldowns, cast = {}, nil
	-- MagicService.Cast: one spell at a time.
	function Characters.Cast(spell)
		if cast then return false end
		local c = Spells.begin(entities[1].Fighter, spell, now, cooldowns, opts.Offhand)
		if c then cast = c; record.Casts[spell] = (record.Casts[spell] or 0) + 1; log("Cast", spell, string.format("%.0f Qi left", entities[1].Fighter.Qi)) end
		return c ~= nil
	end
	function Characters.Palm() return Characters.Cast("ThunderclapPalm") end
	fight.Cooldowns = cooldowns

	-- Services, fresh for this fight.
	local modules = { CharacterService = Characters, LagCompensation = Lag }
	local simulation = { CombatRules = Combat, WeaponSchema = Weapons, SpellSchema = SpellSchema, SpellRules = Spells }
	local shared = Shared
	if wyrm and opts.Boss then -- his moves are read from the catalog, not from the attack handed over
		shared = setmetatable({ BossAttackCatalog = { Wyrm = boss.Phases[1].Attacks } }, { __index = Shared })
	end
	local pushed = nil
	local FakeInstance = { new = function(class)
		local i = { ClassName = class }
		function i:Destroy() if entities[1].Gust and entities[1].Gust.By == self then entities[1].Gust = nil end end
		if class == "LinearVelocity" then pushed = i end
		return i
	end }
	local game = { GetService = function(_, name)
		if name == "ReplicatedStorage" then
			local root = { Shared = shared, Simulation = simulation }
			return { AsurasPath = root, WaitForChild = function() return root end }
		elseif name == "Debris" then
			return { AddItem = function(_, item, life) entities[1].Gust = { By = item, V = pushed.PlaneVelocity, Until = now + life } end }
		elseif name == "Workspace" then -- the bare court: its floor, and no wall within the spells' reach
			return { Raycast = function(_, from, way)
				if way.Y >= 0 or from.Y < floor or from.Y + way.Y > floor then return nil end
				return { Position = from + way * ((from.Y - floor) / -way.Y), Normal = Vector3.new(0, 1, 0) }
			end }
		end
		return { GetPlayers = function() return {} end }
	end }
	local seeded = setmetatable({ random = function() return rnd:NextNumber() end }, { __index = math })
	for _, name in { "EncounterHandoff", "BossMotion", "BossHazards", "BossAttackService", if fs.isFile("src/server/Services/AnselmLights.luau") then "AnselmLights" else "EncounterHandoff", if fs.isFile("src/server/Services/AnselmMind.luau") then "AnselmMind" else "EncounterHandoff", "BossTactics", "BossDuo", "SpellGeometry", "SpellEffects" } do
		modules[name] = luau.load(patched(name, opts.Patches), { debugName = name, environment = { game = game, workspace = WORKSPACE, script = { Parent = modules }, Instance = FakeInstance, Enum = ANY, RaycastParams = { new = function() return {} end },
			Vector2 = { new = function(x, y) return Vector3.new(x, 0, y) end }, require = function(m) return m end, Vector3 = Vector3, CFrame = CFrame, math = seeded } })()
	end
	fight.Modules = modules
	local Attacks = modules.BossAttackService
	local env = { workspace = WORKSPACE, Characters = Characters, Settings = Settings, World = World, Weapons = Weapons, Tempo = Tempo, Schema = Schema, Combat = Combat, Spacing = Shared.MobSpacing,
		Bodies = Bodies, ThreatCode = Shared.ThreatCode, GuardRoster = Shared.GuardRoster, Vector3 = Vector3, CFrame = CFrame, agents = agents, turns = {}, finishes = {}, AIService = {},
		BossRules = BossRules, AnimationRules = Shared.BossAnimationRules, Zones = {}, BossTactics = modules.BossTactics, BossAttacks = Attacks, math = seeded,
		BossMotion = modules.BossMotion, BossDuo = modules.BossDuo, HandoffRules = Shared.BossHandoff, Handoff = modules.EncounterHandoff, Targeting = Shared.BossTargeting,
		PartyScaling = Shared.PartyScaling, DamageShare = Shared.DamageShare, BossAppearance = { phase = function() end, stage = function() end },
		noises = {}, sheltered = {}, bossListeners = {},
		Scenes = setmetatable({ on = function() return opts.Scene == true end }, { __index = require("../src/shared/AnselmScenes") }) }
	local mind = brain(env, opts.Patches)
	modules.EncounterHandoff.SetHolder(function(bossId, untilTime) -- AIService.Hold
		for _, id in modules.BossDuo.members(bossId) do
			agents[id].HoldUntil = untilTime + (if modules.BossTactics.leads and modules.BossTactics.leads(id) then 0 else Shared.BossHandoff.Lead * 0.5)
			modules.BossTactics.hold(id, untilTime)
		end
	end)

	local hx, hz = boss.Spawn.X, boss.Spawn.Z
	local px, pz = hx, hz + (opts.Apart or (if wyrm then 201 elseif caster then 95 else 101)) -- the gate's Inside mark, on the +Z side of every court
	if not wyrm and not caster then px = hx - 8 end
	local player = body(1, opts.Weapon or "Jian", px, pz, 1, floor)
	if opts.Stats then Combat.applyStats(player.Fighter, opts.Stats, true); player.Fighter.Qi = player.Fighter.MaxQi end -- rested at an altar
	entities[1] = player
	local order, members, ledger = { player }, {}, Shared.DamageShare.new()
	for n, spec in foesOf(boss) do
		if opts.Solo and opts.Solo ~= n then continue end
		if opts.Alone and opts.Alone.Foe ~= n then continue end
		local id = -1000 - n
		local phase = spec.Boss.Phases[form]
		local e = body(id, phase.Weapon, hx + spec.X, hz, spec.Scale, floor, spec.Body)
		if opts.Body ~= false and boss.Id == "GrandmasterShen" then -- in the running game his root stands 1.15 studs above the player's, not 0.9 (tickets 916 and 935): a level blade finds his legs more often
			e.Stand += 0.25
			e.Root.Position += Vector3.new(0, 0.25, 0)
		end
		e.Root.Yaw = Strike.yaw(0, 1)
		entities[id] = e
		table.insert(order, e)
		table.insert(members, id)
		foes[id] = { Id = id, E = e, Boss = spec.Boss }
		local a = e.Model.Attributes
		a.AsuraDefinition, a.AsuraEncounter, a.AsuraLookKey, a.AsuraBody = boss.Id, boss.Id, spec.Look, spec.Body
		if spec.Look == "IronBull" then a.AsuraBossAnimation_IronBull_P1_IronChargeRun = "registered" end -- opening_cast/bull/published.json
		Combat.applyStats(e.Fighter, phase.Stats, true)
		local agent = { Id = id, Kind = "Boss", Definition = boss.Id, Region = boss.Region, Home = { Position = e.Root.Position }, Patrol = {}, PatrolIndex = 1, Profile = phase.AI,
			Rng = rng(opts.Seed * 15485863 + 7 * n), Mode = "Engage", ModeSince = now, Target = 1, LastSeen = now, Suspicion = 1, NextThink = now, PlannedFor = -math.huge, DeflectAt = math.huge,
			GuardUntil = -math.huge, RecomposeUntil = -math.huge, StrafeSign = 1, StrafeUntil = -math.huge, ScaleBase = { MaxHP = e.Fighter.MaxHP, PostureCapacity = e.Fighter.PostureCapacity },
			Ledger = ledger, ScaleSize = 1, NextScaleAt = -math.huge, Boss = spec.Boss, AwaitingEntry = false, Phase = form, Deathblows = 0, Allowed = { [1] = true },
			TransitionEnd = math.huge, NextSpecial = math.huge, HoldUntil = if opts.Alone then -math.huge else now + 0.45, -- BossHandoff: the Twins wait on after the player is free
			 Pillars = {}, Clearance = 0 }
		agents[id] = agent
		mind.applyPhase(agent, spec.Boss, form, e)
		if opts.Life then e.Fighter.ActiveHP = e.Fighter.MaxHP * opts.Life end
		if opts.Prepare then opts.Prepare(e, n) end
	end
	modules.BossDuo.register(boss, members)
	if opts.Alone or opts.At then
		local e = entities[members[1]]
		local turn = math.rad(opts.At or 0)
		local d = opts.Apart or 12
		player.Root.Position = Vector3.new(e.Root.Position.X + math.sin(turn) * d, player.Stand, e.Root.Position.Z + math.cos(turn) * d)
	end
	if caster and not opts.Both and not opts.Alone and not opts.Apart then
		-- Where the change of form leaves them: she anywhere within `Off` studs of the middle, he past the edge of its blast.
		local e = entities[members[1]]
		local a, r, b = rnd:NextNumber() * 2 * math.pi, (opts.Off or 60) * math.sqrt(rnd:NextNumber()), rnd:NextNumber() * 2 * math.pi
		e.Root.Position = Vector3.new(cx + math.cos(a) * r, e.Stand, cz + math.sin(a) * r)
		player.Root.Position = Vector3.new(e.Root.Position.X + math.cos(b) * 33, player.Stand, e.Root.Position.Z + math.sin(b) * 33)
	end
	local her = entities[members[1]].Root.Position
	player.Root.Yaw = Strike.yaw(her.X - player.Root.Position.X, her.Z - player.Root.Position.Z) or 0
	if opts.Oath then -- trials of the survivor alone: opts.Oath is the member who has already fallen
		entities[opts.Oath].Fighter.ActiveHP = 0
		entities[opts.Oath].Fighter.State = "KO"
		mind.onEvent({ Kind = "KO", Source = 1, Target = opts.Oath, Value = 0 })
	end

	for _, e in order do
		e.Eligible = function(action) -- CharacterService.eligibleFor
			local f = e.Fighter
			if not (Strike.airAllows(e.Air, action)) then return false end
			if action == "Light" or action == "Heavy" or action == "WeaponArt" then
				local kind = if action == "Light" and f.Sprinting and f.State == "Idle" then "RunningAttack" else action
				local move = Combat.selectMove(f, kind, now)
				local extra = { StaminaCost = move.StaminaCost, QiCost = if move.QiCost > 0 then move.QiCost else nil, TargetDeathblowable = action ~= "Light" or nil }
				return (Schema.canAct(f.State, kind, f.Stamina, f.Posture, Combat.context(f, now, extra)))
					or (action == "Heavy" and (Schema.canAct(f.State, "Deathblow", f.Stamina, f.Posture, Combat.context(f, now, extra))))
			end
			if (action == "Deflect" or action == "Block") and Combat.defenceLocked(f, now) then return false end
			return (Schema.canAct(f.State, action, f.Stamina, f.Posture, Combat.context(f, now)))
		end
	end
	local function stepFighter(e) -- CharacterService.stepFighter and drainBuffer
		local f = e.Fighter
		Combat.step(f, now, TICK, events)
		if f.GuardHeld and (f.State == "Idle" or f.State == "Hitstun") then Combat.setGuard(f, true, now) end
		local action, press, _, dx, dz = Buffer.pop(e.Buffer, now, e.Eligible)
		if not action then return end
		if action == "Heavy" then
			for _, foe in order do
				if (foe.Id > 0) ~= (e.Id > 0) and foe.Fighter.State == "StanceBroken" and Combat.canDeathblow(f, foe.Fighter,
					Bodies.deathblowDistance(foe.Model, foe.Root.Position, e.Root.Position), facingDot(e, foe), now) then
					hurt("Deathblow", e, foe, function() return Combat.executeDeathblow(f, foe.Fighter, now, events, false) end)
					if e == player then record.Deathblows += 1 end
					return
				end
			end
		end
		if action == "Light" or action == "Heavy" or action == "WeaponArt" then
			local previous = f.State
			if Combat.tryAttack(f, if action == "Light" and f.Sprinting and f.State == "Idle" and not e.Air.Airborne then "RunningAttack" else action, now) then
				Strike.airSpend(e.Air, action)
				e.Aim = if e.Id > 0 and previous ~= "Blocking" then Strike.yaw(dx or 0, dz or 0) or e.Root.Yaw else e.Root.Yaw
			end
		elseif action == "Dash" or action == "Roll" then
			if Combat.tryDash(f, action, now, dx or 0, dz or 0, events, press) then Strike.airSpend(e.Air, action) end
		elseif action == "Deflect" then
			Combat.tryDeflect(f, now, press)
		end
	end

	local limit = now + (opts.Seconds or 300)
	local deadSince, wasDead = nil, false
	local function answered(c) -- CharacterService.contactSettled
		local d = c[2].Fighter
		return c.At and (c.Snapshot.Invulnerable or Combat.dashCovers(d, c.At) or c[4] and c[3].Deflectable == true and (if c[3].Unblockable then Combat.isPerilousDeflectTimed(d, c.At) else Combat.isDeflectTimed(d, c.At)))
	end
	while now < limit do
		now += TICK
		fight.Now = now
		table.clear(events)
		local walked = player.Root.AssemblyLinearVelocity
		player.Pull = nil
		if opts.Alone then
			local id = members[1]
			if not foes[id].Cast then
				if now > began + 0.5 then foes[id].Cast = true; Attacks.start(id, opts.Alone.Move, 1, agents[id].Allowed, now) end
			elseif not Attacks.step(id, now) then
				close(id)
				foes[id].Done = foes[id].Done or now
			end
		else
			for _, id in members do
				mind.update(agents[id], now)
				local busy = if wyrm then Attacks.lastImpact(id) ~= nil else agents[id].TacticsBusy
				fight.Busy[id] = busy
				if not busy then close(id) end
			end
		end
		if record.Form and not opts.Both then record.Won = true; break end -- the first form is over; what follows belongs to the second
		if record.Form and not record.Second and agents[members[1]].TransitionEnd == math.huge then
			local e = foes[members[1]].E
			record.Second = { At = now - began, HP = e.Fighter.ActiveHP, Health = player.Fighter.ActiveHP, Drinks = record.Drinks, Off = flat(e.Root.Position - Vector3.new(cx, 0, cz)).Magnitude,
				Gap = flat(e.Root.Position - player.Root.Position).Magnitude, Dealt = record.Dealt }
		end
		if caster and not rawequal(player.Root.AssemblyLinearVelocity, walked) then player.Pull = player.Root.AssemblyLinearVelocity end
		-- BossHazards takes the unit of a zero vector when a man jumps from the exact centre: not a number. Here it is no pull, and counted.
		if player.Pull and player.Pull.X ~= player.Pull.X then player.Pull = nil; player.Root.AssemblyLinearVelocity = Vector3.zero; record.NoNumber = (record.NoNumber or 0) + 1 end
		if cast then -- MagicService's step
			if not Spells.valid(player.Fighter, cast) then cast = nil; record.CutShort = (record.CutShort or 0) + 1
			elseif now >= cast.Release then
				local c = cast
				cast = nil
				modules.SpellEffects.release(player, c.Id, c.Potency, now)
			end
		end
		modules.SpellEffects.step(now, TICK)
		for id, foe in foes do
			local listed = foe.Listed
			if listed and not listed.Spent and listed.Speed then
				local from = if listed.Kind == "Leap" then listed.Aim else listed.From
				if (now - listed.Impact) * listed.Speed - 3 > flat(player.Root.Position - from).Magnitude or listed.End then listed.Spent = true; blow(id, listed) end
			elseif listed and listed.Sweeping and not listed.Spent and now >= listed.Sweeping then listed.Spent = true; blow(id, listed) end
		end
		if player.Fighter.State == "Idle" or player.Fighter.State == "Blocking" then player.Ready = player.Ready or now - began else player.Ready = nil end
		opts.Policy(fight, player, now)

		local closing = {}
		Strike.airUpdate(player.Air, player.Root.Position.Y > player.Stand + Settings.Tracking.AirborneClearance)
		if player.Air.Landing and not player.Air.Airborne and Combat.landingRecovery(player.Fighter, now, Settings.Tracking.LandingRecoverySeconds) ~= "Wait" then player.Air.Landing = false end
		for _, e in order do
			if e.Fighter.State == "Active" and now >= e.Fighter.StateEnd then table.insert(closing, e) else stepFighter(e) end
		end
		local found = {}
		for _, e in order do
			local f = e.Fighter
			local move = f.Move
			if f.State == "Active" and move then
				if e.YawFor ~= f.MoveStart then
					e.YawFor, e.Yaw = f.MoveStart, Strike.commit(e.Aim, e.Root.Yaw, move.Timing.StartupSeconds)
					e.Blade = if e.Id > 0 then Trajectories.forFighter(move.Id, nil) else nil
					if e.Id < 0 then
						local foe = foes[e.Id]
						e.Root.Yaw = e.Yaw
						blow(e.Id, nil)
						record.Moves[move.Id] = (record.Moves[move.Id] or 0) + 1
						record.Swung += 1
						table.insert(record.Acts, { At = f.MoveStart + move.Timing.StartupSeconds - began, Foe = e.Id, Id = move.Id })
						local off = if foe.SwingDue then f.MoveStart + move.Timing.StartupSeconds - foe.SwingDue else nil
						if not off or math.abs(off) > 0.05 then record.OffCue += 1; record.Off[move.Id] = (record.Off[move.Id] or 0) + 1 end
						foe.SwingDue = nil
					end
				end
				for _, other in order do
					if (other.Id > 0) ~= (e.Id > 0) and not f.HitRegistry[other.Id] and other.Fighter.State ~= "KO" then
						local region = touches(e, other, move, now)
						if region then
							if other.Id > 0 then f.HitRegistry[other.Id] = true end -- claimed the moment it touches, as CharacterService.resolveContacts does: evaded or held, one swing meets him once
							table.insert(found, { e, other, move, facingDot(other, e) >= 0.15, region })
						end
					end
				end
				e.SweepFor, e.SweepAt = f.MoveStart, e.Root.Position
			end
		end
		local ready = {}
		for i = #pending, 1, -1 do -- held touches: judged as of the moment they touched, once they are answered or the wait is over
			local c = pending[i]
			local d = c[2].Fighter
			if d.State == "KO" then table.remove(pending, i)
			elseif answered(c) or now >= c.Until - 1e-6 or d.StateStart > c.At and (d.State == "Startup" or d.State == "Active") then
				table.remove(pending, i); table.insert(ready, 1, c)
			end
		end
		for _, c in found do
			local f, d = c[1].Fighter, c[2].Fighter
			if c[2].Id > 0 then c.At, c.State, c.Snapshot = now, d.State, Combat.contactSnapshot(f, d, now, c[3]) end
			if c.At and grace > 0 and not answered(c) and Combat.couldDefend(d, now) then c.Until = now + grace; table.insert(pending, c)
			else table.insert(ready, c) end
		end
		for _, c in ready do
			local e, other, move, facing = c[1], c[2], c[3], c[4]
			if record.Night and e.Id > 0 and not record.Night.Over then table.insert(record.Night.Sword, { now - record.Night.Began, move.Id }) end
			local aloft = record.Night and e.Id > 0 and not record.Night.Over and e.Air.Airborne
			local half = nil
			if aloft and opts.HalfAir then
				half = table.clone(move)
				half.BaseDamage, half.PostureDamage = move.BaseDamage * 0.5, move.PostureDamage * 0.5 -- bleeding is reckoned from the damage
				e.Fighter.Move = half
			end
			local outcome, lost = hurt(move.Id, e, other, function() 
				return Combat.resolveHit(e.Fighter, other.Fighter, now, if c.At then { Facing = facing, Region = c[5], NoRearBonus = true, Move = move, DefenderState = c.State, At = c.At, Snapshot = c.Snapshot } else { Facing = facing, Region = c[5] }, events)
			end)
			if half and e.Fighter.Move == half then e.Fighter.Move = move end
			if aloft then record.Night.Air += lost end
			local list = if e.Id < 0 then record.Swings else record.Lands
			if not list then list = {}; record.Lands = list end
			local s = list[move.Id] or {}
			list[move.Id] = s
			s[outcome] = (s[outcome] or 0) + 1
		end
		local night = record.Night
		if night and now <= night.Began + Eclipse.Closed + 1e-6 then
			-- a mark for each moment of the plan: what had been dealt by then
			for _, t in { 3.3, Eclipse.Burst } do if now <= night.Began + t + 1e-6 then night.Marks[t] = record.Dealt end end
			night.Dealt14 = record.Dealt
		end
		local queued = contacts
		contacts = {}
		for _, c in queued do
			local source, target = entities[c.Source], entities[c.Target]
			if source.Fighter.State == "KO" or target.Fighter.State == "KO" then continue end
			local d = target.Fighter
			if not c.At then
				c.At, c.State, c.Invulnerable, c.Facing = now, d.State, Combat.isInvulnerable(d, now), c.Above == true or facingDot(target, source) >= 0.15
				if grace > 0 and Combat.couldDefend(d, now) then c.Until = now + grace end
				if c.Listed.LastBlow ~= now then blow(c.Source, c.Listed) end
			end
			if c.Until and now < c.Until - 1e-6 and not (d.StateStart > c.At and (d.State == "Startup" or d.State == "Active")) and not (c.Invulnerable or Combat.dashCovers(d, c.At)
				or c.Facing and (c.Kind == "PerilousThrust" or c.Kind == "PerilousCut") and Combat.isPerilousDeflectTimed(d, c.At)
				or c.Facing and (c.Kind == "Barrage" or c.Kind == "ShieldCharge" or c.Kind == "Hurl") and Combat.isDeflectTimed(d, c.At)) then
				table.insert(contacts, c); continue
			end
			local outcome, lost = hurt(c.Listed.Id, source, target, function()
				return Combat.applyBossAttack(source.Fighter, target.Fighter, now, c.Damage, c.Posture, c.Kind, c.Facing, events, c, c.Cut)
			end)
			c.Listed.Results[outcome] = (c.Listed.Results[outcome] or 0) + 1
			c.Listed.Took += lost
			if c.Cut and c.Cut.Met then c.Cut.Met(outcome) end
			if c.Kind == "Eclipse" then record.Night.Light, record.Night.Lost = outcome, lost end
		end
		for _, e in closing do stepFighter(e) end
		for _, foe in foes do -- how near her stance comes to breaking while a named attack is warned
			local l, f = foe.Listed, foe.E.Fighter
			if l and not l.End and now < l.Impact then l.Most = math.max(l.Most or 0, f.Posture / math.max(f.PostureCapacity, 1)) end
		end
		for _, event in table.clone(events) do
			if event.Kind == "KO" and event.Target < 0 then table.insert(record.Falls, { Who = event.Target, At = now - began }) end
			mind.onEvent(event)
			for _, hear in hears do hear(event) end
			if event.Kind == "StanceBreak" then if event.Target < 0 then record.Breaks += 1 else record.Staggered += 1 end end
			if event.Kind == "StanceBreak" and event.Target < 0 and night and not night.Broke and now < night.Began + Eclipse.Closed then night.Broke = now - night.Began end
			if event.Kind == "BleedProc" and event.Target > 0 then record.Bleeds += 1 end
			log("Event", event.Kind, event.Source, event.Target, string.format("%.1f", event.Value or 0))
		end

		for _, e in order do -- bodies
			local f, root = e.Fighter, e.Root
			if root.Anchored then root.AssemblyLinearVelocity = Vector3.zero; e.VY = 0; continue end
			local velocity = Vector3.zero
			local up = root.Position.Y > e.Stand + 1e-3 or e.VY > 0
			if e.Id > 0 and f.State == "Dashing" and e.Dashed ~= f.StateStart then
				e.Dashed = f.StateStart
				local dx, dz = f.DashDirX, f.DashDirZ
				if dx == 0 and dz == 0 then local x, z = Strike.look(root.Yaw); dx, dz = -x, -z end
				e.Slide = { From = f.StateStart + LAG, Until = f.StateStart + LAG + f.DashDuration, V = Vector3.new(dx, 0, dz) * (f.DashDistance / f.DashDuration) }
			end
			if e.Slide and (now >= e.Slide.Until or SLIDE_ENDS[f.State]) then e.Slide = nil end
			if e.Slide then -- until his own machine's step arrives he goes on as he went
				velocity = if now >= e.Slide.From then e.Slide.V else flat(root.AssemblyLinearVelocity)
			elseif f.State == "Dashing" and e.Id < 0 then
				local dx, dz = f.DashDirX, f.DashDirZ
				if dx == 0 and dz == 0 then local x, z = Strike.look(root.Yaw); dx, dz = -x, -z end
				local speed = f.DashDistance / f.DashDuration
				if opts.Body ~= false and e.Model:GetAttribute("AsuraFoeTactics") ~= true then speed = math.max(speed - GAIN * (now - f.StateStart), 0) end
				velocity = Vector3.new(dx, 0, dz) * speed
			elseif e.Goal and f.State ~= "KO" then
				local to = flat(e.Goal - root.Position)
				if to.Magnitude > 0.05 then velocity = to.Unit * math.min(Settings.Movement.WalkSpeed * Combat.speedMultiplier(f) * e.Pace, to.Magnitude / TICK) end
				-- A Humanoid turns its body the way it walks (AutoRotate) and needs a moment to its full speed; whoever is Steered is turned by Face alone.
				if e.Id < 0 and opts.Body ~= false and velocity.Magnitude > 0.1 then
					local last = flat(root.AssemblyLinearVelocity)
					local gain = velocity - last
					if gain.Magnitude > GAIN * TICK then velocity = last + gain.Unit * GAIN * TICK end
					if not e.Steered and Strike.turnStep(f.State, 0, 0, 1) == math.huge then
						local way = Strike.yaw(velocity.X, velocity.Z) or root.Yaw
						root.Yaw = Strike.turn(root.Yaw, way, math.abs((way - root.Yaw + math.pi) % (2 * math.pi) - math.pi) * AUTO * TICK)
					end
				end
			end
			if e.Pull and f.State ~= "Dashing" then velocity += Vector3.new(e.Pull.X, 0, e.Pull.Z) end
			if e.Gust then
				if now >= e.Gust.Until then e.Gust = nil else velocity = e.Gust.V end
			end
			local rise = e.VY
			if up then
				e.VY -= GRAVITY * TICK
				if e.Gliding and e.Doubled and e.VY < -Settings.Movement.GlideFallSpeed and e.GlideTime < Settings.Movement.GlideDuration then
					e.VY = -Settings.Movement.GlideFallSpeed
					e.GlideTime += TICK
				end
			end
			local at = root.Position + velocity * TICK + Vector3.new(0, (rise + e.VY) / 2 * TICK, 0) -- the mean of the two speeds: a 7.2 stud jump is 7.2 studs at any tick
			if at.Y <= e.Stand then at = Vector3.new(at.X, e.Stand, at.Z); e.VY = 0 end
			for _, other in order do
				if other ~= e and not (caster and e.Id < 0) and other.Fighter.State ~= "KO" and not other.Spots and not e.Spots and f.State ~= "Dashing"
					and not (opts.Body ~= false and (e.Id > 0) ~= (other.Id > 0) and (e.Model:GetAttribute("AsuraBossPhase") or other.Model:GetAttribute("AsuraBossPhase"))) then -- a boss and a player walk through each other in the running game (0.1 studs apart, 26 December)
					local gap = flat(at - other.Root.Position)
					local keep = e.Scale + other.Scale
					if gap.Magnitude < keep and math.abs(at.Y - other.Root.Position.Y) < 5 + e.Scale then
						local out = other.Root.Position + (if gap.Magnitude > 1e-3 then gap.Unit else Vector3.xAxis) * keep
						at = Vector3.new(out.X, at.Y, out.Z)
					end
				end
			end
			at = Vector3.new(math.clamp(at.X, cx - boss.Arena.Size.X / 2, cx + boss.Arena.Size.X / 2), at.Y, math.clamp(at.Z, cz - boss.Arena.Size.Z / 2, cz + boss.Arena.Size.Z / 2))
			local out, round = Vector3.new(at.X - cx, 0, at.Z - cz), boss.Arena.Radius
			if round and out.Magnitude > round then at = Vector3.new(cx + out.X / out.Magnitude * round, at.Y, cz + out.Z / out.Magnitude * round) end
			root.Position, root.AssemblyLinearVelocity = at, velocity
		end

		if night and not night.Over then
			local t, e = now - night.Began, foes[Sim.V].E
			local p = player.Root.Position
			-- He is in shelter from the moment after the last one in which the drawn lane, as it lies at the light, does not hold him.
			if t <= Eclipse.Burst and Eclipse.burns(Eclipse.angle(night.Angle, Eclipse.Burst), p.X - cx, p.Z - cz, true) then night.Unsafe = now end
			if player.Fighter.State == "KO" then night.Died = record.LastHit; night.Over = true end
			if t > Eclipse.Closed + 1e-6 or e.Fighter.State == "KO" then night.Over = true end
		end
		if night and not night.Zero and foes[Sim.V].E.Fighter.ActiveHP <= 0 then night.Zero = now - night.Began end
		if night and opts.Stop and (night.Broke and now > night.Began + Eclipse.Closed or now > night.Began + Eclipse.Next) then break end
		local standing = 0
		for id, foe in foes do
			local last = foe.Last
			if last and last.LastBlow and not last.FreeAt and not fight.Busy[id] and not Schema.isStunned(foe.E.Fighter.State) then last.FreeAt = now end
			if foe.E.Fighter.State ~= "KO" then
				standing += 1
				if foe.E.Fighter.Posture >= 100 then record.Locked[id] = (record.Locked[id] or 0) + TICK end
			end
		end
		if wyrm then -- can a sword reach him at all, and is there anything to answer?
			local e = foes[Sim.V].E
			local up = e.Root.Position.Y > e.Stand + 2.5 or e.Fighter.InvulnerableUntil > now
			local listed = foes[Sim.V].Listed
			local warned = listed ~= nil and not listed.End and not listed.Spent
			if up then record.Air += TICK end
			if up and not warned then deadSince = deadSince or now
			elseif deadSince then table.insert(record.Dead, { At = deadSince - began, For = now - deadSince }); deadSince = nil end
			local x, _, gap = Sim.near(player, e)
			if x and not up and gap < 7.6 then record.Reach += TICK end
		end
		if caster and not opts.Alone then -- is there anything to answer, and does she stand within a blade's reach?
			local e, foe = foes[Sim.V].E, foes[Sim.V]
			local listed, state = foe.Listed, e.Fighter.State
			local warned = (listed ~= nil and not listed.End and not listed.Spent) or state == "Startup" or state == "Active" or (foe.SwingDue ~= nil and foe.SwingDue > now - 0.05)
			local _, _, gap = Sim.near(player, e)
			local open = gap < 7.6 and e.Fighter.InvulnerableUntil <= now and state ~= "CinematicLocked"
			if warned then record.Warned += TICK end
			if open then record.Open += TICK end
			if warned or open then deadSince = nil else
				deadSince = deadSince or now
				record.Neither += TICK
				record.LongNeither = math.max(record.LongNeither, now - deadSince)
			end
		end
		if player.Fighter.State == "KO" then break end
		if standing == 0 then record.Won = true; break end
		if opts.Alone and foes[members[1]].Done and now > foes[members[1]].Done + 0.3 then break end
	end
	record.Time = now - began
	record.TimedOut = now >= limit and not record.Won
	record.Health, record.MaxHealth = player.Fighter.ActiveHP, player.Fighter.MaxHP
	record.Left, record.FoePosture = 0, {}
	for id, foe in foes do record.Left += math.max(0, foe.E.Fighter.ActiveHP); record.FoePosture[id] = foe.E.Fighter.Posture end
	record.Killer = if player.Fighter.State == "KO" then record.LastHit else nil
	return record
end

return Sim
