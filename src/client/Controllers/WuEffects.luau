--!strict
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Catalog = require(Shared.BossAttackCatalog)
local Comfort = require(Shared.EffectsPreference)
local World = require(Shared.WorldDefinitions)
-- The blink's sounds (elevenlabs-sfx: WuTeleportGather, WuVanish, WuArrive and their _P2 takes); silent until uploaded.
local audioModule = if script and script.Parent and script.Parent.FindFirstChild then script.Parent:FindFirstChild("SpatialAudio") else nil
local Audio = if audioModule and audioModule:IsA("ModuleScript") then require(audioModule) :: any else nil
-- The new warnings (GroundWarning, behind AsuraNewWarnings): torn ground in place of her drawn circles, disc and pentagon.
local groundModule = if script and script.Parent and script.Parent.FindFirstChild then script.Parent:FindFirstChild("GroundWarning") else nil
local Torn = if groundModule and groundModule:IsA("ModuleScript") then require(groundModule) :: any else nil
local fxModule = if script and script.Parent and script.Parent.FindFirstChild then script.Parent:FindFirstChild("SpellFx") else nil
local Fx = if fxModule and fxModule:IsA("ModuleScript") then require(fxModule) :: any else nil

local WuEffects = {}
local TAU = 2 * math.pi
local VIOLET = Color3.fromRGB(162, 90, 238)
local CRIMSON = Color3.fromRGB(186, 22, 51)
local BLACK = Color3.fromRGB(9, 4, 13)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPECK = "rbxasset://textures/particles/sparkles_main.dds"
-- Her new looks take every colour from the family of her great eclipse. Without SpellFx (the offline suites) they fall back on the old ones.
local HER: { [string]: Color3 } = if Fx then Fx.ECLIPSE else { Core = VIOLET, Cream = VIOLET, Gold = VIOLET, Burnt = VIOLET, Rose = CRIMSON, Violet = VIOLET,
	Indigo = BLACK, Speck = VIOLET, Night = BLACK, Plum = BLACK, Sun = BLACK }
local GLOW: string, SPARK: string = if Fx then Fx.TEX.Glow else SMOKE, if Fx then Fx.TEX.Spark else SPECK
local TRAIL_LIFE = 0.16
local SPEAR_SAMPLE = 0.10
local COLLAPSE = 0.30
local CLEARS = 1.3 -- seconds: her star's dark thins out where it lay. Shut with the rim in 0.3, the floor flashed back to bright (0.070 by day, limit 0.05; 24 Dec)
-- Hester's blink (Wu session and Combat 808d1469, 10 Dec 2026): a gather where she stands, then she vanishes into a seam
-- that closes in about two frames and steps out of one at the landing, already moving back, trailing a dark ripple.
WuEffects.BlinkGather = 0.5 -- the server's gather when its cue carries no `at`
WuEffects.VanishLife = 0.08
WuEffects.ArriveLife = 0.2
WuEffects.RippleLife = 0.25
local BLINK_INWARD = 0.2 -- the dark draws in to her chest, then parts along her hands for the rest of the gather

type Counts = { Parts: number, Emitters: number, Lights: number }
type Areas = { [Part]: number }
type Track = (Part?, number) -> ()
type Context = { Source: number, Camera: Camera, Track: Track, Areas: Areas }
type Caster = { Model: Model, Root: BasePart? }
type Cue = { Kind: string, Source: number, Data: { [string]: any }, Time: number }
local CAP: Counts = { Parts = 60, Emitters = 8, Lights = 3 }
local PART: Counts = { Parts = 1, Emitters = 0, Lights = 0 }
local LENS: Counts = { Parts = 1, Emitters = 3, Lights = 0 }
local RITUAL: Counts = { Parts = 10, Emitters = 5, Lights = 0 }
local FLAMES: Counts = { Parts = 0, Emitters = 1, Lights = 0 }
-- The new star and the new fires ask for their emitters one by one (FLAMES): at most 5 and 7. Where they meet, some fires stay out; the floor speaks for them.
local STAR: Counts = { Parts = 2, Emitters = 0, Lights = 0 }
local EMBERS: Counts = { Parts = 2, Emitters = 1, Lights = 0 }
local STREAK = "rbxassetid://72864526467906" -- torn on one side
local FLAME = "rbxasset://textures/particles/explosion01_core_main.dds"
local moves: { [string]: typeof(Catalog.Wu[1]) } = {}
for _, move in Catalog.Wu do moves[move.Id] = move end

local function flatDirection(forward: Vector3): Vector3
	local flat = Vector3.new(forward.X, 0, forward.Z)
	return if flat.Magnitude > 0.001 then flat.Unit else -Vector3.zAxis
end

function WuEffects.pentagon(center: Vector3, radius: number, forward: Vector3): { Vector3 }
	forward = flatDirection(forward)
	local right = forward:Cross(Vector3.yAxis)
	local vertices = {}
	for index = 0, 4 do
		local angle = index * TAU / 5
		vertices[index + 1] = center + radius * (forward * math.cos(angle) + right * math.sin(angle))
	end
	return vertices
end

function WuEffects.lensRadii(radius: number): (number, number, number)
	return radius * 0.35, radius, radius * 0.72
end

function WuEffects.spearGatherOffset(index: number, progress: number): Vector3
	local lane = math.clamp(index, 1, 5) - 3
	local settle = WuEffects.drawProgress(progress)
	return Vector3.new(lane * (3.1 - 0.65 * settle), 0.36 * math.abs(lane) * (1 - settle),
		-2.7 + 0.45 * math.abs(lane) + (1 - settle) * 1.15)
end

function WuEffects.drawProgress(progress: number): number
	local t = math.clamp(progress, 0, 1)
	return t * t * (3 - 2 * t)
end

function WuEffects.collapseScale(elapsed: number): number
	return 1 - WuEffects.drawProgress(elapsed / COLLAPSE)
end

-- The gather's two beats, each 0 to 1: the inward draw, then the curtain parting along her hands.
function WuEffects.gatherBeats(elapsed: number, hold: number): (number, number)
	return WuEffects.drawProgress(elapsed / BLINK_INWARD),
		WuEffects.drawProgress((elapsed - BLINK_INWARD) / math.max(hold - BLINK_INWARD, 0.01))
end

-- How long the gather still has to run: to the server's `at`, never longer than the gather itself.
function WuEffects.gatherHold(at: number?, sent: number, now: number): number
	return math.clamp((at or sent + WuEffects.BlinkGather) - now, 0, WuEffects.BlinkGather)
end

-- A seam's width, 0 to 1: the vanish starts open and closes; the arrival opens fast and closes over the rest.
function WuEffects.seamOpening(elapsed: number, arriving: boolean): number
	if not arriving then return 1 - WuEffects.drawProgress(elapsed / WuEffects.VanishLife) end
	local t = math.clamp(elapsed / WuEffects.ArriveLife, 0, 1)
	return WuEffects.drawProgress(math.min(t / 0.25, (1 - t) / 0.75))
end

function WuEffects.plan(used: Counts, requested: number, cost: Counts): (number, Counts)
	local admitted = math.max(0, math.floor(math.min(requested,
		if cost.Parts > 0 then (CAP.Parts - used.Parts) / cost.Parts else math.huge,
		if cost.Emitters > 0 then (CAP.Emitters - used.Emitters) / cost.Emitters else math.huge,
		if cost.Lights > 0 then (CAP.Lights - used.Lights) / cost.Lights else math.huge)))
	return admitted, {
		Parts = used.Parts + admitted * cost.Parts,
		Emitters = used.Emitters + admitted * cost.Emitters,
		Lights = used.Lights + admitted * cost.Lights,
	}
end

local function usage(ctx: Context): Counts
	local used = { Parts = 0, Emitters = 0, Lights = 0 }
	for root, owner in ctx.Areas do
		if owner ~= ctx.Source or not root.Parent or root.Name == "GroundWarning" then continue end -- the torn ground keeps its own budget
		used.Parts += 1
		for _, child in root:GetDescendants() do
			if child:IsA("BasePart") then used.Parts += 1
			elseif child:IsA("ParticleEmitter") then used.Emitters += 1
			elseif child:IsA("PointLight") then used.Lights += 1 end
		end
	end
	return used
end

