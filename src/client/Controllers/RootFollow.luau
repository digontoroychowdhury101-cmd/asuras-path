--!strict
-- Smooth NPC and boss bodies between root updates (perf-lag, 9 Dec 2026). Combat's c19 Studio turn measured server-owned
-- NPC roots reaching this client in steps: the Titan at 17 studs/s changed on 25.6 frames a second (steps 0.57, worst
-- 3.7 studs); a Grave-Robber Digger changed on 11.5 a second with runs of up to 23 unchanged frames, then 3.6-stud jumps.
-- That reads as gliding and judder.
-- The replicated root is left alone: hitboxes, lock-on, aim, telegraphs and every reader of Root.CFrame see the server's
-- position. Only the body moves, through a client-only offset on the joints that hold it to the root (a Motor6D's or
-- Weld's C0/C1, or an AnimationConstraint's attachment frame). The whole model moves as one, so no limb leaves its
-- socket and the pose underneath is untouched.
-- The drawn frame is predicted, then corrected:
-- * Between updates it moves on at the root's velocity: the replicated AssemblyLinearVelocity of an unanchored root, or,
--   for an anchored root moved by PivotTo (boss lunges, perches, flight), the velocity across its recent samples.
-- * The prediction runs at most TRUST seconds past the last update with a replicated velocity and GUESS seconds with a
--   sampled one; a guess then eases back to the last update, so a root that stopped is not overshot for long.
-- * An update that disagrees with the prediction is eased in over about EASE seconds instead of jumping.
-- * A jump of more than SNAP studs (a teleport, a respawn) snaps. The offset never exceeds MAX_OFFSET studs.
-- DARK until Studio check F1s (orchestrator, 9 Dec 04:2x): off unless this client's LocalPlayer carries the attribute
-- AsuraRootFollow = true, set in Play memory (a Player is never saved into the place). Off, FighterAnimations' gate
-- returns before anything starts and no joint is touched; switched off again, every body goes back to its root.
-- A fighter with an ActorPose writer is left out: ActorPose plants feet against the raw root, so an offset under it
-- would slide planted feet. Beyond RANGE studs from the camera a body goes back to its root.
local Follow = {}

Follow.SNAP = 30
Follow.MAX_OFFSET = 12
Follow.TRUST = 0.5
Follow.GUESS = 0.25
Follow.EASE = 0.1
Follow.TURN_EASE = 0.06
Follow.RANGE = 300
Follow.SWITCH = "AsuraRootFollow"
local SAMPLES = 8
local SPAN = 0.3 -- seconds of samples behind a sampled velocity
local MOVED = 1e-4
local live: any = nil -- the running follow, for drawnPosition

export type Track = {
	Times: { number },
	Frames: { CFrame },
	Last: CFrame?,
	LastAt: number,
	Fresh: boolean,
	Drawn: CFrame?,
	Target: Vector3?,
}

function Follow.track(): Track
	return { Times = {}, Frames = {}, Last = nil, LastAt = 0, Fresh = false, Drawn = nil, Target = nil }
end

local function same(a: CFrame, b: CFrame): boolean
	if (a.Position - b.Position).Magnitude > MOVED then
		return false
	end
	return a.LookVector:Dot(b.LookVector) > 1 - 1e-7 and a.UpVector:Dot(b.UpVector) > 1 - 1e-7
end

-- Record the root's frame as read at `now`. A changed frame is a new update; an unchanged one is not.
function Follow.push(t: Track, now: number, frame: CFrame)
	local last = t.Last
	if last and same(last, frame) then
		return
	end
	if last == nil or (frame.Position - last.Position).Magnitude > Follow.SNAP then
		table.clear(t.Times)
		table.clear(t.Frames)
		t.Drawn, t.Target = nil, nil
	end
	table.insert(t.Times, now)
	table.insert(t.Frames, frame)
	if #t.Times > SAMPLES then
		table.remove(t.Times, 1)
		table.remove(t.Frames, 1)
	end
	t.Last, t.LastAt, t.Fresh = frame, now, true
end

-- The velocity across the samples of the last SPAN seconds (an anchored root reports none of its own).
function Follow.sampled(t: Track): Vector3
	local n = #t.Times
	if n < 2 then
		return Vector3.zero
	end
	local newest = t.Times[n]
	local k = n - 1
	while k > 1 and newest - t.Times[k - 1] <= SPAN do
		k -= 1
	end
	local span = newest - t.Times[k]
	if span < 0.03 or span > SPAN + 0.1 then
		return Vector3.zero
	end
	return (t.Frames[n].Position - t.Frames[k].Position) / span
end

-- Where the root is now, by the last update and a velocity (`trusted` when replicated rather than sampled).
function Follow.predict(t: Track, now: number, velocity: Vector3, trusted: boolean): Vector3?
	local last = t.Last
	if not last then
		return nil
	end
	local limit = if trusted then Follow.TRUST else Follow.GUESS
	local e = math.max(0, now - t.LastAt)
	local k = if e <= limit then e else limit * math.max(0, 1 - (e - limit) / limit)
	return last.Position + velocity * k
end

-- One frame: the drawn frame moves with the prediction's own motion, then closes on it. An update's arrival moves the
-- prediction by a jump; that jump is not copied, only eased in.
function Follow.step(t: Track, now: number, dt: number, velocity: Vector3?): CFrame?
	local last = t.Last
	if not last then
		return nil
	end
	local trusted = velocity ~= nil
	local v = if velocity then velocity else Follow.sampled(t)
	local target = Follow.predict(t, now, v, trusted) :: Vector3
	local drawn = t.Drawn
	if not drawn or (drawn.Position - target).Magnitude > Follow.SNAP then
		t.Drawn, t.Target, t.Fresh = CFrame.new(target) * last.Rotation, target, false
		return t.Drawn
	end
	local previous = t.Target or target
	local motion = if t.Fresh then v * dt else target - previous
	local a = 1 - math.exp(-dt / Follow.EASE)
	local position = drawn.Position + motion
	position += (target - position) * a
	local turn = drawn.Rotation:Lerp(last.Rotation, 1 - math.exp(-dt / Follow.TURN_EASE))
	t.Drawn, t.Target, t.Fresh = CFrame.new(position) * turn, target, false
	return t.Drawn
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
	local self = { State = state, Bodies = {} :: { [Model]: Body }, Connection = nil :: RBXScriptConnection?, Skip = skip, Warned = false, Failed = false, Destroy = nil :: any, Release = nil :: any }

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
		local now = os.clock()
		dt = math.clamp(dt, 0, 0.1)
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
			local velocity = if root.Anchored then nil else root.AssemblyLinearVelocity
			local offset = Follow.offset(frame, Follow.step(b.Track, now, dt, velocity))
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
