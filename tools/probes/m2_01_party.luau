--!strict
-- Studio server Play probe for solo party creation, leader attributes and altar prompt bindings.
-- Paste into a temporary server Script during Play and read its Log and Done attributes.
--[[
MANUAL CHECK — Studio 2-player local server test (Windows only, record separately).
Player 1 creates a party at an altar. Check that Rest remains visible and Interact still rests.
With two Roblox friends, player 2 uses "Join party" or the invite join-data path.
On each client, read the other player's PartyMembers and verify both lists match in join order.
If Studio supplies synthetic user IDs, exercise the friend/invite steps with authenticated friends.
]]
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local output: { string } = {}

local function log(message: string)
	table.insert(output, message)
	script:SetAttribute("Log", table.concat(output, "\n"))
end

local function waitFor(test: () -> boolean, seconds: number): boolean
	local deadline = os.clock() + seconds
	repeat
		if test() then
			return true
		end
		task.wait(0.2)
	until os.clock() >= deadline
	return false
end

local ok, err = pcall(function()
	assert(RunService:IsStudio(), "Studio only")
	assert(waitFor(function()
		local player = Players:GetPlayers()[1]
		local character = if player then player.Character else nil
		return workspace:GetAttribute("AsuraReady") == true and character ~= nil
			and character:FindFirstChild("HumanoidRootPart") ~= nil and player:GetAttribute("PartyId") ~= nil
	end, 45), "server, party service or characters not ready")

	local server = assert(ServerScriptService:FindFirstChild("AsurasPath"), "server root missing")
	local services = assert(server:FindFirstChild("Services"), "services missing")
	local PartyService = require(assert(services:FindFirstChild("PartyService"), "PartyService missing") :: ModuleScript)
	local player = assert(Players:GetPlayers()[1])
	local character = assert(player.Character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local closest: BasePart? = nil
	local distance = math.huge
	for _, tagged in CollectionService:GetTagged("AsuraAltar") do
		local part = if tagged:IsA("BasePart") then tagged elseif tagged:IsA("Model") then tagged.PrimaryPart else nil
		if part and part:IsDescendantOf(workspace) then
			local candidate = (root.Position - part.Position).Magnitude
			if candidate < distance then
				closest, distance = part, candidate
			end
		end
	end
	local altar = assert(closest, "no altar in the world")
	local rest = altar:FindFirstChild("RestPrompt")
	assert(rest and rest:IsA("ProximityPrompt") and rest.Enabled, "RestPrompt missing or disabled")
	local partyPrompts = 0
	for _, prompt in CollectionService:GetTagged("AsuraPartyPrompt") do
		if prompt:IsA("ProximityPrompt") and prompt:IsDescendantOf(altar) then
			assert(prompt.KeyboardKeyCode ~= rest.KeyboardKeyCode, prompt.Name .. " shares the Rest keyboard key")
			assert(prompt.GamepadKeyCode ~= rest.GamepadKeyCode, prompt.Name .. " shares the Rest gamepad button")
			partyPrompts += 1
		end
	end
	assert(partyPrompts == 3, "expected three party prompts at the altar")
	log("PASS RestPrompt enabled with separate bindings from all three party prompts")
	local partyId = HttpService:GenerateGUID(false)
	local savedPivot = character:GetPivot()
	character:PivotTo(altar.CFrame + Vector3.new(0, altar.Size.Y / 2 + 3, 0))
	local created, result = pcall(PartyService.CreateAtAltar, player, partyId)
	character:PivotTo(savedPivot)
	assert(created and result, "create at altar failed")
	local leaderId = tostring(player.UserId)
	assert(player:GetAttribute("PartyId") == partyId, "PartyId missing")
	assert(player:GetAttribute("PartyLeader") == leaderId, "PartyLeader mismatch")
	assert(player:GetAttribute("PartyMembers") == leaderId, "PartyMembers mismatch")
	log("PASS solo PartyId, PartyLeader and PartyMembers")
end)
if not ok then
	log("FAIL " .. tostring(err))
end
script:SetAttribute("Done", true)
