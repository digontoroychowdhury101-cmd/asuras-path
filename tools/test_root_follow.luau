--!nonstrict
-- NPC and boss bodies drawn smoothly between root updates (perf-lag, 9 Dec 2026; src/client/Controllers/RootFollow.luau).
-- Combat's c19 Studio turn saw server-owned NPC roots arrive in 25 Hz steps (worst 3.7 studs). The body is drawn a little
-- behind the root, on the path through the updates the client received (F1g), through a client-only offset on the joints
-- that hold it to the root. Checks:
--   * Combat's measured patterns (the Titan's 25.6 updates a second with a 21-frame gap, the Digger's irregular gaps up
--     to 23 frames at a varying speed), arrival jitter and an anchored PivotTo lunge draw no frame over twice its expected
--     move, never get ahead of the newest update, and trail the replicated root by a bounded median;
--   * F1s's stand after a move: zero overshoot, and no offset while standing; a slope gives no vertical offset; the
--     replicated velocity is never read; a teleport snaps; a long lag is capped; a turn is spread over frames;
--   * an authored-motion boss's attire welds take the offset on C0 only: no C1 is written, and CreatureMotion's C1 pose
--     does not compound with it;
--   * Motor6D C0, a Weld held on its C1 side and an AnimationConstraint's attachment all take the same offset, so every
--     limb moves with the root and none leaves its socket; the root part itself is never written;
--   * a joint frame changed by someone else becomes the new base, and restore hands the base back;
--   * FighterAnimations hands a body back before a pose writer attaches, and loads without the module in test scenes.
-- Run from the project root: python3 tools/lune_compat.py tools/test_root_follow.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a: number, b: number, eps: number): boolean
	return math.abs(a - b) <= eps
end

local source = fs.readFile("src/client/Controllers/RootFollow.luau")
local env = setmetatable({ CFrame = CFrame, Vector3 = Vector3 }, { __index = _G })
local Follow = luau.load(source, { debugName = "RootFollow", environment = env })()