local function part(name: string, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Color, p.Material, p.Transparency = name, color, material, 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	return p
end

local function group(ctx: Context, name: string, lifetime: number, cost: Counts): Part?
	-- What says where a blow will land is never refused for what still fades from the last one: star, blink and ritual in a row
	-- counted nine emitters, and her fire came with no sign on the floor (reading of ed670ffb).
	local tells = string.find(name, "Warning", 1, true) ~= nil or name == "WuSpearGather"
	if lifetime <= 0 or (not tells and WuEffects.plan(usage(ctx), 1, cost) == 0) then return nil end
	local root = part(name, BLACK, Enum.Material.SmoothPlastic)
	root.Size = Vector3.one * 0.05
	root.Parent = ctx.Camera
	ctx.Track(root, ctx.Source)
	Debris:AddItem(root, lifetime)
	return root
end

local function findGroup(ctx: Context, name: string): Part?
	for root, owner in ctx.Areas do
		if owner == ctx.Source and root.Name == name and root.Parent then return root end
	end
	return nil
end

local function replaceGroup(ctx: Context, name: string, lifetime: number, cost: Counts): Part?
	local previous = findGroup(ctx, name)
	if previous then previous:Destroy() end
	return group(ctx, name, lifetime, cost)
end

local function animate(root: Part, lifetime: number, update: (number) -> ())
	update(0)
	if not root.Parent then return end
	local started, camera = os.clock(), workspace.CurrentCamera
	local connection = RunService.RenderStepped:Connect(function()
		if not root.Parent then return end
		local elapsed = os.clock() - started
		if workspace.CurrentCamera ~= camera or elapsed >= lifetime then root:Destroy()
		else update(elapsed) end
	end)
	root.Destroying:Connect(function() connection:Disconnect() end)
end

type Arc = { Start: Attachment, Finish: Attachment, Beam: Beam }
local function arc(parent: Part, color: Color3): Arc
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = parent, parent
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1, beam.Segments, beam.FaceCamera = a, b, 16, true
	beam.Color, beam.LightEmission, beam.LightInfluence = ColorSequence.new(color), Comfort.flash(0.65), 0
	beam.TextureSpeed = 0 -- a beam's picture slides one length a second unless told not to: its seam ran across as a straight edge
	beam.Parent = parent
	return { Start = a, Finish = b, Beam = beam }
end

local function arcFrame(radius: number, angle: number): CFrame
	local sine, cosine = math.sin(angle), math.cos(angle)
	return CFrame.fromMatrix(Vector3.new(radius * sine, 0, -radius * cosine), Vector3.new(cosine, 0, sine), Vector3.yAxis)
end

local function setArc(piece: Arc, radius: number, angle: number, sweep: number, width: number, alpha: NumberSequence)
	piece.Beam.Enabled = sweep > 0.001
	if not piece.Beam.Enabled then return end
	piece.Start.CFrame, piece.Finish.CFrame = arcFrame(radius, angle), arcFrame(radius, angle + sweep)
	local handle = radius * (4 / 3) * math.tan(sweep / 4)
	piece.Beam.CurveSize0, piece.Beam.CurveSize1 = handle, handle
	piece.Beam.Width0, piece.Beam.Width1, piece.Beam.Transparency = width, width, alpha
end

local function circle(parent: Part, color: Color3): { Arc }
	return { arc(parent, color), arc(parent, color), arc(parent, color), arc(parent, color) }
end

local function drawCircle(pieces: { Arc }, radius: number, progress: number, width: number, opacity: number)
	local alpha = NumberSequence.new(1 - Comfort.flash(opacity))
	for i, piece in pieces do
		local fraction = math.clamp(progress * 4 - (i - 1), 0, 1)
		setArc(piece, radius, (i - 1) * TAU / 4, fraction * TAU / 4, width, alpha)
	end
end

-- A picture lying flat on the stone, `half` studs to each side of `at` (in the group's own space), turned by `yaw`.
local function plate(root: Part, picture: string, color: Color3): Arc
	local piece = arc(root, color)
	piece.Beam.Texture, piece.Beam.FaceCamera, piece.Beam.Segments = picture, false, 1
	piece.Beam.TextureMode, piece.Beam.TextureLength = Enum.TextureMode.Stretch, 1
	piece.Beam.Transparency = NumberSequence.new(1)
	return piece
end
local function setPlate(piece: Arc, at: Vector3, half: number, yaw: number, opacity: number)
	local along = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	local side = Vector3.new(-along.Z, 0, along.X)
	piece.Start.CFrame, piece.Finish.CFrame = CFrame.fromMatrix(at - along * half, along, side), CFrame.fromMatrix(at + along * half, along, side)
	piece.Beam.Width0, piece.Beam.Width1 = half * 2, half * 2
	piece.Beam.Transparency = NumberSequence.new(1 - math.clamp(opacity, 0, 1))
end
-- Uploaded pictures, as SpellFx names them. One that has not arrived draws as a bare sheet (film of 24 Dec: red sheets on her floor), so nothing with
-- it is shown until the engine is done fetching it, well or badly.
local CRACK = "rbxassetid://131825078404642" -- CrackGlow
local here: { [string]: boolean } = {}
local function arrived(picture: string): boolean
	if not task then return true end -- absent in the offline suites
	if here[picture] == nil then
		here[picture] = false
		task.spawn(function()
			pcall(function() game:GetService("ContentProvider"):PreloadAsync({ picture } :: any) end)
			here[picture] = true
		end)
	end
	return here[picture]
end

-- HER NEW LOOKS, behind the switch ---------------------------------------------------------------------------------------------------------
local smooth = WuEffects.drawProgress
local EDGE, SWELL = 0.12, 0.3 -- seconds: until her gold stands on the true edge, and the last breath before the blow
local WAITS = 0.2 -- seconds: the blow's cue is a network trip late. Till then the warning stands whole, or it would dim and blink back just as it hurts

local function seq(points: { { number } }): NumberSequence -- time, value, and how far each particle may differ
	local keys = {}
	for i, p in points do keys[i] = NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0) end
	return NumberSequence.new(keys)
end
local function fade(...: Color3): ColorSequence
	local keys, colors = {}, { ... }
	for i, color in colors do keys[i] = ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color) end
	return ColorSequence.new(keys)
end
-- Light that is there in some places and thin in others along a strip (never under `least`), and always gone by both its ends.
local function ragged(o: number, seed: number, t: number, least: number?): NumberSequence
	local keys = table.create(10)
	for n = 0, 9 do
		local open = if n == 0 or n == 9 then 0 else math.clamp(0.55 + 1.9 * math.noise(seed, n * 1.37 - t, seed * 0.37), least or 0.03, 1)
		keys[n + 1] = NumberSequenceKeypoint.new(n / 9, 1 - o * open)
	end
	return NumberSequence.new(keys)
end
local function thinned(o: number): NumberSequence return seq({ { 0, 1 }, { 0.1, 1 - o }, { 0.6, 1 - o * 0.8 }, { 1, 1 } }) end

local function strip(parent: Part, name: string, picture: string, color: ColorSequence, light: number, nearer: number): Arc
	local piece = plate(parent, picture, BLACK)
	piece.Beam.Name, piece.Beam.Color, piece.Beam.Segments, piece.Beam.LightEmission, piece.Beam.ZOffset = name, color, 12, light, nearer
	return piece
end
local function show(piece: Arc, alpha: NumberSequence)
	piece.Beam.Transparency = if arrived(piece.Beam.Texture) then alpha else NumberSequence.new(1)
end
-- One more fire or stream of specks, if her budget still has room.
local function source(ctx: Context, parent: Instance, properties: { [string]: any }): ParticleEmitter?
	if WuEffects.plan(usage(ctx), 1, FLAMES) == 0 then return nil end
	local e = Instance.new("ParticleEmitter")
	e.LightInfluence = 0
	for key, value in properties do (e :: any)[key] = value end
	e.Parent = parent
	return e
end
-- What the warning laid goes in the frame in which the blow lays the same again in the same place; its last specks live out.
local function takeOver(ctx: Context, name: string): boolean
	local previous = findGroup(ctx, name)
	if not previous then return false end
	for _, d in previous:GetDescendants() do
		if d:IsA("Beam") then d.Enabled = false end
	end
	return true
end

local function round(a: number, r: number, up: number): Vector3 return Vector3.new(math.cos(a) * r, up, math.sin(a) * r) end
-- Bends a strip along `way` (0 to 1) from u0 to u1. It leans away from the middle by `tilt`, so it is seen from low down too.
local function bend(piece: Arc, way: (number) -> Vector3, u0: number, u1: number, tilt: number, w0: number, w1: number)
	local step = (u1 - u0) * 0.05
	local from, to = way(u0), way(u1)
	local out0, out1 = (way(u0 + step) - from) / step, (to - way(u1 - step)) / step
	local function lie(p: Vector3, out: Vector3): CFrame
		local lean = Vector3.yAxis + Vector3.new(p.X, 0, p.Z).Unit * tilt
		return CFrame.fromMatrix(p, out.Unit, lean:Cross(out).Unit)
	end
	piece.Start.CFrame, piece.Finish.CFrame = lie(from, out0), lie(to, out1)
	piece.Beam.CurveSize0, piece.Beam.CurveSize1 = out0.Magnitude * (u1 - u0) / 3, out1.Magnitude * (u1 - u0) / 3
	piece.Beam.Width0, piece.Beam.Width1 = w0, w1
end

