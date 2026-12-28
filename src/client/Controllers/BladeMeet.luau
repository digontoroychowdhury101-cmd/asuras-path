--!strict
--!native
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/BladeMeet
-- A parry in which the two weapons touch. Without this the player's sword and his glaive are 0.3 to 0.6 studs apart on the contact picture and five studs apart
-- 0.05 s later (tools/qa/parry_gap.py). Here one point is worked out from both blades just before the rule's contact; the arm that parries turns at its own three
-- joints until the sword lies on it; the blades grind for five pictures; then both are thrown, his heavy one wide the way it came, his chest dragged after it.
-- Only a picture, on this client: window, contact and stun are the server's, and nothing is thrown before its verdict. Too far apart to touch: the old look.
-- It knows a weapon as a line of steel in a rig's own frames, not a skeleton, so a new body needs no change here. Drawn first in work/player-feel/pm (six.py).
-- Off until it has been filmed in a fight: the Workspace attribute AsuraBladesMeet = true turns it on.
local Meet = {}

local EARLY = 0.03 -- seconds before the rule's contact at which his blade may be met
local LATE = 0.05 -- after it, a blade nobody met is through
-- What he struck with decides what it does to both. Hold: blade on blade. Back: how far his weapon is thrown back along its own blow, at most, in 1/120 s.
-- Press: where the player's hips are when his weight lies on the lock; Shove: where the throw puts them (studs: down, back; the feet follow, ActorPose).
-- Lean: degrees his trunk lies into the lock; Open: how much further the throw tears it open; Gives: how much further his hips go back; Wide: how far the sword arm is flung, 0 to 1; Fades, Ends: the player's own recovery.
-- The hold is 0.07 to 0.10 s, the fight card's own for a parry in the middle of a string: longer, the sword lay across him and read as cutting through him (film 1121).
export type Weight = { Hold: number, Back: number, Press: Vector3, Shove: Vector3, Lean: number, Open: number, Gives: number, Wide: number, Fades: number, Ends: number }
local LIGHT: Weight = { Hold = 0.08, Back = 16, Press = Vector3.zero, Shove = Vector3.zero, Lean = 0, Open = 1.4, Gives = 1.3, Wide = 0, Fades = 0.24, Ends = 0.42 }
local HEAVY: Weight = { Hold = 0.1, Back = 26, Press = Vector3.new(0, -0.6, 0.3), Shove = Vector3.new(0, -0.55, 0.9), Lean = 18, Open = 1.45, Gives = 1, Wide = 1, Fades = 0.4, Ends = 0.7 }
local LOCKED = 2.5 / 60 -- of that, dead still but for one jolt; then edge scrapes along edge until they part (film 900 slid from the first picture and had no punch)
local WAIT = 0.12 -- the longest they grind on while the server has not spoken; then they part as in the parry the rule foretold
local LET_GO = 0.08 -- the verdict was a hit: his blade goes on through
local ENDS = 0.42 -- from the throw to the last of it; the server's stun is 0.32 s
local FADES = 0.24 -- from the throw until his own clip starts to have him back
local READ = 0.35 -- before his next blow lands he is his own clip's again
local HOME = 0.17 -- and this long before it the player's body stands in its true place again (0.15 is the rule, a picture and a half more)
local REMEMBERED = 0.24 -- seconds of his blow kept, to throw him back along
local CLEAR = 1.3 -- studs from the middle of his trunk at scale 1 that the sword keeps
local SOLE = 3.1924 -- studs from the root down to the floor at scale 1
local ARM = 2.05 -- studs from shoulder to wrist in the drawings

type Joint = { Motor: any, C0: CFrame, C1: CFrame }
export type Foe = { Root: any, Hips: Joint, Waist: Joint, Neck: Joint?, Weapon: Joint, Upper: { Joint }, Foot: Vector3, Tip: Vector3, Haft: Vector3, RightPalm: Vector3, LeftPalm: Vector3, Seat: (CFrame, Vector3) -> CFrame, Scale: number, Past: { { At: number, Pose: { CFrame } } } }
export type Own = { Root: any, Hips: Joint, Waist: Joint, Neck: Joint?, Left: { Joint }?, Shoulder: Joint, Elbow: Joint, Wrist: Joint, Scale: number }
export type Clash = { Began: number, Thrown: number?, Freed: number?, Met: number, Q: number, Slack: number, Far: number, Up: number, Side: number, Lift: number, Low: boolean, Sinks: boolean, From: Vector3, To: Vector3, Point: Vector3, Way: Vector3, Aim: CFrame, Lacks: number, Gives: number, Weight: Weight, Next: number?, Bow: Vector3?, Room: number?, Turns: number?, Acts: number?, Alone: boolean?}
export type Rise = { Share: number, Hand: Vector3?, Way: Vector3? }

