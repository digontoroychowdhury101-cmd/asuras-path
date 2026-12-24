--!strict
-- The Chain Scythe's chain, and what a Twin Daggers launch does to a foe.
-- The chain is always there: from the sickle in the right fist, through the left hand, to an iron weight. At rest the weight
-- hangs and swings. In a cut it is whirled or flung to where the blow begins, then rides the server's own sweep (StrikeGeometry:
-- left to right at chest height, at the move's reach) for exactly the active frames, on the clip's clock, so a hit freeze
-- holds it. After that it is a weight on a line again: it flies on, falls and is reeled in.
-- The Distant Snare: the chain snakes out as the wind-up ends (SpellStartup "Pull"), snaps straight while it drags
-- (WeaponEffect "Pull": the foe to the player, or the player to a boss), then goes slack and is reeled in.
-- The Twin Daggers' Airborne Launch (WeaponEffect "Launch"): the ground bursts under the foe, torn dust is dragged up after
-- the body, and it lands in dust again.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("PresentationAssets") :: ModuleScript) :: any
local Prefs = require(Shared:WaitForChild("EffectsPreference") :: ModuleScript) :: any
local Audio = require(script.Parent:WaitForChild("SpatialAudio") :: ModuleScript) :: any
local GroundFx = require(script.Parent:WaitForChild("GroundFx") :: ModuleScript) :: any
local PlaybackScale = require(script.Parent:WaitForChild("PlaybackScale") :: ModuleScript) :: any
local Weapons = require(Shared.Parent:WaitForChild("Simulation"):WaitForChild("WeaponSchema") :: ModuleScript) :: any
local Strike = require(Shared.Parent:WaitForChild("Simulation"):WaitForChild("StrikeGeometry") :: ModuleScript) :: any

local Heavy = {}
Heavy.Throw, Heavy.Wait, Heavy.Drag = 0.16, 0.15, 0.22 -- seconds; Wait is for news of a catch to arrive, and the server drags for 0.18
Heavy.Reach, Heavy.Link, Heavy.Max = 15, 0.4, 44 -- studs, studs a link, links
Heavy.Aloft = 0.42 -- seconds a launched foe is off the ground (the server throws it up at 40 studs/s)
Heavy.Hands = 7 -- links between the two fists
Heavy.Hang = 1.5 -- studs of chain below the left hand at rest
Heavy.Lens = 5 -- studs from the camera in which a link would fill the picture
Heavy.Range = 70 -- studs from the camera; past that the server's own hanging links stand in
local HANDS_LENGTH = 2.6
local STIFF_LINKS = 8 -- what WeaponModels hangs from the fist; fewer have not all arrived yet
local GRAVITY, HAUL, FLOOR = 110, 52, 2.75 -- studs/s², studs of line taken in a second, studs from the root down to where the weight lies
local LINK, WEIGHT = Vector3.new(0.13, 0.34, 0.5), Vector3.one * 0.7
local STEEL = Color3.fromRGB(78, 80, 86)
local AWAY = Vector3.new(0, 5000, 0) -- where links wait: over everything, never under the world's destroy height
local PARKED = CFrame.new(AWAY)
local SWINGING = { Startup = true, Active = true, Recovery = true }

-- How each cut brings the weight to where the sweep begins. `Back`: degrees it is first dragged back round his left, `Way`:
-- degrees it goes round him to get there (the short way if nil), `Lift`: studs it rises on the way, `Open`: how late the line
-- runs out (higher is later), `Turns`: times it is whirled over his head first, `Fly`/`Fall`: studs a second it is let go
-- with, along the sweep and down.
type Swing = { Back: number, Way: number?, Lift: number, Open: number, Turns: number, Fly: number, Fall: number }
local SWINGS: { [string]: Swing } = {
	ChainScythe_L1 = { Back = 70, Lift = -0.3, Open = 3.4, Turns = 0, Fly = 70, Fall = 10 }, -- from behind the left hip
	ChainScythe_L2 = { Back = 0, Lift = 6, Open = 2.2, Turns = 0, Fly = 25, Fall = 95 }, -- over his head and into the floor
	ChainScythe_L3 = { Back = 0, Way = 360, Lift = 0.5, Open = 2.2, Turns = 0, Fly = 85, Fall = 0 }, -- on round behind his back
	ChainScythe_Running = { Back = 125, Lift = -0.2, Open = 2.6, Turns = 0, Fly = 80, Fall = 25 }, -- trailed along the floor behind him
	ChainScythe_Art = { Back = 0, Lift = -0.2, Open = 3, Turns = 0, Fly = 80, Fall = 0 }, -- low round his left to behind him, then all the way
	ChainScythe_Heavy = { Back = 0, Lift = 0.5, Open = 1, Turns = 3, Fly = 0, Fall = 0 }, -- only the whirl: the throw is the snare's
}
local OVERHEAD, WHIRL = 3.6, 2.4 -- studs over the root, studs from the middle
local BODY = 1.4 -- studs round the root that the loose weight stays out of
local CROSSWISE = CFrame.Angles(0, 0, math.pi / 2) -- links lie crosswise, one to the next

