--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/FateThread
-- The string of fate (creator, 14 Dec interview: "a very light sort of string that may guide players"): a faint
-- thread from the player along the road graph toward the next unbeaten sovereign in the guided order. Pure data:
-- the goal comes from defeated-boss flags, the path from Overworld.Nodes/Edges and its roads, heights from
-- Overworld.heightAt (data, so unstreamed ground is fine). FateThreadController draws it.
local Overworld = if script then require(script.Parent.Overworld) else require("./Overworld")
local Ending = if script then require(script.Parent.EndingRules) else require("./EndingRules")

local Fate = {}

-- The thread's one colour, silver-white (never red: that is another game's look). Change it here only.
Fate.Color = Color3.fromRGB(226, 231, 240)
Fate.Width = 0.09 -- studs; FateThreadController and the opening's rising thread both draw with these
Fate.Light = table.freeze({ Emission = 0.6, Influence = 0.2, Brightness = 1.2 })
-- Guided order (level bands: Abbot, Twins, Hester, Skarn). Cairn and Drust keep lore's place and join once live
-- with a court of their own; until then they are skipped.
Fate.Order = table.freeze({ "GrandmasterShen", "TwinSentinels", "SlumberingTitan", "VenerableBaize", "SovereignWu", "AzureWyrm" })
Fate.Ahead = 300 -- studs of thread drawn ahead of the player
Fate.Step = 10 -- studs between thread points
Fate.Lift = 3 -- studs above the ground: hip high, so it hangs in the air instead of lying on the road
Fate.NearGoal = 160 -- the thread fades out over the last this many studs
Fate.Merge = 8 -- studs past the nearest road point where the thread joins the road
-- Where the thread leaves the player, from the HumanoidRootPart: the chest on the left, off the sword hand. From the
-- head it read as a hat ornament, and in line with the blade as a sword trail (trail-renderers) (agy, 20 Dec).
Fate.Start = Vector3.new(-0.8, 1, -0.6)
Fate.MaxBend = 12 -- degrees: sharpest the thread may turn up or down between spans over stairs
function Fate.start(root: CFrame): Vector3 return root * Fate.Start end

local function vec(p: any): Vector3 return Vector3.new(p.X, p.Y, p.Z) end

-- The next unbeaten live sovereign in the guided order and where the thread leads for it, or nil when all are down.
-- `lakeActive`: Shen's lake trial has begun, so the thread leads to the stair toe, not the temple relic.
function Fate.goal(defeated: { [string]: boolean }, lakeActive: boolean?, live: { string }?): (string?, Vector3?)
	local alive = {}
	for _, id in live or Ending.Live do alive[id] = true end
	for _, id in Fate.Order do
		if defeated[id] or not alive[id] then continue end
		if id == "GrandmasterShen" then
			local lake = Overworld.shenLake()
			return id, vec(if lakeActive then lake.StairToe else lake.Relic)
		end
		local court = Overworld.Courts[id]
		if court and court.Gate and (not court.Requires or defeated[court.Requires]) then
			return id, vec(court.Gate.Outside)
		end
	end
	return nil, nil
end

-- Each walkable edge once each way, as a polyline: the built road where there is one, else the straight line
-- between the nodes (caves, lifts, stairs). Locked edges and the Colosseum barrier are left out.
type Link = { To: string, Length: number, Points: { Vector3 } }
local graph: { [string]: { Link } }? = nil
local function build(): { [string]: { Link } }
	local roads = {}
	for _, r in Overworld.terrainData().Roads do roads[r.A .. ">" .. r.B] = r.Points end
	local g: { [string]: { Link } } = {}
	for _, e in Overworld.Edges do
		if e.Lock or e.A == Overworld.BarrierNode or e.B == Overworld.BarrierNode then continue end
		local a, b = vec(Overworld.Nodes[e.A].Position), vec(Overworld.Nodes[e.B].Position)
		local pts: { Vector3 } = { a, b }
		local road = roads[e.A .. ">" .. e.B]
		if road then
			pts = {}
			for _, p in road do table.insert(pts, Vector3.new(p[1], Overworld.heightAt(p[1], p[2]), p[2])) end
		end
		local back = table.clone(pts)
		for i = 1, #back // 2 do back[i], back[#back + 1 - i] = back[#back + 1 - i], back[i] end
		g[e.A] = g[e.A] or {}; g[e.B] = g[e.B] or {}
		table.insert(g[e.A], { To = e.B, Length = e.Length, Points = pts })
		table.insert(g[e.B], { To = e.A, Length = e.Length, Points = back })
	end
	return g
end

local function nearestNode(p: Vector3, g: { [string]: { Link } }): string?
	local best, id = math.huge, nil
	for nodeId in g do
		local q = Overworld.Nodes[nodeId].Position
		local d = (q.X - p.X) ^ 2 + (q.Z - p.Z) ^ 2
		if d < best then best, id = d, nodeId end
	end
	return id
end

