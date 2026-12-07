--!strict
-- The player's rope pull on an ossuary bell (authored in STYL Animator, 4 Dec 2026; feet re-planted on 8 Dec by
-- tools/qa/BellPullFootFix.luau, which kept the timing).
-- Times are seconds after the ring prompt fires; BellSwing decides when the bell actually strikes.
local hasScript = pcall(function() return script.Parent end)
local BellSwing: any = if hasScript then require((script :: any).Parent:WaitForChild("BellSwing")) else require("./BellSwing")

local BellPull = {}

-- Only an owned, uploaded Animation ID belongs here; nil keeps the pull off.
BellPull.animationId = "rbxassetid://107456328220854" :: string?
BellPull.promptName = "OssuaryBellPrompt"

BellPull.keys = table.freeze({
	reach = 0.0,
	rise = 0.10,
	pull = 0.30, -- the heaviest frame: hands at the chest, hips dropped
	settle = 0.42,
	recoil = 0.83,
	release = 1.10,
	neutral = 1.40,
})
BellPull.length = BellPull.keys.neutral

-- When the first strike lands after one pull from rest, or nil if one pull cannot make the bell strike.
function BellPull.firstStrike(bellId: string): number?
	local d = BellSwing.defaultsFor(bellId)
	if not d then
		return nil
	end
	local amplitude = BellSwing.addRing(0, d.maxAngle)
	local times = BellSwing.strikes(amplitude, d.period, d.damping, d.strikeAngle, d.period * 4)
	return times[1]
end

-- The pull must visibly land before the bell answers it.
function BellPull.pullLeadsStrike(bellId: string): boolean
	local strike = BellPull.firstStrike(bellId)
	return strike ~= nil and BellPull.keys.pull < strike
end

function BellPull.isBellPrompt(name: string): boolean
	return name == BellPull.promptName
end

return table.freeze(BellPull)
