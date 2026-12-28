--!strict
-- Drives a skinned boss on this client: every limb's bone follows its R15 limb, every garment bone follows the cloth simulation (ClothSim). Cosmetic only: nothing here touches
-- gameplay, and the server never reads a bone. One session per tagged skin (BossSkin.attach tags it), so a phase swap, reset, respawn, streamed-out model or destroyed actor ends its
-- session through the tag itself; there is nothing else to clean up. Graphics tier and reduced effects choose the simulation rate, never whether the body moves.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local Sim = require(Shared.ClothSim)
local Rigs = require(Shared.BossRigs)
local Comfort = require(Shared.EffectsPreference) :: any
local PresentationData = require(Shared.ShenPresentationData)
local JointData = require(Shared.BossJointData) :: any
local Joints = require(script.Parent.BossJoints)

local Cloth = {}
Cloth.Tag = "AsuraSkinnedBoss"
local FAR, VERY_FAR, TELEPORT = 160, 320, 60
Cloth.Rates = table.freeze({ Low = { Step = 1 / 30, Passes = 1 }, Mid = { Step = 1 / 60, Passes = 2 }, High = { Step = 1 / 60, Passes = 3 } })

type Session = { Skin: Model, Actor: Model, Root: BasePart, Bone: Bone, State: any, Limbs: { BasePart }, RestInverse: { CFrame }, LimbBones: { Bone }, LimbAt: { CFrame }, LimbAtInverse: { CFrame },
	ClothBones: { Bone }, ClothAtInverse: { CFrame }, Drawn: { CFrame }, M: { number }, Clock: number, Last: Vector3?, HitMark: any, Dropped: boolean?, Crowd: boolean, Share: number, Away: number, Dressed: boolean, From: CFrame?, Extra: Extra?, JawRow: number? }
-- a body with joints beyond the limbs (BossJoints): the bones to draw and what each frame needs for them
type Extra = { Data: any, Grip: any, Scale: number, State: Joints.State, Moves: { [string]: CFrame }, Names: { string }, Bones: { Bone }, At: { CFrame }, Drop: number, Animator: Animator? }
local sessions: { [Model]: Session } = {}
local waiting: { [Model]: boolean } = {}
local crowd: { Session } = {}
local beat: RBXScriptConnection? = nil

local clipTurns = Joints.turns(Shared)

local function clothData(template: string): any
	local look, phase = string.match(template, "^AsuraBoss_(.+)_P(%d)$")
	if look == "GrandmasterShen" then return require(Shared.ShenClothData)[tonumber(phase) :: number] end
	if template == "AsuraBoss_GrandmasterShen_P1_V1" then return require(Shared.ShenNewClothData) end -- with his jaw and the necklace's 17 beads
	if template == "AsuraBoss_CorruptWanderingMonk_V1" then return require(Shared.ListenerClothData) end
	return nil
end

