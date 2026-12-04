--!strict
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local Bones = require(Shared.CreatureBones)
local Encounter = require(Shared.BossEncounterRules)
local Orbits = require(Shared.WuOrbits)
local Motion = require(script.Parent.CreatureMotion)

local BossOrbits = {}
local TAG = "AsuraSkinnedBoss"
local STAGED = "AsuraBossSkinStaged"
local BLEND_TIME = 0.25

type Joint = { Bone: Bone, Rest: CFrame }
type Glow = { Bone: Bone, Socket: Attachment, Light: PointLight }
type Session = {
	Skin: Model, Actor: Model, Root: BasePart, Rig: Orbits.Rig, Joints: { [string]: Joint },
	Head: Bone, Anchors: Orbits.Anchors, Glows: { Glow }, Connections: { RBXScriptConnection },
	ClothSpring: Orbits.Spring, CrownSpring: Orbits.Spring, Cast: number,
	PreviousPosition: Vector3?, PreviousVelocity: Vector3, PreviousHead: CFrame?,
	Attack: string?, AttackStarted: number, AttackChangedAt: number?, Telegraph: string?,
	PhaseStamp: string?, Timeline: Encounter.PhaseTimeline?,
	Positions: { Vector3 }, BlendFrom: { Vector3 }?, BlendStarted: number,
	State: string?, Resting: boolean,
}

local sessions: { [Model]: Session } = {}
local waiting: { [Model]: boolean } = {}
local beat: RBXScriptConnection? = nil

local function debugState(s: Session, state: string)
	if state == s.State then return end
	s.State = state
	s.Skin:SetAttribute("AsuraOrbitState", state)
end

local function setLights(s: Session, enabled: boolean)
	for _, glow in s.Glows do
		-- Lights use Attachment.WorldPosition, so place the socket at the animated bone's position.
		if enabled then glow.Socket.WorldPosition = glow.Bone.TransformedWorldCFrame.Position end
		if glow.Light.Enabled ~= enabled then glow.Light.Enabled = enabled end
	end
end

local function rest(s: Session)
	if s.Resting then return end
	s.Resting = true
	for _, joint in s.Joints do joint.Bone.Transform = CFrame.identity end
	setLights(s, false)
	s.PreviousPosition, s.PreviousVelocity, s.PreviousHead = nil, Vector3.zero, nil
	s.ClothSpring, s.CrownSpring, s.Cast = Orbits.RestSpring, Orbits.RestSpring, 0
	s.BlendFrom = nil
	table.clear(s.Positions)
end

local function close(skin: Model)
	local s = sessions[skin]
	if not s then return end
	sessions[skin] = nil
	for _, connection in s.Connections do connection:Disconnect() end
	rest(s)
	for _, glow in s.Glows do glow.Socket:Destroy() end
	skin:SetAttribute("AsuraOrbitState", nil)
end

local function stopIfIdle()
	if beat and not next(sessions) and not next(waiting) then
		beat:Disconnect()
		beat = nil
	end
end

local function light(bone: Bone, name: string, color: Color3, range: number, brightness: number): Glow
	local socket = Instance.new("Attachment")
	socket.Name, socket.Parent = name .. "Socket", bone
	local point = Instance.new("PointLight")
	point.Name = name
	point.Color, point.Range, point.Brightness = color, range, brightness
	point.Shadows, point.Enabled = false, false
	point.Parent = socket
	return { Bone = bone, Socket = socket, Light = point }
end

