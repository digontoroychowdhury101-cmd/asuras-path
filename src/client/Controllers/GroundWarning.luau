--!strict
-- A boss's coming blow, warned in the ground itself: a stain, crawling lightning or splitting stone, by who is striking.
-- It is drawn where the server will measure the hit (BossAttackService.strike): round the boss for a cut, a sweep or a grab,
-- a cut only over the arc he faces, a lane for a charge. It stands at its true size from the first frame; the damage works
-- in from there as the blow nears, and it is brightest just before it lands.
-- Off until Workspace.AsuraNewWarnings is true; BossEffects then hands its warnings here. Looks only: no hit, no timing.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Comfort = require(Shared.EffectsPreference)
local Fx = require(script.Parent.SpellFx)
local Surfaces = require(script.Parent.CombatSurfaces)
local Ground = {}

type Joint = { P: Vector3, T: Vector3, N: Vector3 } -- a place on the outline, the way it runs, and outward
type Piece = { A: Joint, B: Joint, Pull: number, Round: number? } -- Round: the radius of an arc piece
-- Fill: how much of a patch's half-width its picture really covers, so a patch can sit right against the edge.
type Look = { Edge: Color3, Body: Color3, Blot: string, Tone: Color3, Size: number, Fill: number, Glow: Color3?, Bolts: boolean?, Wet: boolean?, Loose: boolean?, Lit: boolean? } -- a wave of it has no stones: Wet splashes, Loose is dust off the floor, Lit is ash with its own light in it
type Spot = { Host: Attachment, Due: number, Size: number }

local rgb, seq, TEX = Color3.fromRGB, Fx.seq, Fx.TEX
local RAMP, LATE, FADE = 0.4, 0.5, 0.3 -- seconds: fading in, the last brightening, clearing after the blow
local FINALE = 0.6 -- a phase's Once move: its edge turns white this long before contact (BossEffects)
local LANE = 5 -- a charge strikes this far either side of its line (BossEffects.CHARGE_REACH)
local LIFT = 0.15
local STONES, HOSTS = 44, 7 -- of a shock wave: stones up at one time, and the points its dirt is thrown from in turn
local NEAR_CLEAR, NEAR_FULL = 3, 14 -- a wave fades out this close to the camera (BossEffects)
local STAINED = 2.1 -- how far each patch of stain overlaps the next
local OUTWARD = 26 -- studs a wave or a landing splits the ground round its middle
local AROUND = 34 -- a hazard far wider than this is broken only this far round the watcher

-- Dark red light over ash, never blood: young children play this too.
local STAIN: Look = { Lit = true, Edge = rgb(212, 50, 36), Body = rgb(46, 40, 42), Blot = TEX.Smoke, Tone = rgb(22, 20, 22), Size = 1, Fill = 0.38 }
local LOOKS: { [string]: Look } = {
	Lightning = { Edge = rgb(255, 224, 130), Body = rgb(64, 52, 26), Blot = TEX.Smoke, Tone = rgb(30, 26, 20), Size = 0.9, Fill = 0.38, Bolts = true },
	Thunder = { Edge = rgb(226, 230, 236), Body = rgb(16, 18, 24), Blot = TEX.Smoke, Tone = rgb(10, 11, 15), Size = 0.9, Fill = 0.38, Bolts = true },
	Iron = { Edge = rgb(222, 150, 74), Body = rgb(46, 36, 28), Blot = TEX.Crack, Tone = rgb(12, 10, 9), Size = 2, Fill = 0.3, Glow = rgb(255, 146, 58) },
	Magma = { Edge = rgb(255, 150, 70), Body = rgb(60, 22, 10), Blot = TEX.Crack, Tone = rgb(14, 8, 6), Size = 2, Fill = 0.3, Glow = rgb(255, 118, 40) },
	Frost = { Edge = rgb(168, 204, 220), Body = rgb(84, 112, 128), Blot = TEX.Crack, Tone = rgb(20, 28, 36), Size = 2, Fill = 0.3, Glow = rgb(136, 158, 168) },
	Void = { Edge = rgb(150, 84, 214), Body = rgb(40, 16, 62), Blot = TEX.Smoke, Tone = rgb(26, 10, 40), Size = 1, Fill = 0.38 },
}
LOOKS.Earth = LOOKS.Iron
LOOKS.Gust = { Loose = true, Edge = rgb(214, 217, 222), Body = rgb(128, 128, 128), Blot = TEX.Smoke, Tone = rgb(58, 58, 62), Size = 1.2, Fill = 0.38 } -- grit off a wing
LOOKS.Blood = { Lit = true, Edge = rgb(232, 88, 58), Body = rgb(54, 46, 48), Blot = TEX.Smoke, Tone = rgb(24, 21, 23), Size = 1, Fill = 0.38 } -- the same, with a paler lip than his blade and his red-lit floor
LOOKS.Water = { Wet = true, Edge = rgb(196, 210, 208), Body = rgb(74, 92, 90), Blot = TEX.Smoke, Tone = rgb(30, 38, 38), Size = 1, Fill = 0.38 } -- the lake, thrown by his cuts
-- The ice of Drust's court splits, lit red from below.
local ICE: Look = { Edge = rgb(214, 48, 40), Body = rgb(70, 14, 18), Blot = TEX.Crack, Tone = rgb(26, 12, 16), Size = 2, Fill = 0.3, Glow = rgb(255, 62, 40) }

function Ground.on(): boolean
	return Workspace:GetAttribute("AsuraNewWarnings") == true
end

