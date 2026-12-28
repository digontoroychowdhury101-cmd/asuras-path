--!strict
-- A boss's coming blow, warned in the ground itself: a stain, crawling lightning or splitting stone, by who is striking.
-- It is drawn where the server will measure the hit (BossAttackService.strike): round the boss for a cut, a sweep or a grab,
-- a cut only over the arc he faces, a lane for a charge. It stands at its true size from the first frame; the damage works
-- in from there as the blow nears, and it is brightest just before it lands.
-- What used to be a filled shape (a lane, a disc) comes here with Workspace.AsuraTornFills, the rest once Workspace.AsuraNewWarnings is true or names the boss. Looks only: no hit, no timing.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Comfort = require(Shared.EffectsPreference)
local Fx = require(script.Parent.SpellFx)
local Surfaces = require(script.Parent.CombatSurfaces)
local Lanes = require(script.Parent.TwinLanes)
local Ground = {}

type Joint = { P: Vector3, T: Vector3, N: Vector3 } -- a place on the outline, the way it runs, and outward
type Piece = { A: Joint, B: Joint, Pull: number, Round: number? } -- Round: the radius of an arc piece
-- Fill: how much of a patch's half-width its picture really covers, so a patch can sit right against the edge.
-- Heat: the colour the struck ground glows in (film 326: nothing else is read as fast). Without it the ground goes dark under what shines.
type Look = { Edge: Color3, Body: Color3, Blot: string, Tone: Color3, Size: number, Fill: number, Glow: Color3?, Bolts: boolean?, Wet: boolean?, Loose: boolean?, Lit: boolean?, Six: boolean?, Heat: Color3?, Clears: number? } -- a wave of it has no stones: Wet splashes, Loose is dust off the floor, Lit is ash with its own light in it
type Spot = { Host: Attachment, Due: number, Size: number }

local rgb, seq, TEX = Color3.fromRGB, Fx.seq, Fx.TEX
local RAMP, LATE, FADE = 0.4, 0.5, 0.3 -- seconds: fading in, the last brightening, clearing after the blow
local FINALE = 0.6 -- a phase's Once move: its edge turns white this long before contact (BossEffects)
local LANE = 5 -- a charge strikes this far either side of its line (BossEffects.CHARGE_REACH)
local LIFT = 0.15
local STONES, HOSTS = 44, 7 -- of a shock wave: stones up at one time, and the points its dirt is thrown from in turn
local NEAR_CLEAR, NEAR_FULL = 3, 14 -- a wave fades out this close to the camera (BossEffects)
local STAINED = 2.1 -- how far each patch of stain overlaps the next
local OUTWARD = 26 -- studs a wave or a landing splits the ground round its middle
local AROUND = 34 -- a hazard far wider than this is broken only this far round the watcher
local NEARER = 2 -- studs: what shines is drawn this much nearer the camera, over low mist and between grass, where flat marks drown (film 280, 24 Dec)

-- Dark red light over ash, never blood: young children play this too.
local STAIN: Look = { Lit = true, Heat = rgb(226, 96, 46), Edge = rgb(212, 50, 36), Body = rgb(46, 40, 42), Blot = TEX.Smoke, Tone = rgb(22, 20, 22), Size = 1, Fill = 0.38 }
local LOOKS: { [string]: Look } = {
	Lightning = { Heat = rgb(226, 198, 114), Edge = rgb(255, 224, 130), Body = rgb(64, 52, 26), Blot = TEX.Smoke, Tone = rgb(30, 26, 20), Size = 0.9, Fill = 0.38, Bolts = true },
	Thunder = { Edge = rgb(226, 230, 236), Body = rgb(16, 18, 24), Blot = TEX.Smoke, Tone = rgb(10, 11, 15), Size = 0.9, Fill = 0.38, Bolts = true },
	Iron = { Heat = rgb(246, 166, 82), Edge = rgb(222, 150, 74), Body = rgb(46, 36, 28), Blot = TEX.Crack, Tone = rgb(12, 10, 9), Size = 2, Fill = 0.3, Glow = rgb(255, 146, 58) },
	Magma = { Heat = rgb(244, 114, 46), Edge = rgb(255, 150, 70), Body = rgb(60, 22, 10), Blot = TEX.Crack, Tone = rgb(14, 8, 6), Size = 2, Fill = 0.3, Glow = rgb(255, 118, 40) },
	Frost = { Heat = rgb(146, 188, 208), Edge = rgb(168, 204, 220), Body = rgb(24, 42, 54), Blot = TEX.Crack, Tone = rgb(7, 15, 21), Size = 2, Fill = 0.3, Glow = rgb(150, 178, 190) }, -- ice splitting over dark open water
	Void = { Heat = rgb(116, 56, 180), Edge = rgb(150, 84, 214), Body = rgb(40, 16, 62), Blot = TEX.Smoke, Tone = rgb(26, 10, 40), Size = 1, Fill = 0.38 },
}
LOOKS.Earth = LOOKS.Iron
LOOKS["Lightning+Iron"] = LOOKS.Lightning -- what a Twin strikes with once the other has fallen (BossTactics)
LOOKS.Gust = { Loose = true, Edge = rgb(214, 217, 222), Body = rgb(128, 128, 128), Blot = TEX.Smoke, Tone = rgb(58, 58, 62), Size = 1.2, Fill = 0.38 } -- grit off a wing
LOOKS.Blood = { Lit = true, Edge = rgb(232, 88, 58), Body = rgb(54, 46, 48), Blot = TEX.Smoke, Tone = rgb(24, 21, 23), Size = 1, Fill = 0.38 } -- the same, with a paler lip than his blade and his red-lit floor
LOOKS.Water = { Wet = true, Edge = rgb(196, 210, 208), Body = rgb(74, 92, 90), Blot = TEX.Smoke, Tone = rgb(30, 38, 38), Size = 1, Fill = 0.38 } -- the lake, thrown by his cuts
-- Hester: her small black sun laid into the stone. Where gold burns it hurts; the dark alone never says so, for in her great eclipse her
-- shadow is the safe place (outputs/concepts/effects/ECLIPSE_AND_HEM.md).
LOOKS.Eclipse = { Lit = true, Edge = Fx.ECLIPSE.Gold, Body = Fx.ECLIPSE.Plum, Blot = TEX.Smoke, Tone = Fx.ECLIPSE.Night, Size = 1, Fill = 0.38, Glow = Fx.ECLIPSE.Burnt,
	Clears = 1.2 } -- seconds: the dark thins out slowly, or the floor flashes back to bright; the gold goes in FADE, for it says danger
-- Anselm's blade: gold light torn into his dark lake, one gold in both his forms, for on the red water of the second a red mark keeps only half its contrast.
-- Six vows, not one of them his: six embers stand round the edge of his cut, and no seventh (docs/canon/BOSS_SHEETS.md).
local VOWS: Look = { Lit = true, Six = true, Heat = rgb(238, 168, 66), Edge = rgb(255, 202, 104), Body = rgb(38, 34, 30), Blot = TEX.Smoke, Tone = rgb(12, 14, 17), Size = 1, Fill = 0.38 }
-- Drust's ice in his second form: embers under dark ash, never a red floor. Before that it is Frost.
local ICE: Look = { Heat = rgb(222, 88, 60), Edge = rgb(214, 48, 40), Body = rgb(46, 38, 42), Blot = TEX.Crack, Tone = rgb(22, 16, 20), Size = 2, Fill = 0.3, Glow = rgb(255, 62, 40) }

