--!strict
-- How a blow lands: on a body, on a guard, on a perfect parry, on the ground; a boss's surge of rage, his change of form and his
-- vanishing; and the small ones: a bullet jump, the essence of a dead foe, a signature finisher, Shen's torn robe and his grab.
-- Behind Workspace attribute AsuraNewHitLooks (off): SanguineCombat, SanguineMagic, GameFeelController, BossEffects,
-- MovementEffects, EnemyDissolve, MasteryEffects and ShenPresentation draw today's looks until it is set. Looks only: every place, moment and strength comes from the same events as before.
-- Creator's rule: no rigid shapes. Each of these leans one way, and nothing in it is the same size or evenly spaced.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference)
local Kit = require(script.Parent.SkillKit)
local Fx = require(script.Parent.SpellFx)
local Impacts = require(script.Parent.BossImpacts)
local Ground = require(script.Parent.GroundWarning)
local Surfaces = require(script.Parent.CombatSurfaces)
local Sparks = require(script.Parent.SteelSparks)
local Smear = require(script.Parent.BladeSmear)
local Hits = {}

local rgb, range, seq, TEX, UP = Color3.fromRGB, NumberRange.new, Fx.seq, Fx.TEX, Vector3.yAxis
local ALONG = Enum.ParticleOrientation.VelocityParallel
local BONE, GOLD, EMBER = rgb(255, 240, 216), rgb(236, 176, 84), rgb(214, 96, 36)
local CRIMSON, COBALT = rgb(196, 30, 40), rgb(92, 146, 222)
local ASH, DUST, SOOT = rgb(36, 34, 38), rgb(118, 104, 90), rgb(70, 66, 70)
local WARM = rgb(255, 190, 112) -- the light of steel on steel
local HOT, DULL = rgb(255, 214, 172), rgb(142, 66, 26) -- torn light where a blow goes in: pale, and an ember's red-brown round it

-- `whose`: the boss behind a blow, if one is. With his own new warnings on, his blow breaks the ground the new way too: no hoop under it.
function Hits.on(whose: any?): boolean
	if Workspace:GetAttribute("AsuraNewHitLooks") == true then return true end
	local who = if whose and whose.Model then whose.Model:GetAttribute("AsuraEncounter") else nil
	return type(who) == "string" and Ground.on(who, whose.Model:GetAttribute("AsuraBossPhase"))
end

-- Whether a parry of this foe's blow has the new fire: with the new looks every one, and with AsuraBladesMeet (ParryClash) Anselm's in his first form.
function Hits.parries(foe: Model?): boolean
	return Hits.on() or (foe ~= nil and Workspace:GetAttribute("AsuraBladesMeet") == true and foe:GetAttribute("AsuraEncounter") == "GrandmasterShen" and foe:GetAttribute("AsuraBossPhase") ~= 2)
end

-- Whether a blow of this fighter lights the body it lands on: with the new looks every one, and with AsuraNewSwingLooks naming him, his.
function Hits.strikes(from: Model?): boolean
	return Hits.on() or (from ~= nil and type(Workspace:GetAttribute("AsuraNewSwingLooks")) == "string" and Ground.named("AsuraNewSwingLooks", from:GetAttribute("AsuraEncounter"), from:GetAttribute("AsuraBossPhase")))
end

local function between(a: number, b: number): number return a + (b - a) * math.random() end
local function either(): number return if math.random() < 0.5 then -1 else 1 end

-- `folder` is the caller's own budgeted group, or a parent to make one under; all of it is gone within `seconds`.
local function casting(folder: Instance, seconds: number): any
	local cast = { Trove = Kit.trove(), Entity = { Model = nil }, Own = false, Bag = { Folder = folder } }
	Kit.after(cast.Trove, seconds, function() Kit.clean(cast.Trove) end)
	return cast
end

-- The same with a folder of its own under `parent`.
local function alone(parent: Instance, name: string, seconds: number): any
	local group = Instance.new("Folder")
	group.Name, group.Parent = name, parent
	local cast = casting(group, seconds)
	Kit.add(cast.Trove, group)
	return cast
end

-- One torn smear of light through `at`, longer on one side of it, bowed towards `bow`: it tears open, then thins away.
local function gash(cast: any, h: Instance, at: Vector3, way: Vector3, bow: Vector3, long: number, wide: number, body: Color3, core: Color3, seconds: number)
	local a, b = at - way * long * 0.36, at + way * long * 0.64
	local bend = (way + bow * 0.55).Unit
	local leave = (way - bow * 0.55).Unit
	local normal = way:Cross(bow).Unit
	for n, layer in { { TEX.Band, body, 1.7, 0.55, 0.35 }, { TEX.Streak, core, 0.8, 0.95, 1 } } do
		local s = Fx.strip(h, "Gash", layer[1] :: any, ColorSequence.new(core:Lerp(body, if n == 1 then 0.8 else 0), body), { Segments = 12, ZOffset = n * 0.15, LightEmission = layer[5] })
		Fx.drive(cast, seconds, function(k)
			local open = 1 - (1 - math.min(1, k * 4)) ^ 2
			Fx.bend(s, a, a:Lerp(b, math.max(open, 0.04)), bend, leave, normal, long * 0.32 * open)
			s.Beam.Width0, s.Beam.Width1 = wide * (layer[3] :: number) * 0.12, wide * (layer[3] :: number) * (1 - k * 0.8)
			Fx.show(s, (layer[4] :: number) * (1 - k * k), 1, 0.9)
		end)
	end
end

-- The light of the contact itself: a torn throw of fire along `way`, heavier on one side. White only at its heart, no bigger than a fist,
-- and for two pictures; then it is torn open from its middle, and gone in `seconds`. It turns its face to the lens, so a blow away from the
-- camera is as clear as one across it. False without its pictures (tools/vfx/contact_pictures.py).
Hits.Flares = { "C", "F" }
local function flare(cast: any, h: Instance, looks: { string }, at: Vector3, way: Vector3, long: number, color: Color3, seconds: number): boolean
	local name, ready = looks[math.random(#looks)], true
	for n = 1, 3 do ready = Fx.arrived(`rbxassetid://FLARE_{name}_{n}`) and ready end
	local camera = Workspace.CurrentCamera
	if not ready or not camera then return false end
	local look = camera.CFrame.LookVector
	local along = way - look * way:Dot(look)
	along = if along.Magnitude > 0.2 then along.Unit else camera.CFrame.UpVector
	for n = 1, 3 do
		local s = Fx.strip(h, "Flare", `rbxassetid://FLARE_{name}_{n}`, ColorSequence.new(color), { ZOffset = 0.8 - n * 0.1 })
		s.Beam.Brightness = Comfort.flash(3.4 - n * 0.6)
		local from, to = (n - 1) * 0.24, 0.3 + (n - 1) * 0.35
		Fx.drive(cast, seconds, function(k)
			local size = long * (0.9 + 0.35 * k)
			Fx.span(s, at - along * size * 0.36, at + along * size * 0.64, size, size)
			s.Beam.Transparency = NumberSequence.new(1 - math.clamp(math.min((k - from) * 12 + (if n == 1 then 1 else 0), (to - k) * 7), 0, 1))
		end)
	end
	return true
end

-- Steel that meets steel, in three flat pictures (tools/vfx/parry_pictures.py). A torn fan along `way` for four pictures of a thirtieth, white only in
-- the first two and no bigger than a fist, and the lake throws it back in broken gold towards the lens for as long as it burns and a breath more. `floor`: the height of
-- the ground, if there is any; `wet`: it is water. False without the fan's picture, else also the way the fan leans.
local MEET = { FAN_R = "rbxassetid://PARRY_FAN_R", FAN_L = "rbxassetid://PARRY_FAN_L", LAKE_1 = "rbxassetid://PARRY_LAKE_1", LAKE_2 = "rbxassetid://PARRY_LAKE_2" }
local function meet(cast: any, at: Vector3, way: Vector3, floor: number?, wet: boolean): (boolean, Vector3)
	local ready = {}
	for name, id in MEET do ready[name] = Fx.arrived(id) end
	local camera = Workspace.CurrentCamera
	if not camera then return false, way end
	local eye, right, up = camera.CFrame.Position, camera.CFrame.RightVector, camera.CFrame.UpVector
	local x, y = way:Dot(right), way:Dot(up)
	local lean = if x * x + y * y > 0.04 then math.deg(math.atan2(x, y)) else 0 -- how far the slide leans over on the screen, clockwise from upright
	local side = if lean < 0 then "L" else "R" -- the sparks fall to the side the slide leans to
	if not ready["FAN_" .. side] or not Comfort.mayFlash() then return false, way end
	local size = 15 * between(0.94, 1.06)
	-- the further it leans the deeper its lower sparks hang, and the ground would cut them off in a level line: it leans as far as its height allows
	local most = if floor then math.clamp(((at.Y - floor) / size - 0.12) / 0.0034, 15, 90) else 90
	lean = math.clamp(lean, -most, most)
	-- it faces the lens and is turned by hand, counter-clockwise: laid along its flight the engine mirrors a picture. The slide runs up it; the blades
	-- touch 30 parts of 100 up and 40 in from the side the sparks leave
	local c, s = math.cos(math.rad(lean)), math.sin(math.rad(lean))
	local along, across = up * c + right * s, (right * c - up * s) * (if side == "L" then -1 else 1)
	Fx.burst(Fx.holder(cast, "Fan", at + (along * 0.2 + across * 0.1) * size), 1, { Texture = MEET["FAN_" .. side], FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Speed = range(0), Rotation = range(-lean), Lifetime = range(4 / 30), Size = NumberSequence.new(size / 2), Brightness = 1.4, ZOffset = 0.8 })
	if (at - eye).Magnitude < 40 and not Comfort.reducedFlashes() then -- what lies further off sinks a little while it burns
		local dim = Instance.new("ColorCorrectionEffect")
		dim.Name, dim.Contrast, dim.Parent = "ParryDim", 0.12, Lighting
		Kit.add(cast.Trove, dim)
		Kit.after(cast.Trove, 0.1, function() Kit.tween(cast.Trove, dim, 0.25, { Contrast = 0 }) end)
	end
	if not (floor and wet) then return true, along end
	local foot = Vector3.new(at.X, floor, at.Z)
	local near = Fx.flatUnit(eye - foot, Vector3.zAxis)
	if ready.LAKE_1 and ready.LAKE_2 then
		local bed = Fx.holder(cast, "Lake", foot) -- a strip needs a part to hang on: in a folder it is never drawn
		for n = 1, 2 do -- the second is later and narrower: the waves have moved
			local s = Fx.strip(bed, "LakeLight", MEET["LAKE_" .. n], ColorSequence.new(Color3.new(1, 1, 1)), { FaceCamera = false })
			Fx.bend(s, foot - near * 5, foot + near * 15, near, near, UP, 0)
			s.Beam.Width0, s.Beam.Width1, s.Beam.Brightness = 16, 16, Comfort.flash(1.2)
			Fx.drive(cast, 0.25, function(k) -- dark by then: gold that stays on the water would be read as the sign of his next blow (GroundWarning.vow)
				local t = k * 0.25
				local o = if n == 1 then 1 - (t - 0.05) / 0.09 else math.min((t - 0.03) / 0.07, 1 - (t - 0.1) / 0.13)
				s.Beam.Transparency = NumberSequence.new(1 - math.clamp(o, 0, 1))
			end)
		end
	end
	return true, along
end

-- What the fan leaves: thin, uneven, few. The first throw goes on `along` it and is out before 0.2 s are over: until then it may cross him. The second is shaken off
-- the blades and falls, on the side of the sword hand, where it is clear of his face, chest and feet when those 0.2 s are over (in film three a
-- glowing lump hung at his face for 0.3 s, and thrown high after the fan the last sparks were a cluster in the sky that belonged to nothing).
-- Each throw: how many, slowest and fastest, shortest and longest life, how far they stray, how big, whether it falls. No round ones: they were small lamps hanging in the air.
local COALS = { { 12, 20, 90, 0.07, 0.19, 16, 0.26, false }, { 12, 14, 32, 0.26, 0.5, 18, 0.34, true } }
local function coals(cast: any, at: Vector3, along: Vector3, side: Vector3)
	for _, c in COALS do
		Fx.burst(Fx.holder(cast, "Coals", at, if c[8] then (side + UP * 0.5).Unit else along), c[1], { Texture = TEX.Spark, Orientation = ALONG, Rotation = range(0), Squash = NumberSequence.new(0.8),
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 216, 150)), ColorSequenceKeypoint.new(0.45, rgb(255, 150, 58)), ColorSequenceKeypoint.new(1, rgb(150, 62, 22)) }),
			Size = seq({ { 0, c[7], c[7] * 0.6 }, { 0.6, c[7] * 0.8, c[7] * 0.5 }, { 1, 0.05, 0.025 } }), Transparency = seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }), Brightness = 3,
			Lifetime = range(c[4], c[5]), Speed = range(c[2], c[3]), Drag = 1.2, SpreadAngle = Vector2.new(c[6], c[6]), Acceleration = Vector3.new(0, -60, 0) })
	end
