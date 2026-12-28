--!strict
-- The lights Anselm wakes under his lake (server: AnselmLights, cue "HuntingLight"). Something pale wakes far off in the water and swims at whoever it hunts: one soft core
-- that leads, and a wake that bends after it, so that one still picture tells where it goes. It gathers while the water lifts over it, leaps, and dives again.
-- Where it is and when it strikes is the server's word alone; this is its picture (tools/vfx/hunt_pictures.py).
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Comfort = require(Shared.EffectsPreference)
local Fx = require(script.Parent.SpellFx)
local Surfaces = require(script.Parent.CombatSurfaces)
local Audio = require(script.Parent.SpatialAudio)
local Hunt = {}

local UP, WHITE = Vector3.yAxis, Color3.new(1, 1, 1)
local WIDE, LONG, AHEAD = 15, 28, 5 -- studs: its picture on the water, and how much of that runs before it
local SHORT = 11 -- just woken, or gathered: its picture is never shorter, or it lies there as a flat bar
local UNDER = 1.1 -- studs of water over it, where no surface is found
local WEAVES, NEAR = 2.5, 5 -- studs it swings to either side far off; from NEAR studs on it is where the server has it
local KEEPS, GUESSES = 16, 0.15 -- shares a second in which it closes on the server's place, told ten times a second; and seconds it swims on by itself after the last word
local QUIET = 1 -- seconds without a word, and it is gone
local LIFTS = 13 -- studs across the water that rises over it
local TALL = 5.4 -- studs, the sleeper's face as it comes out of the water: it stands upright, for a strip along its flight points at the lens and is a flag
local THROWN, SPRAY, HIGH = { 0, 0.06, 0.15, 0.28 }, 0.46, 7.5 -- the water it breaks through, simulated: seconds at which each picture of it begins, and it lies flat again; studs
local HOME, ASIDE = 0.45, 7 -- seconds a parried light needs back to him; and studs its way bows out, or the body before the lens hides all of it
local DRAWS = 0.58 -- seconds HuntGather is long: it is started so that its end is the leap
local HEARD = 18 -- studs at which its sounds are still at full strength: whoever does not see it hears from which side it comes
local FIRST, SLOW, QUICK, HIGHER = 0.35, 0.24, 0.09, 4 -- its strokes tell how near it is, and nothing else changes them: the first, seconds after the click (he needs one second to be here); seconds between two at 30 studs and at 5; half tones higher at 5
local RUNS = 0.25 -- seconds the click takes through the water, to where a light wakes: from the lantern it put out, or from his feet. The eye goes with it
local LAST = 1 -- seconds without another click, and it was the last (server: a bead every 0.7)
local DIM, HUSH = 0.4, 0.85 -- how far the vault darkens then, and how far the music goes; until his next own blow lands
local LONGEST = 9 -- seconds, if none comes
-- With each click one of the six lanterns round his lake dies, and its flame is the light that comes (Orchestrator, 26 Dec 2026).
local GUTTERS = 0.2 -- seconds: it sinks, flares once more and is gone
local PREYS = 30 -- studs from the prey at which a light wakes, more or less. Only what the server tells goes into the choice, so every player sees the same lantern die
local KINDLES, APART = 0.5, 0.26 -- seconds one needs to catch fire again after his great blow, and from one to the next: all within two
local ROUND, NEXT = 6, 0.08 -- lanterns, all out with the last click of a count, however few beads it has; and seconds between two that one click puts out
local STEPS = 20
local EVEN: { NumberSequence } = {}
for n = 0, STEPS do EVEN[n] = NumberSequence.new(1 - n / STEPS) end

