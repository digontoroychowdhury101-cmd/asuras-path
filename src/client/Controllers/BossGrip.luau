--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/BossGrip
-- Anselm's polearm hangs from his hips, not from a hand. His clips key it into his fists, but while the game fades from one clip to the next, hands and polearm
-- each take their own way: measured on all 64 clips (25 Dec 2026), the right fist stood up to 1.9 studs off the haft for a tenth of a second, and the loose haft went
-- through his arm or belly. Each frame, after the Animator, the polearm is put back into the right fist, and during a fade turned to meet the left one, never
-- faster than TURN: a left hand passing close to the right one would whip it round. In a clip playing alone it is already there and nothing moves. Drawn on this client only: no hit, hurtbox or time reads it.
-- Off until it has been filmed in a fight: the Workspace attribute AsuraBossGrip = true turns it on, for this client or from the server for all.
local CollectionService = game:GetService("CollectionService")
local Rigs = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared.BossRigs)

local Grip = {}
local FADE = 0.2 -- seconds after a clip starts or stops in which two clips can be mixed (the longest fade)
local TURN = math.rad(240) -- a second; tried on 402 fades (tools/blender/boss_rigs/anselm/weapon/seat.py), 360 can be seen
local DEATH = 1 -- seconds into his death; at 1.4 it falls out of his hands

type Held = { Skin: Model, Actor: Model, Template: string, Weapon: AnimationConstraint, Right: { AnimationConstraint }, Left: { AnimationConstraint }, RightPalm: Vector3, LeftPalm: Vector3,
	Line: { Vector3 }, OneHand: { [string]: boolean }, Mixed: number, Turn: CFrame, Put: CFrame?, Wires: { RBXScriptConnection } }
local held: { [Model]: Held } = {}

local function drop(skin: Model)
	local h = held[skin]
	if h then for _, wire in h.Wires do wire:Disconnect() end end
	held[skin] = nil
end

-- The joints from the weapon's parent out to `bone`, nearest the parent first.
local function chain(actor: Model, def: Rigs.Def, bone: string, from: string): { AnimationConstraint }?
	local out: { AnimationConstraint } = {}
	while bone ~= from do
		local step: Rigs.Joint? = nil
		for _, joint in def.Joints do if joint.Bone == bone then step = joint end end
		local limb = actor:FindFirstChild(bone)
		local joint = step and limb and limb:FindFirstChild(step.Motor)
		if not step or not joint or not joint:IsA("AnimationConstraint") or not joint.Attachment0 or not joint.Attachment1 then return nil end
		table.insert(out, 1, joint)
		bone = step.Parent
	end
	return out
end

local function build(skin: Model): Held?
	local actor, template = skin.Parent, skin:GetAttribute("Template")
	local def: Rigs.Def? = if type(template) == "string" then (Rigs.ByTemplate :: any)[template] else nil
	if not def or not def.Grip or not actor or not actor:IsA("Model") or actor:GetAttribute("AsuraBossPhase") == 2 then return nil end -- his second form keeps its old body and shaft for now
	local grip, helper = def.Grip, nil :: Rigs.Helper?
	for _, one in def.Helpers do if one.Bone == grip.Weapon then helper = one end end
	local part = actor:FindFirstChild(grip.Weapon)
	local weapon = part and part:FindFirstChild(grip.Weapon)
	local humanoid = actor:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not helper or not animator or not weapon or not weapon:IsA("AnimationConstraint") or not weapon.Attachment0 or not weapon.Attachment1 then return nil end
	local right, left = chain(actor, def, "RightHand", helper.Parent), chain(actor, def, "LeftHand", helper.Parent)
	local rest = Rigs.rest(actor, def)
	if not right or not left or not rest.RightHand or not rest.LeftHand then return nil end
	local scale = actor:GetScale()
	local line = table.create(#grip.Line)
	for i, at in grip.Line do line[i] = (at - helper.At) * scale end
	local h: Held = { Skin = skin, Actor = actor, Template = template :: string, Weapon = weapon, Right = right, Left = left, RightPalm = rest.RightHand:PointToObjectSpace(grip.Right * scale),
		LeftPalm = rest.LeftHand:PointToObjectSpace(grip.Left * scale), Line = line, OneHand = grip.OneHand, Mixed = 0, Turn = CFrame.identity, Put = nil, Wires = {} }
	local function ends(track: AnimationTrack) track.Stopped:Once(function() h.Mixed = os.clock() end) end
	for _, track in animator:GetPlayingAnimationTracks() do ends(track) end
	table.insert(h.Wires, animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		h.Mixed = os.clock()
		ends(track)
	end))
	return h
end

local function follow(joints: { AnimationConstraint }): CFrame
	local at = CFrame.identity
	for _, joint in joints do at = at * (joint.Attachment0 :: Attachment).CFrame * joint.Transform * (joint.Attachment1 :: Attachment).CFrame:Inverse() end
	return at
end

-- After every other writer of joints (Bootstrap's PreSimulation), before physics places the limbs.
local last = 0
function Grip.step()
	local now = os.clock()
	local most = TURN * math.min(now - last, 0.1)
	last = now
	if workspace:GetAttribute("AsuraBossGrip") ~= true then
		for skin in held do drop(skin) end
		return -- the Animator writes the polearm anew each frame, so nothing of ours stays
	end
	for skin, h in held do
		if skin.Parent ~= h.Actor or not h.Actor.Parent or not h.Weapon.Parent or skin:GetAttribute("Template") ~= h.Template then drop(skin) end
	end
	for _, skin in CollectionService:GetTagged("AsuraSkinnedBoss") do
		if not skin:IsA("Model") or skin.Name == "AsuraBossSkinStaged" then continue end -- the next form waits unseen on the same actor
		local h = held[skin] or build(skin)
		if not h then continue end
		held[skin] = h
		local key = h.Actor:GetAttribute("AsuraAnimationPlaying")
		local clip = if type(key) == "string" then string.match(key, "^[^|]+") or "" else ""
		if string.sub(clip, -6) == "_Death" and now - h.Mixed > DEATH then continue end
		if h.Weapon.Transform == h.Put then continue end -- the Animator skipped this frame: that is our own place, not the clip's
		local a0, a1 = (h.Weapon.Attachment0 :: Attachment).CFrame, (h.Weapon.Attachment1 :: Attachment).CFrame
		local palm = follow(h.Right) * h.RightPalm
		local seated = Rigs.seat(a0 * h.Weapon.Transform * a1:Inverse(), h.Line, palm)
		local both = now - h.Mixed < FADE and not h.OneHand[clip]
		h.Turn = Rigs.toward(h.Turn, if both then Rigs.seat(seated, h.Line, palm, follow(h.Left) * h.LeftPalm).Rotation * seated.Rotation:Inverse() else CFrame.identity, most)
		h.Weapon.Transform = a0:Inverse() * CFrame.new(palm) * h.Turn * CFrame.new(-palm) * seated * a1
		h.Put = h.Weapon.Transform
	end
end

return Grip
