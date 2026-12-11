-- Usage: after tools/qa/OpeningFlow.luau says DONE, run this once (execute_luau Client or Server) before a filmed or frame-rate check.
--   Waits until ReplicatedStorage.AsurasPath.Perf TerrainDone == TerrainTotal; prints and returns "WORLD_BUILT <s> s waited, t <s>".
--   "WORLD_TIMEOUT" (60 s per call, _G.QA_WorldTimeout to change): run it again. "WORLD_FAILED": do not film.
local function built(done: number?, total: number?): boolean
	return total ~= nil and total > 0 and done == total
end
assert(built(4356, 4356) and not built(4355, 4356) and not built(0, 0) and not built(nil, nil), "WorldBuilt self-check")

local perf = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Perf", 30)
local limit = _G.QA_WorldTimeout or 60 -- one execute_luau call; longer waits risk the remote timeout
local started = os.clock()
local out
while true do
	local done, total = perf and perf:GetAttribute("TerrainDone"), perf and perf:GetAttribute("TerrainTotal")
	if perf and perf:GetAttribute("TerrainFailed") == 1 then
		out = string.format("WORLD_FAILED terrain %s/%s", tostring(done), tostring(total))
		break
	elseif built(done, total) then
		-- t is seconds since Play start, so this also logs the build time (PerfBudget publishes every 5 s).
		out = string.format("WORLD_BUILT %.0f s waited, t %.0f", os.clock() - started, workspace.DistributedGameTime)
		break
	elseif os.clock() - started > limit then
		out = string.format("WORLD_TIMEOUT after %.0f s, terrain %s/%s", limit, tostring(done), tostring(total))
		break
	end
	task.wait(1)
end
print("[WorldBuilt] " .. out)
return out
