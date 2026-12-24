--!strict
-- What a boss's blow does to the ground when it lands, for seven moves that only had a warning. Drawn from the server's own
-- contact cues (BossStrike, BossHazard), so an attack that is cut short leaves nothing. Looks only: no hit, no warning.
-- Switches, both attributes on Workspace: AsuraNewSpellLooks true turns these on with the new spell looks;
-- AsuraHammerImpact true adds the Ox's hammer, which stays off until the creator has seen it.
-- The Twins' impact sounds are TwinsPresentation's; Drust's three blows bring their own.
local Kit = require(script.Parent.SkillKit)
local Fx = require(script.Parent.SpellFx)
local Sfx = require(script.Parent.SkillAudio)
local Parts = require(script.Parent.SpellShows).Parts
local Impacts = {}

local rgb, range, seq, TEX = Color3.fromRGB, NumberRange.new, Fx.seq, Fx.TEX
local UP, TOP = Vector3.yAxis, Enum.NormalId.Top
local ALONG = Enum.ParticleOrientation.VelocityParallel
local RANGE = 260 -- studs; the hammer's own wave runs 65
local BOLT = { Mid = rgb(208, 170, 70), Edge = rgb(255, 224, 130), Core = rgb(255, 250, 228) } -- Zhao's gold lightning
local FROST = { Mid = rgb(92, 158, 190), Edge = rgb(150, 220, 245), Core = rgb(232, 250, 255) }
local DUST, SOOT = rgb(112, 98, 84), rgb(26, 22, 20)
local ROUND = { 0, 45, 90, 135, 180, 225, 270, 315 }

local function fade(a: Color3, b: Color3): ColorSequence return ColorSequence.new(a, b) end

-- Dust thrown outward along the floor from a point, `reach` studs in every direction.
local function dust(cast: any, floor: Vector3, reach: number, tone: Color3, n: number)
	Fx.spray(Fx.fan(cast, "Dust", floor + UP * 0.8, Vector3.xAxis, ROUND), n, { Texture = TEX.Smoke, Color = ColorSequence.new(tone), LightEmission = 0.05, LightInfluence = 0.8,
		Size = seq({ { 0, 2 }, { 0.5, 5.5 }, { 1, 8 } }), Transparency = seq({ { 0, 0.3 }, { 0.25, 0.15 }, { 0.6, 0.5 }, { 1, 1 } }), Lifetime = range(0.7, 1.2), Speed = range(reach * 1.4, reach * 2.6), Drag = 2.4,
		SpreadAngle = Vector2.new(20, 5), RotSpeed = range(-40, 40) })
end

local function crater(cast: any, floor: Vector3, size: number, glow: Color3)
	local h = Fx.holder(cast, "Crater", floor)
	Fx.mark(h, TEX.Smoke, SOOT, seq({ { 0, size * 0.6 }, { 0.05, size * 1.1 }, { 1, size * 1.15 } }), 2.6, seq({ { 0, 0.5 }, { 0.6, 0.55 }, { 1, 1 } }))
	Fx.mark(h, TEX.Crack, rgb(8, 7, 7), seq({ { 0, size * 0.5 }, { 0.04, size }, { 1, size } }), 2.8, seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }))
	Fx.mark(h, TEX.CrackGlow, glow, seq({ { 0, size * 0.5 }, { 0.1, size * 0.9 }, { 1, size * 0.9 } }), 1, seq({ { 0, 0.15 }, { 1, 1 } }), 1)
	return h
end

