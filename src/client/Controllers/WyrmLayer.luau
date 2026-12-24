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
-- - supple (Input.Supple, his storm only): measured on 24 Dec, his clips turn the three spine joints 6 deg in all while the wings beat 60, so his
--   trunk read as a board. Aloft each down-beat now lifts his chest and runs back through spine, hips and tail; pulled up or
--   sent down, the neck goes first and the tail comes last; standing, neck and tail never lie still.
-- The layer fades to zero over a contact window (the caller decides which) and forgets its history on a teleport.
local Layer = {}

local rad = math.rad
Layer.FULL_RATE = rad(50) -- turn rate (rad/s) that bends fully
Layer.AIR_RATE = rad(22) -- the same aloft: his lap turns at 19 deg/s, which bent him a third of the way and read as a stiff body
Layer.BANK = 0 -- radians of roll at a full turn; rad(28) once the clip banks are cut (see above)
Layer.JAW = 0 -- radians the jaw opens with each breath; rad(4) once the cut jaw is live (the old skin tears past a few degrees)

-- Re-rig bones (Blender re-rig, 20 Dec): wing fingers, fore claw digits, tongue, eyelids. The live rig has none of them,
-- so Layer.rerig returns nil there and nothing runs. No clip keys them: each frame writes an ABSOLUTE Transform =
-- fromAxisAngle(Axis, angle), computed fresh from the inputs, rotation only, never multiplied onto the last frame's.
-- RERIG: axis in the bone's own frame; written bones turn Lo deg at 0 (folded, paw standing, tongue down) to Hi deg at 1
-- (fanned, lifted), easing over Lag s; read bones give the turn (Full deg) about Axis that counts as a folded wing or an
-- open jaw. Measured on the rig (24 Dec 2026, tools/blender/boss_rigs/skarn/layer_check.py): twice this fold pulls the
-- sail past twice its length, and claws curled on a standing paw sink half a stud into the floor, so they rest at 0.
local RERIG: { [string]: { Axis: { number }, Lo: number?, Hi: number?, Lag: number?, Full: number? } } = {
	L_Finger2 = { Axis = { 0, 0, -1 }, Lo = -15, Hi = 4, Lag = 0.03 }, R_Finger2 = { Axis = { 0, 0, 1 }, Lo = -15, Hi = 4, Lag = 0.03 },
	L_Finger3 = { Axis = { 0, 0, -1 }, Lo = -20, Hi = 6, Lag = 0.07 }, R_Finger3 = { Axis = { 0, 0, 1 }, Lo = -20, Hi = 6, Lag = 0.07 },
	L_Finger4 = { Axis = { 0, 0, -1 }, Lo = -25, Hi = 8, Lag = 0.11 }, R_Finger4 = { Axis = { 0, 0, 1 }, Lo = -25, Hi = 8, Lag = 0.11 },
	Tongue1 = { Axis = { 1, 0, 0 }, Lo = 0, Hi = 6, Lag = 0.05 }, Tongue2 = { Axis = { 1, 0, 0 }, Lo = 0, Hi = 3, Lag = 0.12 }, -- at 14 and 24 it stood up like a thorn in the open jaw (film 240)
	-- read only
	L_Wing2 = { Axis = { 0, 0, 1 }, Full = 40 }, L_Wing3 = { Axis = { 0, 0, 1 }, Full = 60 },
	R_Wing2 = { Axis = { 0, 0, -1 }, Full = 40 }, R_Wing3 = { Axis = { 0, 0, -1 }, Full = 60 },
	Jaw = { Axis = { 1, 0, 0 }, Full = 25 }, -- every clip opens it with +X
}
for _, side in { "L", "R" } do
	for k = 1, 5 do RERIG[side .. "_ForeDigit" .. k] = { Axis = { 1, 0, 0 }, Lo = 0, Hi = 18, Lag = 0.06 } end
	RERIG[side .. "_LidUpper"] = { Axis = { -1, 0, 0 }, Lo = 0, Hi = 30, Lag = 0.015 } -- 0 open, 1 shut: the two lids overlap by 8 deg there
	RERIG[side .. "_LidLower"] = { Axis = { 1, 0, 0 }, Lo = 0, Hi = 18, Lag = 0.015 }
