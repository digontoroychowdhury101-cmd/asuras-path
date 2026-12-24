--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/EnemyBars
-- Overhead plate for every nearby hostile (NPCs and duel opponents; bosses use the top boss bar):
-- name, a crimson health bar with a pale trail showing recent damage, and a gold posture bar that
-- grows from the centre. Above it, the enemy's incoming attack: an icon of the attack type and a
-- ring that closes on the icon at the moment of impact. When the ring turns gold, press Parry.
-- Unblockable (perilous) attacks show a red "!" and tell you to dodge instead.
local Workspace = game:GetService("Workspace")
local Sakura = require(script.Parent:WaitForChild("SakuraKit") :: ModuleScript)
local Plate = require(script.Parent:WaitForChild("EnemyPlate") :: ModuleScript)
local PlateLayout = require(script.Parent:WaitForChild("PlateLayout") :: ModuleScript)
local KnotPips = require(script.Parent:WaitForChild("KnotPips") :: ModuleScript)

local Bars = {}
local C = Sakura.Colors

-- Customization ------------------------------------------------------------------------------
local SHOW_RANGE = 60 -- studs; locked targets always show
local TRAIL_SPEED = 0.6 -- health fraction per second the damage trail drains

local seen: { [any]: boolean } = {}
local candidates: { PlateLayout.Candidate } = {}

export type View = { Gui: ScreenGui, State: any, Plates: { [any]: Plate.Plate } }

function Bars.new(gui: ScreenGui, state: any): View
	return { Gui = gui, State = state, Plates = {} }
end

-- Boss-style cues carry a counter hint ("Double Jump", "Slide Dash"...) for perilous attacks.
function Bars.cue(view: View, entity: any, data: { [string]: any })
	local plate = view.Plates[entity]
	if plate and type(data.impact) == "number" then
		local now = Workspace:GetServerTimeNow()
		plate.Class, plate.Start, plate.Impact = tostring(data.class or "Heavy"), now, data.impact
		plate.Counter = if type(data.counter) == "string" then data.counter else nil
	end
end

-- `focus` is the foe shown on the top TargetPlate; its overhead plate keeps only the warning.
function Bars.step(view: View, dt: number, locked: any?, focus: any?)
	local state = view.State
	local own = state:Own()
	local origin = own and own.Root and own.Root.Position
	local now = Workspace:GetServerTimeNow()
	local camera = Workspace.CurrentCamera
	local count = 0
	for _, entity in state.Entities do
		local snapshot = entity.Snapshot
		if entity ~= own and not entity.Boss and entity.Root and snapshot and (entity.HeldHP or state:IsAlive(entity)) and state:IsHostile(entity) and origin then
			local distance = (entity.Root.Position - origin).Magnitude
			if distance <= SHOW_RANGE or entity == locked then
				seen[entity] = true
				local plate = view.Plates[entity] or Plate.build(view.Gui, entity, SHOW_RANGE)
				view.Plates[entity] = plate
				-- Read the attack now so layout can show the warning on the same frame.
				plate.DeferredTelegraphTime = now
				Plate.telegraph(plate, entity.Model, now)
				local point = if camera then camera:WorldToViewportPoint(entity.Root.Position + Vector3.yAxis * 3.4) else Vector3.zero
				local warning = Plate.warning(plate, now)
				count += 1
				local candidate = candidates[count]
				if candidate then
					candidate.Id, candidate.X, candidate.Y = entity.Id, point.X, point.Y
					candidate.Distance, candidate.Focus, candidate.Warning = distance, entity == focus, warning
				else
					candidates[count] = { Id = entity.Id, X = point.X, Y = point.Y, Distance = distance, Focus = entity == focus, Warning = warning }
				end
			end
		end
	end
	for i = #candidates, count + 1, -1 do candidates[i] = nil end
	local placements = PlateLayout.arrange(candidates)
	for entity, plate in view.Plates do
		if not seen[entity] then
			plate.Gui:Destroy()
			view.Plates[entity] = nil
			continue
		end
		local placement = placements[entity.Id]
		if entity.Root ~= plate.Adornee then
			plate.Adornee = entity.Root
			plate.Gui.Adornee = entity.Root
		end
		local snapshot = entity.Snapshot
		local ratio = math.clamp((entity.HeldHP or snapshot.ActiveHP) / math.max(snapshot.MaxHP, 1), 0, 1)
		-- The damage trail keeps draining while the plate is hidden.
		plate.Trailing = if plate.Trailing > ratio then math.max(ratio, plate.Trailing - TRAIL_SPEED * dt) else ratio
		if placement.Mode ~= "Hidden" then
			if ratio ~= plate.FillRatio then
				plate.FillRatio = ratio
				plate.Fill.Size = UDim2.fromScale(ratio, 1)
			end
			if plate.Trailing ~= plate.TrailRatio then
				plate.TrailRatio = plate.Trailing
				plate.Trail.Size = UDim2.fromScale(plate.Trailing, 1)
			end
			local p = math.clamp(snapshot.Posture / math.max(snapshot.PostureCapacity, 1), 0, 1)
			local broken = snapshot.State == "StanceBroken"
			local postureRatio = if broken then 1 else p
			if postureRatio ~= plate.PostureRatio then
				plate.PostureRatio = postureRatio
				plate.Posture.Size = UDim2.fromScale(postureRatio, 1)
			end
			-- A broken stance holds one steady colour: nothing on the HUD may flash.
			local postureColor = if broken then C.Ivory elseif p > 0.8 then C.Crimson else C.Gold
			if postureColor ~= plate.PostureColor then
				plate.PostureColor = postureColor
				plate.Posture.BackgroundColor3 = postureColor
			end
			KnotPips.draw(plate.Knots, entity.Model)
			-- OPEN: hit it now. LISTENING, REACHING: a foe that fights by FoeTactics will turn lights, or heavies. NO GUARD: its last
			-- blow is coming and a heavy that lands first ends it.
			local stance = entity.Model:GetAttribute("AsuraFoeStance")
			local mark = if placement.Mode == "Hidden" then "" elseif snapshot.Open == true then "OPEN" elseif stance == "Listening" then "LISTENING" elseif stance == "Reach" then "REACHING" elseif stance == "Last" then "NO GUARD" else ""
			if mark ~= plate.MarkShown then
				plate.MarkShown = mark
				local word = if entity.Model:GetAttribute("AsuraFoeTactics") then plate.Hand else plate.OpenMark
				word.Visible = mark ~= ""
				word.Text = mark
				word.TextColor3 = if mark == "OPEN" then C.Ivory else C.Gold
			end
			local nameColor = if entity == locked then C.Gold else C.Ivory
			if nameColor ~= plate.NameColor then
				plate.NameColor = nameColor
				plate.Name.TextColor3 = nameColor
			end
		end
		Plate.mode(plate, placement.Mode, placement.Lift)
	end
	table.clear(seen)
end

function Bars.destroy(view: View)
	for _, plate in view.Plates do plate.Gui:Destroy() end
	table.clear(view.Plates)
end

return table.freeze(Bars)