local moves: { [string]: any } = {}
for _, move in Weapons.Weapons.ChainScythe.Light do moves[move.Id] = move end
for _, key in { "Heavy", "RunningAttack", "WeaponArt" } do
	local move = Weapons.Weapons.ChainScythe[key]
	moves[move.Id] = move
end

-- The weight's place in the strike's own frame (x right, y up from the root, -z ahead) `t` seconds into a move that was first
-- seen `since` seconds in, with the weight at `from`; and how far the middle of the line runs ahead of it, as a share of its
-- length. Nil once it is let go, and for a snare once it is thrown.
function Heavy.swing(id: string, t: number, from: Vector3, since: number?): (Vector3?, number)
	local move, how = moves[id], SWINGS[id]
	if not move or not how then return nil, 0 end
	local startup, active = move.Timing.StartupSeconds, move.Timing.ActiveSeconds
	local shape = { Arc = move.Arc, Reach = move.Reach, Lunge = move.Lunge }
	local snare = how.Turns > 0
	if snare and t >= startup - Heavy.Throw or t > startup + active then return nil, 0 end
	if t >= startup then
		local _, _, _, x, y, z = Strike.segment(shape, (t - startup) / active, 0)
		return Vector3.new(x, y, z), 0.12
	end
	local began = math.min(since or 0, startup - 0.02)
	local whole = (if snare then startup - Heavy.Throw else startup) - began
	local u = math.clamp((t - began) / math.max(whole, 0.02), 0, 1)
	local angle, radius = math.atan2(from.X, -from.Z), math.sqrt(from.X * from.X + from.Z * from.Z)
	if snare then
		local round = math.pi * 2 * how.Turns -- it comes past straight ahead as it is thrown
		local at = angle + (round - angle) * u ^ 1.5 -- it gathers speed
		local up = math.clamp((t - began) / 0.12, 0, 1)
		up = up * up * (3 - 2 * up)
		local r = radius + (WHIRL + u - radius) * up
		return Vector3.new(math.sin(at) * r, from.Y + (OVERHEAD - from.Y) * up, -math.cos(at) * r), 0.1 * up
	end
	local _, _, _, ex, ey, ez = Strike.segment(shape, 0, 0)
	local goal, reach = math.atan2(ex, -ez), math.sqrt(ex * ex + ez * ez)
	local way = (goal - angle + math.pi) % (math.pi * 2) - math.pi
	if how.Way then way = (goal - angle) % math.rad(how.Way) end
	local at = angle + way * u ^ 1.4 - math.rad(how.Back) * math.sin(math.pi * u)
	local r = radius + (reach - radius) * u ^ how.Open - math.sin(math.pi * u) * math.max(0, radius - 3) * 0.7 -- drawn in close as it passes him
	return Vector3.new(math.sin(at) * r, from.Y + (ey - from.Y) * u ^ 2 + math.sin(math.pi * u) * how.Lift, -math.cos(at) * r), 0.06
end

-- Where the chain is `t` seconds after it left the hand, caught at `caught` (nil: it met nobody). `Out` is how far along the
-- throw the weight is, `Slack` how loose the line hangs (0 straight). Nil once it is let go, to be reeled in.
function Heavy.at(t: number, caught: number?): { Out: number, Slack: number }?
	local held = if caught then caught + Heavy.Drag else Heavy.Throw + Heavy.Wait
	if t < held then
		if caught and t >= caught then return { Out = 1, Slack = 0 } end
		local u = math.clamp(t / Heavy.Throw, 0, 1)
		return { Out = 1 - (1 - u) ^ 2, Slack = 1 - 0.6 * u }
	end
	return nil
end

