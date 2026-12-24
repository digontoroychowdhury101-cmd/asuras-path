--!nonstrict
-- Studio-only, for tools/qa/twins_oath_take.py: workspace attribute OathFrame holds the worst and mean frame, in ms, since the take
-- last cleared it. Injected during Play, never saved.
if not game:GetService("RunService"):IsStudio() then return end
local worst, sum, count = 0, 0, 0
game:GetService("RunService").Heartbeat:Connect(function(dt)
	if workspace:GetAttribute("OathFrame") == nil then worst, sum, count = 0, 0, 0 end
	worst, sum, count = math.max(worst, dt), sum + dt, count + 1
	if count % 60 == 1 then workspace:SetAttribute("OathFrame", string.format("worst %.0f, mean %.1f over %d", worst * 1000, sum / count * 1000, count)) end
end)
