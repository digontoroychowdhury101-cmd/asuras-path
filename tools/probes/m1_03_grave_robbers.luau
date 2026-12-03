-- Studio Play probe for expansion card M1-03 (the grave-robber camp, acceptance 8). Not a test suite: paste this as
-- the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau require gets its
-- own module copies). Read the result from the script's "Log" and "Done" attributes.
-- It moves the player to the Canyon Tomb forecourt, waits for the camp and its crew, checks the camp's budget and
-- streaming, the locked ledger (through the prompt's own path), fells the three diggers and the captain (both knots), checks 60 and 400 once,
-- reads the ledger, fells the captain a second time and checks 60 again with no second 400.
local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local function waitFor(fn, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = fn()
		if value ~= nil and value ~= false then return value end
		task.wait(0.2)
	until os.clock() >= deadline
	return nil
end
local failures = 0
local function check(name, condition, detail)
	if condition then
		log("PASS " .. name)
	else
		failures += 1
		log("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end

local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local Services = SSS.AsurasPath.Services
	local AI = require(Services.AIService)
	local Chars = require(Services.CharacterService)
	local WorldService = require(Services.WorldService)
	local CampService = require(Services.GraveRobberCampService)
	local Camp = require(RS.AsurasPath.Shared.GraveRobberCamp)
	local Overworld = require(RS.AsurasPath.Shared.Overworld)
	local Combat = require(RS:FindFirstChild("CombatRules", true) :: ModuleScript)

	local p = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	local pid = p.UserId
	local pe = assert(waitFor(function()
		if not p.Character then p:LoadCharacter() end
		local e = Chars.GetEntity(pid)
		return if e and e.Root then e else nil
	end, 30), "no player entity")
	local s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")

	-- To the forecourt, beside the road, facing the camp.
	local site = Overworld.Minibosses.GraveRobberCaptain
	local rx, rz = Camp.toWorld(20, -70)
	local ground = Camp.Frame.Y + Camp.FloorLift
	pe.Model:PivotTo(CFrame.lookAt(Vector3.new(rx, ground + 4, rz), Vector3.new(site.Placement.X, ground + 4, site.Placement.Z)))
	pe.Fighter.KOProtected = true

	local camp = waitFor(function() return CampService.Model() end, 60)
	check("the camp is raised near the Saltreach", camp ~= nil)
	if camp then
		local parts, sounds = 0, 0
		for _, d in camp:GetDescendants() do
			if d:IsA("BasePart") then parts += 1 elseif d:IsA("Sound") then sounds += 1 end
		end
		check("the camp is within budget", parts <= Camp.MaxParts and sounds <= Camp.MaxSounds, string.format("%d parts, %d sounds", parts, sounds))
		check("the camp streams as one Atomic model", camp.ModelStreamingMode == Enum.ModelStreamingMode.Atomic and camp.Parent ~= nil)
		check("no camp part is Neon", (function()
			for _, d in camp:GetDescendants() do
				if d:IsA("BasePart") and d.Material == Enum.Material.Neon then return false end
			end
			return true
		end)())
		local page = camp:FindFirstChild(Camp.LedgerPart)
		check("the ledger page carries its prompt", page ~= nil and page:FindFirstChildOfClass("ProximityPrompt") ~= nil)
	end

	-- The ledger through the prompt's own path (GraveRobberCampService.Read): the player steps up to the page first.
	local function readAtPage()
		local page = camp and camp:FindFirstChild(Camp.LedgerPart)
		if not page then return "NoPage" end
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(page.Position + Vector3.new(3, 2, 0), page.Position))
		task.wait(0.3)
		return CampService.Read(p)
	end
	local playerGui = p:FindFirstChildOfClass("PlayerGui")
	local already = s.Minibosses[Camp.Flag] == true
	if already then
		log("NOTE this profile already holds " .. Camp.Flag .. "; the 400 check expects none (as on any later visit)")
	else
		check("before the captain falls the ledger is locked", readAtPage() == "Locked"
			and (playerGui == nil or playerGui:FindFirstChild("GraveRobberLedger") == nil))
	end

	local function total()
		return (p:GetAttribute("AsuraEssence") or 0) + (p:GetAttribute("AsuraUnbanked") or 0)
	end
	local function spawnFresh(spawnId)
		return waitFor(function()
			local id = AI.SpawnMob(spawnId)
			local e = id and Chars.GetEntity(id)
			if e and e.Fighter.State ~= "KO" then
				AI.ResetMob(spawnId)
				return id
			end
			return nil
		end, 30)
	end
	local function stand(e)
		local g = e.Root.Position
		local spot = g + e.Root.CFrame.LookVector * 2.5
		pe.Root.Anchored = true
		pe.Model:PivotTo(CFrame.lookAt(spot, Vector3.new(g.X, spot.Y, g.Z)))
		task.wait(0.3)
	end
	local function finish(e)
		stand(e)
		Combat.addPosture(e.Fighter, Combat.maxPosture(e.Fighter) + 1, Chars.Now(), nil, pid)
		task.wait(0.1)
		Chars.PushIntent(pid, "Heavy")
		task.wait(2.5)
	end

	-- The crew first.
	for _, crew in site.Crew do
		local id = spawnFresh(crew.Spawn)
		local e = id and Chars.GetEntity(id)
		check(crew.Spawn .. " stands in the camp", e ~= nil)
		if e then
			local before = total()
			stand(e)
			Chars.ApplyArea(pid, id, e.Fighter.MaxHP + 50, 0, true)
			task.wait(1)
			check(crew.Spawn .. " falls and pays its Essence", e.Fighter.State == "KO"
				and total() - before == 40, total() - before)
		end
	end

	-- The captain: two knots, 60 a kill, 400 once.
	local reward = 400
	for round = 1, 2 do
		local id = spawnFresh(site.Spawn)
		local e = id and Chars.GetEntity(id)
		check("captain " .. round .. " stands in the camp", e ~= nil)
		if not e then break end
		check("captain " .. round .. " has two knots", e.Model:GetAttribute("KnotsLeft") == 2, e.Model:GetAttribute("KnotsLeft"))
		local before = total()
		finish(e)
		check("captain " .. round .. ": one knot after the first deathblow", e.Model:GetAttribute("KnotsLeft") == 1 and e.Fighter.State ~= "KO",
			e.Model:GetAttribute("KnotsLeft"))
		finish(e)
		check("captain " .. round .. " falls after the second", e.Fighter.State == "KO", e.Fighter.State)
		task.wait(3) -- the reward commits through the save queue
		local gained = total() - before
		local expected = 60 + (if round == 1 and not already then reward else 0)
		check(string.format("captain %d pays %d", round, expected), gained == expected, gained)
		check("captain " .. round .. ": the reward flag is held", s.Minibosses[Camp.Flag] == true)
		if round == 1 then
			local essence = total()
			local knewIt = s.Discoveries[Camp.Discovery] == true
			local read = readAtPage()
			check("after the captain falls the ledger reads", read == (if knewIt then "Known" else "Read"), read)
			local gui = playerGui and playerGui:FindFirstChild("GraveRobberLedger")
			local body = gui and gui:FindFirstChild("Lines", true)
			local card = gui and gui:FindFirstChild("Card")
			check("the page opens in the reader's PlayerGui", gui ~= nil and gui:IsA("BillboardGui"))
			task.wait(0.2) -- one frame for text layout
			check("the lines fit the card", body ~= nil and card ~= nil and body.TextFits
				and body.TextBounds.Y <= card.AbsoluteSize.Y and body.TextBounds.X <= card.AbsoluteSize.X,
				body and string.format("fits=%s bounds=%s card=%s size=%s", tostring(body.TextFits), tostring(body.TextBounds),
					tostring(card and card.AbsoluteSize), tostring(body.TextSize)))
			task.wait(2)
			local listed = select(2, string.gsub("," .. (p:GetAttribute("AsuraDiscoveries") or "") .. ",", "," .. Camp.Discovery .. ",", ""))
			check("reading the ledger sets the discovery once", s.Discoveries[Camp.Discovery] == true and listed == 1, listed)
			check("reading the ledger pays nothing", total() == essence, total() - essence)
			check("a second reading is known, not a second find", readAtPage() == "Known" and select(2, string.gsub(
				"," .. (p:GetAttribute("AsuraDiscoveries") or "") .. ",", "," .. Camp.Discovery .. ",", "")) == 1)
		end
	end
	pe.Root.Anchored = false
	pe.Fighter.KOProtected = false
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
end)
if not ok then log("ERROR " .. tostring(err)) end
script:SetAttribute("Done", true)
