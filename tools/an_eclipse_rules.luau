--!strict
-- Test helper (not a test): the numbers of Hester's night with one star, as the simulator an_sim.luau asks for them. The game's own module
-- (EclipseRules) has not landed yet; once it has, the simulator asks that one and this file goes.
-- Time is seconds since night began to fall. Places are studs from the middle of the court, flat; `angle` is the way from the middle to her.
local Eclipse = {}

Eclipse.Switch = "AsuraHesterEclipse" -- Workspace attribute, read by the server only
Eclipse.Words = 7.9 -- HIDE IN HER SHADOW, 3 s before the light
Eclipse.Chimes = { 8.4, 8.9, 9.4, 9.9, 10.4 } -- one of her charms each; the light is the sixth beat
Eclipse.Burst = 10.9 -- the one blow
Eclipse.Closed = 13.9 -- until here only a broken stance ends it, and she is open
Eclipse.Over = 15.35 -- day is back
Eclipse.Next = 15.5 -- no spell and no blink before this
Eclipse.Stand = 34 -- how far from the middle she stands
Eclipse.Reach = 92 -- the outer circle: past it nothing burns
Eclipse.Begin = 46 -- she waits until her target stands this far from the middle, or
Eclipse.Waits = 2 -- has cast this many other spells since she was ready

local DRIFT, DRIFT_FROM, DRIFT_TO = math.rad(30), 8.2, 9.6 -- she glides round the middle and her shadow sweeps the chart
local HALF, SPREAD = 5, math.tan(math.rad(8.5)) -- half the lane's width beneath her, and what it gains per stud outward
local KIND_SIDE, KIND_REACH = 1.5, 1.5 -- the server shelters this much further than the picture shows
local HEM = { { 3.3, 0 }, { 4.4, 8 }, { 9.75, 8 }, { 10.4, 2 }, { 10.9, 2 }, { 12.35, 0 } } -- her hem over the floor
local LIGHT = { { 9.75, 24 }, { 10.4, 14 } } -- the light over the middle, from 7.35 on

-- An even start and an even stop between two moments of a track.
local function track(points: { { number } }, t: number): number
	local last = points[1]
	if t <= last[1] then return last[2] end
	for i = 2, #points do
		local point = points[i]
		if t < point[1] then
			local a = (t - last[1]) / (point[1] - last[1])
			return last[2] + (point[2] - last[2]) * a * a * (3 - 2 * a)
		end
		last = point
	end
	return last[2]
end

function Eclipse.hem(t: number): number return track(HEM, t) end
function Eclipse.light(t: number): number return track(LIGHT, t) end

-- Where she is at `t`, if she stood at `start` when night fell.
function Eclipse.angle(start: number, t: number): number
	return start + track({ { DRIFT_FROM, 0 }, { DRIFT_TO, DRIFT } }, t)
end
function Eclipse.place(start: number, t: number): (number, number)
	local a = Eclipse.angle(start, t)
	return math.cos(a) * Eclipse.Stand, math.sin(a) * Eclipse.Stand
end

-- Half the width of the drawn lane, `out` studs in front of her.
function Eclipse.half(out: number): number return HALF + SPREAD * out end

-- Does the light burn a fighter at x, z, with her at `angle`? The height does not matter. `drawn` asks for the picture's own edge; without it
-- the answer is the server's, which is kinder.
function Eclipse.burns(angle: number, x: number, z: number, drawn: boolean?): boolean
	local side, reach = if drawn then 0 else KIND_SIDE, if drawn then 0 else KIND_REACH
	if math.sqrt(x * x + z * z) >= Eclipse.Reach - reach then return false end
	local ux, uz = math.cos(angle), math.sin(angle)
	local out = x * ux + z * uz - Eclipse.Stand
	return out < 0 or math.abs(z * ux - x * uz) > Eclipse.half(out) + side
end

-- May she begin? `distance`: her target's from the middle; `spells`: the others she has cast since her health fell far enough.
function Eclipse.ready(distance: number, spells: number): boolean
	return distance >= Eclipse.Begin or spells >= Eclipse.Waits
end

return Eclipse
