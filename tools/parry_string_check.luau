--!nonstrict
-- See tools/qa/parry_meet_check.py --string. A heavy blow and the next one of the same string, both parried: is the player's seen body back in its true place
-- before the second contact, do the blades still meet, do his planted feet stand still? Offline maths only, no Studio.
local Roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Meet = Scene.load("src/client/Controllers/BladeMeet.luau", {})
local V3, CF = Roblox.Vector3, Roblox.CFrame
local Foot = require("../src/simulation/FootStep")
local Rigs = Scene.load("src/shared/BossRigs.luau", {})
local data = require("./_meet_poses")
local GRIP = Rigs.ByTemplate[data.template].Grip
for name, value in data.heavy do Meet.HEAVY[name] = if type(value) == "table" then V3.new(value[1], value[2], value[3]) else value end
local function pose(r) return CF.new(r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12]) end
local function rig(spec, scale)
	local j = {}
	for name, s in spec do j[name] = { Motor = { Transform = CF.new() }, C0 = CF.new(V3.new(s[1][1], s[1][2], s[1][3]) * scale), C1 = CF.new(V3.new(s[2][1], s[2][2], s[2][3]) * scale) } end
	return j
end
local function set(j, poses, at, scale)
	local p = poses[math.clamp(math.floor(at * 120 + 1.5), 1, #poses)]
	for name, joint in j do local c = pose(p[name]); joint.Motor.Transform = CF.new(c.Position * scale) * c.Rotation end
end
local side, wall = 1, 1
local function lens(apart, scale)
	local duel = math.clamp((12 - apart) / 4, 0, 1)
	local rise = data.ground * (1 - scale) + 2.4 - 1.4
	local pitch = math.min(math.atan2(rise * 0.5, math.max(apart / 2, 6)) - math.rad(10), math.rad(4))
	local boom = math.clamp(8 + math.sqrt(apart * apart + rise * rise) * 0.28 + math.max(rise, 0) * 0.6, 8, 16)
	return V3.new(0, 1.4, 0) + CF.fromEulerAnglesYXZ(pitch, side * duel * math.rad(12), 0):VectorToWorldSpace(V3.new(side * (1.8 + 2.2 * duel), 0, boom) * wall)
end

local GRIPS = {}
for n, at in GRIP.Line do GRIPS[n] = V3.new(at.X, at.Y, at.Z) * data.scale end
local function pt(v) return V3.new(v.X, v.Y, v.Z) * data.scale end
local s, told = data.scale, {}
local worstOff, worstGap, latest, missed, slid, cases, fastest, tipLow = 0, 0, 9, 0, 0, 0, 0, 9
for second, blow in data.blows do
	if second == "Guandao_Heavy" then continue end
	for _, gap in { 0.60, 0.63, 0.66, 0.77 } do
		for _, lead in { 0.50, 0.45, 0.35 } do -- how long before its contact the second blow is announced
			for _, apart in { 5.8, 7.9, 9.8, 10.9 } do
				local h, m = rig(data.his, s), rig(data.mine, 1)
				local steel = {}
				for n = 1, 3 do steel[n] = V3.new(data.steel[n][1], data.steel[n][2], data.steel[n][3]) * s end
				local foe = { Root = { CFrame = CF.new(0, data.ground * (1 - s), -apart) * CF.Angles(0, math.pi, 0) }, Hips = h.LowerTorso, Waist = h.UpperTorso, Neck = h.Head, Weapon = h.Glaive, Scale = s, Past = {},
					Upper = { h.UpperTorso, h.Head, h.RightUpperArm, h.RightLowerArm, h.RightHand, h.LeftUpperArm, h.LeftLowerArm, h.LeftHand }, Foot = steel[1], Tip = steel[2], Haft = steel[3],
					RightPalm = pt(GRIP.Right), LeftPalm = pt(GRIP.Left), Seat = function(held, palm) return Rigs.seat(held, GRIPS, palm) end }
				local own = { Root = { CFrame = CF.new() }, Hips = m.LowerTorso, Waist = m.UpperTorso, Neck = m.Head, Left = { m.LeftUpperArm, m.LeftLowerArm, m.LeftHand }, Shoulder = m.RightUpperArm, Elbow = m.RightLowerArm, Wrist = m.RightHand, Scale = 1 }
				local first, clash, plant, by, before, pushed = true, nil, Foot.new(), V3.zero, V3.zero, 0
				local off, hold, back, line, met, stoodL, stoodR = 0, 0, nil, {}, false, nil, nil
				for f = -15, math.floor(gap * 60) + 12 do
					local t = f / 60 + 0.004
					-- his heavy clip runs on until the second blow's begins, faded over in 0.1 s
					local into = t - (gap - 0.25)
					set(h, data.blows.Guandao_Heavy.poses, t + 0.25, s)
					if into > 0 then
						local was = {}
						for name, j in h do was[name] = j.Motor.Transform end
						set(h, blow.poses, into, s)
						for name, j in h do j.Motor.Transform = was[name]:Lerp(j.Motor.Transform, math.min(into / 0.1, 1)) end
					end
					local press = if t < gap - 0.05 then 0 else gap
					set(m, data.parry, math.max(t - press + 0.05, 0), 1)
					local contact = if first then 0 else gap
					if clash and clash.Thrown and not clash.Next and t >= gap - lead then clash.Next = gap end
					if first and clash and clash.Next and t >= clash.Next - 0.3 then first, contact = false, gap; table.clear(foe.Past) end
					if not clash or not first and not met then
						if t >= contact - 0.3 then Meet.remember(foe, t) end
						if t >= contact - 0.05 then
							local new = Meet.begin(own, foe, t, contact, lens(apart, s), first)
							if new then
								if not first then met = true end
								clash = new
							end
						end
					end
					pushed = 0
					by = V3.zero
					if clash then
						if not clash.Thrown and t >= math.max(clash.Began + clash.Weight.Hold, contact + 0.03) then clash.Thrown = t end
						Meet.draw(clash, own, foe, t, false, function(j, v) j.Motor.Transform = v end, function(to, hips, share)
							pushed = to.Magnitude
							local clip = h.LowerTorso.Motor.Transform
							h.LowerTorso.Motor.Transform = CF.new(to) * (if hips then clip:Lerp(hips, share) else clip)
						end, function(to)
							by = to
							m.LowerTorso.Motor.Transform = CF.new(to) * m.LowerTorso.Motor.Transform
						end)
						local a, b = Meet.sword(own)
						local foot, tip, wood = Meet.steel(foe, foe.Weapon.Motor.Transform)
						if clash.Thrown then tipLow = math.min(tipLow, tip.Y - data.ground) end
						if met and not clash.Thrown then hold = math.max(hold, math.min((Meet.nearest(a, b, foot, tip)), (Meet.nearest(a, b, wood, foot)))) end
					end
					if t >= gap - 0.15 then off = math.max(off, by.Magnitude) end
					if by.Magnitude > 0.15 then back = t end
					fastest = math.max(fastest, (by - before).Magnitude * 60)
					local want = data.ankles[math.clamp(math.floor(math.max(t - press + 0.05, 0) * 120 + 1.5), 1, #data.ankles)]
					local home = if by.Magnitude < before.Magnitude then (by - before) * 60 * V3.new(1, 0, 1) else V3.zero
					if home.Magnitude > data.pace then home = home.Unit * data.pace end
					if by.Magnitude > before.Magnitude then
						local front = if want[1][3] < want[2][3] then plant.Left else plant.Right
						for _, foot in { plant.Left, plant.Right } do foot.X += (by.X - before.X) * (if foot == front then 0.75 else 1); foot.Z += (by.Z - before.Z) * (if foot == front then 0.75 else 1) end
					end
					local l, r = plant.Left, plant.Right
					local lx, rx = { l.X, l.Z, l.Swinging }, { r.X, r.Z, r.Swinging }
					Foot.update(plant, { LeftX = want[1][1] + by.X, LeftZ = want[1][3] + by.Z, LeftYaw = 0, LeftGround = want[1][2], RightX = want[2][1] + by.X, RightZ = want[2][3] + by.Z, RightYaw = 0, RightGround = want[2][2],
						VX = home.X, VZ = home.Z, Homeward = home ~= V3.zero, Scale = 1, Release = false }, 1 / 60)
					if by.Magnitude < before.Magnitude then -- on the way home a planted foot does not move
						if not lx[3] and not l.Swinging then slid = math.max(slid, math.abs(l.X - lx[1]) + math.abs(l.Z - lx[2])) end
						if not rx[3] and not r.Swinging then slid = math.max(slid, math.abs(r.X - rx[1]) + math.abs(r.Z - rx[2])) end
					end
					before = by
					if data.draw and apart == 9.8 and gap == 0.60 and lead == 0.45 then
						local parts = { string.format("%d %d", f, f), "push " .. table.concat({ CF.new(by):GetComponents() }, " "), "footLeft " .. table.concat({ CF.new(l.X, l.Y, l.Z):GetComponents() }, " "), "footRight " .. table.concat({ CF.new(r.X, r.Y, r.Z):GetComponents() }, " ") }
						for name, j in h do local v = j.Motor.Transform; table.insert(parts, "h" .. name .. " " .. table.concat({ (CF.new(v.Position / s) * v.Rotation):GetComponents() }, " ")) end
						for name, j in m do table.insert(parts, "m" .. name .. " " .. table.concat({ j.Motor.Transform:GetComponents() }, " ")) end
						table.insert(told, "DRAW " .. second .. " " .. table.concat(parts, ";"))
					end
					table.insert(line, string.format("%.1f", by.Magnitude))
				end
				cases += 1
				if not met then missed += 1 end
				worstOff, worstGap = math.max(worstOff, off), math.max(worstGap, hold)
				latest = math.min(latest, gap - (back or 0))
				if apart == 9.8 and lead ~= 0.5 then table.insert(told, string.format("%s %.2f s after the heavy, announced %.2f s before: %s; back within 0.15 studs %.2f s before its contact; apart in the hold %.2f; seen beside true %s", second, gap, lead, if met then "met" else "NOT MET", gap - (back or 0), hold, table.concat(line, " "))) end
			end
		end
	end
end
table.insert(told, string.format("%d of %d second blows met, blades at most %.2f studs apart; from 0.15 s before the second contact the seen body at most %.2f studs beside the true one; within 0.15 studs at least %.2f s before; a planted foot moves at most %.3f studs a picture on the way home; his body at most %.0f studs/s; the tip never under %.1f studs over the floor", cases - missed, cases, worstGap, worstOff, latest, slid, fastest, tipLow))
print(table.concat(told, " ¦ "))
