--!nonstrict
-- Boss rig pivots (src/shared/BossRigs.luau) on emulated AnimationConstraint rigs: Lune's datatypes through tools/roblox_shim.luau, so
-- this checks the attachment arithmetic, not the engine's joint solver or a Studio view. Every template's joint points land where it
-- says with the limbs left where they were, its helper bones sit on their points, a repeat apply changes nothing, and a form change
-- re-points a helper the earlier form built. (2026-11-11) Grandmaster Shen's phase 2 kept phase 1's glaive point: apply() skipped the
-- helper phase 1 had built, so the weapon sat 0.17 off his grip in every phase 2 clip (Studio playback of the exported clips against
-- the solver, outputs/grandmaster-shen-2026-11-05/repair/windows-pass-2026-11-09/REPORT.md).
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Rigs = Scene.load("src/shared/BossRigs.luau", {})
local CF, Instance = Scene.CF, roblox.Instance

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a, b) return a ~= nil and b ~= nil and (a - b).Magnitude <= 1e-4 end

-- A default-proportioned R15 rig whose joints are AnimationConstraints at stock points (halfway between the two parts' centres).
local function rig(def)
	local actor = Scene.rig("Boss")
	for _, joint in def.Joints do
		local limb, parent = actor:FindFirstChild(joint.Bone), actor:FindFirstChild(joint.Parent)
		local pivot = CF.new((limb.Position + parent.Position) * 0.5)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = joint.Motor .. "RigAttachment", joint.Motor .. "RigAttachment"
		a0.CFrame, a0.Parent = parent.CFrame:ToObjectSpace(pivot), parent
		a1.CFrame, a1.Parent = limb.CFrame:ToObjectSpace(pivot), limb
		local constraint = Instance.new("AnimationConstraint")
		constraint.Name, constraint.Attachment0, constraint.Attachment1 = joint.Motor, a0, a1
		constraint.Parent = limb
	end
	return actor
end

local function count(actor, name)
	local n = 0
	for _, child in actor:GetChildren() do if child.Name == name then n += 1 end end
	return n
end

-- A helper's joint point in root space, read from its parent's side, as the clips are made about it.
local function helperAt(actor, rest, helper)
	local part = actor:FindFirstChild(helper.Bone)
	local joint = part and part:FindFirstChild(helper.Bone)
	return joint and joint.Attachment0 and rest[helper.Parent] and (rest[helper.Parent] * joint.Attachment0.CFrame).Position
end

-- Every joint's pivot seen from both its parts, and every helper's, against the template's points at this scale.
local function pivotsAt(actor, def, scale, label)
	local rest = Rigs.rest(actor, def)
	local worst = 0
	for _, joint in def.Joints do
		local c = actor:FindFirstChild(joint.Bone):FindFirstChild(joint.Motor)
		local p0 = (rest[joint.Parent] * c.Attachment0.CFrame).Position
		local p1 = (rest[joint.Bone] * c.Attachment1.CFrame).Position
		worst = math.max(worst, (p0 - joint.At * scale).Magnitude, (p1 - joint.At * scale).Magnitude)
	end
	check(string.format("%s: every joint pivot on its declared point (worst %.2g)", label, worst), worst < 1e-4)
	for _, helper in def.Helpers do
		check(label .. ": one " .. helper.Bone .. " helper", count(actor, helper.Bone) == 1)
		check(label .. ": the " .. helper.Bone .. " joint on its declared point", near(helperAt(actor, rest, helper), helper.At * scale))
	end
	return rest
end

local function unmoved(before, after)
	for bone, frame in before do
		if not after[bone] or not frame:FuzzyEq(after[bone], 1e-4) then return false end
	end
	return true
end

-- Every template on its own rig: pivots and helpers where declared, no limb moved, and a second apply changes nothing.
local names = {}
for name in Rigs.ByTemplate do table.insert(names, name) end
table.sort(names)
for _, name in names do
	local def = Rigs.ByTemplate[name]
	local actor = rig(def)
	local stock = Rigs.rest(actor, def)
	local ok, why = Rigs.apply(actor, def)
	check(name .. " applies (" .. tostring(why) .. ")", ok)
	local rest = pivotsAt(actor, def, 1, name)
	check(name .. ": no limb moved (rest frames read back unchanged)", unmoved(stock, rest))
	Rigs.apply(actor, def)
	pivotsAt(actor, def, 1, name .. " applied twice")
end

-- Grandmaster Shen's form change: phase 2 applies over the actor phase 1 built. The glaive helper keeps its part and joint (what is welded
-- to it stays welded) and its joint moves to phase 2's glaive point; a later phase 1 apply moves it back.
local P1, P2 = Rigs.ByTemplate.AsuraBoss_GrandmasterShen_P1, Rigs.ByTemplate.AsuraBoss_GrandmasterShen_P2
local glaive1, glaive2 = P1.Helpers[1], P2.Helpers[1]
check("Shen: both forms carry the glaive helper on the same parent", glaive1.Bone == "Glaive" and glaive2.Bone == "Glaive" and glaive1.Parent == glaive2.Parent)
check("Shen: the two forms' glaive points differ (else this test proves nothing)", (glaive2.At - glaive1.At).Magnitude > 0.05)
local function shen(scale)
	local label = "Shen at scale " .. scale
	local actor = rig(P1)
	if scale ~= 1 then actor:ScaleTo(scale) end
	local stock = Rigs.rest(actor, P1)
	check(label .. ": phase 1 applies", (Rigs.apply(actor, P1)))
	pivotsAt(actor, P1, scale, label .. ", phase 1")
	local part = actor:FindFirstChild("Glaive")
	local joint = part and part:FindFirstChild("Glaive")
	local a0 = joint and joint.Attachment0
	check(label .. ": phase 2 applies over phase 1", (Rigs.apply(actor, P2)))
	local rest2 = pivotsAt(actor, P2, scale, label .. ", phase 2 after phase 1")
	check(label .. ": phase 2 keeps phase 1's glaive part, joint and attachment", part ~= nil and actor:FindFirstChild("Glaive") == part
		and part:FindFirstChild("Glaive") == joint and joint.Attachment0 == a0)
	check(label .. ": phase 2's glaive is not left on phase 1's point", not near(helperAt(actor, rest2, glaive2), glaive1.At * scale))
	check(label .. ": no limb moved through the form change", unmoved(stock, rest2))
	check(label .. ": phase 1 again", (Rigs.apply(actor, P1)))
	pivotsAt(actor, P1, scale, label .. ", phase 1 after phase 2")