end
local SHUTS, OPENS, SETTLES = 0.09, 0.22, 1.4 -- seconds: a blink closes, opens again; and the lids sink for good as he dies
Layer.RERIG = RERIG
local PAW_PLANTED, PAW_RAISED = 0.03, 0.07 -- toe height over the floor, as a share of his stand height: standing below, lifted above (measured in his moves: standing .026, walking .066, running .090)
local STRIKE_WINDUP = 0.5 -- Strike's hit marker is 0.5 s in: the claws lift over the wind-up and come down at the hit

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
-- supple: pitch (deg) at a full down-beat and at a full pull-up, and how far behind the chest each bone comes (s)
local TRUNK: { { Bone: string, Beat: number, Rise: number, Lag: number } } = {
	{ Bone = "Spine3", Beat = 6, Rise = 5, Lag = 0 }, { Bone = "Spine2", Beat = 5, Rise = 5, Lag = 0.1 },
	{ Bone = "Spine1", Beat = 4, Rise = 4, Lag = 0.2 }, { Bone = "Hips", Beat = 3, Rise = 0, Lag = 0.3 },
}
for k = 1, 9 do table.insert(TRUNK, { Bone = "Tail" .. k, Beat = 1.2 + 0.35 * k, Rise = -2 - 0.45 * k, Lag = 0.3 + 0.08 * k }) end -- into a climb it still lies along the way he came
local LEAD = 4 -- deg: each neck joint ahead of the body into a climb or a dive
local BEAT_RATE, RISE_RATE = 2.2, rad(60) -- a full beat: the upper wing's sine falling so fast (1/s; his flight clips beat once in 2.4 s and fall at 2.3 to 3.2); a full pull-up: his body tipping so fast (rad/s)
local SUPPLE = 1.5 -- how much further spine and hips bend into a turn
-- look: each bone's share of the turn toward the target and its easing time (s), the lower neck slower
local LOOK = { { "Head", 0.4, 0.09 }, { "Neck4", 0.22, 0.11 }, { "Neck3", 0.16, 0.13 }, { "Neck2", 0.12, 0.15 }, { "Neck1", 0.1, 0.17 } }
local LOOK_YAW, LOOK_UP, LOOK_DOWN = rad(35), rad(25), rad(20)
-- These hold for his head as a whole. A banked turn turns it 25 to 33 deg by itself and the bend adds 41; with the look on top it stood 119 deg
-- off his body and hung to the floor for a whole lap (film, 24 Dec). Now the look makes up only what is missing, or takes back what is too much.
local LOOK_YAW_AIR, LOOK_TURN = rad(50), rad(60) -- aloft he may look further round; and the most the look itself turns, either way
local BREATH_PERIOD = 5.2
local HISTORY = 1.2 -- seconds of bend kept, past the tail tip's lag

export type Look = { Yaw: number, Pitch: number }
export type State = {
	Rate: number, Speed: number, -- the spring: smoothed turn rate and its rate of change
	History: { { number } }, -- { clock, bend, beat, rise } newest last
	Wing: number?, Beat: number, Rise: number, Slow: number?, -- the wing last frame, the beat, the climb, his body's tip a tenth of a second late
	Air: number, -- 1 aloft, 0 standing; eased in his storm
	Look: { [string]: Look }, Bank: number, Fade: number, Clock: number,
}
export type Input = {
	YawRate: number, -- rad/s, + to his left
	Airborne: boolean,
	Target: Look?, -- the target's direction from his head in the root's frame (radians), or nil
	Clip: Look?, -- where the clip alone points his head, in the same frame
	Contact: boolean, -- inside a contact window: fade the layer out
	Strength: number?, -- 0-1 scale on the bend (straight flight, hover); default 1
	Supple: boolean?, -- his storm: the trunk joins in (see above)
	Wing: number?, -- how high his upper wing stands to his body, as a sine
	Tip: number?, -- how far his body is tipped (radians), + nose up
}
export type Pose = { [string]: { number } } -- bone -> { pitch, yaw, roll }

function Layer.new(): State
	return { Rate = 0, Speed = 0, History = {}, Look = {}, Bank = 0, Fade = 1, Clock = 0, Beat = 0, Rise = 0, Air = 0 }
end

-- A teleport or stream-in: the old turn history is someone else's motion.
function Layer.reset(s: State)
	s.Rate, s.Speed, s.Bank, s.Wing, s.Beat, s.Rise, s.Slow = 0, 0, 0, nil, 0, 0, nil
	table.clear(s.History)
	table.clear(s.Look)
end

