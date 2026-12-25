--!strict
-- The Twins' oath (cue BossEnrage). The fallen brother's own light leaves his body, runs low over the floor into the one who
-- still stands, and stays on his weapon until the fight ends: Marshal Voss gives lightning, the Bulwark gives embers.
-- Looks and sound only; the server decides who swears and when. TwinsPresentation starts it and clears it.
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference)
local Kit = require(script.Parent.SkillKit)
local Fx = require(script.Parent.SpellFx)
local Audio = require(script.Parent.SpatialAudio)
local RunService = game:GetService("RunService")
local Oath = {}

local rgb, range, seq, TEX = Color3.fromRGB, NumberRange.new, Fx.seq, Fx.TEX
local UP = Vector3.yAxis
local ALONG = Enum.ParticleOrientation.VelocityParallel

type Light = { Mid: Color3, Edge: Color3, Core: Color3, Strand: { string }, Fall: number, Rise: string, Hit: string }
local LIGHTS: { [string]: Light } = {
	-- The colours of the giver's own blows (BossImpacts), so the player knows whose power this is.
	GeneralZhao = { Mid = rgb(208, 170, 70), Edge = rgb(255, 224, 130), Core = rgb(255, 250, 228), Strand = TEX.Bolt, Fall = -6, Rise = "ThunderclapPalmCast", Hit = "ThunderclapPalmImpact" },
	IronBull = { Mid = rgb(214, 88, 36), Edge = rgb(255, 150, 70), Core = rgb(255, 226, 180), Strand = { TEX.Streak }, Fall = 5, Rise = "EmberCataclysmCast", Hit = "EmberCataclysmImpact" },
}
-- The survivor's clip takes the light in here: Voss drops into his oath guard, the Bulwark beats maul on shield.
Oath.Hit = table.freeze({ GeneralZhao = 1.66, IronBull = 1.72 }) :: { [string]: number }

-- The strands, uneven on purpose. At: when it leaves. Time: how long its head takes. Out, In: how far aside it swings near the
-- giver and near the taker (share of the distance). Lift, Low: heights above the floor there. Wide: studs behind its head.
local STRANDS = {
	{ At = 0.28, Time = 1.02, Out = 0.16, In = -0.24, Lift = 0.6, Low = 0.2, Wide = 3.4 },
	{ At = 0.38, Time = 1.0, Out = -0.42, In = 0.16, Lift = 9, Low = 5, Wide = 1.8 },
	{ At = 0.52, Time = 0.94, Out = 0.5, In = 0.4, Lift = 4, Low = -1.5, Wide = 1.4 },
	{ At = 0.66, Time = 0.84, Out = -0.2, In = -0.5, Lift = -1, Low = 1, Wide = 2.6 },
	{ At = 0.84, Time = 0.74, Out = 0.1, In = 0.1, Lift = 14, Low = 9, Wide = 1.1 },
}
local LAG = 0.36 -- seconds the end of a strand trails its head

local function look(entity: any): string return tostring(entity.Model:GetAttribute("AsuraLookKey")) end

local function chest(entity: any): BasePart
	local torso = entity.Model:FindFirstChild("UpperTorso")
	return if torso and torso:IsA("BasePart") then torso else entity.Root
end

-- The end of the weapon: of the pieces that make it, the one furthest from the hand that holds it.
local function weapon(entity: any): BasePart
	local hand = entity.Model:FindFirstChild("RightHand")
	local best: BasePart = if hand and hand:IsA("BasePart") then hand else entity.Root
	local grip, far = best.Position, 0
	for _, p in entity.Model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and (string.find(p.Name, "Weapon") or string.find(p.Name, "Blade") or string.find(p.Name, "Maul")) then
			local away = (p.Position - grip).Magnitude
			if away > far then best, far = p, away end
		end
	end
	return best
end

local function curve(p: { Vector3 }, u: number): (Vector3, Vector3) -- a cubic's point and slope
	local v = 1 - u
	return p[1] * (v * v * v) + p[2] * (3 * v * v * u) + p[3] * (3 * v * u * u) + p[4] * (u * u * u),
		(p[2] - p[1]) * (3 * v * v) + (p[3] - p[2]) * (6 * v * u) + (p[4] - p[3]) * (3 * u * u)
end