end
shen(1)
shen(1.5)

-- The new Monk's skirt (BossCloth) hangs from the same joints his limbs turn about, and his turning stays today's.
local Monk = Rigs.ByTemplate.AsuraBoss_CorruptWanderingMonk_V1
local Skirt = Scene.load("src/shared/ListenerClothData.luau", {})
local jointAt = {}
for _, joint in Monk.Joints do jointAt[joint.Bone] = joint.At end
check("Monk: his skin does not slow his turning", Monk.FreeTurn == true and P1.FreeTurn == nil)
check("Monk: his body names its own set of moves, Shen's does not", Monk.Clips == "CorruptWanderingMonk_V1" and P1.Clips == nil)
check("Monk's skirt: the skeleton starts at Root", Skirt.bones[1].name == "Root")
for _, name in Skirt.limbs do
	local found = nil
	for _, bone in Skirt.bones do if bone.limb == name then found = bone end end
	check("Monk's skirt: " .. name .. " sits on his own joint", found ~= nil and found.name == "Sk_" .. name and jointAt[name] ~= nil
		and math.abs(found.at[1] - jointAt[name].X) + math.abs(found.at[2] - jointAt[name].Y) + math.abs(found.at[3] - jointAt[name].Z) < 0.003)
end
for i, p in Skirt.particles do
	if not p.pin then check("Monk's skirt: point " .. i .. " moves a bone of its own", Skirt.bones[p.bone + 1] ~= nil and string.sub(Skirt.bones[p.bone + 1].name, 1, 3) == "Cl_") end
end

-- Roblox would put his joints back as he enters the world, so a body dressed before that keeps its own; one that stands there already is left alone.
do
	local early, late, world = rig(Monk), rig(Monk), Instance.new("Folder")
	late.Parent = world
	check("Monk dressed before he enters the world", Rigs.apply(early, Monk) and early:FindFirstChildOfClass("Humanoid").AutomaticScalingEnabled == false)
	check("a boss dressed where he stands", Rigs.apply(late, P1) and late:FindFirstChildOfClass("Humanoid").AutomaticScalingEnabled ~= false)
end

