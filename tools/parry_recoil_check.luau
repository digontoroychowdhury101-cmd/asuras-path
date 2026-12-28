--!nonstrict
-- See tools/qa/parry_meet_check.py --word. A parry whose meeting was not shown: the server's word comes late and his blade is thrown back from where it is then
-- (BladeMeet.turn). Is there a jerk in the first picture, does he let go of the haft, does he come back into his clip? Offline maths only.
local Roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Meet = Scene.load("src/client/Controllers/BladeMeet.luau", {})
local V3, CF = Roblox.Vector3, Roblox.CFrame
local Rigs = Scene.load("src/shared/BossRigs.luau", {})
local data = require("./_meet_poses")
local GRIP = Rigs.ByTemplate[data.template].Grip
local s = data.scale
local function pose(r) return CF.new(r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12]) end
local function rig(spec, scale)
	local j = {}
	for name, x in spec do j[name] = { Motor = { Transform = CF.new() }, C0 = CF.new(V3.new(x[1][1], x[1][2], x[1][3]) * scale), C1 = CF.new(V3.new(x[2][1], x[2][2], x[2][3]) * scale) } end
	return j
end
local function set(j, poses, at, scale)
	local p = poses[math.clamp(math.floor(at * 120 + 1.5), 1, #poses)]
	for name, joint in j do local c = pose(p[name]); joint.Motor.Transform = CF.new(c.Position * scale) * c.Rotation end
end
local function pt(v) return V3.new(v.X, v.Y, v.Z) * s end
local line = {}
for n, at in GRIP.Line do line[n] = pt(at) end
local function out(j) return j.C0 * j.Motor.Transform * j.C1:Inverse() end
local told, bad, cases = {}, 0, 0
local worst = { Jerk = 0, Grip = 0, Speed = 0, Turn = 999, Back = 0, Floor = 9, Bone = 0 }
for move, blow in data.blows do
	for _, apart in { 5.2, 7.9, 10.2 } do
		for _, word in { 0.06, 0.1, 0.165, 0.25 } do -- the server's word, in seconds after the contact
			cases += 1
			local h, m = rig(data.his, s), rig(data.mine, 1)
			local foe = { Root = { CFrame = CF.new(0, data.ground * (1 - s), -apart) * CF.Angles(0, math.pi, 0) }, Hips = h.LowerTorso, Waist = h.UpperTorso, Neck = h.Head, Weapon = h.Glaive, Scale = s, Past = {},
				RightPalm = pt(GRIP.Right), LeftPalm = pt(GRIP.Left), Seat = function(held, palm) return Rigs.seat(held, line, palm) end,
				Upper = { h.UpperTorso, h.Head, h.RightUpperArm, h.RightLowerArm, h.RightHand, h.LeftUpperArm, h.LeftLowerArm, h.LeftHand },
				Foot = V3.new(data.steel[1][1], data.steel[1][2], data.steel[1][3]) * s, Tip = V3.new(data.steel[2][1], data.steel[2][2], data.steel[2][3]) * s, Haft = V3.new(data.steel[3][1], data.steel[3][2], data.steel[3][3]) * s }
			local own = { Root = { CFrame = CF.new() }, Hips = m.LowerTorso, Waist = m.UpperTorso, Neck = m.Head, Left = { m.LeftUpperArm, m.LeftLowerArm, m.LeftHand }, Shoulder = m.RightUpperArm, Elbow = m.RightLowerArm, Wrist = m.RightHand, Scale = 1 }
			local clash, first, was, before, off, start = nil, nil, nil, nil, 0, nil
			local turn, speed, back, low, bone, clip = 0, 0, 0, 9, 0, 0
			for f = -15, 60 do
				local t = f / 60 + 0.004
				set(h, blow.poses, t + 0.25, s)
				local _, plain = Meet.steel(foe, foe.Weapon.Motor.Transform)
				local shaft = out(foe.Weapon) -- how far off the haft his own clip has the fist: the throw goes back through those poses (Guandao_L2, one picture at 0.2 s: 0.39)
				clip = math.max(clip, (foe.Seat(shaft, out(foe.Waist) * out(h.RightUpperArm) * out(h.RightLowerArm) * out(h.RightHand) * foe.RightPalm).Position - shaft.Position).Magnitude)
				if not clash then Meet.remember(foe, t); if t >= word then clash = Meet.turn(own, foe, t) end end
				local moved = V3.zero
				if clash then
					local mineWas = own.Wrist.Motor.Transform
					local live = Meet.draw(clash, own, foe, t, false, function(j, v) bone = math.max(bone, if j == foe.Weapon then 0 else (v.Position - j.Motor.Transform.Position).Magnitude); j.Motor.Transform = v end,
						function(by, hips, share) local c = h.LowerTorso.Motor.Transform; h.LowerTorso.Motor.Transform = CF.new(by) * (if hips then c:Lerp(hips, share) else c) end, function() end)
					assert(own.Wrist.Motor.Transform == mineWas, "the player's own body was touched")
					local _, tip = Meet.steel(foe, foe.Weapon.Motor.Transform)
					local arm = (tip - (foe.Root.CFrame * out(foe.Hips)).Position).Unit
					if not first then first = (tip - plain).Magnitude; start = arm end
					turn = math.max(turn, math.deg(math.acos(math.clamp(arm:Dot(start), -1, 1))))
					low = math.min(low, tip.Y - data.ground)
					local trunk = out(foe.Waist)
					local fist = trunk * out(h.RightUpperArm) * out(h.RightLowerArm) * out(h.RightHand)
					local shaft = out(foe.Weapon)
					off = math.max(off, (foe.Seat(shaft, fist * foe.RightPalm).Position - shaft.Position).Magnitude)
					if was then speed = math.max(speed, (tip - was).Magnitude * 60) end
					was = tip
					if not live then back = (tip - plain).Magnitude; break end
				else was = plain end
			end
			if not clash or first > 0.03 or turn < 25 or off > math.max(0.35, clip + 0.05) or back > 0.3 then
				bad += 1
				table.insert(told, string.format("%s %.1f studs, word %.0f ms after: %s", move, apart, word * 1000, if clash then string.format("first picture %.2f studs beside his clip, thrown %.0f degrees, fist %.2f off the haft, ends %.2f beside his clip", first, turn, off, back) else "no throw"))
			end
			if clash then
				worst.Jerk, worst.Grip, worst.Speed, worst.Turn = math.max(worst.Jerk, first), math.max(worst.Grip, off), math.max(worst.Speed, speed), math.min(worst.Turn, turn)
				worst.Back, worst.Floor, worst.Bone = math.max(worst.Back, back), math.min(worst.Floor, low), math.max(worst.Bone, bone)
			end
		end
	end
end
table.insert(told, string.format("%d throws, %d bad; at worst: %.3f studs beside his clip in the first picture, thrown only %.0f degrees, fist %.2f studs off the haft, tip %.0f studs a second, back in his clip but for %.2f, tip %.1f over the floor, a limb's joint moved by %.3f",
	cases, bad, worst.Jerk, worst.Turn, worst.Grip, worst.Speed, worst.Back, worst.Floor, worst.Bone))
getfenv(0).print(table.concat(told, " ¦ "))
if bad > 0 then error("parry_recoil_check failed") end
