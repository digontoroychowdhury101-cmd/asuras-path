--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/SkarnArrival
-- Skarn's entrance scene, "The Sleeping Ridge": what the server and the client must agree on, and the camera's marks. Pure but for `on`.
-- He plays one authored clip, AzureWyrm_P1_Arrival (tools/animation/wyrm/wyrm_arrival.py), on his own body; Times are
-- that clip's (tools/test_skarn_arrival.luau compares them). Without the clip, or with the switch off, his entrance is the
-- 2.4 s framing shot every other boss has.
local Arrival = {}

Arrival.Enabled = false -- off until someone has seen it in the game, and it needs his new body (eyelids, teeth, tongue)
Arrival.Boss = "AzureWyrm"
Arrival.Action = "Arrival"
Arrival.Key = "AzureWyrm_P1_Arrival"
Arrival.Times = table.freeze({ Lid = 3.0, Look = 3.75, Rise = 4.4, Leap = 6.1, Land = 7.55, Roar = 8.65, Shut = 10.55, Length = 11.2 })
Arrival.Shot = 10.9 -- clip seconds at which the picture goes back to the player
Arrival.Again = 7.3 -- where a return visit comes in: he drops onto the slab and roars (3.6 s)
Arrival.Dark = 0.2 -- seconds of black that hide the change from the sleeper seen from the gate

-- Switched on, or a Studio session testing it (workspace attribute AsuraSkarnArrival).
function Arrival.on(): boolean
	return Arrival.Enabled or (game:GetService("RunService"):IsStudio() and workspace:GetAttribute("AsuraSkarnArrival") == true)
end

-- The clip second this entrance starts at, or nil for the ordinary shot. `has` answers whether his body carries the clip;
-- `seen` holds the players who have watched it on this server: one newcomer and everybody watches it whole.
function Arrival.from(boss: string, has: boolean, participants: { number }, seen: { [number]: boolean }): number?
	if boss ~= Arrival.Boss or not has or #participants == 0 or not Arrival.on() then return nil end
	for _, id in participants do
		if not seen[id] then return 0 end
	end
	return Arrival.Again
end

-- Camera marks in his court: { right, up, front } in studs from the floor under his root. Right is his right hand, west; front
-- is toward the gate. Every camera stands on the players' side of him, so he never flips across the screen. Player: the mark is measured from the
-- watching player instead (behind, up).
export type Mark = { number }
export type Cut = { At: number, From: Mark, To: Mark, Look: { { number } }, Fov: number, Player: boolean? } -- Look: { clip second, right, up, front }
Arrival.Cuts = table.freeze({
	-- the empty summit, and a ridge that breathes
	{ At = 0, From = { 3, 5.5, 11 }, To = { 3, 5, 8.5 }, Look = { { 0, 3, 7, 0 } }, Fov = 30, Player = true },
	-- the eye: shut, half open, then on you
	{ At = 2.5, From = { 22.2, 6.2, 20.4 }, To = { 23, 5.6, 16.6 }, Look = { { 2.5, 24.3, 3.5, 7 }, { 4.4, 24.3, 3.9, 7 } }, Fov = 15 },
	-- one uncut rise, leap and landing
	{ At = 4.4, From = { 4, 3, 46 }, To = { 2, 3.5, 64 }, Fov = 47,
		Look = { { 4.4, 4, 7, 0 }, { 5.9, 4, 11, 0 }, { 6.45, 5, 11, 0 }, { 6.95, 6, 19, 2 }, { 7.55, 1, 10, 6 }, { 7.9, 0, 9, 8 } } },
	-- the roar
	{ At = 7.95, From = { -20, 7, 56 }, To = { -12, 5, 47 }, Look = { { 7.95, 0, 9, 19 }, { 8.6, 0, 12, 19 }, { 8.9, 0, 9.5, 21 } }, Fov = 38 },
	-- your own shoulder: what you see next is the fight
	{ At = 10.55, From = { 3, 5, 12 }, To = { 3, 5, 12 }, Look = { { 0, 0, 8, 0 } }, Fov = 70, Player = true },
} :: { Cut })

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- The cut on screen at clip second t, the camera's mark and the point it looks at. `still` (reduced motion) holds every camera on its mark.
function Arrival.view(t: number, still: boolean?): (Cut, Mark, Mark)
	local cuts = Arrival.Cuts
	local n = 1
	while cuts[n + 1] and t >= cuts[n + 1].At do n += 1 end
	local cut = cuts[n]
	local ends = if cuts[n + 1] then cuts[n + 1].At else Arrival.Shot
	local u = if still then 0 else math.clamp((t - cut.At) / (ends - cut.At), 0, 1)
	local at: Mark = {}
	for i = 1, 3 do at[i] = cut.From[i] + (cut.To[i] - cut.From[i]) * u end
	local keys = cut.Look
	local k = 1
	while keys[k + 1] and t >= keys[k + 1][1] do k += 1 end
	local a, b = keys[k], keys[k + 1]
	local v = if b then ease((t - a[1]) / (b[1] - a[1])) else 0
	local look: Mark = {}
	for i = 1, 3 do look[i] = if b then a[i + 1] + (b[i + 1] - a[i + 1]) * v else a[i + 1] end
	return cut, at, look
end

return Arrival