end

-- Hot slivers thrown off to one side, a few of them long, and the odd one the other way.
local function slivers(h: Instance, n: number, hot: Color3, cool: Color3, speed: number, spread: number, size: number)
	Fx.burst(h, n, { Texture = TEX.Spark, Color = ColorSequence.new(hot, cool), Size = seq({ { 0, size }, { 1, size * 0.15 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT,
		Lifetime = range(0.16, 0.55), Speed = range(speed * 0.25, speed), Drag = 3.4, SpreadAngle = Vector2.new(spread, spread), Acceleration = Vector3.new(0, -34, 0) })
end

local function breath(h: Instance, n: number, tone: Color3, size: number, speed: number, spread: number, thick: number)
	Fx.burst(h, n, { Texture = TEX.Smoke, Color = ColorSequence.new(tone), LightEmission = 0.05, LightInfluence = 0.8, Size = seq({ { 0, size * 0.35 }, { 1, size } }),
		Transparency = seq({ { 0, 1 - thick * 0.6 }, { 0.2, 1 - thick }, { 1, 1 } }), Lifetime = range(0.3, 0.7), Speed = range(speed * 0.4, speed), Drag = 4, SpreadAngle = Vector2.new(spread, spread), RotSpeed = range(-70, 70) })
end

-- What a blow knocks out of a body: flakes of ash that tumble down slowly, and live embers among them that drift up and go out.
-- Never blood and never a wound, in any look here: young children play this too.
local function husk(h: Instance, n: number, speed: number, spread: number, size: number)
	-- never the fire picture: it is orange itself and turns grey ash the brown of dried blood
	Fx.burst(h, n, { Texture = TEX.Burst, Color = ColorSequence.new(rgb(92, 86, 90), ASH), LightEmission = 0, LightInfluence = 0.6, Size = seq({ { 0, size * 0.4 }, { 0.25, size * 0.8 }, { 1, size * 0.35 } }), Squash = NumberSequence.new(0.9),
		Transparency = seq({ { 0, 0.1 }, { 0.6, 0.25 }, { 1, 1 } }), Lifetime = range(0.35, 0.95), Speed = range(speed * 0.2, speed), Drag = 3.2, SpreadAngle = Vector2.new(spread, spread), RotSpeed = range(-260, 260), Acceleration = Vector3.new(0, -13, 0) })
	Fx.burst(h, math.ceil(n * 0.55), { Texture = TEX.Spark, Color = ColorSequence.new(rgb(255, 196, 128), EMBER), Size = seq({ { 0, size * 0.42 }, { 1, 0.06 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT,
		Lifetime = range(0.3, 0.85), Speed = range(speed * 0.25, speed * 0.9), Drag = 3.6, SpreadAngle = Vector2.new(spread * 1.3, spread * 1.3), Acceleration = Vector3.new(0, 7, 0) })
end

-- A crooked thread of lightning, thick at the blow and gone at its end.
local function crackle(cast: any, h: Instance, from: Vector3, to: Vector3, wide: number, color: Color3, seconds: number)
	local s = Fx.strip(h, "Crackle", TEX.Bolt[math.random(1, 3)], ColorSequence.new(BONE, color), { ZOffset = 0.3 })
	Fx.drive(cast, seconds, function(k) Fx.span(s, from, to, wide * (1 - k * 0.6), wide * 0.4); Fx.show(s, 1 - k * k, 0, 0.9) end)
end

-- Broken arcs flung out from `at` in the plane of `main` and `across`, widest off `main`: { degrees from it, sweep, reach, width }.
local function tornAir(cast: any, h: Instance, at: Vector3, main: Vector3, across: Vector3, arcs: { { number } }, hot: { Color3 }, cool: { Color3 }, slow: number?)
	local normal = main:Cross(across).Unit
	for n, arc in arcs do
		local s = Fx.strip(h, "SplitAir", TEX.Streak, ColorSequence.new(hot[n], cool[n]), { Segments = 10, LightEmission = 0.8, ZOffset = 0.1 })
		local mass = Fx.strip(h, "SplitMass", TEX.Band, ColorSequence.new(cool[n]:Lerp(hot[n], 0.2), cool[n]), { Segments = 10, LightEmission = 0.35 }) -- the weight under the torn light
		local a0, a1 = math.rad(arc[1]), math.rad(arc[1] + arc[2])
		local reach = arc[3] * between(0.88, 1.12)
		Fx.drive(cast, (0.24 + n * 0.035) * (slow or 1), function(k)
			local r = reach * (0.25 + 0.75 * (1 - (1 - k) ^ 3))
			local function on(a: number): (Vector3, Vector3)
				return at + (main * math.cos(a) + across * math.sin(a)) * r * (if a > 0 then 1 else 0.82), across * math.cos(a) - main * math.sin(a)
			end
			local p0, t0 = on(a0)
			local p1, t1 = on(a1)
			local pull, wide = r * 4 / 3 * math.tan((a1 - a0) / 4), arc[4] * 1.7
			Fx.bend(s, p0, p1, t0, t1, normal, pull)
			Fx.bend(mass, p0, p1, t0, t1, normal, pull)
			s.Beam.Width0, s.Beam.Width1 = wide * 0.2, wide * (1 - k * 0.8)
			mass.Beam.Width0, mass.Beam.Width1 = wide * 0.15, wide * 1.2 * (1 - k * 0.6)
			Fx.show(s, 0.9 * (1 - k * k), 1, 1)
			Fx.show(mass, 0.5 * (1 - k * k), 1, 1)
		end)
	end
end

local function flat(direction: Vector3): Vector3 return Fx.flatUnit(direction, Vector3.zAxis) end

-- A thrust: a small burst in front that spits back, and out behind one long narrow jet of light, ash and embers, up and off to a side
-- so it shows past the body it went through.
local function pierced(cast: any, at: Vector3, forward: Vector3, great: boolean)
	local size, turn = if great then 1.6 else 1, either()
	local side = forward:Cross(UP) * turn
	local through = (forward + UP * between(0.3, 0.5) + side * between(0.4, 0.62)).Unit
	local from = at + forward * 0.4
	local out = Fx.holder(cast, "Through", from + through * 0.6, through)
	local bow = (UP - through * UP:Dot(through)).Unit
	gash(cast, out, from + through * 2.4 * size, through, bow, 7 * size, 0.75 * size, DULL, HOT, if great then 0.26 else 0.18)
	husk(out, if great then 30 else 15, 62 * size, 7, 1.7 * size)
	breath(out, if great then 12 else 7, SOOT, 2.6 * size, 44 * size, 8, 0.75)
	local entry = Fx.holder(cast, "Entry", at, (UP * 0.5 - forward + side * 0.7).Unit)
	husk(entry, if great then 9 else 5, 20, 24, 1)
	breath(entry, if great then 5 else 3, SOOT, 1.7 * size, 12, 20, 0.6)
	slivers(entry, if great then 14 else 7, BONE, EMBER, 34, 26, 0.7)
end

-- A blunt blow: no cut and no bright edge. Dust is beaten out of him in heavy uneven gouts, most of it to one side and behind, with
-- a little ash.
local function crushed(cast: any, at: Vector3, forward: Vector3, great: boolean)
	local size, turn = if great then 1.7 else 1, either()
	local side = forward:Cross(UP) * turn
	local lean = (side + UP * between(0.2, 0.8)).Unit
	local h = Fx.holder(cast, "Struck", at, lean)
	Fx.burst(h, 1, { Texture = TEX.Burst, Color = ColorSequence.new(BONE, rgb(208, 168, 120)), Size = seq({ { 0, 1.1 * size }, { 0.35, 3.1 * size }, { 1, 3.6 * size } }), Squash = NumberSequence.new(between(-0.5, 0.5)), Lifetime = range(0.14), Speed = range(0), LightEmission = 0.6, Transparency = seq({ { 0, 0.25 }, { 0.5, 0.55 }, { 1, 1 } }), ZOffset = 0.8 })
	for n, gout in { { side + UP * 0.35 + forward * 0.2, 1, 11 }, { UP - side * 0.5 + forward * 0.3, 0.62, 6 }, { side * 0.3 - UP * 0.5 + forward * 0.4, 0.5, 4 }, { forward + UP * 0.4 - side * 0.7, 0.8, 7 } } do
		local way = ((gout[1] :: Vector3) + Vector3.new(between(-0.2, 0.2), between(-0.15, 0.15), between(-0.2, 0.2))).Unit
		local much = (gout[2] :: number) * size
		Fx.burst(Fx.holder(cast, "Gout", at + way * 0.4, way), math.ceil((gout[3] :: number) * (if great then 1.5 else 1)), { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(214, 196, 170), DUST), LightEmission = 0.12, LightInfluence = 0.7, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(0.9),
			Size = seq({ { 0, 0.7 * much }, { 0.35, 2.1 * much }, { 1, 2.9 * much } }), Transparency = seq({ { 0, 0.2 }, { 0.4, 0.45 }, { 1, 1 } }), Lifetime = range(0.2, 0.55), Speed = range(8 * much, 34 * much), Drag = 5, SpreadAngle = Vector2.new(15, 15) })
	end
	husk(Fx.holder(cast, "Flakes", at + UP * 0.4, (forward + side * 0.6 + UP * 0.5).Unit), if great then 8 else 3, 19, 30, 0.9)
	slivers(h, if great then 14 else 6, BONE, DUST, 34 * size, 44, 0.55 * size)
end

-- A blow that lands, or (`blocked`) one that skids along a guard. `heavy`: a counter, a finishing blow, a broken guard; `move`, if
-- known, says what kind of blow it was, and a heavy attack always bites deep.
-- Only so many effects may stand at once (SanguineRuntime.Limits). When they are all taken, the oldest blow gives way: a blow that lands is always shown.
local function room(ctx: any): Folder?
	local group = ctx:Group("HitLook", 0.8)
	if group then return group end
	local oldest, ends = nil, math.huge
	for other, record in ctx.Groups or {} do
		if other.Name == "HitLook" and record.Until < ends then oldest, ends = other, record.Until end
	end
	if not oldest then return nil end
	ctx:Drop(oldest)
	return ctx:Group("HitLook", 0.8)
end

function Hits.hit(ctx: any, at: Vector3, direction: Vector3, heavy: boolean, blocked: boolean, move: any?)
	local group = room(ctx)
	if not group then return end
	local cast = casting(group, 0.75)
	local forward, turn = flat(direction), either()
	if move and not blocked then
		heavy = heavy or move.Kind == "Heavy" or move.Kind == "WeaponArt" or move.Kind == "RunningAttack"
	end
	if not blocked then -- every blow that lands, thrusts and blunt ones too, lights him, the ground and whoever struck it
		Fx.glow(cast, Fx.holder(cast, "Lit", at - forward * 1.3, forward), EMBER, 16, if heavy then 3 else 2.2, 0.02, if heavy then 0.2 else 0.12) -- at 6 and more his white hair and the blades were gone in the glare (film 821)
	end
	if move and not blocked then
		if move.DamageType == "Pierce" then return pierced(cast, at, forward, heavy) end
		if move.DamageType == "Blunt" then return crushed(cast, at, forward, heavy) end
	end
	local side = forward:Cross(UP) * turn
	local tilt = math.rad(between(12, 58))
	local way = (side * math.cos(tilt) + UP * math.sin(tilt) * either() + forward * 0.25).Unit
	local bow = (UP * 0.7 - forward + side * 0.3)
	bow = (bow - way * bow:Dot(way)).Unit
	if blocked then
		local off = Fx.holder(cast, "Scrape", at, (way + UP * 0.35 - forward * 0.4).Unit)
		gash(cast, off, at, way, bow, if heavy then 6.5 else 3, if heavy then 0.9 else 0.4, EMBER, BONE, 0.2)
		slivers(off, if heavy then 24 else 11, BONE, GOLD, if heavy then 46 else 30, 24, if heavy then 1 else 0.7)
		slivers(Fx.holder(cast, "Stray", at, (UP - way * 0.6).Unit), if heavy then 7 else 3, GOLD, EMBER, 20, 40, 0.5)
		if heavy then -- the guard gives: it splits away on one side
			crackle(cast, off, at, at + (way + UP * 0.4).Unit * 4.6, 1.5, GOLD, 0.22)
			crackle(cast, off, at, at + (way * 0.4 - UP).Unit * 2.4, 0.9, EMBER, 0.28)
			breath(off, 5, DUST, 4, 16, 34, 0.4)
		end
		return
	end
	-- Along the way the blade itself ran past him, as far as its light tells it: a sharp torn flash, ash and embers, nothing across the cut.
	local ran = Smear.way(at)
	ran = if ran then ran - forward * ran:Dot(forward) else way
	local along = if ran.Magnitude > 0.1 then ran.Unit else way
	along = (along + UP * math.max(0, 0.22 - along.Y)).Unit -- never into the ground
	local size, from = if heavy then 1 else 0.65, at + along * 1.1
	bow = (UP * 0.7 - forward + side * 0.2)
	bow = (bow - along * bow:Dot(along)).Unit
	local off = Fx.holder(cast, "Cut", from, along)
	flare(cast, off, Hits.Flares, from - forward * 0.6, along, 4.2 * size, rgb(255, 150, 74), if heavy then 0.16 else 0.11)
	gash(cast, off, from, along, bow, 6.4 * size, 1.1 * size, DULL, HOT, if heavy then 0.2 else 0.14)
	Fx.burst(off, 16 * size, { Texture = TEX.Burst, Color = ColorSequence.new(rgb(92, 86, 90), ASH), LightEmission = 0, LightInfluence = 0.6, Orientation = ALONG, Rotation = range(-12, 12), Squash = NumberSequence.new(1.1),
		Size = seq({ { 0, 0.31, 0.12 }, { 0.3, 0.62, 0.25 }, { 1, 0.19, 0.09 } }), Transparency = seq({ { 0, 0.1 }, { 0.55, 0.3 }, { 1, 1 } }),
		Lifetime = range(0.22, 0.6), Speed = range(11, 44), Drag = 3, SpreadAngle = Vector2.new(13, 7.8), Acceleration = Vector3.new(0, -13, 0) })
	Fx.burst(off, 16 * size, { Texture = TEX.Spark, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 216, 150)), ColorSequenceKeypoint.new(0.4, rgb(255, 140, 54)), ColorSequenceKeypoint.new(1, rgb(130, 60, 24)) }),
		Size = seq({ { 0, 0.3, 0.15 }, { 0.6, 0.21, 0.1 }, { 1, 0.04 } }), Orientation = ALONG, Rotation = range(0), Squash = NumberSequence.new(0.8), Transparency = seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }), Brightness = 2.6,
		Lifetime = range(0.14, 0.62), Speed = range(14.5, 58), Drag = 2.4, SpreadAngle = Vector2.new(15, 10.5), Acceleration = Vector3.new(0, -42, 0) })
