--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/BossJoints
-- The joints a boss's body has beyond the fifteen R15 limbs (BossJointData): a second bend in back and neck, forearm twist, toes, fingers. No clip keys them, so each frame
-- they are worked out from the limbs. The limbs themselves never change: hits and the polearm stay where the clip has them. Only the drawn hand turns, at its wrist, until the
-- shaft lies in the closed fist. Drawn on this client only.
-- A clip drawn on the new skeleton brings a table of its own (BossClipTurns, made by joint_table.py): what the artist drew on these joints then wins over what is worked out here.
-- Off until it has been filmed in a fight: without the Workspace attribute AsuraBossJoints = true every new joint rides its parent. A body without such joints never comes here.
local Joints = {}
export type Joint = { Name: string, Parent: string, At: Vector3, Open: CFrame?, Closed: CFrame?, Face: number? } -- Face: degrees about his left-right line for a wide open mouth or shut eyes
export type Grip = { Weapon: string, Right: Vector3, Left: Vector3, Line: { Vector3 } }
export type Seat = { At: Vector3, Way: Vector3 }
export type Data = { Limbs: { [string]: Vector3 }, Seats: { [string]: Seat }, Joints: { Joint } }
export type State = { Right: number, Left: number, Jaw: number?, Lids: number? } -- Jaw 0 shut to 1 wide open; Lids 0 as sculpted to 1 shut, below 0 wider
export type Clip = { [string]: { CFrame } } -- a joint's turns from its own rest, evenly spread over the clip
export type Voice = { Clip: Clip?, At: number, Share: number } -- a clip that plays now: how far it is (0 to 1), how much of the pose is its
type Moves = { [string]: CFrame }
Joints.Redrawn = { "UpperTorso", "Head", "RightHand", "LeftHand" } -- limbs whose bones are drawn elsewhere than their R15 parts
local TOE_MOST = math.rad(50)

local function nearest(p: Vector3, line: { Vector3 }): (Vector3, Vector3)
	local best, at, way = math.huge, line[1], Vector3.yAxis
	for i = 1, #line - 1 do
		local a, d = line[i], line[i + 1] - line[i]
		local q = a + d * math.clamp((p - a):Dot(d) / math.max(d:Dot(d), 1e-6), 0, 1)
		if (p - q).Magnitude < best then best, at, way = (p - q).Magnitude, q, d.Unit end
	end
	return at, way
end

local function swing(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	return if axis.Magnitude < 1e-6 then CFrame.identity else CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, a:Dot(b)))
end

-- The joint between two parts that already have their places: it takes the whole bend, so that the part above still sits on it, and shares the twist with it.
function Joints.between(a: CFrame, b: CFrame, at: Vector3, above: Vector3): CFrame
	local up = b.Rotation * (above - at).Unit
	local bend = swing(a.Rotation * (above - at).Unit, up) * a.Rotation
	local axis, angle = (b.Rotation * bend:Inverse()):ToAxisAngle()
	return CFrame.new(b * at) * CFrame.fromAxisAngle(up, axis:Dot(up) * angle / 2) * bend * CFrame.new(-at)
end

