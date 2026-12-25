--!strict
-- The Twins' three charges, warned in the ground they will cross. Each has its own shape and its own way of coming, so a player knows
-- which one it is before he has read the banner (a fresh rater, 24 Dec: "all three look alike, and it does not say where it hurts"):
--   Lightning Spear     one jagged scar races down the lane, and forks leap from its corners to both sides
--   Thunder Quickstep   forked footfalls strike left and right, one after another, down the lane
--   Iron Charge         the ground splits, clods heave up along both sides and tremble as he nears, and pale heat shows in the cracks
-- Common to all: a torn bright rim on the true edge from the first moment, dark just outside it so it reads by brightness on any ground,
-- and a surge just before the blow. Whatever moves reaches the far end as the blow lands. Looks only: no hit, no timing.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Comfort = require(Shared.EffectsPreference)
local Fx = require(script.Parent.SpellFx)
local Surfaces = require(script.Parent.CombatSurfaces)
local Lanes = {}

local rgb, seq, TEX = Color3.fromRGB, Fx.seq, Fx.TEX
local FADE, SURGE = 0.3, 0.28 -- seconds: clearing after the blow; the last brightening before it
local STANDS = 0.12 -- seconds until the rim stands: the shortest warning is 0.7
local LIFT = 0.15

type Colours = { Hot: Color3, Glow: Color3, Dark: Color3, Seam: Color3 }
local GOLD: Colours = { Hot = rgb(255, 246, 214), Glow = rgb(232, 190, 92), Dark = rgb(10, 9, 8), Seam = rgb(255, 246, 214) }
local IRON: Colours = { Hot = rgb(255, 226, 178), Glow = rgb(240, 142, 58), Dark = rgb(12, 9, 7), Seam = rgb(255, 184, 104) }

export type Joint = { P: Vector3, T: Vector3, N: Vector3 }
export type Piece = { A: Joint, B: Joint, Pull: number, Round: number? }
-- One strip on the ground: shown from `Due` (0 to 1 of the wind-up) and growing to its full length over `Grows` of it.
type Line = { Beam: Beam, End: Attachment, From: Vector3, To: Vector3, Due: number, Grows: number, Most: number, Light: boolean, Picture: string, Phase: number, Rim: boolean }
type Stone = { Part: BasePart, Pose: CFrame, Long: number, Due: number }

