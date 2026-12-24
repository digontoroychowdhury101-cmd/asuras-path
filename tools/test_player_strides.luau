--!nonstrict
-- The player's own walk, run and sprint on the ground: the real FighterAnimations, ActorPose and AnimationCatalog play the
-- real clips (tools/animation/locomotion/keys.luau) on a moving body, and the planted toes are measured in the world.
-- Checked at the game's speeds (CombatSettings.Movement), in every direction against the facing, through a turn, a
-- start, a stop, a jump and at 30 and 60 frames a second. Offline behaviour: Studio and feel are separate.
-- Run from the project root: python3 tools/lune_compat.py tools/test_player_strides.luau (also in --all)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any
local task = require("@lune/task")
local Combat = require("../src/simulation/CombatRules")
local Timing = require("../src/simulation/AnimationTiming")
local Foot = require("../src/simulation/FootStep")
local Settings = require("../src/shared/CombatSettings")
local Trajectories = require("../src/shared/StrikeTrajectories")
local Catalog = require("../src/shared/AnimationCatalog")
local Keys = require("./animation/locomotion/keys")

local V3, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local passed, failed = 0, 0
local function check(name: string, ok: any, detail: any?)
	if ok then passed += 1 else failed += 1; print("FAIL  " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else "")) end
end

local clock = 100
local quiet = { Connect = function() return { Disconnect = function() end } end }
local function finder(t)
	return setmetatable(t, { __index = { WaitForChild = function(self, n) return rawget(self, n) end } })
end
local reviewed = true
local player = { UserId = 1, CharacterAdded = quiet, GetAttributeChangedSignal = function() return quiet end,
	GetAttribute = function(_, name)
		-- A foe's gait stands in the player's own walk and run: what is checked is the code that plays them.
		local key = string.match(name, "^AsuraAnimReview_Player%.(%w+)$") or string.match(name, "^AsuraAnimReview_CorruptWanderingMonk[%._](%w+)$")
		return if key and reviewed then "test://" .. key else nil
	end }
local floorAt = function(_x, _z) return 0 end
local Workspace = { GetServerTimeNow = function() return clock end, GetAttribute = function() return nil end,
	Raycast = function(_, origin, direction)
		local y = floorAt(origin.X, origin.Z)
		return if y and y <= origin.Y and y >= origin.Y + direction.Y then { Position = V3.new(origin.X, y, origin.Z) } else nil
	end }
local shared = finder({
	Simulation = finder({ CombatRules = Combat, LocalPrediction = require("../src/simulation/LocalPrediction"), AnimationTiming = Timing, FootStep = Foot,
		WeaponSchema = require("../src/simulation/WeaponSchema"), MoveSchema = require("../src/simulation/MoveSchema") }),
	Shared = finder({ AnimationCatalog = Catalog, WorldDefinitions = { Mobs = {} }, BossBodies = require("../src/shared/BossBodies"), StrikeTrajectories = Trajectories, CombatSettings = Settings,
		EffectsPreference = { reducedMotion = function() return false end }, SfxCues = require("../src/shared/SfxCues") }),
})
local services = { Players = { LocalPlayer = player, GetPlayerFromCharacter = function() return nil end }, Workspace = Workspace,
	ReplicatedStorage = finder({ AsurasPath = shared }), RunService = { IsStudio = function() return true end } }
local function load(path, script)
	return luau.load(fs.readFile(path), { debugName = path, environment = {
		game = { GetService = function(_, n) return assert(services[n], n) end }, os = { clock = function() return clock end },
		task = { spawn = function() end, delay = task.delay }, Vector3 = V3, CFrame = CF, Enum = Enum, warn = function() end, script = script,
		Instance = { new = function() return { AnimationId = "", Destroy = function() end } end }, require = function(m) return m end,
		RaycastParams = { new = function() return {} end }, workspace = Workspace } })()
end
local ActorPose = load("src/client/Controllers/ActorPose.luau")
local Fighter = load("src/client/Controllers/FighterAnimations.luau", { Parent = { PlaybackScale = load("src/client/Controllers/PlaybackScale.luau"), ActorPose = ActorPose } })

