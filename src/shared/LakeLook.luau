--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/LakeLook
-- The new look of Anselm's lake, the first trial of better light for the whole game. Off until Workspace.AsuraLakeLook is true; it may
-- be switched while the game runs. EnvironmentController gives the vault its light and sky, LakeLight makes the lamps, the light over
-- the fighters, the water and the mist, ArenaLighting stands the lanterns in the water.
-- Six lanterns stand round the ring at even steps, none of them in the way the player walks in. Under each the water mirrors one
-- of his six murdered brothers, who is not there (LakeBrothers; the creator's yes, 25 Dec 2026), once Look.Six is true.
local Overworld = require(script.Parent.Overworld) :: any

local Look = {}
Look.Attribute = "AsuraLakeLook"
Look.Red = "AsuraLakeRed" -- the lake turns red in his second form. Without it (Anselm's first step into the game) that form keeps the first one's light
Look.Try = "AsuraLakeTry" -- 1 to 6: which of the six settings (EnvironmentProfiles, LakeLight.Sets); gone once one is chosen
-- The six views of our own cave from the middle of the lake: what water, metal and wet stone mirror. Nil until they are uploaded; then
-- the vault keeps its one flat teal picture.
Look.Faces = nil :: { [string]: string }?
Look.Lantern = table.freeze({ Piece = "Bell_Lantern_Post", Scale = 2, Out = 8, Sunk = 3, Flame = 17 }) -- studs: beyond the ring's edge, under the water, flame over the foot

Look.Six = false -- the brothers wait: in the whole picture of a fight three fresh viewers took them for a rendering error (film 1240, 26 Dec 2026). True once viewers name people, unasked
-- Each brother kneels beside his lantern, never before it: the lake mirrors its dark post too, and in one line with it he is a stone's shadow and
-- no man (film 1103). Aside: studs to the lantern's right hand. In the wide ring they stay near the middle, out at the edge one would be four
-- degrees high; Turn: degrees round the middle from his lantern, enough that from most places of the fight the two do not touch.
-- Uneven, or six of them would draw a circle. A picture lies flat, so it is gone before anybody walks over it (Near) and whole from Far.
Look.Brother = table.freeze({ In = 5, Aside = table.freeze({ 18, -17, -16, 18, 17, -18 }), Round = table.freeze({ 71, 63, 78, 66, 80, 61 }), Turn = table.freeze({ 24, 29, 22, 27, 31, 25 }), Near = 19, Far = 27 })
-- The change into his second form, seconds after the server's moment of it (the BossPhase cue): the one table for the scene, the effects
-- and the light. Lists go in the order of Look.lanterns(). Scene: with its camera; Short: for whoever has seen that, the fight goes on at Fight.
--   Red      the water runs from clear to red
--   Struck   a brother begins to tear, and is torn Tearing later
--   Drowned  his lantern goes out
Look.Turn = table.freeze({
	Tearing = 0.56,
	Scene = table.freeze({ Red = { 3.0, 4.6 }, Struck = { 4.92, 6.00, 5.46, 5.19, 5.73, 4.65 }, Drowned = { 6.34, 7.50, 6.96, 6.55, 7.21, 5.95 } }),
	Short = table.freeze({ Body = 0.9, Fight = 2.4, Red = { 2.5, 4.1 }, Struck = { 2.46, 1.88, 1.70, 2.72, 2.24, 2.06 }, Drowned = { 3.44, 2.60, 2.38, 3.76, 3.10, 2.92 } }),
})
-- What LakeLight.turn is to be told `t` seconds after that moment.
function Look.turnAt(name: "Scene" | "Short", t: number): { Red: number, Tear: { number }, Lamps: { number } }
	local row = (Look.Turn :: any)[name]
	local function share(from: number, to: number): number
		local x = math.clamp((t - from) / (to - from), 0, 1)
		return x * x * (3 - 2 * x)
	end
	local tear, lamps = {}, {}
	for i = 1, 6 do
		tear[i], lamps[i] = share(row.Struck[i], row.Struck[i] + Look.Turn.Tearing), 1 - share(row.Drowned[i], row.Drowned[i] + 0.2)
	end
	return { Red = share(row.Red[1], row.Red[2]), Tear = tear, Lamps = lamps }
end

function Look.on(): boolean
	return workspace:GetAttribute(Look.Attribute) == true
end

function Look.key(fighting: boolean, phase: number): string
	if not fighting then return "Lake:Walk" end
	local try = workspace:GetAttribute(Look.Try) -- the bench looks at both forms' settings
	return (if phase >= 2 and (try or workspace:GetAttribute(Look.Red) == true) then "Lake:Unbound#" else "Lake:Fight#") .. (try or 1)
end

-- The foot of each lantern, from the player's left hand round to the right, each turned to the middle of the ring.
function Look.lanterns(): { CFrame }
	local lake = Overworld.shenLake()
	local mid = Vector3.new(lake.Arena.Center.X, lake.StillTop - Look.Lantern.Sunk, lake.Arena.Center.Z)
	local way = math.atan2(lake.Gate.Inside.Z - mid.Z, lake.Gate.Inside.X - mid.X)
	local out = {}
	for i = 1, 6 do
		local angle = way + (i - 0.5) * math.pi * 2 / 6
		local x, z = math.cos(angle), math.sin(angle)
		local reach = (lake.Arena.Radius or math.min(lake.Arena.Size.X / 2 / math.max(math.abs(x), 1e-6), lake.Arena.Size.Z / 2 / math.max(math.abs(z), 1e-6))) + Look.Lantern.Out
		table.insert(out, CFrame.lookAt(mid + Vector3.new(x, 0, z) * reach, mid))
	end
	return out
end
-- Each lantern's flame, and where on the water each brother kneels, in the same order.
function Look.flames(): { Vector3 }
	local out = {}
	for i, foot in Look.lanterns() do out[i] = (foot * CFrame.new(0, Look.Lantern.Flame, 0)).Position end
	return out
end
function Look.brothers(): { Vector3 }
	local lake, out = Overworld.shenLake(), {}
	local mid = Vector3.new(lake.Arena.Center.X, lake.StillTop, lake.Arena.Center.Z)
	for i, foot in Look.lanterns() do
		local at = foot.Position
		if lake.Arena.Radius then at = mid - CFrame.Angles(0, math.rad(Look.Brother.Turn[i]), 0):VectorToWorldSpace(foot.LookVector) * Look.Brother.Round[i]
		else at += foot.LookVector * Look.Brother.In + foot.RightVector * Look.Brother.Aside[i] end
		out[i] = Vector3.new(at.X, lake.StillTop, at.Z)
	end
	return out
end

return Look
