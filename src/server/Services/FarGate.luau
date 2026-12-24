--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/FarGate
-- The step through a gate whose arena stands off the map (gate.Away, Workspace attribute AsuraFarArenas; plan:
-- outputs/orchestration/evidence/cloud-gpu/ARENAS_APART.md, section 2). It loads the far side, drops the veil, moves the group
-- and lets them go together. Who may go and what a fight is stay WorldService's; which gate it is, is only data.
--
-- A traveller is held (Cinematic: cannot act or be struck) from the press until everyone's far side has loaded. Each player
-- travels on their own flag (a player who leaves on the way is dropped by the next Able check), so a second group may press at any time, also during a fight: they arrive and watch.
local FarGate = {}

FarGate.Stream = 3 -- seconds the far side may load before the veil: the client lifts the veil by its own clock
FarGate.Fade = 0.5
FarGate.Load = 5 -- seconds from the press after which nobody waits for a slow client any more (PreStream.Timeout)
FarGate.Near = 100 -- studs from the gate at which the far side starts to load and its boss is set out
FarGate.Again = 20 -- seconds until a player who still stands there asks for it again
FarGate.Rest = 30 -- seconds after a win in which no new fight starts
FarGate.Sink = 15 -- studs under the floor that count as fallen off the ice

type Point = { X: number, Y: number, Z: number, Yaw: number }
export type Deps = {
	Player: (id: number) -> any,
	Position: (id: number) -> Vector3?,
	Able: (id: number) -> boolean, -- standing, not in a duel, not in a fight
	Hold: (id: number, seconds: number) -> (),
	Move: (id: number, to: CFrame) -> (),
	Veil: (id: number, seconds: number) -> (),
	Stream: (player: any, from: Vector3?, to: Vector3) -> (budget: number?) -> boolean,
	Wait: (seconds: number) -> (),
}

local moving: { [number]: boolean } = {}
local rested: { [string]: number } = {} -- gate id -> clock at which a new fight may start
local asked: { [string]: number } = {} -- gate id and user id -> clock of the last loading request at a gate

function FarGate.moving(id: number): boolean
	return moving[id] == true
end

function FarGate.won(gateId: string, now: number)
	rested[gateId] = now + FarGate.Rest
end

function FarGate.resting(gateId: string, now: number): boolean
	return now < (rested[gateId] or 0)
end

-- Side by side at the mark, 4 studs apart: 0, +4, -4, +8 ...
function FarGate.place(at: Point, index: number): CFrame
	local side = (if index % 2 == 0 then 4 else -4) * (index // 2)
	return CFrame.new(at.X, at.Y, at.Z) * CFrame.Angles(0, math.rad(at.Yaw), 0) * CFrame.new(side, 0, 0)
end

-- Takes `ids` to `at` and yields until the last of them is let go. Returns those who arrived.
function FarGate.travel(deps: Deps, ids: { number }, at: Point): { number }
	local group: { number } = {}
	local loads: { [number]: (number?) -> boolean } = {}
	local to = Vector3.new(at.X, at.Y, at.Z)
	for _, id in ids do
		if moving[id] or not deps.Able(id) then continue end
		moving[id] = true
		table.insert(group, id)
		deps.Hold(id, FarGate.Stream + FarGate.Fade)
		loads[id] = deps.Stream(deps.Player(id), deps.Position(id), to)
	end
	for _, id in group do loads[id](FarGate.Stream) end -- the budget counts from the request, so together they wait it once
	-- Asked again after every wait: whoever fell, left or entered a duel meanwhile is no longer ours to hold or move.
	local function drop()
		for i = #group, 1, -1 do
			if deps.Able(group[i]) then continue end
			moving[group[i]] = nil
			table.remove(group, i)
		end
	end
	drop()
	for _, id in group do
		deps.Hold(id, FarGate.Fade + FarGate.Load)
		deps.Veil(id, FarGate.Fade)
	end
	if #group > 0 then deps.Wait(FarGate.Fade) end
	drop()
	for i, id in group do deps.Move(id, FarGate.place(at, i)) end
	for _, id in group do loads[id](FarGate.Load) end
	drop()
	for _, id in group do
		moving[id] = nil
		deps.Hold(id, 0)
	end
	return group
end

-- True once per approach (and every Again seconds while it lasts): time to load the far side for this player.
function FarGate.approach(gateId: string, id: number, near: boolean, now: number): boolean
	local key = gateId .. " " .. id
	if not near then
		asked[key] = nil
		return false
	end
	if asked[key] and now - asked[key] < FarGate.Again then return false end
	asked[key] = now
	return true
end

return FarGate
