--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/DuoBars
-- Multi-actor boss encounters (the Twin Sentinels): instead of one merged bar under three
-- overlapping names, each member gets its own row in the boss plate (sigil, name, health with its
-- recoverable layer, posture, status) and a matching overhead tag. Sigils are shapes, so the
-- pairing never relies on colour; row order follows the server's member list and never reshuffles.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local Kit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local Sakura = require(script.Parent:WaitForChild("SakuraKit") :: ModuleScript)
local InputMap = require(Shared:WaitForChild("Shared"):WaitForChild("InputMap") :: ModuleScript)

local Duo = {}
local C = Sakura.Colors
Duo.Sigils = table.freeze({ "◆", "▲", "■", "●" })
Duo.Replaced = table.freeze({ "Casing", "Health", "Posture", "HonoraryTitle" }) -- merged boss-bar parts

-- The values a row last wrote. Rows redraw every frame of the fight, so a property is written only when its value moves.
type Drawn = {
	Name: string?, Fill: number?, Recover: number?, Posture: number?, Broken: boolean?, Status: string?,
	Target: boolean?, Fallen: boolean?, Tag: boolean?,
}
export type Row = {
	Id: number, Sigil: string, Root: Frame, Name: TextLabel, Status: TextLabel, Fill: Frame, Recover: Frame,
	Posture: Frame, Stroke: UIStroke, Tag: BillboardGui?, Drawn: Drawn,
}
export type View = { Frame: Frame, Gui: ScreenGui, Root: Frame, Hint: TextLabel, Rows: { Row } }

-- Every lock hint made by Duo.new, so `below` finds one without searching the whole PlayerGui.
local hints: { [TextLabel]: boolean } = setmetatable({}, { __mode = "k" }) :: any

function Duo.new(frame: Frame, gui: ScreenGui): View
	local root = Kit.make("Frame", frame, { Name = "DuoStrip", Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, Visible = false }) :: Frame
	local hint = Kit.label(frame, "", 13, Kit.BodyFont, Kit.Palette.Muted, { Name = "DuoHint", Position = UDim2.fromOffset(0, 94), Size = UDim2.new(1, 0, 0, 16), Visible = false })
	hints[hint] = true
	return { Frame = frame, Gui = gui, Root = root, Hint = hint, Rows = {} }
end

-- Where a centre banner goes while a strip is up: just under the strip and its lock hint (post-F26
-- Step 4: "PERILOUS - DEFLECT" crossed both Twins' bars). The notice toast yields below it instead
-- (InterfaceController.YieldToast, step 6). Screen pixels; the banner is anchored at its centre.
function Duo.slot(hintBottom: number, floor: number): number
	return math.max(hintBottom + 22, floor)
end
function Duo.below(gui: ScreenGui): UDim2?
	local root, hint = gui.Parent, nil :: TextLabel?
	if root then
		for label in hints do
			if label:IsDescendantOf(root) then hint = label; break end
		end
	end
	-- No hint, or one in the lower half: the banner keeps its own slot.
	if not (hint and hint.Visible) or hint.AbsolutePosition.Y > gui.AbsoluteSize.Y * 0.5 then return nil end
	local y = Duo.slot(hint.AbsolutePosition.Y + hint.AbsoluteSize.Y, gui.AbsoluteSize.Y * 0.34 + gui.AbsolutePosition.Y)
	return UDim2.new(0.5, 0, 0, y - gui.AbsolutePosition.Y) -- the guis may differ by the top-bar inset
end

local function setReplaced(view: View, visible: boolean)
	for _, name in Duo.Replaced do
		local child = view.Frame:FindFirstChild(name)
		if child and child:IsA("GuiObject") then child.Visible = visible end
	end
end

function Duo.clear(view: View)
	for _, row in view.Rows do
		if row.Tag then row.Tag:Destroy() end
		row.Root:Destroy()
	end
	table.clear(view.Rows)
	view.Root.Visible, view.Hint.Visible = false, false
	setReplaced(view, true)
end

-- Builds one row per member; returns false (and leaves the merged bar) for a single boss.
function Duo.bind(view: View, members: { number }, lockKey: string): boolean
	Duo.clear(view)
	if #members < 2 then return false end
	local share = 1 / #members
	for i, id in members do
		local row = Kit.make("Frame", view.Root, { Name = "Member" .. i, Position = UDim2.new(share * (i - 1), if i > 1 then 10 else 0, 0, 0),
			Size = UDim2.new(share, -10, 1, 0), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.35, BorderSizePixel = 0 }) :: Frame
		local stroke = Kit.make("UIStroke", row, { Color = C.Gold, Thickness = 1, Transparency = 0.6 }) :: UIStroke
		local sigil = Duo.Sigils[(i - 1) % #Duo.Sigils + 1]
		local name = Kit.label(row, "", 17, Enum.Font.Garamond, C.Ivory, { Position = UDim2.fromOffset(8, 2), Size = UDim2.new(1, -78, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.3,
			TextScaled = true }) -- a long name shrinks a little; at full size FALLEN was printed over The Horned Bulwark
		Kit.make("UITextSizeConstraint", name, { MaxTextSize = 17, MinTextSize = 9 })
		local status = Kit.label(row, "", 12, Enum.Font.GothamBold, C.Gold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(84, 16), TextXAlignment = Enum.TextXAlignment.Right })
		local track = Kit.make("Frame", row, { Position = UDim2.fromOffset(8, 26), Size = UDim2.new(1, -16, 0, 12), BackgroundColor3 = C.Track, BorderSizePixel = 0 }) :: Frame
		local recover = Kit.make("Frame", track, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.Palette.Ember, BorderSizePixel = 0 }) :: Frame
		local fill = Kit.make("Frame", track, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Crimson, BorderSizePixel = 0 }) :: Frame
		local postureTrack = Kit.make("Frame", row, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 44), Size = UDim2.new(0.7, 0, 0, 5), BackgroundColor3 = C.Ink, BorderSizePixel = 0 }) :: Frame
		local posture = Kit.make("Frame", postureTrack, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Gold, BorderSizePixel = 0 }) :: Frame
		table.insert(view.Rows, { Id = id, Sigil = sigil, Root = row, Name = name, Status = status, Fill = fill, Recover = recover, Posture = posture, Stroke = stroke, Tag = nil, Drawn = {} })
	end
	view.Hint.Text = if lockKey ~= "" then string.format("[%s] lock a foe · flick to switch", lockKey) else "lock a foe · flick to switch"
	view.Root.Visible, view.Hint.Visible = true, true
	setReplaced(view, false)
	return true
