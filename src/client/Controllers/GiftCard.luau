--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/GiftCard
-- What the player has just been given: a scroll, a weapon or ore, one card each, with its picture, its name, what it
-- does and where to ready it. It hangs in the bronze frame on the right, clear of the fighter and the bars.
-- Off, the old one-line message speaks. In Studio the workspace attribute AsuraGiftCard = true turns it on for one Play.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Catalog = require(Shared:WaitForChild("Shared"):WaitForChild("ArsenalCatalog") :: ModuleScript) :: any
local Narrative = require(Shared:WaitForChild("Shared"):WaitForChild("NarrativeCatalog") :: ModuleScript) :: any
local Effects = require(Shared:WaitForChild("Shared"):WaitForChild("EffectsPreference") :: ModuleScript) :: any
local Spells = require(Shared:WaitForChild("Simulation"):WaitForChild("SpellSchema") :: ModuleScript) :: any
local Weapons = require(Shared:WaitForChild("Simulation"):WaitForChild("WeaponSchema") :: ModuleScript) :: any
local Controllers = script.Parent
local FrameArt = require(Controllers:WaitForChild("FrameArt") :: ModuleScript)
local HotbarArt = require(Controllers:WaitForChild("HotbarArt") :: ModuleScript)
local HudKit = require(Controllers:WaitForChild("HudKit") :: ModuleScript)
local Forge = require(Controllers:WaitForChild("HudForge") :: ModuleScript)
local Layout = require(Controllers:WaitForChild("HudLayout") :: ModuleScript)
local Stage = require(Controllers:WaitForChild("InspectionStage") :: ModuleScript)
local Tabs = require(Controllers:WaitForChild("ArsenalTabs") :: ModuleScript)
local Visibility = require(Controllers:WaitForChild("HudVisibility") :: ModuleScript)
local Fit = require(Controllers.Parent:WaitForChild("Vendor"):WaitForChild("ViewportModel") :: ModuleScript) :: any

local Card = {}
Card.Enabled = false -- OFF until the card has been filmed in the game and rated
Card.Attribute = "AsuraGiftCard"
Card.Seconds = 6.5 -- one card's reading time, counted only while it can be seen

export type Gift = { Kind: string, Id: string, Count: number?, Had: boolean? }
type View = { Root: Frame, Seat: ImageLabel, Kind: TextLabel, Page: TextLabel, Name: TextLabel, Use: TextLabel, How: TextLabel, Place: () -> (), Release: () -> () }

local C = Forge.Color
local W, H = Layout.Gift.Field[1], Layout.Gift.Field[2]
local queue: { Gift } = {}
local total, left = 0, 0 -- cards in this batch; seconds left of the one that is up
local view: View? = nil
local slide: Tween? = nil

function Card.on(): boolean
	return Card.Enabled or (RunService:IsStudio() and workspace:GetAttribute(Card.Attribute) == true)
end

-- What one cue gives, in reading order: a chest (cache), a forged remembrance (recipe) or a single scroll (spell).
function Card.gifts(data: any): { Gift }
	local list: { Gift } = {}
	local function add(kind: string, id: string, count: number?) table.insert(list, { Kind = kind, Id = id, Count = count, Had = type(data.had) == "table" and table.find(data.had, id) ~= nil }) end
	local cache, recipe = Catalog.Caches[data.cache], Catalog.Recipes[data.recipe]
	if cache then
		if cache.Weapon then add("Weapon", cache.Weapon) end
		for _, id in cache.Extras or {} do add("Weapon", id) end
		for _, id in cache.Spells do add("Spell", id) end
		local materials = {}
		for id in cache.Materials or {} do table.insert(materials, id) end
		table.sort(materials)
		for _, id in materials do add("Material", id, cache.Materials[id]) end
	elseif recipe then
		add(recipe.Kind, recipe.Reward)
	elseif Spells.get(data.spell) then
		add("Spell", data.spell)
	end
	return list
end