-- Her dark star: the small black sun from her palm, laid into the stone (outputs/concepts/effects/ECLIPSE_AND_HEM.md). Gold burns on the true
-- edge, torn and never a ring; specks and threads run in, faster the nearer they come; the middle is black under a burning rim that is open on
-- one side. Warning and pull are one star from one seed, so the blow changes nothing's place.
-- At most: 42 strips, 5 emitters, some 70 particles, and for 1.5 seconds after the blow 3 emitters and 60 particles left over from the warning.
local function star(ctx: Context, center: Vector3, radius: number, duration: number, age: number, warning: boolean)
	local function track(p: Part) ctx.Track(p, ctx.Source) end
	if warning then Torn.patch(center, Vector3.zAxis, radius, TAU, "Eclipse", workspace:GetServerTimeNow() + duration - age, track)
	else Torn.hold(center, radius, duration - age, "Eclipse", track, radius * 0.24) end -- no crack runs over the black sun
	local follows = not warning and takeOver(ctx, "WuGravityWarning")
	local lifetime = duration - age + (if warning then 1.6 else CLEARS)
	local root = replaceGroup(ctx, if warning then "WuGravityWarning" else "WuGravityLens", lifetime, STAR)
	if not root then return end
	root.Position = center
	local random = Random.new(math.floor(center.X * 7 + center.Z * 13))
	local core, heavy = radius * 0.2, random:NextNumber(0, TAU) -- the black sun's reach, and the side the gold bears down on

	-- The edge: each stroke starts on the true radius under the one before it and peels away inwards. So no gap, and no ring.
	local edge, corners = {}, {}
	for i = 1, 13 do corners[i] = (i + random:NextNumber(-0.22, 0.22)) / 13 * TAU end
	for i, a in corners do
		local press = math.clamp(0.5 + 0.5 * math.cos(a - heavy) + random:NextNumber(-0.2, 0.2), 0, 1)
		local from, to = a - 0.14, (corners[i + 1] or corners[1] + TAU) + 0.12
		local peel, tilt = random:NextNumber(0.3, 0.8 + 1.2 * press), random:NextNumber(-0.25, 0.25)
		local e = { Arc = strip(root, "WuStarEdge", STREAK, fade(HER.Burnt:Lerp(HER.Gold, press), HER.Gold:Lerp(HER.Cream, 0.5 * press)), 0.6, 2.1),
			Wide = 1.8 + 2 * press + random:NextNumber(-0.2, 0.3), Now = 0, Tilt = tilt, Way = function(_: number): Vector3 return Vector3.zero end }
		e.Way = function(u: number): Vector3
			return round(to + (from - to) * u, radius - 0.1 - e.Now / 2 - peel * (1 - u) ^ 2, 0.03 + 0.45 * math.abs(tilt) * e.Now)
		end
		edge[i] = e
	end

	-- The black sun: two soft discs off each other's middle, and three torn sheets that turn over them. No solid, which mirrored the sky.
	local heart, veil = {}, {}
	for i = 1, 5 do
		local piece = plate(root, if i <= 2 then GLOW else SMOKE, HER.Sun)
		piece.Beam.Name, piece.Beam.LightEmission, piece.Beam.ZOffset = "WuStarDark", 0, 1 + i * 0.02
		heart[i] = { Arc = piece, Half = core * (if i <= 2 then 2.3 + 0.3 * i else 1 + 0.24 * i), At = round(random:NextNumber(0, TAU), core * random:NextNumber(0.04, 0.18), i * 0.012 - 0.03),
			Yaw = random:NextNumber(0, TAU), Turn = if i <= 2 then 0 else random:NextNumber(0.2, 0.7) * (if i == 4 then -1 else 1) }
	end
	-- and a thin night over the whole floor, which stays when the marked ground clears: that alone would flash back to bright
	for i = 1, 2 do
		local piece = plate(root, SMOKE, HER.Night)
		piece.Beam.Name, piece.Beam.LightEmission = "WuStarVeil", 0
		veil[i] = { Arc = piece, At = round(heavy + i * 2.3, radius * 0.07, -0.05 - i * 0.012), Yaw = random:NextNumber(0, TAU) }
	end

	-- What burns round it hangs on one part that turns: wisps that start wide and are dragged in along the rim, brightest at two places, none on the far side.
	local crown = part("WuStarCrown", BLACK, Enum.Material.SmoothPlastic)
	crown.Size, crown.CFrame, crown.Parent = Vector3.one * 0.05, CFrame.new(center), root
	local licks, close = {}, 0
	-- where it ends on the rim, how far round it comes, how far out it starts, its width, its strength, how high its tip stands
	for i, l in { { 0.45, 1.7, 1.8, 0.5, 0.9, 0.8 }, { 2.85, 1.2, 1.7, 0.42, 0.75, 0.8 }, { 0.6, 1.9, 2.1, 0.34, 1, 1.2 }, { 1, 1, 1.4, 0.24, 0.7, 0.5 },
		{ -0.3, 1.2, 1.6, 0.26, 0.8, 1.4 }, { 3, 1.5, 2.3, 0.3, 0.95, 1 }, { 3.2, 0.8, 1.35, 0.22, 0.6, 1.4 }, { 1.9, 0.9, 1.25, 0.18, 0.4, 0.3 } } do
		local wide = core * l[4]
		local color = if i <= 2 then fade(HER.Cream:Lerp(HER.Burnt, 0.4), HER.Cream) else fade(HER.Burnt, HER.Gold, HER.Gold:Lerp(HER.Cream, l[5] ^ 3))
		local lick = { Arc = strip(crown, "WuStarLick", if i <= 2 then FLAME else STREAK, color, 0.75, 2.2), Strength = l[5], Wait = 0.25 * (1 - math.min(math.abs(l[1] - 0.2) / 3, 1)), Lay = function() end }
		lick.Arc.Beam.Brightness = if i <= 2 then 1.8 else 1.3
		function lick.Lay()
			bend(lick.Arc, function(u: number): Vector3
				local k = 1 - u
				return round(l[1] * (1 - close) - l[2] * k, core * (1 + (l[3] - 1) * k * k), 0.1 + 0.28 * wide + l[6] * k * k)
			end, 0, 1, 0.6, wide * 0.15, wide)
		end
		lick.Lay()
		licks[i] = lick
	end
	local needles = {}
	for i, n in { { 0.1, 0.9, 1.3 }, { 0.42, 0.45, 1 }, { -0.4, 0.6, 0.4 }, { 2.6, 0.75, 1.3 }, { 3.05, 0.35, 0.7 } } do -- place, length, height of the tip
		local piece = strip(crown, "WuStarNeedle", SPARK, fade(HER.Cream, HER.Gold), 1, 2.4)
		bend(piece, function(u: number): Vector3 return round(n[1] - 0.35 * n[2] * u, core * (0.97 + n[2] * u), 0.3 + n[3] * u) end, 0, 1, 0.5, 3.6, 2)
		needles[i] = piece
	end

	local threads = {}
	for i = 1, if Fx then Fx.count(9) else 9 do
		local th = { Arc = strip(root, "WuStarThread", STREAK, fade(HER.Violet, if i % 3 == 0 then HER.Speck else HER.Rose), 0.7, 1.8), Cycle = random:NextNumber(1.2, 2.4), Start = random:NextNumber(),
			Angle = i * 2.4 + random:NextNumber(-0.5, 0.5), Out = random:NextNumber(), Turn = random:NextNumber(1.4, 2.9), Long = random:NextNumber(0.22, 0.4), Wide = random:NextNumber(0.9, 2.4) * radius / 32,
			Lift = if i % 3 == 1 then random:NextNumber(2.2, 4.5) else random:NextNumber(0, 0.5), Tilt = random:NextNumber(0.2, 0.9), A = 0, R = 0, Scale = 1, Way = function(_: number): Vector3 return Vector3.zero end }
		th.Way = function(u: number): Vector3 -- hardly moving out there, headlong at the rim
			return round(th.A + th.Turn * (0.35 * u + 0.65 * u * u), (th.R + (core * 0.75 - th.R) * u * u) * th.Scale, 0.15 + 0.4 * th.Wide + th.Lift * 4 * u * (1 - u))
		end
		threads[i] = th
	end

	-- Specks fly off along the edge and are bent in: the pull is worked out so that every one of them ends in the black, drawn out into a thread and gold.
	local specks, flames = {}, {}
	local life = if warning then 1.5 else 1
	for i, p in { { 0.93, 0.4, 3, 20 }, { 0.72, 2.6, 0.5, 14 }, { 0.86, 4.3, 13, 16 } } do -- how far out, where, how high, how many a second
		if warning and i == 3 then break end
		local from = radius * p[1]
		local speed = Vector3.new(0.83 * from, p[3], 0.2 * from).Magnitude / life
		local anchor = Instance.new("Attachment")
		anchor.Parent = root
		local e = source(ctx, anchor, { Texture = SPECK, Color = fade(HER.Speck, HER.Rose, HER.Gold), LightEmission = Comfort.flash(0.75), Rate = 0, EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(5, 5),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Lifetime = NumberRange.new(life * 0.92, life * 1.05), Speed = NumberRange.new(speed * 0.9, speed * 1.05), ZOffset = 1.8,
			Size = seq({ { 0, 0.3 }, { 0.2, 0.75, 0.3 }, { 0.8, 0.65, 0.2 }, { 1, 0.25 } }), Squash = seq({ { 0, 0 }, { 0.5, 0.5 }, { 1, 2.4 } }), Transparency = seq({ { 0, 1 }, { 0.12, 0.1 }, { 0.9, 0.1 }, { 1, 1 } }) })
		if e then table.insert(specks, { Emitter = e, Anchor = anchor, From = from, Angle = heavy + p[2], Rise = p[3], Rate = if Fx then Fx.count(p[4]) else p[4] }) end
	end
	for i, a in { 0.25, 2.75 } do
		if warning and i == 2 then break end
		local anchor, at = Instance.new("Attachment"), round(a, core, 0.2)
		anchor.CFrame, anchor.Parent = CFrame.lookAt(at, at + round(a + math.pi / 2, 1, 0.4) - round(a, 0.35, 0)), crown
		local e = source(ctx, anchor, { Texture = FLAME, Color = fade(HER.Cream, HER.Cream:Lerp(HER.Burnt, 0.35)), LightEmission = Comfort.flash(0.55), Rate = 0, EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(14, 10),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = NumberRange.new(-20, 20), Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(2, 4), ZOffset = 2.3,
			Size = seq({ { 0, 0.5 }, { 0.35, 1.7, 0.5 }, { 1, 0.4 } }), Squash = seq({ { 0, 0.4 }, { 1, 1.2 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.25 }, { 0.6, 0.5 }, { 1, 1 } }) })
		if e then table.insert(flames, e) end
	end

	local beat = 0
	animate(root, lifetime, function(elapsed)
		if edge[1].Arc.Beam.Enabled == false then -- the blow has taken over: only the last specks are still on their way
			for _, s in specks do s.Emitter.Enabled = false end
			for _, e in flames do e.Enabled = false end
			return
		end
		local time = elapsed + age
		local over = time - duration -- since the blow, or since the pull let go
		local flow, swell, stands, dark, lit, pace, night
		if warning then
			local left = math.clamp(-over / duration, 0, 1)
			local gone = 1 - smooth((over - WAITS) / SWELL) -- no blow came: she was broken off
			flow = over * (1 - 0.425 * left) -- creeps at first, and is as fast as the pull when the pull begins
			swell = smooth(1 + over / SWELL) * gone
			stands, dark = smooth(time / EDGE) * gone, 0.8 * smooth((1 - left) / 0.8) * gone
			lit, pace = (0.7 * smooth((0.65 - left) / 0.6) + 0.3 * swell) * gone, (0.35 + 0.65 * (1 - left)) * gone
			night = 0.3 * dark
		else
			local came = if follows then 1 else smooth(elapsed / 0.35) -- who comes late did not see the warning
			local shut = 1 - smooth(over / CLEARS)
			flow, swell = time, 1 - smooth(time / 0.5)
			stands, dark = (if follows then 1 else smooth(elapsed / EDGE)) * (1 - smooth(over / SWELL)), (0.8 + 0.2 * smooth(time / SWELL)) * came * shut
			lit, pace = came, came * WuEffects.collapseScale(over)
			night = (0.24 + 0.3 * smooth(1 + over / 0.6)) * came * shut -- closes in just before the end, then thins out
		end
		beat += 1
		local calm = beat > 1 and stands >= 1 and swell <= 0
		for i, e in edge do -- it stands whole with reduced flashes too; at rest it is enough to look after a quarter of the strokes each frame
			if not calm then
				e.Now = e.Wide * (1 + 0.3 * swell)
				bend(e.Arc, e.Way, 0, 1, e.Tilt, e.Now * 0.3, e.Now)
			elseif (i + beat) % 4 ~= 0 then continue end
			show(e.Arc, ragged(stands * (0.85 + Comfort.flash(0.15 * swell)), i * 3.1, -flow * 0.5, 0.6))
		end
		for _, d in heart do
			setPlate(d.Arc, d.At, d.Half * (if warning then 0.6 + 0.5 * dark else 1), d.Yaw + flow * d.Turn, if arrived(d.Arc.Beam.Texture) then 0.96 * dark else 0)
		end
		for _, v in veil do setPlate(v.Arc, v.At, radius * 1.1, v.Yaw, if arrived(SMOKE) then night else 0) end

		crown.CFrame = CFrame.new(center) * CFrame.Angles(0, -(heavy + flow * 0.3), 0)
		close = if warning then 0 else smooth(over / 0.45)
		for i, lick in licks do -- the rim shuts from its open side towards the heavy one
			if close > 0 then lick.Lay() end
			if calm and (i + beat) % 2 ~= 0 then continue end
			show(lick.Arc, ragged(Comfort.flash(lick.Strength * lit * (if warning then 1 else 1 - smooth((over - lick.Wait) / 0.2))), i * 5.3, flow * 0.9, 0.2))
		end
		for i, piece in needles do
			if calm and (i + beat) % 4 ~= 0 then continue end
			show(piece, thinned(Comfort.flash(lit * (1 - close) * (0.75 + 0.25 * math.sin(flow * (1.7 + 0.4 * i) + i * 2)))))
		end
		for i, th in threads do
			local k = flow / th.Cycle + th.Start
			local turn = math.floor(k)
			local u = k - turn
			local head = math.max(u, 0.04)
			th.A, th.R, th.Scale = th.Angle + turn * 2.4, radius * (0.5 + 0.44 * ((th.Out + turn * 0.618034) % 1)), if warning then 1 else math.max(WuEffects.collapseScale(over), 0.05)
			bend(th.Arc, th.Way, math.clamp(u - th.Long, 0, head - 0.04), head, th.Tilt, th.Wide * 0.35, th.Wide * (1 - 0.6 * u * u))
			show(th.Arc, ragged(Comfort.flash(0.9 * pace * math.min(smooth(u / 0.2), smooth((1 - u) / 0.14))), i * 2.7, flow * 0.6, 0.15))
		end
		for _, s in specks do
			local a = s.Angle + flow * 0.3
			local at, way = round(a, s.From, 0.3), round(a + math.pi / 2, 0.83 * s.From, s.Rise) - round(a, 0.2 * s.From, 0) -- where it would be, never bent, at the end of its life
			s.Anchor.CFrame = CFrame.lookAt(at, at + way)
			s.Emitter.Acceleration = (round(a + 1, core * 0.4, 0.6) - at - way) * 2 / (life * life)
			s.Emitter.Rate, s.Emitter.Enabled = s.Rate * pace, over < (if warning then 0 else -0.5)
		end
		for _, e in flames do e.Rate, e.Enabled = 18 * lit, lit > 0.2 and over < 0 end
	end)
