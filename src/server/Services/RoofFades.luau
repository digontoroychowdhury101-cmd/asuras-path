--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/RoofFades
-- Walk-in roofs. A player can stand right under these overworld roof sub-meshes, so each carries AsuraCameraFade: the
-- camera probe passes through it and CameraClearance fades it while it hides the player, instead of squeezing the boom
-- under the eaves. The same kit's Timber sub-mesh (its posts, rafters and trim, one mesh) is tagged too: in Play on
-- 2 December it stopped the boom at the eave before the roof did (hermit hut 36% full-length booms with the roof
-- alone, 92% with roof and timber). Stone, plaster and other walls stay solid to the camera.
-- The keys come from the Play survey of 2 December 2026 (outputs/research/asuras-path-development/PLAN.md). One sample of
-- each roofed kit piece was raised in an empty spot and sampled 11 by 11 under its roof. A key is listed when, at some
-- ground-level spot, the roof is the first thing overhead, with 6.5 to 24 studs of headroom. Not listed: the gatehouses,
-- the ruined tower, the summit pagoda and wing, the roadside and pilgrim shrines, and the terrace and rest pavilions. An
-- upper storey, a ceiling, a low eave or the height keeps each of those roofs off the boom. Survey a new roofed piece the
-- same way before adding its key.
local RoofFades = {}

RoofFades.Tag = "AsuraCameraFade"
-- The same roofs are weather cover (WeatherController): no rain or falling leaves inside the huts and houses (11 Dec).
RoofFades.Shelter = "AsuraShelter"
-- Registry keys, so a placement under another name (Ravine_Lift_Station builds Amber_Lift_Station__Roof) is covered too.
RoofFades.Keys = table.freeze({
	-- Amberfall: the houses, tea house, mausoleum, shrine, village gate, well, lift station, overlook and bell frames
	Amber_Bell_Cluster__Roof = true,
	Amber_Bell_Post__Roof = true,
	Amber_House_A__Roof = true,
	Amber_House_B__Roof = true,
	Amber_Lift_Station__Roof = true,
	Amber_Mausoleum__Roof = true,
	Amber_Overlook_Pavilion__Roof = true,
	Amber_Shrine__Roof = true,
	Amber_TeaHouse__Roof = true,
	Amber_Village_Gate__Roof = true,
	Amber_Well__Roof = true,
	-- Bellwood: the hermit's hut, the well, and the pilgrimage shelter's eaves
	Bell_Pilgrimage_Shelter__Roof = true,
	Bell_Well__Roof = true,
	Hermit_Hut__Roof = true,
	-- Saltreach and Frostmere fishing huts
	Fisher_Hut_A__Roof = true,
	Fisher_Hut_B__Roof = true,
	Frost_Fishing_Hut__Roof = true,
})

-- The sub-meshes of a listed kit that the camera passes: its roof and its timber frame.
RoofFades.Subs = table.freeze({ Roof = true, Timber = true })

-- A sub-mesh as SliceDressingService or BiomeDressingService raises it: a part named <piece>__<sub>, carrying its sub,
-- for a piece whose <piece>__Roof key is listed.
function RoofFades.walkIn(instance: Instance): boolean
	if not instance:IsA("BasePart") then
		return false
	end
	local sub = instance:GetAttribute("SliceSub") or instance:GetAttribute("BiomeSub")
	if type(sub) ~= "string" or RoofFades.Subs[sub] ~= true then
		return false
	end
	local suffix = "__" .. sub
	local name = instance.Name
	if string.sub(name, -#suffix) ~= suffix then
		return false
	end
	return RoofFades.Keys[string.sub(name, 1, -#suffix - 1) .. "__Roof"] == true
end

-- Tags the walk-in roofs under the map now, then each one as it is raised (the biome builder raises and drops cells near
-- players). A roof that is destroyed takes its tag with it.
function RoofFades.Watch(map: Instance): RBXScriptConnection
	local function consider(instance: Instance)
		if RoofFades.walkIn(instance) then
			instance:AddTag(RoofFades.Tag)
			instance:AddTag(RoofFades.Shelter)
		end
	end
	for _, descendant in map:GetDescendants() do
		consider(descendant)
	end
	return map.DescendantAdded:Connect(consider)
end

local link: RBXScriptConnection? = nil

-- After OverworldService.Start(), which raises Map_Overworld. An inactive overworld has no map, so nothing is watched.
function RoofFades.Start()
	if link then
		return
	end
	local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
	local Overworld = require(Shared:WaitForChild("Shared"):WaitForChild("Overworld") :: ModuleScript) :: any
	local map = game:GetService("Workspace"):FindFirstChild(Overworld.Root)
	if map then
		link = RoofFades.Watch(map)
	end
end

function RoofFades.Stop()
	if link then
		link:Disconnect()
		link = nil
	end
end

return RoofFades
