--!strict
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local ThreatCode = require(Shared.ThreatCode)
local SfxCues = require(Shared.SfxCues)
local Effects = require(Shared.EffectsPreference)
local Audio = require(script.Parent.SpatialAudio)
local WorldState = require(script.Parent.WorldStateController)

type Answer = ThreatCode.Answer
type Mark = {
	Root: BasePart,
	Gui: BillboardGui,
	Group: CanvasGroup,
	Sound: Sound?,
	Opacity: number,
	Admitted: boolean,
	Retiring: boolean,
	Anchored: boolean,
	Ramp: ThreatCode.Ramp,
	Position: Vector3,
	Anchor: Part?,
}
type MarksByAnswer = { [Answer]: Mark }
-- Clock: seconds of updates so far. SoundedAt: when each enemy last sounded a mark, on that clock; an answer that
-- flickers within SfxCues.MarkGap shows again but stays quiet.
type View = { State: WorldState.WorldState, Marks: { [WorldState.Entity]: MarksByAnswer }, Cap: number, CapRamp: ThreatCode.Ramp,
	Clock: number, SoundedAt: { [WorldState.Entity]: number } }

local ThreatMarks = {}
local RANGE = 70
-- The engine culls a BillboardGui by the camera's distance, and the camera trails the player by up to about
-- 16.2 studs, so the marks draw out to RANGE plus that boom plus a margin; RANGE alone still gates them.
local DRAW_RANGE = 90
local SEGMENTS = 24
local FADE_FOLDER = "ThreatMarkFades"
local ADMIT_EPS = 1e-9

local function fadeFolder(): Folder
	local existing = Workspace:FindFirstChild(FADE_FOLDER)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = FADE_FOLDER
	folder.Parent = Workspace
	return folder
end

local function anchorMark(mark: Mark)
	-- A destroyed foe model takes the mark's GUI with it and locks its Parent, so there is nothing to keep.
	if mark.Anchor or mark.Gui.Parent == nil then
		return
	end
	local part = Instance.new("Part")
	part.Name = "ThreatMarkAnchor"
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Position = mark.Position
	part.Parent = fadeFolder()
	mark.Anchor = part
	mark.Gui.Adornee = part
	mark.Gui.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
	mark.Gui.Parent = part
	mark.Anchored = true
end

local function retire(mark: Mark, anchored: boolean)
	if anchored then
		anchorMark(mark)
	else
		mark.Anchored = false
	end
	mark.Retiring = true
end

local function strip(parent: CanvasGroup, color: Color3, a: Vector2, b: Vector2)
	local mid, delta = (a + b) * 0.5, b - a
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(mid.X, mid.Y)
	frame.Size = UDim2.fromScale(delta.Magnitude + 0.022, 0.095)
	frame.Rotation = math.deg(math.atan2(delta.Y, delta.X))
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
end

local function build(entity: WorldState.Entity, root: BasePart, answer: Answer): Mark
	local spec = ThreatCode.Marks[answer]
	local rgb = spec.RGB
	local color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	local gui = Instance.new("BillboardGui")
	gui.Name = "ThreatMark" .. answer
	gui:SetAttribute(ThreatCode.MARK_ANSWER_ATTRIBUTE, answer)
	gui:SetAttribute(ThreatCode.MARK_SHAPE_ATTRIBUTE, spec.Shape)
	gui.Size = UDim2.fromOffset(ThreatCode.MARK_SIZE, ThreatCode.MARK_SIZE)
	gui.MaxDistance = DRAW_RANGE
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local head = entity.Model:FindFirstChild("Head")
	gui.Adornee = if head and head:IsA("BasePart") then head else root
	gui.StudsOffsetWorldSpace = Vector3.new(0, if gui.Adornee == root then 4.6 else 2.5, 0)

	local group = Instance.new("CanvasGroup")
	group.Size = UDim2.fromScale(1, 1)
	group.BackgroundTransparency = 1
	group.GroupTransparency = 1
	for i = 0, SEGMENTS - 1 do
		-- Two opposite 45-degree gaps keep Dodge recognizable in silhouette.
		if spec.Shape == "BrokenRing" and i % (SEGMENTS / 2) < 3 then
			continue
		end
		local a, b = i * 2 * math.pi / SEGMENTS, (i + 1) * 2 * math.pi / SEGMENTS
		strip(group, color, Vector2.new(0.5 + 0.38 * math.cos(a), 0.5 + 0.38 * math.sin(a)),
			Vector2.new(0.5 + 0.38 * math.cos(b), 0.5 + 0.38 * math.sin(b)))
	end
	if spec.Shape == "BarredRing" then
		strip(group, color, Vector2.new(0.06, 0.5), Vector2.new(0.94, 0.5))
	end
	group.Parent = gui
	gui.Parent = root
	return {
		Root = root,
		Gui = gui,
		Group = group,
		Sound = nil,
		Opacity = 0,
		Admitted = false,
		Retiring = false,
		Anchored = false,
		Ramp = ThreatCode.newRamp(0),
		Position = root.Position,
		Anchor = nil,
	}
end

local function remove(mark: Mark)
	Audio.stop(mark.Sound)
	mark.Sound = nil
	mark.Gui:Destroy()
	if mark.Anchor then
		mark.Anchor:Destroy()
		mark.Anchor = nil
	end
end