-- The template R15 rig (tools/animation/general_zhao/rig.py).
local RIG = {
	{ "LowerTorso", "Root", { 0, -1, 0 }, { 0, -0.2, 0 } }, { "UpperTorso", "Waist", { 0, 0.2, 0 }, { 0, -0.849, 0 } }, { "Head", "Neck", { 0, 0.849, 0 }, { 0, -0.5758, 0 } },
	{ "RightUpperArm", "RightShoulder", { 0.9716, 0.5975, 0 }, { -0.5005, 0.4189, 0 } }, { "RightLowerArm", "RightElbow", { 0, -0.355, 0 }, { 0, 0.2747, 0 } }, { "RightHand", "RightWrist", { 0, -0.5322, 0 }, { 0, 0.1316, 0 } },
	{ "LeftUpperArm", "LeftShoulder", { -0.9716, 0.5975, 0 }, { 0.5005, 0.4189, 0 } }, { "LeftLowerArm", "LeftElbow", { 0, -0.355, 0 }, { 0, 0.2747, 0 } }, { "LeftHand", "LeftWrist", { 0, -0.5322, 0 }, { 0, 0.1316, 0 } },
	{ "RightUpperLeg", "RightHip", { 0.5, -0.2, 0 }, { 0, 0.4714, 0 } }, { "RightLowerLeg", "RightKnee", { 0, -0.4493, 0 }, { 0, 0.4133, 0 } }, { "RightFoot", "RightAnkle", { 0, -0.5965, 0 }, { 0, 0.106, 0 } },
	{ "LeftUpperLeg", "LeftHip", { -0.5, -0.2, 0 }, { 0, 0.4714, 0 } }, { "LeftLowerLeg", "LeftKnee", { 0, -0.4493, 0 }, { 0, 0.4133, 0 } }, { "LeftFoot", "LeftAnkle", { 0, -0.5965, 0 }, { 0, 0.106, 0 } },
}
local LENGTHS = { Walk = Keys.Walk.Length, Run = Keys.Run.Length, Sprint = Keys.Sprint.Length, Fall = Keys.Fall.Length, Slide = Keys.Slide.Length, Stop = 0.5, Jump = 0.27, Land = 0.44 }
local HIP = 3.1924

local function newTrack(id)
	local key = string.match(id, "^test://(%w+)$")
	local position = 0
	local t = { Id = id, Key = key, IsPlaying = false, Length = LENGTHS[key or ""] or 1, Speed = 1, Looped = false }
	function t:Play() self.IsPlaying = true; self.Plays = (self.Plays or 0) + 1; position = 0; self.Speed = 1 end
	function t:Stop() self.IsPlaying = false end
	function t:Destroy() end
	function t:AdjustSpeed(speed) self.Speed = speed end
	function t:Advance(dt)
		if self.IsPlaying then
			position += self.Speed * dt
			if self.Looped then position %= self.Length elseif position >= self.Length then position, self.IsPlaying = self.Length, false end
		end
	end
	return setmetatable(t, { __index = function(_, k) return if k == "TimePosition" then position else nil end,
		__newindex = function(self, k, v) if k == "TimePosition" then position = v else rawset(self, k, v) end end })
end

