--!nonstrict
-- Studio QA, Edit mode, read-only (queue item 24b). Run it with execute_luau in the Edit DataModel; it ends by returning one
-- report string of flat key=value lines (the console garbles nested JSON, so there is none). It changes and saves nothing.
-- Observes:
--   1. ServerStorage.AsuraAssets.AsuraBoss_SovereignWu_P1 and _P2: MeshPart count (expected P1 22, P2 15), Bone count (expected
--      P1 43, P2 47), the MeshPart named `model` holding Motor6D `modelMotor6D` (Part0 model, Part1 RootPart; on P1's 20 Dec rig
--      BuildBossTemplate renames Config.Main model.016 to model), the bone chain
--      under RootPart (Root > Hips > Spine1), and every MeshPart's MeshId. A MeshPart loaded from a Model asset carries its own
--      mesh ids, never the Model's id (P1 138195499610329, P2 80222861200875; old 100782015096643, 71798617834221), so the
--      rebuild is judged against BEFORE: run once before the rebuild, paste each template's mesh lines into BEFORE, and run
--      again after it. wu_split_staff.py cut triangles in 9 of P1's 16 sub-meshes and 9 of P2's 15. Roblox stores identical mesh
--      data under the same id, so after the rebuild exactly those 9 MeshIds are new and the rest keep theirs (`changed`).
--      rig_rebuilt reads NOT_RUN while BEFORE is empty.
--   2. The twelve SovereignWu clips (names from assets/animations/sovereign_wu/manifest.json, "look" SovereignWu): each needs an
--      Animation child named <look>_P<phase>_<Clip> in ServerStorage.AsuraAssets.AsuraBossAnimations, which is where
--      default.project.json maps assets/animations/general_zhao/AsuraBossAnimations.model.json and where
--      tools/animation/wu/wu_publish.py --register writes it. BossAppearance.bindAnimations copies each child named <look>_...
--      onto the actor as AsuraBossAnimation_<name>. Each AnimationId is read back with
--      AnimationClipProvider:GetAnimationClipAsync in a pcall (8 Dec: after a test session the deprecated
--      KeyframeSequenceProvider returned an empty cached sequence for a good id): keyframe count, and length = the last keyframe's Time,
--      compared with the manifest (length within 0.02 s).
-- A clip with no Animation child, or an empty/zero id (before upload) is status=MISSING, not an error. status=OK|MISSING|MISMATCH|ERROR.
-- Read: the returned string, "summary.*" lines first. Lines starting "check." read PASS or FAIL, or NOT_RUN when a prerequisite is absent.

local ServerStorage = game:GetService("ServerStorage")
local ACP = game:GetService("AnimationClipProvider")

local LOOK = "SovereignWu"
-- Hardcoded from assets/animations/sovereign_wu/manifest.json ("clips"), 8 Dec 2026: { name, keyframes, length }.
local CLIPS = {
	{ "SovereignWu_P1_BloodflameRitual", 45, 3.4 }, { "SovereignWu_P1_Idle", 23, 4.0 }, { "SovereignWu_P1_SoulSpears", 40, 2.3 },
	{ "SovereignWu_P1_StarlessSingularity", 61, 3.0 }, { "SovereignWu_P1_Strike", 33, 1.2 }, { "SovereignWu_P1_Transform", 40, 1.54 },
	{ "SovereignWu_P2_BloodflameRitual", 42, 3.4 }, { "SovereignWu_P2_Idle", 21, 4.0 }, { "SovereignWu_P2_SoulSpears", 40, 2.3 },
	{ "SovereignWu_P2_StarlessSingularity", 51, 3.0 }, { "SovereignWu_P2_Strike", 33, 1.2 }, { "SovereignWu_P2_Transform", 21, 1.26 },
}
local TEMPLATES = {
	-- 20 Dec three-atlas rig: 16 re-cut body chunks + Regalia_1..3, Mask_1..2, Beads; the importer's neutral bone is gone. Every mesh is new.
	{ name = "AsuraBoss_SovereignWu_P1", tag = "P1", meshParts = 22, bones = 43, changed = 22, newRig = "106423548954238", oldRig = "138195499610329" },
	{ name = "AsuraBoss_SovereignWu_P2", tag = "P2", meshParts = 15, bones = 47, changed = 9, newRig = "80222861200875", oldRig = "71798617834221" },
}
local LENGTH_TOLERANCE = 0.02
-- MeshIds read before 24b's rebuild, per template name: { ["AsuraBoss_SovereignWu_P1"] = { "rbxassetid://...", ... } }.
local BEFORE: { [string]: { string } } = {}

