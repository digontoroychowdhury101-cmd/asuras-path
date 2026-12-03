--!strict
-- Paste into a temporary server Script during Studio Play. Read Log and Done.
-- Two-player checks (use friends with positive Roblox user IDs for party removal):
-- - Form a party with two clients. Send a bell call and watch it on both clients for 4 s.
-- - Press Y, then 1, 2 or 3. Check that the choice sends a call without firing combat input.
-- - Reopen with Y and press Escape to close.
-- - Have the leader hold N on the other player. Check that both players leave the party.
-- - Walk into and attack the other player. Check that players cannot damage each other outside a duel.
-- - Use Walk on. Check that only your client hides the other player.
-- - Use Show again. Check that your client restores the other player.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local output: { string } = {}

local function log(message: string)
	table.insert(output, message)
	script:SetAttribute("Log", table.concat(output, "\n"))
end

local function check(name: string, test: () -> ())
	local ok, err = pcall(test)
	log(if ok then "PASS " .. name else "FAIL " .. name .. " " .. tostring(err))
end

local function waitFor<T>(value: () -> T?, seconds: number): T?
	local deadline = os.clock() + seconds
	repeat
		local result = value()
		if result ~= nil then
			return result
		end
		task.wait(0.2)
	until os.clock() >= deadline
	return nil
end

local ok, err = pcall(function()
	assert(RunService:IsStudio(), "Studio only")
	local shared = ReplicatedStorage.AsurasPath.Shared
	local services = ServerScriptService.AsurasPath.Services
	local Rules = require(shared.PartyRules)
	local CharacterService = require(services.CharacterService)
	local PartyService = require(services.PartyService)
	local player = assert(waitFor(function()
		for _, candidate in Players:GetPlayers() do
			if candidate:GetAttribute("PartyId") == "" and CharacterService.GetEntity(candidate.UserId) then
				return candidate
			end
		end
		return nil
	end, 45), "no ready solo player")

	check("solo leader cannot remove self", function()
		local userId = player.UserId
		local solo = assert(Rules.create("probe", userId, os.clock()).party)
		local store = { probe = solo }
		local result = Rules.remove(store, solo.id, userId, userId)
		assert(not result.ok and result.reason == "self" and store.probe == solo)
	end)

	check("solo bell call accepts three and rejects the fourth", function()
		for index = 1, 3 do
			assert(PartyService.SendBellCall(player, "Rest", nil), "rejected call " .. index)
		end
		assert(not PartyService.SendBellCall(player, "Rest", nil), "accepted fourth call")
	end)

	check("players outside a duel are not hostile", function()
		local other = assert(waitFor(function()
			for _, candidate in Players:GetPlayers() do
				if candidate ~= player and CharacterService.GetEntity(candidate.UserId) then
					return candidate
				end
			end
			return nil
		end, 20), "run with two players")
		local first = assert(CharacterService.GetEntity(player.UserId))
		local second = assert(CharacterService.GetEntity(other.UserId))
		assert(first.Kind == "Player" and second.Kind == "Player" and first.Duel == nil and second.Duel == nil)
		assert(not CharacterService.IsHostile(first.Id, second.Id) and not CharacterService.IsHostile(second.Id, first.Id))
	end)
end)
if not ok then
	log("FAIL " .. tostring(err))
end
script:SetAttribute("Done", true)
