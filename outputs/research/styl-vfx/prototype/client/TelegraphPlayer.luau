--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Client/TelegraphPlayer
-- Plays slam telegraphs on this client from server cues. One frame connection serves every live telegraph and is
-- dropped when the last one ends. A telegraph ends after its last frame plus its particles' linger, or on a server
-- cancel (a short fade). When its anchor leaves this client (streamed out or destroyed) it ends at once for a player
-- out of the hit's reach (Telegraph.AnchorReach); within reach it keeps drawing, since the server still lands the hit.
-- The engine (clock, frame signal, anchors, drawing) is injected, so the Luau CLI test drives it with fakes.
local Player = {}
Player.__index = Player

export type Connection = { Disconnect: (any) -> () }
export type PlanItem = { Phase: string, At: number, Run: () -> () }
export type Visual = {
	Linger: number,
	Plan: { PlanItem },
	apply: (any, any, boolean) -> (),
	destroy: (any) -> (),
}
export type Engine = {
	now: () -> number,
	connectFrame: (step: () -> ()) -> Connection,
	watchAnchor: (anchor: any, gone: () -> ()) -> Connection?,
	present: (anchor: any) -> boolean,
	position: () -> (number?, number?, number?),
	draw: (cue: any) -> Visual,
	changed: (() -> ())?,
	maxDistance: number?,
}
type Event = { At: number, Run: () -> () }
type Live = {
	Cue: any,
	Marks: any,
	Ends: number,
	Visual: Visual,
	Watch: Connection?,
	Events: { Event },
	Next: number,
	CancelAt: number?,
	FirstDrawn: number?,
	ImpactDrawn: number?,
	InsideAtImpact: boolean?,
	Frames: number,
}

local RECORDS = 64
local SEEN = 256
-- An authored emit this many seconds late (a cue that arrived late, a long hitch) is dropped, not fired out of time.
local STALE = 0.25

function Player.new(engine: Engine, telegraph: any)
	local self = setmetatable({}, Player)
	self._engine = engine
	self._telegraph = telegraph
	self._live = {} :: { [number]: Live }
	self._seen = {} :: { [number]: boolean }
	self._seenOrder = {} :: { number }
	self._frame = nil :: Connection?
	self._records = {} :: { any }
	self._pin = nil :: number?
	self.Counts = { Played = 0, Finished = 0, Cancelled = 0, AnchorGone = 0, AnchorKept = 0, Cleared = 0, Expired = 0, Duplicate = 0, Far = 0, Invalid = 0, Stale = 0, Errors = 0 }
	return self
end

local function remember(self: any, id: number)
	if self._seen[id] then
		return
	end
	self._seen[id] = true
	table.insert(self._seenOrder, id)
	if #self._seenOrder > SEEN then
		self._seen[table.remove(self._seenOrder, 1) :: number] = nil
	end
end

function Player:_changed()
	local changed = self._engine.changed
	if changed then
		changed()
	end
end

local function inReach(T: any, cue: any, x: number?, z: number?): boolean
	return x ~= nil and z ~= nil and T.within(cue, x, z, T.AnchorReach)
end

-- The anchor left this client mid-telegraph. Out of reach the telegraph ends at once; within reach it drops the watch
-- and keeps drawing to its end.
function Player:_anchorLost(id: number)
	local live: Live? = self._live[id]
	if not live then
		return
	end
	local x, _, z = self._engine.position()
	if not inReach(self._telegraph, live.Cue, x, z) then
		self:_finish(id, "AnchorGone")
		return
	end
	if live.Watch then
		live.Watch:Disconnect()
		live.Watch = nil
	end
	self.Counts.AnchorKept += 1
	self:_changed()
end

function Player:play(packet: any): (boolean, string?)
	local T = self._telegraph
	local engine: Engine = self._engine
	local cue, why = T.readCue(packet)
	if not cue then
		self.Counts.Invalid += 1
		return false, why
	end
	if self._live[cue.Id] or self._seen[cue.Id] then
		self.Counts.Duplicate += 1
		return false, "duplicate"
	end
	remember(self, cue.Id)
	local marks = T.marks(cue.Spec)
	if engine.now() - cue.Start >= T.seconds(marks.Done) then
		self.Counts.Expired += 1
		return false, "expired"
	end
	local x, _, z = engine.position()
	-- An anchored cue whose anchor is not here (it arrives as nil once streamed out) plays unanchored within reach.
	local anchor = cue.Anchor
	local kept = false
	if cue.Anchored and (anchor == nil or not engine.present(anchor)) then
		if not inReach(T, cue, x, z) then
			self.Counts.AnchorGone += 1
			return false, "anchor gone"
		end
		anchor = nil
		kept = true
	end
	local far = engine.maxDistance
	if far and x and z and (x - cue.X) ^ 2 + (z - cue.Z) ^ 2 > far * far then
		self.Counts.Far += 1
		return false, "far"
	end
	local ok, drawn = pcall(engine.draw, cue)
	if not ok then
		self.Counts.Errors += 1
		return false, tostring(drawn)
	end
	local visual = drawn :: Visual
	local starts = { Windup = 0, Impact = T.seconds(marks.Impact), Recovery = T.seconds(marks.ActiveEnd) }
	local events: { Event } = {}
	for _, item in visual.Plan do
		local base = (starts :: any)[item.Phase]
		if base then
			table.insert(events, { At = base + item.At, Run = item.Run })
		end
	end
	table.sort(events, function(a: Event, b: Event)
		return a.At < b.At
	end)
	local live: Live = {
		Cue = cue,
		Marks = marks,
		Ends = T.seconds(marks.Done) + math.max(0, visual.Linger),
		Visual = visual,
		Watch = nil,
		Events = events,
		Next = 1,
		CancelAt = nil,
		FirstDrawn = nil,
		ImpactDrawn = nil,
		InsideAtImpact = nil,
		Frames = 0,
	}
	self._live[cue.Id] = live
	if anchor ~= nil then
		local id = cue.Id
		live.Watch = engine.watchAnchor(anchor, function()
			self:_anchorLost(id)
		end)
	end
	self.Counts.Played += 1
	if kept then
		self.Counts.AnchorKept += 1
	end
	if not self._frame then
		self._frame = engine.connectFrame(function()
			self:step()
		end)
	end
	self:_changed()
	return true, nil