end

-- The finishing blow, a strike with the hilt (Player feel): it never goes into or through him. Light swells soft and uneven at his chest
-- and is gone, the air behind him gives in broken arcs, and dust, ash and embers are beaten off his back and drift up. No ring, no
-- flash: the light takes a third of a second each way.
function Hits.deathblow(ctx: any, at: Vector3, direction: Vector3)
	local group = ctx:Group("DeathblowLook", 1.7)
	if not group then return end
	local cast = casting(group, 1.6)
	local forward, turn = flat(direction), either()
	local side = forward:Cross(UP) * turn
	local lean = (side * 0.8 + UP * between(0.7, 1.1)).Unit -- the way most of it goes, across him and up: never along the blow
	local h = Fx.holder(cast, "Chest", at - forward * 0.5, lean)
	for n, puff in { { 0, 0, 1, 5.4 }, { 0.7, 0.5, 0.66, 3.8 }, { -0.5, 0.8, 0.5, 3 } } do -- how far aside and up, how strong, how big: three soft swells grown into one lopsided one
		Fx.burst(Fx.holder(cast, "Swell", at - forward * 0.6 + side * puff[1] + UP * puff[2]), 1, { Texture = TEX.Smoke, Color = ColorSequence.new(HOT, EMBER), LightEmission = 0.8, LightInfluence = 0, Speed = range(0), Rotation = range(0, 360), RotSpeed = range(-40, 40), ZOffset = 1,
			Size = seq({ { 0, puff[4] * 0.25 }, { 0.4, puff[4] }, { 1, puff[4] * 1.25 } }), Squash = NumberSequence.new(between(-0.4, 0.4)), Transparency = seq({ { 0, 1 }, { 0.35, 1 - 0.7 * puff[3] }, { 1, 1 } }), Lifetime = range(0.55 + n * 0.06) })
	end
	-- the weight of it goes out behind him: broken arcs of air, heaviest on one side
	local behind = at + forward * 1.4
	tornAir(cast, Fx.holder(cast, "Air", behind, lean), behind, lean, (UP - lean * UP:Dot(lean)).Unit, { { -30, 52, 6.4, 1.1 }, { 34, 40, 4.6, 0.6 }, { 96, 30, 5.6, 0.45 }, { -84, 26, 3.6, 0.7 } }, { HOT, EMBER, HOT, EMBER }, { DUST, SOOT, DUST, SOOT }, 1.8)
	for n, gout in { { forward + side * 0.5 + UP * 0.35, 1, 13 }, { forward - side * 0.35 + UP * 0.8, 0.7, 8 }, { forward * 0.6 + side, 0.55, 6 } } do
		local way = (gout[1] :: Vector3).Unit
		breath(Fx.holder(cast, "Beaten", behind, way), gout[3] :: number, DUST:Lerp(rgb(206, 190, 166), 0.35), 4.8 * (gout[2] :: number), 34 * (gout[2] :: number), 20, 0.6)
		if n < 3 then husk(Fx.holder(cast, "Flakes", behind, (way + UP * 0.5).Unit), math.ceil(20 * (gout[2] :: number)), 26, 34, 1.5) end
	end
	slivers(h, 18, HOT, EMBER, 40, 46, 0.9)
	Fx.glow(cast, h, EMBER, 17, 1.5, 0.34, 0.7) -- the dust at his feet is Player feel's (CombatFeedback, GroundFx.kick)
end

-- Fetches ahead what a fight with this boss will ask for, so the first parry and the first blow of it already have their pictures.
function Hits.ready(foe: Model)
	if Hits.parries(foe) then for _, id in MEET do Fx.arrived(id) end end
	if Hits.strikes(foe) then
		for _, name in Hits.Flares do for n = 1, 3 do Fx.arrived(`rbxassetid://FLARE_{name}_{n}`) end end
	end
end

-- A perfect parry: steel meets steel and holds. A white point no bigger than a fist for two pictures, then warm light from it and from behind the
-- foe, so both bodies and both blades stand with a gold edge and every face can be read; sparks along the way the blades slide, and a little gold leaf
-- that stays a moment. No arc, no bolt, no long smear: they lay level across the picture and hid the blades (film 821, 26 Dec 2026).
-- `direction`: the whole way from who parried to whose blow it was. `slide`: how the blades slide, `face`: where the foe's head is, where that is known.
local MEETS = 3.4 -- how far before who parries the blades cross: 3.3 to 3.9 in 49 recorded parries
function Hits.parry(ctx: any, at: Vector3, direction: Vector3, slide: Vector3?, face: Vector3?)
	local group = ctx:Group("ParryLook", 1)
	if not group then return end
	local cast = casting(group, 0.95)
	local forward = flat(direction)
	local side = forward:Cross(UP)
	local loose = side * either()
	local way = slide or (loose * 0.9 + UP * 0.6 - forward * 0.15).Unit
	local h = Fx.holder(cast, "Clash", at, way)
	local under = Surfaces.ground(group, at)
	local wet = under ~= nil and (under.Material == Enum.Material.Water or under.Instance:GetAttribute("AsuraStepSurface") == "Water")
	local drawn, along = meet(cast, at, way, if under then under.Position.Y + 0.12 else nil, wet)
	if not drawn then Sparks.core(h, at, way) end
	-- One lamp between the blades, one behind his head that draws his edge. Both go by where his head is, so that it always gets the same little light and keeps
	-- its own shading: 0.24 to 0.42 in 520 recorded meetings of eight cuts (Player feel, 26 Dec 2026; tools/test_hit_looks.luau). By the two bodies alone it was up to 1.07: near by, or with his head bowed into a cut.
	local reach = Vector3.new(direction.X, 0, direction.Z)
	local head = face or at + forward * math.max(reach.Magnitude - MEETS, 2.5) + UP * 0.5
	Fx.glow(cast, h, WARM, math.clamp((head - at).Magnitude * 1.3, 2, 9), 2.6, 0.02, 0.2)
	Fx.glow(cast, Fx.holder(cast, "Edge", head + forward * 4.6 + UP * 0.6), WARM, 7.5, 1.6, 0.03, 0.2)
	if drawn then coals(cast, at, along, side); return end
	Sparks.throw(at, way, 64, 72, 1.4, if under then under.Position.Y + 0.04 else at.Y - 20, wet)
	if wet and under then -- the shock goes through both and out at their feet: two torn throws of water, one heavier than the other, never a ring
		for n = -1, 1, 2 do
			local from = Vector3.new(at.X, under.Position.Y + 0.1, at.Z) + forward * 3 * n + loose * 0.8 * n
			Fx.burst(Fx.holder(cast, "Kick", from, (forward * n * 0.8 + UP * 1.1 + loose * 0.5).Unit), if n > 0 then 26 else 15, { Texture = TEX.Streak, Color = ColorSequence.new(rgb(214, 228, 230)), LightEmission = 0.45, LightInfluence = 0.35,
				Orientation = Enum.ParticleOrientation.VelocityParallel, Size = seq({ { 0, 0.7, 0.35 }, { 0.5, 0.55, 0.3 }, { 1, 0.15 } }), Squash = NumberSequence.new(0.5), Transparency = seq({ { 0, 0.15 }, { 0.6, 0.4 }, { 1, 1 } }),
				Lifetime = range(0.25, 0.6), Speed = if n > 0 then range(9, 27) else range(6, 19), Acceleration = Vector3.new(0, -58, 0), SpreadAngle = Vector2.new(30, 22) })
		end
	end
	-- gold leaf shaken off the steel, slower than any spark: it turns, catches the light and is what stays a moment
	Fx.burst(Fx.holder(cast, "Leaf", at, (way + UP * 0.5).Unit), 9, { Texture = TEX.Burst, Color = ColorSequence.new(rgb(255, 206, 122), DULL), LightEmission = 0.7, LightInfluence = 0.2,
		Size = seq({ { 0, 0.2, 0.1 }, { 0.2, 0.65, 0.32 }, { 1, 0.25, 0.12 } }), Squash = NumberSequence.new(1.1), Transparency = seq({ { 0, 0 }, { 0.65, 0.2 }, { 1, 1 } }),
		Lifetime = range(0.4, 0.9), Speed = range(4, 17), Drag = 4.2, SpreadAngle = Vector2.new(48, 48), RotSpeed = range(-420, 420), Acceleration = Vector3.new(0, -7, 0) })
end

