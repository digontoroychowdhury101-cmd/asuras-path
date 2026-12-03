--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/WitnessBirds
-- Expansion M3-03, "Witness birds": the six crows, on this client only. The server raises each crow's post (a light
-- anchor with the Listen prompt, Services/WitnessBirdService) near players and decides what was heard. Here, once a post
-- has streamed in and the local player is within Kit.Raise studs, a crow built from parts sits on its perch; it is taken
-- down past Kit.Drop studs or when its post streams out. Within Kit.AnimateWithin studs it looks about, bobs its head and
-- now and then shuffles its wings, on slow smooth sines (Kit.pose). When the server marks a line heard (the player's
-- HeardAttribute), the line shows in a plain bubble over that crow and a quiet caw eases in from silence. Once the story
-- is found, either crow says both halves. Nothing fades, flashes or changes colour.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Kit = require(Shared:WaitForChild("WitnessBirds") :: ModuleScript)
local Assets = require(Shared:WaitForChild("PresentationAssets") :: ModuleScript) :: any

type Entry = {
	Crow: Kit.Crow,
	Post: Instance?,
	Model: Model?,
	Frame: CFrame?,
	Parts: { [string]: BasePart },
	Line: BillboardGui?,
	LineText: string?,
	LineUntil: number,
	Sound: Sound?,
	CawAt: number?,
}

