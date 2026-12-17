--!strict
-- Overworld ambient life (client, win-80). WeatherController owns one instance and feeds it the 0..1 rates from
-- EnvironmentProfiles.ambience plus the one wind sample; this module never writes Lighting. One invisible box follows the
-- camera and carries an emitter per kind with a non-zero rate (LockedToPart off, so particles stay in the world as it moves):
--   Motes      sunlit pollen and dust drifting in the air (warm glow dots)
--   Leaves     tumbling leaves from the canopy (green in the Bellwood, amber over Amberfall: rates.Amber)
--   Fireflies  slow pulsing yellow-green lights after dusk
--   Glitter    diamond dust twinkling in cold clear sun
--   GroundMist low mist pooled round the player's feet along a sunken lane (a thin box at the feet, not the camera box)
-- and switches the server-tagged lantern lights (AsuraLanternLight) by rates.Lanterns, and Amberfall's lavender site lights
-- (Gloam, EnvironmentProfiles.Gloam) by rates.Lavender at the world positions WeatherController puts in `Sites`.
-- A kind at rate 0 has no emitter; all zero (or Destroy) leaves nothing behind. Live particles are capped at Budget.
local Wind = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared.Wind) :: any
local CollectionService = game:GetService("CollectionService")

local Ambience = {}
Ambience.__index = Ambience

-- Procedural sprites made in the repo (assets/source/ambience), uploaded win-80.
Ambience.Leaf = "rbxassetid://138860325591751"
Ambience.Glow = "rbxassetid://84933589518173"
Ambience.Smoke = "rbxassetid://118836433841190" -- PresentationAssets.Textures.Smoke
Ambience.Budget = 420
Ambience.Size = Vector3.new(110, 40, 110)
-- Lantern lights: the server puts one off PointLight tagged LANTERN_TAG on every lantern __Glow sub (SliceDressingService.Template);
-- they follow rates.Lanterns (0 by day, 1 after dusk), checked every LANTERN_STEP seconds so newly streamed lanterns join in.
local LANTERN_TAG, LANTERN_STEP = "AsuraLanternLight", 0.5
-- A landmark's focal lanterns (attribute LanternEarly: the Ossuary tower's porch pair) run at EarlyGain times the level, so they show
-- from early dusk and are full by sunset, while the others wait for deep dusk. Still shadowless and at the same full brightness.
Ambience.EarlyGain = 3
Ambience.LanternBrightness = 1.6
-- Focal lantern glows (AsuraLanternGlow billboards on the Ossuary porch pair, SliceDressingService.Template) show with their light:
-- the sprite's opacity follows the same early level, GlowAlpha at full, so the pair reads from the arch at 770 studs.
local GLOW_TAG = "AsuraLanternGlow"
Ambience.GlowAlpha = 0.9

local NS, NK, CS = NumberSequence.new, NumberSequenceKeypoint.new, ColorSequence.new
local rgb = Color3.fromRGB

