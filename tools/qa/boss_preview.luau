--!nonstrict
-- Studio-only client playback proof for published boss clips. Never shipped, never mapped.
-- Runs in the Client datamodel of a Play session after tools/qa/BossProbe.server.luau has spawned and held the boss.
-- Usage:
--   1. Run this file in the Client datamodel; it stores its handle in _G.SP and returns SP.
--   2. Load published IDs from PUBLISHED_JSON by passing the file text to SP.loadPublished(jsonText)
--      (Studio Luau cannot read repo files; the caller supplies the JSON text from PUBLISHED_JSON).
--   3. Load expected solver frames into EXPECTED[clip] via SP.loadExpected(clip, jsonText) or
--      SP.loadExpectedAll(jsonText), each clip holding [ [t, { part: [x,y,z,R00..R22] }], ... ].
--   4. Call SP.clone(), SP.calibrate(), then SP.measure(clip), SP.run(list), or SP.shot(clip, t).
-- Parameters (top of file):
--   LOOK:           AsuraLookKey attribute matched on the live boss model.
--   PUBLISHED_JSON: repo-relative path to the boss's published.json manifest (caller loads its text).
--   PUBLISHED:      map of clip name -> { id = "rbxassetid://...", keyframes, length, slot }.
--   EXPECTED:       map of clip name -> list of [t, { part: [x,y,z,R00..R22] }] solver frames.
-- Never saves the place, never uploads assets, and never publishes.

local LOOK = "GrandmasterShen"
local PUBLISHED_JSON = "assets/animations/opening_cast/shen/published.json"
local PUBLISHED: { [string]: { id: string, keyframes: number?, length: number?, slot: string? } } = {}
local EXPECTED: { [string]: { any } } = {}

local CLONE_NAME = "BossPreviewClone"
local CAM_STEP = "BossPreviewCam"

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local lp = Players.LocalPlayer
local cam = workspace.CurrentCamera

local SP = _G.SP or {}
_G.SP = SP
SP.look = LOOK
SP.publishedPath = PUBLISHED_JSON
SP.published = PUBLISHED
SP.expected = EXPECTED
SP.results = SP.results or {}

local function fmt5(x: number): string
	local s = string.format("%.5f", x)
	return if s == "-0.00000" then "0.00000" else s
end

-- Populate PUBLISHED from the caller-supplied contents of PUBLISHED_JSON.
function SP.loadPublished(jsonText: string): number
	local decoded = Http:JSONDecode(jsonText)
	table.clear(PUBLISHED)
	local count = 0
	if type(decoded) == "table" then
		for clip, entry in decoded do
			if type(clip) == "string" and type(entry) == "table" then
				PUBLISHED[clip] = entry
				count += 1
			end
		end
	end
	return count
end

-- Populate EXPECTED[clip] from the caller-supplied JSON frame list [ [t, {part: [12 numbers]}], ... ].
function SP.loadExpected(clip: string, jsonText: string): number
	local decoded = Http:JSONDecode(jsonText)
	if type(decoded) ~= "table" then
		error("expected frame list for " .. tostring(clip))
	end
	EXPECTED[clip] = decoded
	return #decoded
end

-- Populate EXPECTED from a caller-supplied JSON map { clip: [ [t, {part: [12 numbers]}], ... ] }.
function SP.loadExpectedAll(jsonText: string): number
	local decoded = Http:JSONDecode(jsonText)
	local count = 0
	if type(decoded) == "table" then
		for clip, rows in decoded do
			if type(clip) == "string" and type(rows) == "table" then
				EXPECTED[clip] = rows
				count += 1
			end
		end
	end
	return count
end

function SP.assetId(clip: string): string?
	local entry = PUBLISHED[clip]
	if type(entry) == "table" and type(entry.id) == "string" and entry.id ~= "" then
		return entry.id
	end
	return nil
end

function SP.boss()
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("AsuraLookKey") == LOOK
			and d:FindFirstChild("AsuraBossSkin")
			and d.Name ~= CLONE_NAME and d.Name ~= "BossReelClone" then
			return d
		end
	end
	return nil
end

