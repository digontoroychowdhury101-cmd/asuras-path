--!nonstrict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Bowls = require("../src/shared/BowlMemories")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end
local function finish()
	print(string.format("bowl memory scenes: %d passed, %d failed", passed, failed))
	if failed > 0 then process.exit(1) end
end

local kitPath = "src/shared/BowlMemoryScenes.luau"
local clientPath = "src/client/Controllers/BowlMemoryScene.client.luau"
check("the shared scene kit exists", fs.isFile(kitPath))
check("the scene LocalScript exists", fs.isFile(clientPath))
local serviceSource = fs.readFile("src/server/Services/BowlMemoryService.luau")
check("the first-read server path signals the reader", serviceSource:find("player:SetAttribute", 1, true) ~= nil)
if failed > 0 then
	finish()
	return
end

local Scenes = require("../src/shared/BowlMemoryScenes")
check("the signal has the agreed name", Scenes.Attribute == "AsuraBowlMemory")
check("the skip grace matches M5-02", Scenes.Grace == 0.75)
check("the kit declares the card's caps", Scenes.MaxWords == 12 and Scenes.MaxSeconds == 10 and Scenes.MaxParts == 20
	and Scenes.MinClearance == 2.5 and Scenes.Leave == 60)
for _, kind in { "Keyboard", "Touch", "MouseButton1", "Gamepad1" } do
	check(kind .. " is ignored during the grace", not Scenes.skips(kind, Scenes.Grace - 0.001))
	check(kind .. " skips at the end of the grace", Scenes.skips(kind, Scenes.Grace))