-- A client at 60 fps watching a server root move along X. `gaps(i)` gives the frames between updates; `speed(t)` the
-- server's speed at time t; `late(i)` how many frames old update i's position is (arrival jitter). Returns, after a
-- warm-up: the worst drawn move per frame against that frame's own expected move; how far the body ever got ahead of the
-- newest update this client had (an overshoot); and the median distance from the body to the replicated root.
local function run(seconds: number, gaps: (number) -> number, speed: (number) -> number, late: ((number) -> number)?)
	local t = Follow.track()
	local dt = 1 / 60
	local x, sentX = 0, 0
	local history = {} -- the server's x by frame, so an update can carry an older position (arrival jitter)
	local nextUpdate, count = 0, 0
	local worstRatio, worstStep, ahead, lastDrawn, lags = 0, 0, 0, nil, {}
	for frame = 0, math.floor(seconds * 60) do
		local now = frame * dt
		local v = speed(now)
		if frame > 0 then
			x += v * dt
		end
		history[frame] = x
		if frame >= nextUpdate then
			count += 1
			local behind = if late then late(count) else 0
			sentX = math.max(sentX, history[math.max(0, frame - behind)])
			nextUpdate = frame + gaps(count)
		end
		local root = CFrame.new(sentX, 3, 0)
		Follow.push(t, now, root)
		local drawn = root * Follow.offset(root, Follow.step(t, now, dt))
		if lastDrawn and frame > 60 then
			local moved = (drawn.Position - lastDrawn.Position).Magnitude
			local expected = math.max(v * dt, 0.05)
			worstRatio = math.max(worstRatio, moved / expected)
			worstStep = math.max(worstStep, moved)
			ahead = math.max(ahead, drawn.Position.X - sentX)
			table.insert(lags, math.abs(drawn.Position.X - sentX))
		end
		lastDrawn = drawn
	end
	table.sort(lags)
	return worstRatio, worstStep, ahead, lags[(#lags + 1) // 2] or 0
end
local function report(name: string, ratio: number, step: number, ahead: number, lag: number)
	print(string.format("  %s: worst frame %.2fx expected (%.3f studs), ahead of the newest update %.4f, median lag %.2f studs", name, ratio, step, ahead, lag))
end
local function expect(name: string, ratio: number, ahead: number, lag: number, lagMax: number)
	check(name .. ": no frame over 2x the expected move", ratio <= 2)
	check(name .. ": never ahead of the newest update", ahead <= 1e-6)
	check(name .. ": median lag behind the replicated root under " .. lagMax .. " studs", lag <= lagMax)
end

-- 1. Combat's c19 Titan: 17 studs/s, updates on every 2nd or 3rd frame (25.6 a second) and one 21-frame gap.
do
	local ratio, step, ahead, lag = run(8, function(i) return if i == 90 then 21 elseif i % 3 == 0 then 3 else 2 end, function() return 17 end)
	report("Titan", ratio, step, ahead, lag)
	expect("Titan", ratio, ahead, lag, 1.2)
end

do
	local ratio, step, ahead, lag = run(8, function(i) return if i % 3 == 0 then 3 else 2 end, function() return 17 end, function(i) return (i * 7) % 3 end)
	report("Titan, 0-2 frames of arrival jitter", ratio, step, ahead, lag)
	expect("Titan jitter", ratio, ahead, lag, 1.5)
end

-- 2. Combat's Digger: speed swinging 8 to 16 studs/s, irregular gaps of 2 to 8 frames and runs of 23.
do
	local seq = { 2, 5, 3, 8, 2, 23, 4, 6, 2, 3, 7, 23, 2, 2, 5 }
	local ratio, step, ahead, lag = run(10, function(i) return seq[(i - 1) % #seq + 1] end, function(now) return 12 + 4 * math.sin(now * 2.1) end)
	report("Digger", ratio, step, ahead, lag)
	-- Its runs of 23 frames without an update cost lag: a body that never guesses past the newest update trails a root
	-- that steps 4 studs at a time by about half a step. The replicated root itself is that far from the server's.
	expect("Digger", ratio, ahead, lag, 3)
end

-- 3. An anchored lunge moved by PivotTo: 40 studs/s at 20 updates a second, jittered.
do
	local ratio, step, ahead, lag = run(3, function(i) return if i % 2 == 0 then 4 else 2 end, function() return 40 end)
	report("anchored lunge", ratio, step, ahead, lag)
	expect("lunge", ratio, ahead, lag, 3)
end

-- 4. A stand after a move (F1s's Titan, Studio 9 Dec): he walks at 11 studs/s with an update every 3rd frame, stops,
-- and stands while only his facing changes about every 0.2 s. The body is never drawn past the root (zero overshoot) and
-- comes to rest on it; while standing its offset is zero. A root climbing a slope keeps its own height.
do
	local t = Follow.track()
	local x, ahead, standing = 0, 0, 0
	for frame = 0, 240 do
		local now = frame / 60
		local walking = frame <= 90
		if walking and frame > 0 then x += 11 / 60 end
		local yaw = if walking then 0 else 0.05 * math.floor((frame - 90) / 12)
		if frame % 3 == 0 or (not walking and (frame - 90) % 12 == 0) then
			Follow.push(t, now, CFrame.new(x, 3, 0) * CFrame.Angles(0, yaw, 0))
		end
		local root = (t.Last :: any)
		local drawn = Follow.step(t, now, 1 / 60) :: any
		ahead = math.max(ahead, drawn.Position.X - root.Position.X)
		if frame > 110 then standing = math.max(standing, Follow.offset(root, drawn).Position.Magnitude) end
	end
	check("stand after a move: zero overshoot (" .. string.format("%.6f", ahead) .. ")", ahead <= 1e-6)
	check("stand after a move: offset zero while standing (" .. string.format("%.4f", standing) .. ")", standing <= 1e-3)

	local s = Follow.track()
	local high = 0
	for frame = 0, 180 do
		local now = frame / 60
		local p = frame * 11 / 60
		if frame % 3 == 0 then Follow.push(s, now, CFrame.new(p, 3 + 0.4 * p, 0)) end
		local root = (s.Last :: any)
		local drawn = Follow.step(s, now, 1 / 60)
		if frame > 30 then high = math.max(high, math.abs(Follow.offset(root, drawn).Position.Y)) end
	end
	check("slope: no vertical offset (worst " .. string.format("%.5f", high) .. ")", high < 1e-3)
	check("the replicated velocity is never read", not string.find(source, "AssemblyLinearVelocity", 1, true))
end

-- 5. A teleport snaps; a long lag is capped at MAX_OFFSET; a turn is spread along the path rather than snapping.
do
	local t = Follow.track()
	for k = 0, 10 do
		Follow.push(t, k * 0.04, CFrame.new(k * 0.68, 0, 0))
		Follow.step(t, k * 0.04, 0.04)
	end
	local far = CFrame.new(500, 0, 0)
	Follow.push(t, 0.44, far)
	check("teleport: buffer reset to one sample", #t.Times == 1)
	local drawn = Follow.step(t, 0.45, 1 / 60)
	check("teleport: body snaps to the root", Follow.offset(far, drawn) == CFrame.identity)
	local capped = Follow.offset(CFrame.new(20, 0, 0), CFrame.new(0, 0, 0))
	check("offset capped at MAX_OFFSET, not dropped", near(capped.Position.Magnitude, Follow.MAX_OFFSET, 1e-6))

	local s = Follow.track()
	local first = nil
	for frame = 0, 30 do
		local now = frame / 60
		if frame % 3 == 0 then Follow.push(s, now, CFrame.Angles(0, if frame >= 15 then 0.4 else 0, 0)) end
		local turned = Follow.step(s, now, 1 / 60) :: any
		local _, yaw = turned:ToOrientation()
		if first == nil and yaw > 1e-4 then first = yaw end
	end
	check("turn: a 0.4 rad yaw step is spread over frames (first frame " .. string.format("%.3f", first or -1) .. ")", first ~= nil and first > 0.02 and first < 0.3)
end

-- 5b. An authored-motion boss (the Titan): BossAppearance's attire welds hang from the root on Part0 (AsuraBind) and
-- CreatureMotion poses their C1. The follow writes only their C0: no C1 is ever written, and a C1 posed between frames
-- leaves the offset C0 as it was (no compounding).
do
	local model = Instance.new("Model")
	local root = Instance.new("Part"); root.Name = "HumanoidRootPart"; root.Parent = model
	local welds = {}
	for i = 1, 3 do
		local piece = Instance.new("Part"); piece.Name = "Attire" .. i; piece.Parent = model
		local w = Instance.new("Weld"); w.Name = "AsuraBind"; w.Part0, w.Part1, w.C0 = root, piece, CFrame.new(i, 0, 0); w.Parent = piece
		table.insert(welds, w)
	end
	model:SetAttribute("AsuraAuthoredMotion", true)
	local holds = Follow.holds(model, root)
	check("authored rig: one hold per attire weld", #holds == 3)
	local offset = CFrame.new(0.7, 0, -0.3)
	Follow.apply(holds, offset)
	local c1Untouched, c0Offset = true, true
	for i, w in welds do
		if w.C1 ~= CFrame.identity then c1Untouched = false end
		if w.C0 ~= offset * CFrame.new(i, 0, 0) then c0Offset = false end
	end
	check("authored rig: no C1 written", c1Untouched)
	check("authored rig: the offset is on C0", c0Offset)
	for _, w in welds do w.C1 = CFrame.Angles(0.2, 0, 0) end -- CreatureMotion's pose, between frames
	Follow.apply(holds, offset)
	local steady = true
	for i, w in welds do
		if w.C0 ~= offset * CFrame.new(i, 0, 0) or w.C1 ~= CFrame.Angles(0.2, 0, 0) then steady = false end
	end
	check("authored rig: a posed C1 leaves the offset C0 as it was, and is kept", steady)
end

-- 6. Joints. A rig: the root holds LowerTorso by a Motor6D (C0), a skin piece by a Weld whose Part1 is the root (C1),
-- and a tail by an AnimationConstraint (attachment on the root); a hand hangs from LowerTorso and is not touched.
do
	local model = Instance.new("Model")
	local root = Instance.new("Part"); root.Name = "HumanoidRootPart"; root.Parent = model
	local torso = Instance.new("Part"); torso.Name = "LowerTorso"; torso.Parent = model
	local hand = Instance.new("Part"); hand.Name = "Hand"; hand.Parent = model
	local skin = Instance.new("Part"); skin.Name = "Skin"; skin.Parent = model
	local tail = Instance.new("Part"); tail.Name = "Tail"; tail.Parent = model
	local m = Instance.new("Motor6D"); m.Part0, m.Part1, m.C0 = root, torso, CFrame.new(0, -1, 0); m.Parent = root
	local h = Instance.new("Motor6D"); h.Part0, h.Part1, h.C0 = torso, hand, CFrame.new(1, 0, 0); h.Parent = torso
	local w = Instance.new("Weld"); w.Part0, w.Part1, w.C1 = skin, root, CFrame.new(0, 2, 0); w.Parent = skin
	local a0 = Instance.new("Attachment"); a0.CFrame = CFrame.new(0, 0, 2); a0.Parent = root
	local a1 = Instance.new("Attachment"); a1.Parent = tail
	local ac = Instance.new("AnimationConstraint"); ac.Attachment0, ac.Attachment1 = a0, a1; ac.Parent = root
	local rootFrame = root.CFrame

	local holds = Follow.holds(model, root)
	check("joints: three root holds found (Motor6D C0, Weld C1, constraint attachment)", #holds == 3)
	local offset = CFrame.new(-0.5, 0, 0)
	Follow.apply(holds, offset)
	check("joints: Motor6D C0 turned by the offset", m.C0 == offset * CFrame.new(0, -1, 0))
	check("joints: Weld C1 turned by the offset", w.C1 == offset * CFrame.new(0, 2, 0))
	check("joints: attachment turned by the offset", a0.CFrame == offset * CFrame.new(0, 0, 2))
	check("joints: a limb-to-limb joint is untouched", h.C0 == CFrame.new(1, 0, 0))
	check("joints: the root part is never written", root.CFrame == rootFrame)

	-- Someone else (the server's rest pose) sets the C0: it becomes the base, under the offset.
	m.C0 = CFrame.new(0, -2, 0)
	Follow.apply(holds, offset)
	check("joints: an outside C0 becomes the new base", m.C0 == offset * CFrame.new(0, -2, 0))
	Follow.restore(holds)
	check("restore: Motor6D back to its base", m.C0 == CFrame.new(0, -2, 0))
	check("restore: Weld back", w.C1 == CFrame.new(0, 2, 0))
	check("restore: attachment back", a0.CFrame == CFrame.new(0, 0, 2))
end

-- 7. Wiring (source checks): FighterAnimations makes the follow, hands a body back before ActorPose reads its joints,
-- skips posed fighters and still loads in test scenes that pass a Parent table without RootFollow.
do
	local anim = fs.readFile("src/client/Controllers/FighterAnimations.luau")
	local release = string.find(anim, "pcall(self.Follow.Release, self.Follow, actor.Model)", 1, true)
	local attach = string.find(anim, "actor.Pose = ActorPose.attach(", 1, true)
	check("wiring: Release comes before ActorPose.attach", release ~= nil and attach ~= nil and release < attach)
	check("wiring: posed fighters skipped", string.find(anim, "return actor ~= nil and actor.Pose ~= nil", 1, true) ~= nil)
	check("wiring: optional require", string.find(anim, "if followSource then require(followSource) else nil", 1, true) ~= nil)
	local update = assert(string.find(anim, "function Animations.Update(", 1, true)) -- helpers above it walk the fighters too
	local gate = string.find(anim, "RootFollow.gate(self, self.State, self.FollowSkip)", update, true)
	local loop = string.find(anim, "for _, entity in self.State.Entities do", update, true)
	check("wiring: the gate runs at the top of Update, before the fighters", gate ~= nil and loop ~= nil and gate < loop)
	check("wiring: Animations.new starts no follow", string.find(anim, "RootFollow.new(", 1, true) == nil)
	check("module: never writes a root's CFrame", string.find(source, "root.CFrame =", 1, true) == nil and string.find(source, "Root.CFrame =", 1, true) == nil)
	check("module: never writes Transform (the animators' channel)", string.find(source, "Transform =", 1, true) == nil)
end

-- 8. Dark until F1s. A client with stub services: the switch is the LocalPlayer attribute AsuraRootFollow. Off, the gate
-- starts nothing and no joint moves; on, a body on an AnimationConstraint rig (Studio's R15 joints) follows; off again,
-- every joint is back on its base; an error inside the frame stands the follow down without reaching the caller.
-- drawnPosition gives the drawn body only while the follow runs, and nil otherwise, so callers keep the root.
do
	local attributes: { [string]: any } = {}
	local player = { GetAttribute = function(_, k) return attributes[k] end }
	local frames: { (number) -> () } = {}
	local connected = 0
	local preRender = { Connect = function(_, fn)
		connected += 1
		table.insert(frames, fn)
		return { Disconnect = function() table.remove(frames, table.find(frames, fn)) end }
	end }
	local warnings: { string } = {}
	local services = {
		Players = { LocalPlayer = player, GetPlayerFromCharacter = function() return nil end },
		RunService = { PreRender = preRender },
		Workspace = { CurrentCamera = nil },
	}
	local game = { GetService = function(_, name) return services[name] end }
	local live = luau.load(source, { debugName = "RootFollow (client)", environment = setmetatable({ CFrame = CFrame, Vector3 = Vector3, game = game,
		warn = function(m) table.insert(warnings, tostring(m)) end }, { __index = _G }) })()

	local model = Instance.new("Model"); model.Parent = Instance.new("Folder")
	local root = Instance.new("Part"); root.Name = "HumanoidRootPart"; root.Anchored = true; root.Parent = model
	local torso = Instance.new("Part"); torso.Name = "LowerTorso"; torso.Parent = model
	local a0 = Instance.new("Attachment"); a0.Name = "RootRigAttachment"; a0.CFrame = CFrame.new(0, -0.2, 0); a0.Parent = root
	local a1 = Instance.new("Attachment"); a1.Parent = torso
	local joint = Instance.new("AnimationConstraint"); joint.Name = "Root"; joint.Attachment0, joint.Attachment1 = a0, a1; joint.Parent = torso
	local base = a0.CFrame
	local state = { Entities = { { Model = model, Root = root } } }
	local holder: any = {}
	local function frame(at: number)
		for _, fn in table.clone(frames) do fn(1 / 60) end
	end
	local function walk(steps: number)
		for k = 1, steps do
			if k % 3 == 0 then root.CFrame = root.CFrame + Vector3.new(0.85, 0, 0) end
			live.gate(holder, state, nil)
			frame(k)
		end
	end

	walk(30)
	check("off: no follow made", holder.Follow == nil and connected == 0)
	check("off: the root joint is identical", a0.CFrame == base)
	check("off: drawnPosition is nil for the model and its root", live.drawnPosition(model) == nil and live.drawnPosition(root) == nil)

	attributes.AsuraRootFollow = true
	walk(30)
	check("on: one follow, one frame hook", holder.Follow ~= nil and connected == 1)
	check("on: the AnimationConstraint rig's body is offset between updates", a0.CFrame ~= base)
	check("on: no 'no root joint' warning on an AnimationConstraint rig", #warnings == 0)

	-- drawnPosition (Combat, for camera lock and aim): where the body is drawn this frame, read-only.
	local before = root.CFrame
	local drawn = live.drawnPosition(model)
	local shown = (root.CFrame * (a0.CFrame * base:Inverse())).Position -- the offset the joint really carries
	check("drawnPosition: the model gives the drawn body", drawn ~= nil and (drawn - shown).Magnitude < 1e-4)
	check("drawnPosition: it differs from the replicated root between updates", drawn ~= nil and (drawn - root.Position).Magnitude > 1e-3)
	check("drawnPosition: the root part gives the same point", live.drawnPosition(root) == drawn)
	check("drawnPosition: reading it never moves the root", root.CFrame == before)
	local stranger = Instance.new("Model"); stranger.Parent = model.Parent
	check("drawnPosition: nil for a limb, a fighter it does not draw, nil and a non-Instance",
		live.drawnPosition(torso) == nil and live.drawnPosition(stranger) == nil and live.drawnPosition(nil) == nil and live.drawnPosition("Titan" :: any) == nil)

	attributes.AsuraRootFollow = nil
	live.gate(holder, state, nil)
	check("off again: follow gone, frame hook dropped", holder.Follow == nil and #frames == 0)
	check("off again: the root joint is back on its base", a0.CFrame == base)
	check("off again: drawnPosition is nil", live.drawnPosition(model) == nil)

	-- An error inside the frame: reported once, follow stands down, joints restored, the caller untouched.
	attributes.AsuraRootFollow = true
	walk(6)
	state.Entities = { { Model = model, Root = root }, setmetatable({}, { __index = function() error("boom") end }) }
	local ok = pcall(frame, 0)
	check("guard: an error in the frame never reaches the caller", ok)
	check("guard: the follow stood down and warned", holder.Follow.Failed == true and #warnings >= 1)
	check("guard: joints restored after the failure", a0.CFrame == base)
	check("guard: drawnPosition is nil once the follow stood down", live.drawnPosition(model) == nil)
	live.gate(holder, state, nil)
	check("guard: a failed follow stays down while the switch stays on", holder.Follow == nil and holder.FollowFailed == true)

	-- A rig with no joint the follow can drive warns once.
	local bare = Instance.new("Model"); bare.Parent = model.Parent
	local bareRoot = Instance.new("Part"); bareRoot.Parent = bare
	attributes.AsuraRootFollow = nil
	live.gate(holder, state, nil)
	attributes.AsuraRootFollow = true
	table.clear(warnings)
	state.Entities = { { Model = bare, Root = bareRoot } }
	live.gate(holder, state, nil)
	frame(0); frame(0)
	check("no root joint: one warning", #warnings == 1 and string.find(warnings[1], "no root joint", 1, true) ~= nil)
	attributes.AsuraRootFollow = nil
	live.gate(holder, state, nil)
end

print(string.format("test_root_follow: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("test_root_follow failed")
end