end

local function gravity(ctx: Context, center: Vector3, radius: number, duration: number, age: number, warning: boolean)
	local name = "WuGravityWarning"
	if Torn and Torn.on("SovereignWu") then star(ctx, center, radius, duration, age, warning); return end
	if warning then
		local root = replaceGroup(ctx, name, duration - age, PART)
		if not root then return end
		root.Position = center
		local rim = circle(root, VIOLET)
		animate(root, duration - age, function(elapsed)
			local charge = WuEffects.drawProgress((elapsed + age) / duration)
			drawCircle(rim, radius, 1, 0.24 + 0.12 * charge, 0.38 + 0.26 * charge)
		end)
		return
	end
	local previous = findGroup(ctx, name)
	if previous then previous:Destroy() end
	local lifetime = duration + COLLAPSE - age
	local root = group(ctx, "WuGravityLens", lifetime, LENS)
	if not root then return end
	root.Position = center
	local discRadius, rimRadius, innerRadius = WuEffects.lensRadii(radius)
	-- The dark at its heart: five soft sheets of it turning slowly over one another, with no edge. It was a glossy cylinder, a lid that
	-- mirrored the sun and had corners in its rim (Pipeline's film of version 836, 24 Dec). Three left the ground 28% of its light, the lid 6%.
	local dark = {}
	for i = 1, 5 do
		dark[i] = plate(root, SMOKE, BLACK)
		dark[i].Beam.Name, dark[i].Beam.LightEmission = "WuLensDark", 0
	end
	local rim = circle(root, VIOLET)
	local inner = { arc(root, VIOLET), arc(root, VIOLET), arc(root, VIOLET) }
	local particles = {}
	for index = 0, 2 do
		local point = arcFrame(radius * 0.94, index * TAU / 3).Position + Vector3.yAxis * 0.22
		local anchor = Instance.new("Attachment")
		anchor.CFrame, anchor.Parent = CFrame.lookAt(point, Vector3.zero), root
		local dust = Instance.new("ParticleEmitter")
		dust.Texture, dust.Color = SPECK, ColorSequence.new(VIOLET, BLACK)
		dust.EmissionDirection, dust.SpreadAngle = Enum.NormalId.Front, Vector2.new(6, 4)
		dust.Lifetime, dust.Speed, dust.Rate = NumberRange.new(0.43, 0.50), NumberRange.new(radius * 1.05, radius * 1.2), 14
		dust.Acceleration = -flatDirection(point) * radius * 2
		dust.LightEmission, dust.LightInfluence = Comfort.flash(0.36), 0
		dust.Size = NumberSequence.new(0.26, 0.05)
		dust.Transparency = NumberSequence.new(1 - Comfort.flash(0.64), 1)
		dust.Parent = anchor
		particles[index + 1] = dust
	end
	animate(root, lifetime, function(elapsed)
		local time = elapsed + age
		local scale = WuEffects.collapseScale(time - duration)
		local diameter = math.max(0.05, discRadius * 2 * scale)
		for i, sheet in dark do
			local yaw = i * 2.1 + time * (if i % 2 == 0 then -0.15 else 0.13) * i
			setPlate(sheet, Vector3.new(math.cos(yaw), 0, math.sin(yaw)) * diameter * 0.04 * (i - 3) + Vector3.yAxis * (i * 0.012 - 0.03), diameter * (0.68 + 0.07 * i), yaw, if arrived(SMOKE) then Comfort.flash(0.94 * scale) else 0)
		end
		drawCircle(rim, rimRadius * scale, 1, 0.33 * scale, 0.93 * scale)
		local alpha = NumberSequence.new(1 - Comfort.flash(0.56 * scale))
		for i, piece in inner do
			setArc(piece, innerRadius * scale, time * 0.42 + (i - 1) * TAU / 3, TAU * 0.26, 0.15 * scale, alpha)
		end
		for _, dust in particles do dust.Enabled = time < duration - 0.2 end
	end)
end

-- The whole floor burns, 260 studs across, and nothing near the player said so: five small flames stood at the figure's points, 130 studs off
-- (measured, 24 Dec 2026). Now the stone round him cracks and heats while it is warned, and tongues of fire and black smoke stand on it while it burns.
local FIRE = "rbxasset://textures/particles/explosion01_core_main.dds"
local PATCHES = { Vector3.new(0, 0, 0), Vector3.new(16, 0, 9), Vector3.new(-15, 0, 11), Vector3.new(-3, 0, -18) }
local PATCH, CELL, CRACKS = 22, 19, 9 -- studs: a bed of flames, a square of cracked floor; how many squares round him
type Floor = { Beds: { Part }, Fires: { ParticleEmitter }, Cracks: { Arc }, Shown: { boolean }, Cell: Vector3? }

-- As soon as she stands in this client's world: her pictures stay in use as hair-thin, all but clear strips on her (WyrmEffects.ready has the reason)
-- and her sounds are fetched. Her first spears froze the picture for a second and her first fire for a quarter (version 836).
local SOUNDS = { "Swing_SovereignWu_SoulSpears", "Swing_SovereignWu_StarlessSingularity", "Swing_SovereignWu_BloodflameRitual", "GithubWhooshLight",
	"WuTeleportGather", "WuVanish", "WuArrive", "WuTeleportGather_P2", "WuVanish_P2", "WuArrive_P2" }
function WuEffects.ready(root: BasePart)
	if root:FindFirstChild("WuPicture") then return end
	for _, picture in { CRACK } do
		local kept = plate(root :: any, picture, CRIMSON)
		kept.Beam.Name = "WuPicture"
		setPlate(kept, Vector3.zero, 0.01, 0, 0.02)
		arrived(picture)
	end
	if Audio then Audio.preload(SOUNDS) end
end

local function cracks(root: Part, color: Color3): { Arc }
	local all = {}
	for i = 1, CRACKS do
		all[i] = plate(root, CRACK, color)
		all[i].Beam.Name = "WuRitualCrack"
	end
	return all
end

local function burning(root: Part, warning: boolean): Floor
	local floor: Floor = { Beds = {}, Fires = {}, Cracks = {}, Shown = {}, Cell = nil }
	local function emit(bed: Part, properties: { [string]: any })
		local e = Instance.new("ParticleEmitter")
		e.EmissionDirection, e.Rotation = Enum.NormalId.Top, NumberRange.new(-14, 14)
		for key, value in properties do (e :: any)[key] = value end
		e.Parent = bed
		table.insert(floor.Fires, e)
	end
	for i in PATCHES do
		local bed = part("WuRitualFloor", CRIMSON, Enum.Material.SmoothPlastic)
		bed.Size, bed.Transparency, bed.Parent = Vector3.new(PATCH, 0.2, PATCH), 1, root
		floor.Beds[i] = bed
		-- low licks while the stone heats, tongues taller than a man while it burns
		emit(bed, { Texture = FIRE, LightEmission = Comfort.flash(0.45), LightInfluence = 0.1, Rate = if warning then 5 else 30,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 176, 120)), ColorSequenceKeypoint.new(0.3, Color3.fromRGB(214, 48, 44)), ColorSequenceKeypoint.new(1, Color3.fromRGB(58, 6, 18)) }),
			Size = if warning then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(1, 0.2) })
				else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(0.3, 3.4, 0.9), NumberSequenceKeypoint.new(1, 0.6) }),
			Squash = NumberSequence.new(if warning then 1 else 1.6), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 1 - Comfort.flash(0.85)), NumberSequenceKeypoint.new(0.6, 1 - Comfort.flash(0.55)), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.3, 0.7), Speed = if warning then NumberRange.new(1, 3) else NumberRange.new(5, 12), SpreadAngle = Vector2.new(7, 7), RotSpeed = NumberRange.new(-40, 40) })
	end
	-- soot over all of it: what makes the fire read against a dark floor and is left hanging when it dies
	emit(floor.Beds[1], { Texture = SMOKE, LightEmission = 0, LightInfluence = 0.4, Rate = if warning then 6 else 24, Color = ColorSequence.new(Color3.fromRGB(30, 20, 24), BLACK),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7, 2) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.5), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(5, 11), SpreadAngle = Vector2.new(14, 14) })
	floor.Cracks = cracks(root, Color3.fromRGB(255, 92, 60))
	return floor