-- The switch is true for every boss, or it names those that have it, so one can be shown and released alone: "SovereignWu,AzureWyrm".
-- `who`: the boss who asks (his model's AsuraEncounter), `form`: the form he is in (AsuraBossPhase).
local FORMS = { GrandmasterShen = 1 } -- named by a switch, he has the new look up to this form: Anselm's second one keeps today's until its own turn
-- A switch on Workspace is true for everybody, or names the foes that have the new look ("GrandmasterShen,WuTheUndying").
function Ground.named(switch: string, who: string?, form: number?): boolean
	local set = Workspace:GetAttribute(switch)
	if set == true then return true end
	return type(set) == "string" and who ~= nil and string.find("," .. set .. ",", "," .. who .. ",", 1, true) ~= nil and (form or 1) <= (FORMS[who] or math.huge)
end
function Ground.on(who: string?, form: number?): boolean return Ground.named("AsuraNewWarnings", who, form) end

local function smooth(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Outlines, in the carrier's own space: its front (-Z) is the way the boss faces.
local function round(at: Vector3, radius: number, a: number): Joint
	local out = Vector3.new(math.sin(a), 0, -math.cos(a))
	return { P = at + out * radius, T = Vector3.new(math.cos(a), 0, math.sin(a)), N = out }
end
local function arc(into: { Piece }, at: Vector3, radius: number, from: number, sweep: number)
	local n = math.clamp(math.ceil(radius * sweep / 6), math.ceil(sweep / (math.pi / 4) - 1e-6), 40)
	for i = 1, n do
		table.insert(into, { A = round(at, radius, from + sweep * (i - 1) / n), B = round(at, radius, from + sweep * i / n), Pull = radius * 4 / 3 * math.tan(sweep / n / 4), Round = radius })
	end
end
local function side(into: { Piece }, from: Vector3, to: Vector3, out: Vector3)
	local way = (to - from).Unit
	local n = math.max(1, math.ceil((to - from).Magnitude / 6))
	for i = 1, n do
		table.insert(into, { A = { P = from:Lerp(to, (i - 1) / n), T = way, N = out }, B = { P = from:Lerp(to, i / n), T = way, N = out }, Pull = (to - from).Magnitude / n / 3 })
	end
end
function Ground.sector(radius: number, degrees: number): { Piece }
	local out: { Piece } = {}
	if degrees >= 360 then arc(out, Vector3.zero, radius, 0, 2 * math.pi); return out end
	local half = math.rad(degrees) / 2
	arc(out, Vector3.zero, radius, -half, 2 * half)
	for _, s in { -1, 1 } do
		local tip = round(Vector3.zero, radius, s * half)
		side(out, Vector3.zero, tip.P, tip.T * s)
	end
	return out
end
-- Everything within `reach` of the line running `length` forward from the carrier.
function Ground.capsule(length: number, reach: number): { Piece }
	local out: { Piece } = {}
	arc(out, Vector3.new(0, 0, -length), reach, -math.pi / 2, math.pi)
	arc(out, Vector3.zero, reach, math.pi / 2, math.pi)
	if length > 0.5 then
		for _, s in { -1, 1 } do side(out, Vector3.new(s * reach, 0, 0), Vector3.new(s * reach, 0, -length), Vector3.new(s, 0, 0)) end
	end
	return out
end

local function strip(root: Part, name: string, a: Attachment, b: Attachment, texture: string, color: Color3, light: number, w0: number, w1: number, pull: number): Beam
	local s = Instance.new("Beam")
	s.Name, s.Attachment0, s.Attachment1, s.Texture, s.Color = name, a, b, texture, ColorSequence.new(color)
	s.TextureMode, s.TextureLength, s.TextureSpeed, s.Segments, s.FaceCamera = Enum.TextureMode.Stretch, 1, 0, 8, false
	s.LightEmission, s.LightInfluence, s.Width0, s.Width1, s.CurveSize0, s.CurveSize1 = light, if light > 0 then 0 else 0.5, w0, w1, pull, pull
	s.Transparency, s.ZOffset = NumberSequence.new(1), if light > 0 then NEARER else 0
	s.Parent = root
	return s
end

-- The unseen part every strip and patch of one effect hangs from.
local function carrier(at: CFrame): Part
	local root = Instance.new("Part")
	root.Name, root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = "GroundWarning", true, false, false, false, false
	root.Transparency, root.Size, root.CFrame = 1, Vector3.one * 0.1, at + Vector3.yAxis * LIFT
	return root
end

-- A blow that strikes everywhere within `radius` in the same instant (AIService.releaseShockwave): the floor kicks up knee to waist high, here
-- more and there less, and never as high as it hurts (6 studs), so it says "be in the air now". What it throws up is over in half a second.
local HEAVE, FALLS = 4.6, 70 -- studs: how high at most; and how hard it comes down (studs a second squared)
local function upheave(at: CFrame, radius: number, look: Look, track: (Part) -> ())
	local root = carrier(at)
	root.Name, root.Parent = "GroundHeave", Workspace.CurrentCamera
	track(root)
	local random, n = Random.new(math.floor(Workspace:GetServerTimeNow() * 1000) % 100000), Fx.count(24)
	for i = 1, n do
		local a, r = i * 2.4 + random:NextNumber(-0.5, 0.5), radius * 0.95 * math.sqrt((i - random:NextNumber()) / n)
		local host = Instance.new("Attachment")
		host.Position, host.Parent = Vector3.new(math.sin(a) * r, 0, math.cos(a) * r), root
		local tall = HEAVE * random:NextNumber(0.35, 1)
		local speed = math.sqrt(2 * FALLS * tall)
		Fx.burst(host, 3, { Texture = TEX.Smoke, Color = ColorSequence.new(look.Body:Lerp(look.Edge, 0.15), look.Tone), LightEmission = 0.05, LightInfluence = 0.6, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(18, 18),
			Size = seq({ { 0, 0.8 }, { 0.4, tall * 0.55 }, { 1, tall * 0.7 } }), Transparency = seq({ { 0, 0.25 }, { 0.5, 0.45 }, { 1, 1 } }), Lifetime = NumberRange.new(0.32, 0.55),
			Speed = NumberRange.new(speed * 0.5, speed * 0.85), Acceleration = Vector3.new(0, -FALLS, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60) })
		Fx.burst(host, 4, { Texture = TEX.Spark, Color = ColorSequence.new(look.Edge, look.Glow or look.Edge), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(24, 24), Orientation = Enum.ParticleOrientation.VelocityParallel,
			Rotation = NumberRange.new(0), Size = seq({ { 0, 0.9 }, { 1, 0.12 } }), Transparency = Fx.HOT, Lifetime = NumberRange.new(0.28, 0.5), Speed = NumberRange.new(speed * 0.6, speed), Acceleration = Vector3.new(0, -FALLS, 0) })
	end
	if task then task.delay(0.7, function() root:Destroy() end) end -- absent in the offline suites
end

-- How far the floor lies under a place. Whoever stands there is no floor.
local function drop(root: Part, w: Vector3): number
	local hit = Surfaces.ground(root, w + Vector3.yAxis * 2)
	local body = if hit and hit.Instance then hit.Instance:FindFirstAncestorOfClass("Model") else nil
	if body and (body:FindFirstChildOfClass("Humanoid") or body:FindFirstChildOfClass("AnimationController")) then hit = nil end
	return if hit and math.abs(hit.Position.Y - w.Y) < 5 then hit.Position.Y - w.Y else 0
end

-- Anselm's cut, sweep or grab: gold light broken on the lake over exactly the ground it strikes, one painted sheet for each arc
-- (tools/vfx/vow_pictures.py). It stands at its full size from the first picture; a wave of light runs through it from him to the
-- reach and is there as the blow lands. Drawn from strips and patches it was a gold rug with an outline (26 Dec 2026).
local VOW_ROUND, VOW_DEEP = 2, 576 / 1024 -- studs its picture runs past the reach, 1.5 of them lit: who misjudges the edge is safe, not hit; its height over its width
local VOW_LATE = Color3.fromRGB(255, 206, 168) -- as the blow comes the gold grows denser and redder, never whiter: bright yellow is the parry's
local VOW_GLOW = 0.2 -- it covers the water more than it adds to it: added to the red lake gold turns orange, and orange on red is lava. Between its waves the dark water stays
local VOW_LIKE: { [any]: number } = { [80] = 90, [120] = 130, [160] = 170, [180] = 170 } -- shapes near enough to share a picture: at their reach the sides lie less than a stud apart
local function vowSheets(arc: number | string): { string }?
	local shape, list, all = VOW_LIKE[arc] or arc, { "WEB_1", "WEB_2" }, true
	for n, part in list do
		list[n] = `rbxassetid://VOW_{shape}_{part}`
		all = Fx.arrived(list[n]) and all
	end
	return if all then list else nil
end
local SPLIT = { "rbxassetid://VOW_SPLIT_1", "rbxassetid://VOW_SPLIT_2", "rbxassetid://VOW_SPLIT_3", "rbxassetid://VOW_SPLIT_4" } -- water thrown up, simulated: one splash at four moments
-- Fetches them ahead, so the first blow of his fight already has them. True once all are there.
local VOW_ARCS: { number | string } = { 40, 60, 90, 130, 140, 170, 300, 360, "FURROW" } -- the shapes that have a picture (tools/vfx/vow_pictures.py, REACH)
function Ground.ready(): boolean
	local all = true
	for _, arc in VOW_ARCS do all = vowSheets(arc) ~= nil and all end
	for _, id in SPLIT do all = Fx.arrived(id) and all end
	return all
end
-- A furrow of the split lake: a strip `Long` studs long before `at`. It begins and ends `Near` and `Far` studs to the right, and is pulled `First` and `Second` to the right a third and two thirds of the way along.
type Furrow = { Long: number, Near: number, First: number, Second: number, Far: number, Flip: boolean }
local FURROW, PAST = 23, 5.6 -- studs: how wide its picture is laid. Drawn 16 wide for a straight furrow, it is lit in full to 4 studs; the bent strip lies up to 1 beside the crooked one, and from the player's eye the light ends half a stud sooner. How far it runs past either end, for a furrow hurts 4 studs round its ends too (BossEncounterRules.segmentHit)
local vows: { [any]: { Root: Part, Impact: number, Goes: any? } } = setmetatable({}, { __mode = "k" }) :: any -- the last one of each fighter
local KEEPS = 14 -- how fast the light closes on where it belongs, shares a second: it slides and never jumps
-- `goes`: the cue of a cut before which he steps and turns (`moves`). The light then lies where he will stand (`lx`, `lz`; without them where he stands) and turns with him.
-- He himself stops turning 0.2 s before the blow (BossAttackService.LOCKED), and so does the light.
local function vow(entity: any, at: CFrame, radius: number, arc: number, sheets: { string }, look: Look, impact: number, track: (Part) -> (), lane: Furrow?, goes: any?)
	local start = Workspace:GetServerTimeNow()
	local before = vows[entity]
	if before and before.Goes and goes and before.Impact > start + 0.1 and before.Goes.move == goes.move and before.Goes.pulse == goes.pulse then before.Goes = goes; return end -- the same cut told again: it slides there
	if before and before.Impact < start + 0.1 then before.Root:Destroy() end -- the next blow of a move is warned as this one lands, on the same ground 0.4 s later: two lights there are one that never ends
	local total = math.max(impact - start, 0.1)
	local root = carrier(at)
	root.Parent = Workspace.CurrentCamera
	track(root)
	local mine = { Root = root, Impact = impact, Goes = goes }
	vows[entity] = mine
	local everywhere, wide, floor = arc > 180, if lane then FURROW else 2 * (radius + VOW_ROUND), drop(root, at * Vector3.new(0, 0, -radius * 0.6))
	local far = if lane then lane.Long else wide / 2 -- the picture's last row and its first, studs before him
	local near = if lane then 0 else far - wide * (if everywhere then 1 else VOW_DEEP) -- where the blow reaches behind him it is square
	local function sheet(n: number, picture: string, color: Color3, light: number): Beam
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		for i, h in { a, b } do
			h.CFrame = CFrame.fromMatrix(Vector3.new(0, floor + n * 0.02, if i == 1 then -far else -near), Vector3.zAxis, if lane and lane.Flip then -Vector3.xAxis else Vector3.xAxis)
			h.Parent = root
		end
		local beam = strip(root, "Vow", a, b, picture, color, light, wide, wide, 0)
		if lane then -- it bends the way the furrow does
			for i, h in { a, b } do
				local along = if i == 1 then Vector3.new(lane.Second - lane.Far, 0, far / 3) else Vector3.new(lane.Near - lane.First, 0, far / 3)
				local aside = Vector3.yAxis:Cross(along).Unit
				h.CFrame = CFrame.fromMatrix(h.Position + Vector3.xAxis * (if i == 1 then lane.Far else lane.Near), along.Unit, if lane.Flip then -aside else aside)
				if i == 1 then beam.CurveSize0 = along.Magnitude else beam.CurveSize1 = along.Magnitude end
			end
			beam.Segments = 24
		end
		return beam
	end
	local white = Color3.new(1, 1, 1)
	local web, other = sheet(1, sheets[1], white, VOW_GLOW), sheet(2, sheets[2], white, VOW_GLOW) -- the same waves a moment later: the two take turns, and the water moves
	local lamp = Instance.new("PointLight") -- it lights his legs and his blade from below
	local under = Instance.new("Attachment")
	under.Position, under.Parent = Vector3.new(0, floor + 1.5, if lane then -6 else -radius * 0.55), root
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows, lamp.Parent = look.Heat or look.Edge, if lane then 20 else radius * 1.2, 0, false, under
	local link: RBXScriptConnection
	local last = start
	local function update()
		local now = Workspace:GetServerTimeNow()
		local left = impact - now
		if left <= -FADE or not root.Parent then
			link:Disconnect()
			root:Destroy()
			return
		end
		local cue, him = mine.Goes, if entity then entity.Root else nil
		if cue and him and him.Parent and left > 0 then
			local stands = if cue.lx and cue.lz then Vector3.new(cue.lx, 0, cue.lz) else him.Position
			local place = Vector3.new(stands.X, root.Position.Y, stands.Z)
			local ahead = Fx.flatUnit(him.CFrame.LookVector, root.CFrame.LookVector) * (if cue.back then -1 else 1)
			root.CFrame = root.CFrame:Lerp(CFrame.lookAt(place, place + ahead), 1 - math.exp(-KEEPS * math.max(now - last, 0)))
		end
		last = now
		local shown = (0.6 + 0.4 * smooth((now - start) / math.min(0.25, total / 4))) * (if left < 0 then smooth(1 + left / FADE) else 1)
		local late = Comfort.flash(smooth(1 - math.max(left, 0) / LATE))
		local front = smooth(1 - (left - 0.1) / total)
		local wave = math.max(0.98 - 1.1 * front, 0.02) -- where it has come to: 0 is the reach, 1 is him
		local function burn(s: Beam, o: number, least: number)
			o *= shown
			s.Transparency = if everywhere then NumberSequence.new(1 - o * (least + (1 - least) * front)) else seq({ { 0, 1 - o * least }, { math.max(wave - 0.22, 0.001), 1 - o * least }, { wave, 1 - o }, { 1, 1 - o } }) -- a leap comes down everywhere at once
		end
		local turn = 0.5 + 0.5 * math.sin(now * 6)
		burn(web, 0.68 + 0.22 * turn + 0.1 * late, 0.9)
		burn(other, 0.5 - 0.18 * turn + 0.4 * late, 0.8)
		lamp.Brightness = shown * (0.5 + 1.1 * late)
		for _, s in { web, other } do s.Color = ColorSequence.new(white:Lerp(VOW_LATE, late)) end
	end
	link = RunService.Heartbeat:Connect(update)
	update()
end

-- Torn water stands up out of the lake and falls back into it: each jet's place, how wide and tall it is, and when it begins.
type Jet = { At: Vector3, Wide: number, Tall: number, From: number }
local SPLITS, RISEN = { 0, 0.06, 0.15, 0.28 }, 0.46 -- seconds into its fall at which each picture begins; and when it lies flat again
local function water(at: Vector3, jets: { Jet }, track: (Part) -> ())
	for _, id in SPLIT do if not Fx.arrived(id) then return end end
	local root = carrier(CFrame.new(at))
	root.Name, root.Parent = "GroundSplit", Workspace.CurrentCamera
	track(root)
	local floor, pieces, ends = drop(root, at), {}, 0
	for _, jet in jets do
		local foot, top = Instance.new("Attachment"), Instance.new("Attachment")
		local low = Vector3.new(jet.At.X - at.X, floor - 0.3, jet.At.Z - at.Z)
		foot.Position, top.Position = low, low + Vector3.yAxis * jet.Tall
		foot.Parent, top.Parent = root, root
		local beam = strip(root, "Split", top, foot, SPLIT[1], Color3.fromRGB(214, 236, 230), 0, jet.Wide, jet.Wide, 0)
		beam.FaceCamera, beam.Segments, beam.LightInfluence = true, 1, 0.25
		table.insert(pieces, { Beam = beam, From = jet.From, Shown = 0 })
		ends = math.max(ends, jet.From + RISEN)
	end
	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function()
		local now = Workspace:GetServerTimeNow()
		if now > ends or not root.Parent then
			link:Disconnect()
			root:Destroy()
			return
		end
		for _, p in pieces do
			local age, stage = now - p.From, 0
			for n, from in SPLITS do if age >= from then stage = n end end
			if stage > 0 and stage ~= p.Shown then p.Shown, p.Beam.Texture = stage, SPLIT[stage] end
			if stage > 0 then p.Beam.Transparency = NumberSequence.new(0.06 + 0.94 * smooth((age - 0.2) / (RISEN - 0.2))) end
		end
	end)
end

-- A furrow breaks open at `bursts`, from him outwards within a tenth of a second, no two jets alike.
local function split(points: { Vector3 }, bursts: number, track: (Part) -> ())
	local random, jets, each = Random.new(math.floor(bursts * 1000) % 100000), {}, if Fx.count(2) < 2 then 1 else 2
	for i = 1, #points - 1 do
		local way = points[i + 1] - points[i]
		for n = 1, each do
			local wide = random:NextNumber(7, 10)
			table.insert(jets, { At = points[i] + way * ((n - 0.5 + random:NextNumber(-0.2, 0.2)) / each) + Vector3.yAxis:Cross(way.Unit) * random:NextNumber(-1.2, 1.2),
				Wide = wide, Tall = wide * random:NextNumber(0.6, 0.95), From = bursts + 0.1 * (i - 1 + (n - 0.5) / each) / (#points - 1) })
		end
	end
	water(points[1], jets, track)
end

-- His blade has passed over the lake: it tears the water up behind it, low, late and highest where the cut ends. `at`: his feet; `arc`: degrees, as the
-- blow strikes; `turn`: 1 if the blade ran to the right of `facing`, -1 to the left. Knee to hip high, so whoever stands in it still sees him.
function Ground.thrown(at: Vector3, facing: Vector3, arc: number, radius: number, begins: number, turn: number, track: (Part) -> ())
	local random, jets = Random.new(math.floor(begins * 1000) % 100000), {}
	local count = math.max(2, Fx.count(if arc > 90 then 5 else 3))
	for n = 1, count do
		local k = math.clamp((n - 0.5 + random:NextNumber(-0.4, 0.4)) / count, 0, 1)
		local wide = random:NextNumber(3, 4.4) * (0.7 + 0.6 * k)
		table.insert(jets, { At = at + Fx.turn(facing, -turn * (k - 0.5) * math.min(arc, 300) * 0.8) * radius * random:NextNumber(0.5, 0.85),
			Wide = wide, Tall = wide * random:NextNumber(0.45, 0.8), From = begins + 0.1 * k })
	end
	water(at, jets, track)
end

-- The split lake (a Pattern of lanes, BossHazards.partsCue): lanes that go on out of one another are one crooked furrow, and light runs along it until it bursts.
-- The strip bends as near to all of them as one can: the outside of a corner still lies in the light. False until its pictures are there.
local function furrows(parts: { any }, y: number, track: (Part) -> ()): boolean
	local sheets, all = vowSheets("FURROW"), {}
	if not sheets then return false end
	for _, part in parts do
		local from, way, long = Vector3.new(tonumber(part.x) or 0, y, tonumber(part.z) or 0), Vector3.new(tonumber(part.dx) or 0, 0, tonumber(part.dz) or 0), tonumber(part.length) or 0
		if not part.lane or long < 1 or way.Magnitude < 0.5 then return false end
		local last = all[#all]
		if last and (last.Points[#last.Points] - from).Magnitude < 1 then table.insert(last.Points, from + way.Unit * long)
		else table.insert(all, { Points = { from, from + way.Unit * long }, Bursts = tonumber(part.t) or 0 }) end
	end
	for n, f in all do
		local at = f.Points
		split(table.clone(at), f.Bursts, track)
		at[1] += (at[1] - at[2]).Unit * PAST
		at[#at] += (at[#at] - at[#at - 1]).Unit * PAST
		local stands = CFrame.lookAt(at[1], at[#at])
		local long = (at[#at] - at[1]).Magnitude
		local pulls, off, much, i = { 0, 0, 0, 0 }, {}, {}, 1 -- how far to the right the strip begins, is pulled a third and two thirds along, and ends
		for n = 0, 24 do
			local t = (PAST + (long - 2 * PAST) * n / 24) / long -- only where the lanes are
			while i < #at - 1 and -stands:PointToObjectSpace(at[i + 1]).Z < t * long do i += 1 end
			local p, q = stands:PointToObjectSpace(at[i]), stands:PointToObjectSpace(at[i + 1])
			table.insert(off, p.X + (q.X - p.X) * (t * long + p.Z) / math.max(p.Z - q.Z, 0.01))
			table.insert(much, { (1 - t) ^ 3, 3 * (1 - t) ^ 2 * t, 3 * (1 - t) * t ^ 2, t ^ 3 })
		end
		for _ = 1, 80 do -- one pull after the other takes what is still off, until the curve lies as near to the lanes as it can: under a stud
			for _, j in { 2, 3, 1, 4 } do
				local sum, all = 0, 0
				for n, m in much do sum, all = sum + m[j] * off[n], all + m[j] * m[j] end
				pulls[j] += sum / all
				for n, m in much do off[n] -= m[j] * sum / all end
			end
		end
		vow(f, stands, long, 0, sheets, VOWS, f.Bursts, track, { Long = long, Near = pulls[1], First = pulls[2], Second = pulls[3], Far = pulls[4], Flip = n % 2 == 0 })
	end
	return #all > 0
end

-- Lays one warning down until `impact`.
-- `flow`: "along" tears down a charge's `reach`; "out" splits the ground from the middle; "all" breaks the whole ground
-- within `reach` at once and holds it (a hazard already burning, no blow to come); nil works in from the edge.
-- Nothing here is a clean shape (creator's rule): the edge is a brush stroke, heavy on one side and dry on the other,
-- and every tear, patch and fork has its own size, place and time. All of it lies on or inside the true edge.
local function lay(at: CFrame, pieces: { Piece }, look: Look, impact: number, finale: boolean, flow: string?, reach: number, track: (Part) -> (), shadow: boolean?, heaves: boolean?, free: number?): Part
	local start = Workspace:GetServerTimeNow()
	local total = math.max(impact - start, 0.1)
	local gone = look.Clears or FADE -- seconds after `impact` until the dark of it has cleared
	local root = carrier(at)
	root.Parent = Workspace.CurrentCamera -- before any patch is emitted: an emitter outside the world drops what it is told to emit
	track(root)
	local random = Random.new(math.floor(start * 1000) % 100000)
	local perimeter = 0
	for _, p in pieces do perimeter += (p.B.P - p.A.P).Magnitude end
	local span = if flow == "along" then LANE else math.max(4, perimeter / 6)
	local depth = math.clamp(span * 0.4, 1.8, 7) -- how far the stain's sheet reaches in from the edge
	-- The floor under a place on the outline, so a warning that stays put lies on uneven ground.
	local heights: { [number]: number } = {} -- one ray to a 3-stud square of floor
	local function floor(p: Vector3): Vector3
		local cell = math.floor(p.X / 3) * 4096 + math.floor(p.Z / 3)
		local y = heights[cell]
		if not y then
			y = drop(root, at * p)
			heights[cell] = y
		end
		return Vector3.new(p.X, y, p.Z)
	end
	local function spot(p: Vector3, up: number): Attachment
		local h = Instance.new("Attachment")
		h.Position, h.Parent = floor(p) + Vector3.yAxis * up, root
		return h
	end
	-- How hard the brush pressed at `u` (0..1 round the outline): one heavy side, one dry side, broken in between.
	local turn, second, third = random:NextNumber(), random:NextNumber(), random:NextNumber()
	local function press(u: number): number
		local k = 0.42 + 0.34 * math.sin(2 * math.pi * (u + turn)) + 0.24 * math.sin(2 * math.pi * (3 * u + second)) + 0.18 * math.sin(2 * math.pi * (8 * u + third))
		return math.clamp(k, 0, 1)
	end
	local function wander(u: number): number -- how far the stroke strays in from the true edge
		return math.clamp(span * 0.07, 0.35, 1.8) * (1 + math.sin(2 * math.pi * (5 * u + third)) * 0.6 + math.sin(2 * math.pi * (11 * u + turn)) * 0.4)
	end
	local function joint(j: Joint, inset: number, up: number): Attachment
		local h = spot(j.P - j.N * inset, up)
		h.CFrame = CFrame.fromMatrix(h.Position, j.T, -j.N) -- -N: the torn sheet's bright side faces out
		return h
	end

	local strokes: { { Beam: Beam, A: number, B: number, Body: boolean, Lip: boolean? } } = {}
	-- A lane, a cut, a sweep, a grab: the struck ground glows in the boss's own colour, as easy to see as the neon it replaces and nowhere
	-- straight, and hot patches run down a lane, or in from the edge, until the blow. A wave's ground goes dark under what shines.
	local heat = if flow == "along" or flow == nil then look.Heat else nil
	local glows = heat ~= nil
	local hot = (heat or look.Edge):Lerp(if look.Bolts then rgb(255, 255, 255) else rgb(255, 214, 160), if glows then 0.45 else 0.35)
	local band = if heat then look.Body:Lerp(heat, 0.8) else look.Body -- a dark one inside the edge would make the place look smaller than it is
	local blot = if glows and look.Blot == TEX.Smoke then hot else look.Tone
	local line = math.clamp(span * 0.15, 1.4, 5.5)
	local run = 0
	local places: { { P: Vector3, N: Vector3, T: Vector3, U: number, Round: number? } } = {}
	for _, p in pieces do
		local u0 = run / perimeter
		run += (p.B.P - p.A.P).Magnitude
		local u1 = run / perimeter
		local soft = if p.Round then 1 elseif flow == "along" then 0.85 else 0.65 -- the straight sides of a cut stay the faintest; a lane's are what one steps out of
		local a, b = press(u0) * soft, press(u1) * soft
		local i0, i1 = wander(u0), wander(u1)
		local tight = if p.Round then math.max(0, (p.Round - i0) / p.Round) else 1
		local w0, w1 = line * (0.12 + 1.9 * a ^ 1.4), line * (0.12 + 1.9 * b ^ 1.4) -- the heavy side bears down, the dry side only marks the reach
		if look.Bolts then w0, w1 = w0 * 1.6, w1 * 1.6 end
		table.insert(strokes, { Beam = strip(root, "Edge", joint(p.A, i0 + w0 * 0.3, 0.02), joint(p.B, i1 + w1 * 0.3, 0.02), if look.Bolts then TEX.Bolt[random:NextInteger(1, 3)] else TEX.Streak, look.Edge, 0.5, w0, w1, p.Pull * tight), A = a, B = b, Body = false })
		if flow ~= "all" then -- the lip where the ground gives: hot, uneven, close on the true edge, and nowhere quite gone
			local n0, n1 = 0.25 + i0 * 0.4, 0.25 + i1 * 0.4
			table.insert(strokes, { Beam = strip(root, "Lip", joint(p.A, n0, 0.06), joint(p.B, n1, 0.06), TEX.Streak, hot, 1, 0.35 + 1.3 * a, 0.35 + 1.3 * b, p.Pull * (if p.Round then math.max(0, (p.Round - n0) / p.Round) else 1)), A = a, B = b, Body = false, Lip = true })
		end
		local d0, d1 = depth * (0.35 + 1.1 * a), depth * (0.35 + 1.1 * b)
		table.insert(strokes, { Beam = strip(root, "Sheet", joint(p.A, i0 + d0 * 0.38, -0.03), joint(p.B, i1 + d1 * 0.38, -0.03), TEX.Streak, band, 0, d0, d1, p.Pull * tight), A = a, B = b, Body = true })
		table.insert(places, { P = p.A.P, N = p.A.N, T = p.A.T, U = u0, Round = p.Round })
	end
	-- A place just inside the edge, oftener on the heavy side.
	local function pick(): any
		local best = places[random:NextInteger(1, #places)]
		local other = places[random:NextInteger(1, #places)]
		return if press(other.U) > press(best.U) then other else best
	end
	-- What stands up out of the edge: Anselm's six embers. Round every edge they ran together into one glaring cloud (film 320, 24 Dec).
	local rags: { { Flame: ParticleEmitter, Hard: number } } = {}
	for i = 0, if look.Six and flow ~= "all" then 11 else -1 do
		local along = ((i % 6 + 0.5) * 0.618034 + turn) % 1 * #pieces
		local p, hard = pieces[math.floor(along) + 1], 1
		local host = spot(p.A.P:Lerp(p.B.P, along % 1) + p.A.T * random:NextNumber(-0.4, 0.4) - p.A.N * random:NextNumber(0.7, 1.3), 0.1)
		table.insert(rags, { Hard = hard, Flame = Fx.burst(host, 0, { Texture = if look.Lit or look.Glow then TEX.Fire else TEX.Burst, Color = ColorSequence.new(hot, look.Edge:Lerp(look.Body, 0.35)), LightEmission = 0.85, ZOffset = NEARER,
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(16, 16), Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = NumberRange.new(-24, 24), Squash = NumberSequence.new(0.5),
			Size = seq({ { 0, 0.4 }, { 0.3, 0.8 + 1.5 * hard }, { 1, 0.3 } }), Transparency = seq({ { 0, 1 }, { 0.2, 1 - Comfort.flash(0.7) }, { 0.6, 1 - Comfort.flash(0.4) }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.35, 0.8), Speed = NumberRange.new(2 + 2 * hard, 4 + 6 * hard), Drag = 1.6 }) })
	end

	local camera = Workspace.CurrentCamera
	local middle = if flow == "all" and camera then at:PointToObjectSpace(camera.CFrame.Position + camera.CFrame.LookVector * 20) else Vector3.zero
	middle = Vector3.new(middle.X, 0, middle.Z)
	-- Tears: long tapering rips dragged in from the edge, all leaning the way the blow turns. Stone and ice split instead:
	-- jagged fissures that run between the cracks, the light showing inside the longer ones.
	local tears: { { Beam: Beam, End: Attachment, Turn: CFrame, From: Vector3, To: Vector3, Due: number, Light: number, Loose: boolean } } = {}
	local lean = if random:NextNumber() < 0.5 then -1 else 1
	for i = 1, Fx.count(if look.Glow then 20 elseif flow == "along" then 9 else 13) do
		local e = pick()
		local within = if e.Round then e.Round else LANE * 2
		local from, way, far = e.P - e.N * wander(e.U), (e.T * lean * random:NextNumber(0.5, 1.5) - e.N).Unit, within * random:NextNumber(0.18, 0.62)
		if flow == "along" then way = (Vector3.new(0, 0, -1.6) - e.N * random:NextNumber(0.2, 0.7)).Unit end
		if flow == "out" or flow == "all" then
			local open = math.min(reach, if flow == "all" then AROUND else OUTWARD)
			local turned = CFrame.Angles(0, i * 2.399963 + random:NextNumber(-0.5, 0.5), 0).LookVector
			from = (if flow == "all" then middle else Vector3.zero) + turned * open * random:NextNumber(0, 0.55)
			way, far = (turned + Vector3.new(-turned.Z, 0, turned.X) * random:NextNumber(-0.7, 0.7)).Unit, math.min(open * random:NextNumber(0.2, 0.42), if look.Glow then math.huge else random:NextNumber(7, 15))
			if (from + way * far).Magnitude > reach then continue end
			if free then -- something of its own lies in the middle: no crack runs over it
				local along = math.clamp(-from:Dot(way), 0, far)
				if (from + way * along).Magnitude < free then continue end
			end
		end
		local a, b = spot(from, 0.03 + i * 0.002), spot(from + way * far, 0.03 + i * 0.002)
		local across = Vector3.new(-way.Z, 0, way.X)
		a.CFrame, b.CFrame = CFrame.fromMatrix(a.Position, way, across), CFrame.fromMatrix(b.Position, (way + across * random:NextNumber(-0.5, 0.5)).Unit, across)
		local loose = not look.Glow and (flow == "out" or flow == "all") -- it starts in open floor, so it fades in and hooks round: a straight one reads as a bar
		if loose then
			local hook = lean * random:NextNumber(0.5, 1.1)
			a.CFrame, b.CFrame = CFrame.fromMatrix(a.Position, (way + across * hook).Unit, across), CFrame.fromMatrix(b.Position, (way - across * hook).Unit, across)
		end
		local due = if flow == "along" then math.clamp((LANE - from.Z) / (reach + 2 * LANE), 0, 0.85) elseif flow == "all" then 0 elseif flow == "out" then math.clamp(from.Magnitude / OUTWARD, 0, 0.7) else random:NextNumber(0, 0.55)
		local function tear(texture: string, color: Color3, light: number, wide: number, strength: number)
			table.insert(tears, { Beam = strip(root, "Tear", a, b, texture, color, light, wide, wide * 0.12, far * 0.33), End = b, Turn = b.CFrame.Rotation, From = a.Position, To = b.Position, Due = due, Light = strength, Loose = loose })
		end
		if look.Glow then
			local wide, crack = random:NextNumber(1.6, 4.6), TEX.Bolt[random:NextInteger(1, 3)]
			tear(crack, look.Tone, 0, wide * 1.5, 1)
			if i % 3 ~= 0 then tear(crack, look.Glow, 0.8, wide * 0.8, 0.75) end
		else
			local wide = random:NextNumber(0.5, 1.6) * math.clamp(span * 0.12, 0.8, 2)
			if loose then wide = math.min(wide, far * 0.09) end
			tear(TEX.Streak, if i % 3 == 0 then look.Edge else look.Body:Lerp(look.Edge, 0.25), if i % 3 == 0 then 0.4 else 0, wide * 2, 1)
		end
	end

	-- Forks of lightning, thrown afresh on every beat: down the middle of a lane and out to its true sides, or in from an edge.
	local forks: { { Beam: Beam, A: Attachment, B: Attachment, Beat: number, Phase: number } } = {}
	if look.Bolts then
		for i = 1, Fx.count(if flow == "along" then 11 else math.floor(9 * math.clamp(span / 14, 1, 2))) do
			local a, b = spot(Vector3.zero, 0.05), spot(Vector3.zero, 0.05)
			table.insert(forks, { Beam = strip(root, "Fork", a, b, TEX.Bolt[i % 3 + 1], if i % 2 == 0 then look.Edge else look.Edge:Lerp(Color3.new(1, 1, 1), 0.6), 1, 1, 1, 0), A = a, B = b, Beat = -1, Phase = i * 0.381966 })
		end
	end
	local function throw(f: any, i: number, grow: number)
		local from: Vector3, to: Vector3
		if flow == "along" then
			local front = math.max(0.12, grow) * (reach + LANE)
			local z = -front * random:NextNumber(0, 0.85)
			from = Vector3.new(random:NextNumber(-1.8, 1.8), 0, z)
			if i % 3 == 0 then to = Vector3.new((if random:NextNumber() < 0.5 then -1 else 1) * LANE * random:NextNumber(0.7, 0.98), 0, z - random:NextNumber(1, 5))
			else to = Vector3.new(random:NextNumber(-2.6, 2.6), 0, math.max(-(reach + LANE * 0.8), z - random:NextNumber(5, 10))) end
			to = Vector3.new(to.X, 0, math.max(to.Z, -(reach + LANE * 0.4)))
		else
			local e = pick()
			from = e.P - e.N * 0.3
			to = from + (e.T * random:NextNumber(-1.4, 1.4) - e.N).Unit * random:NextNumber(3, 9) * math.clamp(span / 12, 1, 2.6)
		end
		local way = Fx.flatUnit(to - from, Vector3.zAxis)
		local side, up = Vector3.new(-way.Z, 0, way.X), Vector3.yAxis * f.A.Position.Y
		from, to = Vector3.new(from.X, 0, from.Z) + up, Vector3.new(to.X, 0, to.Z) + up
		f.A.CFrame, f.B.CFrame = CFrame.fromMatrix(from, way, side), CFrame.fromMatrix(to, way, side)
		local wide = random:NextNumber(1.4, 3.6) * (if flow == "along" then 1 else math.clamp(span / 14, 1, 2))
		f.Beam.Width0, f.Beam.Width1 = wide, wide * 0.45
		f.Beam.CurveSize0, f.Beam.CurveSize1 = random:NextNumber(-2, 2), random:NextNumber(-2, 2)
	end

	-- Patches of damage: ragged along the edge first, then further in.
	local spots: { Spot } = {}
	local base = (if flow == "all" then 6.5 else math.clamp(span * 0.3, 2.2, if flow == "out" then 4.4 else 5.5)) * look.Size
	local count = if look.Glow then math.clamp(math.floor(perimeter / 3), 12, 34) else math.clamp(math.floor(perimeter / 2.2), 14, 56)
	count = Fx.count(count)
	for i = 1, count do
		local e = pick()
		local rim = i % 5 < (if flow == "out" then 1 else 3)
		local size = math.min(13, base * (if look.Glow then (if i % 7 == 2 then random:NextNumber(1.7, 2.3) else random:NextNumber(0.4, 1.1)) else random:NextNumber(0.5, 1.2) * (if rim then 0.8 else 1.3)))
		local p, due = e.P, 0
		if flow == "all" then -- strewn round the watcher, wherever the hazard reaches
			local a = i * 2.399963 + random:NextNumber(-0.4, 0.4)
			p = middle + Vector3.new(math.sin(a), 0, math.cos(a)) * math.min(reach, AROUND) * math.sqrt((i - random:NextNumber()) / count)
			if p.Magnitude > reach - size * look.Fill or (free and p.Magnitude < free + size * look.Fill) then continue end
		elseif flow == "out" and not rim then
			local far = random:NextNumber() ^ (if size > base * 1.5 then 2 else 0.8) * math.min(OUTWARD, (e.Round or span) * 0.8)
			p, due = e.N * far, far / OUTWARD * 0.7
		else
			local far = if rim then 0 else random:NextNumber()
			p -= e.N * math.min(wander(e.U) + size * look.Fill + far * depth * 1.6, if e.Round then e.Round * 0.8 else span)
			due = if flow == "along" then math.clamp((LANE - p.Z) / (reach + 2 * LANE), 0, 1) * 0.8 elseif rim then random:NextNumber(0, 0.3) else 0.25 + far * 0.5
		end
		table.insert(spots, { Host = spot(p, 0.02 + i * 0.0015), Due = due, Size = size })
	end
	table.sort(spots, function(a, b) return a.Due < b.Due end)
	-- Under all of it the whole struck ground is stained from the first moment, thick here and thin there, so the danger
	-- reads as a place and not as a line round one. On ground too wide to stain, only as far as AROUND from the watcher.
	local far = if flow == "along" then reach + 2 * LANE else reach
	local core = if flow == "along" then Vector3.new(0, 0, -reach / 2) else Vector3.zero
	local wide = far > AROUND and flow ~= "along" and camera ~= nil
	local function watched(): Vector3
		local seen = at:PointToObjectSpace((camera :: Camera).CFrame.Position + (camera :: Camera).CFrame.LookVector * 20)
		return Vector3.new(seen.X, 0, seen.Z)
	end
	if wide then core, far = watched(), AROUND end
	local function within(p: Vector3): boolean
		local crossings = 0
		for _, e in pieces do
			local a, b = e.A.P, e.B.P
			if (a.Z > p.Z) ~= (b.Z > p.Z) and p.X < a.X + (p.Z - a.Z) / (b.Z - a.Z) * (b.X - a.X) then crossings += 1 end
		end
		return crossings % 2 == 1
	end
	local wideX = if flow == "along" then LANE * 2 else far * 2
	local gap = math.max(if glows then 2.1 else 2.6, math.sqrt(wideX * (if flow == "along" then far else far * 2) / (if glows then 110 else Fx.count(64))))
	local stain, grime = heat or look.Body:Lerp(look.Edge, if look == LOOKS.Thunder then 0.04 else 0.12), gap * STAINED
	local done: { [number]: boolean } = {}
	local function stainRound(middle: Vector3, left: number)
		local reachX, reachZ = wideX / 2, if flow == "along" then far / 2 else far
		for i = math.floor((middle.X - reachX) / gap), math.floor((middle.X + reachX) / gap) do
			for j = math.floor((middle.Z - reachZ) / gap), math.floor((middle.Z + reachZ) / gap) do
				if done[i * 4096 + j] then continue end
				done[i * 4096 + j] = true
				local stray = if glows then 0.22 else 0.4 -- a patch that strays out of a lane is dropped, and leaves a hole at its side
				local p = Vector3.new((i + 0.5 + random:NextNumber(-stray, stray)) * gap, 0, (j + 0.5 + random:NextNumber(-stray, stray)) * gap)
				local size = grime * random:NextNumber(0.75, 1.25)
				local r0 = size * (if glows then 0.24 else 0.36) -- a lane's glow must reach its true sides
				if not (within(p + Vector3.new(r0, 0, 0)) and within(p - Vector3.new(r0, 0, 0)) and within(p + Vector3.new(0, 0, r0)) and within(p - Vector3.new(0, 0, r0))) then continue end
				local thick, lasts = if glows then random:NextNumber(0.5, 0.85) else random:NextNumber(0.45, 0.8), left + gone
				local full = math.min(0.4, (if flow == "along" and Comfort.flash(1) >= 1 then 0.2 else Comfort.MinRamp) / lasts)
				Fx.mark(spot(p, random:NextNumber(-0.08, -0.02)), TEX.Smoke, stain, seq({ { 0, size * 0.85 }, { 1, size } }), lasts,
					seq({ { 0, 1 }, { full, 1 - thick * 0.7 }, { math.max(full + 0.01, 1 - gone / lasts), 1 - thick }, { 1, 1 } }), if glows then 0.3 else 0.12).LockedToPart = true
			end
		end
	end
	stainRound(core, total)
	if shadow then -- he is overhead: his shadow closes on the mark, no rounder than he is
		for i = 1, 3 do
			local h = spot(Vector3.new(random:NextNumber(-3, 3), 0, random:NextNumber(-3, 3)), 0.12 + i * 0.01)
			Fx.mark(h, TEX.Smoke, Color3.new(), seq({ { 0, 40 - i * 7 }, { 1, 19 - i * 3 } }), total, seq({ { 0, 1 }, { 0.3, 0.8 }, { 1, 0.35 } }))
		end
	end
	local waiting: { Beam } = {} -- strips whose picture has not come yet: until then each would be a hard board
	for _, list in { strokes, tears, forks } :: { any } do
		for _, s in list do
			if not Fx.arrived(s.Beam.Texture) then s.Beam.Enabled = false; table.insert(waiting, s.Beam) end
		end
	end
	local nextSpot = 1
	local seen = -1
	local link: RBXScriptConnection
	local function update()
		for i = #waiting, 1, -1 do
			if Fx.arrived(waiting[i].Texture) then waiting[i].Enabled = true; table.remove(waiting, i) end
		end
		local now = Workspace:GetServerTimeNow()
		local left = impact - now
		if left <= -gone or not root.Parent then
			link:Disconnect()
			root:Destroy()
			return
		end
		if heaves and left <= 0 then -- broken off before the blow, the root is gone and nothing is thrown up
			heaves = false
			upheave(at, reach, look, track)
		end
		if wide and left > 0.5 then -- a watcher who runs keeps stained ground round him
			local now = watched()
			if (now - core).Magnitude > gap * 2 then core = now; stainRound(core, left) end
		end
		local grow = if flow == "all" then 1 else math.clamp(1 - left / total, 0, 1)
		local risen = smooth((now - start) / math.min(RAMP, total / 2))
		local shown, dark = risen * (if left < 0 then smooth(1 + left / FADE) else 1), risen * (if left < 0 then smooth(1 + left / gone) else 1)
		local late = if flow == "all" then 0 else smooth(1 - left / LATE)
		-- a lane's dark and its lip stand sooner: the shortest warning is 0.7 seconds, and its first tenths count
		local soon = if flow ~= "along" or left < 0 then shown else smooth((now - start) / math.min(0.2, total / 4))
		local mark = math.floor((shown + grow) * 20 + late * 10) + 100 * math.floor(dark * 20)
		if mark ~= seen then
			seen = mark
			local white = if finale and left < FINALE then ColorSequence.new(look.Edge:Lerp(Color3.new(1, 1, 1), smooth(1 - left / FINALE))) else nil
			for _, s in strokes do
				local o = if s.Body then (if left < 0 then dark else soon) * (0.4 + 0.5 * grow) elseif s.Lip then soon * (0.65 + 0.35 * late) -- steady, no flash: whole with reduced flashes too
					else Comfort.flash(shown * (0.4 + 0.6 * late))
				-- the dry side is never quite gone, so the reach can still be read there as the blow lands
				local least = if s.Body then 0.3 elseif s.Lip then 0.4 else (if look.Bolts then 0.3 else 0.12) + 0.2 * late
				s.Beam.Transparency = seq({ { 0, 1 - o * math.max(least, s.A) }, { 1, 1 - o * math.max(least, s.B) } })
				if white and not s.Body then s.Beam.Color = white end
			end
			for _, r in rags do r.Flame.Rate = (1.5 + 6 * r.Hard) * shown * (0.6 + 0.4 * grow + 0.6 * late) end
			for _, s in tears do
				local k = smooth((grow - s.Due) / 0.4)
				s.End.CFrame = s.Turn + s.From:Lerp(s.To, math.max(k, 0.02))
				local o = (if s.Light < 1 then shown else dark) * math.min(1, k * 2) * (0.65 + 0.3 * late) * s.Light
				if s.Light < 1 then o = Comfort.flash(o) end
				s.Beam.Transparency = if s.Loose then seq({ { 0, 1 }, { 0.4, 1 - o }, { 0.7, 1 - o * 0.7 }, { 1, 1 } }) else seq({ { 0, 1 - o }, { 0.7, 1 - o * 0.7 }, { 1, 1 } })
			end
		end
		for i, f in forks do
			local clock = now / (Comfort.MinRecut * 2) + f.Phase
			local beat = math.floor(clock)
			if beat ~= f.Beat then f.Beat = beat; throw(f, i, grow) end
			local alive = (beat * 0.618034 + f.Phase) % 1 < 0.45 + 0.55 * grow
			local o = if alive then Comfort.flash(shown * math.sin(math.pi * (clock - beat)) * (0.65 + 0.35 * late)) else 0
			f.Beam.Transparency = seq({ { 0, 1 - o }, { 0.75, 1 - o * 0.8 }, { 1, 1 } })
		end
		while spots[nextSpot] and (spots[nextSpot].Due <= grow or left < 0) do
			local s = spots[nextSpot]
			nextSpot += 1
			if left < 0.05 then continue end
			local life, lights = left + gone, left + FADE
			local rise = math.min(0.3, Comfort.MinRamp / lights)
			local over = if glows then 0.5 else 0 -- over the glow, never veiled by it
			local patch = Fx.mark(s.Host, look.Blot, blot, seq({ { 0, s.Size * 0.55 }, { rise, s.Size * 0.9 }, { 1, s.Size } }), life,
				seq({ { 0, 1 }, { rise, 0.25 }, { math.max(rise + 0.01, 1 - gone / life), 0.1 }, { 1, 1 } }))
			patch.LockedToPart, patch.ZOffset = true, over
			if look.Glow then
				local lit = Fx.mark(s.Host, TEX.Crack, look.Glow, seq({ { 0, s.Size * 0.5 }, { rise, s.Size * 0.88 }, { 1, s.Size * 0.97 } }), lights,
					seq({ { 0, 1 }, { rise, if flow == "all" then 0.6 else 0.75 }, { math.max(rise + 0.01, 1 - FADE / lights), 1 - Comfort.flash(if flow == "all" then 0.45 else 0.8) }, { 1, 1 } }), 1)
				lit.LockedToPart, lit.ZOffset = true, over
			end
			if nextSpot % 3 == 0 then -- what the ground gives up: a low wisp, and hot flecks as the blow nears
				Fx.burst(s.Host, 1, { Texture = TEX.Smoke, Color = ColorSequence.new(look.Body:Lerp(look.Tone, 0.4)), LightEmission = 0.05, LightInfluence = 0.6, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(35, 35),
					Size = seq({ { 0, 1 }, { 1, 4 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.7 }, { 1, 1 } }), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(2, 5), Drag = 2, RotSpeed = NumberRange.new(-50, 50) })
				if grow > 0.45 then
					Fx.burst(s.Host, 2, { Texture = TEX.Spark, Color = ColorSequence.new(look.Glow or look.Edge), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(40, 40), Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = NumberRange.new(0),
						Size = seq({ { 0, 0.55 }, { 1, 0.1 } }), Transparency = Fx.HOT, Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(5, 13), Drag = 1.5, Acceleration = Vector3.new(0, -9, 0) })
				end
			end
		end
	end
	link = RunService.Heartbeat:Connect(update)
	update()
	return root
end

-- How the ground looks under this boss's blow.
local function lookOf(d: any, entity: any): Look
	local model = if entity then entity.Model else nil
	local who = if model then model:GetAttribute("AsuraEncounter") else nil
	local second = model ~= nil and (tonumber(model:GetAttribute("AsuraBossPhase")) or 1) >= 2
	local element = d.element or (if d.move == "ThunderQuickstep" then "Lightning" else nil) -- the catalogue names none for it; a lane of STAIN would be a pool of red
	return if who == "VenerableBaize" then (if second then ICE else LOOKS.Frost) elseif who == "SovereignWu" then LOOKS.Eclipse else LOOKS[tostring(element)] or (if who == "GrandmasterShen" then VOWS else STAIN)
end

-- A blow that hunts one player and then stops (Drust's pounce, BossAttackService): until `lock` it goes with him, a faint shadow under his feet
-- and a few torn threads drawn round them, never still. The moment they are gone Ground.warn lays the real mark, bright and standing.
local LETS_GO = 0.25 -- seconds: the threads fading as the mark takes over
function Ground.hunt(prey: BasePart, radius: number, lock: number, d: any, entity: any, track: (Part) -> ())
	local start = Workspace:GetServerTimeNow()
	local life = lock - start + LETS_GO
	if life < 0.4 then return end
	local look, random = lookOf(d, entity), Random.new(math.floor(start * 1000) % 100000)
	local root = carrier(CFrame.new(prey.Position))
	root.Name, root.Parent = "GroundHunt", Workspace.CurrentCamera
	track(root)
	local host = Instance.new("Attachment")
	host.Parent = root
	local rise = math.min(0.4, 0.35 / life)
	for i = 1, 2 do
		local size = radius * (1.1 + 0.4 * i)
		Fx.mark(host, TEX.Smoke, look.Tone, seq({ { 0, size }, { 1, size } }), life, seq({ { 0, 1 }, { rise, 0.55 }, { math.max(rise + 0.01, 1 - LETS_GO / life), 0.55 }, { 1, 1 } })).LockedToPart = true
	end
	local threads = {}
	for i = 1, 5 do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = root, root
		local far, sweep = radius * random:NextNumber(0.5, 0.94), random:NextNumber(0.5, 1.2)
		table.insert(threads, { A = a, B = b, Far = far, Sweep = sweep, At = random:NextNumber(0, 2 * math.pi), Turn = random:NextNumber(0.8, 1.7) * (if i == 3 then -1 else 1),
			Beam = strip(root, "Thread", a, b, TEX.Streak, if i % 2 == 0 then look.Edge else look.Edge:Lerp(look.Body, 0.4), 0.6, random:NextNumber(0.5, 1), random:NextNumber(0.2, 0.5), far * 4 / 3 * math.tan(sweep / 4)) })
	end
	local link: RBXScriptConnection
	local function update()
		local now = Workspace:GetServerTimeNow()
		if now >= lock + LETS_GO or not root.Parent or not prey.Parent then
			link:Disconnect()
			root:Destroy()
			return
		end
		if now < lock then
			local hit = Surfaces.ground(root, prey.Position)
			root.CFrame = CFrame.new(prey.Position.X, (if hit then hit.Position.Y else prey.Position.Y - 3) + LIFT, prey.Position.Z)
		end
		local o = 0.55 * smooth((now - start) / 0.35) * (if now > lock then smooth(1 - (now - lock) / LETS_GO) else 1)
		for _, t in threads do
			local a = t.At + t.Turn * (now - start)
			local from, to = round(Vector3.zero, t.Far, a), round(Vector3.zero, t.Far * 0.9, a + t.Sweep) -- each winds in a little: no ring
			t.A.CFrame, t.B.CFrame = CFrame.fromMatrix(from.P, from.T, -from.N), CFrame.fromMatrix(to.P, to.T, -to.N)
			local seen = if Fx.arrived(TEX.Streak) then o else 0
			t.Beam.Transparency = seq({ { 0, 1 }, { 0.3, 1 - seen }, { 0.7, 1 - seen }, { 1, 1 } })
		end
	end
	link = RunService.Heartbeat:Connect(update)
	update()
end

-- Draws the warning a Telegraph asks for. False if its shape is not one of these: the caller then draws its own.
function Ground.warn(cue: any, origin: Vector3, entity: any, track: (Part) -> ()): boolean
	local d = cue.Data
	local impact, radius = tonumber(d.impact), tonumber(d.radius)
	if d.kind == "Pattern" and type(d.parts) == "table" and lookOf(d, entity) == VOWS then return furrows(d.parts, origin.Y, track) end
	if not impact or not radius or d.kind == "Pattern" or d.kind == "Breath" or d.kind == "Barrage" then return false end -- of a volley only the shots strike, never the ground
	local look = lookOf(d, entity)
	local stood = if type(d.ox) == "number" and type(d.oz) == "number" then Vector3.new(d.ox, origin.Y, d.oz) else nil
	local finale = d.finale == true
	local function round(at: Vector3): boolean -- Anselm's blows all round him: the same light, its waves leaning to the watcher
		local sheets = if look == VOWS then vowSheets(360) else nil
		if sheets then vow(entity, CFrame.lookAt(at, at + Fx.flatUnit(Workspace.CurrentCamera.CFrame.Position - at, Vector3.zAxis)), radius, 360, sheets, look, impact, track) end
		return sheets ~= nil
	end
	if stood and d.move ~= "Pounce" and (d.kind == "ShieldCharge" or d.kind == "PerilousThrust") then -- the pounce comes down on a round place
		local flat = Vector3.new(origin.X - stood.X, 0, origin.Z - stood.Z)
		local at = CFrame.lookAt(stood, stood + Fx.flatUnit(flat, Vector3.zAxis))
		if Lanes and Lanes.handles(d.move) and not finale then Lanes.draw(d.move, at, Ground.capsule(flat.Magnitude, LANE), flat.Magnitude, LANE, impact, track)
		else lay(at, Ground.capsule(flat.Magnitude, LANE), look, impact, finale, "along", flat.Magnitude, track) end
	elseif d.kind == "Shockwave" and d.move == "Shockwave" then -- a change of form or a foe's stamp: no front runs, all of it strikes at once
		if not round(stood or origin) then lay(CFrame.new(stood or origin), Ground.sector(radius, 360), look, impact, finale, nil, radius, track, nil, true) end
	elseif d.kind == "Shockwave" then -- the wave leaves from him and runs its full radius
		lay(CFrame.new(stood or origin), Ground.sector(radius, 360), look, impact, finale, "out", radius, track)
	elseif type(d.cx) == "number" and type(d.cz) == "number" then -- a sweep, a cut or a grab, measured from where he will stand; without it the blow lands at x, z
		local at, yaw = Vector3.new(tonumber(d.lx) or d.cx, origin.Y, tonumber(d.lz) or d.cz), tonumber(d.yaw) or 0
		local stands, wide = CFrame.lookAt(at, at + Vector3.new(math.sin(yaw), 0, math.cos(yaw))), tonumber(d.arc) or 360
		local sheets = if look == VOWS then vowSheets(wide) else nil
		if sheets then vow(entity, stands, radius, wide, sheets, look, impact, track, nil, if d.moves then d else nil) else lay(stands, Ground.sector(radius, wide), look, impact, finale, nil, radius, track) end
	elseif not round(origin) then
		lay(CFrame.new(origin), Ground.sector(radius, 360), look, impact, finale, if d.kind == "Leap" then "out" else nil, radius, track, d.kind == "Leap")
	end
	return true
end

-- What lies under `at`: the place, the way it leans, its colour, and whether grass grows on it. Slopes of 8 studs up or down are followed.
local function under(root: Part, at: Vector3): (Vector3, Vector3, Color3?, boolean)
	local hit = Surfaces.ground(root, at + Vector3.yAxis * 6)
	if not hit then return at, Vector3.yAxis, nil, false end
	local what, tone = hit.Instance, nil
	if what and what:IsA("Terrain") then
		if hit.Material ~= Enum.Material.Water then tone = (what :: Terrain):GetMaterialColor(hit.Material) end
	elseif what and what:IsA("BasePart") then tone = what.Color end
	return hit.Position, hit.Normal, tone, hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.LeafyGrass
end

-- A shock wave: the ground itself breaking, outward from the blow. There is no line anywhere in it, so it can never close into a ring:
-- every break stands on its own, exactly where the server's wave is at its own instant (`speed` studs a second from `start` to
-- `radius`), high here, low there, with gaps between. Stone is heaved up and sinks again, dirt is flung and rolls after it, the floor
-- splits and the boss's light shows in the splits. Most of the breaks are on the watcher's side: that is where it has to be read.
-- `fan`: only what a cut or a wing throws up: the way it goes, how wide it opens (radians) and how far out it starts.
local fallen: { [Part]: number } = setmetatable({}, { __mode = "k" }) :: any -- waves told to collapse, and in how many seconds
type Fan = { Facing: Vector3, Width: number, From: number }
local function breaking(origin: Vector3, radius: number, speed: number, start: number, look: Look, height: number, track: (Part) -> (), fan: Fan?): Part
	local random = Random.new(math.floor(start * 1000) % 100000)
	local root = carrier(CFrame.new(origin))
	local glow = look.Glow or look.Edge
	local TOP, OUT, ALONG = Enum.NormalId.Top, Enum.NormalId.Front, Enum.ParticleOrientation.VelocityParallel
	local function wide(points: { { number } }): NumberSequence -- the same line, each particle a third larger or smaller
		local keys = {}
		for _, p in points do table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2], p[2] * 0.33)) end
		return NumberSequence.new(keys)
	end
	local hosts = {}
	for n = 1, HOSTS do
		local air, floor = carrier(CFrame.new(origin)), Instance.new("Attachment") -- the dirt comes off a short run of the front, not a point
		air.Name, air.Size, air.Parent, floor.Parent = "Run", Vector3.new(6.5, 0.4, 1.6), root, root
		local wet, lit = look.Wet == true, look.Lit == true
		local bare = wet or lit or look.Loose == true -- it marks the floor and does not split it
		hosts[n] = { Air = air, Floor = floor, Tone = nil :: Color3?,
			-- the dirt that rolls along behind the front, low and heavy
			Dust = Fx.burst(air, 0, { Texture = TEX.Smoke, LightEmission = 0, LightInfluence = if wet or lit then 0.5 else 0.8, Color = ColorSequence.new(look.Body), EmissionDirection = OUT, SpreadAngle = Vector2.new(36, 20), RotSpeed = NumberRange.new(-50, 50),
				Size = wide({ { 0, 1.4 }, { 0.25, height * 0.55 }, { 1, height * 0.95 } }), Transparency = seq({ { 0, 1 }, { 0.08, if wet or lit then 0.25 else 0.3 }, { 0.45, if wet or lit then 0.25 else 0.5 }, { 1, 1 } }), Lifetime = NumberRange.new(0.4, 1.05), Speed = NumberRange.new(speed * 0.12, speed * 0.4), Drag = 1.9, Acceleration = Vector3.new(0, 0.6, 0) }),
			-- and what is flung up out of it, in ragged crowns
			Plume = Fx.burst(air, 0, { Texture = if wet or lit then TEX.Fire elseif look.Loose then TEX.Smoke else TEX.Burst, LightEmission = if lit then 0.45 elseif wet then 0.12 else 0, LightInfluence = if lit then 0.1 elseif wet then 0.4 else 0.9, Color = if lit then ColorSequence.new(look.Edge:Lerp(Color3.new(), 0.15), look.Edge:Lerp(Color3.new(), 0.7)) else ColorSequence.new(look.Body), EmissionDirection = TOP, SpreadAngle = Vector2.new(20, 24), Orientation = ALONG, Rotation = NumberRange.new(-24, 24), Squash = NumberSequence.new(if wet then 0.9 else 0.35),
				Size = wide({ { 0, height * 0.18 }, { 0.3, height * (if wet or lit then 0.42 else 0.66) }, { 1, height * (if wet or lit then 0.3 else 0.72) } }), Transparency = seq({ { 0, 0.3 }, { 0.15, 0.05 }, { 0.55, 0.35 }, { 1, 1 } }), Lifetime = NumberRange.new(0.28, 0.55), Speed = NumberRange.new(height * 1.2, height * 2.8), Acceleration = Vector3.new(0, -height * 7, 0) }),
			Crumb = Fx.burst(air, 0, { Texture = if wet then TEX.Spark else TEX.Smoke, LightEmission = 0, LightInfluence = 1, Color = ColorSequence.new(look.Tone), EmissionDirection = TOP, SpreadAngle = Vector2.new(46, 46), Orientation = if wet then ALONG else Enum.ParticleOrientation.FacingCamera,
				Size = wide({ { 0, if wet then 0.9 else 0.55 }, { 1, 0.4 } }), Transparency = seq({ { 0, 0.05 }, { 0.8, 0.15 }, { 1, 1 } }), Lifetime = NumberRange.new(0.45, 0.95), Speed = NumberRange.new(10, 30), Acceleration = Vector3.new(0, if lit then -16 else -58, 0) }), -- ash comes down slowly
			Blade = Fx.burst(air, 0, { Texture = TEX.Spark, LightEmission = 0, LightInfluence = 1, Color = ColorSequence.new(rgb(74, 88, 40), rgb(50, 58, 30)), EmissionDirection = TOP, SpreadAngle = Vector2.new(50, 50), RotSpeed = NumberRange.new(-420, 420),
				Size = wide({ { 0, 1.1 }, { 1, 0.8 } }), Transparency = seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }), Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(9, 24), Drag = 1.2, Acceleration = Vector3.new(0, -34, 0) }),
			Fleck = Fx.burst(air, 0, { Texture = TEX.Spark, Color = ColorSequence.new(glow), EmissionDirection = if look.Loose then OUT else TOP, SpreadAngle = if look.Loose then Vector2.new(9, 16) else Vector2.new(48, 48), Orientation = ALONG, Rotation = NumberRange.new(0),
				Size = if look.Loose then wide({ { 0, 0.5 }, { 0.3, 2.2 }, { 1, 0.4 } }) else seq({ { 0, 0.7 }, { 1, 0.12 } }), Transparency = if look.Loose then seq({ { 0, 1 }, { 0.2, 0.35 }, { 1, 1 } }) else Fx.HOT, Lifetime = NumberRange.new(0.3, 0.7),
				Speed = if look.Loose then NumberRange.new(speed * 0.4, speed * 0.95) else NumberRange.new(12, 28), Drag = 1.5, Acceleration = Vector3.new(0, if look.Loose then -6 else -44, 0) }), -- grit the wind drives, or sparks
			-- the floor it leaves: split, or stained, and the light in it for as long as the front is near
			Scar = Fx.burst(floor, 0, { Texture = if bare then TEX.Smoke else TEX.Crack, Color = ColorSequence.new(look.Tone), LightEmission = 0, Speed = NumberRange.new(0.01), EmissionDirection = TOP, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				Size = wide({ { 0, 4 }, { 0.12, 8 }, { 1, 8 } }), Transparency = seq({ { 0, 0.3 }, { 0.5, 0.2 }, { 1, 1 } }), Lifetime = NumberRange.new(1.1, 1.7) }),
			Heat = Fx.burst(floor, 0, { Texture = if bare then TEX.Smoke else TEX.CrackGlow, Color = ColorSequence.new(glow, look.Edge), LightEmission = 0.8, Speed = NumberRange.new(0.01), EmissionDirection = TOP, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				Size = wide({ { 0, 3.4 }, { 0.2, 7 }, { 1, 7 } }), Transparency = seq({ { 0, 1 - Comfort.flash(if lit then 0.5 elseif wet then 0.35 else 0.85) }, { 0.4, 1 - Comfort.flash(if lit then 0.35 elseif wet then 0.25 else 0.6) }, { 1, 1 } }), Lifetime = NumberRange.new(0.4, 0.75) }) }
	end
	root.Parent = Workspace.CurrentCamera
	track(root)

	type Stone = { Part: BasePart, Pose: CFrame, Long: number, Born: number, Stay: number }
	local up: { Stone }, spare: { BasePart }, made = {}, {}, 0
	local a1, a2, a3 = random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), random:NextNumber(0, 6.28)
	local from = if fan then fan.From else 0
	local full = start + (radius - from) / speed
	local due, count = start + 0.02, 0
	local share = if Comfort.reduced() then 0.55 else 1

	local function heave(at: Vector3, normal: Vector3, out: Vector3, tips: Vector3, tall: number, now: number) -- `tips`: the way it leans
		local part = table.remove(spare)
		if not part then
			if made >= STONES * share then return end
			made += 1
			part = Fx.boulder(root, Vector3.one)
		end
		local long, lean = tall * 1.3, math.rad(random:NextNumber(10, 44))
		local size = Vector3.new(tall * random:NextNumber(0.5, 1.15), long, tall * random:NextNumber(0.4, 0.85))
		local stone = part :: BasePart
		local mesh = stone:FindFirstChildOfClass("SpecialMesh")
		stone.Size = size
		if mesh then mesh.Scale = size / 9.9 end
		-- tipped out the way the wave runs, and set so far back that no corner of it comes past the front
		local pose = CFrame.fromMatrix(at, tips:Cross(normal).Unit, normal) * CFrame.Angles(-lean, random:NextNumber(-0.7, 0.7), random:NextNumber(-0.35, 0.35))
		local past = 0
		for x = -0.5, 0.5 do for _, y in { -0.18, 0.82 } do for z = -0.5, 0.5 do past = math.max(past, (pose:PointToWorldSpace(Vector3.new(size.X * x, long * y, size.Z * z)) - at):Dot(out)) end end end
		pose -= out * past
		table.insert(up, { Part = stone, Pose = pose, Long = long, Born = now, Stay = random:NextNumber(0.14, 0.34) })
	end

	-- One break at the front as it was at `when`, `r` studs out.
	local function split(when: number, r: number, eye: Vector3)
		count += 1
		local away = Vector3.new(eye.X - origin.X, 0, eye.Z - origin.Z)
		local toward = if away.Magnitude > 0.1 then math.atan2(away.X, -away.Z) else 0
		local near = count % 4 ~= 0 -- three in four within 34 studs of the watcher along the front, the rest all the way round
		local a = toward + (if near then math.min(math.pi, 34 / math.max(r, 6)) else math.pi) * ((count * 0.618034 + random:NextNumber(-0.02, 0.02)) % 1 * 2 - 1)
		local lie = 1 -- a fan is heavy toward one horn and thin at both
		if fan then
			local x = (count * 0.618034 + random:NextNumber(-0.02, 0.02)) % 1 * 2 - 1
			a, lie = math.atan2(fan.Facing.X, -fan.Facing.Z) + fan.Width / 2 * x, math.min(1.25 * (1 - x) * (1 + x) ^ 0.6, 1)
		end
		local k = lie * math.clamp(0.42 + 0.3 * math.sin(a * 2 + a1 + when * 1.3) + 0.24 * math.sin(a * 5 + a2 - when * 2.1) + 0.2 * math.sin(a * 13 + a3) + random:NextNumber(-0.16, 0.16), 0, 1)
		if k < 0.1 then return end -- a gap
		local out = Vector3.new(math.sin(a), 0, -math.cos(a))
		local at, normal, tone, grass = under(root, origin + out * r)
		local seen = smooth(((at - eye).Magnitude - NEAR_CLEAR) / (NEAR_FULL - NEAR_CLEAR))
		if seen < 0.2 then return end -- never a wall of dirt across the camera
		local h = hosts[count % HOSTS + 1]
		local flow = (out - normal * out:Dot(normal)).Unit -- along the slope
		local foot, low = root.CFrame:PointToObjectSpace(at), at - flow * 1.4 + normal * 0.5
		h.Air.CFrame = CFrame.lookAt(low, low + flow + normal * 0.3, normal)
		if not look.Wet and not look.Lit then
			local dirt = if grass then rgb(88, 66, 44) elseif tone then tone:Lerp(rgb(150, 138, 120), 0.5) else rgb(128, 116, 100)
			dirt = dirt:Lerp(Color3.new(), 1 - math.min(1, 0.42 / math.max(0.2126 * dirt.R + 0.7152 * dirt.G + 0.0722 * dirt.B, 0.01))) -- never pale: lit, it went white and hid the player (film 280)
			if dirt ~= h.Tone then
				h.Tone = dirt
				local torn = dirt:Lerp(Color3.new(), if grass or look.Loose then 0.22 else 0.66) -- on stone the crowns stand dark against their own pale dust
				h.Dust.Color, h.Plume.Color, h.Crumb.Color = ColorSequence.new(dirt, dirt:Lerp(Color3.new(), 0.3)), ColorSequence.new(torn, torn:Lerp(dirt, 0.3)), ColorSequence.new(dirt:Lerp(Color3.new(), 0.6))
			end
			local tall = math.min(height * 0.56, r * 0.3, 0.5 + height * 0.56 * k ^ 2) -- small while the wave is
			if k > 0.2 and not look.Loose then heave(at, normal, out, out, tall * random:NextNumber(0.7, 1.1) * (0.4 + 0.6 * seen), when) end
			if k > 0.45 and r > 5 and not look.Loose then heave(at - out * 0.8, normal, out, Fx.turn(out, random:NextNumber(-60, 60)), 0.3 + 0.9 * k, when) end
			if grass then h.Blade:Emit(Fx.count(2 + math.floor(5 * k))) end
		end
		h.Dust:Emit(Fx.count(math.floor(((if near then 3 else 1) + 5 * k) * smooth(((at - eye).Magnitude - 8) / 18) + 0.5))) -- thin between the watcher and himself
		h.Plume:Emit(Fx.count(if look.Wet or look.Lit then 3 + math.floor(5 * k) else 1 + math.floor(3 * k)))
		h.Crumb:Emit(Fx.count(1 + math.floor(4 * k)))
		if look.Loose then h.Fleck:Emit(Fx.count(2 + math.floor(4 * k))) elseif k > 0.5 then h.Fleck:Emit(Fx.count(2)) end
		if count % 2 == 0 or k > 0.72 then
			h.Floor.CFrame = CFrame.lookAt(foot - flow * 2.6 + normal * random:NextNumber(0.02, 0.09), foot - flow * 3.6 + normal * 0.05, normal)
			h.Scar:Emit(1)
			if not look.Loose then h.Heat:Emit(1) end
		end
	end

	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function()
		local now = Workspace:GetServerTimeNow()
		if now > full + 1.9 or not root.Parent then
			link:Disconnect()
			root:Destroy()
			return
		end
		local falls = fallen[root]
		if falls and full > now then -- its boss was broken off: nothing more breaks, and what stands goes down
			full, due = now, now + 1
			for _, s in up do s.Stay = math.min(s.Stay, now - s.Born) end
		end
		if now < start then return end
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else origin
		if now - due > 0.25 then due = now - 0.25 end -- a late cue, or a long frame: only what is still in the air
		while due <= math.min(now, full) do
			local r = from + (due - start) * speed
			split(due, r, eye)
			due += 1 / (math.clamp(44 + 1.4 * r, 44, 98) * share)
		end
		for n = #up, 1, -1 do
			local s = up[n]
			local age = now - s.Born
			local sunk = smooth((age - s.Stay) / (falls or 0.4))
			if sunk >= 1 then
				s.Part.Transparency = 1
				table.insert(spare, s.Part)
				table.remove(up, n)
				continue
			end
			local high = 1 - (1 - math.clamp(age / 0.09, 0, 1)) ^ 2 - 0.12 * smooth((age - 0.09) / 0.12) - 1.05 * sunk
			s.Part.CFrame = s.Pose * CFrame.new(0, s.Long * (0.82 * high - 0.5), 0)
			s.Part.Transparency = 1 - smooth(((s.Pose.Position - eye).Magnitude - NEAR_CLEAR) / (NEAR_FULL - NEAR_CLEAR))
		end
	end)
	return root
end

-- A wave front running out from `origin`, `speed` studs a second from `start` (server time) to `radius`, under `height`, which a jump
-- clears: the ground breaking all round a blow, or only over `fan`.
function Ground.wave(origin: Vector3, radius: number, speed: number, start: number, element: any, height: number, track: (Part) -> (), fan: Fan?): Part
	return breaking(origin, radius, speed, start, LOOKS[tostring(element)] or STAIN, height, track, fan)
end

-- A wave whose boss was broken off no longer hurts: it stops where it is and goes down within `seconds`.
function Ground.fall(root: Part, seconds: number) fallen[root] = seconds end

-- Ground that goes on hurting for `life` seconds, everywhere within `radius` (a frost landing, the Titan's burn).
-- `free`: that far from its middle nothing is laid, for something of its own lies there.
function Ground.hold(center: Vector3, radius: number, life: number, element: any, track: (Part) -> (), free: number?)
	lay(CFrame.new(center), Ground.sector(radius, 360), LOOKS[tostring(element)] or STAIN, Workspace:GetServerTimeNow() + life, false, "all", radius, track, nil, nil, free)
end

-- A warning for a module that times its own (Skarn's): `arc` radians of `radius` round `at`, facing `forward`, until `impact`.
-- `dive` darkens the ground under him and splits it from the middle out.
function Ground.patch(at: Vector3, forward: Vector3, radius: number, arc: number, element: any, impact: number, track: (Part) -> (), dive: boolean?)
	lay(CFrame.lookAt(at, at + Fx.flatUnit(forward, Vector3.zAxis)), Ground.sector(radius, math.min(360, math.deg(arc))), LOOKS[tostring(element)] or STAIN, impact, false,
		if dive then "out" else nil, radius, track, dive)
end

if task then -- absent in the offline suites
	task.spawn(function()
		if Workspace:GetAttribute("AsuraNewWarnings") == nil and Workspace:GetAttribute("AsuraTornFills") ~= true then Workspace:GetAttributeChangedSignal("AsuraNewWarnings"):Wait() end
		Fx.preload()
	end)
end

return table.freeze(Ground)
