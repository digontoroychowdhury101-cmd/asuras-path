--!strict
-- Skarn's additive layer (orchestrator ruling, 19-20 Dec; SKARN_MOVEMENT_BRIEF section 3): small rotations BossBones
-- multiplies onto his playing clip each frame, in a fixed order breath -> bend -> look -> bank. Pure: angles in, angles
-- out (radians, about the root's axes: pitch X, yaw Y + to his left, roll Z), so tools/test_wyrm_layer.luau runs it.
-- - bend: his turn rate through a damped spring (quick rise, slower fall, slight overshoot); each bone reads an older
--   sample, the head the newest, so a held turn is an S-curve and a reversal sends a wave down to the tail tip.
-- - look: head and neck toward the boss's target, limited and eased (acquire about 0.3 s, return about 0.5 s).
-- - breath: one slow cycle on the chest, the neck countering it, the tail tip drifting.
-- - bank: a roll on Hips from the turn rate, in the air only. Off (BANK = 0) until the clips lose their fixed banks
--   (c_fly 20, glide 35), or he double-banks.
-- Owned bones only: on the ground the neck, head, jaw, tail and the chest's breath (1.5 deg at most), since BossBones has
-- no foot solve and a spine or hip turn would slide planted paws; in the air the spine and hips join.
-- The layer fades to zero over a contact window (the caller decides which) and forgets its history on a teleport.
local Layer = {}

local rad = math.rad
Layer.FULL_RATE = rad(50) -- turn rate (rad/s) that bends fully
Layer.AIR_RATE = rad(22) -- the same aloft: his lap turns at 19 deg/s, which bent him a third of the way and read as a stiff body
Layer.BANK = 0 -- radians of roll at a full turn; rad(28) once the clip banks are cut (see above)
Layer.JAW = 0 -- radians the jaw opens with each breath; rad(4) once the cut jaw is live (the old skin tears past a few degrees)

-- bend: yaw at a full turn (deg) and how far behind the head each bone reads (s); air-only bones flagged
local BEND: { { Bone: string, Yaw: number, Lag: number, Air: boolean? } } = {
	{ Bone = "Head", Yaw = 12, Lag = 0 }, { Bone = "Neck4", Yaw = 7, Lag = 0.045 }, { Bone = "Neck3", Yaw = 6, Lag = 0.09 },
	{ Bone = "Neck2", Yaw = 5, Lag = 0.135 }, { Bone = "Neck1", Yaw = 4, Lag = 0.18 },
	{ Bone = "Spine3", Yaw = 5, Lag = 0.18, Air = true }, { Bone = "Spine2", Yaw = 4, Lag = 0.24, Air = true },
	{ Bone = "Spine1", Yaw = 3, Lag = 0.30, Air = true }, { Bone = "Hips", Yaw = 2, Lag = 0.36, Air = true },
}
for k = 1, 9 do -- the tail swings out at the start of a turn, then follows it, growing to 18 deg at the tip
	table.insert(BEND, { Bone = "Tail" .. k, Yaw = 4 + (k - 1) * 1.75, Lag = 0.36 + k * 0.07 })
end
-- look: each bone's share of the turn toward the target and its easing time (s), the lower neck slower
local LOOK = { { "Head", 0.4, 0.09 }, { "Neck4", 0.22, 0.11 }, { "Neck3", 0.16, 0.13 }, { "Neck2", 0.12, 0.15 }, { "Neck1", 0.1, 0.17 } }
local LOOK_YAW, LOOK_UP, LOOK_DOWN = rad(35), rad(25), rad(20)
local BREATH_PERIOD = 5.2
local HISTORY = 1.2 -- seconds of bend kept, past the tail tip's lag

export type Look = { Yaw: number, Pitch: number }
export type State = {
	Rate: number, Speed: number, -- the spring: smoothed turn rate and its rate of change
	History: { { number } }, -- { clock, bend } newest last
	Look: { [string]: Look }, Bank: number, Fade: number, Clock: number,
}
export type Input = {
	YawRate: number, -- rad/s, + to his left
	Airborne: boolean,
	Target: Look?, -- the target's direction from his head in the root's frame (radians), or nil
	Contact: boolean, -- inside a contact window: fade the layer out
	Strength: number?, -- 0-1 scale on the bend (straight flight, hover); default 1
}
export type Pose = { [string]: { number } } -- bone -> { pitch, yaw, roll }

function Layer.new(): State
	return { Rate = 0, Speed = 0, History = {}, Look = {}, Bank = 0, Fade = 1, Clock = 0 }
end

-- A teleport or stream-in: the old turn history is someone else's motion.
function Layer.reset(s: State)
	s.Rate, s.Speed, s.Bank = 0, 0, 0
	table.clear(s.History)
	table.clear(s.Look)
end

local function sample(s: State, at: number): number
	local h = s.History
	for i = #h, 2, -1 do
		local a, b = h[i - 1], h[i]
		if a[1] <= at then
			local span = b[1] - a[1]
			return if span > 1e-6 then a[2] + (b[2] - a[2]) * math.clamp((at - a[1]) / span, 0, 1) else b[2]
		end
	end
	return if h[1] then h[1][2] else 0
end

local function ease(from: number, to: number, tau: number, dt: number): number
	return from + (to - from) * (1 - math.exp(-dt / tau))
end

local function add(pose: Pose, bone: string, p: number, y: number, r: number)
	local v = pose[bone]
	if v then v[1] += p; v[2] += y; v[3] += r else pose[bone] = { p, y, r } end
end

function Layer.step(s: State, dt: number, input: Input): Pose
	dt = math.clamp(dt, 0, 0.1)
	s.Clock += dt
	local now = s.Clock
	-- the spring: quick to take up a turn (about 120 ms), slower to let it go (about 250 ms), damping 0.7
	local target = math.clamp(input.YawRate / (if input.Airborne then Layer.AIR_RATE else Layer.FULL_RATE), -1.5, 1.5)
	-- in small steps: taken whole, a frame at 10 a second threw the bend to twice its size
	local steps = math.ceil(dt * 120)
	for _ = 1, steps do
		local w = if math.abs(target) > math.abs(s.Rate) then 14 else 8
		s.Speed += (w * w * (target - s.Rate) - 2 * 0.7 * w * s.Speed) * dt / steps
		s.Rate += s.Speed * dt / steps
	end
	local h = s.History
	table.insert(h, { now, math.clamp(s.Rate, -1.2, 1.2) })
	while #h > 2 and h[2][1] < now - HISTORY do table.remove(h, 1) end
	s.Fade = ease(s.Fade, if input.Contact then 0 else 1, 0.12, dt)
	local fade, air = s.Fade, input.Airborne
	local pose: Pose = {}
	if fade < 1e-3 then return pose end
	-- breath
	local b = math.sin(now * 2 * math.pi / BREATH_PERIOD)
	add(pose, "Spine3", rad(if air then 2.5 else 1.5) * b, 0, 0)
	if air then add(pose, "Spine2", rad(1.5) * math.sin((now - 0.1) * 2 * math.pi / BREATH_PERIOD), 0, 0) end
	add(pose, "Neck1", -rad(2) * b, 0, 0)
	if Layer.JAW > 0 then add(pose, "Jaw", -(Layer.JAW + rad(2) * b), 0, 0) end -- open is -X on his jaw (CreatureBones Jaw -1)
	add(pose, "Tail9", 0, rad(6) * math.sin(now * 2 * math.pi / (BREATH_PERIOD * 1.3)), 0)
	-- bend
	local strength = input.Strength or 1
	local current = sample(s, now)
	for _, e in BEND do
		if e.Air and not air then continue end
		local late = sample(s, now - e.Lag)
		local bend = if string.sub(e.Bone, 1, 4) == "Tail" then late - 0.6 * (current - late) else late
		add(pose, e.Bone, 0, rad(e.Yaw) * bend * strength, 0)
	end
	-- look
	local aim = input.Target
	local yaw = if aim then math.clamp(aim.Yaw, -LOOK_YAW, LOOK_YAW) else 0
	local pitch = if aim then math.clamp(aim.Pitch, -LOOK_DOWN, LOOK_UP) else 0
	for _, e in LOOK do
		local bone, share, tau = e[1], e[2], e[3]
		local l = s.Look[bone] or { Yaw = 0, Pitch = 0 }
		s.Look[bone] = l
		local back = if aim then 1 else 1.8 -- returning to neutral is slower than acquiring
		l.Yaw = ease(l.Yaw, yaw * share, tau * back, dt)
		l.Pitch = ease(l.Pitch, pitch * share, tau * back, dt)
		add(pose, bone, l.Pitch, l.Yaw, 0)
	end
	-- bank: the body rolls into the turn; the neck takes back two thirds of it so the head stays level
	s.Bank = ease(s.Bank, if air then Layer.BANK * math.clamp(current, -1, 1) else 0, 0.15, dt)
	if s.Bank ~= 0 then
		add(pose, "Hips", 0, 0, s.Bank)
		for _, n in { "Neck1", "Neck2", "Neck3", "Neck4" } do add(pose, n, 0, 0, -s.Bank * 0.65 / 4) end
	end
	if fade < 0.999 then
		for _, v in pose do v[1] *= fade; v[2] *= fade; v[3] *= fade end
	end
	return pose
end

return Layer
