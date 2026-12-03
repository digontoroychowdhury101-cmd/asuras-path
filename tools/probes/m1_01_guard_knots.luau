-- Studio Play probe for expansion card M1-01 (guard knots). Not a test suite: paste this as the Source of a
-- temporary Script in ServerScriptService during Play (an execute_luau require gets its own module copies).
-- Before Play, give the SparringPhantom row a temporary `Knots = 2` line in the Edit place, and take it out by
-- hash afterwards (LOOP.md section 6, step 6). Read the result from the script's "Log" and "Done" attributes.
local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local AI = require(SSS.AsurasPath.Services.AIService)
	local Chars = require(SSS.AsurasPath.Services.CharacterService)
	local Combat = require(RS:FindFirstChild("CombatRules", true) :: ModuleScript)
	local p = Players:GetPlayers()[1]
	local pe
	for _ = 1, 30 do
		pe = Chars.GetEntity(p.UserId)
		if pe and pe.Root then break end
		if not p.Character then p:LoadCharacter() end
		task.wait(0.5)
	end
	if not pe then log("FAIL no player entity") return end
	local pid = p.UserId
	AI.ResetMob("DM_Sparring_Phantom")
	local gid = AI.SpawnMob("DM_Sparring_Phantom")
	local ge = gid and Chars.GetEntity(gid)
	if not ge then log("FAIL no guard") return end
	local seen = { ge.Model:GetAttribute("KnotsLeft") }
	for round = 1, 2 do
		local g = ge.Root.Position
		local spot = g + ge.Root.CFrame.LookVector * 2.5
		pe.Root.Anchored = true -- held in place, and kept alive below, while the probe works
		pe.Model:PivotTo(CFrame.lookAt(spot, Vector3.new(g.X, spot.Y, g.Z)))
		pe.Fighter.KOProtected = true
		task.wait(0.3)
		Combat.addPosture(ge.Fighter, Combat.maxPosture(ge.Fighter) + 1, Chars.Now(), nil, pid)
		task.wait(0.1)
		Chars.PushIntent(pid, "Heavy")
		task.wait(2.5)
		table.insert(seen, ge.Model:GetAttribute("KnotsLeft"))
		log(string.format("finish %d: knots=%s state=%s hp=%.0f/%.0f result=%s", round, tostring(ge.Model:GetAttribute("KnotsLeft")),
			ge.Fighter.State, ge.Fighter.ActiveHP, ge.Fighter.MaxHP, tostring(p:GetAttribute("AsuraResult"))))
	end
	pe.Root.Anchored = false
	local pass = seen[1] == 2 and seen[2] == 1 and seen[3] == 0 and ge.Fighter.State == "KO"
	log(if pass then "PASS" else "FAIL knots " .. table.concat(seen, ","))
end)
if not ok then log("ERROR " .. tostring(err)) end
script:SetAttribute("Done", true)
