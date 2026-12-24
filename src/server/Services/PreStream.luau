--!strict
-- PreStream (perf-lag, 8 Dec 2026): stream a long move's destination to the player's client before the pivot.
--
-- CharacterService.Teleport asks the engine to stream the destination, but in the same frame as the pivot, so the
-- client lands in space it has not loaded and takes the whole area in a burst. Studio queue 12 measured 574 ms in three
-- frames at the Wyrm court and 310 ms at a travel teleport, with under 10 ms of client Lua in each frame. Started before
-- the pivot, the stream arrives while the player is still where they were, or behind a transit's fade.
--
-- Use:
--   local ready = PreStream.start(player, fromPosition, toPosition)
--   ... the transit's fade, if it has one ...
--   ready(budget) -- yields until the stream is in or `budget` seconds have passed since start; true if it came in
-- A move of Range studs or less, or no player, starts nothing, and its waiter returns true at once.
local PreStream = {}

PreStream.Range = 128 -- the same threshold as CharacterService.Teleport: a shorter move stays inside the streamed area
PreStream.Timeout = 5 -- seconds the engine may spend on one request
PreStream.Poll = 0.05

-- Set by OverworldService while Overworld.GroundFirst is on, else nil: asks for the ground at a place for a player and says whether it
-- is written yet. Travel and waking ask it before they move anybody; the stream above only carries ground that exists.
PreStream.Ground = nil :: ((userId: number, position: Vector3) -> boolean)?

-- Seams for the Lune suite (tools/test_prestream.luau); in the game they are the engine's own calls.
PreStream.Request = function(player: any, position: Vector3, timeout: number)
	player:RequestStreamAroundAsync(position, timeout)
end
PreStream.Spawn = function(fn: () -> ())
	task.spawn(fn)
end
PreStream.Wait = function(seconds: number)
	task.wait(seconds)
end
PreStream.Clock = os.clock

function PreStream.start(player: any, from: Vector3?, position: Vector3): (number?) -> boolean
	if player == nil or (from ~= nil and (from - position).Magnitude <= PreStream.Range) then
		return function(_budget: number?): boolean
			return true
		end
	end
	local done = false
	local began = PreStream.Clock()
	local request, timeout = PreStream.Request, PreStream.Timeout
	PreStream.Spawn(function()
		pcall(request, player, position, timeout) -- a failed request (player gone, place not streaming) only ends the wait
		done = true
	end)
	return function(budget: number?): boolean
		local limit = began + (budget or 0)
		while not done and PreStream.Clock() < limit do
			PreStream.Wait(PreStream.Poll)
		end
		return done
	end
end

return PreStream
