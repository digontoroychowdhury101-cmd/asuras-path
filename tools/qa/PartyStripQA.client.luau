--!nonstrict
-- Unmapped Studio-only client half of tools/qa/PartyStripQA.server.luau. Observational: on each "Report" cue it
-- reads the party strip in its own HUD (AsuraHUD > PartyLayer > PartyStrip, src/client/Controllers/PartyStrip.luau)
-- and sends what it shows. It changes nothing in the game.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local event = RS:WaitForChild("PartyQA", 120)
if not event or not game:GetService("RunService"):IsStudio() then return end

local function rect(g)
	if not g then return nil end
	return { x = math.round(g.AbsolutePosition.X), y = math.round(g.AbsolutePosition.Y), w = math.round(g.AbsoluteSize.X), h = math.round(g.AbsoluteSize.Y) }
end

event.OnClientEvent:Connect(function(op, round)
	if op ~= "Report" then return end
	task.wait(0.4) -- the strip redraws every 0.1 s
	local hud = player.PlayerGui:FindFirstChild("AsuraHUD")
	local layer = hud and hud:FindFirstChild("PartyLayer")
	local root = layer and layer:FindFirstChild("PartyStrip")
	local rows = {}
	for i = 1, 2 do
		local r = root and root:FindFirstChild("Member" .. i)
		if r then
			local fill = r:FindFirstChild("Health") and r.Health:FindFirstChild("Fill")
			rows[i] = { visible = r.Visible, name = r.MemberName.Text, status = r.Status.Text, fill = fill and math.round(fill.Size.X.Scale * 1000) / 1000 }
		end
	end
	event:FireServer("Report", { round = round, found = root ~= nil, rootVisible = root and root.Visible, layerVisible = layer and layer.Visible,
		rows = rows, strip = rect(root), vitals = rect(hud and hud:FindFirstChild("Vitals")) })
end)

local deadline = os.clock() + 180
repeat task.wait(0.2) until player:GetAttribute("AsuraClientReady") or os.clock() > deadline
event:FireServer("Ready")