-- The line's point `u` of the way from the hand to the weight: it sags and snakes by its slack, and is still at both ends.
-- `bow` (studs) runs its middle ahead of the weight, the way a swung line does.
function Heavy.point(from: Vector3, to: Vector3, u: number, slack: number, t: number, bow: number?): Vector3
	local along = to - from
	local side = along:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local loose = math.sin(math.pi * u) * slack * math.min(along.Magnitude / 8, 1)
	return from + along * u + side * (loose * 0.7 * math.sin(u * 11 - t * 26) + math.sin(math.pi * u) * (bow or 0)) - Vector3.yAxis * (loose * 1.1)
end

-- P, Before: the weight now and a frame ago, in the world. Long: line let out past the left hand. Move, T, Seq: the cut it is
-- in; Since, From: how far into it the cut was first seen, and where the weight was then. Shown: links drawn last frame.
type Line = {
	Source: any, Model: Model, Parts: { BasePart }, Stiff: { BasePart }, Arms: Instance?, Grip: BasePart?, Folder: Folder, Shown: number,
	P: Vector3, Before: Vector3, Long: number, Bow: number,
	Move: string?, T: number, Seq: number, Since: number, From: Vector3, Swept: boolean, Thumped: boolean,
	Began: number?, Target: any?, Reach: number?, Caught: number?, Tip: Vector3, Left: Vector3?,
	Record: string?, Strike: any?,
}

local function body(entity: any): Vector3?
	local model = entity and entity.Model
	local part = model and model.Parent and (model:FindFirstChild("UpperTorso") or entity.Root)
	return if part then (part :: BasePart).Position else nil
end

local function link(folder: Folder, weight: boolean): BasePart
	local p = Instance.new("Part")
	if weight then p.Shape = Enum.PartType.Ball end
	p.Size, p.Color, p.Material = if weight then WEIGHT else LINK, STEEL, Enum.Material.Metal
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = PARKED
	p.Parent = folder
	return p
end

-- Dust the body drags up behind it: thrown down from its hips while it rises, left where it was thrown, lit by the scene.
local function trail(root: BasePart)
	local at = Instance.new("Attachment")
	at.Name, at.Position = "LaunchDust", Vector3.new(0, -1.5, 0)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = Assets.Textures.Smoke
	dust.Color = ColorSequence.new(Color3.fromRGB(168, 158, 142))
	dust.LightInfluence, dust.LightEmission = 1, 0
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6, 0.3), NumberSequenceKeypoint.new(0.4, 2.2, 0.9), NumberSequenceKeypoint.new(1, 3.4, 1.2) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.35), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime, dust.Speed = NumberRange.new(0.35, 0.8), NumberRange.new(2, 9)
	dust.EmissionDirection, dust.SpreadAngle = Enum.NormalId.Bottom, Vector2.new(38, 38)
	dust.Rotation, dust.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-120, 120)
	dust.Drag, dust.Rate = 3, if Prefs.reduced() then 30 else 75
	dust.Parent = at
	at.Parent = root
	task.delay(Heavy.Aloft * 0.5, function() dust.Enabled = false end) -- it rises for half its time aloft
	task.delay(Heavy.Aloft * 0.5 + 0.9, function() at:Destroy() end)
end

local function launched(entity: any)
	local root, model = entity.Root :: BasePart, entity.Model
	local function burst(strength: number)
		if root.Parent then GroundFx.kick(model, root.Position - Vector3.new(0, 2.5, 0), strength) end
	end
	burst(3.2)
	trail(root)
	Audio.at("GithubWhooshHeavy", root.Position, 0.4)
	task.delay(Heavy.Aloft, burst, 2.4)
end

-- What a scythe bearer is doing: the move, how long it has run and which press it is (-1: his own, not confirmed yet), as
-- FighterAnimations.Step reads them.
local function doing(state: any, entity: any): (string?, number, number)
	local s = entity.Snapshot
	local own = entity.Id == state.LocalId and state:Presented(s)
	if own and own.Move then return own.Move, os.clock() - own.Started, -1 end
	local move = if SWINGING[s.State] and s.Move then moves[s.Move] else nil
	if not move then return nil, 0, 0 end
	local t = s.StateElapsed + (entity.Age or 0) + math.max(0, os.clock() - entity.UpdatedAt)
	if s.State ~= "Startup" then t += move.Timing.StartupSeconds end
	if s.State == "Recovery" then t += move.Timing.ActiveSeconds end
	return s.Move, t, s.ActionSeq
end

