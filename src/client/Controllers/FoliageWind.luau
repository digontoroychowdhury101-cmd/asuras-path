--!strict
-- One client scheduler for registered rooted plants. Spatial buckets, bounded active lists and
-- distance-based rates keep motion independent of world size. No decorative movement replicates.
local Run = game:GetService("RunService")
local Tags = game:GetService("CollectionService")
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local GameSettings = UserSettings():GetService("UserGameSettings")
local Effects = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference)
local Wind = {}
Wind.__index = Wind
local TAG, CELL = "AsuraWindPlant", 64

type Piece = { Part: BasePart, Frame: CFrame, Flutter: boolean }
type Row = {
	Model: Model,
	Parts: {Piece},
	ByPart: {[BasePart]: Piece},
	Position: Vector3,
	Cell: string,
	Height: number,
	Frequency: number,
	Amplitude: number,
	Next: number,
	Moved: boolean,
	Distance: number,
	Period: number,
	ReadyAt: number,
	RetryUntil: number,
	PendingPrevious: Row?,
	PendingNext: Row?,
}
type PendingQueue = { Head: Row?, Tail: Row? }

local function key(x: number, z: number): string
	return math.floor(x / CELL) .. ":" .. math.floor(z / CELL)
end
local function restore(row: Row)
	for _, p in row.Parts do if p.Part.Parent then p.Part.CFrame = p.Frame end end
	row.Moved = false
end

local function collect(row: Row)
	local waiting = false
	for _, p in row.Model:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Anchored and not p.CanCollide then
				if not row.ByPart[p] then
					local piece = { Part = p, Frame = p.CFrame, Flutter = p:GetAttribute("WindFlutter") == true }
					row.ByPart[p] = piece
					table.insert(row.Parts, piece)
				end
			else
				waiting = true
			end
		end
	end
	return #row.Parts > 0 and not waiting
end

local function dequeue(pending: PendingQueue, row: Row)
	local previous, following = row.PendingPrevious, row.PendingNext
	if previous then
		previous.PendingNext = following
	elseif pending.Head == row then
		pending.Head = following
	else
		return
	end
	if following then following.PendingPrevious = previous else pending.Tail = previous end
	row.PendingPrevious, row.PendingNext = nil, nil
end

local function enqueue(pending: PendingQueue, row: Row, now: number)
	dequeue(pending, row)
	-- Every entry waits the same 0.2 s on a clock that only moves forward, so appending keeps the
	-- queue in deadline order and the drain can stop at the first row that is not yet due.
	row.ReadyAt = now + 0.2
	local tail = pending.Tail
	row.PendingPrevious = tail
	if tail then tail.PendingNext = row else pending.Head = row end
	pending.Tail = row
end

-- The sole GlobalWind writer: the shared overworld wind while the weather controller has one, else the baked lobby value.
local function push(self: any)
	local w = if self.Weather then self.Weather.Wind else nil
	local base: Vector3 = if w then Vector3.new(w.X, w.Y, w.Z) else self.BaseWind
	local target = base * (if self.Reduced then 0.1 else 1)
	if workspace.GlobalWind ~= target then workspace.GlobalWind = target end
end

local function comfort(self: any)
	if not self.Alive then return end
	local ok, platform = pcall(function() return GuiService.ReducedMotionEnabled end)
	self.Reduced = Effects.reducedMotion() or (ok and platform == true)
	-- The game's comfort preference also weakens native terrain wind on this client. Roblox
	-- additionally handles its own accessibility preference inside the native grass renderer.
	push(self)
	if self.Reduced then for _, row in self.Active do restore(row) end end
	self.RefreshAt = 0
end

