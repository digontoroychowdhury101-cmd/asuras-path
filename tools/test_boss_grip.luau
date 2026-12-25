--!strict
-- Anselm's polearm goes back into his fists after a fade (BossRigs.seat), and stays where a clip put it. Offline maths only, no Studio.
local Roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Rigs = Scene.load("src/shared/BossRigs.luau", {})
local V3, CF = Roblox.Vector3, Roblox.CFrame

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
-- how far `to` is from the haft, sampled finely
local function gap(weapon: any, line: { any }, to: any): number
	local best = math.huge
	for i = 1, #line - 1 do
		for k = 0, 100 do best = math.min(best, (weapon * line[i]:Lerp(line[i + 1], k / 100) - to).Magnitude) end
	end
	return best
end

for phase = 1, 2 do
	local grip = Rigs.ByTemplate["AsuraBoss_GrandmasterShen_P" .. phase].Grip
	local rest = CF.new()
	check(`P{phase} the right palm lies on the haft at rest`, gap(rest, grip.Line, grip.Right) < 0.01)
	check(`P{phase} nothing moves in a clip playing alone`, (Rigs.seat(rest, grip.Line, grip.Right, nil).Position).Magnitude < 0.01)
	local right, left = grip.Right, grip.Right + (grip.Line[1] - grip.Line[#grip.Line]).Unit * 1.2 -- two fists on one straight haft
	local drifted = CF.new(0.5, -0.4, 0.3) * CF.Angles(0.15, -0.2, 0.1)
	check(`P{phase} the drift is a real one`, gap(drifted, grip.Line, right) > 0.3)
	local one, two = Rigs.seat(drifted, grip.Line, right, nil), Rigs.seat(drifted, grip.Line, right, left)
	check(`P{phase} the right fist has it again`, gap(one, grip.Line, right) < 0.01)
	check(`P{phase} one hand turns nothing`, (one.LookVector - drifted.LookVector).Magnitude < 1e-4)
	check(`P{phase} both fists have it again`, gap(two, grip.Line, right) < 0.03 and gap(two, grip.Line, left) < 0.03)
	local away = right + V3.new(0, 6, 0)
	check(`P{phase} a left hand on its way elsewhere turns nothing`, (Rigs.seat(drifted, grip.Line, right, away).LookVector - drifted.LookVector).Magnitude < 1e-4)
end
local want = CF.Angles(0.9, -0.4, 0.3)
local _, all = want:ToAxisAngle()
local first = Rigs.toward(CF.new(), want, 0.1)
local _, one = first:ToAxisAngle()
check("a turn goes no faster than it may", math.abs(one - 0.1) < 1e-3 and all > 0.5)
local at = CF.new()
for _ = 1, math.ceil(all / 0.1) + 1 do at = Rigs.toward(at, want, 0.1) end
check("and arrives", (at.LookVector - want.LookVector).Magnitude < 1e-3 and (at.UpVector - want.UpVector).Magnitude < 1e-3)
print(`{passed} passed, {failed} failed`)
if failed > 0 then error("boss grip") end