-- The frame the server sweeps in: the root, turned to the yaw it committed to once its record of this swing is here.
local function frameOf(line: Line, move: string): CFrame
	local root = line.Source.Root.CFrame
	local record = line.Model:GetAttribute("AsuraStrike")
	if record ~= line.Record then
		line.Record, line.Strike = record, if type(record) == "string" then Strike.decode(record) else nil
	end
	local strike, now = line.Strike, Workspace:GetServerTimeNow()
	local committed = strike and strike.Move == move and now - (strike.Start + strike.Active) < 0.15 -- a later one is the swing before
	local yaw = if committed then strike.Yaw else Strike.yaw(root.LookVector.X, root.LookVector.Z) or 0
	return CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
end

-- `at` moved out of his body: a post of this radius from his feet to his crown.
local function clear(at: Vector3, root: Vector3): Vector3
	local off = (at - root) * Vector3.new(1, 0, 1)
	if off.Magnitude >= BODY or math.abs(at.Y - root.Y) > 2.6 then return at end
	local way = if off.Magnitude > 0.05 then off.Unit else Vector3.xAxis
	return Vector3.new(root.X, at.Y, root.Z) + way * BODY
end

-- A point `k` of the way along the line between his fists: it sags, and passes in front of his chest, not through it.
local function between(butt: Vector3, fist: Vector3, k: number, sag: number, chest: CFrame): Vector3
	local at = butt:Lerp(fist, k) - Vector3.yAxis * (math.sin(math.pi * k) * sag)
	local there = chest:PointToObjectSpace(at)
	local over = math.clamp(1.5 - math.abs(there.X), 0, 1) * math.clamp(1.9 - math.abs(there.Y), 0, 1) -- 1 against his chest, 0 clear of it
	return at + chest.LookVector * math.max(0, 0.75 + there.Z) * over
end

