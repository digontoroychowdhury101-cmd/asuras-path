--!strict
-- Building blocks for the spell looks in SpellShows: soft particles, textured strips and floor marks, all owned by the
-- cast's trove. Every texture here is already uploaded or ships with Roblox. Beam rules checked in Studio by WyrmEffects:
-- a strip's image runs along its length, spans it once (Stretch), and glows are particles, never camera-facing beams.
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Comfort = require(Shared.EffectsPreference)
local Assets = require(Shared.PresentationAssets)
local Kit = require(script.Parent.SkillKit)
local Surfaces = require(script.Parent.CombatSurfaces)
local Fx = {}

local ROBLOX = "rbxasset://textures/particles/"
Fx.TEX = table.freeze({
	Bolt = { "rbxassetid://83634330863858", "rbxassetid://123627333531333", "rbxassetid://115877516403394" },
	Band = "rbxassetid://139546609674187", Glow = "rbxassetid://86438915917473", Spark = "rbxassetid://101037897911108",
	Streak = "rbxassetid://72864526467906", Crack = "rbxassetid://127976703967127", CrackGlow = "rbxassetid://131825078404642",
	Swirl = Assets.Textures.GithubWind, Leaf = Assets.Textures.Leaf, Seal = Assets.Textures.Rune, Ring = Assets.Textures.Shockwave,
	Smoke = ROBLOX .. "smoke_main.dds", Fire = ROBLOX .. "explosion01_core_main.dds", Star = ROBLOX .. "sparkles_main.dds",
	Burst = Assets.Textures.GithubFlame, Pressure = ROBLOX .. "explosion01_shockwave_main.dds",
})
local LIFT = 0.12 -- floor marks sit just above the floor they lie on

export type Strip = { A: Attachment, B: Attachment, Beam: Beam }

-- A line of { time, value } points; a third number lets each particle differ by up to that much.
function Fx.seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0)) end
	return NumberSequence.new(keys)
end
Fx.SOFT = Fx.seq({ { 0, 1 }, { 0.12, 0.45 }, { 0.45, 0.65 }, { 1, 1 } }) -- smoke: eases in, thins out
Fx.HOT = Fx.seq({ { 0, 0 }, { 0.35, 0.15 }, { 1, 1 } }) -- a core: full at once, gone by the end

function Fx.count(n: number): number
	return if Comfort.reduced() then math.ceil(n / 2) else n
end

function Fx.floor(cast: any, at: Vector3): Vector3
	local hit = Surfaces.ground(cast.Bag.Folder, at, { cast.Entity.Model })
	return (if hit then hit.Position else at - Vector3.new(0, 2.8, 0)) + Vector3.new(0, LIFT, 0)
end

function Fx.flatUnit(v: any, fallback: Vector3): Vector3
	local d = if typeof(v) == "Vector3" then Vector3.new(v.X, 0, v.Z) else Vector3.zero
	return if d.Magnitude > 1e-3 then d.Unit else fallback
end

-- `forward` turned `degrees` about the vertical.
function Fx.turn(forward: Vector3, degrees: number): Vector3
	return CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(forward)
end

-- An unseen part for emitters, strips and lights. Its front (-Z) looks along `forward`.
function Fx.holder(cast: any, name: string, at: Vector3, forward: Vector3?, size: Vector3?): Part
	local p = Kit.part(cast.Bag.Folder, name, Color3.new(), size or Vector3.one * 0.1, if forward then CFrame.lookAt(at, at + forward) else CFrame.new(at))
	p.Transparency = 1
	return p
end

