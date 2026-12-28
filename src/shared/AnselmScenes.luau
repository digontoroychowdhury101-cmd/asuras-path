--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/AnselmScenes
-- Anselm's two scenes, the awakening and the change into his second form: the switch, and what the server holds the fight for.
-- Pure but for `on`. When the reflections tear and the lake turns red is LakeLook's to say; no copy of those times stands here.
local Scenes = {}

Scenes.Enabled = false :: boolean | string -- "Wake": the awakening alone, his change stays as it was; "Change": that one alone; true: both. Each waits for its film's mark
Scenes.Boss = "GrandmasterShen"
-- What a player has watched is saved among his finds (world.discoveries). They are no places: publishDiscoveries leaves them out.
Scenes.Saved = table.freeze({ SceneAnselmChange = true, SceneAnselmWake = true }) :: { [string]: boolean }
-- The camera's marks: { second, eye, look, degrees of height }. A mark is { front, left, up } in studs from the floor under him as the
-- scene begins. "Own": the player's own camera as it stood, behind his shoulder, or over him: From is then { studs from him towards Anselm, 0, up }.
-- Way: the lens is in the air between them, that share of the way from Anselm to the player and From[3] over the water. Alone: nobody but Anselm is drawn, for the lens stands
-- where the others fight. Rest: the marks a player with reduced motion sees, each held until the next.
-- Seconds of the long change. Near: whoever stands further from him than Reach studs is brought that close, unseen, for the lens is on him alone.
-- Body: the new body stands in the old one's place, unseen. Words: he lifts his head and says Line (3.25 s long). Fight: a breath later the picture is
-- behind the player again; the sting's peak and the second form's music. Walk: he sets off, his glaive on his shoulder. Length: the lens goes home, and
-- BossHandoff.Blend later nobody is held any longer. Strike: his first blow lands no sooner.
-- Dark: the picture closes, stays black and opens again. The second body is loaded and drawn all but unseen from the first second, yet it stands only some pictures
-- after the server shows it (film 1127: his glaive alone in the air); it is changed, and the lens moved, in the dark.
-- Strike is kept by AnselmMind (FIRST after the end of the hold), and Near, Reach and Walk by AIService, all with his new strings only (AsuraAnselmStrings).
export type Mark = { At: number, From: { number }?, To: { number }?, Fov: number, Own: string?, Way: number?, Alone: boolean?, Rest: boolean? }
Scenes.Change = table.freeze({ Id = "SceneAnselmChange", Near = 4.5, Reach = 28, Body = 6.0, Words = 8.1, Fight = 11.6, Walk = 11.7, Length = 12.05, Strike = 13.6, Dark = { 5.84, 5.96, 6.65, 6.8 }, Shut = { 0.1, 0.7 }, Open = { 8.1, 8.5 },
	Mouth = { { 0.22, 0.31, 0.38, 0.35 }, { 0.4, 0.47, 0.54, 0.15 }, { 1.72, 1.83, 1.92, 0.2 }, { 2.0, 2.12, 2.48, 0.45 }, { 2.7, 2.82, 3.04, 0.5 } }, Line = "Seventh. You crawled back.", Shots = {
	{ -- he breaks; close on his bowed face and his hands; the first bead falls (Drop), and the lens sinks back so that his face stays above it as the red begins;
		-- then up and round him, he a quarter of the picture, the red out to the far shore behind him
		{ At = 0, Fov = 70, Own = "Start" },
		{ At = 0.6, From = { 17.5, 6.6, 5.2 }, To = { 0.6, 0.2, 4.4 }, Fov = 52, Alone = true },
		{ At = 1.2, From = { 10.8, 5.8, 4.0 }, To = { 1.4, 0.5, 3.4 }, Fov = 48, Alone = true },
		{ At = 2.05, From = { 8.0, 1.8, 2.2 }, To = { 1.6, -0.2, 4.2 }, Fov = 44, Alone = true, Rest = true },
		{ At = 2.6, From = { 6.9, 1.5, 1.5 }, To = { 1.7, -0.2, 4.1 }, Fov = 46, Alone = true },
		{ At = 3.02, From = { 7.6, 2.3, 1.0 }, To = { 1.7, 0, 2.6 }, Fov = 60, Alone = true, Rest = true },
		{ At = 3.25, From = { 8.2, 2.8, 1.4 }, To = { 1.6, 0, 2.6 }, Fov = 60, Alone = true },
		{ At = 3.9, From = { 12, 8, 8 }, To = { 0, 0, 2.5 }, Fov = 50, Alone = true, Rest = true },
		{ At = 4.9, From = { 8.5, 12.5, 9.5 }, To = { 0, 0, 2.5 }, Fov = 50, Alone = true },
		{ At = 6.05, From = { 6, 13.5, 9.5 }, To = { 0, 0, 2.5 }, Fov = 50, Alone = true },
	},
	{ -- low before him: he stands up as the Host, his blade whole in the picture as it goes up; then head and shoulders while he says it, a sixth nearer by the last word
		{ At = 6.1, From = { 15.0, -4.4, 1.3 }, To = { 0, 0, 5.9 }, Fov = 62, Alone = true, Rest = true },
		{ At = 7.4, From = { 14.6, -4.2, 1.35 }, To = { 0, 0, 5.9 }, Fov = 62, Alone = true },
		{ At = 8.3, From = { 6.6, -1.7, 3.2 }, To = { 0.55, -0.1, 5.6 }, Fov = 38, Alone = true, Rest = true },
		{ At = 11.35, From = { 5.7, -1.45, 3.5 }, To = { 0.55, -0.1, 5.6 }, Fov = 38, Alone = true },
		{ At = 11.6, From = { 5.7, -1.45, 3.5 }, To = { 0.55, -0.1, 5.6 }, Fov = 38, Alone = true },
	},
	{ -- a cut: his own shoulder again
		{ At = 11.6, Fov = 70, Own = "Aside", Rest = true },
		{ At = 12.05, Fov = 70, Own = "Aside" },
	},
} :: { { Mark } } })
-- The first of the six beads: it leaves his hands at From and touches the water at Lands, where the red begins (LakeLook.Turn.Scene.Red). A mark like the lens's. It falls outwards: straight down it would end in his robe, which reaches 1.6 studs before him.
Scenes.Drop = table.freeze({ Slips = 2.66, Lands = 3.02, From = table.freeze({ 1.4, -0.2, 3.2 }), At = table.freeze({ 2.4, 0.4, 0 }) })