end
-- The beds go with the point the camera looks at; the cracks stay where they are in the stone, and a new square opens far off as he moves on. Neither
-- passes the edge of what really burns: the safe corners of her court stay clear. `heat` 0-1.
local function lay(floor: Floor, center: Vector3, radius: number, heat: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local own = Vector3.new(eye.X + look.X * 12, center.Y, eye.Z + look.Z * 12) - center
	for i, bed in floor.Beds do
		local off = own + PATCHES[i]
		local reach = radius - PATCH / math.sqrt(2) -- a bed's own corner
		if off.Magnitude > reach then off = off.Unit * reach end
		bed.Position = center + off
	end
	local cell = Vector3.new(math.round(own.X / CELL), 0, math.round(own.Z / CELL))
	if cell ~= floor.Cell then
		floor.Cell = cell
		for i, crack in floor.Cracks do
			local x, z = cell.X + (i - 1) % 3 - 1, cell.Z + (i - 1) // 3 - 1
			local function chance(n: number): number return (math.sin(x * 12.99 + z * 78.23 + n * 37.7) * 43758.55) % 1 end -- a square always cracks the same way
			local half = CELL * (0.55 + 0.25 * chance(1))
			local at = Vector3.new((x + chance(2) * 0.5 - 0.25) * CELL, 0, (z + chance(3) * 0.5 - 0.25) * CELL)
			local yaw = chance(4) * TAU
			local along = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
			local side = Vector3.new(-along.Z, 0, along.X)
			floor.Shown[i] = at.Magnitude + half * math.sqrt(2) <= radius
			crack.Start.WorldCFrame, crack.Finish.WorldCFrame = CFrame.fromMatrix(center + at - along * half, along, side), CFrame.fromMatrix(center + at + along * half, along, side)
			crack.Beam.Width0, crack.Beam.Width1 = half * 2, half * 2
		end
	end
	local ready = arrived(CRACK)
	for i, crack in floor.Cracks do crack.Beam.Transparency = NumberSequence.new(if ready and floor.Shown[i] then 1 - Comfort.flash(0.9 * math.clamp(heat, 0, 1)) else 1) end
end

-- Her ritual, torn: gold heats in the stone round him up to the blow, sparks fly up off it (the ground is what hurts, so up is the way out), and then five
-- fires stand on it at their own height and lean: burnt gold at the foot, rose and violet higher up, dark smoke.
-- At most: 9 strips, 7 emitters, some 130 particles for the second it burns.
local function pyres(ctx: Context, center: Vector3, forward: Vector3, radius: number, duration: number, age: number, warning: boolean)
	local function track(p: Part) ctx.Track(p, ctx.Source) end
	if warning then Torn.patch(center, forward, radius, TAU, "Eclipse", workspace:GetServerTimeNow() + duration - age, track)
	else Torn.hold(center, radius, duration - age, "Eclipse", track) end
	local follows = not warning and takeOver(ctx, "WuRitualWarning")
	local lifetime = duration - age + (if warning then 1.1 else 0.9)
	local root = replaceGroup(ctx, if warning then "WuRitualWarning" else "WuRitual", lifetime, if warning then EMBERS else PART)
	if not root then return end
	root.Position = center
	local floor: Floor = { Beds = {}, Fires = {}, Cracks = cracks(root, HER.Burnt), Shown = {}, Cell = nil }
	for _, crack in floor.Cracks do crack.Beam.ZOffset = 2 end -- over the marked ground's dark, as its own cracks are
	local function add(e: ParticleEmitter?) if e then table.insert(floor.Fires, e) end end
	if warning then
		local bed = part("WuRitualFloor", BLACK, Enum.Material.SmoothPlastic)
		bed.Size, bed.Parent = Vector3.new(PATCH, 0.2, PATCH), root
		floor.Beds[1] = bed
		add(source(ctx, bed, { Texture = SPARK, Color = fade(HER.Cream, HER.Gold, HER.Burnt), LightEmission = Comfort.flash(0.8), Rate = 0, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(16, 16), Orientation = Enum.ParticleOrientation.VelocityParallel,
			Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(3, 11), Size = seq({ { 0, 0.5 }, { 0.3, 1.1, 0.5 }, { 1, 0.2 } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.1 }, { 0.6, 0.4 }, { 1, 1 } }) }))
	else
		local random = Random.new(math.floor(center.X * 5 + center.Z * 11))
		-- round the watcher, not strewn over 260 studs of floor, and never close enough to hide a blow
		local seen = ctx.Camera.CFrame.Position + ctx.Camera.CFrame.LookVector * 14 - center
		local function burn(host: Attachment, size: number, texture: string, color: ColorSequence, light: number, rate: number, rise: number)
			add(source(ctx, host, { Texture = texture, Color = color, LightEmission = light, Rate = rate, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(random:NextNumber(6, 16), random:NextNumber(6, 16)),
				Orientation = Enum.ParticleOrientation.VelocityParallel, Lifetime = NumberRange.new(0.35, 0.8), Speed = NumberRange.new(size * 2 * rise, size * 4.5 * rise), Acceleration = Vector3.new(random:NextNumber(-9, 9), size, random:NextNumber(-9, 9)), -- each leans its own way
				Rotation = NumberRange.new(-16, 16), RotSpeed = NumberRange.new(-20, 20), Squash = NumberSequence.new(0.5, 1.4),
				Size = seq({ { 0, size * 0.4, size * 0.15 }, { 0.35, size, size * 0.3 }, { 1, size * 0.25 } }), Transparency = seq({ { 0, 0.9 }, { 0.15, 0.25 }, { 0.55, 0.45 }, { 1, 1 } }) }))
		end
		for i, size in { 6.5, 5, 3.4, 2.4, 1.8 } do
			local a, r = i * 2.4 + random:NextNumber(-0.6, 0.6), random:NextNumber(19, if size > 4 then 34 else 44)
			local stands = Vector3.new(seen.X + math.cos(a) * r, 0, seen.Z + math.sin(a) * r)
			local host = Instance.new("Attachment")
			host.Position = if stands.Magnitude > radius * 0.95 then stands.Unit * radius * 0.95 else stands
			host.Parent = root
			-- the fire's own picture is orange: tinted cream it burns gold, tinted violet it would turn dark red. So what is violet is made of soft cloud.
			if size > 4 then
				burn(host, size, FLAME, fade(HER.Cream, HER.Cream, HER.Cream:Lerp(HER.Burnt, 0.5)), Comfort.flash(0.45), 22, 0.8)
				burn(host, size * 1.1, SMOKE, fade(HER.Rose, HER.Violet, HER.Plum, HER.Night), Comfort.flash(0.3), 14, 1.6)
			else burn(host, size, SMOKE, fade(HER.Gold, HER.Rose, HER.Violet, HER.Night), Comfort.flash(0.5), 22, 1) end
		end
	end
	lay(floor, center, radius, 0)
	if not warning and age < 0.5 then -- all 27 damage lands at once: the floor is on fire in that frame
		for _, fire in floor.Fires do pcall(function() fire:Emit(6) end) end
	end
	local shown = -1
	animate(root, lifetime, function(elapsed)
		local time = elapsed + age
		local heat = if warning then math.min(time / duration, 1) ^ 1.4 * 0.85 * (1 - smooth((time - duration - WAITS) / SWELL))
			else (if follows then 0.85 + 0.15 * smooth(elapsed / 0.35) else smooth(elapsed / 0.35)) * (1 - smooth((time - duration) / 0.6))
		lay(floor, center, radius, heat)
		if math.floor(heat * 12) ~= shown then
			shown = math.floor(heat * 12)
			for _, crack in floor.Cracks do crack.Beam.Color = ColorSequence.new(HER.Burnt:Lerp(HER.Gold, heat)) end
		end
		for _, fire in floor.Fires do
			if warning then fire.Rate = 38 * heat end
			fire.Enabled = time < duration - (if warning then 0 else 0.1)
		end
	end)
