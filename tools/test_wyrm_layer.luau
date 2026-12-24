--!nonstrict
-- src/client/Controllers/WyrmLayer.luau, Skarn's additive layer under his clips (BossBones applies it).
-- A held turn bends head and neck into it and the tail follows; the tail swings out first; a reversal reaches the head
-- before the tail tip; on the ground no spine or hip bone turns and the chest breathes 1.5 deg at most; the look stays
-- inside 35 deg; a contact window fades everything out; a reset forgets the turn; the bank is off until set.
-- Run from the project root: python3 tools/lune_compat.py tools/test_wyrm_layer.luau (also in --all)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Layer = luau.load(fs.readFile("src/client/Controllers/WyrmLayer.luau"), { debugName = "WyrmLayer" })()

local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local deg, rad = math.deg, math.rad
local function run(s, seconds, input)
	local pose
	for _ = 1, math.floor(seconds * 60 + 0.5) do pose = Layer.step(s, 1 / 60, input) end
	return pose
end
local function yaw(pose, bone) return pose[bone] and pose[bone][2] or 0 end

local left = { YawRate = Layer.AIR_RATE, Airborne = true, Contact = false }
local s = Layer.new()
local early = run(s, 0.15, left)
check("the tail swings out at the start of a turn", yaw(early, "Tail9") < 0)
local held = run(s, 2, left)
check("a held left turn bends the head left, about 12 deg", deg(yaw(held, "Head")) > 10 and deg(yaw(held, "Head")) < 14)
check("and the tail follows it", yaw(held, "Tail9") > rad(10))
check("aloft the spine and hips bend too", yaw(held, "Spine1") > 0 and yaw(held, "Hips") > 0)
check("no bank while BANK is 0", held.Hips[3] == 0)
local slow, most = Layer.new(), 0
for _ = 1, 12 do
	Layer.step(slow, 0.1, left)
	most = math.max(most, slow.Rate)
end
check("at 10 frames a second he bends no further than at 60", most > 0.9 and most < 1.1)

local lap = run(Layer.new(), 6, { YawRate = rad(19), Airborne = true, Contact = false }) -- 60 studs/s round 180 studs
check("his lap bends the head 9 deg and the tail 13 deg or more", deg(yaw(lap, "Head")) > 9 and deg(yaw(lap, "Tail8")) > 13)

local right = { YawRate = -Layer.AIR_RATE, Airborne = true, Contact = false }
local wave = run(s, 0.25, right)
check("a reversal reaches the head before the tail tip", yaw(wave, "Head") < 0 and yaw(wave, "Tail9") > 0)

local g = Layer.new()
local ground = { YawRate = rad(50), Airborne = false, Contact = false }
local worst, keyed = 0, false
for _ = 1, 600 do
	local p = Layer.step(g, 1 / 60, ground)
	worst = math.max(worst, math.abs(p.Spine3 and p.Spine3[1] or 0))
	keyed = keyed or p.Spine1 ~= nil or p.Spine2 ~= nil or p.Hips ~= nil or (p.Spine3 ~= nil and p.Spine3[2] ~= 0)
end
check("on the ground no spine or hip bone turns", not keyed)
check("on the ground the chest breathes 1.5 deg at most", deg(worst) <= 1.5 + 1e-6 and deg(worst) > 1)

local l = Layer.new()
local look = run(l, 1.5, { YawRate = 0, Airborne = false, Contact = false, Target = { Yaw = rad(90), Pitch = rad(-40) } })
local chain, down = 0, 0
for _, b in { "Head", "Neck1", "Neck2", "Neck3", "Neck4" } do chain += look[b][2]; down += look[b][1] end
check("the look turns toward the target and stops at 35 deg", deg(chain) > 33 and deg(chain) <= 35 + 1e-6)
check("and looks down 20 deg at most (plus the breath's 2 deg neck counter)", deg(down) < -17 and deg(down) >= -22 - 1e-6)

local before = run(s, 1, left)
local faded = run(s, 0.6, { YawRate = rad(50), Airborne = true, Contact = true })
local most = 0
for _, v in faded do most = math.max(most, math.abs(v[1]), math.abs(v[2]), math.abs(v[3])) end
check("a contact window fades the layer out", most < math.abs(yaw(before, "Head")) * 0.01)

Layer.reset(s)
local after = Layer.step(s, 1 / 60, { YawRate = 0, Airborne = true, Contact = false })
check("a reset forgets the turn", math.abs(yaw(after, "Tail8")) < rad(0.5) and math.abs(yaw(after, "Head")) < rad(0.5))

Layer.BANK = rad(28)
local b = Layer.new()
local banked = run(b, 2, left)
check("with the bank set, a held left turn rolls the hips left, inside 28 deg", banked.Hips[3] > rad(20) and banked.Hips[3] <= rad(28) + 1e-6)
local grounded = run(b, 2, ground)
check("and never on the ground", grounded.Hips == nil or math.abs(grounded.Hips[3]) < rad(0.5))
Layer.BANK = 0

print(string.format("wyrm layer: %d passed, %d failed", passed, failed))
if failed > 0 then process.exit(1) end
