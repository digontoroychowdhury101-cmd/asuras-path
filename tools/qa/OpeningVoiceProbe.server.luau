--!nonstrict
-- Studio-only server half of the opening-voice check (8 Dec 2026; client half OpeningVoiceProbe.client.luau). Injected for
-- one Play session and never saved; tools/qa/opening_voice_check.py drives it. Studio runs on mock persistence
-- (Config.Backend.StudioLiveData = false), so nothing here reaches saved data.
-- Hands each player its plan (OVQA_Plan): the RemoteEvent's Plan for a single player, or its Plans list ("|") by join order
-- in a StudioTestService run. Kills a character when its own client asks (the respawn case). Records any prologue clip
-- that appears on the server: there should be none, as each client makes its own. Prints every report, and in a
-- StudioTestService run ends the test with all of them once every player has reported, or after six minutes.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local event = RS:WaitForChild("OpeningVoiceQA", 30)
if not event then return end

local okArgs, args = pcall(function() return game:GetService("StudioTestService"):GetTestArgs() end)
local inTest = okArgs and type(args) == "table" and args.OpeningVoice == true
local plans = string.split(event:GetAttribute("Plans") or event:GetAttribute("Plan") or "full", "|")
local expected = if inTest then #plans else 1

local serverClips = {}
game.DescendantAdded:Connect(function(d)
	if d:IsA("Sound") and string.find(d.Name, "Voice_Opening", 1, true) then table.insert(serverClips, d:GetFullName()) end
end)

local nonce = event:GetAttribute("Nonce") or "-"
local joined, count, reports, done = 0, 0, {}, {}
local function assign(p: Player)
	joined += 1
	p:SetAttribute("OVQA_Plan", plans[math.min(joined, #plans)])
	print("[OpeningVoiceQA] server plan " .. p.Name .. " " .. plans[math.min(joined, #plans)])
end
for _, p in Players:GetPlayers() do assign(p) end
Players.PlayerAdded:Connect(assign)

event.OnServerEvent:Connect(function(p, op, index, total, json)
	if op == "Kill" then
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if h then h.Health = 0 end
		print("[OpeningVoiceQA] server killed " .. p.Name)
	elseif op == "Report" and type(index) == "number" and type(total) == "number" and type(json) == "string" and not done[p.Name] then
		local mine = reports[p.Name] or {}
		reports[p.Name] = mine
		mine[index] = json
		print(string.format("[OpeningVoiceQA] report %s %s %d/%d %s", p.Name, nonce, index, total, json))
		if #mine == total then done[p.Name] = true; count += 1 end
	end
end)

local started = os.clock()
while count < expected and os.clock() - started < 360 do task.wait(0.5) end
print(string.format("[OpeningVoiceQA] summary players=%d reports=%d serverClips=%d", joined, count, #serverClips))
if inTest then
	game:GetService("StudioTestService"):EndTest(Http:JSONEncode({
		reports = reports, serverClips = serverClips, players = joined, complete = count >= expected,
	}))
end