-- A Beam is a cubic too, so the stretch of `p` from u0 to u1 is laid exactly.
local function lay(s: Fx.Strip, p: { Vector3 }, u0: number, u1: number)
	local a, ta = curve(p, u0)
	local b, tb = curve(p, u1)
	local quarter = CFrame.Angles(0, math.rad(90), 0) -- a Beam leaves along its attachment's X axis
	s.A.WorldCFrame, s.B.WorldCFrame = CFrame.lookAt(a, a + ta) * quarter, CFrame.lookAt(b, b + tb) * quarter
	s.Beam.CurveSize0, s.Beam.CurveSize1 = ta.Magnitude * (u1 - u0) / 3, tb.Magnitude * (u1 - u0) / 3
end

-- Sparks for lightning, floating embers for iron.
local function motes(host: Instance, light: Light, n: number, speed: number, spread: number, props: { [string]: any }?): ParticleEmitter
	-- no two of a size, a speed or a life: alike, they stood round him as a wreath of little sticks (film 193)
	local e: { [string]: any } = { Texture = TEX.Spark, Color = ColorSequence.new(light.Core, light.Mid), Size = seq({ { 0, 0.5, 0.42 }, { 0.4, 0.4, 0.34 }, { 1, 0 } }), Orientation = ALONG, Rotation = range(0),
		Transparency = Fx.HOT, Lifetime = range(0.15, 1), Speed = range(speed * 0.08, speed), Drag = 2.5, SpreadAngle = Vector2.new(spread, spread), Acceleration = UP * light.Fall }
	if props then for k, v in props do e[k] = v end end
	return Fx.burst(host, n, e)
end

local function smoke(host: Instance, tone: Color3, n: number, size: number, speed: number, props: { [string]: any }?): ParticleEmitter
	local e: { [string]: any } = { Texture = TEX.Smoke, Color = ColorSequence.new(tone), LightEmission = 0.05, LightInfluence = 0.8, Size = seq({ { 0, size * 0.35 }, { 1, size } }),
		Transparency = Fx.SOFT, Lifetime = range(0.8, 1.6), Speed = range(speed * 0.4, speed), Drag = 2.2, SpreadAngle = Vector2.new(26, 14), RotSpeed = range(-40, 40) }
	if props then for k, v in props do e[k] = v end end
	return Fx.burst(host, n, e)
end

