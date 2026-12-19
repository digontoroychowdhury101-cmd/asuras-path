--!strict
-- Server side of bloodline rolls (BloodlineRules, looks only). A roll is decided and saved inside the profile
-- transaction before it is returned, so a client only ever shows a saved result. OFF unless
-- BloodlineRules.Config.Enabled. No remote, product, pass or prompt exists yet (a bought reroll waits on the creator's
-- typed yes). Nothing requires this module until the roll screen is built.
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Rules: any = require(Shared.Shared.BloodlineRules)
local Persistence: any = require(script.Parent.PersistenceService)
local PolicyService = game:GetService("PolicyService")

local Service = {}
local rng = Random.new()

-- Whether this player may be offered a reroll bought with Robux. Roblox treats a bought reroll as a paid random item:
-- where ArePaidRandomItemsRestricted is set the offer is hidden and only the earned path remains. Fails closed.
function Service.CanBuyRolls(player: Player): boolean
	if not Rules.Config.Enabled then
		return false
	end
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	return ok and type(policy) == "table" and policy.ArePaidRandomItemsRestricted == false
end

-- The odds the roll screen shows before the next roll, pity, the starting chance and owned bloodlines included.
function Service.Odds(id: number): (any, string?)
	if not Rules.Config.Enabled then
		return nil, "Off"
	end
	local profile = Persistence.Get(id)
	if not profile then
		return nil, "Profile session unavailable"
	end
	return Rules.odds(profile.bloodline), nil
end

-- One roll. `serial` is the client's roll count plus one; a repeat of the same serial returns the saved result and
-- spends nothing. Returns ok, the outcome ("Rolled", "Duplicate", "Stale", "NoToken", "AllOwned" or an error), result.
function Service.Roll(id: number, serial: number): (boolean, string?, string?)
	if not Rules.Config.Enabled then
		return false, "Off", nil
	end
	if type(serial) ~= "number" or serial ~= serial or serial % 1 ~= 0 then
		return false, "BadRequest", nil
	end
	local draws = { rng:NextNumber(), rng:NextNumber(), rng:NextNumber() } -- stable across transaction retries
	local outcome: string?, result: string? = nil, nil
	local ok, err = Persistence.Transaction(id, function(p: any)
		outcome, result = Rules.roll(p.bloodline, serial, draws)
		return outcome == "Rolled"
	end)
	if not ok then
		return false, err, nil
	end
	return outcome == "Rolled" or outcome == "Duplicate", outcome, result
end

-- Pays a source's earned tokens once per save (a sovereign's or named underling's first defeat).
function Service.Grant(id: number, source: string): (boolean, string?)
	if not Rules.Config.Enabled then
		return false, "Off"
	end
	local paid = false
	local ok, err = Persistence.Transaction(id, function(p: any)
		paid = Rules.grant(p.bloodline, source)
		return paid
	end)
	return ok and paid, err
end

-- Wears an owned bloodline again (the shrine's job; no shrine UI exists yet).
function Service.Switch(id: number, bloodline: string): (boolean, string?)
	if not Rules.Config.Enabled then
		return false, "Off"
	end
	if type(bloodline) ~= "string" then
		return false, "BadRequest"
	end
	local switched = false
	local ok, err = Persistence.Transaction(id, function(p: any)
		switched = Rules.switch(p.bloodline, bloodline)
		return switched
	end)
	return ok and switched, err
end

return Service
