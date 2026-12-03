--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/HiddenWalls
-- Expansion M3-01, "Walls that remember": shows each hidden wall as this player knows it. The server keeps every
-- seal solid for everyone (Services/HiddenWallService). Once the wall's id is in this player's AsuraDiscoveries (the
-- flag saved when their third hit opened it, published again on every join), this client hides the seal and the
-- crack, stops them colliding or blocking the camera, shows the rubble and enables the find's prompt. Other
-- players' clients are not touched. Nothing fades or flashes: the change is one step.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Kit = require(Shared:WaitForChild("HiddenWalls") :: ModuleScript)

local player = Players.LocalPlayer
local found: { [string]: boolean } = {}
local watching: { [Instance]: RBXScriptConnection } = {}

-- One part or prompt of a wall, opened or not. Opening only ever goes one way (discoveries are set-only).
local function applyOne(item: Instance, open: boolean)
	if item:IsA("BasePart") then
		local role = item:GetAttribute(Kit.RoleAttribute)
		if open and (role == "Seal" or role == "Crack") then
			item.Transparency = 1
			item.CanCollide = false
			item.CanQuery = false
		elseif open and role == "Rubble" then
			item.Transparency = 0
		end
	elseif item:IsA("ProximityPrompt") then
		item.Enabled = open
	end
end

local function apply(model: Instance, open: boolean)
	for _, item in model:GetDescendants() do
		applyOne(item, open)
	end
end

local function openFor(model: Instance): boolean
	local id = model:GetAttribute(Kit.WallAttribute)
	return type(id) == "string" and found[id] == true
end

local function track(model: Instance)
	apply(model, openFor(model))
	if not watching[model] then
		-- A part that replicates after the model (streaming) gets the same treatment.
		watching[model] = model.DescendantAdded:Connect(function(item: Instance)
			applyOne(item, openFor(model))
		end)
	end
end

local function untrack(model: Instance)
	local connection = watching[model]
	watching[model] = nil
	if connection then
		connection:Disconnect()
	end
end

local function onDiscoveries()
	found = Kit.parseFound(player:GetAttribute("AsuraDiscoveries"))
	for _, model in CollectionService:GetTagged(Kit.Tag) do
		track(model)
	end
end

CollectionService:GetInstanceAddedSignal(Kit.Tag):Connect(track)
CollectionService:GetInstanceRemovedSignal(Kit.Tag):Connect(untrack)
player:GetAttributeChangedSignal("AsuraDiscoveries"):Connect(onDiscoveries)
onDiscoveries()
