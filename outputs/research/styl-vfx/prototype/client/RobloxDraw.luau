--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Client/RobloxDraw
-- Draws one slam telegraph on this client: a dark-backed ring at the hit radius, a fill that reaches the ring on the
-- impact frame, a shock ring after it, and the STYL-authored layers in Templates.GroundSlam (Windup, Impact,
-- Recovery). A wave (a spec with a Speed) draws WaveLook instead of the full fill: an origin disc, a faint band over
-- the ground the front has yet to cross, and the front in the fill colour. Everything here is made on the client, so
-- nothing replicates or streams; TelegraphPlayer destroys it.
local Shared = (script.Parent :: Instance).Parent:WaitForChild("Shared")
local EmitPlan = require(Shared:WaitForChild("EmitPlan")) :: any
local GroundTone = require(Shared:WaitForChild("GroundTone")) :: any
local Telegraph = require(Shared:WaitForChild("SlamTelegraph")) :: any
local WaveLook = require(Shared:WaitForChild("WaveLook")) :: any
local Players = game:GetService("Players")

local Draw = {}

-- A quarter circle as one cubic Bezier: each handle is 0.5523 of the radius.
local HANDLE = 0.5523
local LIFT = 0.06
local CORE_WIDTH = 0.9
local BACK_WIDTH = 1.7
local WAVE_WIDTH = 1.4
local CORE = Color3.fromRGB(220, 35, 52)
local CORE_HOT = Color3.fromRGB(255, 104, 80)
local BACK = Color3.fromRGB(16, 6, 8)
local SCORCH = Color3.fromRGB(58, 24, 20)
local WAVE = Color3.fromRGB(255, 196, 160)
local PHASES = { "Windup", "Impact", "Recovery" }
-- Kinds this player can run from Emit attributes. Anything tagged StylVFX (Shockwave, Decal, Debris...) needs STYL's
-- runtime and is switched off instead.
local WINDOWED = { Beam = true, Trail = true, PointLight = true, SpotLight = true, SurfaceLight = true }

Draw.Counts = { Drawn = 0, Layers = 0, Emitters = 0, IgnoredAddons = 0, DarkFill = 0 }

