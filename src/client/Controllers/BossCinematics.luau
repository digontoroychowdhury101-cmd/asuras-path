--!strict
local Workspace = game:GetService("Workspace")
local WorldState = require(script.Parent.WorldStateController)
local PlaybackScale = require(script.Parent.PlaybackScale)
local Cinematics = {}
local SLOW_MOTION = 0.25
-- With: a pair to frame together instead of Target alone (the Twin Sentinels' entry, M4-05); Spans caches their heights.
export type Shot = { Target: number, Start: number, Duration: number, From: CFrame, Finish: boolean, Span: number, With: { number }?,
	Spans: { [number]: number }? }
-- Framing grows with the actor (batch 11): a scale-3 Titan or a winged Wyrm is framed whole
-- instead of the camera sitting inside its body at the old fixed 14 studs.
function Cinematics.span(model: Model?): number
	if not model then return 6 end
	local ok, size = pcall(function() return model:GetExtentsSize() end)
	return if ok then math.clamp(math.max(size.Y, size.Z * 0.8), 6, 40) else 6
end
function Cinematics.begin(camera: Camera, state: WorldState.WorldState, id: number, duration: number, finish: boolean): Shot
	-- A finishing shot slows both bodies' clips through their playback owners, whichever clips they start during it.
	if finish then
		for _, entity in { state:Get(id), state:Own() } do
			if entity then PlaybackScale.request(entity.Model, "Finish", SLOW_MOTION, os.clock() + duration, true) end
		end
	end
	local entity = state:Get(id)
	return { Target = id, Start = os.clock(), Duration = duration, From = camera.CFrame, Finish = finish,
		Span = Cinematics.span(entity and entity.Model) }
end
-- Two fighters in one frame: the camera stands in front of the lead (Zhao), back far enough that both bodies,
-- head to foot, fit the 56-degree shot, and looks at the point between them. Returns (view, target).
function Cinematics.pairFrame(lead: CFrame, points: { Vector3 }, span: number): (Vector3, Vector3)
	local centre = Vector3.zero
	for _, p in points do centre += p end
	centre /= math.max(#points, 1)
	local far = 0
	for _, p in points do far = math.max(far, Vector3.new(p.X - centre.X, 0, p.Z - centre.Z).Magnitude) end
	local reach = math.max(span, far * 2 * 0.6 + span * 0.6)
	local target = centre + Vector3.new(0, span * 0.3, 0)
	local view = target + lead.LookVector * (reach * 1.4 + 6) - lead.RightVector * (reach * 0.25) + Vector3.new(0, span * 0.2 + 3.5, 0)
	return view, target
end
local function stepPair(shot: Shot, state: WorldState.WorldState, camera: Camera, elapsed: number): boolean
	local spans = shot.Spans or {}
	shot.Spans = spans
	local lead: CFrame? = nil
	local points, span = {}, 0
	for _, id in shot.With :: { number } do
		local member = state:Get(id)
		if member and member.Root and member.Root.Parent == member.Model and member.Root:IsDescendantOf(Workspace) then
			lead = lead or member.Root.CFrame
			spans[id] = spans[id] or Cinematics.span(member.Model)
			span = math.max(span, spans[id])
			table.insert(points, member.Root.Position)
		end
	end
	if not lead then camera.CFrame = shot.From; return true end -- neither has streamed in yet: hold where the player stood
	local view, target = Cinematics.pairFrame(lead, points, span)
	camera.CFrame = shot.From:Lerp(CFrame.lookAt(view, target), math.clamp(elapsed / 0.65, 0, 1))
	camera.Focus = CFrame.new(target)
	camera.FieldOfView = 56
	return true
end
function Cinematics.restore(shot: Shot?)
	if shot and shot.Finish then PlaybackScale.clear("Finish") end
end
function Cinematics.step(shot: Shot?, state: WorldState.WorldState, camera: Camera): boolean
	if not shot then return false end
	local elapsed = os.clock() - shot.Start
	local entity = state:Get(shot.Target)
	local own = state:Own()
	if shot.With and not shot.Finish then
		if elapsed >= shot.Duration or not own or not own.Snapshot or own.Snapshot.State == "KO" then Cinematics.restore(shot); return false end
		return stepPair(shot, state, camera, elapsed)
	end
	-- A target root that has left its model or the world (streamed out) ends the shot: neither the
	-- framing nor the finishing slow motion holds on where it was.
	if elapsed >= shot.Duration or not entity or not entity.Root or entity.Root.Parent ~= entity.Model
		or not entity.Root:IsDescendantOf(Workspace) or not own or not own.Snapshot or own.Snapshot.State == "KO" then
		Cinematics.restore(shot); return false
	end
	local span = shot.Span
	local target = entity.Root.Position + Vector3.new(0, span * 0.3, 0)
	local view = target + entity.Root.CFrame.LookVector * (span * 1.4 + 6) + entity.Root.CFrame.RightVector * (span * 0.55 + 3.5) + Vector3.new(0, span * 0.2 + 3.5, 0)
	local goal = CFrame.lookAt(view, target)
	camera.CFrame = shot.From:Lerp(goal, math.clamp(elapsed / 0.65, 0, 1))
	camera.Focus = CFrame.new(target)
	camera.FieldOfView = if shot.Finish then 46 else 56
	return true
end
return Cinematics
