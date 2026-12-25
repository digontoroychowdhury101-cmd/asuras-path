--!strict
-- Skarn's weather, all but the rain: he IS the weather. SkarnStorm says how it blows and WeatherController draws every
-- drop; this is what wind, stillness and lightning do to everything else.
--   Always         spray, rags of mist, leaves and grit run over the ground round the player, the way the wind blows
--   The hush       all of it stops, and beads of water RISE a hand's breadth and tremble: lag never lifts anything. Then they drop at once
--   The breath in  the mist is torn off the floor up into his mouth, round the dry pale stone under him where his breath does not reach
--   The gale       a wall of spray, mist and leaves over the ground ahead of his wings
--   Vanished       where he comes back the stone boils and mist climbs into pale air: here he comes
--   A stray bolt   gold, and with streamers climbing off its rim, which the seven never have: this one can be caught
--   Caught         it runs down the player's blade, stands still for a heartbeat, and goes home to him, never twice the same way
--   The bite       rain runs off his jaws, thicker, and stops as he holds his breath: now. No light belongs to it
--   Firm           lightning creeps over his iron from the chest out for as long as one heavy blow does not stop him
-- Nothing is made and nothing runs until his model carries AsuraStorm. Looks only: no hit, no timing, no sound.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Comfort = require(Shared.EffectsPreference)
local Fx = require(script.Parent.SpellFx)
local Ground = require(script.Parent.GroundWarning)
local Surfaces = require(script.Parent.CombatSurfaces)
local source = Shared:FindFirstChild("SkarnStorm")
local Storm = if source then require(source :: ModuleScript) :: any else nil
local Weather = {}

local rgb, seq, range, TEX = Color3.fromRGB, Fx.seq, NumberRange.new, Fx.TEX
local UP, FLAT, TAU = Vector3.yAxis, Vector3.new(1, 0, 1), 2 * math.pi
local TOP, OUT, ALONG = Enum.NormalId.Top, Enum.NormalId.Front, Enum.ParticleOrientation.VelocityParallel
local HOT, IRON = rgb(252, 252, 252), rgb(168, 168, 170) -- his lightning (WyrmEffects)
local GOLD, PALE, EMBER = rgb(255, 206, 104), rgb(255, 238, 192), rgb(206, 128, 48) -- a bolt that can be caught, as Voss's is gold by his hand
local WET, MIST, STONE, DARK, DEAD = rgb(178, 180, 184), rgb(126, 128, 132), rgb(172, 170, 164), rgb(12, 13, 15), rgb(60, 58, 52)
local FAR, NEAR = 460, 12 -- studs from the camera: past the first nothing is drawn; within the second nothing big is thrown
local FADE = 0.4 -- seconds: marks on the stone clearing
local SOFT = 0.4 -- of a soft picture's width: as far from its middle as it can be seen

type Track = (Part?, number) -> ()

