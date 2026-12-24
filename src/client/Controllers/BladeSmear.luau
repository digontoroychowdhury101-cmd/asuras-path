--!strict
-- One blade stroke as a smear: a torn sheet over a softer, solid one, their bright edge on the path of the tip, and a line
-- on that path. The sheets lie in the plane the blade swept, tipped towards the watcher when that plane is seen edge-on:
-- a level cut from behind the player was only its hairline. Callers add the blade's place as it passes; each place
-- keeps its spot, narrows as it ages and is gone at the end of its life. The pieces are curves that share their joints, so
-- three samples of a fast cut draw one smooth crescent. The air it tears comes off the tip as rags, thrown on along the cut:
-- that is its weight, and a heavy one throws grit with it. Off until Workspace.AsuraNewSwingLooks is true.
local Workspace = game:GetService("Workspace")
local ContentProvider = game:GetService("ContentProvider")
local STREAK, BAND = "rbxassetid://72864526467906", "rbxassetid://139546609674187"
local RAG, GRIT = "rbxasset://textures/particles/smoke_main.dds", "rbxassetid://101037897911108"
local BRIGHT = 1 -- 1 if the streak picture's bright edge lies on the side of the attachments' -Y, -1 if on their +Y
local Smear = {}
Smear.__index = Smear

export type Look = { Edge: Color3, Body: Color3, Heavy: boolean?, Light: number? }
type Place = { Tip: Vector3, In: Vector3, Across: Vector3, Blade: number, Age: number, Run: number, Sheet: Attachment, Line: Attachment, SheetBeam: Beam?, MassBeam: Beam?, LineBeam: Beam?, Width: number, Thin: number }
export type Smear = typeof(setmetatable({} :: { Carrier: BasePart, Look: Look, Places: { Place }, Life: number, Depth: number, Shed: Attachment, Torn: { ParticleEmitter }, Fed: boolean }, Smear))

function Smear.on(): boolean
	return Workspace:GetAttribute("AsuraNewSwingLooks") == true
end

if task then -- absent in the offline suites
	task.spawn(function() pcall(ContentProvider.PreloadAsync, ContentProvider, { STREAK, BAND } :: { any }) end)
end

local function growing(size: number): NumberSequence -- a rag of air opens as it flies
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.35, size * 0.2), NumberSequenceKeypoint.new(1, size, size * 0.5) })
end

-- `carrier` is an unseen anchored part; it holds the smear's attachments and strips.
function Smear.new(carrier: BasePart, look: Look): Smear
	local heavy = look.Heavy == true
	local shed = Instance.new("Attachment")
	shed.Name, shed.Parent = "SmearShed", carrier
	local torn = {}
	for n = 1, if heavy then 2 else 1 do
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Enabled, e.Orientation, e.EmissionDirection = if n == 1 then "SmearRag" else "SmearGrit", false, Enum.ParticleOrientation.VelocityParallel, Enum.NormalId.Front
		if n == 1 then
			e.Texture, e.Color, e.LightEmission, e.LightInfluence = RAG, ColorSequence.new(look.Body:Lerp(look.Edge, 0.3)), (look.Light or 0.35) * 0.7, 0.4
			e.Rate, e.Lifetime, e.Speed, e.Drag, e.SpreadAngle = if heavy then 110 else 60, NumberRange.new(0.12, if heavy then 0.42 else 0.26), NumberRange.new(3, if heavy then 26 else 14), 5, Vector2.new(16, 16)
			e.Size = growing(if heavy then 2.6 else 1.3)
			e.Squash, e.Transparency = NumberSequence.new(1.1), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.4, 0.6), NumberSequenceKeypoint.new(1, 1) })
		else
			e.Texture, e.Color, e.LightEmission, e.LightInfluence = GRIT, ColorSequence.new(look.Edge, look.Body), look.Light or 0.6, 0.3
			e.Rate, e.Lifetime, e.Speed, e.Drag, e.SpreadAngle = 70, NumberRange.new(0.12, 0.38), NumberRange.new(8, 46), 3, Vector2.new(22, 22)
			e.Size, e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45, 0.3), NumberSequenceKeypoint.new(1, 0.05) }), NumberSequence.new(0.1, 1)
		end
		e.Parent = shed
		table.insert(torn, e)
	end
	return setmetatable({ Carrier = carrier, Look = look, Places = {}, Life = if heavy then 0.3 else 0.2, Depth = if heavy then 1.3 else 0.9, Shed = shed, Torn = torn, Fed = false }, Smear)