function ThreatMarks.new(state: WorldState.WorldState): View
	return { State = state, Marks = {}, Cap = 1, CapRamp = ThreatCode.newRamp(1), Clock = 0,
		SoundedAt = setmetatable({}, { __mode = "k" }) :: any }
end

-- Every red blow is heard, also one whose mark comes back before the last one's has faded.
local function sound(view: View, entity: any, root: BasePart, mark: Mark, answer: Answer)
	local last = view.SoundedAt[entity]
	if last and view.Clock - last < SfxCues.MarkGap then return end
	view.SoundedAt[entity] = view.Clock
	mark.Sound = Audio.play(ThreatCode.Marks[answer].SoundKey, root, 0.45, false, 1, 2)
end

function ThreatMarks.update(view: View, dt: number)
	view.Clock += dt
	local own = view.State:Own()
	local origin = own and own.Root and own.Root.Position
	for _, entity in view.State.Entities do
		local root = entity.Root
		if entity.Kind == "Enemy" and not view.Marks[entity]
			and ThreatCode.answer(entity.Model:GetAttribute(ThreatCode.ATTRIBUTE_NAME))
			and origin and root and (root.Position - origin).Magnitude <= RANGE
			and view.State:IsAlive(entity) and view.State:IsHostile(entity) then
			view.Marks[entity] = {}
		end
	end

	for entity, marks in view.Marks do
		local root = entity.Root
		local tracked = view.State.Entities[entity.Id] == entity and root ~= nil and entity.Model.Parent ~= nil
		local desired: Answer? = nil
		if tracked and root and origin and (root.Position - origin).Magnitude <= RANGE
			and view.State:IsAlive(entity) and view.State:IsHostile(entity) then
			desired = ThreatCode.answer(entity.Model:GetAttribute(ThreatCode.ATTRIBUTE_NAME))
		end
		for answer, mark in marks do
			local lostRoot = not tracked or mark.Root ~= root
			if not mark.Admitted and (lostRoot or desired ~= answer) then
				remove(mark)
				marks[answer] = nil
			elseif lostRoot then
				retire(mark, true)
			elseif not mark.Retiring and desired ~= answer then
				retire(mark, false)
				if root then
					mark.Position = root.Position
				end
			elseif mark.Retiring and not mark.Anchored and desired == answer then
				mark.Retiring = false
				if root then
					mark.Position = root.Position
					sound(view, entity, root, mark, answer)
				end
			elseif tracked and root then
				mark.Position = root.Position
				if not mark.Anchored and (mark.Gui.Adornee == nil or mark.Gui.Adornee.Parent == nil) then
					mark.Gui.Adornee = root
					mark.Gui.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
				end
			end
		end
		if desired and root and not marks[desired] then
			local mark = build(entity, root, desired)
			sound(view, entity, root, mark, desired)
			marks[desired] = mark
		end
	end

	-- Invariants: every mark shows min(its ramp, view.Cap), and view.Cap <= T(A) for A admitted
	-- marks, so summed luminance (sum of Opacity * Effects.Steepest * MARK_PIXELS / viewportArea)
	-- stays at or below Effects.flash(Effects.LuminanceCap). Marks and the cap move only on
	-- ThreatCode.easeTo ramps: each lasts at least Effects.MinRamp, even when a mark settles
	-- below full strength, and none changes faster than 1 / Effects.MinRamp per second.
	local admitted = 0
	local firstPending: Mark? = nil
	for _, marks in view.Marks do
		for _, mark in marks do
			if mark.Admitted then
				admitted += 1
			elseif not mark.Retiring and not firstPending then
				firstPending = mark
			end
		end
	end

	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.zero
	local flashCap = Effects.flash(Effects.LuminanceCap)
	local function capFor(count: number): number
		return ThreatCode.opacityCap(
			ThreatCode.markAreaFraction(count, viewport.X, viewport.Y),
			flashCap,
			Effects.Steepest
		)
	end

	local pending = firstPending ~= nil
	local target = capFor(admitted + if pending then 1 else 0)
	if admitted == 0 then
		-- Nothing is on screen, so the cap can jump: the first mark need not wait for it.
		view.Cap, view.CapRamp = target, ThreatCode.newRamp(target)
	else
		view.Cap = ThreatCode.easeTo(view.CapRamp, target, view.Cap, dt)
	end
	if firstPending and view.Cap <= capFor(admitted + 1) + ADMIT_EPS then
		firstPending.Admitted = true
	end

	for entity, marks in view.Marks do
		for answer, mark in marks do
			if mark.Admitted then
				local goal = if mark.Retiring then 0 else target
				local value, done = ThreatCode.easeTo(mark.Ramp, goal, mark.Opacity, dt)
				mark.Opacity = math.min(value, view.Cap)
				if mark.Retiring and done then
					remove(mark)
					marks[answer] = nil
					continue
				end
			else
				mark.Opacity = 0
			end
			mark.Group.GroupTransparency = 1 - mark.Opacity
		end
		if next(marks) == nil then
			view.Marks[entity] = nil
		end
	end
end

function ThreatMarks.destroy(view: View)
	for _, marks in view.Marks do
		for _, mark in marks do
			remove(mark)
		end
	end
	table.clear(view.Marks)
	local folder = Workspace:FindFirstChild(FADE_FOLDER)
	if folder and folder:IsA("Folder") and #folder:GetChildren() == 0 then
		folder:Destroy()
	end
end

return table.freeze(ThreatMarks)