type Sheet = { Beam: Beam, Step: number }
type Light = {
	Root: Part, A: Attachment, B: Attachment, Foot: Attachment, Top: Attachment, Nose: Attachment, Tail: Attachment, Chin: Attachment, Crown: Attachment, Glow: Sheet, Body: Sheet, Later: Sheet, Lift: Sheet, Trail: Sheet, Face: Sheet, Lamp: PointLight,
	At: Vector3, Seen: Vector3, SeenAt: number, Going: Vector3, Way: Vector3, Water: number, Past: { { At: Vector3, T: number } },
	State: string, Since: number, Impact: number, Born: number, Ends: number?, Heat: number, Prey: any, Back: any, From: Vector3, Leapt: number?, Burst: Vector3, Calm: number, N: number, Stroke: number, Drew: boolean, Start: Vector3?, Woke: number, Torn: number,
}
local lights: { [string]: Light } = {}
local link: RBXScriptConnection? = nil
local quiet: { Since: number, Ends: number }? = nil -- after his last bead
local dead: { [number]: { At: number, From: number, Back: number? } } = {} -- the lanterns that are out: since when, how bright it was, and when it catches fire again
local relit: number? = nil -- when the count they died for is over. Only the server's word sets it: his small blows in between light nothing

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function show(s: Sheet, k: number)
	local step = math.round(math.clamp(k, 0, 1) * STEPS)
	if step == s.Step then return end
	s.Step = step
	s.Beam.Transparency = EVEN[step]
	s.Beam.Enabled = step > 0
end
-- Its sounds (tools/vfx/hunt_sounds.py). Until they are uploaded it swims without them.
local function sound(key: string, at: Instance, volume: number, pitch: number?)
	local s = Audio.play(key, at, volume, false, pitch, "ClipLength")
	if s then s.RollOffMinDistance = HEARD end
end
-- The quiet after his last bead: the vault darkens, so that the lights and his next blow are all there is to see, and the music sinks, so that they are heard.
local function hold(share: number, lamps: { [number]: number }?)
	Audio.hush(HUSH * share)
	local lake = script.Parent:FindFirstChild("LakeLight")
	local light = lake and (require(lake) :: any)
	if light and light.turn then light.turn({ Dim = DIM * share, Lamps = lamps }) end
end
-- How bright lantern `i` burns, 0 to 1.
local function burns(i: number, now: number): number
	local d = dead[i]
	if not d then return 1 end
	if d.Back and now >= d.Back then
		local k = ease((now - d.Back) / KINDLES)
		return k * (1 - 0.3 * (1 - k) * math.abs(math.sin(now * 21 + i)))
	end
	local k = math.max(0, now - d.At) / GUTTERS
	return d.From * (if k < 0.3 then 1 - 2.2 * k elseif k < 0.55 then 0.34 + 2 * (k - 0.3) else math.clamp(0.84 * (1 - (k - 0.55) / 0.45), 0, 1))
end
-- Puts out the burning lantern that lies most in the direction in which a light wakes: before the player's eyes. Where its flame stood, or nil: no such lake, or all are out.
local function snuff(at: Vector3, way: Vector3, now: number): Vector3?
	local look = Shared:FindFirstChild("LakeLook") and (require(Shared.LakeLook) :: any)
	if not look or not look.on() then return nil end
	local from, best, most = at + way * PREYS, nil :: number?, -2
	local flames: { Vector3 } = look.flames()
	for i, flame in flames do
		local d = dead[i]
		local along = -Fx.flatUnit(flame - from, way):Dot(way)
		if along > most and (not d or d.Back and now >= d.Back) then best, most = i, along end
	end
	if not best then return nil end
	dead[best] = { At = now, From = burns(best, now) }
	return flames[best]
end
local PICTURES = { -- whole ids, never put together: the test copy and the upload find them by their text
	HUNT_BED = "rbxassetid://HUNT_BED", HUNT_P_1 = "rbxassetid://HUNT_P_1", HUNT_P_2 = "rbxassetid://HUNT_P_2", HUNT_LIFT = "rbxassetid://HUNT_LIFT", HUNT_FACE = "rbxassetid://HUNT_FACE",
}
local SPLIT = { "rbxassetid://VOW_SPLIT_1", "rbxassetid://VOW_SPLIT_2", "rbxassetid://VOW_SPLIT_3", "rbxassetid://VOW_SPLIT_4" } -- the furrows' water
-- Are its pictures there? Until they are, the server's lights stay switched off: nobody is hunted by something they cannot see.
function Hunt.on(): boolean
	local all = true
	for _, id in PICTURES do all = Fx.arrived(id) and all end
	for _, id in SPLIT do all = Fx.arrived(id) and all end
	Audio.preload({ "ShenBeadClick", "HuntWake", "HuntStroke", "HuntGather", "HuntLeap" })
	return all