-- Rate = particles/s at full strength, Life = seconds. Live particles at full = Rate * Life.
Ambience.Kinds = {
	Motes = { Rate = 22, Life = 9, Sprite = "Glow", Size = NS({ NK(0, 0), NK(0.15, 0.22), NK(0.85, 0.22), NK(1, 0) }),
		Alpha = NS({ NK(0, 1), NK(0.2, 0.35), NK(0.8, 0.35), NK(1, 1) }), Color = CS(rgb(255, 236, 190)), Glow = 0.7, Influence = 0.4,
		Speed = { 0.2, 0.8 }, Spread = 180, Drift = 0.12, Fall = -0.05 },
	Leaves = { Rate = 9, Life = 9, Sprite = "Leaf", Size = NS({ NK(0, 0.55), NK(1, 0.5) }), Alpha = NS({ NK(0, 1), NK(0.08, 0), NK(0.9, 0), NK(1, 1) }),
		Color = CS(rgb(122, 150, 62)), Glow = 0, Influence = 1, Speed = { 1, 2.5 }, Spread = 40, Drift = 0.45, Fall = 2.2, Tumble = true },
	Fireflies = { Rate = 9, Life = 7, Sprite = "Glow", Size = NS({ NK(0, 0), NK(0.15, 0.5), NK(0.3, 0.12), NK(0.5, 0.55), NK(0.7, 0.1), NK(0.85, 0.5), NK(1, 0) }),
		Alpha = NS(0), Color = CS(rgb(214, 255, 120)), Glow = 1, Influence = 0, Speed = { 0.5, 1.4 }, Spread = 180, Drift = 0.05, Fall = -0.1, Brightness = 3 },
	-- Glitter peaks at 0.08 with a slow 3 s swell, so close sparks stay pinpoints and nothing strobes.
	Glitter = { Rate = 45, Life = 3, Sprite = "Glow", Size = NS({ NK(0, 0), NK(0.4, 0.04), NK(0.5, 0.08), NK(0.6, 0.04), NK(1, 0) }),
		Alpha = NS(0), Color = CS(rgb(235, 245, 255)), Glow = 0.6, Influence = 0.2, Speed = { 0.1, 0.4 }, Spread = 180, Drift = 0.3, Fall = 0.4, Brightness = 1.2 },
	-- Faint lit mist sprites drifting at foot height; overlap builds the pool, so each one stays very thin.
	GroundMist = { Rate = 5, Life = 16, Sprite = "Smoke", Size = NS({ NK(0, 9), NK(1, 18) }), Alpha = NS({ NK(0, 1), NK(0.3, 0.88), NK(0.7, 0.9), NK(1, 1) }),
		Color = CS(rgb(200, 208, 204)), Glow = 0, Influence = 1, Speed = { 0.1, 0.4 }, Spread = 180, Drift = 0.15, Fall = 0, Low = true },
	-- win-86 night glow. Wisps: slow cold-blue spirit-lights that swell and dim. Spores: teal bioluminescent specks rising off the floor.
	Wisps = { Rate = 4, Life = 10, Sprite = "Glow", Size = NS({ NK(0, 0), NK(0.2, 0.9), NK(0.5, 0.55), NK(0.8, 0.9), NK(1, 0) }),
		Alpha = NS({ NK(0, 1), NK(0.2, 0.1), NK(0.8, 0.1), NK(1, 1) }), Color = CS(rgb(140, 225, 255)), Glow = 1, Influence = 0,
		Speed = { 0.3, 0.9 }, Spread = 180, Drift = 0.08, Fall = -0.06, Brightness = 3 },
	Spores = { Rate = 14, Life = 8, Sprite = "Glow", Size = NS({ NK(0, 0), NK(0.15, 0.2), NK(0.85, 0.14), NK(1, 0) }),
		Alpha = NS({ NK(0, 1), NK(0.15, 0.2), NK(0.85, 0.3), NK(1, 1) }), Color = CS(rgb(110, 255, 210), rgb(150, 200, 255)), Glow = 1,
		Influence = 0, Speed = { 0.2, 0.6 }, Spread = 180, Drift = 0.06, Fall = -0.35, Brightness = 2.5 },
}
local GREEN, AMBER = rgb(122, 150, 62), rgb(214, 132, 44)

function Ambience.new(parent: Instance?): any
	return setmetatable({ Parent = parent or workspace, Box = nil, Emitters = {}, LanternClock = math.huge, Lit = 0, Sites = {}, Lavender = {}, ShaftSpots = {}, Shafts = {}, Sun = Vector3.zero }, Ambience)
end

-- Lavender light (Gloam): one soft shadowless PointLight on a Terrain attachment per site, made while rates.Lavender is up and
-- removed when it falls back to 0, so the clear look carries nothing. Spec: { Color, Range, Brightness } (EnvironmentProfiles.Gloam).
Ambience.LavenderSpec = { Color = rgb(184, 156, 240), Range = 36, Brightness = 1.3 }
local function lavender(self: any, level: number)
	local spec = self.LavenderSpec or Ambience.LavenderSpec
	if level <= 0.05 then
		for _, a in self.Lavender do a:Destroy() end
		table.clear(self.Lavender)
		return
	end
	for i, at in self.Sites do
		local a = self.Lavender[i]
		if not a or not a.Parent then
			a = Instance.new("Attachment")
			a.Name, a.WorldPosition = "AsuraLavenderSite", at
			local light = Instance.new("PointLight")
			light.Name, light.Shadows, light.Color, light.Range = "Lavender", false, spec.Color, spec.Range
			light.Parent = a
			a.Parent = workspace.Terrain
			self.Lavender[i] = a
		end
		(a :: any).Lavender.Brightness = spec.Brightness * level
	end
