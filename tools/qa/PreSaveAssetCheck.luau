--!strict
-- Read-only pre-save check for the Development place. Run it through Studio MCP execute_luau in Edit mode before every
-- File > Save to Roblox; never Publish. It changes nothing.
--
-- Why: on 4 Dec 2026 a save from a stale Studio window (PlaceVersion 306) dropped the three Studio-only boss templates
-- (Baize P1 and P2, Titan P1). Baize then fought as the block costume. Rojo-mapped assets come back from the repo;
-- Studio-only ones exist nowhere else, so this check guards them and flags QA leftovers that must not be saved.
--
-- Output: "MISSING <path> <why>", "STRAY <path> <why>" and "OK <n> checks" lines; returns one summary line.
-- Exit rule for the saving session: save only when the summary reads "PreSaveAssetCheck PASS".
--
-- Upkeep: a new Rojo-mapped ServerStorage model goes in ROJO_TOP or ROJO_ASSETS; a new Studio-only boss template goes in
-- TEMPLATES with its MeshPart and Bone counts (BuildBossTemplate.luau prints them).

local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

-- default.project.json ServerStorage children (top level and under AsuraAssets), plus the AsuraAssets_Phase5 pieces the
-- dressing services look up by name (MonasteryDressing, SanctuaryDressing, RegionDecor, PbrAssets, Slice/BiomeDressing).
local ROJO_TOP = {
	"AsuraAssets", "AsuraLobbyKit", "AsuraSanctuaryVista", "AsuraGuardianLion", "AsuraGuardianLionMirror", "AsuraReliquaryKit",
	"AsuraBambooKit", "AsuraHanHD", "AsuraHanKit", "AsuraSanctuaryDetail", "AsuraLivingBamboo", "AsuraBambooBreakage",
	"AsuraBambooFrostSteps", "AsuraBambooFrostSupport", "AsuraFoundryKit", "AsuraVesperholdGlass", "AsuraForestFinish",
	"AsuraStoneFinish",
}
local ROJO_ASSETS = {
	"AsuraBossAnimations", "AsuraBoss_CorruptWanderingMonk", "AsuraBoss_CursedSwordsman", "AsuraBoss_HollowBellWarden",
	"AsuraBoss_IronBull", "AsuraBoss_GeneralZhao", "AsuraBoss_GrandmasterShen_P1", "AsuraBoss_GrandmasterShen_P2",
	"AsuraArmor_CinnabarGuard", "AsuraArmor_AshenPilgrim", "AsuraArmor_IronOath", "AsuraWeapon_Jian",
	"AsuraWeapon_TollPole", "AsuraWeapon_GraveRobberPickStaff", "AsuraWeapon_SeventhClapper",
	"AsuraColossusStatue", "AsuraIronGate", "AsuraDeadTrunk", "AsuraRoots", "AsuraRuinPillar", "AsuraFirePit", "AsuraStone",
	"AsuraRomanRail", "AsuraFoundationRuin", "AsuraBrassLantern", "AsuraTempleRuin", "AsuraRuinArch", "FusedTreeStatue",
}
-- Studio-only skinned boss templates (BossSkin looks up AsuraBoss_<look>_P<phase>): saved only in the place.
-- Atlases (optional): the first entry whose Match is in a MeshPart's name names the ColorMap it must carry ("" = the rest).
type Atlas = { Match: string, Color: string }
local WU_REGALIA, WU_MASK, WU_BODY = "rbxassetid://81002412285897", "rbxassetid://116933954946741", "rbxassetid://77885880044617"
local TEMPLATES: { { Name: string, Meshes: number, Bones: number, OwnsWeapon: boolean, Atlases: { Atlas }? } } = {
	{ Name = "AsuraBoss_VenerableBaize_P1", Meshes = 17, Bones = 37, OwnsWeapon = false }, -- rig 115609060198245 (rebuilt, 20 Dec; was 112369283687288)
	{ Name = "AsuraBoss_VenerableBaize_P2", Meshes = 15, Bones = 37, OwnsWeapon = false }, -- rig 70927256464225 (rebuilt, 20 Dec; was 114892056678829)
	{ Name = "AsuraBoss_SlumberingTitan_P1", Meshes = 16, Bones = 28, OwnsWeapon = true }, -- rig 101807583124820
	-- rig 106423548954238 (20 Dec): body chunks _00.._15 on the live body atlas, Regalia_1..3 and Mask_1..2 + Beads on their own atlases
	{ Name = "AsuraBoss_SovereignWu_P1", Meshes = 22, Bones = 43, OwnsWeapon = true, Atlases = {
		{ Match = "Regalia_", Color = WU_REGALIA }, { Match = "Mask_", Color = WU_MASK }, { Match = "Beads", Color = WU_MASK }, { Match = "", Color = WU_BODY },
	} },
	{ Name = "AsuraBoss_SovereignWu_P2", Meshes = 15, Bones = 47, OwnsWeapon = true }, -- rig 71798617834221; the re-cut rig 80222861200875 (8 Dec) replaces it when 24b rebuilds the template
	{ Name = "AsuraBoss_AzureWyrm_P1", Meshes = 16, Bones = 108, OwnsWeapon = false }, -- rig 72410109820175 (24 Dec; was 105400497517891 with 46; tools/qa/skarn_swap.py)
}
-- Switches that belong in the saved place, by Workspace attribute: any other saved Asura attribute stops the save. None yet.
local SWITCHES: { [string]: any } = {}
-- Modules asked for by name: without one of them no foe and no boss acts, or no fight's effects load, with all switches off too (26 Dec 2026).
local MODULES = {
	StarterPlayerScripts = { "SteelSparks", "HuntLight", "LakeLight", "LakeBrothers", "LakeFigures", "BossJoints", "BladeMeet", "ParryClash" },
	ServerScriptService = { "AnselmMind", "AnselmLights" },
	ReplicatedStorage = { "AnselmStrings", "LakeLook", "BossJointData", "ShenNewClothData", "GrandmasterShen_P1_Awaken" },
}
local MIN_BOSS_ANIMATIONS = 168 -- assets/animations/general_zhao/AsuraBossAnimations.model.json

