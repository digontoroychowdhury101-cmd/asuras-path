--!strict
-- Perilous warnings take priority over contact callouts and quiet the damage numbers.
local TweenService = game:GetService("TweenService")
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local C = require(script.Parent.CombatHudStyle)
local Sakura = require(script.Parent.SakuraKit)
local Icons = require(script.Parent:WaitForChild("MoveIcons") :: ModuleScript)
local Contact = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.ContactCues)
local DuoBars, ParryClash = require(script.Parent:WaitForChild("DuoBars") :: ModuleScript), require(script.Parent:WaitForChild("ParryClash") :: ModuleScript)
local Callouts = {}
local MAX_POPUPS, POPUP_TIME, CALLOUT_TIME = 16, 0.85, 0.75
local DAMAGE_KINDS = { Hit = true, CounterHit = true, BleedProc = true, Deathblow = true, Armored = true } -- Armored: a hit hyper armour took without a stagger
local WARNING, CRITICAL, INFO = 3, 2, 1
Callouts.WarnLine = 0.70 -- perilous warnings sit in the lower third: on 0.34 they covered the foe they warn of (film 10); 0.72 pushed the toast into the vitals at 720p (game-ui)
export type View = {
	Gui: ScreenGui, State: any, Text: TextLabel, Pop: UIScale, Until: number, Live: number, Priority: number, WarnUntil: number, Warned: number?,
	Guard: Frame, GuardStroke: UIStroke, GuardFill: Frame, OwnState: string, TextLimit: UITextSizeConstraint, Stroke: UIStroke,
}
function Callouts.new(gui: ScreenGui, state: any): View
	local text = HudKit.label(gui, "", 40, Enum.Font.Garamond, C.Gold, {
		Name = "CombatCallout", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34),
		Size = UDim2.fromOffset(520, 48), TextStrokeTransparency = 0.1, TextTransparency = 1,
		BackgroundColor3 = C.Ink, BorderColor3 = C.Danger, TextWrapped = true, TextScaled = true,
	})
	local pop = HudKit.make("UIScale", text, {}) :: UIScale
	local textLimit = HudKit.make("UITextSizeConstraint", text, { MinTextSize = 12, MaxTextSize = 40 }) :: UITextSizeConstraint
	local stroke = HudKit.make("UIStroke", text, { Color = C.Ink, Thickness = 2, Transparency = 1 }) :: UIStroke -- the 1 px text stroke left thin Garamond faint on sand and stone (agy, solo1b)
	local guard = Sakura.medallion(gui, 44, UDim2.fromScale(0.5, 0.62), false)
	guard.Name, guard.Visible = "GuardEmblem", false
	Icons.draw(guard, "Block", 44)
	local track = HudKit.make("Frame", guard, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 8), Size = UDim2.fromOffset(90, 5), BackgroundColor3 = C.Ink, BackgroundTransparency = 0.2, BorderSizePixel = 0 }) :: Frame
	local fill = HudKit.make("Frame", track, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Gold, BorderSizePixel = 0 }) :: Frame
	return {
		Gui = gui, State = state, Text = text, Pop = pop, Until = 0, Live = 0, Priority = 0, WarnUntil = 0, OwnState = "Idle",
		Guard = guard, GuardStroke = guard:FindFirstChildOfClass("UIStroke") :: UIStroke, GuardFill = fill, TextLimit = textLimit, Stroke = stroke,
	}
end