local V, CF = Vector3.new, CFrame.new
local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
-- the value at `at` on a way of { at, value } points, easing into each
local function track(keys: { { any } }, at: number): any
	if at <= keys[1][1] then return keys[1][2] end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if at <= b[1] then
			local k = smooth((at - a[1]) / (b[1] - a[1]))
			return if type(a[2]) == "number" then a[2] + (b[2] - a[2]) * k else a[2]:Lerp(b[2], k)
		end
	end
	return keys[#keys][2]
end
local function out(joint: Joint, value: CFrame): CFrame return joint.C0 * value * joint.C1:Inverse() end

-- Where the point `skull` of his head is now, with his head as it bows into the blow.
function Meet.face(foe: Foe, skull: Vector3): Vector3
	local neck = foe.Neck :: Joint
	return foe.Root.CFrame * out(foe.Hips, foe.Hips.Motor.Transform) * out(foe.Waist, foe.Waist.Motor.Transform) * out(neck, neck.Motor.Transform) * skull
end

-- Nearest points of the stretches p-q and a-b: how far apart, the one on p-q, the one on a-b.
function Meet.nearest(p: Vector3, q: Vector3, a: Vector3, b: Vector3): (number, Vector3, Vector3)
	local u, v, w = q - p, b - a, p - a
	local uu, uv, vv, uw, vw = u:Dot(u), u:Dot(v), v:Dot(v), u:Dot(w), v:Dot(w)
	local d = uu * vv - uv * uv
	local s = if d > 1e-9 then math.clamp((uv * vw - vv * uw) / d, 0, 1) else 0
	local t = math.clamp((uv * s + vw) / vv, 0, 1)
	s = math.clamp((uv * t - uw) / uu, 0, 1)
	local x, y = p + u * s, a + v * t
	return (x - y).Magnitude, x, y
end

-- His weapon in the world: where the steel begins, its tip, and the point as far down the haft as an arm may still have to meet it.
function Meet.steel(foe: Foe, weapon: CFrame, hips: CFrame?): (Vector3, Vector3, Vector3)
	local at = foe.Root.CFrame * out(foe.Hips, hips or foe.Hips.Motor.Transform) * out(foe.Weapon, weapon)
	return at * foe.Foot, at * foe.Tip, at * foe.Haft
end
-- A place on it: 0 to 1 along the steel, under 0 down the wood.
local function along(q: number, foot: Vector3, tip: Vector3, haft: Vector3): Vector3
	return if q >= 0 then foot:Lerp(tip, q) else foot:Lerp(haft, -q)
end
local function chest(own: Own): CFrame return own.Root.CFrame * out(own.Hips, own.Hips.Motor.Transform) * out(own.Waist, own.Waist.Motor.Transform) end
function Meet.sword(own: Own): (Vector3, Vector3)
	local hand = chest(own) * out(own.Shoulder, own.Shoulder.Motor.Transform) * out(own.Elbow, own.Elbow.Motor.Transform) * out(own.Wrist, own.Wrist.Motor.Transform)
	return hand * (V(0, -0.158, -0.4) * own.Scale), hand * (V(0, -0.158, -3.8) * own.Scale)
end

-- How far a point lies outside the black shape the player makes for a camera at `lens`: studs at the player's own depth, under 0 it is hidden.
-- Middle, half its width and half its height, from the root: the straw hat's brim and crown (FighterAppearance), head, chest, both arms in the widest armour (IronOath).
local SHAPE = { { V(0, 2.05, 0), 1.48, 0.12 }, { V(0, 2.35, 0), 0.9, 0.18 }, { V(0, 1.55, 0), 0.62, 0.6 }, { V(0, 0.4, 0), 1.05, 0.85 }, { V(1.45, 0.4, 0), 0.6, 0.75 }, { V(-1.45, 0.4, 0), 0.6, 0.75 } }
function Meet.clear(own: Own, lens: Vector3, point: Vector3): number
	local flat = (own.Root.CFrame.Position - lens) * V(1, 0, 1)
	if flat.Magnitude < 1 then return 0 end
	local ahead = flat.Unit
	local right, best = ahead:Cross(Vector3.yAxis), math.huge
	local ray = point - lens
	local deep = ray:Dot(ahead)
	if deep < 0.5 then return -1 end
	for _, part in SHAPE do
		local at = own.Root.CFrame * (part[1] * own.Scale)
		local off = lens + ray * ((at - lens):Dot(ahead) / deep) - at
		local x, y = math.abs(off:Dot(right)) - part[2] * own.Scale, math.abs(off.Y) - part[3] * own.Scale
		best = math.min(best, if x > 0 and y > 0 then math.sqrt(x * x + y * y) else math.max(x, y))
	end
	return best / own.Scale
end

-- Where the sword hand may be, from the shoulder: in front of the chest, the arm neither folded up nor quite straight.
local SHOULDER = V(1, 0.65, -0.2)
local HANDS: { Vector3 } = {}
for _, x in { 0.3, 1, -0.4, -1.1 } do
	for _, y in { -0.7, -0.1, 0.5, -1.3, 1 } do
		for _, z in { -1.2, -0.7 } do
			local hand = V(x, y, z)
			if hand.Magnitude > 0.85 and hand.Magnitude < 1.8 then table.insert(HANDS, hand) end
		end
	end
end
local ACROSS = 55 -- degrees between the two weapons on the screen: nearer to one line nobody sees that they cross
-- How plainly the sword from `grip` crosses a weapon that lies along `his` at `point`, for a camera at `lens`: 0 is plain, 1 is one line or end on.
local function hazy(lens: Vector3, point: Vector3, grip: Vector3, his: Vector3): number
	local ray, a = (point - lens).Unit, (point - grip).Unit
	a -= ray * a:Dot(ray)
	local b = his - ray * his:Dot(ray)
	local long = a.Magnitude
	if long < 0.05 or b.Magnitude < 0.05 then return 1 end
	local angle = math.deg(math.acos(math.clamp(math.abs(a:Dot(b)) / (long * b.Magnitude), 0, 1)))
	return math.max(0, 1 - angle / ACROSS) + math.max(0, 0.5 - long)
end

-- Where on his weapon the sword can meet it and where the hand has to be for that, chosen for the picture: the crossing stands OPEN studs clear of the player's
-- own hat and back, the two weapons cross at a wide angle, and the sword stays off his body. Steel first, the wood only when he stands too close for it;
-- `close`: right before the chest. Gives what the picture lacks (nil: out of reach, or no better than `under`), the place, the hand.
local OPEN = 0.9
local BESIDE = 1.7 -- studs at scale 1 between the crossing and the middle of his trunk and head as the camera sees them: before them it drowns in hair, beard and robe
function Meet.place(own: Own, foe: Foe, trunk: Vector3, foot: Vector3, tip: Vector3, haft: Vector3, lens: Vector3, close: boolean?, under: number): (number?, number, Vector3)
	local frame, scale = own.Root.CFrame, own.Scale
	local best, where, hand = under, 0.42, HANDS[1]
	local top = trunk + V(0, 1.4 * foe.Scale, 0)
	for n, q in { 0.45, 0.35, 0.55, 0.25, 0.65, 0.15, 0.75, -0.2, -0.5, -0.8 } do
		local at = along(q, foot, tip, haft)
		local m = frame:PointToObjectSpace(at) / scale
		local far = (m - SHOULDER).Magnitude
		if far > 5 or far < 1.2 or m.Z > (if close then -0.6 else 0) then continue end
		local open = Meet.clear(own, lens, at)
		local lack = 2 * math.max(0, 0.6 - open) + 0.5 * math.max(0, OPEN - open) + n * 0.01 + 1.5 * math.max(0, far - 4.3)
		lack += 0.4 * math.max(0, BESIDE - Meet.nearest(lens, lens + (at - lens) * 3, trunk, trunk + V(0, 2.7 * foe.Scale, 0)) / foe.Scale)
		if lack >= best then continue end
		local his = (if q >= 0 then tip - foot else foot - haft).Unit
		for _, try in HANDS do
			local reach = m - SHOULDER - try
			local long = reach.Magnitude
			if long > 3.4 or long < 0.7 then continue end
			local grip = frame * ((SHOULDER + try) * scale)
			local all = lack + hazy(lens, at, grip, his) + 0.15 * math.max(0, long - 2.9) + 0.8 * math.max(0, try.Magnitude - 1.3) + 0.35 * math.max(0, -0.3 - try.Y) -- a hand at his hip reads as a knee (film 900)
			all += math.max(0, 0.6 - Meet.nearest(lens, at, grip, frame * (SHOULDER * scale)) / scale) -- his own hand and forearm before the crossing (film 1121)
			if all >= best then continue end
			local free = Meet.nearest(grip, grip + (at - grip).Unit * 3.8 * scale, trunk, top)
			all += math.max(0, CLEAR - free / foe.Scale)
			if all < best then best, where, hand = all, q, try end
		end
		if best < 0.2 then break end
	end
	return if best < under then best else nil, where, hand
end
-- His trunk turned a little more or less into the blow, so that his blade comes through open air and not behind the player's hat: degrees round and over.
-- At the pace of a blow (two studs and more a picture) nobody sees the difference; the smallest that does it is taken.
local AIMS = { { 0, 0 }, { 8, 0 }, { -8, 0 }, { 0, 8 }, { 0, -8 }, { 12, 9 }, { -12, 9 }, { 12, -9 }, { -12, -9 }, { 18, 0 }, { -18, 0 }, { 0, 15 }, { 0, -15 }, { 18, 12 }, { -18, 12 }, { 18, -12 }, { -18, -12 }, { 0, -25 }, { 25, -20 }, { -25, -20 }, { 30, 0 }, { -30, 0 } }

-- His upper body as it was `at` that time, between the two pictures around it.
local function posed(foe: Foe, at: number): { CFrame }
	local past = foe.Past
	for i = #past, 2, -1 do
		local a, b = past[i - 1], past[i]
		if at >= a.At then
			local k = math.clamp((at - a.At) / math.max(b.At - a.At, 1e-4), 0, 1)
			local pose = table.create(#b.Pose)
			for n, value in b.Pose do pose[n] = a.Pose[n]:Lerp(value, k) end
			return pose
		end
	end
	return past[1].Pose
end
function Meet.remember(foe: Foe, now: number)
	local pose = table.create(#foe.Upper + 2)
	for n, joint in foe.Upper do pose[n] = joint.Motor.Transform end
	table.insert(pose, foe.Hips.Motor.Transform)
	table.insert(pose, foe.Weapon.Motor.Transform)
	table.insert(foe.Past, { At = now, Pose = pose })
	while foe.Past[1].At < now - REMEMBERED do table.remove(foe.Past, 1) end
end

-- His weapon's joint with his trunk turned by `aim` about the waist.
local function turned(foe: Foe, pivot: Vector3, aim: CFrame, weapon: CFrame): CFrame
	return foe.Weapon.C0:Inverse() * CF(pivot) * aim * CF(-pivot) * foe.Weapon.C0 * weapon
end
type Write = (joint: Joint, value: CFrame) -> ()
-- The turn, by the least angle, of the stretch `from` onto `to`.
local function between(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	return if axis.Magnitude < 1e-6 then CFrame.identity else CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, from:Dot(to)))
end
-- His other hand stays on the haft too: his shoulder and elbow bring the palm to the nearest place on it,
-- all but `off` studs, which is what his own clip has it off there. A stud beside it, closed, it looked like a fault.
local function clasp(foe: Foe, weapon: CFrame, off: number, write: Write)
	local one, two, three = foe.Upper[6], foe.Upper[7], foe.Upper[8]
	local trunk = out(foe.Waist, foe.Waist.Motor.Transform)
	local up = trunk * out(one, one.Motor.Transform)
	local down = up * out(two, two.Motor.Transform)
	local fist = down * out(three, three.Motor.Transform)
	local s, e, w = (trunk * one.C0).Position, (up * two.C0).Position, (down * three.C0).Position
	local gap = weapon.Position - foe.Seat(weapon, fist * foe.LeftPalm).Position
	local to = w + gap * math.max(1 - off / math.max(gap.Magnitude, 1e-3), 0) - s
	local a, b = (e - s).Magnitude, (w - e).Magnitude
	local d = math.clamp(to.Magnitude, math.abs(a - b) + 0.02, a + b - 0.01)
	to = to.Unit
	local x = (a * a - b * b + d * d) / (2 * d)
	local bow = (e - s) - to * (e - s):Dot(to)
	if bow.Magnitude < 1e-3 then return end
	local e2, w2 = s + to * x + bow.Unit * math.sqrt(math.max(a * a - x * x, 0)), s + to * d
	local up2 = CF(s) * between(e - s, e2 - s) * CF(-s) * up
	local down2 = CF(e2) * between(w - e, w2 - e2) * CF(-e) * down
	write(one, one.C0:Inverse() * trunk:Inverse() * up2 * one.C1)
	write(two, two.C0:Inverse() * up2:Inverse() * down2 * two.C1)
	write(three, three.C0:Inverse() * down2:Inverse() * (fist + (w2 - w)) * three.C1)
end
-- Where his weapon hand is in his hips' frame, from the joints of his trunk and that arm (ParryClash lists them in this order).
local function hand(foe: Foe, waist: CFrame, one: CFrame, two: CFrame, three: CFrame): CFrame
	return out(foe.Waist, waist) * out(foe.Upper[3], one) * out(foe.Upper[4], two) * out(foe.Upper[5], three)
end
-- How a blow that is stopped at `met`, at the place `q` of his weapon, is thrown back: which way, how far, over or under.
local function shaped(own: Own, foe: Foe, met: number, now: number, q: number, hand: Vector3, aim: CFrame, weight: Weight, lacks: number): Clash
	local last = #foe.Upper + 2
	local then_ = posed(foe, met)
	local pivot, held, stood = foe.Waist.C0.Position, then_[last], then_[last - 1]
	local function on(at: number, q_: number): Vector3
		return along(q_, Meet.steel(foe, turned(foe, pivot, aim, posed(foe, at)[last]), stood))
	end
	local foot, tip, haft = Meet.steel(foe, turned(foe, pivot, aim, held), stood)
	local m = along(q, foot, tip, haft)
	local back = on(met - 1 / 60, q) - m
	local way = if back.Magnitude > 1e-3 then back.Unit else own.Root.CFrame.RightVector
	local far, gone = 0, 0.02
	for step = 1, weight.Back do -- back along his own blow for as long as that carries the blade away
		local at = step / 120
		if met - at < foe.Past[1].At then break end
		local along = (on(met - at, q) - m):Dot(way)
		if along <= gone then break end
		far, gone = at, along + 0.02
	end
	local frame, hips = own.Root.CFrame, foe.Root.CFrame * out(foe.Hips, stood)
	local local_, seen = frame:VectorToObjectSpace(way), frame:PointToObjectSpace(m) / own.Scale
	local up = math.abs(local_.Y) / math.max(math.abs(local_.X) + math.abs(local_.Y), 1e-3)
	local grind = 1.6 / 60
	while grind > 1e-3 and (grind > far or (on(met - grind, q) - m).Magnitude > (0.9 - 0.5 * up) * own.Scale) do grind -= 1e-3 end
	local arm = m - (hips * foe.Waist.C0).Position
	local side = if Vector3.yAxis:Cross(arm):Dot(V(way.X, 0, way.Z)) >= 0 then 1 else -1 -- which way round his trunk carries the blade off
	local lift = if foe.Root.CFrame.LookVector:Cross(arm).Y >= 0 then -1 else 1 -- and which way his shoulders tip to raise it
	local d = seen - SHOULDER - hand
	local low = seen.Y <= 0.8 -- the game's own low cuts are met at 0.2 to 0.5 (film 900)
	return { Began = now, Thrown = nil, Freed = nil, Met = met, Q = q, Slack = grind, Far = far, Up = up, Side = side, Lift = lift, Low = low, Sinks = not low and way.Y < -0.2,
		From = hand, To = hand + V(0.08, 0.02, 0.12), Point = m, Way = way, Aim = aim, Lacks = lacks, Weight = weight, Next = nil, Bow = nil, Room = nil, Turns = nil, Acts = nil,
		Gives = math.clamp((3.4 - d.Magnitude) * 2, 0, 1) } -- at arm's length his trunk waits for the throw, or it would draw the point away from the sword
end
-- The meeting, begun with his blade as it was at `met`; nil when the sword cannot reach it there.
function Meet.plan(own: Own, foe: Foe, met: number, now: number, lens: Vector3, close: boolean?, under: number, weight: Weight): Clash?
	if #foe.Past < 2 or met < foe.Past[1].At then return nil end
	local last = #foe.Upper + 2
	local then_ = posed(foe, met)
	local pivot, held, stood = foe.Waist.C0.Position, then_[last], then_[last - 1] -- his hips are held as they were, too (Meet.draw's push)
	local best, q, hand, aim = under, 0, HANDS[1], CFrame.identity
	local trunk = (foe.Root.CFrame * out(foe.Hips, stood)).Position
	for _, turn in AIMS do
		local try = CFrame.Angles(math.rad(turn[2]), math.rad(turn[1]), 0)
		local costs = 0.006 * (math.abs(turn[1]) + math.abs(turn[2]))
		if costs >= best then continue end
		local a, b, c = Meet.steel(foe, turned(foe, pivot, try, held), stood)
		local lack, where, from = Meet.place(own, foe, trunk, a, b, c, lens, close, best - costs)
		if lack then best, q, hand, aim = lack + costs, where, from, try end
		if best < 0.2 then break end
	end
	if best >= under then return nil end
	return shaped(own, foe, met, now, q, hand, aim, weight, best)
end
-- His half alone, from where he is now: the server has called a parry whose meeting was not shown (ParryClash's `sure`). By now his blade is 0.08 to 0.17 s past
-- the player, so nothing goes back to a meeting place: he is thrown back along his blow out of this very pose, and the player's own clip answers.
function Meet.turn(own: Own, foe: Foe, now: number): Clash?
	if #foe.Past < 2 then return nil end
	local clash = shaped(own, foe, now, now, 0.6, HANDS[1], CFrame.identity, LIGHT, 0)
	clash.Thrown, clash.Slack, clash.Gives, clash.Alone = now, 0, 0, true
	return clash
end

-- Whether they meet in this picture: at the latest place his blade has passed since EARLY before the rule's contact that the sword reaches. A picture or two late
-- (the button may go down until the contact, and a picture comes when it comes) it goes back to that place, which reads as the blow being stopped. Once the contact is past, the least bad place will do.
function Meet.begin(own: Own, foe: Foe, now: number, contact: number, lens: Vector3, heavy: boolean?): Clash?
	if now < contact - EARLY or now > contact + LATE then return nil end
	local best: Clash? = nil
	for pass = 1, if now < contact then 1 else 2 do -- last of all the wood in front of his hands, close before the player's chest
		for step = 0, if now < contact then 0 else math.floor((now - contact + EARLY) * 60) do
			local clash = Meet.plan(own, foe, now - step / 60, now, lens, pass == 2, if best then best.Lacks else math.huge, if heavy then HEAVY else LIGHT)
			if clash and clash.Lacks <= 0.3 then return clash end
			if clash then best = clash end
		end
		if best then break end
	end
	return if now < contact then nil else best
end

-- How far his trunk is turned `g` pictures after the throw (back, round, over: degrees), and how far his hips give way (studs, in his own space).
local function given(clash: Clash, g: number): (Vector3, Vector3)
	local up, low, y = clash.Up, clash.Low, clash.Side * math.max(1 - 0.07 * clash.Far * 60, 0.2)
	local z, w = clash.Lift, clash.Side
	local sinks = clash.Sinks -- a cut that rose is beaten back down, to the floor beside him, and springs a little; raised like the others it only slid aside, level
	local tips: { number } = if sinks then { -13, -16, -8, -2 } elseif low then { 28, 36, 29, 9 } else { 4, 6, 4, 0 }
	local round = if low then 0.7 else 1 -- further, and his own shoulder hides his face (film 900)
	return track({ { 0, V(5 - 3 * up, w * 10 * (1 - up), 0) }, { 6, V(18 + 12 * up, y * (50 - 26 * up) * round, z * tips[1]) }, { 13, V(20 + 14 * up, y * (64 - 34 * up) * round, z * tips[2]) },
		{ 20, V(14 + 10 * up, y * (60 - 30 * up) * round, z * tips[3]) }, { 29, V(3, y * (36 - 16 * up) * round, z * tips[4]) } }, g),
		track({ { 0, Vector3.zero }, { 5, V(0, -0.1, 0.35) }, { 12, V(0, -0.3, 0.8) }, { 18, V(0, -0.34, 0.85) }, { 25, Vector3.zero } }, g)
end

-- A rotation that takes the direction `from` with `side` beside it to the direction `to` with `beside`.
local function basis(along: Vector3, side: Vector3): CFrame
	local x = (side - along * side:Dot(along)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, -along, x:Cross(-along))
end
-- The three joints of the arm that put the sword's grip at `grip` with its blade along `way`; the last number is how far the arm falls short of it.
function Meet.arm(own: Own, body: CFrame, grip: Vector3, way: Vector3, pole: Vector3): (CFrame, CFrame, CFrame, number)
	local top = body * own.Shoulder.C0
	local s = top.Position
	local upper, lower = own.Elbow.C0.Position - own.Shoulder.C1.Position, own.Wrist.C0.Position - own.Elbow.C1.Position
	local a, b = upper.Magnitude, lower.Magnitude
	local held, wrist = V(0, -0.158, 0) * own.Scale, own.Wrist.C1.Position
	local forearm = (grip - s).Unit
	local hand, e, w, short = CFrame.identity, s, grip, 0
	for step = 1, 8 do
		local x = way:Cross(-forearm) -- the hand goes on from the forearm, as far as the blade lets it
		if x.Magnitude < 0.05 then x = way:Cross(Vector3.yAxis) end
		x = x.Unit
		hand = CFrame.fromMatrix(Vector3.zero, x, x:Cross(way).Unit * 1, -way)
		hand += grip - hand * held
		w = hand * wrist
		local to = w - s
		local d = math.clamp(to.Magnitude, math.abs(a - b) + 0.02, a + b - 0.01)
		short = math.abs(to.Magnitude - d)
		to = to.Unit
		w = s + to * d
		local x1 = (a * a - b * b + d * d) / (2 * d)
		local bow = pole - to * pole:Dot(to)
		e = s + to * x1 + bow.Unit * math.sqrt(math.max(a * a - x1 * x1, 0))
		forearm = if step < 8 then (forearm + (w - e).Unit).Unit else (w - e).Unit -- half way each time: with the blade nearly along the forearm the whole way flipped the hand to and fro
	end
	hand += w - hand * wrist
	local first = (e - s).Unit
	local hinge = first:Cross(forearm)
	hinge = if hinge.Magnitude > 1e-3 then hinge.Unit else body.RightVector
	local up = basis(first, hinge) * basis(upper.Unit, Vector3.xAxis):Inverse()
	up += s - up * own.Shoulder.C1.Position
	local down = basis(forearm, hinge) * basis(lower.Unit, Vector3.xAxis):Inverse()
	down += e - down * own.Elbow.C1.Position
	-- The hand's turn about the forearm: the forearm takes the most of it, as a real one does. On the wrist alone it was 110 to 180 degrees.
	local _, _, _, xx, _, xz, _, yy, _, zx, _, zz = down:ToObjectSpace(hand):GetComponents()
	local twist = 2 * math.atan2(xz - zx, 1 + xx + yy + zz)
	twist = (twist + math.rad(290)) % (2 * math.pi) - math.rad(290) -- they all lie between -230 and -20: cut open far from there, or the arm would snap round
	down *= CF(own.Elbow.C1.Position) * CFrame.fromAxisAngle(-lower.Unit, twist * 0.6) * CF(-own.Elbow.C1.Position)
	return top:Inverse() * up * own.Shoulder.C1, (up * own.Elbow.C0):Inverse() * down * own.Elbow.C1, (down * own.Wrist.C0):Inverse() * hand * own.Wrist.C1, short
end

-- Which way the elbow may point, from the shoulder in his own space. The first that keeps the wrist from folding is taken, and kept while the blades hold.
local BOWS = { V(1, -0.35, 0.3), V(0.6, -1, 0.2), V(0.1, -1, 0.5), V(1, 0.5, 0.4), V(-0.4, -1, -0.1) }
local FOLDS = 65 -- degrees between hand and forearm that a wrist still does

-- Where the sword goes when they part: hand from the shoulder and blade, in the player's space. Low and out to his sword side. The camera looks past that shoulder
-- at him, so anything held at chest height there stands before him; this passes under him by 1.5 studs or more from either shoulder, at every distance and at a wall.
local AWAY, AWAY_POINTS = V(0.5, -1.7, 0.4), V(0.93, -0.3, -0.1).Unit

-- Before they meet: the sword comes up from the player's right side to where his blade is going to be. It starts with the press and is there at the contact, so a
-- late press has a shorter way and nothing waits for it. Only the arm, only a guess of one or two pictures: Meet.begin finds the true place. `wanted` false: it goes back into the clip.
local RAISED = 0.03 -- seconds in which the clip's arm is taken over
local LOWERED = 0.08
local COCKED = { V(0.75, -0.8, -0.35), V(0.72, -0.5, -0.48).Unit }
function Meet.rise(rise: Rise, own: Own, foe: Foe?, now: number, pressed: number, contact: number, lens: Vector3, wanted: boolean, dt: number, write: Write): boolean
	local frame = own.Root.CFrame
	if wanted and foe and #foe.Past >= 2 then
		local last = #foe.Upper + 2
		local a, b = foe.Past[#foe.Past - 1], foe.Past[#foe.Past]
		local root, pivot = foe.Root.CFrame, (foe.Root.CFrame * out(foe.Hips, b.Pose[last - 1])).Position
		local before, at = root * out(foe.Hips, a.Pose[last - 1]) * out(foe.Weapon, a.Pose[last]), root * out(foe.Hips, b.Pose[last - 1]) * out(foe.Weapon, b.Pose[last])
		local axis, angle = (at.Rotation * before.Rotation:Inverse()):ToAxisAngle()
		local turn = CFrame.fromAxisAngle(axis, angle * math.clamp((contact - b.At) / math.max(b.At - a.At, 1e-3), 0, 8)) -- on as it turns now
		local function there(p: Vector3): Vector3 return pivot + turn * (at * p - pivot) end
		local foot, tip, haft = there(foe.Foot), there(foe.Tip), there(foe.Haft)
		local lack, q, hand = Meet.place(own, foe, pivot, foot, tip, haft, lens, false, math.huge)
		local k = math.clamp((now - pressed) / math.max(contact - EARLY - pressed, 1e-3), 0, 1) ^ 1.5 -- there when the blades may first meet, or the rest of the way is a jump
		local reach = COCKED[1]:Lerp(hand, k)
		local to = frame:PointToObjectSpace(along(q, foot, tip, haft)) / own.Scale - SHOULDER - reach
		if lack and to.Magnitude > 0.5 then rise.Hand, rise.Way = reach, COCKED[2]:Lerp(to.Unit, k).Unit end
		rise.Share = math.min(1, rise.Share + dt / RAISED)
	else
		rise.Share = math.max(0, rise.Share - dt / LOWERED)
	end
	local hand, way = rise.Hand, rise.Way
	if rise.Share <= 0 or not hand or not way then return false end
	local body = chest(own)
	local reach = ((own.Elbow.C0.Position - own.Shoulder.C1.Position).Magnitude + (own.Wrist.C0.Position - own.Elbow.C1.Position).Magnitude) / ARM
	local one, two, three = Meet.arm(own, body, (body * own.Shoulder.C0).Position + frame.Rotation * hand * reach, frame.Rotation * way, frame.Rotation * BOWS[1])
	for joint, value in { [own.Shoulder] = one, [own.Elbow] = two, [own.Wrist] = three } do write(joint, joint.Motor.Transform:Lerp(value, smooth(rise.Share))) end
	return true
end

-- One picture of the meeting. False once it is over. `push` moves his hips in his own space and holds them as they were in the blow, by so much of the way:
-- his clip goes on under this until the server speaks. His feet stay planted and answer with steps (ActorPose.push). It has to move the hips before it
-- returns: the player's arm goes to where his glaive then is.
function Meet.draw(clash: Clash, own: Own, foe: Foe, now: number, busy: boolean, write: Write, push: (Vector3, CFrame?, number?) -> (), shove: (Vector3) -> ()): (boolean, number)
	local since = now - clash.Began
	local g = if clash.Thrown then (now - clash.Thrown) * 60 else 0
	local weight = clash.Weight
	local his = if clash.Freed then 1 - (now - clash.Freed) / LET_GO elseif clash.Thrown then 1 - smooth((now - clash.Thrown - FADES) / (ENDS - FADES)) else 1
	if clash.Next then his = math.min(his, math.clamp((clash.Next - READ - now) / 0.1, 0, 1)) end -- his next blow is announced: his own clip has him back in time to be read
	local mine = if clash.Alone then 0 elseif clash.Freed then his elseif clash.Thrown then 1 - smooth((g / 60 - weight.Fades) / (weight.Ends - weight.Fades)) else 1
	-- where the player is seen is not where the server has him: before the next blow lands the shove is over, sooner and shorter when it is close
	local stays, peak = if clash.Alone then 0 elseif clash.Freed then his else 1, 9
	if busy and not clash.Acts then clash.Acts = now end
	if clash.Thrown then
		local home = clash.Next and clash.Next - HOME
		if home and g == 0 then clash.Room = home - now end
		if clash.Room then peak = math.clamp(clash.Room * 21, 3, 9) end
		if home then
			clash.Turns = clash.Turns or math.max(now, clash.Thrown + peak / 60)
			stays *= 1 - smooth((now - clash.Turns) / math.max(home - clash.Turns, 0.1))
			mine *= 1 - smooth((now - home + 0.15) / 0.15)
		end
		if clash.Acts then
			local acts = math.max(clash.Acts, clash.Thrown + 0.06)
			mine *= 1 - smooth((now - acts) / 0.08)
			stays *= 1 - smooth((now - acts) / 0.2) -- his arms are his next move's at once, his body goes back by a step
		end
	end
	if his <= 0 and mine <= 0 and (stays <= 0 or g > 60 * weight.Ends) then push(Vector3.zero); shove(Vector3.zero); return false, 0 end
	local hold = weight.Hold
	local pressed = track({ { 0, 0 }, { 1, -0.15 }, { 2, 0 }, { hold * 60 - 2, 0 }, { hold * 60, 1 } }, math.min(since, hold) * 60) * clash.Slack -- a jolt, then the sword has the better of it
	if since > hold and not clash.Thrown then pressed += math.sin(since * 150) * 0.12 * clash.Slack end
	-- his blade, back along its own blow, and his trunk after it
	local back = track({ { 0, pressed }, { 7, clash.Far }, { 13, clash.Far }, { 29, clash.Far * 0.85 } }, g)
	local pose = if his > 0 then posed(foe, clash.Met - math.max(back, 0)) else {} -- by then his next blow is being remembered
	local turn, give = given(clash, g)
	give *= weight.Gives
	local lies = track({ { 0, 0 }, { 3, 0.45 }, { math.max(hold * 60 - 1, 4), 1 } }, since * 60) -- how much of his weight lies on the lock
	turn *= if clash.Thrown then clash.Gives + (1 - clash.Gives) * smooth(g / 6) else clash.Gives * smooth((since - LOCKED) / (hold - LOCKED))
	turn = V(turn.X * (if clash.Thrown then 1 + (weight.Open - 1) * smooth(g / 6) else 1) - weight.Lean * lies * (1 - smooth(g / 5)), turn.Y * (if clash.Thrown then 1 + (weight.Open - 1) * smooth(g / 6) else 1), turn.Z)
	local pivot = foe.Waist.C0.Position
	local about = CF(pivot) * CFrame.Angles(math.rad(turn.X), 0, 0) * CFrame.Angles(0, 0, math.rad(turn.Z)) * CFrame.Angles(0, math.rad(turn.Y), 0) * clash.Aim * CF(-pivot)
	local eased = if clash.Alone then smooth(g / 6) else 1 -- out of the pose he is in, without a jerk
	if clash.Thrown and his > 0 then -- the floor stops his blade: thrown down from close by, the tip went up to 1.8 studs under it
		local hips = foe.Root.CFrame * out(foe.Hips, foe.Hips.Motor.Transform)
		local under = foe.Root.CFrame.Position.Y + (0.3 - SOLE - give.Y * his) * foe.Scale -- his hips still sink by `give` after this
		for _ = 1, 3 do
			local tip = hips * (about * foe.Weapon.C0 * pose[#pose] * foe.Weapon.C1:Inverse() * foe.Tip)
			local lever = tip - hips * pivot
			local flat = V(lever.X, 0, lever.Z)
			if tip.Y >= under or flat.Magnitude < 0.5 then break end
			local axis = hips:VectorToObjectSpace(flat:Cross(Vector3.yAxis).Unit)
			about = CF(pivot) * CFrame.fromAxisAngle(axis, eased * (under - tip.Y) / flat.Magnitude) * CF(-pivot) * about
		end
	end
	if his > 0 then
		local was = {} -- his own clip's trunk and arm, before they are written over
		for n = 1, 8 do was[n] = foe.Upper[n].Motor.Transform end
		local now: { CFrame } = {}
		for n, joint in foe.Upper do
			local value = pose[n]
			if joint == foe.Waist then value = joint.C0:Inverse() * about * joint.C0 * value
			elseif joint == foe.Neck then value = CFrame.Angles(0, math.rad(-turn.Y) * 0.7, math.rad(-turn.Z) * 0.8) * value end -- his eyes stay on the other
			if n <= 5 then now[n] = value end
			write(joint, joint.Motor.Transform:Lerp(value, his))
		end
		-- the weapon goes back in his hand: joint by joint beside it, the hand was a stud off the haft half way
		local a, b = hand(foe, was[1], was[3], was[4], was[5]), hand(foe, now[1], now[3], now[4], now[5])
		local mid = hand(foe, was[1]:Lerp(now[1], his), was[3]:Lerp(now[3], his), was[4]:Lerp(now[4], his), was[5]:Lerp(now[5], his))
		local clip = out(foe.Weapon, foe.Weapon.Motor.Transform)
		local palm = out(foe.Waist, was[1]) * out(foe.Upper[6], was[6]) * out(foe.Upper[7], was[7]) * out(foe.Upper[8], was[8]) * foe.LeftPalm
		local off = (foe.Seat(clip, palm).Position - clip.Position).Magnitude
		local own, given = a:ToObjectSpace(clip), b:ToObjectSpace(about * out(foe.Weapon, pose[#pose]))
		local weapon = mid * own:Lerp(given, his)
		local seated = foe.Seat(weapon, mid * foe.RightPalm)
		weapon += (seated.Position - weapon.Position) * math.min(1, 8 * his, 8 * (1 - his)) -- never off the haft; in the blow and in his own clip it lies there already
		if clash.Thrown then -- and half way back to his clip it still stops at the floor: it strikes the water and does not stay under it
			local stood = foe.Root.CFrame * CF(give * foe.Scale * his) * out(foe.Hips, foe.Hips.Motor.Transform:Lerp(pose[#pose - 1], his))
			local at = mid * foe.RightPalm
			local tip, fist = stood * (weapon * foe.Tip), stood * at
			local lever, up = V(tip.X - fist.X, 0, tip.Z - fist.Z), foe.Root.CFrame.Position.Y + (0.1 - SOLE) * foe.Scale - tip.Y
			if up > 0 and lever.Magnitude > 0.5 then
				local long = (tip - fist).Magnitude
				local turn_ = math.asin(math.clamp((tip.Y + up - fist.Y) / long, -1, 1)) - math.asin(math.clamp((tip.Y - fist.Y) / long, -1, 1))
				weapon = CF(at) * CFrame.fromAxisAngle(stood:VectorToObjectSpace(lever:Cross(Vector3.yAxis).Unit), turn_ * eased * math.min(1, 8 * his)) * CF(-at) * weapon
			end
		end
		write(foe.Weapon, foe.Weapon.C0:Inverse() * weapon * foe.Weapon.C1)
		clasp(foe, weapon, off * (1 - his * smooth(since / 0.05)), write)
	end
	push(give * foe.Scale * math.max(his, 0), if his > 0 then pose[#pose - 1] else nil, math.max(his, 0))
	if clash.Alone then return true, 0 end
	local e = 60 * weight.Ends -- pictures
	local far = if clash.Room then math.clamp(clash.Room / 0.5, 0.5, 1) else 1
	shove((if clash.Thrown then track({ { 0, weight.Press * lies }, { peak, weight.Shove * far }, { 0.6 * e, weight.Shove * 0.9 * far }, { e, Vector3.zero } }, g) else weight.Press * lies) * own.Scale * math.max(stays, 0))
	if mine <= 0 then return true, 0 end
	-- the player: the chest gives with the arm, the grip rides from the shoulder, the blade lies on the point
	local k, wide = smooth((since - LOCKED) / (hold - LOCKED)), weight.Wide
	local low = -7 * lies * wide -- folded under the weight, then thrown open
	local bend = CFrame.Angles(math.rad(2 - 4 * k + (if clash.Thrown then track({ { 0, low }, { 7, 5 * wide }, { 0.6 * e, 3 * wide } }, g) else low)), math.rad(if clash.Thrown then track({ { 0, -10 }, { 8, -30 - 16 * wide }, { 20, -18 - 16 * wide } }, g) else -6 - 4 * k), 0)
	local waist = own.Waist
	write(waist, waist.Motor.Transform:Lerp(bend * waist.Motor.Transform, mine))
	if own.Neck then -- the hat nods as it lands, and goes back with the throw
		local nod = 5 + 2 * wide -- further, the brim turned its whole round to the camera and covered the crossing (film 1121)
		nod = if clash.Thrown then track({ { 0, -nod }, { 6, 0.7 * nod }, { 16, 0 } }, g) else track({ { 0, 0 }, { 3, -nod } }, since * 60)
		write(own.Neck, own.Neck.Motor.Transform:Lerp(CFrame.Angles(math.rad(nod), 0, 0) * own.Neck.Motor.Transform, mine))
	end
	if own.Left then -- the free arm balances beside him: across his body the hand floated behind the hilt with no arm to it
		local up = if clash.Thrown then track({ { 0, 28 }, { 7, 38 + 34 * wide }, { 0.7 * e, 30 + 14 * wide } }, g) else 28
		for n, value in { CFrame.Angles(math.rad(-14 + 20 * wide * lies), 0, math.rad(-up)), CFrame.Angles(math.rad(48 - 20 * wide * k), 0, 0), CFrame.identity } do
			write(own.Left[n], own.Left[n].Motor.Transform:Lerp(value, mine * math.min(1, 0.4 + since * 20)))
		end
	end
	local body, frame = chest(own), own.Root.CFrame.Rotation
	local shoulder = (body * own.Shoulder.C0).Position
	local reach = ((own.Elbow.C0.Position - own.Shoulder.C1.Position).Magnitude + (own.Wrist.C0.Position - own.Elbow.C1.Position).Magnitude) / ARM
	local foot, tip, haft = Meet.steel(foe, foe.Weapon.Motor.Transform)
	clash.Point = along(clash.Q, foot, tip, haft)
	local ride = clash.From:Lerp(clash.To, k)
	local grip = shoulder + frame * (ride * reach)
	local d = clash.Point - grip
	grip += d.Unit * math.max(d.Magnitude - 3.65 * own.Scale, 0) -- the arm goes after a point the sword alone would lose
	d = d.Unit
	local across = d:Cross((if clash.Q >= 0 then tip - foot else foot - haft).Unit)
	across = if across.Magnitude > 0.05 then across.Unit else Vector3.yAxis
	if across:Dot(shoulder - clash.Point) < 0 then across = -across end
	local thick = across * 0.09 * own.Scale
	grip += thick
	local way = (clash.Point + thick - grip).Unit
	if clash.Thrown then -- thrown to the player's own side, clear of him
		local held = frame:Inverse() * way
		way = (frame * track({ { 0, held }, { 4, AWAY_POINTS }, { 10, (AWAY_POINTS + V(0, 0.05, 0.3)).Unit }, { e, AWAY_POINTS } }, g)).Unit
		grip = shoulder + frame * (track({ { 0, ride }, { 5, AWAY }, { e, AWAY } }, g) * reach)
	end
	local bow = clash.Bow
	if not bow then
		local least = math.huge
		for _, try in BOWS do
			local _, _, wrist, lacks = Meet.arm(own, body, grip, way, frame * try)
			local fold = math.max(math.deg(math.acos(math.clamp(wrist.UpVector.Y, -1, 1))), FOLDS) + lacks * 1000
			if fold < least then least, bow = fold, try end
		end
		clash.Bow = bow
	end
	if clash.Thrown then bow = (bow :: Vector3).Unit:Lerp(BOWS[1]:Lerp(V(0.1, -0.5, 1), wide), smooth(g / 8)) end
	local one, two, three, short = Meet.arm(own, body, grip, way, frame * (bow :: Vector3))
	for joint, value in { [own.Shoulder] = one, [own.Elbow] = two, [own.Wrist] = three } do write(joint, joint.Motor.Transform:Lerp(value, mine)) end
	return true, short
end

Meet.HEAVY, Meet.WAIT, Meet.EARLY, Meet.LATE, Meet.ENDS = HEAVY, WAIT, EARLY, LATE, ENDS
return Meet