end

-- Overhead tag matching the row: sigil + name above the actor's head.
local function tag(view: View, row: Row, entity: any): BillboardGui
	local height = entity.Model:GetExtentsSize().Y
	local billboard = Kit.make("BillboardGui", view.Gui, { Name = "DuoTag", Adornee = entity.Root, Size = UDim2.fromOffset(180, 26),
		StudsOffsetWorldSpace = Vector3.new(0, height * 0.55 + 1, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 140, ResetOnSpawn = false }) :: BillboardGui
	Kit.label(billboard, row.Sigil .. "  " .. string.upper(entity.Name), 16, Enum.Font.Garamond, C.Ivory, { Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0.15 })
	return billboard
end

function Duo.update(view: View, state: any, locked: any?, hidden: boolean)
	for _, row in view.Rows do
		local entity = state:Get(row.Id)
		local s = entity and entity.Snapshot
		if not entity or not s then continue end
		local drawn = row.Drawn
		if drawn.Name ~= entity.Name then
			row.Name.Text = row.Sigil .. "  " .. entity.Name
			drawn.Name = entity.Name
		end
		if not row.Tag and entity.Root then row.Tag = tag(view, row, entity) end
		-- A root that streams back in is a new part: move the tag onto it, or it stays on the old one, unseen.
		if row.Tag and entity.Root and row.Tag.Adornee ~= entity.Root then row.Tag.Adornee = entity.Root end
		local maximum = math.max(s.MaxHP, 1)
		local fallen = s.State == "KO"
		local life = entity.HeldHP or s.ActiveHP
		local fill = if fallen then 0 else math.clamp(life / maximum, 0, 1)
		if drawn.Fill ~= fill then
			row.Fill.Size = UDim2.fromScale(fill, 1)
			drawn.Fill = fill
		end
		local recover = if fallen then 0 else math.clamp((life + s.RecoverableHP) / maximum, 0, 1)
		if drawn.Recover ~= recover then
			row.Recover.Size = UDim2.fromScale(recover, 1)
			drawn.Recover = recover
		end
		local broken = s.State == "StanceBroken"
		local posture = if broken then 1 else math.clamp(s.Posture / math.max(s.PostureCapacity, 1), 0, 1)
		if drawn.Posture ~= posture then
			row.Posture.Size = UDim2.fromScale(posture, 1)
			drawn.Posture = posture
		end
		if drawn.Broken ~= broken then
			row.Posture.BackgroundColor3 = if broken then C.Ivory else C.Gold
			drawn.Broken = broken
		end
		local target = entity == locked
		local status = if fallen then "FALLEN" elseif broken then "BROKEN" elseif target then "◎ TARGET" else ""
		if drawn.Status ~= status then
			row.Status.Text = status
			drawn.Status = status
		end
		if drawn.Target ~= target then
			row.Stroke.Transparency, row.Stroke.Thickness = if target then 0 else 0.6, if target then 2 else 1
			drawn.Target = target
		end
		if drawn.Fallen ~= fallen then
			row.Root.BackgroundTransparency = if fallen then 0.7 else 0.35
			drawn.Fallen = fallen
		end
		local tagged = not hidden and not fallen
		if row.Tag and drawn.Tag ~= tagged then
			row.Tag.Enabled = tagged
			drawn.Tag = tagged
		end
	end
end

function Duo.lockKey(device: string): string
	return if device == "Touch" then "LOCK" else InputMap.label("Lock", device)
end

return table.freeze(Duo)
