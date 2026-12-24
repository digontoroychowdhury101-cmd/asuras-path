--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/EdgeMarks
-- A blow from outside the view. While a foe the player cannot see is about to strike, its overhead warning (the same icon and
-- closing ring) stands near the edge of the screen on the side it comes from, with an arrowhead towards it. It reads the
-- server's own warning (AsuraTelegraph) and the cue sent beside it, so it shows for as long as the foe's plate would. Sight is
-- judged by the camera, not by walls. CombatHud steps it.
local Workspace = game:GetService("Workspace")
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local Plate = require(script.Parent:WaitForChild("EnemyPlate") :: ModuleScript)
local Shapes = require(script.Parent:WaitForChild("IconShapes") :: ModuleScript)
local Sakura = require(script.Parent:WaitForChild("SakuraKit") :: ModuleScript)
local Audio = require(script.Parent:WaitForChild("SpatialAudio") :: ModuleScript)
local ThreatCode = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("ThreatCode") :: ModuleScript)

local Edge = {}

-- Customization ------------------------------------------------------------------------------
Edge.Range, Edge.BossRange = 25, 70 -- studs
Edge.Most = 3 -- marks at once; more would hide the fight
Edge.Volume = 0.6 -- of the warning's sound; a first guess, not yet heard in play
-- Where they stand, as shares of the screen: an oval clear of the minimap, the side columns and, below, the warning line.
Edge.CentreY, Edge.HalfWidth, Edge.HalfUp, Edge.HalfDown = 0.46, 0.285, 0.3, 0.145
local NARROW, WIDE = math.rad(50), math.rad(135) -- a foe dead behind stands low on one side, never under the player's feet
local STUNNED = { Hitstun = true, GuardBroken = true, StaminaBroken = true, StanceBroken = true, DeathblowVictim = true }
local KEEP = math.sin(math.rad(15)) -- this near the line dead behind or dead ahead a mark keeps its side
Edge.Beyond, Edge.BossBeyond = 4, 20 -- studs past a red blow's reach that it is still marked, for the ground covered before it lands
local SIZE = 1.4 -- against the overhead warning: the corner of the eye needs it larger

type Mark = { Holder: Frame, Pointer: Frame, Warning: any, Side: number?, Unscale: () -> () }
type Told = { Raw: string, Class: string, Move: string, Start: number, Impact: number, Heard: number?, Struck: boolean? }
export type View = { Gui: ScreenGui, State: any, Marks: { [any]: Mark }, Free: { Mark }, Cues: { [any]: any }, Told: { [any]: Told } }

-- Pure. The foe's direction on the ground, clockwise from where the camera looks: 0 ahead, a half turn behind.
function Edge.bearing(dx: number, dz: number, lookX: number, lookZ: number): number
	return math.atan2(dz * lookX - dx * lookZ, dx * lookX + dz * lookZ)
end

-- Pure. Where a mark for that direction stands, as shares of the screen. `side` (-1 left, 1 right) overrules the bearing's own.
function Edge.spot(bearing: number, side: number?): (number, number)
	local across = side or if bearing < 0 then -1 else 1
	local around = math.clamp(math.abs(bearing), NARROW, WIDE)
	local up = math.cos(around)
	return 0.5 + across * math.sin(around) * Edge.HalfWidth, Edge.CentreY - up * (if up > 0 then Edge.HalfUp else Edge.HalfDown)
end

local function weak(): any
	return setmetatable({}, { __mode = "k" })
end

function Edge.new(gui: ScreenGui, state: any): View
	local marks = ThreatCode.Marks
	Audio.preload({ marks.Deflect.SoundKey, marks.Dodge.SoundKey, marks.Clear.SoundKey }) -- fetched when first played, a warning would come after the blow
	return { Gui = gui, State = state, Marks = {}, Free = {}, Cues = weak(), Told = weak() }
end

-- The cue beside a warning says more than the model does: what answers it, how far it reaches, and when each later cut lands.
function Edge.cue(view: View, entity: any, data: { [string]: any })
	view.Cues[entity] = data
end

-- What this foe has announced, and its cue. Read every step, in view or not, so a ring that comes to the edge goes on from
-- where it was.
local function read(view: View, entity: any, now: number): (Told?, any)
	local raw = entity.Model:GetAttribute("AsuraTelegraph")
	if type(raw) ~= "string" then
		view.Told[entity] = nil
		return nil, nil
	end
	local told = view.Told[entity]
	if not told or told.Raw ~= raw then
		local class, move, impact = string.match(raw, "^(%a+)|([^|]*)|([%d%.]+)$")
		told = { Raw = raw, Class = class or "", Move = move or "", Start = now, Impact = tonumber(impact) or 0 }
		view.Told[entity] = told
	end
	local cue = view.Cues[entity]
	if not cue or cue.move ~= told.Move then return told, nil end
	if type(cue.impact) == "number" and cue.impact > told.Impact + 0.05 then -- a later cut of the same string
		told.Class, told.Start, told.Impact = tostring(cue.class), now, cue.impact
	end
	return told, cue
end

local function build(gui: ScreenGui): Mark
	local holder = HudKit.make("Frame", gui, {
		Name = "EdgeMark", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, Visible = false,
	}) :: Frame
	local pointer = HudKit.make("Frame", holder, {
		Name = "Pointer", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(108, 108), BackgroundTransparency = 1,
	}) :: Frame
	for _, x in { 0.42, 0.58 } do Shapes.line(pointer, x, 0.1, 0.5, 0.02, 0.035, Sakura.Colors.Ivory) end
	return { Holder = holder, Pointer = pointer, Warning = Plate.mark(holder), Unscale = HudKit.bindScale(holder, SIZE) }
end