local function smooth(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end
local function clock(): number return Workspace:GetServerTimeNow() end

local function holder(parent: Instance, name: string, at: CFrame, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, true, false, false, false, false
	p.Transparency, p.Size, p.CFrame, p.Parent = 1, size or Vector3.one * 0.1, at, parent
	return p
end
local function spot(root: Part, p: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Parent = root
	a.WorldPosition = p
	return a
end

-- The stone under `p`: his court lies up to a stud over the floor the server names.
local function stone(host: Instance, p: Vector3): Vector3
	local hit = Surfaces.ground(host, p + UP * 4)
	return Vector3.new(p.X, if hit and math.abs(hit.Position.Y - p.Y) < 8 then hit.Position.Y else p.Y + 1.18, p.Z)
end

-- 1 away from the camera and 0 at it, for something thrown from `from` to `to`: nothing big may come between the eye and the player's body.
local function open(from: Vector3, to: Vector3): number
	local camera = Workspace.CurrentCamera
	if not camera then return 0 end
	local eye, way = camera.CFrame.Position, to - from
	local k = math.clamp((eye - from):Dot(way) / math.max(way:Dot(way), 1e-3), 0, 1)
	return smooth(((from + way * k - eye).Magnitude - 3) / (NEAR - 3))
end

-- Runs `update` every frame until it says it is done, its group is cleared (BossEffects.clear), or the player has gone far away.
local function run(root: Part, update: (number) -> boolean)
	local link: RBXScriptConnection
	local function frame()
		local camera = Workspace.CurrentCamera
		if not root.Parent or not camera or (camera.CFrame.Position - root.Position).Magnitude > FAR or update(clock()) then
			link:Disconnect()
			root:Destroy()
		end
	end
	link = RunService.Heartbeat:Connect(frame)
	frame()
end

-- What the wind carries. A rag is long, soft and torn, and lies along its way; a streak is a thread of spray; the smallest leaves read as grit.
type Look = { [string]: any }
local RAG: Look = { Texture = TEX.Smoke, Color = ColorSequence.new(MIST), LightEmission = 0.05, LightInfluence = 0.65, EmissionDirection = OUT, SpreadAngle = Vector2.new(9, 4),
	Orientation = ALONG, Rotation = range(-12, 12), RotSpeed = range(-14, 14), Squash = seq({ { 0, 0.9 }, { 1, 1.6 } }), Size = seq({ { 0, 3, 1 }, { 0.5, 7, 2.4 }, { 1, 9, 3 } }),
	Transparency = seq({ { 0, 1 }, { 0.2, 0.62 }, { 0.55, 0.74 }, { 1, 1 } }), Lifetime = range(1.2, 1.9), Speed = range(5, 14), Drag = 1.6 }
local STREAK: Look = { Texture = TEX.Spark, Color = ColorSequence.new(WET, MIST), LightEmission = 0.25, LightInfluence = 0.55, EmissionDirection = TOP, SpreadAngle = Vector2.new(42, 42),
	Orientation = ALONG, Rotation = range(0), Size = seq({ { 0, 0.35, 0.15 }, { 0.4, 0.85, 0.35 }, { 1, 0.2 } }), Transparency = seq({ { 0, 0.4 }, { 0.6, 0.55 }, { 1, 1 } }),
	Lifetime = range(0.25, 0.42), Speed = range(5, 13), Drag = 5 }
local LEAF: Look = { Texture = TEX.Leaf, Color = ColorSequence.new(DEAD), LightEmission = 0, LightInfluence = 1, EmissionDirection = OUT, SpreadAngle = Vector2.new(30, 18),
	RotSpeed = range(-320, 320), Size = seq({ { 0, 0.55, 0.36 }, { 1, 0.55, 0.36 } }), Transparency = seq({ { 0, 1 }, { 0.1, 0.05 }, { 0.85, 0.15 }, { 1, 1 } }),
	Lifetime = range(1.2, 2), Speed = range(4, 12), Drag = 1.2 }
local SPARK: Look = { Texture = TEX.Spark, Color = ColorSequence.new(HOT, IRON), EmissionDirection = TOP, SpreadAngle = Vector2.new(65, 65), Orientation = ALONG, Rotation = range(0),
	Size = seq({ { 0, 0.8, 0.3 }, { 1, 0.12 } }), Transparency = Fx.HOT, Lifetime = range(0.2, 0.5), Speed = range(14, 40), Drag = 1.5, Acceleration = Vector3.new(0, -60, 0) }
local function throw(host: Instance, n: number, look: Look, props: Look?): ParticleEmitter
	local all = table.clone(look)
	if props then for k, v in props do all[k] = v end end
	return Fx.burst(host, n, all)
end

-- A soft patch lying on the stone for `life` seconds: in over `rise`, out over the last FADE.
local function patch(root: Part, p: Vector3, picture: string, colour: Color3, size: number, most: number, life: number, rise: number, nearer: number): ParticleEmitter
	local k = math.min(0.4, rise / life)
	local e = Fx.mark(spot(root, p), picture, colour, seq({ { 0, size * 0.85 }, { k, size }, { 1, size } }), life,
		seq({ { 0, 1 }, { k, 1 - most }, { math.max(k + 0.01, 1 - FADE / life), 1 - most }, { 1, 1 } }))
	e.LockedToPart, e.ZOffset = true, nearer
	return e
end

-- Opacity of a whole strip. A strip whose picture has not come yet is a hard board, so it waits.
local function show(s: Fx.Strip, o: number)
	s.Beam.Transparency = NumberSequence.new(if Fx.arrived(s.Beam.Texture) then 1 - math.clamp(o, 0, 1) else 1)
end
local function jagged(random: Random): string return TEX.Bolt[random:NextInteger(1, 3)] end
-- A strip that is there to be read, not to flash: it stands steady, so it stays whole with reduced flashes.
local function sign(root: Part, name: string, picture: string, colour: ColorSequence, props: Look?): Fx.Strip
	local s = Fx.strip(root, name, picture, colour, props)
	s.Beam.Brightness = 1
	return s
end

-- THE AIR ROUND THE PLAYER ---------------------------------------------------------------------------------------------------------------
type Air = { Root: Part, Floor: Part, Low: Part, Spray: ParticleEmitter, Rags: ParticleEmitter, Litter: ParticleEmitter, Way: Vector3, Y: number, Looked: number, Slow: number }
type Hush = { Root: Part, Beads: Part?, Home: Vector3, Began: number, Ends: number, Fell: number?, Splashed: boolean }
local air: Air? = nil
local hush: Hush? = nil
local calm: { Root: Part, Radius: number }? = nil -- the dry place under him, while he breathes
local CALM = 0.25 -- seconds in which everything comes to a stop, and goes on again
local RISE, FALL = 0.35, 120 -- the beads: studs up in all of the hush, and studs a second squared down after it

local function clear()
	if air then air.Root:Destroy() end
	if hush then hush.Root:Destroy() end
	air, hush = nil, nil
end

-- Where the player stands; without a body the camera is where he looks from.
local function standing(camera: Camera): Vector3
	local player = Players.LocalPlayer
	local body = player and player.Character
	local root = body and body:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else camera.CFrame.Position
end

local function newAir(camera: Camera, at: Vector3): Air
	local root = holder(camera, "SkarnWeather", CFrame.new(at))
	local floor, low = holder(root, "Floor", root.CFrame, Vector3.new(50, 0.2, 50)), holder(root, "Low", root.CFrame, Vector3.new(48, 1.4, 36))
	return { Root = root, Floor = floor, Low = low, Spray = throw(floor, 0, STREAK), Rags = throw(low, 0, RAG), Litter = throw(low, 0, LEAF), Way = Vector3.zAxis, Y = at.Y - 3, Looked = -math.huge, Slow = 0 }
end

-- When the stillness of this moment is over.
local function over(now: number): number
	local f = Storm.fight()
	if f and f.Hush and now >= f.Hush.Start and now < f.Hush.Finish then return f.Hush.Finish end
	return (if f and f.Began and now >= f.Began and now < f.Began + Storm.First then f.Began else now) + Storm.First
end

-- The storm holds its breath: beads of water and grit hang in the air round the player, and mist creeps in on the places in `coming`.
local function hold(camera: Camera, middle: Vector3, coming: { Vector3 }?, now: number): Hush
	local root = holder(camera, "SkarnHush", CFrame.new(middle))
	local home = middle + UP * 4.7
	local beads = holder(root, "Beads", CFrame.new(home), Vector3.new(50, 9, 50))
	local still: Look = { LockedToPart = true, Speed = range(0), Lifetime = range(2.4), Rotation = range(0), Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
		Transparency = seq({ { 0, 1 }, { 0.1, 0.1 }, { 1, 0.1 } }) }
	throw(beads, 42, still, { Texture = TEX.Glow, Color = ColorSequence.new(WET), LightEmission = 0.45, LightInfluence = 0.35, Squash = NumberSequence.new(0.6), Size = seq({ { 0, 0.4, 0.16 }, { 1, 0.4, 0.16 } }) })
	throw(beads, 18, still, { Texture = TEX.Smoke, Color = ColorSequence.new(DEAD), LightEmission = 0, LightInfluence = 0.8, Size = seq({ { 0, 0.6, 0.25 }, { 1, 0.6, 0.25 } }) })
	for _, p in coming or {} do
		if (p - middle).Magnitude > 150 then continue end
		throw(holder(root, "Creep", CFrame.new(stone(root, p) + UP * 0.9), Vector3.new(30, 0.6, 30)), 6, RAG, { EmissionDirection = TOP, SpreadAngle = Vector2.zero,
			Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			Speed = range(5, 9), Drag = 0, Lifetime = range(1.4, 2.2), Size = seq({ { 0, 3, 1 }, { 1, 7, 2 } }), Transparency = seq({ { 0, 1 }, { 0.25, 0.58 }, { 0.7, 0.7 }, { 1, 1 } }) })
	end
	return { Root = root, Beads = beads, Home = home, Began = now, Ends = over(now), Fell = nil, Splashed = false }
end

local function hang(h: Hush, a: Air, still: boolean, now: number)
	if not still and not h.Fell then h.Fell = now end
	local fell = if h.Fell then now - h.Fell else 0
	if h.Beads then
		local drop = 0.5 * FALL * fell * fell
		local shake = if h.Fell or Comfort.reducedMotion() then 0 else 0.07 * smooth(1 - (h.Ends - now) / 0.2)
		h.Beads.CFrame = CFrame.new(h.Home + Vector3.new(shake * math.sin(now * 83), RISE * math.clamp((now - h.Began) / math.max(h.Ends - h.Began, 0.1), 0, 1) - drop + 0.5 * shake * math.sin(now * 71), shake * math.sin(now * 67)))
		if drop > 11 then -- all of them are in the ground
			h.Beads:Destroy()
			h.Beads = nil
		end
	end
	if fell > 0.12 and not h.Splashed then
		h.Splashed = true
		throw(holder(h.Root, "Splash", CFrame.new(h.Root.Position + UP * 0.3), Vector3.new(50, 0.2, 50)), 28, { Texture = TEX.Smoke, Color = ColorSequence.new(WET, MIST), LightEmission = 0.05, LightInfluence = 0.6,
			EmissionDirection = TOP, SpreadAngle = Vector2.new(82, 82), Size = seq({ { 0, 0.6, 0.2 }, { 0.4, 2.6, 0.8 }, { 1, 3.4, 1 } }), Transparency = seq({ { 0, 0.5 }, { 0.4, 0.7 }, { 1, 1 } }),
			Lifetime = range(0.3, 0.6), Speed = range(6, 18), Drag = 4, Acceleration = Vector3.new(0, -20, 0) })
		a.Spray:Emit(Fx.count(34))
	end
	if fell > 1.3 then
		h.Root:Destroy()
		hush = nil
	end
end

-- One frame of the air.
local function blow(dt: number)
	local camera = Workspace.CurrentCamera
	local at = if camera then standing(camera) else Vector3.zero
	local sample = if camera then Storm.here(at) else nil
	if not camera or not sample then clear(); return end
	local a = air or newAir(camera, at)
	air = a
	local now = clock()
	if now - a.Looked > 0.25 then
		a.Looked = now
		local hit = Surfaces.ground(a.Root, at)
		if hit then a.Y = hit.Position.Y end
	end
	local gust = if Comfort.reducedMotion() then 1 else 1 + math.clamp(math.noise((now % 600) * 0.7, 3.7) * 0.6, -0.25, 0.25)
	local wind: Vector3, speed: number = sample.Wind * gust, sample.Wind.Magnitude
	if speed > 0.5 then a.Way = wind.Unit end
	local look, feet = Fx.flatUnit(camera.CFrame.LookVector, Vector3.zAxis), Vector3.new(at.X, a.Y, at.Z)
	a.Floor.CFrame = CFrame.new(feet + look * 14)
	-- Mist lives and dies in front of the player: half of its way is taken off its place, so none of it drifts between the camera and his body.
	local low = feet + look * 28 - a.Way * math.min(speed, 36) * 0.45 + UP * 1.3
	a.Low.CFrame = CFrame.lookAt(low, low + a.Way + UP * 0.12)

	local dry = 1 -- none of it is blown over the calm place under him
	local under = calm
	if under then
		if under.Root.Parent then dry = smooth((((low - under.Root.Position) * FLAT).Magnitude - under.Radius) / 16) else calm = nil end
	end
	a.Slow = math.clamp(a.Slow + (if sample.Still then dt else -dt) / CALM, 0, 1)
	local pace = 1 - 0.95 * smooth(a.Slow)
	local flow = if sample.Still then 0 else gust * dry -- in the hush nothing new comes, and what is in the air hangs there
	local force = math.min(speed / Storm.Wind.Air, 1)
	-- while the bolts fall, rain falls only where they will: no spray anywhere else
	a.Spray.Rate = Fx.count(110 * (if sample.Spots then 0 else sample.Rain) * flow * (0.4 + 0.6 * force))
	a.Rags.Rate = Fx.count(12 * flow * (0.3 + 0.7 * force))
	a.Litter.Rate = if Fx.arrived(TEX.Leaf) then Fx.count(8 * flow * force) else 0
	a.Spray.TimeScale, a.Rags.TimeScale, a.Litter.TimeScale = pace, pace, pace
	-- Drag against this push: each of them ends up at about three quarters of the wind's own speed, and turns when it turns
	a.Spray.Acceleration = wind * 2.6 - UP * 26
	a.Rags.Acceleration = wind * 0.8
	a.Litter.Acceleration = wind * 0.65

	if sample.Still and not hush then hush = hold(camera, feet + look * 6, sample.Coming, now) end
	if hush then hang(hush, a, sample.Still, now) end
end

-- THE CALM PLACE UNDER HIM, AND THE MIST TORN UP INTO HIS MOUTH ------------------------------------------------------------------------------
local function breath(cue: any, at: Vector3, entity: any, track: Track, hands: any)
	local d = cue.Data
	local impact, safe = tonumber(d.impact), tonumber(d.safe)
	if not impact or not safe then return end
	local ends = impact + (tonumber(d.duration) or 3)
	local root = hands.group(cue, "SkarnCalm", at, ends + FADE, track)
	if not root then return end
	calm = { Root = root, Radius = safe }
	local began = clock()
	local life = ends + FADE - began
	local random = Random.new(math.floor(math.abs(at.X * 7 + at.Z * 11 + began * 10)) % 100000 + 1)
	local middle = stone(root, at)
	local function place(a: number, r: number, up: number): Vector3 return middle + Vector3.new(math.cos(a) * r, up, math.sin(a) * r) end

	-- Dry pale stone, ragged at its edge and never past the true one; wet dark stone round it, which says where it ends on any ground.
	for i = 1, 18 do
		local size = random:NextNumber(11, 16)
		local r = (safe - size * SOFT - random:NextNumber(0, 2.5)) * math.sqrt((i - 0.5) / 18)
		patch(root, place(i * 2.4 + random:NextNumber(-0.25, 0.25), r, 0.06), TEX.Smoke, STONE, size, random:NextNumber(0.4, 0.6), life, 0.6, 2.6).LightInfluence = 0.4
	end
	for i = 1, 14 do
		local size = random:NextNumber(10, 17)
		patch(root, place((i + random:NextNumber(-0.35, 0.35)) / 14 * TAU, safe + size * SOFT + random:NextNumber(0, 3), 0.04), TEX.Smoke, DARK, size, random:NextNumber(0.5, 0.75), life, 0.2, 2.4)
	end
	local lie = throw(holder(root, "Lie", CFrame.new(middle + UP * 0.9), Vector3.new(safe * 1.1, 0.6, safe * 1.1)), 4, RAG, { Color = ColorSequence.new(STONE), Orientation = Enum.ParticleOrientation.FacingCamera,
		Rotation = range(0, 360), RotSpeed = range(-8, 8), Squash = NumberSequence.new(0), SpreadAngle = Vector2.new(180, 8), Speed = range(0.3, 1.3), Drag = 0.4, Lifetime = range(2, 3),
		Size = seq({ { 0, 2.6, 0.8 }, { 1, 5, 1.4 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.76 }, { 0.7, 0.82 }, { 1, 1 } }) })

	local mouth = hands.mouthOf(entity.Model)
	local torn: { { Host: Part, Rags: ParticleEmitter, From: Vector3, Away: Vector3, Time: number, Speed: number } } = {}
	for i = 1, 10 do
		local from = place((i + random:NextNumber(-0.3, 0.3)) / 10 * TAU, safe + random:NextNumber(3, 24), 1.3)
		local far = (((mouth() or middle) - from) * FLAT).Magnitude
		local time = math.clamp(far / 45, 0.7, 1.3)
		local speed = 1.25 * far / time -- fast along the floor at first; the pull below then bends it up to his mouth
		local host = holder(root, "Torn", CFrame.new(from), Vector3.new(8, 1, 4))
		table.insert(torn, { Host = host, From = from, Away = Fx.flatUnit(from - middle, Vector3.zAxis), Time = time, Speed = speed,
			Rags = throw(host, 0, RAG, { Drag = 0, Lifetime = range(time * 0.8, time), Speed = range(speed * 0.85, speed * 1.15), Size = seq({ { 0, 3, 1 }, { 0.4, 8, 2.4 }, { 1, 2.4, 0.8 } }),
				Transparency = seq({ { 0, 1 }, { 0.15, 0.5 }, { 0.7, 0.6 }, { 1, 1 } }) }) })
	end
	local tugs, nextTug = d.tugs or {}, 1
	run(root, function(now: number): boolean
		local left, goal = impact - now, mouth() or middle + UP * 28
		local tugged = false
		while tugs[nextTug] and now >= tugs[nextTug] do
			nextTug += 1
			tugged = true
			if air then air.Rags:Emit(Fx.count(10)) end
		end
		local rate = if left > 0.3 then 4 * smooth((now - began) / 0.4) elseif left > 0 or now >= ends then 0 else 5
		for _, t in torn do
			local way = if left > 0 then Fx.flatUnit(goal - t.From, -t.Away) else t.Away
			local clearly = open(t.From, t.From + way * t.Speed * t.Time * 0.8)
			t.Host.CFrame = CFrame.lookAt(t.From, t.From + way)
			-- in: whatever leaves this place ends at his mouth. Out: the breath drives it off along the floor, so the edge of the calm stays plain
			t.Rags.Acceleration = if left > 0 then (goal - t.From - way * t.Speed * t.Time) * (2 / (t.Time * t.Time)) else way * 8 + UP * 2
			t.Rags.Rate = Fx.count(rate * clearly)
			if tugged and clearly > 0.5 then t.Rags:Emit(Fx.count(4)) end
		end
		lie.Rate = if now < ends - 1.2 then Fx.count(7) else 0
		return now >= ends + FADE
	end)
end

-- THE GALE ---------------------------------------------------------------------------------------------------------------------------------
local function gale(cue: any, at: Vector3, track: Track, hands: any)
	local d = cue.Data
	local forward, radius, arc = Fx.flatUnit(Vector3.new(d.fx, 0, d.fz), Vector3.zAxis), tonumber(d.radius) or 45, math.rad(tonumber(d.arc) or 120)
	Ground.wave(at, radius, radius / 0.6, cue.Time, "Gust", 9, function(p: Part) track(p, cue.Source) end, { Facing = forward, Width = arc, From = radius * 0.25 })
	local root = hands.group(cue, "SkarnGale", at, cue.Time + 1.7, track)
	local camera = Workspace.CurrentCamera
	if not root or not camera then return end
	local eye = camera.CFrame.Position
	local random = Random.new(math.floor(cue.Time * 1000) % 100000 + 1)
	for i = 1, 7 do
		local out = Fx.turn(forward, math.deg(arc * ((i - 0.5 + random:NextNumber(-0.3, 0.3)) / 7 - 0.5)))
		local from = stone(root, at + out * radius * random:NextNumber(0.12, 0.34)) + UP * 3
		local far = radius * random:NextNumber(0.8, 1.1)
		local ahead = ((eye - from) * FLAT):Dot(out)
		if ahead > 0 and ((eye - from) * FLAT - out * ahead).Magnitude < NEAR then far = math.min(far, ahead - NEAR) end -- it ends before the camera
		if far < 5 then continue end
		local life = -math.log(1 - math.min(far, 60) / 90) / 0.83 -- seconds in which 75 studs a second, slowed by a drag of 1.2, goes that far
		local host = holder(root, "Front", CFrame.lookAt(from, from + out), Vector3.new(9, 5.4, 3)) -- no higher than the blow: a double jump clears it
		throw(host, 6, RAG, { Color = ColorSequence.new(MIST, rgb(72, 72, 75)), SpreadAngle = Vector2.new(8, 5), Speed = range(58, 86), Drag = 1.2, Lifetime = range(life * 0.7, life),
			Size = seq({ { 0, 3, 1 }, { 0.4, 8, 2.5 }, { 1, 10, 3 } }), Transparency = seq({ { 0, 1 }, { 0.12, 0.45 }, { 0.6, 0.62 }, { 1, 1 } }) })
		throw(host, 10, STREAK, { EmissionDirection = OUT, SpreadAngle = Vector2.new(10, 6), Speed = range(60, 115), Drag = 1.2, Lifetime = range(life * 0.4, life * 0.8), Acceleration = Vector3.new(0, -10, 0),
			Size = seq({ { 0, 0.5, 0.2 }, { 0.4, 1.5, 0.5 }, { 1, 0.3 } }) })
		if i % 2 == 0 and Fx.arrived(TEX.Leaf) then throw(host, 5, LEAF, { Speed = range(35, 80), Lifetime = range(life * 0.7, life * 1.2) }) end
	end
	run(root, function(now: number): boolean return now >= cue.Time + 1.7 end)
end

-- WHERE HE COMES BACK ------------------------------------------------------------------------------------------------------------------------
-- A place to run to, not to run from: no rim, no crackle, only water leaping and mist climbing into paler air.
local function column(cue: any, at: Vector3, track: Track, hands: any)
	local impact = tonumber(cue.Data.impact)
	if not impact then return end
	local root = hands.group(cue, "SkarnReturn", at, impact + 0.25, track)
	if not root then return end
	local began = clock()
	local life = impact + 0.25 - began
	local random = Random.new(math.floor(math.abs(at.X * 5 + at.Z * 13)) % 100000 + 1)
	local middle = stone(root, at)
	for i = 1, 5 do
		local a = i * 2.4 + random:NextNumber(-0.4, 0.4)
		patch(root, middle + Vector3.new(math.cos(a), 0, math.sin(a)) * random:NextNumber(0, 7) + UP * 0.05, TEX.Smoke, DARK, random:NextNumber(12, 19), 0.65, life, 0.35, 0.5)
	end
	local boil = throw(holder(root, "Boil", CFrame.new(middle + UP * 0.2), Vector3.new(15, 0.3, 15)), 0, STREAK, { SpreadAngle = Vector2.new(30, 30), Speed = range(9, 26), Drag = 0.5, Lifetime = range(0.25, 0.55),
		Acceleration = Vector3.new(0, -50, 0), Size = seq({ { 0, 0.6, 0.2 }, { 0.4, 1.6, 0.5 }, { 1, 0.3 } }) })
	local crown: { ParticleEmitter } = {}
	for i = 1, 5 do -- water thrown up and out, higher here and lower there
		local a = (i + random:NextNumber(-0.4, 0.4)) / 5 * TAU
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local host = spot(root, middle)
		local p = middle + out * random:NextNumber(4, 9) + UP * 0.3
		host.WorldCFrame = CFrame.lookAt(p, p + UP + out * random:NextNumber(0.15, 0.55))
		crown[i] = throw(host, 0, { Texture = TEX.Fire, Color = ColorSequence.new(WET, MIST), LightEmission = 0.1, LightInfluence = 0.45, EmissionDirection = OUT, SpreadAngle = Vector2.new(14, 14), Orientation = ALONG,
			Rotation = range(-20, 20), Squash = NumberSequence.new(0.9), Size = seq({ { 0, 1.4, 0.5 }, { 0.35, 4.2, 1.4 }, { 1, 3, 1 } }), Transparency = seq({ { 0, 0.4 }, { 0.15, 0.15 }, { 0.55, 0.45 }, { 1, 1 } }),
			Lifetime = range(0.35, 0.65), Speed = range(18, 32), Acceleration = Vector3.new(0, -58, 0) })
	end
	local climb = throw(holder(root, "Climb", CFrame.new(middle + UP), Vector3.new(10, 1, 10)), 0, RAG, { Color = ColorSequence.new(rgb(150, 151, 155), MIST), EmissionDirection = TOP, SpreadAngle = Vector2.new(9, 9), Drag = 0.3,
		Lifetime = range(1.2, 2), Speed = range(13, 26), Size = seq({ { 0, 4, 1 }, { 1, 11, 3 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.58 }, { 0.6, 0.76 }, { 1, 1 } }) })
	local shaft = Fx.strip(root, "PaleAir", TEX.Band, ColorSequence.new(IRON), { LightEmission = 0.4, Segments = 6 })
	Fx.span(shaft, middle + UP, middle + Vector3.new(random:NextNumber(-7, 7), 58, random:NextNumber(-7, 7)), 13, 23)
	run(root, function(now: number): boolean
		local k = if now < impact then smooth((now - began) / 0.5) else 0
		local near = k * open(middle, middle + UP * 10)
		boil.Rate = Fx.count(70 * k)
		for i, c in crown do c.Rate = Fx.count((7 + 3 * math.sin(i * 2.1)) * near) end
		climb.Rate = Fx.count(12 * near)
		local o = if Fx.arrived(TEX.Band) then Comfort.flash(0.16) * near else 0
		shaft.Beam.Transparency = seq({ { 0, 1 }, { 0.25, 1 - o }, { 0.7, 1 - 0.6 * o }, { 1, 1 } })
		return now >= impact + 0.25
	end)
end

-- A STRAY BOLT: the one that can be caught ---------------------------------------------------------------------------------------------------
type Stray = { At: Vector3, Reach: number, Impact: number, Struck: number? }
local strays: { [Part]: Stray } = setmetatable({}, { __mode = "k" }) :: any -- on the ground now, so its strike finds its mark
local RIM, ARCS, STREAMERS = 8, 4, 4 -- strips; the bolt itself is four more: twenty in all
local AFTER = 1.5 -- seconds from the strike until nothing is left
local function stray(cue: any, at: Vector3, track: Track, hands: any)
	local d = cue.Data
	local begun, strikes = clock(), d.stage == "strike"
	if strikes then
		for root, s in strays do
			if root.Parent and s.At.X == at.X and s.At.Z == at.Z and not s.Struck then s.Struck = begun; return end
		end
	end
	local impact = if strikes then begun else tonumber(d.impact)
	if not impact then return end
	local root: Part? = hands.group(cue, "SkarnStray", at, impact + AFTER + 0.5, track)
	if not root then return end
	local reach, total = tonumber(d.radius) or 9, math.max(impact - begun, 0.1)
	local s: Stray = { At = at, Reach = reach, Impact = impact, Struck = if strikes then begun else nil }
	strays[root] = s
	local random = Random.new(math.floor(math.abs(at.X * 7 + at.Z * 11 + begun * 10)) % 100000 + 1)
	local middle = stone(root, at)
	local function place(a: number, r: number, up: number): Vector3 return middle + Vector3.new(math.cos(a) * r, up, math.sin(a) * r) end
	local function lay(strip: Fx.Strip, a0: number, r0: number, a1: number, r1: number, wide: number) -- flat on the stone
		local from, to = place(a0, r0, 0.15), place(a1, r1, 0.15)
		local way = Fx.flatUnit(to - from, Vector3.xAxis)
		Fx.bend(strip, from, to, way, way, UP, 0)
		strip.Beam.Width0, strip.Beam.Width1 = wide, wide * 0.8
	end

	if not strikes then -- dark inside and a little past the edge, so the rim is read by brightness on any ground
		patch(root, place(0, 0, 0.04), TEX.Smoke, DARK, reach * 1.2 / SOFT, 0.5, total + 0.35, 0.12, 0):Emit(2)
	end
	local rim: { Fx.Strip }, corners: { number }, cuts: { number } = {}, {}, {}
	for i = 1, RIM do
		corners[i] = (i + random:NextNumber(-0.15, 0.15)) / RIM * TAU
		rim[i], cuts[i] = sign(root, "Rim", jagged(random), ColorSequence.new(PALE, GOLD), { FaceCamera = false, ZOffset = 2 }), -1
	end
	local arcs: { Fx.Strip }, streamers: { Fx.Strip } = {}, {}
	for i = 1, Fx.count(ARCS) do arcs[i] = Fx.strip(root, "Arc", jagged(random), ColorSequence.new(PALE, GOLD), { FaceCamera = false, ZOffset = 2 }) end
	for i = 1, STREAMERS do streamers[i] = sign(root, "Streamer", jagged(random), ColorSequence.new(GOLD, PALE), { ZOffset = 0.5 }) end
	local crawl: { number }, climbs: { { Cut: number, A: number, High: number, In: number, Wide: number } } = {}, {}
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows, lamp.Parent = PALE, 18, 0, false, holder(root, "Lamp", CFrame.new(middle + UP * 3))
	local bolt: any = nil

	run(root, function(now: number): boolean
		local age = if s.Struck then now - s.Struck else nil
		local left = impact - now
		if (age and age > AFTER) or (not age and left < -0.3) then return true end -- no strike came: he was broken off on the way
		local grow, surge = math.clamp(1 - left / total, 0, 1), smooth(1 - left / 0.28)
		local gone = if age then 1 - smooth(age / 0.15) elseif left < 0 then 1 + left / 0.3 else 1
		local stands = smooth((now - begun) / 0.12) * gone
		for i, r in rim do -- torn anew piece by piece, each at its own time, so it crackles all round and never blinks
			local cut = if Comfort.reducedMotion() then 0 else math.floor((now - begun) / Comfort.MinRecut + i * 0.618)
			if cuts[i] ~= cut then
				cuts[i] = cut
				r.Beam.Texture = jagged(random)
				lay(r, corners[i] - 0.05, reach - random:NextNumber(0.2, 0.8), corners[i % RIM + 1] + 0.05, reach - random:NextNumber(0.2, 0.8), random:NextNumber(1.5, 2.9))
			end
			show(r, stands * (0.8 + 0.2 * surge))
		end
		lamp.Brightness = Comfort.flash(0.8 * (if age then smooth(1 - age / 0.5) else smooth(1 - left / Comfort.MinRamp) * gone))
		if age then
			if not bolt then
				bolt = hands.bolt(root, middle + Vector3.new(random:NextNumber(-6, 6), 56, random:NextNumber(-6, 6)), middle, random:NextInteger(1, 100000), 3.4, 0.24, {})
				-- the mark's own strips leap out from the blow: six over the stone, two as forks off the bolt
				for i, a in arcs do lay(a, i / #arcs * TAU, 0.4, i / #arcs * TAU + random:NextNumber(-0.7, 0.7), reach * random:NextNumber(0.5, 0.92), random:NextNumber(0.8, 1.6)) end
				for i, x in streamers do
					local a = (i / STREAMERS + 0.12) * TAU
					local from = if i <= 2 then bolt.Cores[1 + i].A.WorldPosition else place(a, 0.5, 0.5)
					Fx.span(x, from, if i <= 2 then from + Vector3.new(math.cos(a) * 9, -9, math.sin(a) * 9) * random:NextNumber(0.7, 1.2) else place(a, reach * random:NextNumber(0.5, 0.9), random:NextNumber(0.4, 3)), 1.5, 0.4)
				end
				local host = spot(root, middle + UP * 0.6)
				throw(host, 14, SPARK, { Color = ColorSequence.new(HOT, GOLD) })
				throw(host, 5, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(96, 97, 101), rgb(48, 49, 53)), LightEmission = 0, LightInfluence = 0.5, EmissionDirection = TOP, SpreadAngle = Vector2.new(35, 35), Size = seq({ { 0, 1.6, 0.5 }, { 1, 6, 1.5 } }),
					Transparency = seq({ { 0, 1 }, { 0.12, 0.5 }, { 1, 1 } }), Lifetime = range(0.7, 1.2), Speed = range(4, 10), Drag = 2, RotSpeed = range(-40, 40) })
				patch(root, middle + UP * 0.05, TEX.Crack, DARK, 8.5, 0.9, AFTER, 0.06, 0.6)
				local cooling = Fx.mark(spot(root, middle + UP * 0.07), TEX.CrackGlow, PALE, NumberSequence.new(8), 1.1, seq({ { 0, 1 }, { 0.06, 1 - Comfort.flash(0.8) }, { 0.3, 1 - Comfort.flash(0.45) }, { 1, 1 } }), 1)
				cooling.ZOffset = 1.2
			end
			hands.drawBolt(bolt, age)
			local o = Comfort.flash(0.9 * (if age < 0.1 then smooth(age / 0.1) else math.max(0, 1 - (age - 0.1) / 0.28)))
			for _, a in arcs do show(a, o) end
			for _, x in streamers do show(x, o) end
			return false
		end
		for i, a in arcs do -- short arcs over the stone, one at first, more and nearer the middle as time runs out
			local beat = (now - begun) / Comfort.MinRecut + i / #arcs
			local cut = math.floor(beat)
			if crawl[i] ~= cut then
				crawl[i] = cut
				local from, r = random:NextNumber(0, TAU), reach * (0.92 - 0.72 * grow * random:NextNumber(0.6, 1))
				lay(a, from, r, from + random:NextNumber(-0.6, 0.6), math.max(r - random:NextNumber(1.8, 4.2), 0.4), random:NextNumber(0.8, 1.5))
			end
			show(a, if i <= 1 + math.floor(grow * (#arcs - 0.01)) then Comfort.flash(math.sin(math.pi * (beat - cut)) * (0.6 + 0.4 * surge)) * gone else 0)
		end
		for i, x in streamers do -- and what the seven never have: sparks climbing off the rim to meet it, longer and leaning in as it nears
			local beat = (now - begun) / 0.42 + i / STREAMERS
			local c = climbs[i]
			if not c or c.Cut ~= math.floor(beat) then
				c = { Cut = math.floor(beat), A = random:NextNumber(0, TAU), High = 2 + 3 * math.max(grow, 0.15) * random:NextNumber(0.6, 1), In = random:NextNumber(0.3, 0.55), Wide = random:NextNumber(0.9, 1.6) }
				climbs[i] = c
				x.Beam.Texture = jagged(random)
			end
			local up = beat - c.Cut
			local high = c.High * smooth(0.35 + up * 1.3)
			Fx.span(x, place(c.A, reach - 0.4, 0.1), place(c.A, reach - 0.4 - high * c.In * (1 + grow), high), c.Wide, 0.2)
			show(x, if i <= 2 + math.floor(grow * 2.99) then math.sin(math.pi * up) * (0.75 + 0.25 * surge) * gone else 0)
		end
		return false
	end)
end

-- HIS IRON ---------------------------------------------------------------------------------------------------------------------------------
-- Joint to joint, always from the chest out, and how many studs his skin lies from the bone at each end.
local WAYS = {
	{ "Spine3", "Spine1", 2.9, 2.5 }, { "Spine1", "Hips", 2.5, 2.4 }, { "Hips", "Tail2", 2.4, 2 },
	{ "Spine3", "Neck2", 2.9, 2.6 }, { "Neck2", "Neck4", 2.6, 2.1 }, { "Neck4", "Head", 2.1, 1.7 },
	{ "Spine3", "L_UpperArm", 2.9, 2.2 }, { "L_UpperArm", "L_Forearm", 2.2, 1.7 }, { "L_Forearm", "L_ForePaw", 1.7, 1.2 },
	{ "Spine3", "R_UpperArm", 2.9, 2.2 }, { "R_UpperArm", "R_Forearm", 2.2, 1.7 }, { "R_Forearm", "R_ForePaw", 1.7, 1.2 },
} :: { { any } }
local function joint(model: Model, name: string): Bone?
	local skin = model:FindFirstChild("AsuraBossSkin")
	local bone = skin and skin:FindFirstChild(name, true)
	return if bone and bone:IsA("Bone") then bone else nil
end
-- A strip along his body, on the side the player sees and turned `aside` radians round it.
local function cling(s: Fx.Strip, from: Vector3, to: Vector3, high0: number, high1: number, aside: number, wide: number)
	local camera, along = Workspace.CurrentCamera, to - from
	if not camera or along.Magnitude < 0.1 then return end
	local way = along.Unit
	local out = camera.CFrame.Position - (from + to) / 2
	out -= way * out:Dot(way)
	out = if out.Magnitude > 0.1 then out.Unit else UP
	out = out * math.cos(aside) + way:Cross(out) * math.sin(aside)
	Fx.span(s, from + out * high0, to + out * high1, wide, wide * 0.75)
end

-- While one heavy blow does not stop him. White and iron-grey, never gold: gold is the bolt that can be caught.
local firmed: Part? = nil
local function firm(he: BasePart, model: Model)
	local camera = Workspace.CurrentCamera
	if not camera or (firmed and firmed.Parent) then return end
	local root = holder(camera, "SkarnFirm", he.CFrame, Vector3.new(6, 4, 14))
	firmed = root
	local began: number, let: number? = clock(), nil
	local random = Random.new(math.floor(began * 1000) % 100000 + 1)
	local rows: { any } = {}
	for i, w in WAYS do
		local a, b = joint(model, w[1]), joint(model, w[2])
		if a and b then table.insert(rows, { S = sign(root, "Firm", jagged(random), ColorSequence.new(HOT, IRON), { ZOffset = 1.5 }), A = a, B = b, H0 = w[3], H1 = w[4], Seed = i * 3.7, Phase = i * 0.618, Cut = -1, Aside = 0, Wide = 2 }) end
	end
	local flecks = throw(root, 0, SPARK, { Speed = range(3, 12), Lifetime = range(0.4, 0.8), Acceleration = Vector3.new(0, -50, 0) })
	run(root, function(now: number): boolean
		if not he:IsDescendantOf(Workspace) then firmed = nil; return true end
		root.CFrame = he.CFrame
		if not let and model:GetAttribute("AsuraStormFirm") ~= true then -- it tears off him at once: the opening is as plain as the holding
			let, firmed = now, nil
			if #rows > 0 then flecks:Emit(Fx.count(14)) end
		end
		local off = if let then smooth((now - let) / 0.12) else 0
		local o = smooth((now - began) / 0.1) * (1 - off)
		local steady = Comfort.reducedFlashes() or Comfort.reducedMotion()
		for _, r in rows do
			local cut = if steady then 0 else math.floor((now - began) / Comfort.MinRecut + r.Phase)
			if cut ~= r.Cut and not let then
				r.Cut, r.Aside, r.Wide = cut, random:NextNumber(-0.9, 0.9), random:NextNumber(1.6, 2.7)
				r.S.Beam.Texture = jagged(random)
			end
			cling(r.S, r.A.TransformedWorldCFrame.Position, r.B.TransformedWorldCFrame.Position, r.H0 + 3 * off, r.H1 + 3 * off, r.Aside, r.Wide)
			if steady or not Fx.arrived(r.S.Beam.Texture) then show(r.S, 0.8 * o)
			else r.S.Beam.Transparency = Fx.rags(o, r.Seed, (now - began) * 1.3) end -- the gaps in it run outward, and the light with them
			if off >= 1 then r.S.Beam:Destroy() end
		end
		if off >= 1 then table.clear(rows) end
		return let ~= nil and now - let > 0.85
	end)
end

-- CAUGHT -----------------------------------------------------------------------------------------------------------------------------------
local RETURN, FLIGHT, HELD = 0.45, 0.2, 0.07 -- seconds: from the catch to his body, of that on the way, and standing still before it leaves
local LEGS, SPLIT = 5, 0.76 -- corners of its way, and how far along it breaks into three

-- The steel a player holds: his hand on it, and its tip. The stock blade hangs on his model as AsuraWeapon, any other in ArsenalWeapon
-- (WeaponModels). Without one his hands take the bolt.
local function blade(model: Model?, origin: Vector3, toward: Vector3): () -> (Vector3, Vector3, Vector3)
	local right = model and (model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")) :: any
	local left = model and (model:FindFirstChild("LeftHand") or model:FindFirstChild("Left Arm")) :: any
	local held = model and (model:FindFirstChild("AsuraWeapon") or model:FindFirstChild("ArsenalWeapon"))
	local steel: BasePart?, long = nil, 1
	for _, p in if not held then {} elseif held:IsA("BasePart") then { held } else held:GetChildren() do
		if p:IsA("BasePart") and math.max(p.Size.X, p.Size.Y, p.Size.Z) > long then steel, long = p, math.max(p.Size.X, p.Size.Y, p.Size.Z) end
	end
	local axis = Vector3.zero
	if steel and right then
		axis = (if steel.Size.X == long then Vector3.xAxis elseif steel.Size.Y == long then Vector3.yAxis else Vector3.zAxis) * long / 2
		if (steel.CFrame * axis - right.Position).Magnitude < (steel.CFrame * -axis - right.Position).Magnitude then axis = -axis end
	end
	return function(): (Vector3, Vector3, Vector3)
		local near = origin + toward * 1.5 + UP * 0.7
		local a, b = if right then right.Position else near, if left then left.Position else near - UP * 0.3
		if steel and right then return a, steel.CFrame * axis, b end
		local mid = (a + b) / 2
		return mid, mid + (toward + UP * 0.9).Unit * 1.6, b
	end
end

local function caught(cue: any, origin: Vector3, entity: any, hands: any)
	local d, he = cue.Data, entity.Root
	if not he then return end
	local begun = clock()
	for root, s in strays do -- the bolt that was falling here bends into the blade: it never reaches the ground
		if root.Parent and ((s.At - origin) * FLAT).Magnitude < s.Reach + 3 and math.abs(begun - s.Impact) < 0.4 then root:Destroy() end
	end
	local impact = math.max(tonumber(d.impact) or begun + RETURN, begun)
	local leap = math.max(impact - FLIGHT, begun) -- a late cue has less time in the blade, never a later hit
	local ends = impact + 0.75
	-- Not one of his hazards: it may break his stance, and the cancel that brings must not wipe it off him.
	local root: Part? = hands.group(cue, "SkarnCaught", origin, ends, function() end)
	if not root then return end
	local random = Random.new(math.floor(begun * 1000) % 100000 + 1)
	local player = if type(d.source) == "number" then Players:GetPlayerByUserId(d.source) else nil
	local toward = Fx.flatUnit(he.Position - origin, Vector3.zAxis)
	local held = blade(player and player.Character, origin, toward)
	local feet = stone(root, origin - UP * 3)

	local function strips(n: number, name: string, colour: (number) -> ColorSequence, props: Look?): { Fx.Strip }
		local list = {}
		for i = 1, n do list[i] = Fx.strip(root, name, jagged(random), colour(i), props) end
		return list
	end
	local function hue(u: number): Color3 return GOLD:Lerp(HOT, math.clamp(u, 0, 1)) end -- gold where it leaves the hand, white-hot where it strikes
	local function white(): ColorSequence return ColorSequence.new(HOT) end
	local fall = strips(3, "Fall", function(i) return ColorSequence.new(hue(1.2 - i * 0.3), hue(0.9 - i * 0.3)) end)
	local halo = Fx.strip(root, "BladeGold", jagged(random), ColorSequence.new(GOLD), { ZOffset = 0.4 })
	local core = Fx.strip(root, "BladeCore", TEX.Band, ColorSequence.new(HOT), { ZOffset = 0.6 })
	local jumps = strips(Fx.count(4), "Jump", function() return ColorSequence.new(PALE, GOLD) end, { ZOffset = 0.5 })
	local mass = {}
	for i = 1, 2 do mass[i] = Fx.strip(root, "Mass", TEX.Smoke, ColorSequence.new(hue((i - 1) / LEGS), hue(i / LEGS)), { LightEmission = 0.8 }) end
	local trunk = strips(LEGS, "Trunk", function(i) return ColorSequence.new(hue((i - 1) / LEGS), hue(i / LEGS)) end, { ZOffset = 0.3 })
	local forks = strips(6, "Fork", white, { ZOffset = 0.3 })
	local after = strips(Fx.count(3), "After", function(i) return ColorSequence.new(hue(i * 0.3), HOT) end)
	local crawl = strips(Fx.count(5), "Crawl", white, { ZOffset = 1.5 })
	local iron: { { any } } = {} -- both ways along him from where it bites
	for i, n in { 4, 1, 7, 5, 10 } do iron[i] = { joint(entity.Model, WAYS[n][1]) or false, joint(entity.Model, WAYS[n][2]) or false, WAYS[n][3], WAYS[n][4] } end

	-- Its corners: how far along, aside and up, in shares of how far it strays. Mostly from side to side, never evenly.
	local along: { { number } }, side = { { 0, 0, 0 } }, if random:NextNumber() < 0.5 then -1 else 1
	for i = 1, LEGS do
		if random:NextNumber() < 0.75 then side = -side end
		along[i + 1] = { SPLIT * (i + (if i == LEGS then 0 else random:NextNumber(-0.24, 0.24))) / LEGS, side * random:NextNumber(0.4, 1.3), random:NextNumber(-0.5, 1) }
	end
	local bends: { { number } } = {}
	for j = 1, 3 do bends[j] = { random:NextNumber(0.35, 0.65), (j - 2) * random:NextNumber(0.5, 1.1), random:NextNumber(-0.8, 0.8) } end
	local names = { "Spine3", if random:NextNumber() < 0.5 then "Neck2" else "Neck3", if random:NextNumber() < 0.5 then "L_UpperArm" else "R_UpperArm" }
	local into: { [number]: Bone } = {}
	for j, name in names do into[j] = joint(entity.Model, name) :: any end
	local function bite(j: number, from: Vector3): Vector3 -- on his skin, on the side it comes from
		local p = if into[j] then into[j].TransformedWorldCFrame.Position else he.Position + Vector3.new((j - 2) * 3, j - 2, 0)
		return p + (from - p).Unit * 2.4
	end

	-- One crooked piece, drawn as far as `shown` of the way from `a` to `b`. Wider than this for its length the picture squashes into a letter Z.
	local function leg(s: Fx.Strip, a: Vector3, b: Vector3, w0: number, w1: number, shown: number, o: number)
		if shown <= 0 or o <= 0 then s.Beam.Transparency = NumberSequence.new(1); return end
		local most, lap = (b - a).Magnitude * 0.42, (b - a) * 0.06
		Fx.span(s, a - lap, a:Lerp(b, math.min(shown, 1)) + lap * math.min(shown, 1), math.min(w0, most), math.min(w1, most))
		show(s, Comfort.flash(o))
	end

	-- dust and spray pressed out flat round his feet
	local pressed: Look = { Speed = range(16, 38), Drag = 4, EmissionDirection = TOP, SpreadAngle = Vector2.zero, Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward }
	local ring = holder(root, "Pressed", CFrame.new(feet + UP * 0.5), Vector3.new(3, 0.5, 3))
	local dust = throw(ring, 16, pressed, { Texture = TEX.Smoke, Color = ColorSequence.new(MIST, rgb(70, 70, 72)), LightEmission = 0.05, LightInfluence = 0.6, Size = seq({ { 0, 1, 0.4 }, { 1, 3.8, 1.2 } }),
		Transparency = seq({ { 0, 0.45 }, { 0.4, 0.6 }, { 1, 1 } }), Lifetime = range(0.3, 0.6) })
	local spray = throw(ring, 18, STREAK, pressed)
	local off = holder(root, "Kick", CFrame.new(origin))
	local kick = throw(off, 0, SPARK, { Color = ColorSequence.new(PALE, GOLD), EmissionDirection = OUT, SpreadAngle = Vector2.new(50, 50) })
	local wound = holder(root, "Bite", CFrame.new(he.Position))
	local sparks = throw(wound, 0, SPARK, { Color = ColorSequence.new(HOT, GOLD), EmissionDirection = OUT, SpreadAngle = Vector2.new(60, 60), Speed = range(18, 60), Lifetime = range(0.25, 0.7), Size = seq({ { 0, 1.6, 0.6 }, { 1, 0.2 } }) })
	local heat = throw(wound, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(HOT, GOLD), LockedToPart = true, ZOffset = 3, Speed = range(0), Lifetime = range(0.7), RotSpeed = range(-20, 20),
		Size = seq({ { 0, 3, 1 }, { 0.12, 6.5, 2 }, { 1, 5, 1.5 } }), Transparency = seq({ { 0, 1 }, { 0.1, 1 - Comfort.flash(0.55) }, { 0.45, 1 - Comfort.flash(0.35) }, { 1, 1 } }) })
	local trace = holder(root, "Trace", CFrame.new(origin))
	local embers = throw(trace, 0, SPARK, { Color = ColorSequence.new(PALE, EMBER), SpreadAngle = Vector2.new(180, 180), Speed = range(0.5, 4), Lifetime = range(0.25, 0.7), Acceleration = Vector3.new(0, -14, 0),
		Size = seq({ { 0, 0.55, 0.25 }, { 1, 0.1 } }) })

	local sky, high, near = Vector3.new(random:NextNumber(-7, 7), 40, random:NextNumber(-7, 7)), Vector3.new(random:NextNumber(-6, 6), 16, random:NextNumber(-6, 6)), -toward * 2.5 + Vector3.new(random:NextNumber(-2, 2), 5.5, random:NextNumber(-2, 2))
	local hops: { { Cut: number, Off: Vector3, To: Vector3 } } = {}
	local from: Vector3?, path: { Vector3 }, across, wander = nil, {}, { Vector3.xAxis, UP }, 1
	local left, struck = false, false
	run(root, function(now: number): boolean
		local hand, tip, other = held()
		local stay = leap - begun
		local resting = now >= leap - HELD and now < leap
		local t = (if now < leap then math.min(now, leap - HELD) else now) - begun -- in the held instant its clock stands still, and so does all of it
		dust.TimeScale, spray.TimeScale = if resting then 0.05 else 1, if resting then 0.05 else 1

		-- down out of the sky onto the tip, its tail coming after it
		local gone = if now < leap and stay > HELD then 3 * smooth((t - stay * 0.1) / (stay * 0.5)) else 3
		local down = { tip + sky, tip + high, tip + near, tip }
		for i, s in fall do
			local k = math.clamp(gone - i + 1, 0, 1)
			leg(s, down[i]:Lerp(down[i + 1], k), down[i + 1], 3.4 - i * 0.6, 2.8 - i * 0.6, if k < 1 then 1 else 0, 0.95)
		end
		-- along the steel into the guard: white-hot at its heart, gold round it
		local full = if stay > HELD then smooth(t / (stay * 0.5)) else 1
		local cool = if now < leap then 1 else 1 - smooth((now - leap) / 0.6)
		local lit = tip:Lerp(hand, math.max(full, 0.02))
		Fx.span(core, tip, lit, 0.5, 0.6)
		Fx.show(core, if Fx.arrived(TEX.Band) then Comfort.flash(cool * cool) else 0, 0.5, 0.5)
		Fx.span(halo, tip, lit, 1.3, 2)
		show(halo, Comfort.flash(0.9 * cool))
		-- jumping between blade, hands and ground; once it has left, only over the blade
		for i, s in jumps do
			local h = hops[i]
			local cut = math.floor(t / Comfort.MinRecut + i * 0.37)
			if not h or h.Cut ~= cut then
				local a = random:NextNumber(0, TAU)
				h = { Cut = cut, Off = Vector3.new(random:NextNumber(-0.6, 0.6), random:NextNumber(-0.6, 0.6), random:NextNumber(-0.6, 0.6)), To = Vector3.new(math.cos(a), 0, math.sin(a)) * random:NextNumber(1.6, 3.6) }
				hops[i] = h
				s.Beam.Texture = jagged(random)
			end
			local a, b = tip:Lerp(hand, 0.2 + 0.2 * i) + h.Off, if i == 1 then feet + h.To elseif i == 2 then other elseif i == 3 then feet - h.To else tip + h.Off * 1.5
			Fx.span(s, a, b, 1.3, 0.8)
			show(s, Comfort.flash(0.85 * full * (if i % 2 == 1 and now >= leap then 1 - smooth((now - leap) / 0.15) else cool)))
		end
		if now < leap then return false end

		-- home: thick at the player, breaking into three before him
		if not left then
			left, from = true, tip
			off.CFrame = CFrame.lookAt(tip, tip - toward)
			kick:Emit(Fx.count(12))
		end
		local start = from :: Vector3
		local age = now - impact
		if age < 0 or not struck then -- he flies on while it comes: its end stays on him, its corners with it
			local goal = bite(1, start)
			local way = goal - start
			across[1] = Fx.flatUnit(way, Vector3.zAxis):Cross(UP)
			across[2] = across[1]:Cross(way.Unit)
			wander = math.clamp(way.Magnitude * 0.075, 1.5, 9)
			for i, c in along do path[i] = start + way * c[1] + (across[1] * c[2] + across[2] * c[3]) * wander end
		end
		local k = if age >= 0 then 1 else math.clamp((now - leap) / (impact - leap), 0, 1)
		local q = smooth(age / 0.5)
		local sink = UP * 9 * math.max(age - 0.06, 0) ^ 2
		for i, s in trunk do
			local u, wide = i / LEGS, 1 - 0.5 * q
			leg(s, path[i] - sink, path[i + 1] - sink, (4.4 - 2.4 * (u - 1 / LEGS)) * wide, (4.4 - 2.4 * u) * wide, k / SPLIT * LEGS - i + 1, 1)
			if age > 0.06 and Fx.arrived(s.Beam.Texture) then -- what stays is a broken trace that cools and falls
				s.Beam.Transparency = Fx.rags(Comfort.flash(0.9 * (1 - (age - 0.06) / 0.62)), i * 2.3 + wander, age * 2)
				s.Beam.Color = ColorSequence.new(hue(u - 1 / LEGS):Lerp(EMBER, q), hue(u):Lerp(EMBER, q))
			end
		end
		for i, s in mass do leg(s, path[i], path[i + 1], 6.4 - i, 5.4 - i, k / SPLIT * LEGS - i + 1, 0.5 * (1 - smooth(age / 0.2))) end
		local broken = path[LEGS + 1]
		for j = 1, 3 do
			local goal, b = bite(j, broken), bends[j]
			local bend = broken:Lerp(goal, b[1]) + (across[1] * b[2] + across[2] * b[3]) * wander * 0.8
			local far, o, wide = math.clamp((k - SPLIT) / (1 - SPLIT), 0, 1) * 2, 1 - smooth((age - 0.08) / 0.22), if j == 1 then 2.2 else 1.5
			leg(forks[j * 2 - 1], broken, bend, wide, wide * 0.8, far, o)
			leg(forks[j * 2], bend, goal, wide * 0.8, wide * 0.4, far - 1, o)
		end
		if age < 0 then return false end

		-- it bites: exactly at the moment the server hurts him
		local goal = bite(1, start)
		wound.CFrame = CFrame.lookAt(goal, start)
		if not struck then
			struck = true
			sparks:Emit(Fx.count(24))
			heat:Emit(3)
			local gap = broken - start
			trace.CFrame, trace.Size = CFrame.lookAt(start + gap / 2, broken), Vector3.new(wander * 1.6, wander * 1.2, gap.Magnitude)
			embers:Emit(Fx.count(36))
		end
		-- thinner ones run the same way after it, one stretch taking over from the last: each is lit once
		for i, s in after do
			local a, b = path[i * 2 - 1], if i == 3 then goal else path[i * 2 + 1]
			local aside = (across[2] * (if i % 2 == 0 then 0.6 else -0.5) + across[1] * 0.4) * wander
			leg(s, a + aside * (if i == 1 then 0 else 1), b + aside * (if i == 3 then 0 else 1), 1.4, 1, 1, 0.8 * math.sin(math.pi * math.clamp((age + 0.03 - 0.06 * i) / 0.13, 0, 1)))
		end
		for i, s in crawl do -- and it runs along his iron
			local w, x = iron[i], age - 0.03 * (i - 1)
			if w[1] and w[2] then
				cling(s, w[1].TransformedWorldCFrame.Position, w[2].TransformedWorldCFrame.Position, w[3], w[4], bends[(i - 1) % 3 + 1][3], 2.4)
				show(s, Comfort.flash(0.9 * smooth(x / 0.05) * (1 - smooth((x - 0.18) / 0.22))))
			end
		end
		return now >= ends
	end)
end

-- HIS BITE --------------------------------------------------------------------------------------------------------------------------------
-- The one blow of his that is met and not left, so nothing of a bolt belongs to it: his head tells it. The rain he shakes off runs down his jaws,
-- thicker and thicker, and stops from `lock` to the snap while he holds his breath. That stillness is the moment to deflect. On the floor only
-- wet stone darkens, faintly, once the place stands still.
local function bitten(cue: any, at: Vector3, entity: any, track: Track, hands: any)
	local d = cue.Data
	local impact, facing = tonumber(d.impact) or clock() + 0.3, Fx.flatUnit(Vector3.new(tonumber(d.fx) or 0, 0, tonumber(d.fz) or 0), Vector3.zAxis)
	local mouth = hands.mouthOf(entity.Model)
	if d.stage == "mark" then
		local root = hands.group(cue, "SkarnJaws", at, impact + 0.6, track)
		if not root then return end
		local began, lock = clock(), tonumber(d.lock) or impact - 0.3
		local host = holder(root, "Drip", CFrame.new(at + UP * 6), Vector3.new(2.6, 0.6, 3.6))
		local rain = throw(host, 0, STREAK, { EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(17, 17), Speed = range(3, 12), Drag = 0.3, Lifetime = range(0.3, 0.6), Acceleration = Vector3.new(0, -48, 0),
			Size = seq({ { 0, 0.5, 0.2 }, { 0.5, 1.4, 0.45 }, { 1, 0.3 } }), Transparency = seq({ { 0, 0.2 }, { 0.7, 0.35 }, { 1, 1 } }) })
		local breathes = throw(host, 0, RAG, { SpreadAngle = Vector2.new(16, 10), Speed = range(3, 8), Lifetime = range(0.5, 0.9), Size = seq({ { 0, 1, 0.3 }, { 1, 3.4, 1 } }) })
		run(root, function(now: number): boolean
			local m = mouth()
			if m then host.CFrame = CFrame.lookAt(m, m + facing) end
			local k = math.clamp((now - began) / math.max(lock - began, 0.1), 0, 1)
			rain.Rate = if now < lock then Fx.count(22 + 110 * k * k) else 0
			breathes.Rate = if now < lock then Fx.count(6) else 0
			return now >= impact + 0.6
		end)
	elseif d.stage == "lock" then
		local root = hands.group(cue, "SkarnBite", at, impact + FADE, track)
		if not root then return end
		patch(root, stone(root, at) + UP * 0.05, TEX.Smoke, DARK, (tonumber(d.radius) or 7.5) / SOFT, 0.35, impact + FADE - clock(), 0.12, 0)
		run(root, function(now: number): boolean return now >= impact + FADE end)
	elseif d.stage == "strike" or d.stage == "turned" then -- the jaws shut: water off the stone and his breath. Turned aside, it flies back past his head
		local now0, back = clock(), d.stage == "turned"
		local root = hands.group(cue, if back then "SkarnTurned" else "SkarnSnap", at, now0 + 0.9, track)
		if not root then return end
		local from = if back then mouth() or at + UP * 4 else stone(root, at) + UP * 0.8
		local way = if back then (UP * 0.7 - facing).Unit else (UP * 0.55 + facing).Unit
		local host = holder(root, "Spray", CFrame.lookAt(from, from + way), Vector3.new(3.4, 1, 1))
		throw(host, 26, STREAK, { EmissionDirection = OUT, SpreadAngle = Vector2.new(if back then 26 else 58, 24), Speed = range(14, 40), Drag = 1.5, Lifetime = range(0.25, 0.6), Acceleration = Vector3.new(0, -50, 0),
			Size = seq({ { 0, 0.6, 0.25 }, { 0.4, 1.7, 0.6 }, { 1, 0.3 } }) })
		throw(host, 5, RAG, { SpreadAngle = Vector2.new(30, 14), Speed = range(8, 20), Drag = 3, Lifetime = range(0.45, 0.8), Size = seq({ { 0, 1.4, 0.4 }, { 1, 4.6, 1.4 } }) })
		if back then throw(host, 7, SPARK) end -- steel on teeth
		run(root, function(now: number): boolean return now >= now0 + 0.9 end)
	end
end

-- What only the storm draws, for a cue of his. True: this takes the place of today's look for that cue. `hands`: WyrmEffects' own tools.
function Weather.cue(cue: any, origin: Vector3, entity: any, track: Track, hands: any): boolean
	local model = entity.Model
	if not Storm or not model or model:GetAttribute("AsuraStorm") ~= true then return false end
	local d = cue.Data
	if cue.Kind == "BossBoltBack" then caught(cue, origin, entity, hands); return true end
	if d.bite == true then bitten(cue, origin, entity, track, hands); return true end
	if d.stray and (d.stage == "mark" or d.stage == "strike") then stray(cue, origin, track, hands); return true end
	if d.gale and d.stage == "strike" then gale(cue, origin, track, hands); return true end
	if cue.Kind == "Telegraph" and d.move == "HeavenlyBreathRun" then breath(cue, origin, entity, track, hands)
	elseif cue.Kind == "BossTeleport" and d.stage == "warn" then column(cue, origin, track, hands) end
	return false
end

-- Once for each body of his in this client's world (WyrmEffects.ready). It wakes with AsuraStorm and is gone with it, or with his body.
function Weather.start(root: BasePart)
	local model = root.Parent :: Model?
	if not Storm or not model then return end
	local link: RBXScriptConnection? = nil
	local function switch()
		local on = model:GetAttribute("AsuraStorm") == true and root:IsDescendantOf(Workspace)
		if on and not link then link = RunService.Heartbeat:Connect(blow)
		elseif not on and link then
			link:Disconnect()
			link = nil
			clear()
		end
		if on and model:GetAttribute("AsuraStormFirm") == true then firm(root, model) end
	end
	model:GetAttributeChangedSignal("AsuraStorm"):Connect(switch)
	model:GetAttributeChangedSignal("AsuraStormFirm"):Connect(switch)
	root.AncestryChanged:Connect(switch)
	switch()
end

return table.freeze(Weather)
