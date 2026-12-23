--!nonstrict
-- Post-F26 step 2 regression: one omnidirectional strike rule for players, enemies, bosses and
-- grounded duels (StrikeGeometry). Rules, a 60 Hz circling simulation and source wiring checks.
-- Local regression only: Studio look, real input, device hardware and human fairness are separate.
-- Run from the project root: python3 tools/lune_compat.py tools/test_omni_combat.luau
local fs = require("@lune/fs")
local Strike = require("../src/simulation/StrikeGeometry")
local Combat = require("../src/simulation/CombatRules")
local Schema = require("../src/simulation/MoveSchema")
local Weapons = require("../src/simulation/WeaponSchema")
local Settings = require("../src/shared/CombatSettings")
local Map = require("../src/shared/InputMap") :: any

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function src(path: string): string return fs.readFile(path) end
local function has(path: string, needle: string): boolean return string.find(src(path), needle, 1, true) ~= nil end
local function near(a: number, b: number, eps: number?): boolean return math.abs(a - b) <= (eps or 1e-6) end
local DT, T = 1 / 60, 100
local Tracking = Settings.Tracking
local RATE = math.rad(Tracking.StartupTurnRate)

-- 0. Invariants this batch must not move.
check("tempo stays 1.4x at 60 Hz", Settings.Tempo.Scalar == 1.4 and Settings.Tempo.TickRate == 60)
-- Behaviour, not text (Stage 2): a fresh press deflects a contact 100 ms (+ half a tick) after it, and not
-- one tick beyond. The old check matched "Deflect = 100," in Input.Priority, not the window.
do
	local function deflectsAt(offset: number): boolean
		local f = Combat.new(1, "Jian", T)
		assert(Combat.tryDeflect(f, T, T))
		return Combat.isDeflectTimed(f, T + offset)
	end
	check("deflect baseline stays 100 ms", Settings.Posture.DeflectWindow == 0.10 and deflectsAt(0.10) and deflectsAt(0) and not deflectsAt(0.10 + DT))
