--!strict
-- A boss's ground velocity, vertical speed and yaw rate on the client, read from its root (BossAnimations' gait).
-- Replicated positions can arrive in steps (every 0.05-0.15 s under load), with the frames between reading no motion.
-- A per-frame estimate threw each step away as a teleport and let the still frames drag it to zero, so walking bosses
-- glided with their gait clip faded out (Drust's run, 11 Dec 2026). This one samples only on a frame where the root
-- moved or turned, at least WINDOW seconds after the last sample, so each span ends on an arrival, and calls a stop only
-- once the root has neither moved nor turned for STILL seconds. Tested by tools/test_gait_velocity.luau.
local GaitVelocity = {}

GaitVelocity.WINDOW = 0.15 -- seconds: shortest span a sample measures over
GaitVelocity.STILL = 0.2 -- seconds without motion that read as a stop
GaitVelocity.EASE = 6 -- per second: how fast the estimate takes up a new sample's value

export type State = {
	Velocity: Vector3, -- ground plane, studs a second
	Vy: number?, -- vertical, studs a second
	YawRate: number?, -- radians a second, + to his left
	Last: Vector3?, At: number?, Yaw: number?, -- the last sample
	Prev: Vector3?, PrevYaw: number?, MovedAt: number?, -- the last frame, and when the root last moved or turned
}

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- One rendered frame: the root's position and yaw at `clock`. limit: ground speed (studs a second) over which a span is a
-- teleport, not a gait; it moves the sample on without touching the estimate.
-- hint: the root's replicated velocity (Humanoid walking; zero when anchored or CFramed). From a stand it seeds the estimate
-- on the first frame that moves: easing up from zero started a walk's clip 0.3-0.6 s after the body, the paws gliding
-- 1-1.6 studs on the idle pose (Drust take 5, 15 Dec 2026).
function GaitVelocity.step(s: State, clock: number, at: Vector3, yaw: number, limit: number, hint: Vector3?)
	local last, lastAt, lastYaw = s.Last, s.At, s.Yaw
	if not last or not lastAt or not lastYaw then
		s.Last, s.At, s.Yaw, s.Prev, s.PrevYaw, s.MovedAt = at, clock, yaw, at, yaw, clock
		return
	end
	local moved = (at - (s.Prev or at)).Magnitude > 1e-3
	if moved or math.abs(wrap(yaw - (s.PrevYaw or yaw))) > 1e-4 then
		s.MovedAt = clock
	end
	local seed = if hint then Vector3.new(hint.X, 0, hint.Z) else nil
	if moved and s.Velocity == Vector3.zero and seed and seed.Magnitude > 1e-3 and seed.Magnitude < limit then
		s.Velocity, s.Prev, s.PrevYaw, s.Last, s.At, s.Yaw = seed, at, yaw, at, clock, yaw
		return
	end
	s.Prev, s.PrevYaw = at, yaw
	local span = clock - lastAt
	local still = clock - (s.MovedAt or clock) >= GaitVelocity.STILL
	if span < GaitVelocity.WINDOW or not (s.MovedAt == clock or still) then
		return
	end
	local d = at - last
	local ground = Vector3.new(d.X, 0, d.Z) / span
	if still then -- the span may still hold the last step's travel; he has stopped
		s.Velocity, s.Vy, s.YawRate = Vector3.zero, 0, 0
	elseif ground.Magnitude < limit then
		local k = math.min(span * GaitVelocity.EASE, 1)
		s.Velocity = s.Velocity:Lerp(ground, k)
		s.Vy = (s.Vy or 0) + (d.Y / span - (s.Vy or 0)) * k
		s.YawRate = (s.YawRate or 0) + (wrap(yaw - lastYaw) / span - (s.YawRate or 0)) * k
	end
	s.Last, s.At, s.Yaw = at, clock, yaw
end

return GaitVelocity