local function smooth(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Outlines, in the carrier's own space: its front (-Z) is the way the boss faces.
local function round(at: Vector3, radius: number, a: number): Joint
	local out = Vector3.new(math.sin(a), 0, -math.cos(a))
	return { P = at + out * radius, T = Vector3.new(math.cos(a), 0, math.sin(a)), N = out }
end
local function arc(into: { Piece }, at: Vector3, radius: number, from: number, sweep: number)
	local n = math.clamp(math.ceil(radius * sweep / 6), math.ceil(sweep / (math.pi / 4) - 1e-6), 40)
	for i = 1, n do
		table.insert(into, { A = round(at, radius, from + sweep * (i - 1) / n), B = round(at, radius, from + sweep * i / n), Pull = radius * 4 / 3 * math.tan(sweep / n / 4), Round = radius })
	end
end
local function side(into: { Piece }, from: Vector3, to: Vector3, out: Vector3)
	local way = (to - from).Unit
	local n = math.max(1, math.ceil((to - from).Magnitude / 6))
	for i = 1, n do
		table.insert(into, { A = { P = from:Lerp(to, (i - 1) / n), T = way, N = out }, B = { P = from:Lerp(to, i / n), T = way, N = out }, Pull = (to - from).Magnitude / n / 3 })
	end
end
function Ground.sector(radius: number, degrees: number): { Piece }
	local out: { Piece } = {}
	if degrees >= 360 then arc(out, Vector3.zero, radius, 0, 2 * math.pi); return out end
	local half = math.rad(degrees) / 2
	arc(out, Vector3.zero, radius, -half, 2 * half)
	for _, s in { -1, 1 } do
		local tip = round(Vector3.zero, radius, s * half)
		side(out, Vector3.zero, tip.P, tip.T * s)
	end
	return out
end
-- Everything within `reach` of the line running `length` forward from the carrier.
function Ground.capsule(length: number, reach: number): { Piece }
	local out: { Piece } = {}
	arc(out, Vector3.new(0, 0, -length), reach, -math.pi / 2, math.pi)
	arc(out, Vector3.zero, reach, math.pi / 2, math.pi)
	if length > 0.5 then
		for _, s in { -1, 1 } do side(out, Vector3.new(s * reach, 0, 0), Vector3.new(s * reach, 0, -length), Vector3.new(s, 0, 0)) end
	end
	return out
end

local function strip(root: Part, name: string, a: Attachment, b: Attachment, texture: string, color: Color3, light: number, w0: number, w1: number, pull: number): Beam
	local s = Instance.new("Beam")
	s.Name, s.Attachment0, s.Attachment1, s.Texture, s.Color = name, a, b, texture, ColorSequence.new(color)
	s.TextureMode, s.TextureLength, s.TextureSpeed, s.Segments, s.FaceCamera = Enum.TextureMode.Stretch, 1, 0, 8, false
	s.LightEmission, s.LightInfluence, s.Width0, s.Width1, s.CurveSize0, s.CurveSize1 = light, if light > 0 then 0 else 0.5, w0, w1, pull, pull
	s.Transparency = NumberSequence.new(1)
	s.Parent = root
	return s
end

-- The unseen part every strip and patch of one effect hangs from.
local function carrier(at: CFrame): Part
	local root = Instance.new("Part")
	root.Name, root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = "GroundWarning", true, false, false, false, false
	root.Transparency, root.Size, root.CFrame = 1, Vector3.one * 0.1, at + Vector3.yAxis * LIFT
	return root
end

-- Lays one warning down until `impact`.
-- `flow`: "along" tears down a charge's `reach`; "out" splits the ground from the middle; "all" breaks the whole ground
-- within `reach` at once and holds it (a hazard already burning, no blow to come); nil works in from the edge.
-- Nothing here is a clean shape (creator's rule): the edge is a brush stroke, heavy on one side and dry on the other,
-- and every tear, patch and fork has its own size, place and time. All of it lies on or inside the true edge.
local function lay(at: CFrame, pieces: { Piece }, look: Look, impact: number, finale: boolean, flow: string?, reach: number, track: (Part) -> (), shadow: boolean?): Part
	local start = Workspace:GetServerTimeNow()
	local total = math.max(impact - start, 0.1)
	local root = carrier(at)
	root.Parent = Workspace.CurrentCamera -- before any patch is emitted: an emitter outside the world drops what it is told to emit
	track(root)
	local random = Random.new(math.floor(start * 1000) % 100000)
	local perimeter = 0
	for _, p in pieces do perimeter += (p.B.P - p.A.P).Magnitude end
	local span = if flow == "along" then LANE else math.max(4, perimeter / 6)
	local depth = math.clamp(span * 0.4, 1.8, 7) -- how far the stain's sheet reaches in from the edge
	-- The floor under a place on the outline, so a warning that stays put lies on uneven ground.
	local heights: { [number]: number } = {} -- one ray to a 3-stud square of floor
	local function floor(p: Vector3): Vector3
		local cell = math.floor(p.X / 3) * 4096 + math.floor(p.Z / 3)
		local y = heights[cell]
		if not y then
			local w = at * p
			local hit = Surfaces.ground(root, w + Vector3.yAxis * 2)
			local body = if hit and hit.Instance then hit.Instance:FindFirstAncestorOfClass("Model") else nil
			if body and (body:FindFirstChildOfClass("Humanoid") or body:FindFirstChildOfClass("AnimationController")) then hit = nil end -- someone stands there
			y = if hit and math.abs(hit.Position.Y - w.Y) < 5 then hit.Position.Y - w.Y else 0
			heights[cell] = y
		end
		return Vector3.new(p.X, y, p.Z)
	end
	local function spot(p: Vector3, up: number): Attachment
		local h = Instance.new("Attachment")
		h.Position, h.Parent = floor(p) + Vector3.yAxis * up, root
		return h
	end
	-- How hard the brush pressed at `u` (0..1 round the outline): one heavy side, one dry side, broken in between.
	local turn, second, third = random:NextNumber(), random:NextNumber(), random:NextNumber()
	local function press(u: number): number
		local k = 0.42 + 0.34 * math.sin(2 * math.pi * (u + turn)) + 0.24 * math.sin(2 * math.pi * (3 * u + second)) + 0.18 * math.sin(2 * math.pi * (8 * u + third))
		return math.clamp(k, 0, 1)
	end
	local function wander(u: number): number -- how far the stroke strays in from the true edge
		return math.clamp(span * 0.07, 0.35, 1.8) * (1 + math.sin(2 * math.pi * (5 * u + third)) * 0.6 + math.sin(2 * math.pi * (11 * u + turn)) * 0.4)
	end
	local function joint(j: Joint, inset: number, up: number): Attachment
		local h = spot(j.P - j.N * inset, up)
		h.CFrame = CFrame.fromMatrix(h.Position, j.T, -j.N) -- -N: the torn sheet's bright side faces out
		return h
	end

	local strokes: { { Beam: Beam, A: number, B: number, Body: boolean } } = {}
	local line = math.clamp(span * 0.15, 1.4, 5.5)
	local run = 0
	local places: { { P: Vector3, N: Vector3, T: Vector3, U: number, Round: number? } } = {}
	for _, p in pieces do
		local u0 = run / perimeter
		run += (p.B.P - p.A.P).Magnitude
		local u1 = run / perimeter
		local soft = if p.Round then 1 else 0.55 -- the straight sides of a cut or a lane stay the faintest
		local a, b = press(u0) * soft, press(u1) * soft
		local i0, i1 = wander(u0), wander(u1)
		local tight = if p.Round then math.max(0, (p.Round - i0) / p.Round) else 1
		local w0, w1 = line * (0.12 + 1.9 * a ^ 1.4), line * (0.12 + 1.9 * b ^ 1.4) -- the heavy side bears down, the dry side only marks the reach
		if look.Bolts then w0, w1 = w0 * 1.6, w1 * 1.6 end
		table.insert(strokes, { Beam = strip(root, "Edge", joint(p.A, i0 + w0 * 0.3, 0.02), joint(p.B, i1 + w1 * 0.3, 0.02), if look.Bolts then TEX.Bolt[random:NextInteger(1, 3)] else TEX.Streak, look.Edge, 0.5, w0, w1, p.Pull * tight), A = a, B = b, Body = false })
		local d0, d1 = depth * (0.35 + 1.1 * a), depth * (0.35 + 1.1 * b)
		table.insert(strokes, { Beam = strip(root, "Sheet", joint(p.A, i0 + d0 * 0.38, -0.03), joint(p.B, i1 + d1 * 0.38, -0.03), TEX.Streak, look.Body, 0, d0, d1, p.Pull * tight), A = a, B = b, Body = true })
		table.insert(places, { P = p.A.P, N = p.A.N, T = p.A.T, U = u0, Round = p.Round })
	end
	-- A place just inside the edge, oftener on the heavy side.
	local function pick(): any
		local best = places[random:NextInteger(1, #places)]
		local other = places[random:NextInteger(1, #places)]
		return if press(other.U) > press(best.U) then other else best
	end

	local camera = Workspace.CurrentCamera
	local middle = if flow == "all" and camera then at:PointToObjectSpace(camera.CFrame.Position + camera.CFrame.LookVector * 20) else Vector3.zero
	middle = Vector3.new(middle.X, 0, middle.Z)
	-- Tears: long tapering rips dragged in from the edge, all leaning the way the blow turns. Stone and ice split instead:
	-- jagged fissures that run between the cracks, the light showing inside the longer ones.
	local tears: { { Beam: Beam, End: Attachment, Turn: CFrame, From: Vector3, To: Vector3, Due: number, Light: number, Loose: boolean } } = {}
	local lean = if random:NextNumber() < 0.5 then -1 else 1
	for i = 1, Fx.count(if look.Glow then 20 elseif flow == "along" then 9 else 13) do
		local e = pick()
		local within = if e.Round then e.Round else LANE * 2
		local from, way, far = e.P - e.N * wander(e.U), (e.T * lean * random:NextNumber(0.5, 1.5) - e.N).Unit, within * random:NextNumber(0.18, 0.62)
		if flow == "along" then way = (Vector3.new(0, 0, -1.6) - e.N * random:NextNumber(0.2, 0.7)).Unit end
		if flow == "out" or flow == "all" then
			local open = math.min(reach, if flow == "all" then AROUND else OUTWARD)
			local turned = CFrame.Angles(0, i * 2.399963 + random:NextNumber(-0.5, 0.5), 0).LookVector
			from = (if flow == "all" then middle else Vector3.zero) + turned * open * random:NextNumber(0, 0.55)
			way, far = (turned + Vector3.new(-turned.Z, 0, turned.X) * random:NextNumber(-0.7, 0.7)).Unit, math.min(open * random:NextNumber(0.2, 0.42), if look.Glow then math.huge else random:NextNumber(7, 15))
			if (from + way * far).Magnitude > reach then continue end
		end
		local a, b = spot(from, 0.03 + i * 0.002), spot(from + way * far, 0.03 + i * 0.002)
		local across = Vector3.new(-way.Z, 0, way.X)
		a.CFrame, b.CFrame = CFrame.fromMatrix(a.Position, way, across), CFrame.fromMatrix(b.Position, (way + across * random:NextNumber(-0.5, 0.5)).Unit, across)
		local loose = not look.Glow and (flow == "out" or flow == "all") -- it starts in open floor, so it fades in and hooks round: a straight one reads as a bar
		if loose then
			local hook = lean * random:NextNumber(0.5, 1.1)
			a.CFrame, b.CFrame = CFrame.fromMatrix(a.Position, (way + across * hook).Unit, across), CFrame.fromMatrix(b.Position, (way - across * hook).Unit, across)
		end
		local due = if flow == "along" then math.clamp((LANE - from.Z) / (reach + 2 * LANE), 0, 0.85) elseif flow == "all" then 0 elseif flow == "out" then math.clamp(from.Magnitude / OUTWARD, 0, 0.7) else random:NextNumber(0, 0.55)
		local function tear(texture: string, color: Color3, light: number, wide: number, strength: number)
			table.insert(tears, { Beam = strip(root, "Tear", a, b, texture, color, light, wide, wide * 0.12, far * 0.33), End = b, Turn = b.CFrame.Rotation, From = a.Position, To = b.Position, Due = due, Light = strength, Loose = loose })
		end
		if look.Glow then
			local wide, crack = random:NextNumber(1.6, 4.6), TEX.Bolt[random:NextInteger(1, 3)]
			tear(crack, look.Tone, 0, wide * 1.5, 1)
			if i % 3 ~= 0 then tear(crack, look.Glow, 0.8, wide * 0.8, 0.75) end
		else
			local wide = random:NextNumber(0.5, 1.6) * math.clamp(span * 0.12, 0.8, 2)
			if loose then wide = math.min(wide, far * 0.09) end
			tear(TEX.Streak, if i % 3 == 0 then look.Edge else look.Body:Lerp(look.Edge, 0.25), if i % 3 == 0 then 0.4 else 0, wide * 2, 1)
		end
	end

	-- Forks of lightning, thrown afresh on every beat: down the middle of a lane and out to its true sides, or in from an edge.
	local forks: { { Beam: Beam, A: Attachment, B: Attachment, Beat: number, Phase: number } } = {}
	if look.Bolts then
		for i = 1, Fx.count(if flow == "along" then 11 else math.floor(9 * math.clamp(span / 14, 1, 2))) do
			local a, b = spot(Vector3.zero, 0.05), spot(Vector3.zero, 0.05)
			table.insert(forks, { Beam = strip(root, "Fork", a, b, TEX.Bolt[i % 3 + 1], if i % 2 == 0 then look.Edge else look.Edge:Lerp(Color3.new(1, 1, 1), 0.6), 1, 1, 1, 0), A = a, B = b, Beat = -1, Phase = i * 0.381966 })
		end
	end
	local function throw(f: any, i: number, grow: number)
		local from: Vector3, to: Vector3
		if flow == "along" then
			local front = math.max(0.12, grow) * (reach + LANE)
			local z = -front * random:NextNumber(0, 0.85)
			from = Vector3.new(random:NextNumber(-1.8, 1.8), 0, z)
			if i % 3 == 0 then to = Vector3.new((if random:NextNumber() < 0.5 then -1 else 1) * LANE * random:NextNumber(0.7, 0.98), 0, z - random:NextNumber(1, 5))
			else to = Vector3.new(random:NextNumber(-2.6, 2.6), 0, math.max(-(reach + LANE * 0.8), z - random:NextNumber(5, 10))) end
			to = Vector3.new(to.X, 0, math.max(to.Z, -(reach + LANE * 0.4)))
		else
			local e = pick()
			from = e.P - e.N * 0.3
			to = from + (e.T * random:NextNumber(-1.4, 1.4) - e.N).Unit * random:NextNumber(3, 9) * math.clamp(span / 12, 1, 2.6)
		end
		local way = Fx.flatUnit(to - from, Vector3.zAxis)
		local side, up = Vector3.new(-way.Z, 0, way.X), Vector3.yAxis * f.A.Position.Y
		from, to = Vector3.new(from.X, 0, from.Z) + up, Vector3.new(to.X, 0, to.Z) + up
		f.A.CFrame, f.B.CFrame = CFrame.fromMatrix(from, way, side), CFrame.fromMatrix(to, way, side)
		local wide = random:NextNumber(1.4, 3.6) * (if flow == "along" then 1 else math.clamp(span / 14, 1, 2))
		f.Beam.Width0, f.Beam.Width1 = wide, wide * 0.45
		f.Beam.CurveSize0, f.Beam.CurveSize1 = random:NextNumber(-2, 2), random:NextNumber(-2, 2)
	end

	-- Patches of damage: ragged along the edge first, then further in.
	local spots: { Spot } = {}
	local base = (if flow == "all" then 6.5 else math.clamp(span * 0.3, 2.2, if flow == "out" then 4.4 else 5.5)) * look.Size
	local count = if look.Glow then math.clamp(math.floor(perimeter / 3), 12, 34) else math.clamp(math.floor(perimeter / 2.2), 14, 56)
	for i = 1, Fx.count(count) do
		local e = pick()
		local rim = i % 5 < (if flow == "out" then 1 else 3)
		local size = math.min(13, base * (if look.Glow then (if i % 7 == 2 then random:NextNumber(1.7, 2.3) else random:NextNumber(0.4, 1.1)) else random:NextNumber(0.5, 1.2) * (if rim then 0.8 else 1.3)))
		local p, due = e.P, 0
		if flow == "all" then -- strewn round the watcher, wherever the hazard reaches
			local a = i * 2.399963 + random:NextNumber(-0.4, 0.4)
			p = middle + Vector3.new(math.sin(a), 0, math.cos(a)) * math.min(reach, AROUND) * math.sqrt((i - random:NextNumber()) / count)
			if p.Magnitude > reach - size * look.Fill then continue end
		elseif flow == "out" and not rim then
			local far = random:NextNumber() ^ (if size > base * 1.5 then 2 else 0.8) * math.min(OUTWARD, (e.Round or span) * 0.8)
			p, due = e.N * far, far / OUTWARD * 0.7
		else
			local far = if rim then 0 else random:NextNumber()
			p -= e.N * math.min(wander(e.U) + size * look.Fill + far * depth * 1.6, if e.Round then e.Round * 0.8 else span)
			due = if flow == "along" then math.clamp((LANE - p.Z) / (reach + 2 * LANE), 0, 1) * 0.8 elseif rim then random:NextNumber(0, 0.3) else 0.25 + far * 0.5
		end
		table.insert(spots, { Host = spot(p, 0.02 + i * 0.0015), Due = due, Size = size })
	end
	table.sort(spots, function(a, b) return a.Due < b.Due end)
	-- Under all of it the whole struck ground is stained from the first moment, thick here and thin there, so the danger
	-- reads as a place and not as a line round one. On ground too wide to stain, only as far as AROUND from the watcher.
	local far = if flow == "along" then reach + 2 * LANE else reach
	local core = if flow == "along" then Vector3.new(0, 0, -reach / 2) else Vector3.zero
	local wide = far > AROUND and flow ~= "along" and camera ~= nil
	local function watched(): Vector3
		local seen = at:PointToObjectSpace((camera :: Camera).CFrame.Position + (camera :: Camera).CFrame.LookVector * 20)
		return Vector3.new(seen.X, 0, seen.Z)
	end
	if wide then core, far = watched(), AROUND end
	local function within(p: Vector3): boolean
		local crossings = 0
		for _, e in pieces do
			local a, b = e.A.P, e.B.P
			if (a.Z > p.Z) ~= (b.Z > p.Z) and p.X < a.X + (p.Z - a.Z) / (b.Z - a.Z) * (b.X - a.X) then crossings += 1 end
		end
		return crossings % 2 == 1
	end
	local wideX = if flow == "along" then LANE * 2 else far * 2
	local gap = math.max(2.6, math.sqrt(wideX * (if flow == "along" then far else far * 2) / Fx.count(64)))
	local stain, grime = look.Body:Lerp(look.Edge, if look == LOOKS.Thunder then 0.04 elseif look == LOOKS.Void then 0.12 else 0.3), gap * STAINED -- Skarn's crown is pale stone: his ground goes dark under the crackle
	local done: { [number]: boolean } = {}
	local function stainRound(middle: Vector3, left: number)
		local reachX, reachZ = wideX / 2, if flow == "along" then far / 2 else far
		for i = math.floor((middle.X - reachX) / gap), math.floor((middle.X + reachX) / gap) do
			for j = math.floor((middle.Z - reachZ) / gap), math.floor((middle.Z + reachZ) / gap) do
				if done[i * 4096 + j] then continue end
				done[i * 4096 + j] = true
				local p = Vector3.new((i + 0.5 + random:NextNumber(-0.4, 0.4)) * gap, 0, (j + 0.5 + random:NextNumber(-0.4, 0.4)) * gap)
				local size = grime * random:NextNumber(0.75, 1.25)
				local r0 = size * 0.36
				if not (within(p + Vector3.new(r0, 0, 0)) and within(p - Vector3.new(r0, 0, 0)) and within(p + Vector3.new(0, 0, r0)) and within(p - Vector3.new(0, 0, r0))) then continue end
				local thick, lasts = random:NextNumber(0.3, 0.62), left + FADE
				local full = math.min(0.4, Comfort.MinRamp / lasts)
				Fx.mark(spot(p, random:NextNumber(-0.08, -0.02)), TEX.Smoke, stain, seq({ { 0, size * 0.85 }, { 1, size } }), lasts,
					seq({ { 0, 1 }, { full, 1 - thick * 0.7 }, { math.max(full + 0.01, 1 - FADE / lasts), 1 - thick }, { 1, 1 } }), 0.12).LockedToPart = true
			end
		end
	end
	stainRound(core, total)
	if shadow then -- he is overhead: his shadow closes on the mark, no rounder than he is
		for i = 1, 3 do
			local h = spot(Vector3.new(random:NextNumber(-3, 3), 0, random:NextNumber(-3, 3)), 0.12 + i * 0.01)
			Fx.mark(h, TEX.Smoke, Color3.new(), seq({ { 0, 40 - i * 7 }, { 1, 19 - i * 3 } }), total, seq({ { 0, 1 }, { 0.3, 0.8 }, { 1, 0.35 } }))
		end
	end
	local nextSpot = 1
	local seen = -1
	local link: RBXScriptConnection
	local function update()
		local now = Workspace:GetServerTimeNow()
		local left = impact - now
		if left <= -FADE or not root.Parent then
			link:Disconnect()
			root:Destroy()
			return
		end
		if wide and left > 0.5 then -- a watcher who runs keeps stained ground round him
			local now = watched()
			if (now - core).Magnitude > gap * 2 then core = now; stainRound(core, left) end
		end
		local grow = if flow == "all" then 1 else math.clamp(1 - left / total, 0, 1)
		local shown = smooth((now - start) / math.min(RAMP, total / 2)) * (if left < 0 then smooth(1 + left / FADE) else 1)
		local late = if flow == "all" then 0 else smooth(1 - left / LATE)
		local mark = math.floor((shown + grow) * 20 + late * 10)
		if mark ~= seen then
			seen = mark
			local white = if finale and left < FINALE then ColorSequence.new(look.Edge:Lerp(Color3.new(1, 1, 1), smooth(1 - left / FINALE))) else nil
			for _, s in strokes do
				local o = if s.Body then shown * (0.4 + 0.5 * grow) else Comfort.flash(shown * (0.4 + 0.6 * late))
				-- the dry side is never quite gone, so the reach can still be read there as the blow lands
				local least = if s.Body then 0.3 else (if look.Bolts then 0.3 else 0.12) + 0.2 * late
				s.Beam.Transparency = seq({ { 0, 1 - o * math.max(least, s.A) }, { 1, 1 - o * math.max(least, s.B) } })
				if white and not s.Body then s.Beam.Color = white end
			end
			for _, s in tears do
				local k = smooth((grow - s.Due) / 0.4)
				s.End.CFrame = s.Turn + s.From:Lerp(s.To, math.max(k, 0.02))
				local o = shown * math.min(1, k * 2) * (0.65 + 0.3 * late) * s.Light
				if s.Light < 1 then o = Comfort.flash(o) end
				s.Beam.Transparency = if s.Loose then seq({ { 0, 1 }, { 0.4, 1 - o }, { 0.7, 1 - o * 0.7 }, { 1, 1 } }) else seq({ { 0, 1 - o }, { 0.7, 1 - o * 0.7 }, { 1, 1 } })
			end
		end
		for i, f in forks do
			local clock = now / (Comfort.MinRecut * 2) + f.Phase
			local beat = math.floor(clock)
			if beat ~= f.Beat then f.Beat = beat; throw(f, i, grow) end
			local alive = (beat * 0.618034 + f.Phase) % 1 < 0.45 + 0.55 * grow
			local o = if alive then Comfort.flash(shown * math.sin(math.pi * (clock - beat)) * (0.65 + 0.35 * late)) else 0
			f.Beam.Transparency = seq({ { 0, 1 - o }, { 0.75, 1 - o * 0.8 }, { 1, 1 } })
		end
		while spots[nextSpot] and (spots[nextSpot].Due <= grow or left < 0) do
			local s = spots[nextSpot]
			nextSpot += 1
			if left < 0.05 then continue end
			local life = left + FADE
			local rise = math.min(0.3, Comfort.MinRamp / life)
			Fx.mark(s.Host, look.Blot, look.Tone, seq({ { 0, s.Size * 0.55 }, { rise, s.Size * 0.9 }, { 1, s.Size } }), life,
				seq({ { 0, 1 }, { rise, 0.25 }, { math.max(rise + 0.01, 1 - FADE / life), 0.1 }, { 1, 1 } })).LockedToPart = true
			if look.Glow then
				Fx.mark(s.Host, TEX.Crack, look.Glow, seq({ { 0, s.Size * 0.5 }, { rise, s.Size * 0.88 }, { 1, s.Size * 0.97 } }), life,
					seq({ { 0, 1 }, { rise, if flow == "all" then 0.6 else 0.75 }, { math.max(rise + 0.01, 1 - FADE / life), 1 - Comfort.flash(if flow == "all" then 0.45 else 0.8) }, { 1, 1 } }), 1).LockedToPart = true
			end
			if nextSpot % 3 == 0 then -- what the ground gives up: a low wisp, and hot flecks as the blow nears
				Fx.burst(s.Host, 1, { Texture = TEX.Smoke, Color = ColorSequence.new(look.Body:Lerp(look.Tone, 0.4)), LightEmission = 0.05, LightInfluence = 0.6, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(35, 35),
					Size = seq({ { 0, 1 }, { 1, 4 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.7 }, { 1, 1 } }), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(2, 5), Drag = 2, RotSpeed = NumberRange.new(-50, 50) })
				if grow > 0.45 then
					Fx.burst(s.Host, 2, { Texture = TEX.Spark, Color = ColorSequence.new(look.Glow or look.Edge), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(40, 40), Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = NumberRange.new(0),
						Size = seq({ { 0, 0.55 }, { 1, 0.1 } }), Transparency = Fx.HOT, Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(5, 13), Drag = 1.5, Acceleration = Vector3.new(0, -9, 0) })
				end
			end
		end
	end
	link = RunService.Heartbeat:Connect(update)
	update()
	return root
end

-- Draws the warning a Telegraph asks for. False if its shape is not one of these: the caller then draws its own.
function Ground.warn(cue: any, origin: Vector3, entity: any, track: (Part) -> ()): boolean
	local d = cue.Data
	local impact, radius = tonumber(d.impact), tonumber(d.radius)
	if not impact or not radius or d.kind == "Pattern" or d.kind == "Breath" or d.kind == "Barrage" then return false end -- of a volley only the shots strike, never the ground
	local model = if entity then entity.Model else nil
	local drust = model ~= nil and model:GetAttribute("AsuraEncounter") == "VenerableBaize"
	local look = LOOKS[tostring(d.element)] or (if drust then ICE else STAIN)
	local stood = if type(d.ox) == "number" and type(d.oz) == "number" then Vector3.new(d.ox, origin.Y, d.oz) else nil
	local finale = d.finale == true
	if stood and (d.kind == "ShieldCharge" or d.kind == "PerilousThrust") then
		local flat = Vector3.new(origin.X - stood.X, 0, origin.Z - stood.Z)
		lay(CFrame.lookAt(stood, stood + Fx.flatUnit(flat, Vector3.zAxis)), Ground.capsule(flat.Magnitude, LANE), look, impact, finale, "along", flat.Magnitude, track)
	elseif d.kind == "Shockwave" then -- the wave leaves from him and runs its full radius
		lay(CFrame.new(stood or origin), Ground.sector(radius, 360), look, impact, finale, "out", radius, track)
	elseif type(d.cx) == "number" and type(d.cz) == "number" then -- a sweep, a cut or a grab, measured from where he will stand; without it the blow lands at x, z
		local at, yaw = Vector3.new(d.cx, origin.Y, d.cz), tonumber(d.yaw) or 0
		lay(CFrame.lookAt(at, at + Vector3.new(math.sin(yaw), 0, math.cos(yaw))), Ground.sector(radius, tonumber(d.arc) or 360), look, impact, finale, nil, radius, track)
	else
		lay(CFrame.new(origin), Ground.sector(radius, 360), look, impact, finale, if d.kind == "Leap" then "out" else nil, radius, track, d.kind == "Leap")
	end
	return true
end

-- What lies under `at`: the place, the way it leans, its colour, and whether grass grows on it. Slopes of 8 studs up or down are followed.
local function under(root: Part, at: Vector3): (Vector3, Vector3, Color3?, boolean)
	local hit = Surfaces.ground(root, at + Vector3.yAxis * 6)
	if not hit then return at, Vector3.yAxis, nil, false end
	local what, tone = hit.Instance, nil
	if what and what:IsA("Terrain") then
		if hit.Material ~= Enum.Material.Water then tone = (what :: Terrain):GetMaterialColor(hit.Material) end
	elseif what and what:IsA("BasePart") then tone = what.Color end
	return hit.Position, hit.Normal, tone, hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.LeafyGrass
end

-- A shock wave: the ground itself breaking, outward from the blow. There is no line anywhere in it, so it can never close into a ring:
-- every break stands on its own, exactly where the server's wave is at its own instant (`speed` studs a second from `start` to
-- `radius`), high here, low there, with gaps between. Stone is heaved up and sinks again, dirt is flung and rolls after it, the floor
-- splits and the boss's light shows in the splits. Most of the breaks are on the watcher's side: that is where it has to be read.
-- `fan`: only what a cut or a wing throws up: the way it goes, how wide it opens (radians) and how far out it starts.
local fallen: { [Part]: number } = setmetatable({}, { __mode = "k" }) :: any -- waves told to collapse, and in how many seconds
type Fan = { Facing: Vector3, Width: number, From: number }
local function breaking(origin: Vector3, radius: number, speed: number, start: number, look: Look, height: number, track: (Part) -> (), fan: Fan?): Part
	local random = Random.new(math.floor(start * 1000) % 100000)
	local root = carrier(CFrame.new(origin))
	local glow = look.Glow or look.Edge
	local TOP, OUT, ALONG = Enum.NormalId.Top, Enum.NormalId.Front, Enum.ParticleOrientation.VelocityParallel
	local function wide(points: { { number } }): NumberSequence -- the same line, each particle a third larger or smaller
		local keys = {}
		for _, p in points do table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2], p[2] * 0.33)) end
		return NumberSequence.new(keys)
	end
	local hosts = {}
	for n = 1, HOSTS do
		local air, floor = carrier(CFrame.new(origin)), Instance.new("Attachment") -- the dirt comes off a short run of the front, not a point
		air.Name, air.Size, air.Parent, floor.Parent = "Run", Vector3.new(6.5, 0.4, 1.6), root, root
		local wet, lit = look.Wet == true, look.Lit == true
		local bare = wet or lit or look.Loose == true -- it marks the floor and does not split it
		hosts[n] = { Air = air, Floor = floor, Tone = nil :: Color3?,
			-- the dirt that rolls along behind the front, low and heavy
			Dust = Fx.burst(air, 0, { Texture = TEX.Smoke, LightEmission = 0, LightInfluence = if wet or lit then 0.5 else 0.8, Color = ColorSequence.new(look.Body), EmissionDirection = OUT, SpreadAngle = Vector2.new(36, 20), RotSpeed = NumberRange.new(-50, 50),
				Size = wide({ { 0, 1.4 }, { 0.25, height * 0.55 }, { 1, height * 0.95 } }), Transparency = seq({ { 0, 1 }, { 0.08, if wet or lit then 0.25 else 0 }, { 0.45, 0.25 }, { 1, 1 } }), Lifetime = NumberRange.new(0.4, 1.05), Speed = NumberRange.new(speed * 0.2, speed * 0.7), Drag = 1.9, Acceleration = Vector3.new(0, 0.6, 0) }),
			-- and what is flung up out of it, in ragged crowns
			Plume = Fx.burst(air, 0, { Texture = if wet or lit then TEX.Fire elseif look.Loose then TEX.Smoke else TEX.Burst, LightEmission = if lit then 0.45 elseif wet then 0.12 else 0, LightInfluence = if lit then 0.1 elseif wet then 0.4 else 0.9, Color = if lit then ColorSequence.new(look.Edge:Lerp(Color3.new(), 0.15), look.Edge:Lerp(Color3.new(), 0.7)) else ColorSequence.new(look.Body), EmissionDirection = TOP, SpreadAngle = Vector2.new(20, 24), Orientation = ALONG, Rotation = NumberRange.new(-24, 24), Squash = NumberSequence.new(if wet then 0.9 else 0.35),
				Size = wide({ { 0, height * 0.18 }, { 0.3, height * (if wet or lit then 0.42 else 0.66) }, { 1, height * (if wet or lit then 0.3 else 0.72) } }), Transparency = seq({ { 0, 0.3 }, { 0.15, 0.05 }, { 0.55, 0.35 }, { 1, 1 } }), Lifetime = NumberRange.new(0.28, 0.55), Speed = NumberRange.new(height * 1.2, height * 2.8), Acceleration = Vector3.new(0, -height * 7, 0) }),
			Crumb = Fx.burst(air, 0, { Texture = if wet then TEX.Spark else TEX.Smoke, LightEmission = 0, LightInfluence = 1, Color = ColorSequence.new(look.Tone), EmissionDirection = TOP, SpreadAngle = Vector2.new(46, 46), Orientation = if wet then ALONG else Enum.ParticleOrientation.FacingCamera,
				Size = wide({ { 0, if wet then 0.9 else 0.55 }, { 1, 0.4 } }), Transparency = seq({ { 0, 0.05 }, { 0.8, 0.15 }, { 1, 1 } }), Lifetime = NumberRange.new(0.45, 0.95), Speed = NumberRange.new(10, 30), Acceleration = Vector3.new(0, if lit then -16 else -58, 0) }), -- ash comes down slowly
			Blade = Fx.burst(air, 0, { Texture = TEX.Spark, LightEmission = 0, LightInfluence = 1, Color = ColorSequence.new(rgb(74, 88, 40), rgb(50, 58, 30)), EmissionDirection = TOP, SpreadAngle = Vector2.new(50, 50), RotSpeed = NumberRange.new(-420, 420),
				Size = wide({ { 0, 1.1 }, { 1, 0.8 } }), Transparency = seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }), Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(9, 24), Drag = 1.2, Acceleration = Vector3.new(0, -34, 0) }),
			Fleck = Fx.burst(air, 0, { Texture = TEX.Spark, Color = ColorSequence.new(glow), EmissionDirection = if look.Loose then OUT else TOP, SpreadAngle = if look.Loose then Vector2.new(9, 16) else Vector2.new(48, 48), Orientation = ALONG, Rotation = NumberRange.new(0),
				Size = if look.Loose then wide({ { 0, 0.5 }, { 0.3, 2.2 }, { 1, 0.4 } }) else seq({ { 0, 0.7 }, { 1, 0.12 } }), Transparency = if look.Loose then seq({ { 0, 1 }, { 0.2, 0.35 }, { 1, 1 } }) else Fx.HOT, Lifetime = NumberRange.new(0.3, 0.7),
				Speed = if look.Loose then NumberRange.new(speed * 0.4, speed * 0.95) else NumberRange.new(12, 28), Drag = 1.5, Acceleration = Vector3.new(0, if look.Loose then -6 else -44, 0) }), -- grit the wind drives, or sparks
			-- the floor it leaves: split, or stained, and the light in it for as long as the front is near
			Scar = Fx.burst(floor, 0, { Texture = if bare then TEX.Smoke else TEX.Crack, Color = ColorSequence.new(look.Tone), LightEmission = 0, Speed = NumberRange.new(0.01), EmissionDirection = TOP, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				Size = wide({ { 0, 4 }, { 0.12, 8 }, { 1, 8 } }), Transparency = seq({ { 0, 0.3 }, { 0.5, 0.2 }, { 1, 1 } }), Lifetime = NumberRange.new(1.1, 1.7) }),
			Heat = Fx.burst(floor, 0, { Texture = if bare then TEX.Smoke else TEX.CrackGlow, Color = ColorSequence.new(glow, look.Edge), LightEmission = 0.8, Speed = NumberRange.new(0.01), EmissionDirection = TOP, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				Size = wide({ { 0, 3.4 }, { 0.2, 7 }, { 1, 7 } }), Transparency = seq({ { 0, 1 - Comfort.flash(if lit then 0.5 elseif wet then 0.35 else 0.85) }, { 0.4, 1 - Comfort.flash(if lit then 0.35 elseif wet then 0.25 else 0.6) }, { 1, 1 } }), Lifetime = NumberRange.new(0.4, 0.75) }) }
	end
	root.Parent = Workspace.CurrentCamera
	track(root)

	type Stone = { Part: BasePart, Pose: CFrame, Long: number, Born: number, Stay: number }
	local up: { Stone }, spare: { BasePart }, made = {}, {}, 0
	local a1, a2, a3 = random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), random:NextNumber(0, 6.28)
	local from = if fan then fan.From else 0
	local full = start + (radius - from) / speed
	local due, count = start + 0.02, 0
	local share = if Comfort.reduced() then 0.55 else 1

	local function heave(at: Vector3, normal: Vector3, out: Vector3, tips: Vector3, tall: number, now: number) -- `tips`: the way it leans
		local part = table.remove(spare)
		if not part then
			if made >= STONES * share then return end
			made += 1
			part = Fx.boulder(root, Vector3.one)
		end
		local long, lean = tall * 1.3, math.rad(random:NextNumber(10, 44))
		local size = Vector3.new(tall * random:NextNumber(0.5, 1.15), long, tall * random:NextNumber(0.4, 0.85))
		local stone = part :: BasePart
		local mesh = stone:FindFirstChildOfClass("SpecialMesh")
		stone.Size = size
		if mesh then mesh.Scale = size / 9.9 end
		-- tipped out the way the wave runs, and set so far back that no corner of it comes past the front
		local pose = CFrame.fromMatrix(at, tips:Cross(normal).Unit, normal) * CFrame.Angles(-lean, random:NextNumber(-0.7, 0.7), random:NextNumber(-0.35, 0.35))
		local past = 0
		for x = -0.5, 0.5 do for _, y in { -0.18, 0.82 } do for z = -0.5, 0.5 do past = math.max(past, (pose:PointToWorldSpace(Vector3.new(size.X * x, long * y, size.Z * z)) - at):Dot(out)) end end end
		pose -= out * past
		table.insert(up, { Part = stone, Pose = pose, Long = long, Born = now, Stay = random:NextNumber(0.14, 0.34) })
	end

	-- One break at the front as it was at `when`, `r` studs out.
	local function split(when: number, r: number, eye: Vector3)
		count += 1
		local away = Vector3.new(eye.X - origin.X, 0, eye.Z - origin.Z)
		local toward = if away.Magnitude > 0.1 then math.atan2(away.X, -away.Z) else 0
		local near = count % 4 ~= 0 -- three in four within 34 studs of the watcher along the front, the rest all the way round
		local a = toward + (if near then math.min(math.pi, 34 / math.max(r, 6)) else math.pi) * ((count * 0.618034 + random:NextNumber(-0.02, 0.02)) % 1 * 2 - 1)
		local lie = 1 -- a fan is heavy toward one horn and thin at both
		if fan then
			local x = (count * 0.618034 + random:NextNumber(-0.02, 0.02)) % 1 * 2 - 1
			a, lie = math.atan2(fan.Facing.X, -fan.Facing.Z) + fan.Width / 2 * x, math.min(1.25 * (1 - x) * (1 + x) ^ 0.6, 1)
		end
		local k = lie * math.clamp(0.42 + 0.3 * math.sin(a * 2 + a1 + when * 1.3) + 0.24 * math.sin(a * 5 + a2 - when * 2.1) + 0.2 * math.sin(a * 13 + a3) + random:NextNumber(-0.16, 0.16), 0, 1)
		if k < 0.1 then return end -- a gap
		local out = Vector3.new(math.sin(a), 0, -math.cos(a))
		local at, normal, tone, grass = under(root, origin + out * r)
		local seen = smooth(((at - eye).Magnitude - NEAR_CLEAR) / (NEAR_FULL - NEAR_CLEAR))
		if seen < 0.2 then return end -- never a wall of dirt across the camera
		local h = hosts[count % HOSTS + 1]
		local flow = (out - normal * out:Dot(normal)).Unit -- along the slope
		local foot, low = root.CFrame:PointToObjectSpace(at), at - flow * 1.4 + normal * 0.5
		h.Air.CFrame = CFrame.lookAt(low, low + flow + normal * 0.3, normal)
		if not look.Wet and not look.Lit then
			local dirt = if grass then rgb(88, 66, 44) elseif tone then tone:Lerp(rgb(206, 194, 174), 0.72) else rgb(186, 174, 156) -- broken stone is paler than the floor it came from
			if dirt ~= h.Tone then
				h.Tone = dirt
				local torn = dirt:Lerp(Color3.new(), if grass or look.Loose then 0.22 else 0.66) -- on stone the crowns stand dark against their own pale dust
				h.Dust.Color, h.Plume.Color, h.Crumb.Color = ColorSequence.new(dirt, dirt:Lerp(Color3.new(), 0.3)), ColorSequence.new(torn, torn:Lerp(dirt, 0.3)), ColorSequence.new(dirt:Lerp(Color3.new(), 0.6))
			end
			local tall = math.min(height * 0.56, r * 0.3, 0.5 + height * 0.56 * k ^ 2) -- small while the wave is
			if k > 0.2 and not look.Loose then heave(at, normal, out, out, tall * random:NextNumber(0.7, 1.1) * (0.4 + 0.6 * seen), when) end
			if k > 0.45 and r > 5 and not look.Loose then heave(at - out * 0.8, normal, out, Fx.turn(out, random:NextNumber(-60, 60)), 0.3 + 0.9 * k, when) end
			if grass then h.Blade:Emit(Fx.count(2 + math.floor(5 * k))) end
		end
		h.Dust:Emit(Fx.count((if near then 3 else 1) + math.floor(5 * k)))
		h.Plume:Emit(Fx.count(if look.Wet or look.Lit then 3 + math.floor(5 * k) else 1 + math.floor(3 * k)))
		h.Crumb:Emit(Fx.count(1 + math.floor(4 * k)))
		if look.Loose then h.Fleck:Emit(Fx.count(2 + math.floor(4 * k))) elseif k > 0.5 then h.Fleck:Emit(Fx.count(2)) end
		if count % 2 == 0 or k > 0.72 then
			h.Floor.CFrame = CFrame.lookAt(foot - flow * 2.6 + normal * random:NextNumber(0.02, 0.09), foot - flow * 3.6 + normal * 0.05, normal)
			h.Scar:Emit(1)
			if not look.Loose then h.Heat:Emit(1) end
		end
	end

	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function()
		local now = Workspace:GetServerTimeNow()
		if now > full + 1.9 or not root.Parent then
			link:Disconnect()
			root:Destroy()
			return
		end
		local falls = fallen[root]
		if falls and full > now then -- its boss was broken off: nothing more breaks, and what stands goes down
			full, due = now, now + 1
			for _, s in up do s.Stay = math.min(s.Stay, now - s.Born) end
		end
		if now < start then return end
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else origin
		if now - due > 0.25 then due = now - 0.25 end -- a late cue, or a long frame: only what is still in the air
		while due <= math.min(now, full) do
			local r = from + (due - start) * speed
			split(due, r, eye)
			due += 1 / (math.clamp(44 + 1.4 * r, 44, 98) * share)
		end
		for n = #up, 1, -1 do
			local s = up[n]
			local age = now - s.Born
			local sunk = smooth((age - s.Stay) / (falls or 0.4))
			if sunk >= 1 then
				s.Part.Transparency = 1
				table.insert(spare, s.Part)
				table.remove(up, n)
				continue
			end
			local high = 1 - (1 - math.clamp(age / 0.09, 0, 1)) ^ 2 - 0.12 * smooth((age - 0.09) / 0.12) - 1.05 * sunk
			s.Part.CFrame = s.Pose * CFrame.new(0, s.Long * (0.82 * high - 0.5), 0)
			s.Part.Transparency = 1 - smooth(((s.Pose.Position - eye).Magnitude - NEAR_CLEAR) / (NEAR_FULL - NEAR_CLEAR))
		end
	end)
	return root
