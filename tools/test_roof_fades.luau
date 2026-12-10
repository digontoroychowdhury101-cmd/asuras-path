--!nonstrict
-- Walk-in roofs (RoofFades). The overworld roof sub-meshes a player can stand right under carry AsuraCameraFade, so the
-- camera probe passes through them and CameraClearance fades them. Checks the Play survey's keys against the kit
-- registries, the tagging rule, and the watch that tags roofs built before and after it starts.
-- Run: work/bin/luau/luau tools/test_roof_fades.luau
local RoofFades = require("../src/server/Services/RoofFades")
-- The generated kit registries the two builders merge in Studio (through script.Parent, so offline they load by path):
-- SliceDressing.RegistryModules and BiomeDressing's own list.
local REGISTRIES = {
	require("../src/shared/SliceKitRegistry"), require("../src/shared/BellwoodKitRegistry"), require("../src/shared/BellwoodFarKitRegistry"),
	require("../src/shared/HeroKitRegistry"), require("../src/shared/VesperholdKitRegistry"), require("../src/shared/RoutesKitRegistry"),
	require("../src/shared/BellwoodExtKitRegistry"), require("../src/shared/AmberfallKitRegistry"), require("../src/shared/SaltreachKitRegistry"),
	require("../src/shared/FrostmereKitRegistry"), require("../src/shared/AshenKitRegistry"), require("../src/shared/PrecinctsKitRegistry"),
}
local function registryRow(piece: string, key: string): any
	for _, registry in REGISTRIES do
		local rows = registry[piece]
		if rows and rows[key] then return rows[key] end
	end
	return nil
end

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

-- Stand-ins for what the dressing builders raise: a sub-mesh part names its piece and sub, and carries the sub's name
-- as SliceSub (SliceDressingService) or BiomeSub (BiomeDressingService).
local function part(name: string, attribute: string?, sub: string?)
	local o = { Name = name, Class = "MeshPart", Tags = {}, Attributes = {} }
	if attribute then o.Attributes[attribute] = sub end
	function o:IsA(class: string): boolean return class == "BasePart" and self.Class ~= "Model" end
	function o:GetAttribute(key: string) return self.Attributes[key] end
	function o:AddTag(tag: string) self.Tags[tag] = true end
	function o:HasTag(tag: string): boolean return self.Tags[tag] == true end
	return o
end

-- 1. The survey's keys: every one is a roof row of a kit registry, so a renamed or retired piece fails here, not in Play.
check("the tag is the one CameraClearance fades", RoofFades.Tag == "AsuraCameraFade")
local count = 0
for key in RoofFades.Keys do
	count += 1
	local piece = string.match(key, "^(.-)__Roof$")
	check(key .. " is a roof row of a kit registry", piece ~= nil and type(registryRow(piece, key)) == "table")
	check(key .. "'s kit has a Timber row, the frame tagged with it", piece ~= nil and type(registryRow(piece, piece .. "__Timber")) == "table")
end
check("the camera passes a listed kit's roof and timber only", RoofFades.Subs.Roof == true and RoofFades.Subs.Timber == true
	and RoofFades.Subs.Stone == nil and table.isfrozen(RoofFades.Subs))
check("seventeen walk-in roofs from the survey (" .. count .. ")", count == 17)
check("the keys cannot be changed at run time", table.isfrozen(RoofFades.Keys))

-- 2. Roofs with no standing room right under them stay solid to the camera: an upper storey, a ceiling, a low eave or
-- the height keeps them off the boom (survey of 2 December 2026).
for _, key in { "Bell_Gatehouse_Intact__Roof", "Bell_Gatehouse_Ruined__Roof", "Bell_Tower_Ruined__Roof", "Bell_Terrace_Pavilion__Roof",
	"Bell_Shrine_Roadside__Roof", "Ash_Summit_Pagoda__Roof", "Ash_Summit_Wing__Roof", "Ash_Shrine_Pilgrim__Roof", "Ash_Rest_Pavilion__Roof" } do
	check(key .. " is not tagged", RoofFades.Keys[key] == nil)
end

-- 3. The rule: only a listed roof sub-mesh, as either builder raises it.
check("a walk-in roof from the slice builder is tagged", RoofFades.walkIn(part("Hermit_Hut__Roof", "SliceSub", "Roof")))
check("a walk-in roof from the biome builder is tagged", RoofFades.walkIn(part("Amber_TeaHouse__Roof", "BiomeSub", "Roof")))
check("an alias placement keeps its registry key (Ravine_Lift_Station builds Amber_Lift_Station__Roof)",
	RoofFades.walkIn(part("Amber_Lift_Station__Roof", "BiomeSub", "Roof")))
check("a roof with no standing room under it is not", not RoofFades.walkIn(part("Bell_Gatehouse_Intact__Roof", "SliceSub", "Roof")))
check("a walk-in piece's timber frame is tagged with its roof", RoofFades.walkIn(part("Hermit_Hut__Timber", "SliceSub", "Timber")))
check("and so is a biome-built one's", RoofFades.walkIn(part("Fisher_Hut_B__Timber", "BiomeSub", "Timber")))
check("its stone walls are not", not RoofFades.walkIn(part("Hermit_Hut__Stone", "SliceSub", "Stone")))
check("nor an unlisted piece's timber", not RoofFades.walkIn(part("Bell_Gatehouse_Intact__Timber", "SliceSub", "Timber")))
check("nor a part whose name and sub disagree", not RoofFades.walkIn(part("Hermit_Hut__Timber", "SliceSub", "Roof")))
check("a part that only borrows a roof's name is not", not RoofFades.walkIn(part("Amber_House_A__Roof")))
local model = part("Amber_House_A__Roof", "BiomeSub", "Roof")
model.Class = "Model"
check("only a part carries the tag, never a model", not RoofFades.walkIn(model))

-- 4. The watch: roofs already standing, roofs a cell raises later, and nothing else.
local well, wall, tower = part("Amber_Well__Roof", "BiomeSub", "Roof"), part("Amber_Well__Stone", "BiomeSub", "Stone"),
	part("Bell_Tower_Ruined__Roof", "SliceSub", "Roof")
local handler
local map = { DescendantAdded = {} }
function map:GetDescendants() return { well, wall, tower } end
function map.DescendantAdded:Connect(fn)
	handler = fn
	return { Disconnect = function() handler = nil end }
end
local link = RoofFades.Watch(map)
check("a roof standing when the watch starts is tagged", well:HasTag(RoofFades.Tag))
check("its walls and an unlisted roof are not", not wall:HasTag(RoofFades.Tag) and not tower:HasTag(RoofFades.Tag))
local hut = part("Fisher_Hut_A__Roof", "BiomeSub", "Roof")
handler(hut)
check("a roof raised later, as a cell builds near a player, is tagged as it arrives", hut:HasTag(RoofFades.Tag))
check("walk-in roofs are weather cover too (no rain or leaves inside), walls are not", well:HasTag("AsuraShelter") and hut:HasTag("AsuraShelter")
	and not wall:HasTag("AsuraShelter") and not tower:HasTag("AsuraShelter"))
link:Disconnect()
check("the watch lets go when disconnected", handler == nil)

print(string.format("roof fades: %d passed, %d failed", passed, failed))
if failed > 0 then error("roof fades regression failed") end