-- The awakening: whoever lifts his relic sees him come up out of the lake, once, on their own screen alone; the server only holds them (WorldService).
-- Glow: a dull light grows deep under the water where he lies. Breaks: the water over him lifts and tears, half a second before his hair is through it.
-- Rise: from his hair to the whole kneeling body he takes four seconds. Sunk: till just before he lies so deep that nothing of him shows; at Deep his hair is
-- just under the water (half a stud under it all along, he was a glassy ghost: film 1231). He comes up
-- kneeling, bowed, and stays Kneel studs deep, his blade in the lake. Clicks: six beads. Lift: his face. Word: "Six." Stand: he stands up, the blade leaves the
-- water last. Dress: so long he stands on the lake's bed before he kneels, or the engine's cloth catches on his bent thigh and blows up. Clears: the thick air
-- is let go here, for it takes two seconds to thin and he must be seen when control comes back. Walk to Stop: he comes on at Pace; he began that far behind his place, so that he stands in it at Stop, where the server has had him all along.
Scenes.Wake = table.freeze({ Id = "SceneAnselmWake", Glow = { 1.6, 5.0 }, Breaks = 5.8, Rise = { 6.2, 10.0 }, Sunk = 11, Deep = 5.1, Clip = 6.0, Kneel = 1.55, Clicks = { 7.5, 0.6, 6 }, Lift = { 10.5, 11.5 }, Word = 11.3,
	Stand = { 12.1, 14.1 }, Walk = 18.3, Stop = 28.3, Ramp = 0.8, Pace = 2.55, Length = 24.1, Dress = 0.5, Clears = 22.1, Open = { 11.4, 11.8 },
	Mouth = { { 0.28, 0.35, 0.52, 0.3 } }, Shots = {
	{
		{ At = 0, Fov = 70, Own = "Behind", Rest = true }, -- a cut: whoever lifts the relic has his back to the lake
		{ At = 1.0, From = { 40, 0, 10 }, To = { 0, 0, 12 }, Fov = 54, Own = "Over" }, -- out of the hall, over the stair
		{ At = 1.9, From = { 49, 0, 12 }, To = { 0, 0, 8 }, Fov = 46, Own = "Over" },
		{ At = 3.6, From = { 0, 0, 59 }, To = { 0, 0, 3 }, Fov = 30, Way = 0.48, Rest = true },
		{ At = 5.5, From = { 13.2, 7.4, 1.6 }, To = { 0.5, 0, 2.2 }, Fov = 40, Rest = true }, -- there before him, so far to the side that neither palm nor shaft passes his face
		{ At = 6.0, From = { 13.2, 7.4, 1.6 }, To = { 0.5, 0, 2.2 }, Fov = 40 },
		{ At = 10.0, From = { 10.9, 6.0, 2.2 }, To = { 0.9, 0.1, 2 }, Fov = 36 },
		{ At = 11.5, From = { 7.2, 3.0, 3.0 }, To = { 1.2, -0.4, 2.95 }, Fov = 28, Rest = true },
		{ At = 11.9, From = { 7.0, 2.7, 2.9 }, To = { 1.2, -0.4, 3.05 }, Fov = 29 },
		{ At = 12.9, From = { 12.0, 2.2, 1.3 }, To = { 0.6, 0, 3.8 }, Fov = 52, Rest = true }, -- back and low before he gets up: he grows out of the picture's foot
		{ At = 14.3, From = { 12.2, -0.4, 1.2 }, To = { 0.4, 0, 4.9 }, Fov = 53 }, -- and round to his blade's side: from there it is seen in its length, and he still looks at us
		{ At = 16.0, From = { 11.8, -2.4, 1.3 }, To = { 0.3, 0, 5.7 }, Fov = 55 },
		{ At = 17.6, From = { 9.4, -2.3, 2.6 }, To = { 0.4, 0, 5.3 }, Fov = 40, Rest = true }, -- in again, from below his face: the blade lies on his shoulder
		{ At = 19.4, From = { 11.6, -5.4, 2.4 }, To = { 2.0, 0, 5.3 }, Fov = 40 }, -- out to his blade's side as he comes on: seen from the front it would point at the lens
		{ At = 20.9, From = { 15.4, -4.4, 2.5 }, To = { 5.4, 0, 5.4 }, Fov = 34 },
		{ At = 22.2, From = { 33, -2, 5 }, To = { 9, 0, 5 }, Fov = 30 }, -- slowly back before him: he comes on after us, and is lost to the mist only at the end
		{ At = 23.5, From = { 40, 0, 10 }, To = { 12, 0, 3 }, Fov = 50, Own = "Over" },
		{ At = 24.1, Fov = 70, Own = "Behind", Rest = true },
	},
} :: { { Mark } } })

