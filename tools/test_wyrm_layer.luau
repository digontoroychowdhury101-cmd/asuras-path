--!nonstrict
-- src/client/Controllers/WyrmLayer.luau, Skarn's additive layer under his clips (BossBones applies it).
-- A held turn bends head and neck into it and the tail follows; the tail swings out first; a reversal reaches the head
-- before the tail tip; on the ground no spine or hip bone turns and the chest breathes 1.5 deg at most; the look stays
-- inside 35 deg; a contact window fades everything out; a reset forgets the turn; the bank is off until set.
-- The re-rig bones (fingers, fore claws, tongue): nothing without them; fingers fold with Wing3, claws rest flat on a
-- standing paw and lift with it, the tongue lifts with the jaw, and each frame's Transform is absolute, never accumulated.
-- Run from the project root: python3 tools/lune_compat.py tools/test_wyrm_layer.luau (also in --all)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local CF, V3 = roblox.CFrame, roblox.Vector3
local Layer = luau.load(fs.readFile("src/client/Controllers/WyrmLayer.luau"), { debugName = "WyrmLayer", environment = { CFrame = CF, Vector3 = V3 } })()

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

-- his storm: the trunk joins in. The wing beats as in his flight clips: once in 2.4 s, down in 0.8 of them, its sine 0.6 either way
do
	local BEAT, DOWN = 2.4, 0.8
	local function beat(t)
		t %= BEAT
		return 0.6 * math.cos(math.pi * (if t < DOWN then t / DOWN else 1 + (t - DOWN) / (BEAT - DOWN)))
	end
	local function fly(state, seconds, input)
		local low, high, top, sum, pose = {}, {}, {}, { math.huge, -math.huge }, nil
		for i = 1, math.floor(seconds * 60 + 0.5) do
			local t = i / 60
			input.Wing = beat(t)
			pose = Layer.step(state, 1 / 60, input)
			if t <= seconds - BEAT then continue end -- the last beat
			for name, v in pose do
				low[name] = math.min(low[name] or 0, v[1])
				if v[1] > (high[name] or -math.huge) then high[name], top[name] = v[1], t end
			end
			local net = 0
			for _, name in { "Hips", "Spine1", "Spine2", "Spine3", "Neck1", "Neck2", "Neck3", "Neck4", "Head" } do net += if pose[name] then pose[name][1] else 0 end
			sum[1], sum[2] = math.min(sum[1], net), math.max(sum[2], net)
		end
		local turn = {}
		for name in high do turn[name] = deg(high[name] - low[name]) end
		return turn, top, deg(sum[2] - sum[1]), pose
	end
	local function same(a, b): boolean
		for name, v in a do for k = 1, 3 do if not b[name] or math.abs(v[k] - b[name][k]) > 1e-12 then return false end end end
		for name in b do if not a[name] then return false end end
		return true
	end
	local plain, given, alike = Layer.new(), Layer.new(), true
	for i = 1, 240 do
		local air = i % 120 < 80
		local a = Layer.step(plain, 1 / 60, { YawRate = rad(20) * math.sin(i / 30), Airborne = air, Contact = false, Target = { Yaw = 0.3, Pitch = -0.2 } })
		local b = Layer.step(given, 1 / 60, { YawRate = rad(20) * math.sin(i / 30), Airborne = air, Contact = false, Target = { Yaw = 0.3, Pitch = -0.2 }, Wing = beat(i / 60), Tip = 1 })
		alike = alike and same(a, b)
	end
	check("without his storm nothing of this moves him", alike)
	local before = fly(Layer.new(), 6, { YawRate = 0, Airborne = true, Contact = false })
	local turn, top, head = fly(Layer.new(), 6, { YawRate = 0, Airborne = true, Contact = false, Supple = true })
	local spine, was = turn.Spine1 + turn.Spine2 + turn.Spine3, (before.Spine1 or 0) + before.Spine2 + before.Spine3
	check("on each wing beat the three spine joints turn 20 to 34 degrees in all", spine >= 20 and spine <= 34)
	check("before, it was the breath alone, 8 degrees at most", was <= 8 + 1e-6)
	local wave = true
	local chain = { "Spine3", "Spine2", "Spine1", "Hips", "Tail1", "Tail3", "Tail5" }
	for i = 2, #chain do
		local late = (top[chain[i]] - top[chain[i - 1]]) % BEAT
		wave = wave and late > 0.05 and late < 0.2
	end
	check("the wave runs from his chest to his tail, each joint about 0.1 s after the last", wave)
	check("his head rides over it: it nods less than a third of what the trunk does", head < (spine + turn.Hips) / 3)
	local up = Layer.new()
	run(up, 1, { YawRate = 0, Airborne = true, Contact = false, Supple = true, Wing = 0, Tip = 0 })
	local angle = 0
	local function pull(state, seconds, rate, fps, each) -- his body arrives in steps, 20 a second
		local pose
		for i = 1, math.floor(seconds * fps + 0.5) do
			angle += rad(rate) / fps
			pose = Layer.step(state, 1 / fps, { YawRate = 0, Airborne = true, Contact = false, Supple = true, Wing = 0, Tip = math.floor(angle / (rad(rate) / 20) + 1e-6) * (rad(rate) / 20) })
			if each then each(pose, i / fps) end
		end
		return pose
	end
	local early = pull(up, 0.2, 90, 60)
	local full = pull(up, 1.4, 90, 60)
	check("pulled up, his chest goes first and his tail still lies along the way he came", early.Spine3[1] > rad(1.5) and math.abs(early.Tail9[1]) < rad(0.3) and full.Tail9[1] < rad(-4))
	local most = 0
	for _, v in full do most = math.max(most, deg(math.abs(v[1]))) end
	check("no joint is bent past 16 degrees by it", most <= 16)
	local reached, shaken = {}, 0
	for _, fps in { 30, 60, 240 } do
		local state, before_ = Layer.new(), nil
		angle = 0
		run(state, 1, { YawRate = 0, Airborne = true, Contact = false, Supple = true, Wing = 0, Tip = 0 })
		local low, high = math.huge, -math.huge
		pull(state, 1, 60, fps, function(p, t)
			if t > 0.7 then low, high = math.min(low, p.Spine1[1]), math.max(high, p.Spine1[1]) end
			if before_ and t > 0.7 then shaken = math.max(shaken, deg(math.abs(p.Neck1[1] - before_))) end
			before_ = p.Neck1[1]
		end)
		table.insert(reached, deg(low + high) / 2)
	end
	check("the climb bends him as far at 30, 60 and 240 frames a second", reached[1] > 3.4 and math.abs(reached[1] - reached[3]) < 0.4 and math.abs(reached[2] - reached[3]) < 0.4)
	check("and the server's steps don't shake him: under a degree a frame", shaken < 1)
	local lead, dip = Layer.new(), 0
	angle = 0
	run(lead, 1, { YawRate = 0, Airborne = true, Contact = false, Supple = true, Wing = 0, Tip = 0 })
	local function neck(p) return deg(p.Neck1[1] + p.Neck2[1] + p.Neck3[1] + p.Neck4[1] + p.Head[1] + p.Spine1[1] + p.Spine2[1] + p.Spine3[1] + p.Hips[1]) end
	local held_ = neck(pull(lead, 1, 60, 60))
	for _ = 1, 60 do dip = math.min(dip, neck(Layer.step(lead, 1 / 60, { YawRate = 0, Airborne = true, Contact = false, Supple = true, Wing = 0, Tip = math.floor(angle * 20 / rad(60) + 1e-6) * rad(60) / 20 }))) end
	check("into a climb his head stays ahead of his body, and nods less than 5 degrees after it", held_ > 6 and dip > -5)
	-- he lands, or takes off, at any moment of a beat and of a turn
	local jolt = 0
	for phase = 0, 11 do
		for _, up_ in { true, false } do
			local state, last = Layer.new(), nil
			for i = 1, 300 do
				local air = (i <= 240) == up_
				local p = Layer.step(state, 1 / 60, { YawRate = rad(20), Airborne = air, Contact = false, Supple = true, Wing = beat(i / 60 + phase * BEAT / 12), Tip = 0 })
				if last and i > 235 and i < 260 then
					for name, v in p do for k = 1, 2 do jolt = math.max(jolt, deg(math.abs(v[k] - (if last[name] then last[name][k] else 0)))) end end
					for name, v in last do if not p[name] then jolt = math.max(jolt, deg(math.abs(v[1])), deg(math.abs(v[2]))) end end
				end
				last = p
			end
		end
	end
	check("landing or taking off in the middle of a beat moves no joint more than 3 degrees in a frame", jolt < 3)
	local bones = fs.readFile("src/client/Controllers/BossBones.luau")
	check("only his storm asks for it, with the clip's own wing and his body's own tip", string.find(bones, 's.Actor:GetAttribute("AsuraStorm") == true, nil', 1, true) ~= nil
		and string.find(bones, "l.Bones.L_Wing2.TransformedWorldCFrame.Position - l.Bones.L_Wing1.TransformedWorldCFrame.Position", 1, true) ~= nil
		and string.find(bones, "local tip, yaw = root.CFrame:ToOrientation()", 1, true) ~= nil and string.find(bones, "Supple = supple, Wing = wing, Tip = tip,", 1, true) ~= nil)
	local slow, wild = Layer.new(), 0
	for i = 1, 60 do
		local p = Layer.step(slow, 0.1, { YawRate = 0, Airborne = true, Contact = false, Supple = true, Wing = beat(i / 10), Tip = 0 })
		for _, v in p do wild = math.max(wild, deg(math.abs(v[1]))) end
	end
	check("at 10 frames a second it stays as small", wild <= 12)
	local stands, still = Layer.new(), {}
	local spun, trunk = {}, false
	for i = 1, 600 do
		local p = Layer.step(stands, 1 / 60, { YawRate = 0, Airborne = false, Contact = false, Supple = true, Wing = beat(i / 60), Target = { Yaw = 0.2, Pitch = -0.1 } })
		trunk = trunk or p.Spine1 ~= nil or p.Spine2 ~= nil or p.Hips ~= nil or p.Spine3[2] ~= 0 or deg(math.abs(p.Spine3[1])) > 1.5 + 1e-6
		if i > 120 then
			for name, v in p do
				spun[name] = spun[name] or { v[2], v[2] }
				spun[name][1], spun[name][2] = math.min(spun[name][1], v[2]), math.max(spun[name][2], v[2])
			end
			local net = 0
			for _, name in { "Neck1", "Neck2", "Neck3", "Neck4", "Head" } do net += p[name][2] end
			still[1], still[2] = math.min(still[1] or net, net), math.max(still[2] or net, net)
		end
	end
	check("standing, his paws stay where they are: no spine or hip bone turns", not trunk)
	check("but neck and tail are never still", deg(spun.Neck1[2] - spun.Neck1[1]) > 2 and deg(spun.Tail9[2] - spun.Tail9[1]) > 6)
	check("and his eyes stay on whoever he is on", deg(still[2] - still[1]) < 5)
	local hit = run(stands, 0.8, { YawRate = 0, Airborne = true, Contact = true, Supple = true, Wing = 0.3 })
	local left_ = 0
	for _, v in hit do left_ = math.max(left_, deg(math.abs(v[1])), deg(math.abs(v[2]))) end
	check("as a blow lands he is all the clip's", left_ < 0.2)