end

-- A wave front running out from `origin`, `speed` studs a second from `start` (server time) to `radius`, under `height`, which a jump
-- clears: the ground breaking all round a blow, or only over `fan`.
function Ground.wave(origin: Vector3, radius: number, speed: number, start: number, element: any, height: number, track: (Part) -> (), fan: Fan?): Part
	return breaking(origin, radius, speed, start, LOOKS[tostring(element)] or STAIN, height, track, fan)
end

-- A wave whose boss was broken off no longer hurts: it stops where it is and goes down within `seconds`.
function Ground.fall(root: Part, seconds: number) fallen[root] = seconds end

-- Ground that goes on hurting for `life` seconds, everywhere within `radius` (a frost landing, the Titan's burn).
function Ground.hold(center: Vector3, radius: number, life: number, element: any, track: (Part) -> ())
	lay(CFrame.new(center), Ground.sector(radius, 360), LOOKS[tostring(element)] or STAIN, Workspace:GetServerTimeNow() + life, false, "all", radius, track)
end

-- A warning for a module that times its own (Skarn's): `arc` radians of `radius` round `at`, facing `forward`, until `impact`.
-- `dive` darkens the ground under him and splits it from the middle out.
function Ground.patch(at: Vector3, forward: Vector3, radius: number, arc: number, element: any, impact: number, track: (Part) -> (), dive: boolean?)
	lay(CFrame.lookAt(at, at + Fx.flatUnit(forward, Vector3.zAxis)), Ground.sector(radius, math.min(360, math.deg(arc))), LOOKS[tostring(element)] or STAIN, impact, false,
		if dive then "out" else nil, radius, track, dive)
end

if task then -- absent in the offline suites
	task.spawn(function()
		if not Ground.on() then Workspace:GetAttributeChangedSignal("AsuraNewWarnings"):Wait() end
		Fx.preload()
	end)
end

return table.freeze(Ground)