local function scene(definition)
	local parts, motors = {}, {}
	for _, row in RIG do
		local motor = { C0 = CF.new(table.unpack(row[3])), C1 = CF.new(table.unpack(row[4])), Transform = CF.identity, IsA = function(_, c) return c == "Motor6D" end }
		local part = { Name = row[1], Size = V3.new(1, if string.find(row[1], "Foot") then 0.312 else 1, 1), IsA = function(_, c) return c == "BasePart" end, FindFirstChild = function(_, n) return if n == row[2] then motor else nil end }
		motor.Parent, parts[row[1]], motors[row[2]] = part, part, motor
	end
	local attrs = { AsuraDefinition = definition }
	local tracks = {}
	local animator = { AnimationPlayed = quiet, GetPlayingAnimationTracks = function() return {} end, LoadAnimation = function(_, a)
		local t = newTrack(a.AnimationId); table.insert(tracks, t); return t end }
	local humanoid = { RigType = Enum.HumanoidRigType.R15, State = Enum.HumanoidStateType.Running, FindFirstChildOfClass = function() return animator end }
	function humanoid:GetState() return self.State end
	local model = { Parent = {}, Name = "Fighter", GetAttribute = function(_, n) return attrs[n] end, SetAttribute = function(_, n, v) attrs[n] = v end,
		FindFirstChild = function(_, n) return parts[n] end, FindFirstChildOfClass = function(_, n) return if n == "Humanoid" then humanoid else nil end, GetScale = function() return 1 end }
	local root = { CFrame = CF.new(0, HIP, 0), Position = V3.new(0, HIP, 0), AssemblyLinearVelocity = V3.zero, Size = V3.new(2, 2, 1) }
	local fighter = Combat.new(1, "Jian", clock)
	local entity = { Id = 1, Model = model, Root = root, Humanoid = humanoid, Boss = false, UpdatedAt = clock, Age = 0,
		Snapshot = Combat.unpackString(Combat.packString(fighter, clock, nil, 2, clock)) }
	local state = { Entities = { entity }, LocalId = 1, Own = function() return entity end, Presented = function() return nil end }
	local animations = Fighter.new(state)
	local s = { Root = root, Motors = motors, Humanoid = humanoid, Attrs = attrs, Tracks = tracks, Animations = animations, Actor = nil }
	local function shown()
		for _, t in tracks do if t.Key and t.IsPlaying then return t end end
		return nil
	end
	s.Shown = shown
	function s.World(name)
		local c = root.CFrame
		for _, joint in name do local m = motors[joint]; c = c * m.C0 * m.Transform * m.C1:Inverse() end
		return c
	end
	-- One client frame: playback, the clip's pose on the joints, the pose writer; then physics carries the root on.
	function s.Frame(dt, velocity, yawRate)
		root.AssemblyLinearVelocity = velocity
		animations:Update(dt)
		for _, t in tracks do t:Advance(dt) end
		local t = shown()
		local clip = t and Keys[t.Key]
		if clip then
			local x = math.clamp(t.TimePosition / clip.Length, 0, 1) * (#clip.Frames - 1)
			local i = math.min(math.floor(x), #clip.Frames - 2)
			local a, b = clip.Frames[i + 1], clip.Frames[i + 2]
			for joint, motor in motors do
				local function turn(f) local v = V3.new(table.unpack(f[joint])); return if v.Magnitude > 1e-6 then CF.fromAxisAngle(v.Unit, v.Magnitude) else CF.identity end
				local at = if joint == "Root" then V3.new(table.unpack(a.P)):Lerp(V3.new(table.unpack(b.P)), x - i) else V3.zero
				motor.Transform = CF.new(at) * turn(a):Lerp(turn(b), x - i)
			end
		end
		animations:PostAnimate(dt)
		s.Actor = s.Actor or animations.Actors[model]
		local at = root.Position + velocity * dt
		local yaw = CF.Angles(0, (yawRate or 0) * dt, 0)
		root.CFrame = CF.new(at) * yaw * (root.CFrame - root.CFrame.Position)
		root.Position = at
		clock += dt
	end
	return s
end

local CHAIN = { Left = { "Root", "LeftHip", "LeftKnee", "LeftAnkle" }, Right = { "Root", "RightHip", "RightKnee", "RightAnkle" } }
-- Runs a body and measures from the drawn feet alone, never from the pose code's own idea of which foot is planted: a foot
-- is down while its sole is within DOWN of the floor. The most a toe travels while down (studs; a foot lands still moving,
-- so its first frame down is the start), landings a second, the share of the time in flight, the deepest a sole goes under.
local DOWN = 0.05
local function travel(s, seconds, dt, motion, settle)
	local r = { Slide = 0, Steps = 0, Air = 0, Deep = 0, Frames = 0, Chest = 0, Hips = 0 }
	local held, was = {}, {}
	local t = 0
	while t < seconds do
		local velocity, yawRate = motion(t)
		s.Frame(dt, velocity, yawRate)
		t += dt
		local pose = s.Actor.Pose
		-- Physics has moved the root since the write, which led it by that motion: the feet are read where they are drawn.
		local air = 0
		for side, chain in CHAIN do
			local foot = s.World(chain)
			local toe = foot * V3.new(0, -0.156, -0.5)
			local heel = foot * V3.new(0, -0.156, 0.5)
			local swinging = math.min(toe.Y - floorAt(toe.X, toe.Z), heel.Y - floorAt(heel.X, heel.Z)) > DOWN
			if t > (settle or 0.6) then
				if not swinging then
					if held[side] and not was[side] then
						r.Slide = math.max(r.Slide, math.sqrt((toe.X - held[side].X) ^ 2 + (toe.Z - held[side].Z) ^ 2))
					else
						held[side] = toe
						r.Steps += 1
					end
					r.Deep = math.max(r.Deep, floorAt(toe.X, toe.Z) - toe.Y)
				else
					held[side] = nil
					air += 1
				end
			end
			was[side] = swinging
		end
		if t > (settle or 0.6) then
			r.Frames += 1
			if air == 2 then r.Air += 1 end
			r.Hips = math.max(r.Hips, math.abs(pose.Hips))
			local look = s.Root.CFrame:VectorToObjectSpace(s.World({ "Root", "Waist" }).LookVector)
			r.Chest += math.deg(math.atan2(-look.X, -look.Z))
		end
	end
	r.Steps /= seconds - (settle or 0.6)
	r.Air /= r.Frames
	r.Chest /= r.Frames
	r.Excess = s.Actor.Pose.Stats.Excess
	return r
end
local function line(vx, vz) return function() return V3.new(vx, 0, vz), 0 end end

check("the run was drawn for the game's walk speed", Catalog.Strides[2].Speed == Settings.Movement.WalkSpeed)
check("the sprint was drawn for the game's sprint speed", math.abs(Catalog.Strides[3].Speed - Settings.Movement.SprintSpeed) < 1e-6)
local author = fs.readFile("tools/animation/locomotion/locomotion.py")
for _, cycle in Catalog.Strides do
	local speed, duty = string.match(author, '"' .. cycle.Key .. '": dict%(speed=([%d%.]+), length=[^,]+, duty=([%d%.]+)')
	check(cycle.Key .. ": the catalogue's speed and plant match the clip's", math.abs(tonumber(speed) - cycle.Speed) < 1e-6 and tonumber(duty) == cycle.Duty)
end

local verbose = true -- the numbers are the evidence: LUNE_COMPAT_VERBOSE=1 shows them
for _, fps in { 60, 30 } do
	for _, case in { { "a slow walk", 5, "Walk" }, { "guarded walk", 11.2, "Walk" }, { "run", 22.4, "Run" }, { "heavy weapon's run", 19, "Run" }, { "sprint", 33.6, "Sprint" } } do
		local s = scene()
		local r = travel(s, 3, 1 / fps, line(0, -case[2]))
		local name = string.format("%s at %.1f studs/s, %d fps", case[1], case[2], fps)
		if verbose then print(string.format("%-46s slide %.3f  steps %.1f/s  flight %2d%%  sunk %.3f  leg over %.3f", name, r.Slide, r.Steps, r.Air * 100, r.Deep, r.Excess)) end
		check(name .. ": plays the " .. case[3], s.Shown() and s.Shown().Key == case[3], s.Shown() and s.Shown().Key)
		check(name .. ": a planted toe stays where it landed", r.Slide < 0.12, r.Slide)
		check(name .. ": steps at a stride's pace, not a patter", r.Steps > 2.5 and r.Steps < 6.6, r.Steps)
		check(name .. ": no sole under the floor", r.Deep < 0.08, r.Deep)
	end
end
-- Locked on: the body faces its foe and travels any way.
for _, case in { { "left", -1, 0 }, { "right", 1, 0 }, { "back", 0, 1 }, { "forward left", -0.7071, -0.7071 }, { "back right", 0.7071, 0.7071 } } do
	for _, speed in { 11.2, 22.4 } do
		local s = scene()
		local r = travel(s, 3, 1 / 60, line(case[2] * speed, case[3] * speed))
		local name = string.format("locked on, %s at %.1f", case[1], speed)
		if verbose then print(string.format("%-46s slide %.3f  steps %.1f/s  hips %.0f deg  chest %.0f deg  leg over %.3f", name, r.Slide, r.Steps, math.deg(r.Hips), r.Chest, r.Excess)) end
		check(name .. ": a planted toe stays where it landed", r.Slide < 0.12, r.Slide)
		check(name .. ": the chest stays on the foe", math.abs(r.Chest) < 14, r.Chest)
		check(name .. ": the legs run backward only when backing away", (s.Actor.Back == true) == (case[3] > 0.3))
	end
end
do -- A limp: the right foot has its own plant (AnimationCatalog Gaits Hurt). Tried on the player's walk, whose right foot is
	-- down from 0.5 to 0.97 of the cycle, so the shorter plant given to it here lies inside that.
	local s = scene()
	for _ = 1, 60 do s.Frame(1 / 60, V3.new(0, 0, -6)) end
	local pose = s.Actor.Pose
	local plain, held, frames = pose.SetStride, { Left = 0, Right = 0 }, 0
	local short = { From = 0.58, Duty = 0.25 }
	pose.SetStride = function(p, stride)
		if stride then stride.Right = short end
		plain(p, stride)
	end
	for _ = 1, 2400 do
		s.Frame(1 / 60, V3.new(0, 0, -6))
		frames += 1
		for side in held do if not pose.Plant[side].Swinging then held[side] += 1 end end
	end
	local left, right = held.Left / frames, held.Right / frames
	if verbose then print(string.format("a limp: the left foot is down %d%% of the time, the right %d%%", left * 100, right * 100)) end
	-- ActorPose's TOUCH: a foot coming down holds its spot 0.05 of the cycle before its plant.
	check("a limp keeps each foot down for its own time", math.abs(left - 0.52) < 0.02 and math.abs(right - short.Duty - 0.05) < 0.02, left .. " " .. right)
end
do -- A running turn: 180 degrees in half a second, the body leaning into it.
	local s = scene()
	local yaw = 0
	local lean = 0
	local r = travel(s, 1.6, 1 / 60, function(t)
		local rate = if t > 0.8 and t < 1.3 then math.pi / 0.5 else 0
		yaw += rate / 60
		if s.Actor and t > 0.9 and t < 1.3 then lean = math.max(lean, s.Actor.Pose.LeanZ) end
		return V3.new(-math.sin(yaw) * 22.4, 0, -math.cos(yaw) * 22.4), rate
	end)
	if verbose then print(string.format("turning left: slide %.3f, leans %.1f degrees into it", r.Slide, math.deg(lean))) end
	check("a hard running turn: a planted toe holds", r.Slide < 0.2, r.Slide)
	check("a left turn leans the body left", math.deg(lean) > 5, math.deg(lean))
end
do -- The first steps out of a stand: the foot left behind steps, it does not drag.
	local r = travel(scene(), 1, 1 / 60, line(0, -22.4), 0)
	check("starting to run drags no foot", r.Slide < 0.12, r.Slide)
	check("starting to run puts no sole under the floor", r.Deep < 0.08, r.Deep)
end
-- On a slope a planted foot stays on the ground it landed on while the body climbs or drops past it.
for _, case in { { "15 degrees up", 15 }, { "25 degrees up", 25 }, { "15 degrees down", -15 }, { "25 degrees down", -25 } } do
	for _, speed in { 11.2, 22.4 } do
		local grade = math.tan(math.rad(case[2]))
		floorAt = function(_x, z) return -z * grade end
		local s = scene()
		local high, low = 0, 0
		for frame = 1, 120 do
			s.Frame(1 / 60, V3.new(0, speed * grade, -speed))
			for side, chain in CHAIN do
				if frame > 40 and not s.Actor.Pose.Plant[side].Swinging then
					local foot = s.World(chain)
					local toe, heel = foot * V3.new(0, -0.156, -0.5), foot * V3.new(0, -0.156, 0.5)
					local gap = math.min(toe.Y - floorAt(toe.X, toe.Z), heel.Y - floorAt(heel.X, heel.Z))
					high, low = math.max(high, gap), math.min(low, gap)
				end
			end
		end
		local name = string.format("%s at %.1f", case[1], speed)
		if verbose then print(string.format("%-46s planted sole %.2f to %.2f off the ground", name, low, high)) end
		-- The foot stays level, so on a slope one end stands off the ground by up to half its length times the grade.
		local allowed = 0.2 + 0.5 * math.abs(grade)
		check(name .. ": planted feet neither float nor sink", high < allowed and low > -allowed, string.format("%.2f to %.2f", low, high))
	end
end
floorAt = function() return 0 end
do -- A foe's root arrives in steps (11 to 26 a second in Studio) at a pace near the line between its walk and its run.
	for _, rate in { 11.5, 20, 25.6 } do
		local s = scene("CorruptWanderingMonk")
		local at, shownAt, due, swaps, was = 0, 0, 0, 0, nil
		for frame = 1, 240 do
			at -= 8 / 60
			due += rate / 60
			if due >= 1 then due -= 1; shownAt = at end
			s.Root.CFrame, s.Root.Position = CF.new(0, HIP, shownAt), V3.new(0, HIP, shownAt)
			s.Frame(1 / 60, V3.zero)
			local key = s.Shown() and s.Shown().Key
			if was and key ~= was then swaps += 1 end
			was = key
		end
		if verbose then print(string.format("a foe at 8 studs/s, %.1f updates/s: %d changes of cycle in 4 s", rate, swaps)) end
		check("a foe's gait plays", was == "Walk" or was == "Run", was)
		check(string.format("a foe's stepped root (%.1f/s) does not flicker its walk and run", rate), swaps <= 3, swaps)
	end
end
-- Changes of motion: no foot and no hip may jump in one frame. The fake clips cut where the engine fades, so the limit is on
-- the feet the pose code writes and on its own turn of the hips.
for _, case in {
	{ "sidestep into backing off", { -11.2, 0 }, { -8, 8 } },
	{ "sidestep into going forward", { 11.2, 0 }, { 0, -11.2 } },
	{ "backing off into forward", { 0, 11.2 }, { 0, -11.2 } },
	{ "a long run into a swing", { 0, -22.4 }, { 0, -6 }, "swing" },
	{ "a sidestep into a jump", { -22.4, 0 }, { -22.4, 0 }, "jump" },
} do
	local s = scene()
	for _ = 1, 100 do s.Frame(1 / 60, V3.new(case[2][1], 0, case[2][2])) end
	local pose = s.Actor.Pose
	local toe, turn = 0, 0
	local function feet() local r = {}; for _, side in { "Left", "Right" } do r[side] = V3.new(pose.Plant[side].X, pose.Plant[side].Y, pose.Plant[side].Z) end; return r end
	local was, hips = feet(), pose.Hips
	local plain = pose.SetStride
	if case[4] == "swing" then pose.SetStride = function(p) plain(p, nil) end end
	if case[4] == "jump" then s.Humanoid.State = Enum.HumanoidStateType.Jumping end
	for frame = 1, 20 do
		s.Frame(1 / 60, V3.new(case[3][1], if case[4] == "jump" then 53 - frame * 3.3 else 0, case[3][2]))
		local now = feet()
		if case[4] ~= "jump" then
			for side, at in now do toe = math.max(toe, (at - was[side]).Magnitude) end
		end
		local shown = if case[4] == "jump" then pose.Hips * pose.Weight else pose.Hips
		turn = math.max(turn, math.deg(math.abs(shown - hips)))
		was, hips = now, shown
	end
	if verbose then print(string.format("%-46s a foot moves %.2f studs at most in a frame, the hips turn %.0f degrees", case[1], toe, turn)) end
	check(case[1] .. ": no foot jumps", toe < 1, toe)
	check(case[1] .. ": the hips do not snap", turn < 16, turn)
end
do -- A brake spread over a few frames still reads as a stop, at any frame rate.
	for _, fps in { 30, 60, 144 } do
		for _, over in { 0.05, 0.1 } do
			local s = scene()
			for _ = 1, fps do s.Frame(1 / fps, V3.new(0, 0, -22.4)) end
			local stopped = false
			for frame = 1, math.floor(0.3 * fps) do
				s.Frame(1 / fps, V3.new(0, 0, -22.4 * math.max(0, 1 - frame / fps / over)))
				stopped = stopped or (s.Shown() ~= nil and s.Shown().Key == "Stop")
			end
			check(string.format("a brake over %.2f s at %d fps plays the stop", over, fps), stopped)
		end
	end
end
do -- Start, then stop from a run.
	local s = scene()
	for _ = 1, 30 do s.Frame(1 / 60, V3.zero) end
	check("standing plays no body clip", s.Shown() == nil)
	local lean = 0
	for _ = 1, 15 do s.Frame(1 / 60, V3.new(0, 0, -22.4)); lean = math.min(lean, math.deg(s.Actor.Pose.LeanX)) end
	check("a start leans forward", lean < -4, lean)
	for _ = 1, 30 do s.Frame(1 / 60, V3.new(0, 0, -22.4)) end
	s.Frame(1 / 60, V3.zero)
	check("a stop from a run brakes", s.Shown() and s.Shown().Key == "Stop")
	for _ = 1, 40 do s.Frame(1 / 60, V3.zero) end
	check("and settles into the stance, once", s.Shown() == nil)
	for _ = 1, 30 do s.Frame(1 / 60, V3.new(0, 0, -6)) end
	s.Frame(1 / 60, V3.zero)
	check("a stop from a walk settles, from after the hard lean", s.Shown() and s.Shown().Key == "Stop" and s.Shown().TimePosition >= 0.22)
	local carry = Catalog.weapon("Jian", "Move").Custom
	local function carried() for _, t in s.Tracks do if t.Id == carry then return t.IsPlaying end end; return false end
	check("the brake's own arms bring the sword round, not the trailing carry", not carried())
	for _ = 1, 30 do s.Frame(1 / 60, V3.zero) end
	check("then he stands", s.Shown() == nil)
	for _ = 1, 30 do s.Frame(1 / 60, V3.new(0, 0, -22.4)) end
	check("running again the blade trails", carried())
end
do -- Jump on the spot and land; then jump again in the air; then step off a kerb.
	local s = scene()
	local function leap(seconds, up)
		local v = up
		for _ = 1, math.floor(seconds * 60) do s.Frame(1 / 60, V3.new(0, v, 0)); v -= 196.2 / 60 end
		return v
	end
	for _ = 1, 10 do s.Frame(1 / 60, V3.zero) end
	s.Humanoid.State = Enum.HumanoidStateType.Jumping
	leap(0.1, 53)
	check("a jump plays the take-off", s.Shown() and s.Shown().Key == "Jump")
	s.Humanoid.State = Enum.HumanoidStateType.Freefall
	leap(0.12, 53 - 19.6)
	check("still rising: still the take-off", s.Shown() and s.Shown().Key == "Jump")
	s.Frame(1 / 60, V3.new(0, 50, 0))
	check("a second jump throws again from the start", s.Shown() and s.Shown().Key == "Jump" and s.Shown().TimePosition < 0.05)
	leap(0.3, -5)
	check("falling plays the fall", s.Shown() and s.Shown().Key == "Fall")
	s.Humanoid.State = Enum.HumanoidStateType.Running
	s.Root.CFrame, s.Root.Position = CF.new(0, HIP, 0), V3.new(0, HIP, 0)
	s.Frame(1 / 60, V3.zero)
	check("landing on the spot plays the landing", s.Shown() and s.Shown().Key == "Land")
	local drop = 0
	for _ = 1, 40 do s.Frame(1 / 60, V3.zero); drop = math.max(drop, s.Actor.Pose.Drop) end
	check("a landing drives the hips down", drop > 0.2 and drop < 0.8, drop)
	check("and ends in the stance", s.Shown() == nil)
	for _ = 1, 20 do s.Frame(1 / 60, V3.new(0, 0, -22.4)) end
	s.Humanoid.State = Enum.HumanoidStateType.Freefall
	for _ = 1, 4 do s.Frame(1 / 60, V3.new(0, -6, -22.4)) end
	check("a kerb is not a fall: the run goes on", s.Shown() and s.Shown().Key == "Run", s.Shown() and s.Shown().Key)
	s.Humanoid.State = Enum.HumanoidStateType.Running
	s.Attrs.AsuraMoving = "Sliding"
	s.Frame(1 / 60, V3.new(0, 0, -45))
	check("a slide shows the slide, not a sprint", s.Shown() and s.Shown().Key == "Slide")
	s.Attrs.AsuraMoving = nil
end
do -- A slide up and down the lobby's stairs (film of save 839: going up, his legs were gone in the steps).
	local s = scene()
	local flat = floorAt
	local rise = 0
	floorAt = function(_x, z) return math.floor(-z / 1.5) * rise end
	local function deepest(up)
		rise = up
		s.Attrs.AsuraMoving = "Sliding"
		local worst = 0
		for i = 1, 90 do
			local z = s.Root.Position.Z
			local at = V3.new(0, HIP - 0.6 + (-z / 1.5 - 0.5) * rise, z) -- his root rides the line of the steps, lowered as MovementController lowers it
			s.Root.CFrame, s.Root.Position = CF.new(at), at
			s.Frame(1 / 60, V3.new(0, 0, -40))
			local back = V3.new(0, 0, 40 / 60) -- physics has moved the root since the write
			if i > 40 then
				for _, chain in CHAIN do
					local foot = s.World(chain)
					local toe = foot * V3.new(0, -0.156, -0.5) + back
					worst = math.max(worst, floorAt(0, toe.Z) - toe.Y)
				end
			end
		end
		return worst
	end
	local level, up, down = deepest(0), deepest(0.8), deepest(-0.8)
	print(string.format("a slide's toes under the ground: level %.2f, up the stairs %.2f, down them %.2f studs", level, up, down))
	check("a slide up the stairs lies along them", up < level + 0.5, up)
	check("and down them no deeper than level feet would", down < 0.4, down)
	check("the body is level again on level ground", (function() deepest(0); return s.Actor.Pose.Tilt == 0 end)(), s.Actor.Pose.Tilt)
	floorAt = flat
end
do -- Wet ground carries him on after a sprint (MovementController marks it): he brakes at once and his feet glide with him.
	local s = scene()
	for _ = 1, 60 do s.Frame(1 / 60, V3.new(0, 0, -33.6)) end
	s.Attrs.AsuraSlipping = true
	local shown, speed = {}, 33.6
	for i = 1, 16 do
		s.Frame(1 / 60, V3.new(0, 0, -speed))
		speed *= math.exp(-1 / 60 / 0.075)
		shown[i] = s.Shown() and s.Shown().Key
	end
	check("a slip shows the brake from its first frame, no other gait", #shown == 16 and table.concat(shown) == string.rep("Stop", 16), table.concat(shown, " "))
	check("and the ground holds no foot meanwhile", s.Actor.Pose.Weight == 0, s.Actor.Pose.Weight)
	s.Attrs.AsuraSlipping = nil
	for _ = 1, 12 do s.Frame(1 / 60, V3.zero) end
	check("standing again, it does", s.Actor.Pose.Weight == 1, s.Actor.Pose.Weight)
	for _ = 1, 40 do s.Frame(1 / 60, V3.zero) end
	check("and the brake is not played twice", s.Shown() == nil)
	-- Cut short at an edge: he is still quick, but nobody steers him, so he goes on braking instead of running a few steps.
	s = scene()
	for _ = 1, 60 do s.Frame(1 / 60, V3.new(0, 0, -33.6)) end
	player.Character, s.Humanoid.MoveDirection = s.Actor.Model, V3.zero
	s.Attrs.AsuraSlipping = true
	for _ = 1, 3 do s.Frame(1 / 60, V3.new(0, 0, -24)) end
	s.Attrs.AsuraSlipping = nil
	local seen = ""
	for i = 1, 8 do
		s.Frame(1 / 60, V3.new(0, 0, -math.max(20 - i * 4, 0)))
		seen ..= s.Shown() and s.Shown().Key or "none"
	end
	check("a slip cut short stays a brake", seen == string.rep("Stop", 8), seen)
	s.Humanoid.MoveDirection = V3.new(0, 0, -1)
	for _ = 1, 6 do s.Frame(1 / 60, V3.new(0, 0, -22.4)) end
	check("and steering again runs at once", s.Shown() and s.Shown().Key == "Run", s.Shown() and s.Shown().Key)
	player.Character = nil
end
do -- Without the clips: the stock movement, on its own legs at a run, and FootStep's steps below it.
	reviewed = false
	for _, slot in Catalog.Player do slot.Custom = nil end
	local s = scene()
	for _ = 1, 40 do s.Frame(1 / 60, V3.new(0, 0, -22.4)) end
	check("without the clips no body layer plays", s.Actor.Body == nil and s.Actor.Stride == nil)
	-- Roblox's own run (a plain swing of the legs here): its legs are left alone and its steps are heard.
	local heard = 0
	local hook = ActorPose.OnPlant
	ActorPose.OnPlant = function() heard += 1 end
	local free, wrong = true, 0
	for i = 1, 60 do
		local swing = 0.7 * math.sin(i / 60 * 2 * math.pi * 2)
		s.Motors.LeftHip.Transform, s.Motors.RightHip.Transform = CF.Angles(swing, 0, 0), CF.Angles(-swing, 0, 0)
		s.Motors.LeftKnee.Transform, s.Motors.RightKnee.Transform = CF.Angles(-math.max(swing, 0), 0, 0), CF.Angles(-math.max(-swing, 0), 0, 0)
		local hip = s.Motors.LeftHip.Transform
		s.Frame(1 / 60, V3.new(0, 0, -22.4))
		free = free and s.Motors.LeftHip.Transform == hip
	end
	check("without the clips the stock run keeps its own legs", free and s.Actor.Pose.Weight == 0)
	check("and every step of it is heard once", heard >= 3 and heard <= 5, heard)
	-- The lean into the run stays, and comes and goes without a tick.
	local function lean() return -math.asin(s.Motors.Root.Transform.LookVector.Y) end
	check("the stock run leans into its travel", lean() > math.rad(7), math.deg(lean()))
	local was, tick = lean(), 0
	for i = 1, 90 do
		s.Motors.Root.Transform = CF.identity
		s.Frame(1 / 60, if i > 45 then V3.new(0, 0, -22.4) else V3.zero)
		tick, was = math.max(tick, math.abs(lean() - was)), lean()
	end
	check("no tick as it stops and starts", tick < math.rad(2.2), math.deg(tick))
	local flips, last = 0, s.Actor.Pose.Stock
	for i = 1, 60 do
		s.Frame(1 / 60, V3.new(0, 0, if i % 6 < 3 then -7.6 else -8.4))
		if s.Actor.Pose.Stock ~= last then flips, last = flips + 1, s.Actor.Pose.Stock end
	end
	check("a speed near the line does not flicker between two walks", flips <= 1, flips)
	for _ = 1, 20 do s.Frame(1 / 60, V3.new(0, 0, -22.4)) end
	local clip = { IsPlaying = true, Looped = false, Length = 1, TimePosition = 0, Speed = 1, AdjustSpeed = function() end, Stop = function() end, IsA = function() return true end }
	s.Actor.Action, s.Actor.ActionKey = clip, "Equip"
	for _ = 1, 8 do s.Frame(1 / 60, V3.new(0, 0, -22.4)) end
	check("a sword drawn on the run leaves the run its legs", s.Actor.Pose.Stock == true and s.Actor.Action == nil)
	s.Actor.Action, s.Actor.ActionKey, s.Actor.Attack, clip.TimePosition = clip, "Light1", true, 0.9 -- the end of a swing, still on the body
	was, tick = lean(), 0
	s.Actor.Pose:Transition()
	for _ = 1, 8 do
		s.Motors.Root.Transform = CF.identity
		s.Frame(1 / 60, V3.new(0, 0, -22.4))
		tick, was = math.max(tick, lean() - was), lean()
	end
	check("a cut pressed on the run never leans it further", tick < math.rad(0.1), math.deg(tick))
	check("a cut pressed on the run plants its feet at once", s.Actor.Pose.Stock == false and s.Actor.Pose.Weight == 1)
	s.Actor.Action, s.Actor.ActionKey, s.Actor.Attack = nil, nil, nil
	for _ = 1, 40 do s.Frame(1 / 60, V3.new(22.4, 0, 0)) end
	check("a sideways run, which the stock one lacks, is still stepped", s.Actor.Pose.Weight == 1)
	for _ = 1, 40 do s.Frame(1 / 60, V3.new(0, 0, -5)) end
	check("a slow walk is still stepped", s.Actor.Pose.Weight == 1)
	s.Humanoid.State = Enum.HumanoidStateType.Jumping
	for _ = 1, 8 do s.Frame(1 / 60, V3.zero) end
	check("in the air no foot reaches for the floor", s.Actor.Pose.Weight == 0)
	s.Humanoid.State = Enum.HumanoidStateType.Running
	for _ = 1, 8 do s.Frame(1 / 60, V3.zero) end
	check("and the ground takes them back", s.Actor.Pose.Weight == 1)
	ActorPose.OnPlant = hook
	reviewed = true
end
print(string.format("test_player_strides: %d passed, %d failed", passed, failed))
process.exit(if failed == 0 then 0 else 1)