local function sample(s: State, at: number, k: number?): number
	local h, k = s.History, k or 2
	for i = #h, 2, -1 do
		local a, b = h[i - 1], h[i]
		if a[1] <= at then
			local span = b[1] - a[1]
			return if span > 1e-6 then a[k] + (b[k] - a[k]) * math.clamp((at - a[1]) / span, 0, 1) else b[k]
		end
	end
	return if h[1] then h[1][k] else 0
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
	local supple = input.Supple == true and input.Airborne
	local beat = if supple and input.Wing and s.Wing and dt > 0 then (s.Wing - input.Wing) / dt / BEAT_RATE else 0
	s.Wing = input.Wing
	s.Beat = ease(s.Beat, math.clamp(beat, -1, 1), 0.05, dt)
	-- his body arrives from the server in steps, some 20 a second: its rate is read against itself a tenth of a second late, or each step would be a jolt
	local tip = input.Tip or 0
	local slow = s.Slow or tip
	s.Slow = ease(slow, tip, 0.1, dt)
	s.Rise = ease(s.Rise, if supple then math.clamp((tip - slow) / 0.1 / RISE_RATE, -1, 1) else 0, 0.05, dt)
	s.Air = if input.Supple then ease(s.Air, if input.Airborne then 1 else 0, 0.12, dt) elseif input.Airborne then 1 else 0 -- or the wave would stop in one frame as he lands
	local h = s.History
	table.insert(h, { now, math.clamp(s.Rate, -1.2, 1.2), s.Beat, s.Rise })
	while #h > 2 and h[2][1] < now - HISTORY do table.remove(h, 1) end
	s.Fade = ease(s.Fade, if input.Contact then 0 else 1, 0.12, dt)
	local fade, air, aloft = s.Fade, input.Airborne, s.Air
	local pose: Pose = {}
	if fade < 1e-3 then return pose end
	-- breath
	local b = math.sin(now * 2 * math.pi / BREATH_PERIOD)
	add(pose, "Spine3", rad(1.5 + aloft) * b, 0, 0)
	if aloft > 1e-3 then add(pose, "Spine2", rad(1.5) * aloft * math.sin((now - 0.1) * 2 * math.pi / BREATH_PERIOD), 0, 0) end
	add(pose, "Neck1", -rad(2) * b, 0, 0)
	if Layer.JAW > 0 then add(pose, "Jaw", -(Layer.JAW + rad(2) * b), 0, 0) end -- open is -X on his jaw (CreatureBones Jaw -1)
	add(pose, "Tail9", 0, rad(6) * math.sin(now * 2 * math.pi / (BREATH_PERIOD * 1.3)), 0)
	-- bend
	local strength = input.Strength or 1
	local current = sample(s, now)
	local bent, lifted, heaved = 0, 0, 0 -- how far all of it turns the head: to the side, by a climb, by a beat
	if input.Supple and aloft > 1e-3 then
		local rise = sample(s, now, 4) * aloft
		for _, e in TRUNK do
			local heave, climb = aloft * rad(e.Beat) * sample(s, now - e.Lag, 3), aloft * rad(e.Rise) * sample(s, now - e.Lag, 4)
			if string.sub(e.Bone, 1, 4) ~= "Tail" then
				lifted += climb
				heaved += heave
			end
			add(pose, e.Bone, heave + climb, 0, 0)
		end
		for k = 1, 4 do add(pose, "Neck" .. k, rad(LEAD) * rise - heaved * 0.9 / 4, 0, 0) end -- the neck takes the beat back at once: the look below would come too late
	end
	if input.Supple and aloft < 0.999 then
		local down = 1 - aloft
		for k = 1, 4 do
			local y = down * rad(2.5) * math.sin(now * 2 * math.pi / 3.4 - k * 0.5)
			bent += y
			add(pose, "Neck" .. k, 0, y, 0)
		end
		for k = 1, 9 do add(pose, "Tail" .. k, 0, down * rad(1 + 0.4 * k) * math.sin(now * 2 * math.pi / 2.9 - k * 0.45), 0) end
	end
	for _, e in BEND do
		if e.Air and aloft <= 1e-3 then continue end
		local late = sample(s, now - e.Lag)
		local tail = string.sub(e.Bone, 1, 4) == "Tail"
		local bend = (if tail then late - 0.6 * (current - late) else late) * (if e.Air then aloft * (if input.Supple then SUPPLE else 1) else 1)
		if not tail then bent += rad(e.Yaw) * bend * strength end
		add(pose, e.Bone, 0, rad(e.Yaw) * bend * strength, 0)
	end
	-- look
	local aim = input.Target
	local clip = input.Clip or { Yaw = 0, Pitch = 0 }
	local round = if air then LOOK_YAW_AIR else LOOK_YAW
	local want = math.clamp(if aim then aim.Yaw else clip.Yaw + bent, -round, round)
	local yaw = math.clamp(want - clip.Yaw - bent, -LOOK_TURN, LOOK_TURN)
	local pitch = math.clamp((if aim then math.clamp(aim.Pitch, -LOOK_DOWN, LOOK_UP) - clip.Pitch else 0) - lifted, -LOOK_UP, LOOK_UP) -- his head rides level over the wave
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

