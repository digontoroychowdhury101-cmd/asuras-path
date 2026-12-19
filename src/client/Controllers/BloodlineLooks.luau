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
local EMBER = Color3.fromRGB(255, 190, 92) -- amber-gold, held well off red
local EMBER_DIM = Color3.fromRGB(140, 120, 108)
local UP = Vector3.yAxis

local Looks = {}

local function sound(key: string, at: Vector3, volume: number?)
	if Audio then Audio.at(key, at, volume) end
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
	b.Parent = a0.Parent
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

-- The weapon layer: a second textured stroke laid over each trail beam WeaponTrails draws, following its width as it fades.
-- shortcut: every new arc in AsuraStrikeArcs is dressed, not only this fighter's; wire per fighter when the look ships.
type Stroke = { texture: string, color: ColorSequence, scale: number, alpha: number, speed: number }
local function dressTrails(strokes: { Stroke }, grain: { [string]: any }?): RBXScriptConnection
	local folder = Workspace:WaitForChild("AsuraStrikeArcs")
	return folder.DescendantAdded:Connect(function(d)
		if not d:IsA("Beam") or d.Name == "BloodlineStroke" then return end
		local parent = d :: Beam
		task.defer(function()
			if not parent.Parent or not parent.Attachment0 or not parent.Attachment1 then return end
			local layers: { { b: Beam, s: Stroke } } = {}
			for _, st in strokes do
				local b = beam(parent.Attachment0 :: Attachment, parent.Attachment1 :: Attachment, st.texture, st.color,
					{ Name = "BloodlineStroke", TextureMode = Enum.TextureMode.Stretch, TextureSpeed = st.speed })
				b.Parent = parent.Parent
				table.insert(layers, { b = b, s = st })
			end
			-- grain shed off the leading edge while the arc lives
			local shed = if grain then emitter(parent.Attachment1 :: Attachment, grain) else nil
			local c: RBXScriptConnection
			c = RunService.RenderStepped:Connect(function()
				if not parent.Parent then
					c:Disconnect()
					for _, l in layers do l.b:Destroy() end
					if shed then shed.Enabled = false Debris:AddItem(shed, 2) end
					return
				end
				local live = 1 - parent.Transparency.Keypoints[1].Value
				for _, l in layers do
					l.b.Width0, l.b.Width1 = parent.Width0 * l.s.scale, parent.Width1 * l.s.scale
					opacity(l.b, l.s.alpha * live)
				end
				if shed then shed.Rate = 90 * live end
			end)
		end)
	end)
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

