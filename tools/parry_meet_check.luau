--!nonstrict
-- See tools/qa/parry_meet_check.py. Plays BladeMeet at 60 pictures a second on posed joints; offline maths only, no Studio.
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
local told = {}
local function print(text) table.insert(told, text) end
-- The player's own camera with him locked (CameraController: shoulder, duel, pitch, boom), and how far the meeting lies outside the black shape of hat, head,
-- back and arms as seen from there: studs at the player's depth, under 0 it is hidden. The hat is FighterAppearance's: 1.48 wide at the brim, 0.62 high.
-- `side` -1 is the other shoulder (ToggleShoulder), `wall` 0.5 a wall right behind the player: the boom is cut to that share.
local side, wall = 1, 1
local function lens(apart, scale)
	local duel = math.clamp((12 - apart) / 4, 0, 1)
	local rise = data.ground * (1 - scale) + 2.4 - 1.4
	local pitch = math.min(math.atan2(rise * 0.5, math.max(apart / 2, 6)) - math.rad(10), math.rad(4))
	local boom = math.clamp(8 + math.sqrt(apart * apart + rise * rise) * 0.28 + math.max(rise, 0) * 0.6, 8, 16)
	return V3.new(0, 1.4, 0) + CF.fromEulerAnglesYXZ(pitch, side * duel * math.rad(12), 0):VectorToWorldSpace(V3.new(side * (1.8 + 2.2 * duel), 0, boom) * wall)
end
local kinds = {} -- a view: cases, met, the crossing clear, half of both blades in sight, clear and at 25 degrees or more
local views, slowest, plain, both = {}, 0, 0, 0
local function row(name, c) return name .. " " .. table.concat({ c:GetComponents() }, " ") end
local haft = {}
for n, at in GRIP.Line do haft[n] = V3.new(at.X, at.Y, at.Z) * data.scale end
local function seat(held, palm) return Rigs.seat(held, haft, palm) end
local worst, met, tried, longest = 0, 0, 0, 0
local dips = 9 -- how near the player's own point comes to the floor after the parting
local floor, folded, shoved = {}, {}, 0 -- per blow, over every case: how near his tip comes to the floor, how far the player's wrist folds; the longest shove
local beside, hands = {}, {}
-- What the strict viewer of film 1121 missed, per blow and press, every case a row: pictures with the brim before the crossing; pictures in which the sword lies before him
-- after the parting (while the Deflect clip still runs: after it the game goes back to a lowered sword, this check does not); degrees the sword turns on its way up; pictures of
-- it; studs the hand jumps from there into the lock; studs his tip and his hips go in the throw.
local film = {}
local verdict = { Late = 0, Early = 0, Hidden = 0, Blind = 0, Hand = 0, Clip = 0, Body = 9 } -- for tools/qa/parry_blow.py
local fires = {} -- the meeting and the lens of every case, for the fire's own check (tools/qa/fan_place_check.py)
local SKULL = if data.steel[4] then V3.new(data.steel[4][1], data.steel[4][2], data.steel[4][3]) else V3.new(-0.1, 2.15, -0.25) -- the middle of his head in the rest pose, at scale 1
local function put(j) return j.C0 * j.Motor.Transform * j.C1:Inverse() end
local function loose(h) -- studs from his palms to where they lie on the haft; a hand that lets go in this clip is not asked
	local shaft, trunk, far = put(h.Glaive), put(h.UpperTorso), 0
	for side, palm in { Right = GRIP.Right, Left = GRIP.Left } do
		local hand = trunk * put(h[side .. "UpperArm"]) * put(h[side .. "LowerArm"]) * put(h[side .. "Hand"])
		if side == "Right" or not data.onehand then far = math.max(far, (seat(shaft, hand * (V3.new(palm.X, palm.Y, palm.Z) * data.scale)).Position - shaft.Position).Magnitude) end
	end
	return far