-- One burst of n particles. Emission leaves by the holder's front unless props say otherwise.
function Fx.burst(host: Instance, n: number, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.LightInfluence, e.EmissionDirection = 0, 0, Enum.NormalId.Front
	e.Rotation, e.LightEmission = NumberRange.new(0, 360), 1
	for k, v in props do (e :: any)[k] = v end
	if e.LightEmission > 0.9 then e.Brightness = (props.Brightness or 1) * Comfort.flash(1) end -- the player's reduced-flashes setting
	e.Parent = host
	if n > 0 then e:Emit(Fx.count(n)) end
	return e
end

-- A cone's worth of holders, one for each angle. Each throws an even spread: which way an uneven SpreadAngle lies is not
-- something to guess at.
function Fx.fan(cast: any, name: string, at: Vector3, forward: Vector3, angles: { number }): { Part }
	local out = {}
	for _, angle in angles do table.insert(out, Fx.holder(cast, name, at, Fx.turn(forward, angle))) end
	return out
end

-- The same burst from every holder of a fan; n is for each.
function Fx.spray(hosts: { Part }, n: number, props: { [string]: any })
	for _, host in hosts do Fx.burst(host, n, props) end
end

-- One picture lying on the floor (a crack, a ring, a scorch), turned at random.
function Fx.mark(host: Instance, texture: string, color: Color3, size: NumberSequence, seconds: number, alpha: NumberSequence, light: number?): ParticleEmitter
	local e = Fx.burst(host, 0, { Texture = texture, Color = ColorSequence.new(color), Size = size, Lifetime = NumberRange.new(seconds), Transparency = alpha,
		LightEmission = light or 0, Speed = NumberRange.new(0.01), EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular })
	e:Emit(1)
	return e
end

function Fx.strip(parent: Instance, name: string, texture: string, color: ColorSequence, props: { [string]: any }?): Strip
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Parent, b.Parent = parent, parent
	beam.Name, beam.Attachment0, beam.Attachment1, beam.Texture, beam.Color = name, a, b, texture, color
	beam.LightEmission, beam.LightInfluence, beam.Segments, beam.FaceCamera = 1, 0, 1, true
	beam.Transparency, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = NumberSequence.new(1), Enum.TextureMode.Stretch, 1, 0
	if props then for k, v in props do (beam :: any)[k] = v end end
	if beam.LightEmission > 0.9 then beam.Brightness = Comfort.flash(1) end
	beam.Parent = parent
	return { A = a, B = b, Beam = beam }
end

function Fx.span(s: Strip, from: Vector3, to: Vector3, w0: number, w1: number)
	s.A.WorldPosition, s.B.WorldPosition = from, to
	s.Beam.Width0, s.Beam.Width1 = w0, w1
end

-- Lays a strip in a plane: it leaves `from` along `out0`, arrives along `out1`, and its width lies across `normal`.
function Fx.bend(s: Strip, from: Vector3, to: Vector3, out0: Vector3, out1: Vector3, normal: Vector3, pull: number)
	s.A.WorldCFrame = CFrame.fromMatrix(from, out0, normal:Cross(out0).Unit)
	s.B.WorldCFrame = CFrame.fromMatrix(to, out1, normal:Cross(out1).Unit)
	s.Beam.CurveSize0, s.Beam.CurveSize1 = pull, pull
end

-- Opacity `o`, thinning to nothing at the ends named (0 = first attachment, 1 = second).
function Fx.show(s: Strip, o: number, head: number?, tail: number?)
	local k = 1 - math.clamp(o, 0, 1)
	s.Beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, if head then 1 - (1 - k) * (1 - head) else k), NumberSequenceKeypoint.new(0.25, k),
		NumberSequenceKeypoint.new(0.7, k), NumberSequenceKeypoint.new(1, if tail then 1 - (1 - k) * (1 - tail) else k) })
end

-- Calls update(k) every frame with k from 0 to 1 over `seconds`.
function Fx.drive(cast: any, seconds: number, update: (number) -> ())
	local t = 0
	local link: RBXScriptConnection
	update(0)
	link = RunService.Heartbeat:Connect(function(dt: number)
		t += dt
		update(math.min(1, t / seconds))
		if t >= seconds then link:Disconnect() end
	end)
	Kit.add(cast.Trove, link)
end

-- A light that eases up and down over at least MinRamp each way (EffectsPreference), so it never snaps.
function Fx.glow(cast: any, host: Instance, color: Color3, range: number, peak: number, rise: number?, fall: number?)
	local light = Kit.light(host, color, range, 0)
	local up, down = math.max(Comfort.MinRamp, rise or 0), math.max(Comfort.MinRamp, fall or 0.5)
	Kit.tween(cast.Trove, light, up, { Brightness = Comfort.flash(peak) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	Kit.after(cast.Trove, up, function() Kit.tween(cast.Trove, light, down, { Brightness = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) end)
end

-- Fetches the pictures in the background, so a first cast is not drawn without them.
function Fx.preload()
	local list: { any } = {}
	for _, id in Fx.TEX :: any do
		if type(id) == "table" then for _, one in id do table.insert(list, one) end else table.insert(list, id) end
	end
	task.spawn(function() pcall(ContentProvider.PreloadAsync, ContentProvider, list) end)
end

return table.freeze(Fx)
