--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/Telemetry
-- Every AnalyticsService call in the game goes through here. Each report runs on its own thread inside
-- pcall, so a failure, a throttle or a slow call never reaches the tutorial, combat or a save.
-- Names and fields are fixed ids from code; the Player is passed only because each Log call takes it.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Training = require(Shared.Shared.TutorialRules)
local Progression = require(Shared.Shared.ProgressionRules)
local Opening = require(Shared.Shared.OpeningRules)

local Telemetry = {}
-- Every custom event name the game logs. Keep the list short: each name is its own dashboard series.
Telemetry.Events = table.freeze({
	TrainingSkipped = "TrainingSkipped", -- field 1: the training step on screen when Skip was pressed
	OpeningMilestone = "OpeningMilestone", -- field 1: Fought, Read or Forged
	BossWon = "BossWon", -- field 1: boss id
	BossLost = "BossLost", -- field 1: boss id; field 2: Fell or Left
})

-- A step's funnel number is its place in TutorialRules.Steps, from 1; while the new opening is on its steps come
-- first and training moves up by OpeningRules.TrainingOffset.
local stepNumber: { [string]: number } = {}
for i, step in Training.Steps do stepNumber[step.Id] = i end

-- What each player has already reported on this server. Kept after they leave, so a rejoin or a
-- replayed training reports nothing twice.
local reported: { [number]: { [string]: boolean } } = {}
local milestones: { [number]: string } = {} -- each present player's milestone list as last read
local warned = false

local function once(player: Player, key: string): boolean
	local mine = reported[player.UserId]
	if not mine then
		mine = {}
		reported[player.UserId] = mine
	end
	if mine[key] then return false end
	mine[key] = true
	return true
end

local function send(report: (service: any) -> ())
	task.spawn(function()
		local ok, err = pcall(function() report(game:GetService("AnalyticsService")) end)
		if not ok and not warned then
			warned = true -- one warning per server, however many reports fail
			warn("[Telemetry] analytics report dropped: " .. tostring(err))
		end
	end)
end

local function custom(player: Player, event: string, first: string, second: string?)
	send(function(service: any)
		local keys = Enum.AnalyticsCustomFieldKeys
		local fields = { [keys.CustomField01.Name] = first }
		if second then fields[keys.CustomField02.Name] = second end
		service:LogCustomEvent(player, event, 1, fields)
	end)
end

-- A training step proven for the first time by this player on this server.
function Telemetry.trainingStep(player: Player, stepId: string)
	local n = stepNumber[stepId]
	if n and once(player, "Step " .. stepId) then
		local name = Training.Steps[n].Id
		local step = if Opening.enabled(workspace:GetAttribute(Opening.Attribute)) then n + Opening.TrainingOffset else n
		send(function(service: any) service:LogOnboardingFunnelStepEvent(player, step, name) end)
	end
end

-- A step of the new opening (OpeningRules.Funnel), logged once per player per server.
function Telemetry.openingStep(player: Player, n: number?, name: string)
	if n and once(player, "Opening " .. name) then
		send(function(service: any) service:LogOnboardingFunnelStepEvent(player, n, name) end)
	end
end

-- Skip pressed: the step the player had reached, logged once. Nothing when training is already over.
function Telemetry.trainingSkipped(player: Player, done: { [string]: boolean })
	local step = Training.current(done)
	if step and once(player, "Skip") then custom(player, Telemetry.Events.TrainingSkipped, step.Id) end
end

-- Fought, Read and Forged, each logged once as the profile first shows it. The first read after a
-- player joins is a baseline: flags already held then were logged where they were earned.
function Telemetry.opening(player: Player, profile: any)
	if profile == nil then return end
	local ok, list = pcall(Progression.milestones, profile)
	local before = milestones[player.UserId]
	if not ok or type(list) ~= "string" or list == before then return end
	milestones[player.UserId] = list
	for flag in string.gmatch(list, "[^,]+") do
		if once(player, "Milestone " .. flag) and before ~= nil then
			custom(player, Telemetry.Events.OpeningMilestone, flag)
		end
	end
end

function Telemetry.bossWon(player: Player, bossId: string)
	custom(player, Telemetry.Events.BossWon, bossId)
end

-- how is "Fell" (knocked out inside the arena) or "Left" (the player or their body left the fight).
function Telemetry.bossLost(player: Player, bossId: string, how: string)
	custom(player, Telemetry.Events.BossLost, bossId, how)
end

Players.PlayerRemoving:Connect(function(player: Player)
	milestones[player.UserId] = nil
end)

return table.freeze(Telemetry)
