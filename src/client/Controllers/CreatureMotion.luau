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
Motion.WingRate = math.pi -- radians a second: one wing beat every 2 s aloft (BossBones bobs the hips to the same beat)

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
function Motion.angles(role: string, t: number, gait: number, stride: number, attack: string?, airborne: boolean): (number, number, number)
	local leg = LEG_PHASE[role]
	if leg then return math.sin(gait + leg) * math.rad(28) * stride, 0, 0 end
	if role == "Neck" then
		local lunge = if attack == "PerilousGrab" or attack == "Breath" or attack == "Kneel" then math.rad(-12) elseif attack then math.rad(-6) else 0
		return math.sin(t * 1.3) * math.rad(3) + lunge, 0, 0
	elseif role == "Jaw" then
		return if attack == "PerilousGrab" or attack == "Breath" then math.rad(28) else math.rad(3) + math.sin(t * 2.1) * math.rad(2), 0, 0
	elseif role == "Mane" then
		return 0, 0, math.sin(t * 1.7) * math.rad(4)
	elseif string.sub(role, 1, 4) == "Tail" then
		local k = tonumber(string.sub(role, 5)) or 1
		local swing = if attack == "Tail" then math.rad(34) else math.rad(8 + k * 3)
		return 0, math.sin(t * (if attack == "Tail" then 7 else 2) - k * 0.6) * swing, 0
	elseif role == "Hover" then
		-- the chest heaves with the beat aloft (lagging the downstroke) and breathes on the ground
		if airborne then return math.sin(t * Motion.WingRate - 0.6) * math.rad(6), 0, 0 end
		return math.sin(t * 1.8) * math.rad(1.5), 0, 0
	elseif role == "WingL" or role == "WingR" or role == "WingTipL" or role == "WingTipR" then
		-- outputs/boss-integration-2026-12-03/wyrm-apex/research/PLACIDUSAX_STUDY.md section 6: a slow, heavy beat. The
		-- humerus strokes 38 degrees up and 32 down every 2 s; the tip (on top of the humerus it rides) whips 26 degrees,
		-- 0.75 rad behind. On the ground the wings half-fold and breathe; the wing sweep flares them high and wide.
		local side = if string.sub(role, -1) == "L" then 1 else -1
		local tip = string.find(role, "Tip") ~= nil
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
