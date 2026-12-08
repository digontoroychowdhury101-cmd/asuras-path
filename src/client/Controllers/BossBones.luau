--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/BossBones
-- Moves the skeleton of a skinned creature boss on this client until its authored clips are uploaded. BossSkin tags the
-- skin AsuraSkinnedBoss; a skin whose template has a bone map (CreatureBones.Maps) gets a session here, and each mapped
-- bone turns with its CreatureMotion role: legs trot with ground speed, the jaw opens for grabs and breath, the neck dips
-- into a lunge, the shoulders sway and the tail sweeps. Cosmetic only: the server never reads a bone, so the root, the
-- hurtboxes and the hull are unchanged. An authored track (BossAnimations: AsuraAuthoredMotion) owns the bones while it plays.
-- A phase swap, reset or streamed-out skin ends the session through the tag.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local Map = require(Shared.CreatureBones)
local Motion = require(script.Parent.CreatureMotion)

local Bones = {}
Bones.Tag = "AsuraSkinnedBoss"

type Link = { Bone: Bone, Role: string, Weight: number, Rest: CFrame }
type Flex = { Bone: Bone, Role: string, Weight: number, Rest: CFrame }
type Session = { Skin: Model, Actor: Model, Root: BasePart, Links: { Link }, Gait: number, Resting: boolean, Profile: Map.Gait?, Flex: { Flex }, Hips: Bone?, HipsRest: CFrame,
	Hover: Map.Hover?, Heave: Bone?, HeaveRest: CFrame, Air: number,
	Aloft: boolean, Changed: number, Attack: string?, AttackAt: number, Fresh: boolean, Track: Map.Track }
local sessions: { [Model]: Session } = {}
local waiting: { [Model]: boolean } = {}
local clock = 0
local beat: RBXScriptConnection? = nil

-- Everything a frame needs, or nil while the actor or a bone is still streaming in.
local function build(skin: Model, map: { Map.Link }, profile: Map.Gait?, hover: Map.Hover?): Session?
	local actor = skin.Parent
	if not actor or not actor:IsA("Model") then return nil end
	local root = actor:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local found: { [string]: Bone } = {}
	for _, d in skin:GetDescendants() do
		if d:IsA("Bone") then found[d.Name] = d end
	end
	local links: { Link } = {}
	for _, entry in map do
		local bone = found[entry.Bone]
		if not bone then return nil end
		bone.Transform = CFrame.identity
		table.insert(links, { Bone = bone, Role = entry.Role, Weight = entry.Weight, Rest = root.CFrame:ToObjectSpace(bone.WorldCFrame) })
	end
	-- a planted-foot gait (CreatureBones.Gaits) also folds the knee and levels the foot of each swinging leg
	local flex: { Flex } = {}
	for name, f in if profile then profile.Flex else {} do
		local bone = found[name]
		if not bone then return nil end
		table.insert(flex, { Bone = bone, Role = f.Role, Weight = f.Weight, Rest = root.CFrame:ToObjectSpace(bone.WorldCFrame) })
	end
	local hips = if profile then found[profile.Hips] else nil
	if profile and not hips then return nil end
	-- a winged creature heaves its body on each wing beat aloft (CreatureBones.Hover)
	local heave = if hover then found[hover.Hips] else nil
	if hover and not heave then return nil end
	return { Skin = skin, Actor = actor, Root = root, Links = links, Gait = 0, Resting = false, Profile = profile, Flex = flex,
		Hips = hips, HipsRest = if hips then root.CFrame:ToObjectSpace(hips.WorldCFrame) else CFrame.identity,
		Hover = hover, Heave = heave, HeaveRest = if heave then root.CFrame:ToObjectSpace(heave.WorldCFrame) else CFrame.identity, Air = 0,
		Aloft = false, Changed = -math.huge, Attack = nil, AttackAt = -math.huge, Fresh = true, Track = {} }
end

local function rest(s: Session)
	if s.Resting then return end
	s.Resting = true
	for _, l in s.Links do l.Bone.Transform = CFrame.identity end
	if s.Hips then s.Hips.Transform = CFrame.identity end
	if s.Heave then s.Heave.Transform = CFrame.identity end
	s.Air = 0
	s.Fresh, s.Changed = true, -math.huge -- back in range, the first frame records the state without a landing or take-off
	table.clear(s.Track)
end

