--!nonstrict
-- Lune regression for the December 2026 UI rebuild (outputs/research/ui-rebuild/DESIGN.md):
-- the forged HUD kit, the appearance screen, the title screen's flow and the server side that
-- dresses the live character in the chosen looks. Pure functions run; the rest is source wiring.
-- Run from the project root: lune run tools/test_ui_rebuild.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function src(path: string): string return fs.readFile(path) end
local function has(path: string, text: string): boolean return string.find(src(path), text, 1, true) ~= nil end
local C = "src/client/Controllers/"

-- 1. HudForge: tracked capitals and the one-ornament palette.
local Forge = luau.load(src(C .. "HudForge.luau"), { debugName = "HudForge", environment = {
	Color3 = roblox.Color3, Enum = roblox.Enum, utf8 = utf8, string = string, table = table, math = math,
} })()
local thin = utf8.char(0x2009)
check("tracked spaces letters with thin spaces", Forge.tracked("Shen") == table.concat({ "S", "H", "E", "N" }, thin))
check("tracked keeps a wider gap between words", string.find(Forge.tracked("Asura's Path"), "S" .. thin .. thin .. thin .. "P", 1, true) ~= nil)
check("gilt is reserved for focus (one accent)", Forge.Color.Gilt ~= Forge.Color.Bronze)
check("the wheel seal is the rendered medallion", type(Forge.SealImage) == "string" and string.find(Forge.SealImage, "rbxassetid://", 1, true) == 1)
check("names are set in Garamond", Forge.TitleFont == roblox.Enum.Font.Garamond)