function SP.hide(model, on)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = if on then 1 else 0
		elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Light") or d:IsA("BillboardGui") then
			if on and d.Enabled then
				d:SetAttribute("SPOff", true)
				d.Enabled = false
			elseif not on and d:GetAttribute("SPOff") then
				d:SetAttribute("SPOff", nil)
				d.Enabled = true
			end
		end
	end
end

local function path(inst, root)
	local parts = {}
	while inst and inst ~= root do
		table.insert(parts, 1, inst.Name)
		inst = inst.Parent
	end
	return parts
end

local function find(root, parts)
	local cur = root
	for _, n in parts do
		cur = cur and cur:FindFirstChild(n)
		if not cur then return nil end
	end
	return cur
end

function SP.compare(live, c)
	local nAtt, nDiff, maxd, nSize, maxs = 0, 0, 0, 0, 0
	for _, d in live:GetDescendants() do
		if d:IsA("Attachment") and not d:IsDescendantOf(live.AsuraBossSkin) then
			local twin = find(c, path(d, live))
			if twin then
				nAtt += 1
				local dd = (twin.CFrame.Position - d.CFrame.Position).Magnitude + (twin.CFrame.LookVector - d.CFrame.LookVector).Magnitude
				if dd > 1e-4 then
					nDiff += 1
					maxd = math.max(maxd, dd)
				end
			end
		elseif d:IsA("BasePart") and d.Parent == live then
			local twin = c:FindFirstChild(d.Name)
			if twin then
				local ds = (twin.Size - d.Size).Magnitude
				if ds > 1e-4 then
					nSize += 1
					maxs = math.max(maxs, ds)
				end
			end
		end
	end
	return string.format("attachments %d differ %d (max %.4f); limb sizes differ %d (max %.4f)", nAtt, nDiff, maxd, nSize, maxs)
end

function SP.clone(groundY)
	local b = SP.boss()
	if not b then return "no boss" end
	b.Archivable = true
	local old = workspace:FindFirstChild(CLONE_NAME)
	if old then old:Destroy() end
	local c = b:Clone()
	c.Name = CLONE_NAME
	for _, d in c:GetDescendants() do
		if d:IsA("LocalScript") or d:IsA("Script") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
	local root = c:FindFirstChild("HumanoidRootPart")
	local hum = c:FindFirstChildOfClass("Humanoid")
	hum.AutomaticScalingEnabled = false
	local base = b.HumanoidRootPart.CFrame
	base = CFrame.new(base.Position.X, groundY or base.Position.Y, base.Position.Z) * CFrame.Angles(0, select(2, base:ToEulerAnglesYXZ()), 0)
	root.Anchored = true
	c:PivotTo(c:GetPivot() * (root.CFrame:Inverse() * base))
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	for _, t in animator:GetPlayingAnimationTracks() do t:Stop(0) end
	c.Parent = workspace
	for _ = 1, 3 do RunService.Heartbeat:Wait() end
	local after = SP.compare(b, c)
	for _, d in b:GetDescendants() do
		if d:IsA("Attachment") and not d:IsDescendantOf(b.AsuraBossSkin) then
			local twin = find(c, path(d, b))
			if twin then twin.CFrame = d.CFrame end
		elseif d:IsA("BasePart") and d.Parent == b then
			local twin = c:FindFirstChild(d.Name)
			if twin and (twin.Size - d.Size).Magnitude > 1e-4 then twin.Size = d.Size end
		end
	end
	SP.hide(b, true)
	SP.c, SP.root, SP.animator, SP.base, SP.scale, SP.live = c, root, animator, base, c:GetScale(), b
	return string.format("clone scale %.3f skin %s | rig vs live after parenting: %s", SP.scale, tostring(c.AsuraBossSkin:GetAttribute("Template")), after)
end

function SP.calibrate()
	for _, t in SP.animator:GetPlayingAnimationTracks() do t:Stop(0) end
	for _, d in SP.c:GetDescendants() do
		if d:IsA("AnimationConstraint") or d:IsA("Motor6D") then d.Transform = CFrame.identity end
	end
	for _ = 1, 4 do RunService.Heartbeat:Wait() end
	local rc = SP.root.CFrame
	SP.rest = {}
	for _, p in SP.c:GetChildren() do
		if p:IsA("BasePart") then
			local cf = rc:ToObjectSpace(p.CFrame)
			SP.rest[p.Name] = CFrame.new(cf.Position / SP.scale) * cf.Rotation
		end
	end
	local function at(limb)
		local part = SP.c:FindFirstChild(limb)
		local con = part and part:FindFirstChild(if limb == "Glaive" then "Glaive" else "RightShoulder")
		if not con then return "-" end
		local p = rc:PointToObjectSpace(con.Attachment1.WorldPosition) / SP.scale
		return string.format("(%.3f %.3f %.3f)", p.X, p.Y, p.Z)
	end
	return "rest taken; RightShoulder pivot " .. at("RightUpperArm") .. ", Glaive pivot " .. at("Glaive")