function Wind.new(weather: any?): any
	local pending: PendingQueue = {}
	local self = setmetatable({ Rows = {}, Cells = {}, Active = {}, Pending = pending, Links = {}, Clock = 0,
		MoveParts = {}, MoveFrames = {},
		RefreshAt = 0, MetricsAt = 0, Count = 0, Alive = true, Reduced = Effects.reducedMotion(), Weather = weather }, Wind) :: any
	self.BaseWind = workspace.GlobalWind
	local function remove(model: Instance)
		local row: Row? = self.Rows[model]
		if not row then return end
		restore(row)
		self.Rows[model] = nil
		dequeue(pending, row)
		local cell = self.Cells[row.Cell]
		if cell then cell[model] = nil; if next(cell) == nil then self.Cells[row.Cell] = nil end end
		self.Count -= 1
		self.RefreshAt = 0
	end
	local function register(model: Instance)
		if self.Rows[model] or not model:IsA("Model") or not model:IsDescendantOf(workspace) then return end
		local base = model:GetAttribute("WindBase")
		if typeof(base) ~= "CFrame" then return end
		local position = base.Position
		local cellKey = key(position.X, position.Z)
		local height = model:GetAttribute("WindHeight")
		local kind = model:GetAttribute("WindKind")
		local row: Row = {
			Model = model, Parts = {}, ByPart = {}, Position = position, Cell = cellKey,
			Height = if typeof(height) == "number" then height else 2,
			Frequency = if kind == "Bamboo" then 1.1 elseif kind == "Grass" then 3.1 elseif kind == "Shoot" then 1.65 else 2.3,
			Amplitude = if kind == "Bamboo" then 0.006 elseif kind == "Grass" then 0.055 elseif kind == "Shoot" then 0.02 else 0.035,
			Next = 0, Moved = false, Distance = 0, Period = 0, ReadyAt = 0, RetryUntil = self.Clock + 3,
		}
		collect(row)
		-- A replicated tag can precede its MeshParts or their final properties. Revisit the
		-- local model after replication settles; one shared scheduler drains this queue.
		enqueue(pending, row, self.Clock)
		self.Rows[model] = row
		self.Cells[cellKey] = self.Cells[cellKey] or {}
		self.Cells[cellKey][model] = row
		self.Count += 1
		self.RefreshAt = 0
	end
	for _, model in Tags:GetTagged(TAG) do register(model) end
	table.insert(self.Links, Tags:GetInstanceAddedSignal(TAG):Connect(register))
	table.insert(self.Links, Tags:GetInstanceRemovedSignal(TAG):Connect(remove))
	local function owner(part: Instance): Row?
		local ancestor = part.Parent
		while ancestor and ancestor ~= workspace do
			if self.Rows[ancestor] then return self.Rows[ancestor] end
			ancestor = ancestor.Parent
		end
		return nil
	end
	table.insert(self.Links, workspace.DescendantAdded:Connect(function(part)
		if not part:IsA("BasePart") then return end
		local row = owner(part)
		if row then
			row.RetryUntil = self.Clock + 3
			enqueue(pending, row, self.Clock)
		end
	end))
	table.insert(self.Links, workspace.DescendantRemoving:Connect(function(item)
		if self.Rows[item] then remove(item) return end
		if not item:IsA("BasePart") then return end
		local row = owner(item)
		if not row then return end
		local piece = row.ByPart[item]
		if piece then
			local index = table.find(row.Parts, piece)
			if index then table.remove(row.Parts, index) end
			row.ByPart[item] = nil
		end
	end))
	self.PreferenceDisconnect = Effects.onChanged(function() comfort(self) end)
	pcall(function()
		table.insert(self.Links, GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(function() comfort(self) end))
	end)
	comfort(self)
	table.insert(self.Links, Run.Heartbeat:Connect(function(dt) self:Update(dt) end))
	return self
end