export type Options = {
	Root: Instance,
	Template: () -> Instance?,
	Density: () -> number,
	-- Which attachment axis the flat ribbon keeps: true puts Y up, false puts Y along the radius.
	RibbonUp: boolean?,
	-- Sign of the second Bezier handle; flips if a build of Roblox measures CurveSize1 the other way.
	Handle1Sign: number?,
	-- The wave's ahead band colour: nil keeps the fill colour; "Light" or "Dark" changes the ground's value instead
	-- of its hue. A warm band over green grass reads olive at any strength (orchestrator, 8 Dec 15:40), so 20c
	-- shoots all three side by side.
	AheadTint: string?,
}
local AHEAD_TINTS: { [string]: Color3 } = { Light = Color3.new(1, 1, 1), Dark = Color3.new(0, 0, 0) }
-- Flat: the ribbon's width runs out from the centre, so the band lies on the ground. Otherwise it follows
-- options.RibbonUp: the width stands up, which reads as a line on the narrow slam rings but as a wall on a wide band
-- (item 20, 8 Dec 14:30: the hammer's front and ahead band stood up as cylinder walls).
type Ring = { Attachments: { Attachment }, Beams: { Beam }, Radius: number, Flat: boolean }

local function part(name: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Locked = true
	p.Parent = parent
	return p
end

-- X follows the counter-clockwise tangent, which the beam handles use.
local function arcFrame(radius: number, angle: number, ribbonUp: boolean): CFrame
	local c, s = math.cos(angle), math.sin(angle)
	local secondary = if ribbonUp then Vector3.yAxis else Vector3.new(c, 0, s)
	return CFrame.fromMatrix(Vector3.new(c * radius, 0, s * radius), Vector3.new(-s, 0, c), secondary)
end

local function ring(base: BasePart, name: string, radius: number, width: number, color: Color3, zOffset: number, options: Options, flat: boolean?): Ring
	local ribbonUp = not flat and options.RibbonUp ~= false
	local attachments: { Attachment } = {}
	for i = 0, 3 do
		local a = Instance.new("Attachment")
		a.Name = name .. "Point" .. i
		a.CFrame = arcFrame(radius, i * math.pi / 2, ribbonUp)
		a.Parent = base
		attachments[i + 1] = a
	end
	local beams: { Beam } = {}
	for i = 1, 4 do
		local b = Instance.new("Beam")
		b.Name = name .. "Arc" .. i
		b.Attachment0 = attachments[i]
		b.Attachment1 = attachments[i % 4 + 1]
		b.CurveSize0 = radius * HANDLE
		b.CurveSize1 = radius * HANDLE * (options.Handle1Sign or 1)
		b.Segments = 16
		b.Width0 = width
		b.Width1 = width
		b.Color = ColorSequence.new(color)
		b.LightEmission = 0
		b.LightInfluence = 0
		b.FaceCamera = false
		b.Transparency = NumberSequence.new(1)
		b.ZOffset = zOffset
		b.Parent = base
		beams[i] = b
	end
	return { Attachments = attachments, Beams = beams, Radius = radius, Flat = flat == true }
end

local function resize(r: Ring, radius: number, options: Options)
	if math.abs(r.Radius - radius) < 1e-3 then
		return
	end
	r.Radius = radius
	local ribbonUp = not r.Flat and options.RibbonUp ~= false
	for i, a in r.Attachments do
		a.CFrame = arcFrame(radius, (i - 1) * math.pi / 2, ribbonUp)
	end
	for _, b in r.Beams do
		b.CurveSize0 = radius * HANDLE
		b.CurveSize1 = radius * HANDLE * (options.Handle1Sign or 1)
	end
end

local function paint(r: Ring, transparency: number, width: number, color: Color3?)
	local t = NumberSequence.new(math.clamp(transparency, 0, 1))
	local c = if color then ColorSequence.new(color) else nil
	for _, b in r.Beams do
		b.Transparency = t
		b.Width0 = width
		b.Width1 = width
		if c then
			b.Color = c
		end
	end
end

-- The mean base colour (0-255) of the ground at the slam centre and four points at 60% of the radius, or nil when
-- no ray hits. Characters, the anchor and the telegraph folder are skipped.
local function groundColor(cue: any, radius: number, root: Instance): (number?, number?, number?)
	local skip: { Instance } = { root }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	if typeof(cue.Anchor) == "Instance" then
		table.insert(skip, cue.Anchor)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.IgnoreWater = true
	local r, g, b, n = 0, 0, 0, 0
	for i = 0, 4 do
		local offset = if i == 0 then Vector3.zero else Vector3.new(math.cos(i * math.pi / 2), 0, math.sin(i * math.pi / 2)) * radius * 0.6
		local hit = workspace:Raycast(Vector3.new(cue.X, cue.Y + 3, cue.Z) + offset, Vector3.new(0, -8, 0), params)
		local color: Color3? = nil
		if hit and hit.Instance:IsA("Terrain") then
			local ok, value = pcall(function()
				return (hit.Instance :: Terrain):GetMaterialColor(hit.Material)
			end)
			color = if ok then value else nil
		elseif hit and hit.Instance:IsA("BasePart") then
			color = (hit.Instance :: BasePart).Color
		end
		if color then
			r, g, b, n = r + color.R * 255, g + color.G * 255, b + color.B * 255, n + 1
		end
	end
	if n == 0 then
		return nil, nil, nil
	end
	return r / n, g / n, b / n
end

local function attributesOf(inst: Instance): { [string]: any }
	return inst:GetAttributes()
end

-- Copies one phase layer onto `base`. An Attachment with a RimCount attribute is repeated that many times around the
-- rim (at RimShare of the radius, default 1); other attachments keep their authored offset from the slam centre.
local function placeLayer(layer: Instance, base: BasePart, radius: number): { Attachment }
	local copy = layer:Clone()
	local found: { Attachment } = {}
	if copy:IsA("Attachment") then
		table.insert(found, copy)
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("Attachment") then
			table.insert(found, d)
		end
	end
	local placed: { Attachment } = {}
	for _, a in found do
		local rim = a:GetAttribute("RimCount")
		if type(rim) == "number" and rim >= 1 then
			local share = a:GetAttribute("RimShare")
			local r = radius * (if type(share) == "number" then share else 1)
			local height = a.CFrame.Position.Y
			for k = 0, math.floor(math.min(rim, 48)) - 1 do
				local angle = k * 2 * math.pi / math.floor(math.min(rim, 48))
				local spot = a:Clone()
				local at = Vector3.new(math.cos(angle) * r, height, math.sin(angle) * r)
				spot.CFrame = CFrame.lookAt(at, at + Vector3.new(math.cos(angle), 0, math.sin(angle)))
				spot.Parent = base
				table.insert(placed, spot)
			end
			a:Destroy()
		else
			a.Parent = base
			table.insert(placed, a)
		end
	end
	if copy.Parent == nil and not copy:IsA("Attachment") then
		copy:Destroy()
	end
	return placed
end

-- Plans the emitters under one placed layer. Returns the plan items and when (seconds after the phase starts) the
-- last particle can still be on screen.
local function planLayer(phase: string, points: { Attachment }, density: number, plan: { any }): number
	local last = 0
	for _, point in points do
		for _, inst in point:GetDescendants() do
			if inst:GetAttribute("StylVFX") ~= nil then
				Draw.Counts.IgnoredAddons += 1
				pcall(function()
					(inst :: any).Enabled = false
				end)
			elseif inst:IsA("ParticleEmitter") then
				local emitter = inst
				emitter.Enabled = false
				local rate = emitter.Rate
				local events = EmitPlan.events(attributesOf(emitter), rate, density)
				local life = emitter.Lifetime.Max / math.max(0.01, emitter.TimeScale)
				last = math.max(last, EmitPlan.length(events, life))
				Draw.Counts.Emitters += 1
				for _, event in events do
					if event.Duration > 0 then
						table.insert(plan, { Phase = phase, At = event.At, Run = function()
							if emitter.Parent then
								emitter.Rate = rate * density
								emitter.Enabled = true
								if event.Count > 0 then
									emitter:Emit(event.Count)
								end
							end
						end })
						table.insert(plan, { Phase = phase, At = event.At + event.Duration, Run = function()
							if emitter.Parent then
								emitter.Enabled = false
							end
						end })
					elseif event.Count > 0 then
						table.insert(plan, { Phase = phase, At = event.At, Run = function()
							if emitter.Parent then
								emitter:Emit(event.Count)
							end
						end })
					end
				end
			elseif WINDOWED[inst.ClassName] then
				local thing = inst :: any
				thing.Enabled = false
				local events = EmitPlan.events(attributesOf(inst), 0, 1)
				Draw.Counts.Emitters += 1
				for _, event in events do
					-- STYL pulses a windowed kind for 0.3 s when EmitDuration is unset.
					local window = if event.Duration > 0 then event.Duration else 0.3
					last = math.max(last, event.At + window)
					table.insert(plan, { Phase = phase, At = event.At, Run = function()
						if thing.Parent then
							thing.Enabled = true
						end
					end })
					table.insert(plan, { Phase = phase, At = event.At + window, Run = function()
						if thing.Parent then
							thing.Enabled = false
						end
					end })
				end
			end
		end
	end
	return last
end

function Draw.new(options: Options): (cue: any) -> any
	return function(cue: any): any
		local spec = cue.Spec
		local radius = spec.Radius
		local marks = Telegraph.marks(spec)
		local model = Instance.new("Model")
		model.Name = "SlamTelegraph" .. cue.Id
		local base = part("Base", model)
		base.Transparency = 1
		base.Size = Vector3.one
		base.CFrame = CFrame.new(cue.X, cue.Y + LIFT, cue.Z)
		local tone = GroundTone.fill(groundColor(cue, radius, options.Root))
		if tone.Style == "Dark" then
			Draw.Counts.DarkFill += 1
		end
		local fillColor = Color3.fromRGB(tone.R, tone.G, tone.B)
		local disc = part("Fill", model)
		disc.Shape = Enum.PartType.Cylinder
		disc.Material = (Enum.Material :: any)[tone.Material]
		disc.Color = fillColor
		disc.Transparency = 1
		model:SetAttribute("FillStyle", tone.Style)
		disc.Size = Vector3.new(0.04, 0.05, 0.05)
		disc.CFrame = base.CFrame * CFrame.Angles(0, 0, math.pi / 2)
		local back = ring(base, "Back", radius, BACK_WIDTH, BACK, 0.3, options)
		local core = ring(base, "Core", radius, CORE_WIDTH, CORE, 0.6, options)
		local wave = ring(base, "Wave", radius, WAVE_WIDTH, if spec.Speed then fillColor else WAVE, 0.9, options, spec.Speed ~= nil)
		-- A wave's faint band over the ground its front has yet to cross: one flat ring as wide as the band.
		local aheadColor = if options.AheadTint then AHEAD_TINTS[options.AheadTint] or fillColor else fillColor
		local ahead = if spec.Speed then ring(base, "Ahead", radius, 1, aheadColor, 0.1, options, true) else nil
		-- A wave's origin target: a thin flat ring the windup disc fills to.
		local originRing = if spec.Speed
			then ring(base, "OriginRing", math.min(WaveLook.OriginRadius, radius), WaveLook.OriginRingWidth, fillColor, 0.8, options, true)
			else nil
		local rimScale = if spec.Speed then WaveLook.RimScale else 1

		local plan: { any } = {}
		local linger = 0
		local template = options.Template()
		if template then
			local density = math.clamp(options.Density(), 0, 1)
			local starts = { Windup = 0, Impact = Telegraph.seconds(marks.Impact), Recovery = Telegraph.seconds(marks.ActiveEnd) }
			local done = Telegraph.seconds(marks.Done)
			for _, phase in PHASES do
				local layer = template:FindFirstChild(phase)
				if layer then
					Draw.Counts.Layers += 1
					local last = planLayer(phase, placeLayer(layer, base, radius), density, plan)
					linger = math.max(linger, (starts :: any)[phase] + last - done)
				end
			end
		end
		model.Parent = options.Root
		Draw.Counts.Drawn += 1

		local insideK = 0
		local visual: any = { Linger = linger, Plan = plan }
		function visual.apply(_: any, s: any, inside: boolean)
			local live = 1 - s.Fade
			insideK += ((if inside and s.Phase == "Windup" then 1 else 0) - insideK) * 0.25
			local grow = 1 + 0.35 * insideK + 0.3 * s.Commit
			paint(core, 1 - s.Edge, CORE_WIDTH * grow * rimScale, CORE:Lerp(CORE_HOT, s.Commit))
			paint(back, 1 - s.Edge * 0.7, BACK_WIDTH * grow * rimScale, nil)
			local look = WaveLook.frame(spec, s, tone)
			if look then
				-- A wave: the disc is the origin marker, and nothing is drawn behind the front.
				local origin = look.Origin
				if origin.Opacity <= 0.002 or origin.Radius <= 0.01 then
					disc.Transparency = 1
				else
					disc.Size = Vector3.new(0.04, 2 * origin.Radius, 2 * origin.Radius)
					disc.Transparency = 1 - origin.Opacity
				end
				if originRing then
					local mark = look.OriginRing
					paint(originRing, if mark.Opacity > 0.002 then 1 - mark.Opacity else 1, mark.Width, nil)
				end
				local band = look.Ahead
				if ahead and band.Opacity > 0.002 and band.Outer - band.Inner > 0.05 then
					resize(ahead, (band.Inner + band.Outer) / 2, options)
					paint(ahead, 1 - band.Opacity, band.Outer - band.Inner, nil)
				elseif ahead then
					paint(ahead, 1, 1, nil)
				end
				local front = look.Front
				if front.Opacity > 0.002 then
					resize(wave, front.Radius, options)
					paint(wave, 1 - front.Opacity, front.Width, nil)
				else
					paint(wave, 1, WAVE_WIDTH, nil)
				end
				return
			end
			if s.Fill <= 0.002 or live <= 0.002 then
				disc.Transparency = 1
			else
				local d = 2 * radius * s.Fill
				disc.Size = Vector3.new(0.04, d, d)
				disc.Transparency = 1 - (tone.Base + tone.Gain * s.Fill) * live
				disc.Color = if s.Phase == "Recovery" or s.Phase == "Done" then fillColor:Lerp(SCORCH, math.min(1, s.Fade * 2)) else fillColor
			end
			if s.Wave > 0 and s.Wave < 1 then
				resize(wave, radius * (0.92 + 0.28 * s.Wave), options)
				paint(wave, 0.35 + 0.65 * s.Wave, WAVE_WIDTH * (1 - 0.6 * s.Wave), nil)
			else
				paint(wave, 1, WAVE_WIDTH, nil)
			end
		end
		function visual.destroy(_: any)
			model:Destroy()
		end
		return visual
	end
end

return Draw
