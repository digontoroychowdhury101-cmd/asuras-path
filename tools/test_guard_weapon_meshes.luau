--!nonstrict
local fs = require("@lune/fs")
local Scene = require("./rig_scene")
local GuardRoster = require("../src/shared/GuardRoster")
local World = require("../src/shared/WorldDefinitions")
local Weapons = require("../src/simulation/WeaponSchema")
local CF, Instance = Scene.CF, Scene.Instance

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local meshes = GuardRoster.WeaponMeshes
local count = 0
for _ in meshes do count += 1 end
check("the weapon mesh roster is frozen and has exactly two definitions", table.isfrozen(meshes) and count == 2)
for id, asset in {
	GraveRobberCaptain = "AsuraWeapon_GraveRobberPickStaff",
	TollCaptain = "AsuraWeapon_TollPole",
} do
	local entry, mob = meshes[id], World.Mobs[id]
	check(id .. " uses its mob weapon kind", entry and mob and entry.Kind == mob.Weapon)
	check(id .. " names its weapon asset", entry and entry.Asset == asset and string.match(entry.Asset, "^AsuraWeapon_%w+$"))
end

local shared = { WaitForChild = function()
	return { Shared = { GuardRoster = GuardRoster }, Simulation = { WeaponSchema = Weapons } }
end }
local serverStorage = Instance.new("Folder")
local game = { GetService = function(_, name)
	return if name == "ServerStorage" then serverStorage else shared
end }
local Models = Scene.load("src/server/Services/WeaponModels.luau", { game = game })

local function dress(kind: string, definition: string?)
	local blade = Models.stockPart(kind)
	blade.CFrame = CF.new(0, 3, 0)
	Models.dress(blade, kind, nil, definition)
	return blade
end

local function hasStockFittings(blade, names)
	if blade.Transparency ~= 0 or #blade:GetChildren() ~= #names then return false end
	for _, name in names do
		local fitting = blade:FindFirstChild(name)
		local weld = fitting and fitting:FindFirstChildOfClass("WeldConstraint")
		if not (weld and weld.Part0 == blade and weld.Part1 == fitting) then return false end
	end
	return true
end

local guandaoFittings = { "MoonBlade", "DragonMouth", "Tassel", "Counterweight" }
check("a missing guard asset has the same visible stock fittings as a plain Guandao",
	hasStockFittings(dress("Guandao"), guandaoFittings) and hasStockFittings(dress("Guandao", "TollCaptain"), guandaoFittings))

local assets = Instance.new("Folder")
assets.Name, assets.Parent = "AsuraAssets", serverStorage
local template = Instance.new("Model")
template.Name, template.Parent = "AsuraWeapon_TollPole", assets
template.WorldPivot = CF.new(8, 0, 0)
local pole = Instance.new("MeshPart")
pole.Name, pole.MeshId, pole.CFrame, pole.Parent = "Pole", "rbxassetid://1", CF.new(8, 0, 1), template
local bell = Instance.new("MeshPart")
bell.Name, bell.MeshId, bell.CFrame, bell.Parent = "Bell", "rbxassetid://2", CF.new(8, 0, -2), template

local blade = dress("Guandao", "TollCaptain")
check("a valid guard asset hides the stock blade and replaces all stock fittings",
	blade.Transparency == 1 and blade.CastShadow == false and #blade:GetChildren() == 2)
for _, original in { pole, bell } do
	local clone = blade:FindFirstChild(original.Name)
	local weld = clone and clone:FindFirstChildOfClass("WeldConstraint")
	check(original.Name .. " is cloned at its template offset and welded to the stock part",
		clone and clone ~= original and clone:IsA("MeshPart") and clone.MeshId == original.MeshId
			and weld and weld.Part0 == blade and weld.Part1 == clone
			and (clone.CFrame.Position - (blade.CFrame * template:GetPivot():ToObjectSpace(original.CFrame)).Position).Magnitude < 1e-5)
end

check("a definition with no mesh entry keeps its stock Guandao", hasStockFittings(dress("Guandao", "Bandit"), guandaoFittings))
-- The quartermaster keeps the stock Jian: the M1-07 blade did not beat it at fight distance (12 Dec ruling).
check("DeserterQuartermaster has no mesh entry", meshes.DeserterQuartermaster == nil)
check("a kind mismatch keeps its stock Jian", hasStockFittings(dress("Jian", "TollCaptain"), { "Guard", "GripWrap", "Pommel", "Tassel" }))
bell.MeshId = ""
check("an empty MeshId keeps the stock Guandao with no partial dressing", hasStockFittings(dress("Guandao", "TollCaptain"), guandaoFittings))

check("CharacterService passes the definition to dress", string.find(fs.readFile("src/server/CharacterService.luau"),
	"WeaponModels.dress(part, e.Fighter.Weapon, nil, e.Definition)", 1, true) ~= nil)

print(string.format("guard weapon meshes: %d passed, %d failed", passed, failed))
if failed > 0 then error("guard weapon meshes regression failed") end