-- Impact frames (decided 24 Dec 2026): for the few pictures in which a great blow lands the world is
-- gone, and only the two bodies and the torn lines of the force are left. Off until they are filmed and rated (AsuraImpactFrames), and none at
-- all with "Reduced flashes". Everything hangs on one part in front of the camera, and the bodies show through it as flat shapes, so whoever
-- strikes never goes out of sight. Each picture: seconds, dark ground or pale, the whole screen or only round the blow.
local PICTURES: { [string]: { { any } } } = {
	Parry = { { 0.05, true, false } },
	Heavy = { { 0.07, true, false } },
	Great = { { 0.05, true, true }, { 0.07, false, true }, { 0.06, true, true } },
}
local VOID, REACH = rgb(9, 7, 11), 2 -- studs from the eye to the drawing
local BEHIND = CFrame.new(0, 0, -REACH - 0.05) -- and the ground it is drawn on just behind it
-- Torn strokes along the force, in half heights of the screen: how far beside the blow, from where, to where, how wide, how bowed.
local WHOLE = { { 0.04, -0.6, 3.4, 0.4, 0.1 }, { -0.3, -1.7, 2.3, 0.13, -0.05 }, { 0.38, -0.2, 2.7, 0.2, 0.16 }, { 0.66, 0.5, 3.2, 0.07, 0.1 }, { -0.6, -2.5, 1.3, 0.24, -0.12 },
	{ -0.95, -0.9, 2.9, 0.06, -0.1 }, { 1.05, -2.1, 1.7, 0.17, 0.2 }, { -1.4, -1.3, 2.5, 0.33, -0.2 }, { 1.6, -0.5, 2.7, 0.27, 0.2 } }
-- The same round a blow, in its own size: first the torn dark that takes the place of the world, then what is torn out of it.
local DARK = { { 0.02, -1.5, 1.9, 1.05, 0.1 }, { 0.42, -0.9, 1.4, 0.7, 0.2 }, { -0.45, -1.2, 1, 0.75, -0.2 } }
local TORN = { { 0.03, -0.9, 2.1, 0.17, 0.06 }, { -0.2, -0.4, 1.3, 0.07, -0.08 }, { 0.24, -0.1, 1.6, 0.09, 0.14 }, { -0.36, -1.1, 0.4, 0.05, -0.1 }, { 0.5, 0.3, 1.5, 0.05, 0.12 } }
function Hits.frames(kind: string, at: Vector3, force: Vector3, one: Model?, two: Model?)
	local camera, set = Workspace.CurrentCamera, PICTURES[kind]
	if Workspace:GetAttribute("AsuraImpactFrames") ~= true or Comfort.reducedFlashes() or not camera or not Fx.arrived(TEX.Streak) then return end
	local eye = camera.CFrame
	local here = eye:PointToObjectSpace(at)
	if here.Z > -REACH then return end -- beside or behind the player's view
	local tall = REACH * math.tan(math.rad(camera.FieldOfView) / 2)
	local blow = Vector2.new(here.X, here.Y) * (REACH / -here.Z)
	local ahead = eye:VectorToObjectSpace(force)
	local way = Vector2.new(ahead.X, ahead.Y)
	-- a blow straight into the picture has no way across it: then it tears up and to one side. Never level, never upright: no line of the drawing is a bar
	way = if way.Magnitude > 0.3 then way.Unit else Vector2.new(either() * 0.85, 0.5).Unit
	if math.min(math.abs(way.X), math.abs(way.Y)) < 0.2 then way = (way + Vector2.new(-way.Y, way.X) * 0.35 * either()).Unit end
	local size = math.clamp(6 * REACH / -here.Z, tall * 0.16, tall * 0.42)
	local cast = alone(Workspace, "ImpactFrames", 1)
	local sheet: Part? = nil -- one for each picture: it holds the strokes, and is the ground itself where the whole screen goes
	-- `strokes` through the blow along `line`, each leaning away from it a little more the further beside it runs
	local function tear(strokes: { { number } }, line: Vector2, scale: number, color: Color3, second: Color3, depth: number)
		for _, s in strokes do
			local lean = math.rad(s[1] * 9 + between(-3, 3))
			local along = Vector2.new(line.X * math.cos(lean) - line.Y * math.sin(lean), line.X * math.sin(lean) + line.Y * math.cos(lean))
			local across = Vector2.new(-along.Y, along.X)
			local function on(far: number, aside: number): Vector3
				local p = blow + (along * far + across * (s[1] + aside)) * scale
				return eye:PointToWorldSpace(Vector3.new(p.X, p.Y, -REACH))
			end
			local reach = s[3] * between(0.85, 1.1)
			local from, to, bow = on(s[2], 0), on(reach, 0), on((s[2] + reach) / 2, s[5])
			local look = { LightEmission = 0, ZOffset = depth, Segments = 8 }
			local a = Fx.strip(sheet :: any, "Tear", TEX.Streak, ColorSequence.new(color:Lerp(second, 0.35), color), look)
			local b = Fx.strip(sheet :: any, "Tear", TEX.Streak, ColorSequence.new(color, second), look)
			Fx.lens(a, b, from, to, (bow - from).Unit, (to - bow).Unit, eye.LookVector, (to - from).Magnitude * 0.3, s[4] * scale * between(0.8, 1.2), 1)
		end
	end
	local function draw(picture: { any }): boolean
		if sheet then sheet:Destroy() end
		if not Comfort.mayFlash() then return false end -- three of these in a second at most, everybody's together
		local dark, whole = picture[2], picture[3]
		local group = Kit.part(cast.Bag.Folder, "Sheet", if dark then VOID else BONE, if whole then Vector3.new(tall * 8, tall * 3, 0.01) else Vector3.one * 0.01, eye * BEHIND)
		group.Transparency, sheet = if whole then 0 else 1, group
		if whole then
			tear(WHOLE, way, tall, if dark then BONE else VOID, if dark then EMBER else ASH, 0.1)
		else
			tear(DARK, way, size, VOID, ASH, 0)
			tear(TORN, way, size, BONE, if kind == "Parry" then GOLD else EMBER, 0.1)
			if kind == "Parry" then tear({ { 0.02, -0.7, 1.2, 0.1, 0.1 } }, Vector2.new(-way.Y, way.X), size, BONE, GOLD, 0.12) end -- his blade, crossed
		end
		for _, body in { one or false, two or false } :: { any } do
			if not body then continue end
			local shape = Instance.new("Highlight")
			shape.FillColor, shape.FillTransparency, shape.OutlineTransparency = if dark then BONE else VOID, 0, 1
			shape.DepthMode, shape.Adornee, shape.Parent = Enum.HighlightDepthMode.AlwaysOnTop, body, group
		end
		group.CFrame = camera.CFrame * BEHIND
		return true
	end
	if not draw(set[1]) then return Kit.clean(cast.Trove) end
	local number, since, seen = 1, 0, false
	Kit.add(cast.Trove, RunService.RenderStepped:Connect(function(dt: number)
		if sheet then sheet.CFrame = camera.CFrame * BEHIND end
		if not seen then seen = true; return end -- each picture is on the screen at least once, however slow the PC
		since += dt
		if since < set[number][1] then return end
		number, since = number + 1, 0
		if not set[number] or not draw(set[number]) then Kit.clean(cast.Trove) end
	end))
end

-- An ordinary foe's blow on the ground, out to `radius`: the floor breaks away from him, mostly toward the player. Skarn's
-- landing and tail use it too, with their own `glow` in the cracks.
function Hits.ground(parent: Instance, at: Vector3, toward: Vector3, radius: number, glow: Color3?)
	local cast = alone(parent, "GroundLook", 3)
	Impacts.breakGround(cast, at, Fx.turn(flat(toward), between(-35, 35)), radius, glow or rgb(226, 120, 58), DUST)
end

local function surging(cast: any, at: Vector3, size: number, hot: Color3, hue: Color3, dark: Color3)
	local lean = Fx.turn(Vector3.zAxis, between(0, 360))
	Impacts.breakGround(cast, at, lean, size, hue, dark)
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "Surge", floor, (UP + lean * 0.4).Unit)
	breath(h, 14, dark:Lerp(Color3.new(), 0.25), size * 0.7, size * 3.2, 30, 0.55)
	slivers(h, 26, hot, hue, size * 4, 38, 1.2)
	for n = 1, 5 do -- tongues of torn air climbing him, tallest on the leaning side
		local out = Fx.turn(lean, (n - 2) * 47 + between(-16, 16))
		local tall = size * (1.15 - 0.17 * n) * between(0.85, 1.1)
		local foot = floor + out * size * between(0.12, 0.26)
		local s = Fx.strip(h, "Tongue", TEX.Streak, ColorSequence.new(hue:Lerp(Color3.new(), 0.35), hot), { Segments = 12, LightEmission = 0.7 })
		local late = n * 0.05
		Fx.drive(cast, 0.7 + late, function(k)
			local t = math.clamp((k * (0.7 + late) - late) / 0.7, 0, 1)
			local up = 1 - (1 - math.min(1, t * 2.4)) ^ 2
			Fx.bend(s, foot, foot + (UP * tall + out * tall * 0.3) * math.max(up, 0.03), (UP + out).Unit, (UP - out * 0.7).Unit, UP:Cross(out).Unit, tall * 0.35 * up)
			s.Beam.Width0, s.Beam.Width1 = size * 0.16 * (1 - t * 0.5), size * 0.03
			Fx.show(s, 0.85 * math.min(1, t * 5) * (1 - t * t), 0.7, 1)
		end)
	end
end

-- A boss's rage: the floor gives under him and dark wind goes up round him, one side first. `own`: his own colour, if he has one.
function Hits.surge(ctx: any, at: Vector3, span: number, own: Color3?)
	local group = ctx:Group("SurgeLook", 2.4)
	if group then surging(casting(group, 2.3), at, math.clamp(span, 6, 18), if own then own:Lerp(BONE, 0.6) else rgb(255, 160, 112), own or CRIMSON, if own then own:Lerp(rgb(22, 18, 20), 0.8) else rgb(58, 34, 34)) end
end

-- The moment a boss takes a new form: the same, in his own colour and to his size, and the air tears open behind him.
function Hits.turning(parent: Instance, at: Vector3, span: number, tone: Color3)
	local cast = alone(parent, "TurningLook", 2.4)
	local size = math.clamp(span, 8, 24)
	surging(cast, at, size, tone:Lerp(BONE, 0.6), tone, tone:Lerp(rgb(22, 18, 20), 0.8))
	local main = Fx.turn(Vector3.zAxis, between(0, 360))
	local leans = (UP + main * between(0.3, 0.7)).Unit
	local across = leans:Cross(main:Cross(UP)).Unit
	tornAir(cast, Fx.holder(cast, "Turning", at, leans), at + UP * size * 0.35, leans, across, { { -20, 74, size, size * 0.13 }, { 70, 38, size * 0.7, size * 0.06 }, { -66, 30, size * 0.85, size * 0.09 } }, { BONE, tone, tone }, { tone, tone, tone })
end

-- A bullet jump: the air is torn off him backwards and to one side in long uneven rags; `at` is his feet. `dodge`: a short, low
-- wake of three, and no dust of its own (GroundFx kicks up the ground he is really on).
function Hits.launch(parent: Instance, at: Vector3, forward: Vector3, dodge: boolean?)
	local cast = alone(parent, "LaunchLook", 0.9)
	local back, turn = -flat(forward), either()
	local pale, thin = rgb(214, 232, 236), rgb(120, 146, 156)
	local h = Fx.holder(cast, "Launch", at, (back + UP * 0.35).Unit)
	for n = 1, if dodge then 3 else Fx.count(8) do
		local out = Fx.turn(back, turn * (if n % 4 == 0 then -1 else 1) * (if dodge then between(-6, 14) * n else between(4, 105)))
		local long, wide, rise = between(2.2, 4.4) * (if n == 1 then 2.5 elseif n == 2 then 1.6 else 1), between(0.6, 1.2) * (if n == 1 then 3 elseif n == 2 then 1.8 else 1), between(0.05, 0.5)
		local s = Fx.strip(h, "Rag", if n % 3 == 0 then TEX.Smoke else TEX.Streak, ColorSequence.new(pale, thin), { Segments = 8, LightEmission = 0.3 })
		Fx.drive(cast, between(0.28, 0.5) * (if n == 1 then 1.3 else 1), function(k)
			local gone = 1 - (1 - k) ^ 2
			local from = at + out * (0.8 + gone * long * 0.9) + UP * rise * k * 2
			Fx.bend(s, from, from + (out + UP * rise * 0.5).Unit * long * math.max(0.05, math.min(1, k * 4)), Fx.turn(out, turn * 24), Fx.turn(out, -turn * 30), UP, long * 0.34)
			s.Beam.Width0, s.Beam.Width1 = wide * 0.4, wide * (1 - k * 0.6)
			Fx.show(s, (if dodge then 0.45 else 0.8) * (1 - k * k), 1, 1)
		end)
	end
	if dodge then return end
	breath(h, 13, DUST, 5.2, 34, 30, 0.6)
	breath(Fx.holder(cast, "Kick", at, Fx.turn(back, turn * 62)), 5, DUST, 3.4, 20, 16, 0.5)
