--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/TownsfolkAnimator
-- Walk cycle and idle sway for the Qasr Melh residents (TownsfolkService), on this client only. The
-- server replicates two attributes per resident, Walking and Stride (gait cycles per second); this
-- script writes the joint Transform (Motor6D or AnimationConstraint) after the Animator each frame (PreSimulation), so no joint pose
-- crosses the network. Residents farther than RANGE from the camera are left at rest.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Data = require(Shared:WaitForChild("TownsfolkData") :: ModuleScript)

local TAG = "TownsfolkNPC"
local RANGE = 250
local BLEND = 5 -- per second, how fast a resident eases into and out of its stride
local RETRY = 1 -- seconds between looks for joints that have not streamed in yet
local JOINTS = {
	"Root", "Waist", "Neck",
	"LeftHip", "RightHip", "LeftKnee", "RightKnee",
	"LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow",
}

type Rig = {
	root: BasePart?,
	motors: { [string]: any }, -- Motor6D or AnimationConstraint
	complete: boolean,
	retryAt: number,
	phase: number,
	weight: number,
	posed: boolean,
}

local rigs: { [Model]: Rig } = {}
local clock = 0

local function track(instance: Instance)
	if instance:IsA("Model") and not rigs[instance] then
		rigs[instance] = { root = nil, motors = {}, complete = false, retryAt = 0, phase = 0, weight = 0, posed = false }
	end
end

local function collect(model: Model, rig: Rig)
	local root = model:FindFirstChild("HumanoidRootPart")
	rig.root = if root and root:IsA("BasePart") then root else nil
	local found = 0
	for _, name in JOINTS do
		local motor = model:FindFirstChild(name, true)
		-- Avatar-joint-upgrade rigs carry AnimationConstraint joints instead of Motor6D; both expose Transform.
		if motor and (motor:IsA("Motor6D") or motor:IsA("AnimationConstraint")) then
			rig.motors[name] = motor
			found += 1
		end
	end
	rig.complete = rig.root ~= nil and found == #JOINTS
	rig.retryAt = clock + RETRY
end

local function rest(rig: Rig)
	for _, motor in rig.motors do
		if motor.Parent then motor.Transform = CFrame.identity end
	end
	rig.posed = false
end

local function setAngle(motors: { [string]: any }, name: string, pose: CFrame)
	local motor = motors[name]
	if motor then motor.Transform = pose end
end

local function animate(model: Model, rig: Rig, dt: number)
	local walking = model:GetAttribute("Walking") == true
	local stride = model:GetAttribute("Stride")
	local seed = model:GetAttribute("GaitSeed")
	local cadence = if type(stride) == "number" then stride else 1.8
	local offset = if type(seed) == "number" then seed else 0
	local target = if walking then 1 else 0
	rig.weight += (target - rig.weight) * math.min(1, dt * BLEND)
	if rig.weight > 0.01 then
		rig.phase = (rig.phase + dt * cadence * 2 * math.pi) % (2 * math.pi)
	end

	local weight, phase, motors = rig.weight, rig.phase, rig.motors
	local hipL, kneeL, shoulderL, elbowL = Data.gait(phase, weight)
	local hipR, kneeR, shoulderR, elbowR = Data.gait(phase + math.pi, weight)
	local neckYaw, breath = Data.idle(clock, offset, weight)
	setAngle(motors, "LeftHip", CFrame.Angles(hipL, 0, 0))
	setAngle(motors, "RightHip", CFrame.Angles(hipR, 0, 0))
	setAngle(motors, "LeftKnee", CFrame.Angles(kneeL, 0, 0))
	setAngle(motors, "RightKnee", CFrame.Angles(kneeR, 0, 0))
	setAngle(motors, "LeftShoulder", CFrame.Angles(shoulderL, 0, 0))
	setAngle(motors, "RightShoulder", CFrame.Angles(shoulderR, 0, 0))
	setAngle(motors, "LeftElbow", CFrame.Angles(elbowL, 0, 0))
	setAngle(motors, "RightElbow", CFrame.Angles(elbowR, 0, 0))
	setAngle(motors, "Root", CFrame.new(0, Data.bob(phase, weight), 0))
	setAngle(motors, "Waist", CFrame.Angles(breath, math.sin(phase) * 0.06 * weight, 0))
	setAngle(motors, "Neck", CFrame.Angles(0, neckYaw, 0))
	rig.posed = true
end

for _, instance in CollectionService:GetTagged(TAG) do track(instance) end
CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(instance)
	if instance:IsA("Model") then rigs[instance] = nil end
end)

RunService.PreSimulation:Connect(function(dt: number)
	clock += dt
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	for model, rig in rigs do
		if not rig.complete and clock >= rig.retryAt then collect(model, rig) end
		local root = rig.root
		if not root or not root.Parent then
			rig.root = nil
			rig.complete = false
			continue
		end
		if (root.Position - eye).Magnitude > RANGE then
			if rig.posed then rest(rig) end
			continue
		end
		animate(model, rig, dt)
	end
end)
