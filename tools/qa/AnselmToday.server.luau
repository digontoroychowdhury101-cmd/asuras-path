--!nonstrict
-- Studio-only recorder for tools/qa/anselm_today_take.py: where Anselm and the player are, twenty times a second, with every blow he warns of.
-- Injected as a Script during Play, never saved. It changes no rule of his; it plays the player's side and keeps both alive.
-- Workspace attribute TodayGo, "way:seconds:form": Stands (never moves or strikes, parries every blow) or Fights (walks up, answers as the word asks, strikes
-- between his blows), in form 1 or 2. TodaySaid: "way:seconds:form over". The rows lie in ServerStorage.AnselmToday, 100 to a StringValue.
if not game:GetService("RunService"):IsStudio() then return end
local Players, Store = game:GetService("Players"), game:GetService("ServerStorage")
local Characters = require(game:GetService("ServerScriptService"):FindFirstChild("CharacterService", true))
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Rules, lake = require(Shared.BossEncounterRules), require(Shared.Overworld).shenLake()
local c, gate = lake.Arena.Center, lake.Gate.Inside
local REACTION, APART, EVERY = 0.2, 20, 0.05

local folder = Instance.new("Folder")
folder.Name, folder.Parent = "AnselmToday", Store
local rows, n = {}, 0
local function flush()
	if #rows == 0 then return end
	n += 1
	local v = Instance.new("StringValue")
	v.Name, v.Value, v.Parent = tostring(n), table.concat(rows, "\n"), folder
	rows = {}
end
local function row(...)
	table.insert(rows, string.format(...))
	if #rows >= 100 then flush() end
end

local function fighters()
	local player, me, foe = Players:GetPlayers()[1], nil, nil
	for _, e in Characters.Entities() do
		if player and e.Model == player.Character then me = e
		elseif e.Kind == "Enemy" and e.Model:GetAttribute("AsuraLookKey") == "GrandmasterShen" and e.Fighter.State ~= "KO" then foe = e end
	end
	return me, foe
end
local function yaw(root) local l = root.CFrame.LookVector; return math.atan2(-l.X, -l.Z) end

-- From the moment it is here, not only while it writes: struck down on the way in, the player would wake at the altar and he would wait again (ticket 913).
game:GetService("RunService").Heartbeat:Connect(function()
	local me = fighters()
	if me and me.Fighter.State ~= "KO" then me.Fighter.ActiveHP, me.Fighter.PermanentDeficit, me.Fighter.KOProtected = me.Fighter.MaxHP, 0, true end
end)

local began, meId, foeId = nil, nil, nil
Characters.Subscribe(function(event)
	if not began or event.Source ~= meId and event.Source ~= foeId then return end
	row("E|%.3f|%s|%s|%s|%.1f", Characters.Now() - began, event.Kind, if event.Source == meId then "me" else "him", if event.Move then tostring(event.Move.Id) else "", event.Value or 0)
end)