end

local function born(at: Vector3, way: Vector3, n: number): Light
	local root = Instance.new("Part")
	root.Name, root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch, root.Transparency, root.Size = "HuntLight", true, false, false, false, 1, Vector3.one
	root.CFrame, root.Parent = CFrame.new(at), Workspace.CurrentCamera
	local function point(): Attachment
		local a = Instance.new("Attachment")
		a.Parent = root
		return a
	end
	local a, b, foot, top, nose, tail, chin, crown = point(), point(), point(), point(), point(), point(), point(), point()
	local function sheet(picture: string, from: Attachment, to: Attachment, wide: number, front: number, light: number, facing: boolean): Sheet
		local beam = Instance.new("Beam")
		beam.Name, beam.Attachment0, beam.Attachment1, beam.Texture, beam.Color = "Hunt", from, to, picture, ColorSequence.new(WHITE)
		beam.LightEmission, beam.LightInfluence, beam.FaceCamera, beam.Segments, beam.ZOffset = light, 0, facing, if facing then 1 else 14, front
		beam.TextureMode, beam.TextureLength, beam.TextureSpeed, beam.Width0, beam.Width1 = Enum.TextureMode.Stretch, 1, 0, wide, wide
		beam.Transparency, beam.Enabled, beam.Parent = EVEN[0], false, root
		return { Beam = beam, Step = 0 }
	end
	local hit = Surfaces.ground(root, at + UP * 4)
	local water = if hit and math.abs(hit.Position.Y - at.Y) < 4 then hit.Position.Y else at.Y + UNDER
	local lamp = Instance.new("PointLight") -- on whoever stands over it, from below
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows, lamp.Parent = Color3.fromRGB(255, 184, 104), 14, 0, false, foot
	local t = Workspace:GetServerTimeNow()
	return {
		Root = root, A = a, B = b, Foot = foot, Top = top, Nose = nose, Tail = tail, Chin = chin, Crown = crown, Lamp = lamp,
		Glow = sheet(PICTURES.HUNT_BED, a, b, WIDE, 0, 0, false), Body = sheet(PICTURES.HUNT_P_1, a, b, WIDE, 0.05, 0.4, false), Later = sheet(PICTURES.HUNT_P_2, a, b, WIDE, 0.1, 0.4, false),
		Lift = sheet(PICTURES.HUNT_LIFT, foot, top, LIFTS, 0.15, 0.4, true), Trail = sheet(PICTURES.HUNT_P_1, nose, tail, 9, 0.2, 0.5, true), Face = sheet(PICTURES.HUNT_FACE, chin, crown, TALL * 0.66, 0.4, 0.5, true),
		At = at, Seen = at, SeenAt = t, Going = Vector3.zero, Way = way, Water = water, Past = {}, State = "wake", Since = t, Impact = 0, Born = t, Heat = 0, From = at, Burst = at, Calm = t - 1, N = n, Stroke = t + FIRST, Drew = false, Woke = 0, Torn = 0,
	} :: any
end

-- The place `behind` studs back along the way it came, and which way it went there.
local function trail(light: Light, behind: number): (Vector3, Vector3)
	local at, way, left = light.At, light.Way, behind
	for i = #light.Past, 1, -1 do
		local step = at - light.Past[i].At
		local d = step.Magnitude
		if d > 0.01 then
			way = step.Unit
			if d >= left then return at - way * left, way end
			at, left = light.Past[i].At, left - d
		end
	end
	return at - way * left, way
end

local function lay(at: Attachment, place: Vector3, along: Vector3)
	at.WorldCFrame = CFrame.fromMatrix(place, along, UP:Cross(along).Unit)
end

