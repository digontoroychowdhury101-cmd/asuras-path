-- Server: walk the player to _G.WK_To = { x, z } along a PathfindingService path (recomputed when stuck), straight MoveTo if no path.
local PFS = game:GetService("PathfindingService")
local plr = game.Players:GetPlayers()[1]
local hum, hrp = plr.Character.Humanoid, plr.Character.HumanoidRootPart
local to = _G.WK_To
local t0, paths = os.clock(), 0
local function dist() return (Vector2.new(hrp.Position.X, hrp.Position.Z) - Vector2.new(to[1], to[2])).Magnitude end
local goalY = (workspace:Raycast(Vector3.new(to[1], 3000, to[2]), Vector3.new(0, -6000, 0)) or { Position = Vector3.new(0, hrp.Position.Y, 0) }).Position.Y
while dist() > 10 and os.clock() - t0 < 90 do
	local path = PFS:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 8 })
	local ok = pcall(function() path:ComputeAsync(hrp.Position, Vector3.new(to[1], goalY, to[2])) end)
	paths += 1
	if ok and path.Status == Enum.PathStatus.Success then
		-- waypoint 1 is the start itself; snc2 treated reaching it as "no progress" and recomputed 896 paths without moving
		local wps = path:GetWaypoints()
		for i = 2, #wps do
			local wp = wps[i]
			if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
			hum:MoveTo(wp.Position)
			if not hum.MoveToFinished:Wait() or os.clock() - t0 >= 90 then break end
		end
	else
		hum:MoveTo(Vector3.new(to[1], hrp.Position.Y, to[2]))
		task.wait(2)
		hum.Jump = true
	end
end
return string.format("WALK %s after %.0f s, %.0f studs left, %d paths, at %.0f,%.0f utc%%100000 %d", if dist() <= 10 then "ARRIVED" else "STUCK", os.clock() - t0, dist(), paths, hrp.Position.X, hrp.Position.Z, DateTime.now().UnixTimestampMillis % 100000)