-- A group of them shares one budget (BossCloth.share): three full, three at half rate, the rest and the far ones at rest; two side by side never take turns.
check("Monk's skirt: marked as a crowd's, Shen's is not", Skirt.crowd == true)
local Cloth = Scene.load("src/client/Controllers/BossCloth.luau", { game = { GetService = function() return { WaitForChild = function() return { Shared = {} } end } end },
script = { Parent = { BossJoints = Scene.load("src/client/Controllers/BossJoints.luau", {}) } } })
local function group(aways, shares)
	local list = {}
	for i, away in aways do list[i] = { Id = i, Away = away, Share = if shares then shares[i] else 0 } end
	Cloth.share(list)
	table.sort(list, function(x, y) return x.Id < y.Id end)
	local out = {}
	for i, s in list do out[i] = s.Share end
	return table.concat(out, "")
end
check("one near Monk moves fully", group({ 12 }) == "2")
check("twelve: three full, three half, six at rest", group({ 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21 }) == "222111000000")
check("order comes from distance, not from the list", group({ 40, 5, 30, 8, 20, 50, 45 }) == "1212201")
check("past 60 studs he rests, however few they are", group({ 61, 200 }) == "00")
check("one already moving keeps its place against one a step nearer", group({ 20, 21, 22, 23, 24, 25, 24.5 }, { 2, 2, 2, 1, 1, 1, 0 }) == "2221110")
check("and loses it to one clearly nearer", group({ 20, 21, 22, 23, 24, 25, 10 }, { 2, 2, 2, 1, 1, 1, 0 }) == "2211102")

-- At rest his skirt goes where the hips go (24 Dec: it hung in the air over a Monk who knelt or fell far away).
do
	local from, hips, waistAt = CF.new(0.1, -0.2, 0) * CF.Angles(0.1, 0, 0.05), CF.new(0, -2, 0.4) * CF.Angles(-0.6, 0.2, 0), CF.new(0, -0.4924, -0.0312)
	local fold = CF.new(0.4, -1.9, 0.3) * CF.Angles(0.2, 1, 0) -- a cloth bone as it hung when he fell asleep
	local root, waist = Cloth.rest(hips, from, waistAt)
	local function same(a, b) return near(a.Position, b.Position) and near(a.XVector, b.XVector) and near(a.YVector, b.YVector) end
	check("resting skirt: a fold keeps its place on the hips", same(root * fold, hips * (from:Inverse() * fold)))
	check("resting skirt: the waist is still on the hips", same(root * waistAt * waist, hips * waistAt))
	check("the first limb of his cloth is the hips", Skirt.limbs[1] == "LowerTorso")
end

-- A frame without a cloth step keeps the last folds (24 Dec: the Animator had cleared them, and the robe flickered between folded and stiff).
do
	local bones, drawn = { { Transform = CF.identity }, { Transform = CF.identity } }, { CF.new(0, 1, 0), CF.new(2, 0, 0) }
	Cloth.hold(bones, {})
	check("no folds yet: nothing is written", bones[1].Transform == CF.identity)
	Cloth.hold(bones, drawn)
	check("the last folds are written again", bones[1].Transform == drawn[1] and bones[2].Transform == drawn[2])
end

-- New clips only for a body that can make them (26 Dec: two bosses had weeks of moves drawn on bodies without fingers or a bending back). A clip drawn on a new skeleton
-- brings a table in BossClipTurns; its boss needs a row here, and his body at least this many joints beside the fifteen limbs, fingers among them.
do
	local Least = { AsuraBoss_GrandmasterShen_P1_V1 = { Clips = "^GrandmasterShen_P1_", Joints = 38, Fingers = 30 } }
	local Extra = Scene.load("src/shared/BossJointData.luau", {})
	local function able(template, joints, fingers)
		local body, tips = Extra[template], 0
		for _, j in (if body then body.Joints else {}) do if string.match(j.Name, "%d$") then tips += 1 end end -- only finger joints are numbered
		return body ~= nil and #body.Joints >= joints and tips >= fingers
	end
	for template, least in Least do check("joints and fingers for new clips: " .. template, able(template, least.Joints, least.Fingers)) end
	check("a body without fingers is refused", not able("AsuraBoss_GrandmasterShen_P2", 38, 30))
	local fs = require("@lune/fs")
	local project = fs.readFile("default.project.json")
	for _, file in fs.readDir("src/shared/BossClipTurns") do
		check("the project names " .. file, string.find(project, "src/shared/BossClipTurns/" .. file, 1, true) ~= nil) -- the Studio sync writes only what is listed one by one
		local known = false
		for _, least in Least do known = known or string.find(file, least.Clips) ~= nil end
		check("new clip " .. file .. ": its body has a row in Least", known)
	end
end

print(string.format("boss rigs: %d passed, %d failed (emulated attachments; the engine's solver and Studio playback are separate)", passed, failed))
if failed > 0 then error("boss rigs regression failed") end