-- A clip's table as joint_table.py writes it: three numbers of the turn's quaternion, two letters each, 0 in the middle.
local LETTERS, MIDDLE = 56, 1567
function Joints.decode(text: { [string]: string }): Clip
	local clip: Clip = {}
	for name, row in text do
		local keys = table.create(#row // 6)
		for i = 1, #row, 6 do
			local a, b, c, d, e, f = string.byte(row, i, i + 5)
			local x, y, z = ((a - 35) * LETTERS + b - 35) / MIDDLE - 1, ((c - 35) * LETTERS + d - 35) / MIDDLE - 1, ((e - 35) * LETTERS + f - 35) / MIDDLE - 1
			table.insert(keys, CFrame.new(0, 0, 0, x, y, z, math.sqrt(math.max(1 - x * x - y * y - z * z, 0))))
		end
		clip[name] = keys
	end
	return clip
end

-- What a clip draws on these joints (BossClipTurns/<clip>), read once. Some tables never go to GitHub (LOCAL_ONLY.toml), so one or the whole folder may be missing:
-- that clip then plays by the rules below.
function Joints.turns(shared: any): (name: string) -> Clip?
	local known: { [string]: Clip } = {}
	return function(name)
		if not known[name] then
			local folder = shared:FindFirstChild("BossClipTurns")
			local module = folder and folder:FindFirstChild(name)
			if module then known[name] = Joints.decode((require :: any)(module)) end
		end
		return known[name]
	end
end

-- How much of the pose each playing track has: the highest priority first, what it leaves goes to the next one, as the Animator shares it.
function Joints.voices(tracks: { any }, clipOf: (name: string) -> Clip?): { Voice }
	local by: { [number]: { any } }, order: { number } = {}, {}
	for _, track in tracks do
		if track.WeightCurrent <= 0 or track.Length <= 0 then continue end
		local rank = track.Priority.Value
		if rank >= 1000 then rank = -1 end -- Core is the lowest and counts as 1000
		if not by[rank] then by[rank] = {}; table.insert(order, rank) end
		table.insert(by[rank], track)
	end
	table.sort(order, function(a, b) return a > b end)
	local voices, left = {}, 1
	for _, rank in order do
		local sum = 0
		for _, track in by[rank] do sum += track.WeightCurrent end
		for _, track in by[rank] do
			table.insert(voices, { Clip = clipOf(track.Name), At = math.clamp(track.TimePosition / track.Length, 0, 1), Share = left * track.WeightCurrent / math.max(sum, 1) })
		end
		left *= 1 - math.min(sum, 1)
		if left <= 0 then break end
	end
	return voices
end

local function read(keys: { CFrame }, at: number): CFrame
	local k = at * (#keys - 1)
	local i = math.min(math.floor(k), #keys - 2)
	return if #keys == 1 then keys[1] else keys[i + 1]:Lerp(keys[i + 2], k - i)
end

-- What the clips have drawn on this joint, mixed by their shares; a clip without a table counts with `rule`.
local function said(voices: { Voice }, name: string, rule: CFrame, before: CFrame?): CFrame
	local out, sum = rule, 0
	for _, v in voices do
		local keys = v.Clip and v.Clip[name]
		local turn = if keys then (before or CFrame.identity) * read(keys, v.At) else rule
		sum += v.Share
		out = if sum > v.Share then out:Lerp(turn, v.Share / sum) else turn
	end
	return out
end

local function about(axis: Vector3, a: Vector3, b: Vector3): CFrame -- the turn about `axis` that brings a round to b
	a, b = a - axis * a:Dot(axis), b - axis * b:Dot(axis)
	return if a.Magnitude < 1e-3 or b.Magnitude < 1e-3 then CFrame.identity else CFrame.fromAxisAngle(axis, math.atan2(a:Cross(b):Dot(axis), a:Dot(b)))
end

-- The hand turned about its wrist, which stays, until the shaft lies in the fist. His old clips hold the shaft slantwise and nearer to the wrist than a fist can, so there the
-- answer lies between "the grip touches the wood" and "the knuckles lie along it"; a clip drawn with this hand has both, and nothing turns.
Joints.Along = 0.7
function Joints.seat(hand: CFrame, wrist: Vector3, grip: Seat, line: { Vector3 }): CFrame
	local w = hand * wrist
	local q, knuckles = hand * grip.At - w, hand.Rotation * grip.Way
	local at, way = nearest(q + w, line)
	at -= w
	if knuckles:Dot(way) < 0 then way = -way end
	local reach = swing(q.Unit, at.Unit)
	local touch = about(at.Unit, reach * knuckles, way) * reach
	local lie = swing(knuckles, way)
	local along = about(way, lie * q, at) * lie
	return CFrame.new(w) * touch:Lerp(along, Joints.Along) * CFrame.new(-w) * hand
end

-- 1 = the palm is on the wood, 0 = a hand's breadth away (ClothSim's gripHaft closes his left hand by the same numbers).
function Joints.near(palm: Vector3, line: { Vector3 }, scale: number): number
	return 1 - math.clamp(((palm - nearest(palm, line)).Magnitude / scale - 0.25) / 0.3, 0, 1)
end

-- moves: how far each limb has gone from its rest place, by limb name, in studs at `scale`; the new joints are added to it.
-- floor: the height he stands on. dt: seconds since the last frame. voices: the clips that play now, for those with a table.
function Joints.solve(data: Data, moves: Moves, scale: number, floor: number, grip: Grip?, state: State, dt: number, on: boolean, voices: { Voice }?)
	local clips: { Voice }, ruled, all = voices or {}, 0, 0 -- ruled: the share of the clips without a table
	for _, v in clips do
		all += v.Share
		if not v.Clip then ruled += v.Share end
	end
	ruled = if all > 0 then ruled / all else 1
	local function at(limb: string): Vector3 return data.Limbs[limb] * scale end
	local function joint(name: string): Vector3
		for _, j in data.Joints do if j.Name == name then return j.At * scale end end
		error(name)
	end
	local hips, chest, head = moves.LowerTorso, moves.UpperTorso, moves.Head
	moves.Chest, moves.Skull = chest, head
	if on then
		local waist, neck = at("UpperTorso"), at("Head")
		moves.UpperTorso = said(clips, "UpperTorso", Joints.between(hips, chest, waist, joint("Chest")) * CFrame.new(waist), hips * CFrame.new(waist)) * CFrame.new(-waist)
		moves.Head = said(clips, "Head", Joints.between(chest, head, neck, joint("Skull")) * CFrame.new(neck), chest * CFrame.new(neck)) * CFrame.new(-neck)
	end
	local pole = grip and moves[grip.Weapon]
	if on and grip and pole then
		local line = table.create(#grip.Line)
		for i, p in grip.Line do line[i] = pole * (p * scale) end
		local ease = 1 - 0.75 ^ (dt * 60)
		for side, seat in data.Seats do
			local limb = side .. "Hand"
			local hand, now = moves[limb], (state :: any)[side]
			now += (Joints.near(hand * ((grip :: any)[side] * scale), line, scale) - now) * ease
			;(state :: any)[side] = now
			local held = Joints.seat(hand, at(limb), { At = seat.At * scale, Way = seat.Way }, line)
			local w = hand * at(limb)
			moves[limb] = CFrame.new(w) * hand.Rotation:Lerp(held.Rotation, now * ruled) * CFrame.new(-at(limb))
		end
	end
	for _, j in data.Joints do
		if moves[j.Name] then continue end
		local parent, pivot = moves[j.Parent], j.At * scale
		local turn: CFrame? = if on and ruled < 1 then CFrame.identity else nil
		if not on then
			turn = nil
		elseif j.Open and j.Closed then
			turn = j.Open:Lerp(j.Closed, if string.sub(j.Name, 1, 5) == "Right" then state.Right else state.Left)
		elseif j.Face then
			turn = CFrame.Angles(math.rad(j.Face * math.clamp((if j.Name == "Jaw" then state.Jaw else state.Lids) or 0, -1, 1)), 0, 0)
		elseif string.sub(j.Name, -12) == "ForearmTwist" then
			-- half of the hand's turn about the forearm, none of its bend
			local hand = string.gsub(j.Name, "ForearmTwist", "Hand")
			local axis, angle = (parent.Rotation:Inverse() * moves[hand].Rotation):ToAxisAngle()
			local line = (at(hand) - pivot).Unit
			turn = CFrame.fromAxisAngle(line, math.atan2(math.sin(angle / 2) * axis:Dot(line), math.cos(angle / 2)))
		elseif string.sub(j.Name, -4) == "Toes" then
			-- near the floor the toes lie flat however far the heel is up
			local ahead = ((pivot - at(j.Parent)) * Vector3.new(1, 0, 1)).Unit
			local down = math.asin(math.clamp(-(parent.Rotation * ahead).Y, -1, 1))
			local close = 1 - math.clamp(((parent * pivot).Y - floor) / scale - 0.15, 0, 0.3) / 0.3
			turn = CFrame.fromAxisAngle(ahead:Cross(Vector3.yAxis), math.clamp(down, 0, TOE_MOST) * close)
		end
		if turn and ruled < 1 then turn = said(clips, j.Name, turn) end
		moves[j.Name] = if turn then parent * CFrame.new(pivot) * turn * CFrame.new(-pivot) else parent
	end
end

return Joints