end

local function ritual(ctx: Context, center: Vector3, forward: Vector3, radius: number, duration: number, age: number, warning: boolean)
	if Torn and Torn.on("SovereignWu") then pyres(ctx, center, forward, radius, duration, age, warning); return end
	local previous = findGroup(ctx, "WuRitualWarning")
	if previous then
		if not warning then forward = previous.CFrame.LookVector end
		previous:Destroy()
	end
	-- The embers burn on into the first flames, and the last flames burn out: neither goes in one frame.
	local tail = if warning then 0.15 else 1.3 -- the soot's longest life
	local root = group(ctx, if warning then "WuRitualWarning" else "WuRitual", duration - age + tail,
		RITUAL)
	if not root then return end
	root.CFrame = CFrame.lookAt(center, center + forward)
	local vertices = WuEffects.pentagon(center, radius, forward)
	local rim = circle(root, CRIMSON)
	local edges, floor = {}, burning(root, warning)
	for i in vertices do
		local edge = part("WuRitualEdge", CRIMSON, Enum.Material.Neon)
		edge.Parent = root
		edges[i] = edge
	end
	lay(floor, center, radius, if warning then 0 else 1)
	for _, fire in floor.Fires do
		if not warning and age < 0.5 then pcall(function() fire:Emit(18) end) end -- all 27 damage lands at once: the floor is on fire in that frame
	end
	animate(root, duration - age + tail, function(elapsed)
		local time = elapsed + age
		local draw = if warning then WuEffects.drawProgress(time / duration) else 1
		local opacity = if warning then 0.54 else 0.82 * WuEffects.drawProgress((duration - time) / 0.32)
		drawCircle(rim, radius, draw, 0.26, opacity)
		for i, edge in edges do
			local start, finish = vertices[i], vertices[i % 5 + 1]
			local fraction = math.clamp(draw * 5 - (i - 1), 0, 1)
			local tip = start:Lerp(finish, fraction)
			edge.Size = Vector3.new(0.22, 0.065, math.max(0.05, (tip - start).Magnitude))
			edge.CFrame = CFrame.lookAt((start + tip) * 0.5, (start + tip) * 0.5 + (finish - start))
			edge.Transparency = if fraction > 0 then 1 - Comfort.flash(opacity) else 1
		end
		-- the stone heats toward the blow, so it also says when; then it cools behind the last flames
		lay(floor, center, radius, if warning then (time / duration) ^ 1.4 * 0.75 else 1 - math.max(time - duration, 0) / 0.6)
		for _, fire in floor.Fires do fire.Enabled = time < duration end
	end)
end

-- A spear's colour and length, and with the new looks the light in its heart: gold in her second form, starlight before.
local function spearColor(entity: Caster?): (Color3, number, Color3?)
	local second = entity ~= nil and entity.Model:GetAttribute("AsuraBossPhase") == 2
	if Torn and Torn.on("SovereignWu") then
		if second then return HER.Rose:Lerp(HER.Violet, 0.35), 3.7, HER.Core end
		return HER.Violet, 5.2, HER.Speck
	end
	if second then return CRIMSON, 3.7 end
	return VIOLET, 5.2
end

-- The body of a spear, soft and torn: a thorn of light drawn out to nothing, a crooked shred of her violet dragged off it, and loose fire streaming back.
-- No two alike. The part itself is only the spark in its heart, so that a spear coming straight at the eye still shows a point.
type Thorn = { Light: Arc, Shred: Arc, Fire: ParticleEmitter? }
local function thorn(ctx: Context, spear: Part, index: number, color: Color3, heart: Color3, length: number): Thorn
	local own = index * 0.618034 % 1
	local aside = if index % 2 == 0 then -1 else 1
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Scale, mesh.Offset = Enum.MeshType.Sphere, Vector3.new(1, 0.75, 0.3 + 0.2 * own), Vector3.new(0, 0, -0.2 * length)
	mesh.Parent = spear
	local function strand(name: string, picture: string, tint: ColorSequence, light: number, from: Vector3, to: Vector3, bow: number, w0: number, w1: number): Arc
		local piece = strip(spear, name, picture, tint, light, 0)
		local function along(turn: number, at: Vector3): CFrame return CFrame.fromMatrix(at, Vector3.new(math.sin(turn), 0, math.cos(turn)), Vector3.yAxis) end
		piece.Start.CFrame, piece.Finish.CFrame = along(bow, from), along(-bow * 0.6, to)
		piece.Beam.FaceCamera, piece.Beam.CurveSize0, piece.Beam.CurveSize1, piece.Beam.Width0, piece.Beam.Width1 = true, length * 0.35, length * 0.35, w0, w1
		return piece
	end
	local heavy = 0.7 + own * 0.8
	return {
		Light = strand("WuThorn", SPARK, fade(heart, heart, color), 0.9, Vector3.new(0, 0, -0.56 * length), Vector3.new(0.15 * aside, 0.1 * own, 0.5 * length), 0.12 * aside, 2.2 + own, 1.6),
		Shred = strand("WuShred", STREAK, fade(color, color, HER.Indigo), 0.5, Vector3.new(0, 0, -0.36 * length), Vector3.new((0.3 + 0.4 * own) * aside, 0.5 * own - 0.25, 0.8 * length), -0.5 * aside, 0.5, 1 + own),
		Fire = source(ctx, spear, { Texture = SMOKE, Color = fade(heart, color, color:Lerp(HER.Indigo, 0.6), HER.Night), LightEmission = Comfort.flash(0.7), Rate = 40, EmissionDirection = Enum.NormalId.Back, SpreadAngle = Vector2.new(24, 24),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Lifetime = NumberRange.new(0.12, 0.2 + 0.2 * heavy), Speed = NumberRange.new(0.5, 4 * heavy), Rotation = NumberRange.new(-30, 30), Squash = NumberSequence.new(0.6, 1.6),
			Size = seq({ { 0, 0.6 * heavy, 0.2 }, { 0.3, 1.3 * heavy, 0.4 }, { 1, 0.3 } }), Transparency = seq({ { 0, 0.8 }, { 0.2, 1 - Comfort.flash(0.7) }, { 1, 1 } }) }),
	}
end
local function kindle(body: Thorn, o: number, seed: number, time: number)
	show(body.Light, thinned(o))
	show(body.Shred, ragged(o, seed * 4.7, time * 1.5, 0.1))
end