end
check("tri-layer health unchanged", table.concat(Settings.Health.Layers, ",") == "ActiveHP,RecoverableHP,PermanentDeficit")
check("lag compensation stays 60 Hz / 150 ms", has("src/server/LagCompensation.luau", "LagCompensation.TICK_RATE = 60") and has("src/server/LagCompensation.luau", "LagCompensation.MAX_REWIND = 0.15"))
check("profiles stay schema v4", has("src/shared/ProfileSchema.luau", "local CURRENT_SCHEMA_VERSION = 4"))
check("weapon registry still 12", #Weapons.WeaponKeys == 12)

-- 1. The shared segment is the pre-batch weaponSegment, number for number, for every move.
local function legacy(move, progress: number, bonus: number)
	local reach = move.Reach + bonus + move.Lunge * 0.35 * progress
	if move.Arc > 40 then
		local angle = math.rad(move.Arc) * (progress - 0.5)
		local x, z = math.sin(angle), -math.cos(angle)
		return x * 0.8, 0.6, z * 0.8, x * reach, 0.6, z * reach
	end
	local extension = reach * (0.55 + 0.45 * progress)
	return 0, 0.6, -0.8, 0, 0.6, -extension
end
local identical, moves = true, 0
for _, key in Weapons.WeaponKeys do
	for _, kind in { "Light", "Heavy", "WeaponArt", "RunningAttack" } do
		local f = Combat.new(1, key, T)
		local move = Combat.selectMove(f, kind, T)
		moves += 1
		for _, p in { 0, 0.25, 0.5, 1 } do
			local a = { legacy(move, p, 0.4) }
			local b = { Strike.segment(move, p, 0.4) }
			for i = 1, 6 do identical = identical and near(a[i], b[i]) end
		end
	end
end
check("segment matches the legacy sweep for all " .. moves .. " moves of the 12 weapons", identical and moves == 48)
local tips = Strike.sweep({ Arc = 90, Reach = 6, Lunge = 0 }, 0, 8)
check("drawn sweep is the server tip path", #tips == 9 and near(tips[1][1], -6 * math.sin(math.rad(45))) and near(tips[9][1], 6 * math.sin(math.rad(45))) and near(tips[5][2], -6))

-- 2. Yaw convention and turning.
for _, v in { { 0, -1 }, { 1, 0 }, { -0.6, 0.8 }, { 0.3, -0.4 } } do
	local lx, lz = Strike.look(Strike.yaw(v[1], v[2]) :: number)
	local m = math.sqrt(v[1] ^ 2 + v[2] ^ 2)
	check("yaw/look round-trip " .. v[1] .. "," .. v[2], near(lx, v[1] / m) and near(lz, v[2] / m))
end
check("zero vector has no yaw", Strike.yaw(0, 0) == nil)
check("delta takes the short way across pi", near(Strike.delta(math.rad(170), math.rad(-170)), math.rad(20)))
check("turn caps the step", near(Strike.turn(0, math.rad(90), math.rad(30)), math.rad(30)) and near(Strike.turn(0, math.rad(-20), math.rad(30)), math.rad(-20)))

-- 3. Facing budgets by state (one rule for every actor).
local su = 0.317
check("neutral turns freely", Strike.turnStep("Idle", 0, 0, DT) == math.huge)
check("guarding turns at the shared rate, never a free spin", near(Strike.turnStep("Blocking", 0, 0, DT), RATE * DT) and near(Strike.turnStep("Deflecting", 0, 0, DT), RATE * DT))
check("windup tracks at the shared rate", near(Strike.turnStep("Startup", 0.05, su, DT), RATE * DT))
check("commit lead stops tracking", Strike.turnStep("Startup", su - Tracking.CommitLeadSeconds + 0.001, su, DT) == 0)
check("active frames never turn", Strike.turnStep("Active", 0, su, DT) == 0)
check("recovery turns at the shared rate", near(Strike.turnStep("Recovery", 0.2, 0, DT), RATE * DT))
check("dodges and stuns hold facing", Strike.turnStep("Dashing", 0, 0, DT) == 0 and Strike.turnStep("Hitstun", 0, 0, DT) == 0 and Strike.turnStep("KO", 0, 0, DT) == 0)

-- 4. Commit: every light goes exactly where it was aimed; heavies may track a little, then lock.
local fastExact, budgetRule, heavyMax = true, true, 0
for _, key in Weapons.WeaponKeys do
	local f = Combat.new(1, key, T)
	for _, kind in { "Light", "Heavy" } do
		local startup = Combat.selectMove(f, kind, T).Timing.StartupSeconds
		local b = Strike.windupBudget(startup)
		budgetRule = budgetRule and near(b, RATE * math.max(0, startup - Tracking.CommitLeadSeconds))
		if kind == "Light" and startup <= Tracking.CommitLeadSeconds then fastExact = fastExact and b == 0 end
		if kind == "Heavy" then heavyMax = math.max(heavyMax, b) end
	end
end
check("lights with windups inside the commit lead go exactly where aimed", fastExact)
check("tracking budget is the shared rate over the early windup, every weapon", budgetRule)
check("even the slowest heavy (0.5 s windup) tracks under 90 degrees", heavyMax > 0 and heavyMax < math.rad(90))
local jianHeavy = Combat.selectMove(Combat.new(1, "Jian", T), "Heavy", T)
local budget = Strike.windupBudget(jianHeavy.Timing.StartupSeconds)
check("a client spinning 180 degrees in a swing commits within budget", near(Strike.commit(0, math.rad(180), jianHeavy.Timing.StartupSeconds), budget) or near(Strike.commit(0, math.rad(180), jianHeavy.Timing.StartupSeconds), -budget))
check("a spun light keeps its press aim", Strike.commit(math.rad(30), math.rad(-150), 0.1) == math.rad(30))

-- 5. Circling at 60 Hz. An AI aims at its target's lead point (Tracking.AimLeadSeconds ahead), tracks
-- through the windup at the shared rate, then commits; the target orbits at walk speed and may reverse.
-- The blade is swept continuously (40 substeps, like the server's swept capsule) against a thrust-width
-- capsule (weapon 0.3 + torso 0.95).
local function duel(weapon: string, kind: string, radius: number, speed: number, reverseAt: number?): boolean
	local move = Combat.selectMove(Combat.new(1, weapon, T), kind, T)
	local lead = Tracking.AimLeadSeconds
	local theta, t, dir = 0, 0, 1
	local function target(): (number, number) return math.sin(theta) * radius, -math.cos(theta) * radius end
	local function advance(dt: number)
		if reverseAt and t >= reverseAt then dir = -1 end
		theta += dir * (speed / radius) * dt
		t += dt
	end
	local function aimPoint(): (number, number)
		local x, z = target()
		return x + math.cos(theta) * speed * dir * lead, z + math.sin(theta) * speed * dir * lead
	end
	local startup = move.Timing.StartupSeconds
	local yaw = Strike.yaw(aimPoint()) :: number
	local aim = yaw
	while t < startup - 1e-9 do
		local elapsed = t
		advance(DT)
		yaw = Strike.turn(yaw, Strike.yaw(aimPoint()) :: number, Strike.turnStep("Startup", elapsed, startup, DT))
	end
	local committed = Strike.commit(aim, yaw, startup)
	local c, s = math.cos(committed), math.sin(committed)
	local function world(x: number, z: number): (number, number) return x * c + z * s, -x * s + z * c end
	local N = 40
	for i = 0, N do
		if i > 0 then advance(move.Timing.ActiveSeconds / N) end
		local tx, tz = target()
		local hx, _, hz, bx, _, bz = Strike.segment(move, i / N, 0)
		hx, hz = world(hx, hz)
		bx, bz = world(bx, bz)
		local dx, dz = bx - hx, bz - hz
		local u = math.clamp(((tx - hx) * dx + (tz - hz) * dz) / (dx * dx + dz * dz), 0, 1)
		local qx, qz = hx + dx * u - tx, hz + dz * u - tz
		if math.sqrt(qx * qx + qz * qz) <= 0.3 + 0.95 then return true end
	end
	return false
end
local walk = Settings.Movement.WalkSpeed
for _, case in { { "Unarmed", 3.2 }, { "Jian", 6 } } do
	check(case[1] .. " light strikes a still target", duel(case[1], "Light", case[2], 0))
	check(case[1] .. " light reads a steady circle (aim lead)", duel(case[1], "Light", case[2], walk))
	check(case[1] .. " light whiffs when the target reverses at the press", not duel(case[1], "Light", case[2], walk, 0))
end
check("Jian heavy thrust strikes a still target", duel("Jian", "Heavy", 7, 0))
check("Jian heavy thrust whiffs on a steady circle (commits early)", not duel("Jian", "Heavy", 7, walk))
check("Unarmed heavy whiffs on a steady circle", not duel("Unarmed", "Heavy", 3.5, walk))
check("Dao heavy sweep punishes the same circle", duel("Dao", "Heavy", 6, walk))
check("Dao light sweep catches a reversal", duel("Dao", "Light", 5.5, walk, 0))

-- 5b. Whiff punish geometry. The defender's guard needs the attacker within acos(FACING_DOT) of its
-- facing; a recovering or guarding body turns at the shared rate for the ~0.2 s a light punish takes.
local cone = math.deg(math.acos(0.15))
local turned = math.deg(Strike.turnStep("Recovery", 0, 0, 0.1) + Strike.turnStep("Blocking", 0, 0, 0.1))
check(string.format("a 90-degree flank is guarded (%.0f deg turned into the %.0f deg cone)", turned, cone), 90 - turned <= cone)
check("a punish from behind (150 degrees) lands", 150 - turned > cone)

-- 6. Air: one light and one dodge per airtime, heavier moves wait, landing costs recovery.
local air = Strike.newAir()
check("grounded allows everything", (Strike.airAllows(air, "Heavy")) and (Strike.airAllows(air, "WeaponArt")))
Strike.airUpdate(air, true)
local okHeavy, whyHeavy = Strike.airAllows(air, "Heavy")
check("airborne heavy waits for the ground", not okHeavy and whyHeavy == "Airborne" and not (Strike.airAllows(air, "WeaponArt")))
check("first air light allowed", (Strike.airAllows(air, "Light")))
Strike.airSpend(air, "Light")
local okSecond, whySecond = Strike.airAllows(air, "Light")
check("second air light refused and a landing is owed", not okSecond and whySecond == "AirAttackSpent" and air.Landing)
check("first air dodge allowed", (Strike.airAllows(air, "Dash")))
Strike.airSpend(air, "Dash")
check("second air dodge refused", not (Strike.airAllows(air, "Roll")))
check("deflect and guard stay open in the air", (Strike.airAllows(air, "Deflect")) and (Strike.airAllows(air, "Block")))
check("a free-flight AerialDuel ruleset lifts the limits", (Strike.airAllows(air, "Heavy", "AerialDuel")))
Strike.airUpdate(air, false)
check("touchdown refreshes allowances, keeps the owed landing", air.Attacks == 0 and air.Dodges == 0 and air.Landing)

local f = Combat.new(2, "Jian", T)
assert(Combat.tryAttack(f, "Light", T))
check("landing mid-swing waits", Combat.landingRecovery(f, T + 0.01, Tracking.LandingRecoverySeconds) == "Wait")
local t = T
while f.State ~= "Recovery" do t += DT; Combat.step(f, t, DT, {}) end
check("landing in recovery is applied", Combat.landingRecovery(f, t, Tracking.LandingRecoverySeconds) == "Applied")
check("landing recovery lasts at least the landing cost", f.State == "Recovery" and f.Move == nil and f.StateEnd - t >= Tracking.LandingRecoverySeconds - 1e-9)
local ctx = Combat.context(f, t)
check("deflect stays open while landing", (Schema.canAct(f.State, "Deflect", f.Stamina, f.Posture, ctx)))
check("no combo or dodge out of a landing", not (Schema.canAct(f.State, "Light", f.Stamina, f.Posture, ctx)) and not (Schema.canAct(f.State, "Dash", f.Stamina, f.Posture, ctx)))
while f.State ~= "Idle" do t += DT; Combat.step(f, t, DT, {}) end
check("landing recovery returns to neutral", f.State == "Idle")
local g = Combat.new(3, "Jian", T)
check("idle landing applies", Combat.landingRecovery(g, T, Tracking.LandingRecoverySeconds) == "Applied" and g.State == "Recovery")
local d = Combat.new(5, "Jian", T); d.State = "Dashing"
check("an air dodge into the ground still owes the landing", Combat.landingRecovery(d, T, Tracking.LandingRecoverySeconds) == "Wait")
local h = Combat.new(4, "Jian", T); h.State = "Hitstun"
check("a stun drops the landing", Combat.landingRecovery(h, T, Tracking.LandingRecoverySeconds) == "Dropped")

-- 7. Replicated strike record.
local record = Strike.encode({ Arc = 110, Reach = 7.9, Lunge = 2.5, Yaw = -2.3561, Start = 1234.567, Active = 0.067, Weapon = "Dao" })
local back = Strike.decode(record)
check("strike record round-trips", back and back.Arc == 110 and near(back.Reach, 7.9) and near(back.Yaw, -2.3561, 1e-4) and back.Weapon == "Dao" and near(back.Active, 0.067))
check("malformed record ignored", Strike.decode("nope") == nil and Strike.decode(nil) == nil)

-- 8. Wiring: one path for players, enemies, bosses and duels.
local cs = "src/server/CharacterService.luau"
check("server sweeps the committed frame", has(cs, "local rootCFrame = strikeFrame(attacker)") and has(cs, "weaponSegment(strikeFrame(e), move, 1"))
check("commit happens before contacts each tick", has(cs, "commitStrike(e)\n\t\t\tresolveContacts(e, now, found)"))
check("strike record published for the client", has(cs, 'SetAttribute("AsuraStrike", Strike.encode('))
check("enemy Face uses the shared turn budget", has(cs, "Strike.turnStep(f.State, simTime - f.StateStart, startup, dt)"))
check("enemies cannot walk-turn while committed", has(cs, "e.Humanoid.AutoRotate = free"))
check("players sent aim feeds the swing", has(cs, "Strike.yaw(dirX, dirZ) or yawOf(e.Root.CFrame)") and has(cs, "return attack(e, \"Heavy\", now, dirX, dirZ)"))
check("air rules gate the buffer and the perform", has(cs, "if not (Strike.airAllows(e.Omni.Air, action, ruleset(e))) then") and has(cs, "local airOk, airReason = Strike.airAllows("))
check("landing recovery runs in the step", has(cs, "Combat.landingRecovery(f, now, Settings.Tracking.LandingRecoverySeconds)"))
check("boss perilous attacks still lock aim at telegraph", has("src/server/Services/BossAttackService.luau", "local aim = Motion.clamp(id"))
check("duels use the same CharacterService path", has("src/server/Services/ColosseumService.luau", "Characters.StartAllocatedMatch") or has("src/server/Services/ColosseumService.luau", "StartAllocatedMatch("))
check("client sends attack aim", has("src/client/Controllers/InputController.luau", 'local hasDirection = attack or action == "Roll" or action == "Dash"'))
check("client lock-on obeys the turn budget", has("src/client/Controllers/CameraController.luau", "Strike.turnStep(snapshot.State, snapshot.StateElapsed, snapshot.StateDuration, dt)"))
check("a locked body comes round, it does not snap", has("src/client/Controllers/CameraController.luau", "Strike.turn(current, desired, math.min(step, FACE_RATE * dt))"))
check("arcs drawn from the validated record", has("src/client/Controllers/WeaponTrails.luau", "Strike.decode(record)") and has("src/client/Controllers/WeaponTrails.luau", "Strike.segment(shape, progress, 0)"))
check("client dash is held by a horizontal LinearVelocity, not a per-frame write the humanoid brakes", has("src/client/Controllers/WorldStateController.luau", "made.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane") and has("src/client/Controllers/WorldStateController.luau", "drive.PlaneVelocity = Vector2.new(planar.X, planar.Z)") and has("src/client/Controllers/WorldStateController.luau", "local left = self.DashLength - moved"))
check("project maps StrikeGeometry", has("default.project.json", '"$path": "src/simulation/StrikeGeometry.luau"'))

-- 8b. Real server path: the actual weaponSegment/strikeFrame/resolveContacts from CharacterService
-- with the real LagCompensation. The attacker commits facing -Z, then its (client-owned) root spins
-- 180 degrees. The blade must still sweep the committed side: a body behind stays untouched, a body in
-- front is struck. Before this batch the sweep followed the live root and cut the body behind.
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Tempo = require("../src/simulation/Tempo")
local function between(text: string, from: string, to: string): string
	local a = assert(string.find(text, from, 1, true), from)
	return string.sub(text, a, (assert(string.find(text, to, a, true), to)) - 1)
end
local geo = { Vector3 = roblox.Vector3, CFrame = roblox.CFrame, math = math, table = table, type = type, setmetatable = setmetatable,
	ipairs = ipairs, pairs = pairs, next = next, assert = assert, error = error, tostring = tostring, string = string, os = os }
local Lag = luau.load(src("src/server/LagCompensation.luau"), { debugName = "LagCompensation", environment = geo })()
local service = src(cs)
local chunk = "local Combat, Lag, TICK, FACING_DOT, entities, frameEvents, eventPoints, Strike = ...\n"
	.. "local function alive() return true end\nlocal function hostile() return true end\n"
	.. "local function facingDot() return 1 end\nlocal function awardXp() end\n"
	.. between(service, "local function flatUnit(", "\nlocal function facingDot(") .. "\n"
	.. between(service, "local function weaponSegment(", "\n-------") .. "\n"
	.. between(service, "local function facingAt(", "\n-- Whiffs (batch 09)")
	.. "\nreturn resolveContacts"
local function spun(defenderZ: number): string
	local entities, frameEvents = {}, {}
	local resolve = luau.load(chunk, { debugName = "SpinContacts", environment = geo })(Combat, Lag, Tempo.TickSeconds, 0.15, entities, frameEvents, {}, Strike)
	local a, b = Combat.new(1, "Jian", T), Combat.new(-1, "Jian", T)
	local facing = roblox.CFrame.lookAt(roblox.Vector3.new(0, 3.2, 0), roblox.Vector3.new(0, 3.2, -10))
	local spin = roblox.CFrame.lookAt(roblox.Vector3.new(0, 3.2, 0), roblox.Vector3.new(0, 3.2, 10))
	local bRoot = roblox.CFrame.lookAt(roblox.Vector3.new(0, 3.39, defenderZ), roblox.Vector3.new(0, 3.39, 0))
	local history = Lag.newHistory()
	for i = -30, 0 do Lag.record(history, T + i * Tempo.TickSeconds, bRoot, roblox.Vector3.zero) end
	local ea = { Id = 1, Fighter = a, Root = { CFrame = spin, Position = spin.Position }, Model = { GetAttribute = function() return nil end }, Omni = { YawFor = -1 }, History = Lag.newHistory() }
	local eb = { Id = -1, Fighter = b, Root = { CFrame = bRoot, Position = bRoot.Position }, Model = ea.Model, History = history }
	entities[1], entities[-1] = ea, eb
	assert(Combat.tryAttack(a, "Light", T))
	ea.Omni = { Yaw = Strike.yaw(facing.LookVector.X, facing.LookVector.Z), YawFor = a.MoveStart }
	local t = T
	for _ = 1, 30 do
		t += Tempo.TickSeconds
		Lag.record(history, t, bRoot, roblox.Vector3.zero)
		Combat.step(a, t, Tempo.TickSeconds, frameEvents); Combat.step(b, t, Tempo.TickSeconds, frameEvents)
		if a.State == "Active" then resolve(ea, t) end
	end
	local list = {}
	for _, e in frameEvents do table.insert(list, e.Kind) end
	return table.concat(list, ",")
end
check("a root spun after the commit cannot cut the body behind", not string.find(spun(5), "Hit", 1, true))
check("the committed side is still struck through the spin", string.find(spun(-5), "Hit", 1, true) ~= nil)

-- 8c. Aim out of a dash (Studio item 19b, 8 Dec 2026). A Light has no windup turn, so its line is the one
-- pressed. The clip's whiff: a Light pressed at a foe out of a side dash, the body carried on by the dash, the foe
-- 6.6 studs away at the first active frame and the blade reaching 8.0, and no contact. Reproduced here with the
-- server's own aimStrike, commitStrike and resolveContacts: the foe stands still, the attacker presses at it from 1
-- stud to the side and is carried to 5.2 studs by the first active frame. Settle (StrikeGeometry) turns the line
-- for the attacker's own travel; with it off the swing is the one the clip showed.
local Trajectories = require("../src/shared/StrikeTrajectories")
local settleChunk = "local Combat, Lag, TICK, FACING_DOT, entities, frameEvents, eventPoints, Strike, Weapons, Trajectories = ...\nlocal simTime = " .. T .. "\n" -- the press is at T
	.. "local function alive() return true end\nlocal function hostile() return true end\n"
	.. "local function facingDot() return 1 end\nlocal function awardXp() end\n"
	.. between(service, "local function flatUnit(", "\nlocal function facingDot(") .. "\n"
	.. between(service, "local function weaponSegment(", "\n-------") .. "\n"
	.. between(service, "local function aimStrike(", "\nlocal function attack(") .. "\n"
	.. between(service, "local function commitStrike(", "\n-- Contacts (combat recovery Stage 2") .. "\n"
	.. between(service, "local function facingAt(", "\n-- Whiffs (batch 09)")
	.. "\nreturn aimStrike, commitStrike, resolveContacts"
local V3, CF = roblox.Vector3, roblox.CFrame
-- pressX, activeX: the attacker's sideways offset at the press and at the first active frame (it keeps that speed
-- through the active frames). ahead: how far in front the foe stands. foeDodge: studs the foe slides sideways during
-- the windup. opts: walked (no dash before the press, the body faces the foe), kind (the move pressed, default Light),
-- second ({ x, z } of another hostile body). Returns the frame's events, the gap at the first active frame and the
-- attacker's strike state.
local function carried(pressX: number, activeX: number, ahead: number, settle: boolean, foeDodge: number?, opts: any?): (string, number, any)
	local o = opts or {}
	local entities, frameEvents = {}, {}
	local aimStrike, commit, resolve = luau.load(settleChunk, { debugName = "SettleContacts", environment = geo })(Combat, Lag, Tempo.TickSeconds, 0.15, entities, frameEvents, {}, Strike, Weapons, Trajectories)
	local a, b = Combat.new(1, "Jian", T), Combat.new(-1, "Jian", T)
	local attrs = {}
	local model = { GetAttribute = function(_, n) return attrs[n] end, SetAttribute = function(_, n, v) attrs[n] = v end, GetScale = function() return 1 end }
	local function foeAt(x: number) return CF.lookAt(V3.new(x, 3.39, 0), V3.new(x, 3.39, 10)) end
	local function bodyAt(x: number) -- facing along the dash, or the foe when there was none
		return CF.lookAt(V3.new(x, 3.2, ahead), if o.walked then V3.new(x, 3.2, ahead - 10) else V3.new(x + 10, 3.2, ahead))
	end
	local history = Lag.newHistory()
	for i = -30, 0 do Lag.record(history, T + i * Tempo.TickSeconds, foeAt(0), V3.zero) end
	local ea = { Id = 1, Kind = "Player", Fighter = a, Root = { CFrame = bodyAt(pressX), Position = bodyAt(pressX).Position }, Model = model,
		Omni = { Aim = nil, AimFor = -1, Yaw = nil, YawFor = -1 }, History = Lag.newHistory() }
	local eb = { Id = -1, Kind = "Enemy", Fighter = b, Root = { CFrame = foeAt(0), Position = foeAt(0).Position }, Model = model, History = history }
	entities[1], entities[-1] = ea, eb
	if o.second then
		local at = CF.lookAt(V3.new(o.second[1], 3.39, o.second[2]), V3.new(o.second[1], 3.39, o.second[2] + 10))
		local other = Lag.newHistory()
		for i = -30, 40 do Lag.record(other, T + i * Tempo.TickSeconds, at, V3.zero) end
		entities[-2] = { Id = -2, Kind = "Enemy", Fighter = Combat.new(-2, "Jian", T), Root = { CFrame = at, Position = at.Position }, Model = model, History = other }
	end
	if not o.walked then a.DashPressedAt, a.DashDuration = T - 0.132, 0.22 end -- the press cancels a dash at its cancel point
	assert(Combat.tryAttack(a, o.kind or "Light", T))
	local toFoe = (V3.new(0, 0, 0) - V3.new(pressX, 0, ahead)).Unit
	aimStrike(ea, if o.walked then "Idle" else "Dashing", nil, 0, toFoe.X, toFoe.Z)
	if not settle then ea.Omni.AnchorFor = nil end
	local startup = a.Move.Timing.StartupSeconds
	local t, gap = T, 0 / 0
	for _ = 1, 40 do
		t += Tempo.TickSeconds
		local windup = math.min((t - T) / startup, 1)
		local x = pressX + (activeX - pressX) * (t - T) / startup
		local foe = foeAt((foeDodge or 0) * windup)
		ea.Root = { CFrame = bodyAt(x), Position = bodyAt(x).Position }
		eb.Root = { CFrame = foe, Position = foe.Position }
		Lag.record(history, t, foe, V3.zero)
		Combat.step(a, t, Tempo.TickSeconds, frameEvents); Combat.step(b, t, Tempo.TickSeconds, frameEvents)
		if a.State == "Active" then
			if gap ~= gap then gap = (V3.new(foe.Position.X - x, 0, -ahead)).Magnitude end
			commit(ea)
			resolve(ea, t)
		end
	end
	local list = {}
	for _, e in frameEvents do table.insert(list, e.Kind) end
	return table.concat(list, ","), gap, ea.Omni
end
local function struck(events: string): boolean return string.find(events, "Hit", 1, true) ~= nil end
do
	local jianLight = Combat.selectMove(Combat.new(1, "Jian", T), "Light", T)
	local reach = jianLight.Reach + jianLight.Lunge * 0.35
	check("a Jian light reaches 8.0 studs and has no windup turn", near(reach, 8.0, 0.03) and Strike.windupBudget(jianLight.Timing.StartupSeconds) == 0)
	local still, stillGap = carried(0, 0, 6.6, false)
	check("standing still, a light pressed at a foe 6.6 studs away lands", struck(still) and near(stillGap, 6.6, 0.01))
	local missed, gap = carried(1, 5.2, 4.06, false)
	check("reproduction: carried 4.2 studs sideways in the windup, the pressed line misses a foe 6.6 studs away, inside the reach", not struck(missed) and near(gap, 6.6, 0.05) and gap < reach)
	check("settled, the same swing lands", struck((carried(1, 5.2, 4.06, true))))
	check("settled, a swing from a still body is the swing it was", struck((carried(0, 0, 6.6, true))) and not struck((carried(0, 0, 9.5, true))))
	check("a foe that slid 3 studs off the spot during the windup is not followed (a 24-degree turn would have caught it)", not struck((carried(0, 0, 6.6, true, 3))) and not struck((carried(1, 5.2, 4.06, true, -3))))
	check("the mirrored carry: the pressed line misses and the settled swing lands", not struck((carried(-1, -5.2, 4.06, false))) and struck((carried(-1, -5.2, 4.06, true))))
	-- Only out of a dash. Two fighters walking the same way keep their line: turning onto the spot the foe left would miss.
	local _, _, walking = carried(0, 1.6, 4, true, 1.6, { walked = true })
	check("no dash, no settle: attacker and foe walking 1.6 studs the same way, the light lands", walking.AnchorFor == nil and struck((carried(0, 1.6, 4, true, 1.6, { walked = true }))))
	-- Which foe: the one on the line, not a nearer body outside the cone, and of two in the cone the one nearer the line.
	local _, _, outside = carried(0, 0, 6.6, true, nil, { second = { 2, 3.6 } }) -- 3.6 studs from the attacker, 34 degrees off
	local _, _, inside = carried(0, 0, 6.6, true, nil, { second = { 0.7, 2.6 } }) -- 4 studs away, 10 degrees off
	check("the press notes the foe on its line", outside.Anchor == V3.new(0, 3.39, 0) and inside.Anchor == V3.new(0, 3.39, 0))
	check("a 5-stud carry (48 degrees of turn) still lands", struck((carried(0, 5, 4.5, true))))
	-- Point blank (Studio item 18r, 8 Dec 2026): 0 of 48 lights pressed 2.5 studs from a knot captain touched it. The baked
	-- Jian blade starts 4.2 studs ahead of the root, so the arm behind it is swept as well (StrikeTrajectories.arm).
	local landed = {}
	for _, d in { 1, 2, 2.5, 3, 4, 6.6, 8 } do
		if not struck((carried(0, 0, d, true))) then table.insert(landed, d) end
	end
	check("a standing light lands from 1 stud out to its reach", #landed == 0, table.concat(landed, " "))
	check("the arm strikes ahead only: a foe that stepped 3 studs aside from 2.5 studs is not touched", not struck((carried(0, 0, 2.5, true, 3))))
	check("a heavy lands at point blank too (every baked blade has the arm behind it)", struck((carried(0, 0, 2.5, true, nil, { walked = true, kind = "Heavy" }))) and struck((carried(0, 0, 6, true, nil, { walked = true, kind = "Heavy" }))))
	check("the server sweeps the arm behind a baked blade", has(cs, "hit = Lag.queryHit(armBefore, prevA, armNow, curA, radius, defender.History, rewindTo, TICK)"))
end
-- The rule's numbers (Settings.Tracking): which foe the press is pointed at, and how far the line may turn.
do
	local cone, turn = math.rad(Tracking.SettleCone), math.rad(Tracking.SettleMaxTurn)
	check("settle numbers: a narrow cone picks the foe, the turn is bounded, the carry is one windup of dash", Tracking.SettleCone == 20 and Tracking.SettleMaxTurn == 60 and Tracking.SettleCarry == 6.5 and Tracking.SettleAfterDash == 9 / 60)
	check("only a swing with no windup turn settles", Strike.settles(0.10, 0.132, 0.22) and Strike.settles(Tracking.CommitLeadSeconds, 0.132, 0.22) and not Strike.settles(Tracking.CommitLeadSeconds + DT, 0.132, 0.22))
	check("and only out of a dash: during it, or within 9 frames of its end", Strike.settles(0.10, 0, 0.22) and Strike.settles(0.10, 0.22 + 9 / 60, 0.22)
		and not Strike.settles(0.10, 0.22 + 9 / 60 + DT, 0.22) and not Strike.settles(0.10, math.huge, 0) and not Strike.settles(0.10, T + 1e6, 0))
	local inside = cone * 0.999
	check("pointed at: a body on the line, and one just inside the cone", Strike.pointedAt(0, 0, -6, 8) == 0 and near(Strike.pointedAt(0, -6 * math.sin(inside), -6 * math.cos(inside), 8) or -1, inside, 1e-6))
	check("pointed at: not one outside the cone, behind, or beyond reach plus the carry", Strike.pointedAt(0, -6 * math.sin(cone + 0.02), -6 * math.cos(cone + 0.02), 8) == nil
		and Strike.pointedAt(0, 0, 6, 8) == nil and Strike.pointedAt(0, 0, -(8 + Tracking.SettleCarry + 0.1), 8) == nil and Strike.pointedAt(0, 0, -(8 + Tracking.SettleCarry), 8) == 0)
	check("no travel, no turn: a press 18 degrees off its foe stays 18 degrees off (no aim assist)", Strike.settle(math.rad(18), 0, -6, 0, -6) == math.rad(18))
	-- The point 6 studs ahead, the body carried 3 studs to its right (+X): the point now bears atan(3/6) to the left.
	check("the turn is the angle the body's own travel moved the point through", near(Strike.settle(0, 0, -6, -3, -6), math.atan(3 / 6), 1e-6) and near(Strike.settle(0, 0, -6, 3, -6), -math.atan(3 / 6), 1e-6))
	check("the turn stops at the bound", near(Strike.settle(0, 0, -2, -30, -2), turn, 1e-6) and near(Strike.settle(0.4, 0, -2, 30, -2), 0.4 - turn, 1e-6))
	check("a body standing on the point does not turn the line", Strike.settle(0.7, 0, -6, 0, 0) == 0.7 and Strike.settle(0.7, 0, 0, 0, -6) == 0.7)
	check("the server notes the foe at the press and settles at the first active frame", has(cs, "Strike.pointedAt(aim, to.X - from.X, to.Z - from.Z, reach)")
		and has(cs, "omni.Yaw = Strike.settle(omni.Yaw :: number, point.X - from.X, point.Z - from.Z, point.X - at.X, point.Z - at.Z)"))
end

-- 9. Devices: attack, dodge, jump and lock on every input, and a target-switch path on each.
for _, command in { "Light", "Heavy", "Dash", "Jump", "Guard", "Lock" } do
	local b = Map.get(command)
	check(command .. " on keyboard/mouse, gamepad and touch", b and (#b.Keys + #b.Mouse) > 0 and #b.Pad > 0 and b.Touch ~= nil)
end
local cam = "src/client/Controllers/CameraController.luau"
check("target switch: mouse flick, stick flick, touch swipe", has(cam, "SWITCH_MOUSE") and has(cam, "SWITCH_STICK") and has("src/client/Controllers/InputController.luau", "self.Camera:Look(self.TouchLook)"))

-- 10. Lock and aim follow the body this client draws (RootFollow.drawnPosition, perf-lag 9 Dec): an NPC's root arrives
-- about 25 times a second and the follow draws its body between and ahead of those updates. The function is cut from
-- CameraController and run on stubs; ranges stay on the replicated root.
do
	local luau = require("@lune/luau")
	local source = src(cam)
	local first = assert(string.find(source, "local function drawnPosition(entity: Entity): Vector3", 1, true), "drawnPosition")
	local last = assert(string.find(source, "Controller.drawnPosition = drawnPosition", first, true), "drawnPosition end")
	local function build(follow: any)
		return luau.load("type Entity = any" .. "\n" .. string.sub(source, first, last - 1) .. "\n" .. "return drawnPosition",
			{ debugName = "CameraController.drawnPosition", environment = { RootFollow = follow } })()
	end
	local root, body = { X = 10, Y = 3, Z = 0 }, { X = 11.5, Y = 3, Z = 0 }
	local entity = { Model = "npc", Root = { Position = root } }
	local asked = nil
	local on = build({ drawnPosition = function(model) asked = model; return body end })
	check("follow on: lock and aim use the drawn body", on(entity) == body and asked == "npc")
	check("follow off, out of range or a player (nil): the replicated root", build({ drawnPosition = function() return nil end })(entity) == root)
	check("no RootFollow module (a test scene): the replicated root", build(nil)(entity) == root)
	check("the lock point is on the drawn body", has(cam, "return drawnPosition(entity) + Vector3.new(0, height, 0)"))
	local _, picks = string.gsub(source, "WorldToViewportPoint%(drawnPosition%(", "")
	check("target pick and switch read the drawn body on screen (4 reads)", picks == 4)
	check("lock range and break range stay on the replicated root",
		has(cam, "if (root.Position - origin).Magnitude <= LOCK_RANGE then")
			and has(cam, "or ((target.Root :: BasePart).Position - root.Position).Magnitude > LOCK_BREAK_RANGE) then"))
	local _, aims = string.gsub(src("src/client/Controllers/InputController.luau"), "CameraController%.drawnPosition%(target%) %- root%.Position", "")
	check("attack aim, flank aim and the strike-aim hold read the drawn body (3 reads)", aims == 3)
end

print(string.format("omni combat: %d passed, %d failed (local regression; Studio, hardware and human play separate)", passed, failed))
if failed > 0 then error("omni combat regression failed") end
