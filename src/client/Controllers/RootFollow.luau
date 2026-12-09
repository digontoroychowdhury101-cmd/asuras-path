--!strict
-- Smooth NPC and boss bodies between root updates (perf-lag, 9 Dec 2026). Combat's c19 Studio turn measured server-owned
-- NPC roots reaching this client in steps: the Titan at 17 studs/s changed on 25.6 frames a second (steps 0.57, worst
-- 3.7 studs); a Grave-Robber Digger changed on 11.5 a second with runs of up to 23 unchanged frames, then 3.6-stud jumps.
-- That reads as gliding and judder.
-- The replicated root is left alone: hitboxes, lock-on, aim, telegraphs and every reader of Root.CFrame see the server's
-- position. Only the body moves, through a client-only offset on the joints that hold it to the root (a Motor6D's or
-- Weld's C0/C1, or an AnimationConstraint's attachment frame). The whole model moves as one, so no limb leaves its
-- socket and the pose underneath is untouched.
-- The body is drawn a little behind the root, on the path through the updates this client actually received (F1g):
-- * A playout clock runs DELAY update gaps behind the newest update and draws the root's frame at that moment,
--   interpolated between the two updates around it. The replicated velocity is never used: F1s (Studio, 9 Dec) saw the
--   Titan's hold at 11 studs/s through his stands, and a prediction on it drew him up to 2.2 studs past a standing root.
-- * The clock never passes the newest update, so a root that stops is never overshot; the body comes to rest on it.
--   After a late update the clock runs up to CATCH_UP times faster until it is DELAY behind again, so nothing jumps.
-- * Only the ground plane is drawn: the body keeps the root's own height, so feet never sink into a slope (F1s saw toes
--   0.34 studs under the terrain with a vertical prediction).
-- * A jump of more than SNAP studs (a teleport, a respawn) snaps. The offset never exceeds MAX_OFFSET studs.
-- * The joints CreatureMotion poses (attire welds, its C1 side) and BossBones' bones are not the ones written here: the
--   attire welds hang from the root on Part0, so the offset goes on their C0, and the two compose.
-- DARK until a Studio check passes (F1s, 9 Dec 12:2x, did not; outputs/perf/2026-12/runs/1p-studio-2026-12-09-f1s.md):
-- off unless this client's LocalPlayer carries the attribute AsuraRootFollow = true, set in Play memory (a Player is never saved into the place). Off, FighterAnimations' gate
-- returns before anything starts and no joint is touched; switched off again, every body goes back to its root.
-- A fighter with an ActorPose writer is left out: ActorPose plants feet against the raw root, so an offset under it
-- would slide planted feet. Beyond RANGE studs from the camera a body goes back to its root.
local Follow = {}

Follow.SNAP = 30
Follow.MAX_OFFSET = 12
Follow.DELAY = 1 -- the body is drawn this many update gaps behind the newest update
Follow.DELAY_MAX = 0.25 -- seconds
Follow.SETTLE = 0.4 -- seconds over which the playout clock closes on its delay
Follow.CATCH_UP = 1.3 -- fastest playout rate, after a late update
Follow.SLOW_DOWN = 0.75
Follow.SMOOTH = 0.03 -- seconds: the drawn position's smoothing
Follow.RANGE = 300
Follow.SWITCH = "AsuraRootFollow"
local SAMPLES = 8
local MOVED = 1e-4
local live: any = nil -- the running follow, for drawnPosition

export type Track = {
	Times: { number },
	Frames: { CFrame },
	Last: CFrame?,
	LastAt: number,
	Clock: number, -- the playout clock: the moment of the root's path the body is drawn at
	Drawn: CFrame?,
}

function Follow.track(): Track
	return { Times = {}, Frames = {}, Last = nil, LastAt = 0, Clock = 0, Drawn = nil }
end

local function same(a: CFrame, b: CFrame): boolean
	if (a.Position - b.Position).Magnitude > MOVED then
		return false
	end
	return a.LookVector:Dot(b.LookVector) > 1 - 1e-7 and a.UpVector:Dot(b.UpVector) > 1 - 1e-7