end
local heads = {} -- where his weapon's point is after the throw, in his root's space at scale 1 (his right, up, his front is -Z): the next cut of a string starts there
local one = #data.apart == 1
for _, way in (if data.views then { { 1, 1, "right shoulder" }, { -1, 1, "left shoulder" }, { 1, 0.5, "right, at a wall" }, { -1, 0.5, "left, at a wall" } } else { { 1, 1, "right shoulder" } }) do
side, wall = way[1], way[2]
local kind = { 0, 0, 0, 0, 0 }
kinds[way[3]] = kind
for move, blow in data.blows do
	for _, apart in data.apart do
		for _, press in (if one then { 0.05 } else { 0.02, 0.05, 0.09 }) do
			local h, m = rig(data.his, data.scale), rig(data.mine, 1)
			local s = data.scale
			local foe = { Root = { CFrame = CF.new(0, data.ground * (1 - s), -apart) * CF.Angles(0, math.pi, 0) }, Hips = h.LowerTorso, Waist = h.UpperTorso, Neck = h.Head, Weapon = h.Glaive, Scale = s, Past = {}, RightPalm = V3.new(GRIP.Right.X, GRIP.Right.Y, GRIP.Right.Z) * s, LeftPalm = V3.new(GRIP.Left.X, GRIP.Left.Y, GRIP.Left.Z) * s, Seat = seat,
				Upper = { h.UpperTorso, h.Head, h.RightUpperArm, h.RightLowerArm, h.RightHand, h.LeftUpperArm, h.LeftLowerArm, h.LeftHand },
				Foot = V3.new(data.steel[1][1], data.steel[1][2], data.steel[1][3]) * s, Tip = V3.new(data.steel[2][1], data.steel[2][2], data.steel[2][3]) * s, Haft = V3.new(data.steel[3][1], data.steel[3][2], data.steel[3][3]) * s }
			local own = { Root = { CFrame = CF.new() }, Hips = m.LowerTorso, Waist = m.UpperTorso, Neck = m.Head, Left = { m.LeftUpperArm, m.LeftLowerArm, m.LeftHand }, Shoulder = m.RightUpperArm, Elbow = m.RightLowerArm, Wrist = m.RightHand, Scale = 1 }
			local lowest, fold = 9, 0
			local swing, struck, thrownBack = {}, nil, {} -- which way his weapon points from the middle of his trunk: in the blow, at the contact, after the throw
			local plant, by, before = Foot.new(), V3.zero, V3.zero
			local clash, line, hold, short, was, fastest, turned = nil, {}, 0, 0, nil, 0, nil
			local body, seen, at, across, clear, mineSeen, hisSeen = 9, {}, nil, 90, 9, 1, 1
			local rise, risen, up, jump, brim, lies, crossed, thrown, hipsBack = { Share = 0 }, nil, 0, 0, 0, 0, nil, 0, 0
			local rose = 0
			tried += 1
			for f = -15, 66 do
				local t = f / 60 + 0.004 -- a picture never falls on the contact itself
				set(h, blow.poses, t + 0.25, s); set(m, data.parry, math.max(t + press, 0), 1)
				verdict.Clip = math.max(verdict.Clip, loose(h))
				if not clash then
					Meet.remember(foe, t)
					if t >= -press then
						local clock = os.clock()
						clash = Meet.begin(own, foe, t, 0, lens(apart, s), blow.heavy)
						slowest = math.max(slowest, os.clock() - clock)
						if clash and one then print(move .. string.format(" begins at %.2f %.2f %.2f, grind %.3f, turns %.1f", clash.Point.X, clash.Point.Y, clash.Point.Z, clash.Slack, clash.Side * 10 * (1 - clash.Up))) end
					end
				end
				if not clash and Meet.rise and t >= -press and t < 0 then
					Meet.rise(rise, own, foe, t, -press, 0, lens(apart, s), true, 1 / 60, function(j, v) j.Motor.Transform = v end)
					rose += 1
				end
				do -- the sword on its way up, and before him or not once they have parted; the brim before the place where they crossed
					local eye = lens(apart, s)
					local a, b = Meet.sword(own)
					if not clash and t >= -press then
						local way = (b - a).Unit
						if risen then up += math.deg(math.acos(math.clamp(way:Dot(risen[1]), -1, 1))) end
						risen = { way, a }
					end
				end
				if clash then
					if not clash.Thrown and t >= math.max(clash.Began + clash.Weight.Hold, 0.03) then clash.Thrown = t end
					local live, fell = Meet.draw(clash, own, foe, t, false, function(j, v) j.Motor.Transform = v end, function(by, hips, share) -- as ParryClash does through ActorPose, before the player's arm is worked out
						local clip = h.LowerTorso.Motor.Transform
						h.LowerTorso.Motor.Transform = CF.new(by) * (if hips then clip:Lerp(hips, share) else clip)
					end, function(to)
						by = to
						m.LowerTorso.Motor.Transform = CF.new(to) * m.LowerTorso.Motor.Transform
					end)
					if not live then break end
					verdict.Hand = math.max(verdict.Hand, loose(h))
					fold = math.max(fold, math.deg(math.acos(math.clamp(own.Wrist.Motor.Transform.UpVector.Y, -1, 1))))
					shoved = math.max(shoved, by.Magnitude)
					local a, b = Meet.sword(own)
					local foot, tip, haft = Meet.steel(foe, foe.Weapon.Motor.Transform)
					do
						local eye = lens(apart, s)
						if risen then jump = (a - risen[2]).Magnitude; up += math.deg(math.acos(math.clamp((b - a).Unit:Dot(risen[1]), -1, 1))); risen = nil end
						if not clash.Thrown then crossed = clash.Point end
						local since = t - clash.Began
						if since < 0.4 then
							local neck = own.Root.CFrame * own.Hips.C0 * own.Hips.Motor.Transform * own.Hips.C1:Inverse() * own.Waist.C0 * own.Waist.Motor.Transform * own.Waist.C1:Inverse() * own.Neck.C0 * own.Neck.Motor.Transform * own.Neck.C1:Inverse()
							local n = neck.UpVector
							local centre, ray = neck.Position + n * 0.5, crossed - eye
							local k = (centre - eye):Dot(n) / ray:Dot(n)
							if k > 0 and k < 1 and (eye + ray * k - centre).Magnitude < 1.48 then brim += 1 end
						end
						if clash.Thrown and since < 0.6 then
							local mid = foe.Root.CFrame * foe.Hips.C0.Position
							local near = 99
							for n = 0, 6 do near = math.min(near, (Meet.nearest(eye, eye + (a:Lerp(b, n / 6) - eye) * 3, mid - V3.new(0, 1.5 * s, 0), mid + V3.new(0, 2.7 * s, 0))) / s) end
							if near < 0.9 and t + press < 0.42 then lies += 1 end
							thrown = math.max(thrown, (tip - crossed).Magnitude)
							dips = math.min(dips, b.Y - data.ground)
							for _, after in { 0.1, 0.2, 0.3, 0.4 } do
								if way[3] == "right shoulder" and math.abs(t - clash.Thrown - after) < 1 / 120 then
									local key = string.format("%s, %.1f s after the parting", move, after)
									heads[key] = heads[key] or {}
									table.insert(heads[key], foe.Root.CFrame:PointToObjectSpace(tip) / s)
								end
							end
							hipsBack = math.max(hipsBack, foe.Hips.Motor.Transform.Position.Z)
						end
					end
					local gap = math.min((Meet.nearest(a, b, foot, tip)), (Meet.nearest(a, b, haft, foot)))
					local trunk = foe.Root.CFrame * CF.new(foe.Hips.Motor.Transform.Position)
					if not clash.Thrown then body = math.min(body, (Meet.nearest(a, b, trunk * (V3.new(0, 0, 0) * s), trunk * (V3.new(0, 1.4, 0) * s)))) end
					if not clash.Thrown then
						table.insert(seen, Meet.clear(own, lens(apart, s), clash.Point))
						local ray = (clash.Point - lens(apart, s)).Unit
						local x, y = (tip - foot).Unit, (b - a).Unit
						x, y = x - ray * x:Dot(ray), y - ray * y:Dot(ray)
						if #seen > 1 then across = math.min(across, math.deg(math.acos(math.clamp(math.abs(x:Dot(y)) / (x.Magnitude * y.Magnitude), 0, 1)))) end
						if #seen > 1 then
							local eye, one_, two_ = lens(apart, s), 0, 0
							for n = 0, 9 do
								if Meet.clear(own, eye, a:Lerp(b, n / 9)) > 0 then one_ += 0.1 end
								if Meet.clear(own, eye, foot:Lerp(tip, n / 9)) > 0 then two_ += 0.1 end
							end
							mineSeen, hisSeen = math.min(mineSeen, one_), math.min(hisSeen, two_)
						end
						if not at then -- how far beside his trunk and head the crossing is seen, in studs at scale 1, and how high the sword hand is
							local eye = lens(apart, s)
							table.insert(beside, Meet.nearest(eye, eye + (clash.Point - eye) * 3, trunk.Position, trunk.Position + V3.new(0, 2.7 * s, 0)) / s); table.insert(hands, a.Y)
						end
						at = clash.Point
						clear = math.min(clear, seen[#seen])
						if one then print(string.format("   %.2f %.2f %.2f", at.X, at.Y, at.Z)) end
					end
					if not clash.Thrown then hold = math.max(hold, gap); short = math.max(short, fell) else
						if was then fastest = math.max(fastest, (tip - was).Magnitude * 60) end
						if t - clash.Thrown > 0.1 and not turned then turned = gap end
					end
					was = tip
					if one then table.insert(line, string.format("%.1f", gap)) end
				end
				-- the player's feet after the shove, as ActorPose has the game's footwork take them; the floor is where his clip stands
				local want = data.ankles[math.clamp(math.floor(math.max(t + press, 0) * 120 + 1.5), 1, #data.ankles)]
				local home = if by.Magnitude < before.Magnitude then (by - before) * 60 * V3.new(1, 0, 1) else V3.zero
				if home.Magnitude > 6 then home = home.Unit * 6 end
				if by.Magnitude > before.Magnitude then
					local front = if want[1][3] < want[2][3] then plant.Left else plant.Right
					for _, foot in { plant.Left, plant.Right } do foot.X += (by.X - before.X) * (if foot == front then 0.75 else 1); foot.Z += (by.Z - before.Z) * (if foot == front then 0.75 else 1) end
				end
				before = by
				Foot.update(plant, { LeftX = want[1][1] + by.X, LeftZ = want[1][3] + by.Z, LeftYaw = 0, LeftGround = want[1][2], RightX = want[2][1] + by.X, RightZ = want[2][3] + by.Z, RightYaw = 0, RightGround = want[2][2],
					VX = home.X, VZ = home.Z, Homeward = home ~= V3.zero, Scale = 1, Release = false }, 1 / 60)
				do
					local foot, tip = Meet.steel(foe, foe.Weapon.Motor.Transform)
					if clash and clash.Thrown then lowest = math.min(lowest, tip.Y - data.ground) end
					local arm = (tip - (foe.Root.CFrame * CF.new(foe.Hips.Motor.Transform.Position)).Position).Unit
					if not clash then table.insert(swing, arm) elseif clash.Thrown then table.insert(thrownBack, arm) else struck = struck or arm end
				end
				if data.draw and one then -- every joint of every picture, for a drawing of what the game would show
					local parts = { string.format("%d %s", f, if clash then tostring(math.floor((t - clash.Began) * 60 + 0.5)) else "-"), row("push", CF.new(by)), row("footLeft", CF.new(plant.Left.X, plant.Left.Y, plant.Left.Z)), row("footRight", CF.new(plant.Right.X, plant.Right.Y, plant.Right.Z)) }
					for name, j in h do local v = j.Motor.Transform; table.insert(parts, row("h" .. name, CF.new(v.Position / s) * v.Rotation)) end
					for name, j in m do table.insert(parts, row("m" .. name, j.Motor.Transform)) end
					print("DRAW " .. move .. " " .. table.concat(parts, ";"))
				end
			end
			kind[1] += 1
			if clash then
				kind[2] += 1
				if clear >= 0.35 then kind[3] += 1 end
				if mineSeen >= 0.45 and hisSeen >= 0.45 then kind[4] += 1 elseif data.view then print(string.format("half hidden, %s: %s %.1f studs, press %.2f, sword %.1f, glaive %.1f, q %.2f", way[3], move, apart, press, mineSeen, hisSeen, clash.Q)) end
				if across >= 25 and clear >= 0.35 then kind[5] += 1 end
			end
			if clash then
				local key = string.format("%s, %s, pressed %.2f s before", way[3], move, press)
				film[key] = film[key] or {}
				table.insert(film[key], { brim, lies, up, rose, jump, thrown, hipsBack })
			end
			if clash then floor[move] = math.min(floor[move] or 9, lowest); folded[move] = math.max(folded[move] or 0, fold) end
			if clash then
				verdict.Late, verdict.Early, verdict.Body = math.max(verdict.Late, clash.Began), math.max(verdict.Early, -clash.Began), math.min(verdict.Body, body)
				if clear <= 0 then if way[3] == "right shoulder" then verdict.Hidden += 1 else verdict.Blind += 1 end end -- his own view, and the three others
				local duel = math.clamp((12 - apart) / 4, 0, 1)
				local head = foe.Root.CFrame * put(h.LowerTorso) * put(h.UpperTorso) * put(h.Head) * (SKULL * s) -- the joints carry the rest pose: a point of it, not the root's own place
				local rise = data.ground * (1 - s) + 1
				local look = CF.fromEulerAnglesYXZ(math.min(math.atan2(rise * 0.5, math.max(apart / 2, 6)) - math.rad(10), math.rad(4)), side * duel * math.rad(12), 0).LookVector
				table.insert(fires, string.format("FIRE point %.3f %.3f %.3f, on screen 0 0 lens at %.3f %.3f %.3f looks %.4f %.4f %.4f, head %.3f %.3f %.3f, apart %.3f", at.X, at.Y, at.Z, lens(apart, s).X, lens(apart, s).Y, lens(apart, s).Z, look.X, look.Y, look.Z, head.X, head.Y, head.Z, apart))
			end
			if clash then met += 1; worst = math.max(worst, hold); longest = math.max(longest, short) end
			if clash then
				table.sort(seen)
				table.insert(views, { move, apart, press, clear, clash.Q, at, across })
				if across >= 35 then plain += 1 end
				if across >= 25 and clear >= 0.35 then both += 1 end
			end
			if one or not clash or hold > 0.15 or short > 0.03 or body < 1.6 then
				print(string.format("%-16s %.1f studs, pressed %.2f s before: %s", move, apart, press, if clash then string.format("met %.0f ms before the contact at %.0f%%, apart in the hold %.2f, arm short %.2f, 0.1 s after the throw %.1f, his tip at most %.0f studs/s, sword to the middle of his trunk %.1f", -clash.Began * 1000, clash.Q * 100, hold, short, turned or -1, fastest, body) else "never met"))
				if one and struck then
					local function most(list) local far = 0 for _, arm in list do far = math.max(far, math.deg(math.acos(math.clamp(arm:Dot(struck), -1, 1)))) end return far end
					local back, first = 0, swing[1] -- how much of the throw goes back towards where the blow came from
					for _, arm in thrownBack do back = math.max(back, math.deg(math.acos(math.clamp(first:Dot(struck), -1, 1))) - math.deg(math.acos(math.clamp(first:Dot(arm), -1, 1)))) end
					print(string.format("   his blow turned the weapon %.0f degrees in 0.25 s; the throw turns it %.0f, %.0f of them back the way it came; Far %.3f, Up %.2f, Side %d; his tip at least %.1f studs over the floor", most(swing), most(thrownBack), back, clash.Far, clash.Up, clash.Side, lowest))
				end
				if one then print("   " .. table.concat(line, " ")) end
			end
		end
	end
end
end
for name, k in kinds do print(string.format("%s: %d cases, %d met, crossing clear %d, half of both blades in sight %d, clear and at 25 degrees or more %d", name, table.unpack(k))) end
local open, sum = 0, {}
for _, v in views do
	if v[4] >= 0.35 then open += 1 end
	local key = v[1] .. string.format(" %.1f", v[2])
	sum[key] = (sum[key] or "") .. string.format("  %.2f %.0f deg (q %.2f at %.1f %.1f %.1f)", v[4], v[7], v[5], v[6].X, v[6].Y, v[6].Z)
end
if data.view then
	local keys = {}
	for key in sum do table.insert(keys, key) end
	table.sort(keys)
	for _, key in keys do print(key .. sum[key]) end
end
print(string.format("%d of %d meetings clear of the player's own hat and back by 0.35 studs or more, from the player's camera", open, #views))
print(string.format("%d of %d cross at 35 degrees or more on the screen in every picture of the hold; clear of him and at 25 degrees or more %d", plain, #views, both))
local function over(list, least) local n = 0 for _, v in list do if v >= least then n += 1 end end return n end
print(string.format("beside his trunk by 1.3 studs or more %d, by 0.9 %d; sword hand above the hip %d, at chest height %d, of %d", over(beside, 1.3), over(beside, 0.9), over(hands, 0), over(hands, 0.6), #beside))
for move in floor do print(string.format("%s: his tip never under %.1f studs over the floor, the player's wrist never folds past %.0f degrees", move, floor[move], folded[move])) end
local names = {}
for key in film do table.insert(names, key) end
table.sort(names)
for _, key in names do
	local out = {}
	for n, what in { "brim before the crossing, pictures", "sword before him after the parting, pictures", "way up, degrees", "in pictures", "hand jumps, studs", "his tip thrown", "his hips back" } do
		local sum, low, high = 0, math.huge, -math.huge
		for _, row in film[key] do sum += row[n]; low, high = math.min(low, row[n]), math.max(high, row[n]) end
		table.insert(out, string.format("%s %.1f (%.1f to %.1f)", what, sum / #film[key], low, high))
	end
	print(key .. ": " .. table.concat(out, "; "))
end
names = {}
for key in heads do table.insert(names, key) end
table.sort(names)
for _, key in names do
	local sum, far = V3.zero, 0
	for _, at in heads[key] do sum += at end
	sum /= #heads[key]
	for _, at in heads[key] do far = math.max(far, (at - sum).Magnitude) end
	print(string.format("HEAD %s: right %.2f, up %.2f, front %.2f, at most %.2f from there in %d cases", key, sum.X, sum.Y, -sum.Z, far, #heads[key]))
end
print(string.format("shoved %.2f studs at most; the player's own point never under %.2f studs over the floor", shoved, dips))
print(string.format("the choice took %.1f ms at most in one picture (Lune, not Studio)", slowest * 1000))
print(string.format("%d of %d met; blades at most %.2f studs apart while they hold, arm at most %.2f short", met, tried, worst, longest))
if data.verdict then
	for _, line in fires do print(line) end
	print(string.format("VERDICT tried %d met %d apart %.3f late %.3f early %.3f hidden %d blind %d hand %.3f clip %.3f body %.2f", tried, met, worst, verdict.Late, verdict.Early, verdict.Hidden, verdict.Blind, verdict.Hand, verdict.Clip, verdict.Body))
end
getfenv(0).print(table.concat(told, " ¦ ")) -- the runner shows one line
