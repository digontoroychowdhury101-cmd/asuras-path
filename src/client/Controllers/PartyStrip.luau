--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/PartyStrip
-- The other members of the local player's party, beside the vitals plate: a Garamond name over a
-- thin cinnabar trough each. A fallen member reads FALLEN over an empty trough; the leader carries
-- a muted "leader" tag (gilt is kept for focus). Hidden when the player is in no party.
-- Party data is the three attributes PartyService sets on every player: PartyId ("" for none),
-- PartyLeader (a userId) and PartyMembers (comma-separated userIds).
-- Orchestrator decision, creator may overrule: the key row sits under the plate, so the strip goes
-- to the plate's left on a wide screen and above it on touch or a narrow screen.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Forge = require(script.Parent:WaitForChild("HudForge") :: ModuleScript)
local Visibility = require(script.Parent:WaitForChild("HudVisibility") :: ModuleScript)

local PartyStrip = {}
local C = Forge.Color

PartyStrip.MaxRows = 2 -- a party of three: the player and two others
PartyStrip.Width = 150
PartyStrip.Pitch = 30 -- one row: a 16 px name, then the trough and its casing
PartyStrip.Gap = 18 -- between the strip and the plate
PartyStrip.Interval = 0.1 -- health refresh, seconds

export type Row = { Root: Frame, Name: TextLabel, Status: TextLabel, Fill: Frame, Drawn: { [string]: any } }
export type View = { Root: Frame, Rows: { Row } }
export type Member = { Id: number, Name: string, Leader: boolean, Fraction: number, Fallen: boolean, Present: boolean }

-- The other members, in the server's order, at most MaxRows of them. Empty when there is no party.
function PartyStrip.others(localId: number, partyId: string?, members: string?): { number }
	local list = {}
	if type(partyId) ~= "string" or partyId == "" or type(members) ~= "string" then return list end
	for _, text in string.split(members, ",") do
		local id = tonumber(text)
		if id and id ~= localId and #list < PartyStrip.MaxRows then table.insert(list, id) end
	end
	return list
end

-- Where the strip sits: to the plate's left with its bottom on the plate's, or above the plate's
-- left end when that would crowd the screen edge (or a thumb). Returns anchor x, y and the position.
function PartyStrip.place(plateX: number, plateY: number, plateW: number, plateH: number, screenW: number, touch: boolean): (number, number, number, number)
	local left = plateX - PartyStrip.Gap - PartyStrip.Width
	if not touch and left >= screenW * 0.12 then
		return 1, 1, plateX - PartyStrip.Gap, plateY + plateH
	end
	return 0, 1, plateX + plateW * 0.12, plateY - 6
end

-- A member's health from the replicated fighter, or from the character's Humanoid if no fighter is tracked.
local function reading(state: any, id: number, player: Player?): (number, boolean, boolean)
	local entity = state and state:Get(id)
	local snapshot = entity and entity.Snapshot
	if snapshot then
		local fallen = snapshot.State == "KO" or snapshot.ActiveHP <= 0
		return if fallen then 0 else math.clamp(snapshot.ActiveHP / math.max(snapshot.MaxHP, 1), 0, 1), fallen, true
	end
	local character = player and player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local fraction = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
		return fraction, fraction <= 0, true
	end
	return 0, false, false
end

