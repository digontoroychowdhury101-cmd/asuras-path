--!nonstrict
-- Studio Command Bar / execute_luau (Edit) boss fingerprint utility; read-only, never saves.
-- Computes stable digests for a boss's P1, P2, and Props templates, registered animation IDs, and
-- relevant script modules, then (when CHECK_LOADS is true) preloads every mesh, texture, animation,
-- and sound the boss uses under the signed-in Studio account.
-- Usage: run in Studio Edit mode and compare the printed "<LOOK> ..." line across machines.
-- Parameters (top of file):
--   LOOK:         boss look key used in template and animation names.
--   CHECK_LOADS:  when true, preload every referenced asset via ContentProvider:PreloadAsync.
--   LOOK_MODULES: per-boss LuaSourceContainer names to include alongside the generic boss modules.
--   AUDIO_PREFIX: per-boss key prefix in PresentationAssets for boss-specific Sound IDs ("" to skip).
-- Never saves the place, never uploads assets, and never publishes.

local LOOK = "GrandmasterShen"
local CHECK_LOADS = true
-- Each boss sets its own look-specific modules here.
local LOOK_MODULES = { "ShenClothData", "ShenPresentationData", "ShenPresentation" }
-- Each boss sets its own PresentationAssets audio key prefix here ("" if none).
local AUDIO_PREFIX = "Shen"

local GENERIC_MODULES = {
	"BossRigs",
	"BossAnimationRules",
	"BossAppearance",
	"BossCloth",
	"BossArmaments",
	"ClothSim",
	"PresentationAssets",
}

local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local assets = assert(SS:FindFirstChild("AsuraAssets"), "ServerStorage.AsuraAssets missing: open places/AsurasPath.rbxlx")

local function templateName(look: string, n: number): string
	return "AsuraBoss_" .. look .. "_P" .. tostring(n)
end

local function propsName(look: string): string
	return "AsuraBoss_" .. look .. "_Props"
end

local function num(x: number): string
	local s = string.format("%.4f", x)
	return if s == "-0.0000" then "0.0000" else s
end

local function val(v): string
	local t = typeof(v)
	if t == "number" then return num(v) end
	if t == "Vector3" then return num(v.X) .. "," .. num(v.Y) .. "," .. num(v.Z) end
	if t == "CFrame" then
		local c = { v:GetComponents() }
		for i, x in c do c[i] = num(x) end
		return table.concat(c, ",")
	end
	if t == "Color3" then return num(v.R) .. "," .. num(v.G) .. "," .. num(v.B) end
	if t == "Instance" then return v.Name end
	return tostring(v)
end

local PROPS = {
	BasePart = { "Size", "Transparency", "Color", "Material", "CanCollide" },
	MeshPart = { "MeshId", "TextureID", "DoubleSided", "RenderFidelity" },
	SurfaceAppearance = { "ColorMap", "NormalMap", "MetalnessMap", "RoughnessMap", "AlphaMode", "Color" },
	Attachment = { "CFrame" }, -- Bone is an Attachment
	JointInstance = { "C0", "C1", "Part0", "Part1" },
	Decal = { "Texture", "Transparency", "Color3" },
	Animation = { "AnimationId" },
	Sound = { "SoundId", "Volume", "PlaybackSpeed" },
	ValueBase = { "Value" },
	Humanoid = { "RigType", "HipHeight" },
}
local CLASSES = {}
for cls in PROPS do table.insert(CLASSES, cls) end
table.sort(CLASSES)

local content: { [string]: { any } } = {}

local function row(inst: Instance, root: Instance): string
	local path, p = {}, inst
	while p and p ~= root do
		table.insert(path, 1, p.Name)
		p = p.Parent
	end
	local out = { inst.ClassName, table.concat(path, "/") }
	local attrs = inst:GetAttributes()
	local keys = {}
	for k in attrs do table.insert(keys, k) end
	table.sort(keys)
	for _, k in keys do table.insert(out, "@" .. k .. "=" .. val(attrs[k])) end
	if inst:IsA("BasePart") and root:IsA("Model") then
		table.insert(out, "CF=" .. val(root:GetPivot():ToObjectSpace((inst :: BasePart).CFrame)))
	end
	for _, cls in CLASSES do
		if inst:IsA(cls) then
			for _, prop in PROPS[cls] do
				local ok, v = pcall(function() return (inst :: any)[prop] end)
				table.insert(out, prop .. "=" .. (if ok then val(v) else "?"))
				if ok and type(v) == "string" and string.find(v, "^rbxassetid://%d") then
					content[v] = { inst.ClassName .. "." .. prop, inst }
				end
			end
		end
	end
	return table.concat(out, "|")
end