local function smooth(t: number, from: number, to: number): number
	local u = math.clamp((t - from) / (to - from), 0, 1)
	return u * u * (3 - 2 * u)
end

-- His body at second t of the awakening: how deep he is, how far he has walked, how much of him has straightened up, how far his face is lifted, how
-- strong the light under the water is, how hard the water over him tears (both 0 to 1).
function Scenes.woken(t: number): { Deep: number, Walked: number, Straight: number, Lifted: number, Glow: number, Torn: number }
	local wake = Scenes.Wake
	local risen = smooth(t, wake.Rise[1], wake.Rise[2])
	local up = 1 - (1 - math.clamp((t - wake.Rise[1]) / (wake.Rise[2] - wake.Rise[1]), 0, 1)) ^ 1.5 -- steady, and slower at the end
	local under = (wake.Sunk - wake.Deep) * (1 - smooth(t, wake.Rise[1] - 0.3, wake.Rise[1]))
	local at, long = math.clamp(t, wake.Walk, wake.Stop) - wake.Walk, wake.Stop - wake.Walk
	local into, out = math.min(at, wake.Ramp), math.max(at - (long - wake.Ramp), 0)
	return { Deep = under + (wake.Deep - (wake.Deep - wake.Kneel) * up) - wake.Kneel * smooth(t, wake.Stand[1], wake.Stand[2]), Straight = risen,
		Walked = wake.Pace * (at - into + into * into / (2 * wake.Ramp) - out * out / (2 * wake.Ramp)), Lifted = smooth(t, wake.Lift[1], wake.Lift[2]),
		Glow = smooth(t, wake.Glow[1], wake.Glow[2]) * (1 - smooth(t, wake.Rise[1] + 0.4, wake.Rise[1] + 2)), -- it goes out as he takes shape
		Torn = smooth(t, wake.Breaks, wake.Breaks + 0.5) * (1 - smooth(t, wake.Rise[1] + 1.8, wake.Rise[2] + 0.5)) }