local function gather(ctx: Context, entity: Caster?, cast: Vector3, forward: Vector3, duration: number, age: number)
	local sourceRoot = if entity then entity.Root else nil
	local root = replaceGroup(ctx, "WuSpearGather", duration - age, { Parts = 6, Emitters = 0, Lights = 0 })
	if not root then return end
	local color, length, heart = spearColor(entity)
	local chest = if entity then entity.Model:FindFirstChild("Spine2", true) else nil
	local silhouettes, bodies = {}, {}
	for i = 1, 5 do
		local spear = part("WuSpearSilhouette", heart or color, Enum.Material.Neon)
		spear.Size, spear.Parent = Vector3.new(0.14, 0.14, length * 0.86), root
		if heart then bodies[i] = thorn(ctx, spear, i, color, heart, length * 0.86) end
		silhouettes[i] = spear
	end
	animate(root, duration - age, function(elapsed)
		if sourceRoot and not sourceRoot.Parent then root:Destroy(); return end
		local origin = if chest and chest:IsA("Bone") and chest.Parent then chest.TransformedWorldCFrame.Position
			elseif sourceRoot then sourceRoot.Position + Vector3.yAxis * (sourceRoot.Size.Y * 0.95)
			else cast + Vector3.yAxis * 8
		local frame = CFrame.lookAt(origin, origin + forward)
		local progress = (elapsed + age) / duration
		for i, spear in silhouettes do
			local offset = WuEffects.spearGatherOffset(i, progress)
			local pitch, yaw = 0, (3 - i) * math.rad(5)
			if heart then -- held at odd heights and angles, drawn level as they are let go
				offset += Vector3.new(math.sin(i * 4.1) * 0.7, math.sin(i * 2.4) * 1.1, 0) * (1 - 0.6 * progress)
				local loose = 1 - 0.8 * WuEffects.drawProgress(progress)
				pitch, yaw = math.sin(i * 3.3 + 0.6) * 0.34 * loose, yaw + math.sin(i * 1.7) * 0.22 * loose
			end
			local position = frame:PointToWorldSpace(offset)
			local aim = (frame * CFrame.Angles(pitch, yaw, 0)).LookVector
			local seen = WuEffects.drawProgress(progress * 2)
			spear.CFrame = CFrame.lookAt(position, position + aim)
			spear.Transparency = 1 - Comfort.flash(0.44 * seen)
			if bodies[i] then kindle(bodies[i], Comfort.flash(0.85 * seen), i, elapsed) end
		end
	end)
end

type Flight = { From: Vector3, To: Vector3, Direction: Vector3, At: number, Hit: boolean, Loose: boolean? }
local flights: { [Part]: Flight } = {}

local function projectile(ctx: Context, cue: Cue, origin: Vector3, entity: Caster?, target: BasePart?)
	local volley = findGroup(ctx, "WuSpearVolley")
	if not volley then return end
	local data = cue.Data
	local name = `WuSpear_{data.attack}_{data.index}`
	local current = volley:FindFirstChild(name)
	local core = if current and current:IsA("Part") then current else nil
	local flight = if core then flights[core] else nil
	local now = os.clock()
	if core and flight then
		if flight.Hit then return end
		local direction = origin - flight.To
		if direction.Magnitude > 0.001 then
			flight.Direction = direction.Unit
			-- each spear that waited its beat is heard as it leaves; the first goes with the move's own sound
			if not flight.Loose and data.index ~= 1 and Audio then Audio.at("GithubWhooshLight", origin, 0.6) end
			flight.Loose = true
		end
		flight.From, flight.To, flight.At, flight.Hit = core.Position, origin, now, data.state == "hit"
		return
	end

	local used = usage(ctx)
	if WuEffects.plan(used, 1, PART) == 0 then return end
	local lit = data.index == 1 and WuEffects.plan(used, 1, { Parts = 1, Emitters = 0, Lights = 1 }) == 1
	local color, length, heart = spearColor(entity)
	local spear = part(name, heart or color, Enum.Material.Neon)
	local toward = if target then target.Position - origin else Vector3.zero
	local direction = if toward.Magnitude > 0.001 then toward.Unit
		elseif entity and entity.Root then entity.Root.CFrame.LookVector else -Vector3.zAxis
	spear.Size, spear.CFrame = Vector3.new(0.30, 0.22, length), CFrame.lookAt(origin, origin + direction)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, 0.14, length / 2), Vector3.new(0, -0.14, length / 2)
	a.Parent, b.Parent = spear, spear
	local trail = Instance.new("Trail")
	local body: Thorn? = nil
	if heart then
		body = thorn(ctx, spear, data.index, color, heart, length)
		a.Position, b.Position = Vector3.new(0, 0.34, length * 0.3), Vector3.new(0, -0.22, length * 0.3)
		trail.Texture, trail.TextureMode = STREAK, Enum.TextureMode.Stretch
	end
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.FaceCamera = a, b, TRAIL_LIFE, true
	local tail = if heart then HER.Indigo elseif length < 4 then Color3.fromRGB(82, 7, 25) else Color3.fromRGB(83, 142, 124)
	trail.Color = ColorSequence.new(color, tail)
	trail.LightEmission, trail.LightInfluence, trail.MinLength = Comfort.flash(0.55), 0, 0.04
	trail.Transparency, trail.WidthScale = NumberSequence.new(1 - Comfort.flash(0.65), 1), NumberSequence.new(1, 0)
	trail.Parent = spear
	local light: PointLight? = nil
	if lit then
		light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = color, 7, Comfort.flash(0.36)
		light.Parent = spear
	end
	local motion: Flight = { From = origin, To = origin, Direction = direction, At = now, Hit = data.state == "hit" }
	flights[spear] = motion
	spear.Parent = volley
	spear.Destroying:Connect(function() flights[spear] = nil end)
	-- The tracked volley owns the flight deadline. Stale samples can expire a spear sooner.
	animate(spear, math.huge, function()
		local elapsed = os.clock() - motion.At
		local fade = if motion.Hit then 0.04 else 0.20
		local opacity = 1 - WuEffects.drawProgress((elapsed - fade) / SPEAR_SAMPLE)
		if elapsed >= fade + SPEAR_SAMPLE + TRAIL_LIFE then spear:Destroy(); return end
		local position = motion.From:Lerp(motion.To, math.min(1, elapsed / SPEAR_SAMPLE))
		spear.CFrame = CFrame.lookAt(position, position + motion.Direction)
		spear.Transparency = 1 - Comfort.flash(0.88 * opacity)
		trail.Enabled = elapsed < fade + SPEAR_SAMPLE and (not body or arrived(STREAK))
		if body then
			kindle(body, Comfort.flash(0.95 * opacity), data.index, os.clock())
			if body.Fire then body.Fire.Enabled = elapsed < fade end
		end
		if light then light.Brightness = Comfort.flash(0.36 * opacity) end
	end)
end

function WuEffects.cue(cue: Cue, origin: Vector3, entity: Caster?, target: BasePart?, track: Track, areas: Areas)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local ctx: Context = { Source = cue.Source, Camera = camera, Track = track, Areas = areas }
	local d = cue.Data
	if cue.Kind == "BossProjectile" then
		projectile(ctx, cue, origin, entity, target)
		return
	end
	local move = moves[d.move]
	local warning = cue.Kind == "Telegraph"
	local radius = tonumber(d.radius) or move.Radius
	local start = tonumber(d.start) or cue.Time
	local age = math.max(0, workspace:GetServerTimeNow() - (if warning then cue.Time else start))
	local duration = if warning then (tonumber(d.impact) or cue.Time + move.Windup) - cue.Time
		else tonumber(d.duration) or move.Duration or radius / (tonumber(d.speed) or move.Speed or 36) + 1
	local bias = Vector3.yAxis * 0.13
	local caster = Vector3.new(tonumber(d.ox) or origin.X, origin.Y, tonumber(d.oz) or origin.Z)
	local forward = if warning and (origin - caster).Magnitude > 0.01 then flatDirection(origin - caster)
		elseif entity and entity.Root then flatDirection(entity.Root.CFrame.LookVector) else -Vector3.zAxis
	if d.move == "SoulSpears" then
		if warning then gather(ctx, entity, caster, forward, duration, age)
		else
			local silhouettes = findGroup(ctx, "WuSpearGather")
			if silhouettes then silhouettes:Destroy() end
			replaceGroup(ctx, "WuSpearVolley", duration - age, PART)
		end
	elseif d.move == "StarlessSingularity" then
		local center = if warning then origin + Vector3.yAxis * 0.3
			else Vector3.new(tonumber(d.ax) or origin.X, origin.Y, tonumber(d.az) or origin.Z)
		gravity(ctx, center + bias, radius, duration, age, warning)
	elseif d.move == "BloodflameRitual" then
		-- Ritual damage uses the arena center at impact, even when Wu casts from its edge.
		local arena = World.Bosses.SovereignWu.Arena.Center
		local center = if warning then Vector3.new(arena.X, origin.Y + 0.3, arena.Z) else origin
		ritual(ctx, center + bias, forward, radius, duration, age, warning)
	end
end

local function soft(parent: Instance, color: Color3, emission: number): Arc
	local piece = arc(parent :: Part, color)
	piece.Beam.Texture, piece.Beam.Segments, piece.Beam.LightEmission = SMOKE, 1, Comfort.flash(emission)
	return piece
end

local function dark(parent: Instance, edge: Color3): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate, e.LightInfluence, e.LightEmission = SMOKE, 0, 0, 0
	e.Color = ColorSequence.new(BLACK, edge:Lerp(BLACK, 0.7))
	e.RotSpeed, e.Rotation = NumberRange.new(-60, 60), NumberRange.new(0, 360)
	e.Parent = parent
	return e
end

