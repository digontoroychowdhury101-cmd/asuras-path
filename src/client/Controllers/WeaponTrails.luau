--!strict
-- Weapon trails. Every swing in view draws the path the server actually sweeps, as it happens. AsuraStrike names what the
-- server selected: a baked blade (StrikeTrajectories) with its scale, reach bonus and committed yaw, or the StrikeGeometry
-- path. A swing with a local clip grows along that blade on the clip's own clock, so the trail stays on the blade and stops
-- with it in hitstop; anything else grows on the strike's clock. Each point is placed once, in world space, by the root as
-- it stands when the point is emitted, as the server's sweep does, and stays where the blade passed. Before the record
-- arrives (a predicted swing) the root's facing and the model's scale stand in. An arc that misses a body really missed it.
-- A tier-1 gameplay cue: shaped by the move so it reads in grayscale and with reduced effects, and gone before the next
-- swing can start. Each segment shrinks away on its fighter's clip clock (PlaybackScale), so a hit freeze holds the arc full
-- and the fade resumes after it (creator video 09). The whole trajectory at once is a debug outline only, behind the Workspace attribute AsuraDebugReach.
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Assets = require(Shared.Shared.PresentationAssets)
local Strike = require(Shared.Simulation.StrikeGeometry)
local Trajectories = require(Shared.Shared.StrikeTrajectories)
local PlaybackScale = require(script.Parent.PlaybackScale)
local Smear = require(script.Parent.BladeSmear)
local ParryClash = require(script.Parent.ParryClash)
local Controller = {}
Controller.__index = Controller
-- Each weapon family's own trail (styl-vfx coverage B2, 12 Dec): a colour keyed by weapon id, and a width where the weapon's
-- weight should show in the stroke (fists and daggers thin, polearms and great blades broad). Any other weapon draws the default.
local COLORS = { CalamityBoneCleaver=Color3.fromRGB(215,33,27), HeavenPiercingGuandao=Color3.fromRGB(74,222,255),
	TwinDaggers=Color3.fromRGB(139,66,221), Catalyst=Color3.fromRGB(83,241,208),
	Unarmed=Color3.fromRGB(222,214,198), Jian=Color3.fromRGB(206,216,230), Dao=Color3.fromRGB(236,200,150),
	Guandao=Color3.fromRGB(214,160,92), Odachi=Color3.fromRGB(190,204,232), ChainScythe=Color3.fromRGB(150,152,164),
	WarFan=Color3.fromRGB(188,230,220), PrayerOfTheDefiled=Color3.fromRGB(168,146,182), IronBullMaul=Color3.fromRGB(212,122,64) }
local WIDTHS: { [string]: number } = { Unarmed=0.18, TwinDaggers=0.2, ChainScythe=0.24, Guandao=0.4, Odachi=0.38,
	HeavenPiercingGuandao=0.4, WarFan=0.46, PrayerOfTheDefiled=0.36, CalamityBoneCleaver=0.44, IronBullMaul=0.5 }
local DEFAULT_COLOR = Color3.fromRGB(237, 192, 118)
local SAMPLES = 8
local FADE = 0.15 -- shorter than any recovery, so a fading arc never reads as the next attack
local HOLD = 0.3 -- longest a hit freeze may hold a finished carrier's fade before it is removed anyway
local RANGE = 80
local STALE = 0.5 -- records older than this (late replication, streaming in) are not drawn
local LIVE = 0.15 -- a record this long past its active frames belongs to an earlier swing, even of the same move
-- A move's own trace: one colour, unlit, fading from Near to Far along each segment. Every other move keeps the
-- weapon's lit trail.
type Style = { Color: Color3, Width: number, Near: number, Far: number }
local STYLES: { [string]: Style } = { Jian_Heavy = { Color = Color3.fromRGB(156, 130, 93), Width = 0.12, Near = 0.56, Far = 0.85 } }

