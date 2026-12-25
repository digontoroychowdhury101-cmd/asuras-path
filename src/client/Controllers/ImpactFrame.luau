--!strict
-- The slow colour grade of a great cast (Screen.grade, Screen.settle), the caster's silhouette for 2D layers, and the small sum of strength
-- the old shows' faint ink pictures share (Screen.reserve). Local caster only. Grades share EffectsPreference.MoodLuminanceCap (0.55), ease
-- over MoodMinRamp (0.40 s) or more, hold MoodMinHold (1.0 s) before they turn back, and keep the red ratio at MoodRedCeiling (0.75) or less.
-- The impact frames themselves, the pictures in which a blow lands, are HitLooks' (Hits.frames).
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Effects = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Kit = require(script.Parent.SkillKit)
local Screen = {}

local WHITE = Color3.new(1, 1, 1)

type Grade = { Brightness: number, Contrast: number, Saturation: number, TintColor: Color3 }
type State = { Want: Grade, Move: number, Dir: number, DirAt: number }
local NEUTRAL: Grade = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = WHITE }
local SMOOTH, BOTH_ENDS = Enum.EasingStyle.Sine, Enum.EasingDirection.InOut

-- What the live faint pictures of the old shows hold of their shared LuminanceCap.
local held: { [any]: number } = {}
-- Mood-tier luminance held by live slow settles (<= MoodLuminanceCap).
local moodHeld: { [any]: number } = {}
-- Grades made by Screen.grade that are still live; settle drives only these.
local grades: { [ColorCorrectionEffect]: State } = {}

-- What is left of it.
local function room(): number
	local used = 0
	for _, amount in held do used += amount end
	return math.max(0, Effects.LuminanceCap - used)
end

-- What the mood cap leaves once every live mood grade except `owner` is counted.
local function moodRoom(owner: any?): number
	local used = 0
	for other, amount in moodHeld do
		if other ~= owner then used += amount end
	end
	return math.max(0, Effects.MoodLuminanceCap - used)
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

-- `base` with every channel that `goal` names replaced (a goal may name only some of them).
local function merged(base: Grade, goal: { [string]: any }): Grade
	return {
		Brightness = if finite(goal.Brightness) then goal.Brightness else base.Brightness,
		Contrast = if finite(goal.Contrast) then goal.Contrast else base.Contrast,
		Saturation = if finite(goal.Saturation) then goal.Saturation else base.Saturation,
		TintColor = if typeof(goal.TintColor) == "Color3" then goal.TintColor else base.TintColor,
	}
end

local function currentOf(cc: ColorCorrectionEffect): Grade
	return {
		Brightness = cc.Brightness,
		Contrast = cc.Contrast,
		Saturation = cc.Saturation,
		TintColor = cc.TintColor,
	}
end

-- The tween goal that takes every channel `share` of the way from neutral toward `want`.
local function toward(want: Grade, share: number): Grade
	return {
		Brightness = want.Brightness * share,
		Contrast = want.Contrast * share,
		Saturation = want.Saturation * share,
		TintColor = WHITE:Lerp(want.TintColor, share),
	}
end

local function lerpGrade(a: Grade, b: Grade, u: number): Grade
	return {
		Brightness = a.Brightness + (b.Brightness - a.Brightness) * u,
		Contrast = a.Contrast + (b.Contrast - a.Contrast) * u,
		Saturation = a.Saturation + (b.Saturation - a.Saturation) * u,
		TintColor = a.TintColor:Lerp(b.TintColor, u),
	}
end

-- Each moodDelta call checks 3,375 probes (about 0.65 ms on a desktop CPU, several times that on a
-- phone), so the mood search below keeps its calls few.
local SEARCH_STEPS = 10 -- bisection steps: a share is found to within 1/1024 of its grade's full look
local PATH_POINTS = table.freeze({ 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875 })
-- moodShare by its exact inputs. A cast repeats the same grades from the same states, so only the
-- first cast searches. The memo is emptied if it ever holds MEMO_LIMIT entries.
local MEMO_LIMIT = 64
local shareMemo: { [string]: number } = {}
local memoCount = 0

