--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ThreatCode = require("../src/shared/ThreatCode")
local World = require("../src/shared/WorldDefinitions")
local Guards = require("../src/shared/GuardRoster")
local Weapons = require("../src/simulation/WeaponSchema")
local Audio = require("../src/shared/PresentationAssets").Audio :: { [string]: string }

local passed, failed = 0, 0
local function check(label: string, ok: any)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. label)
	end
end

local count = 0
for _, weapon in Weapons.Weapons do
	for _, move in weapon.Moves do
		if move.Unblockable then
			count += 1
			check(move.Id .. " has a valid authored answer", ThreatCode.answer(move.Answer) ~= nil)
		end
	end
end
check("both existing perilous weapon arts were visited", count >= 2)

for name in Guards.Archetypes do
	check(name .. " has an authored answer", ThreatCode.answer(Guards.ArchetypeAnswers[name]) ~= nil)
end

for id, mob in World.Mobs do
	if mob.Signature and mob.Signature.Shockwave.Unblockable then
		check(id .. " signature has a valid answer", ThreatCode.answer(mob.Signature.Shockwave.Answer) ~= nil)
	end
end
local toll = assert(World.Mobs.HollowBellWarden.Signature)
local wave = toll.Shockwave
check("Hollow Toll is perilous and tells the player to clear", wave.Unblockable and wave.Answer == "Clear")
-- Baseline values from WorldDefinitions before M1-02.
check("Hollow Toll windup is unchanged", wave.Windup == 1.1)
check("Hollow Toll damage is unchanged", wave.Damage == 26)
check("Hollow Toll posture damage is unchanged", wave.Posture == 40)
check("Hollow Toll radii are unchanged", toll.Range == 12 and wave.Radius == 13)
check("Hollow Toll cooldown bounds are unchanged", toll.IntervalMin == 10 and toll.IntervalMax == 15)

local shapes, sounds = {}, {}
for _, answer in { "Deflect", "Dodge", "Clear" } :: { ThreatCode.Answer } do
	local mark = ThreatCode.Marks[answer]
	local sound = Audio[mark.SoundKey]
	check(answer .. " has a distinct shape", not shapes[mark.Shape])
	check(answer .. " has a distinct catalog sound", sound and sound:match("^rbxassetid://%d+$") and not sounds[sound])
	check(answer .. " fades in and out over at least 0.35 s", mark.FadeIn >= 0.35 and mark.FadeOut >= 0.35)
	shapes[mark.Shape] = true
	if sound then sounds[sound] = true end
end
check("invalid attributes are ignored", ThreatCode.answer(nil) == nil and ThreatCode.answer("Block") == nil
	and ThreatCode.answer(1) == nil)

-- Fixed-length eased ramps (creator rework, 3 Dec): every fade lasts at least 0.35 s, even toward
-- a sub-full strength, and no frame steps faster than the linear 0.35 s rate.
local frameDt = 1 / 60
check("a small change still ramps for the full 0.35 s", ThreatCode.rampSeconds(0.05) == 0.35
	and ThreatCode.rampSeconds(-0.3) == 0.35)
check("a full change stretches so its eased peak rate stays at 1 / 0.35",
	math.abs(ThreatCode.rampSeconds(1) - 0.35 * math.pi / 2) < 1e-12)

local function run(from: number, goal: number): (number, number, number)
	local ramp = ThreatCode.newRamp(from)
	local value, done, elapsed, worst = from, false, 0, 0
	while not done do
		local nextValue
		nextValue, done = ThreatCode.easeTo(ramp, goal, value, frameDt)
		worst = math.max(worst, math.abs(nextValue - value))
		value = nextValue
		elapsed += frameDt
		assert(elapsed < 5, "ramp never finished")
	end
	return elapsed, worst, value
end
for _, case in { { 0, 1 }, { 1, 0 }, { 0, 0.3 }, { 0.3, 0 }, { 0.807, 0.538 }, { 0, 0.02 } } do
	local seconds, worst, final = run(case[1], case[2])
	check(string.format("ramp %.3f -> %.3f lasts at least 0.35 s, lands exactly, and never steps past dt / 0.35",
		case[1], case[2]), seconds >= 0.35 - 1e-9 and final == case[2] and worst <= frameDt / 0.35 + 1e-12,
		string.format("seconds=%.4f worst=%.5f final=%.4f", seconds, worst, final))
