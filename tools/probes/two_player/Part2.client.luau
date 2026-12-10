--!nonstrict
-- Unmapped Studio-only client half of tools/probes/two_player/Part2.server.luau. On the server's "Ask" it does one thing and
-- replies with what this client sees: a hidden wall's seal and prompt, a short walk at the seal, the crow lines, the cleared
-- ground scene, the hearth bubbles, and (for the Twins) the entry clips, the camera's framing and the oath's attributes.
-- Nothing here is saved. It changes only this client: it anchors its own root to hold a spot, walks when asked, and closes
-- its own title screen when asked (the hearth scene waits for it).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local event = RS:WaitForChild("TwoPlayerQA", 120)
if not event or not RunService:IsStudio() then return end

local Shared = RS:WaitForChild("AsurasPath"):WaitForChild("Shared")
local WallKit = require(Shared:WaitForChild("HiddenWalls"))
local HearthKit = require(Shared:WaitForChild("HearthScene"))

local handlers = {}

local function rootOf(p)
	local character = p and p.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

function handlers.Hold(args)
	local character, root = player.Character, rootOf(player)
	if character and root then
		character:PivotTo(args.cf)
		root.Anchored = true
	end
	return { held = root ~= nil }
end

function handlers.Release()
	local root = rootOf(player)
	if root then root.Anchored = false end
	return { released = root ~= nil }
end

function handlers.Where()
	local root = rootOf(player)
	return { pos = root and root.Position }
end

-- M3-01: the wall as this client sees it: seal parts, how many are solid or hidden, and whether the find's prompt is on.
function handlers.WallView(args)
	local model
	for _, m in game:GetService("CollectionService"):GetTagged(WallKit.Tag) do
		if m:GetAttribute(WallKit.WallAttribute) == args.id then model = m break end
	end
	if not model then return { found = false } end
	local seals, solid, hidden, promptOn = 0, 0, 0, false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute(WallKit.RoleAttribute) == "Seal" then
			seals += 1
			if d.CanCollide and d.Transparency == 0 then solid += 1 end
			if d.Transparency >= 1 and not d.CanCollide then hidden += 1 end
		elseif d:IsA("ProximityPrompt") and d.Enabled then
			promptOn = true
		end
	end
	return { found = true, seals = seals, solid = solid, hidden = hidden, promptOn = promptOn }
end