-- The walked polyline from `from` to `goal`: the player, the road from the nearest node to the node nearest the goal,
-- then the goal, joining that line just past where it passes closest to the player (a node behind them is never walked back to).
function Fate.route(from: Vector3, goal: Vector3): { Vector3 }
	-- The lobby (Sanctuary) floats outside the world frame: no road leads from it, so no thread (orchestrator, 15 Dec: it
	-- zigzagged through the air from the shrine toward the nearest overworld node). The thread starts in the world.
	local F = Overworld.Frame
	if from.X < F.MinX or from.X > F.MaxX or from.Z < F.MinZ or from.Z > F.MaxZ then return { from } end
	graph = graph or build()
	local g = graph :: { [string]: { Link } }
	local s, t = nearestNode(from, g), nearestNode(goal, g)
	local line = { from }
	if s and t and s ~= t then
		local dist: { [string]: number }, prev: { [string]: string }, via: { [string]: { Vector3 } }, done = { [s] = 0 }, {}, {}, {}
		while true do -- Dijkstra over about seventy nodes
			local u, du = nil, math.huge
			for id, d in dist do
				if not done[id] and d < du then u, du = id, d end
			end
			if not u or u == t then break end
			done[u] = true
			for _, link in g[u] do
				local d = du + link.Length
				if d < (dist[link.To] or math.huge) then dist[link.To], prev[link.To], via[link.To] = d, u, link.Points end
			end
		end
		local legs, at = {}, t
		while prev[at] do table.insert(legs, 1, via[at]); at = prev[at] end
		for _, leg in legs do
			for _, p in leg do table.insert(line, p) end
		end
	end
	table.insert(line, goal)
	-- Join the road where it passes closest to the player, Fate.Merge studs on from that point, so the thread never doubles
	-- back to a corner behind them (agy, 15 Dec: a sharp V at the player's feet when the nearest vertex lay behind).
	local best, seg, join = math.huge, 0, from
	for i = 2, #line - 1 do
		local a, ab = line[i], line[i + 1] - line[i]
		local len = ab.Magnitude
		local u = if len > 0 then math.clamp((from - a):Dot(ab) / (len * len), 0, 1) else 1
		local d = (a + ab * u - from).Magnitude
		if d < best then best, seg, join = d, i, a + ab * (if len > 0 then math.min(1, u + Fate.Merge / len) else 1) end
	end
	if seg > 0 then
		local out = { from }
		if (join - line[seg + 1]).Magnitude > 0.5 then table.insert(out, join) end
		for i = seg + 1, #line do table.insert(out, line[i]) end
		line = out
	end
	return line
end

-- Points every Fate.Step studs along `line` for the first `ahead` studs, each Fate.Lift above the ground (never
-- below a lift leg's own height; a cave leg well under the ground keeps its height), plus the walked distance left from the player to the goal.
function Fate.sample(line: { Vector3 }, ahead: number?): ({ Vector3 }, number)
	local limit = ahead or Fate.Ahead
	local out, run, left = {}, 0, 0
	for i = 2, #line do left += (line[i] - line[i - 1]).Magnitude end
	local function ground(p: Vector3): Vector3
		local h = Overworld.heightAt(p.X, p.Z)
		return Vector3.new(p.X, (if p.Y < h - 30 then p.Y else math.max(p.Y, h)) + Fate.Lift, p.Z) -- a cave leg stays below
	end
	table.insert(out, line[1])
	for i = 2, #line do
		local a, b = line[i - 1], line[i]
		local len = (b - a).Magnitude
		local k = Fate.Step - (run % Fate.Step)
		while len > 0 and k <= len and run + k <= limit do
			table.insert(out, a:Lerp(b, k / len))
			k += Fate.Step
		end
		run += len
		if run >= limit then break end
	end
	-- Round the road graph's corners (agy read the raw polyline as a debug nav line): two 1-2-1 passes, ends held.
	for _ = 1, 2 do
		local prev = out[1]
		for i = 2, #out - 1 do
			local here = out[i]
			out[i] = prev * 0.25 + here * 0.5 + out[i + 1] * 0.25
			prev = here
		end
	end
	for i, p in out do out[i] = ground(p) end
	local ys = {}
	for i, p in out do ys[i] = p.Y end
	ys = Fate.smoothHeights(ys)
	for i, p in out do out[i] = Vector3.new(p.X, ys[i], p.Z) end
	return out, left
end

-- Grounded heights step on stairs, so the thread zigzagged there (agy, 20 Dec). Raise each point to the highest
-- neighbour within two points, then two 1-2-1 passes: the curve stays smooth and never dips below its own ground.
-- A neighbour 20 or more studs higher is a cave mouth, not a stair, and is left out so cave legs stay in the cave.
function Fate.smoothHeights(ys: { number }): { number }
	local n, out = #ys, table.clone(ys)
	for i = 1, n do
		for j = math.max(1, i - 2), math.min(n, i + 2) do
			if ys[j] - ys[i] < 20 then out[i] = math.max(out[i], ys[j]) end
		end
	end
	for _ = 1, 2 do
		local prev = out[1]
		for i = 2, n - 1 do
			local here = out[i]
			out[i] = prev * 0.25 + here * 0.5 + out[i + 1] * 0.25
			prev = here
		end
	end
	return out
end

-- 0..1 how strongly the thread shows: a quarter in a fight, fading out over the last NearGoal studs.
function Fate.strength(left: number, inFight: boolean): number
	local near = math.clamp((left - 30) / Fate.NearGoal, 0, 1)
	return if inFight then near * 0.25 else near
end

return Fate