local function step(light: Light, now: number, dt: number): boolean
	if not light.Ends and now - light.SeenAt > QUIET then light.Ends = now + 0.4 end -- its word was lost
	local ends = light.Ends
	if ends and now >= ends then return false end
	local out = if ends then ease((ends - now) / 0.4) else 1
	local t = now - light.Born
	local state = light.State
	local before = light.At
	if state == "break" then -- beaten, it falls back into the lake and runs home to him
		local him = light.Back and light.Back.Root
		local to = if him and him.Parent then him.Position else light.From
		local k = ease((now - light.Since) / HOME)
		local home = Vector3.new(to.X - light.From.X, 0, to.Z - light.From.Z)
		local bow = UP:Cross(Fx.flatUnit(home, light.Way)) * (ASIDE * math.sin(math.pi * k) * (if light.N % 2 == 0 then 1 else -1))
		light.At = Vector3.new(light.From.X, light.Water - 1, light.From.Z) + home * k + bow
	elseif light.Start and t < RUNS then
		light.At = light.Start:Lerp(light.Seen, 1 - (1 - t / RUNS) ^ 2)
	else
		if light.Start then -- the click has run out, and here something wakes
			light.Start, light.Woke, light.At = nil, t, light.Seen
			light.Way = Fx.flatUnit(light.Prey and light.Prey.Root and light.Prey.Root.Position - light.At or -light.Way, light.Way)
			before = light.At
			table.clear(light.Past)
			light.Foot.WorldPosition = light.At
			sound("HuntWake", light.Foot, 0.7)
		end
		light.At = before:Lerp(light.Seen + light.Going * math.min(now - light.SeenAt, GUESSES), 1 - math.exp(-KEEPS * dt))
	end
	local moved = (light.At - before) * Vector3.new(1, 0, 1)
	if moved.Magnitude > 0.02 and state ~= "gather" then light.Way = moved.Unit end
	local past = light.Past
	if #past == 0 or (past[#past].At - light.At).Magnitude > 1 then
		table.insert(past, { At = Vector3.new(light.At.X, 0, light.At.Z) + UP * light.At.Y, T = now })
		if #past > LONG + 4 then table.remove(past, 1) end
	end
	-- Its heat: it gathers until it strikes, whatever that takes, and cools as it dives.
	local gathers = state == "gather" or state == "leap"
	if state == "gather" then light.Heat = math.max(light.Heat, ease((now - light.Since) / math.max(light.Impact - light.Since, 0.1)))
	elseif state ~= "leap" then light.Heat = math.max(light.Heat - dt / 0.3, 0) end
	local heat, n = light.Heat, light.N
	local woke = if light.Start then ease(t / 0.05) * (1 - ease((t - RUNS + 0.05) / 0.05)) else ease((t - light.Woke) / 0.16)
	local prey = light.Prey and light.Prey.Root
	local off = if prey and prey.Parent then ((light.At - prey.Position) * Vector3.new(1, 0, 1)).Magnitude else 0
	if state == "gather" and not light.Drew and now >= light.Impact - DRAWS then
		light.Drew = true
		sound("HuntGather", light.Foot, 0.75, 1)
		sound("ShenBeadClick", light.Foot, 0.6, 1.12) -- one click: he may leap in 0.58 s. The water alone has nothing sharp enough for a loud fight
	elseif now >= light.Stroke and not gathers and not ends then -- its tail beats quicker and higher the nearer it comes
		local far = if prey then math.clamp((off - NEAR) / 25, 0, 1) else 1
		light.Stroke = now + QUICK + (SLOW - QUICK) * far
		sound("HuntStroke", light.Foot, 0.85, 2 ^ (HIGHER / 12 * (1 - far)))
	end
	local side = Vector3.new(-light.Way.Z, 0, light.Way.X) * (WEAVES * math.sin(t * 17 / (1 + 0.55 * math.min(t, 3)) + n) * ease((off - NEAR) / 9))
	-- On the water: the head leads, the wake follows the way it really came.
	local surface = light.Water + 0.12
	local head = Vector3.new(light.At.X, surface, light.At.Z) + side + light.Way * AHEAD
	local long = (LONG - AHEAD) * (1 - 0.7 * heat)
	local _, came = trail(light, long)
	local back
	back, came = trail(light, long * (0.35 + 0.65 * math.clamp(came:Dot(light.Way), 0, 1))) -- turning hard its wake is short, or it lies there as a crescent
	back = Vector3.new(back.X, surface, back.Z)
	if (back - head).Magnitude < SHORT then back, came = head - light.Way * SHORT, light.Way end
	lay(light.A, head, -light.Way)
	lay(light.B, back, -Fx.flatUnit(came + light.Way, light.Way)) -- half the bend: in a tight turn the whole of it was a crescent
	local pull = math.round((back - head).Magnitude / 3 * 2) / 2
	-- Never twice alike: three slow waves that do not fit into each other.
	local breath = 0.74 + 0.15 * math.sin(t * 7.3 + n * 2) + 0.09 * math.sin(t * 12.7 + n) + 0.08 * math.sin(t * 3.1 + 4 * n)
	local high = math.clamp((light.At.Y - light.Water) / 2, 0, 1) -- how far out of the water it is
	local shown = woke * out * math.min(breath + 0.45 * heat, 1) * (1 - 0.9 * high)
	local turn = 0.5 + 0.5 * math.sin(t * 15 + n)
	show(light.Glow, 0.8 * shown)
	show(light.Body, shown * (0.35 + 0.65 * turn))
	show(light.Later, shown * (1 - 0.65 * turn))
	for _, s in { light.Glow, light.Body, light.Later } do
		if s.Beam.CurveSize0 ~= pull then s.Beam.CurveSize0, s.Beam.CurveSize1 = pull, pull end
	end
	-- The water over it: it wakes under a swell high enough to be found forty studs off, sinks, and lifts the water before it leaps. That water falls where it broke through.
	local leapt = light.Leapt
	local rises = (1.5 + 3 * (1 - ease((t - light.Woke - 0.3) / 0.5)) + 0.35 * math.sin(t * 9 + n) + 2.6 * heat ^ 1.6) * (if light.Start then 0 else woke) * out * ease((now - light.Calm) / 0.3)
	local foot, falls, torn = Vector3.new(light.At.X, light.Water - 0.1, light.At.Z) + side + light.Way * 0.6, 1, 0
	if leapt then -- it tears the lake open: that is wider than the body it leaps at, so it is seen from behind them too
		falls = 1 - ease((now - leapt - 0.2) / (SPRAY - 0.2))
		foot, rises = light.Burst, HIGH
		for i, from in THROWN do if now - leapt >= from then torn = i end end
	end
	if torn ~= light.Torn then
		light.Torn = torn
		light.Lift.Beam.Texture = SPLIT[torn] or PICTURES.HUNT_LIFT
		light.Lift.Beam.Attachment0, light.Lift.Beam.Attachment1 = if torn > 0 then light.Top else light.Foot, if torn > 0 then light.Foot else light.Top
	end
	light.Foot.WorldPosition, light.Top.WorldPosition = foot, foot + UP * math.max(rises, 0.1)
	show(light.Lift, if light.Start then 0 elseif leapt then 0.9 * falls * out else 0.85 * shown)
	light.Lamp.Brightness = Comfort.flash(1.6 * heat * out)
	-- Out of the water: for a moment the sleeper's face, his crown drawn back by the flight, and behind him light that thins out. Before it meets a body it has burst: his face was cut in two by it.
	local face = ease((light.At.Y - light.Water - 0.2) / 0.7) * out * (if prey and prey.Parent then ease((off - 1.8) / 1.7) else 1)
	light.Chin.WorldPosition, light.Crown.WorldPosition = light.At - UP * (0.42 * TALL), light.At + UP * (0.58 * TALL) - light.Way * 1.6
	show(light.Face, face)
	local tail = trail(light, 11)
	light.Nose.WorldPosition, light.Tail.WorldPosition = light.At + light.Way * 2, Vector3.new(tail.X, math.max(tail.Y, light.Water), tail.Z)
	show(light.Trail, 0.9 * face)
	return true
