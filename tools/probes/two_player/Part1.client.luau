--!nonstrict
-- Unmapped Studio-only client half of tools/probes/two_player/Part1.server.luau. On the server's "Ask" it does one thing
-- and replies with what this client sees: party attributes, Walk on, foe caps and tag, lift prompts, dialogue notices.
-- A scripted prompt hold stands in for a real key press only where the prompt service honours it; the server records
-- an owed check when it does not.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local player = Players.LocalPlayer
local event = RS:WaitForChild("TwoPlayerQA", 120)
if not event or not game:GetService("RunService"):IsStudio() then return end

local heard = { witnessed = 0, lore = 0, messages = {} }
local handlers = {}

local function rootOf(p)
	local character = p and p.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function hiddenParts(other)
	local character = other and other.Character
	local hidden, total = 0, 0
	if character then
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") then
				total += 1
				if d.LocalTransparencyModifier >= 0.99 then hidden += 1 end
			end
		end
	end
	return hidden, total
end

function handlers.Hold(args)
	local character, root = player.Character, rootOf(player)
	if character and root then
		character:PivotTo(args.cf)
		root.Anchored = true
	end
	return { held = root ~= nil }
end

function handlers.Release()
	local root = rootOf(player)
	if root then root.Anchored = false end
	return { released = root ~= nil }
end

function handlers.Party(args)
	local other = Players:GetPlayerByUserId(args.other)
	return {
		id = player:GetAttribute("PartyId"), members = player:GetAttribute("PartyMembers"), leader = player:GetAttribute("PartyLeader"),
		otherId = other and other:GetAttribute("PartyId"), otherMembers = other and other:GetAttribute("PartyMembers"),
		otherLeader = other and other:GetAttribute("PartyLeader"),
	}
end

function handlers.FirePartyRemote(args)
	local remote = RS.AsurasPath.Net:WaitForChild("PartyRemote", 10)
	remote:FireServer(args.payload)
	return { sent = true }
end

function handlers.Transparency(args)
	local hidden, total = hiddenParts(Players:GetPlayerByUserId(args.other))
	return { hidden = hidden, total = total }
end

-- Holds the Walk on prompt over the other player (HoldDuration, then release) and reports before and after.
function handlers.WalkOn(args)
	local other = Players:GetPlayerByUserId(args.other)
	local prompt
	local deadline = os.clock() + 10
	repeat
		local character = other and other.Character
		prompt = character and character:FindFirstChild("PartySafetyPrompt", true)
		if prompt then break end
		task.wait(0.2)
	until os.clock() > deadline
	if not prompt then return { found = false } end
	local before = prompt.ActionText
	prompt:InputHoldBegin()
	task.wait(prompt.HoldDuration + 0.4)
	prompt:InputHoldEnd()
	task.wait(0.6)
	local hidden, total = hiddenParts(other)
	return { found = true, before = before, after = prompt.ActionText, hidden = hidden, total = total }
end

-- The Lift prompts this client has, with their enabled state (the Lift LocalScript sets it by party).
function handlers.Lifts()
	local ok, Rules = pcall(function() return require(RS.AsurasPath.Shared.LiftRules) end)
	local list = {}
	if ok then
		for _, prompt in CS:GetTagged(Rules.PromptTag) do
			if prompt:IsA("ProximityPrompt") then
				table.insert(list, { ["for"] = prompt:GetAttribute("AsuraLiftFor"), party = prompt:GetAttribute("AsuraLiftParty"), enabled = prompt.Enabled })
			end
		end
	end
	return { prompts = list, rules = ok }
end

function handlers.MobView(args)
	local model
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d.Name == args.name and d:FindFirstChildOfClass("Humanoid") then model = d break end
	end
	if not model then return { found = false } end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local gui = model:FindFirstChild("PartyScaleTag")
	local label = gui and gui:FindFirstChildOfClass("TextLabel")
	local anyTag = false
	for _, d in workspace:GetDescendants() do
		if d.Name == "PartyScaleTag" and d:IsA("BillboardGui") then anyTag = true break end
	end
	return {
		found = true, maxHealth = humanoid.MaxHealth, health = humanoid.Health, tag = label and label.Text,
		tagRunning = label ~= nil or anyTag or player:GetAttribute("AsuraClientReady") == true,
	}
end

-- Starts counting the notices the dialogue remote sends this client (the witness notice has the title WITNESSED).
local listening = false
function handlers.Listen()
	if listening then return { already = true } end
	listening = true
	local remote = RS.AsurasPath.Net:WaitForChild("DialogueIntent", 10)
	remote.OnClientEvent:Connect(function(packet)
		if type(packet) ~= "table" then return end
		if packet.title == "WITNESSED" then
			heard.witnessed += 1
			table.insert(heard.messages, tostring(packet.message))
		elseif packet.action == "Lore" then
			heard.lore += 1
		end
	end)
	return { listening = true }
end

function handlers.Heard()
	return { witnessed = heard.witnessed, lore = heard.lore, messages = heard.messages }
end

event.OnClientEvent:Connect(function(op, id, what, args)
	if op ~= "Ask" then return end
	task.spawn(function()
		local handler = handlers[what]
		local ok, reply = pcall(function() return handler(args or {}) end)
		event:FireServer("Reply", id, if ok then reply else { error = tostring(reply) })
	end)
end)

local deadline = os.clock() + 180
repeat task.wait(0.2) until player:GetAttribute("AsuraClientReady") or os.clock() > deadline
event:FireServer("Ready")