end

local function strip(self: Smear, name: string, a: Attachment, b: Attachment, texture: string, color: Color3): Beam
	local beam = Instance.new("Beam")
	beam.Name, beam.Attachment0, beam.Attachment1, beam.Texture, beam.Color = name, a, b, texture, ColorSequence.new(color)
	-- One row of the picture for the whole strip: the streaks run unbroken across every joint.
	beam.TextureMode, beam.TextureLength, beam.TextureSpeed, beam.Segments = Enum.TextureMode.Stretch, 0.001, 0, 20 -- a tapering facet bends its picture, so many small ones
	beam.LightEmission, beam.LightInfluence, beam.FaceCamera = self.Look.Light or 0.35, 0.3, name == "SmearLine"
	beam.Transparency, beam.Width0, beam.Width1 = NumberSequence.new(1), 0, 0
	beam.Parent = self.Carrier
	return beam
end

-- The blade passed here. `age`: how long ago, for places emitted together.
function Smear.add(self: Smear, tip: Vector3, hilt: Vector3, age: number?)
	local places = self.Places
	local last = places[#places]
	local step = if last then (tip - last.Tip).Magnitude else 0
	local blade = (hilt - tip).Magnitude
	if blade < 1e-3 or last and step < math.max(0.05, blade * 0.05) then return end -- a blade that only drifts at the end of a cut would curl the smear into a loop
	local place: Place = { Tip = tip, In = (hilt - tip) / blade, Across = Vector3.zero, Blade = blade, Age = age or 0, Run = if last then last.Run + step else 0,
		Sheet = Instance.new("Attachment"), Line = Instance.new("Attachment"), Width = 0, Thin = 0 }
	place.Sheet.Parent, place.Line.Parent = self.Carrier, self.Carrier
	if last then
		place.MassBeam = strip(self, "SmearMass", last.Sheet, place.Sheet, BAND, self.Look.Body)
		place.SheetBeam = strip(self, "SmearSheet", last.Sheet, place.Sheet, STREAK, self.Look.Body:Lerp(self.Look.Edge, 0.35))
		place.SheetBeam.ZOffset = 0.05
		place.LineBeam = strip(self, "SmearLine", last.Line, place.Line, BAND, self.Look.Edge)
	end
	table.insert(places, place)
	if last then
		self.Shed.WorldCFrame = CFrame.lookAt(tip, tip * 2 - last.Tip) -- it faces on along the cut
		self.Fed = place.Run > blade * 0.4
	end
end

-- A thrust sweeps no sheet and its tip hardly moves while it hits: the air is driven off the point instead, in a torn cone.
function Smear.pierce(self: Smear, tip: Vector3, hilt: Vector3)
	if (tip - hilt).Magnitude < 1e-3 then return end
	self.Shed.WorldCFrame = CFrame.lookAt(hilt:Lerp(tip, 0.7), tip)
	for n, e in self.Torn do
		e.SpreadAngle = Vector2.new(34, 24) -- wide enough to show round the foe's body from behind the player
		if n == 1 then e.Size = growing(if self.Look.Heavy then 4.6 else 2.8) end
		e:Emit(if n == 1 then (if self.Look.Heavy then 24 else 14) else 18)
	end
end

-- The pull that makes a curve between two places follow the circle through them.
local function bend(beam: Beam, a: Attachment, b: Attachment, u: Vector3, v: Vector3, w0: number, w1: number, o0: number, o1: number)
	local quarter = math.acos(math.clamp(u:Dot(v), -1, 1)) / 4
	local pull = (b.WorldPosition - a.WorldPosition).Magnitude / (3 * math.cos(quarter) ^ 2)
	beam.CurveSize0, beam.CurveSize1, beam.Width0, beam.Width1 = pull, pull, w0, w1
	beam.Transparency = NumberSequence.new(1 - o0, 1 - o1)
end

-- Ages the stroke by `dt` and redraws it. False once nothing is left of it.
function Smear.step(self: Smear, dt: number): boolean
	local places = self.Places
	local count = #places
	if count == 0 then return true end
	for _, e in self.Torn do e.Enabled = self.Fed end -- only while the blade is moving
	self.Fed = false
	local total = places[count].Run
	local alive = false
	local along: { Vector3 }, middle: { Vector3 }, left: { number } = {}, {}, {}
	local function heading(points: { Vector3 }, i: number): Vector3 -- the way the stroke runs at place i
		local way = points[math.min(count, i + 1)] - points[math.max(1, i - 1)]
		return if way.Magnitude > 1e-3 then way.Unit else Vector3.xAxis
	end
	local tips = {}
	for i, p in places do tips[i] = p.Tip end
	-- Which way the sheet tips to face the watcher: one answer for the whole stroke, so it never twists.
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else nil
	local tipped = 0
	if eye then
		for i, p in places do
			local way = heading(tips, i)
			tipped += way:Cross(eye - p.Tip):Dot(p.In)
		end
	end
	for i, p in places do
		p.Age += dt
		left[i] = math.clamp(1 - p.Age / self.Life, 0, 1)
		alive = alive or left[i] > 0
		along[i] = heading(tips, i)
		local across = p.In - along[i] * p.In:Dot(along[i])
		local flat = across.Magnitude -- 1 for a cut, 0 for a thrust, which sweeps no sheet
		across = if flat > 1e-3 then across.Unit else along[i]:Cross(if math.abs(along[i].Y) < 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
		if eye and flat > 1e-3 then
			local face = along[i]:Cross(eye - p.Tip)
			if face.Magnitude > 1e-3 then across = (across * 0.6 + face.Unit * (if tipped < 0 then -0.8 else 0.8)).Unit end
		end
		-- drawn to a point at both ends, broad past the middle
		local shape = math.min(1, p.Run / (p.Blade * 0.9)) ^ 0.7 * math.min(1, (total - p.Run) / (p.Blade * 0.45)) ^ 0.5
		-- a polearm's sheet stays as deep as a sword's: at its full length it hid the foe
		p.Width = math.min(p.Blade, 3.4) * self.Depth * flat * shape * left[i] ^ 0.6
		p.Thin = 0.15 * math.sqrt(p.Blade) * (1 + 1.5 * (1 - flat)) * (0.08 + 0.92 * shape) * left[i] ^ 0.5 * (if self.Look.Heavy then 1.5 else 1)
		middle[i] = p.Tip + across * p.Width / 2
		p.Across = across
		p.Line.WorldCFrame = CFrame.fromMatrix(p.Tip, along[i], across)
	end
	local body, edge = if self.Look.Heavy then 1 else 0.85, if self.Look.Heavy then 1 else 0.85
	local lean: { Vector3 } = {} -- the sheet's own line, down its middle, turns a little inside the tip's
	for i, p in places do
		lean[i] = heading(middle, i)
		p.Sheet.WorldCFrame = CFrame.fromMatrix(middle[i], lean[i], (p.Across - lean[i] * p.Across:Dot(lean[i])).Unit * BRIGHT)
	end
	for i = 2, count do
		local a, b = places[i - 1], places[i]
		bend(b.SheetBeam :: Beam, a.Sheet, b.Sheet, lean[i - 1], lean[i], a.Width, b.Width, body * left[i - 1], body * left[i])
		bend(b.MassBeam :: Beam, a.Sheet, b.Sheet, lean[i - 1], lean[i], a.Width * 1.15, b.Width * 1.15, 0.5 * body * left[i - 1], 0.5 * body * left[i])
		bend(b.LineBeam :: Beam, a.Line, b.Line, along[i - 1], along[i], a.Thin, b.Thin, edge * left[i - 1], edge * left[i])
	end
	return alive
end

return Smear