-- The Codex plate (orchestrator, 20 Dec 2026: the plain Ink button gets the HUD's forged treatment). Lune's
-- instances carry no signals, so a table stands in for each one.
do
	local function signal()
		local fns = {}
		return { Connect = function(_, fn) table.insert(fns, fn) end, Fire = function() for _, fn in fns do fn() end end }
	end
	local function new(class: string): any
		local o = { ClassName = class, Kids = {}, MouseEnter = signal(), MouseLeave = signal(), SelectionGained = signal(), SelectionLost = signal() }
		return setmetatable(o, { __newindex = function(t, k, v) rawset(t, k, v); if k == "Parent" and v then table.insert(v.Kids, t) end end })
	end
	local function kid(o: any, name: string): any
		for _, k in o.Kids do if k.Name == name or k.ClassName == name then return k end end
		return nil
	end
	local F = luau.load(src(C .. "HudForge.luau"), { debugName = "HudForge", environment = {
		Instance = { new = new }, Color3 = roblox.Color3, Enum = roblox.Enum, UDim = roblox.UDim, UDim2 = roblox.UDim2, Vector2 = roblox.Vector2,
		ColorSequence = roblox.ColorSequence, NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		utf8 = utf8, string = string, table = table, math = math,
	} })()
	local w, h = 120, 30
	local plate = F.plate(new("ScreenGui"), "CodexButton", "Codex", w, h)
	local label, tab, rim = kid(plate, "Label"), kid(plate, "KeyTab"), kid(plate, "UIStroke")
	check("plate: lacquer TextButton with no engine tint or text", plate.ClassName == "TextButton" and plate.Text == "" and plate.AutoButtonColor == false
		and plate.BackgroundColor3 == F.Color.Lacquer)
	check("plate: the rendered wheel seal rides its left end", kid(plate, "Seal") and kid(plate, "Seal").Image == F.SealImage and kid(plate, "Seal").Position.X.Offset < h / 2)
	check("plate: name in tracked Garamond, shrinking to fit", label and label.Text == F.tracked("Codex") and label.Font == roblox.Enum.Font.Garamond
		and label.TextScaled and kid(label, "UITextSizeConstraint").MaxTextSize == 16)
	check("plate: key tab and chisel end", tab and kid(tab, "Key") and tab.AnchorPoint.X == 1 and kid(plate, "Chisel"))
	check("plate: the name box ends before the key tab", label.Position.X.Offset + w + label.Size.X.Offset <= w + tab.Position.X.Offset - tab.Size.X.Offset)
	check("plate: bronze rim at rest", rim.Color == F.Color.Bronze)
	plate.MouseEnter:Fire()
	local hovered = rim.Color == F.Color.Gilt
	plate.MouseLeave:Fire()
	local rest = rim.Color == F.Color.Bronze
	plate.SelectionGained:Fire()
	check("plate: gilt only on hover or gamepad focus, with no default selection box", hovered and rest and rim.Color == F.Color.Gilt
		and plate.SelectionImageObject and plate.SelectionImageObject.BackgroundTransparency == 1)
	local dialogue = src(C .. "DialogueController.luau")
	check("the Codex button is the forged plate in its HudLayout region", string.find(dialogue, 'Forge.plate(ui.Gui,"CodexButton","Codex",slot.Size[1],slot.Size[2])', 1, true) ~= nil
		and not string.find(dialogue, "Kit.Palette.Ink", 1, true))
	local controls = src(C .. "ControlsCard.luau")
	check("the Controls pill is the same forged plate, key in its tab", string.find(controls, 'Forge.plate(ui.Gui, "ControlsPill", "Controls"', 1, true) ~= nil
		and string.find(controls, 'FindFirstChild("KeyTab")', 1, true) ~= nil and not string.find(controls, "self.Pill.Text", 1, true))
end

-- The title sky: every face credited by its current ID (a re-upload that missed the credits, or
-- the credits that missed a re-upload, fails here), and no Part-built peaks in front of the
-- rendered ranges.
local titleScene = src("src/loading/TitleScene.luau")
local credits = src("assets/CREDITS.md")
local faces = 0
for face, id in string.gmatch(titleScene, 'Skybox(%a%a) = "rbxassetid://(%d+)"') do
	faces += 1
	check("title sky " .. face .. " " .. id .. " is credited", string.find(credits, face .. " " .. id, 1, true) ~= nil)
end
check("title sky has six faces", faces == 6)
check("the title builds no Part peaks or far ridge", not string.find(titleScene, "buildPeaks", 1, true) and not string.find(titleScene, "FarRidge", 1, true))

-- The title kit (Blender torii, field and mound): every uploaded piece is in the library Rojo maps
-- beside TitleScene, under the name TitleScene asks for, with its mesh and the torii's maps.
local kitJson = src("assets/TITLE_KIT_UPLOADED.json")
local library = src("assets/models/AsuraTitleKit.rbxmx")
check("the title kit is mapped beside TitleScene", string.find(src("default.project.json"),
	'"TitleKit": {%s*"$path": "assets/models/AsuraTitleKit.rbxmx"') ~= nil)
local pieceCount = 0
for name, body in string.gmatch(kitJson, '"(SM_Title[%w_]+)": (%b{})') do
	pieceCount += 1
	local mesh = string.match(body, '"mesh": (%d+)')
	check("title kit " .. name .. " is in the library", string.find(library, '<string name="Name">' .. name .. "</string>", 1, true) ~= nil)
	check("title kit " .. name .. " carries its mesh", mesh ~= nil and string.find(library, "rbxassetid://" .. mesh, 1, true) ~= nil)
	check("title kit " .. name .. " is asked for by TitleScene", string.find(titleScene, '"' .. name .. '"', 1, true) ~= nil)
	local tris = tonumber(string.match(body, '"tris": (%d+)'))
	local largest = 0
	for v in string.gmatch(string.match(body, '"size": (%b[])') or "", "[%d%.]+") do largest = math.max(largest, tonumber(v) or math.huge) end
	check("title kit " .. name .. " fits a MeshPart", tris ~= nil and tris <= 18000 and largest > 0 and largest <= 2048)
	for _, map in { "color", "normal", "roughness" } do
		local id = string.match(body, '"' .. map .. '": (%d+)')
		if id then check("title torii " .. map .. " map is in the library", string.find(library, "rbxassetid://" .. id, 1, true) ~= nil) end
	end
end
check("title kit has the torii, mound, three field panels and the two relics", pieceCount == 7)
check("the title keeps its Part torii and field without the kit", string.find(titleScene, '"ToriiKasagi"', 1, true) ~= nil and string.find(titleScene, '"Plain"', 1, true) ~= nil)

-- 2. Appearance screen: options, stepping and the shot.
local catalog = { Cosmetics = {} }
for _, id in { "Skin_Light", "Skin_Tan", "Skin_Deep", "Hair_None", "Hair_Crop", "Hair_Sweep", "Wrap_White", "Wrap_Crimson", "Wrap_Cyan", "Wrap_Gold",
	"Accessory_None", "Accessory_RedBand", "Accessory_CyanBand", "Accessory_GoldBand" } do catalog.Cosmetics[id] = { id = id } end
local stubScript = { Parent = { WaitForChild = function(_, n) return n end } }
local service = { WaitForChild = function(self) return self end, AsurasPath = nil }
service.AsurasPath = { Shared = { WaitForChild = function() return "Effects" end } }
local Creation = luau.load(src(C .. "CharacterCreation.luau"), { debugName = "CharacterCreation", environment = {
	game = { GetService = function() return service end }, script = stubScript,
	require = function(m) return if m == "ShopCatalog" or m == service then catalog elseif m == "HudForge" then Forge else {} end,
	CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Color3 = roblox.Color3, Enum = roblox.Enum, table = table, math = math, string = string,
} })()
local wraps = Creation.Rows[3]
check("rows cover the four saved looks", #Creation.Rows == 4 and Creation.Rows[1].Slot == "Skin" and Creation.Rows[4].Slot == "Accessory")
check("only owned looks are offered", #Creation.owned(wraps, { Wrap_White = true, Wrap_Gold = true }) == 2)
check("every free look is offered to a new profile", #Creation.owned(Creation.Rows[2], { Hair_None = true, Hair_Crop = true, Hair_Sweep = true }) == 3)
check("stepping wraps forward", Creation.step({ "a", "b", "c" }, "c", 1) == "a")
check("stepping wraps backward", Creation.step({ "a", "b", "c" }, "a", -1) == "c")
check("an unknown current steps from the first", Creation.step({ "a", "b" }, "zz", 1) == "b")
for slot, id in Creation.Defaults do
	check("default " .. slot .. " is a named option", Creation.Names[id] ~= nil)
end
local body = roblox.CFrame.new(10, 5, 10)
local shot = Creation.shot(body)
check("the shot stands in front of the character", (shot.Position - body.Position).Magnitude > 6)
check("the shot looks back toward the character", shot.LookVector:Dot((body.Position - shot.Position).Unit) > 0.95)
local creation = src(C .. "CharacterCreation.luau")
check("looks are saved through EquipCosmetic only", string.find(creation, 'action = "EquipCosmetic"', 1, true) ~= nil
	and not string.find(creation, "BuyCosmetic", 1, true))
check("creation names are this game's, not the arena's", not string.find(creation, "competition", 1, true) and not string.find(creation, "Champion", 1, true))
check("creation parks input and frees it", string.find(creation, 'input:SetMenu(true, "Creation")', 1, true) and string.find(creation, 'input:SetMenu(false, "Creation")', 1, true))
check("creation clears its camera shot", string.find(creation, "camera.DialogueFrame = nil", 1, true) ~= nil)

-- 3. The server dresses the live character in the chosen looks.
local look = src("src/server/FighterAppearance.luau")
check("appearance reads the four look attributes", string.find(look, 'Skin = "AsuraSkin", Hair = "AsuraHair", Wrap = "AsuraWrap", Accessory = "AsuraAccessory"', 1, true) ~= nil)
check("defaults keep the original wanderer", string.find(look, "Skin_Tan = SKIN", 1, true) and string.find(look, "Wrap_White = WRAP", 1, true)
	and string.find(look, 'chosen(model, "Hair") or "Hair_Crop"', 1, true))
check("a look change rebuilds attire and re-dresses armour", string.find(look, "attire:Destroy()\n\t\tAppearance.Apply(model, connections)\n\t\tif redress then redress(model) end", 1, true) ~= nil)
check("spawn and equip both apply the looks", select(2, string.gsub(src("src/server/CharacterService.luau"), "Appearance%.Look%(", "")) == 2)
check("armour keeps the headband", has("src/server/ArmorSkin.luau", "Headband = true, BandTail = true"))

-- 4. Title screen flow.
local title = src(C .. "TitleScreen.luau")
local boot = src("src/client/Bootstrap.client.luau")
check("title adopts the loading screen's live field, or builds one", string.find(title, "local live = TitleScene.Live", 1, true)
	and string.find(title, "TitleScene.build()", 1, true) and string.find(title, "TitleMotion.start(scene, camera)", 1, true))
local loading = src("src/loading/Loading.client.luau")
check("the loading screen is the 3D field", string.find(loading, "pcall(TitleScene.build)", 1, true) and string.find(loading, "TitleScene.Live = {", 1, true))
-- Handover check, 4 Dec: lifted on build, the field showed a default blue sky, then a sky-coloured sheen along the far
-- ground for six seconds until its textures streamed in.
do
	local preload = string.find(loading, "ContentProvider:PreloadAsync(content)", 1, true)
	local lift = string.find(loading, "TweenService:Create(background, TweenInfo.new(2.4", 1, true)
	check("the loading veil lifts only after the field's content has loaded", preload ~= nil and lift ~= nil and preload < lift
		and string.find(loading, "MaterialService:GetBaseMaterialOverride(", 1, true) ~= nil
		and string.find(loading, "FIELD_PRELOAD_CAP", 1, true) ~= nil)
	check("the loading text waits for the field before dissolving", string.find(loading, "if not fieldPending and player:GetAttribute(\"AsuraClientReady\") == true", 1, true) ~= nil)
end
check("title stops the motion and restores lighting", string.find(title, "stop()\n\tTitleScene.destroy(scene)", 1, true) ~= nil)
check("title offers exactly Begin Journey and Settings", string.find(title, '{ "Begin Journey", "Settings" }', 1, true) ~= nil)
-- Play check, 4 Dec: Muted menu text and the light wash vanished into the sunset behind the block.
check("unfocused title items are Bone, not Muted", string.find(title, "if on then C.Ivory else C.Bone", 1, true) ~= nil
	and not string.find(title, "TextColor3 = C.Muted", 1, true))
check("title wash stays deep across the block", string.find(title, "NumberSequenceKeypoint.new(0.5, 0.52)", 1, true) ~= nil)
-- The title review (4 Dec) saw a one-frame drop in brightness as the title appeared: the wash came on whole.
check("title wash fades in rather than appearing in one frame", string.find(title, 'Name = "Wash", Size = UDim2.fromScale(0.55, 1), BackgroundColor3 = C.Lacquer, BorderSizePixel = 0, BackgroundTransparency = 1', 1, true) ~= nil
	and string.find(title, "TweenService:Create(wash, slow, { BackgroundTransparency = 0 }):Play()", 1, true) ~= nil)
-- Creator, 4 Dec: "the game title font should be more elaborate and intricate". The name is now the engraved wordmark.
check("title wordmark is two uploaded layers", string.find(titleScene, 'TitleScene.WordmarkFill = "rbxassetid://83288809464583"', 1, true) ~= nil
	and string.find(titleScene, 'TitleScene.WordmarkOrnament = "rbxassetid://76185029372030"', 1, true) ~= nil
	and string.find(titleScene, "function TitleScene.wordmark(", 1, true) ~= nil)
check("title menu shows the wordmark, not a Garamond name", string.find(title, "TitleScene.wordmark(block", 1, true) ~= nil
	and not string.find(title, "Forge.tracked(Title.Name)", 1, true))
check("loading plate shows the wordmark", string.find(loading, ".wordmark(plate", 1, true) ~= nil)
check("the title's wash fades in as the loading screen's fades out, so the field never flashes bare", string.find(loading, 'wash.Name = "Wash"', 1, true)
	and string.find(title, 'loading:FindFirstChild("Wash")', 1, true) and string.find(title, "wash.BackgroundTransparency = 1 - under.BackgroundTransparency", 1, true)
	and not string.find(title, "gui.Enabled = false\n\t\twhile loading.Parent", 1, true))
check("no key reaches the menu while the loading screen hides it", string.find(title, "if not (gui.Enabled and block.Visible) then return", 1, true) ~= nil)
check("title raises and clears TitleActive", string.find(title, "ui.TitleActive = true", 1, true) and string.find(title, "ui.TitleActive = false", 1, true))
check("title uses no deprecated scheduler", not string.find(title, "%f[%w.]wait%(") and not string.find(title, "%f[%w.]spawn%(") and not string.find(title, "%f[%w.]delay%("))
check("game lighting pauses under the title", string.find(boot, "if not ui.TitleActive then weather:Update(frame); environment:Update(frame) end", 1, true) ~= nil)
check("opening runs title, newcomer creation, then prologue", string.find(boot, "TitleScreen.Run(ui, input", 1, true)
	and string.find(boot, "Creation.Open(ui, input, camera, shopRemote)\n\telse", 1, true) and string.find(boot, "\tPrologue.Play(ui, input, camera)", 1, true))
check("respite reaches the appearance screen", has(C .. "PauseMenu.luau", 'route(main, 9, "Appearance"') and string.find(boot, "ui.OnAppearance = function()", 1, true))
check("respite stays shut under the title and creation", has(C .. "PauseMenu.luau", "ui.TitleActive == true or ui.CreationOpen == true"))
check("region banners wait for the title and creation to close", has(C .. "InterfaceController.luau", "if self.TitleActive == true or self.CreationOpen == true then return end"))
check("the HUD hides under the title and creation", has(C .. "HudVisibility.luau", "ui.TitleActive == true or ui.CreationOpen == true"))

-- 5. HUD: forged troughs on the vitals and boss bar, Garamond names.
local ic = src(C .. "InterfaceController.luau")
check("vitals use forged troughs", string.find(ic, 'Forge.trough(frame, "Health", h.X, h.Y, h.W, h.H, BLOOD, true)', 1, true) ~= nil)
check("flask has its gourd", string.find(ic, 'Forge.gourd(frame, "Gourd"', 1, true) ~= nil)
check("boss name is tracked Garamond", string.find(ic, "self.BossTitle.Text = Forge.tracked(", 1, true) ~= nil)
check("boss bar carries the wheel seal", string.find(ic, 'Forge.wheel(casing, "Seal"', 1, true) ~= nil)
check("menu titles are Garamond", has(C .. "HudKit.luau", "HudKit.TitleFont = Enum.Font.Garamond"))

-- 6. Rojo maps each controller by name: an unmapped module never reaches Studio and Bootstrap's require fails.
local project = src("default.project.json")
for _, name in { "HudForge", "TitleScreen", "CharacterCreation" } do
	check(name .. " is mapped into the place", string.find(project, '"src/client/Controllers/' .. name .. '.luau"', 1, true) ~= nil)
end
for _, name in { "TitleScene", "TitleMotion" } do
	check(name .. " is mapped into ReplicatedFirst for the loading screen", string.find(project, '"src/loading/' .. name .. '.luau"', 1, true) ~= nil)
end

check("the item name steps back while inspection is on one part", has(C .. "ArsenalEquipment.luau", 'GetAttributeChangedSignal("InspectionFocus")'))
for _, name in { "TitleScreen", "CharacterCreation" } do
	local body = src(C .. name .. ".luau")
	check(name .. " binds menu keys above the camera and sinks them", string.find(body, "BindActionAtPriority(MENU_ACTION", 1, true)
		and string.find(body, "table.unpack(InputMap.menuKeys())", 1, true) and string.find(body, "UnbindAction(MENU_ACTION)", 1, true)
		and not string.find(body, "InputBegan", 1, true))
end
do -- Studio item 10: desktop Esc opens Roblox's menu and never reaches the screen, so Backspace cancels.
	local body = src(C .. "CharacterCustomise.luau")
	check("the appearance screen cancels on Backspace and says so", string.find(body, "Enum.KeyCode.Backspace, table.unpack(InputMap.menuKeys())", 1, true) ~= nil
		and string.find(body, 'if io.KeyCode == Enum.KeyCode.Backspace then "Back"', 1, true) ~= nil
		and string.find(body, "Backspace  cancel", 1, true) ~= nil and not string.find(body, "Esc  cancel", 1, true))
end
check("the catalog is required where Rojo maps it (beside Shared)", string.find(src(C .. "CharacterCreation.luau"), ':WaitForChild("AsurasPath"):WaitForChild("ShopCatalog")', 1, true) ~= nil)

-- DuoBars: a Twin whose root streams out and back gets a new root part; the overhead tag must follow
-- it (Expansion M4-02, acceptance 6), and a root that is gone leaves the tag where it was.
do
	local function object(props)
		local o = props or {}
		o.Destroy = function() o.Destroyed = true end
		o.FindFirstChild = function() return nil end
		o.SetAttribute = function(_, k, v) o["@" .. k] = v end -- DuoBars marks the strip's depth
		return o
	end
	local auto = setmetatable({}, { __index = function(t, k) local v = setmetatable({}, { __index = function(_, j) return j end }); rawset(t, k, v); return v end })
	local Kit = { BodyFont = "Body", Palette = { Muted = 0, Ember = 0 },
		make = function(_, parent, props) local o = object(props); o.Parent = parent; return o end,
		label = function(parent, text, _, _, _, props) local o = object(props); o.Parent, o.Text = parent, text; return o end }
	local box = function(...) return { ... } end
	local folder = { WaitForChild = function(self, name) return self[name] end }
	folder.HudKit, folder.SakuraKit = Kit, { Colors = setmetatable({}, { __index = function() return 0 end }) }
	local shared = { WaitForChild = function(self, name) return self[name] end }
	shared.Shared = { WaitForChild = function() return { label = function() return "Q" end } end }
	local DuoBars = luau.load(src(C .. "DuoBars.luau"), { debugName = "DuoBars", environment = {
		script = { Parent = folder }, require = function(m) return m end, Enum = auto, Vector3 = roblox.Vector3,
		UDim2 = { new = box, fromOffset = box, fromScale = box }, Vector2 = { new = box },
		game = { GetService = function() return { WaitForChild = function() return shared end } end },
	} })()
	local function twin(id, name, root)
		return { Id = id, Name = name, Root = root, Model = { GetExtentsSize = function() return roblox.Vector3.new(4, 9, 4) end },
			Snapshot = { State = "Idle", MaxHP = 1000, ActiveHP = 800, RecoverableHP = 0, Posture = 0, PostureCapacity = 300 } }
	end
	local first, back = { Name = "first root" }, { Name = "streamed back" }
	local tracked = { [-1] = twin(-1, "Marshal Voss", first), [-2] = twin(-2, "The Horned Bulwark", { Name = "ox" }) }
	local state = { Get = function(_, id) return tracked[id] end }
	local view = DuoBars.new(object(), object())
	DuoBars.bind(view, { -1, -2 }, "Q")
	DuoBars.update(view, state, nil, false)
	local row = view.Rows[1]
	check("the duo tag starts on the Twin's root", row.Tag and row.Tag.Adornee == first)
	tracked[-1] = twin(-1, "Marshal Voss", nil)
	DuoBars.update(view, state, nil, false)
	check("a root that streamed out leaves the tag in place", row.Tag.Adornee == first)
	tracked[-1] = twin(-1, "Marshal Voss", back)
	DuoBars.update(view, state, nil, false)
	check("the duo tag follows a root that streamed back in", row.Tag.Adornee == back)
end

-- Creation: the button and its hint sit on a corner scrim, not straight on the lit world, and the
-- scrim fades out before its top and left edges so it draws no box.
do
	local creation = src(C .. "CharacterCreation.luau")
	local shadeAt = string.find(creation, 'Name = "CornerShade"', 1, true)
	local confirmAt = string.find(creation, 'Name = "Confirm"', 1, true)
	check("creation has a corner scrim drawn under the button", shadeAt ~= nil and confirmAt ~= nil and shadeAt < confirmAt)
	check("the corner scrim is clear along its top and left edges", string.find(creation, "NumberSequenceKeypoint.new(0.5, 1)", 1, true) ~= nil)
	check("the creation hint carries a firm stroke", string.find(creation, "TextStrokeTransparency = 0.3", 1, true) ~= nil)
end

-- Customisation screen (item 7): loads with stubbed services, frames the creation shot, and keeps
-- the wiring the review fixed: Cancel on every close, everything unbound, no combat keys.
do
	local function node(name: string): any
		return { Name = name, WaitForChild = function(_, child) return node(child) end }
	end
	local Rules = require("../src/shared/LookRules")
	local Customise = luau.load(src(C .. "CharacterCustomise.luau"), { debugName = "CharacterCustomise", environment = {
		game = { GetService = function(_, name) return node(name) end }, script = { Parent = node("Controllers") },
		require = function(m) return if m.Name == "LookRules" then Rules elseif m.Name == "ShopCatalog" then catalog
			elseif m.Name == "HudForge" then Forge elseif m.Name == "CharacterCreation" then Creation else {} end,
		assert = assert, CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Color3 = roblox.Color3, Enum = roblox.Enum,
		table = table, math = math, string = string, task = task, type = type, tostring = tostring,
	} })()
	local front = Customise.shot(body, 0)
	check("customise frames the creation shot when unturned", (front.Position - Creation.shot(body).Position).Magnitude < 1e-3)
	local behind = Customise.shot(body, math.pi)
	check("turned half round, the shot stands behind the character", (behind.Position - body.Position):Dot(body.LookVector) < -6)
	check("turned shots still look at the character", behind.LookVector:Dot((body.Position - behind.Position).Unit) > 0.95)
	check("Apply waits longer than the profile store's own wait", Customise.ApplyWait > 10)
	local custom = src(C .. "CharacterCustomise.luau")
	local _, cancels = string.gsub(custom, 'remote:FireServer%(%{ action = "Cancel" %}%)', "")
	check("customise sends Cancel on every close that is not an Apply", cancels == 1 and string.find(custom, "closing = true", 1, true) ~= nil)
	check("customise unbinds both actions and clears its shot", string.find(custom, "UnbindAction(MENU_ACTION); ContextActionService:UnbindAction(TURN_ACTION)", 1, true) ~= nil
		and string.find(custom, "camera.DialogueFrame = nil", 1, true) ~= nil and string.find(custom, 'input:SetMenu(false, "Customise")', 1, true) ~= nil)
	local keys = {}
	for key in string.gmatch(custom, "Enum%.KeyCode%.(%w+)") do keys[key] = true end
	-- Backspace is the house back key (Respite, dialogue, altar), never a combat bind.
	check("customise turns on the right stick only, leaving combat keys to InputMap", keys.Thumbstick2 and next(keys, nil) ~= nil and (function()
		for key in keys do if key ~= "Thumbstick2" and key ~= "Backspace" then return false end end
		return true
	end)())
	check("touch hit targets clear 44 pt at the smallest touch scale", (tonumber(string.match(custom, "if touch then (%d+) else 44")) or 0) * 0.68 >= 44)
	check("dying closes the screen as a Cancel", string.find(custom, 'humanoid.Died:Connect(function() task.spawn(press, "Cancel") end)', 1, true) ~= nil)
	local boot = src("src/client/Bootstrap.client.luau")
	check("Respite appearance opens customise and falls back to creation", string.find(boot, "Customise.Open(ui, input, camera, lookRemote)", 1, true) ~= nil
		and string.find(boot, "Creation.Open(ui, input, camera, shopRemote)", 1, true) ~= nil and not string.find(boot, 'local Customise = require', 1, true))
end

print(string.format("ui rebuild: %d passed, %d failed", passed, failed))
if failed > 0 then error("ui rebuild failed") end
