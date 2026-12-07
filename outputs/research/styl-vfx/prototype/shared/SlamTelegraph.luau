--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Shared/SlamTelegraph
-- The contract both sides share for one boss ground slam: its phases in frames at 60 fps, the cue packet and the
-- hit rule. Every time is an offset from the cue's Start on the server clock (workspace:GetServerTimeNow()), so the
-- client's fill reaches the ring on the frame the server resolves the hit.
local Telegraph = {}

Telegraph.Fps = 60
-- BossEncounterRules.MinimumWarning is 0.65 s.
Telegraph.MinWindupFrames = 39
Telegraph.MaxFrames = 600
Telegraph.MaxRadius = 120
-- Ramps last at least EffectsPreference.MinRamp (0.35 s, 21 frames). Only the onset is quicker: the warning must show at once.
Telegraph.OnsetFrames = 6
Telegraph.CommitFrames = 21
Telegraph.WaveFrames = 18
Telegraph.CancelFrames = 9
-- A root this far outside the drawn edge is still struck, since the body reaches past the root.
Telegraph.HitGrace = 1
-- A root this high above the slam's ground point is clear of it. A standing R15 root sits about 3 studs up; a jump clears 6.
Telegraph.ClearHeight = 6
-- When a telegraph's anchor (the boss) leaves a client, streamed out or destroyed, the telegraph ends only for a player
-- more than this many studs beyond its edge: two seconds at the default WalkSpeed of 16. Nearer, the server can still
-- land the hit, so the warning stays.
Telegraph.AnchorReach = 32

export type Spec = { WindupFrames: number, ActiveFrames: number, RecoveryFrames: number, Radius: number }
export type Phase = "Windup" | "Active" | "Recovery" | "Done"
export type Sample = { Phase: Phase, Frame: number, Fill: number, Edge: number, Commit: number, Wave: number, Fade: number }
export type Marks = { Impact: number, ActiveEnd: number, Done: number }
-- `Anchored` says the server sent an anchor. A client that has streamed the anchor out receives it as nil.
export type Cue = { Id: number, X: number, Y: number, Z: number, Start: number, Spec: Spec, Element: string, Anchor: any, Anchored: boolean }

-- The prototype slam: 72 frames of warning (1.2 s), a 6-frame hit, 48 frames to punish.
Telegraph.GroundSlam = table.freeze({ WindupFrames = 72, ActiveFrames = 6, RecoveryFrames = 48, Radius = 18 })

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function wholeIn(value: any, low: number, high: number): boolean
	return finite(value) and value % 1 == 0 and value >= low and value <= high
end

function Telegraph.validate(spec: any): (boolean, string?)
	if type(spec) ~= "table" then
		return false, "spec must be a table"
	end
	if not wholeIn(spec.WindupFrames, Telegraph.MinWindupFrames, Telegraph.MaxFrames) then
		return false, string.format("WindupFrames must be a whole number from %d to %d", Telegraph.MinWindupFrames, Telegraph.MaxFrames)
	end
	if not wholeIn(spec.ActiveFrames, 1, Telegraph.MaxFrames) then
		return false, string.format("ActiveFrames must be a whole number from 1 to %d", Telegraph.MaxFrames)
	end
	if not wholeIn(spec.RecoveryFrames, 0, Telegraph.MaxFrames) then
		return false, string.format("RecoveryFrames must be a whole number from 0 to %d", Telegraph.MaxFrames)
	end
	if not finite(spec.Radius) or spec.Radius <= 0 or spec.Radius > Telegraph.MaxRadius then
		return false, string.format("Radius must be above 0 and at most %d studs", Telegraph.MaxRadius)
	end
	return true, nil
end

function Telegraph.marks(spec: Spec): Marks
	local activeEnd = spec.WindupFrames + spec.ActiveFrames
	return { Impact = spec.WindupFrames, ActiveEnd = activeEnd, Done = activeEnd + spec.RecoveryFrames }
end

function Telegraph.seconds(frames: number): number
	return frames / Telegraph.Fps
end