end

local function angle(a, b)
	local c = (a[1]*b[1] + a[2]*b[2] + a[3]*b[3] + a[4]*b[4] + a[5]*b[5] + a[6]*b[6] + a[7]*b[7] + a[8]*b[8] + a[9]*b[9] - 1) / 2
	return math.deg(math.acos(math.clamp(c, -1, 1)))
end

function SP.measure(clip)
	local id = SP.assetId(clip)
	if not id then
		local msg = clip .. ": no published id"
		SP.results[clip] = msg
		print(msg)
		return msg
	end
	local exp = EXPECTED[clip]
	if type(exp) ~= "table" or #exp == 0 then
		local msg = clip .. ": no expected data"
		SP.results[clip] = msg
		print(msg)
		return msg
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local tr = SP.animator:LoadAnimation(anim)
	tr.Priority = Enum.AnimationPriority.Action4
	tr.Looped = false
	tr:Play(0, 1, 0)
	local t0 = os.clock()
	while tr.Length <= 0 and os.clock() - t0 < 5 do task.wait() end
	local len = tr.Length
	RunService.Heartbeat:Wait(); RunService.Heartbeat:Wait()

	local worst, rot = {}, {}
	local s = SP.scale
	local overallWorst, overallTime, overallPart = -1, 0, "none"
	for _, row in exp do
		local frameTime = row[1]
		tr.TimePosition = math.min(frameTime, math.max(0, len - 0.0005))
		RunService.Heartbeat:Wait(); RunService.Heartbeat:Wait()
		local rc = SP.root.CFrame
		for p, e in row[2] do
			local part = SP.c:FindFirstChild(p)
			local rest = SP.rest[p]
			if part and rest then
				local cf = rc:ToObjectSpace(part.CFrame)
				cf = CFrame.new(cf.Position / s) * cf.Rotation
				local W = CFrame.new(e[1], e[2], e[3], e[4], e[5], e[6], e[7], e[8], e[9], e[10], e[11], e[12])
				local want = W * rest
				local d = (cf.Position - want.Position).Magnitude
				if p == "Glaive" then
					local cols = { cf.RightVector, cf.UpVector, -cf.LookVector }
					local wcols = { want.RightVector, want.UpVector, -want.LookVector }
					for k = 1, 3 do
						for _, sg in { 2.5, -2.5 } do
							d = math.max(d, ((cf.Position + cols[k] * sg) - (want.Position + wcols[k] * sg)).Magnitude)
						end
					end
				end
				local _, _, _, a00, a01, a02, a10, a11, a12, a20, a21, a22 = cf:GetComponents()
				local _, _, _, b00, b01, b02, b10, b11, b12, b20, b21, b22 = want:GetComponents()
				local ang = angle({ a00, a01, a02, a10, a11, a12, a20, a21, a22 }, { b00, b01, b02, b10, b11, b12, b20, b21, b22 })
				if not worst[p] or d > worst[p][1] then worst[p] = { d, frameTime } end
				if not rot[p] or ang > rot[p][1] then rot[p] = { ang, frameTime } end
				if d > overallWorst then
					overallWorst = d
					overallTime = frameTime
					overallPart = p
				end
			end
		end
	end
	tr:Stop(0)
	tr:Destroy()
	anim:Destroy()

	local parts = {}
	local order = { "RightHand", "LeftHand", "Glaive", "RightLowerArm", "LeftLowerArm", "UpperTorso", "LowerTorso", "Head", "RightFoot", "LeftFoot" }
	local extra = {}
	for p in worst do
		if not table.find(order, p) then table.insert(extra, p) end
	end
	table.sort(extra)
	for _, p in extra do table.insert(order, p) end
	for _, p in order do
		if worst[p] then
			table.insert(parts, string.format("%s %s at t=%s %.2fdeg", p, fmt5(worst[p][1]), fmt5(worst[p][2]), rot[p][1]))
		end
	end
	local worstVal = if overallWorst >= 0 then overallWorst else 0
	local line = string.format("%s worst %s at frame %s part %s", clip, fmt5(worstVal), fmt5(overallTime), overallPart)
	local detail = string.format("%s len %.3f/%.3f frames %d | %s", clip, len, exp[#exp][1], #exp, table.concat(parts, "; "))
	print(line)
	print(detail)
	SP.results[clip] = line
	return line
end

function SP.run(list)
	SP.progress = "running 0/" .. #list
	task.spawn(function()
		for i, n in list do
			local ok, res = pcall(SP.measure, n)
			if not ok then SP.results[n] = n .. ": ERR " .. tostring(res) end
			SP.progress = string.format("running %d/%d", i, #list)
		end
		SP.progress = "done " .. #list
	end)
	return "started"
end

SP.view = SP.view or { angle = 30, dist = 9, height = 1.0, lift = 0.3, follow = true }

function SP.camOn()
	if SP.camBound then return end
	SP.camBound = true
	SP.hiddenGuis = SP.hiddenGuis or {}
	for _, g in lp.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			g.Enabled = false
			table.insert(SP.hiddenGuis, g)
		end
	end
	RunService:BindToRenderStep(CAM_STEP, Enum.RenderPriority.Last.Value, function()
		if not SP.c or not SP.c.Parent then return end
		cam.CameraType = Enum.CameraType.Scriptable
		local v = SP.view
		local ut = SP.c:FindFirstChild("UpperTorso")
		local frame = if v.follow and ut then ut.CFrame else SP.base
		local look = frame.LookVector * Vector3.new(1, 0, 1)
		look = if look.Magnitude > 0.1 then look.Unit else SP.base.LookVector
		local right = look:Cross(Vector3.yAxis)
		local fp = v.focus and SP.c:FindFirstChild(v.focus)
		local focus = (if fp then fp.Position elseif ut then ut.Position else SP.base.Position) + Vector3.new(0, v.lift, 0)
		local a = math.rad(v.angle)
		local dir = look * math.cos(a) + right * math.sin(a)
		cam.CFrame = CFrame.lookAt(focus + dir * v.dist + Vector3.new(0, v.height, 0), focus)
		local me = lp.Character
		if me then
			for _, d in me:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 1 end
			end
		end
	end)
end

function SP.camOff()
	if SP.camBound then
		RunService:UnbindFromRenderStep(CAM_STEP)
		SP.camBound = false
	end
	cam.CameraType = Enum.CameraType.Custom
	for _, g in SP.hiddenGuis or {} do g.Enabled = true end
	SP.hiddenGuis = {}
	local me = lp.Character
	if me then
		for _, d in me:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 0 end
		end
	end
end

function SP.shot(clip, t)
	local clipId = SP.assetId(clip)
	if not clipId then return clip .. ": no published id" end
	SP.camOn()
	for _, tr in SP.animator:GetPlayingAnimationTracks() do tr:Stop(0) end
	local prefix = string.match(clip, "^(" .. LOOK .. "_P%d_)")
	local idleId = if prefix then SP.assetId(prefix .. "Idle") else nil
	if idleId then
		local ia = Instance.new("Animation")
		ia.AnimationId = idleId
		local idle = SP.animator:LoadAnimation(ia)
		idle.Priority, idle.Looped = Enum.AnimationPriority.Idle, true
		idle:Play(0)
		task.wait(1.0)
	end
	local a = Instance.new("Animation")
	a.AnimationId = clipId
	local tr = SP.animator:LoadAnimation(a)
	tr.Priority, tr.Looped = Enum.AnimationPriority.Action, false
	tr:Play(0.1, 1, 1)
	while tr.IsPlaying and tr.TimePosition < t do RunService.Heartbeat:Wait() end
	tr:AdjustSpeed(0)
	SP.held = tr
	return string.format("%s frozen at %.3f (asked %.3f) of %.3f", clip, tr.TimePosition, t, tr.Length)
end

return SP
