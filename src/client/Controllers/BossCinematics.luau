--!strict
local Workspace = game:GetService("Workspace")
local WorldState = require(script.Parent.WorldStateController)
local PlaybackScale = require(script.Parent.PlaybackScale)
local Cinematics = {}
local SLOW_MOTION = 0.25
-- The finisher's blade goes in this long after it begins (its sound and stop land then too). Slowed
-- from the first frame, the clip never got there: his state ends at 1.1 s, 0.28 s into it. The blade strikes at full speed, then time slows.
local SLOW_FROM = WorldState.DeathblowLands
-- With: a pair to frame together instead of Target alone (the Twin Sentinels' entry, M4-05); Spans caches their heights.
-- Side: which side of the pair the lens took.
export type Shot = { Side: Vector3?, Target: number, Start: number, Duration: number, From: CFrame, Finish: boolean, Span: number, With: { number }?,
	Spans: { [number]: number }?, Partner: number?, Slowed: { [number]: boolean }?, Ease: { From: CFrame, Fov: number, Start: number }?,
	Scene: any?, -- Scene: an authored entrance that draws its own cuts (SkarnScene)
	Oath: boolean?, Hidden: { BasePart }? } -- Oath: the Twins' oath as one scene (oathFrame); Hidden: whoever stood between the lens and them, unseen until it ends
local EASE_TIME = 0.4 -- a pair framing learned mid-shot is eased into over this long (at least a third of a second)
-- Framing grows with the actor (batch 11): a scale-3 Titan or a winged Wyrm is framed whole
-- instead of the camera sitting inside its body at the old fixed 14 studs.
function Cinematics.span(model: Model?): number
	if not model then return 6 end
	local ok, size = pcall(function() return model:GetExtentsSize() end)
	return if ok then math.clamp(math.max(size.Y, size.Z * 0.8), 6, 40) else 6
end
-- R-02 (O-D12): BossDuo names the other Twin on the last body when both fell together (AsuraFinishPair), and the finish
-- then frames both. Only the server knows the fall was together, so a finish without the name frames its one body.
local PAIR_ATTRIBUTE = "AsuraFinishPair"
local function finishPartner(state: WorldState.WorldState, id: number): number?
	local entity = state:Get(id)
	local partner = if entity then entity.Model:GetAttribute(PAIR_ATTRIBUTE) else nil
	if type(partner) == "number" and partner ~= id and state:Get(partner) then return partner end
	return nil
end

-- A finishing shot slows the bodies' clips through their playback owners, whichever clips they play: the player's, the felled one's and
-- a paired Twin's, each once its body is in the client's world.
-- Whether the blade is in, by the felled one's own state: a shot may begin with the finisher (BossFinish) or only as the blade lands (a
-- mastered weapon's finish, MasteryEffects), or after the fall (both Twins at once). Without his state, by the shot's own clock.
local function struck(entity: any, now: number): boolean? -- nil when he is neither being finished nor down
	local s = entity and entity.Snapshot
	if not s then return nil end
	if s.State == "DeathblowVictim" then return (s.StateElapsed or 0) + (entity.Age or 0) + now - (entity.UpdatedAt or now) >= SLOW_FROM end
	return if s.State == "KO" then true else nil
end
local function bladeIn(shot: Shot, state: WorldState.WorldState): boolean
	local now = os.clock()
	if now - shot.Start >= SLOW_FROM then return true end
	if not struck(state:Get(shot.Target), now) then return false end
	return not shot.Partner or struck(state:Get(shot.Partner), now) ~= false -- one Twin is down, the blade may still be on its way to the other
end
local function slow(shot: Shot, state: WorldState.WorldState)
	if not shot.Finish or not bladeIn(shot, state) then return end
	local done = shot.Slowed or {}
	shot.Slowed = done
	local own = state:Own()
	for slot, entity in { [1] = state:Get(shot.Target), [2] = own, [3] = if shot.Partner then state:Get(shot.Partner) else nil } :: { [number]: any } do
		if not done[slot] then
			done[slot] = true
			PlaybackScale.request(entity.Model, "Finish", SLOW_MOTION, shot.Start + shot.Duration, true)
		end
	end
end

-- Pairs a finishing shot with its partner once the name is known: from the cue (begin's partner), or from the replicated
-- attribute, which can arrive after the cue. A name learned mid-shot (camera given) eases from the single framing.
local function attachPair(shot: Shot, state: WorldState.WorldState, camera: Camera?)
	if not shot.Finish then return end
	if not shot.With then
		local partner = finishPartner(state, shot.Target)
		if not partner then return end
		shot.With, shot.Partner = { shot.Target, partner }, partner
		if camera then shot.Ease = { From = camera.CFrame, Fov = camera.FieldOfView, Start = os.clock() } end
	end
end

-- partner: the other Twin of a shared finish, when the cue names it; the pair is framed from the first step.
function Cinematics.begin(camera: Camera, state: WorldState.WorldState, id: number, duration: number, finish: boolean, partner: number?): Shot
	local entity = state:Get(id)
	local shot: Shot = { Target = id, Start = os.clock(), Duration = duration, From = camera.CFrame, Finish = finish,
		Span = Cinematics.span(entity and entity.Model) }
	if finish and type(partner) == "number" and partner ~= id then shot.With, shot.Partner = { id, partner }, partner end
	attachPair(shot, state)
	return shot
end
-- The way out from the line through both, on the side of `toward`; `toward` itself when there is no such line. Level, one long.
function Cinematics.abreast(points: { Vector3 }, toward: Vector3): Vector3
	local line = if #points == 2 then (points[2] - points[1]) * Vector3.new(1, 0, 1) else Vector3.zero
	if line.Magnitude < 1 then
		local flat = toward * Vector3.new(1, 0, 1)
		return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	end
	local out = Vector3.new(-line.Z, 0, line.X).Unit
	return if out:Dot(toward) < 0 then -out else out
end
-- Two fighters in one frame: the camera stands square to the line between them, on the side the lead (Zhao) faces, as close as
-- both bodies, head to foot, still fit the 56-degree shot (any 4:3 to 21:9 screen), and looks at the point between them.
-- In front of the lead himself it stood behind the other one's back whenever both faced the player from one side (24 Dec, the
-- Bulwark hiding the light that crosses to Voss). Returns (view, target).
local function fits(camera: CFrame, points: { Vector3 }, span: number): boolean
	for _, p in points do
		for _, q in { p + Vector3.new(0, span * 0.75, 0), p - Vector3.new(0, 3, 0) } do
			local o = camera:PointToObjectSpace(q)
			local ahead = -o.Z
			if ahead <= 0 or math.atan(math.abs(o.X) / ahead) > math.rad(34) or math.atan(math.abs(o.Y) / ahead) > math.rad(23) then return false end
		end
	end
	return true
end
-- side: the way out chosen earlier in this shot, so the lens never changes sides.
function Cinematics.pairFrame(lead: CFrame, points: { Vector3 }, span: number, side: Vector3?): (Vector3, Vector3)
	local out = Cinematics.abreast(points, side or lead.LookVector)
	local lean = -out:Cross(Vector3.yAxis) -- towards the lead, whichever side of the other he stands
	if #points == 2 and lean:Dot(points[1] - points[2]) < 0 then lean = -lean end
	local centre = Vector3.zero
	for _, p in points do centre += p end
	centre /= math.max(#points, 1)
	local far = 0
	for _, p in points do far = math.max(far, Vector3.new(p.X - centre.X, 0, p.Z - centre.Z).Magnitude) end
	local reach = math.max(span, far * 2 * 0.6 + span * 0.6)
	local target = centre + Vector3.new(0, span * 0.3, 0)
	local function at(k: number): Vector3
		return target + out * (reach * k + 6) + lean * (reach * 0.25) + Vector3.new(0, span * 0.2 + 3.5, 0)
	end
	-- O-04: from the old wide distance, step in while both still fit; the wide framing left Zhao's face about 60 px tall.
	local view = at(1.4)
	for k = 1.35, 0.5, -0.05 do
		if not fits(CFrame.lookAt(at(k), target), points, span) then break end
		view = at(k)
	end
	return view, target
end
-- The oath's own frame: low and square to the two, as near as both bodies fit, their feet above the words at its foot, closing in a little as he
-- speaks. By their own heights, not their models' boxes: a glaive on the ground and the light in the air made those boxes so large that the brothers
-- stood small at the lower edge (film 730, 25 Dec). points, heights: the one who swears first. t: 0 to 1 through the scene.
local TALL, HALF = 7, math.tan(math.rad(28)) -- studs a fighter of scale 1 stands high; half the 56-degree picture, one stud ahead
local OATH = { Fill = 0.45, Eye = 0.42, Down = 0.045, Ease = 0.8, Hide = 0.35 } -- Fill: his share of the picture's height; Eye: the lens above the ground, in his heights
function Cinematics.oathFrame(points: { Vector3 }, heights: { number }, out: Vector3, aspect: number, t: number): (Vector3, Vector3)
	local centre = points[1]:Lerp(points[2], 0.5)
	local ground = points[1].Y - heights[1] * 3 / TALL
	local wide = ((points[2] - points[1]) * Vector3.new(1, 0, 1)).Magnitude / 2 + math.max(heights[1], heights[2]) * 0.55
	local tall = math.max(heights[1], heights[2] * 0.65) -- the fallen one kneels or lies
	local away = math.max(tall / (2 * HALF * OATH.Fill), wide / (HALF * math.clamp(aspect, 1.3, 2.4) * 0.92)) * (1.05 - 0.1 * math.clamp(t, 0, 1))
	local eye = Vector3.new(centre.X, ground + tall * OATH.Eye, centre.Z)
	return eye + out * away, eye - Vector3.new(0, away * OATH.Down, 0)
end
-- Whoever stands between the lens and the brothers: the player who felled one of them stands right there, hat first.
local function between(shot: Shot, state: WorldState.WorldState, view: Vector3, target: Vector3): { BasePart }
	local parts, out = {}, (view - target) * Vector3.new(1, 0, 1)
	for id, entity in state.Entities do
		local root = entity.Root
		if not root or table.find(shot.With :: { number }, id) then continue end
		local ahead = (root.Position - target):Dot(out.Unit)
		if ahead < -2 or ahead > out.Magnitude + 4 then continue end
		for _, d in entity.Model:GetDescendants() do if d:IsA("BasePart") then table.insert(parts, d) end end
	end
	return parts
end
-- How far the lens may stand from what it looks at before stone is in the way (fighters are not).
local function clear(state: WorldState.WorldState, target: Vector3, view: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local bodies = {}
	for _, entity in state.Entities do table.insert(bodies, entity.Model) end
	params.FilterDescendantsInstances = bodies
	if game:GetService("PhysicsService"):IsCollisionGroupRegistered("CameraProbe") then params.CollisionGroup = "CameraProbe" end -- world geometry only, as the follow camera's
	local hit = Workspace:Raycast(target, view - target, params)
	return if hit then hit.Distance else math.huge
end
-- The side for a whole shot, chosen as both are first there: the one the lead faces, or, when he looks along the line, the one
-- the player already watches from; the other if stone stands in the way of that one and not of the other.
local function chooseSide(shot: Shot, state: WorldState.WorldState, lead: CFrame, points: { Vector3 }, span: number): Vector3
	local from = (shot.From.Position - points[1]:Lerp(points[2], 0.5)) * Vector3.new(1, 0, 1)
	local look = lead.LookVector * Vector3.new(1, 0, 1)
	local side = Cinematics.abreast(points, look + (if from.Magnitude > 1 then from.Unit * 0.35 else Vector3.zero))
	local function open(way: Vector3): boolean
		local view, target = Cinematics.pairFrame(lead, points, span, way)
		return clear(state, target, view) >= (view - target).Magnitude
	end
	return if open(side) or not open(-side) then side else -side
end
local function stepPair(shot: Shot, state: WorldState.WorldState, camera: Camera, elapsed: number): boolean
	local spans = shot.Spans or {}
	shot.Spans = spans
	local lead: CFrame? = nil
	local points, heights, span = {}, {}, 0
	for _, id in shot.With :: { number } do
		local member = state:Get(id)
		if member and member.Root and member.Root.Parent == member.Model and member.Root:IsDescendantOf(Workspace) then
			lead = lead or member.Root.CFrame
			spans[id] = spans[id] or Cinematics.span(member.Model)
			span = math.max(span, spans[id])
			table.insert(points, member.Root.Position)
			table.insert(heights, if shot.Oath then member.Model:GetScale() * TALL else 0)
		end
	end
	if not lead then camera.CFrame = shot.From; return true end -- neither has streamed in yet: hold where the player stood
	if #points == 2 then shot.Side = if shot.Side then Cinematics.abreast(points, shot.Side) else chooseSide(shot, state, lead, points, span) end
	local view, target = Cinematics.pairFrame(lead, points, span, shot.Side)
	if shot.Oath and #points == 2 then
		local size = (camera :: any).ViewportSize
		view, target = Cinematics.oathFrame(points, heights, shot.Side :: Vector3, if size and size.Y > 0 then size.X / size.Y else 16 / 9, elapsed / shot.Duration)
		shot.Hidden = shot.Hidden or between(shot, state, view, target)
		for _, part in shot.Hidden :: { BasePart } do part.LocalTransparencyModifier = math.min(elapsed / OATH.Hide, 1) end
	end
	local room = clear(state, target, view)
	if room < (view - target).Magnitude then view = target + (view - target).Unit * math.max(room - 1, 3) end -- both sides built up: closer, never in the wall
	local ease = shot.Ease
	if ease then
		-- Learned late: glide from where the single framing left the camera, in place and lens, never in one step.
		local t = math.clamp((os.clock() - ease.Start) / EASE_TIME, 0, 1)
		camera.CFrame = ease.From:Lerp(CFrame.lookAt(view, target), t)
		camera.FieldOfView = ease.Fov + (56 - ease.Fov) * t
	else
		local t = math.clamp(elapsed / (if shot.Oath then OATH.Ease else 0.65), 0, 1)
		camera.CFrame = shot.From:Lerp(CFrame.lookAt(view, target), if shot.Oath then t * t * (3 - 2 * t) else t)
		camera.FieldOfView = 56
	end
	camera.Focus = CFrame.new(target)
	return true
end
function Cinematics.restore(shot: Shot?)
	if shot and shot.Finish then PlaybackScale.clear("Finish") end
	if shot and shot.Hidden then
		for _, part in shot.Hidden do part.LocalTransparencyModifier = 0 end
		shot.Hidden = nil
	end
end
function Cinematics.step(shot: Shot?, state: WorldState.WorldState, camera: Camera): boolean
	if not shot then return false end
	local elapsed = os.clock() - shot.Start
	local entity = state:Get(shot.Target)
	local own = state:Own()
	if shot.Scene then
		if elapsed >= shot.Duration or not own or not own.Snapshot or own.Snapshot.State == "KO" then return false end
		shot.Scene:frame(camera)
		return true
	end
	attachPair(shot, state, camera)
	slow(shot, state)
	if shot.With then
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
