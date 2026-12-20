--!strict
-- Bloodline looks: PROOF of two of the eleven (Combat's BLOODLINE_LOOKS_PROPOSAL, 19 Dec), Play only, not wired in.
-- A look never changes power. Each has a body layer kept dim at rest, a weapon layer seen only while swinging, and one
-- action. Uploaded kit textures only; white-hot and iron-grey or ember amber, never red, no cel bands or outlines.
-- Sounds are named per effect and stay silent until elevenlabs-sfx uploads and registers them.
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference)
local Audio = (function(): any
	local m = if script and script.Parent then script.Parent:FindFirstChild("SpatialAudio") else nil
	return if m and m:IsA("ModuleScript") then require(m) :: any else nil
end)()

local TEX = {
	Bolt = { "rbxassetid://83634330863858", "rbxassetid://123627333531333", "rbxassetid://115877516403394" },
	Band = "rbxassetid://139546609674187",
	Glow = "rbxassetid://86438915917473",
	Spark = "rbxassetid://101037897911108",
	Streak = "rbxassetid://72864526467906",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
}
local HOT = Color3.fromRGB(252, 252, 252)
local IRON = Color3.fromRGB(168, 168, 170)
local ASH = Color3.fromRGB(92, 90, 88)
local CHARCOAL = Color3.fromRGB(62, 60, 58) -- the palms: dark enough that the ember light reads on them, not instead of them
local EMBER = Color3.fromRGB(255, 190, 92) -- amber-gold, held well off red
local EMBER_DIM = Color3.fromRGB(140, 120, 108)
local SOOT = Color3.fromRGB(30, 29, 28)
local UP = Vector3.yAxis

local Looks = {}

local function sound(key: string, at: Vector3, volume: number?)
	if Audio then Audio.at(key, at, volume) end
end

-- A looped bed that rides a part (silent until the key is uploaded and registered).
local function bed(key: string, parent: Instance, volume: number): Sound?
	return if Audio then Audio.play(key, parent, volume, true) else nil
end

local function smooth(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end

local function seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2])) end
	return NumberSequence.new(keys)
end