-- The crows of this client. track/untrack follow the server's posts as they stream in and out; step(at, now) raises,
-- poses and drops each crow by the local player's position; heard(raw, found, now) shows a heard line.
local function newClient(folder: Instance)
	local entries: { [string]: Entry } = {}
	local client = {}

	local function color(key: string): Color3
		local rgb = Kit.Colors[key]
		return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	local function rowFrame(row: Kit.Row): CFrame
		local cf = CFrame.new(row.At[1], row.At[2], row.At[3])
		if row.Turn then
			cf *= CFrame.Angles(math.rad(row.Turn[1]), math.rad(row.Turn[2]), math.rad(row.Turn[3]))
		end
		return cf
	end
	-- The crow's frame in the world: its post's site frame, the perch, and the crow's own turn on it.
	local function crowFrame(crow: Kit.Crow): CFrame
		local s = crow.Site
		return CFrame.new(s.X, s.Floor, s.Z) * CFrame.Angles(0, math.rad(s.Yaw), 0) * CFrame.new(Kit.Perch[1], Kit.Perch[2], Kit.Perch[3])
			* CFrame.Angles(0, math.rad(crow.Turn), 0)
	end

	-- Places the head and wings at the idle pose for time t (the crow's phase added here).
	local function pose(entry: Entry, t: number)
		local frame = entry.Frame
		if not frame then
			return
		end
		local yaw, bob, wing = Kit.pose(t + entry.Crow.Phase)
		local neck = CFrame.new(Kit.Neck[1], Kit.Neck[2], Kit.Neck[3])
		local head = frame * neck * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(bob), 0, 0) * neck:Inverse()
		for _, row in Kit.CrowRows do
			local part = entry.Parts[row.Name]
			if part then
				if row.Role == "Head" then
					part.CFrame = head * rowFrame(row)
				elseif row.Role == "WingL" or row.Role == "WingR" then
					local s = Kit.Shoulders[row.Role]
					local shoulder = CFrame.new(s[1], s[2], s[3])
					part.CFrame = frame * shoulder * CFrame.Angles(0, 0, s[4] * math.rad(wing)) * shoulder:Inverse() * rowFrame(row)
				end
			end
		end
	end

	local function build(entry: Entry, now: number)
		local crow = entry.Crow
		local m = Instance.new("Model")
		m.Name = crow.Id
		local frame = crowFrame(crow)
		entry.Frame = frame
		entry.Parts = {}
		for _, row in Kit.CrowRows do
			local part = Instance.new("Part")
			part.Name = row.Name
			if row.Shape then
				part.Shape = (Enum.PartType :: any)[row.Shape]
			end
			part.Size = Vector3.new(row.Size[1], row.Size[2], row.Size[3])
			part.CFrame = frame * rowFrame(row)
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Color = color(row.Color)
			part.Material = (Enum.Material :: any)[row.Material]
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			part.Parent = m
			entry.Parts[row.Name] = part
		end
		local head = entry.Parts.Head
		local id = Assets.Audio and Assets.Audio[Kit.Caw.Key]
		if head and id then
			local sound = Instance.new("Sound")
			sound.Name = "Caw"
			sound.SoundId = id
			sound.Looped = false
			sound.Volume = 0 -- silent until a line is heard; each caw eases up from here
			sound.PlaybackSpeed = Kit.Caw.Pitch
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 6
			sound.RollOffMaxDistance = Kit.Caw.Reach
			sound.Parent = head
			entry.Sound = sound
		end
		pose(entry, now)
		m.Parent = folder
		entry.Model = m
	end

	local function closeLine(entry: Entry)
		local gui = entry.Line
		entry.Line, entry.LineText = nil, nil
		if gui then
			gui:Destroy()
		end
	end

	local function drop(entry: Entry)
		closeLine(entry)
		local m = entry.Model
		entry.Model, entry.Frame, entry.Sound, entry.CawAt = nil, nil, nil, nil
		entry.Parts = {}
		if m then
			m:Destroy()
		end
	end

	-- A plain card over the crow's head with the line.
	local function showLine(entry: Entry, text: string, now: number)
		closeLine(entry)
		local head = entry.Parts.Head
		if not head then
			return
		end
		local page = Kit.Page
		local gui = Instance.new("BillboardGui")
		gui.Name = "CrowLine"
		gui.Adornee = head
		gui.Size = UDim2.fromOffset(page.Width, page.Height)
		gui.StudsOffset = Vector3.new(0, page.Above, 0)
		gui.AlwaysOnTop = true
		gui.MaxDistance = Kit.LineLeave + 10
		local card = Instance.new("Frame")
		card.Name = "Card"
		card.Size = UDim2.fromScale(1, 1)
		card.BackgroundColor3 = Color3.fromRGB(214, 201, 168)
		card.BackgroundTransparency = 0.08
		card.BorderSizePixel = 0
		card.Parent = gui
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, page.Pad), UDim.new(0, page.Pad)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, page.Pad), UDim.new(0, page.Pad)
		pad.Parent = card
		local label = Instance.new("TextLabel")
		label.Name = "Line"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.Garamond
		label.TextSize = page.Body
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = Color3.fromRGB(46, 34, 24)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.Text = text
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize = page.MinBody
		limit.MaxTextSize = page.Body
		limit.Parent = label
		label.Parent = card
		gui.Parent = head
		entry.Line, entry.LineText, entry.LineUntil = gui, text, now + Kit.LineSeconds
	end

	local function caw(entry: Entry, now: number)
		local sound = entry.Sound
		if not sound then
			return
		end
		sound.Volume = 0
		sound.TimePosition = 0
		sound:Play()
		entry.CawAt = now
	end

	function client.track(post: Instance)
		local id = post:GetAttribute(Kit.SiteAttribute)
		local crow = if type(id) == "string" then Kit.byId(id) else nil
		if not crow then
			return
		end
		local entry = entries[crow.Id]
		if not entry then
			entry = { Crow = crow, Parts = {}, LineUntil = 0 }
			entries[crow.Id] = entry
		end
		entry.Post = post
	end

	function client.untrack(post: Instance)
		for _, entry in entries do
			if entry.Post == post then
				entry.Post = nil
				drop(entry)
			end
		end
	end

	-- A heard value from the server: show that crow's line (or the whole story once it is found). True if shown.
	function client.heard(raw: any, found: { [string]: boolean }, now: number): boolean
		local id = Kit.parseHeard(raw)
		local entry = if id then entries[id] else nil
		if not entry or not entry.Model then
			return false
		end
		local crow = entry.Crow
		local story = Kit.story(crow.Story)
		local text = if story and found[story.Id] then Kit.whole(story) else crow.Line
		showLine(entry, text, now)
		caw(entry, now)
		return true
	end

	-- Once a frame: at is the local character's position (nil while it has none).
	function client.step(at: Vector3?, now: number)
		for _, entry in entries do
			local s = entry.Crow.Site
			local near = if at then math.sqrt((at.X - s.X) ^ 2 + (at.Z - s.Z) ^ 2) else math.huge
			if entry.Model and (not entry.Post or near > Kit.Drop) then
				drop(entry)
			elseif not entry.Model and entry.Post and near <= Kit.Raise then
				build(entry, now)
			end
			if entry.Model then
				if near <= Kit.AnimateWithin then
					pose(entry, now)
				end
				local sound, cawAt = entry.Sound, entry.CawAt
				if sound and cawAt then
					local t = math.clamp((now - cawAt) / Kit.Caw.Ramp, 0, 1)
					sound.Volume = Kit.Caw.Peak * t * t * (3 - 2 * t)
					if t >= 1 then
						entry.CawAt = nil
					end
				end
				local head = entry.Parts.Head
				if entry.Line and (now >= entry.LineUntil or not at or not head or (at - head.Position).Magnitude > Kit.LineLeave) then
					closeLine(entry)
				end
			end
		end
	end

	function client.model(id: string): Model?
		local entry = entries[id]
		return if entry then entry.Model else nil
	end

	function client.lineText(id: string): string?
		local entry = entries[id]
		return if entry then entry.LineText else nil
	end

	return client
end

-- Wiring.
local player = Players.LocalPlayer
local folder = Instance.new("Folder")
folder.Name = "WitnessCrows"
folder.Parent = Workspace
local client = newClient(folder)

CollectionService:GetInstanceAddedSignal(Kit.Tag):Connect(client.track)
CollectionService:GetInstanceRemovedSignal(Kit.Tag):Connect(client.untrack)
for _, post in CollectionService:GetTagged(Kit.Tag) do
	client.track(post)
end
player:GetAttributeChangedSignal(Kit.HeardAttribute):Connect(function()
	client.heard(player:GetAttribute(Kit.HeardAttribute), Kit.parseFound(player:GetAttribute("AsuraDiscoveries")), os.clock())
end)
RunService.Heartbeat:Connect(function()
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	client.step(if root and root:IsA("BasePart") then root.Position else nil, os.clock())
end)