end

-- The safe part of a dodge, for just as long as nothing can touch him: he comes apart into pale torn mist, limb by limb, and is
-- whole again as it stops. The stretch he crossed untouchable hangs behind him for a moment; a worn-out dodge leaves none.
local SLIPS = { { "UpperTorso", 1.5, 60 }, { "Head", 0.8, 24 }, { "LowerTorso", 1, 34 }, { "RightUpperLeg", 0.85, 30 }, { "LeftLowerArm", 0.6, 22 } }
function Hits.slip(parent: Instance, model: Model, root: BasePart, seconds: number)
	if seconds <= 0 then return end
	local cast = alone(parent, "SlipLook", seconds + 0.6)
	local live = {}
	for n, limb in SLIPS do
		local part = model:FindFirstChild(limb[1] :: string)
		local own = part ~= nil and part:IsA("BasePart")
		if n > 1 and not own then continue end -- a body without these limbs slips at its middle
		local at = Kit.attach(cast.Trove, if own then part :: BasePart else root, Vector3.zero, "Slip")
		local size = (limb[2] :: number) * math.clamp(root.Size.Y / 2, 0.8, 3)
		table.insert(live, { E = Fx.burst(at, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(214, 238, 244), rgb(70, 112, 134)), LightEmission = 0.45, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size, size * 0.4), NumberSequenceKeypoint.new(1, size * 2.1, size * 0.7) }),
			Squash = NumberSequence.new(between(0.3, 0.9)), Orientation = ALONG, Rotation = range(-20, 20), Transparency = seq({ { 0, 0.25 }, { 0.4, 0.5 }, { 1, 1 } }), Lifetime = range(0.16, 0.42), Speed = range(0.5, 3), SpreadAngle = Vector2.new(180, 180), VelocityInheritance = 0.3, Drag = 3 }), Rate = (limb[3] :: number) * 1.6 })
		if n % 2 == 1 then
			table.insert(live, { E = Fx.burst(at, 0, { Texture = TEX.Spark, Color = ColorSequence.new(BONE, COBALT), Orientation = ALONG, Rotation = range(0), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5, 0.35), NumberSequenceKeypoint.new(1, 0.05) }), Transparency = Fx.HOT,
				Lifetime = range(0.12, 0.34), Speed = range(2, 9), SpreadAngle = Vector2.new(180, 180) }), Rate = (limb[3] :: number) * 0.7 })
		end
	end
	for _, l in live do l.E.Rate = Fx.count(math.ceil(l.Rate)) end
	Kit.after(cast.Trove, seconds, function() for _, l in live do l.E.Enabled = false end end)
end

-- What a dead foe gives up: a few gold sparks that climb after one another on a crooked draught, no ball.
function Hits.essence(parent: Instance, at: Vector3, tone: Color3)
	local cast = alone(parent, "EssenceLook", 1.9)
	local h = Fx.holder(cast, "Essence", at, UP)
	local sway = Fx.turn(Vector3.zAxis, between(0, 360))
	local sparks = Fx.burst(h, 0, { Texture = TEX.Spark, Color = ColorSequence.new(tone:Lerp(BONE, 0.5), tone), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1, 0.55), NumberSequenceKeypoint.new(1, 0.05) }),
		Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.25, 0.7), Speed = range(1, 6), Drag = 1.5, SpreadAngle = Vector2.new(28, 28) })
	local haze = Fx.burst(h, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(tone), LightEmission = 0.35, Size = seq({ { 0, 0.8 }, { 0.4, 2.6 }, { 1, 3.2 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.5 }, { 1, 1 } }),
		Lifetime = range(0.4, 0.8), Speed = range(0.5, 2), SpreadAngle = Vector2.new(20, 20), RotSpeed = range(-60, 60) })
	sparks.Rate, haze.Rate = Fx.count(48), Fx.count(22)
	Fx.glow(cast, h, tone, 10, 2, nil, 0.8)
	Fx.drive(cast, 1.1, function(k)
		h.Position = at + UP * 5 * (1 - (1 - k) ^ 2) + sway * math.sin(k * 7) * 0.7 * k
		sparks.Enabled, haze.Enabled = k < 0.75, k < 0.6
	end)
end

-- A signature finisher on a broken stance: gold light rips along the floor and the air goes with it, furthest on one side.
function Hits.finisher(parent: Instance, at: Vector3, radius: number)
	local cast = alone(parent, "FinisherLook", 3)
	local main = Fx.turn(Vector3.zAxis, between(0, 360))
	Impacts.breakGround(cast, at, main, radius * 0.6, GOLD, DUST)
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "Finisher", floor + UP, (main * 0.7 + UP).Unit)
	tornAir(cast, h, floor + UP * 0.7, main, UP:Cross(main), { { -34, 82, radius, 2.4 }, { 62, 40, radius * 0.72, 1.2 }, { -88, 34, radius * 0.86, 1.6 }, { 140, 26, radius * 0.5, 0.8 }, { -12, 30, radius * 0.6, 1 } }, { BONE, GOLD, GOLD, GOLD, BONE }, { GOLD, EMBER, EMBER, EMBER, GOLD }, 2)
	slivers(h, 34, BONE, GOLD, 64, 40, 1.4)
end

-- Shen's outer robe torn off him: rags of it, not squares, blown out to one side with the qi that tore it.
function Hits.tatters(parent: Instance, at: Vector3, cloth: { Color3 }, tone: Color3)
	local cast = alone(parent, "TatterLook", 2.4)
	local lean = (Fx.turn(Vector3.zAxis, between(0, 360)) + UP * 0.5).Unit
	local h = Fx.holder(cast, "Tatters", at, lean, Vector3.new(2, 3, 2))
	for n, color in cloth do
		Fx.burst(h, if n == 1 then 14 else 8, { Texture = TEX.Leaf, Color = ColorSequence.new(color), LightEmission = 0, LightInfluence = 1, Squash = seq({ { 0, -0.6 }, { 0.5, 0.5 }, { 1, -0.4 } }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9, 0.5), NumberSequenceKeypoint.new(1, 0.7, 0.4) }), Transparency = seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }),
			Lifetime = range(0.7, 1.7), Speed = range(6, 34), Drag = 2.6, SpreadAngle = Vector2.new(75, 75), RotSpeed = range(-260, 260), Acceleration = Vector3.new(0, -11, 0) })
	end
	local aside = lean:Cross(UP).Unit -- two rips at odds with each other; one long one read as a bar
	gash(cast, h, at, (lean + UP * 0.6).Unit, (aside + UP * 0.8).Unit, 8.5, 2.6, tone, BONE, 0.4)
	gash(cast, h, at + aside * 0.8, (aside - UP * 0.35 + lean * 0.3).Unit, UP, 4.2, 1.5, tone, BONE, 0.3)
	breath(h, 12, tone:Lerp(rgb(20, 12, 14), 0.7), 6, 34, 48, 0.6)
	slivers(h, 20, BONE, tone, 52, 50, 1.1)
end

-- A hand closing on its victim: three rakes of light of unequal length, the middle one deepest.
function Hits.snatch(parent: Instance, at: Vector3, tone: Color3)
	local cast = alone(parent, "SnatchLook", 0.6)
	local way = (UP + Fx.turn(Vector3.zAxis, between(0, 360)) * 0.5).Unit
	local bow = way:Cross(Fx.turn(Vector3.xAxis, between(0, 360))).Unit
	local h = Fx.holder(cast, "Snatch", at, way)
	for n, long in { 1.9, 3.1, 1.3 } do
		local rake = (way + bow * (n - 2) * 0.22).Unit
		gash(cast, h, at + bow * (n - 2) * between(0.35, 0.6), rake, (bow - rake * bow:Dot(rake)).Unit, long, long * 0.16, tone, BONE, 0.16 + n * 0.03)
	end
end

-- Where a boss leaves or arrives by stepping through the air: smoke of him torn off to one side, no ball and no box.
function Hits.vanish(parent: Instance, at: Vector3, span: number, tone: Color3)
	local cast = alone(parent, "VanishLook", 1.2)
	local lean = Fx.turn(Vector3.zAxis, between(0, 360))
	local h = Fx.holder(cast, "Vanish", at, (lean + UP * 0.8).Unit, Vector3.new(1.6, span * 0.55, 1.6))
	breath(h, 12, tone:Lerp(rgb(18, 14, 18), 0.7), span * 0.55, span * 2, 34, 0.7)
	slivers(h, 14, BONE:Lerp(tone, 0.3), tone, span * 3.4, 40, 0.9)
	gash(cast, h, at, (UP + lean * 0.35).Unit, lean:Cross(UP).Unit, span * 1.2, span * 0.12, tone, BONE, 0.4)
end

-- A strip of night torn in the air: tall, crooked, fattest below its middle, hot along one lip only. `opening`: it splits slowly over
-- `seconds` where someone is about to step out, then closes by itself. Otherwise it is wide at once and snaps shut, dragging its rags in.
function Hits.rift(parent: Instance, at: Vector3, span: number, tone: Color3, seconds: number, opening: boolean)
	local camera = Workspace.CurrentCamera
	local life = if opening then seconds / 0.8 else seconds
	local cast = alone(parent, "RiftLook", life + 0.1)
	local side = flat(camera.CFrame.RightVector) * either()
	local h = Fx.holder(cast, "Rift", at)
	local spine, night = {}, rgb(5, 3, 8)
	for n, y in { -0.5, -0.24, 0.1, 0.42, 0.74 } do
		spine[n] = at + UP * span * y + side * span * (({ 0.04, -0.08, 0.05, -0.02, 0.15 })[n] + between(-0.02, 0.02))
	end
	local girth = { 0.03, 0.3, 0.4, 0.17, 0 }
	local function open(k: number): number
		if opening then return if k < 0.8 then 0.36 * (k / 0.8) ^ 2 else 0.36 * (1 - (k - 0.8) / 0.2) end
		return if k < 0.12 then 0.45 + 0.55 * k / 0.12 else (1 - (k - 0.12) / 0.88) ^ 1.7
	end
	for n = 1, 4 do
		local dark, deep = Fx.strip(h, "Night", TEX.Smoke, ColorSequence.new(night), { LightEmission = 0, ZOffset = 0.2 }), Fx.strip(h, "Deep", TEX.Band, ColorSequence.new(night), { LightEmission = 0, ZOffset = 0.3 })
		local lip = Fx.strip(h, "Lip", TEX.Streak, ColorSequence.new(BONE:Lerp(tone, if n == 2 then 0.35 else 0.75), tone), { LightEmission = 0.8, ZOffset = 0.4 })
		local a, b, w0, w1 = spine[n], spine[n + 1], girth[n] * span, girth[n + 1] * span
		Fx.drive(cast, life, function(k)
			local o = open(k)
			Fx.span(dark, a, b, w0 * o * 1.7, w1 * o * 1.7); Fx.show(dark, math.min(1, o * 5), if n == 1 then 1 else nil, if n == 4 then 1 else nil)
			Fx.span(deep, a, b, w0 * o, w1 * o); Fx.show(deep, math.min(1, o * 5), if n == 1 then 1 else nil, if n == 4 then 1 else nil)
			Fx.span(lip, a + side * w0 * o * 0.42, b + side * w1 * o * 0.42, span * 0.05, span * (if n == 2 then 0.1 else 0.045))
			Fx.show(lip, math.min(1, o * 3) * (if n == 4 then 0.45 else 0.8), if n == 1 then 1 else 0.3, if n == 4 then 1 else 0.3)
		end)
	end
	for n = 1, Fx.count(6) do -- rags of the air hooked out from its lips, most of them on the hot side
		local way = side * (if n % 3 == 0 then -1 else 1)
		local root = spine[2]:Lerp(spine[4], between(0, 1))
		local long, lift = span * between(0.16, 0.4) * (if n == 1 then 1.7 else 1), between(-0.5, 0.9)
		local rag = Fx.strip(h, "Rag", TEX.Smoke, ColorSequence.new(night, tone:Lerp(night, 0.45)), { Segments = 8, LightEmission = 0.05, ZOffset = 0.25 })
		Fx.drive(cast, life, function(k)
			local o = open(k)
			local out = (way + UP * lift).Unit
			Fx.bend(rag, root, root + out * long * math.max(0.05, o), way, (UP * lift - way * 0.4).Unit, way:Cross(UP).Unit, long * 0.3 * o)
			rag.Beam.Width0, rag.Beam.Width1 = long * 0.5 * o, long * 0.1
			Fx.show(rag, 0.85 * math.min(1, o * 3), nil, 1)
		end)
	end
	if not opening then
		breath(Fx.holder(cast, "Spill", at - UP * span * 0.4, (side + UP * 0.25).Unit), 7, tone:Lerp(night, 0.8), span * 0.3, span * 1.6, 26, 0.6)
		slivers(h, 9, BONE:Lerp(tone, 0.5), tone, span * 2, 60, 0.7)
	end