local function shout(view: View, text: string, color: Color3, size: number?, priority: number?, hold: number?)
	local rank = priority or INFO
	if os.clock() < view.Until and rank < view.Priority then return end
	view.Priority = rank
	if view.Text.AnchorPoint.X == 0.5 then view.Text.Position = DuoBars.below(view.Gui) or UDim2.fromScale(0.5, 0.34); if rank == WARNING then view.Text.Position = UDim2.fromScale(0.5, Callouts.WarnLine) end end
	view.Text.Text, view.Text.TextColor3, view.TextLimit.MaxTextSize = text, color, size or 40
	view.Text.BackgroundTransparency, view.Text.BorderSizePixel = if rank == WARNING then 0.08 else 1, if rank == WARNING then 1 else 0
	view.Text.TextTransparency, view.Text.TextStrokeTransparency, view.Stroke.Transparency = 0, 0.1, 0.1
	view.Until = os.clock() + (hold or CALLOUT_TIME)
	view.Pop.Scale = if view.Text.AnchorPoint.X == 0.5 then 1.35 else 1
	TweenService:Create(view.Pop, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function counter(view: View) -- ContactCues.Counter: a landed counter-hit only, larger, on a plate, clear of the area banner
	local k = Contact.Counter
	if os.clock() < view.Until and view.Priority >= CRITICAL and view.Text.Text ~= k.Text then return end -- PARRY!, POSTURE BROKEN or a warning keeps the line
	shout(view, k.Text, C.Gold, k.Size, CRITICAL)
	if view.Text.Text ~= k.Text or view.Text.AnchorPoint.X ~= 0.5 or view.Gui.AbsoluteSize.Y <= 0 then return end
	local at, h = view.Text.Position, view.Gui.AbsoluteSize.Y
	view.Text.Position, view.Text.BackgroundTransparency = UDim2.new(0.5, 0, 0, Contact.counterY(h, at.Y.Scale * h + at.Y.Offset)), k.Plate
end

local function popup(view: View, entity: any?, text: string, color: Color3, size: number)
	local root = entity and entity.Root
	if not root or view.Live >= MAX_POPUPS then return end
	view.Live += 1
	if os.clock() < view.WarnUntil then size = math.floor(size * 0.7) end
	local start = Vector3.new(math.random(-12, 12) / 10, 2.6, 0)
	local billboard = HudKit.make("BillboardGui", view.Gui, {
		Name = "DamageNumber", Adornee = root, Size = UDim2.fromOffset(120, 40), StudsOffsetWorldSpace = start,
		AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 120, ResetOnSpawn = false,
	}) :: BillboardGui
	local label = HudKit.label(billboard, text, size, Enum.Font.GothamBlack, color, { Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0.15 })
	local info = TweenInfo.new(POPUP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, { StudsOffsetWorldSpace = start + Vector3.new(0, 2.2, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(POPUP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(POPUP_TIME, function()
		view.Live -= 1
		billboard:Destroy()
	end)
end

local function contact(view: View, event: any, own: number): boolean
	if event.Kind == "Evade" and event.Source == own and view.OwnState ~= "Dashing" then return false end -- F08: not while helpless
	local source, me = view.State:Get(event.Source), view.State:Get(own)
	local near = source and source.Root and me and me.Root and (source.Root.Position - me.Root.Position).Magnitude < 30
	local cue = Contact.describe(event.Kind, event.Source, event.Target, event.Value, own, near == true)
	if not cue then return false end
	local color = if cue.Tone == "Ivory" then C.Ivory else C.Muted
	if cue.Over then popup(view, view.State:Get(if cue.Over == "Source" then event.Source else event.Target), cue.Text, color, 17)
	else shout(view, cue.Text, color, 26) end
	return true
end

-- Returns the id of the opponent involved when the local player dealt or took the blow.
function Callouts.event(view: View, event: any): number?
	local own = view.State.LocalId
	if event.Kind == "Whiff" or event.Kind == "Evade" or event.Kind == "Feint" then
		return if contact(view, event, own) and event.Source == own and event.Target ~= own and event.Target ~= 0 then event.Target else nil
	end
	local mine, onMe = event.Source == own and event.Target ~= own, event.Target == own and event.Source ~= own
	if not mine and not onMe then return nil end
	local target = view.State:Get(event.Target)
	local amount = tostring(math.max(1, math.floor(event.Value + 0.5)))
	if DAMAGE_KINDS[event.Kind] then
		local special = event.Kind == "CounterHit" or event.Kind == "Deathblow"
		if event.Kind ~= "Armored" or event.Value > 0 then popup(view, target, amount, if onMe then C.Danger elseif special then C.Gold else C.Ivory, if special then 30 else 24) end -- armour that held for 0 shows no number
		if mine and event.Kind == "CounterHit" then counter(view) elseif mine and event.Kind == "Armored" then shout(view, "ARMOURED · NO STAGGER", C.Muted, 28) end
		if mine and event.Kind == "Deathblow" then shout(view, "DEATHBLOW", C.Danger, 46, CRITICAL) end
	elseif event.Kind == "Block" then
		popup(view, target, if event.Value >= 1 then amount else "Blocked", C.Muted, 18)
		if onMe then shout(view, "BLOCKED", C.Ivory, 30) end
	elseif event.Kind == "DeflectSpark" then -- Source deflected Target's attack
		if not mine then shout(view, "DEFLECTED", C.Muted, 30) elseif not (target and ParryClash.meets(target.Model)) then shout(view, "PARRY!", C.Gold, 46, CRITICAL) end -- blades that met in the picture: the word would lie over them
	elseif event.Kind == "GuardBreak" then
		if onMe then shout(view, "GUARD BROKEN", C.Danger, 40, CRITICAL) else shout(view, "GUARD BREAK", C.Gold, 36) end
	elseif event.Kind == "StanceBreak" and mine then
		Callouts.release(view, event.Target); shout(view, "POSTURE BROKEN — DEATHBLOW!", C.Gold, 34, CRITICAL)
	elseif event.Kind == "KO" and mine then
		shout(view, "DEFEATED", C.Ivory, 34)
	end
	return if mine then event.Target else event.Source
end
function Callouts.release(view: View, source: number) if view.Warned == source and view.Priority == WARNING then view.Until, view.WarnUntil, view.Priority = 0, 0, 0 end end -- broken off: its warning makes room, another foe's stays
function Callouts.warn(view: View, counter: string, seconds: number, hint: string?, source: number?, lesson: boolean?) -- `lesson`: the order alone, in ivory (BossEncounterRules.perilous)
	local hold, order = math.clamp(seconds, 0.4, 5), string.upper(counter) .. (if hint then "  ·  " .. hint else "")
	view.Warned, view.WarnUntil = source, os.clock() + hold
	shout(view, if lesson then order else "▲ PERILOUS — " .. order .. " ▲", if lesson then C.Ivory else C.Danger, if hint then 30 else 38, WARNING, hold)
end
function Callouts.step(view: View, dt: number, snapshot: any?, hidden: boolean)
	if hidden then -- nothing from the fight survives into death, prologue or dialogue
		view.Until, view.WarnUntil, view.Priority = 0, 0, 0
		view.Text.TextTransparency, view.Text.TextStrokeTransparency, view.Text.BackgroundTransparency, view.Stroke.Transparency, view.Text.BorderSizePixel = 1, 1, 1, 1, 0
	end
	if os.clock() > view.Until and view.Text.TextTransparency < 1 then
		view.Text.TextTransparency = math.min(1, view.Text.TextTransparency + dt * 4)
		view.Stroke.Transparency = math.max(view.Text.TextTransparency, 0.1) -- the UIStroke replaces the legacy text stroke
		view.Text.BackgroundTransparency = math.max(view.Text.BackgroundTransparency, view.Text.TextTransparency) -- a warning's or the counter's plate fades with its text
		view.Text.BorderSizePixel = 0
	end
	local state = if snapshot then snapshot.State else "Idle"; view.OwnState = state
	local guarding = snapshot ~= nil and not hidden and snapshot.Open ~= true and (snapshot.Blocking or state == "Blocking" or state == "Blockstun" or state == "Deflecting") -- Open: a deflected recoil or dodged recovery is a Blockstun that cannot guard
	view.Guard.Visible = guarding
	if guarding and snapshot then
		local p = math.clamp(snapshot.Posture / math.max(snapshot.PostureCapacity, 1), 0, 1)
		view.GuardFill.Size = UDim2.fromScale(p, 1)
		view.GuardFill.BackgroundColor3 = if p > 0.75 then C.Danger else C.Gold
		view.GuardStroke.Color = if state == "Deflecting" then C.Gold elseif state == "Blockstun" then C.Ivory else C.Edge
	end
end
return table.freeze(Callouts)
