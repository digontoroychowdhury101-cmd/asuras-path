--!strict
-- One blade stroke: a torn blade of air that follows the place the edge went, dark, with one short hot sliver at the tip. Two bodies lean
-- against each other, so no two of their threads run side by side; the back end chases the blade and is eaten first. It never covers
-- more than a third of a circle: longer, or as even lines round one middle, a cut reads as a hoop. Whatever comes near the watcher's eye
-- thins to nothing: a wide foe's cut passes the camera, and there it was a bar across the whole picture (film 821, 26 Dec 2026).
-- Callers add the blade's place as it passes. Off until Workspace.AsuraNewSwingLooks is true or names him. Pictures: tools/vfx/swing_pictures.py.
local Workspace = game:GetService("Workspace")
local Fx = require(script.Parent.SpellFx)
local RAG, GRIT = "rbxasset://textures/particles/smoke_main.dds", "rbxassetid://101037897911108"
local LIFE = 0.12 -- seconds until nothing is left of a stroke whose blade stands still
local CLASH = 0.25 -- of that, once the blade has met another: two pictures
local TURN = 1.4 -- radians: what one strip can bend. More lay nearer on the circle and curled round the point as a hook (two viewers, 26 Dec 2026)
local SHORT = 3.4 -- studs: a shorter blade throws its stroke past its own tip, as far as it hits; at a dagger's own length nobody saw a cut
local THIN, DEEP = 2.7, 3.8 -- studs: a dagger's stroke is deep enough to be seen, a polearm's never hides the foe
local BLACK = Color3.new(0.02, 0.018, 0.025)
local Smear = {}
Smear.__index = Smear

export type Look = { Edge: Color3, Body: Color3, Heavy: boolean?, Light: number? }
type Place = { Tip: Vector3, In: Vector3, Blade: number, Run: number, Time: number }
-- In, Wide, Lag are in blades (THIN to DEEP studs), Life in shares of LIFE; Slip: how far its back end has drifted towards the hilt.
type Layer = { Picture: { string }, In: number, Wide: number, Lag: number, Life: number, Slip: number, Tone: { number }, Glow: number, Seen: number }
type Strip = { Beam: Beam, A: Attachment, B: Attachment, Layer: Layer, Stage: number }
export type Smear = typeof(setmetatable({} :: { Carrier: BasePart, Look: Look, Places: { Place }, Strips: { Strip }, Clock: number, Life: number, Shed: Attachment, Torn: { ParticleEmitter }, Fed: boolean, Stab: boolean }, Smear))

local function pictures(name: string): { string }
	local list = {}
	for n = 1, 4 do table.insert(list, `rbxassetid://SWING_{name}_{n}`) end
	return list
end
local TORN, HOT = pictures("B"), { "rbxassetid://SWING_A_HOT" }
-- Best of six (blind, 26 Dec 2026). Its colour also shows on black water, and its tip stays hot while the back end is eaten.
local CUT: { Layer } = {
	{ Picture = TORN, In = 0, Wide = 0.95, Lag = 0, Life = 1, Slip = 0.55, Tone = { 0.2, 0.8 }, Glow = 0.2, Seen = 0.06 },
	{ Picture = TORN, In = -0.08, Wide = 0.7, Lag = 0.12, Life = 0.9, Slip = -0.5, Tone = { 0.45, 1.35 }, Glow = 0.6, Seen = 0.08 },
	{ Picture = TORN, In = 0.56, Wide = 0.36, Lag = 0.9, Life = 0.8, Slip = -0.4, Tone = { 0.35, 1.1 }, Glow = 0.45, Seen = 0.16 },
	{ Picture = HOT, In = -0.05, Wide = 1, Lag = 0, Life = 0.7, Slip = 0.2, Tone = { 1, 2 }, Glow = 1, Seen = 0 },
}

-- Fetched as the game starts, whatever the switches say: today's looks (FirmLook, BossImpacts, ArtLooks) draw with the streak without asking whether it has come.
Fx.arrived(Fx.TEX.Streak)