end

local function emitter(self: any, kind: string, spec: any): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.LockedToPart = kind, (Ambience :: any)[spec.Sprite], false
	e.Lifetime, e.Speed = NumberRange.new(spec.Life * 0.7, spec.Life), NumberRange.new(spec.Speed[1], spec.Speed[2])
	e.SpreadAngle, e.Size, e.Transparency, e.Color = Vector2.new(spec.Spread, spec.Spread), spec.Size, spec.Alpha, spec.Color
	e.LightEmission, e.LightInfluence, e.Brightness = spec.Glow, spec.Influence, spec.Brightness or 1
	e.EmissionDirection = if spec.Fall > 1 then Enum.NormalId.Bottom else Enum.NormalId.Top
	e.Drag = if spec.Tumble then 0.6 else 0.2
	if spec.Tumble then
		-- Tumbling: spin plus a squash that flips the leaf edge-on and back.
		e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-120, 120)
		e.Squash = NS({ NK(0, 0), NK(0.2, 0.8), NK(0.4, -0.6), NK(0.6, 0.7), NK(0.8, -0.5), NK(1, 0) })
	elseif spec.Low then
		e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-6, 6)
	end
	e.Rate = 0
	e.Parent = if spec.Low then self.Low else self.Box
	return e
end

-- Glowing mushroom caps (win-86): the server's tagged GlowSpores emitters, lit after dusk within CAP_RANGE of the camera only.
local CAP_TAG, CAP_RANGE = "AsuraGlowCap", 160

