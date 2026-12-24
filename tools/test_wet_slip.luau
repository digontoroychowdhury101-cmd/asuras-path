--!nonstrict
-- WetSlip: how far wet ground carries a sprint. Arithmetic only: the Humanoid pulls against it in the game, so the studs are measured there again.
-- Run from the project root: python3 tools/lune_compat.py tools/test_wet_slip.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local V = roblox.Vector3
local Slip = luau.load(fs.readFile("src/shared/WetSlip.luau"), { debugName = "WetSlip", environment = { Vector3 = V } })()
local sprint = string.match(fs.readFile("src/shared/CombatSettings.luau"), "SprintSpeed = ([%d%.%s%*]+)")
check("the sprint is the game's own", luau.load("return " .. sprint)() == Slip.Sprint)
local S, WALK = Slip.Sprint, 16 * 1.4
local X, Z = V.new(1, 0, 0), V.new(0, 0, 1)

-- Steers along `path` (a function of time) and returns how far the body ends from where a dry one would, frame by frame.
local function run(path, wet, fps, seconds)
	local state, off, log = Slip.new(), V.zero, {}
	for i = 0, seconds * fps do
		local wanted = path(i / fps)
		local got, slipping = Slip.step(state, wanted, wet, 1 / fps)
		off += (got - wanted) / fps
		table.insert(log, { Wanted = wanted, Got = got, Slipping = slipping, Off = off })
	end
	return off, log
end
local stop = function(t) return if t < 1 then X * S else V.zero end
for _, fps in { 30, 60, 144 } do
	local off = run(stop, 1, fps, 3)
	check(string.format("stop at %d fps: up to 2.5 studs on (%.2f)", fps, off.X), off.X > 2.3 and off.X <= 2.5 and off.Z == 0)
	local side = run(function(t) return if t < 1 then X * S else Z * S end, 1, fps, 3)
	check(string.format("sharp turn at %d fps: up to 1.5 outward (%.2f)", fps, side.X), side.X > 0.8 and side.X <= 1.5 and side.Z <= 0 and side.Z > -0.8)
end
local half = run(stop, 0.5, 60, 3)
check("half as wet, half as far or less", half.X > 0 and half.X <= 1.25)
check("dry: nothing", run(stop, 0, 60, 3) == V.zero)
check("a walk never slips", run(function(t) return if t < 1 then X * WALK else V.zero end, 1, 60, 3) == V.zero)

local _, log = run(function(t) return if t < 0.5 then V.zero elseif t < 1 then X * WALK else X * S end, 1, 60, 2)
local same = true
for _, f in log do same = same and f.Got == f.Wanted and not f.Slipping end
check("speeding up is never held back", same)
_, log = run(function(t) return if t < 1 then X * S else Z * S end, 1, 60, 1.5)
check("a turn has two thirds of its new speed in the first frame, all of it within a fifth of a second", log[61].Got.Z > S * 0.66 and log[73].Got.Z > S * 0.99 and log[61].Slipping)

-- Letting go of sprint and stick a moment apart: the slip is remembered below the sprint, until he stands.
local fade = run(function(t) return if t < 1 then X * S elseif t < 1.05 then X * WALK else V.zero end, 1, 60, 3)
check(string.format("sprint let go before the stick: still slips (%.2f)", fade.X), fade.X > 1 and fade.X <= 2.5)
_, log = run(function(t) return if t < 1 then X * S else V.zero end, 1, 60, 3)
check("and it ends", not log[#log].Slipping and log[#log].Got == V.zero)
local settled = 0
for i = 61, #log do if log[i].Slipping then settled += 1 end end
check("within half a second (" .. settled .. " frames)", settled <= 30)

-- Turning on the spot for ever, about face, zigzag: never faster than a sprint.
local worst = 0
for _, path in { function(t) return V.new(math.cos(t * 4), 0, math.sin(t * 4)) * S end, function(t) return (if t % 1 < 0.5 then X else -X) * S end,
	function(t) return (if t % 0.4 < 0.2 then X + Z else X - Z).Unit * S end } do
	local _, frames = run(path, 1, 60, 10)
	for _, f in frames do worst = math.max(worst, f.Got.Magnitude) end
end
check(string.format("circles, about-faces and zigzags are never faster than a sprint (%.2f)", worst), worst <= S + 1e-6)

-- The same at every weapon's sprint and in every direction (Player feel's reader, 24 Dec: fists sprint at 1.05, daggers at 1.08, and a slanted
-- heading times 33.6 rounds to a hair above it; tapping the stick then ran 12% faster than running).
for _, pace in { 0.8, 1, 1.05, 1.08 } do
	local top, tapping = 0, 0
	for degrees = 0, 355, 5 do
		local a = math.rad(degrees + 0.37)
		local ahead = V.new(math.cos(a), 0, math.sin(a)) * S * pace
		local _, frames = run(function(t) return if math.floor(t * 60 + 0.5) % 8 < 6 then ahead else V.zero end, 1, 60, 4)
		local covered = 0
		for _, f in frames do
			top = math.max(top, f.Got.Magnitude)
			covered += f.Got.Magnitude
		end
		tapping = math.max(tapping, covered / #frames)
		_, frames = run(function(t) return if t % 0.4 < 0.2 then ahead else V.new(-ahead.Z, 0, ahead.X) end, 1, 60, 4)
		for _, f in frames do top = math.max(top, f.Got.Magnitude) end
	end
	local most = S * pace
	check(string.format("sprint x%.2f, every heading: never above %.1f (%.2f)", pace, most, top), top <= most + 1e-4)
	check(string.format("sprint x%.2f: tapping is no faster than running (%.1f)", pace, tapping), tapping <= S * pace + 1e-4)
end
-- Who slips: a colossal weapon's sprint does, the fastest walk does not.
local function stopFrom(speed) return run(function(t) return if t < 1 then X * speed else V.zero end, 1, 60, 3).X end
check(string.format("a colossal weapon's sprint of 26.9 slips (%.2f)", stopFrom(26.9)), stopFrom(26.9) > 1.5 and stopFrom(26.9) <= 2.5)
check("the fastest walk of 24.2 does not", stopFrom(24.2) == 0)
do
	local still = Slip.new()
	Slip.step(still, X * S, 1, 1 / 60)
	local got = Slip.step(still, V.zero, 1, 0)
	check("a frame of no length gives a number, and no more than his sprint", got.Magnitude <= S + 1e-4)
end

local state = Slip.new()
Slip.step(state, X * S, 1, 1 / 60)
Slip.step(state, V.zero, 1, 1 / 60)
state = Slip.new()
check("a dodge ends it at once", select(1, Slip.step(state, V.zero, 1, 1 / 60)) == V.zero)
print(string.format("wet slip: %d passed, %d failed", passed, failed))
if failed > 0 then error("wet slip failed") end