local ready = false
-- `whose`: the fighter whose blade it is; the switch may name a boss instead of everybody (GroundWarning.named).
function Smear.on(whose: Model?): boolean -- without its pictures a strip is a hard board: until all are there, today's trail stays
	local set = Workspace:GetAttribute("AsuraNewSwingLooks")
	if set ~= true and not (type(set) == "string" and whose and (require(script.Parent.GroundWarning) :: any).named("AsuraNewSwingLooks", whose:GetAttribute("AsuraEncounter"), whose:GetAttribute("AsuraBossPhase"))) then return false end
	if not ready then
		ready = true
		for _, list in { HOT, TORN } do for _, id in list do ready = Fx.arrived(id) and ready end end
	end
	return ready
end

local live: { [Smear]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- 0 the dark, 1 the weapon's colour, 2 its hot edge
local function toned(look: Look, tone: number): Color3
	return if tone <= 1 then BLACK:Lerp(look.Body, tone) else look.Body:Lerp(look.Edge, tone - 1)
end

-- `carrier` is an unseen anchored part; it holds the smear's attachments and strips.
function Smear.new(carrier: BasePart, look: Look): Smear
	local shed = Instance.new("Attachment")
	shed.Name, shed.Parent = "SmearShed", carrier
	local rags = {}
	for n = 1, if look.Heavy then 2 else 0 do -- what a heavy blade tears loose: dark rags, and grit in its colour
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Enabled, e.Orientation, e.EmissionDirection = if n == 1 then "SmearRag" else "SmearGrit", false, Enum.ParticleOrientation.VelocityParallel, Enum.NormalId.Front
		e.Texture, e.Color, e.LightEmission, e.LightInfluence = if n == 1 then RAG else GRIT, ColorSequence.new(toned(look, if n == 1 then 0.2 else 1.6), toned(look, if n == 1 then 0 else 0.8)), if n == 1 then 0 else look.Light or 0.6, if n == 1 then 0.6 else 0.3
		e.Rotation = NumberRange.new(-90) -- turned, the picture's top leads (measured in Studio); Size is half its width
		e.Rate, e.Lifetime, e.Speed, e.Drag, e.SpreadAngle = 60, NumberRange.new(0.08, 0.22), NumberRange.new(6, if n == 1 then 20 else 40), 4, Vector2.new(18, 18)
		e.Size = if n == 1 then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2, 0.1), NumberSequenceKeypoint.new(1, 0.55, 0.25) }) else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16, 0.1), NumberSequenceKeypoint.new(1, 0.02) })
		e.Squash, e.Transparency = NumberSequence.new(if n == 1 then 0.57 else 0), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = shed
		table.insert(rags, e)
	end
	local strips: { Strip } = {}
	for n, layer in CUT do
		local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		a.Parent, b.Parent = carrier, carrier
		beam.Name, beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments, beam.Enabled = "SmearStrip", a, b, false, 14, false
		beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = layer.Picture[1], Enum.TextureMode.Stretch, 1, 0
		beam.Color = ColorSequence.new(toned(look, layer.Tone[1]), toned(look, layer.Tone[2]))
		beam.LightEmission, beam.LightInfluence, beam.ZOffset = if look.Light then math.min(look.Light, layer.Glow) else layer.Glow, if layer.Glow == 1 then 0 else 0.5, n * 0.15
		beam.Parent = carrier
		table.insert(strips, { Beam = beam, A = a, B = b, Layer = layer, Stage = 1 })
	end
	local self = setmetatable({ Carrier = carrier, Look = look, Places = {}, Strips = strips, Clock = 0, Life = 1, Shed = shed, Torn = rags, Fed = false, Stab = false }, Smear)
	live[self] = true
	return self
end