local function sparks(host: Instance, colors: any, n: number, speed: number, spread: number)
	Fx.burst(host, n, { Texture = TEX.Spark, Color = fade(colors.Core, colors.Mid), Size = seq({ { 0, 1.2 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT,
		Lifetime = range(0.25, 0.6), Speed = range(speed * 0.4, speed), Drag = 2.5, SpreadAngle = Vector2.new(spread, spread), Acceleration = Vector3.new(0, -26, 0) })
end

-- Lightning Spear: a lance of light down the whole thrust, three bolts tearing off it, a burst where the point stops.
local function spear(cast: any, from: Vector3, to: Vector3, forward: Vector3)
	local floor = Fx.floor(cast, to)
	local tip = Fx.holder(cast, "SpearTip", floor + UP * 3, forward)
	local a, b = Fx.floor(cast, from) + UP * 3.4, floor + UP * 2.8 + forward * 3
	local lance = Fx.strip(tip, "Lance", TEX.Streak, ColorSequence.new(BOLT.Core), { ZOffset = 0.2 })
	local haze = Fx.strip(tip, "LanceHaze", TEX.Band, ColorSequence.new(BOLT.Mid), nil)
	Fx.drive(cast, 0.3, function(k)
		local tail = a:Lerp(b, 0.85 * math.max(0, k - 0.15) / 0.85)
		Fx.span(lance, tail, b, 0.4, 2.4 * (1 - k)); Fx.span(haze, tail, b, 0.8, 4.4 * (1 - k * 0.5))
		Fx.show(lance, 1 - k * k, 0, 0.4); Fx.show(haze, 0.35 * (1 - k), 0, 0.4)
	end)
	for n = 1, 3 do
		local s = Fx.strip(tip, "SpearBolt", TEX.Bolt[n], fade(BOLT.Edge, BOLT.Core), { ZOffset = 0.3 })
		local off = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * 5
		local start = a:Lerp(b, 0.15 + n * 0.17)
		Fx.drive(cast, 0.2 + n * 0.04, function(k) Fx.span(s, start, b + off * (0.4 + k), 3.4, 2); Fx.show(s, 1 - k * k, 0.2, 0.3) end)
	end
	Fx.burst(tip, 1, { Texture = TEX.Star, Color = ColorSequence.new(BOLT.Core), Size = seq({ { 0, 7 }, { 0.4, 5 }, { 1, 2 } }), Lifetime = range(0.16), Speed = range(0), Transparency = Fx.HOT, ZOffset = 4 })
	Fx.burst(tip, 1, { Texture = TEX.Burst, Color = fade(BOLT.Core, BOLT.Edge), Size = seq({ { 0, 5 }, { 0.5, 9 }, { 1, 10 } }), Lifetime = range(0.22), Speed = range(0), Transparency = seq({ { 0, 0.15 }, { 0.5, 0.4 }, { 1, 1 } }), ZOffset = 3.5 })
	for n = 1, 4 do -- the charge goes to ground
		local s = Fx.strip(tip, "Earthed", TEX.Bolt[n % 3 + 1], fade(BOLT.Core, BOLT.Edge), nil)
		local out = Fx.turn(forward, n * 90 + math.random(-25, 25))
		Fx.drive(cast, 0.3 + n * 0.03, function(k) Fx.span(s, floor + UP * 2.6, floor + out * (3 + 3 * k) + UP * 0.2, 2.6, 1.4); Fx.show(s, 1 - k * k, 0.6, 0.2) end)
	end
	sparks(tip, BOLT, 22, 60, 60)
	local h = Fx.holder(cast, "SpearScar", floor, forward)
	Fx.mark(h, TEX.Crack, rgb(10, 9, 8), seq({ { 0, 7 }, { 1, 7 } }), 1.8, seq({ { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } }))
	Fx.mark(h, TEX.Crack, BOLT.Edge, seq({ { 0, 6 }, { 1, 7 } }), 0.6, seq({ { 0, 0 }, { 1, 1 } }), 1)
end

-- Quickstep: one leaning tear of light, and its fainter echo behind it, hang where the step ends, and thin threads of light lie along the way he came.
local function quickstep(cast: any, from: Vector3, to: Vector3, forward: Vector3)
	local floor = Fx.floor(cast, to)
	local side, mid = forward:Cross(UP), floor + UP * 3.4
	local h = Fx.holder(cast, "Tear", mid, forward)
	for _, way in { -1, 1 } do
		local lean, echo = (side + UP * 0.75).Unit, way < 0 -- the echo trails and is thinner
		local at = if echo then mid - forward * 2.6 - UP * 0.8 else mid
		for n, layer in { { BOLT.Mid, 3.4, 0.45 }, { BOLT.Core, 1.7, 1 } } do
			for _, half in { -1, 1 } do
				local s = Fx.strip(h, "Tear", if n == 1 then TEX.Band else TEX.Streak, ColorSequence.new(layer[1] :: any), { Segments = 12, ZOffset = n * 0.1 })
				Fx.drive(cast, 0.34, function(k)
					local grown = 1 - (1 - math.min(1, k * 4)) ^ 2
					local arm = lean * half
					Fx.bend(s, at + forward, at + arm * (if echo then 5 else 7.5) * grown - forward * 2, arm, (arm * 0.5 - forward).Unit, arm:Cross(forward).Unit, 3 * grown)
					s.Beam.Width0, s.Beam.Width1 = (layer[2] :: number) * (if echo then 0.5 else 1) * (1 - k * 0.7), 0.05
					Fx.show(s, (layer[3] :: number) * (if echo then 0.5 else 1) * (1 - k * k))
				end)
			end
		end
	end
	for n = -1, 1 do
		local s = Fx.strip(h, "Thread", TEX.Streak, fade(BOLT.Mid, BOLT.Edge), nil)
		local a, b = Fx.floor(cast, from) + side * n * 1.4 + UP * (2.4 + n), mid + side * n * 0.6 + UP * n * 0.6
		Fx.drive(cast, 0.4, function(k) Fx.span(s, a:Lerp(b, k * 0.9), b, 0.2, 1.3 * (1 - k)); Fx.show(s, 0.7 * (1 - k), 0, 0.5) end)
	end
	sparks(h, BOLT, 14, 44, 50)
	dust(cast, floor, 6, DUST, 1)
end

-- Iron Charge: the shield stops and the ground in front of it does not. Stone and dust are driven on past the lane's end.
local function charge(cast: any, _from: Vector3, to: Vector3, forward: Vector3)
	local floor = Fx.floor(cast, to)
	crater(cast, floor + forward * 2, 14, rgb(230, 150, 80))
	Fx.spray(Fx.fan(cast, "Driven", floor + UP * 1.4, forward, { -38, -14, 14, 38 }), 7, { Texture = TEX.Smoke, Color = ColorSequence.new(DUST), LightEmission = 0.05, LightInfluence = 0.8, Size = seq({ { 0, 2.4 }, { 0.5, 6 }, { 1, 9 } }),
		Transparency = seq({ { 0, 0.2 }, { 0.3, 0.2 }, { 1, 1 } }), Lifetime = range(0.7, 1.3), Speed = range(24, 56), Drag = 3, SpreadAngle = Vector2.new(14, 14), RotSpeed = range(-40, 40) })
	sparks(Fx.holder(cast, "ShieldSparks", floor + UP * 3.4, (forward + UP * 0.3).Unit), { Mid = rgb(214, 110, 50), Core = rgb(255, 226, 180) }, 18, 58, 45)
	Parts.rocks(cast, floor + forward * 2, 6, 30, rgb(74, 66, 58))
	for n = -2, 2 do
		local out = Fx.turn(forward, n * 26)
		Parts.slab(cast, floor + out * (4 + math.random() * 1.5), forward:Cross(UP) * (if n < 0 then 1 else -1), out, 0.7 + math.random() * 0.7)
	end
end

-- Colossal Hammer: the floor breaks under the maul. The rolling wave out to 65 studs stays BossEffects' own.
local function hammer(cast: any, _from: Vector3, to: Vector3)
	local floor = Fx.floor(cast, to)
	crater(cast, floor, 26, rgb(230, 150, 80))
	dust(cast, floor, 26, DUST, 4)
	Fx.burst(Fx.holder(cast, "Heave", floor, nil, Vector3.new(6, 0.1, 6)), 14, { Texture = TEX.Smoke, Color = ColorSequence.new(DUST), LightEmission = 0.05, LightInfluence = 0.8, EmissionDirection = TOP, SpreadAngle = Vector2.new(24, 24),
		Size = seq({ { 0, 2.5 }, { 1, 8 } }), Transparency = seq({ { 0, 0.35 }, { 0.4, 0.5 }, { 1, 1 } }), Lifetime = range(0.8, 1.6), Speed = range(12, 34), Drag = 2.6 })
	Parts.rocks(cast, floor, 10, 36, rgb(74, 66, 58))
	for n = 1, 9 do
		local out = Fx.turn(Vector3.xAxis, n * 40 + math.random(-9, 9))
		Parts.slab(cast, floor + out * (6 + math.random() * 3), out, out:Cross(UP), 1.8 + math.random() * 1.8)
	end
end

-- Meteor Pounce: Drust's landing. Earth and slabs go up round him, and cold rolls out to the zone's true edge.
local function pounce(cast: any, _from: Vector3, to: Vector3, _forward: Vector3, radius: number)
	local floor = Fx.floor(cast, to)
	Sfx.play(cast, "PounceLand")
	local h = crater(cast, floor, 30, FROST.Edge)
	dust(cast, floor, radius, rgb(150, 162, 170), 5)
	Fx.mark(h, TEX.Pressure, FROST.Mid, seq({ { 0, 8 }, { 0.6, radius * 2.2 }, { 1, radius * 2.5 } }), 0.7, seq({ { 0, 0.5 }, { 0.6, 0.6 }, { 1, 1 } }), 1)
	Fx.burst(Fx.holder(cast, "Earth", floor, nil, Vector3.new(8, 0.1, 8)), 14, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(84, 80, 78)), LightEmission = 0.05, LightInfluence = 0.8, EmissionDirection = TOP, SpreadAngle = Vector2.new(32, 32),
		Size = seq({ { 0, 2.5 }, { 1, 7.5 } }), Transparency = seq({ { 0, 0.3 }, { 0.4, 0.5 }, { 1, 1 } }), Lifetime = range(0.7, 1.4), Speed = range(14, 40), Drag = 2.6 })
	local chips = Fx.holder(cast, "Ice", floor + UP, UP)
	sparks(chips, FROST, 22, 56, 65)
	Parts.rocks(cast, floor, 10, 38, rgb(70, 68, 68))
	for n = 1, 10 do
		local out = Fx.turn(Vector3.xAxis, n * 36 + math.random(-8, 8))
		Parts.slab(cast, floor + out * (8 + math.random() * 4), out, out:Cross(UP), 1.6 + math.random() * 2)
	end
end

-- Feral Claws: three rents torn through the air in front of him, and the three gouges they leave in the stone.
local function claws(cast: any, _from: Vector3, to: Vector3, _forward: Vector3, radius: number)
	local look = Fx.flatUnit(cast.Entity.Root.CFrame.LookVector, -Vector3.zAxis)
	local floor = Fx.floor(cast, to)
	Sfx.play(cast, "ClawTear")
	local h = Fx.holder(cast, "Claws", floor + look * radius * 0.7 + UP * 2, look)
	local face = math.atan2(look.Z, look.X)
	for n = 1, 3 do
		local r = radius * (0.46 + n * 0.16)
		for _, layer in { { TEX.Band, rgb(12, 16, 20), 1.5, 0.75, 0 }, { TEX.Streak, FROST.Core, 1.5, 1, 1 }, { TEX.Streak, FROST.Mid, 2.6, 0.6, 1 } } do
			local rent = Fx.strip(h, "Rent", layer[1] :: any, ColorSequence.new(layer[2] :: any), { Segments = 16, FaceCamera = false, LightEmission = layer[5] })
			Fx.drive(cast, 0.42, function(k)
				local open = 1 - (1 - math.min(1, k * 4)) ^ 2
				local a = face - 1.1 + n * 0.05
				Parts.wrap(rent, floor, r, a, a + 2.2 * open, 5.4 - n * 0.7, 0.8 + n * 0.5)
				rent.Beam.Width0, rent.Beam.Width1 = 0.1, (layer[3] :: number) * (1 - k * 0.6)
				Fx.show(rent, (layer[4] :: number) * (1 - k * k), 0, 0.2)
			end)
		end
		for step = -2, 2 do -- the gouges, laid along the same sweep
			local out = Fx.turn(look, -step * 24 + n * 3)
			local g = Fx.strip(h, "Gouge", TEX.Streak, ColorSequence.new(rgb(8, 9, 11)), { FaceCamera = false, LightEmission = 0, LightInfluence = 1 })
			local mid, along = floor + out * r, out:Cross(UP)
			Fx.drive(cast, 2.2, function(k)
				Fx.bend(g, mid - along * r * 0.2, mid + along * r * 0.2, along, along, UP, 0.5)
				g.Beam.Width0, g.Beam.Width1 = 1.1, 1.1
				Fx.show(g, 0.9 * (1 - k ^ 4), 0.2, 0.2)
			end)
		end
	end
	Fx.spray(Fx.fan(cast, "Raked", floor + look * radius * 0.5 + UP * 0.8, look, { -48, -16, 16, 48 }), 6, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(140, 146, 150)), LightEmission = 0.05, LightInfluence = 0.8,
		Size = seq({ { 0, 1.6 }, { 1, 6 } }), Transparency = seq({ { 0, 0.35 }, { 0.4, 0.55 }, { 1, 1 } }), Lifetime = range(0.5, 1), Speed = range(12, 36), Drag = 3, SpreadAngle = Vector2.new(16, 8) })
	sparks(h, FROST, 16, 48, 60)