-- M3-01: unanchors, walks to a point for a few seconds on this client's own physics, holds itself again, and says where it
-- ended in the wall's frame (a local Z past the front plane means it got through).
function handlers.Walk(args)
	local character, root = player.Character, rootOf(player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or not root then return { error = "no character" } end
	local start = args.frame:PointToObjectSpace(root.Position)
	root.Anchored = false
	local deadline = os.clock() + args.seconds
	repeat
		humanoid:MoveTo(args.target)
		task.wait(0.1)
	until os.clock() > deadline
	local at = args.frame:PointToObjectSpace(root.Position)
	humanoid:MoveTo(root.Position)
	root.Anchored = true
	return { startZ = start.Z, startX = start.X, endZ = at.Z, endX = at.X }
end

-- M3-03: the crow lines on this client (the plain bubbles the WitnessBirds script raises over a crow's head).
function handlers.CrowLines()
	local folder = workspace:FindFirstChild("WitnessCrows")
	local count, text = 0, nil
	for _, d in (if folder then folder:GetDescendants() else {}) do
		if d:IsA("BillboardGui") and d.Name == "CrowLine" and d.Parent then
			count += 1
			local label = d:FindFirstChild("Line", true)
			text = text or (label and label.Text)
		end
	end
	return { count = count, text = text, folder = folder ~= nil, heard = player:GetAttribute("AsuraCrowHeard") }
end

-- M5-01: the cleared-ground scene this client built (workspace.ClearedGround.<id>).
function handlers.ClearedView(args)
	local root = workspace:FindFirstChild("ClearedGround")
	local scene = root and root:FindFirstChild(args.id)
	local parts, lights, smoke, solid, query = 0, 0, 0, 0, 0
	for _, d in (if scene then scene:GetDescendants() else {}) do
		if d:IsA("BasePart") then
			parts += 1
			if d.CanCollide then solid += 1 end
			if d.CanQuery then query += 1 end
		elseif d:IsA("PointLight") then lights += 1
		elseif d:IsA("Smoke") then smoke += 1 end
	end
	return { parts = parts, lights = lights, smoke = smoke, solid = solid, query = query, attr = player:GetAttribute("AsuraGuardsCleared") }
end

-- Boot: passes this client's opening the way a key would (Return through the title and creation menus' own bound actions),
-- then waits out the prologue until the title scene, its sky and its GUI are gone. The title holds the camera and lighting
-- while it lives, so every view check after this depends on it (orchestrator rule, STUDIO_QUEUE 11 Dec 06:00).
function handlers.PassOpening(args)
	local CAS, Lighting = game:GetService("ContextActionService"), game:GetService("Lighting")
	local gui = player:WaitForChild("PlayerGui")
	local key = { KeyCode = Enum.KeyCode.Return, UserInputType = Enum.UserInputType.Keyboard }
	local started, presses, err = os.clock(), 0, nil
	local function left()
		local l = {}
		if Lighting:FindFirstChild("AsuraTitleSky") then table.insert(l, "AsuraTitleSky") end
		if workspace:FindFirstChild("AsuraTitleScene") then table.insert(l, "AsuraTitleScene") end
		for _, name in { "AsuraTitle", "AsuraCreation", "AsuraPrologue" } do
			if gui:FindFirstChild(name) then table.insert(l, name) end
		end
		return l
	end
	while #left() > 0 and os.clock() - started < (args.timeout or 120) do
		for _, pair in { { "AsuraTitle", "AsuraTitleMenu" }, { "AsuraCreation", "AsuraCreationMenu" } } do
			local g = gui:FindFirstChild(pair[1])
			if g and g.Enabled then
				local ok, e = pcall(CAS.CallFunction, CAS, pair[2], Enum.UserInputState.Begin, key)
				presses += 1
				if not ok then err = tostring(e) end
			end
		end
		task.wait(1)
	end
	local l = left()
	return { gone = #l == 0, left = table.concat(l, ","), presses = presses, seconds = math.floor(os.clock() - started), err = err,
		clock = Lighting.ClockTime, camera = workspace.CurrentCamera and workspace.CurrentCamera.CameraType.Name }
end

-- M5-02: closes this client's own title screen so the hearth scene is free to start; reports whether one was up.
function handlers.CloseTitle()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local title = gui and gui:FindFirstChild("AsuraTitle")
	if title then title:Destroy() end
	return { hadTitle = title ~= nil }
end

-- M5-02: the hearth bubbles on this client (PlayerGui.HearthBubble_*), the parts and sounds it added, and its playing flag.
function handlers.HearthView()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local bubbles, shown, parts, sounds = 0, 0, 0, 0
	for _, d in (if gui then gui:GetChildren() else {}) do
		if d:IsA("BillboardGui") and string.sub(d.Name, 1, 13) == "HearthBubble_" then
			bubbles += 1
			if d.Enabled then shown += 1 end
		end
	end
	for _, d in (if gui then gui:GetDescendants() else {}) do
		if d:IsA("BasePart") then parts += 1 elseif d:IsA("Sound") then sounds += 1 end
	end
	return { bubbles = bubbles, shown = shown, parts = parts, sounds = sounds, playing = player:GetAttribute(HearthKit.PlayingAttribute),
		told = player:GetAttribute(HearthKit.Attribute) }
end

-- M4-05: what this client sees of the Twins. A sampler runs every frame; each "mark" starts a bucket. Per bucket it keeps the
-- clips the Twins' models report as playing, how many frames it sampled, how near the camera's focus came to the midpoint
-- of the pair, and to each Twin (by look key). The models' oath attributes are read when the report is asked for.
local twins = { buckets = {}, current = nil, links = {}, watched = {}, models = {}, nextScan = 0 }

local function scanTwins()
	local list = {}
	local folder = workspace:FindFirstChild("Entities")
	for _, d in (if folder then folder:GetDescendants() else {}) do
		if d:IsA("Model") and d:GetAttribute("AsuraEncounter") == "TwinSentinels" and d:FindFirstChildOfClass("Humanoid") then
			table.insert(list, d)
		end
	end
	return list
end
local function noteClip(model)
	local value = model:GetAttribute("AsuraAnimationPlaying")
	local bucket = twins.current
	if bucket and type(value) == "string" then
		local name = string.match(value, "^([^|]+)")
		if name then bucket.clips[name] = true end
	end
end
local function watchModel(model)
	if twins.watched[model] then return end
	twins.watched[model] = true
	table.insert(twins.links, model:GetAttributeChangedSignal("AsuraAnimationPlaying"):Connect(function() noteClip(model) end))
	noteClip(model)
end

function handlers.TwinsWatch()
	if twins.links.sampler then return { already = true } end
	twins.links.sampler = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now >= twins.nextScan then
			twins.nextScan = now + 0.5
			twins.models = scanTwins()
			for _, m in twins.models do watchModel(m) end
		end
		local bucket, camera = twins.current, workspace.CurrentCamera
		if not bucket or not camera then return end
		bucket.n += 1
		local focus = camera.Focus.Position
		local sum, count = Vector3.zero, 0
		for _, m in twins.models do
			local root = m:FindFirstChild("HumanoidRootPart")
			local look = m:GetAttribute("AsuraLookKey")
			if root and look then
				sum += root.Position
				count += 1
				local d = (focus - root.Position).Magnitude
				if bucket.minTo[look] == nil or d < bucket.minTo[look] then bucket.minTo[look] = d end
			end
		end
		if count >= 2 then
			local d = (focus - sum / count).Magnitude
			if bucket.minPair == nil or d < bucket.minPair then bucket.minPair = d end
		end
	end)
	return { watching = true }