local function digest(rows: { string }): number
	local sorted = table.clone(rows)
	table.sort(sorted)
	local h = 0
	for _, s in sorted do
		local str = s .. "\0"
		for j = 1, #str, 4096 do
			for _, b in { string.byte(str, j, math.min(j + 4095, #str)) } do
				h = (h * 31 + b) % 2147483647
			end
		end
	end
	return h
end

local parts = {}
local templates = {
	{ label = "P1", name = templateName(LOOK, 1) },
	{ label = "P2", name = templateName(LOOK, 2) },
	{ label = "Props", name = propsName(LOOK) },
}
for _, spec in templates do
	local model = assets:FindFirstChild(spec.name)
	if not model then
		table.insert(parts, spec.label .. " missing")
		warn(spec.name .. " missing")
	else
		local rows = { row(model, model.Parent :: Instance) }
		for _, d in model:GetDescendants() do
			table.insert(rows, row(d, model))
		end
		table.insert(parts, string.format("%s %d %d", spec.label, #rows, digest(rows)))
	end
	task.wait()
end

local anims = {}
for _, d in assert(assets:FindFirstChild("AsuraBossAnimations"), "AsuraBossAnimations missing"):GetDescendants() do
	if d:IsA("Animation") and string.find(d:GetFullName(), LOOK, 1, true) then
		table.insert(anims, row(d, assets))
	end
end
table.insert(parts, string.format("anims %d %d", #anims, digest(anims)))

local wanted: { [string]: boolean } = {}
for _, n in GENERIC_MODULES do wanted[n] = true end
for _, n in LOOK_MODULES do wanted[n] = true end

local src = {}
for _, service in { RS, game:GetService("ServerScriptService"), game:GetService("StarterPlayer"), SS } do
	for _, d in service:GetDescendants() do
		if d:IsA("LuaSourceContainer") and wanted[d.Name] then
			local s = string.gsub((d :: any).Source, "\r", "")
			table.insert(src, d:GetFullName() .. "\0" .. s)
			if d.Name == "PresentationAssets" and AUDIO_PREFIX ~= "" then
				for id in string.gmatch(s, AUDIO_PREFIX .. '%a+%s*=%s*"(rbxassetid://%d+)"') do
					content[id] = { "Sound.SoundId" }
				end
			end
		end
	end
end
table.insert(parts, string.format("modules %d %d", #src, digest(src)))

local line = LOOK .. " " .. table.concat(parts, " | ")
print(line)

if CHECK_LOADS then
	-- Preload every asset id through its matching instance type: MeshPart for meshes, Animation/Sound for
	-- clips and audio, and ImageLabel for texture maps (SurfaceAppearance preloads nothing directly).
	local list = {}
	for id in content do table.insert(list, id) end
	table.sort(list)
	local holders, made, seen = {}, {}, {}
	for _, id in list do
		local kind: string, owner = content[id][1], content[id][2]
		if kind == "Animation.AnimationId" or kind == "Sound.SoundId" then
			local inst = Instance.new(if kind == "Sound.SoundId" then "Sound" else "Animation")
			if kind == "Sound.SoundId" then
				(inst :: Sound).SoundId = id
			else
				(inst :: Animation).AnimationId = id
			end
			table.insert(holders, inst)
			table.insert(made, inst)
		elseif string.find(kind, "^SurfaceAppearance") or string.find(kind, "TextureID") or string.find(kind, "^Decal") then
			local inst = Instance.new("ImageLabel")
			inst.Image = id
			table.insert(holders, inst)
			table.insert(made, inst)
		elseif owner and not seen[owner] then
			seen[owner] = true
			table.insert(holders, owner)
		end
	end
	local status = {}
	game:GetService("ContentProvider"):PreloadAsync(holders, function(id, st) status[id] = st end)
	for _, inst in made do inst:Destroy() end
	local byKind, failed, ok = {}, {}, 0
	for _, id in list do
		local kind: string = content[id][1]
		local k = byKind[kind] or { 0, 0 }
		byKind[kind] = k
		k[2] += 1
		if status[id] == Enum.AssetFetchStatus.Success then
			ok += 1
			k[1] += 1
		else
			table.insert(failed, id .. " (" .. kind .. " " .. tostring(status[id]) .. ")")
		end
	end
	local kinds = {}
	for kind, k in byKind do table.insert(kinds, string.format("%s %d/%d", kind, k[1], k[2])) end
	table.sort(kinds)
	line ..= string.format(" || loads %d/%d", ok, #list)
	print(string.format("loads %d/%d ok: %s", ok, #list, table.concat(kinds, ", ")))
	for _, f in failed do warn("not loaded: " .. f) end
end

print("studio " .. version())
return line
