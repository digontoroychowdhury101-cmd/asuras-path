--!nonstrict
-- Studio-only switch for tools/qa/twins_oath_take.py. The take puts this checkout's TwinOath, TwinsPresentation and
-- EncounterHandoffController and EnemyDissolve beside the live ones; workspace attribute OathNew true lends their functions to the live tables, false
-- gives the old ones back. Injected during Play, never saved. OathFrame: the worst and mean frame of the last take, in ms.
if not game:GetService("RunService"):IsStudio() then return end
local folder = game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("Controllers", true)
local Effects = require(folder.BossEffects)
local before, after = {}, {}
for _, name in { "TwinsPresentation", "EncounterHandoffController", "EnemyDissolve" } do
	local live = require(folder[name])
	before[live], after[live] = table.clone(live), table.clone(require(folder[name .. "New"]))
end
local handoff = after[require(folder.EncounterHandoffController)]
local onCue, ball = handoff.OnCue, Effects.cue
handoff.OnCue = function(self, cue)
	if cue.Kind == "BossEnrage" and cue.Data and cue.Data.shot then cue.Data.shot = 2.3 end -- the server's BossHandoff.Shots.Enrage once landed
	return onCue(self, cue)
end
local worst, sum, count = 0, 0, 0
local function set()
	local new = workspace:GetAttribute("OathNew") == true
	for live, old in before do
		for key, value in if new then after[live] else old do if key ~= "__index" then live[key] = value end end
	end
	Effects.cue = if new then function(cue, ...) if cue.Kind ~= "BossEnrage" then return ball(cue, ...) end return nil end else ball
	worst, sum, count = 0, 0, 0
	workspace:SetAttribute("OathLook", if new then "new" else "old")
end
workspace:GetAttributeChangedSignal("OathNew"):Connect(set)
set()
game:GetService("RunService").Heartbeat:Connect(function(dt)
	worst, sum, count = math.max(worst, dt), sum + dt, count + 1
	if count % 60 == 0 then workspace:SetAttribute("OathFrame", string.format("worst %.0f, mean %.1f over %d", worst * 1000, sum / count * 1000, count)) end
end)
