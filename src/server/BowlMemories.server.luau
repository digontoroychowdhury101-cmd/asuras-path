--!strict
-- Script: ServerScriptService/AsurasPath/BowlMemories
-- Expansion M5-03: starts the three cracked bowls (Services/BowlMemoryService) once Bootstrap has finished starting the
-- server (Config.Names.ReadyAttribute on Workspace), so WorldService is running first. Its own Script, so Bootstrap
-- needs no new line; a failed start warns and leaves the rest of the server alone. Stops the service on shutdown.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Config") :: ModuleScript) :: any
local READY: string = Config.Names.ReadyAttribute

while Workspace:GetAttribute(READY) ~= true do
	Workspace:GetAttributeChangedSignal(READY):Wait()
end

local Service: any = nil
local ok, problem = pcall(function()
	Service = require(script.Parent:WaitForChild("Services"):WaitForChild("BowlMemoryService", 10) :: ModuleScript) :: any
	Service.Start()
end)
if not ok then
	warn("[Asura] Bowl memories startup failed: " .. tostring(problem))
	return
end
game:BindToClose(function()
	pcall(Service.Destroy)
end)