end

-- Ridge Maw: two jaws of frost, each a thin gum line with five fangs, close on the place his jaws reach, stone cracks between them and breath bursts out.
local function maw(cast: any, _from: Vector3, to: Vector3, _forward: Vector3, radius: number)
	local look = Fx.flatUnit(cast.Entity.Root.CFrame.LookVector, -Vector3.zAxis)
	local side = look:Cross(UP)
	local at = Fx.floor(cast, to + look * radius * 0.65)
	Sfx.play(cast, "MawSnap")
	local h = Fx.holder(cast, "Maw", at + UP * 2.6, look)
	for _, jaw in { -1, 1 } do
		local function gap(k: number): number return 3 * (1 - math.min(1, k * 4)) ^ 2 + 0.2 end
		for n = -2, 2 do -- a fang, broad at the gum and pointed where it meets the other row
			local s = Fx.strip(h, "Fang", TEX.Streak, fade(FROST.Edge, FROST.Core), { ZOffset = 0.3 })
			local root = at + side * n * 1.7 - look * n * n * 0.6 + UP * 2.6
			local long = 2.6 - math.abs(n) * 0.35
			Fx.drive(cast, 0.36, function(k)
				local tip = root + UP * jaw * (gap(k) - 0.5)
				Fx.span(s, tip + UP * jaw * long, tip, 1.9 * (1 - k * 0.5), 0.1)
				Fx.show(s, 1 - k ^ 3, 0, 0.5)
			end)
		end
		for n, layer in { { TEX.Band, FROST.Mid, 2, 0.35 }, { TEX.Streak, FROST.Core, 0.8, 0.8 } } do
			local s = Fx.strip(h, "Jaw", layer[1] :: any, ColorSequence.new(layer[2] :: any), { Segments = 14, ZOffset = n * 0.1 })
			Fx.drive(cast, 0.36, function(k)
				local c = at + UP * (2.6 + jaw * (gap(k) + 1.5))
				local a, b = c - side * 4.2 - look * 2.4, c + side * 4.2 - look * 2.4
				Fx.bend(s, a, b, (look + side * 0.5).Unit, (side * 0.5 - look).Unit, UP, 4)
				s.Beam.Width0, s.Beam.Width1 = (layer[3] :: number) * (1 - k * 0.6), (layer[3] :: number) * (1 - k * 0.6)
				Fx.show(s, (layer[4] :: number) * (1 - k ^ 3), 1, 1)
			end)
		end
	end
	Kit.after(cast.Trove, 0.08, function() -- they meet
		crater(cast, at, 9, FROST.Edge)
		Parts.rocks(cast, at, 8, 26, rgb(74, 74, 76))
		sparks(h, FROST, 16, 44, 80)
		Fx.spray(Fx.fan(cast, "MawBreath", at + UP * 2.4, look, { -100, -35, 35, 100 }), 5, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(186, 204, 212)), LightEmission = 0.15, LightInfluence = 0.6,
			Size = seq({ { 0, 1.2 }, { 1, 5 } }), Transparency = seq({ { 0, 0.4 }, { 0.4, 0.6 }, { 1, 1 } }), Lifetime = range(0.4, 0.8), Speed = range(10, 26), Drag = 3, SpreadAngle = Vector2.new(16, 12) })
	end)
