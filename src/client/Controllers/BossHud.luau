--!strict
local TextService = game:GetService("TextService")
local Kit = require(script.Parent.HudKit)
local WorldState = require(script.Parent.WorldStateController)
local Hud = {}
-- The phase diamonds decorate built for each boss bar; values() repaints them only when the phase moves.
type Marks = { Segments: { Frame }, Phase: number? }
local marks: { [Frame]: Marks } = setmetatable({}, { __mode = "k" }) :: any
function Hud.decorate(frame: Frame, title: string, phases: number)
	local old = frame:FindFirstChild("HonoraryTitle")
	if old then old:Destroy() end
	-- The epithet follows the name on its row (w29q, 11 Dec 2026: the block sits low, one line over its bar).
	local name = frame:FindFirstChild("BossName") :: TextLabel?
	local x = 26 + (if name then TextService:GetTextSize(name.Text, name.TextSize, name.Font, Vector2.new(1e4, 1e4)).X + 14 else 0)
	Kit.label(frame, title, 15, Enum.Font.Garamond, Kit.Palette.Muted, { Name = "HonoraryTitle", Position = UDim2.fromOffset(x, 6),
		Size = UDim2.new(0.7, -x, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true, TextStrokeTransparency = 0.35 })
	local track = frame:FindFirstChild("Health") :: Frame
	for _, child in track:GetChildren() do if string.sub(child.Name, 1, 7) == "Segment" then child:Destroy() end end
	local segments: { Frame } = {}
	for i = 1, phases do
		segments[i] = Kit.make("Frame", track, { Name = "Segment" .. i, Size = UDim2.fromOffset(6, 6), Position = UDim2.new((i - 0.5) / phases, -3, 1, 5),
			Rotation = 45, BorderSizePixel = 0, BackgroundColor3 = Kit.Palette.Gold })
		if i < phases then Kit.make("Frame", track, { Name = "SegmentDivider" .. i, Size = UDim2.new(0, 2, 1, 0),
			Position = UDim2.fromScale(i / phases, 0), BackgroundColor3 = Kit.Palette.Ink, BorderSizePixel = 0, ZIndex = 3 }) end
	end
	marks[frame] = { Segments = segments, Phase = nil }
end
function Hud.values(frame: Frame, state: WorldState.WorldState, members: { number }): (number, number, number, boolean)
	local hp, recoverable, maximum, posture, capacity = 0, 0, 0, 0, 0
	local broken, phase = false, 1
	for _, id in members do
		local entity = state:Get(id)
		local s = entity and entity.Snapshot
		if not s then continue end
		if s.State == "KO" and #members > 1 then phase += 1 end
		if s.State ~= "KO" then
			maximum += s.MaxHP
			hp += s.ActiveHP; recoverable += s.RecoverableHP
			posture += s.Posture; capacity += s.PostureCapacity
			broken = broken or s.State == "StanceBroken"
		end
		local value = entity.Model:GetAttribute("AsuraBossPhase")
		if type(value) == "number" then phase = math.max(phase, value) end
	end
	local mark = marks[frame]
	if mark and mark.Phase ~= phase then
		for i, segment in mark.Segments do segment.BackgroundTransparency = if i < phase then 0.8 else 0 end
		mark.Phase = phase
	end
	return math.clamp(hp / math.max(maximum, 1), 0, 1), math.clamp((hp + recoverable) / math.max(maximum, 1), 0, 1),
		math.clamp(posture / math.max(capacity, 1), 0, 1), broken
end
return Hud