local function gradeKey(g: Grade): string
	local tint = g.TintColor
	return string.format("%.17g/%.17g/%.17g/%.17g/%.17g/%.17g", g.Brightness, g.Contrast, g.Saturation, tint.R, tint.G, tint.B)
end

-- The largest share in [0, top] for which `test` holds, to within top / 2^SEARCH_STEPS.
local function largest(test: (number) -> boolean, top: number): number
	if test(top) then return top end
	local lo, hi = 0, top
	for _ = 1, SEARCH_STEPS do
		local mid = (lo + hi) * 0.5
		if test(mid) then lo = mid else hi = mid end
	end
	return lo
end

-- Finds the largest share in [0, 1] of `want` whose modelled worst-pixel delta fits within `avail`,
-- whose neutral/daylight red ratio stays within MoodRedCeiling, whose single-move step from
-- `current` stays within MoodLuminanceCap, and whose tween midpoint stays within `midCap`.
-- The search uses the first two checks, one model pass each. The step and path checks take two
-- passes and seven, so they run once on the answer. Only an answer that fails them is searched
-- again with every check.
local function moodShare(want: Grade, current: Grade, avail: number): number
	if avail <= 0 then return 0 end
	local key = gradeKey(want) .. "|" .. gradeKey(current) .. "|" .. string.format("%.17g", avail)
	local known = shareMemo[key]
	if known then return known end
	local currentDelta = Effects.moodDelta(current)
	local midCap = math.max(avail, currentDelta)
	local function inRoom(share: number): boolean
		local delta, redRatio = Effects.moodDelta(toward(want, share))
		return delta <= avail + 1e-7 and redRatio <= Effects.MoodRedCeiling + 1e-7
	end
	local function onPath(share: number): boolean
		local candidate = toward(want, share)
		if Effects.moodDelta(candidate, current) > Effects.MoodLuminanceCap + 1e-7 then
			return false
		end
		if share > 0 and currentDelta > 1e-6 then
			for _, u in PATH_POINTS do
				if Effects.moodDelta(lerpGrade(current, candidate, u)) > midCap + 1e-7 then
					return false
				end
			end
		end
		return true
	end
	local share = largest(inRoom, 1)
	if not onPath(share) then
		share = largest(function(s: number): boolean
			return inRoom(s) and onPath(s)
		end, share)
	end
	if memoCount >= MEMO_LIMIT then
		table.clear(shareMemo)
		memoCount = 0
	end
	shareMemo[key] = share
	memoCount += 1
	return share
end

-- Mood-tier move (Screen.settle): uses the display-space model and enforces MoodLuminanceCap,
-- MoodMinRamp, MoodRedCeiling, MoodMinHold reversal cooldown, and single-move step cap from current.
local function moveMood(trove: Kit.Trove, cc: ColorCorrectionEffect, want: Grade, seconds: number): number?
	local state = grades[cc]
	if trove.Dead or not state then return nil end
	local current = currentOf(cc)
	local _, _, signedMove = Effects.moodDelta(want, current)
	local newDir = if signedMove > 1e-4 then 1 elseif signedMove < -1e-4 then -1 else 0
	if newDir ~= 0 and state.Dir ~= 0 and newDir ~= state.Dir then
		local elapsed = os.clock() - state.DirAt
		if elapsed < Effects.MoodMinHold - 1e-6 then
			state.Move += 1
			local number = state.Move
			local waitFor = Effects.MoodMinHold - elapsed
			Kit.after(trove, waitFor, function()
				if grades[cc] == state and state.Move == number then
					moveMood(trove, cc, want, seconds)
				end
			end)
			return number
		end
	end
	local avail = moodRoom(cc)
	local baseShare = moodShare(want, current, avail)
	local share = baseShare * Effects.flash(1)
	local target = toward(want, share)
	-- Also clamp the post-ReducedFlashes step from `current` against MoodLuminanceCap.
	local stepDelta = Effects.moodDelta(target, current)
	if stepDelta > Effects.MoodLuminanceCap + 1e-7 then
		local lo, hi = 0, 1
		for _ = 1, SEARCH_STEPS do
			local mid = (lo + hi) * 0.5
			if Effects.moodDelta(lerpGrade(current, target, mid), current) <= Effects.MoodLuminanceCap then
				lo = mid
			else
				hi = mid
			end
		end
		target = lerpGrade(current, target, lo)
	end
	local cost = Effects.moodDelta(target)
	state.Want = want
	state.Move += 1
	local number = state.Move
	if newDir ~= 0 then
		state.Dir = newDir
		state.DirAt = os.clock()
	end
	moodHeld[cc] = math.max(moodHeld[cc] or 0, cost)
	local tween = Kit.tween(trove, cc, math.max(Effects.MoodMinRamp, seconds), target :: any, SMOOTH, BOTH_ENDS)
	tween.Completed:Connect(function(playback: Enum.PlaybackState)
		if playback == Enum.PlaybackState.Completed and grades[cc] == state and state.Move == number then
			moodHeld[cc] = cost
		end
	end)
	return number