end

type Draw = (cast: any, from: Vector3, to: Vector3, forward: Vector3, radius: number) -> ()
local STRIKES: { [string]: Draw } = { LightningSpear = spear, ThunderQuickstep = quickstep, IronCharge = charge, FeralClaws = claws :: any, RidgeMaw = maw }
local HAZARDS: { [string]: Draw } = { ColossalHammer = hammer :: any, MeteorPounce = pounce }

function Impacts.cue(cue: any, state: any)
	local d = cue.Data
	if type(d) ~= "table" then return end
	local ahead = tonumber(d.ahead) -- a claw or bite that lands at the front of his body (switch AsuraTrueBlows on the server) is always drawn
	if not ahead and not workspace:GetAttribute("AsuraNewSpellLooks") then return end
	local draw = if cue.Kind == "BossStrike" then STRIKES[tostring(d.move)] elseif cue.Kind == "BossHazard" then HAZARDS[tostring(d.move)] else nil
	if not draw or type(d.x) ~= "number" or type(d.y) ~= "number" or type(d.z) ~= "number" then return end
	if d.move == "ColossalHammer" and not workspace:GetAttribute("AsuraHammerImpact") then return end
	local entity, own = state:Get(cue.Source), state:Own()
	local to = Vector3.new(d.x, d.y + 3, d.z)
	if not entity or not entity.Root or (own and own.Root and (own.Root.Position - to).Magnitude > RANGE) then return end
	local from = if type(d.ox) == "number" and type(d.oz) == "number" then Vector3.new(d.ox, d.y + 3, d.oz) else entity.Root.Position
	local cast = { Trove = Kit.trove(), Entity = entity, Own = false, Bag = {} :: any }
	cast.Bag.Folder = Kit.folder(cast.Trove, "BossImpact")
	Kit.after(cast.Trove, 3.2, function() Kit.clean(cast.Trove) end)
	local radius = tonumber(d.radius) or 20
	if ahead then -- the drawings reach out from him: the rake through the paw, the jaws at the muzzle
		to -= Fx.flatUnit(entity.Root.CFrame.LookVector, -Vector3.zAxis) * ahead
		radius = if d.move == "RidgeMaw" then ahead * 1.6 else ahead + radius * 0.7 -- the rake runs out through most of the ring he warned
	end
	draw(cast, from, to, Fx.flatUnit(to - from, entity.Root.CFrame.LookVector), radius)
end

return table.freeze(Impacts)