local function attach(parent: Instance, at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Parent = parent
	a.WorldPosition = at
	return a
end

local function beam(a0: Attachment, a1: Attachment, texture: string, color: ColorSequence, props: { [string]: any }?): Beam
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1, b.Texture, b.Color = a0, a1, texture, color
	b.LightEmission, b.LightInfluence, b.FaceCamera, b.Segments = 1, 0, true, 8
	b.Transparency = NumberSequence.new(1)
	for k, v in props or {} do (b :: any)[k] = v end
	b.Parent = a0 -- under its own attachment, so destroying the attachment takes the beam with it (g1r4: 336 orphans)
	return b
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.LightInfluence = 0, 0
	for k, v in props do (e :: any)[k] = v end
	e.Parent = parent
	return e
end

local function holder(at: Vector3, life: number): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size, p.CFrame, p.Name = Vector3.new(1, 1, 1), CFrame.new(at), "BloodlineFx"
	p.Parent = Workspace
	Debris:AddItem(p, life)
	return p
end

-- Run step(age) every frame for `life` seconds.
local function animate(life: number, step: (number) -> ())
	local t0 = os.clock()
	local c: RBXScriptConnection
	c = RunService.RenderStepped:Connect(function()
		local age = os.clock() - t0
		step(math.min(age, life))
		if age >= life then c:Disconnect() end
	end)
end

local function opacity(b: Beam, o: number)
	b.Transparency = NumberSequence.new(1 - math.clamp(o, 0, 1))
end

-- The weapon layer: Trails on the held blade itself (tip to guard), 0.3 s, live while in combat. The server's strike arcs
-- are Combat's and stay untouched. Rebuilt when the weapon part is swapped.
type Stroke = { texture: string, color: ColorSequence, light: number, alpha: number, width: number, head: number?, life: number? }
type Blade = { set: (boolean) -> (), destroy: () -> () }
local TRAIL_LIFE = 0.3
local function bladeTrails(character: Model, strokes: { Stroke }, grain: { [string]: any }?): Blade
	local made: { Instance } = {}
	local live: { Trail | ParticleEmitter } = {}
	local on = false
	local function build()
		for _, i in made do i:Destroy() end
		table.clear(made)
		table.clear(live)
		local w = character:FindFirstChild("AsuraWeapon")
		if not (w and w:IsA("BasePart")) then return end
		local tip, guard = Instance.new("Attachment"), Instance.new("Attachment")
		tip.Name, guard.Name = "BloodlineTip", "BloodlineGuard"
		tip.Position, guard.Position = Vector3.new(0, 0, -w.Size.Z / 2), Vector3.new(0, 0, w.Size.Z / 2 - 1)
		tip.Parent, guard.Parent = w, w
		table.insert(made, tip)
		table.insert(made, guard)
		for _, st in strokes do
			local t = Instance.new("Trail")
			t.Name, t.Attachment0, t.Attachment1 = "BloodlineTrail", tip, guard
			t.Texture, t.TextureMode, t.Color = st.texture, Enum.TextureMode.Stretch, st.color
			t.LightEmission, t.LightInfluence, t.FaceCamera = st.light, 0, true
			t.Lifetime, t.MinLength = st.life or TRAIL_LIFE, 0.05
			t.WidthScale = seq({ { 0, st.head or 1 }, { 1, st.width } })
			-- the newest edge eases in off the blade, so a slow swing never shows the strip's hard square end
			t.Transparency = seq({ { 0, 1 }, { 0.12, 1 - st.alpha }, { 1, 1 } })
			t.Enabled = on
			t.Parent = tip -- under the tip, so a rebuild or destroy() removes it with the attachments
			table.insert(live, t)
		end
		if grain then
			local e = emitter(tip, grain)
			e.Enabled = on
			table.insert(live, e)
		end
	end
	build()
	local swapped = character.ChildAdded:Connect(function(c) if c.Name == "AsuraWeapon" then task.defer(build) end end)
	return {
		set = function(v: boolean)
			on = v
			for _, t in live do t.Enabled = v end
		end,
		destroy = function()
			swapped:Disconnect()
			for _, i in made do i:Destroy() end
		end,
	}
end

-- The highest point of the head and anything worn on it, in the head's space: the crown sits above whatever hat is on.
local function headTop(character: Model, head: BasePart): number
	local top = head.Size.Y / 2
	for _, acc in character:GetChildren() do
		local handle = if acc:IsA("Accessory") then acc:FindFirstChild("Handle") else nil
		if handle and handle:IsA("BasePart") then
			local cf, sz = handle.CFrame, handle.Size
			local up = math.abs(cf.RightVector.Y) * sz.X + math.abs(cf.UpVector.Y) * sz.Y + math.abs(cf.LookVector.Y) * sz.Z
			top = math.max(top, cf.Position.Y + up / 2 - head.Position.Y)
		end
	end
	return top
end

export type Handle = { setCombat: (boolean) -> (), finisher: (Vector3) -> (), cast: (Vector3) -> (), destroy: () -> () }

-- Stormcrowned (Legendary): an arc crown present at rest and full in combat, a lightning filament on the blade, and the finisher a rising
-- thunder column at the Skarn Thunder bar. Sounds: Bloodline_Stormcrowned_CrownHum (crown, low, looped), _Crack and _Roll (finisher).
local function stormcrowned(character: Model): Handle
	local head = character:WaitForChild("Head") :: BasePart
	-- Round 4 (blood4 take, 20 Dec): a 5-stud ring seen near edge-on from the player's camera collapsed into a line of
	-- crackle at 15 and vanished at 40. A crown reads by its points, so it is now a small band just over the head's top
	-- with eight tapered tines standing up from it, tall and short in turn, each on a soft soot falloff drawn behind it
	-- (darkness first, then brightness). The bolt crackle runs between the tine tips in combat only. Neutral white.
	local R, N = 1.25, 8
	local base: { Attachment } = {}
	local tips: { Attachment } = {}
	local cores: { Beam } = {}
	local glows: { Beam } = {}
	local shades: { Beam } = {}
	local arcs: { Beam } = {}
	local function point(name: string): Attachment
		local p = Instance.new("Attachment")
		p.Name, p.Parent = name, head
		return p
	end
	local rest: { Vector3 } = {}
	local lag: { Vector3 } = {}
	for i = 1, N do
		base[i], tips[i] = point("CrownPoint"), point("CrownTip")
		rest[i], lag[i] = Vector3.zero, Vector3.zero
	end
	for i = 1, N do
		local a, b, tall = base[i], base[i % N + 1], i % 2 == 1
		-- the band: a solid white-hot line on its falloff
		table.insert(shades, beam(a, b, TEX.Glow, ColorSequence.new(SOOT), { Width0 = 1.4, Width1 = 1.4, LightEmission = 0, ZOffset = -0.4, Name = "CrownShade" }))
		table.insert(cores, beam(a, b, TEX.Glow, ColorSequence.new(HOT), { Width0 = 0.5, Width1 = 0.5, LightEmission = 0.8, Name = "CrownBand" }))
		-- the tine: wide at its foot, tapering to a point
		-- round 6 (agy 4-5/10, 'sharp rigid spikes'): a soft flame of glow, not a tapered hard band ending in a point
		local w = if tall then 0.6 else 0.48
		table.insert(shades, beam(a, tips[i], TEX.Glow, ColorSequence.new(SOOT), { Width0 = 1.8, Width1 = 0.9, LightEmission = 0, ZOffset = -0.4, Name = "CrownShade" }))
		table.insert(glows, beam(a, tips[i], TEX.Glow, ColorSequence.new(HOT), { Width0 = 1.4, Width1 = 0.5, LightEmission = 1, ZOffset = -0.1, Name = "CrownHalo" }))
		table.insert(cores, beam(a, tips[i], TEX.Glow, ColorSequence.new(HOT), { Width0 = w, Width1 = 0.2, LightEmission = 0.8, Name = "CrownTine" }))
		-- arcs as soft bowed streaks (the zigzag bolt sheet read as ink, agy row 3)
		arcs[i] = beam(tips[i], tips[(i + 1) % N + 1], TEX.Streak, ColorSequence.new(HOT, IRON), { Width0 = 0.45, Width1 = 0.45,
			LightEmission = 1, CurveSize0 = 0.6, CurveSize1 = -0.6, Name = "CrownArc" })
	end
	-- one soft bloom over the whole crown, so 40 studs shows a lit head (agy: 'does not read at all' at 40)
	local bloomAt = point("CrownBloomAt")
	emitter(bloomAt, { Name = "CrownBloom", Texture = TEX.Glow, Color = ColorSequence.new(HOT), LightEmission = 1,
		Size = NumberSequence.new(4.5), LockedToPart = true, Transparency = seq({ { 0, 1 }, { 0.3, 0.72 }, { 0.7, 0.72 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.2, 1.6), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8), Rate = 3 })
	local crownLight = Instance.new("PointLight")
	crownLight.Name, crownLight.Color, crownLight.Range, crownLight.Shadows = "CrownLight", HOT, 5, false
	local lightAt = point("CrownLightAt")
	crownLight.Parent = lightAt
	local function place()
		local y = headTop(character, head) + 0.25
		for i = 1, N do
			local t = (i - 1) * 2 * math.pi / N
			local out = Vector3.new(math.cos(t) * R, y, math.sin(t) * R)
			base[i].Position = out
			rest[i] = out * Vector3.new(1.12, 1, 1.12) + Vector3.yAxis * (if i % 2 == 1 then 1.3 else 0.75) -- leaning out a touch
			tips[i].Position = rest[i] + lag[i]
		end
		lightAt.Position = Vector3.new(0, y + 0.5, 0)
		bloomAt.Position = Vector3.new(0, y + 0.8, 0)
	end
	place()
	local worn = character.ChildAdded:Connect(function() task.defer(place) end)
	local unworn = character.ChildRemoved:Connect(place)
	-- rarest tier: present the whole time, clear at rest and full in combat, eased both ways, never a pop
	local combat, level = false, 0
	-- a live crown, not a fixed hat ornament (orchestrator, 20 Dec: swing 5/10): each tip trails its own motion, so the tines
	-- lean back as the head turns and the body swings; the glow wavers slowly and unevenly; on each swing one arc jumps
	-- to another tine and fades. Slow noise and one jump per 0.35 s keep it inside the photosensitivity rules.
	local prev: { Vector3 } = {}
	local jump: { number } = {}
	for i = 1, N do jump[i] = 0 end
	local lastTip: Vector3? = nil
	local lastJump, hits = -1, 0
	local live = RunService.RenderStepped:Connect(function(dt)
		dt = math.max(dt, 1 / 240)
		level = math.clamp(level + (if combat then dt else -dt) / 0.4, 0, 1)
		local k = smooth(level)
		local now = os.clock()
		local cf = head.CFrame
		for i = 1, N do
			local at = cf * rest[i]
			local want = if prev[i] then -(at - prev[i]) / dt * 0.03 else Vector3.zero
			if want.Magnitude > 0.5 then want = want.Unit * 0.5 end
			local scale = if i % 2 == 1 then 1 else 0.7
			lag[i] = lag[i]:Lerp(cf:VectorToObjectSpace(want) * scale, math.min(1, dt * 9))
			prev[i] = at
			tips[i].Position = rest[i] + lag[i]
		end
		local weapon = character:FindFirstChild("AsuraWeapon")
		if weapon and weapon:IsA("BasePart") then
			local speed = if lastTip then (weapon.Position - lastTip).Magnitude / dt else 0
			lastTip = weapon.Position
			if combat and speed > 30 and now - lastJump > 0.35 then
				lastJump = now
				hits += 1 -- a fixed walk round the crown: nothing random re-strikes (test_bloodline_looks)
				local i = (hits * 3) % N + 1
				arcs[i].Attachment1 = tips[(i + 1 + hits % 3) % N + 1]
				jump[i] = 1
			end
		end
		for j, b in cores do opacity(b, Comfort.flash((0.85 + 0.15 * k) * (0.9 + 0.1 * math.noise(j * 1.7, now * 1.1)))) end
		for j, b in glows do opacity(b, Comfort.flash((0.25 + 0.2 * k) * (0.8 + 0.3 * math.noise(j * 2.3, now * 0.9)))) end
		for _, b in shades do opacity(b, 0.4 + 0.15 * k) end
		for i, b in arcs do
			jump[i] = math.max(0, jump[i] - dt / 0.4)
			opacity(b, Comfort.flash(math.max(0.35 * k, 0.95 * jump[i] * k)))
		end
		crownLight.Brightness = Comfort.flash(0.8 + 0.5 * k)
	end)
	-- a white-hot filament on a soft soot falloff so the sweep reads on a bright sky (round 3's iron band read as a flat card)
	local trails = bladeTrails(character, {
		{ texture = TEX.Glow, color = ColorSequence.new(SOOT), light = 0, alpha = 0.4, width = 1.0, life = 0.4 },
		{ texture = TEX.Streak, color = ColorSequence.new(HOT, IRON), light = 1, alpha = 1, width = 0.55, head = 0.8, life = 0.4 },
	})
	local hum = bed("Bloodline_Stormcrowned_CrownHum", head, 0.3) -- looped like Ashpalm's smoulder (sfx, 20 Dec): a one-shot went quiet after combat began
	return {
		setCombat = function(on: boolean)
			combat = on
			trails.set(on)
		end,
		finisher = function(at: Vector3)
			local h = 72
			local root = holder(at, 3)
			local base, top = attach(root, at), attach(root, at)
			local column = beam(base, top, TEX.Band, ColorSequence.new(HOT), { Width0 = 4.5, Width1 = 2, Name = "Column" }) -- narrow: a telegraph behind it stays readable
			-- three bolts rising off the ground through the column, each a fixed zigzag (drawn once, never re-cut)
			local rnd = Random.new(math.floor(at.X * 13 + at.Z))
			local bolts: { { Beam } } = {}
			for k = 1, 3 do
				local pts = { at + Vector3.new(rnd:NextNumber(-3, 3), 0, rnd:NextNumber(-3, 3)) }
				for j = 1, 6 do
					table.insert(pts, at + UP * (h * j / 6) + Vector3.new(rnd:NextNumber(-4, 4), 0, rnd:NextNumber(-4, 4)) * (1 - j / 8))
				end
				local segs = {}
				for j = 1, #pts - 1 do
					segs[j] = beam(attach(root, pts[j]), attach(root, pts[j + 1]), TEX.Bolt[k], ColorSequence.new(HOT, IRON),
						{ Width0 = 1.8 - j * 0.2, Width1 = 1.6 - j * 0.2, Segments = 1 })
				end
				bolts[k] = segs
			end
			local glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness, glow.Shadows = HOT, 40, 0, false
			glow.Parent = base
			-- ranked duels (orchestrator, 20 Dec): an opponent behind the column stays visible. Round 3's smoke whited out a
			-- quarter of the screen at 15 studs; each puff is now at most 30% opaque and gone inside a second
			emitter(root, { Texture = TEX.Smoke, Color = ColorSequence.new(IRON, ASH), LightInfluence = 0.5,
				Size = seq({ { 0, 2 }, { 1, 6 } }), Transparency = seq({ { 0, 0.7 }, { 0.5, 0.85 }, { 1, 1 } }), Lifetime = NumberRange.new(0.5, 0.9),
				Speed = NumberRange.new(30, 45), SpreadAngle = Vector2.new(5, 180), Drag = 4, Rotation = NumberRange.new(0, 360),
				Shape = Enum.ParticleEmitterShape.Disc, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward }):Emit(24)
			emitter(root, { Texture = TEX.Spark, Color = ColorSequence.new(HOT, IRON), LightEmission = 1, Size = seq({ { 0, 0.6 }, { 1, 0.1 } }),
				Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(25, 50), SpreadAngle = Vector2.new(70, 70),
				Orientation = Enum.ParticleOrientation.VelocityParallel }):Emit(24)
			sound("Bloodline_Stormcrowned_Crack", at)
			sound("Bloodline_Stormcrowned_Roll", at + UP * 30, 0.8)
			animate(2.4, function(age)
				local rise = smooth(age / 0.22)
				top.WorldPosition = at + UP * h * rise
				-- the lowest few studs fade in, so the column never ends on a flat cut at the floor (round 3, 40 studs)
				local o = Comfort.flash(0.35 * (if age < 0.3 then 1 else math.max(0, 1 - (age - 0.3) / 0.7)))
				column.Transparency = seq({ { 0, 1 }, { 0.06, 1 - o }, { 1, 1 - o } })
				for _, segs in bolts do
					for j, s in segs do
						local on = age >= (j - 1) * 0.035
						opacity(s, if on then Comfort.flash(0.9 * math.max(0, 1 - math.max(age - 0.25, 0) / 0.45)) else 0)
					end
				end
				glow.Brightness = Comfort.flash(2 * smooth(1 - age / 0.9))
			end)
		end,
		cast = function(_at: Vector3) end,
		destroy = function()
			if Audio and hum then Audio.stop(hum) end
			live:Disconnect()
			trails.destroy()
			worn:Disconnect()
			unworn:Disconnect()
			for i = 1, N do base[i]:Destroy() tips[i]:Destroy() end
			lightAt:Destroy()
			bloomAt:Destroy()
		end,
	}
end

-- Ashpalm (Common): ash-grey palms lit by their own embers, ember grain in the trail, ember drift on cast.
-- Sounds: Bloodline_Ashpalm_Crackle (cast), Bloodline_Ashpalm_Smoulder (idle, very low).
local function ashpalm(character: Model): Handle
	local hands: { BasePart } = {}
	local before: { [BasePart]: Color3 } = {}
	local idle: { Instance } = {}
	for _, name in { "LeftHand", "RightHand" } do
		local hand = character:FindFirstChild(name) :: BasePart?
		if hand then
			table.insert(hands, hand)
			before[hand] = hand.Color
			hand.Color = CHARCOAL
			local grip = hand:FindFirstChild(name == "LeftHand" and "LeftGripAttachment" or "RightGripAttachment") or hand
			-- a steady plume of crisp sparks rising about 4 studs off each palm (round 3 at rest read only at 15 studs): many and
			-- small, so 15 studs reads and 40 shows a rising thread, never a blob
			table.insert(idle, emitter(grip, { Name = "AshpalmEmbers", Texture = TEX.Spark, Color = ColorSequence.new(EMBER, EMBER_DIM),
				LightEmission = 1, Brightness = Comfort.flash(3), Size = seq({ { 0, 0.45 }, { 1, 0.08 } }),
				Transparency = seq({ { 0, 0.05 }, { 0.7, 0.4 }, { 1, 1 } }), Lifetime = NumberRange.new(1.1, 1.5),
				Speed = NumberRange.new(2, 3), SpreadAngle = Vector2.new(18, 18), Acceleration = Vector3.new(0, 0.8, 0),
				Rotation = NumberRange.new(0, 360), Rate = 36 }))
			-- grey ash lifting with them: the 'ash' half of the name, and a soft column that holds the rise at 40 studs
			table.insert(idle, emitter(grip, { Name = "AshpalmWisp", Texture = TEX.Smoke, Color = ColorSequence.new(SOOT, ASH),
				LightInfluence = 0.3, Size = seq({ { 0, 0.6 }, { 1, 2 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.55 }, { 1, 1 } }),
				Lifetime = NumberRange.new(1.4, 2.0), Speed = NumberRange.new(1.2, 1.8), SpreadAngle = Vector2.new(10, 10),
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20), Rate = 4 }))
			-- the palm's own soft glow: a warm sprite on the hand, and a short light that warms the forearm, not the floor
			table.insert(idle, emitter(grip, { Name = "AshpalmHalo", Texture = TEX.Glow, Color = ColorSequence.new(EMBER),
				LightEmission = 1, Brightness = Comfort.flash(1.5), Size = NumberSequence.new(2.2), LockedToPart = true,
				Transparency = seq({ { 0, 1 }, { 0.3, 0.5 }, { 1, 1 } }), Lifetime = NumberRange.new(0.8, 1.1), Speed = NumberRange.new(0),
				Rotation = NumberRange.new(0, 360), Rate = 6 }))
			local glow = Instance.new("PointLight")
			glow.Name, glow.Color, glow.Range, glow.Shadows = "AshpalmGlow", EMBER, 3, false
			glow.Brightness = Comfort.flash(0.7) -- under the halo, so the charcoal palm still shows (agy: bloom washed it out)
			glow.Parent = grip
			table.insert(idle, glow)
		end
	end
	local smoulder = if hands[1] then bed("Bloodline_Ashpalm_Smoulder", hands[#hands], 0.25) else nil
	local trails = bladeTrails(character, {
		-- round 4 was too faint to see (agy: swing 4/10): a soot falloff under a tapering ember streak reads on a bright sky
		-- without the round-3 card, whose 0.9 full-width head was the fault
		-- round 6 (agy 3/10 day, 'washes out on sand'): a wider, darker soot backing and a broad bright ember core, held longer
		{ texture = TEX.Glow, color = ColorSequence.new(SOOT), light = 0, alpha = 0.5, width = 1.2, head = 0.7, life = 0.45 },
		{ texture = TEX.Streak, color = ColorSequence.new(EMBER, EMBER_DIM), light = 1, alpha = 1, width = 0.6, head = 0.9, life = 0.45 },
	}, { Name = "AshpalmGrain", Texture = TEX.Spark, Color = ColorSequence.new(EMBER, EMBER_DIM), LightEmission = 1,
		Brightness = Comfort.flash(3), Size = seq({ { 0, 0.4 }, { 1, 0.06 } }), Transparency = seq({ { 0, 0.05 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.35, 0.5), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 2, 0), Rate = 90 })
	return {
		setCombat = function(on: boolean) trails.set(on) end,
		finisher = function(_at: Vector3) end,
		cast = function(toward: Vector3)
			for _, hand in hands do
				local dir = (toward - hand.Position)
				dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.zAxis
				local root = holder(hand.Position, 3)
				root.CFrame = CFrame.lookAt(hand.Position, hand.Position + dir) * CFrame.Angles(-math.pi / 2, 0, 0)
				emitter(root, { Texture = TEX.Glow, Color = ColorSequence.new(EMBER, EMBER_DIM), LightEmission = 1,
					Brightness = Comfort.flash(2), Size = seq({ { 0, 0.26 }, { 1, 0.05 } }), Transparency = seq({ { 0, 0.05 }, { 1, 1 } }),
					Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(4, 10), SpreadAngle = Vector2.new(22, 22), Drag = 2,
					Acceleration = Vector3.new(0, 3, 0), RotSpeed = NumberRange.new(-90, 90) }):Emit(60)
				emitter(root, { Texture = TEX.Smoke, Color = ColorSequence.new(ASH), LightInfluence = 0.6, Size = seq({ { 0, 0.8 }, { 1, 3 } }),
					Transparency = seq({ { 0, 0.6 }, { 1, 1 } }), Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(2, 5),
					SpreadAngle = Vector2.new(30, 30), Drag = 1.5, Acceleration = Vector3.new(0, 1.5, 0) }):Emit(8)
			end
			if hands[1] then sound("Bloodline_Ashpalm_Crackle", hands[1].Position) end
		end,
		destroy = function()
			trails.destroy()
			if Audio and smoulder then Audio.stop(smoulder) end
			for hand, c in before do hand.Color = c end
			for _, e in idle do e:Destroy() end
		end,
	}
end

function Looks.apply(character: Model, look: string): Handle?
	if look == "Stormcrowned" then return stormcrowned(character) end
	if look == "Ashpalm" then return ashpalm(character) end
	return nil
end

return Looks
