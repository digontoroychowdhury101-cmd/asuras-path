--!nonstrict
-- Studio QA, Play only (tools/qa/lake_six_take.py; LakeTrial.client hands the live controller the new light first). Holds the player's own
-- camera behind the player (CameraController's offset and pitch, as Voss's court film has it), freezes Anselm in one blow, draws the
-- game's own floor warnings and says where everything is on the picture. Workspace attributes:
--   LakePose  "blow": his sweep, or in his second form his rending arc, stopped just before it lands; "" as the game has him
--   LakeCam   "fight": the player's own camera; "near": 16 studs from him; "temple": the same height, from the middle of the ring to the temple; "hall": from the
--             temple's upper hall down to the lake (LakeHall says from where it is seen); "wall": behind the player at the wall; "" the game's
--   LakeWarn  "red": the game's warning of a cut, near (round him) and far on the water; "bone", "gold", "cold": the same bars in that colour
--   LakeHide  true: he is not drawn, for a second picture of the same moment: what differs between the two is his outline
--   LakeMark  any new value: LakeMarks gets, as shares of the picture, which points show the player (p) and his glaive (g), the box his
--             bones fill, his blade, the warnings. A ray meets a bent skin where it rested, never in the blow, so none is asked for his body
if not game:GetService("RunService"):IsStudio() then return end
local Run, Http = game:GetService("RunService"), game:GetService("HttpService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local folder = player.PlayerScripts:FindFirstChild("Controllers", true)
local lake = require(Shared.Overworld).shenLake()
local mid = Vector3.new(lake.Arena.Center.X, lake.StillTop, lake.Arena.Center.Z)
local stage = Vector3.new(lake.Gate.Inside.X, lake.StillTop, lake.Gate.Inside.Z)
local ahead = (mid - stage).Unit
local yaw = math.atan2(-ahead.X, -ahead.Z)
local BLOWS = { { "AbbotSweep", 0.96 }, { "RendingArc", 0.86 } }

local function him()
	local best
	for _, m in workspace:GetDescendants() do
		if m:IsA("Model") and m:GetAttribute("AsuraEncounter") == "GrandmasterShen" and m:FindFirstChildOfClass("Humanoid") then best = m end
	end
	return best
end

local relic = Vector3.new(lake.Relic.X, lake.Relic.Y, lake.Relic.Z)
local function follow(at, turn, pitch) -- CameraController's place behind a player who stands at `at`
	local facing = CFrame.fromEulerAnglesYXZ(math.rad(pitch or -12), turn, 0)
	return CFrame.new(at + Vector3.yAxis * 4.4 + facing:VectorToWorldSpace(Vector3.new(1.8, 0, 10.5))) * facing
end
local function toward(from, to) return math.atan2(from.X - to.X, from.Z - to.Z) end
-- What stands between two points and is drawn; nil when the way is free.
local function between(from, to)
	local through = RaycastParams.new()
	through.FilterType, through.IgnoreWater = Enum.RaycastFilterType.Exclude, true
	local skip = { player.Character, workspace.CurrentCamera }
	for _ = 1, 40 do
		through.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(from, to - from, through)
		if not hit then return nil end
		if hit.Instance:IsA("Terrain") or hit.Instance.Transparency < 0.9 then return hit end
		table.insert(skip, hit.Instance)
	end
	return nil
end
local hall = CFrame.lookAt(relic + Vector3.yAxis * 6, mid)
local onward = ((mid - relic) * Vector3.new(1, 0, 1)).Unit
local function findHall() -- from the altar forward to the last place with a floor: past the railing, which hides the lake from the altar (film 766)
	local out, flat, said = nil, ((mid - relic) * Vector3.new(1, 0, 1)).Unit, {}
	for forward = 0, 120, 2 do
		local eye = relic + flat * forward + Vector3.yAxis * 6
		local hit, floor = between(eye, mid + Vector3.yAxis * 3), between(eye, eye - Vector3.yAxis * 60)
		if forward % 10 == 0 then table.insert(said, `{forward}: {if hit then hit.Instance.Name .. " " .. hit.Distance // 1 else "SEEN"}, floor {if floor then floor.Distance // 1 else "none"}`) end
		if not floor or floor.Distance > 14 then break end
		out = eye
		if #said > 24 then break end
	end
	if out then hall = CFrame.lookAt(out, mid) end
	workspace:SetAttribute("LakeHall", `lens {hall.Position}, looks at {mid} | ` .. table.concat(said, " | "))
end
local CAMS = {
	fight = function() return follow(stage, yaw) end,
	round = function() return follow(stage, yaw + os.clock() * math.pi * 2 / 2.2) end, -- once round in the 2.2 s of one reading of the frame times: the mist changes with the lens
	temple = function() return follow(mid, toward(mid, relic), 4) end,
	near = function() -- 16 studs from him, past the player's side: can his face and hands be read (Orchestrator, 26 Dec)
		local spot = stage + ahead * 7.8 + Vector3.new(-ahead.Z, 0, ahead.X) * 4.5 -- LakeSix.server's SPOT
		local eye = spot + CFrame.Angles(0, math.rad(35), 0):VectorToWorldSpace((stage - spot).Unit) * 16
		return CFrame.lookAt(eye + Vector3.yAxis * 5.5, spot + Vector3.yAxis * 5)
	end,
	hall = function() -- at the terrace's front: reckoned on the temple's own mesh (ticket 781), the lake is hidden until 60 studs from the altar and all seen from 68. A
		-- drawn floor does not stop a ray, so findHall stops too early (film 777)
		local side = Vector3.new(-onward.Z, 0, onward.X) * (workspace:GetAttribute("LakeSide") or 0)
		return CFrame.lookAt(relic + onward * (workspace:GetAttribute("LakeAhead") or 74) + side + Vector3.yAxis * (workspace:GetAttribute("LakeUp") or 11.5), mid)
	end,
	wall = function()
		local root = player.Character and player.Character.PrimaryPart
		return root and follow(Vector3.new(root.Position.X, lake.StillTop, root.Position.Z), 0.5)
	end,
}
local hidden
Run:BindToRenderStep("QA_LakeHide", Enum.RenderPriority.Last.Value + 3, function()
	local boss = if workspace:GetAttribute("LakeHide") then hidden or him() else nil
	if boss == hidden and not boss then return end
	for _, p in (boss or hidden):GetDescendants() do if p:IsA("BasePart") then p.LocalTransparencyModifier = if boss then 1 else 0 end end
	hidden = boss
end)
Run:BindToRenderStep("QA_LakeSix", Enum.RenderPriority.Last.Value + 2, function()
	local make = CAMS[workspace:GetAttribute("LakeCam") or ""]
	local at = make and make()
	if not at then return end
	workspace.CurrentCamera.CFrame, workspace.CurrentCamera.FieldOfView = at, 70
end)
workspace:GetAttributeChangedSignal("LakeFindHall"):Connect(findHall)
-- The game fades whoever stands before ITS lens; nobody looks through that one now.
local Clearance = require(folder.CameraClearance)
local step = Clearance.step
Clearance.step = function(_, ...) return step({}, ...) end

local held
workspace:GetAttributeChangedSignal("LakePose"):Connect(function()
	if held then held:Stop(0); held:Destroy(); held = nil end
	-- the mist holds still with him, or it would count as his outline between the picture with him and the one without
	for _, e in if workspace:FindFirstChild("AsuraLakeLight") then workspace.AsuraLakeLight:GetDescendants() else {} do
		if e:IsA("ParticleEmitter") then e.TimeScale = if workspace:GetAttribute("LakePose") == "blow" then 0 else 1 end
	end
	if workspace:GetAttribute("LakePose") ~= "blow" then return end
	local m = him()
	local form = math.clamp(m:GetAttribute("AsuraBossPhase") or 1, 1, 2)
	local blow = BLOWS[form]
	local id = m:GetAttribute(`AsuraBossAnimation_GrandmasterShen_P{form}_{blow[1]}`)
	if not id then workspace:SetAttribute("LakePosed", "NO CLIP " .. blow[1]); return end
	local a = Instance.new("Animation")
	a.AnimationId = id
	held = m:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator"):LoadAnimation(a)
	held.Priority, held.Looped = Enum.AnimationPriority.Action4, false
	held:Play(0, 1, 0)
	local over = os.clock() + 4
	while held.Length == 0 and os.clock() < over do task.wait() end
	held.TimePosition = blow[2]
	workspace:SetAttribute("LakePosed", string.format("%s %.2f of %.2f", blow[1], held.TimePosition, held.Length))
end)

local COLORS = { bone = Color3.fromRGB(255, 236, 200), gold = Color3.fromRGB(255, 186, 60), cold = Color3.fromRGB(140, 232, 255) }
local bars, points = {}, {}
workspace:GetAttributeChangedSignal("LakeWarn"):Connect(function()
	for _, bar in bars do bar:Destroy() end
	table.clear(bars); table.clear(points)
	local color = workspace:GetAttribute("LakeWarn") or ""
	if color == "" then return end
	local had, eye = {}, stage - ahead * 10.5
	for _, child in workspace.CurrentCamera:GetChildren() do had[child] = true end
	for spot, reach in { near = { 4, 20 }, far = { 45, 73 } } do
		local at, half, list = stage + ahead * (reach[1] + reach[2]) / 2, (reach[2] - reach[1]) / 2, {}
		require(folder.BossEffects).cue({ Kind = "Telegraph", Source = -1, Data = { kind = "Cut", ox = stage.X, oz = stage.Z, x = at.X, y = at.Y, z = at.Z,
			radius = half, impact = workspace:GetServerTimeNow() + 60 } }, { LocalId = 0, Get = function() return nil end })
		for i = 1, 32 do -- the middle of each bar, and the ground nearer to the camera
			local angle = i * math.pi * 2 / 32
			local bar = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * half
			table.insert(list, { bar, bar:Lerp(eye, 0.12) })
		end
		points[spot] = list
	end
	for _, child in workspace.CurrentCamera:GetChildren() do if not had[child] then table.insert(bars, child) end end
	if COLORS[color] then for _, bar in bars do if bar:IsA("BasePart") then bar.Color = COLORS[color] end end end
end)

local function share(at)
	local cam = workspace.CurrentCamera
	local p, on = cam:WorldToViewportPoint(at)
	return p.X / cam.ViewportSize.X, p.Y / cam.ViewportSize.Y, on
end
local W, H = 128, 72
workspace:GetAttributeChangedSignal("LakeMark"):Connect(function()
	local cam, boss = workspace.CurrentCamera, him()
	local marks = { grid = { W, H }, rows = {}, warnings = {}, blade = {} }
	-- what is drawn of the two, not the bare limbs under a skin; the pieces of a skin let every ray through until now
	local low, high = Vector2.new(1, 1), Vector2.zero
	local tallness = boss:GetExtentsSize().Y
	for _, bone in boss:GetDescendants() do
		if bone:IsA("Bone") and string.sub(bone.Name, 1, 3) == "Sk_" then
			for _, off in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis, Vector3.yAxis } do
				local x, y = share(bone.TransformedWorldCFrame.Position + off * tallness * 0.12)
				low, high = low:Min(Vector2.new(x, y)), high:Max(Vector2.new(x, y))
			end
		end
	end
	marks.box = { low.X, low.Y, high.X, high.Y }
	local drawn, was = {}, {}
	for _, m in { boss, player.Character } do
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 and not p:GetAttribute("AsuraSkinned") then table.insert(drawn, p); was[p] = p.CanQuery; p.CanQuery = true end
		end
	end
	task.wait()
	local who = RaycastParams.new()
	who.FilterType, who.FilterDescendantsInstances = Enum.RaycastFilterType.Include, drawn
	for y = 1, H do
		local row = table.create(W, ".")
		for x = 1, W do
			local ray = cam:ViewportPointToRay((x - 0.5) / W * cam.ViewportSize.X, (y - 0.5) / H * cam.ViewportSize.Y)
			local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, who)
			if hit then row[x] = if hit.Instance:IsDescendantOf(boss) then "g" else "p" end
		end
		marks.rows[y] = table.concat(row)
	end
	for p, before in was do p.CanQuery = before end
	local base, tip = boss:FindFirstChild("BladeBase", true), boss:FindFirstChild("BladeTip", true)
	if base and tip and base:IsA("Attachment") and tip:IsA("Attachment") then
		for i = 0, 8 do
			local x, y, on = share(base.WorldPosition:Lerp(tip.WorldPosition, i / 8))
			if on then table.insert(marks.blade, { x, y }) end
		end
	end
	for spot, list in points do
		local out = {}
		for _, pair in list do
			local x, y, on = share(pair[1])
			local gx, gy, seen = share(pair[2])
			if on and seen then table.insert(out, { x, y, gx, gy }) end
		end
		marks.warnings[spot] = out
	end
	-- the temple on the picture of the camera of that name
	local view, box = CAMS.temple(), { 1, 1, 0, 0 }
	local tall = math.tan(math.rad(35))
	local wide = tall * cam.ViewportSize.X / cam.ViewportSize.Y
	for _, side in { -100, 100 } do for _, up in { 12, 190 } do
		local p = view:PointToObjectSpace(Vector3.new(relic.X, lake.StillTop + up, relic.Z + side))
		local x, y = 0.5 - p.X / p.Z / wide / 2, 0.5 + p.Y / p.Z / tall / 2
		box = { math.min(box[1], x), math.min(box[2], y), math.max(box[3], x), math.max(box[4], y) }
	end end
	marks.temple = box
	workspace:SetAttribute("LakeMarks", Http:JSONEncode(marks))
end)
workspace:SetAttribute("LakeSixReady", true)
