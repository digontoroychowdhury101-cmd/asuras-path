-- The asking half of the engine run (tools/qa/engine_run.py), the same text on the server and on the player's side. Test copy only, never in the game's place.
-- Ten times a second it asks every line whose part of the fight is running. A line answers `good, said`; good = nil means there is nothing to judge yet.
-- engine_run.py puts SIDE, SWITCHES and LINES before this text and starts it with Engine(SIDE, SWITCHES, LINES).
local function Engine(side, switches, lines)
	local Players, Tags = game:GetService("Players"), game:GetService("CollectionService")
	local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
	local E = { Side = side, Switches = switches, Shared = Shared, Phase = "", Since = 0 }
	local out = Instance.new("StringValue")
	out.Name = "EngineSaid" .. side
	out.Parent = if side == "Server" then game:GetService("ServerStorage") else Players.LocalPlayer
	local faults, order = {}, {}
	local function heard(text, kind)
		local bad = kind == Enum.MessageType.MessageError
		if not bad and kind ~= Enum.MessageType.MessageWarning then return end
		local key = (if bad then "error " else "warning ") .. string.gsub(string.sub(text, 1, 300), "%s+", " ")
		if not faults[key] then faults[key] = { N = 0, Phase = E.Phase }; table.insert(order, key) end
		faults[key].N += 1
	end
	local Log = game:GetService("LogService")
	for _, m in Log:GetLogHistory() do heard(m.message, m.messageType) end
	Log.MessageOut:Connect(heard)
	local characters
	if side == "Server" then characters = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true)); E.Characters = characters end
	local function look()
		E.player = if side == "Server" then Players:GetPlayers()[1] else Players.LocalPlayer
		if not characters then E.boss = Tags:GetTagged("EngineBoss")[1]; return end
		E.me, E.foe = nil, nil
		for _, e in characters.Entities() do
			if E.player and e.Model == E.player.Character then E.me = e
			elseif e.Kind == "Enemy" and e.Model:GetAttribute("AsuraEncounter") == "GrandmasterShen" and e.Fighter.State ~= "KO" then E.foe = e end
		end
		E.boss = E.foe and E.foe.Model
		if E.boss and not Tags:HasTag(E.boss, "EngineBoss") then Tags:AddTag(E.boss, "EngineBoss") end
	end
	if side == "Client" then -- this script can start before the game's own have arrived, and a line then finds none of them (1393)
		local from = game:GetService("StarterPlayer").StarterPlayerScripts:WaitForChild("AsurasPath", 20)
		local own, till = Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("AsurasPath", 20), os.clock() + 20
		while from and own and #own:GetDescendants() < #from:GetDescendants() and os.clock() < till do task.wait(0.1) end
	end
	local function broken(line, why) line.State, line.Said = "BROKEN", why end
	for _, line in lines do
		line.N, line.Cost, line.Said = 0, 0, ""
		local ok, run, till = nil, nil, os.clock() + 5
		task.spawn(function() ok, run = pcall(line.Make, E) end)
		while ok == nil and os.clock() < till do task.wait(0.1) end -- one that waits for something that never comes stops itself, not everybody
		if ok == nil then broken(line, "its first part still waits after 5 s")
		elseif ok and type(run) == "function" then line.Run = run else broken(line, "its first part: " .. tostring(run)) end
	end
	local function ask(line)
		local began, thread = os.clock(), coroutine.create(line.Run)
		local ok, good, said = coroutine.resume(thread, E)
		line.Cost = math.max(line.Cost, os.clock() - began)
		if not ok then return broken(line, tostring(good)) end
		if coroutine.status(thread) == "suspended" then return broken(line, "it waits; a line has to answer at once") end
		if said ~= nil and line.State ~= "red" and (line.State ~= "green" or line.Always or line.Tell) then line.Said = tostring(said) end
		if good == nil then return end
		line.N += 1
		if line.Tell then line.State = "told"
		elseif line.Always then
			if not good and line.State ~= "red" then line.State, line.Said = "red", tostring(said) .. string.format(" (%s, after %.1f s)", E.Phase, os.clock() - E.Since)
			elseif good and not line.State then line.State = "green" end
		elseif good then line.State, line.Said = "green", tostring(said)
		elseif line.State ~= "green" then line.State, line.Said = "open", tostring(said) end -- red at the end, unless it comes true before that
	end
	local function clean(s) return (string.gsub(tostring(s), "[%s%c|]+", " ")) end
	local function write()
		local rows = {}
		for _, line in lines do table.insert(rows, table.concat({ "line", clean(line.Id), line.State or "never asked", tostring(line.N), string.format("%.2f", line.Cost * 1000), string.sub(clean(line.Said), 1, 300) }, "|")) end
		for _, key in order do table.insert(rows, table.concat({ "fault", tostring(faults[key].N), faults[key].Phase, clean(key) }, "|")) end
		out.Value = table.concat(rows, "\n")
	end
	workspace:GetAttributeChangedSignal("EnginePhase"):Connect(function() E.Phase, E.Since = workspace:GetAttribute("EnginePhase") or "", os.clock(); write() end)
	if side == "Server" then
		workspace:GetAttributeChangedSignal("EngineGo"):Connect(function()
			if workspace:GetAttribute("EngineGo") == "beads" then workspace:SetAttribute("AnselmHold", 0.64) end -- under two thirds of his life he clicks four beads, not two
			if workspace:GetAttribute("EngineGo") == "fall" and E.foe then workspace:SetAttribute("AnselmHold", nil); E.foe.Fighter.ActiveHP = 1 end -- the next blow is the last
			if workspace:GetAttribute("EngineGo") ~= "half" or not E.foe then return end -- half his life is gone: his second form
			workspace:SetAttribute("AnselmHold", nil)
			workspace:SetAttribute("AnselmTurn", true) -- the pilot stops healing him
			E.foe.Fighter.ActiveHP = E.foe.Fighter.MaxHP * 0.49
			local boss, till = E.boss, os.clock() + 60
			while boss.Parent and boss:GetAttribute("AsuraBossPhase") ~= 2 and os.clock() < till do task.wait() end
			workspace:SetAttribute("AnselmHold", 0.7) -- one deathblow takes 0.6 of his life: the pilot ended his second form after four seconds (1393)
		end)
	end
	-- After his fight: do another boss and an ordinary foe still walk and strike? One module missing in the place, and none of them does.
	E.Acts = {}
	local function acts(name, id, seconds)
		local a, from, told, far, till = { Good = false, Said = "he never came" }, nil, nil, 0, os.clock() + seconds
		local mine = characters.GetEntity(Players:GetPlayers()[1].UserId)
		local stood = mine.Root.Position
		mine.Humanoid:MoveTo(stood) -- ends the pilot's last walk
		local function place(p) return string.format("%.0f, %.0f, %.0f", p.X, p.Y, p.Z) end
		E.Acts[name] = a
		repeat
			task.wait(0.1)
			local e = id and characters.GetEntity(id)
			if e then
				from = from or e.Root.Position
				far, told = math.max(far, ((e.Root.Position - from) * Vector3.new(1, 0, 1)).Magnitude), told or e.Model:GetAttribute("AsuraTelegraph")
				a.Good, a.Said = far >= 3 and told ~= nil, string.format("walked %.1f studs, blow told: %s, now %s at %s (from %s); player at %s (from %s), moved %.1f, %.1f apart", far, tostring(told),
					tostring(e.Model:GetAttribute("AsuraAIMode")), place(e.Root.Position), place(from), place(mine.Root.Position), place(stood), (mine.Root.Position - stood).Magnitude, (e.Root.Position - mine.Root.Position).Magnitude)
			end
		until a.Good or os.clock() > till
	end
	local function others()
		local AI = require(game:GetService("ServerScriptService"):FindFirstChild("AIService", true))
		local player = Players:GetPlayers()[1]
		local me = player.UserId
		-- Anselm waits in his lake again once his fight is broken off, and the pilot walked the player off to him: the bandit ran after them and never came to strike (1402)
		workspace:SetAttribute("AnselmPilot", "Stand")
		AI.DespawnBoss("GrandmasterShen")
		local till = os.clock() + 10
		while player:GetAttribute("AsuraEncounter") ~= nil and os.clock() < till do task.wait(0.1) end
		-- These two are met without a gate, so WorldService takes the player for a stray and sets him outside: those moves are refused (Bosses, 24 Dec)
		local teleport, outs = characters.Teleport, {}
		for _, gate in require(Shared.WorldDefinitions).FogGates do table.insert(outs, gate.Outside) end
		for _, court in require(Shared.Overworld).Courts do table.insert(outs, court.Gate and court.Gate.Outside) end
		characters.Teleport = function(who, at)
			for _, o in outs do if who == me and (at.Position - Vector3.new(o.X, o.Y, o.Z)).Magnitude < 5 then return end end
			return teleport(who, at)
		end
		local boss = AI.SpawnBoss("SovereignWu", { me })
		local e = boss and characters.GetEntity(boss)
		if e then teleport(me, CFrame.lookAt((e.Root.CFrame * CFrame.new(0, 1, -16)).Position, e.Root.Position)) end
		acts("boss", boss, 45)
		AI.DespawnBoss("SovereignWu")
		local stand = characters.GetEntity(me).Root.CFrame
		local foe = AI.SpawnTrial("SaltRoadBandit", stand * CFrame.new(0, 0, -12) * CFrame.Angles(0, math.pi, 0), "Bandit") -- face to face: he sees 115 degrees, and nobody hears a player who stands still
		acts("foe", foe, 25)
		if foe then characters.DespawnEnemy(foe) end
		characters.Teleport = teleport
	end
	if side == "Server" then
		workspace:GetAttributeChangedSignal("EngineGo"):Connect(function()
			if workspace:GetAttribute("EngineGo") ~= "others" then return end
			local ok, why = pcall(others)
			if not ok then E.Acts.broke = tostring(why) end
		end)
	end
	workspace:SetAttribute("Engine" .. side, true)
	while true do
		look()
		if E.Phase ~= "" then
			for _, line in lines do if line.Run and line.State ~= "BROKEN" and line.When[E.Phase] then ask(line) end end
			write()
		end
		task.wait(0.1)
	end
end