type Driven = { Bone: Bone, Axis: Vector3, Lo: number, Hi: number, Lag: number, Value: number, From: string }
type Read = { Bone: Bone, Axis: Vector3?, Full: number }
export type Rerig = { Driven: { Driven }, Read: { [string]: Read }, Now: { [string]: number }, Blink: number } -- Blink: seconds into a blink, negative before it

-- Once per model: the re-rig bones this skin has, or nil when it has none (the live rig), so a frame costs nothing.
function Layer.rerig(bones: { [string]: Bone }): Rerig?
	local r: Rerig = { Driven = {}, Read = {}, Now = {}, Blink = -3 }
	for name, e in Layer.RERIG do
		local bone = bones[name]
		if not bone then continue end
		local axis = Vector3.new(e.Axis[1], e.Axis[2], e.Axis[3]).Unit
		if e.Full then r.Read[name] = { Bone = bone, Axis = axis, Full = rad(e.Full) }; continue end
		local side = string.match(name, "^(%a)_")
		local from = if not side then "Jaw" elseif string.find(name, "Finger", 1, true) then side .. "_Wing"
			elseif string.find(name, "Lid", 1, true) then "Lids" else side .. "_ForeToes"
		table.insert(r.Driven, { Bone = bone, Axis = axis, Lo = rad(e.Lo :: number), Hi = rad(e.Hi :: number), Lag = e.Lag :: number, Value = 0, From = from })
	end
	for _, toes in { "L_ForeToes", "R_ForeToes" } do
		if bones[toes] then r.Read[toes] = { Bone = bones[toes], Full = 1 } end
	end
	return if #r.Driven > 0 then r else nil
end

local SIDES = { { "L_Wing2", "L_Wing3", "L_Wing", "L_ForeToes" }, { "R_Wing2", "R_Wing3", "R_Wing", "R_ForeToes" } }
local function turned(r: Rerig, name: string): number? -- 0-1 share of a read bone's full turn, or nil when it is absent
	local src = r.Read[name]
	if not src then return nil end
	local axis, angle = src.Bone.Transform:ToAxisAngle()
	return math.clamp(angle * axis:Dot(src.Axis :: Vector3) / src.Full, 0, 1)
end

-- A Bone's WorldCFrame leaves out its own turn (Roblox's Bone page): TransformedWorldCFrame is where it really is.
-- Each frame, after the Animator: `floor` is the floor's world height under him (-math.huge aloft: the claws stay lifted), `stand` his root's height over it, `toHit`
-- seconds to Strike's hit (nil outside a Strike), `dead` once he has fallen.
function Layer.drive(r: Rerig, dt: number, floor: number, stand: number, toHit: number?, dead: boolean?, scene: boolean?) -- scene: the clip moves the lids itself (his arrival)
	dt = math.clamp(dt, 0, 0.1)
	local now = r.Now
	for _, k in SIDES do
		-- the fingers fan with the wing: open when Wing2 and Wing3 are spread, folded when they fold
		local a, b = turned(r, k[1]), turned(r, k[2])
		now[k[3]] = 1 - (if a and b then (a + b) / 2 else a or b or 0)
		local toes = r.Read[k[4]]
		local lift = if toes then math.clamp(((toes.Bone.TransformedWorldCFrame.Position.Y - floor) / stand - PAW_PLANTED) / (PAW_RAISED - PAW_PLANTED), 0, 1) else 0
		if toHit and toHit > 0 then lift = math.max(lift, math.clamp(1 - toHit / STRIKE_WINDUP, 0, 1))
		elseif toHit and toHit > -0.6 then lift = 0 end
		now[k[4]] = lift
	end
	now.Jaw = turned(r, "Jaw") or 0
	-- the eyes: both lids together every 3 to 7 s, never in the wind-up of a bite, and shut for good when he dies
	if dead then
		now.Lids = math.min((now.Lids or 0) + dt / SETTLES, 1)
	else
		local begins = r.Blink < 0 -- a blink already on its way ends as it should; none starts now
		r.Blink += dt
		if r.Blink > SHUTS + OPENS or (begins and toHit and toHit > 0) then r.Blink = -3 - 4 * math.random() end
		local t = r.Blink
		now.Lids = if t <= 0 then 0 elseif t < SHUTS then t / SHUTS else math.max(1 - (t - SHUTS) / OPENS, 0)
	end
	for _, d in r.Driven do
		if scene and d.From == "Lids" then continue end
		d.Value = ease(d.Value, now[d.From], d.Lag, dt)
		d.Bone.Transform = CFrame.fromAxisAngle(d.Axis, d.Lo + (d.Hi - d.Lo) * d.Value)
	end
end

return Layer