local function strand(cast: any, light: Light, n: number, from: () -> Vector3, to: () -> Vector3, floor: number)
	local s = STRANDS[n]
	local host = Fx.holder(cast, "OathLight", from())
	local core = Fx.strip(host, "OathCore", light.Strand[(n - 1) % #light.Strand + 1], ColorSequence.new(light.Edge, light.Core), { ZOffset = 0.3, Segments = 16 })
	local haze = Fx.strip(host, "OathHaze", TEX.Band, ColorSequence.new(light.Mid), { Segments = 16 })
	local shed = motes(host, light, 0, 9, 70, { EmissionDirection = Enum.NormalId.Back, Rate = Fx.count(34) })
	local trail = smoke(host, rgb(34, 28, 26), 0, 2.6, 2, { Rate = Fx.count(9) })
	if n == 1 then
		Fx.glow(cast, host, light.Edge, 26, 1.6, 0.6, 0.5)
		local s1 = Audio.play(light.Rise, host, 0.7, false, 0.85) -- rides the light across, from him to his brother
		if s1 then Kit.add(cast.Trove, s1) end
	end
	local whole = s.Time + LAG
	Fx.drive(cast, whole, function(k)
		local t = k * whole
		local head, tail = math.min(1, t / s.Time) ^ 1.7, math.max(0, (t - LAG) / s.Time) ^ 1.7
		local a, b = from(), to()
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local ahead = Fx.flatUnit(flat, Vector3.zAxis)
		local side, swing = ahead:Cross(UP), math.max(flat.Magnitude, 10)
		local ground = Vector3.new(a.X, floor, a.Z)
		local wander = side * math.sin(t * 5 + n * 2) * 1.6 + UP * math.sin(t * 7 + n) * 0.8 -- never the same line twice
		local path = { a, ground + ahead * flat.Magnitude * 0.25 + side * swing * s.Out + UP * s.Lift + wander, ground + ahead * flat.Magnitude * 0.75 + side * swing * s.In + UP * s.Low - wander, b }
		local at, along = curve(path, head)
		host.CFrame = CFrame.lookAt(at, at + along)
		lay(core, path, tail, head); lay(haze, path, tail, head)
		local shown = math.min(1, t / Comfort.MinRamp) * math.min(1, (1 - k) * 5)
		core.Beam.Width0, core.Beam.Width1 = s.Wide * 1.2, s.Wide * 0.6 -- both ends thin to nothing, or the picture's square edge shows
		haze.Beam.Width0, haze.Beam.Width1 = s.Wide * 1.5, s.Wide * 0.8
		Fx.show(core, shown, 1, 1); Fx.show(haze, shown * 0.4, 1, 1)
		if head >= 1 then shed.Enabled, trail.Enabled = false, false end
	end)
end

-- His own light wakes in the fallen body and lifts off it; when it has gone, he smokes.
local function leave(cast: any, light: Light, from: () -> Vector3)
	local body = Fx.holder(cast, "OathBody", from(), nil, Vector3.new(3.4, 2.4, 3.4))
	Fx.drive(cast, 1.5, function() body.CFrame = CFrame.new(from()) end)
	local rising = motes(body, light, 6, 7, 40, { EmissionDirection = Enum.NormalId.Top, Rate = Fx.count(46), Acceleration = UP * 4 })
	Fx.glow(cast, body, light.Mid, 18, 1.8, 0.4, 0.8)
	Kit.after(cast.Trove, 0.95, function()
		rising.Enabled = false
		smoke(body, rgb(22, 20, 20), 9, 5, 3, { EmissionDirection = Enum.NormalId.Top })
	end)
end

-- It climbs him limb by limb, unevenly, and stays in him: nothing is thrown out. Each line runs over the limbs named, on the side of him the
-- player sees. At: seconds after he takes it. Wide: studs, on a body of the Bulwark's size.
type Climb = { At: number, Wide: number, Path: { string } }
local CLIMBS: { Climb } = {
	{ At = -0.42, Wide = 6, Path = { "LeftFoot", "LeftUpperLeg", "LowerTorso", "LeftUpperArm" } },
	{ At = -0.3, Wide = 3.8, Path = { "RightFoot", "RightUpperLeg", "LowerTorso", "RightUpperArm" } },
	{ At = -0.12, Wide = 6.5, Path = { "LeftLowerLeg", "LowerTorso", "UpperTorso", "Head" } }, -- on him in full as he swears
	{ At = -0.04, Wide = 4.4, Path = { "RightLowerLeg", "RightUpperLeg", "RightUpperArm", "RightHand" } },
	{ At = 0.12, Wide = 5, Path = { "UpperTorso", "RightUpperArm", "RightLowerArm", "RightHand" } },
	{ At = 0.36, Wide = 3.2, Path = { "LeftUpperLeg", "LeftUpperArm", "LeftLowerArm", "LeftHand" } },
	{ At = 0.52, Wide = 5, Path = { "RightUpperLeg", "UpperTorso", "LeftUpperArm", "Head" } },
	{ At = 0.95, Wide = 3.6, Path = { "LeftFoot", "LowerTorso", "UpperTorso", "RightUpperArm" } },
	{ At = 1.5, Wide = 4.2, Path = { "LeftUpperLeg", "LowerTorso", "RightUpperArm", "Head" } },
}
local function climb(trove: Kit.Trove, host: Instance, light: Light, model: Model, row: Climb, seconds: number, strength: number)
	local parts: { BasePart } = {}
	for i, name in row.Path do
		local p = model:FindFirstChild(name)
		if not p or not p:IsA("BasePart") then return end
		parts[i] = p
	end
	local s = Fx.strip(host, "OathClimb", light.Strand[math.random(#light.Strand)], ColorSequence.new(light.Edge, light.Core), { ZOffset = 1.2, Segments = 14 })
	local haze = Fx.strip(host, "OathClimbHaze", TEX.Band, ColorSequence.new(light.Mid), { ZOffset = 1, Segments = 14 })
	local pieces: { Instance } = { s.Beam, s.A, s.B, haze.Beam, haze.A, haze.B }
	for _, piece in pieces do Kit.add(trove, piece) end
	local wide, turn = row.Wide * math.clamp(model:GetScale(), 0.5, 3) / 1.7, math.random() * 6
	Fx.drive({ Trove = trove }, seconds, function(k)
		if parts[1].Parent then
			local camera = workspace.CurrentCamera
			local path = {}
			for i, p in parts do
				local out = if camera then Fx.flatUnit(camera.CFrame.Position - p.Position, Vector3.zAxis) else Vector3.zAxis
				local half = math.max(p.Size.X, p.Size.Z) * 0.5
				local swing = if i == 2 or i == 3 then 2.2 else 0.6 -- its middle arcs off him, its ends hold on
				path[i] = p.Position + out * (half + 0.4) + out:Cross(UP) * math.sin(turn + i * 2.1 + k * 4) * half * swing
			end
			local tail, head = math.max(0, k * 1.5 - 0.5), math.min(1, k * 3)
			lay(s, path, tail, head); lay(haze, path, tail, head)
			s.Beam.Width0, s.Beam.Width1 = wide, wide * 0.55
			haze.Beam.Width0, haze.Beam.Width1 = wide * 0.8, wide * 0.5
			local shown = strength * math.min(1, k * seconds / Comfort.MinRamp) * (1 - k) ^ 0.7
			Fx.show(s, shown, 1, 0.8); Fx.show(haze, shown * 0.45, 1, 1)
		end
		if k >= 1 then for _, piece in pieces do Kit.release(trove, piece); piece:Destroy() end end
	end)
end

-- He stamps as he swears, and the stone splits under him.
local function take(cast: any, light: Light, body: BasePart, forward: Vector3, floor: number)
	local at = Vector3.new(body.Position.X, floor, body.Position.Z)
	local host = Fx.holder(cast, "OathTaken", at, forward)
	-- He stamps as it goes in, and the stone splits under him.
	Fx.mark(host, TEX.Crack, rgb(26, 20, 16), seq({ { 0, 6 }, { 0.04, 12 }, { 1, 12 } }), 2.8, seq({ { 0, 0.3 }, { 0.7, 0.4 }, { 1, 1 } }))
	Fx.mark(host, TEX.CrackGlow, light.Mid, seq({ { 0, 6 }, { 0.1, 11.5 }, { 1, 11.5 } }), 1.3, seq({ { 0, 1 }, { 0.27, 0.15 }, { 1, 1 } }), 1)
	for _, way in { { 25, 5 }, { -70, 6 }, { 165, 3 } } do
		smoke(Fx.holder(cast, "OathDust", at + UP * 0.7, Fx.turn(forward, way[1])), rgb(112, 98, 84), way[2], 8, 30, { LightInfluence = 0.5 })
	end
end

-- scene: his oath was the whole scene (BossHandoff.sworn), and what he carries shows from every side.
local function stir(trove: Kit.Trove, light: Light, tip: BasePart, model: Model, scene: boolean) -- one line over him, then a rest of its own length
	if not tip.Parent then return end
	local bolt = scene and #light.Strand > 1 -- the Bulwark hides his maul from whoever fights him, so his body has to show it
	climb(trove, tip, light, model, CLIMBS[math.random(#CLIMBS)], 0.7 + math.random() * 0.5, if bolt then 0.9 else 0.65)
	Kit.after(trove, if bolt then 0.7 + math.random() * 1.3 else 1.4 + math.random() * 2.4, function() stir(trove, light, tip, model, scene) end)
end

-- One arc between two points of `host`, eased in and out, then a rest of its own length (rest: the least, and how much more). ends: where it holds on, and how far it bows.
local function arcs(trove: Kit.Trove, light: Light, host: BasePart, wide: number, thin: number, rest: { number }, ends: () -> (Vector3, Vector3, number))
	if not host.Parent then Kit.clean(trove); return end -- his body has left this client's world
	local s = Fx.strip(host, "OathArc", light.Strand[math.random(#light.Strand)], ColorSequence.new(light.Edge, light.Core), { ZOffset = 0.3 })
	local a, b, bow = ends()
	local up = CFrame.Angles(0, 0, math.rad(90)) -- a Beam leaves along its attachment's X axis
	s.A.CFrame, s.B.CFrame = CFrame.new(a) * up, CFrame.new(b) * up:Inverse()
	s.Beam.CurveSize0, s.Beam.CurveSize1, s.Beam.Segments = bow, bow, if bow > 0 then 12 else 1 -- one segment is a straight line, whatever its bow
	s.Beam.Width0, s.Beam.Width1 = wide, thin
	for _, piece in { s.Beam, s.A, s.B } :: { Instance } do Kit.add(trove, piece) end
	Fx.drive({ Trove = trove }, 0.8, function(k)
		Fx.show(s, math.sin(k * math.pi) * 0.9, 0.8, 0.8)
		if k >= 1 then for _, piece in { s.Beam, s.A, s.B } :: { Instance } do Kit.release(trove, piece); piece:Destroy() end end
	end)
	Kit.after(trove, rest[1] + math.random() * rest[2], function() arcs(trove, light, host, wide, thin, rest, ends) end)
end

-- What he carries from now on: it plays on the end of his weapon, and now and then runs over his body again.
local function carry(trove: Kit.Trove, light: Light, tip: BasePart, model: Model, scene: boolean)
	local bolt = #light.Strand > 1
	local glow = Kit.add(trove, Kit.light(tip, light.Edge, 14, 0))
	Kit.tween(trove, glow, 0.8, { Brightness = Comfort.flash(1.1) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	Kit.add(trove, motes(tip, light, 0, 4, 180, { Rate = Fx.count(if bolt then 12 else 24), Size = seq({ { 0, 0.9 }, { 1, 0.1 } }), Lifetime = range(0.5, 1.3), Acceleration = UP * (if bolt then -3 else 5) }))
	if not bolt then
		Kit.add(trove, smoke(tip, rgb(40, 32, 28), 0, 2.4, 1, { Rate = Fx.count(7), Acceleration = UP * 2 }))
		Kit.after(trove, 3, function() stir(trove, light, tip, model, scene) end)
		return
	end
	Kit.after(trove, 3, function() stir(trove, light, tip, model, scene) end)
	local reach = tip.Size * 0.75
	local function edge(): Vector3 return Vector3.new((math.random() * 2 - 1) * reach.X, (math.random() * 2 - 1) * reach.Y, (math.random() * 2 - 1) * reach.Z) end
	arcs(trove, light, tip, 1.8, 1.2, { 0.5, 1.1 }, function() return edge(), edge(), 0 end)
	if not scene then return end
	-- The storm stands in his horns, above him from every side, as Voss's embers do on the blade over his head.
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end
	local size = head.Size
	Kit.add(trove, motes(head, light, 0, 6, 180, { Rate = Fx.count(22), Size = seq({ { 0, 0.8, 0.4 }, { 1, 0.1 } }), Lifetime = range(0.35, 1.1), Acceleration = UP * -4 }))
	arcs(trove, light, head, 2.2, 1.43, { 0.22, 0.55 }, function() -- horn to horn, or down onto a shoulder
		local side = if math.random() < 0.5 then -1 else 1
		local from = Vector3.new(side * size.X * (0.65 + math.random() * 0.25), size.Y * (0.6 + math.random() * 0.45), -size.Z * 0.1)
		if math.random() < 0.6 then return from, Vector3.new(-side * size.X * 0.8, size.Y * (0.55 + math.random() * 0.4), 0), size.Y * (0.3 + math.random() * 0.6) end
		return from, Vector3.new(side * size.X * 1.3, -size.Y * 0.8, size.Z * 0.2), size.Y * 0.4
	end)
end

-- Voss lets go, until his own fall is animated: his death clip leaves him kneeling with his head up and the glaive in his fist. When he has
-- spoken he sinks where he kneels, by turning his joints alone, and the glaive, no longer held, tips over on its butt.
Oath.LetsGo = 2 -- seconds after his fall (his last word: Voice_Voss_Fall)
local BUTT = Vector3.new(-0.21, -0.03, 1.74) -- the haft's lower end from his right hand (tools/animation/general_zhao/rig.py)
local LENGTH = 11
local V3 = Vector3.new
-- Parents first. Way: where the part ends up pointing (his right, up, his back), whichever way his clip has bent it. From, Time: seconds.
local SINK = {
	{ Joint = "Waist", Part = "UpperTorso", Axis = UP, Way = V3(0, 1, -0.35), From = 0.1, Time = 1.3 },
	{ Joint = "Neck", Part = "Head", Axis = -Vector3.zAxis, Way = V3(0, -0.8, -0.55), From = 0, Time = 1.1 },
	{ Joint = "RightShoulder", Part = "RightUpperArm", Axis = -UP, Way = V3(0.12, -1, -0.25), From = 0.15, Time = 0.8 },
	{ Joint = "RightElbow", Part = "RightLowerArm", Axis = -UP, Way = V3(0, -1, -0.55), From = 0.15, Time = 0.7 },
	{ Joint = "LeftShoulder", Part = "LeftUpperArm", Axis = -UP, Way = V3(-0.3, -1, -0.1), From = 0.35, Time = 1 },
	{ Joint = "LeftElbow", Part = "LeftLowerArm", Axis = -UP, Way = V3(-0.1, -1, -0.5), From = 0.35, Time = 0.9 },
}
local function frame(joint: any): CFrame? -- where the joint stands now, before its own turn
	if joint:IsA("Motor6D") then return if joint.Part0 then joint.Part0.CFrame * joint.C0 else nil end
	local a = joint:IsA("AnimationConstraint") and joint.Attachment0
	return if a and a.Parent then a.Parent.CFrame * a.CFrame else nil
end
function Oath.letGo(id: number, state: any)
	local entity = state:Get(id)
	local model: Model? = entity and entity.Model
	local hand = model and model:FindFirstChild("RightHand")
	if not model or not hand or not hand:IsA("BasePart") then return end
	local own = entity.Root.CFrame
	local sinks = {}
	for _, s in SINK do
		local part = model:FindFirstChild(s.Part)
		local joint = part and part:FindFirstChild(s.Joint) :: any
		if joint then table.insert(sinks, { Joint = joint, S = s, Way = own:VectorToWorldSpace(s.Way).Unit, Base = joint.Transform, Wrote = nil :: CFrame? }) end
	end
	local began = os.clock()
	local link: RBXScriptConnection
	link = RunService.PreSimulation:Connect(function() -- after his clip has posed him (ActorPose)
		local now = state:Get(id)
		if not hand.Parent or not now or now.Model ~= model or (now.Snapshot and now.Snapshot.State ~= "KO") then link:Disconnect(); return end
		for _, j in sinks do
			local held, turn = frame(j.Joint), j.Joint.Transform
			if not held then continue end
			if turn ~= j.Wrote then j.Base = turn end
			local k = math.clamp((os.clock() - began - j.S.From) / j.S.Time, 0, 1)
			local points = (held * j.Base):VectorToWorldSpace(j.S.Axis)
			local about = points:Cross(j.Way)
			if about.Magnitude < 1e-3 then continue end
			local angle = math.atan2(about.Magnitude, points:Dot(j.Way)) * k * k * (3 - 2 * k)
			j.Wrote = CFrame.fromAxisAngle(held:VectorToObjectSpace(about.Unit), angle) * j.Base
			j.Joint.Transform = j.Wrote
		end
	end)
	local pieces: { [BasePart]: CFrame } = {}
	for _, part in model:GetDescendants() do
		-- the glaive that is seen: under his skin the costume's own hangs hidden in the same hand
		if part:IsA("BasePart") and part:GetAttribute("AsuraRole") == "Weapon" and part.Transparency < 1 then pieces[part] = part.CFrame end
	end
	if not next(pieces) then return end
	local cast = { Trove = Kit.trove(), Entity = entity, Own = false, Bag = {} :: any }
	cast.Bag.Folder = Kit.folder(cast.Trove, "TwinFall")
	local scale = model:GetScale()
	local butt, haft = (hand.CFrame * CFrame.new(BUTT * scale)).Position, -hand.CFrame.LookVector
	haft = if haft.Y > 0 then haft else -haft -- it stands blade up
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model }
	local right = Fx.flatUnit(entity.Root.CFrame.RightVector, Vector3.xAxis)
	local way, room = right, -1
	for _, turn in { 20, 65, -30, 110, 180 } do -- to his right if there is room for it, away from a wall and his brother if not
		local to = Fx.turn(right, turn)
		local hit = workspace:Raycast(butt + UP * 1.5, to * LENGTH * scale, params)
		local free = if hit then hit.Distance else LENGTH * scale
		if free > room + 1 then way, room = to, free end
	end
	local axis, whole = haft:Cross(way).Unit, math.acos(math.clamp(haft:Dot(way), -1, 1)) - math.rad(3) -- the blade's own width holds it off the floor
	for part in pieces do
		for _, weld in part:GetChildren() do if weld:IsA("WeldConstraint") or weld:IsA("JointInstance") then weld.Enabled = false end end
		part.Anchored = true
	end
	local function tip(angle: number)
		local turned = CFrame.new(butt) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-butt)
		for part, at in pieces do if part.Parent then part.CFrame = turned * at end end
	end
	Fx.drive(cast, 0.95, function(k)
		tip(whole * k ^ 2.6)
		if k < 1 then return end
		for n = 1, 3 do -- where it strikes the floor
			smoke(Fx.holder(cast, "GlaiveDust", butt + way * LENGTH * scale * (0.25 + n * 0.22), way), rgb(112, 98, 84), 2 + n, 3.4, 7, { LightInfluence = 0.5 })
		end
		local s = Audio.play("BladeClash", hand, 0.6, false, 0.62)
		if s then Kit.add(cast.Trove, s) end
		Fx.drive(cast, 0.24, function(j) tip(whole - math.rad(2.6) * math.sin(j * math.pi)) end)
	end)
	Kit.after(cast.Trove, 4, function() Kit.clean(cast.Trove) end)
end

-- The member who fell: the pair's other name on the cue.
function Oath.fallen(cue: any): number?
	local members = cue.Data and cue.Data.members
	if type(members) ~= "table" then return nil end
	return if members[1] == cue.Source then members[2] else members[1]
end

-- Starts it; returns what Oath.clear needs, or nil when there is nothing to draw.
function Oath.begin(cue: any, state: any): { any }?
	local taker, id = state:Get(cue.Source), Oath.fallen(cue)
	local giver = if id then state:Get(id) else nil
	if not taker or not taker.Root or not giver or not giver.Root then return nil end -- a brother not in this client's world gives nothing to draw
	local light = LIGHTS[look(giver)] or LIGHTS.IronBull
	local hit = Oath.Hit[look(taker)] or 1.7
	local cast = { Trove = Kit.trove(), Entity = taker, Own = false, Bag = {} :: any }
	local kept = Kit.trove()
	cast.Bag.Folder = Kit.folder(cast.Trove, "TwinOath")
	Kit.after(cast.Trove, hit + 3.2, function() Kit.clean(cast.Trove) end)

	local source, tip = chest(giver), weapon(taker)
	local last = source.Position
	local function from(): Vector3 -- he is falling while it leaves him; his last place holds once he is gone
		if source.Parent then last = source.Position end
		return last
	end
	local aim = chest(taker).Position
	local function to(): Vector3 -- his last place holds here too: his parts can leave this client's world on the way
		local body = taker.Root and chest(taker)
		if body and body.Parent and tip.Parent then aim = body.Position:Lerp(tip.Position, 0.5) end
		return aim
	end
	local floor = Fx.floor(cast, taker.Root.Position).Y
	leave(cast, light, from)
	for n, s in STRANDS do Kit.after(cast.Trove, s.At, function() strand(cast, light, n, from, to, floor) end) end
	Kit.after(cast.Trove, hit - 0.35, function() -- a light may not snap on (Comfort.MinRamp), so it starts early and peaks on the hit
		if tip.Parent then Fx.glow(cast, Fx.holder(cast, "OathGlow", tip.Position), light.Edge, 34, 2.4, 0.35, 1.1) end
	end)
	for _, row in CLIMBS do
		Kit.after(cast.Trove, hit + row.At, function()
			if taker.Root and taker.Root.Parent then climb(cast.Trove, cast.Bag.Folder, light, taker.Model, row, 0.8 + math.random() * 0.35, 1) end
		end)
	end
	Kit.after(cast.Trove, hit, function()
		if not taker.Root or not taker.Root.Parent then return end
		if not tip.Parent then tip = weapon(taker) end
		take(cast, light, chest(taker), Fx.flatUnit(taker.Root.CFrame.LookVector, Vector3.zAxis), floor)
		local s = Audio.play(light.Hit, taker.Root, 0.9, false, 0.85)
		if s then Kit.add(cast.Trove, s) end
		carry(kept, light, tip, taker.Model, cue.Data.oath ~= nil)
	end)
	return { cast.Trove, kept }
end

function Oath.clear(running: { any }?)
	if running then for _, trove in running do Kit.clean(trove) end end
end

-- Fetches its pictures and sounds while the pair is still making its entrance.
function Oath.preload()
	Fx.preload()
	Audio.preload({ "ThunderclapPalmCast", "ThunderclapPalmImpact", "EmberCataclysmCast", "EmberCataclysmImpact" })
end

return table.freeze(Oath)
