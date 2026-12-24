--!strict
-- A boss who will not flinch (the model attribute AsuraFirm, set by BossAttackService while a Firm move is warned). It says so in the
-- ground and the air round where she stands, never on her body: she plants herself, the floor breaks under the weight, and pieces of it rise and
-- hang in the air as if held, with a low dark drag along the floor toward her. A blow that lands in that time parts round her: two torn
-- streaks go past on either side, the hanging stones jolt and are still again, and that is all. It goes with the attribute, and the stones
-- drop. But a spell that interrupts (Thunderclap Palm and the few like it) is the answer to it: the stones burst where they hang and her
-- power is blown away, so the player sees that this one got through. Looks and sound only.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Kit = require(script.Parent:WaitForChild("SkillKit") :: ModuleScript) :: any
local Fx = require(script.Parent:WaitForChild("SpellFx") :: ModuleScript) :: any
local Audio = require(script.Parent:WaitForChild("SpatialAudio") :: ModuleScript) :: any
local Spells = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Simulation"):WaitForChild("SpellSchema") :: ModuleScript) :: any
local Look = {}
Look.Reach, Look.Every = 110, 0.1 -- studs from this player; seconds between looks at who is firm
local TOGETHER = 0.35 -- the spell's hit and the attribute's end come by two roads: this far apart, in either order, they are one event
local TICK = 10 -- the most a second of burning takes (SpellEffects: five stacks of two)
local STRUCK = { Hit = true, CounterHit = true, Armored = true }

local rgb, range, seq, TEX, UP = Color3.fromRGB, NumberRange.new, Fx.seq, Fx.TEX, Vector3.yAxis
local BONE, ASH, DARK = rgb(226, 214, 192), rgb(104, 96, 90), rgb(24, 20, 22)
local ALL = Vector2.new(180, 180)

type Held = { Cast: any, Host: BasePart, Low: BasePart, Grit: ParticleEmitter, Drag: ParticleEmitter, Root: BasePart, Side: number, Stones: { Stone }, Floor: number, Began: number, Jolt: number, Let: number?, Struck: number?, Broken: number? }
type Stone = { Part: BasePart, Out: Vector3, High: number, Turn: CFrame, Late: number, Sway: number }

local function between(a: number, b: number): number return a + math.random() * (b - a) end

-- A broken piece of the floor: the boulder the Ox hurls, pressed to `size`, or its plain mesh until the server's copy has arrived.
-- shortcut: SpellFx.boulder does the same on the effects branch; use that once it has landed.
local function stone(folder: Instance, size: Vector3): BasePart
	local template = game:GetService("ReplicatedStorage"):FindFirstChild("HurlStone")
	local p: BasePart
	if template and template:IsA("MeshPart") then p = template:Clone()
	else
		p = Instance.new("Part")
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType, mesh.MeshId, mesh.TextureId = Enum.MeshType.FileMesh, "rbxassetid://83246825076375", "rbxassetid://101819035926952"
		mesh.VertexColor, mesh.Scale, mesh.Parent = Vector3.new(0.7, 0.64, 0.58), size / 9.9, p
	end
	p.Name, p.Size, p.Color, p.Transparency = "Stone", size, rgb(74, 67, 61), 0
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = folder
	return p
end
-- Where each piece hangs: degrees round from the heavy side, how far out and how high (in her heights), how large (studs). Most of them on
-- one side, one alone on the other, no two at one height: a cluster torn up, never a ring.
local HANG = { { -8, 0.62, 0.3, 1.5 }, { 22, 0.8, 0.62, 0.9 }, { -34, 0.9, 0.16, 1.1 }, { 44, 0.58, 0.12, 0.7 }, { 8, 0.98, 0.44, 0.55 }, { -52, 0.66, 0.78, 0.5 }, { 158, 0.72, 0.36, 1 }, { 196, 0.94, 0.14, 0.6 } }