local ok, problems = 0, 0
local function pass() ok += 1 end
local function missing(path: string, why: string)
	problems += 1
	print("MISSING " .. path .. " " .. why)
end
local function stray(path: string, why: string)
	problems += 1
	print("STRAY " .. path .. " " .. why)
end
local function count(root: Instance): (number, number, number)
	local all, meshes, bones = 0, 0, 0
	for _, d in root:GetDescendants() do
		all += 1
		if d:IsA("MeshPart") then meshes += 1 elseif d:IsA("Bone") then bones += 1 end
	end
	return all, meshes, bones
end

assert(RunService:IsStudio() and not RunService:IsRunning(), "Run PreSaveAssetCheck in Studio Edit mode")

for _, name in ROJO_TOP do
	local item = ServerStorage:FindFirstChild(name)
	if not item then missing("ServerStorage." .. name, "(Rojo-mapped; rebuild or resync from the repo)")
	elseif select(1, count(item)) == 0 then missing("ServerStorage." .. name, "is empty")
	else pass() end
end

local library = ServerStorage:FindFirstChild("AsuraAssets")
if library then
	for _, name in ROJO_ASSETS do
		local item = library:FindFirstChild(name)
		if not item then missing("ServerStorage.AsuraAssets." .. name, "(Rojo-mapped)")
		elseif select(1, count(item)) == 0 then missing("ServerStorage.AsuraAssets." .. name, "is empty")
		else pass() end
	end
	local anims = library:FindFirstChild("AsuraBossAnimations")
	local clips = 0
	if anims then for _, a in anims:GetChildren() do if a:IsA("Animation") then clips += 1 end end end
	if clips < MIN_BOSS_ANIMATIONS then missing("ServerStorage.AsuraAssets.AsuraBossAnimations", string.format("has %d of %d clips", clips, MIN_BOSS_ANIMATIONS))
	else pass() end

	for _, spec in TEMPLATES do
		local path = "ServerStorage.AsuraAssets." .. spec.Name
		local template = library:FindFirstChild(spec.Name)
		if not template or not template:IsA("Model") then
			missing(path, "(Studio-only; rebuild with tools/qa/BuildBossTemplate.luau from its rig)")
			continue
		end
		local _, meshes, bones = count(template)
		if meshes ~= spec.Meshes or bones ~= spec.Bones then
			missing(path, string.format("has %d MeshParts and %d bones, expected %d and %d", meshes, bones, spec.Meshes, spec.Bones))
			continue
		end
		local bad, wrongAtlas = 0, 0
		for _, part in template:GetDescendants() do
			if not part:IsA("MeshPart") then continue end
			local finish = part:FindFirstChildOfClass("SurfaceAppearance")
			local mapped = finish ~= nil and finish.ColorMapContent.Uri ~= nil and finish.NormalMapContent.Uri ~= nil
			if not part:FindFirstChild("AsuraBind") or part:GetAttribute("AsuraSkinned") ~= "true" or not mapped then
				bad += 1
				continue
			end
			for _, atlas in spec.Atlases or {} do
				if string.find(part.Name, atlas.Match, 1, true) then
					if (finish :: SurfaceAppearance).ColorMapContent.Uri ~= atlas.Color then wrongAtlas += 1 end
					break
				end
			end
		end
		if bad > 0 then missing(path, bad .. " MeshParts lack AsuraBind, AsuraSkinned or SurfaceAppearance maps")
		elseif wrongAtlas > 0 then missing(path, wrongAtlas .. " MeshParts carry another atlas's ColorMap")
		elseif template:GetAttribute("AsuraOwnsWeapon") ~= spec.OwnsWeapon then missing(path, "AsuraOwnsWeapon should be " .. tostring(spec.OwnsWeapon))
		else pass() end
	end