function Wind.Refresh(self: any, at: Vector3, low: boolean)
	local previous = self.Active
	self.Active = {}
	if self.Reduced then
		for _, row in previous do if row.Moved then restore(row) end end
		return
	end
	local x, z = math.floor(at.X / CELL), math.floor(at.Z / CELL)
	local range = if low then 82 else 120
	local candidates = {}
	for dx = -2, 2 do for dz = -2, 2 do
		local bucket = self.Cells[(x + dx) .. ":" .. (z + dz)]
		if bucket then for _, row in bucket do
			local distance = (row.Position - at).Magnitude
			if distance < range and row.Model:IsDescendantOf(workspace) then
				row.Distance = distance
				table.insert(candidates, row)
			end
		end end
	end end
	table.sort(candidates, function(a, b) return a.Distance < b.Distance end)
	local selected = {}
	for i = 1, math.min(#candidates, if low then 64 else 112) do
		local row = candidates[i]
		row.Period = if row.Distance < 42 then (if low then 1 / 20 else 1 / 30) elseif row.Distance < 78 then 1 / 15 else 1 / 7.5
		selected[row] = true
		table.insert(self.Active, row)
	end
	for _, row in previous do if not selected[row] and row.Moved then restore(row) end end
end

function Wind.Update(self: any, dt: number)
	local camera = workspace.CurrentCamera
	if not self.Alive or not camera then return end
	local began = os.clock()
	self.Clock += dt
	local t = self.Clock
	local pending: PendingQueue = self.Pending
	for _ = 1, 8 do
		local row = pending.Head
		if not row or t < row.ReadyAt then break end
		dequeue(pending, row)
		if not collect(row) and t < row.RetryUntil then enqueue(pending, row, t) end
	end
	if t >= self.RefreshAt then
		local quality = GameSettings.SavedQualityLevel.Value
		local low = (quality > 0 and quality <= 4) or (quality == 0 and UIS.TouchEnabled)
		self:Refresh(camera.CFrame.Position, low)
		push(self)
		self.RefreshAt = t + 0.5
	end
	-- One pair of move lists serves every frame; they are emptied after each move.
	local parts: {BasePart} = self.MoveParts
	local frames: {CFrame} = self.MoveFrames
	if not self.Reduced then
		local flow = workspace.GlobalWind
		local speed = flow.Magnitude
		local strength = math.clamp(speed / 7, 0, 1.6)
		local direction = if speed > 0.001 then flow.Unit else Vector3.xAxis
		local active: {Row} = self.Active
		for _, row in active do
			if t < row.Next or self.Rows[row.Model] ~= row then continue end
			row.Next = t + row.Period
			local p = row.Position
			local phase = p.X * 0.043 + p.Z * 0.027
			local gust = 0.55 + 0.28 * math.sin(t * 0.62 - p.X * 0.011 - p.Z * 0.018)
			local amplitude = row.Amplitude * strength
			local bend = amplitude * (gust + 0.28 * math.sin(t * row.Frequency + phase))
			local sway = CFrame.new(p) * CFrame.Angles(direction.Z * bend, 0, -direction.X * bend) * CFrame.new(-p)
			local leafSway: CFrame? = nil
			for _, piece in row.Parts do
				if piece.Part.Parent then
					local motion = sway
					if piece.Flutter then
						if not leafSway then
							local crown = p + Vector3.yAxis * row.Height * 0.55
							local flutter = math.sin(t * 2.9 + phase * 1.8) * 0.012 * strength
							local leaf = CFrame.new(crown) * CFrame.Angles(flutter * 0.6, flutter * 0.25, flutter) * CFrame.new(-crown)
							leafSway = sway * leaf
						end
						motion = leafSway
					end
					table.insert(parts, piece.Part)
					table.insert(frames, motion * piece.Frame)
				end
			end
			row.Moved = true
		end
	end
	local moved = #parts
	if moved > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
	local cost = (os.clock() - began) * 1000
	self.CostSum = (self.CostSum or 0) + cost
	self.CostSamples = (self.CostSamples or 0) + 1
	self.CostPeak = math.max(self.CostPeak or 0, cost)
	if t >= self.MetricsAt then
		local player = Players.LocalPlayer
		local cached = 0
		for _, row in self.Rows do cached += #row.Parts end
		player:SetAttribute("FoliageCachedParts", cached)
		player:SetAttribute("FoliageRegistered", self.Count)
		player:SetAttribute("FoliageActive", if self.Reduced then 0 else #self.Active)
		player:SetAttribute("FoliageUpdateMs", self.CostSum / self.CostSamples)
		player:SetAttribute("FoliagePeakUpdateMs", self.CostPeak)
		player:SetAttribute("FoliageMovedParts", moved)
		self.MetricsAt = t + 1
		self.CostSum, self.CostSamples, self.CostPeak = 0, 0, 0
	end
end

function Wind.Destroy(self: any)
	self.Alive = false
	for _, link in self.Links do link:Disconnect() end
	self.PreferenceDisconnect()
	workspace.GlobalWind = self.BaseWind
	for _, row in self.Rows do restore(row) end
	table.clear(self.Rows); table.clear(self.Cells); table.clear(self.Active); table.clear(self.Pending); table.clear(self.Links)
end

return Wind
