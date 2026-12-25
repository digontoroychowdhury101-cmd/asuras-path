--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/AnselmScenes
-- Anselm's two scenes, the awakening and the change into his second form: the switch, and what the server holds the fight for.
-- Pure but for `on`. When the reflections tear and the lake turns red is LakeLook's to say; no copy of those times stands here.
local Scenes = {}

Scenes.Enabled = false -- off until a film of both has its mark
Scenes.Boss = "GrandmasterShen"
-- What a player has watched is saved among his finds (world.discoveries). They are no places: publishDiscoveries leaves them out.
Scenes.Saved = table.freeze({ SceneAnselmChange = true }) :: { [string]: boolean }
-- The camera's marks: { second, eye, look, degrees of height }. A mark is { front, left, up } in studs from the floor under him as the
-- scene begins; Lake: from the middle of the lake instead, so all six lie in the picture wherever he breaks. "Own": the player's own camera as it stood, or behind his shoulder. Alone: nobody but Anselm is drawn, for the lens stands
-- where the others fight. Rest: the marks a player with reduced motion sees, each held until the next.
-- Seconds of the long change. Body: the new body stands in the old one's place, unseen. Words: he says Line. Fight: the picture is
-- behind the player again; the sting's peak and the second form's music. Length: the player's own camera, and nobody is held any longer.
export type Mark = { At: number, From: { number }?, To: { number }?, Fov: number, Own: string?, Lake: boolean?, Alone: boolean?, Rest: boolean? }
Scenes.Change = table.freeze({ Id = "SceneAnselmChange", Body = 6.0, Words = 9.0, Fight = 12.0, Length = 14.8, Line = "Seventh. You crawled back.", Shots = {
	{ -- he breaks, the string tears, and the lens is thrown up as the red takes the lake, until all six reflections lie in the picture
		{ At = 0, Fov = 70, Own = "Start" },
		{ At = 0.6, From = { 17.5, 6.6, 5.2 }, To = { 0.6, 0.2, 4.4 }, Fov = 52, Alone = true },
		{ At = 1.2, From = { 10.8, 5.8, 4.0 }, To = { 1.4, 0.5, 3.4 }, Fov = 48, Alone = true, Rest = true },
		{ At = 2.2, From = { 11.4, 7.6, 3.0 }, To = { 2.0, 1.6, 2.8 }, Fov = 47, Alone = true },
		{ At = 3.15, From = { 11.0, 7.8, 2.8 }, To = { 2.0, 1.6, 2.8 }, Fov = 46, Alone = true },
		{ At = 3.9, From = { 26, 6, 44 }, To = { 1.5, 1, 0 }, Fov = 56 },
		{ At = 5.0, From = { 62, 3, 156 }, To = { -2, 0, 0 }, Fov = 60, Lake = true, Rest = true },
		{ At = 6.05, From = { 66, 1, 166 }, To = { -4, 0, 0 }, Fov = 60, Lake = true },
	},
	{ -- low before him: he stands up as the Host, his blade whole in the picture as it goes up, says it, and the player has his own shoulder back
		{ At = 6.1, From = { 15.0, -4.4, 1.3 }, To = { 0, 0, 6.6 }, Fov = 62, Alone = true, Rest = true },
		{ At = 7.4, From = { 14.6, -4.2, 1.35 }, To = { 0, 0, 6.6 }, Fov = 62, Alone = true },
		{ At = 8.8, From = { 11.4, -3.3, 1.4 }, To = { 0, 0, 5.4 }, Fov = 56, Alone = true },
		{ At = 10.6, From = { 9.6, -2.8, 1.8 }, To = { 0, 0, 5.4 }, Fov = 58, Alone = true },
		{ At = 12.0, Fov = 70, Own = "Behind", Rest = true },
		{ At = 14.8, Fov = 70, Own = "Behind" },
	},
} :: { { Mark } } })

-- Switched on, or a Studio session testing it (workspace attribute AsuraAnselmScenes).
function Scenes.on(): boolean
	return Scenes.Enabled or (game:GetService("RunService"):IsStudio() and workspace:GetAttribute("AsuraAnselmScenes") == true)
end

-- The lens never flies through him: where it would start behind his back, or end behind a player who stands there, that way is a cut.
function Scenes.shots(startsBehind: boolean, endsBehind: boolean): { { Mark } }
	local rise, stand = table.clone(Scenes.Change.Shots[1]), table.clone(Scenes.Change.Shots[2])
	if startsBehind then table.remove(rise, 1) end
	if not endsBehind then return { rise, stand } end
	local last = #stand
	local back = { stand[last - 1], stand[last] }
	stand[last], stand[last - 1] = nil :: any, nil :: any
	return { rise, stand, back }
end

-- The picture at second t: eye, look and degrees of height, on a smooth line through the marks of one shot, at rest at both its ends.
-- `place` puts a mark into the world: eye and look as { x, y, z } each, and its own degrees where it has any. `still` (reduced motion) holds each resting mark until the next.
function Scenes.view(shots: { { Mark } }, t: number, place: (Mark) -> ({ number }, { number }, number?), still: boolean?): ({ number }, { number }, number, Mark)
	local n = 1
	while shots[n + 1] and t >= shots[n + 1][1].At do n += 1 end
	local marks = shots[n]
	local i = 1
	while marks[i + 1] and t >= marks[i + 1].At do i += 1 end
	local function values(mark: Mark): { number }
		local eye, look, fov = place(mark)
		return { eye[1], eye[2], eye[3], look[1], look[2], look[3], math.log(math.tan(math.rad((fov or mark.Fov) / 2))) }
	end
	if still then
		while not marks[i].Rest and i > 1 do i -= 1 end
	end
	local a, b = marks[i], marks[i + 1]
	local x = values(a)
	if b and not still then
		local from, to = x, values(b)
		local before, after = if i > 1 then values(marks[i - 1]) else nil, if marks[i + 2] then values(marks[i + 2]) else nil
		local h = b.At - a.At
		local u = math.clamp((t - a.At) / h, 0, 1)
		-- how fast a value runs through a mark: not at all where it turns back, so it never swings past one
		local function pace(p: number, q: number, r: number, seconds: number): number
			return if (q - p) * (r - q) > 0 then (r - p) / seconds else 0
		end
		x = {}
		for k = 1, 7 do
			local m0 = if before then pace(before[k], from[k], to[k], b.At - marks[i - 1].At) else 0
			local m1 = if after then pace(from[k], to[k], after[k], marks[i + 2].At - a.At) else 0
			x[k] = from[k] * (2 * u ^ 3 - 3 * u ^ 2 + 1) + m0 * h * (u ^ 3 - 2 * u ^ 2 + u) + to[k] * (3 * u ^ 2 - 2 * u ^ 3) + m1 * h * (u ^ 3 - u ^ 2)
		end
	end
	return { x[1], x[2], x[3] }, { x[4], x[5], x[6] }, math.deg(2 * math.atan(math.exp(x[7]))), a
end

return Scenes
