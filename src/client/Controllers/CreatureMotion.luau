--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/CreatureMotion
-- Local procedural poses for creature bosses (batches 12-13) until authored rig animations are
-- imported. Every attire piece with an AsuraJoint is turned about its hinge (AsuraPivot, a
-- fraction of the piece's size) by rewriting its Weld.C1 on this client only, so the server's
-- welds, the root and the rewound hurtboxes never move. Legs trot diagonally with ground speed,
-- the jaw opens for grabs and breath, tails sweep for the tail strike, wings beat while airborne
-- (BossMotion anchors the root in flight) and fold on the ground, and orbiting charms circle.
local Workspace = game:GetService("Workspace")

local Motion = {}
Motion.__index = Motion
Motion.Range = 260 -- studs from the camera beyond which poses rest
Motion.WingRate = math.pi -- radians a second: one wing beat every 2 s aloft for an attire creature (Sovereign Wu's wing arms)

-- Skarn (the skinned Wyrm, driven by BossBones) follows the frame study, outputs/research/skarn-placidusax/STUDY.md
-- section 8: one heavy stroke every 2.4 s whose downstroke takes about 37% of the cycle (rows 1-2). BossBones heaves the
-- hips on the same phase. Only the wing, chest, neck and tail roles turn here; nothing translates.
Motion.WyrmRate = 2 * math.pi / 2.4
Motion.SweepWindup = 1.15 -- BossAttackCatalog Wyrm WingSweep windup (tools/test_creature_bones checks they agree)
-- Since: seconds since the last take-off or landing; AttackFor: since the attack began; ToImpact: the breath's server impact
-- minus the server clock (BossBones reads it from AsuraTelegraph during a Breath only)
export type WyrmEvents = { Since: number, AttackFor: number, ToImpact: number? }
function Motion.wyrmPhase(t: number): number
	local p = t * Motion.WyrmRate
	return p - 0.45 * math.sin(p)
end
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function lerp(a: number, b: number, k: number): number return a + (b - a) * k end
local LAUNCH = 0.35 -- the take-off downstroke (row 14), seconds

-- Pure: the breath's neck and jaw pitch in radians (TIMING_CONTRACT 5.6, row 19). He rears back from the tell, his head
-- drawn up and the jaw shut, until 0.8 s before the impact; then the head drives forward and the jaw opens on the mouth
-- glow, held through the sweep. Keyed to the time left, so a late cue shortens the rear-back and never the glow.
Motion.BreathGlow = 0.8
function Motion.breathPose(toImpact: number, attackFor: number): (number, number)
	local rear = math.rad(16) * smooth(attackFor / 0.4)
	local drive = smooth((Motion.BreathGlow - toImpact) / 0.25)
	return lerp(rear, math.rad(-12), drive), lerp(math.rad(2), math.rad(28), smooth((Motion.BreathGlow - toImpact) / 0.2))
end

-- Pure: how much of the flapping beat is running (0 in the launch stroke and the dive glide, 1 in the beat).
function Motion.wyrmBeat(attack: string?, airborne: boolean, ev: WyrmEvents): number
	if not airborne or attack == "Leap" then return 0 end
	return smooth((ev.Since - LAUNCH) / 0.3)
end

-- Pure: Skarn's humerus or tip turn in degrees (up positive, left side) for the moment `ev` describes.
function Motion.wyrmWing(tip: boolean, t: number, attack: string?, airborne: boolean, ev: WyrmEvents): number
	if airborne then
		local phi = Motion.wyrmPhase(t)
		local s = math.sin(phi)
		-- rows 3-4: a wide power stroke; the tip trails a radian behind and folds at the wrist on the way up
		local beat = if tip then math.sin(phi - 1.0) * 30 - 12 * math.max(0, math.cos(phi)) else s * (if s > 0 then 50 else 38)
		-- row 13: on the dive (Orbit and the StormVanish return, both "Leap") the wings lock out, with a flutter
		local target = if attack == "Leap" then (if tip then 0 else 6) + math.sin(t * 9) * 2 else beat
		-- row 14: every take-off is one full downstroke, then the beat or the glide takes over
		local launchTo = if tip then -20 else -40
		if ev.Since < LAUNCH then return lerp(if tip then 10 else 55, launchTo, smooth(ev.Since / LAUNCH)) end
		return lerp(launchTo, target, smooth((ev.Since - LAUNCH) / 0.3))
	end
	-- row 9-10: the resting stance is a raised threat V, the tips drooping from it
	local pose = if tip then -22 + math.sin(t * 1.2 - 0.75) * 3 else 35 + math.sin(t * 1.2) * 4
	if attack == "WingSweep" then
		-- row 11: the tell is the raise over most of the windup, then one stroke down in 0.25 s, then back to the V
		local a, w = ev.AttackFor, Motion.SweepWindup
		local high, low = if tip then 5 else 70, if tip then -10 else -30
		if a < w then pose = lerp(pose, high, smooth(a / (0.7 * w)))
		elseif a < w + 0.25 then pose = lerp(high, low, smooth((a - w) / 0.25))
		else pose = lerp(low, pose, smooth((a - w - 0.25) / 0.6)) end
	end
	-- row 12: every landing brakes with a flare, held 0.5 s, then eases into the V over 1 s
	if ev.Since < 1.5 then
		local flare = if tip then 10 else 60
		pose = if ev.Since < 0.5 then lerp(pose, flare, smooth(ev.Since / 0.15)) else lerp(flare, pose, smooth((ev.Since - 0.5) / 1.0))
	end
	return pose
end

function Motion.rangeFor(model: Model): number
	local range = model:GetAttribute("AsuraBossMotionRange")
	if type(range) ~= "number" then return Motion.Range end
	return if model:GetAttribute("AsuraBossAwaiting") == true then 0 else math.max(Motion.Range, range)
end

type Joint = { Weld: Weld, Part: BasePart, Role: string, Hinge: Vector3, Parent: Vector3? }
type Rig = { Joints: { Joint }, Gait: number, Count: number, Recheck: number }
export type Controller = typeof(setmetatable({} :: { State: any, Rigs: { [Model]: Rig }, Clock: number }, Motion))

local LEG_PHASE = { LegFL = 0, LegHR = 0, LegFR = math.pi, LegHL = math.pi }

function Motion.new(state: any): Controller
	return setmetatable({ State = state, Rigs = {}, Clock = 0 }, Motion)
end

-- Attire replicates piece by piece, so the joint list is rebuilt whenever the piece count changes.
local function collect(attire: Instance, previous: Rig?, now: number): Rig
	local children = attire:GetChildren()
	if previous and previous.Count == #children then previous.Recheck = now + 1; return previous end
	local joints: { Joint } = {}
	for _, part in children do
		local role, hinge, weld = part:GetAttribute("AsuraJoint"), part:GetAttribute("AsuraPivot"), part:FindFirstChild("AsuraBind")
		if part:IsA("BasePart") and type(role) == "string" and typeof(hinge) == "Vector3" and weld and weld:IsA("Weld") then
			local parent = part:GetAttribute("AsuraPivot2")
			table.insert(joints, { Weld = weld, Part = part, Role = role, Hinge = hinge, Parent = if typeof(parent) == "Vector3" then parent else nil })
		end
	end
	return { Joints = joints, Gait = if previous then previous.Gait else 0, Count = #children, Recheck = now + 1 }
end

-- Pure: the hinge rotation (pitch, yaw, roll in radians) for one joint role.
-- `wyrm` (BossBones, for Skarn only) switches the wing, chest, neck and tail roles to the frame study's motion.
function Motion.angles(role: string, t: number, gait: number, stride: number, attack: string?, airborne: boolean, wyrm: WyrmEvents?): (number, number, number)
	local leg = LEG_PHASE[role]
	if leg then return math.sin(gait + leg) * math.rad(28) * stride, 0, 0 end
	-- rows 7-8 and 15: aloft the chest pitches up as the downstroke lifts him, the necks hold their aim against it,
	-- and the tail ripples behind the heave
	local chest = if wyrm and airborne then math.sin(Motion.wyrmPhase(t) - 2.7) * math.rad(5) * Motion.wyrmBeat(attack, airborne, wyrm) else 0
	local breath = wyrm and attack == "Breath" and wyrm.ToImpact
	if role == "Neck" then
		local lunge = if attack == "PerilousGrab" or attack == "Breath" or attack == "Kneel" then math.rad(-12) elseif attack then math.rad(-6) else 0
		if breath then lunge = (Motion.breathPose(breath, (wyrm :: WyrmEvents).AttackFor)) end
		return math.sin(t * 1.3) * math.rad(3) + lunge - 0.6 * chest, 0, 0
	elseif role == "Jaw" then
		if breath then return select(2, Motion.breathPose(breath, (wyrm :: WyrmEvents).AttackFor)), 0, 0 end
		return if attack == "PerilousGrab" or attack == "Breath" then math.rad(28) else math.rad(3) + math.sin(t * 2.1) * math.rad(2), 0, 0
	elseif role == "Mane" then
		return 0, 0, math.sin(t * 1.7) * math.rad(4)
	elseif string.sub(role, 1, 4) == "Tail" then
		local k = tonumber(string.sub(role, 5)) or 1
		local swing = if attack == "Tail" then math.rad(34) else math.rad(8 + k * 3)
		local ripple = if wyrm and airborne then math.sin(Motion.wyrmPhase(t) - 3.0 - 0.6 * k) * math.rad(3 + 2 * k) * Motion.wyrmBeat(attack, airborne, wyrm) else 0
		return ripple, math.sin(t * (if attack == "Tail" then 7 else 2) - k * 0.6) * swing, 0
	elseif role == "Hover" then
		-- the chest heaves with the beat aloft (lagging the downstroke) and breathes on the ground
		if wyrm and airborne then return chest, 0, 0 end
		if airborne then return math.sin(t * Motion.WingRate - 0.6) * math.rad(6), 0, 0 end
		return math.sin(t * 1.8) * math.rad(1.5), 0, 0
	elseif role == "WingL" or role == "WingR" or role == "WingTipL" or role == "WingTipR" then
		-- outputs/boss-integration-2026-12-03/wyrm-apex/research/PLACIDUSAX_STUDY.md section 6: a slow, heavy beat. The
		-- humerus strokes 38 degrees up and 32 down every 2 s; the tip (on top of the humerus it rides) whips 26 degrees,
		-- 0.75 rad behind. On the ground the wings half-fold and breathe; the wing sweep flares them high and wide.
		local side = if string.sub(role, -1) == "L" then 1 else -1
		local tip = string.find(role, "Tip") ~= nil
		if wyrm then return 0, 0, math.rad(Motion.wyrmWing(tip, t, attack, airborne, wyrm)) * side end
		local beat
		if airborne then
			local s = math.sin(t * Motion.WingRate - (if tip then 0.75 else 0))
			beat = if tip then s * math.rad(26) else s * math.rad(if s > 0 then 38 else 32)
		elseif attack == "WingSweep" then
			beat = if tip then math.rad(-10) else math.rad(46) + math.sin(t * 4) * math.rad(8)
		elseif tip then
			beat = math.rad(-8) + math.sin(t * 1.8 - 0.75) * math.rad(3)
		else
			beat = math.rad(-14) + math.sin(t * 1.8) * math.rad(5)
		end
		return 0, 0, beat * side
	elseif role == "Orbit" then
		return 0, t * math.rad(40), 0
	elseif role == "Slam" then
		-- a colossus spreads both arms out to its sides for the stomp and the ritual (a roll, so its fists rise wide of the
		-- player in front, never toward them), and breathes between them; each arm's map weight gives its side
		-- the grab opens the arms a little too, so the closing fingers clear the knees
		return 0, 0, if attack == "Shockwave" then math.rad(35) elseif attack == "Ritual" then math.rad(20) elseif attack == "PerilousGrab" then math.rad(10) else math.sin(t * 0.9) * math.rad(1.5)
	end
	return 0, 0, 0
end

function Motion.Update(self: Controller, dt: number)
	self.Clock += dt
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for _, entity in self.State.Entities do
		local model, root = entity.Model, entity.Root
		local attire = if entity.Kind == "Enemy" and root and model:GetAttribute("AsuraCostume") ~= nil then model:FindFirstChild("AsuraAttire") else nil
		if not attire or not root or (root.Position - eye).Magnitude > Motion.rangeFor(model) then continue end
		local known = self.Rigs[model]
		if model:GetAttribute("AsuraAuthoredMotion") == true then -- an authored track owns the joints (BossAnimations)
			if known then for _, joint in known.Joints do joint.Weld.C1 = CFrame.identity end end
			self.Rigs[model] = nil
			continue
		end
		local rig: Rig = if known and self.Clock < known.Recheck then known else collect(attire, known, self.Clock)
		self.Rigs[model] = rig
		if #rig.Joints == 0 then continue end
		local scale = math.max(model:GetScale(), 0.1)
		local velocity = root.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude / scale
		rig.Gait += dt * speed * 0.9
		local stride = math.clamp(speed / 10, 0, 1)
		local attack = model:GetAttribute("AsuraBossAttack")
		local airborne = root.Anchored or math.abs(velocity.Y) > 12
		for _, joint in rig.Joints do
			local pitch, yaw, roll = Motion.angles(joint.Role, self.Clock, rig.Gait, stride, if type(attack) == "string" then attack else nil, airborne)
			local hinge = joint.Hinge * joint.Part.Size
			local pose = CFrame.new(hinge) * CFrame.Angles(pitch, yaw, roll) * CFrame.new(-hinge)
			if joint.Parent then -- a wing tip also rides its inner wing's beat about the parent hinge
				local inner = joint.Parent * joint.Part.Size
				local p2, y2, r2 = Motion.angles(string.gsub(joint.Role, "Tip", "") :: string, self.Clock, rig.Gait, stride, nil, airborne)
				pose = CFrame.new(inner) * CFrame.Angles(p2, y2, r2) * CFrame.new(-inner) * pose
			end
			joint.Weld.C1 = pose:Inverse()
		end
	end
	for model in self.Rigs do
		if not model.Parent then self.Rigs[model] = nil end
	end
end

function Motion.Destroy(self: Controller)
	for _, rig in self.Rigs do
		for _, joint in rig.Joints do joint.Weld.C1 = CFrame.identity end
	end
	table.clear(self.Rigs)
end

return Motion