local function plant(entity: any): Held
	local cast: any = { Trove = Kit.trove(), Entity = entity, Own = false, Bag = {} }
	cast.Bag.Folder = Kit.folder(cast.Trove, "FirmLook")
	local root: BasePart = entity.Root
	local tall = entity.Model:GetExtentsSize().Y
	local floor, side = Fx.floor(cast, root.Position), if math.random() < 0.5 then -1 else 1
	local toward = Fx.turn(Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis), side * between(50, 110))
	-- she sets her weight: the floor splits under her and its dust goes out low, most of it one way
	Fx.mark(Fx.holder(cast, "Set", floor + toward * 0.6), TEX.Crack, rgb(8, 6, 7), seq({ { 0, tall * 0.8 }, { 0.05, tall * 2.3 }, { 1, tall * 2.3 } }), 3.4, seq({ { 0, 0 }, { 0.75, 0.15 }, { 1, 1 } }))
	for n, way in { toward, Fx.turn(toward, 130), Fx.turn(toward, -95) } do
		Fx.burst(Fx.holder(cast, "Settle", floor + UP * 0.5, (way + UP * 0.12).Unit), 18 - n * 4, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(176, 164, 146), ASH), LightEmission = 0, LightInfluence = 0.8, Size = seq({ { 0, 1 }, { 0.4, 3.6 - n * 0.5 }, { 1, 4.6 - n * 0.5 } }),
			Transparency = seq({ { 0, 0.2 }, { 0.4, 0.4 }, { 1, 1 } }), Lifetime = range(0.4, 0.9), Speed = range(5, 19 - n * 3), Drag = 3.4, SpreadAngle = Vector2.new(28, 10) })
	end
	-- the grit that hangs, heavier on one side of her, and the drag along the floor
	local host = Fx.holder(cast, "Hanging", root.Position, nil, Vector3.new(tall * 1.5, tall * 0.95, tall * 1.5))
	local grit = Fx.burst(host, 0, { Texture = TEX.Spark, Color = ColorSequence.new(BONE, ASH), LightEmission = 0.15, LightInfluence = 0.6, EmissionDirection = Enum.NormalId.Top, Size = seq({ { 0, 0 }, { 0.15, 0.34 }, { 1, 0.24 } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.1 }, { 0.8, 0.3 }, { 1, 1 } }),
		Lifetime = range(0.7, 1.7), Speed = range(0.05, 0.5), SpreadAngle = Vector2.new(30, 30), RotSpeed = range(-9, 9) })
	local low = Fx.holder(cast, "Drag", floor + UP * 0.5, nil, Vector3.new(tall * 2.4, 0.4, tall * 2.4))
	local drag = Fx.burst(low, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(DARK, rgb(52, 42, 48)), LightEmission = 0, LightInfluence = 0.6, Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		Size = seq({ { 0, 1.8 }, { 0.5, 3.4 }, { 1, 1 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.12 }, { 0.8, 0.3 }, { 1, 1 } }), Squash = NumberSequence.new(-0.6), Lifetime = range(0.7, 1.1), Speed = range(tall * 0.5, tall * 1.1), RotSpeed = range(-20, 20) })
	grit.Rate, drag.Rate = Fx.count(46), Fx.count(26)
	grit:Emit(Fx.count(38)); drag:Emit(Fx.count(10)) -- the shortest warning is 1.25 s, so it has to read at once, not fill up slowly
	local stones: { Stone } = {}
	for n, h in HANG do
		if n > 5 and Fx.count(2) < 2 then break end -- reduced effects: five of them
		local size = h[4] * tall / 7.5
		local part = stone(cast.Bag.Folder, Vector3.new(size * between(1, 1.5), size * between(0.5, 0.8), size * between(0.8, 1.2)))
		stones[n] = { Part = part, Out = Fx.turn(toward, h[1] * side) * h[2] * tall, High = h[3] * tall, Turn = CFrame.Angles(between(-0.7, 0.7), between(0, 6.28), between(-0.6, 0.6)), Late = (n - 1) * 0.022, Sway = between(0, 6.28) }
	end
	Audio.play("ShenLowSweep", root, 0.45, false, 0.62, "ClipLength")
	return { Cast = cast, Host = host, Low = low, Grit = grit, Drag = drag, Root = root, Side = side, Stones = stones, Floor = floor.Y, Began = os.clock(), Jolt = -9 }