end

-- Reserves up to `want` of the old shows' shared strength for `trove` (released after `seconds`
-- when given, or when `trove` is cleaned). Returns the granted share and an idempotent release fn.
function Screen.reserve(trove: Kit.Trove, want: number, seconds: number?): (number, () -> ())
	if trove.Dead or want <= 0 then
		return 0, function() end
	end
	local granted = math.min(want, room())
	if granted <= 0 then
		return 0, function() end
	end
	local token = {}
	held[token] = granted
	local released = false
	local function release()
		if released then return end
		released = true
		held[token] = nil
	end
	Kit.add(trove, release)
	if seconds and seconds > 0 then
		Kit.after(trove, seconds, release)
	end
	return granted, release
end

-- A neutral colour grade for one cast. Ending the cast eases it back to neutral before removing it,
-- so a grade never cuts out.
function Screen.grade(trove: Kit.Trove): ColorCorrectionEffect
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "AsuraSkillGrade"
	grades[cc], moodHeld[cc] = { Want = NEUTRAL, Move = 0, Dir = 0, DirAt = -math.huge }, 0
	cc.Parent = Lighting
	Kit.add(trove, function()
		local wasMood = (moodHeld[cc] or 0) > 0
		grades[cc] = nil
		local fade = if wasMood then Effects.MoodMinRamp else Effects.MinRamp
		TweenService:Create(cc, TweenInfo.new(fade, SMOOTH, BOTH_ENDS), toward(NEUTRAL, 1) :: any):Play()
		task.delay(fade, function()
			moodHeld[cc] = nil
			cc:Destroy()
		end)
	end)
	return cc
end

-- Eases the grade toward `goal` and leaves it there (void dimming, stance tension).
function Screen.settle(trove: Kit.Trove, cc: ColorCorrectionEffect, goal: { [string]: any }, seconds: number)
	local state = grades[cc]
	if state then moveMood(trove, cc, merged(state.Want, goal), seconds) end
end

-- The caster drawn in a ViewportFrame exactly where they stand on screen, tinted `tint`. Returns
-- the frame, or nil when the model cannot be cloned.
local function silhouette(parent: Instance, model: Model, view: CFrame, fov: number, tint: Color3, scale: number, z: number, flat: boolean?): ViewportFrame?
	local viewport = Instance.new("ViewportFrame")
	viewport.Size, viewport.AnchorPoint = UDim2.fromScale(scale, scale), Vector2.new(0.5, 0.5)
	viewport.Position, viewport.BackgroundTransparency, viewport.ZIndex = UDim2.fromScale(0.5, 0.5), 1, z
	viewport.Ambient, viewport.LightColor, viewport.ImageColor3 = WHITE, WHITE, tint
	local camera = Instance.new("Camera")
	camera.CFrame, camera.FieldOfView, camera.Parent = view, fov, viewport
	viewport.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local was = model.Archivable
	model.Archivable = true
	local clone = model:Clone()
	model.Archivable = was
	if not clone then return nil end
	for _, d in clone:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("GuiBase") or d:IsA("Constraint") or d:IsA("Beam") then
			d:Destroy()
		elseif flat and (d:IsA("Decal") or d:IsA("SurfaceAppearance") or d:IsA("Clothing")) then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			if flat then d.Color, d.Material = WHITE, Enum.Material.Neon end
		end
	end
	clone.Parent = world
	viewport.Parent = parent
	return viewport
end

Screen.silhouette = silhouette -- the caster drawn exactly where they stand, for other 2D layers

return table.freeze(Screen)