end

local half = ThreatCode.newRamp(0)
local midway = ThreatCode.easeTo(half, 1, 0, ThreatCode.rampSeconds(1) / 2)
local atClear = ThreatCode.easeTo(half, 0, midway, 0)
local beforeMinimum, earlyDone = ThreatCode.easeTo(half, 0, atClear, 0.349)
local afterMinimum, lateDone = ThreatCode.easeTo(half, 0, beforeMinimum, 0.002)
check("an interrupted mark fades from half strength for the full minimum ramp",
	math.abs(midway - 0.5) < 1e-9 and atClear == midway and beforeMinimum > 0 and beforeMinimum < atClear
	and not earlyDone and afterMinimum == 0 and lateDone)

local sub = ThreatCode.newRamp(0)
local early = ThreatCode.easeTo(sub, 0.3, 0, 0.3)
local settled, subDone = ThreatCode.easeTo(sub, 0.3, early, 0.05)
check("a mark that settles at 0.3 strength still takes the full 0.35 s",
	early > 0 and early < 0.3 and settled == 0.3 and subDone)

local source = fs.readFile("src/server/Services/AIService.luau"):gsub("\r\n", "\n")
local start = source:match("function AIService%.Start%(%)\n(.-)\nend") or ""
local step = start:match("Characters%.OnStep%((.-)\n\tend%)%)") or ""
local _, syncCalls = step:gsub("syncThreat%s*%(", "")
check("AIService.Start syncs threats once per non-boss agent step", syncCalls == 1 and step:find(table.concat({
	"\n\t\tfor _, agent in agents do",
	"\t\t\tupdate(agent, now)",
	"\t\t\tif not agent.Boss then",
	"\t\t\t\tlocal self = Characters.GetEntity(agent.Id)",
	"\t\t\t\tsyncThreat(agent, self, now)\n",
}, "\n"), 1, true) ~= nil)

local first = assert(string.find(source, "local function meleeAnswer(", 1, true))
local last = assert(string.find(source, "local function publishTelegraph(", first, true))
local syncThreat, meleeAnswer = luau.load(
	"local ThreatCode, GuardRoster = ...\n" .. source:sub(first, last - 1) .. "\nreturn syncThreat, meleeAnswer",
	{ debugName = "AIService.syncThreat" }
)(ThreatCode, Guards)
local attributes: { [string]: string? } = {}
local model = {
	Parent = true,
	SetAttribute = function(_, key: string, value: string?) attributes[key] = value end,
	GetAttribute = function(_, key: string) return attributes[key] end,
}
local agent: any = { Pending = { Answer = "Deflect" } }
local fighter: any = { State = "Idle" }
local entity = { Model = model, Fighter = fighter }
local function answer(): string?
	return attributes[ThreatCode.ATTRIBUTE_NAME]
end
syncThreat(agent, entity, 1)
check("a delayed windup publishes its answer", answer() == "Deflect")
agent.Pending = nil
agent.SubmittedThreat = "Deflect"
syncThreat(agent, entity, 2)
check("submitting the intent keeps the warning through the simulation tick", answer() == "Deflect")
syncThreat(agent, entity, 3)
check("a rejected intent clears the warning", answer() == nil)
fighter.State, fighter.StateEnd, fighter.Move = "Startup", 5, Weapons.Weapons.Guandao.WeaponArt
syncThreat(agent, entity, 4)
check("a perilous startup publishes its move answer", answer() == "Deflect")
syncThreat(agent, entity, 5)
check("impact clears the melee warning", answer() == nil)
syncThreat(agent, entity, 4)
fighter.State = "Hitstun"
syncThreat(agent, entity, 4.1)
check("an interrupted startup clears the melee warning", answer() == nil)
agent.Shockwave = { Wave = wave }
syncThreat(agent, entity, 6)
check("Hollow Toll publishes while its shockwave is pending", answer() == "Clear")
agent.Shockwave = nil
syncThreat(agent, entity, 7)
check("a released or cancelled shockwave clears the warning", answer() == nil)
agent.Shockwave = { Wave = wave }
syncThreat(agent, entity, 8)
fighter.State = "KO"
syncThreat(agent, entity, 9)
check("KO clears the warning even with an outstanding shockwave", answer() == nil)
fighter.State = "Idle"
syncThreat(agent, entity, 10)
syncThreat(agent, nil, 11)
check("loss of the entity clears the previous body's warning", answer() == nil)