end

local function follow(held: Held)
	if not held.Root.Parent then return end
	local at = held.Root.Position
	held.Host.CFrame = CFrame.new(at + Vector3.new(held.Side * held.Host.Size.X * 0.14, held.Host.Size.Y * 0.08, 0))
	held.Low.CFrame = CFrame.new(at.X, held.Low.Position.Y, at.Z)
end

-- The stones: up fast, and then nothing but a tremble. A blow throws them outward for a moment. Let go, they drop.
local function hang(held: Held)
	local now = os.clock()
	local at = if held.Root.Parent then held.Root.Position else held.Host.Position
	local hit = math.clamp((now - held.Jolt) / 0.28, 0, 1)
	local thrown = if hit < 1 then math.sin(math.pi * hit) * (1 - hit) else 0
	if held.Broken then return end -- the stones are gone
	for n, s in held.Stones do
		local up = 1 - (1 - math.clamp((now - held.Began - s.Late) / 0.16, 0, 1)) ^ 3
		local still = 0.05 * math.sin(now * 23 + s.Sway) * (1 + 6 * thrown)
		local y = held.Floor - 0.8 + (s.High + 0.8) * up + still
		if held.Let then y = math.max(y - 40 * (now - held.Let) ^ 2, held.Floor + 0.1) end
		s.Part.CFrame = CFrame.new(at.X + s.Out.X * (1 + 0.3 * thrown), y, at.Z + s.Out.Z * (1 + 0.3 * thrown)) * s.Turn * CFrame.Angles(thrown * 0.5, 0, thrown * (0.3 + 0.1 * n))
		if held.Let then s.Part.Transparency = math.clamp((now - held.Let - 0.9) / 0.8, 0, 1) end
	end
end

-- An interrupting spell got through: every stone bursts where it hangs, broken light runs between where they were, and all that was drawn in
-- toward her is blown out again, most of it one way. It is over in a third of a second, where the ordinary end sinks and fades.
local LIGHT, DEEP = rgb(214, 236, 255), rgb(74, 122, 190)
local function burst(held: Held)
	held.Broken = os.clock()
	local cast = held.Cast
	local heart = (if held.Root.Parent then held.Root.Position else held.Host.Position)
	local last: Vector3? = nil
	for n, s in held.Stones do
		local at, size = s.Part.Position, s.Part.Size.Magnitude
		s.Part:Destroy()
		local out = (Fx.flatUnit(at - heart, Vector3.xAxis) + UP * between(0.1, 0.8)).Unit
		local h = Fx.holder(cast, "Shattered", at, out)
		Fx.burst(h, math.ceil(4 + size * 3), { Texture = TEX.Smoke, Color = ColorSequence.new(ASH, DARK), LightEmission = 0, LightInfluence = 0.8, Size = seq({ { 0, size * 0.5 }, { 0.3, size * 1.3 }, { 1, size * 1.9 } }), Transparency = seq({ { 0, 0.2 }, { 0.4, 0.5 }, { 1, 1 } }),
			Lifetime = range(0.25, 0.6), Speed = range(4, 26), Drag = 4, SpreadAngle = Vector2.new(50, 50), RotSpeed = range(-160, 160) })
		Fx.burst(h, math.ceil(5 + size * 4), { Texture = TEX.Spark, Color = ColorSequence.new(BONE, ASH), LightEmission = 0.2, Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = range(0), Size = seq({ { 0, 0.5 + size * 0.3 }, { 1, 0.1 } }), Transparency = seq({ { 0, 0 }, { 0.6, 0.3 }, { 1, 1 } }),
			Lifetime = range(0.25, 0.6), Speed = range(14, 52), Drag = 2, SpreadAngle = Vector2.new(46, 46), Acceleration = Vector3.new(0, -50, 0) })
		local from = last
		last = at
		if from and n % 2 == 0 then -- crooked threads between some of them, thick at the stone and gone at the far end
			local thread = Fx.strip(h, "Thread", TEX.Bolt[math.random(3)], ColorSequence.new(LIGHT, DEEP), { ZOffset = 0.3 })
			Fx.drive(cast, 0.26 + 0.03 * n, function(k: number) Fx.span(thread, at, from, 1.9 * (1 - k * 0.6), 0.6); Fx.show(thread, 0.9 * (1 - k * k), 0, 0.9); if k >= 1 then thread.Beam:Destroy() end end)
		end
	end
	for n, turn in { 30, 165, -80 } do -- the drag along the floor, thrown back out
		local out = Fx.turn(Vector3.xAxis * held.Side, turn)
		Fx.burst(Fx.holder(cast, "Blown", Vector3.new(heart.X, held.Floor + 0.6, heart.Z) + out, (out + UP * 0.12).Unit, Vector3.new(2.4, 0.5, 0.5)), 12 - n * 3, { Texture = TEX.Smoke, Color = ColorSequence.new(ASH, DARK), LightEmission = 0, LightInfluence = 0.7, Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = range(-20, 20),
			Size = seq({ { 0, 1.4 }, { 0.4, 4.4 }, { 1, 5.6 } }), Transparency = seq({ { 0, 0.25 }, { 0.4, 0.5 }, { 1, 1 } }), Lifetime = range(0.3, 0.7), Speed = range(12, 44), Drag = 3, SpreadAngle = Vector2.new(26, 5) })
	end
	Audio.at("GuardBreakShatter", heart, 0.8)