end

-- Leftovers that must never be saved: plugin data, QA injections and preview builds.
if ServerStorage:FindFirstChild("StylAnimator") then stray("ServerStorage.StylAnimator", "(STYL Pro plugin data; delete before saving)") else pass() end
-- QaOpening's harness switch (src/client/Controllers/QaOpening.luau) is set during Play only; saved, it would pass the
-- title and appearance screen for every Studio tester.
if game:GetService("ReplicatedStorage"):GetAttribute("AsuraQAPassOpening") ~= nil then
	stray("ReplicatedStorage@AsuraQAPassOpening", "(QA harness attribute; set it to nil before saving)")
else
	pass()
end
local qaRoots: { Instance } = { game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), workspace }
local scripts = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
if scripts then table.insert(qaRoots, scripts) end
for name, value in game:GetService("ReplicatedStorage"):GetAttributes() do
	if string.sub(name, 1, 5) == "Asura" then stray("ReplicatedStorage@" .. name, "= " .. tostring(value) .. " (no switch belongs here)") end
end
for name, value in workspace:GetAttributes() do
	if string.sub(name, 1, 5) == "Asura" and SWITCHES[name] ~= value then stray("workspace@" .. name, "= " .. tostring(value) .. " (a switch that is not on this check's list)") end
end
local air: any = game:GetService("Lighting"):FindFirstChild("CB_Atmosphere")
if air and air.StartDistance ~= 0 then stray("Lighting.CB_Atmosphere", "StartDistance = " .. air.StartDistance .. " (the lake's haze was left on)") end
for name, value in SWITCHES do
	if workspace:GetAttribute(name) ~= value then missing("workspace@" .. name, "should be " .. tostring(value)) else pass() end
end
for place, names in MODULES do
	local root: Instance? = if place == "StarterPlayerScripts" then scripts else game:GetService(place :: any)
	for _, name in names do
		local one = root and root:FindFirstChild(name, true)
		if one and one:IsA("ModuleScript") and one.Source ~= "" then pass() else missing(place .. "." .. name, "(module; sync again)") end
	end
end
-- Whatever a client script requires beside itself has to be there.
for _, one in if scripts then scripts:GetDescendants() else {} do
	if not one:IsA("LuaSourceContainer") then continue end
	for name in string.gmatch((one :: any).Source, "require%(script%.Parent%.([%w_]+)%)") do
		if not (one.Parent :: Instance):FindFirstChild(name) then missing(one:GetFullName(), "requires " .. name .. ", which is not beside it") end
	end
end
local strays = 0
for _, root in qaRoots do
	for _, child in root:GetChildren() do
		local n = child.Name
		if string.match(n, "^QA_") or string.match(n, "QA$") or string.match(n, "^ImportedBossRig") or string.match(n, "Preview$") then
			stray(child:GetFullName(), "(QA or preview leftover)")
			strays += 1
		end
	end
end
if strays == 0 then pass() end

-- Same-name, same-class siblings under the mapped services (8 Dec 2026: two Net.LookIntent remotes from the stray Rojo
-- syncs; client and server bound different copies, so the remote went unheard). tools/qa/DuplicateSiblingScan.luau
-- prints the same list with child and attribute counts for deciding which copy to keep.
local groups = 0
for _, serviceName in { "ReplicatedStorage", "ServerScriptService", "StarterPlayer", "ReplicatedFirst", "StarterGui" } do
	local seen: { [Instance]: { [string]: number } } = {}
	for i, item in game:GetService(serviceName):GetDescendants() do
		local parent = item.Parent :: Instance
		local byKey = seen[parent]
		if not byKey then
			byKey = {}
			seen[parent] = byKey
		end
		local key = item.Name .. "\0" .. item.ClassName
		byKey[key] = (byKey[key] or 0) + 1
		if byKey[key] == 2 then
			stray(item:GetFullName() .. " (" .. item.ClassName .. ")", "(duplicate siblings; keep one copy)")
			groups += 1
		end
		if i % 3000 == 0 then task.wait() end
	end
end
if groups == 0 then pass() end

print(string.format("OK %d checks", ok))
return if problems == 0 then string.format("PreSaveAssetCheck PASS (%d checks)", ok)
	else string.format("PreSaveAssetCheck FAIL (%d problems, %d OK)", problems, ok)