-- The blade passed here. `age`: how long ago, for places emitted together.
function Smear.add(self: Smear, tip: Vector3, hilt: Vector3, age: number?)
	if self.Stab or self.Life < 1 then return end -- a thrust's line is laid already; a blade that was met draws no swing on
	local short = math.max(0, SHORT - (tip - hilt).Magnitude)
	if short > 0 and tip ~= hilt then tip += (tip - hilt).Unit * 0.7 * short end
	local places = self.Places
	local last = places[#places]
	local step = if last then (tip - last.Tip).Magnitude else 0
	local blade = (hilt - tip).Magnitude
	if blade < 1e-3 or last and step < math.max(0.05, blade * 0.05) then return end -- a blade that only drifts at the end of a cut would curl the stroke into a loop
	local time = self.Clock - (age or 0)
	table.insert(places, { Tip = tip, In = (hilt - tip) / blade, Blade = blade, Run = if last then last.Run + step else 0, Time = if last then math.max(last.Time, time) else time })
	if last then
		self.Shed.WorldCFrame = CFrame.lookAt(tip, tip * 2 - last.Tip) -- it faces on along the cut
		self.Fed = places[#places].Run > blade * 0.4
	end
end

-- A thrust sweeps nothing and its tip hardly moves while it hits: the strips lie along the blade and close on its point.
function Smear.pierce(self: Smear, tip: Vector3, hilt: Vector3)
	local long = (tip - hilt).Magnitude
	if long < 1e-3 then return end
	self.Shed.WorldCFrame = CFrame.lookAt(hilt:Lerp(tip, 0.7), tip)
	for n, e in self.Torn do e:Emit(if n == 1 then 8 else 12) end
	if #self.Places == 0 then
		for n = 0, 3 do self:add(hilt:Lerp(tip, 0.3 + n * 0.27), hilt:Lerp(tip, -0.5), (3 - n) * 0.012) end
	end
	self.Stab = true
end

-- Two blades have met at `point`: every stroke that ran there is gone within two pictures.
function Smear.clash(point: Vector3)
	for smear in live do
		local last = smear.Places[#smear.Places]
		if last and (last.Tip - point).Magnitude < last.Blade + 4 then smear.Life = CLASH end
	end
end

-- The way the blade ran where it came nearest to `point`, nil if none did.
function Smear.way(point: Vector3): Vector3?
	local best, near = nil :: Vector3?, 6
	for smear in live do
		local places = smear.Places
		for i, place in places do
			local off = (place.Tip - point).Magnitude - place.Blade
			local before, after = places[i - 1], places[i + 1]
			if off >= near or not (before or after) then continue end
			local run = (after or place).Tip - (before or place).Tip
			if not after and places[i - 2] then run += (run - (before.Tip - places[i - 2].Tip)) / 2 end -- it is there now: as it goes, not on average since the last picture, for a cut over the top turns round between two
			best, near = run.Unit, off
		end
	end
	return best
end

-- Moves the stroke on by `dt`. False once nothing is left of it.
function Smear.step(self: Smear, dt: number): boolean
	self.Clock += dt
	local places = self.Places
	local count = #places
	if count == 0 then return true end
	for _, e in self.Torn do e.Enabled = self.Fed end -- only while the blade is moving
	self.Fed = false
	local total = places[count].Run
	local still = (self.Clock - places[count].Time) / (LIFE * self.Life) -- 0 while the blade runs, 1 when all is gone
	if still >= 1 or count == 1 then
		for _, s in self.Strips do s.Beam.Enabled = false end
		if still >= 1 then live[self] = nil end
		return still < 1
	end

	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else nil
	local ways: { Vector3 }, across: { Vector3 }, turns: { number } = {}, {}, {}
	local tipped = 0
	for i, p in places do
		local way = places[math.min(count, i + 1)].Tip - places[math.max(1, i - 1)].Tip
		ways[i] = if way.Magnitude > 1e-3 then way.Unit else Vector3.xAxis
		turns[i] = if i == 1 then 0 else turns[i - 1] + math.acos(math.clamp(ways[i]:Dot(ways[i - 1]), -1, 1))
		if eye then tipped += ways[i]:Cross(eye - p.Tip):Dot(p.In) end
	end
	for i, p in places do
		local side = p.In - ways[i] * p.In:Dot(ways[i])
		local face = if eye then ways[i]:Cross(eye - p.Tip) else ways[i]:Cross(Vector3.yAxis)
		face = if face.Magnitude > 1e-3 then face.Unit * (if tipped < 0 then -1 else 1) else Vector3.zero
		-- towards the hilt, tipped to the watcher: a level cut seen from behind was a single line. A thrust has no side of its own.
		local lean = if side.Magnitude > 0.2 then side.Unit * 0.6 + face * 0.8 else face
		across[i] = if lean.Magnitude > 1e-3 then lean.Unit else Vector3.yAxis
	end
	-- Where the stroke is `run` studs from its start: place, way, side, and how far it has turned.
	local function on(run: number): (Vector3, Vector3, Vector3, number)
		local i = 1
		while i < count - 1 and places[i + 1].Run < run do i += 1 end
		local a, b = places[i], places[i + 1]
		local span = b.Run - a.Run
		local k = math.clamp((run - a.Run) / span, 0, 1)
		local k2, k3 = k * k, k * k * k
		local at = a.Tip * (2 * k3 - 3 * k2 + 1) + ways[i] * span * (k3 - 2 * k2 + k) + b.Tip * (3 * k2 - 2 * k3) + ways[i + 1] * span * (k3 - k2)
		local way = a.Tip * (6 * k2 - 6 * k) + ways[i] * span * (3 * k2 - 4 * k + 1) + b.Tip * (6 * k - 6 * k2) + ways[i + 1] * span * (3 * k2 - 2 * k)
		return at, if way.Magnitude > 1e-3 then way.Unit else ways[i], across[i]:Lerp(across[i + 1], k), turns[i] + (turns[i + 1] - turns[i]) * k
	end

	local blade = math.clamp(places[count].Blade, THIN, DEEP)
	local heavy = if self.Look.Heavy then 1.3 else 1
	for _, s in self.Strips do
		local l = s.Layer
		local gone = math.max(0, still) / l.Life
		local head = total - l.Lag * blade * math.min(1, total / blade)
		local b, out, sideB, turnB = on(head)
		local tail = 0
		local a, into, sideA, turnA = on(tail)
		for _ = 1, 12 do -- no further back than one strip can bend
			if turnB - turnA <= TURN then break end
			tail += (head - tail) * 0.15
			a, into, sideA, turnA = on(tail)
		end
		if gone > 0 then -- the back end runs after the blade, slowly at first
			tail += (head - tail) * 0.75 * math.min(1, gone) ^ 1.6
			a, into, sideA = on(tail)
		end
		local near = if eye then math.clamp((math.min((a - eye).Magnitude, (b - eye).Magnitude, ((a + b) / 2 - eye).Magnitude) - 3.5) / 5, 0, 1) else 1
		local wide = l.Wide * blade * heavy * math.min(1, (head - tail) / (1.2 * blade)) ^ 0.7 * (0.35 + 0.65 * near)
		local show = gone < 1 and near > 0.02 and wide > 0.05
		s.Beam.Enabled = show
		if not show then continue end
		local stage = math.clamp(1 + math.floor(gone * #l.Picture), 1, #l.Picture)
		if stage ~= s.Stage then s.Stage, s.Beam.Texture = stage, l.Picture[stage] end
		local inset = l.In * blade + wide / 2
		a, b = a + sideA * (inset + l.Slip * blade), b + sideB * inset
		if self.Stab then a, b = a - sideA * inset, b - sideB * inset end
		local reach = (b - a).Magnitude
		local pull = if self.Stab then 0 else reach / (3 * math.cos(math.acos(math.clamp(into:Dot(out), -1, 1)) / 4) ^ 2)
		s.A.WorldCFrame, s.B.WorldCFrame = CFrame.fromMatrix(a, into, sideA), CFrame.fromMatrix(b, out, sideB)
		s.Beam.CurveSize0, s.Beam.CurveSize1, s.Beam.Width0, s.Beam.Width1 = pull, pull, wide, wide
		s.Beam.Transparency = NumberSequence.new(1 - (1 - l.Seen) * near * (if #l.Picture == 1 then 1 - math.min(1, gone) else 1))
	end
	return true
end

return Smear
