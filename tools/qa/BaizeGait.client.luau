--!nonstrict
-- Unmapped Studio-only client half of tools/qa/BaizeGait.server.luau. Baize's legs are posed on this client (the clips
-- BossAnimations plays, or BossBones when none plays), so his paws are measured here. On the server's "Begin" it holds the
-- camera beside him and samples his four toe bones every rendered frame, tagged with the stage the server names in
-- ReplicatedStorage attribute BaizeGaitQA_Stage; on "Finish" it reports per stage:
--   paws   per toe bone, its plants: runs of frames in which the toe stands within `band` studs of its own resting
--          clearance (the idle stage's median). Ends of each run are dropped, as FootPlants does. Per plant: slide (ground-
--          plane distance from first to last kept frame), drift (largest distance from the first), sink (drop below its resting
--          height) and clearMin (lowest clearance over the terrain; below 0 is inside it). Body motion is not required, so
--          this also reads the turn in place and the pounce's standing frames.
--   fore, hind  FootPlants.summarize over the fore pair (L/R_ForeToes) and the hind pair (L/R_HindToes), walk and run only,
--          each paw planted on its own within `band` of its resting clearance (FootPlants' contact), as in paws.
--   clips  how many sampled frames each playing track was seen at weight 0.3 or more, named by its
--          AsuraBossAnimation_<key> attribute (BossAnimationRules.resolve's override ids).
--   pounce plants before the root first anchors (the take-off) and after it last lets go (the landing).
--   feed   walk, run and turn: how his root reaches this client (share of rendered frames in which it moved at all, median
--          and p90 seconds between moves) and the gait speed two estimators read from those same frames: the per-frame one
--          BossAnimations used before 11 Dec 2026 (legacy) and GaitVelocity, when the place has it (p10/median/p90).
--   pivot  the four paws' centroid in the root's frame over the idle stage (studs; +z ahead): the point a turn in place
--          keeps the paws on, against the root the server turns him about.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local player = Players.LocalPlayer
local event = RS:WaitForChild("BaizeGaitQA", 120)
if not event or not Run:IsStudio() then return end

local TOES = { "L_ForeToes", "R_ForeToes", "L_HindToes", "R_HindToes" }
local PAW_OF = { L_ForeToes = "L_ForePaw", R_ForeToes = "R_ForePaw", L_HindToes = "L_HindPaw", R_HindToes = "R_HindPaw" }
local MIN_FRAMES = 3 -- frames a plant keeps after its ends are dropped
local MIN_RUN_WEIGHT = 0.99
local MAX_SECONDS = 300

local function findBoss(key)
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and (d:GetAttribute("AsuraLookKey") == key or d:GetAttribute("AsuraEncounter") == key)
			and d:FindFirstChildOfClass("Humanoid") then return d end
	end
	return nil
end
local function round(v, places)
	if v == nil then return nil end
	local m = 10 ^ (places or 3)
	return math.round(v * m) / m
end
local function quantile(list, q)
	if #list == 0 then return nil end
	local copy = table.clone(list)
	table.sort(copy)
	return copy[math.clamp(math.ceil(q * #copy), 1, #copy)]
end
local function flatDist(ax, az, bx, bz) return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) end

local sampling = false
local finishRequested = false

local function sample(args)
	local scale = (args and args.scale) or 1
	local bossKey = (args and args.boss) or "VenerableBaize"
	local band = tonumber(RS:GetAttribute("BaizeGaitQA_ContactBand")) or 0.15 * scale
	local model
	local deadline = os.clock() + 20
	repeat model = findBoss(bossKey); if not model then task.wait(0.25) end until model or os.clock() > deadline
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local bones, found, missing = {}, {}, {}
	-- the phase-2 skin replaces the bones (take 8: P1's detached bones read no ground, so P2 never showed a plant)
	local function findBones()
		table.clear(found); table.clear(missing)
		if model then
			for _, d in model:GetDescendants() do
				if d:IsA("Bone") and not d:FindFirstAncestor("AsuraBossSkinStaged") then found[d.Name] = d end -- not the hidden next form
			end
		end
		for i, name in TOES do
			local b = found[name] or found[PAW_OF[name]] -- the paw bone if the toe bone is missing
			if not found[name] then table.insert(missing, name) end
			bones[i] = b
		end
	end
	findBones()
	if not (root and bones[1] and bones[2] and bones[3] and bones[4]) then
		event:FireServer("Report", { bones = false, foundModel = model ~= nil, missing = missing })
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local skip = { model }
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	params.FilterDescendantsInstances = skip
	local function clearance(pos)
		local hit = workspace:Raycast(pos + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
		return if hit then pos.Y - hit.Position.Y else nil
	end

	-- The camera beside him, on his +Z side (the server walks him along +X), low enough to see the paws. The title
	-- screen's GUI and the player list are hidden while sampling and restored after, as in the Titan's harness.
	local camera = workspace.CurrentCamera
	local savedType = camera.CameraType
	local hidden = {}
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if gui then
		for _, g in gui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled then g.Enabled = false; table.insert(hidden, g) end
		end
	end
	local StarterGui = game:GetService("StarterGui")
	local listShown = StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
	Run:BindToRenderStep("BaizeGaitQACamera", Enum.RenderPriority.Last.Value + 1, function()
		camera.CameraType = Enum.CameraType.Scriptable
		local at = root.Position
		local dist = RS:GetAttribute("BaizeGaitQA_CamDist") or 30
		local height = RS:GetAttribute("BaizeGaitQA_CamHeight") or 5
		camera.CFrame = CFrame.lookAt(at + Vector3.new(0, height, dist), at - Vector3.new(0, 1, 0))
	end)

	-- clip ids -> keys, from the model's AsuraBossAnimation_<key> attributes (rebuilt now and then: a phase can add some)
	local ids = {}
	local function mapIds()
		for name, value in model:GetAttributes() do
			local key = string.match(name, "^AsuraBossAnimation_(.+)$")
			if key and type(value) == "string" then ids[value] = key end
		end
	end
	mapIds()
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local function trackKey(track)
		local okId, id = pcall(function() return track.Animation.AnimationId end)
		if okId and type(id) == "string" and id ~= "" then return ids[id] or id end
		return string.format("track(length %.2f)", track.Length)
	end

	local frames = {}
	local pounceCurve, curveLast = {}, -1
	local clips, playing = {}, {} -- [stage][key] = sampled frames
	local takeover = {} -- [stage][key] = seconds from the stage start until the clip carries the body (weight >= 0.9, time moving)
	local stageTimes, lastStage, stageStart = {}, nil, os.clock()
	local t0 = os.clock()
	local n = 0
	sampling = true
	while not finishRequested and os.clock() - t0 < MAX_SECONDS and model.Parent do
		Run.RenderStepped:Wait()
		n += 1
		local label = RS:GetAttribute("BaizeGaitQA_Stage")
		if label ~= lastStage then
			table.insert(stageTimes, { label or "none", math.round(workspace:GetServerTimeNow() * 1000) / 1000, round(os.clock() - t0, 2) })
			lastStage, stageStart = label, os.clock()
		end
		if type(label) ~= "string" then continue end
		if not (bones[1] and bones[1]:IsDescendantOf(model)) then findBones() end -- the old form's skin went
		if not (bones[1] and bones[2] and bones[3] and bones[4]) then continue end -- between skins
		local body = root.Position
		local v = root.AssemblyLinearVelocity
		local _, yaw = root.CFrame:ToOrientation()
		local f = { t = os.clock(), s = label, bx = body.X, by = body.Y, bz = body.Z, yaw = yaw, cf = root.CFrame, anch = root.Anchored,
			air = root.Anchored or math.abs(v.Y) > 12, attack = model:GetAttribute("AsuraBossAttack") ~= nil, p = {},
			runWeight = if label == "run" then 0 else nil }
		if label == "run" and animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				if string.find(trackKey(track), "RunForward", 1, true) then
					f.runWeight = math.max(f.runWeight, track.WeightCurrent)
				end
			end
		end
		for i, b in bones do
			local pos = b.TransformedWorldCFrame.Position
			f.p[i] = { x = pos.X, y = pos.Y, z = pos.Z, c = clearance(pos) }
		end
		if label == "idle" and found.Root then f.rb = found.Root.TransformedWorldCFrame.Position end
		table.insert(frames, f)
		if label == "pounce" and animator then
			local now = workspace:GetServerTimeNow()
			if now - curveLast >= 1 / 30 then
				curveLast = now
				local tp, w = nil, nil
				for _, track in animator:GetPlayingAnimationTracks() do
					if string.find(trackKey(track), "MeteorPounce", 1, true) then tp, w = track.TimePosition, track.WeightCurrent end
				end
				table.insert(pounceCurve, { math.round(now * 1000) / 1000, if tp then round(tp, 3) else nil, if w then round(w, 2) else nil })
			end
		end
		if n % 3 == 0 then
			if n % 30 == 0 then mapIds() end
			clips[label] = clips[label] or {}
			if animator then
				for _, track in animator:GetPlayingAnimationTracks() do
					if track.WeightCurrent >= 0.3 then
						local key = trackKey(track)
						clips[label][key] = (clips[label][key] or 0) + 1
						if track.WeightCurrent >= 0.9 and track.TimePosition > 0.05 then
							takeover[label] = takeover[label] or {}
							takeover[label][key] = takeover[label][key] or round(os.clock() - stageStart, 2)
						end
					end
				end
			end
			local attr = model:GetAttribute("AsuraAnimationPlaying")
			if type(attr) == "string" then
				playing[label] = playing[label] or {}
				playing[label][attr] = (playing[label][attr] or 0) + 1
			end
		end
	end
	sampling = false
	local elapsed = os.clock() - t0
	Run:UnbindFromRenderStep("BaizeGaitQACamera")
	camera.CameraType = savedType
	for _, g in hidden do if g.Parent then g.Enabled = true end end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, listShown)

	-- Resting clearance per toe: the idle stage's median, the contact baseline.
	local baseline = {}
	for i, name in TOES do
		local list = {}
		for _, f in frames do if f.s == "idle" and f.p[i].c then table.insert(list, f.p[i].c) end end
		baseline[name] = round(quantile(list, 0.5), 3)
	end
	-- phase 2 has its own skin and toe heights (take 7: against phase 1's baseline no P2 paw ever read planted)
	local baseline2 = {}
	for i, name in TOES do
		local list = {}
		for _, f in frames do if f.s == "idle2" and f.p[i].c then table.insert(list, f.p[i].c) end end
		if #list > 0 then baseline2[name] = round(quantile(list, 0.5), 3) end
	end

	-- Contiguous segments of one stage, so no plant spans two stages.
	local segments = {}
	local blendDropped = 0
	for i, f in frames do
		if f.runWeight and f.runWeight < MIN_RUN_WEIGHT then blendDropped += 1 end
		local seg = segments[#segments]
		if not seg or seg.label ~= f.s then
			seg = { label = f.s, from = i, to = i }
			table.insert(segments, seg)
		end
		seg.to = i
	end

	local function plantsOf(seg, i)
		local out = {}
		local p2 = seg.label == "pounce2" or seg.label == "idle2b" or seg.label == "turn3" or seg.label == "turn4" or seg.label == "attack2"
		local base = (p2 and baseline2[TOES[i]]) or baseline[TOES[i]] or 0
		local run = {}
		local function close()
			if #run - 2 >= MIN_FRAMES then
				local first, last = frames[run[2]], frames[run[#run - 1]]
				local p0, pz = first.p[i], last.p[i]
				local drift, low, clearMin, body = 0, p0.y, math.huge, 0
				for k = 2, #run - 1 do
					local fr = frames[run[k]]
					local p = fr.p[i]
					drift = math.max(drift, flatDist(p.x, p.z, p0.x, p0.z))
					low = math.min(low, p.y)
					if p.c then clearMin = math.min(clearMin, p.c) end
					if k > 2 then
						local pr = frames[run[k - 1]]
						body += flatDist(fr.bx, fr.bz, pr.bx, pr.bz)
					end
				end
				-- along: the slide's signed share of the body's own move over the plant (+ the paw went with the body,
				-- - against it): a steady sign across plants is a clip rate that does not match the gait speed
				local bdx, bdz = last.bx - first.bx, last.bz - first.bz
				local bodyNet = math.sqrt(bdx * bdx + bdz * bdz)
				table.insert(out, { toe = TOES[i], first = run[2], last = run[#run - 1], frames = #run - 2,
					-- sink: how far the paw goes below its own resting clearance. Measured from the plant's first frame it
					-- read the end of the descent through the contact band as sink (0.19 to 0.24 against a true 0.03, 11 Dec)
					slide = flatDist(pz.x, pz.z, p0.x, p0.z), drift = drift,
					sink = if clearMin < math.huge then math.max(0, base - clearMin) else p0.y - low,
					clearMin = if clearMin < math.huge then clearMin else nil, body = body,
					along = if bodyNet > 0.05 then ((pz.x - p0.x) * bdx + (pz.z - p0.z) * bdz) / (bodyNet * bodyNet) else nil })
			end
			run = {}
		end
		for k = seg.from, seg.to do
			local f = frames[k]
			local c = f.p[i].c
			if (f.runWeight == nil or f.runWeight >= MIN_RUN_WEIGHT) and c ~= nil and c <= base + band then
				table.insert(run, k)
			else
				close()
			end
		end
		close()
		return out
	end

	-- one paw's plants -> summary; and the worst paw of a set
	local function summarize(list)
		local slides, drifts, sink, clearMin, alongs = {}, {}, nil, nil, {}
		local worst = nil -- with 4-8 plants a paw, p90 is the worst plant: say when it was, so a blend or a stop can be told from a cycle
		for _, p in list do
			if not worst or p.slide > worst.slide then worst = p end
			if p.along then table.insert(alongs, p.along) end
			table.insert(slides, p.slide)
			table.insert(drifts, p.drift)
			sink = if sink then math.max(sink, p.sink) else p.sink
			if p.clearMin then clearMin = if clearMin then math.min(clearMin, p.clearMin) else p.clearMin end
		end
		return { plants = #list, slideMedian = round(quantile(slides, 0.5)), slideP90 = round(quantile(slides, 0.9)),
			slideMax = round(quantile(slides, 1)), driftP90 = round(quantile(drifts, 0.9)), sinkMax = round(sink), clearMin = round(clearMin),
			alongMedian = if #alongs > 0 then round(quantile(alongs, 0.5), 3) else nil,
			-- at/to: seconds from the first sampled frame, the clock "stage times" uses; body: the root's own move over the plant
			worstPlant = if worst then { at = round(frames[worst.first].t - t0), to = round(frames[worst.last].t - t0),
				slide = round(worst.slide), body = round(worst.body) } else nil }
	end
	local function worstOf(byToe)
		local w = { plants = 0 }
		for toe, s in byToe do
			w.plants += s.plants or 0
			if s.slideP90 and (not w.slideP90 or s.slideP90 > w.slideP90) then w.slideP90, w.slidePaw = s.slideP90, toe end
			if s.slideMax and (not w.slideMax or s.slideMax > w.slideMax) then w.slideMax = s.slideMax end
			if s.driftP90 and (not w.driftP90 or s.driftP90 > w.driftP90) then w.driftP90 = s.driftP90 end
			if s.sinkMax and (not w.sinkMax or s.sinkMax > w.sinkMax) then w.sinkMax, w.sinkPaw = s.sinkMax, toe end
			if s.clearMin and (not w.clearMin or s.clearMin < w.clearMin) then w.clearMin = s.clearMin end
		end
		return w
	end

	local plantsModule = RS:FindFirstChild("QA_FootPlants")
	local FootPlants = plantsModule and require(plantsModule)
	local stages = {}
	local byLabel = {}
	for _, seg in segments do
		byLabel[seg.label] = byLabel[seg.label] or {}
		table.insert(byLabel[seg.label], seg)
	end
	for label, segs in byLabel do
		local all = { {}, {}, {}, {} }
		local count, seconds, travel = 0, 0, 0
		for _, seg in segs do
			for i = 1, 4 do
				for _, p in plantsOf(seg, i) do table.insert(all[i], p) end
			end
			count += seg.to - seg.from + 1
			seconds += frames[seg.to].t - frames[seg.from].t
			for k = seg.from + 1, seg.to do
				travel += flatDist(frames[k].bx, frames[k].bz, frames[k - 1].bx, frames[k - 1].bz)
			end
		end
		local paws = {}
		for i, name in TOES do paws[name] = summarize(all[i]) end
		local s = { frames = count, seconds = round(seconds, 2), fps = if seconds > 0 then math.round(count / seconds) else 0,
			travel = round(travel, 2), paws = paws, worst = worstOf(paws), clips = clips[label] or {}, playing = playing[label] or {}, takeover = takeover[label],
			blendDropped = if label == "run" then blendDropped else nil }
		if FootPlants and (label == "walk" or label == "run" or label == "walk2") then
			for _, pair in { { "fore", 1, 2 }, { "hind", 3, 4 } } do
				local list = {}
				for _, seg in segs do
					for k = seg.from, seg.to do
						local f = frames[k]
						if f.runWeight and f.runWeight < MIN_RUN_WEIGHT then continue end
						local l, r = f.p[pair[2]], f.p[pair[3]]
						table.insert(list, { t = f.t, bx = f.bx, bz = f.bz, L = l, R = r, attack = f.attack, air = f.air, v = 0 })
					end
				end
				local contact = { L = (baseline[TOES[pair[2]]] or 0) + band, R = (baseline[TOES[pair[3]]] or 0) + band }
				local summary = FootPlants.summarize(list, contact)
				summary.feet = nil
				s[pair[1]] = summary
			end
		end
		if label == "pounce" or label == "pounce2" then
			local seg = segs[1]
			local firstAnch, lastAnch, leftAt = nil, nil, nil
			local f0 = frames[seg.from]
			for k = seg.from, seg.to do
				local f = frames[k]
				if f.anch then firstAnch = firstAnch or k; lastAnch = k end
				if not leftAt and flatDist(f.bx, f.bz, f0.bx, f0.bz) > 0.2 then leftAt = f.t - f0.t end
			end
			-- the landing ends when the attack does: a walk the AI starts after it is its own motion (take 4: an Alert walk
			-- 2.6 s after touchdown read as a 5-stud landing slide)
			local attackEnd = nil
			if lastAnch then for k = lastAnch, seg.to do if not frames[k].attack then attackEnd = k; break end end end
			local before, after, off = { {}, {}, {}, {} }, { {}, {}, {}, {} }, { {}, {}, {}, {} }
			for i = 1, 4 do
				for _, p in plantsOf(seg, i) do
					if firstAnch and p.last < firstAnch then table.insert(before[i], p)
					elseif lastAnch and p.first > lastAnch and (not attackEnd or p.last < attackEnd) then table.insert(after[i], p)
					elseif attackEnd and p.last >= attackEnd then table.insert(off[i], p) end
				end
			end
			local b, a, o = {}, {}, {}
			for i, name in TOES do b[name] = summarize(before[i]); a[name] = summarize(after[i]); o[name] = summarize(off[i]) end
			s.pounce = { before = worstOf(b), after = worstOf(a), afterAttack = worstOf(o), beforePaws = b, afterPaws = a,
				attackEndsAt = if attackEnd then round(frames[attackEnd].t - t0, 2) else nil,
				rootLeftAfter = round(leftAt, 2), anchoredSeconds = if firstAnch then round(frames[lastAnch].t - frames[firstAnch].t, 2) else 0 }
		end
		stages[label] = s
	end

	-- feed: replay both gait estimators over the root positions this client rendered, stage by stage
	local controllers = player:FindFirstChild("PlayerScripts") and player.PlayerScripts:FindFirstChild("Controllers", true)
	local gvModule = controllers and controllers:FindFirstChild("GaitVelocity")
	local GaitVelocity = gvModule and require(gvModule)
	local function legacyStep(g, clock, at)
		local dt = clock - (g.At or clock)
		if g.Last and dt > 0 then
			local raw = (at - g.Last) / dt
			local v = Vector3.new(raw.X, 0, raw.Z)
			if v.Magnitude < 60 then g.Velocity = g.Velocity:Lerp(v, math.clamp(dt * 12, 0, 1)) end
		end
		g.Last, g.At = at, clock
	end
	local feed = {}
	for _, label in { "walk", "run", "turn" } do
		local list = {}
		for _, f in frames do if f.s == label then table.insert(list, f) end end
		if #list > 10 then
			local moved, gaps, lastMove = 0, {}, nil
			local old, new = { Velocity = Vector3.zero }, { Velocity = Vector3.zero }
			local oldV, newV = {}, {}
			for k, f in list do
				local at = Vector3.new(f.bx, f.by, f.bz)
				if k > 1 and flatDist(f.bx, f.bz, list[k - 1].bx, list[k - 1].bz) > 1e-3 then
					moved += 1
					if lastMove then table.insert(gaps, f.t - lastMove) end
					lastMove = f.t
				end
				legacyStep(old, f.t, at)
				if GaitVelocity then GaitVelocity.step(new, f.t, at, f.yaw, 60) end
				if f.t - list[1].t > 1 then -- settled
					table.insert(oldV, old.Velocity.Magnitude)
					if GaitVelocity then table.insert(newV, new.Velocity.Magnitude) end
				end
			end
			local function q3(v) return { round(quantile(v, 0.1), 2), round(quantile(v, 0.5), 2), round(quantile(v, 0.9), 2) } end
			feed[label] = { frames = #list, movedShare = round(moved / (#list - 1), 3), gapMedian = round(quantile(gaps, 0.5), 3),
				gapP90 = round(quantile(gaps, 0.9), 3), legacy = q3(oldV), gaitVelocity = if GaitVelocity then q3(newV) else nil }
		end
	end
	-- pivot: the paws' centroid in the root's frame over idle
	local px, pz, pn = 0, 0, 0
	for _, f in frames do
		if f.s == "idle" then
			for i = 1, 4 do
				local l = f.cf:PointToObjectSpace(Vector3.new(f.p[i].x, f.p[i].y, f.p[i].z))
				px += l.X; pz -= l.Z; pn += 1
			end
		end
	end
	local pivot = if pn > 0 then { x = round(px / pn, 2), z = round(pz / pn, 2) } else nil
	-- idlePaws: each toe's mean idle position in the root's frame (studs, +z ahead), and rootBone the same for the rig's
	-- Root bone: fitted against the clip's idle footing they give studs per rig unit and the clip's turn pivot
	local idlePaws, rootBone = {}, nil
	for i, name in TOES do
		local sx, sz, sn = 0, 0, 0
		for _, f in frames do
			if f.s == "idle" then
				local l = f.cf:PointToObjectSpace(Vector3.new(f.p[i].x, f.p[i].y, f.p[i].z))
				sx += l.X; sz -= l.Z; sn += 1
			end
		end
		if sn > 0 then idlePaws[name] = { x = round(sx / sn, 3), z = round(sz / sn, 3) } end
	end
	local rx, ry, rz, rn = 0, 0, 0, 0
	for _, f in frames do
		if f.rb then
			local l = f.cf:PointToObjectSpace(f.rb)
			rx += l.X; ry += l.Y; rz -= l.Z; rn += 1
		end
	end
	if rn > 0 then rootBone = { x = round(rx / rn, 3), y = round(ry / rn, 3), z = round(rz / rn, 3), scale = round(model:GetScale(), 3) } end

	event:FireServer("Report", {
		bones = true, found = (function()
			local names = {}
			for _, name in TOES do if found[name] then table.insert(names, name) end end
			return names
		end)(), missing = missing, frames = #frames, fps = if elapsed > 0 then math.round(n / elapsed) else 0,
		baseline = baseline, baseline2 = baseline2, band = round(band, 3), stages = stages, stageTimes = stageTimes, feed = feed, pivot = pivot, idlePaws = idlePaws, rootBone = rootBone, pounceCurve = pounceCurve,
	})
end

event.OnClientEvent:Connect(function(op, arg)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if op == "Hold" then
		if character and root then
			character:PivotTo(arg)
			root.Anchored = true
		end
	elseif op == "Release" then
		if root then root.Anchored = false end
	elseif op == "Begin" then
		if not sampling then
			finishRequested = false
			task.spawn(sample, arg)
		end
	elseif op == "Finish" then
		finishRequested = true
	elseif op == "Fps" then
		task.spawn(function()
			local n, t0 = 0, os.clock()
			while os.clock() - t0 < 2 do Run.RenderStepped:Wait(); n += 1 end
			event:FireServer("Fps", math.round(n / (os.clock() - t0)))
		end)
	end
end)
local deadline = os.clock() + 180
repeat task.wait(0.2) until player:GetAttribute("AsuraClientReady") or os.clock() > deadline
event:FireServer("Ready")