function PartyStrip.new(gui: Instance): View
	local root = Forge.make("Frame", gui, { Name = "PartyStrip", AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(PartyStrip.Width, PartyStrip.Pitch * PartyStrip.MaxRows), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false }) :: Frame
	local rows: { Row } = {}
	for i = 1, PartyStrip.MaxRows do
		-- Row 1 sits lowest, nearest the plate.
		local frame = Forge.make("Frame", root, { Name = "Member" .. i, Position = UDim2.new(0, 0, 1, -PartyStrip.Pitch * i),
			Size = UDim2.new(1, 0, 0, PartyStrip.Pitch), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false }) :: Frame
		local name = Forge.text(frame, "", 15, Forge.TitleFont, C.Ivory, { Name = "MemberName", Size = UDim2.new(1, -56, 0, 16),
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
		local status = Forge.text(frame, "", 11, Forge.BodyFont, C.Muted, { Name = "Status", AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 2), Size = UDim2.fromOffset(56, 14), TextXAlignment = Enum.TextXAlignment.Right })
		local gauge = Forge.trough(frame, "Health", 3, 20, PartyStrip.Width - 6, 5, C.Cinnabar)
		table.insert(rows, { Root = frame, Name = name, Status = status, Fill = gauge.Fill, Drawn = {} })
	end
	return { Root = root, Rows = rows }
end

local function set(row: Row, key: string, value: any): boolean
	if row.Drawn[key] == value then return false end
	row.Drawn[key] = value
	return true
end

-- Draws the members; writes a property only when its value moved.
function PartyStrip.render(view: View, members: { Member })
	if view.Root.Visible ~= (#members > 0) then view.Root.Visible = #members > 0 end
	for i, row in view.Rows do
		local member = members[i]
		if set(row, "Shown", member ~= nil) then row.Root.Visible = member ~= nil end
		if member then
			if set(row, "Name", member.Name) then row.Name.Text = member.Name end
			local status = if member.Fallen then "FALLEN" elseif member.Leader then "leader" else ""
			if set(row, "Status", status) then
				row.Status.Text = status
				row.Status.TextColor3 = if member.Fallen then C.Ivory else C.Muted
			end
			if set(row, "Fill", member.Fraction) then row.Fill.Size = UDim2.fromScale(member.Fraction, 1) end
			local dim = member.Fallen or not member.Present
			if set(row, "Dim", dim) then row.Name.TextColor3 = if dim then C.Muted else C.Ivory end
		end
	end
end

function PartyStrip.start(state: any, gui: ScreenGui?): () -> ()
	local player = Players.LocalPlayer
	local hud = gui or player:WaitForChild("PlayerGui"):WaitForChild("AsuraHUD") :: ScreenGui
	-- The layer gate owns this wrapper's Visible; the strip inside it shows only with a party.
	local layer = Forge.make("Frame", hud, { Name = "PartyLayer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }) :: Frame
	local view = PartyStrip.new(layer)
	Visibility.register(layer, "Vitals")

	local connections: { RBXScriptConnection } = {}
	local names: { [number]: string } = {}
	local others: { number } = {}
	local function readParty()
		others = PartyStrip.others(player.UserId, player:GetAttribute("PartyId"), player:GetAttribute("PartyMembers"))
	end
	for _, attribute in { "PartyId", "PartyMembers", "PartyLeader" } do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(readParty))
	end
	readParty()

	local placed = ""
	local function place()
		local vitals = hud:FindFirstChild("Vitals") :: GuiObject?
		if not vitals then return end
		local p, s, g = vitals.AbsolutePosition - hud.AbsolutePosition, vitals.AbsoluteSize, hud.AbsoluteSize
		local ax, ay, x, y = PartyStrip.place(p.X, p.Y, s.X, s.Y, g.X, UserInputService.TouchEnabled)
		local key = string.format("%d,%d,%d,%d", ax, ay, math.round(x), math.round(y))
		if key == placed then return end
		placed = key
		view.Root.AnchorPoint = Vector2.new(ax, ay)
		view.Root.Position = UDim2.fromOffset(math.round(x), math.round(y))
	end

	local alive = true
	local loop = task.spawn(function()
		while alive do
			local members: { Member } = {}
			if #others > 0 then
				place()
				local leader = tonumber(player:GetAttribute("PartyLeader"))
				for _, id in others do
					local other = Players:GetPlayerByUserId(id)
					if other then names[id] = other.DisplayName end
					local fraction, fallen, present = reading(state, id, other)
					table.insert(members, { Id = id, Name = names[id] or "Away", Leader = id == leader,
						Fraction = math.round(fraction * 200) / 200, Fallen = fallen, Present = present and other ~= nil })
				end
			end
			PartyStrip.render(view, members)
			task.wait(PartyStrip.Interval)
		end
	end)

	return function()
		if not alive then return end
		alive = false
		task.cancel(loop)
		for _, connection in connections do connection:Disconnect() end
		table.clear(connections)
		layer:Destroy()
	end
end

return table.freeze(PartyStrip)