end

-- His eyes and his mouth at second t of a scene, as BossJoints takes them: lids 1 shut, 0 as sculpted; jaw 0 shut, 1 wide open.
-- Shut: they fall to (without it they are shut from the start). Open: they open. Mouth: { first second after Word or Words, widest, last, how wide }, measured in his own recording.
function Scenes.face(scene: any, t: number): (number, number)
	local lids = (if scene.Shut then smooth(t, scene.Shut[1], scene.Shut[2]) else 1) * (1 - smooth(t, scene.Open[1], scene.Open[2]))
	local jaw, said = 0, t - (scene.Words or scene.Word)
	for _, m in scene.Mouth do jaw = math.max(jaw, m[4] * smooth(said, m[1], m[2]) * (1 - smooth(said, m[2], m[3]))) end
	return lids, jaw
end

-- How black the picture is at second t of the change.
function Scenes.dark(t: number): number
	local d = Scenes.Change.Dark
	return smooth(t, d[1], d[2]) * (1 - smooth(t, d[3], d[4]))
end

-- On the local player, by their own client alone: they see him come up, and until the lake sleeps again it has no storm for them. Whoever has it not keeps the storm (ShenLakeController).
Scenes.Woke = "AsuraAnselmWoke"

-- Is this scene switched on ("Wake" or "Change"; without a name: either of them)? A Studio session testing it sets the workspace attribute AsuraAnselmScenes, same values.
function Scenes.on(which: string?): boolean
	local set: any = Scenes.Enabled or (game:GetService("RunService"):IsStudio() and workspace:GetAttribute("AsuraAnselmScenes"))
	return set == true or (set == "Wake" or set == "Change") and (which == nil or set == which)
end

-- The lens never flies through him: where it would start behind his back, that way is a cut.
function Scenes.shots(startsBehind: boolean): { { Mark } }
	if not startsBehind then return Scenes.Change.Shots end
	local shots = table.clone(Scenes.Change.Shots)
	shots[1] = table.clone(shots[1])
	table.remove(shots[1], 1)
	return shots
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
		-- how fast a value runs through a mark: not at all where it turns back, and at most three times the slower side,
		-- so it never swings past one
		local function pace(p: number, q: number, r: number, h0: number, h1: number): number
			if (q - p) * (r - q) <= 0 then return 0 end
			return math.sign(r - p) * math.min(math.abs(r - p) / (h0 + h1), 3 * math.abs(q - p) / h0, 3 * math.abs(r - q) / h1)
		end
		x = {}
		for k = 1, 7 do
			local m0 = if before then pace(before[k], from[k], to[k], a.At - marks[i - 1].At, h) else 0
			local m1 = if after then pace(from[k], to[k], after[k], h, marks[i + 2].At - b.At) else 0
			x[k] = from[k] * (2 * u ^ 3 - 3 * u ^ 2 + 1) + m0 * h * (u ^ 3 - 2 * u ^ 2 + u) + to[k] * (3 * u ^ 2 - 2 * u ^ 3) + m1 * h * (u ^ 3 - u ^ 2)
		end
	end
	return { x[1], x[2], x[3] }, { x[4], x[5], x[6] }, math.deg(2 * math.atan(math.exp(x[7]))), a
end

return Scenes