end

function Player:step()
	local T = self._telegraph
	local engine: Engine = self._engine
	local now = engine.now()
	local x, _, z = engine.position()
	local ended: { { any } } = {}
	for id, live in self._live :: { [number]: Live } do
		-- A cancelled telegraph holds the moment it was cancelled while it fades: a wave cancelled just before impact
		-- must not show its front during the fade (agy code review, 8 Dec 14:30).
		local elapsed = if self._pin then self._pin elseif live.CancelAt then live.CancelAt - live.Cue.Start else now - live.Cue.Start
		local sample = T.sample(live.Cue.Spec, elapsed)
		local gone = false
		if live.CancelAt then
			sample, gone = T.cancelled(sample, now - live.CancelAt)
		else
			while live.Next <= #live.Events and live.Events[live.Next].At <= elapsed do
				local event = live.Events[live.Next]
				live.Next += 1
				if elapsed - event.At > STALE then
					self.Counts.Stale += 1
				elseif not pcall(event.Run) then
					self.Counts.Errors += 1
				end
			end
		end
		local inside = x ~= nil and z ~= nil and T.within(live.Cue, x, z, 0)
		live.Visual:apply(sample, inside)
		live.Frames += 1
		if not live.FirstDrawn then
			live.FirstDrawn = now
		end
		if not live.ImpactDrawn and not live.CancelAt and sample.Phase ~= "Windup" then
			live.ImpactDrawn = now
			live.InsideAtImpact = inside
		end
		if gone then
			table.insert(ended, { id, "Cancelled" })
		elseif not self._pin and elapsed >= live.Ends then
			table.insert(ended, { id, "Finished" })
		end
	end
	for _, item in ended do
		self:_finish(item[1], item[2])
	end
	if next(self._live) == nil and self._frame then
		self._frame:Disconnect()
		self._frame = nil
	end
end

function Player:_finish(id: number, reason: string)
	local live: Live? = self._live[id]
	if not live then
		return
	end
	self._live[id] = nil
	if live.Watch then
		live.Watch:Disconnect()
	end
	if not pcall(live.Visual.destroy, live.Visual) then
		self.Counts.Errors += 1
	end
	self.Counts[reason] += 1
	local T = self._telegraph
	table.insert(self._records, {
		Id = id,
		Reason = reason,
		Start = live.Cue.Start,
		Impact = live.Cue.Start + T.seconds(live.Marks.Impact),
		FirstDrawn = live.FirstDrawn,
		ImpactDrawn = live.ImpactDrawn,
		InsideAtImpact = live.InsideAtImpact,
		Frames = live.Frames,
		Ended = self._engine.now(),
	})
	if #self._records > RECORDS then
		table.remove(self._records, 1)
	end
	if next(self._live) == nil and self._frame then
		self._frame:Disconnect()
		self._frame = nil
	end
	self:_changed()
end

-- A cancel for an id not seen yet still marks it, so a cue that arrives after its cancel is dropped.
function Player:cancel(id: any): boolean
	if type(id) ~= "number" then
		return false
	end
	local live: Live? = self._live[id]
	if not live then
		remember(self, id)
		return false
	end
	if live.CancelAt then
		return false
	end
	live.CancelAt = self._engine.now()
	live.Next = #live.Events + 1
	return true
end

function Player:clear()
	local ids = {}
	for id in self._live do
		table.insert(ids, id)
	end
	for _, id in ids do
		self:_finish(id, "Cleared")
	end
end

-- Holds every telegraph at `seconds` after its start (nil releases); for still captures only.
function Player:pin(seconds: number?)
	self._pin = seconds
end

function Player:stats()
	local live, watches = 0, 0
	for _, entry in self._live :: { [number]: Live } do
		live += 1
		if entry.Watch then
			watches += 1
		end
	end
	return { Live = live, Watches = watches, Frame = if self._frame then 1 else 0, Seen = #self._seenOrder, Records = #self._records, Counts = table.clone(self.Counts) }
end

function Player:records(): { any }
	return table.clone(self._records)
end

function Player:destroy()
	self:clear()
	if self._frame then
		self._frame:Disconnect()
		self._frame = nil
	end
end

return Player
