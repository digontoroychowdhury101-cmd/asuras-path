--!strict
-- The Twins' oath (cue BossEnrage). The fallen brother's own light leaves his body, runs low over the floor into the one who
-- still stands, and stays on his weapon until the fight ends: Marshal Voss gives lightning, the Bulwark gives embers.
-- Looks and sound only; the server decides who swears and when. TwinsPresentation starts it and clears it.
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference)
local Kit = require(script.Parent.SkillKit)
local Fx = require(script.Parent.SpellFx)
local Audio = require(script.Parent.SpatialAudio)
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
	local e: { [string]: any } = { Texture = TEX.Spark, Color = ColorSequence.new(light.Core, light.Mid), Size = seq({ { 0, 0.9 }, { 1, 0.15 } }), Orientation = ALONG, Rotation = range(0),
		Transparency = Fx.HOT, Lifetime = range(0.3, 0.9), Speed = range(speed * 0.3, speed), Drag = 2.5, SpreadAngle = Vector2.new(spread, spread), Acceleration = UP * light.Fall }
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

-- The brother takes it: it climbs him from the floor in torn lines, and goes off through his weapon.
local function take(cast: any, light: Light, body: BasePart, tip: BasePart, forward: Vector3, floor: number)
	local at = Vector3.new(body.Position.X, floor, body.Position.Z)
	local host = Fx.holder(cast, "OathTaken", at, forward)
	-- He stamps as it goes in, and the stone splits under him.
	Fx.mark(host, TEX.Crack, rgb(8, 7, 7), seq({ { 0, 7 }, { 0.04, 15 }, { 1, 15 } }), 2.8, seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }))
	Fx.mark(host, TEX.CrackGlow, light.Mid, seq({ { 0, 7 }, { 0.1, 14 }, { 1, 14 } }), 1.3, seq({ { 0, 1 }, { 0.27, 0.15 }, { 1, 1 } }), 1)
	for n, line in { { 40, 7, 0, 3.2 }, { -75, 5, 0.1, 2 }, { 160, 8.4, 0.24, 2.6 }, { -20, 6, 0.42, 1.6 }, { 95, 9, 0.5, 1.4 } } do
		Kit.after(cast.Trove, line[3], function()
			local s = Fx.strip(host, "OathClimb", light.Strand[(n - 1) % #light.Strand + 1], ColorSequence.new(light.Edge, light.Core), { ZOffset = 0.4, Segments = 10 })
			local foot = at + Fx.turn(forward, line[1]) * line[2]
			Fx.drive(cast, 0.5, function(k)
				local waist = body.Position + (foot - at) * 0.35
				lay(s, { foot, foot + UP * 2.5, waist, tip.Position }, k * k * 0.8, 1)
				s.Beam.Width0, s.Beam.Width1 = line[4], line[4] * 0.5
				Fx.show(s, math.min(1, k * 5) * (1 - k * k), 1, 0.6)
			end)
		end)
	end
	for _, way in { { 10, 46, 26 }, { 95, 26, 11 }, { -130, 36, 17 } } do -- three uneven throws, not a ring
		motes(Fx.holder(cast, "OathThrow", tip.Position, (Fx.turn(forward, way[1]) + UP * 0.5).Unit), light, way[3], way[2], 34, { Size = seq({ { 0, 2 }, { 1, 0.2 } }), Lifetime = range(0.35, 1.1) })
	end
	for _, way in { { 25, 7 }, { 100, 4 }, { -60, 8 }, { -150, 5 } } do
		smoke(Fx.holder(cast, "OathDust", at + UP * 0.7, Fx.turn(forward, way[1])), rgb(112, 98, 84), way[2], 8, 30, { LightInfluence = 0.5 })
	end
end

-- What he carries from now on, on the end of his weapon.
local function carry(trove: Kit.Trove, light: Light, tip: BasePart)
	local bolt = #light.Strand > 1
	local glow = Kit.add(trove, Kit.light(tip, light.Edge, 14, 0))
	Kit.tween(trove, glow, 0.8, { Brightness = Comfort.flash(1.1) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	Kit.add(trove, motes(tip, light, 0, 4, 180, { Rate = Fx.count(if bolt then 12 else 24), Size = seq({ { 0, 0.9 }, { 1, 0.1 } }), Lifetime = range(0.5, 1.3), Acceleration = UP * (if bolt then -3 else 5) }))
	if not bolt then
		Kit.add(trove, smoke(tip, rgb(40, 32, 28), 0, 2.4, 1, { Rate = Fx.count(7), Acceleration = UP * 2 }))
		return
	end
	local reach = tip.Size * 0.75
	local function crawl() -- one arc across the weapon, eased in and out, then a rest
		if not tip.Parent then Kit.clean(trove); return end -- his body has left this client's world
		local function edge(): Vector3 return Vector3.new((math.random() * 2 - 1) * reach.X, (math.random() * 2 - 1) * reach.Y, (math.random() * 2 - 1) * reach.Z) end
		local s = Fx.strip(tip, "OathArc", light.Strand[math.random(#light.Strand)], ColorSequence.new(light.Edge, light.Core), { ZOffset = 0.3 })
		s.A.Position, s.B.Position = edge(), edge()
		s.Beam.Width0, s.Beam.Width1 = 1.8, 1.2
		for _, piece in { s.Beam, s.A, s.B } :: { Instance } do Kit.add(trove, piece) end
		Fx.drive({ Trove = trove }, 0.8, function(k)
			Fx.show(s, math.sin(k * math.pi) * 0.9, 0.8, 0.8)
			if k >= 1 then for _, piece in { s.Beam, s.A, s.B } :: { Instance } do Kit.release(trove, piece); piece:Destroy() end end
		end)
		Kit.after(trove, 0.5 + math.random() * 1.1, crawl)
	end
	crawl()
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
	Kit.after(cast.Trove, hit, function()
		if not taker.Root or not taker.Root.Parent then return end
		if not tip.Parent then tip = weapon(taker) end
		take(cast, light, chest(taker), tip, Fx.flatUnit(taker.Root.CFrame.LookVector, Vector3.zAxis), floor)
		local s = Audio.play(light.Hit, taker.Root, 0.9, false, 0.85)
		if s then Kit.add(cast.Trove, s) end
		carry(kept, light, tip)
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