local function play(way, seconds, form)
	local me, foe = fighters()
	if not me or not foe then return "nobody to fight" end
	-- Only a foe who truly fights is measured: free, with a mind, and seen to move or to warn within twenty seconds.
	local at, told, till = foe.Root.Position, foe.Model:GetAttribute("AsuraTelegraph"), os.clock() + 20
	while foe.Root.Anchored or foe.Model:GetAttribute("AsuraBossAwaiting") or foe.Model:GetAttribute("AsuraAIMode") == nil
		or (foe.Root.Position - at).Magnitude < 1 and foe.Model:GetAttribute("AsuraTelegraph") == told do
		if os.clock() > till then return string.format("he does not fight: anchored %s, mind %s", tostring(foe.Root.Anchored), tostring(foe.Model:GetAttribute("AsuraAIMode"))) end
		task.wait(0.1)
	end
	Characters.RestoreFighter(me.Id)
	Characters.RestoreFighter(foe.Id)
	me.Fighter.KOProtected = true
	if form == 2 and foe.Model:GetAttribute("AsuraBossPhase") ~= 2 then
		foe.Fighter.ActiveHP = foe.Fighter.MaxHP * 0.4
		local till = os.clock() + 20
		repeat task.wait(0.2) until foe.Model:GetAttribute("AsuraBossPhase") == 2 and foe.Fighter.State == "Idle" or os.clock() > till
		task.wait(3) -- the change of form itself is not measured
	end
	local out = Vector3.new(gate.X - c.X, 0, gate.Z - c.Z).Unit
	local mine, his = Vector3.new(c.X, me.Root.Position.Y, c.Z), Vector3.new(c.X, foe.Root.Position.Y, c.Z) - out * APART
	Characters.Teleport(me.Id, CFrame.lookAt(mine, Vector3.new(his.X, mine.Y, his.Z)))
	Characters.Teleport(foe.Id, CFrame.lookAt(his, Vector3.new(mine.X, his.Y, mine.Z)))
	began, meId, foeId = Characters.Now(), me.Id, foe.Id
	row("SEED|%s form %d", way, form)
	local ok, owner = pcall(foe.Root.GetNetworkOwner, foe.Root)
	row("I|ping %.4f|his owner %s|weapon %s|only plain blows %d|my health %.0f stance %.0f stamina %.0f|his health %.0f stance %.0f", me.Player:GetNetworkPing(), if not ok then "anchored" elseif owner then "a client" else "server", tostring(me.Fighter.Weapon),
		workspace:GetAttribute("ParryOnlyBlade") and 1 or 0, me.Fighter.MaxHP, me.Fighter.PostureCapacity, me.Fighter.MaxStamina, foe.Fighter.MaxHP, foe.Fighter.PostureCapacity)
	local seen, plan, nextStrike, nextRow = foe.Model:GetAttribute("AsuraTelegraph"), nil, 0, 0
	while Characters.Now() - began < seconds do
		task.wait()
		local now, f, s = Characters.Now(), me.Fighter, foe.Fighter
		if f.State == "KO" or s.State == "KO" or not foe.Model.Parent then return "somebody fell" end
		f.ActiveHP, f.PermanentDeficit, f.KOProtected = f.MaxHP, 0, true
		s.ActiveHP, s.PermanentDeficit = s.MaxHP * (if form == 2 then 0.4 else 1), 0
		local m, h = me.Root.Position, foe.Root.Position
		local flat = Vector3.new(h.X - m.X, 0, h.Z - m.Z)
		local gap, to = flat.Magnitude, if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		local tell = foe.Model:GetAttribute("AsuraTelegraph")
		if tell and tell ~= seen then
			local class, move, impact = string.match(tell, "^(%a+)|([^|]*)|([%d%.]+)$")
			local kind = foe.Model:GetAttribute("AsuraBossAttack")
			if impact then
				row("B|%.3f|%.3f|%s|%s|%s", now - began, tonumber(impact) - began, move, class, tostring(kind))
				local dodge = way == "Fights" and kind ~= nil and select(2, Rules.classify(kind)) ~= "Deflect"
				plan = { Dodge = dodge, At = math.max(now + REACTION, tonumber(impact) - 0.05), Over = tonumber(impact) + 0.2 }
			end
		end
		seen = tell
		if way == "Fights" and gap > 7 then me.Humanoid:MoveTo(h - to * 5.5) end
		if plan then
			if not plan.Done and now >= plan.At then
				plan.Done = true
				if plan.Dodge then Characters.PushIntent(me.Id, "Dash", nil, -to.Z, to.X) else Characters.PushIntent(me.Id, "Deflect", nil, to.X, to.Z) end
			end
			if now > plan.Over then plan = nil end
		elseif way == "Fights" and gap < 7.5 and now >= nextStrike and s.State ~= "StanceBroken" then -- no finishing blow: it would change his form
			nextStrike = now + 0.15
			Characters.PushIntent(me.Id, "Light", nil, to.X, to.Z)
		end
		if now >= nextRow then
			nextRow = now + EVERY
			local v, goal, dir = foe.Root.AssemblyLinearVelocity, foe.LastMoveTo, foe.Humanoid.MoveDirection
			row("P|%.3f|%.2f|%.2f|%.2f|%.2f|%s|%.3f|%.2f|%s|%.3f|%s|%.2f|%.1f|%.2f|%.1f|%.1f|%.1f|%.1f|%s|%s|%s|%.2f", now - began, h.X - c.X, h.Z - c.Z, m.X - c.X, m.Z - c.Z, s.State, yaw(foe.Root),
				s.Posture / math.max(s.PostureCapacity, 1), tostring(goal.X < math.huge), yaw(me.Root), f.State, v.Magnitude, foe.WalkSpeed, foe.Pace,
				if goal.X < math.huge then goal.X - c.X else 0, if goal.X < math.huge then goal.Z - c.Z else 0, dir.X * 10, dir.Z * 10,
				tostring(foe.Model:GetAttribute("AsuraAIMode")), tostring(foe.Model:GetAttribute("AsuraBossAttack")), tostring(foe.Model:GetAttribute("AsuraBossGait")), h.Y - m.Y)
		end
	end
	row("END|%.1f|%s", seconds, way)
	return "over"
end

workspace:GetAttributeChangedSignal("TodayGo"):Connect(function()
	local go = workspace:GetAttribute("TodayGo")
	if type(go) ~= "string" then return end
	local way, seconds, form = string.match(go, "^(%a+):(%d+):(%d)$")
	if not way then return end
	local ok, said = pcall(play, way, tonumber(seconds), tonumber(form))
	began = nil
	flush()
	workspace:SetAttribute("TodayRows", n)
	workspace:SetAttribute("TodaySaid", go .. " " .. tostring(said) .. (if ok then "" else " (a fault)"))
end)
workspace:SetAttribute("TodaySaid", "ready")