-- The trail's picture: soft across its width, even along its length, so the pieces join without a seam. A beam with no picture is a
-- hard white plank (Studio films 133 and 165, 24 Dec). Fetched ahead: until a picture arrives its beam draws as a plank too.
local BAND = "rbxassetid://139546609674187"
local SOFT = 1.6 -- the picture fades toward its sides; this much wider reads as the same weight
task.spawn(function()
	pcall(function()
		local band, glow = Instance.new("Beam"), Instance.new("ParticleEmitter")
		band.Texture, glow.Texture = BAND, "rbxassetid://86438915917473" -- the soft swell of a hit too (SanguineGeometry.pulse)
		game:GetService("ContentProvider"):PreloadAsync({ band, glow })
	end)
end)
-- How broad the stroke is a share `k` of the way along: drawn out thin where it starts, heaviest past its middle, pointed at its end.
local function swell(k: number): number return math.max(0.06, math.sin(math.pi * math.clamp(k, 0, 1) ^ 1.6)) end

-- Segments still shrinking: full width at each end, age on their fighter's clip clock (real time for the debug outline).
local fading: { [Beam]: { Width0: number, Width1: number, Age: number, Model: Model? } } = setmetatable({}, { __mode = "k" }) :: any

-- The new look (BladeSmear, off by default): each trail's smear, aged on its fighter's clip clock like the segments above.
local smears: { [Smear.Smear]: Model } = {}
local frame = 1 / 30 -- seconds covered by this update; places the blade passed within it are spread over it

local function smearOn(carrier: BasePart, model: Model, move: string?, color: Color3, style: Style?): Smear.Smear?
	if not Smear.on() then
		return nil
	end
	local smear = Smear.new(carrier, { Edge = color:Lerp(Color3.new(1, 1, 1), if style then 0.2 else 0.55), Body = color,
		Heavy = move ~= nil and not string.match(move, "_L%d+$"), Light = if style then 0 else nil })
	smears[smear] = model
	return smear
end