local function smooth(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end

-- `at`: the middle of the boss's end, looking down the lane. `outline`: its true edge. `length`: how far he comes. `reach`: half its width.
function Lanes.draw(move: string, at: CFrame, outline: { Piece }, length: number, reach: number, impact: number, track: (Part) -> ()): Part
	local start = Workspace:GetServerTimeNow()
	local total = math.max(impact - start, 0.1)
	local random = Random.new(math.floor(start * 1000) % 100000)
	local look = if move == "IronCharge" then IRON else GOLD
	local root = Instance.new("Part")
	root.Name, root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = "TwinLane", true, false, false, false, false
	root.Transparency, root.Size, root.CFrame = 1, Vector3.one * 0.1, at + Vector3.yAxis * LIFT
	root.Parent = Workspace.CurrentCamera
	track(root)
	local first, last = reach, -(length + reach) -- the lane's own Z, from behind him to past its far end
	local whole = first - last

	local heights: { [number]: number } = {} -- one ray to a 3-stud square of floor
	local function on(x: number, z: number, up: number): Vector3
		local cell = math.floor(x / 3) * 4096 + math.floor(z / 3)
		local y = heights[cell]
		if not y then
			local w = at * Vector3.new(x, 0, z)
			local hit = Surfaces.ground(root, w + Vector3.yAxis * 2)
			local body = if hit and hit.Instance then hit.Instance:FindFirstAncestorOfClass("Model") else nil
			if body and (body:FindFirstChildOfClass("Humanoid") or body:FindFirstChildOfClass("AnimationController")) then hit = nil end -- someone stands there
			y = if hit and math.abs(hit.Position.Y - w.Y) < 5 then hit.Position.Y - w.Y else 0
			heights[cell] = y
		end
		return Vector3.new(x, y + up, z)
	end
	-- The same, drawn back onto the struck ground if it lies outside: near the round ends a fork's tip did, by up to three studs.
	local function struck(x: number, z: number, up: number): Vector3
		local mid = math.clamp(z, -length, 0)
		local off = math.sqrt(x * x + (z - mid) ^ 2)
		local k = if off > reach - 0.3 then (reach - 0.3) / off else 1
		return on(x * k, mid + (z - mid) * k, up)
	end
	local function spot(p: Vector3): Attachment
		local h = Instance.new("Attachment")
		h.Position, h.Parent = p, root
		return h
	end

	local lines: { Line } = {}
	-- A strip lying on the ground from `from` to `to`. Dark ones burn the ground, light ones are the light in it, nearer the eye.
	local function lay(from: Vector3, to: Vector3, picture: string, colour: Color3, wide: number, most: number, due: number, grows: number, light: boolean, rim: boolean?): Line
		local a, b = spot(from), spot(from)
		local way = Fx.flatUnit(to - from, -Vector3.zAxis)
		local side = Vector3.new(-way.Z, 0, way.X)
		a.CFrame, b.CFrame = CFrame.fromMatrix(from, way, side), CFrame.fromMatrix(from, way, side)
		local s = Instance.new("Beam")
		s.Name, s.Attachment0, s.Attachment1, s.Texture, s.Color = if rim then "Rim" elseif light then "Light" else "Burn", a, b, picture, ColorSequence.new(colour)
		s.TextureMode, s.TextureLength, s.TextureSpeed, s.Segments, s.FaceCamera = Enum.TextureMode.Stretch, 1, 0, 2, false
		s.LightEmission, s.LightInfluence, s.Width0, s.Width1 = if light then 1 else 0, 0, wide, wide * (if rim then 1 else 0.7)
		s.Transparency, s.ZOffset, s.Parent = NumberSequence.new(1), if light then 2 else 0.4, root
		local line = { Beam = s, End = b, From = from, To = to, Due = due, Grows = math.max(grows, 0.001), Most = most, Light = light, Picture = picture, Phase = random:NextNumber(), Rim = rim == true }
		table.insert(lines, line)
		return line
	end
	local function bolt(): string return TEX.Bolt[random:NextInteger(1, 3)] end
	-- A soft patch on the ground, for as long as the warning stands.
	local function patch(p: Vector3, picture: string, colour: Color3, size: number, most: number, light: number, nearer: number)
		if not Fx.arrived(picture) then return end
		local left = impact - Workspace:GetServerTimeNow()
		if left < 0.05 then return end
		local life = left + FADE
		local rise = math.min(0.35, 0.16 / life)
		local e = Fx.mark(spot(p), picture, colour, seq({ { 0, size * 0.8 }, { rise, size }, { 1, size * 1.04 } }), life,
			seq({ { 0, 1 }, { rise, 1 - most }, { math.max(rise + 0.01, 1 - FADE / life), 1 - most }, { 1, 1 } }), light)
		e.LockedToPart, e.ZOffset = true, nearer
	end

	-- The rim. Each piece is a jagged bolt of its own size, strayed in from the true edge by its own amount; dark smoke lies along the
	-- outside of it. The picture of a bolt thins out at both ends, so each reaches past its neighbour: the edge has no hole a player reads as a way out.
	for _, p in outline do
		local ends = p.Round ~= nil
		local n = math.max(1, math.ceil((p.B.P - p.A.P).Magnitude / 4.5))
		for i = 1, n do
			local from, to = p.A.P:Lerp(p.B.P, (i - 1) / n), p.A.P:Lerp(p.B.P, i / n)
			local out = p.A.N:Lerp(p.B.N, (i - 0.5) / n)
			patch(on(from.X + out.X * 1.1, from.Z + out.Z * 1.1, -0.04), TEX.Smoke, look.Dark, random:NextNumber(3.4, 4.8), 0.62, 0, 0)
			local past = Fx.flatUnit(to - from, Vector3.zero) * (if ends then 0.4 else random:NextNumber(0.8, 1.4)) -- less on the round ends, or it leaves the struck ground
			local a, b = from - p.A.N * random:NextNumber(0, 0.55) - past, to - p.B.N * random:NextNumber(0, 0.55) + past
			local wide = random:NextNumber(1.7, 3.4)
			if look == IRON then -- iron splits the ground: a wide dark crack with embers deep in it, where lightning only scorches a line
				lay(on(a.X, a.Z, 0), on(b.X, b.Z, 0), bolt(), look.Dark, wide * 2.7, 1, 0, 0, false, true)
				lay(on(a.X, a.Z, 0.05), on(b.X, b.Z, 0.05), bolt(), look.Seam, wide * 0.9, 0.95, 0, 0, true, true)
			else
				lay(on(a.X, a.Z, 0), on(b.X, b.Z, 0), bolt(), look.Dark, wide * 1.7, 0.8, 0, 0, false, true)
				lay(on(a.X, a.Z, 0.05), on(b.X, b.Z, 0.05), bolt(), look.Hot, wide, 0.95, 0, 0, true, true)
			end
		end
	end
	-- Between the rims a thin, uneven glow, so the lane reads as one place.
	for i = 1, Fx.count(math.clamp(math.floor(whole * 1.6), 16, 60)) do
		local z = first - whole * ((i * 0.618034) % 1)
		local x = random:NextNumber(-1, 1) * (reach - 1.8)
		if z > 0 or z < -length then x *= 0.55 end
		patch(on(x, z, -0.06), TEX.Smoke, look.Glow, random:NextNumber(3.2, 5.6), random:NextNumber(0.2, 0.42), 0.35, 0)
	end

	local stones: { Stone } = {}
	local steps: { { Due: number, Run: () -> () } } = {} -- what happens once, when the coming blow has got that far
	local head: Attachment? = nil
	local sparks: ParticleEmitter? = nil

	if move == "LightningSpear" then
		local joints = { on(0, first - 1, 0) }
		local n = math.clamp(math.floor(whole / 5 + 0.5), 3, 8)
		local side = if random:NextNumber() < 0.5 then -1 else 1
		for i = 1, n do
			side = -side
			table.insert(joints, struck(if i == n then random:NextNumber(-0.6, 0.6) else side * random:NextNumber(0.9, 2.6), first - whole * (i + (if i == n then 0 else random:NextNumber(-0.25, 0.25))) / n, 0))
		end
		for i = 2, #joints do
			local a, b, due = joints[i - 1], joints[i], (i - 2) / n * 0.9
			lay(a, b, bolt(), look.Dark, 6.4, 0.9, due, 0.9 / n, false)
			lay(a + Vector3.yAxis * 0.06, b + Vector3.yAxis * 0.06, bolt(), look.Glow, 4.4, 0.9, due, 0.9 / n, true)
			lay(a + Vector3.yAxis * 0.08, b + Vector3.yAxis * 0.08, bolt(), look.Hot, 2.6, 1, due, 0.9 / n, true)
			for _, way in { -1, 1 } do -- a fork from this corner to each side, leaning the way he comes
				if i == #joints or random:NextNumber() < 0.2 then continue end
				local to = struck(way * (reach - 0.3), b.Z - random:NextNumber(1, 3.4), 0.05)
				lay(b, to, bolt(), look.Dark, 2.8, 0.7, due + 0.9 / n, 0.1, false)
				lay(b + Vector3.yAxis * 0.05, to, bolt(), look.Hot, random:NextNumber(1.2, 2.2), 0.9, due + 0.9 / n, 0.1, true)
			end
		end
		head = spot(joints[1])
		sparks = Fx.burst(head :: Attachment, 0, { Texture = TEX.Spark, Color = ColorSequence.new(look.Hot, look.Glow), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(70, 70),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = NumberRange.new(0), Size = seq({ { 0, 0.9 }, { 1, 0.15 } }), Transparency = Fx.HOT,
			Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(8, 22), Drag = 2, Acceleration = Vector3.new(0, -30, 0) })
	elseif move == "ThunderQuickstep" then
		local n = math.clamp(math.floor(whole / 5 + 0.5), 3, 7)
		local side = if random:NextNumber() < 0.5 then -1 else 1
		for i = 1, n do
			side = -side
			local foot = struck(if i == n then 0 else side * random:NextNumber(1.4, 2.3), first - whole * (i - 0.35) / n, 0)
			local due = (i - 1) / n * 0.95
			table.insert(steps, { Due = due, Run = function()
				local size = random:NextNumber(6.4, 8) * (if i == n then 1.25 else 1)
				patch(foot, TEX.Crack, look.Dark, size * 1.12, 0.95, 0, 0.6)
				patch(foot + Vector3.yAxis * 0.05, TEX.CrackGlow, look.Hot, size, Comfort.flash(0.95), 1, 1.2)
				patch(foot + Vector3.yAxis * 0.03, TEX.Glow, look.Glow, size * 0.7, Comfort.flash(0.55), 0.7, 0.9)
				Fx.burst(spot(foot), 9, { Texture = TEX.Spark, Color = ColorSequence.new(look.Hot, look.Glow), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(42, 42),
					Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = NumberRange.new(0), Size = seq({ { 0, 1 }, { 1, 0.15 } }), Transparency = Fx.HOT,
					Lifetime = NumberRange.new(0.25, 0.55), Speed = NumberRange.new(10, 26), Drag = 2, Acceleration = Vector3.new(0, -34, 0) })
			end })
			for f = 1, 4 do -- his foot lets the bolt out: two forks to the near side, one across, one ahead
				local to = if f <= 2 then struck(side * (reach - 0.3), foot.Z + (if f == 1 then 1.6 else -2.6) + random:NextNumber(-0.7, 0.7), 0.05)
					elseif f == 3 then struck(-side * random:NextNumber(2, reach - 0.6), foot.Z - random:NextNumber(0.5, 2.5), 0.05)
					else struck(-side * random:NextNumber(0.4, 1.8), math.max(foot.Z - whole / n * 0.8, last + 0.6), 0.05)
				lay(foot, to, bolt(), look.Dark, 3, 0.75, due, 0.06, false)
				lay(foot + Vector3.yAxis * 0.05, to, bolt(), if f == 4 then look.Glow else look.Hot, random:NextNumber(1.3, 2.4), 0.95, due, 0.06, true)
			end
		end
	else
		local n = math.clamp(math.floor(whole / 2.3), 6, 18)
		for i = 1, n do
			local z, due = first - whole * (i - 0.5) / n, (i - 1) / n * 0.95
			for _, way in { -1, 1 } do -- clods thrown up along both sides, no two alike
				if random:NextNumber() < 0.18 then continue end
				local tall = random:NextNumber(0.9, 2.3) * (0.7 + 0.5 * i / n)
				local size = Vector3.new(tall * random:NextNumber(0.7, 1.3), tall * 1.3, tall * random:NextNumber(0.5, 1))
				local stone = Fx.boulder(root, size)
				stone.Transparency = 1
				local p = struck(way * (reach - random:NextNumber(0.7, 1.7)), z + random:NextNumber(-0.6, 0.6), 0)
				table.insert(stones, { Part = stone, Long = size.Y, Due = due,
					Pose = root.CFrame * CFrame.new(p) * CFrame.Angles(random:NextNumber(-0.5, 0.2), random:NextNumber(-0.8, 0.8), -way * math.rad(random:NextNumber(18, 46))) })
			end
			local x = random:NextNumber(-1.6, 1.6)
			table.insert(steps, { Due = due, Run = function()
				local p, size = on(x, z, 0), random:NextNumber(5, 7.4)
				patch(p, TEX.Crack, look.Dark, size * 1.1, 0.95, 0, 0.6)
				if i % 2 == 0 or i == n then patch(p + Vector3.yAxis * 0.05, TEX.CrackGlow, look.Hot, size, Comfort.flash(0.9), 1, 1.2) end
				Fx.burst(spot(on(x * 1.6, z, 0.4)), 3, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(74, 58, 44), rgb(38, 31, 26)), LightEmission = 0, LightInfluence = 0.8, EmissionDirection = Enum.NormalId.Top,
					SpreadAngle = Vector2.new(60, 60), Size = seq({ { 0, 1 }, { 1, 3.4 } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.45 }, { 1, 1 } }), Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(3, 9), Drag = 2 })
			end })
		end
		-- the chain behind his maul: two broken furrows with heat in them
		for _, way in { -1, 1 } do
			local z = first - 1
			while z > last + 2 do
				local far = math.max(z - random:NextNumber(3, 6.5), last + 1)
				local due = (first - z) / whole * 0.95
				local a, b = struck(way * random:NextNumber(1.6, 2.6), z, 0), struck(way * random:NextNumber(1.6, 2.6), far, 0)
				lay(a, b, TEX.Streak, look.Dark, random:NextNumber(1.6, 2.6), 0.95, due, (z - far) / whole * 0.95, false)
				lay(a + Vector3.yAxis * 0.05, b + Vector3.yAxis * 0.05, bolt(), look.Glow, random:NextNumber(1, 1.8), 0.9, due, (z - far) / whole * 0.95, true)
				z = far - random:NextNumber(0.4, 1.4)
			end
		end
	end
	table.sort(steps, function(a, b) return a.Due < b.Due end)

	local nextStep = 1
	local link: RBXScriptConnection
	local function update()
		local now = Workspace:GetServerTimeNow()
		local left = impact - now
		if left <= -FADE or not root.Parent then
			link:Disconnect()
			root:Destroy()
			return
		end
		local grow = math.clamp(1 - left / total, 0, 1)
		local gone = if left < 0 then smooth(1 + left / FADE) else 1
		local surge = smooth(1 - left / SURGE)
		while steps[nextStep] and steps[nextStep].Due <= grow and left > 0.05 do
			steps[nextStep].Run()
			nextStep += 1
		end
		for _, l in lines do
			local k = if l.Rim then smooth((now - start) / math.min(STANDS, total / 5)) else smooth((grow - l.Due) / l.Grows)
			if k <= 0 or not Fx.arrived(l.Picture) then continue end -- a strip without its picture is a hard board
			l.End.CFrame = l.End.CFrame.Rotation + (if l.Rim then l.To else l.From:Lerp(l.To, k))
			-- the light in it breathes, each piece at its own time, and all of it surges together before the blow
			local o = if l.Light then 0.72 + 0.12 * math.sin((now / Comfort.MinRecut + l.Phase) * math.pi) + 0.28 * surge else 1
			o = math.clamp(o * l.Most, 0, 1) * gone * (if l.Rim then k else 1)
			if l.Light and not l.Rim then o = Comfort.flash(o) end -- the rim is steady and stays whole with reduced flashes
			l.Beam.Transparency = NumberSequence.new(1 - o)
		end
		if head and sparks then
			local z = first - whole * math.min(grow / 0.9, 1)
			head.Position = on(0, z, 0.3)
			sparks.Rate = if left > 0 then 70 else 0
		end
		for _, s in stones do
			local up = 1 - (1 - math.clamp((grow - s.Due) / 0.08, 0, 1)) ^ 2
			if up <= 0 then continue end
			s.Part.Transparency = 0
			-- it trembles harder the nearer he is; each stone in its own time
			local shake, t = math.rad(1 + 5 * grow + 4 * surge) * gone, now * 34 + s.Due * 90
			s.Part.CFrame = s.Pose * CFrame.new(0, s.Long * (0.8 * up * gone - 0.5) + 0.05 * grow * math.sin(t * 1.3), 0) * CFrame.Angles(shake * math.sin(t), 0, shake * math.sin(t * 0.83 + 1))
		end
	end
	link = RunService.Heartbeat:Connect(update)
	update()
	return root
end

local MOVES = { LightningSpear = true, ThunderQuickstep = true, IronCharge = true }
function Lanes.handles(move: any): boolean return MOVES[tostring(move)] == true end

return table.freeze(Lanes)
