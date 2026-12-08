--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/CourtAftermath
-- Canon map, slice 1 (docs/canon/CANON_MAP.md section 5). For the local player only: once WorldService lists a
-- court's boss in this player's Kit.Attribute, that court's carving shows its second reading and the court's fires are
-- out. The court belongs to the server (BossArenas). This script hides the carving's SurfaceGui under its own copy,
-- switches off the braziers' lights and adds a thin smoke, and puts all of it back if the boss leaves the attribute
-- (a reset profile in a Studio test). Parts stream in and out, so each piece is changed again when it arrives.
-- A court with Fills also darkens the arena's overhead fill lanterns over its floor. They live in AsuraArenaLighting,
-- outside the court, so they are found by tag and marked with Kit.DousedAttribute, which LandscapeBudget honours.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Root = ReplicatedStorage:WaitForChild("AsurasPath")
local Shared = Root:WaitForChild("Shared")
local Config = require(Root:WaitForChild("Config") :: ModuleScript) :: any
local Kit = require(Shared:WaitForChild("CourtAftermath") :: ModuleScript)
local Narrative = require(Shared:WaitForChild("NarrativeCatalog") :: ModuleScript) :: any
local World = require(Shared:WaitForChild("WorldDefinitions") :: ModuleScript) :: any

type State = {
	Court: Kit.Court,
	Model: Instance,
	Unwatch: () -> (),
	UnwatchFills: () -> (),
	Lights: { [Instance]: boolean }, -- lights and fire smoke this client switched off
	Guis: { [Instance]: boolean }, -- the server's carving guis this client hid
	Made: { [Instance]: boolean }, -- what this client made
}

-- The arena's fill lanterns: list() is every tagged light there now, watch(handler) connects handler to tagged lights
-- that arrive (streaming) and returns its disconnect, arena(boss) is that boss's Arena (Center and Size).
type Fills = {
	list: () -> { Instance },
	watch: ((Instance) -> ()) -> () -> (),
	arena: (string) -> any,
}