end

-- What has been eating at a body breaks out of it (BleedProc): one long rope of embers and dark smoke and two lesser ones thrown off to
-- a side, falling, and the soot each leaves on the floor, with a glow in it that is soon out.
function Hits.bleed(parent: Instance, at: Vector3, direction: Vector3, body: Instance?)
	local cast = alone(parent, "BleedLook", 3)
	cast.Entity.Model = body -- the floor is under them, not their own shoulder
	local away, turn = flat(direction), either()
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "Break", at, (Fx.turn(away, turn * 74) + UP * 0.5).Unit)
	for n, jet in { { 74, 5.6, 1.5, 0 }, { 118, 3.1, 0.8, 0.07 }, { -82, 2.4, 0.55, 0.13 } } do -- to the sides: straight behind, the body hid them
		local way = Fx.turn(away, turn * jet[1] + between(-10, 10))
		local far, wide = jet[2] * between(0.85, 1.2), jet[3]
		local land = Vector3.new(at.X, floor.Y, at.Z) + way * far
		local stream = Fx.strip(h, "Jet", TEX.Band, ColorSequence.new(rgb(236, 132, 62), ASH), { Segments = 12, LightEmission = 0.5, LightInfluence = 0.5 })
		Fx.drive(cast, 0.5 + jet[4], function(k)
			local t = math.max(0, k * (0.5 + jet[4]) - jet[4]) / 0.5
			local head, tail = 1 - (1 - math.min(1, t * 2.2)) ^ 2, math.max(0, t * 1.5 - 0.5) -- it leaves the body, then its tail follows it down
			local function on(x: number): Vector3 return at:Lerp(land, x) + UP * far * 0.9 * x * (1 - x) end
			Fx.bend(stream, on(tail), on(math.max(tail + 0.02, head)), (way + UP * (0.9 - 1.8 * tail)).Unit, (way + UP * (0.9 - 1.8 * head) - UP * 0.4).Unit, way:Cross(UP).Unit, far * 0.3 * math.max(0, head - tail))
			stream.Beam.Width0, stream.Beam.Width1 = wide * (1 - k * 0.6), wide * 0.35
			Fx.show(stream, if t > 0 then 0.95 else 0, if tail > 0 then 0.9 else 0.2, 0.9)
		end)
		Kit.after(cast.Trove, jet[4] + 0.2, function()
			for i = 1, if n == 1 then 3 else 1 do
				local size = far * (if i == 1 then 0.5 else between(0.15, 0.3))
				local spot = Fx.holder(cast, "Soot", land + way * (i - 1) * between(0.5, 1.1) + UP * i * 0.006)
				Fx.mark(spot, TEX.Smoke, rgb(20, 17, 19), seq({ { 0, size * 0.5 }, { 0.1, size }, { 1, size * 1.1 } }), 2.3, seq({ { 0, 0.5 }, { 0.6, 0.45 }, { 1, 1 } }))
				Fx.mark(spot, TEX.Fire, EMBER, seq({ { 0, size * 0.5 }, { 1, size * 0.3 } }), 0.8, seq({ { 0, 0.45 }, { 1, 1 } }), 0.5)
			end
		end)
	end
	husk(h, 26, 26, 34, 0.9)
end

-- A body on fire for as long as the server says (BurnUntil; BurnStacks feeds it): it has caught in three places of its own
-- sizes, soot comes off them and embers let go. A body without these limbs burns at its middle.
local CAUGHT = { { "UpperTorso", Vector3.new(0.45, 0.35, 0.35), 1 }, { "RightUpperLeg", Vector3.new(-0.2, 0.1, 0.3), 0.62 }, { "LeftLowerArm", Vector3.zero, 0.42 } }
local alight: { [Model]: any } = {}
local crackling = 0 -- bodies heard burning; three at most, since a looped sound is never cut from the voice pool
local function burn(model: Model, root: BasePart, audio: any)
	local cast: any = { Trove = Kit.trove() }
	alight[model] = cast
	Kit.add(cast.Trove, function() if alight[model] == cast then alight[model] = nil end end)
	Kit.add(cast.Trove, model.Destroying:Connect(function() Kit.clean(cast.Trove) end))
	local sound: Sound? = if audio and crackling < 3 then audio.play("VesperTorch", root, 0.22, true, 1.2) else nil
	if sound then
		crackling += 1
		sound.RollOffMinDistance, sound.RollOffMaxDistance = 5, 45
		Kit.add(cast.Trove, function() crackling -= 1; audio.stop(sound) end)
	end
	local big = math.clamp(root.Size.Y / 2, 0.8, 3.5)
	local fires: { { E: ParticleEmitter, Rate: number } } = {}
	for n, c in CAUGHT do
		local limb = model:FindFirstChild(c[1] :: string)
		local own = limb ~= nil and limb:IsA("BasePart")
		local at = Kit.attach(cast.Trove, if own then limb :: BasePart else root, if own then c[2] :: Vector3 else Vector3.new(n * 0.9 - 1.7, 1.2 - n * 0.7, 0.3) * big, "Alight")
		local size = (c[3] :: number) * big
		local function feed(rate: number, props: { [string]: any })
			props.EmissionDirection = Enum.NormalId.Top
			table.insert(fires, { E = Fx.burst(at, 0, props), Rate = rate })
		end
		feed(13, { Texture = TEX.Fire, Color = ColorSequence.new(rgb(255, 206, 150), rgb(170, 34, 20)), LightEmission = 0.55, Rotation = range(-24, 24), RotSpeed = range(-50, 50), Squash = seq({ { 0, 0.3 }, { 1, 1.5 } }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.7, size * 0.3), NumberSequenceKeypoint.new(0.35, size * 1.5, size * 0.6), NumberSequenceKeypoint.new(1, size * 0.2) }),
			Transparency = seq({ { 0, 0.7 }, { 0.2, 0.15 }, { 0.6, 0.4 }, { 1, 1 } }), Lifetime = range(0.25, 0.6), Speed = range(1, 4 * size), SpreadAngle = Vector2.new(24, 24), Acceleration = Vector3.new(0, 9 * big, 0) })
		if n < 3 then
			feed(5, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(44, 30, 28), rgb(16, 13, 14)), LightEmission = 0, LightInfluence = 0.5, Size = seq({ { 0, size * 0.6 }, { 1, size * 2.6 } }), ZOffset = -0.3,
				Transparency = seq({ { 0, 1 }, { 0.3, 0.6 }, { 1, 1 } }), Lifetime = range(0.6, 1.1), Speed = range(2, 5), SpreadAngle = Vector2.new(20, 20), Acceleration = Vector3.new(0, 5, 0), RotSpeed = range(-60, 60) })
			feed(6, { Texture = TEX.Spark, Color = ColorSequence.new(rgb(255, 190, 110), EMBER), Orientation = ALONG, Rotation = range(0), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34, 0.2), NumberSequenceKeypoint.new(1, 0.04) }),
				Transparency = Fx.HOT, Lifetime = range(0.4, 1.1), Speed = range(2, 9), Drag = 1.2, SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, 4, 0) })
		end
	end
	Kit.add(cast.Trove, task.spawn(function()
		while model.Parent and (tonumber(model:GetAttribute("BurnUntil")) or 0) > Workspace:GetServerTimeNow() do
			local fed = 0.75 + 0.25 * math.clamp(tonumber(model:GetAttribute("BurnStacks")) or 1, 1, 5)
			for _, f in fires do f.E.Rate = Fx.count(f.Rate) * fed end
			task.wait(0.15)
		end
		for _, f in fires do f.E.Rate = 0 end
		if sound then sound.Volume = 0 end
		Kit.after(cast.Trove, 1.2, function() Kit.clean(cast.Trove) end)
	end))
end
-- Lights every burning body in reach that is not already alight; asked twice a second. `audio` is SpatialAudio.
function Hits.burns(state: any, own: any, reach: number, audio: any?)
	local now = Workspace:GetServerTimeNow()
	for _, e in state.Entities do
		if e.Model and e.Model.Parent and e.Root and not alight[e.Model] and (tonumber(e.Model:GetAttribute("BurnUntil")) or 0) > now + 0.1
			and (not own or not own.Root or (own.Root.Position - e.Root.Position).Magnitude < reach) then
			local near = not own or not own.Root or (own.Root.Position - e.Root.Position).Magnitude < 45 -- three are heard at most: keep them for bodies in earshot
			burn(e.Model, e.Root, if near then audio else nil)
		end
	end
end

-- What a body shows of its own state. A foe that notices you: dark heat goes up off his shoulders, one side first, his breath
-- bursts out and the grit jumps from his feet.
function Hits.notice(parent: Instance, model: Model, root: BasePart)
	local cast = alone(parent, "NoticeLook", 1.4)
	local size, look = math.clamp(root.Size.Y / 2, 0.8, 3), flat(root.CFrame.LookVector)
	local face = (Kit.head(model) or root).Position
	local first = either()
	for n, side in { first, -first, first * 0.2 } do
		local from = root.Position + root.CFrame.RightVector * side * 1.05 * size + UP * (if n == 3 then 1.9 else 1.05) * size
		local h = Fx.holder(cast, "Hackles", from, (UP + root.CFrame.RightVector * side * 0.55 - look * 0.25).Unit, Vector3.new(0.9, 0.5, 0.3) * size)
		local great = if n == 1 then 1 elseif n == 2 then 0.62 else 0.8
		Kit.after(cast.Trove, (n - 1) * 0.05, function()
			Fx.burst(h, math.ceil(13 * great), { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(168, 44, 32), rgb(34, 16, 18)), LightEmission = 0.25, LightInfluence = 0.3, Orientation = ALONG, Rotation = range(-15, 15), Squash = NumberSequence.new(1.1),
				Size = seq({ { 0, 0.7 * size }, { 0.4, 1.9 * size * great }, { 1, 2.3 * size * great } }), Transparency = seq({ { 0, 0.35 }, { 0.4, 0.5 }, { 1, 1 } }), Lifetime = range(0.35, 0.95), Speed = range(3 * size, 13 * size * great), Drag = 2.6, SpreadAngle = Vector2.new(17, 17) })
			slivers(h, math.ceil(8 * great), rgb(255, 176, 116), CRIMSON, 21 * size, 24, 0.5 * size)
		end)
	end
	breath(Fx.holder(cast, "Breath", face + look * 0.6 * size, (look - UP * 0.25).Unit), 9, rgb(206, 216, 224), 2.6 * size, 13 * size, 17, 0.6)
	local side = Fx.turn(look, first * between(60, 120)) -- the foot he turns on
	breath(Fx.holder(cast, "Heel", root.Position - UP * 2.7 * size + side * 0.7, (side + UP * 0.45).Unit), 14, DUST, 3.6 * size, 21 * size, 34, 0.7)
	slivers(Fx.holder(cast, "Grit", root.Position - UP * 2.6 * size, (side + UP).Unit), 12, rgb(190, 172, 150), rgb(76, 66, 58), 24 * size, 34, 0.42)
