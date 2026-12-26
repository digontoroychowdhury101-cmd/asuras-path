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
			if workspace:GetAttribute("EngineGo") ~= "half" or not E.foe then return end -- half his life is gone: his second form
			workspace:SetAttribute("AnselmHold", nil)
			workspace:SetAttribute("AnselmTurn", true) -- the pilot stops healing him
			E.foe.Fighter.ActiveHP = E.foe.Fighter.MaxHP * 0.49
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