-- The courts of this client. step(felled) changes each court whose boss is in felled and puts the rest back.
-- find(name) is the court model of that name as the server has it now (nil before it is built); a court whose model
-- was replaced or removed is let go and found again. watch(model, handler) connects handler to the model's
-- DescendantAdded and returns its disconnect. carvings is NarrativeCatalog.Carvings; say(line) logs. fills, when given,
-- reaches the arena's fill lanterns for courts with Fills.
local function newClient(find: (string) -> Instance?, carvings: { [string]: any },
	watch: (Instance, (Instance) -> ()) -> () -> (), say: (string) -> (), fills: Fills?)
	local states: { [string]: State } = {}
	local client = {}

	local function weak(): { [Instance]: boolean }
		return setmetatable({}, { __mode = "k" }) :: any
	end
	local function rgb(values: { number }): Color3
		return Color3.fromRGB(values[1], values[2], values[3])
	end
	-- The court piece (a direct child of the model) that holds d.
	local function pieceOf(model: Instance, d: Instance): Instance?
		local node: Instance? = d
		while node and node.Parent ~= model do
			node = node.Parent
		end
		return node
	end
	local function line(gui: Instance, name: string, text: string, band: { Y: number, H: number }, font: Enum.Font, colour: Color3)
		local label = Instance.new("TextLabel")
		label.Name = name
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, band.Y)
		label.Size = UDim2.fromScale(Kit.Layout.Width, band.H)
		label.BackgroundTransparency = 1
		label.Text = text
		label.TextWrapped = true
		label.TextScaled = true
		label.Font = font
		label.TextColor3 = colour
		label.Parent = gui
	end

	-- The carving with its second reading under it, on the same face, in the same hand; the server's copy is hidden.
	local function readTablet(state: State, part: BasePart)
		local text, after = Kit.reading(state.Court, carvings)
		if not text or not after then
			return
		end
		local source: SurfaceGui? = nil
		for _, child in part:GetChildren() do
			if child:IsA("SurfaceGui") and child.Name ~= Kit.ReadingName then
				source = child :: SurfaceGui
				if (child :: SurfaceGui).Enabled then
					state.Guis[child] = true;
					(child :: SurfaceGui).Enabled = false
				end
			end
		end
		if part:FindFirstChild(Kit.ReadingName) then
			return
		end
		local gui = Instance.new("SurfaceGui")
		gui.Name = Kit.ReadingName
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.Face = if source then source.Face else Enum.NormalId.Back
		gui.LightInfluence = if source then source.LightInfluence else 0.6
		gui.PixelsPerStud = if source then source.PixelsPerStud else 40
		gui.MaxDistance = if source then source.MaxDistance else 70
		local label = if source then source:FindFirstChildOfClass("TextLabel") else nil
		local font = if label then label.Font else Enum.Font.Antique
		line(gui, "Carving", text, Kit.Layout.Carving, font, if label then label.TextColor3 else rgb(Kit.OldCut))
		line(gui, "SecondReading", after, Kit.Layout.Reading, font, rgb(Kit.FreshCut))
		gui.Parent = part
		state.Made[gui] = true
	end

	-- A brazier whose fire is out: its lights and its fire's smoke column off, and a thin smoke.
	local function douse(state: State, part: BasePart)
		for _, child in part:GetChildren() do
			if child:IsA("Light") and (child :: Light).Enabled then
				state.Lights[child] = true;
				(child :: Light).Enabled = false
			elseif child:IsA("Smoke") and child.Name ~= Kit.SmokeName and (child :: Smoke).Enabled then
				state.Lights[child] = true;
				(child :: Smoke).Enabled = false
			end
		end
		if not part:FindFirstChild(Kit.SmokeName) then
			local smoke = Instance.new("Smoke")
			smoke.Name = Kit.SmokeName
			smoke.Size = Kit.Smoke.Size
			smoke.RiseVelocity = Kit.Smoke.RiseVelocity
			smoke.Opacity = Kit.Smoke.Opacity
			smoke.Color = rgb(Kit.Smoke.Color)
			smoke.Parent = part
			state.Made[smoke] = true
		end
	end

	-- A fill lantern over this court's floor: off, and marked so LandscapeBudget keeps it off.
	local function dim(state: State, light: Instance)
		if not fills or not state.Court.Fills or not light:IsA("Light") then
			return
		end
		local holder = light.Parent
		if not holder or not holder:IsA("BasePart") then
			return
		end
		local at = (holder :: BasePart).Position
		if not Kit.overFloor(fills.arena(state.Court.Boss), at.X, at.Z) then
			return
		end
		state.Lights[light] = true
		light:SetAttribute(Kit.DousedAttribute, true);
		(light :: Light).Enabled = false
	end

	-- Idempotent: runs again for every descendant that streams in, the ones made here included.
	local function apply(state: State, piece: Instance)
		if not piece:IsA("BasePart") then
			return
		end
		local court = state.Court
		if court.Tablet and piece.Name == court.Tablet then
			readTablet(state, piece :: BasePart)
		end
		if Kit.isCold(court, piece.Name) then
			douse(state, piece :: BasePart)
		end
	end

	local function hook(court: Kit.Court, model: Instance): State
		local state: State = { Court = court, Model = model, Unwatch = function() end, UnwatchFills = function() end,
			Lights = weak(), Guis = weak(), Made = weak() }
		state.Unwatch = watch(model, function(d: Instance)
			local piece = pieceOf(model, d)
			if piece then
				apply(state, piece)
			end
		end)
		for _, piece in model:GetChildren() do
			apply(state, piece)
		end
		if fills and court.Fills then
			for _, light in fills.list() do
				dim(state, light)
			end
			state.UnwatchFills = fills.watch(function(light: Instance)
				dim(state, light)
			end)
		end
		say(Kit.LogTag .. " shown " .. court.Boss)
		return state
	end

	local function unhook(state: State)
		state.Unwatch()
		state.UnwatchFills()
		for light in state.Lights do
			if light.Parent and light:IsA("Light") then
				if light:GetAttribute(Kit.DousedAttribute) ~= nil then
					light:SetAttribute(Kit.DousedAttribute, nil)
				end
				(light :: Light).Enabled = true
			elseif light.Parent and light:IsA("Smoke") then
				(light :: Smoke).Enabled = true
			end
		end
		for gui in state.Guis do
			if gui.Parent and gui:IsA("SurfaceGui") then
				(gui :: SurfaceGui).Enabled = true
			end
		end
		for made in state.Made do
			made:Destroy()
		end
		table.clear(state.Lights)
		table.clear(state.Guis)
		table.clear(state.Made)
		say(Kit.LogTag .. " dropped " .. state.Court.Boss)
	end

	function client.step(felled: { [string]: boolean })
		for _, court in Kit.Courts do
			local state = states[court.Boss]
			local wanted = Kit.shown(court, felled)
			local model = if wanted or state then find(court.Model) else nil
			if state and (not wanted or model ~= state.Model) then
				unhook(state) -- not wanted any more, or the server rebuilt the court
				states[court.Boss] = nil
				state = nil
			end
			if wanted and not state and model then
				states[court.Boss] = hook(court, model)
			end
		end
	end

	function client.state(boss: string): State?
		return states[boss]
	end

	return client
end

-- Wiring.
local player = Players.LocalPlayer
local function find(name: string): Instance?
	local node: Instance? = Workspace:FindFirstChild(Config.Names.Root)
	for _, folder in Kit.Folders do
		node = if node then node:FindFirstChild(folder) else nil
	end
	return if node then node:FindFirstChild(name) else nil
end
local function watch(model: Instance, handler: (Instance) -> ()): () -> ()
	local connection = model.DescendantAdded:Connect(handler)
	return function()
		connection:Disconnect()
	end
end
local fills: Fills = {
	list = function(): { Instance }
		return CollectionService:GetTagged(Kit.FillTag)
	end,
	watch = function(handler: (Instance) -> ()): () -> ()
		local connection = CollectionService:GetInstanceAddedSignal(Kit.FillTag):Connect(handler)
		return function()
			connection:Disconnect()
		end
	end,
	arena = function(boss: string): any
		local row = World.Bosses[boss]
		return if row then row.Arena else nil
	end,
}
local client = newClient(find, Narrative.Carvings, watch, print, fills)
local function step()
	client.step(Kit.parseFelled(player:GetAttribute(Kit.Attribute)))
end
player:GetAttributeChangedSignal(Kit.Attribute):Connect(step)
while true do -- the court may be built, or rebuilt, after the attribute arrives
	step()
	task.wait(Kit.CheckEvery)
end