end

-- It lets go: nothing more comes, what hangs falls out of the air and thins, unless a spell broke it.
local function let(held: Held)
	held.Grit.Acceleration, held.Drag.Rate, held.Grit.Rate = Vector3.new(0, -26, 0), 0, 0
	held.Let = os.clock()
	Fx.drive(held.Cast, 1.9, function(k: number)
		if k >= 1 then Kit.clean(held.Cast.Trove); return end
		if held.Struck and not held.Broken and math.abs((held.Let :: number) - held.Struck) < TOGETHER then burst(held) end
		hang(held)
	end)
end

-- A blow on her: it is taken, and goes past. `at` where it lands, `way` the way it was going.
local function parted(held: Held, at: Vector3, way: Vector3)
	local cast = held.Cast
	local quiet = os.clock() - held.Jolt < 0.15 -- a fast party's blows share one thud
	held.Jolt = os.clock()
	local forward = Fx.flatUnit(way, -Vector3.zAxis)
	local across, wide = forward:Cross(UP), math.max(held.Host.Size.X * 0.36, 1.6)
	local blow = { Trove = cast.Trove, Entity = cast.Entity, Own = false, Bag = cast.Bag }
	for n, s in { held.Side, -held.Side } do -- one long, one short: never a mirror image
		local h = Fx.holder(blow, "Parted", at, (across * s + forward * 0.4 + UP * 0.2).Unit)
		local long = wide * (if n == 1 then 2.5 else 1.5)
		local past = at + forward * long + across * s * wide * (if n == 1 then 1.1 else 0.8) + UP * between(-0.6, 1.1)
		for layer, look in { { TEX.Band, ASH, 2.2, 0.7 }, { TEX.Streak, BONE, 1.2, 1 } } :: { { any } } do
			local streak = Fx.strip(h, "Streak", look[1], ColorSequence.new(look[2], ASH), { Segments = 12, LightEmission = 0.2 * layer, ZOffset = layer * 0.1 })
			Fx.drive(blow, 0.3, function(k: number)
				Fx.bend(streak, at + across * s * 0.3, at:Lerp(past, 1 - (1 - k) ^ 3), (across * s + forward * 0.2).Unit, (forward - across * s * 0.25).Unit, UP, long * 0.4)
				streak.Beam.Width0, streak.Beam.Width1 = look[3] * (1 - k) * (if n == 1 then 1 else 0.7), look[3] * 0.25 * (1 - k)
				Fx.show(streak, look[4] * (1 - k * k), 1, 1)
				if k >= 1 then streak.Beam:Destroy() end
			end)
		end
		Fx.burst(h, if n == 1 then 11 else 5, { Texture = TEX.Spark, Color = ColorSequence.new(BONE, ASH), LightEmission = 0.3, Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = range(0), Size = seq({ { 0, 0.6 }, { 1, 0.1 } }), Lifetime = range(0.2, 0.45), Speed = range(12, 34), Drag = 2, SpreadAngle = Vector2.new(24, 18), Acceleration = Vector3.new(0, -30, 0) })
	end
	-- the hanging grit jumps where it is and hangs again
	Fx.burst(held.Host, 9, { Texture = TEX.Spark, Color = ColorSequence.new(BONE, ASH), LightEmission = 0.15, LightInfluence = 0.6, EmissionDirection = Enum.NormalId.Top, Size = seq({ { 0, 0.4 }, { 1, 0.12 } }), Transparency = seq({ { 0, 0.1 }, { 0.7, 0.3 }, { 1, 1 } }), Lifetime = range(0.3, 0.7), Speed = range(5, 13), Drag = 7, SpreadAngle = ALL })
	if not quiet then Audio.at("GithubHeavyImpact", at, 0.32) end