local lines = {}
local function put(key, value) table.insert(lines, key .. "=" .. tostring(value)) end
local function flat(text) return (string.gsub(tostring(text), "[\r\n=]+", " ")) end
local function verdict(ok) return if ok then "PASS" else "FAIL" end

local assets = ServerStorage:FindFirstChild("AsuraAssets")
put("assets.AsuraAssets", if assets then "found" else "MISSING")

-- 1. Templates.
local summary = { templatesFailed = 0 }
for _, spec in TEMPLATES do
	local p = "template." .. spec.tag
	local template = assets and assets:FindFirstChild(spec.name)
	put(p .. ".name", spec.name)
	if not template then
		put(p .. ".found", false)
		for _, k in { "meshparts", "bones", "model_motor", "bone_chain", "rig_rebuilt" } do put("check." .. p .. "." .. k, "NOT_RUN") end
		summary.templatesFailed += 1
		continue
	end
	put(p .. ".found", true)
	put(p .. ".class", template.ClassName)
	local meshParts, bones, motors = {}, {}, {}
	for _, d in template:GetDescendants() do
		if d:IsA("MeshPart") then table.insert(meshParts, d)
		elseif d:IsA("Bone") then table.insert(bones, d)
		elseif d:IsA("Motor6D") then table.insert(motors, d) end
	end
	local failed = 0
	local function judge(name, ok, detail)
		put("check." .. p .. "." .. name, verdict(ok))
		if detail ~= nil then put(p .. "." .. name .. "_detail", flat(detail)) end
		if not ok then failed += 1 end
	end
	put(p .. ".meshparts", #meshParts)
	put(p .. ".meshparts_expected", spec.meshParts)
	judge("meshparts", #meshParts == spec.meshParts)
	put(p .. ".bones", #bones)
	put(p .. ".bones_expected", spec.bones)
	judge("bones", #bones == spec.bones)

	local model = nil
	for _, m in meshParts do
		if m.Name == "model" then
			model = m
			break
		end
	end
	local rootPart = template:FindFirstChild("RootPart", true)
	local motor = model and model:FindFirstChild("modelMotor6D")
	put(p .. ".model_meshpart", model ~= nil)
	put(p .. ".rootpart", if rootPart then rootPart:GetFullName() else "MISSING")
	put(p .. ".motor_class", if motor then motor.ClassName else "MISSING")
	local part0 = motor and motor:IsA("Motor6D") and motor.Part0
	local part1 = motor and motor:IsA("Motor6D") and motor.Part1
	put(p .. ".motor_part0", if part0 then part0.Name else "nil")
	put(p .. ".motor_part1", if part1 then part1.Name else "nil")
	put(p .. ".motors_total", #motors)
	judge("model_motor", model ~= nil and motor ~= nil and motor:IsA("Motor6D") and part1 ~= nil and part1.Name == "RootPart"
		and part1 == rootPart and part0 == model)

	-- Bones sit under RootPart: Root > Hips > Spine1, and none hangs elsewhere.
	local root = rootPart and rootPart:FindFirstChild("Root")
	local hips = root and root:FindFirstChild("Hips")
	local spine = hips and hips:FindFirstChild("Spine1")
	local outside = 0
	for _, b in bones do if not (rootPart and b:IsDescendantOf(rootPart)) then outside += 1 end end
	put(p .. ".bone_chain", string.format("Root=%s Hips=%s Spine1=%s", tostring(root ~= nil and root:IsA("Bone")),
		tostring(hips ~= nil and hips:IsA("Bone")), tostring(spine ~= nil and spine:IsA("Bone"))))
	put(p .. ".bones_outside_rootpart", outside)
	judge("bone_chain", root ~= nil and root:IsA("Bone") and hips ~= nil and hips:IsA("Bone") and spine ~= nil and spine:IsA("Bone") and outside == 0)

	-- MeshIds, to confirm the rebuild from the new rig.
	local before, kept = {}, 0
	for _, id in BEFORE[spec.name] or {} do before[id] = true end
	for i, m in meshParts do
		put(string.format("%s.mesh.%02d", p, i), string.format("%s %s", m.Name, if m.MeshId == "" then "(empty)" else m.MeshId))
		if before[m.MeshId] then kept += 1 end
	end
	put(p .. ".rig_new_model", spec.newRig)
	put(p .. ".rig_old_model", spec.oldRig)
	if next(before) == nil then
		put("check." .. p .. ".rig_rebuilt", "NOT_RUN")
	else
		put(p .. ".meshids_kept_from_before", kept)
		put(p .. ".meshids_new", #meshParts - kept)
		put(p .. ".meshids_new_expected", spec.changed)
		judge("rig_rebuilt", #meshParts - kept == spec.changed)
	end
	put(p .. ".failed_checks", failed)
	if failed > 0 then summary.templatesFailed += 1 end
end

-- 2. Clips.
local folder = assets and assets:FindFirstChild("AsuraBossAnimations")
put("clips.folder", if folder then folder:GetFullName() else "MISSING")
local counts = { OK = 0, MISSING = 0, MISMATCH = 0, ERROR = 0 }
local seenIds = {}
for _, clip in CLIPS do
	local name, wantKeys, wantLength = clip[1], clip[2], clip[3]
	local p = "clip." .. name
	put(p .. ".keyframes_expected", wantKeys)
	put(p .. ".length_expected", wantLength)
	local animation = folder and folder:FindFirstChild(name)
	local status, reason = "OK", ""
	local id = animation and animation:IsA("Animation") and animation.AnimationId or ""
	put(p .. ".animation_child", if animation then animation.ClassName else "MISSING")
	put(p .. ".animation_id", if id == "" then "(none)" else id)
	if not folder then
		status, reason = "MISSING", "no AsuraBossAnimations folder"
	elseif not animation then
		status, reason = "MISSING", "no Animation child named " .. name
	elseif not animation:IsA("Animation") then
		status, reason = "ERROR", "child is " .. animation.ClassName .. ", not Animation"
	elseif id == "" or string.match(id, "^rbxassetid://0*$") or not string.match(id, "^rbxassetid://%d+$") then
		status, reason = "MISSING", "no uploaded id yet"
	else
		if seenIds[id] then
			put(p .. ".duplicate_of", seenIds[id])
		end
		seenIds[id] = name
		local ok, sequence = pcall(function() return ACP:GetAnimationClipAsync(id) end)
		if not ok or not sequence then
			status, reason = "ERROR", "GetAnimationClipAsync: " .. flat(sequence)
		else
			local keyframes = sequence:GetKeyframes()
			local last = 0
			for _, k in keyframes do last = math.max(last, k.Time) end
			put(p .. ".keyframes", #keyframes)
			put(p .. ".length", string.format("%.4f", last))
			put(p .. ".loop", sequence.Loop)
			put(p .. ".priority", tostring(sequence.Priority))
			local problems = {}
			if #keyframes ~= wantKeys then table.insert(problems, string.format("keyframes %d vs %d", #keyframes, wantKeys)) end
			if math.abs(last - wantLength) > LENGTH_TOLERANCE then table.insert(problems, string.format("length %.3f vs %.3f", last, wantLength)) end
			if #problems > 0 then status, reason = "MISMATCH", table.concat(problems, "; ") end
			pcall(function() sequence:Destroy() end)
		end
	end
	put(p .. ".status", status)
	if reason ~= "" then put(p .. ".reason", reason) end
	counts[status] += 1
end

-- Summary first, then the detail.
local head = {
	"summary.look=" .. LOOK,
	"summary.templates_failed=" .. summary.templatesFailed,
	"summary.clips_total=" .. #CLIPS,
	"summary.clips_ok=" .. counts.OK,
	"summary.clips_missing=" .. counts.MISSING,
	"summary.clips_mismatch=" .. counts.MISMATCH,
	"summary.clips_error=" .. counts.ERROR,
	"summary.note=MISSING means not uploaded or not registered yet (wu_publish.py then --register), not a failure of this check",
}
return table.concat(head, "\n") .. "\n" .. table.concat(lines, "\n")