-- Night neon (win-132): parts the server tags NEON_TAG (the Colossal Sword's edge inlay, SliceDressingService.Template) carry their
-- day look as DayMaterial/DayColor. After dusk they turn steady Neon. Each part switches once each way: on above NEON_ON, off below
-- NEON_OFF, so a level hovering at dusk never makes it flicker. Never pulsed or animated.
local NEON_TAG, NEON_ON, NEON_OFF, NEON_COLOR = "AsuraNightNeon", 0.35, 0.25, rgb(92, 150, 230)
local neonLit: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function neon(level: number)
	for _, p in CollectionService:GetTagged(NEON_TAG) do
		local was = neonLit[p] == true
		local on = if was then level > NEON_OFF else level > NEON_ON
		if on ~= was and p:IsA("BasePart") then
			neonLit[p] = on
			if on then
				p.Material, p.Color = Enum.Material.Neon, NEON_COLOR
			else
				local name, colour = p:GetAttribute("DayMaterial"), p:GetAttribute("DayColor")
				local ok, material = pcall(function() return (Enum.Material :: any)[name] end)
				p.Material = if ok and material then material else Enum.Material.Metal
				if typeof(colour) == "Color3" then p.Color = colour end
			end
		end
	end
end

local function lanterns(level: number, at: Vector3?)
	neon(level)
	for _, light in CollectionService:GetTagged(LANTERN_TAG) do
		local lv = if light:GetAttribute("LanternEarly") then math.min(1, level * Ambience.EarlyGain) else level
		local on = lv > 0.05
		if light.Enabled ~= on then light.Enabled = on end
		if on then light.Brightness = Ambience.LanternBrightness * lv end
	end
	for _, glow in CollectionService:GetTagged(GLOW_TAG) do
		local lv = if glow:GetAttribute("LanternEarly") then math.min(1, level * Ambience.EarlyGain) else level
		local on = lv > 0.05
		if glow.Enabled ~= on then glow.Enabled = on end
		local image = glow:FindFirstChild("Glow")
		if on and image then image.ImageTransparency = 1 - Ambience.GlowAlpha * lv end
	end
	for _, e in CollectionService:GetTagged(CAP_TAG) do
		local part = e.Parent
		local on = level > 0.3 and at ~= nil and part ~= nil and part:IsA("BasePart") and (part.Position - at).Magnitude < CAP_RANGE
		if e.Enabled ~= on then e.Enabled = on end
	end
end

-- Qi aura (win-86): under the canopy at midnight the moon fill alone left the floor black (capture win/vesp86 07). One soft,
-- shadowless cool light on the player's root by the lantern level: the one real light the night budget spends on the player.
Ambience.Aura = { Range = 26, Brightness = 0.85, Color = rgb(196, 218, 255) } -- 1.1 bleached a trunk 6 studs away (capture 09)
local function aura(self: any, level: number, root: BasePart?)
	local light = self.AuraLight
	if root and (not light or light.Parent ~= root) and level > 0.05 then
		if light then light:Destroy() end
		light = Instance.new("PointLight")
		light.Name, light.Shadows, light.Range, light.Color = "AsuraQiAura", false, Ambience.Aura.Range, Ambience.Aura.Color
		light.Parent = root
		self.AuraLight = light
	end
	if light then
		local on = level > 0.05 and root ~= nil and light.Parent == root
		if light.Enabled ~= on then light.Enabled = on end
		if on then light.Brightness = Ambience.Aura.Brightness * level end
	end
end

-- Light shafts (forest-look, 15-16 Dec): a few thin sunlit beams down through the canopy over a sunken lane's road. WeatherController
-- sets ShaftSpots (dense candidates along each lane's road) and Sun. Round 1 (three bright layers cut off above the road) read as a
-- hard slab; round 2 (five layers at 0.93-0.985) vanished; round 3 is thin, three soft layers, uneven strength, fading into the ground.
-- The crowns are CanQuery false, so a ray cannot find canopy gaps: the spots are spaced Gap apart and thinned by a fixed hash instead.
-- A beam within Near studs of the camera faces it as a wide pane (round-3 take), so those are switched off. Plain beams still read
-- as hard-edged panes (agy, round 3): each beam carries the soft Smoke sprite stretched along its length, so edges and ends feather.
-- Layers = { width share, alpha }; Keep beams at most over all lanes; Reaim when the sun has moved that far (dot).
Ambience.Shaft = table.freeze({ Height = 70, Top = 5, Foot = 12, Color = rgb(255, 238, 204), Keep = 8, Gap = 40, Near = 24, Reaim = 0.995,
	Layers = { { 0.55, 0.82 }, { 1, 0.9 } } })
local function clearShafts(self: any)
	for _, inst in self.Shafts do inst:Destroy() end
	table.clear(self.Shafts)
end
local function pickSpots(self: any): { Vector3 }
	local S, out = Ambience.Shaft, {}
	for _, spot in self.ShaftSpots do
		if #out >= S.Keep then break end
		local far = (math.sin(spot.X * 12.9898 + spot.Z * 78.233) * 43758.5453) % 1 > 0.35 -- skip about a third, unevenly
		for _, kept in out do
			if not far then break end
			if (kept - spot).Magnitude < S.Gap then far = false end
		end
		if far then table.insert(out, spot) end
	end
	return out
end
local function shafts(self: any, level: number)
	local sun = if level > 0.05 and #self.ShaftSpots > 0 then self.Sun else Vector3.zero -- WeatherController sets Sun (it owns Lighting)
	if sun.Y <= 0.25 then
		clearShafts(self)
		self.ShaftSun = nil
		return
	end
	local S = Ambience.Shaft
	if not (self.ShaftSun and self.ShaftSun:Dot(sun) >= S.Reaim) then -- rebuild only when the sun has moved
		clearShafts(self)
		self.ShaftSun = sun
		for n, spot in pickSpots(self) do
			local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
			top.Name, foot.Name, foot.Position, top.Position = "AsuraShaftTop", "AsuraShaftFoot", spot, spot + sun * S.Height
			top.Parent, foot.Parent = workspace.Terrain, workspace.Terrain
			table.insert(self.Shafts, top); table.insert(self.Shafts, foot)
			local strength = 0.55 + 0.45 * ((n * 0.618) % 1) -- uneven: some beams barely there
			for _, layer in S.Layers do
				local a = 1 - (1 - layer[2]) * strength
				local beam = Instance.new("Beam")
				beam.Name, beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = "AsuraLaneShaft", top, foot, true, 8
				beam.Width0, beam.Width1 = S.Top * layer[1], S.Foot * layer[1]
				beam.LightEmission, beam.LightInfluence, beam.Color = 1, 0, CS(S.Color)
				beam.Texture, beam.TextureMode, beam.TextureLength = Ambience.Smoke, Enum.TextureMode.Stretch, 1
				-- out of the crowns, held, then thinning into the ground: no edge, no cut-off
				beam.Transparency = NS({ NK(0, 1), NK(0.25, a), NK(0.7, a), NK(1, 1) })
				beam.Parent = top
				table.insert(self.Shafts, beam)
			end
		end
	end
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	for _, inst in self.Shafts do
		if inst.Name == "AsuraLaneShaft" then
			local beam = inst :: Beam
			local a0, a1 = (beam.Attachment0 :: Attachment).Position, (beam.Attachment1 :: Attachment).Position
			local ab = a1 - a0
			local u = math.clamp((eye - a0):Dot(ab) / ab:Dot(ab), 0, 1)
			beam.Enabled = (a0 + ab * u - eye).Magnitude > S.Near
		end
	end
end

function Ambience.Update(self: any, dt: number, at: Vector3?, rates: { [string]: number }?, wind: any?, root: BasePart?)
	local level = if rates then math.clamp(rates.Lanterns or 0, 0, 1) else 0
	self.LanternClock += dt
	if self.LanternClock >= LANTERN_STEP or math.abs(level - self.Lit) > 0.1 then
		self.LanternClock, self.Lit = 0, level
		lanterns(level, at)
		aura(self, level, root)
		lavender(self, if rates then math.clamp(rates.Lavender or 0, 0, 1) else 0)
		shafts(self, if rates then rates.Shafts or 0 else 0)
	end
	local wanted = false
	if rates and at then
		for kind, v in rates do if Ambience.Kinds[kind] and v > 0.02 then wanted = true end end
	end
	if not wanted or not rates or not at then return self:Clear() end
	if not self.Box then
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "AsuraAmbienceFx", true, false, false, false, false
		p.Transparency, p.Size = 1, Ambience.Size
		p.Parent = self.Parent
		self.Box = p
	end
	self.Box.CFrame = CFrame.new(at + Vector3.new(0, 6, 0))
	if (rates.GroundMist or 0) > 0.02 then
		if not self.Low then
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "AsuraGroundMist", true, false, false, false, false
			p.Transparency, p.Size = 1, Vector3.new(150, 3, 150)
			p.Parent = self.Parent
			self.Low = p
		end
		self.Low.CFrame = CFrame.new(if root then root.Position - Vector3.new(0, 1.5, 0) else at - Vector3.new(0, 9, 0))
	end
	local live = 0
	for kind, spec in Ambience.Kinds do live += spec.Rate * spec.Life * math.min(rates[kind] or 0, 1) end
	local fit = if live > Ambience.Budget then Ambience.Budget / live else 1
	for kind, spec in Ambience.Kinds do
		local r = rates[kind] or 0
		local e = self.Emitters[kind]
		if r <= 0.02 then
			if e then e:Destroy(); self.Emitters[kind] = nil end
			if spec.Low and self.Low then self.Low:Destroy(); self.Low = nil end
			continue
		end
		if not e then e = emitter(self, kind, spec); self.Emitters[kind] = e end
		e.Rate = spec.Rate * math.min(r, 1) * fit
		local x, y, z = 0, -spec.Fall, 0
		if wind then x, y, z = Wind.drift(wind, spec.Fall, spec.Drift) end
		e.Acceleration = Vector3.new(x, y, z)
		if kind == "Leaves" then e.Color = CS(GREEN:Lerp(AMBER, math.clamp(rates.Amber or 0, 0, 1))) end
	end
end

-- Live particles at the current rates (for the budget test and Studio checks).
function Ambience.Live(self: any): number
	local n = 0
	for kind, e in self.Emitters do n += e.Rate * Ambience.Kinds[kind].Life end
	return n
end

function Ambience.Clear(self: any)
	for _, e in self.Emitters do e:Destroy() end
	table.clear(self.Emitters)
	if self.Box then self.Box:Destroy(); self.Box = nil end
	if self.Low then self.Low:Destroy(); self.Low = nil end
end

function Ambience.Destroy(self: any)
	self:Clear()
	lanterns(0)
	lavender(self, 0)
	shafts(self, 0)
	if self.AuraLight then self.AuraLight:Destroy(); self.AuraLight = nil end
end

return Ambience
