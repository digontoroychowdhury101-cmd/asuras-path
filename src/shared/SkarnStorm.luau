--!strict
-- Skarn is the weather (creator, 24 Dec 2026): the ONE source of the wind and the rain in his fight. The rain leans away from him, so a player reads
-- where he is; it turns when he breathes in; when it stands still, lightning is next. Drops (WeatherController), looks (WyrmEffects), light and music
-- all ask here(), so nobody sees two storms. Nothing here draws, and every time in it is the server's, so all players see the hush at one moment.
-- Only while his model carries AsuraStorm (the server's switch Workspace.AsuraSkarnStorm); otherwise here() is nil.
local Storm = {}
-- Wind in studs a second at a player. The gale and the breath are what he does; the first two are where he is.
Storm.Wind = table.freeze({ Ground = 14, Air = 26, Gale = 40, In = 30, Out = 45, Tug = 25 })
Storm.Beat = 2.4 -- seconds a wing stroke (CreatureMotion.WyrmRate)
Storm.First = 1 -- seconds the whole sky stands still as he uncoils
local THIN = 0.2 -- of the rain that is left when he has drunk it
local LATE = 1 -- seconds after his return for which the wind goes on as if from the marked place
local NEAR = 12 -- studs round him within which the wind dies away
local LOW, HIGH = 19, 28 -- his root over his court's floor: standing (18.4), and well in the air
local EDGE = 330 -- studs from the middle of his court: the summit's rim lies at 262

export type Sample = {
	Wind: Vector3, -- flat, studs a second: the rain leans with it
	Rain: number, -- 0..1
	Still: boolean, -- the hush: drops hang, nothing moves
	Spots: { Vector3 }?, SpotRadius: number, -- while set, rain falls only there: the bolts still to come
	Coming: { Vector3 }?, -- in the hush: where they will fall
	Quiet: number, -- 0..1: how far music and the bed of wind are turned down
}
export type Fight = {
	Met: number?, Began: number?, Hush: { Start: number, Finish: number }?, Bolts: { { At: Vector3, Impact: number, Radius: number } },
	Gale: { Start: number, Impact: number }?, Breath: { Start: number, Impact: number, Finish: number, Safe: number, Tugs: { number } }?,
	Gone: { Point: Vector3, Until: number }?, Ended: number?, Cut: { At: number, Speed: number, Rain: number, Quiet: number }?, Aloft: number,
}

local function ramp(now: number, from: number, span: number): number
	local k = math.clamp((now - from) / math.max(span, 1e-3), 0, 1)
	return k * k * (3 - 2 * k)
end
local function blend(a: number, b: number, k: number): number return a + (b - a) * k end

function Storm.new(): Fight return { Bolts = {}, Aloft = 0 } end

-- What he does to the sky at `now`, before it is known where a player stands: the wind's strength (below 0: towards him), rain, quiet, the hush, and
-- the spots. `aloft` 0..1: how far he is off the ground. `stroke` 0..1: where his wings are; without it the wind of his flight is even.
local function sky(f: Fight, aloft: number, now: number, stroke: number?): (number, number, number, boolean, { Vector3 }?, number, { Vector3 }?)
	local W = Storm.Wind
	local air = W.Air * (0.85 + 0.3 * (stroke or 0.5))
	local speed = blend(W.Ground, air, aloft)
	local rain, quiet, still, spots, radius, coming = 1, 0, false, nil :: { Vector3 }?, 0, nil :: { Vector3 }?
	local gone, gale, breath, hush, began = f.Gone, f.Gale, f.Breath, f.Hush, f.Began
	if gone and now < gone.Until + LATE then speed = if now < gone.Until then W.Air else blend(W.Air, speed, ramp(now, gone.Until, LATE)) end
	if gale and now < gale.Impact + 0.6 then
		speed = if now < gale.Impact then blend(speed, W.Gale, ramp(now, gale.Start, gale.Impact - gale.Start)) else blend(W.Gale, speed, ramp(now, gale.Impact, 0.6))
	end
	if breath and now < breath.Finish + 1 then
		if now < breath.Impact then
			speed, rain = blend(speed, -W.In, ramp(now, breath.Start, 0.4)), blend(1, THIN, ramp(now, breath.Start, breath.Impact - breath.Start))
			for _, tug in breath.Tugs do speed -= W.Tug * ramp(now, tug - 0.15, 0.15) * (1 - ramp(now, tug + 0.15, 0.25)) end -- the pull he is felt by is seen in the rain
		elseif now < breath.Finish then
			speed, rain = blend(-W.In, W.Out, ramp(now, breath.Impact, 0.25)), blend(THIN, 1, ramp(now, breath.Impact, 0.3))
		else speed = blend(W.Out, speed, ramp(now, breath.Finish, 1)) end
	end
	if hush and now >= hush.Start then
		local first, last = math.huge, hush.Finish
		for _, bolt in f.Bolts do first, last = math.min(first, bolt.Impact), math.max(last, bolt.Impact) end
		if now < last + 0.6 then
			local calm = if now < last then ramp(now, hush.Start, 0.25) else 1 - ramp(now, last, 0.6)
			speed *= 1 - calm
			still = now < hush.Finish
			quiet = if now < first then ramp(now, hush.Start, 0.15) else 1 - ramp(now, first, 0.3)
			if now < last then
				local places = {}
				for _, bolt in f.Bolts do
					if now < bolt.Impact then table.insert(places, bolt.At); radius = bolt.Radius end
				end
				if still then coming = places else spots = places end
			end
		end
	end
	local cut = f.Cut
	if cut and now < cut.At + 0.3 then -- broken off: what he was doing dies away, it does not jump
		local k = ramp(now, cut.At, 0.3)
		speed, rain, quiet = blend(cut.Speed, speed, k), blend(cut.Rain, rain, k), blend(cut.Quiet, quiet, k)
	end
	if f.Met then rain *= ramp(now, f.Met, 1.5) end -- the rain comes up as he is met
	if began and now >= began and now < began + Storm.First + 0.6 then -- first sight: the sky stops, then all of it falls
		local roar = began + Storm.First
		local calm = if now < roar then ramp(now, began, 0.25) else 1 - ramp(now, roar, 0.6)
		speed *= 1 - calm
		still = now < roar
		quiet = math.max(quiet, ramp(now, began, 0.15) * (1 - ramp(now, roar - 0.15, 0.15))) -- over AT the roar: his drum lands on it
	end
	if f.Ended then -- he is laid to rest: the wind drops and the rain stops
		local left = 1 - ramp(now, f.Ended, 3)
		speed, rain = speed * left, rain * left
	end
	return speed, rain, quiet, still, spots, radius, coming
end

-- One cue of his, in the order the server sent them.
function Storm.hear(f: Fight, cue: any)
	local kind, d, at = cue.Kind, cue.Data, cue.Time
	if kind == "BossIntro" then
		-- With his arrival scene (data.roar) the sky stops for the second before the roar and falls with it; without it, as he is met.
		f.Met, f.Began = at, if d.arrival and d.roar then d.roar - Storm.First else at
		f.Hush, f.Gale, f.Breath, f.Gone, f.Bolts, f.Ended, f.Cut = nil, nil, nil, nil, {}, nil, nil
	elseif kind == "BossHazardCancel" or kind == "BossReset" or kind == "BossDefeated" then
		local speed, rain, quiet = sky(f, f.Aloft, at)
		f.Cut = { At = at, Speed = speed, Rain = rain, Quiet = quiet }
		f.Hush, f.Gale, f.Breath, f.Gone, f.Bolts = nil, nil, nil, nil, {}
		if kind == "BossDefeated" then f.Ended = at end
	elseif f.Began and at < f.Began + Storm.First and (kind == "Telegraph" or kind == "BossHush" or kind == "BossOrbit" or kind == "BossTeleport") then
		-- Everybody skipped the scene and he fights already: no still second any more, and one that has begun lets go.
		local speed, rain, quiet = sky(f, f.Aloft, at)
		f.Began, f.Cut = nil, { At = at, Speed = speed, Rain = rain, Quiet = quiet }
		Storm.hear(f, cue)
	elseif kind == "BossHush" then -- it names all seven places; the marks that follow say nothing new
		f.Hush, f.Bolts = { Start = d.start, Finish = d.finish }, {}
		for i, p in d.points do f.Bolts[i] = { At = Vector3.new(p.x, p.y, p.z), Impact = p.impact, Radius = d.radius } end
	elseif kind == "Telegraph" and d.move == "WingSweep" then
		f.Gale = { Start = at, Impact = d.impact }
	elseif kind == "Telegraph" and d.move == "HeavenlyBreathRun" then
		f.Breath = { Start = at, Impact = d.impact, Finish = d.impact + (d.duration or 3), Safe = d.safe or 0, Tugs = d.tugs or {} }
	elseif kind == "BossTeleport" and d.stage == "warn" then
		f.Gone = { Point = Vector3.new(d.x, d.y, d.z), Until = d.impact }
	end
end

-- The weather for a player at `at`, with him at `he`.
function Storm.sample(f: Fight, he: Vector3, aloft: number, at: Vector3, now: number, stroke: number?): Sample
	local speed, rain, quiet, still, spots, radius, coming = sky(f, aloft, now, stroke)
	-- it leans away from where he will come back, and still does until his body is surely there: a cue is faster than a body
	local source = if f.Gone and now < f.Gone.Until + LATE then f.Gone.Point else he
	local away = Vector3.new(at.X - source.X, 0, at.Z - source.Z)
	-- Close by it has no side to lean to, and under his breath it is calm: that is where the player is told to stand.
	local breath = f.Breath
	local near = if breath and now >= breath.Impact and now < breath.Finish then math.max(breath.Safe, NEAR) else NEAR
	speed *= math.min(1, away.Magnitude / near)
	return { Wind = if away.Magnitude > 0.1 then away.Unit * speed else Vector3.zero, Rain = rain, Still = still, Spots = spots, SpotRadius = radius, Coming = coming, Quiet = quiet }
end

-- The client's one storm. Bootstrap starts it once; everyone else asks here(position), every frame if they like, or fight() for the moments themselves.
-- It is nil without a storm, and farther than EDGE from his court, so nobody has to ask twice whether it is theirs.
local world: any, court = nil, Vector3.zero
local live: Fight? = nil
local body: any = nil
local function his(entity: any): boolean
	return entity ~= nil and entity.Model ~= nil and entity.Model:GetAttribute("AsuraStorm") == true
end
function Storm.listen(state: any, center: Vector3): () -> ()
	world, court = state, center
	return state:OnCue(function(cue: any)
		local entity = state:Get(cue.Source)
		if not his(entity) then return end
		if not live or body ~= entity then live, body = Storm.new(), entity end
		Storm.hear(live :: Fight, cue)
	end)
end
local function find()
	if his(body) and body.Root and body.Root.Parent then return end
	live, body = nil, nil
	for _, entity in if world then world.Entities else {} do -- one who comes late, or back, has heard no cue of his
		if his(entity) and entity.Root and entity.Root.Parent and not entity.Model:GetAttribute("AsuraBossAwaiting") then live, body = Storm.new(), entity; return end
	end
end
function Storm.fight(): Fight?
	find()
	return live
end
function Storm.here(at: Vector3): Sample?
	if Vector3.new(at.X - court.X, 0, at.Z - court.Z).Magnitude > EDGE then return nil end
	find()
	if not live then return nil end
	local he = body.Root.Position
	live.Aloft = ramp(he.Y - court.Y, LOW, HIGH - LOW)
	local stroke = 0.5 + 0.5 * math.sin(os.clock() * 2 * math.pi / Storm.Beat) -- as fast as his wings, not in step with them
	return Storm.sample(live, he, live.Aloft, at, workspace:GetServerTimeNow(), stroke)
end
return Storm