local function blinkGather(ctx: Context, entity: Caster?, origin: Vector3, span: number, hold: number, edge: Color3, phaseTwo: boolean)
	local root = replaceGroup(ctx, "WuBlinkGather", hold, { Parts = 1, Emitters = 1, Lights = 0 })
	if not root then return end
	local model = if entity then entity.Model else nil
	local function bone(name: string): Bone?
		local found = if model then model:FindFirstChild(name, true) else nil
		return if found and found:IsA("Bone") then found else nil
	end
	local chest, left, right = bone("Spine2"), bone("L_Hand"), bone("R_Hand") -- her skin's names (Play, 10 Dec)
	root.Shape, root.Size = Enum.PartType.Ball, Vector3.one * span * 0.45
	local inward = dark(root, edge)
	inward.Shape, inward.ShapeInOut, inward.ShapeStyle = Enum.ParticleEmitterShape.Sphere, Enum.ParticleEmitterShapeInOut.Inward, Enum.ParticleEmitterShapeStyle.Surface
	inward.Speed, inward.Lifetime = NumberRange.new(span * 0.9), NumberRange.new(0.22, 0.3)
	inward.Size, inward.Transparency = NumberSequence.new(span * 0.24, span * 0.05), NumberSequence.new(0.2, 1)
	inward.ZOffset = span * 0.25 -- in front of her robe as well as behind it (agy, Play 10 Dec)
	local curtains = { soft(root, BLACK, 0), soft(root, BLACK, 0) }
	for _, piece in curtains do piece.Beam.ZOffset = span * 0.2 end
	-- Phase 1 brightens her five star charms, phase 2 her halo pieces: a soft glow on each bone, gone with the gather.
	for k = 1, if phaseTwo then 8 else 5 do
		local b = bone(string.format(if phaseTwo then "Halo_%02d" else "Charm_%02d", k)) -- padded, as WuOrbits names them
		if not b then continue end
		local glow = Instance.new("ParticleEmitter")
		glow.Texture, glow.Rate, glow.LightInfluence, glow.LightEmission = SMOKE, 40, 0, 1
		-- A small glint, not a cloud: at 1.6 studs the five charms read as white puffs in Play (10 Dec).
		glow.Color = ColorSequence.new(if phaseTwo then CRIMSON else Color3.fromRGB(139, 61, 255))
		glow.Lifetime, glow.Speed = NumberRange.new(0.12, 0.16), NumberRange.new(0)
		glow.Size, glow.Transparency = NumberSequence.new(0.45, 0.1), NumberSequence.new(1 - Comfort.flash(0.55), 1)
		glow.Parent = b
		Debris:AddItem(glow, hold)
	end
	animate(root, hold, function(elapsed)
		local draw, spread = WuEffects.gatherBeats(elapsed, hold)
		local at = if chest and chest.Parent then chest.TransformedWorldCFrame.Position else origin + Vector3.yAxis * span * 0.55
		root.CFrame = CFrame.new(at)
		inward.Rate = if draw < 1 then 140 else 60
		local side = if entity and entity.Root then entity.Root.CFrame.RightVector else Vector3.xAxis
		for n, piece in curtains do
			local hand = if n == 1 then left else right
			local tip = if hand and hand.Parent then hand.TransformedWorldCFrame.Position else at + side * (if n == 1 then -1 else 1) * span * 0.35
			-- Past the hand (1.3x): with her hands at her sides the curtain otherwise hides behind her robe.
			piece.Start.WorldPosition, piece.Finish.WorldPosition = at, at:Lerp(tip, 0.3 + 1.0 * spread)
			piece.Beam.Width0, piece.Beam.Width1 = span * 0.45 * spread, span * 0.8 * spread
			piece.Beam.Transparency = NumberSequence.new(1 - Comfort.flash(0.8) * spread)
		end
	end)
end

local function seam(ctx: Context, name: string, at: Vector3, span: number, edge: Color3, arriving: boolean)
	local life = if arriving then WuEffects.ArriveLife else WuEffects.VanishLife
	local root = group(ctx, name, life, PART)
	if not root then return end
	root.CFrame = CFrame.new(at)
	-- Starless dark down the middle, a faint soft edge of her phase colour round it; both soft-edged, no rim.
	local core, rim = soft(root, BLACK, 0), soft(root, edge, 0.7)
	for _, piece in { core, rim } do
		piece.Start.Position, piece.Finish.Position = Vector3.new(0, -span * 0.45, 0), Vector3.new(0, span * 0.6, 0)
		-- The arrival seam sits where her body lands; drawn toward the camera so she reads as stepping out of it.
		piece.Beam.ZOffset = if arriving then span * 0.3 else 0
	end
	-- Two core layers: the soft smoke texture alone read as a thin haze (agy, Play 10 Dec).
	local deep = soft(root, BLACK, 0)
	deep.Start.Position, deep.Finish.Position, deep.Beam.ZOffset = core.Start.Position, core.Finish.Position, core.Beam.ZOffset
	animate(root, life, function(elapsed)
		local open = WuEffects.seamOpening(elapsed, arriving)
		core.Beam.Width0, core.Beam.Width1 = span * 0.18 * open, span * 0.18 * open
		deep.Beam.Width0, deep.Beam.Width1 = span * 0.1 * open, span * 0.1 * open
		rim.Beam.Width0, rim.Beam.Width1 = span * 0.5 * open, span * 0.5 * open
		core.Beam.Transparency = NumberSequence.new(1 - 0.97 * open)
		deep.Beam.Transparency = NumberSequence.new(1 - 0.97 * open)
		rim.Beam.Transparency = NumberSequence.new(1 - Comfort.flash(0.6) * open)
	end)
end

local function ripple(ctx: Context, entity: Caster?, at: Vector3, span: number, edge: Color3)
	-- Left in place as she moves back, so it trails along her travel; the group outlives the emitter by the puffs' life.
	local root = group(ctx, "WuBlinkRipple", WuEffects.RippleLife + 0.4, { Parts = 1, Emitters = 1, Lights = 0 })
	if not root then return end
	-- At her feet and spreading outward over the ground: at her waist with no speed it hid inside her body (agy, Play 10 Dec).
	local trail = dark(root, edge)
	trail.Shape, trail.ShapeInOut, trail.ShapeStyle = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeInOut.Outward, Enum.ParticleEmitterShapeStyle.Surface
	trail.Speed, trail.Lifetime, trail.Rate, trail.Drag = NumberRange.new(span * 0.9), NumberRange.new(0.35, 0.45), 90, 3
	trail.Size, trail.Transparency = NumberSequence.new(span * 0.2, span * 0.4), NumberSequence.new(0.35, 1)
	local body = if entity then entity.Root else nil
	animate(root, WuEffects.RippleLife + 0.4, function(elapsed)
		root.CFrame = CFrame.new((if body and body.Parent then body.Position else at) - Vector3.yAxis * span * 0.4)
		trail.Enabled = elapsed < WuEffects.RippleLife
	end)
end

-- BossTeleport for Hester. "gather" holds where she stands until the cue's `at`; "arrive", or a server that sends one cue
-- with no stage, is the vanish at ox, oy, oz and the arrival at the cue's point, in the same instant.
function WuEffects.blink(cue: Cue, origin: Vector3, entity: Caster?, track: Track, areas: Areas)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local ctx: Context = { Source = cue.Source, Camera = camera, Track = track, Areas = areas }
	local d = cue.Data
	local phaseTwo = entity ~= nil and entity.Model:GetAttribute("AsuraBossPhase") == 2
	local edge, suffix = if phaseTwo then CRIMSON else VIOLET, if phaseTwo then "_P2" else ""
	local span = if entity then math.clamp(entity.Model:GetExtentsSize().Y, 6, 24) else 8
	local hitsModule = if script and script.Parent and script.Parent.FindFirstChild then script.Parent:FindFirstChild("HitLooks") else nil
	local hits: any = if hitsModule and hitsModule:IsA("ModuleScript") then require(hitsModule) else nil
	if hits and not hits.on() then hits = nil end
	if d.stage == "gather" then
		local hold = WuEffects.gatherHold(tonumber(d.at), cue.Time, workspace:GetServerTimeNow())
		if Audio then Audio.at("WuTeleportGather" .. suffix, origin) end
		blinkGather(ctx, entity, origin, span, hold, edge, phaseTwo)
		-- the night starts to split where she will stand, for whoever is watching for it
		if hits and type(d.tx) == "number" and type(d.ty) == "number" and type(d.tz) == "number" then hits.rift(camera, Vector3.new(d.tx, d.ty, d.tz), span, edge, hold, true) end
		return
	end
	local gathering = findGroup(ctx, "WuBlinkGather") -- the vanish ends the gather even if this clock ran behind
	if gathering then gathering:Destroy() end
	local departure = if type(d.ox) == "number" then Vector3.new(d.ox, tonumber(d.oy) or origin.Y, tonumber(d.oz) or origin.Z)
		elseif entity and entity.Root then entity.Root.Position else nil
	if departure and (departure - origin).Magnitude > 3 then
		if Audio then Audio.at("WuVanish" .. suffix, departure) end
		if hits then hits.rift(camera, departure, span, edge, 0.3, false) else seam(ctx, "WuVanish", departure, span, edge, false) end
	end
	if Audio then Audio.at("WuArrive" .. suffix, origin) end
	if hits then hits.rift(camera, origin, span, edge, 0.42, false) else seam(ctx, "WuArrive", origin, span, edge, true) end
	ripple(ctx, entity, origin, span, edge)
end

return WuEffects
