--!strict
-- Run as a temporary server Script during Studio Play with one player. Read a memorial
-- when Log says ready, then inspect Log and Done on this Script.
-- Two-player check for later:
-- - Form one party with two players and stand within 60 studs of each other.
-- - Read a fresh tablet on the reader. Check LoreEntries and the Essence gain in both profiles.
-- - Check that the reader's usual lore window opens and the witness receives only a notice.
-- - Read the same tablet again on each player. Neither profile should gain more Essence.
-- - Share a quest step with both players eligible. Check their own flags and keep their windows separate.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local output: { string } = {}

local function log(message: string)
	table.insert(output, message)
	script:SetAttribute("Log", table.concat(output, "\n"))
end

local function waitFor<T>(value: () -> T?, seconds: number): T?
	local deadline = os.clock() + seconds
	repeat
		local result = value()
		if result ~= nil then return result end
		task.wait(0.2)
	until os.clock() >= deadline
	return nil
end

local ok, err = pcall(function()
	assert(RunService:IsStudio(), "Studio only")
	local services = ServerScriptService.AsurasPath.Services
	local Catalog = require(ReplicatedStorage.AsurasPath.Shared.NarrativeCatalog)
	local Actions = require(services.DialogueActions)
	local Party = require(services.PartyService)
	local Witness = require(services.WitnessService)

	local player = assert(waitFor(function(): Player?
		local current = Players:GetPlayers()
		if #current == 1 and current[1].Character and Actions.view(current[1].UserId) then
			return current[1]
		end
		return nil
	end, 45), "no ready solo player")

	local observed: string? = nil
	local disconnect = Actions.OnShared(function(reader: Player, kind: "Lore" | "Step", id: string)
		if reader == player and kind == "Lore" then
			observed = id
		end
	end)
	log("Ready for a memorial read")
	local id = waitFor(function() return observed end, 120)
	disconnect()

	assert(id, "no shared lore event after a memorial read")
	assert(Catalog.Lore[id], "unknown lore id")
	assert(Actions.view(player.UserId).inventory.LoreEntries[id], "reader missing LoreEntries flag")
	log("PASS OnShared fired after a successful lore read")

	assert(#Players:GetPlayers() == 1 and Party.PartyIdOf(player.UserId) == nil, "the reader must be solo")
	assert(#Witness.GetWitnesses(player) == 0, "solo read found a witness")
	log("PASS WitnessService found no witnesses for the solo reader")
end)
if not ok then log("FAIL " .. tostring(err)) end
script:SetAttribute("Done", true)