end

function handlers.TwinsMark(args)
	twins.current = { n = 0, clips = {}, minTo = {}, minPair = nil }
	twins.buckets[args.name] = twins.current
	for _, m in scanTwins() do watchModel(m); noteClip(m) end
	return { marked = args.name }
end

function handlers.TwinsReport()
	local models = {}
	for _, m in scanTwins() do
		table.insert(models, { look = m:GetAttribute("AsuraLookKey"), enraged = m:GetAttribute("AsuraBossEnraged"),
			affinity = m:GetAttribute("AsuraAffinity"), sizedFor = m:GetAttribute("AsuraSizedFor"),
			clip = m:GetAttribute("AsuraAnimationPlaying") })
	end
	return { buckets = twins.buckets, models = models, encounter = player:GetAttribute("AsuraEncounter") }
end

function handlers.TwinsStop()
	for key, link in twins.links do
		if typeof(link) == "RBXScriptConnection" then link:Disconnect() end
		twins.links[key] = nil
	end
	twins.current, twins.models, twins.watched = nil, {}, {}
	return { stopped = true }
end

event.OnClientEvent:Connect(function(op, id, what, args)
	if op ~= "Ask" then return end
	task.spawn(function()
		local handler = handlers[what]
		local ok, reply = pcall(function() return handler(args or {}) end)
		event:FireServer("Reply", id, if ok then reply else { error = tostring(reply) })
	end)
end)

local deadline = os.clock() + 180
repeat task.wait(0.2) until player:GetAttribute("AsuraClientReady") or os.clock() > deadline
event:FireServer("Ready")