function Heavy.start(state: any): () -> ()
	local path, walls = RaycastParams.new(), RaycastParams.new()
	path.FilterType = Enum.RaycastFilterType.Exclude
	pcall(function() walls.CollisionGroup = "CameraProbe" end) -- world geometry only, as the follow camera's
	local lines: { [number]: Line } = {}
	local parts: { BasePart }, frames: { CFrame } = {}, {} -- what moves this frame
	local function put(part: BasePart, at: CFrame)
		table.insert(parts, part)
		table.insert(frames, at)
	end
	local function drop(id: number)
		local line = lines[id]
		if not line then return end
		line.Folder:Destroy()
		lines[id] = nil
		local torso = line.Model:FindFirstChild("UpperTorso") :: BasePart?
		for _, piece in line.Stiff do piece.LocalTransparencyModifier = if torso then torso.LocalTransparencyModifier else 0 end -- as visible as he is
	end
	local function hang(id: number, source: any): Line?
		local at = body(source)
		if not at then return nil end
		drop(id)
		local folder = Instance.new("Folder")
		folder.Name = "ScytheChain"
		folder.Parent = Workspace
		local links = {}
		for n = 1, Heavy.Max + Heavy.Hands do links[n] = link(folder, n == 1) end
		local line: Line = { Source = source, Model = source.Model, Parts = links, Stiff = {}, Folder = folder, Shown = 0,
			P = at, Before = at, Long = Heavy.Hang, Bow = 0, T = 0, Seq = 0, Since = 0, From = Vector3.zero, Swept = false,
			Thumped = true, Tip = at }
		lines[id] = line
		return line
	end
	local offCue = state:OnCue(function(cue: any)
		local data, now = cue.Data, Workspace:GetServerTimeNow()
		local source = state:Get(cue.Source)
		if cue.Kind == "SpellStartup" and data.spell == "Pull" and type(data.release) == "number" and source then
			local line = lines[cue.Source] or hang(cue.Source, source)
			if line then line.Began, line.Caught, line.Reach, line.Target, line.Left = data.release - Heavy.Throw, nil, nil, nil, nil end
		elseif cue.Kind == "WeaponEffect" and data.effect == "Launch" then
			local struck = state:Get(data.target)
			if body(struck) and struck.Root then launched(struck) end
		elseif cue.Kind == "WeaponEffect" and data.effect == "Pull" and source then
			local line = lines[cue.Source] or hang(cue.Source, source)
			if line then
				local began = line.Began or now - Heavy.Throw
				line.Began, line.Target, line.Caught = began, state:Get(data.target), math.max(now - began, 0)
				Audio.at("VesperChain", body(line.Target) or line.P, 0.6)
			end
		end
	end)

	-- The snare's throw and drag. Nil when there is none, or it is over.
	local function snared(line: Line, from: Vector3, chest: Vector3, now: number, dt: number): (Vector3?, number)
		if not line.Began then return nil, 0 end
		local source, t = line.Source, now - line.Began
		local shape = Heavy.at(math.max(t, 0), line.Caught)
		local s = source.Snapshot
		local casting = s and SWINGING[s.State] and s.Move == "ChainScythe_Heavy"
		if not shape or not line.Caught and t < Heavy.Throw and t > -0.3 and not casting then -- over, or struck out of the wind-up
			line.Began, line.Caught, line.Target, line.Reach = nil, nil, nil, nil
			local home = from - line.P
			if not shape and home.Magnitude > 0.1 then line.Before = line.P - home.Unit * (25 * dt) end -- the tug that starts it back
			return nil, 0
		end
		if t < 0 then return nil, 0 end
		local held = line.Caught and t < line.Caught + Heavy.Drag and body(line.Target)
		if held then
			line.Tip = held
		elseif not line.Caught and not line.Reach then -- as it leaves the hand: it stops at the first body or wall in its way
			local ahead = source.Root.CFrame.LookVector
			path.FilterDescendantsInstances = { source.Model }
			local met = Workspace:Spherecast(chest, 1, ahead * Heavy.Reach, path)
			line.Reach = if met then met.Distance + 1 else Heavy.Reach
			line.Tip = chest + ahead * line.Reach
			line.Left = line.P - from
		end
		local still = 1 - math.clamp(t / Heavy.Throw, 0, 1) -- it leaves from where the whirl had it
		return from:Lerp(line.Tip, shape.Out) + (line.Left or Vector3.zero) * still ^ 2, shape.Slack
	end

	-- A cut's wind-up and sweep. Nil outside them.
	local function swung(line: Line, chest: Vector3, dt: number, step: number): Vector3?
		local source = line.Source
		local move, t, seq = doing(state, source)
		if not move then
			line.Move, line.Swept = nil, false
			return nil
		end
		local frame = frameOf(line, move)
		if line.Move ~= move or line.Seq ~= seq and not (line.Seq == -1 and line.T < t + 0.25) then
			line.Move, line.T, line.Since, line.From, line.Swept, line.Thumped = move, t, t, frame:PointToObjectSpace(line.P), false, true
		else
			local pace = PlaybackScale.of(source.Model, os.clock())
			line.T += step * pace
			if pace >= 1 and seq >= 0 then line.T += math.clamp(t - line.T, -0.35 * step, 0.35 * step) end -- back to the server's time, as the clip eases
		end
		line.Seq = seq
		local at, bow = Heavy.swing(move, line.T, line.From, line.Since)
		if not at then
			if line.Swept then -- let go: it leaves along the sweep, and a crescent goes into the floor
				line.Swept = false
				local how, out = SWINGS[move], line.P - source.Root.Position
				local along = Vector3.new(-out.Z, 0, out.X)
				along = if along.Magnitude > 0.1 then along.Unit else Vector3.zero
				line.Before = line.P - (along * how.Fly - Vector3.yAxis * how.Fall) * dt
				line.Thumped = how.Fall < 50
			end
			return nil
		end
		line.Swept, line.Bow = true, bow
		local tip = frame:PointToWorldSpace(at)
		if (tip - chest).Magnitude > 4 then -- never through a wall
			local met = Workspace:Raycast(chest, tip - chest, walls)
			if met then tip = chest + (tip - chest).Unit * math.max(0, met.Distance - 0.4) end
		end
		return tip
	end

	-- The weight as itself: it swings and falls on a line that is being taken in, and stays out of his body and the floor.
	local function free(line: Line, from: Vector3, dt: number): number
		local root = line.Source.Root.Position
		local ground = root.Y - FLOOR
		local next = line.P + (line.P - line.Before) * math.exp(-1.6 * dt) - Vector3.yAxis * (GRAVITY * dt * dt)
		line.Long = math.max(Heavy.Hang, line.Long - HAUL * dt)
		local function short(at: Vector3): Vector3
			local out = at - from
			return if out.Magnitude > line.Long then from + out.Unit * line.Long else at
		end
		next = short(clear(short(next), root))
		if next.Y < ground then
			next = Vector3.new(next.X, ground, next.Z)
			if not line.Thumped then
				line.Thumped = true
				GroundFx.kick(line.Model, next, 2.2)
			end
		end
		line.Before, line.P = line.P, next
		return math.clamp((line.Long - (next - from).Magnitude) / 3, 0.1, 1)
	end

	local stepped = RunService.PreRender:Connect(function(step: number)
		local now, eye = Workspace:GetServerTimeNow(), Workspace.CurrentCamera.CFrame.Position
		local dt = math.clamp(step, 1 / 240, 1 / 20) -- for the hanging weight, which a long frame must not throw
		table.clear(parts)
		table.clear(frames)
		for id, entity in state.Entities do
			if not lines[id] and entity.Snapshot and entity.Snapshot.Weapon == "ChainScythe" and entity.Root and (entity.Root.Position - eye).Magnitude < Heavy.Range
				and entity.Model:FindFirstChild("ArsenalWeapon") then
				hang(id, entity)
			end
		end
		for id, line in lines do
			local source, model = line.Source, line.Model
			local chest, root = body(source), source.Root
			local worn = state:Get(id) == source and source.Model == model and source.Snapshot and source.Snapshot.Weapon == "ChainScythe"
			if not chest or not root or not worn and not line.Began or (chest - eye).Magnitude > Heavy.Range + 5 then
				drop(id)
				continue
			end
			-- The links the server hangs from the fist, one stiff stick. It builds the weapon again whenever his armour changes.
			local arms = model:FindFirstChild("ArsenalWeapon")
			if arms ~= line.Arms or #line.Stiff < STIFF_LINKS then
				line.Arms, line.Stiff, line.Grip = arms, {}, nil
				for _, piece in if arms then arms:GetChildren() else {} do
					if piece.Name == "WeightedChain" then table.insert(line.Stiff, piece :: BasePart) end
					if piece.Name == "SickleGrip" then line.Grip = piece :: BasePart end
				end
			end
			for _, piece in line.Stiff do
				if piece.LocalTransparencyModifier ~= 1 then piece.LocalTransparencyModifier = 1 end
			end
			local right = (model:FindFirstChild("RightHand") or root) :: BasePart
			local from = ((model:FindFirstChild("LeftHand") or right) :: BasePart).Position
			local torso = (model:FindFirstChild("UpperTorso") or root) :: BasePart
			local slack, bow = 0.15, 0
			local tip = swung(line, chest, dt, step)
			local cast, loose = snared(line, from, chest, now, dt)
			if cast then tip, slack = cast, loose end
			if tip then
				line.Before, line.P = line.P, tip
				line.Long = math.max(Heavy.Hang, (tip - from).Magnitude)
				bow = if cast then 0 else line.Bow * line.Long
			else
				slack = free(line, from, dt)
			end
			local hidden = torso.LocalTransparencyModifier >= 1 -- a talk, a cutscene or the party's hide option has put him away
			local to = line.P
			local count = if hidden then 0 else math.clamp(math.ceil((to - from).Magnitude / Heavy.Link), 2, Heavy.Max)
			for n = 1, math.max(count, line.Shown) do -- the weight first, then back link by link to the hand
				local at = PARKED
				if n <= count then
					local u = 1 - (n - 1) / (count - 1)
					local here = Heavy.point(from, to, u, slack, now, bow)
					if (here - eye).Magnitude >= Heavy.Lens then
						local ahead = Heavy.point(from, to, u + 0.02, slack, now, bow)
						at = if (ahead - here).Magnitude > 1e-3 then CFrame.lookAt(here, ahead) else CFrame.new(here)
						if n % 2 == 1 then at *= CROSSWISE end
					end
				end
				put(line.Parts[n], at)
			end
			line.Shown = count
			local grip = line.Grip -- its own place, not the fist's: a fallen man has let go of it (FallenArms)
			local butt = if grip then grip.CFrame:PointToWorldSpace(Vector3.new(0, 0, 1)) else right.CFrame:PointToWorldSpace(Vector3.new(0, 0, 0.2)) -- the grip's end
			local sag = math.sqrt(math.max(0, HANDS_LENGTH ^ 2 - (from - butt).Magnitude ^ 2)) * 0.4
			for n = 1, Heavy.Hands do
				local k = (n - 0.5) / Heavy.Hands
				local here = between(butt, from, k, sag, torso.CFrame)
				local at = if hidden or (here - eye).Magnitude < Heavy.Lens then PARKED else CFrame.lookAt(here, between(butt, from, k + 0.03, sag, torso.CFrame))
				put(line.Parts[Heavy.Max + n], if n % 2 == 1 then at * CROSSWISE else at)
			end
		end
		if #parts > 0 then Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
	end)
	return function()
		offCue()
		stepped:Disconnect()
		for id in table.clone(lines) do drop(id) end
	end
end

return Heavy