-- `bend`: both ends know which way the tip runs there (point), and the piece bows from one to the other. A cut is baked as three or four
-- places 40 degrees apart; laid straight between them it was a wire hoop with corners (the Monk's film, version 833, 24 Dec).
local function beam(carrier: BasePart, a: Attachment, b: Attachment, color: Color3, width: number, style: Style?, model: Model?, from: number?, to: number?, bend: boolean?)
	local item = Instance.new("Beam")
	item.Attachment0, item.Attachment1, item.FaceCamera, item.Segments = a, b, true, 1
	item.Texture, item.TextureMode, item.TextureSpeed = BAND, Enum.TextureMode.Stretch, 0
	if bend then
		local pull = (b.Position - a.Position).Magnitude * 0.345 -- the arc of a circle, for turns of this size
		item.CurveSize0, item.CurveSize1, item.Segments = pull, pull, 8
	end
	if style then
		item.Color, item.Transparency, item.LightEmission = ColorSequence.new(style.Color), NumberSequence.new(style.Near, style.Far), 0
	else
		item.Color, item.Transparency, item.LightEmission = ColorSequence.new(color), NumberSequence.new(0.2), 0.6
	end
	local w0, w1 = width, width
	if from and to and not style then w0, w1 = width * SOFT * swell(from), width * SOFT * swell(to) end
	item.Width0, item.Width1 = w0, w1
	item.Parent = carrier
	fading[item] = { Width0 = w0, Width1 = w1, Age = 0, Model = model }
end

local function age(step: number)
	local now = os.clock()
	for smear, model in smears do
		-- in the hold of a hit it ages at half pace: standing still, a stroke hung in the air for 0.4 s and hid the next cut (film 794)
		if not smear.Carrier.Parent or not smear:step(step * math.max(0.5, PlaybackScale.of(model, now))) then
			smears[smear] = nil
		end
	end
	for item, f in fading do
		f.Age += step * (if f.Model then (PlaybackScale.of(f.Model, now)) else 1)
		local left = math.max(0, 1 - f.Age / FADE)
		item.Width0, item.Width1 = f.Width0 * left, f.Width1 * left
		if left <= 0 or not item.Parent then
			fading[item] = nil
		end
	end
end

local function carrierAt(folder: Instance, at: CFrame): BasePart
	local carrier = Instance.new("Part")
	carrier.Name, carrier.Anchored, carrier.Transparency, carrier.Size = "StrikeArc", true, 1, Vector3.one * 0.2
	carrier.CanCollide, carrier.CanQuery, carrier.CanTouch, carrier.CastShadow = false, false, false, false
	carrier.CFrame = at
	carrier.Parent = folder
	return carrier
end

-- `way`: the way the tip runs here; a bent piece leaves along it.
local function point(carrier: BasePart, at: Vector3, way: Vector3?): Attachment
	local a = Instance.new("Attachment")
	a.Position = at
	if way and way.Magnitude > 1e-3 then a.CFrame = CFrame.lookAt(at, at + way) * CFrame.Angles(0, math.pi / 2, 0) end -- a Beam leaves along X
	a.Parent = carrier
	return a
end

-- The frame the server sweeps in this tick: the root as it stands, turned to the committed yaw (CharacterService.strikeFrame).
local function strikeFrame(root: CFrame, yaw: number?): CFrame
	if not yaw then
		return root
	end
	local look = root.LookVector
	return CFrame.new(root.Position) * CFrame.Angles(0, Strike.delta(Strike.yaw(look.X, look.Z) or 0, yaw), 0) * root.Rotation
end

-- One growing trail. `tipAt(index)` gives a world-space tip and hilt for each sample passed since the last call.
type Ribbon = { Key: string, Model: Model, Carrier: BasePart, Last: Attachment?, Drawn: number, Color: Color3, Width: number, Debug: boolean?, Style: Style?, Smear: Smear.Smear? }
type GenericTrail = { Strike: Strike.Strike, Ribbon: Ribbon }

-- A baked thrust: its tip hardly moves while it hits.
local function thrusts(data: any): boolean
	local hx, hy, hz, ax, ay, az = Trajectories.segment(data, 0, 0, 1)
	local _, _, _, bx, by, bz = Trajectories.segment(data, 1, 0, 1)
	local tip = Vector3.new(ax, ay, az)
	return (Vector3.new(bx, by, bz) - tip).Magnitude < 0.35 * (tip - Vector3.new(hx, hy, hz)).Magnitude
end

-- One soft streak from `hand` to `tip`, thin where it starts, broadest past its middle, pointed at its end.
local function streak(ribbon: Ribbon, hand: Vector3, tip: Vector3)
	local carrier = ribbon.Carrier
	local function on(k: number): Attachment return point(carrier, carrier.CFrame:PointToObjectSpace(hand:Lerp(tip, k))) end
	local broad = on(0.65)
	ribbon.Last = on(0)
	beam(carrier, ribbon.Last, broad, ribbon.Color, ribbon.Width, ribbon.Style, ribbon.Model, 0, 0.65)
	beam(carrier, broad, on(1), ribbon.Color, ribbon.Width, ribbon.Style, ribbon.Model, 0.65, 1)
end

-- `count`: how many samples the whole swing has.
local function grow(ribbon: Ribbon, upTo: number, count: number, tipAt: (number) -> (Vector3, Vector3), data: any)
	local carrier, from, pieces = ribbon.Carrier, ribbon.Drawn, math.max(count - 1, 1)
	for index = from + 1, upTo do
		local tip, hilt = tipAt(index)
		if ribbon.Smear then
			if index == 1 and data and thrusts(data) then ribbon.Smear:pierce(tip, hilt) end
			ribbon.Smear:add(tip, hilt, frame * (upTo - index) / (upTo - from))
			ribbon.Drawn = index
			continue
		end
		-- a stab: the tip hardly moves (a full circle also ends where it began, but is far off halfway), and along its path the trail is a lump
		if index == 1 and not ribbon.Style then
			local ends = tipAt(count)
			local halfway = tipAt(math.ceil(count / 2))
			if math.max((ends - tip).Magnitude, (halfway - tip).Magnitude) < 0.35 * (tip - hilt).Magnitude then
				streak(ribbon, hilt:Lerp(ends, 0.35), ends + (ends - hilt).Unit * 0.6)
				ribbon.Drawn = count
				return
			end
		end
		local before = if index > 1 then tipAt(index - 1) else tip
		local after = if index < count then tipAt(index + 1) else tip
		local current = point(carrier, carrier.CFrame:PointToObjectSpace(tip), carrier.CFrame:VectorToObjectSpace(after - before))
		if ribbon.Last then
			beam(carrier, ribbon.Last, current, ribbon.Color, ribbon.Width, ribbon.Style, ribbon.Model, (index - 2) / pieces, (index - 1) / pieces, true)
		end
		if ribbon.Debug then
			beam(carrier, point(carrier, carrier.CFrame:PointToObjectSpace(hilt)), current, ribbon.Color, 0.06, nil, ribbon.Model) -- the swept segment itself
		end
		ribbon.Last, ribbon.Drawn = current, index
	end
end

local function finish(ribbon: Ribbon)
	Debris:AddItem(ribbon.Carrier, FADE + HOLD)
end

local function finishGeneric(trails: { [number]: GenericTrail }, id: number)
	local entry = trails[id]
	if entry then
		finish(entry.Ribbon)
		trails[id] = nil
	end
end

-- Debug outline: the trajectory the server selected for this strike, whole, in its frame as the record is seen. A root
-- that moves afterward moves the sweep with it; the segments drawn as the trail grows show that.
local function draw(folder: Instance, root: BasePart, strike: Strike.Strike)
	local carrier = carrierAt(folder, strikeFrame(root.CFrame, strike.Yaw))
	carrier.Name = "StrikeDebug"
	local color = (COLORS :: any)[strike.Weapon] or DEFAULT_COLOR
	local data = if strike.Baked and strike.Move then Trajectories.forMove(strike.Move) else nil
	local shape = { Arc = strike.Arc, Reach = strike.Reach, Lunge = strike.Lunge }
	if data or strike.Arc > Strike.SlashArc then
		-- The tip's path plus the blade at each end.
		local count = if data then #data.Samples else SAMPLES + 1
		local function sample(index: number): (Vector3, Vector3)
			local progress = (index - 1) / math.max(count - 1, 1)
			local hx, hy, hz, tx, ty, tz
			if data then
				hx, hy, hz, tx, ty, tz = Trajectories.segment(data, progress, strike.Bonus, strike.Scale)
			else
				hx, hy, hz, tx, ty, tz = Strike.segment(shape, progress, 0)
			end
			return Vector3.new(tx, ty, tz), Vector3.new(hx, hy, hz)
		end
		local previous: Attachment? = nil
		for index = 1, count do
			local tip, hilt = sample(index)
			local current = point(carrier, tip)
			if previous then
				beam(carrier, previous, current, color, 0.32)
			end
			if index == 1 or index == count then
				beam(carrier, point(carrier, hilt), current, color, 0.08)
			end
			previous = current
		end
	else
		-- Thrust: one line from the hilt to full extension.
		local ax, ay, az, bx, by, bz = Strike.segment(shape, 1, 0)
		beam(carrier, point(carrier, Vector3.new(ax, ay, az)), point(carrier, Vector3.new(bx, by, bz)), color, 0.3)
	end
	Debris:AddItem(carrier, FADE + 0.05)
end

function Controller.new(state: any): any
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "AsuraStrikeArcs", Workspace
	return setmetatable({ State = state, Folder = folder, Seen = {} :: { [number]: string }, Ribbons = {} :: { [number]: Ribbon }, Generic = {} :: { [number]: GenericTrail }, Strikes = {} :: { [number]: Strike.Strike }, Tick = 0, Animations = nil :: any }, Controller)
end

-- The trail of a baked swing, on its clip's clock. `strike` is the server's record of this swing, if it has arrived.
local function bakedTrail(self: any, id: number, root: BasePart, model: Model, data: any, clip: number, key: string, strike: Strike.Strike?, debug: boolean, move: string?, short: number?)
	local ribbon = self.Ribbons[id]
	if ribbon and (ribbon.Model ~= model or ribbon.Key ~= key) then
		finish(ribbon)
		ribbon = nil
		self.Ribbons[id] = nil
	end
	if clip < data.ClipContact then
		return
	end
	local samples = data.Samples
	if not ribbon then
		local weapon = string.split(key, "_")[1]
		local style = if move then STYLES[move] else nil
		local color, carrier = (COLORS :: any)[weapon] or DEFAULT_COLOR, carrierAt(self.Folder, root.CFrame)
		ribbon = { Key = key, Model = model, Carrier = carrier, Last = nil, Drawn = 0,
			Smear = smearOn(carrier, model, move, if style then style.Color else color, style), Color = color, Width = if style then style.Width else WIDTHS[weapon] or 0.3, Debug = debug, Style = style }
		self.Ribbons[id] = ribbon
	end
	if ribbon.Drawn >= #samples then
		return
	end
	local span = math.max(data.ClipActiveEnd - data.ClipContact, 1e-3)
	local reached = 1 + math.floor(math.clamp((clip - data.ClipContact) / span, 0, 1) * (#samples - 1) + 1e-6)
	local at = strikeFrame(root.CFrame, if strike then strike.Yaw else nil) * CFrame.new(0, 0, short or 0) -- a step cut short of a foe
	local bonus = if strike then strike.Bonus else 0
	local scale = if strike then strike.Scale else model:GetScale()
	grow(ribbon, reached, #samples, function(index: number): (Vector3, Vector3)
		local hx, hy, hz, tx, ty, tz = Trajectories.segment(data, (index - 1) / math.max(#samples - 1, 1), bonus, scale)
		return at:PointToWorldSpace(Vector3.new(tx, ty, tz)), at:PointToWorldSpace(Vector3.new(hx, hy, hz))
	end, data)
end

-- The trail of a swing with no local baked clip, on the server's strike clock along what it selected.
local function strikeTrail(self: any, id: number, root: BasePart, now: number)
	local entry = self.Generic[id]
	if not entry then
		return
	end
	local strike, ribbon = entry.Strike, entry.Ribbon
	-- A tall boss's blow is swept lower than his root (AsuraStrikeDrop, studs, set with the strike): drawn at the root it flew over the player's head.
	local drop = tonumber(ribbon.Model:GetAttribute("AsuraStrikeDrop")) or 0
	local at = strikeFrame(root.CFrame - Vector3.yAxis * drop, strike.Yaw)
	local data = if strike.Baked and strike.Move then Trajectories.forMove(strike.Move) else nil
	local shape = { Arc = strike.Arc, Reach = strike.Reach, Lunge = strike.Lunge }
	if data or strike.Arc > Strike.SlashArc then
		local steps = if data then #data.Samples - 1 else math.max(SAMPLES, math.ceil(strike.Arc / 12)) -- a full circle in eight straight pieces is a board
		local reached = 1 + math.floor(math.clamp((now - strike.Start) / math.max(strike.Active, 1e-3), 0, 1) * steps + 1e-6)
		grow(ribbon, reached, steps + 1, function(index: number): (Vector3, Vector3)
			local progress = (index - 1) / math.max(steps, 1)
			local hx, hy, hz, tx, ty, tz
			if data then
				hx, hy, hz, tx, ty, tz = Trajectories.segment(data, progress, strike.Bonus, strike.Scale)
			else
				hx, hy, hz, tx, ty, tz = Strike.segment(shape, progress, 0)
			end
			local tip, hilt = Vector3.new(tx, ty, tz), Vector3.new(hx, hy, hz)
			-- The generic sweep starts at the body; about half of it is weapon, and only that much is smeared.
			return at:PointToWorldSpace(tip), at:PointToWorldSpace(if ribbon.Smear and not data then tip:Lerp(hilt, 0.5) else hilt)
		end, data)
		if reached > steps then
			finishGeneric(self.Generic, id)
		end
	elseif ribbon.Smear then
		local ax, ay, az, bx, by, bz = Strike.segment(shape, 1, 0)
		local from, to = at:PointToWorldSpace(Vector3.new(ax, ay, az)), at:PointToWorldSpace(Vector3.new(bx, by, bz))
		for index = 0, 4 do
			ribbon.Smear:add(from:Lerp(to, 0.2 + index * 0.2), from, frame * (4 - index) / 4)
		end
		ribbon.Smear:pierce(to, from)
		finishGeneric(self.Generic, id)
	elseif not ribbon.Last then
		local ax, ay, az, bx, by, bz = Strike.segment(shape, 1, 0)
		streak(ribbon, at:PointToWorldSpace(Vector3.new(ax, ay, az)), at:PointToWorldSpace(Vector3.new(bx, by, bz)))
		finishGeneric(self.Generic, id)
	end
end

local function updateTrails(self: any, now: number)
	local own = self.State:Own()
	if not own or not own.Root then
		return
	end
	local admitted = 0
	local debug = Workspace:GetAttribute("AsuraDebugReach") == true
	for id, e in self.State.Entities do
		local root = e.Root
		if not root or (own.Root.Position - root.Position).Magnitude > RANGE then
			continue
		end
		admitted += 1
		if admitted > Assets.Limits.TrailActors then
			break
		end
		local fresh: Strike.Strike? = nil
		local record = e.Model:GetAttribute("AsuraStrike")
		if type(record) == "string" and record ~= self.Seen[id] then
			self.Seen[id] = record
			fresh = Strike.decode(record)
			self.Strikes[id] = fresh
		end
		if ParryClash.meets(e.Model) then -- his blade was stopped: no swing runs on through the player
			local ribbon, generic = self.Ribbons[id], self.Generic[id]
			if ribbon then ribbon.Carrier:Destroy() end
			if generic then generic.Ribbon.Carrier:Destroy() end
			self.Ribbons[id], self.Generic[id] = nil, nil
			continue
		end
		local data, clip, key, move, short = nil, 0, "", nil, nil :: number?
		if self.Animations then
			data, clip, key, move, short = self.Animations:Swing(e.Model)
		end
		-- The server's record of the swing on show, if it has one yet; its selection decides which path this is.
		local latest = self.Strikes[id]
		local strike = if latest and data and latest.Move == move and now - (latest.Start + latest.Active) < LIVE then latest else nil
		if strike and not strike.Baked then
			data = nil
		end
		if data then
			bakedTrail(self, id, root, e.Model, data, clip, key, strike, debug, move, short)
			finishGeneric(self.Generic, id)
		elseif self.Ribbons[id] then
			finish(self.Ribbons[id])
			self.Ribbons[id] = nil
		end
		if fresh and now - (fresh.Start + fresh.Active) < STALE then
			if debug then
				draw(self.Folder, root, fresh)
			end
			-- A fighter whose own blade is already smeared (ShenPresentation) gets no second stroke.
			if not data and not (Smear.on(e.Model) and e.Model:GetAttribute("AsuraOwnSmear")) then
				finishGeneric(self.Generic, id)
				local style = if fresh.Move then STYLES[fresh.Move] else nil
				local color, carrier = (COLORS :: any)[fresh.Weapon] or DEFAULT_COLOR, carrierAt(self.Folder, CFrame.new(root.Position))
				self.Generic[id] = { Strike = fresh, Ribbon = { Key = record, Model = e.Model, Carrier = carrier,
					Smear = smearOn(carrier, e.Model, fresh.Move, if style then style.Color else color, style), Last = nil, Drawn = 0, Color = color, Width = if style then style.Width else WIDTHS[fresh.Weapon] or 0.32,
					Debug = debug, Style = style } :: Ribbon }
			end
		end
		local entry: GenericTrail? = self.Generic[id]
		if entry and entry.Ribbon.Model ~= e.Model then
			finishGeneric(self.Generic, id)
		else
			strikeTrail(self, id, root, now)
		end
	end
end

function Controller.Update(self: any, dt: number)
	self.Tick += dt
	if self.Tick < 1 / 30 and not Smear.on() then -- the smear follows the blade every frame
		return
	end
	local step = self.Tick
	self.Tick, frame = 0, step
	age(step)
	for id in self.Seen do
		if not self.State:Get(id) then
			self.Seen[id] = nil
			self.Strikes[id] = nil
		end
	end
	local now = Workspace:GetServerTimeNow()
	updateTrails(self, now)
	-- Cleanup also runs for actors skipped by the draw limit or range check.
	for id, entry: GenericTrail in self.Generic do
		local actor = self.State:Get(id)
		if not actor or actor.Model ~= entry.Ribbon.Model or now - entry.Strike.Start >= math.max(entry.Strike.Active, 1e-3) then
			finishGeneric(self.Generic, id)
		end
	end
	for id, ribbon: Ribbon in self.Ribbons do
		local actor = self.State:Get(id)
		local data, _, key
		if actor and actor.Model == ribbon.Model and self.Animations then
			data, _, key = self.Animations:Swing(actor.Model)
		end
		if not data or key ~= ribbon.Key then
			finish(ribbon)
			self.Ribbons[id] = nil
		end
	end
end

function Controller.Destroy(self: any)
	self.Folder:Destroy()
	table.clear(smears)
	table.clear(self.Seen)
	table.clear(self.Ribbons)
	table.clear(self.Generic)
	table.clear(self.Strikes)
end

return Controller
