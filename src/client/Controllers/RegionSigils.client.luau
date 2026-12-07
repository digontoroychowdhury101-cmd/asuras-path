--!strict
-- Region thresholds (R5): every sealing-pillar sigil (tag RegionSigil, built by RegionGateService) shows, for this player only, whether
-- the region it faces suits their power (AsuraLevel plus the forge tier, AsuraReinforce: RegionGates.power). Gold and closed at or
-- above the band minimum; ember and broken below. Steady: no flashing, no tween. It changes only when the level or the tier does. Local Transparency and Color writes, so each player sees their own.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local RegionGates = require(Shared:WaitForChild("RegionGates") :: ModuleScript) :: any

local TAG = "RegionSigil"
local COLOR = { Gold = Color3.fromRGB(226, 172, 74), Ember = Color3.fromRGB(196, 70, 36) }
local player = Players.LocalPlayer

local function level(): number?
	local value = player:GetAttribute("AsuraLevel")
	return if type(value) == "number" then value else nil
end

local function tier(): number
	return tonumber(player:GetAttribute("AsuraReinforce")) or 0
end

local function apply(sigil: Instance)
	local region = sigil:GetAttribute("SealRegion")
	if type(region) ~= "string" then
		return
	end
	local state = RegionGates.state(level(), region, tier())
	local closed = state == "Gold"
	for _, name in { "Seal", "Left", "Right" } do
		local part = sigil:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = COLOR[state]
			part.Transparency = if (name == "Seal") == closed then 0 else 1
		end
	end
end

local function applyAll()
	for _, sigil in CollectionService:GetTagged(TAG) do
		apply(sigil)
	end
end

-- Under streaming a sigil's parts can arrive after its Model, so a late part re-applies the state.
local watched: { [Instance]: RBXScriptConnection } = {}
local function watch(sigil: Instance)
	if not watched[sigil] then
		watched[sigil] = sigil.ChildAdded:Connect(function() apply(sigil) end)
	end
	apply(sigil)
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(watch)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(sigil: Instance)
	local c = watched[sigil]
	if c then
		c:Disconnect()
		watched[sigil] = nil
	end
end)
player:GetAttributeChangedSignal("AsuraLevel"):Connect(applyAll)
player:GetAttributeChangedSignal("AsuraReinforce"):Connect(applyAll)
for _, sigil in CollectionService:GetTagged(TAG) do
	watch(sigil)
end