-- Stormcrowned (Legendary): a faint arc crown in combat only, lightning filaments in the trail, and the finisher a rising
-- thunder column at the Skarn Thunder bar. Sounds: Bloodline_Stormcrowned_CrownHum (crown, low), _Crack and _Roll (finisher).
local function stormcrowned(character: Model): Handle
	local head = character:WaitForChild("Head") :: BasePart
	-- a 3.5-stud ring of five arcs, 0.5 studs clear of the head's own top (hat, hair, horns: whatever is worn)
	local ends: { { Attachment } } = {}
	local arcs: { Beam } = {}
	for i = 1, 5 do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name, b.Name = "CrownPoint", "CrownPoint"
		a.Parent, b.Parent = head, head
		ends[i] = { a, b }
		arcs[i] = beam(a, b, TEX.Bolt[1 + i % 3], ColorSequence.new(HOT, IRON),
			{ Width0 = 0.32, Width1 = 0.24, CurveSize0 = 0.5, CurveSize1 = -0.5, TextureSpeed = 0.35 + 0.1 * i, Name = "CrownArc" })
	end
	local function place()
		local y = headTop(character, head) + 0.5
		for i, pair in ends do
			local t0 = (i - 1) * 2 * math.pi / 5
			pair[1].Position = Vector3.new(math.cos(t0) * 1.75, y + 0.12 * (i % 2), math.sin(t0) * 1.75)
			pair[2].Position = Vector3.new(math.cos(t0 + 1.0) * 1.75, y + 0.12 * ((i + 1) % 2), math.sin(t0 + 1.0) * 1.75)
		end
	end
	place()
	local worn = character.ChildAdded:Connect(function() task.defer(place) end)
	local unworn = character.ChildRemoved:Connect(place)
	-- rarest tier: present the whole time, dim at rest and full in combat, eased both ways, never a pop
	local combat, level = false, 0
	local live = RunService.RenderStepped:Connect(function(dt)
		level = math.clamp(level + (if combat then dt else -dt) / 0.4, 0, 1)
		for _, b in arcs do opacity(b, Comfort.flash(0.4 + 0.45 * smooth(level))) end
	end)
	local trails = dressTrails({
		{ texture = TEX.Band, color = ColorSequence.new(IRON), scale = 1.2, alpha = 0.35, speed = 0 },
		{ texture = TEX.Bolt[2], color = ColorSequence.new(HOT, IRON), scale = 3, alpha = 0.95, speed = 2.5 },
	})
	return {
		setCombat = function(on: boolean)
			if on and not combat then sound("Bloodline_Stormcrowned_CrownHum", head.Position, 0.3) end
			combat = on
		end,
		finisher = function(at: Vector3)
			local h = 72
			local root = holder(at, 3)
			local base, top = attach(root, at), attach(root, at)
			local column = beam(base, top, TEX.Band, ColorSequence.new(HOT), { Width0 = 9, Width1 = 3, Name = "Column" })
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
			emitter(root, { Texture = TEX.Smoke, Color = ColorSequence.new(IRON, ASH), LightInfluence = 0.5,
				Size = seq({ { 0, 3 }, { 1, 9 } }), Transparency = seq({ { 0, 0.5 }, { 1, 1 } }), Lifetime = NumberRange.new(0.8, 1.3),
				Speed = NumberRange.new(30, 45), SpreadAngle = Vector2.new(5, 180), Drag = 4, Rotation = NumberRange.new(0, 360),
				Shape = Enum.ParticleEmitterShape.Disc, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward }):Emit(40)
			emitter(root, { Texture = TEX.Spark, Color = ColorSequence.new(HOT, IRON), LightEmission = 1, Size = seq({ { 0, 0.6 }, { 1, 0.1 } }),
				Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(25, 50), SpreadAngle = Vector2.new(70, 70),
				Orientation = Enum.ParticleOrientation.VelocityParallel }):Emit(24)
			sound("Bloodline_Stormcrowned_Crack", at)
			sound("Bloodline_Stormcrowned_Roll", at + UP * 30, 0.8)
			animate(2.4, function(age)
				local rise = smooth(age / 0.22)
				top.WorldPosition = at + UP * h * rise
				opacity(column, Comfort.flash(0.45 * (if age < 0.3 then 1 else math.max(0, 1 - (age - 0.3) / 0.7))))
				for _, segs in bolts do
					for j, s in segs do
						local on = age >= (j - 1) * 0.035
						opacity(s, if on then Comfort.flash(0.9 * math.max(0, 1 - math.max(age - 0.25, 0) / 0.45)) else 0)
					end
				end
				glow.Brightness = Comfort.flash(3 * smooth(1 - age / 1.2))
			end)
		end,
		cast = function(_at: Vector3) end,
		destroy = function()
			live:Disconnect()
			trails:Disconnect()
			worn:Disconnect()
			unworn:Disconnect()
			for _, pair in ends do pair[1]:Destroy() pair[2]:Destroy() end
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
			hand.Color = ASH
			local grip = hand:FindFirstChild(name == "LeftHand" and "LeftGripAttachment" or "RightGripAttachment") or hand
			table.insert(idle, emitter(grip, { Name = "AshpalmEmbers", Texture = TEX.Glow, Color = ColorSequence.new(EMBER, EMBER_DIM),
				LightEmission = 1, Brightness = Comfort.flash(2), Size = seq({ { 0, 0.3 }, { 1, 0.06 } }),
				Transparency = seq({ { 0, 0.1 }, { 1, 1 } }), Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(0.4, 1.4),
				SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(0, 2.2, 0), Rate = 7 }))
			-- the palm's own low ember glow, so ash grey still reads on a dark night
			local glow = Instance.new("PointLight")
			glow.Name, glow.Color, glow.Range, glow.Shadows = "AshpalmGlow", EMBER, 5, false
			glow.Brightness = Comfort.flash(1.2)
			glow.Parent = grip
			table.insert(idle, glow)
		end
	end
	local trails = dressTrails({
		{ texture = TEX.Streak, color = ColorSequence.new(EMBER, EMBER_DIM), scale = 2.2, alpha = 0.85, speed = 3 },
	}, { Name = "AshpalmGrain", Texture = TEX.Glow, Color = ColorSequence.new(EMBER, EMBER_DIM), LightEmission = 1,
		Brightness = Comfort.flash(2), Size = seq({ { 0, 0.35 }, { 1, 0.05 } }), Transparency = seq({ { 0, 0.05 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 2, 0) })
	return {
		setCombat = function(_on: boolean) end,
		finisher = function(_at: Vector3) end,
		cast = function(toward: Vector3)
			for _, hand in hands do
				local dir = (toward - hand.Position)
				dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.zAxis
				local root = holder(hand.Position, 3)
				root.CFrame = CFrame.lookAt(hand.Position, hand.Position + dir) * CFrame.Angles(-math.pi / 2, 0, 0)
				emitter(root, { Texture = TEX.Glow, Color = ColorSequence.new(EMBER, EMBER_DIM), LightEmission = 1,
					Brightness = Comfort.flash(2), Size = seq({ { 0, 0.45 }, { 1, 0.08 } }), Transparency = seq({ { 0, 0.05 }, { 1, 1 } }),
					Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(4, 10), SpreadAngle = Vector2.new(22, 22), Drag = 2,
					Acceleration = Vector3.new(0, 3, 0), RotSpeed = NumberRange.new(-90, 90) }):Emit(60)
				emitter(root, { Texture = TEX.Smoke, Color = ColorSequence.new(ASH), LightInfluence = 0.6, Size = seq({ { 0, 0.8 }, { 1, 3 } }),
					Transparency = seq({ { 0, 0.6 }, { 1, 1 } }), Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(2, 5),
					SpreadAngle = Vector2.new(30, 30), Drag = 1.5, Acceleration = Vector3.new(0, 1.5, 0) }):Emit(8)
			end
			if hands[1] then sound("Bloodline_Ashpalm_Crackle", hands[1].Position) end
		end,
		destroy = function()
			trails:Disconnect()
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