local function build(skin: Model, rig: Orbits.Rig, now: number): Session?
	local actor = skin.Parent
	if not actor or not actor:IsA("Model") then return nil end
	local root = actor:FindFirstChild("HumanoidRootPart")
	local mesh = skin:FindFirstChild("RootPart", true)
	local skeleton = mesh and mesh:IsA("BasePart") and mesh:FindFirstChild("Root")
	if not root or not root:IsA("BasePart") or not skeleton or not skeleton:IsA("Bone") then return nil end

	local found: { [string]: Bone } = { Root = skeleton }
	for _, instance in skeleton:GetDescendants() do
		if instance:IsA("Bone") then found[instance.Name] = instance end
	end
	local head, chest = found.Head, found.Spine2
	if not head or not chest then return nil end
	local joints: { [string]: Joint } = {}
	local rootFrame = root.CFrame
	for _, name in rig.BoneNames do
		local bone = found[name]
		if not bone then return nil end
		joints[name] = { Bone = bone, Rest = rootFrame:ToObjectSpace(bone.WorldCFrame) }
	end

	local scale = math.max(actor:GetScale(), 0.1)
	local glows = { light(joints.StaffOrb.Bone, "AsuraWuStaffLight", Color3.fromRGB(170, 140, 255), 9 * scale, 0.85) }
	local halo = joints.HaloRoot
	if halo then table.insert(glows, light(halo.Bone, "AsuraWuHaloLight", Color3.fromRGB(190, 28, 56), 11 * scale, 0.65)) end
	local s: Session = {
		Skin = skin, Actor = actor, Root = root, Rig = rig, Joints = joints, Head = head, Glows = glows,
		Anchors = {
			Chest = rootFrame:PointToObjectSpace(chest.WorldPosition).Y,
			Low = joints.Root.Rest.Y + 0.5 * scale,
			StaffOrb = joints.StaffOrb.Rest.Position, Scale = scale,
		},
		Connections = {}, ClothSpring = Orbits.RestSpring, CrownSpring = Orbits.RestSpring, Cast = 0,
		PreviousVelocity = Vector3.zero, AttackStarted = now, AttackChangedAt = now,
		Positions = {}, BlendStarted = now, Resting = true,
	}
	table.insert(s.Connections, actor:GetAttributeChangedSignal("AsuraBossAttack"):Connect(function()
		s.AttackChangedAt = Workspace:GetServerTimeNow()
	end))
	table.insert(s.Connections, skin.DescendantRemoving:Connect(function(instance)
		if sessions[skin] ~= s then return end
		if instance ~= mesh and (not instance:IsA("Bone") or found[instance.Name] ~= instance) then return end
		close(skin)
		if skin:IsDescendantOf(Workspace) and CollectionService:HasTag(skin, TAG) then waiting[skin] = true end
	end))
	return s
end

local function crossfade(s: Session, now: number)
	if #s.Positions == 0 then return end
	s.BlendFrom, s.BlendStarted = table.clone(s.Positions), now
end

local function attackState(s: Session, now: number): Orbits.State
	local changedAt = s.AttackChangedAt
	local value = s.Actor:GetAttribute("AsuraBossAttack")
	local raw = s.Actor:GetAttribute("AsuraTelegraph")
	local stamp = if type(raw) == "string" then raw else nil
	local newStamp = stamp ~= s.Telegraph
	if changedAt or newStamp then
		s.AttackChangedAt, s.Telegraph = nil, stamp
		local attack = if type(value) == "string" then Orbits.attackName(value) else nil
		local id, release = string.match(stamp or "", "^[^|]+|([^|]+)|([%d.]+)$")
		local impact = tonumber(release)
		if attack and (changedAt or (id == attack and impact)) then
			local started = changedAt or now
			if newStamp and id == attack and impact then
				started = impact - Orbits.windup(attack)
			end
			if attack ~= s.Attack or math.abs(started - s.AttackStarted) > 0.001 then
				crossfade(s, now)
				s.Attack, s.AttackStarted = attack, started
			end
		elseif not attack and s.Attack and now - s.AttackStarted < Orbits.activeEnd(s.Attack) - 0.08 then
			crossfade(s, now)
			s.Attack = nil
		end
	end

	local phase = s.Actor:GetAttribute(Encounter.PhaseTimelineAttribute)
	local phaseStamp = if type(phase) == "string" then phase else nil
	if phaseStamp ~= s.PhaseStamp then
		s.PhaseStamp, s.Timeline = phaseStamp, Encounter.readPhaseTimeline(phaseStamp)
		crossfade(s, now)
	end
	local timeline = s.Timeline
	if timeline then
		local state = Orbits.transition(now - timeline.Start, timeline.Reveal - timeline.Start, timeline.Ends - timeline.Start)
		if state then return state end
	end
	return Orbits.state(s.Attack, now - s.AttackStarted)
end

local function translate(joint: Joint, offset: Vector3)
	joint.Bone.Transform = CFrame.new(joint.Rest:VectorToObjectSpace(offset))
end

local function turn(joint: Joint, angles: Vector3)
	joint.Bone.Transform = Bones.transform(joint.Rest, angles.X, angles.Y, angles.Z)
end