end

-- Each foe once as he wakes to a fight, three at a time at most, so a camp stirs man by man. True for each one shown.
local awake: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local FIGHTING = { Alert = true, Engage = true, Combat = true }
function Hits.notices(state: any, own: any, reach: number, parent: Instance, heard: (any) -> ())
	local shown = 0
	for _, e in state.Entities do
		if e.Kind ~= "Enemy" or e.Boss or not e.Model or not e.Root then continue end
		local up = FIGHTING[tostring(e.Model:GetAttribute("AsuraAIMode"))] == true
		if up and awake[e.Model] == false and (e.Root.Position - own.Root.Position).Magnitude < reach then
			if shown == 3 then continue end -- the next look takes him
			shown += 1
			Hits.notice(parent, e.Model, e.Root)
			heard(e)
		end
		awake[e.Model] = up
	end
end

-- Out of breath: three ragged breaths, each weaker and later than the last; the strength runs off him as pale mist and sweat.
function Hits.winded(parent: Instance, model: Model, root: BasePart)
	local cast = alone(parent, "WindedLook", 2.4)
	local size = math.clamp(root.Size.Y / 2, 0.8, 3)
	local side = either()
	local function head(): Vector3 return (Kit.head(model) or root).Position end
	slivers(Fx.holder(cast, "Sweat", head(), (UP + Fx.turn(Vector3.zAxis, between(0, 360)) * 0.6).Unit), 18, rgb(214, 228, 236), rgb(104, 122, 134), 19 * size, 62, 0.55)
	local pour = Fx.holder(cast, "Spent", root.Position, -UP, Vector3.new(2.6, 0.6, 1.4) * size) -- off his shoulders and down
	local mist = Fx.burst(pour, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(176, 196, 208), rgb(70, 84, 96)), LightEmission = 0.15, LightInfluence = 0.6, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(0.8),
		Size = seq({ { 0, 0.6 * size }, { 1, 1.7 * size } }), Transparency = seq({ { 0, 0.55 }, { 0.4, 0.66 }, { 1, 1 } }), Lifetime = range(0.4, 0.9), Speed = range(1, 6 * size), SpreadAngle = Vector2.new(20, 20) })
	Fx.drive(cast, 1.3, function(k)
		if root.Parent then pour.CFrame = CFrame.lookAt(root.Position + UP * 0.9 * size + root.CFrame.RightVector * side * 0.5 * size, root.Position - UP * 9, root.CFrame.LookVector) end
		mist.Rate = Fx.count(math.ceil(46 * (1 - k) ^ 1.5))
		mist.Enabled = k < 1
	end)
	for n, late in { 0.02, 0.46, 1.02 } do
		Kit.after(cast.Trove, late, function()
			if not root.Parent then return end
			local look = flat(root.CFrame.LookVector)
			breath(Fx.holder(cast, "Gasp", head() + look * 0.6 * size, (look + UP * between(0.7, 1.3) + root.CFrame.RightVector * side * 0.5).Unit), 13 - n * 3, rgb(214, 224, 232), (4.4 - n * 0.8) * size, 12 * size, 17, 0.66 - n * 0.1)
		end)
	end
end

-- A broken stance: it cracks open at one shoulder, then dull gold rags pour off that side for as long as he stands open.
function Hits.opened(parent: Instance, model: Model, root: BasePart, seconds: number, still: () -> boolean)
	local cast = alone(parent, "OpenedLook", seconds + 0.8)
	local size, side = math.clamp(root.Size.Y / 2, 0.8, 3), either()
	local function shoulder(): Vector3 return root.CFrame:PointToWorldSpace(Vector3.new(side * 0.8 * size, 1.1 * size, -0.2)) end
	local out = (root.CFrame.RightVector * side + UP * 0.7).Unit
	local h = Fx.holder(cast, "Opened", shoulder(), out)
	gash(cast, h, shoulder(), Fx.turn(out, 40), UP, 6.5 * size, 1.9 * size, GOLD, BONE, 0.36)
	slivers(h, 22, BONE, EMBER, 34 * size, 44, 0.8)
	breath(h, 9, DUST, 3 * size, 17 * size, 36, 0.5)
	local rags = Fx.burst(h, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(GOLD, rgb(84, 48, 26)), LightEmission = 0.3, LightInfluence = 0.4, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(0.7),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1 * size, 0.4 * size), NumberSequenceKeypoint.new(1, 2.4 * size, 1.1 * size) }), Transparency = seq({ { 0, 0.35 }, { 0.5, 0.6 }, { 1, 1 } }),
		Lifetime = range(0.35, 0.9), Speed = range(1, 6), SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, -15, 0) })
	local embers = Fx.burst(h, 0, { Texture = TEX.Spark, Color = ColorSequence.new(BONE, EMBER), Orientation = ALONG, Rotation = range(0), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8 * size, 0.4), NumberSequenceKeypoint.new(1, 0.1) }),
		Transparency = Fx.HOT, Lifetime = range(0.3, 0.8), Speed = range(3, 14 * size), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, -20, 0) })
	Fx.drive(cast, seconds, function(k)
		local on = k < 0.94 and root.Parent ~= nil and still()
		h.CFrame = CFrame.lookAt(shoulder(), shoulder() + out)
		local gust = 0.6 + 0.4 * math.sin(k * seconds * 7 + math.sin(k * 11)) -- it comes in gulps, not a stream
		rags.Rate, embers.Rate = if on then Fx.count(math.ceil(56 * gust)) else 0, if on then Fx.count(math.ceil(44 * gust)) else 0
	end)
end

-- A body that goes down: the dust it lands in, thrown to one side.
function Hits.fallen(parent: Instance, root: BasePart)
	local cast = alone(parent, "FallenLook", 1.9)
	Kit.after(cast.Trove, 0.5, function()
		if not root.Parent then return end
		local size, way = math.clamp(root.Size.Y / 2, 0.8, 4), flat(root.CFrame.LookVector)
		local at = Fx.floor(cast, root.Position) + way * size
		for _, puff in { { between(-20, 20), 22, 7, 40 }, { between(70, 110), 13, 5, 25 }, { between(-140, -100), 8, 3.4, 15 } } do
			local out = Fx.turn(way, puff[1])
			breath(Fx.holder(cast, "Fall", at, (out + UP * 0.35).Unit), puff[2], DUST, puff[3] * size, puff[4] * size, 24, 0.72)
		end
		slivers(Fx.holder(cast, "Grit", at, (way + UP * 1.3).Unit), 18, rgb(190, 172, 150), rgb(76, 66, 58), 30 * size, 42, 0.5)
	end)
end

-- Health taken back by striking: light drawn out of the foe in two crooked ropes and into you.
function Hits.rally(parent: Instance, from: Vector3, root: BasePart)
	local cast = alone(parent, "RallyLook", 1.2)
	local flank = either()
	for n = 1, 2 do
		local great, late = if n == 1 then 1 else 0.6, (n - 1) * 0.07
		local h = Fx.holder(cast, "Rally", from, UP)
		local bow = Fx.turn(flat(root.Position - from), 90 * (if n == 1 then flank else -flank)) * between(1.6, 2.8) * great + UP * between(0.6, 2)
		local mist = Fx.burst(h, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(226, 138, 66), SOOT), LightEmission = 0.3, LightInfluence = 0.4, Size = seq({ { 0, 1.5 * great }, { 1, 0.4 } }), Transparency = seq({ { 0, 0.25 }, { 1, 1 } }), Lifetime = range(0.16, 0.42), Speed = range(0, 3), SpreadAngle = Vector2.new(180, 180) })
		local drops = Fx.burst(h, 0, { Texture = TEX.Spark, Color = ColorSequence.new(HOT, EMBER), LightEmission = 0.8, Orientation = ALONG, Rotation = range(0), Size = seq({ { 0, 0.7 * great }, { 1, 0.1 } }), Lifetime = range(0.12, 0.36), Speed = range(2, 12), SpreadAngle = Vector2.new(180, 180) })
		mist.Rate, drops.Rate = Fx.count(math.ceil(110 * great)), Fx.count(math.ceil(80 * great))
		Fx.drive(cast, 0.42 + late, function(k)
			local t = math.clamp((k * (0.42 + late) - late) / 0.42, 0, 1) ^ 2 -- slow off the foe, fast home
			h.Position = from:Lerp(if root.Parent then root.Position + UP * 0.6 else from, t) + bow * math.sin(t * math.pi)
			mist.Enabled, drops.Enabled = k < 0.95, k < 0.88
		end)
	end
	Kit.after(cast.Trove, 0.4, function() -- it goes in at the chest
		if root.Parent then slivers(Fx.holder(cast, "Taken", root.Position + UP * 0.6, UP), 9, HOT, EMBER, 13, 70, 0.4) end
	end)
end

-- Anselm's prayer beads. In the air each drags a torn wisp of its colour, kept by the bead itself; where one strikes, the wood
-- bursts and the wisp tears open on the far side.
function Hits.beadWake(bead: BasePart, tone: Color3)
	Fx.burst(bead, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(tone, tone:Lerp(rgb(16, 22, 20), 0.75)), LightEmission = 0.45, LightInfluence = 0.3, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8, 0.3), NumberSequenceKeypoint.new(1, 0.25, 0.15) }),
		Transparency = seq({ { 0, 0.35 }, { 1, 1 } }), Lifetime = range(0.12, 0.42), Speed = range(0, 2.5), SpreadAngle = Vector2.new(180, 180) }).Rate = Fx.count(34)
	Fx.burst(bead, 0, { Texture = TEX.Spark, Color = ColorSequence.new(BONE, tone), Orientation = ALONG, Rotation = range(0), Size = seq({ { 0, 0.4 }, { 1, 0.05 } }), Lifetime = range(0.1, 0.35), Speed = range(2, 8), SpreadAngle = Vector2.new(180, 180) }).Rate = Fx.count(12)
end
function Hits.beadHit(parent: Instance, at: Vector3, from: Vector3, tone: Color3, wood: Color3)
	local cast = alone(parent, "BeadLook", 1)
	local way = if (at - from).Magnitude > 0.1 then (at - from).Unit else Vector3.zAxis
	local side = Fx.turn(flat(way), either() * between(50, 90))
	local h = Fx.holder(cast, "Burst", at, (way * 0.5 + side + UP * 0.5).Unit)
	breath(h, 8, tone:Lerp(rgb(20, 30, 26), 0.35), 2.6, 19, 26, 0.6)
	breath(Fx.holder(cast, "Stray", at, (UP - side * 0.6).Unit), 4, tone:Lerp(BONE, 0.3), 1.5, 11, 24, 0.45)
	slivers(h, 11, wood:Lerp(BONE, 0.35), wood, 30, 44, 0.6)
	slivers(h, 6, BONE, tone, 38, 30, 0.8)
	crackle(cast, h, at, at + (side + UP * between(-0.4, 0.6)).Unit * 3.2, 0.9, tone, 0.2)
end