-- The words of one card. `key` is the Arsenal's key on this device, "" on touch.
function Card.words(gift: Gift, key: string): { Kind: string, Name: string, Use: string, How: string, Color: Color3 }
	local open = if key ~= "" then "  ·  press " .. key else ""
	local ready = if gift.Had then "You already had this one" else nil
	if gift.Kind == "Spell" then
		local s = Spells.get(gift.Id)
		local school = Tabs.Discipline[s.Discipline]
		return { Kind = "Scroll  ·  " .. school.Name, Name = s.Name, Use = Catalog.SpellUses[gift.Id], How = ready or "Ready it in the Arsenal" .. open, Color = school.Color }
	elseif gift.Kind == "Weapon" then
		return { Kind = "Weapon", Name = Weapons.Weapons[gift.Id].Name, Use = Catalog.WeaponUses[gift.Id], How = ready or "Take it up in the Arsenal" .. open, Color = C.Gilt }
	end
	local count = gift.Count or 1
	return { Kind = "Ore", Name = (if count > 1 then count .. " × " else "") .. Narrative.Trades[gift.Id].Name, Use = "Master Smith Gao makes blades and armour stronger with it.",
		How = "Bring it to Gao in the Loggia", Color = C.Gilt }
end

local function build(ui: any): View
	local gui = ui.Gui
	local root = Forge.make("Frame", gui, { Name = "GiftCard", BackgroundTransparency = 1, Size = UDim2.fromOffset(W, H), Visible = false }) :: Frame
	-- The tracker's frame, widened: corners, rail ends and bell keep their size, only the plain runs between them stretch.
	local t = FrameArt.Tracker
	local frame = FrameArt.image(root, "Frame", FrameArt.Ids.Tracker, UDim2.fromOffset(t.X, t.Y), W + t.W - 360, H + t.H - 98, 1)
	frame.ScaleType, frame.SliceCenter, frame.SliceScale = Enum.ScaleType.Slice, Rect.new(230, 110, 790, 310), t.W / 1024
	local seat = FrameArt.image(root, "Seat", FrameArt.Ids.Button, UDim2.fromOffset(14, 19), 104, 104, 2)
	local function text(name: string, size: number, font: Enum.Font, color: Color3, y: number, h: number): TextLabel
		return Forge.text(root, "", size, font, color, { Name = name, Position = UDim2.fromOffset(134, y), Size = UDim2.fromOffset(W - 148, h), ZIndex = 2,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
	end
	local function fit(label: TextLabel, least: number) -- as large as it goes, never under `least`
		Forge.make("UITextSizeConstraint", label, { MaxTextSize = label.TextSize, MinTextSize = least })
		label.TextScaled = true
	end
	local kind, page = text("Kind", 15, Forge.BodyFont, C.Gilt, 9, 18), text("Page", 15, Forge.BodyFont, C.Muted, 9, 18)
	page.TextXAlignment = Enum.TextXAlignment.Right
	local name = text("Title", 28, Forge.TitleFont, C.Ivory, 27, 30)
	fit(name, 18)
	local use = text("Use", 18, Forge.BodyFont, C.Bone, 59, 56)
	use.TextWrapped = true
	fit(use, 14)
	local how = text("How", 16, Forge.BodyFont, C.Gilt, 117, 20)
	fit(how, 13)
	local scale = Forge.make("UIScale", root, {}) :: UIScale
	local function place()
		if slide then slide:Cancel() end
		local x, y, s = Layout.gift(gui.AbsoluteSize.X, gui.AbsoluteSize.Y, ui.TouchHud == true)
		scale.Scale, root.Position = s, UDim2.fromOffset(x, y)
	end
	local sized = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	return { Root = root, Seat = seat, Kind = kind, Page = page, Name = name, Use = use, How = how, Place = place, Release = function() sized:Disconnect() end }
end

-- A scroll shows its painted icon, a weapon its own model lying slantwise, ore the wheel seal.
local function picture(seat: ImageLabel, gift: Gift)
	seat:ClearAllChildren()
	local icon = if gift.Kind == "Spell" then HotbarArt.icon(gift.Id) else nil
	local models = Shared:FindFirstChild("ItemInspectionModels")
	local group = models and models:FindFirstChild("Weapon")
	local source = if gift.Kind == "Weapon" and group then group:FindFirstChild(gift.Id) else nil
	if icon then
		FrameArt.image(seat, "Icon", icon, UDim2.fromOffset(19, 19), 66, 66, 3)
	elseif source and source:IsA("Model") then
		local viewport = Forge.make("ViewportFrame", seat, { Name = "Model", Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(72, 72), BackgroundTransparency = 1, ZIndex = 3,
			LightColor = Color3.fromRGB(255, 246, 238), Ambient = Color3.fromRGB(110, 112, 120), LightDirection = Vector3.new(-0.7, -1, -0.56) }) :: ViewportFrame
		local camera = Forge.make("Camera", viewport, { FieldOfView = 30 }) :: Camera
		local world = Forge.make("WorldModel", viewport, {}) :: WorldModel
		local model = Stage.build(world, source, "Weapon")
		for _, piece in world:GetChildren() do if piece ~= model then piece:Destroy() end end -- the menu's stand stays in the menu
		local fit = Fit.new({ AbsoluteSize = Vector2.one }, camera)
		fit:SetModel(model)
		camera.CFrame = fit:GetMinimumFitCFrame(CFrame.fromOrientation(math.rad(-9), math.rad(20), 0) * CFrame.Angles(0, 0, math.rad(-45)))
		viewport.CurrentCamera = camera
	else
		Forge.wheel(seat, "Seal", UDim2.fromScale(0.5, 0.5), 62, nil, 3)
	end
end

local function put(ui: any, v: View)
	local gift = queue[1]
	local words = Card.words(gift, ui.Input:Label("Arsenal"))
	v.Kind.Text, v.Kind.TextColor3, v.Name.Text, v.Use.Text, v.How.Text = words.Kind, words.Color, words.Name, words.Use, words.How
	v.Page.Text = if total > 1 then string.format("%d of %d", total - #queue + 1, total) else ""
	picture(v.Seat, gift)
	left = Card.Seconds
	v.Place()
	HudKit.cue(HudKit.Sounds.Objective, 0.4, 1.05)
	if Effects.reducedMotion() then return end
	local home = v.Root.Position
	v.Root.Position = home + UDim2.fromOffset(70, 0)
	local tween = TweenService:Create(v.Root, TweenInfo.new(0.4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = home })
	slide = tween
	tween:Play()
end

-- Fetched while the card before it is up: asked for only when shown, the ring stood empty for its first half second (film 736).
local function fetch(gifts: { Gift })
	local icons = {}
	for _, gift in gifts do
		local id = if gift.Kind == "Spell" then HotbarArt.icon(gift.Id) else nil
		if id then table.insert(icons, Forge.make("ImageLabel", nil, { Image = id })) end
	end
	if #icons == 0 then return end
	pcall(ContentProvider.PreloadAsync, ContentProvider, icons)
	for _, icon in icons do icon:Destroy() end
end

-- Queues what `data` gives. False when the card is off or nothing in it is worth one: the caller then speaks its one line.
function Card.give(data: any): boolean
	if not Card.on() then return false end
	local gifts = Card.gifts(data)
	if #gifts == 0 then return false end
	for _, gift in gifts do table.insert(queue, gift) end
	total = #queue
	task.spawn(function() fetch(gifts) end)
	if left > 0 and view then view.Page.Text = if total > 1 then string.format("1 of %d", total) else "" end
	return true
end

-- Each frame. A card waits for a menu, a talk, a boss or a death to pass, and stops its clock meanwhile.
function Card.update(ui: any, dt: number)
	if #queue == 0 then return end
	local v = view
	if not v or not v.Root.Parent then
		if v then v.Release() end
		v = build(ui); view = v
	end
	assert(v)
	local shown = Visibility.of(ui).Guidance and ui.BossEntity == nil and not ui.Input.MenuOpen and not GuiService.MenuIsOpen
	if shown and left <= 0 then put(ui, v) end
	if v.Root.Visible ~= shown then v.Root.Visible = shown end
	if not shown then return end
	left -= dt
	if left > 0 then return end
	table.remove(queue, 1)
	if #queue == 0 then
		v.Root.Visible = false
		v.Seat:ClearAllChildren()
	end
end

function Card.clear()
	table.clear(queue)
	total, left = 0, 0
	if view then view.Release(); view.Root:Destroy(); view = nil end
end

return Card