local function ease(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

-- `elapsed` is seconds since the cue's Start. It stays continuous, so a phone drawing at 30 fps also shows the full
-- fill on the impact time. A time within a millionth of a frame boundary counts as that boundary.
function Telegraph.sample(spec: Spec, elapsed: number): Sample
	local m = Telegraph.marks(spec)
	local f = elapsed * Telegraph.Fps
	local nearest = math.round(f)
	if math.abs(f - nearest) < 1e-6 then
		f = nearest
	end
	local phase: Phase = if f < m.Impact then "Windup" elseif f < m.ActiveEnd then "Active" elseif f < m.Done then "Recovery" else "Done"
	local fade = if spec.RecoveryFrames > 0 then ease((f - m.ActiveEnd) / spec.RecoveryFrames) elseif f >= m.ActiveEnd then 1 else 0
	local live = 1 - fade
	return {
		Phase = phase,
		Frame = math.floor(f),
		Fill = math.clamp(f / m.Impact, 0, 1),
		Edge = ease(f / Telegraph.OnsetFrames) * live,
		Commit = ease((f - m.Impact + Telegraph.CommitFrames) / Telegraph.CommitFrames) * live,
		Wave = if f < m.Impact then 0 else math.clamp((f - m.Impact) / Telegraph.WaveFrames, 0, 1),
		Fade = fade,
	}
end

-- A cancelled slam fades out over CancelFrames from `since` seconds after the cancel; the second value is true once it is gone.
function Telegraph.cancelled(sample: Sample, since: number): (Sample, boolean)
	local k = ease(since * Telegraph.Fps / Telegraph.CancelFrames)
	local out = table.clone(sample)
	out.Edge *= 1 - k
	out.Commit *= 1 - k
	out.Fade = math.max(out.Fade, k)
	return out, k >= 1
end

-- Flat distance test against the drawn radius plus `grace` studs.
function Telegraph.within(cue: Cue, x: number, z: number, grace: number): boolean
	local dx, dz = x - cue.X, z - cue.Z
	local reach = cue.Spec.Radius + grace
	return dx * dx + dz * dz <= reach * reach
end

-- The server's hit rule: inside the ring (with HitGrace) and not above ClearHeight.
function Telegraph.struck(cue: Cue, x: number, y: number, z: number): boolean
	return Telegraph.within(cue, x, z, Telegraph.HitGrace) and y - cue.Y <= Telegraph.ClearHeight
end

function Telegraph.cue(id: number, x: number, y: number, z: number, start: number, spec: Spec, element: string?, anchor: any): { [string]: any }
	return {
		Id = id,
		X = x,
		Y = y,
		Z = z,
		Start = start,
		Windup = spec.WindupFrames,
		Active = spec.ActiveFrames,
		Recovery = spec.RecoveryFrames,
		Radius = spec.Radius,
		Element = element or "Perilous",
		Anchor = anchor,
		Anchored = if anchor ~= nil then true else nil,
	}
end

-- Rebuilds and checks a cue from a remote packet. The sender is the server, but a malformed packet must still be
-- refused before anything is drawn.
function Telegraph.readCue(packet: any): (Cue?, string?)
	if type(packet) ~= "table" then
		return nil, "packet must be a table"
	end
	if not wholeIn(packet.Id, 1, 2 ^ 31) then
		return nil, "Id must be a positive whole number"
	end
	for _, key in { "X", "Y", "Z", "Start" } do
		if not finite(packet[key]) then
			return nil, key .. " must be a finite number"
		end
	end
	local spec = { WindupFrames = packet.Windup, ActiveFrames = packet.Active, RecoveryFrames = packet.Recovery, Radius = packet.Radius }
	local ok, why = Telegraph.validate(spec)
	if not ok then
		return nil, why
	end
	local element = packet.Element
	if element ~= nil and (type(element) ~= "string" or #element > 32) then
		return nil, "Element must be a string of at most 32 characters"
	end
	return {
		Id = packet.Id,
		X = packet.X,
		Y = packet.Y,
		Z = packet.Z,
		Start = packet.Start,
		Spec = table.freeze(spec) :: Spec,
		Element = if element then element else "Perilous",
		Anchor = packet.Anchor,
		Anchored = packet.Anchored == true or packet.Anchor ~= nil,
	}, nil
end

return table.freeze(Telegraph)
