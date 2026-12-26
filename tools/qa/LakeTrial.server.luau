--!nonstrict
-- Studio QA, Play only (tools/qa/lake_light_take.py): stands the unsaved lanterns of Anselm's lake up when Workspace.AsuraLakeLook turns on.
local Services = game:GetService("ServerScriptService"):WaitForChild("AsurasPath"):WaitForChild("Services")
local Look = require(game:GetService("ReplicatedStorage").AsurasPath.Shared:WaitForChild("LakeLook"))
local Lights = require(Services:WaitForChild("QA_ArenaLighting"))
local folder = workspace:WaitForChild("AsuraArenaLighting")
workspace:GetAttributeChangedSignal(Look.Attribute):Connect(function() Lights.lanterns(folder) end)
workspace:SetAttribute("QA_LakeServer", true)