end

function Look.start(state: any): () -> ()
	local held: { [Model]: Held } = {}
	local going: { [Model]: Held } = {} -- let go a moment ago: the spell that did it may still be on its way
	local wait = 0
	local link = RunService.Heartbeat:Connect(function(dt: number)
		wait += dt
		if wait >= Look.Every then
			wait = 0
			for model, h in going do if h.Cast.Trove.Dead then going[model] = nil end end
			local own = state:Own()
			for _, entity in state.Entities do
				local model = entity.Model
				local firm = model and model:GetAttribute("AsuraFirm") == true and entity.Root and entity.Root.Parent and own and own.Root and (own.Root.Position - entity.Root.Position).Magnitude < Look.Reach
				if firm and not held[model] then held[model] = plant(entity) end
			end
		end
		for model, h in held do
			if model.Parent and h.Root.Parent and model:GetAttribute("AsuraFirm") == true then follow(h); hang(h) else held[model] = nil; going[model] = h; let(h) end
		end
	end)
	local off = state:OnEvent(function(event: any)
		if not STRUCK[event.Kind] then return end
		local target, source = state:Get(event.Target), state:Get(event.Source)
		local h = target and held[target.Model]
		if not h then return end
		-- Three hits are no blow she shrugs off: the palm that breaks her (its cue is there first), the blow that breaks her stance, a tick of burning.
		local told = event.Presentation
		if h.Struck and os.clock() - h.Struck < TOGETHER then return end
		if told and table.find(told.Kinds, "StanceBreak") then return end
		if not told and type(event.Value) == "number" and event.Value <= TICK then return end
		local at = if typeof(event.Point) == "Vector3" then event.Point else h.Root.Position
		parted(h, at, if source and source.Root then h.Root.Position - source.Root.Position else h.Root.CFrame.LookVector * -1)
	end)
	local deaf = state:OnCue(function(cue: any)
		local d = cue.Data
		if cue.Kind ~= "SpellHit" or type(d) ~= "table" or typeof(d.position) ~= "Vector3" or type(d.spell) ~= "string" then return end
		local spell = Spells.get(d.spell)
		if not spell or not spell.Status.Interrupt then return end
		for _, list in { held, going } do
			for _, h in list do
				if h.Root.Parent and (h.Root.Position - d.position).Magnitude < 10 then h.Struck = os.clock() end
			end
		end
	end)
	return function()
		link:Disconnect(); off(); deaf()
		for _, h in going do Kit.clean(h.Cast.Trove) end
		table.clear(going)
		for _, h in held do Kit.clean(h.Cast.Trove) end
		table.clear(held)
	end
end

return table.freeze(Look)
