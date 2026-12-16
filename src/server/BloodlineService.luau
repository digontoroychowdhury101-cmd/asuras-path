--!strict
-- Server side of bloodline rolls (BloodlineRules). A roll is decided and saved inside the profile transaction before
-- it is returned, so a client only ever shows a saved result. OFF unless BloodlineRules.Config.Enabled. No remote,
-- product, pass or prompt exists yet; the bloodline roll is never sold. Nothing requires this module until the
-- roll screen is built.
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Rules: any = require(Shared.Shared.BloodlineRules)
local Persistence: any = require(script.Parent.PersistenceService)

local Service = {}
local rng = Random.new()

local function kindOf(kind: any): boolean
	return kind == "Blood" or kind == "Look"
end

-- The odds the roll screen shows before the next roll of `kind`, pity and starting chance included.
function Service.Odds(id: number, kind: string): (any, string?)
	if not Rules.Config.Enabled then
		return nil, "Off"
	end
	if not kindOf(kind) then
		return nil, "BadRequest"
	end
	local profile = Persistence.Get(id)
	if not profile then
		return nil, "Profile session unavailable"
	end
	return Rules.odds(profile.bloodline, kind), nil
end

-- One roll. `serial` is the client's roll count of this kind plus one; a repeat of the same serial returns the saved
-- result and spends nothing. Returns ok, the outcome ("Rolled", "Duplicate", "Stale", "NoToken" or an error), result.
function Service.Roll(id: number, kind: string, serial: number): (boolean, string?, string?)
	if not Rules.Config.Enabled then
		return false, "Off", nil
	end
	if not kindOf(kind) or type(serial) ~= "number" or serial ~= serial or serial % 1 ~= 0 then
		return false, "BadRequest", nil
	end
	local draws = { rng:NextNumber(), rng:NextNumber(), rng:NextNumber() } -- stable across transaction retries
	local outcome: string?, result: string? = nil, nil
	local ok, err = Persistence.Transaction(id, function(p: any)
		outcome, result = Rules.roll(p.bloodline, kind, serial, draws)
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

-- Wears an owned bloodline or look again. Under the "Kept" rule this is the shrine's job; no shrine UI exists yet.
function Service.Switch(id: number, kind: string, bloodline: string): (boolean, string?)
	if not Rules.Config.Enabled then
		return false, "Off"
	end
	if not kindOf(kind) or type(bloodline) ~= "string" then
		return false, "BadRequest"
	end
	local switched = false
	local ok, err = Persistence.Transaction(id, function(p: any)
		switched = Rules.switch(p.bloodline, kind, bloodline)
		return switched
	end)
	return ok and switched, err
end

return Service