-- Everything a frame needs, or nil while the actor is still streaming in.
local function build(skin: Model): Session?
	local actor = skin.Parent
	if not actor or not actor:IsA("Model") then return nil end
	local template = skin:GetAttribute("Template")
	if type(template) ~= "string" then return nil end
	local data, def = clothData(template), (Rigs.ByTemplate :: any)[template]
	local root = actor:FindFirstChild("HumanoidRootPart")
	if not data or not def or not root or not root:IsA("BasePart") then return nil end
	local found: { [string]: Bone } = {}
	for _, d in skin:GetDescendants() do
		if d:IsA("Bone") then found[d.Name] = d end
	end
	local rootBone = found.Root
	if not rootBone then return nil end
	local scale = actor:GetScale()
	local rest = Rigs.rest(actor, def)
	local s: Session = { Skin = skin, Actor = actor, Root = root, Bone = rootBone, State = Sim.new(data, scale), Limbs = {}, RestInverse = {}, LimbBones = {}, LimbAt = {}, LimbAtInverse = {},
		ClothBones = {}, ClothAtInverse = {}, Drawn = {}, M = table.create(#data.limbs * 12, 0), Clock = 0, Last = nil, Crowd = data.crowd == true, Share = 2, Away = 0, Dressed = false, From = nil }
	for i, name in data.limbs do
		local limb = actor:FindFirstChild(name)
		local bone = found["Sk_" .. name]
		if name == "Jaw" then -- the beard hangs from it: no R15 part, BossJoints says where it is
			if not bone then return nil end
			s.JawRow = i
			continue
		end
		if not limb or not limb:IsA("BasePart") then return nil end
		if name == "Glaive" then -- the weapon is a collider for the cloth; it has its own joint and no skin bone
			s.Limbs[i], s.RestInverse[i] = limb, CFrame.new((def.Helpers :: any)[1].At * scale):Inverse()
			continue
		end
		if not bone or not rest[name] then return nil end
		s.Limbs[i], s.RestInverse[i], s.LimbBones[i] = limb, rest[name]:Inverse(), bone
		s.LimbAt[i], s.LimbAtInverse[i] = bone.CFrame, bone.CFrame:Inverse()
	end
	for k, f in s.State.bones do
		local info = data.bones[f.bone + 1]
		local bone = found[info.name]
		if not bone then return nil end
		s.ClothBones[k], s.ClothAtInverse[k] = bone, bone.CFrame:Inverse()
	end
	if JointData[template] and found.Sk_Chest then
		local more = JointData[template]
		local humanoid = actor:FindFirstChildOfClass("Humanoid")
		local e: Extra = { Data = more, Grip = def.Grip, Scale = scale, State = { Right = 1, Left = 1 }, Moves = {}, Names = table.clone(Joints.Redrawn), Bones = {}, At = {},
			Drop = if humanoid then humanoid.HipHeight + root.Size.Y * 0.5 else 3, Animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil }
		for _, j in more.Joints do table.insert(e.Names, j.Name) end
		for i, name in e.Names do
			local bone = found["Sk_" .. name]
			if not bone then return nil end
			e.Bones[i], e.At[i] = bone, bone.CFrame
		end
		s.Extra = e
	end
	return s
end

local function savedQuality(): any
	return (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
end

local function rates(): any
	local ok, value = pcall(savedQuality)
	return (Cloth.Rates :: any)[PresentationData.tier(if ok and type(value) == "number" then value else 0, Comfort.reduced())]
end

-- A step is about 3.9 ms (12 Nov 2026), and a slow frame asks for up to three of them. Seconds spent under 48 frames a second add up,
-- seconds above it take away; past STRAIN the robe goes to the Low rate until nobody wearing one is left. Pure.
local STRAIN = 4
local strain, lean = 0, false
function Cloth.strain(was: number, dt: number): number
	return if dt > 1 / 48 then math.min(was + math.min(dt, 0.25), STRAIN + 1) else math.max(was - dt, 0)
end

-- Ordinary foes come in groups (cloth data with `crowd`), so their skirts share one budget: the nearest three move as a boss's does, the next three at the Low
-- rate, and the others, or any past NEAR studs, keep their last folds and ride the hips (Cloth.rest). One already moving counts as KEEP studs nearer, so two foes
-- side by side do not take turns. Sets each one's Share: 2, 1 or 0. Pure.
local FULL, HALF, NEAR, KEEP = 3, 3, 60, 6
function Cloth.share(crowd: { any })
	table.sort(crowd, function(a, b) return a.Away - (if a.Share > 0 then KEEP else 0) < b.Away - (if b.Share > 0 then KEEP else 0) end)
	for i, s in crowd do
		s.Share = if s.Away > NEAR + (if s.Share > 0 then KEEP else 0) or i > FULL + HALF then 0 elseif i > FULL then 1 else 2
	end
end

-- A skirt at rest. Its folds hang from the skeleton's Root, which stands with HumanoidRootPart and not with the hips, so Root itself is carried by what the hips
-- (their motion in its frame) have done since `from`, and the waist bone, which already follows the hips, gives that back. Returns both Transforms. Pure.
function Cloth.rest(hips: CFrame, from: CFrame, waistAt: CFrame): (CFrame, CFrame)
	return hips * from:Inverse(), waistAt:Inverse() * from * waistAt
end

-- (24 Dec 2026) What a bone was given does not outlast the frame: in the Monk's first film the robe sprang back to its sculpted shape for single frames, about one in
-- six, all through a fight. A frame without a cloth step writes the last folds again.
function Cloth.hold(bones: { any }, drawn: { any })
	for k, at in drawn do bones[k].Transform = at end
end

-- One frame of one skin. False if the cloth took no step, so its folds must be held.
local function run(s: Session, dt: number, rate: any, eye: Vector3, asleep: boolean?): boolean
	local M, limbs, inverse = s.M, s.Limbs, s.RestInverse
	-- the importer's skeleton sits turned from the rig's authored space (180 degrees about Y); a bone's rest is in the skeleton's frame, the limbs and the cloth are in the rig's
	local rootBone = s.Bone.WorldCFrame
	local rootInverse = rootBone:Inverse()
	local rootAt = s.Root.CFrame:ToObjectSpace(rootBone)
	local turn = rootAt.Rotation
	local position = s.Root.Position
	local away = (position - eye).Magnitude
	local extra = s.Extra
	if extra then table.clear(extra.Moves) end
	for i, limb in limbs do
		local d = limb.CFrame * inverse[i]
		local o = (i - 1) * 12
		M[o + 1], M[o + 2], M[o + 3], M[o + 4], M[o + 5], M[o + 6], M[o + 7], M[o + 8], M[o + 9], M[o + 10], M[o + 11], M[o + 12] = d:GetComponents()
		local limbBone = s.LimbBones[i]
		if limbBone then limbBone.Transform = s.LimbAtInverse[i] * rootInverse * d * rootAt * s.LimbAt[i] end
		if extra then extra.Moves[limb.Name] = d end
	end
	if extra then
		s.State.floorY = position.Y - extra.Drop
		extra.State.Jaw, extra.State.Lids = s.Actor:GetAttribute("AsuraJaw") :: any, s.Actor:GetAttribute("AsuraLids") :: any -- a scene speaks and blinks through these (0 to 1)
		local on = workspace:GetAttribute("AsuraBossJoints") == true
		Joints.solve(extra.Data, extra.Moves, extra.Scale, position.Y - extra.Drop, extra.Grip, extra.State, dt, on,
			if on and extra.Animator then Joints.voices(extra.Animator:GetPlayingAnimationTracks(), clipTurns) else nil)
		if s.JawRow then
			local o = (s.JawRow - 1) * 12
			M[o + 1], M[o + 2], M[o + 3], M[o + 4], M[o + 5], M[o + 6], M[o + 7], M[o + 8], M[o + 9], M[o + 10], M[o + 11], M[o + 12] = extra.Moves.Jaw:GetComponents()
		end
		for i, name in extra.Names do extra.Bones[i].Transform = extra.At[i]:Inverse() * rootInverse * extra.Moves[name] * rootAt * extra.At[i] end
	end
	-- a teleport is not motion: the cloth arrives with him rather than streaming across the map
	if (s.Last and (position - s.Last).Magnitude > TELEPORT) or (s.Clock < 0 and not asleep) then Sim.reset(s.State, M); s.Clock = 0 end
	s.Last = position
	local step = rate.Step
	-- a blow lands: the robe takes it the way the body does (AIService: AsuraHitFrom, AsuraHitMark)
	local mark = s.Actor:GetAttribute("AsuraHitMark")
	if mark ~= s.HitMark then
		local from = s.Actor:GetAttribute("AsuraHitFrom")
		if s.HitMark ~= nil and typeof(from) == "Vector3"
			and from.X == from.X and from.Z == from.Z
			and math.abs(from.X) < math.huge and math.abs(from.Z) < math.huge then
			Sim.impulse(s.State, -from.X, 0.15, -from.Z, 11, step)
		end
		s.HitMark = mark
	end
	-- (2026-11-06) defeated (EnemyDissolve's AsuraDissolve): what his power held up falls to the floor under him
	if not s.Dropped and s.Actor:GetAttribute("AsuraDissolve") ~= nil then
		s.Dropped = true
		local humanoid = s.Actor:FindFirstChildOfClass("Humanoid")
		Sim.drop(s.State, position.Y - (if humanoid then humanoid.HipHeight + s.Root.Size.Y * 0.5 else 3))
	end
	if asleep then -- waking, it starts from the sculpt on the body as it stands then
		local hips = rootInverse * limbs[1].CFrame * inverse[1] * rootAt -- data.limbs[1] is LowerTorso
		s.From = s.From or (if s.Dressed then hips else CFrame.identity)
		s.Bone.Transform, s.LimbBones[1].Transform = Cloth.rest(hips, s.From :: CFrame, s.LimbAt[1])
		s.Clock = -1
		return false
	elseif s.From then
		s.Bone.Transform, s.From = CFrame.identity, nil
	end
	if away > VERY_FAR then return false end -- too far to read: the body still follows, the cloth rests on its last pose
	if away > FAR then step = math.max(step, 1 / 20) end
	s.Clock = math.min(s.Clock + dt, step * 3)
	local moved = false
	while s.Clock >= step do
		s.Clock -= step
		Sim.step(s.State, M, step, Sim.DefaultWind, rate.Passes)
		moved = true
	end
	if not moved then return false end
	s.Dressed = true
	local State = s.State
	local X, Y, Z, R = State.x, State.y, State.z, State.R
	for k, f in State.bones do
		local o = (k - 1) * 9
		local i = f.i
		s.Drawn[k] = s.ClothAtInverse[k] * rootInverse * CFrame.new(X[i], Y[i], Z[i], R[o + 1], R[o + 2], R[o + 3], R[o + 4], R[o + 5], R[o + 6], R[o + 7], R[o + 8], R[o + 9]) * turn
		s.ClothBones[k].Transform = s.Drawn[k]
	end
	return true
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for skin in waiting do
		local template = skin:GetAttribute("Template")
		if type(template) == "string" and not clothData(template) then
			waiting[skin] = nil -- no cloth to simulate (a creature's bones are BossBones'); stop polling it every frame
			continue
		end
		local s = build(skin)
		if s then
			sessions[skin], waiting[skin] = s, nil
		end
	end
	local awake = false -- a resting skirt costs nothing, so it does not keep the Low rate on
	for _, s in sessions do awake = awake or s.Share > 0 end
	strain = if awake then Cloth.strain(strain, dt) else 0
	lean = awake and (lean or strain > STRAIN)
	local rate = if lean then Cloth.Rates.Low else rates()
	table.clear(crowd)
	for _, s in sessions do
		if s.Crowd and s.Root.Parent then
			s.Away = (s.Root.Position - eye).Magnitude
			table.insert(crowd, s)
		end
	end
	Cloth.share(crowd)
	for skin, s in sessions do
		if not s.Root.Parent or not s.Bone.Parent then
			sessions[skin], waiting[skin] = nil, true -- part of him streamed out; picks up when it returns
			continue
		end
		if not run(s, dt, if s.Share == 1 then Cloth.Rates.Low else rate, eye, s.Share == 0) then Cloth.hold(s.ClothBones, s.Drawn) end
	end
	if not next(sessions) and not next(waiting) and beat then
		beat:Disconnect()
		beat = nil
	end
end

-- (2026-11-06) A next form staged ahead of its reveal (BossSkin.stage) is drawn all but invisibly on this client until the server shows it, so its meshes
-- and maps are already on the GPU at the reveal (a first draw used to stall the frame on a bare, untextured body). Local only: the server's reveal sets
-- each piece's real transparency, which replaces this one. Pieces the template keeps hidden are left alone.
local WARM = 0.985
local function warm(skin: Model)
	local function one(d: Instance)
		local t = d:GetAttribute("AsuraStagedT")
		if d:IsA("BasePart") and type(t) == "number" and t < 1 and d.Transparency >= 1 then d.Transparency = WARM end
	end
	for _, d in skin:GetDescendants() do one(d) end
	local added = skin.DescendantAdded:Connect(one)
	skin:GetPropertyChangedSignal("Name"):Once(function() added:Disconnect() end) -- revealed: the server owns every value from here
end

local function add(item: Instance)
	if not item:IsA("Model") then return end
	if item.Name == "AsuraBossSkinStaged" then warm(item) end
	waiting[item] = true
	if not beat then beat = RunService.Heartbeat:Connect(step) end
end

local function remove(item: Instance)
	if not item:IsA("Model") then return end
	sessions[item], waiting[item] = nil, nil
end

local started = false
function Cloth.start()
	if started then return end
	started = true
	require(script.Parent.BossBones).start() -- the same tag: a skinned creature's skeleton
	require(script.Parent.BossOrbits).start() -- Sovereign Wu's orbiting charms, bloodflame orbs and halo (WuOrbits)
	CollectionService:GetInstanceAddedSignal(Cloth.Tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Cloth.Tag):Connect(remove)
	for _, item in CollectionService:GetTagged(Cloth.Tag) do add(item) end
end

return Cloth