-- Finding 2: a queued melee attack still executes after leashing into Return mode; syncThreat keeps
-- the mark until that attack resolves, then clears it.
agent.Shockwave = nil
fighter.State, fighter.Move = "Idle", nil
agent.Mode = "Return"
agent.Pending = { Action = "WeaponArt", At = 15, Answer = "Deflect" }
syncThreat(agent, entity, 12)
local leashPending = answer()
agent.Pending = nil
agent.SubmittedThreat = "Deflect"
syncThreat(agent, entity, 13)
local leashSubmitted = answer()
syncThreat(agent, entity, 14)
local leashCleared = answer()
check("leashed Return mode keeps a pending melee mark only until that attack resolves, then clears",
	agent.Mode == "Return" and leashPending == "Deflect" and leashSubmitted == "Deflect" and leashCleared == nil)

-- Finding 3: AIService meleeAnswer lookup priority (explicit Answer > guard archetype > Deflect; non-Unblockable -> nil).
check("HollowBellWarden archetype supplies Dodge when a perilous melee move has no explicit Answer",
	Guards.archetypeOf("HollowBellWarden") == "Brute"
	and Guards.ArchetypeAnswers.Brute == "Dodge"
	and meleeAnswer({ Unblockable = true, Answer = nil } :: any, "HollowBellWarden") == "Dodge")
check("HollowBellWarden explicit Answer wins over guard archetype default",
	meleeAnswer({ Unblockable = true, Answer = "Deflect" } :: any, "HollowBellWarden") == "Deflect")
check("non-guard World.Mobs foe without explicit Answer falls back to Deflect",
	World.Mobs.CursedSwordsman ~= nil and Guards.archetypeOf("CursedSwordsman") == nil
	and meleeAnswer({ Unblockable = true, Answer = nil } :: any, "CursedSwordsman") == "Deflect")
check("non-Unblockable melee move publishes no threat answer",
	meleeAnswer({ Unblockable = false, Answer = "Dodge" } :: any, "HollowBellWarden") == nil)
agent.Definition = "HollowBellWarden"
fighter.State, fighter.StateEnd, fighter.Move = "Startup", 20, { Unblockable = true, Answer = nil }
syncThreat(agent, entity, 19)
check("syncThreat startup resolves Dodge from guard archetype when move.Answer is nil", answer() == "Dodge")


do -- The engine culls a BillboardGui by the CAMERA's distance, not the player's, and the camera trails the player by its
	-- boom (CameraController BASE_OFFSET, up to MAX_DISTANCE). RANGE still gates the marks by the player's distance, so
	-- the billboard must stay drawn out to RANGE plus that boom, or marks vanish short of RANGE.
	local src = fs.readFile("src/client/Controllers/ThreatMarks.luau")
	local cam = fs.readFile("src/client/Controllers/CameraController.luau")
	local ox, oy = string.match(cam, "local BASE_OFFSET = Vector3%.new%(([%d%.]+), ([%d%.]+), [%d%.]+%)")
	local maxBoom = tonumber(string.match(cam, "local MIN_DISTANCE, MAX_DISTANCE = [%d%.]+, ([%d%.]+)"))
	local boom = if ox and oy and maxBoom then math.sqrt(tonumber(ox) ^ 2 + tonumber(oy) ^ 2 + maxBoom ^ 2) else nil
	local range = tonumber(string.match(src, "local RANGE = ([%d%.]+)"))
	local expr = string.match(src, "gui%.MaxDistance = ([%w_%.]+)")
	local drawn = if expr == "RANGE" then range else tonumber(string.match(src, "local " .. tostring(expr) .. " = ([%d%.]+)"))
	local _, gates = string.gsub(src, "Magnitude <= RANGE", "")
	check("threat marks stay drawn with the camera behind a player at RANGE, and RANGE still gates them",
		boom ~= nil and range ~= nil and drawn ~= nil and drawn >= range + boom and gates >= 2,
		string.format("MaxDistance %s, needs %s; RANGE gates %d", tostring(drawn), tostring(range and boom and range + boom), gates))
end

print(string.format("threat code: %d passed, %d failed", passed, failed))
if failed > 0 then error("threat code regression failed") end