local function step(dt: number)
	clock += dt
	for skin in waiting do
		local template = skin:GetAttribute("Template")
		local map = if type(template) == "string" then Map.Maps[template] else nil
		if type(template) == "string" and not map then
			waiting[skin] = nil -- a skin with no creature bones (Shen's cloth is BossCloth's)
			continue
		end
		local s = if map then build(skin, map, Map.Gaits[template :: string], Map.Hover[template :: string]) else nil
		if s then sessions[skin], waiting[skin] = s, nil end
	end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for skin, s in sessions do
		if not s.Root.Parent or s.Skin.Parent ~= s.Actor then
			sessions[skin] = nil
			if skin.Parent then waiting[skin] = true end -- part of him streamed out; picks up when it returns
			continue
		end
		if s.Actor:GetAttribute("AsuraAuthoredMotion") == true then rest(s); continue end
		if (s.Root.Position - eye).Magnitude > Motion.rangeFor(s.Actor) then continue end
		s.Resting = false
		local scale = math.max(s.Actor:GetScale(), 0.1)
		local velocity = s.Root.AssemblyLinearVelocity
		local profile = s.Profile
		-- a measured gait (CreatureBones.Gaits Measured) paces the stride by the root's actual travel, not its velocity
		local measured = if profile then profile.Measured else nil
		local ground = Vector3.new(velocity.X, 0, velocity.Z)
		if measured and s.Root.Anchored then
			-- a leap, orbit or teleport flies the anchored body (BossMotion): the legs do not run through the air, and the
			-- landing starts a fresh window rather than counting the flight as a stride
			table.clear(s.Track)
			ground = Vector3.new(0, 0, 0)
		elseif measured then
			local at = s.Root.Position / scale
			local vx, vz = Map.measure(measured, s.Track, clock, at.X, at.Z)
			ground = Vector3.new(vx, 0, vz) * scale
		end
		local speed = ground.Magnitude / scale
		local stride
		if profile then
			-- the planted foot keeps pace with the ground; walking backwards runs the wave backwards
			local rate
			rate, stride = Map.cadence(profile, speed)
			s.Gait += dt * rate * (if (if measured then ground else velocity):Dot(s.Root.CFrame.LookVector) < 0 then -1 else 1)
		else
			s.Gait += dt * speed * 0.9
			stride = math.clamp(speed / 10, 0, 1)
		end
		-- a stance-broken giant keeps its height and bows its head (BossTactics sets AsuraKneeling on a sculpt body)
		local attack = if s.Actor:GetAttribute("AsuraKneeling") == true then "Kneel" else s.Actor:GetAttribute("AsuraBossAttack")
		local airborne = s.Root.Anchored or math.abs(velocity.Y) > 12
		-- the Wyrm's wing events (take-off stroke, dive glide, landing flare, the wing sweep's raise) need when each began
		local wyrm: Motion.WyrmEvents? = nil
		if s.Hover then
			if s.Fresh then s.Aloft, s.Fresh = airborne, false
			elseif airborne ~= s.Aloft then s.Aloft, s.Changed = airborne, clock end
			local now = if type(attack) == "string" then attack else nil
			if now ~= s.Attack then s.Attack, s.AttackAt = now, clock end
			-- the breath's rear-back and glow count down to its server impact (AsuraTelegraph "class|move|impact")
			local tell = if now == "Breath" then s.Actor:GetAttribute("AsuraTelegraph") else nil
			local impact = if type(tell) == "string" then tonumber(string.match(tell, "|([^|]*)$")) else nil
			wyrm = { Since = clock - s.Changed, AttackFor = clock - s.AttackAt,
				ToImpact = if impact then impact - workspace:GetServerTimeNow() else nil }
		end
		-- a bone with two roles (the Titan's upper arm walks and spreads) takes both turns, in map order
		local pose: { [Bone]: CFrame } = {}
		for _, l in s.Links do
			local pitch, yaw, roll = Motion.angles(l.Role, clock, s.Gait, stride, if type(attack) == "string" then attack else nil, airborne, wyrm)
			local phase = if profile then Map.LegPhase[l.Role] else nil
			if phase then pitch = Map.Swing * stride * (Map.stance(s.Gait + phase)) end
			local turn = Map.transform(l.Rest, pitch * l.Weight, yaw * l.Weight, roll * l.Weight)
			local before = pose[l.Bone]
			pose[l.Bone] = if before then before * turn else turn
		end
		for _, f in s.Flex do
			local _, lift = Map.stance(s.Gait + Map.LegPhase[f.Role])
			local turn = Map.transform(f.Rest, (profile :: Map.Gait).Lift * stride * lift * f.Weight, 0, 0)
			local before = pose[f.Bone]
			pose[f.Bone] = if before then before * turn else turn
		end
		if s.Hips then
			-- the hips ride the planted leg: lower as its foot would rise at the ends of a stance, so the foot stays down
			local drop = -Map.plantedHeight(profile :: Map.Gait, s.Gait, stride) * scale
			local hips = s.Hips :: Bone
			pose[hips] = CFrame.new(s.HipsRest:VectorToObjectSpace(Vector3.new(0, drop, 0))) * (pose[hips] or CFrame.identity)
		end
		if s.Hover and s.Heave then
			-- the body rises and settles with each wing beat aloft; translation on Hips only, never on a limb
			s.Air += ((if airborne then 1 else 0) - s.Air) * math.min(1, dt * 2.5)
			local beatNow = Motion.wyrmBeat(if type(attack) == "string" then attack else nil, airborne, wyrm :: Motion.WyrmEvents)
			local lift = Map.heave(s.Hover, Motion.wyrmPhase(clock), s.Air, beatNow) * scale
			local heave = s.Heave :: Bone
			pose[heave] = CFrame.new(s.HeaveRest:VectorToObjectSpace(Vector3.new(0, lift, 0))) * (pose[heave] or CFrame.identity)
		end
		for bone, transform in pose do bone.Transform = transform end
	end
	if not next(sessions) and not next(waiting) and beat then
		beat:Disconnect()
		beat = nil
	end
end

local function add(item: Instance)
	if not item:IsA("Model") then return end
	waiting[item] = true
	if not beat then beat = RunService.Heartbeat:Connect(step) end
end

local function remove(item: Instance)
	if not item:IsA("Model") then return end
	sessions[item], waiting[item] = nil, nil
end

local started = false
function Bones.start()
	if started then return end
	started = true
	CollectionService:GetInstanceAddedSignal(Bones.Tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Bones.Tag):Connect(remove)
	for _, item in CollectionService:GetTagged(Bones.Tag) do add(item) end
end

return Bones