local function pose(s: Session, now: number, dt: number, state: Orbits.State)
	s.Resting = false
	debugState(s, state.Name)

	local rootFrame = s.Root.CFrame
	local epochAttribute = s.Actor:GetAttribute("AsuraOrbitEpoch")
	local epoch = if type(epochAttribute) == "number" then epochAttribute else 0
	local time, scale = now - epoch, s.Anchors.Scale
	local bob = Vector3.yAxis * Orbits.hover(time, scale)
	s.Cast += (state.Cast - s.Cast) * (1 - math.exp(-18 * math.min(dt, 1 / 20)))
	translate(s.Joints.Root, bob)
	translate(s.Joints.StaffOrb, Vector3.yAxis * Orbits.staffLift(time, scale, s.Cast))
	if state.Name == "Transition" then
		s.Anchors.StaffOrb = rootFrame:PointToObjectSpace(s.Joints.StaffOrb.Bone.TransformedWorldCFrame.Position) - bob
	end

	local from = s.BlendFrom
	local alpha = Orbits.smoothstep((now - s.BlendStarted) / BLEND_TIME)
	if alpha == 1 then s.BlendFrom = nil end
	for index, name in s.Rig.Props do
		local joint = s.Joints[name]
		local position = Orbits.pose(index, now, epoch, joint.Rest.Position, s.Anchors, state)
		if from and alpha < 1 then position = from[index]:Lerp(position, alpha) end
		s.Positions[index] = position
		translate(joint, position - joint.Rest.Position)
	end

	local halo = s.Joints.HaloRoot
	if halo then
		turn(halo, Orbits.haloTilt(time))
		for index, name in s.Rig.Halo do
			local joint = s.Joints[name]
			translate(joint, Orbits.haloOffset(index, time, joint.Rest.Position - halo.Rest.Position))
		end
	end

	-- Anchored scripted moves have no assembly velocity, so sample displacement including the hover.
	local position = rootFrame:PointToWorldSpace(bob)
	local previous = s.PreviousPosition
	if previous and dt > 0.0001 then
		local velocity = (position - previous) / dt
		local acceleration = (velocity - s.PreviousVelocity) / dt
		s.ClothSpring = Orbits.stepCloth(s.ClothSpring, rootFrame:VectorToObjectSpace(velocity) / scale,
			rootFrame:VectorToObjectSpace(acceleration) / scale, dt)
		s.PreviousVelocity = velocity
	end
	s.PreviousPosition = position
	for _, chain in s.Rig.Chains do
		for index, name in chain.Bones do turn(s.Joints[name], Orbits.clothAngles(s.ClothSpring, time, chain, index, s.Cast)) end
	end

	if #s.Rig.Strings > 0 then
		local head = s.Head.TransformedWorldCFrame.Rotation
		local previousHead = s.PreviousHead
		if previousHead and dt > 0.0001 then
			local axis, angle = previousHead:ToObjectSpace(head):ToAxisAngle()
			local angularVelocity = if angle > 0.0001
				then rootFrame:VectorToObjectSpace(previousHead:VectorToWorldSpace(axis)) * (angle / dt)
				else Vector3.zero
			s.CrownSpring = Orbits.stepCrown(s.CrownSpring, angularVelocity, dt)
		end
		s.PreviousHead = head
		for index, name in s.Rig.Strings do turn(s.Joints[name], Orbits.crownAngles(s.CrownSpring, time, index)) end
	end
	setLights(s, s.Skin.Name ~= STAGED)
end

local function step(dt: number)
	local now = Workspace:GetServerTimeNow()
	for skin in waiting do
		local template = skin:GetAttribute("Template")
		if type(template) ~= "string" then continue end
		local rig = Orbits.Rigs[template]
		if not rig then waiting[skin] = nil; continue end
		local s = build(skin, rig, now)
		if s then sessions[skin], waiting[skin] = s, nil end
	end

	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for skin, s in sessions do
		if s.Root.Parent ~= s.Actor or skin.Parent ~= s.Actor then
			close(skin)
			if skin:IsDescendantOf(Workspace) then waiting[skin] = true end
			continue
		end
		local state = attackState(s, now)
		if s.Actor:GetAttribute("AsuraAuthoredMotion") == true or (s.Root.Position - eye).Magnitude > Motion.Range then
			rest(s)
			debugState(s, "IdleOrbit")
			continue
		end
		pose(s, now, dt, state)
	end
	stopIfIdle()
end

local function add(item: Instance)
	if not item:IsA("Model") or sessions[item] then return end
	waiting[item] = true
	if not beat then beat = RunService.Heartbeat:Connect(step) end
end

local function remove(item: Instance)
	if not item:IsA("Model") then return end
	waiting[item] = nil
	close(item)
	stopIfIdle()
end

local started = false
function BossOrbits.start()
	if started then return end
	started = true
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, item in CollectionService:GetTagged(TAG) do add(item) end
end

return BossOrbits
