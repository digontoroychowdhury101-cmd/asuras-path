--!strict
local BellSwing = require("../src/shared/BellSwing")

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

check("swing target name", BellSwing.swingTargetName == "Swing")
check("Swing Model is a swing target", BellSwing.isSwingTarget("Model", "Swing"))
check("Swing Part is not a swing target", not BellSwing.isSwingTarget("Part", "Swing"))
check("Model with another name is not a swing target", not BellSwing.isSwingTarget("Model", "Rope"))

local bellModel = { className = "Model", name = "OssuaryBell" }
local ropePart = { className = "Part", name = "Swing" }
local movingModel = { className = "Model", name = "Swing" }
local function identity(child: { className: string, name: string }): (string, string)
	return child.className, child.name
end

check("direct Swing Model wins over a same-named Part",
	BellSwing.resolveSwingTarget(bellModel, { ropePart, movingModel }, identity) == movingModel)
check("same-named Part alone falls back to the tagged model",
	BellSwing.resolveSwingTarget(bellModel, { ropePart }, identity) == bellModel)
check("empty child list falls back to the tagged model",
	BellSwing.resolveSwingTarget(bellModel, {}, identity) == bellModel)

local amplitude, period, damping, strikeAngle = 32, 3.4, 14, 18
check("swing starts at zero", BellSwing.angle(0, amplitude, period, damping) == 0)
check("negative time clamps to zero", BellSwing.angle(-1, amplitude, period, damping) == 0)
local previous = amplitude
for _, elapsed in { 1, 2, 5, 10 } do
	local envelope = BellSwing.amplitudeAt(elapsed, -amplitude, damping)
	check("envelope decays at " .. elapsed, envelope > 0 and envelope < previous)
	previous = envelope
end

check("weak swings cannot strike", #BellSwing.strikes(17, period, damping, strikeAngle, 30) == 0)
local peaks = BellSwing.strikes(amplitude, period, damping, strikeAngle, 30)
check("strong swings strike more than once", #peaks > 1)
check("horizon excludes later strikes", #BellSwing.strikes(amplitude, period, damping, strikeAngle, 0.5) == 0)
for index, elapsed in peaks do
	local angle = math.abs(BellSwing.angle(elapsed, amplitude, period, damping))
	check("strike is at an audible extreme", elapsed >= 0 and elapsed <= 30 and angle >= strikeAngle
		and angle > math.abs(BellSwing.angle(elapsed - 0.01, amplitude, period, damping))
		and angle > math.abs(BellSwing.angle(elapsed + 0.01, amplitude, period, damping)))
	if index > 1 then
		local spacing = elapsed - peaks[index - 1]
		check("strike spacing", spacing > 0 and math.abs(spacing - period / 2) < 0.05 * period)
	end
end

local current = 0
for _ = 1, 5 do
	local nextAmplitude = BellSwing.addRing(current, amplitude)
	check("repeated pulls build within the limit", nextAmplitude >= current and nextAmplitude <= amplitude)
	current = nextAmplitude
end
check("repeated pulls reach the limit", current == amplitude)
check("negative input cannot produce negative amplitude", BellSwing.addRing(-100, amplitude) >= 0)

local rest = BellSwing.restTime(amplitude, damping, strikeAngle)
check("rest time is finite and nonnegative", rest >= 0 and rest < math.huge)
check("the envelope reaches 0.3 degrees at rest", math.abs(BellSwing.amplitudeAt(rest, amplitude, damping) - 0.3) < 1e-6)
check("a quiet bell is already at rest", BellSwing.restTime(0.3, damping, strikeAngle) == 0)

local great = BellSwing.defaultsFor("GreatBell")
check("GreatBell defaults", great ~= nil and great.maxAngle == 32 and great.period == 3.4
	and great.damping == 14 and great.strikeAngle == 18 and great.soundRollOff == 900)
local mourning = BellSwing.defaultsFor("MourningBell")
check("MourningBell defaults", mourning ~= nil and mourning.maxAngle == 24 and mourning.period == 1.7
	and mourning.damping == 7 and mourning.strikeAngle == 12 and mourning.soundRollOff == 300)
check("unknown BellId has no defaults", BellSwing.defaultsFor("OtherBell") == nil)
for id, defaults in BellSwing.DEFAULTS do
	local firstPull = BellSwing.addRing(0, defaults.maxAngle)
	check(id .. " can strike from rest", #BellSwing.strikes(firstPull, defaults.period, defaults.damping,
		defaults.strikeAngle, defaults.period) > 0)
end

print(string.format("bell swing: %d passed, %d failed", passed, failed))
if failed > 0 then error("bell swing failed") end
