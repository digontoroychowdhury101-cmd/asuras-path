--!strict
-- EarlyLoad (Overworld.GroundFirst): the records of players who are already here are read while the server is still starting, so
-- the ground under their shrine can be written first. Bootstrap's hydrate still admits every player and still reports a refused
-- record: this only makes its own read return at once.
--
-- Use: local finish = EarlyLoad.start(Players, Persistence, function(userId, profile) ... end)
--      ... the services start, and the ordinary join and leave connections are made ...
--      finish()
local EarlyLoad = {}

local TURN_WAIT = 30 -- seconds a record waits for the one before it (PersistenceService.InTurn)

function EarlyLoad.start(Players: any, Persistence: any, loaded: (userId: number, profile: any) -> ()): () -> ()
	local asked: { [number]: any } = {} -- user id -> the Player whose record was asked for
	local function read(player: any)
		local userId = player.UserId
		if asked[userId] == player then return end
		asked[userId] = player
		task.spawn(Persistence.InTurn, userId, TURN_WAIT, function()
			local ok, profile = pcall(Persistence.Load, userId)
			if not ok then
				return -- hydrate asks again, and tells the player if it is refused a second time
			elseif Players:GetPlayerByUserId(userId) == nil then
				Persistence.Unload(userId) -- gone while it was read
			else
				loaded(userId, profile)
			end
		end)
	end
	local joined = Players.PlayerAdded:Connect(read)
	for _, player in Players:GetPlayers() do
		read(player)
	end
	-- From here the ordinary connections see to everybody. Whoever left before those existed is released now.
	return function()
		joined:Disconnect()
		for userId in asked do
			task.spawn(Persistence.InTurn, userId, TURN_WAIT, function()
				if Players:GetPlayerByUserId(userId) == nil then Persistence.Unload(userId) end
			end)
		end
	end
end

return EarlyLoad