-- Drust between his two bodies: broken ice stabs up all round him and leans in, a thick dark snow boils up inside until nothing of
-- him shows, and as the new body stands there it is all blown outward. `elapsed` and `cover` are BossEncounterRules.PhaseCover's own
-- seconds: the bodies change between Closed and Open. Called every frame, drawn once.
local encased: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
function Hits.encase(parent: Instance, model: Model, elapsed: number, cover: any)
	if elapsed >= cover.Open or os.clock() < (encased[model] or 0) then return end -- too late to hide anything
	encased[model] = os.clock() + cover.Ends - elapsed + 0.5
	local cast = alone(parent, "EncaseLook", cover.Ends - elapsed + 3.4)
	local bounds, size = model:GetBoundingBox()
	local wide, tall, middle = math.max(size.X, size.Z) / 2, size.Y, bounds.Position
	local floor = Fx.floor(cast, middle)
	local start, closing = between(0, 360), math.max(cover.Closed - elapsed, 0.05)
	for n = 1, 11 do -- no two alike, thickest on one side
		local out = Fx.turn(Vector3.zAxis, start + n * 33 + between(-13, 13))
		local great = if n <= 3 then 1.35 elseif n % 3 == 0 then 0.55 else 0.85
		Kit.after(cast.Trove, closing * 0.75 * (n / 11) ^ 0.8, function()
			local at = floor + out * wide * between(0.7, 1.1)
			Impacts.heave(cast, at, -out, tall * 0.13 * great, between(12, 34), between(3.4, 5.2))
			slivers(Fx.holder(cast, "Chips", at, (UP + out * 0.5).Unit), 7, rgb(226, 238, 246), rgb(120, 60, 80), 42, 36, 0.8)
		end)
	end
	local h = Fx.holder(cast, "Snow", middle, UP, Vector3.new(size.X * 0.85, tall * 0.85, size.Z * 0.85))
	local snow = Fx.burst(h, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(112, 78, 90), rgb(38, 16, 26)), LightEmission = 0, LightInfluence = 0.8, Size = seq({ { 0, tall * 0.34 }, { 0.3, tall * 0.6 }, { 1, tall * 0.7 } }),
		Transparency = seq({ { 0, 1 }, { 0.1, 0 }, { 0.75, 0.05 }, { 1, 1 } }), Lifetime = range(0.32, 0.55), Speed = range(2, 14), SpreadAngle = Vector2.new(60, 60), RotSpeed = range(-120, 120), ZOffset = tall * 0.35 })
	local rime = Fx.burst(h, 0, { Texture = TEX.Spark, Color = ColorSequence.new(rgb(236, 244, 250), rgb(150, 176, 196)), LightEmission = 0.4, Orientation = ALONG, Rotation = range(0), Size = seq({ { 0, 1.3 }, { 1, 0.2 } }), Lifetime = range(0.2, 0.5), Speed = range(16, 52), SpreadAngle = Vector2.new(80, 80), ZOffset = tall * 0.2 })
	local total = cover.Open - elapsed
	Fx.drive(cast, total, function(k)
		local full = math.min(1, k * total / closing)
		snow.Rate, rime.Rate = if k < 1 then math.ceil(70 + 230 * full) else 0, if k < 1 then Fx.count(math.ceil(50 * full)) else 0 -- the snow is never thinned: it hides the change of body
	end)
	Kit.after(cast.Trove, total, function()
		local toward = Fx.turn(Vector3.zAxis, start + 40)
		Impacts.breakGround(cast, floor, toward, math.clamp(wide * 1.3, 9, 20), rgb(206, 48, 66), rgb(150, 160, 170), 1.4)
		for n, off in { 0, 75, 150, 205, 290 } do
			local out = Fx.turn(toward, off + between(-15, 15))
			local great = if n == 1 then 1 else between(0.45, 0.8)
			breath(Fx.holder(cast, "Blown", middle + out * wide * 0.5, (out + UP * between(0.05, 0.5)).Unit), math.ceil(13 * great), rgb(132, 108, 120), tall * 0.55 * great, tall * 5 * great, 20, 0.7)
			slivers(Fx.holder(cast, "Shards", middle, (out + UP * 0.4).Unit), math.ceil(16 * great), rgb(236, 244, 250), rgb(140, 70, 92), 90 * great, 26, 1.7)
		end
	end)
end

-- What he has gained, by the server's cue: a level, his lost essence, ore, or a drink that has done its work.
local GAINS: { [string]: { Hot: Color3, Hue: Color3, Dark: Color3, Size: number, Sound: string?, Loud: number? } } = {
	LevelUp = { Hot = rgb(255, 238, 200), Hue = GOLD, Dark = rgb(104, 66, 30), Size = 1.5, Sound = "GithubSecret", Loud = 0.45 },
	EssenceRecovered = { Hot = BONE, Hue = rgb(214, 176, 104), Dark = rgb(70, 52, 34), Size = 1.1, Sound = "GithubMagic", Loud = 0.35 },
	MaterialFound = { Hot = rgb(226, 238, 255), Hue = rgb(120, 150, 190), Dark = rgb(44, 52, 66), Size = 0.5, Sound = "GithubSpark", Loud = 0.35 },
	HealComplete = { Hot = rgb(255, 240, 214), Hue = rgb(206, 120, 72), Dark = rgb(74, 40, 32), Size = 0.75 }, -- Footsteps sounds it
}
function Hits.gains(kind: string): boolean return GAINS[kind] ~= nil end

-- It is drawn in over the floor from three unequal sides, winds up round him in two ropes, one thick and one thin, and goes in at
-- the chest.
function Hits.gained(parent: Instance, kind: string, root: BasePart, heard: (string, Vector3, number) -> ())
	local g = GAINS[kind]
	if not g then return end
	local cast = alone(parent, "GainLook", 2.4)
	local size, turn, start = g.Size, either(), between(0, 360)
	local function middle(): Vector3 return if root.Parent then root.Position else cast.Bag.Last or Vector3.zero end
	cast.Bag.Last = root.Position
	local floor = Fx.floor(cast, root.Position)
	for n, off in { 0, 130, 215 } do
		local from = floor + Fx.turn(Vector3.zAxis, start + off) * (6.5 - n) * size
		breath(Fx.holder(cast, "Drawn", from, (floor - from).Unit), math.ceil((11 - n * 2) * size), g.Hue:Lerp(g.Dark, 0.4), (3.2 - n * 0.4) * size, 26 * size, 9, 0.5)
		slivers(Fx.holder(cast, "Motes", from, (floor - from).Unit + UP * 0.2), math.ceil(9 * size), g.Hot, g.Hue, 30 * size, 14, 0.6)
	end
	for n = 1, 2 do
		local great, late = if n == 1 then 1 else 0.5, 0.16 + (n - 1) * 0.13
		local h = Fx.holder(cast, "Winding", floor, UP)
		local cloud = Fx.burst(h, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(g.Hue:Lerp(g.Hot, 0.25), g.Dark), LightEmission = 0.4, LightInfluence = 0.3, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(0.8),
			Size = seq({ { 0, 1.1 * great * size }, { 0.4, 2 * great * size }, { 1, 2.4 * great * size } }), Transparency = seq({ { 0, 0.35 }, { 0.5, 0.6 }, { 1, 1 } }), Lifetime = range(0.25, 0.7), Speed = range(1, 6), SpreadAngle = Vector2.new(24, 24), Acceleration = UP * 5 })
		local hot = Fx.burst(h, 0, { Texture = TEX.Spark, Color = ColorSequence.new(g.Hot, g.Hue), Orientation = ALONG, Rotation = range(0), Size = seq({ { 0, 0.75 * great }, { 1, 0.08 } }), Transparency = Fx.HOT, Lifetime = range(0.2, 0.6), Speed = range(3, 13), SpreadAngle = Vector2.new(28, 28), Acceleration = UP * 6 })
		Fx.drive(cast, late + 0.75, function(k)
			local t = math.clamp((k * (late + 0.75) - late) / 0.75, 0, 1)
			local a = start + n * 160 + turn * (if n == 1 then 1 else -0.8) * 300 * t
			local out = Fx.turn(Vector3.zAxis, a)
			local on = t > 0 and t < 0.97
			local at = middle() + out * (2.9 - 2.3 * t * t) * great ^ 0.4 + UP * (-2.8 + 4.1 * t)
			h.CFrame = CFrame.lookAt(at, at + Fx.turn(out, turn * 90) + UP * 0.8)
			cloud.Rate, hot.Rate = if on then Fx.count(math.ceil(84 * great)) else 0, if on then Fx.count(math.ceil(58 * great * math.min(1, size))) else 0
		end)
	end
	Fx.glow(cast, Fx.holder(cast, "Light", root.Position), g.Hue, 13 * size, 1.5, 0.7, 0.8)
	Kit.after(cast.Trove, 0.9, function()
		local lean = (UP + Fx.turn(Vector3.zAxis, start + 70) * 0.7).Unit
		local h = Fx.holder(cast, "Taken", middle() + UP * 0.8, lean)
		slivers(h, math.ceil(20 * size), g.Hot, g.Hue, 30 * size, 40, 0.8)
		breath(h, math.ceil(7 * size), g.Hue:Lerp(g.Dark, 0.3), 2.8 * size, 15 * size, 30, 0.45)
	end)
	if g.Sound then heard(g.Sound, root.Position, g.Loud or 0.4) end
end

-- The looks above, by the server's own event. A feint shows nothing: it is meant to deceive. A miss is the swing itself (BladeSmear).
-- `heard(key, at, volume)` plays its sound.
function Hits.state(parent: Instance, kind: string, at: Vector3, source: any, target: any, heard: (string, Vector3, number) -> ())
	local who = if kind == "Rally" then source else target
	if not who or not who.Model or not who.Root then return end
	if kind == "StaminaBreak" then
		Hits.winded(parent, who.Model, who.Root)
		heard("ShenBreathIntake", who.Root.Position, 0.5)
		task.delay(0.46, function() if who.Root.Parent then heard("ShenGrowlExhale", who.Root.Position, 0.35) end end)
	elseif kind == "StanceBreak" then
		Hits.opened(parent, who.Model, who.Root, 2.5, function() return who.Snapshot == nil or who.Snapshot.State == "StanceBroken" end) -- CombatSettings.Stun.StanceBroken
	elseif kind == "KO" then
		Hits.fallen(parent, who.Root)
		task.delay(0.5, function() if who.Root.Parent then heard("GithubHeavyImpact", who.Root.Position, 0.3) end end)
	elseif kind == "Rally" and (at - who.Root.Position).Magnitude > 1 then
		Hits.rally(parent, at, who.Root)
		heard("GithubSmoke", at, 0.3)
	end
end

-- For ArtLooks, which draws with the same hand.
Hits.Parts = table.freeze({ alone = alone, gash = gash, slivers = slivers, breath = breath, between = between, either = either, flat = flat, tornAir = tornAir })

-- How hard the ground answers a blow under the player's own feet: today only a blow that hits someone moves the camera, so a
-- hammer that lands beside you, or your own spell going off, moves nothing. By the server's kind of boss blow, and by spell.
local BLOWS: { [string]: number } = { Shockwave = 0.9, Leap = 0.9, Hurl = 0.6, ShieldCharge = 0.5, Tail = 0.5, PerilousSweep = 0.35, PerilousCut = 0.3, PerilousThrust = 0.25 }
local CASTS: { [string]: number } = { FissureSlam = 0.8, Thunderfall = 0.8, EmberCataclysm = 0.65, BlackflameSurge = 0.5, ThunderclapPalm = 0.45, GraveTendrils = 0.4, HeavenlyLightningSpear = 0.4,
	AbbotDirge = 0.2, WindSlash = 0.15, DragonsMaw = 0.15 }
-- Where a blow lands at this cue and how hard, for someone standing at `from`; nil when nothing lands now.
function Hits.landing(cue: any, from: Vector3): (Vector3?, number)
	local d = cue.Data
	-- Skarn's warnings carry their blow's kind; his thunder is approved as it is
	if type(d) ~= "table" or (d.stage and d.stage ~= "strike") or d.move == "DescendingThunder" then return nil, 0 end
	local at: any, hard: number?, reach = nil, nil, 20
	if cue.Kind == "BossStrike" or cue.Kind == "BossHazard" then
		if type(d.x) == "number" and type(d.y) == "number" and type(d.z) == "number" then at = Vector3.new(d.x, d.y, d.z) end
		hard, reach = BLOWS[tostring(d.kind)], math.min(tonumber(d.radius) or 20, 40) -- a wave's radius is how far it runs: nobody 200 studs off is shaken
	elseif cue.Kind == "SpellPulse" or cue.Kind == "SpellRelease" then
		local thrown = d.spell == "FissureSlam" or d.spell == "HeavenlyLightningSpear" or d.spell == "WindSlash" -- lines have no pulse: they kick as they leave the hand
		if thrown == (cue.Kind == "SpellRelease") then at, hard = d.position, CASTS[tostring(d.spell)] end
	end
	if typeof(at) ~= "Vector3" or not hard then return nil, 0 end
	local strength = hard * math.clamp(1.2 - (from - at).Magnitude / (reach * 2.5), 0, 1)
	return if strength > 0 then at else nil, strength
end

return table.freeze(Hits)
