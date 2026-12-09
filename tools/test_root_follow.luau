--!nonstrict
-- NPC and boss bodies drawn smoothly between root updates (perf-lag, 9 Dec 2026; src/client/Controllers/RootFollow.luau).
-- Combat's c19 Studio turn saw server-owned NPC roots arrive in 25 Hz steps (worst 3.7 studs). The body follows a short
-- prediction from the root's updates through a client-only offset on the joints that hold it to the root. Checks:
--   * Combat's measured patterns (the Titan's 25.6 updates a second with a 21-frame gap, the Digger's irregular gaps up
--     to 23 frames at a varying speed) and an anchored PivotTo lunge draw no frame over twice its expected move, and the
--     body stays near where the server root truly is;
--   * a stopped root's body comes to rest on it; a teleport snaps; a long lag is capped; a turn eases in;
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
-- server's speed at time t; `trusted` passes the replicated velocity (an unanchored root), otherwise the module samples
-- one (an anchored root moved by PivotTo). Returns the worst drawn move per frame against that frame's own expected
-- move, and the worst distance from the drawn body to where the server root truly is, both after a warm-up.
local function run(seconds: number, gaps: (number) -> number, speed: (number) -> number, trusted: boolean, late: ((number) -> number)?)
	local t = Follow.track()
	local dt = 1 / 60
	local x, sentX, sentV = 0, 0, 0
	local history = {} -- the server's x by frame, so an update can carry an older position (arrival jitter)
	local nextUpdate, count = 0, 0
	local worstRatio, worstStep, worstError, lastDrawn = 0, 0, 0, nil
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
			sentX, sentV = history[math.max(0, frame - behind)], v
			nextUpdate = frame + gaps(count)
		end
		local root = CFrame.new(sentX, 3, 0)
		Follow.push(t, now, root)
		local drawn = root * Follow.offset(root, Follow.step(t, now, dt, if trusted then Vector3.new(sentV, 0, 0) else nil))
		if lastDrawn and frame > 60 then
			local moved = (drawn.Position - lastDrawn.Position).Magnitude
			local expected = math.max(v * dt, 0.05)
			worstRatio = math.max(worstRatio, moved / expected)
			worstStep = math.max(worstStep, moved)
			worstError = math.max(worstError, math.abs(drawn.Position.X - x))
		end
		lastDrawn = drawn
	end
	return worstRatio, worstStep, worstError
end
local function report(name: string, ratio: number, step: number, err: number)
	print(string.format("  %s: worst frame %.2fx expected (%.3f studs), worst distance from the true root %.2f studs", name, ratio, step, err))
end

-- 1. Combat's c19 Titan: 17 studs/s, updates on every 2nd or 3rd frame (25.6 a second) and one 21-frame gap.
do
	local ratio, step, err = run(8, function(i) return if i == 90 then 21 elseif i % 3 == 0 then 3 else 2 end, function() return 17 end, true)
	report("Titan", ratio, step, err)
	check("Titan: no frame over 2x the expected move", ratio <= 2)
	check("Titan: drawn within 1 stud of the true root", err <= 1)
end

do
	local ratio, step, err = run(8, function(i) return if i % 3 == 0 then 3 else 2 end, function() return 17 end, true, function(i) return (i * 7) % 3 end)
	report("Titan, 0-2 frames of arrival jitter", ratio, step, err)
	check("Titan jitter: no frame over 2x the expected move", ratio <= 2)
	check("Titan jitter: drawn within 1 stud of the true root", err <= 1)
end

-- 2. Combat's Digger: speed swinging 8 to 16 studs/s, irregular gaps of 2 to 8 frames and runs of 23.
do
	local seq = { 2, 5, 3, 8, 2, 23, 4, 6, 2, 3, 7, 23, 2, 2, 5 }
	local ratio, step, err = run(10, function(i) return seq[(i - 1) % #seq + 1] end, function(now) return 12 + 4 * math.sin(now * 2.1) end, true)
	report("Digger", ratio, step, err)
	check("Digger: no frame over 2x the expected move", ratio <= 2)
	check("Digger: drawn within 1.5 studs of the true root", err <= 1.5)
end

-- 3. An anchored lunge moved by PivotTo (no replicated velocity): 40 studs/s at 20 updates a second, jittered.
do
	local ratio, step, err = run(3, function(i) return if i % 2 == 0 then 4 else 2 end, function() return 40 end, false)
	report("anchored lunge", ratio, step, err)
	check("lunge: no frame over 2x the expected move", ratio <= 2)
	check("lunge: drawn within 1.5 studs of the true root", err <= 1.5)
end

-- 4. Stops. A trusted stop comes to rest on the root; a sampled one overshoots at most GUESS seconds, then settles.
do
	for _, trusted in { true, false } do
		local t = Follow.track()
		local x = 0
		for frame = 0, 120 do
			local now = frame / 60
			local moving = frame <= 60
			if moving and frame > 0 then x += 17 / 60 end
			if frame % 3 == 0 then Follow.push(t, now, CFrame.new(x, 0, 0)) end
			Follow.step(t, now, 1 / 60, if trusted then Vector3.new(if moving then 17 else 0, 0, 0) else nil)
		end
		local rest = Follow.offset(CFrame.new(x, 0, 0), t.Drawn)
		check((if trusted then "trusted" else "sampled") .. " stop: body rests on the root (" .. string.format("%.3f", rest.Position.Magnitude) .. ")", rest.Position.Magnitude < 0.05)
	end
end

-- 5. A teleport snaps; a long lag is capped at MAX_OFFSET; a turn eases in rather than snapping.
do
	local t = Follow.track()
	for k = 0, 10 do
		Follow.push(t, k * 0.04, CFrame.new(k * 0.68, 0, 0))
		Follow.step(t, k * 0.04, 0.04, Vector3.new(17, 0, 0))
	end
	local far = CFrame.new(500, 0, 0)
	Follow.push(t, 0.44, far)
	check("teleport: buffer reset to one sample", #t.Times == 1)
	local drawn = Follow.step(t, 0.45, 1 / 60, Vector3.zero)
	check("teleport: body snaps to the root", Follow.offset(far, drawn) == CFrame.identity)
	local capped = Follow.offset(CFrame.new(20, 0, 0), CFrame.new(0, 0, 0))
	check("offset capped at MAX_OFFSET, not dropped", near(capped.Position.Magnitude, Follow.MAX_OFFSET, 1e-6))

	local s = Follow.track()
	Follow.push(s, 0, CFrame.new())
	Follow.step(s, 0, 1 / 60, Vector3.zero)
	Follow.push(s, 1 / 60, CFrame.Angles(0, 0.4, 0))
	local turned = Follow.step(s, 1 / 60, 1 / 60, Vector3.zero) :: any
	local _, yaw = turned:ToOrientation()
	check("turn: a 0.4 rad yaw step eases in (first frame " .. string.format("%.3f", yaw) .. ")", yaw > 0.02 and yaw < 0.2)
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
	local gate = string.find(anim, "RootFollow.gate(self, self.State, self.FollowSkip)", 1, true)
	local loop = string.find(anim, "for _, entity in self.State.Entities do", 1, true)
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