local function release(view: View, entity: any)
	local mark = view.Marks[entity]
	view.Marks[entity] = nil
	mark.Holder.Visible = false
	mark.Side = nil
	table.insert(view.Free, mark)
end

-- True while this foe is about to strike this player.
local function coming(view: View, entity: any, own: any, now: number): boolean
	local told, cue = read(view, entity, now)
	if not told or told.Impact < now or told.Impact > now + 3 then return false end
	local boss = entity.Boss
	local from, to = entity.Root.Position, own.Root.Position
	local away = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if away.Magnitude > (if boss then Edge.BossRange else Edge.Range) then return false end
	if told.Class ~= "Perilous" or (cue and (cue.kind == "ThrownWave" or cue.kind == "LaneWave")) then
		-- A foe faces the one it strikes.
		if entity.Root.CFrame.LookVector:Dot(away) < away.Magnitude * 0.5 then return false end
	elseif cue and type(cue.radius) == "number" then
		-- A red one may reach everyone near him, or near the spot it is aimed at (x, z).
		local near = away.Magnitude
		if type(cue.x) == "number" and type(cue.z) == "number" then near = math.min(near, math.sqrt((to.X - cue.x) ^ 2 + (to.Z - cue.z) ^ 2)) end
		if near > cue.radius + (if boss then Edge.BossBeyond else Edge.Beyond) then return false end
	end
	return true
end

-- As the server's guard arc: a blow from there cannot be guarded until the player turns.
local function behind(own: any, entity: any): boolean
	local to = entity.Root.Position - own.Root.Position
	return own.Root.CFrame.LookVector:Dot(to) < Vector3.new(to.X, 0, to.Z).Magnitude * 0.15
end

-- True while the camera does not show him.
local function unseen(entity: any, camera: Camera): boolean
	local boss, from = entity.Boss, entity.Root.Position
	-- Seen is where the warning is read: over an ordinary foe's head, on any part of a boss's height.
	local half = if boss then entity.Model:GetExtentsSize().Y * 0.5 else 0
	local middle = from + Vector3.new(0, if boss then 0 else Plate.Height, 0)
	local top = camera:WorldToViewportPoint(middle + Vector3.new(0, half, 0))
	local foot = if boss then camera:WorldToViewportPoint(middle - Vector3.new(0, half, 0)) else top
	local size = camera.ViewportSize
	return top.Z <= 0 or top.X < 0 or top.X > size.X or foot.Y < 0 or top.Y > size.Y
end

function Edge.step(view: View)
	local state = view.State
	local own = state:Own()
	local camera = Workspace.CurrentCamera
	local now = Workspace:GetServerTimeNow()
	if not own or not own.Root or not camera then return Edge.clear(view) end
	local shown = 0
	for entity in view.Marks do
		if state:Get(entity.Id) == entity and entity.Root and state:IsAlive(entity) and coming(view, entity, own, now) and unseen(entity, camera) then shown += 1 else release(view, entity) end
	end
	for _, entity in state.Entities do
		if entity == own or not entity.Root or not entity.Snapshot or not state:IsAlive(entity) or not state:IsHostile(entity) or not coming(view, entity, own, now) then continue end
		local hidden = unseen(entity, camera)
		-- At the player's back it is heard as well, from where he stands, once a blow. The camera stands behind the player, so he is
		-- mostly in the picture there. A boss's red blows and every unblockable already have a sound (StingerCues, ThreatMarks).
		local told = view.Told[entity]
		-- Knocked out of it, he is heard only if the blow comes after all; a blow for someone else says nothing here.
		if STUNNED[entity.Snapshot.State] then told.Struck = true end
		local victim = entity.Model:GetAttribute("AsuraTelegraphTarget")
		if (hidden or behind(own, entity)) and not entity.Boss and told.Class ~= "Perilous" and told.Heard ~= told.Impact
			and (victim == nil or victim == own.Id) and (not told.Struck or entity.Snapshot.State == "Startup") then
			told.Heard = told.Impact
			Audio.play(ThreatCode.Marks.Deflect.SoundKey, entity.Root, Edge.Volume, false, 1, 2)
		end
		if hidden and not view.Marks[entity] and shown < Edge.Most then
			view.Marks[entity] = table.remove(view.Free) or build(view.Gui)
			shown += 1
		end
	end
	local look, at = camera.CFrame.LookVector, own.Root.Position
	for entity, mark in view.Marks do
		local to = entity.Root.Position - at
		local bearing = Edge.bearing(to.X, to.Z, look.X, look.Z)
		if not mark.Side or math.abs(math.sin(bearing)) > KEEP then mark.Side = if bearing < 0 then -1 else 1 end
		local x, y = Edge.spot(bearing, mark.Side)
		mark.Holder.Position = UDim2.fromScale(x, y)
		mark.Pointer.Rotation = math.deg(bearing)
		local told, cue = view.Told[entity], view.Cues[entity]
		if cue and cue.move ~= told.Move then cue = nil end
		local warning = mark.Warning
		warning.Class, warning.Start, warning.Impact = told.Class, told.Start, told.Impact
		warning.Counter = if cue and type(cue.counter) == "string" then cue.counter else nil
		warning.Thrown = cue ~= nil and (cue.kind == "Barrage" or cue.kind == "Hurl")
		warning.Turn = behind(own, entity)
		Plate.draw(warning, now)
		mark.Holder.Visible = true
	end
end

function Edge.clear(view: View)
	for entity in view.Marks do release(view, entity) end
end

function Edge.destroy(view: View)
	Edge.clear(view)
	for _, mark in view.Free do
		mark.Unscale()
		mark.Holder:Destroy()
	end
	table.clear(view.Free)
	table.clear(view.Cues)
	table.clear(view.Told)
end

return table.freeze(Edge)
