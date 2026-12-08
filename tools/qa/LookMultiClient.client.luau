--!nonstrict
-- Unmapped Studio-only client half of tools/qa/LookMultiClient.server.luau (Studio queue item 10, two real clients).
-- As A it sends the server's LookIntent packets through the real remote and relays the replies; as B it reports the
-- look attributes and AsuraAttire part count it sees on A's character. Nothing here changes the game on its own.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
if not game:GetService("RunService"):IsStudio() then return end
local event = RS:WaitForChild("LookQA", 120)
local root = RS:WaitForChild("AsurasPath", 120)
local net = root and root:WaitForChild("Net", 60)
local remote = net and net:WaitForChild("LookIntent", 60)
if not event or not remote then return end

local ATTRS = { Skin = "AsuraSkin", Hair = "AsuraHair", Wrap = "AsuraWrap", Accessory = "AsuraAccessory" }
remote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and payload.action == "LookResult" then
		event:FireServer("Reply", { kind = payload.kind, ok = payload.ok, err = payload.err, look = payload.look })
	end
end)

local watching = 0
event.OnClientEvent:Connect(function(op, data)
	if op == "Do" and type(data) == "table" then
		remote:FireServer(data)
	elseif op == "Watch" and type(data) == "number" then
		watching += 1
		local mine = watching
		task.spawn(function()
			local last = ""
			while mine == watching do
				local target = Players:GetPlayerByUserId(data)
				local model = target and target.Character
				local look, attire = {}, -1
				if model then
					for slot, attr in ATTRS do look[slot] = model:GetAttribute(attr) end
					local folder = model:FindFirstChild("AsuraAttire")
					attire = if folder then #folder:GetDescendants() else 0
				end
				local packet = { look = if model then look else nil, attire = attire }
				local text = Http:JSONEncode(packet)
				if text ~= last then
					last = text
					event:FireServer("Seen", packet)
				end
				task.wait(0.1)
			end
		end)
	end
end)
event:FireServer("Ready")