end

-- Record the root's frame as read at `now`. A changed frame is a new update; an unchanged one is not. A jump of more than
-- SNAP studs (a teleport, a respawn) starts the path again, drawn at once.
function Follow.push(t: Track, now: number, frame: CFrame)
	local last = t.Last
	if last and same(last, frame) then
		return
	end
	if last == nil or (frame.Position - last.Position).Magnitude > Follow.SNAP then
		table.clear(t.Times)
		table.clear(t.Frames)
		t.Clock, t.Drawn = now, nil
	end
	table.insert(t.Times, now)
	table.insert(t.Frames, frame)
	if #t.Times > SAMPLES then
		table.remove(t.Times, 1)
		table.remove(t.Frames, 1)
	end
	t.Last, t.LastAt = frame, now
end

-- How far behind the newest update the body is drawn: DELAY times the median gap between recent updates, so the next
-- update usually arrives before the playout clock reaches the newest one.
function Follow.delay(t: Track): number
	local n = #t.Times
	if n < 2 then
		return 0
	end
	local gaps = {}
	for i = math.max(2, n - 5), n do
		table.insert(gaps, t.Times[i] - t.Times[i - 1])
	end
	table.sort(gaps)
	return math.clamp(gaps[(#gaps + 1) // 2] * Follow.DELAY, 0, Follow.DELAY_MAX)
end

-- The root's frame at `clock` on the path through its updates, in the order they arrived: interpolated between two, held
-- at the newest past it. Never beyond an update the server sent.
function Follow.at(t: Track, clock: number): CFrame?
	local n = #t.Times
	if n == 0 then
		return nil
	end
	if clock >= t.Times[n] then
		return t.Frames[n]
	end
	for i = n, 2, -1 do
		local t0 = t.Times[i - 1]
		if clock >= t0 then
			local a = (clock - t0) / math.max(t.Times[i] - t0, 1e-6)
			return t.Frames[i - 1]:Lerp(t.Frames[i], a)
		end
	end
	return t.Frames[1]
end

-- One frame. The playout clock runs at real time while it keeps DELAY behind the newest update; behind that it runs up
-- to CATCH_UP times faster, ahead of it slower, and it stops at the newest update rather than guess past it. So the body
-- never overshoots a root that stopped (F1s, 9 Dec: the old prediction drew the Titan up to 2.2 studs past a standing
-- root, on a replicated velocity that held at 11 studs/s through his stands), and after a late update it catches up
-- without a jump. Only the ground plane is drawn: the body keeps the root's own height (F1s saw toes sink on slopes).
function Follow.step(t: Track, now: number, dt: number): CFrame?
	local last = t.Last
	if not last then
		return nil
	end
	local newest = t.Times[#t.Times]
	local behind = (now - Follow.delay(t)) - t.Clock
	local rate = math.clamp(1 + behind / Follow.SETTLE, Follow.SLOW_DOWN, Follow.CATCH_UP)
	t.Clock = math.min(t.Clock + dt * rate, newest)
	local frame = Follow.at(t, t.Clock) :: CFrame
	-- A light smoothing takes the edge off updates that arrive out of rhythm (a late one shortens its segment). It closes
	-- on a point the root already passed, so it never overshoots either.
	local previous = t.Drawn
	local position = frame.Position
	if previous then
		position = previous.Position:Lerp(position, 1 - math.exp(-dt / Follow.SMOOTH))
	end
	local drawn = CFrame.new(position.X, last.Position.Y, position.Z) * frame.Rotation
	t.Drawn = drawn
	return drawn
end

-- The body's offset in the root's space for the drawn frame, its distance capped at MAX_OFFSET.
function Follow.offset(root: CFrame, drawn: CFrame?): CFrame
	if not drawn then
		return CFrame.identity
	end
	local delta = root:ToObjectSpace(drawn)
	local reach = delta.Position.Magnitude
	if reach > Follow.MAX_OFFSET then
		delta = CFrame.new(delta.Position * (Follow.MAX_OFFSET / reach)) * delta.Rotation
	end
	if reach < 1e-4 and delta.LookVector:Dot(Vector3.new(0, 0, -1)) > 1 - 1e-9 then
		return CFrame.identity
	end
	return delta
end

-- One joint end held by the root: `Set` writes the base frame turned by an offset.
type Hold = { Get: () -> CFrame, Set: (CFrame) -> (), Base: CFrame, Written: CFrame }
export type Body = { Root: BasePart, Holds: { Hold }, Track: Track, Offset: CFrame, Dirty: boolean, Connections: { RBXScriptConnection } }

local function hold(get: () -> CFrame, set: (CFrame) -> ()): Hold
	local base = get()
	return { Get = get, Set = set, Base = base, Written = base }
end

-- Every joint end that holds part of the body to `root`.
function Follow.holds(model: Instance, root: BasePart): { Hold }
	local out: { Hold } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("Weld") then
			local j = d :: any
			if j.Part0 == root and j.Part1 and j.Part1 ~= root then
				table.insert(out, hold(function() return j.C0 end, function(c) j.C0 = c end))
			elseif j.Part1 == root and j.Part0 and j.Part0 ~= root then
				table.insert(out, hold(function() return j.C1 end, function(c) j.C1 = c end))
			end
		elseif d:IsA("AnimationConstraint") then
			local j = d :: any
			local a0, a1 = j.Attachment0, j.Attachment1
			if a0 and a1 and a0.Parent == root and a1.Parent ~= root then
				table.insert(out, hold(function() return a0.CFrame end, function(c) a0.CFrame = c end))
			elseif a0 and a1 and a1.Parent == root and a0.Parent ~= root then
				table.insert(out, hold(function() return a1.CFrame end, function(c) a1.CFrame = c end))
			end
		end
	end
	return out
end

-- Draw the body at `offset` from its root. A joint frame someone else changed since the last write (the server, a
-- rest pose) becomes the new base before the offset goes on.
function Follow.apply(holds: { Hold }, offset: CFrame)
	for _, h in holds do
		local current = h.Get()
		if current ~= h.Written then
			h.Base = current
		end
		local frame = offset * h.Base
		if frame ~= current then
			h.Set(frame)
		end
		h.Written = frame
	end
end

function Follow.restore(holds: { Hold })
	for _, h in holds do
		local current = h.Get()
		if current == h.Written and current ~= h.Base then
			h.Set(h.Base)
		end
		h.Written = h.Base
	end
end

-- The runtime: one PreRender pass over the client's NPCs. `skip(model)` names bodies to leave alone (ActorPose's).
function Follow.new(state: any, skip: ((Model) -> boolean)?): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Workspace = game:GetService("Workspace")
	local self = { State = state, Bodies = {} :: { [Model]: Body }, Connection = nil :: RBXScriptConnection?, Skip = skip, Time = 0, Warned = false, Failed = false, Destroy = nil :: any, Release = nil :: any }

	local function drop(model: Model)
		local body = self.Bodies[model]
		if body then
			if model.Parent then
				Follow.restore(body.Holds)
			end
			for _, c in body.Connections do
				c:Disconnect()
			end
			self.Bodies[model] = nil
		end
	end
	self.Release = function(_: any, model: Model)
		drop(model)
	end

	local function step(dt: number)
		dt = math.clamp(dt, 0, 0.1)
		self.Time += dt -- one clock for update stamps and playout, so a hitch cannot open a gap between them
		local now = self.Time
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else nil
		local seen: { [Model]: boolean } = {}
		for _, entity in state.Entities :: any do
			local model, root = entity.Model, entity.Root
			if not model or not root or not model.Parent or not root.Parent or Players:GetPlayerFromCharacter(model) then
				continue
			end
			if (self.Skip and self.Skip(model)) or (eye and (root.Position - eye).Magnitude > Follow.RANGE) then
				continue
			end
			seen[model] = true
			local body = self.Bodies[model]
			if not body or body.Root ~= root then
				drop(model)
				local created: Body = { Root = root, Holds = Follow.holds(model, root), Track = Follow.track(), Offset = CFrame.identity, Dirty = false, Connections = {} }
				local function mark(d: Instance)
					if d:IsA("JointInstance") or d:IsA("AnimationConstraint") then
						created.Dirty = true
					end
				end
				table.insert(created.Connections, model.DescendantAdded:Connect(mark))
				table.insert(created.Connections, model.DescendantRemoving:Connect(mark))
				self.Bodies[model] = created
				body = created
			end
			local b = body :: Body
			if #b.Holds == 0 and not self.Warned then
				self.Warned = true -- once: a rig whose body hangs from its root by none of the joint types above stays stepped
				warn("[RootFollow] no root joint found on " .. model:GetFullName())
			end
			if b.Dirty then
				Follow.restore(b.Holds)
				b.Holds, b.Dirty = Follow.holds(model, root), false
			end
			local frame = root.CFrame
			Follow.push(b.Track, now, frame)
			local offset = Follow.offset(frame, Follow.step(b.Track, now, dt))
			if offset == CFrame.identity and b.Offset == CFrame.identity then
				continue
			end
			b.Offset = offset
			Follow.apply(b.Holds, offset)
		end
		for model in self.Bodies do
			if not seen[model] then
				drop(model)
			end
		end
	end
	-- An error here must never reach the fighters' animation: it is reported once and the follow stands down, bodies restored.
	local function guarded(dt: number)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[RootFollow] stopped: " .. tostring(err))
			self.Failed = true
			self.Destroy()
		end
	end
	self.Connection = ((RunService :: any).PreRender or RunService.RenderStepped):Connect(guarded)
	live = self
	self.Destroy = function()
		if live == self then
			live = nil
		end
		if self.Connection then
			self.Connection:Disconnect()
			self.Connection = nil
		end
		for model in self.Bodies do
			pcall(drop, model)
		end
	end
	return self
end

local function drawnOf(target: Instance): Vector3?
	local follow = live
	if not follow or follow.Failed then
		return nil
	end
	local body = nil
	if target:IsA("Model") then
		body = follow.Bodies[target]
	elseif target:IsA("BasePart") then
		for _, candidate in follow.Bodies do
			if candidate.Root == target then
				body = candidate
				break
			end
		end
	end
	if not body or not body.Root.Parent then
		return nil
	end
	return (body.Root.CFrame * body.Offset).Position
end

-- Where this client draws an NPC or boss (Combat's request, for camera lock and aim): the model, or its root part, as
-- the follow shows it this frame. nil when the follow is off, failed, or not drawing that fighter (out of range, posed,
-- a player); callers keep the replicated root then: `RootFollow.drawnPosition(model) or root.Position`. Read-only: hits,
-- hitboxes and the server never see it. The offset is written at PreRender, so a reader bound later in the frame sees this
-- frame's body and an earlier one sees the last frame's. It never errors.
function Follow.drawnPosition(target: Instance?): Vector3?
	if target == nil or live == nil then
		return nil
	end
	local ok, position = pcall(drawnOf, target :: Instance) -- a non-Instance fails IsA inside the pcall
	return if ok then position else nil
end

function Follow.enabled(): boolean
	local player = game:GetService("Players").LocalPlayer
	return player ~= nil and player:GetAttribute(Follow.SWITCH) == true
end

-- FighterAnimations' per-frame gate: starts the follow when the switch is on, stops it (bodies restored) when it goes
-- off, and does nothing at all while it stays off. A follow that failed stays down until the switch is cycled.
function Follow.gate(holder: any, state: any, skip: ((Model) -> boolean)?)
	local ok, on = pcall(Follow.enabled)
	on = ok and on
	local follow = holder.Follow
	if not on then
		if follow then
			holder.Follow = nil
			pcall(follow.Destroy)
		end
		holder.FollowFailed = nil
		return
	end
	if follow then
		if follow.Failed then
			holder.Follow, holder.FollowFailed = nil, true
		end
		return
	end
	if holder.FollowFailed then
		return
	end
	local made, created = pcall(Follow.new, state, skip)
	if made then
		holder.Follow = created
	else
		holder.FollowFailed = true
		warn("[RootFollow] could not start: " .. tostring(created))
	end
end

return Follow