end

local function beat(dt: number)
	local now = Workspace:GetServerTimeNow()
	for key, light in lights do
		if not light.Root.Parent or not step(light, now, dt) then
			light.Root:Destroy()
			lights[key] = nil
		end
	end
	local q = quiet
	if relit and now >= relit then -- it is over: one after the other they catch fire again
		relit = nil
		local n = 0
		for i, d in dead do
			if not d.Back then d.Back, n = now + APART * (n + 0.4 * math.abs(math.sin(i * 5.3))), n + 1 end
		end
	end
	if q or next(dead) then
		local lamps = {}
		for i, d in dead do
			lamps[i] = burns(i, now)
			if d.Back and now >= d.Back + KINDLES then lamps[i], dead[i] = 1, nil end
		end
		local over = not q or now >= q.Ends + 0.15
		hold(if q and not over then ease((now - q.Since) / 0.6) * (1 - ease((now - q.Ends) / 0.15)) else 0, lamps)
		if over then quiet = nil end
	end
	if next(lights) == nil and not quiet and next(dead) == nil and link then
		link:Disconnect()
		link = nil
	end
end

-- One word of the server. `source`: Anselm; `get`: an entity by its id. States: wake, fly, gather, leap, then dodged, guarded, hit or parried; dive, break, spent, gone.
function Hunt.cue(cue: any, source: any, get: (any) -> any)
	local d = cue.Data
	if d.state == "over" then -- the count is over: it lies nowhere
		relit = tonumber(d.impact) or 0
		return Hunt.blow(relit :: number)
	end
	local x, y, z = tonumber(d.x), tonumber(d.y), tonumber(d.z)
	if not x or not y or not z then return end
	local key, now, at = `{cue.Source}/{d.index}`, Workspace:GetServerTimeNow(), Vector3.new(x, y, z)
	local way = Fx.flatUnit(Vector3.new(tonumber(d.wx) or 0, 0, tonumber(d.wz) or 0), Vector3.zAxis)
	local state, light = d.state, lights[key]
	if state == "parried" and light and light.Ends then state = "break" end -- a press that came up to 0.15 s late: his lake has already let the light go
	local over = state == "break" or state == "spent" or state == "gone"
	if not light then
		if over then return end -- it was never seen here
		light = born(at, way, tonumber(d.index) or 1)
		lights[key] = light
		if not link then link = RunService.Heartbeat:Connect(beat) end
	end
	light.Prey, light.Back = get(d.target), source
	local gone = now - light.SeenAt
	light.Going = if state == "wake" or gone < 0.02 or gone > 0.5 then light.Going else (at - light.Seen) / gone
	light.Seen, light.SeenAt = at, now
	if state == "fly" or light.Ends and state ~= "break" then return end
	light.State, light.Since, light.Impact = state, now, tonumber(d.impact) or light.Impact
	if state == "wake" then -- he moves one bead: a lantern dies, its flame runs through the water, and far off something wakes
		local own, out = source and source.Root, 0
		relit = nil
		for _, one in dead do
			if one.Back and now < one.Back then one.Back = nil end -- the next count begins: what has not caught fire yet stays out
			if not one.Back then out += 1 end
		end
		local from = snuff(at, way, now) or own and own.Position or at
		for more = 1, math.round(ROUND * (tonumber(d.n) or 1) / (tonumber(d.of) or ROUND)) - out - 1 do snuff(at, way, now + NEXT * more) end
		light.Way, light.Start, quiet = way, Vector3.new(from.X, at.Y, from.Z), { Since = now + LAST, Ends = now + LONGEST }
		if own then sound("ShenBeadClick", own, 0.7, 1 + 0.06 * (light.N % 3)) end
	elseif state == "gather" then light.Drew = false
	elseif state == "leap" then
		light.Leapt, light.Burst = now, Vector3.new(light.At.X, light.Water - 0.1, light.At.Z)
		sound("HuntLeap", light.Foot, 0.9)
	elseif state == "dive" and light.Leapt then light.Leapt, light.Calm = nil, now + 0.15 end
	if over then
		light.From = light.At
		if state == "break" then
			table.clear(light.Past)
			sound("HuntLeap", light.Foot, 0.45, 0.72) -- it falls back into the lake
		end
		light.Ends = now + (if state == "break" then HOME + 0.3 elseif state == "spent" then 0.6 else 0.25)
	end
end

-- His next own blow lands at `impact`, or he is stopped: with it the quiet ends. The lanterns wait for the end of the count.
function Hunt.blow(impact: number)
	if quiet then quiet.Ends = math.min(quiet.Ends, impact) end
end

-- He is gone, or the player is somewhere else.
function Hunt.clear()
	if quiet or next(dead) then
		local lamps = {}
		for i in dead do lamps[i] = 1 end
		hold(0, lamps)
		quiet, dead, relit = nil, {}, nil
	end
	for key, light in lights do
		light.Root:Destroy()
		lights[key] = nil
	end
end

return Hunt