end

-- the re-rig bones (stand-in bones: a Transform and a world position)
local function bone(y) return { Transform = CF.identity, WorldPosition = V3.new(0, 99, 0), TransformedWorldCFrame = CF.new(0, y or 0, 0) } end -- WorldPosition is not the one to read
local live = {}
for _, n in { "Head", "Jaw", "L_Wing1", "L_Wing2", "L_Wing3", "R_Wing1", "R_Wing2", "R_Wing3", "L_ForeToes", "R_ForeToes" } do live[n] = bone() end
check("the live rig (none of the 22 bones) gets no re-rig, so no frame work", Layer.rerig(live) == nil)

local G = Layer.RERIG
local function axisOf(n) local a = G[n].Axis; return V3.new(a[1], a[2], a[3]).Unit end
local function turnOf(rig, n) local axis, angle = rig[n].Transform:ToAxisAngle(); return angle * axis:Dot(axisOf(n)) end
local function share(rig, n) return (turnOf(rig, n) - rad(G[n].Lo)) / rad(G[n].Hi - G[n].Lo) end
local rig = {}
for n in live do rig[n] = bone() end
for n, e in G do if not e.Full then rig[n] = bone() end end
local r = Layer.rerig(rig)
check("the re-rig resolves all 22 bones", r ~= nil and #r.Driven == 22)
local STAND = 10
local function drive(seconds, toHit) for _ = 1, math.floor(seconds * 60 + 0.5) do Layer.drive(r, 1 / 60, 0, STAND, toHit) end end
local function setTurn(n, deg_) rig[n].Transform = CF.fromAxisAngle(axisOf(n), rad(deg_)) end

drive(1)
check("spread wings fan the fingers open", share(rig, "L_Finger4") > 0.99 and share(rig, "R_Finger2") > 0.99)
setTurn("L_Wing2", G.L_Wing2.Full); setTurn("L_Wing3", G.L_Wing3.Full)
drive(0.05)
check("a folding wing folds Finger2 first, then 3, then 4", share(rig, "L_Finger2") < share(rig, "L_Finger3") and share(rig, "L_Finger3") < share(rig, "L_Finger4"))
drive(1)
check("a folded wing folds its fingers", share(rig, "L_Finger4") < 0.01 and share(rig, "L_Finger2") < 0.01)
check("and only its own side", share(rig, "R_Finger4") > 0.99)
setTurn("L_Wing2", 0); setTurn("L_Wing3", 0)
drive(1)
check("opening it fans them again", share(rig, "L_Finger4") > 0.99)

drive(1)
local planted = turnOf(rig, "L_ForeDigit2")
rig.L_ForeToes.TransformedWorldCFrame = CF.new(0, STAND * 0.5, 0)
drive(1)
check("a lifted paw lifts its claws, a standing one leaves them flat", planted == 0 and turnOf(rig, "L_ForeDigit2") > rad(15) and share(rig, "R_ForeDigit2") < 0.01)
local function claws(share_) rig.L_ForeToes.TransformedWorldCFrame = CF.new(0, STAND * share_, 0); drive(1); return share(rig, "L_ForeDigit2") end
check("standing (toes at .026 of his stand) they stay flat, walking (.066) and running (.090) they lift", claws(0.026) < 0.01 and claws(0.066) > 0.8 and claws(0.090) > 0.99)
Layer.drive(r, 1, -math.huge, STAND, nil); for _ = 1, 60 do Layer.drive(r, 1 / 60, -math.huge, STAND, nil) end
check("aloft they stay lifted however the body heaves", share(rig, "L_ForeDigit2") > 0.99 and share(rig, "R_ForeDigit2") > 0.99)
rig.L_ForeToes.TransformedWorldCFrame = CF.new(0, 0, 0)
drive(1)
drive(0.3, 0.05)
check("Strike's wind-up spreads the planted claws", share(rig, "R_ForeDigit1") > 0.8)
drive(0.3, -0.1)
check("and its hit closes them", share(rig, "R_ForeDigit1") < 0.01)

drive(1)
local shut = turnOf(rig, "Tongue1")
setTurn("Jaw", G.Jaw.Full)
drive(0.05)
check("the tongue lifts as the jaw opens, Tongue2 lagging Tongue1", share(rig, "Tongue1") > share(rig, "Tongue2") and share(rig, "Tongue2") > 0)
drive(1)
check("and lifts fully with the jaw open", turnOf(rig, "Tongue1") > shut + rad(G.Tongue1.Hi - 1) and share(rig, "Tongue2") > 0.99)

-- his eyes
do
	local function lids() return share(rig, "L_LidUpper"), share(rig, "R_LidUpper"), share(rig, "L_LidLower"), share(rig, "R_LidLower") end
	local shuts, open, together, last, gaps, since = 0, 0, true, false, {}, 0
	for _ = 1, 120 * 60 do
		Layer.drive(r, 1 / 60, 0, STAND)
		since += 1 / 60
		local a, b, c, d = lids()
		if math.abs(a - b) > 1e-3 or math.abs(a - c) > 1e-3 or math.abs(a - d) > 1e-3 then together = false end
		if a < 0.02 then open += 1 end
		local shut_ = a > 0.75
		if shut_ and not last then shuts += 1; table.insert(gaps, since); since = 0 end
		last = shut_
	end
	local least, most = math.huge, 0
	for i = 2, #gaps do least, most = math.min(least, gaps[i]), math.max(most, gaps[i]) end
	check("he blinks every 3 to 7 s, both eyes at once", shuts >= 16 and shuts <= 40 and together and least > 2.9 and most < 7.5)
	check("and his eyes are open nearly all the time", open / (120 * 60) > 0.9)
	r.Blink = -3 -- the minute above may have ended in the middle of a blink
	for _ = 1, 60 do Layer.drive(r, 1 / 60, 0, STAND) end
	r.Blink = -0.01
	local blinked = 0
	for _ = 1, 24 do Layer.drive(r, 1 / 60, 0, STAND, 0.4); blinked = math.max(blinked, (lids())) end
	check("never in the wind-up of a bite", blinked < 0.01)
	r.Blink = -100
	for _ = 1, 30 do Layer.drive(r, 1 / 60, 0, STAND) end
	for _ = 1, 30 do Layer.drive(r, 1 / 60, 0, STAND, nil, true) end
	local half = lids()
	for _ = 1, 90 do Layer.drive(r, 1 / 60, 0, STAND, nil, true) end
	local a, _, c = lids()
	check("as he dies his lids sink slowly and stay shut", half > 0.2 and half < 0.6 and a > 0.99 and c > 0.99)
	for _ = 1, 600 do Layer.drive(r, 1 / 60, 0, STAND, nil, true) end
	check("and he does not blink in death", (lids()) > 0.99)
	r.Blink = -3
	for _ = 1, 60 do Layer.drive(r, 1 / 60, 0, STAND) end
	check("back in a new fight his eyes are open", (lids()) < 0.01)
	local axis = rig.L_LidUpper.Transform
	r.Blink = 0.08; Layer.drive(r, 0.1, 0, STAND)
	local x = rig.L_LidUpper.Transform:ToAxisAngle()
	check("the upper lid shuts about -X, the lower about +X (Boss rigs, 24 Dec)", x.X < -0.99 and rig.L_LidLower.Transform:ToAxisAngle().X > 0.99 and axis ~= nil)
	local asleep = {} -- whatever the clip put there
	rig.L_LidUpper.Transform = asleep
	for _ = 1, 30 do Layer.drive(r, 1 / 60, 0, STAND, nil, nil, true) end
	check("in his arrival the clip owns his lids", rig.L_LidUpper.Transform == asleep)
	Layer.drive(r, 1 / 60, 0, STAND)
	check("and the layer takes them back after it", rig.L_LidUpper.Transform ~= asleep)
	r.Blink = -100
	for _ = 1, 60 do Layer.drive(r, 1 / 60, 0, STAND) end
end

local once, twice = {}, {}
Layer.drive(r, 0, 0, STAND); for n in G do once[n] = rig[n].Transform end
rig.Tongue1.Transform = CF.Angles(1, 2, 3) * CF.new(5, 0, 0) -- last frame's pose must not feed into this one
Layer.drive(r, 0, 0, STAND); for n in G do twice[n] = rig[n].Transform end
local same = true
for n, e in G do if not e.Full and not once[n]:FuzzyEq(twice[n], 1e-6) then same = false end end
check("the same inputs twice give the same Transform (absolute, not accumulated)", same)
local ax, angle = rig.Tongue1.Transform:ToAxisAngle()
check("and rotation only", rig.Tongue1.Transform.Position.Magnitude == 0 and angle <= rad(G.Tongue1.Hi) + 1e-6 and ax:Dot(axisOf("Tongue1")) > 0.999)

-- His head as a whole: what the clip and the bend already turn counts, so it never stands across his body or hangs (film, 24 Dec).
for _, c in {
	{ Name = "a banked glide", Clip = { Yaw = rad(33), Pitch = rad(-16) }, Rate = rad(19), Target = { Yaw = rad(90), Pitch = rad(-15) }, Yaw = 50, Pitch = -15 },
	{ Name = "a level turn", Clip = { Yaw = 0, Pitch = rad(4) }, Rate = rad(19), Target = { Yaw = rad(90), Pitch = rad(-15) }, Yaw = 50, Pitch = -15 },
	{ Name = "straight flight at a target ahead", Clip = { Yaw = 0, Pitch = rad(4) }, Rate = 0, Target = { Yaw = rad(20), Pitch = rad(-10) }, Yaw = 20, Pitch = -10 },
	{ Name = "a banked turn with nobody to look at", Clip = { Yaw = rad(25), Pitch = rad(-3) }, Rate = rad(19), Yaw = 50, Pitch = -3 },
	{ Name = "a target on his other side", Clip = { Yaw = rad(25), Pitch = 0 }, Rate = rad(19), Target = { Yaw = rad(-90), Pitch = 0 }, Yaw = 6, Pitch = 0 },
} do
	local p = run(Layer.new(), 8, { YawRate = c.Rate, Airborne = true, Contact = false, Clip = c.Clip, Target = c.Target })
	local turn, tilt = c.Clip.Yaw, c.Clip.Pitch
	for _, n in { "Hips", "Spine1", "Spine2", "Spine3", "Neck1", "Neck2", "Neck3", "Neck4", "Head" } do
		turn += yaw(p, n)
		if string.sub(n, 1, 5) ~= "Spine" and n ~= "Hips" then tilt += p[n][1] end
	end
	check(c.Name .. ": his head turns " .. c.Yaw .. " deg in all, got " .. math.floor(deg(turn) + 0.5), math.abs(deg(turn) - c.Yaw) < 3)
	check(c.Name .. ": and tilts " .. c.Pitch .. ", got " .. math.floor(deg(tilt) + 0.5), math.abs(deg(tilt) - c.Pitch) < 3)
end

print(string.format("wyrm layer: %d passed, %d failed", passed, failed))
if failed > 0 then process.exit(1) end