end
check("pointer and wheel motion do not skip", not Scenes.skips("MouseMovement", 2) and not Scenes.skips("MouseWheel", 2))
local sceneCount = 0
for _ in Scenes.ById do sceneCount += 1 end
check("exactly three scene ids", sceneCount == 3)
for _, bowl in Bowls.Bowls do
	local scene = assert(Scenes.ById[bowl.Id], bowl.Id)
	check(bowl.Id .. " has three lines", #scene.Lines == 3)
	local seconds = Scenes.Lead + Scenes.Fade
	for _, line in scene.Lines do
		local words = 0
		for _ in line.Text:gmatch("%S+") do words += 1 end
		check(bowl.Id .. " line is one short sentence", words > 0 and words <= 12 and line.Text:match("^[^.!?]+%.$") ~= nil)
		check(bowl.Id .. " line has a positive hold", line.Seconds > 0)
		seconds += line.Seconds
	end
	check(bowl.Id .. " has positive lead and fade within ten seconds", Scenes.Lead > 0 and Scenes.Fade > 0 and seconds <= 10)
	check(bowl.Id .. " has at most 20 figure rows", #scene.Parts > 0 and #scene.Parts <= 20)
end

local db = {}
local refuseSave = false
local store = Store.new({ UpdateAsync = function(_, key, update)
	local nextValue = update(Store.Copy(db[key]))
	if nextValue then
		if refuseSave then error("test save refused") end
		db[key] = Store.Copy(nextValue)
	end
	return Store.Copy(nextValue)
end }, Profiles, { owner = "bowl-scenes", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })

local sessions, saves, publishes, saveOk = {}, 0, 0, nil
local World = {
	GetSession = function(id) return sessions[id] end,
	RegisterInteractable = function() return function() end end,
}
local worldSource = fs.readFile("src/server/Services/WorldService.luau"):gsub("\r\n", "\n")
local first = assert(worldSource:find("function WorldService.ReadPaidFind(", 1, true))
local last = assert(worldSource:find("\nend\n", first, true)) + 3
luau.load(worldSource:sub(first, last), { environment = setmetatable({
	WorldService = World, sessions = sessions,
	publish = function() publishes += 1 end,
	enqueue = function(_, _, run)
		saves += 1
		saveOk = run(store)
	end,
}, { __index = getfenv() }) })()

local I, V, CF = roblox.Instance, roblox.Vector3, roblox.CFrame
local function newInstance(class)
	local item = I.new(class)
	if class == "BillboardGui" then item.Enabled = true end
	return item
end
local function make(class, name, parent)
	local item = I.new(class)
	item.Name, item.Parent = name, parent
	return item
end
local function signal()
	local links = {}
	return {
		Connect = function(_, callback)
			links[callback] = true
			return { Disconnect = function() links[callback] = nil end }
		end,
		Fire = function(_, ...) for callback in table.clone(links) do callback(...) end end,
	}
end

local function player(id)
	assert(store:Load(id))
	local p = I.new("Folder")
	p.UserId = id
	p.Character = I.new("Model")
	p.CharacterRemoving = signal()
	make("Part", "HumanoidRootPart", p.Character)
	make("PlayerGui", "PlayerGui", p)
	return p
end
local function join(p)
	sessions[p.UserId] = { UserId = p.UserId, Discoveries = table.clone(store:Souls(p.UserId).world.discoveries) }
end

local clock = 100
local reader, observer, legacy = player(801), player(802), player(803)
local overworldRoot = "Map_Overworld"
local world = I.new("Folder")
local terrain = make("Terrain", "Terrain", world)
local map = make("Folder", overworldRoot, world)
map:SetAttribute("AllReadySeconds", 1)
local groundY, groundReady, blocked = 0, true, false
local wall = I.new("Part")
function world:Raycast(origin, direction, ray)
	if ray.FilterType == roblox.Enum.RaycastFilterType.Include then
		assert(ray.FilterDescendantsInstances[1] == terrain, "the figure must sit on written terrain")
		if groundReady and origin.Y >= groundY and origin.Y + direction.Y <= groundY then
			return { Instance = terrain, Position = V.new(origin.X, groundY, origin.Z), Normal = V.new(0, 1, 0) }
		end
	elseif blocked then
		return { Instance = wall }
	end
	return nil
end

local shared = make("Folder", "Shared", make("Folder", "AsurasPath", I.new("Folder")))
local replicated = shared.Parent.Parent
local imports = { BowlMemories = Bowls, BowlMemoryScenes = Scenes, Overworld = { Active = true, Root = overworldRoot },
	InputMap = { applyPrompt = function() end }, WorldService = World }
for _, name in { "BowlMemories", "BowlMemoryScenes", "Overworld", "InputMap" } do make("ModuleScript", name, shared) end
local serverPlayers = { GetPlayers = function() return { reader, observer, legacy } end, PlayerRemoving = signal() }
local function load(source, players, renderWorld, heartbeat, input, owner)
	local services = { Players = players, Workspace = renderWorld, ReplicatedStorage = replicated,
		RunService = { Heartbeat = heartbeat }, UserInputService = { InputBegan = input } }
	return luau.load(source, { environment = setmetatable({
		game = { GetService = function(_, name) return assert(services[name], name) end },
		workspace = renderWorld, script = owner,
		require = function(module) return assert(imports[module.Name], module.Name) end,
		Instance = { new = newInstance }, Enum = roblox.Enum, Vector3 = V, Vector2 = roblox.Vector2, CFrame = CF,
		Color3 = roblox.Color3, UDim = roblox.UDim, UDim2 = roblox.UDim2, RaycastParams = roblox.RaycastParams,
		os = { clock = function() return clock end }, task = task, warn = error,
	}, { __index = getfenv() }) })()
end

local serverModules = I.new("Folder")
make("ModuleScript", "WorldService", serverModules)
local Service = load(serviceSource, serverPlayers, world, nil, nil, { Parent = serverModules })
local clientSource = fs.readFile(clientPath)
local heartbeat, input = signal(), signal()
local observerHeartbeat = signal()
local function clientWorld()
	-- Keep clients' Workspace writes separate from the server's and from each other.
	local client = I.new("Folder")
	client.Terrain = terrain
	client.Raycast = world.Raycast
	client.FindFirstChild = function(self, name)
		if name == overworldRoot then return map end
		for _, child in self:GetChildren() do if child.Name == name then return child end end
		return nil
	end
	client.CurrentCamera = {
		CFrame = CF.new(),
		WorldToViewportPoint = function(_, pos) return V.new(400 + pos.X * 30, 400 - pos.Y * 30, 10), true end,
	}
	return client
end
local client, observerClient = clientWorld(), clientWorld()
load(clientSource, { LocalPlayer = reader }, client, heartbeat, input, I.new("LocalScript"))
load(clientSource, { LocalPlayer = observer }, observerClient, observerHeartbeat, signal(), I.new("LocalScript"))

local function step(seconds)
	clock += seconds
	heartbeat:Fire()
	observerHeartbeat:Fire()
end
local function press(kind)
	input:Fire({ UserInputType = { Name = kind } }, true)
end
local function figure() return client:FindFirstChild("BowlMemoryFigure") end
local function bubble() return reader.PlayerGui:FindFirstChild("BowlMemoryBubble") end
local function clean(label)
	check(label, figure() == nil and bubble() == nil)
end
local function stand(p, bowl, z)
	local at = bowl.Site
	local x, wz = Bowls.toWorld(at, 0, z)
	p.Character.HumanoidRootPart.CFrame = CF.new(x, at.Floor + 3, wz)
	groundY = at.Floor - 0.2
	client.CurrentCamera.CFrame = CF.new(x, at.Floor + 5, wz)
end
local ren, yun, deng = table.unpack(Bowls.Bowls)
stand(reader, ren, -5)
stand(observer, ren, -5)
stand(legacy, ren, -5)
assert(store:RecordDiscovery(legacy.UserId, ren.Id))
join(legacy)
join(observer)
Service.Start()

local balance = store:Souls(reader.UserId).essence
check("an unloaded profile cannot signal a scene", Service.Touch(reader, ren.Id) == "NoSession" and reader:GetAttribute(Scenes.Attribute) == nil)
join(reader)
blocked = true
check("a blocked first reading does not set the attribute", Service.Touch(reader, ren.Id) == "Blocked" and reader:GetAttribute(Scenes.Attribute) == nil)
blocked = false
step(0.5)
check("the first touch returns Read and signals its own bowl", Service.Touch(reader, ren.Id) == "Read" and reader:GetAttribute(Scenes.Attribute) == ren.Id)
check("the only save is the original discovery and its 60 Essence", saves == 1 and publishes == 1 and saveOk
	and store:Souls(reader.UserId).essence == balance + 60 and store:Souls(reader.UserId).world.discoveries[ren.Id] == true)
local note = reader.PlayerGui:FindFirstChild("BowlMemoryNote")
local prop = Service.Model(ren.Id):FindFirstChild(Bowls.Prop)
check("the original note still sits 2.5 studs over the prompt", note and note.Adornee == prop and note.StudsOffset.Y == 2.5)
step(0)
check("the figure appears on the reader alone", figure() ~= nil and world:FindFirstChild("BowlMemoryFigure") == nil
	and observer:GetAttribute(Scenes.Attribute) == nil and observerClient:FindFirstChild("BowlMemoryFigure") == nil)
local parts, poses = 0, {}
for _, part in assert(figure()):GetDescendants() do
	parts += 1
	poses[part] = part.CFrame
	check("only plain, partly transparent, unlit Parts: " .. part.Name, part.ClassName == "Part"
		and part.Transparency > 0 and part.Transparency < 1 and part.Material ~= roblox.Enum.Material.Neon
		and not part.CastShadow and #part:GetChildren() == 0)
	check("anchored and ignored by collisions, queries and touches: " .. part.Name, part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch)
	check("each part clears the prompt by at least 2.5 studs: " .. part.Name,
		(part.Position - prop.Position).Magnitude - part.Size.Magnitude / 2 >= 2.5)
end
check("the live figure has at most 20 parts", parts == #Scenes.ById[ren.Id].Parts and parts <= 20)
local head = assert(figure():FindFirstChild("Head"))
local lx = (CF.new(ren.Site.X, ren.Site.Floor, ren.Site.Z) * CF.Angles(0, math.rad(ren.Site.Yaw), 0)):PointToObjectSpace(head.Position).X
check("the figure is to the side of the road-to-bowl line", math.abs(lx) >= 2.5)
local bounds, extents = figure():GetBoundingBox()
check("the kneeling pose contacts the raycast ground", math.abs(bounds.Position.Y - extents.Y / 2 - groundY) < 0.2)
press("Keyboard")
press("Touch")
step(Scenes.Lead + 0.05)
check("grace absorbs the opening key and tap", figure() ~= nil)
check("the active bubble is above the head", bubble() and bubble().Enabled and bubble().Adornee == head and bubble().StudsOffset.Y > head.Size.Y / 2)
local speech = assert(bubble())
local camera = client.CurrentCamera
local speechPos = camera:WorldToViewportPoint(head.Position + V.new(0, speech.StudsOffset.Y, 0))
local notePos = camera:WorldToViewportPoint(prop.Position + V.new(0, note.StudsOffset.Y, 0))
check("the bubble and note rectangles do not overlap", math.abs(speechPos.X - notePos.X) >= (speech.Size.X.Offset + note.Size.X.Offset) / 2
	or math.abs(speechPos.Y - notePos.Y) >= (speech.Size.Y.Offset + note.Size.Y.Offset) / 2)
for part, oldPose in poses do
	check("held pose and steady opacity: " .. part.Name, (oldPose.Position - part.Position).Magnitude == 0
		and oldPose.LookVector:Dot(part.CFrame.LookVector) > 0.99999 and part.Transparency == Scenes.Transparency)
end
step(Scenes.Grace)
press("MouseMovement")
check("pointer motion leaves the scene running after the grace", figure() ~= nil)
press("Keyboard")
clean("a processed key after the grace tears down figure and bubble")
check("skip leaves the original note alone", reader.PlayerGui:FindFirstChild("BowlMemoryNote") == note)

reader:SetAttribute(Scenes.Attribute, nil)
step(0.5)
check("Known leaves the attribute unset and queues nothing", Service.Touch(reader, ren.Id) == "Known" and reader:GetAttribute(Scenes.Attribute) == nil and saves == 1)
check("a pre-existing discovery receives no scene and no back pay", Service.Touch(legacy, ren.Id) == "Known"
	and legacy:GetAttribute(Scenes.Attribute) == nil and store:Souls(legacy.UserId).essence == balance and saves == 1)
step(0)
clean("Known plays nothing")

stand(reader, yun, -5)
task.wait(0.6)
groundReady = false
refuseSave = true
check("the refused save still answers Read and signals Yun", Service.Touch(reader, yun.Id) == "Read" and saveOk == false
	and reader:GetAttribute(Scenes.Attribute) == yun.Id and not store:Souls(reader.UserId).world.discoveries[yun.Id])
step(0)
clean("the figure waits for written terrain")
groundReady = true
step(0.1)
check("the first Read plays the scene when the ground is ready", figure() ~= nil)
step(Scenes.Grace + 0.01)
press("Touch")
clean("a processed tap after the grace tears down figure and bubble")

-- Force a second notification as if another bowl's id had intervened. Same-value writes may not signal in Roblox.
reader:SetAttribute(Scenes.Attribute, nil)
refuseSave = false
check("the retry also answers Read and pays exactly once", Service.Touch(reader, yun.Id) == "Read" and saveOk
	and reader:GetAttribute(Scenes.Attribute) == yun.Id and store:Souls(reader.UserId).essence == balance + 120)
step(0)
clean("a second Read of Yun cannot replay the scene this session")

stand(reader, deng, -5)
task.wait(0.6)
check("a third bowl has its own first read", Service.Touch(reader, deng.Id) == "Read" and reader:GetAttribute(Scenes.Attribute) == deng.Id)
step(0)
local dengScene = Scenes.ById[deng.Id]
for i, line in dengScene.Lines do
	step(if i == 1 then Scenes.Lead + 0.001 else dengScene.Lines[i - 1].Seconds)
	check("the bubble advances to " .. line.Text, bubble().Enabled and bubble():FindFirstChild("Line", true).Text == line.Text)
end
step(dengScene.Lines[3].Seconds + Scenes.Fade / 2 - 0.001)
local fading = figure() and figure():FindFirstChild("Head")
check("the finish fades the same pose out", fading and fading.Transparency > head.Transparency and fading.Transparency < 1 and not bubble().Enabled)
local halfway = fading.Transparency
step(Scenes.Fade / 4)
check("the fade only reduces opacity", fading.Transparency > halfway and fading.Transparency < 1)
step(Scenes.Fade / 4 + 0.01)
clean("completion tears down figure and bubble within ten seconds")

-- A fresh client plays Deng's signal, then crosses the 60-stud limit.
local distanceWorld, distanceBeat = clientWorld(), signal()
local scriptOwner = I.new("LocalScript")
load(clientSource, { LocalPlayer = reader }, distanceWorld, distanceBeat, signal(), scriptOwner)
distanceBeat:Fire()
check("a fresh client can consume the initial attribute", distanceWorld:FindFirstChild("BowlMemoryFigure") ~= nil)
clock += Scenes.Lead + 0.01
distanceBeat:Fire()
check("the distance test starts with a visible bubble", bubble() ~= nil and bubble().Enabled)
local dengProp = Service.Model(deng.Id):FindFirstChild(Bowls.Prop)
reader.Character.HumanoidRootPart.CFrame = CF.new(dengProp.Position + V.new(59.9, 0, 0))
distanceBeat:Fire()
check("the scene stays inside 60 studs", distanceWorld:FindFirstChild("BowlMemoryFigure") ~= nil)
reader.Character.HumanoidRootPart.CFrame = CF.new(dengProp.Position + V.new(60, 0, 0))
distanceBeat:Fire()
check("at 60 studs both figure and bubble are torn down", distanceWorld:FindFirstChild("BowlMemoryFigure") == nil and bubble() == nil)

stand(reader, deng, -5)
local streamWorld, streamBeat = clientWorld(), signal()
load(clientSource, { LocalPlayer = reader }, streamWorld, streamBeat, signal(), I.new("LocalScript"))
streamBeat:Fire()
check("the stream-out test starts with a figure", streamWorld:FindFirstChild("BowlMemoryFigure") ~= nil)
local dengModel = Service.Model(deng.Id)
dengModel.Parent = nil
streamBeat:Fire()
check("streaming out the prompt tears down both resources", streamWorld:FindFirstChild("BowlMemoryFigure") == nil and bubble() == nil)
dengModel.Parent = map

local respawnWorld, respawnBeat = clientWorld(), signal()
load(clientSource, { LocalPlayer = reader }, respawnWorld, respawnBeat, signal(), I.new("LocalScript"))
respawnBeat:Fire()
check("the respawn test starts with a figure", respawnWorld:FindFirstChild("BowlMemoryFigure") ~= nil)
reader.CharacterRemoving:Fire(reader.Character)
check("respawn tears down both resources", respawnWorld:FindFirstChild("BowlMemoryFigure") == nil and bubble() == nil)

Service.Destroy()
finish()
