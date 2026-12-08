--!strict
-- Offline checks for the STYL VFX telegraph prototype: the 60 fps timeline, the Emit attribute plan, the client
-- player's lifetime rules (driven by a fake clock, frame signal, anchors and drawing) and the server director.
-- Run from the repo root: work/bin/luau/luau.exe outputs/research/styl-vfx/prototype/test_slam_telegraph.luau
local Telegraph = require("./shared/SlamTelegraph")
local EmitPlan = require("./shared/EmitPlan")
local GroundTone = require("./shared/GroundTone")
local TelegraphPlayer = require("./client/TelegraphPlayer")
local Director = require("./server/SlamDirector")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end
local function near(a: number?, b: number, eps: number?): boolean
	return a ~= nil and math.abs(a - b) <= (eps or 1e-9)
end

-- Timeline: frames at 60 fps.
local slam = Telegraph.GroundSlam
check("ground slam is valid", (Telegraph.validate(slam)))
local m = Telegraph.marks(slam)
check("impact on frame 72", m.Impact == 72)
check("active ends on frame 78", m.ActiveEnd == 78)
check("done on frame 126", m.Done == 126)
check("impact at 1.2 s", near(Telegraph.seconds(m.Impact), 1.2))
local function at(frame: number)
	return Telegraph.sample(slam, frame / 60)
end
check("frame 0 is windup", at(0).Phase == "Windup")
check("frame 71 is windup", at(71).Phase == "Windup")
check("frame 72 is active", at(72).Phase == "Active")
check("frame 77 is active", at(77).Phase == "Active")
check("frame 78 is recovery", at(78).Phase == "Recovery")
check("frame 125 is recovery", at(125).Phase == "Recovery")
check("frame 126 is done", at(126).Phase == "Done")
local framesOk = true
for f = 0, 130 do
	if at(f).Frame ~= f then
		framesOk = false
	end
end
check("each sample reports its own frame, 0 to 130", framesOk)
check("fill starts empty", at(0).Fill == 0)
check("fill is half at frame 36", near(at(36).Fill, 0.5))
check("fill short of the ring on frame 71", at(71).Fill < 1)
check("fill meets the ring on the impact frame", at(72).Fill == 1)
check("edge invisible at frame 0", at(0).Edge == 0)
check("edge full by frame 6", near(at(6).Edge, 1))
check("edge full on the impact frame", near(at(72).Edge, 1))
check("edge gone when done", at(126).Edge == 0)
check("commit at rest before its ramp", at(51).Commit == 0)
check("commit rising inside its ramp", at(60).Commit > 0 and at(60).Commit < 1)
check("commit complete on the impact frame", near(at(72).Commit, 1))
check("commit ramp lasts at least EffectsPreference.MinRamp (0.35 s)", Telegraph.seconds(Telegraph.CommitFrames) >= 0.35 - 1e-9)
local steepest = 0
for f = Telegraph.OnsetFrames + 1, m.Done do
	local a, b = at(f - 1), at(f)
	steepest = math.max(steepest, math.abs(b.Edge - a.Edge), math.abs(b.Commit - a.Commit))
end
check("after the onset no frame steps Edge or Commit by more than 1.5/21 (no flash)", steepest <= 1.5 / Telegraph.CommitFrames + 1e-9)
check("wave waits for the impact", at(71).Wave == 0)
check("wave complete 18 frames after impact", near(at(90).Wave, 1))
check("fade complete when done", near(at(126).Fade, 1))
check("before its start nothing shows", Telegraph.sample(slam, -0.5).Edge == 0 and Telegraph.sample(slam, -0.5).Fill == 0)
local fullAt30: number? = nil
for step = 0, 40 do
	if Telegraph.sample(slam, step / 30).Fill == 1 then
		fullAt30 = step
		break
	end
end
check("at 30 fps the fill completes on the impact time (step 36)", fullAt30 == 36)

local function spec(w: number, a: number, r: number, radius: number)
	return { WindupFrames = w, ActiveFrames = a, RecoveryFrames = r, Radius = radius }
end
check("windup of 39 frames allowed", (Telegraph.validate(spec(39, 1, 0, 10))))
check("windup of 38 frames refused (below MinimumWarning)", not Telegraph.validate(spec(38, 6, 48, 18)))
check("fractional frames refused", not Telegraph.validate(spec(72.5, 6, 48, 18)))
check("zero active frames refused", not Telegraph.validate(spec(72, 0, 48, 18)))
check("NaN radius refused", not Telegraph.validate(spec(72, 6, 48, 0 / 0)))
check("zero radius refused", not Telegraph.validate(spec(72, 6, 48, 0)))
check("radius above 120 refused", not Telegraph.validate(spec(72, 6, 48, 121)))
check("infinite windup refused", not Telegraph.validate(spec(math.huge, 6, 48, 18)))
check("non-table spec refused", not Telegraph.validate("slam"))

local mid = at(30)
local c1, gone1 = Telegraph.cancelled(mid, 4 / 60)
check("cancel fades the edge", c1.Edge < mid.Edge and c1.Edge > 0)
check("cancel still showing after 4 frames", not gone1)
local c2, gone2 = Telegraph.cancelled(mid, 9 / 60)
check("cancel gone after 9 frames", gone2 and c2.Edge == 0)

local cue = assert(Telegraph.readCue(Telegraph.cue(1, 10, 5, -4, 100, slam, nil, nil)))
check("standing at the centre struck", Telegraph.struck(cue, 10, 8, -4))
check("standing on the ring struck", Telegraph.struck(cue, 28, 8, -4))
check("standing within the grace struck", Telegraph.struck(cue, 29, 8, -4))
check("standing past the grace clear", not Telegraph.struck(cue, 29.01, 8, -4))
check("airborne above ClearHeight clear", not Telegraph.struck(cue, 10, 11.01, -4))
check("inside read uses the drawn radius only", Telegraph.within(cue, 28, -4, 0) and not Telegraph.within(cue, 28.5, -4, 0))
check("cue element defaults to Perilous", cue.Element == "Perilous")
check("cue spec is frozen", table.isfrozen(cue.Spec))
check("packet without Id refused", Telegraph.readCue({ X = 0, Y = 0, Z = 0, Start = 0, Windup = 72, Active = 6, Recovery = 48, Radius = 18 }) == nil)
check("packet with NaN X refused", Telegraph.readCue(Telegraph.cue(2, 0 / 0, 0, 0, 0, slam)) == nil)
check("packet with a long element refused", Telegraph.readCue(Telegraph.cue(3, 0, 0, 0, 0, slam, string.rep("x", 33))) == nil)
check("non-table packet refused", Telegraph.readCue(42) == nil)

-- Emit attributes, as STYL's VFX Creator writes them.
local e = EmitPlan.events({}, 20)
check("no EmitCount bursts Rate * 0.2", #e == 1 and e[1].Count == 4 and e[1].At == 0)
check("no EmitCount caps at 50", EmitPlan.events({}, 1000)[1].Count == 50)
check("no EmitCount floors at 1", EmitPlan.events({}, 0)[1].Count == 1)
local rep = EmitPlan.events({ EmitCount = 12, EmitDelay = 0.1, EmitRepeat = 2, EmitRepeatDelay = 0.05 })
check("EmitRepeat 2 makes three events", #rep == 3)
check("repeat times follow EmitDelay and EmitRepeatDelay", near(rep[1].At, 0.1) and near(rep[2].At, 0.15) and near(rep[3].At, 0.2))
check("density halves a burst", EmitPlan.events({ EmitCount = 12 }, nil, 0.5)[1].Count == 6)
check("density never removes a burst", EmitPlan.events({ EmitCount = 12 }, nil, 0)[1].Count == 1)
check("EmitCount 0 stays empty", EmitPlan.events({ EmitCount = 0 })[1].Count == 0)
check("EmitRepeat capped", #EmitPlan.events({ EmitRepeat = 1000 }) == EmitPlan.MaxRepeat + 1)
check("EmitCount capped", EmitPlan.events({ EmitCount = 1e6 })[1].Count == EmitPlan.MaxCount)
check("NaN EmitDelay ignored", EmitPlan.events({ EmitDelay = 0 / 0 })[1].At == 0)
check("negative EmitDelay clamped", EmitPlan.events({ EmitDelay = -1 })[1].At == 0)
local windowed = EmitPlan.events({ EmitCount = 5, EmitDuration = 0.4, EmitDelay = 0.2 })
check("length covers delay, window and lifetime", near(EmitPlan.length(windowed, 1.5), 2.1))
check("particles count the burst and the window", EmitPlan.particles(windowed, 30) == 5 + 12)

-- The client player, on fakes: a server clock stepped a frame at a time, a frame signal fired by the test, anchors
-- the client can lose, and a drawing that counts the instances it stands for.
local BASE = 1000
local tick = 0
local clock = BASE
local frameSlots: { [number]: () -> () } = {}
local frameKey = 0
local frameConnections = 0
local watchConnections = 0
local aliveVisuals = 0
local lastVisual: any = nil
local aliveInstances = 0
local INSTANCES_PER_VISUAL = 17
local position: { number }? = { 0, 3, 0 }
local emitted: { string } = {}
local failNextDraw = false
local failImpactRun = false

local function connection(onDisconnect: () -> ())
	local open = true
	return {
		Disconnect = function()
			if open then
				open = false
				onDisconnect()
			end
		end,
	}
end
local function newAnchor()
	return { present = true, watchers = {} :: { [number]: () -> () }, nextKey = 0 }
end
local function loseAnchor(anchor: any)
	anchor.present = false
	for _, gone in table.clone(anchor.watchers) do
		gone()
	end
end

local engine = {
	now = function()
		return clock
	end,
	connectFrame = function(step: () -> ())
		frameKey += 1
		local key = frameKey
		frameSlots[key] = step
		frameConnections += 1
		return connection(function()
			frameSlots[key] = nil
			frameConnections -= 1
		end)
	end,
	watchAnchor = function(anchor: any, gone: () -> ())
		anchor.nextKey += 1
		local key = anchor.nextKey
		anchor.watchers[key] = gone
		watchConnections += 1
		return connection(function()
			anchor.watchers[key] = nil
			watchConnections -= 1
		end)
	end,
	present = function(anchor: any)
		return anchor.present
	end,
	position = function()
		if position then
			return position[1], position[2], position[3]
		end
		return nil, nil, nil
	end,
	draw = function(drawCue: any)
		if failNextDraw then
			failNextDraw = false
			error("draw failed")
		end
		aliveVisuals += 1
		aliveInstances += INSTANCES_PER_VISUAL
		local visual: any = { Linger = 0.5, Applied = 0, LastInside = false, Destroyed = false }
		lastVisual = visual
		visual.Plan = {
			{ Phase = "Windup", At = 0.1, Run = function()
				table.insert(emitted, "windup" .. drawCue.Id)
			end },
			{ Phase = "Impact", At = 0, Run = function()
				if failImpactRun then
					error("emit failed")
				end
				table.insert(emitted, "impact" .. drawCue.Id)
			end },
			{ Phase = "Recovery", At = 0.2, Run = function()
				table.insert(emitted, "recovery" .. drawCue.Id)
			end },
		}
		function visual.apply(self: any, sample: any, inside: boolean)
			self.Applied += 1
			self.LastInside = inside
			self.LastSample = sample
		end
		function visual.destroy(self: any)
			if not self.Destroyed then
				self.Destroyed = true
				aliveVisuals -= 1
				aliveInstances -= INSTANCES_PER_VISUAL
			end
		end
		return visual
	end,
	maxDistance = 600,
}

local function frame()
	tick += 1
	clock = BASE + tick / 60
	for _, step in table.clone(frameSlots) do
		step()
	end
end
local function frames(n: number)
	for _ = 1, n do
		frame()
	end
end
local function emittedCount(name: string): number
	local n = 0
	for _, entry in emitted do
		if entry == name then
			n += 1
		end
	end
	return n
end

local player = TelegraphPlayer.new(engine :: any, Telegraph)
local anchor = newAnchor()
check("a cue plays", (player:play(Telegraph.cue(1, 0, 0, 0, clock, slam, nil, anchor))))
check("one frame connection while live", frameConnections == 1)
check("one anchor watch while live", watchConnections == 1)
frames(155)
check("still live one frame before done plus linger", player:stats().Live == 1)
frame()
check("ends on done plus linger (frame 156)", player:stats().Live == 0)
check("frame connection released", frameConnections == 0 and player:stats().Frame == 0)
check("anchor watch released", watchConnections == 0)
check("visual destroyed", aliveVisuals == 0 and aliveInstances == 0)
local record = player:records()[1]
check("impact drawn exactly at the planned impact", record ~= nil and near(record.ImpactDrawn, record.Impact, 1e-9))
check("record reason is Finished", record ~= nil and record.Reason == "Finished")
check("standing at the centre reads as inside at impact", record ~= nil and record.InsideAtImpact == true)
check("authored emits fire once each, in phase order", #emitted == 3 and emitted[1] == "windup1" and emitted[2] == "impact1" and emitted[3] == "recovery1")

check("a repeated cue is dropped", not player:play(Telegraph.cue(1, 0, 0, 0, clock, slam, nil, nil)))

-- Repeated encounters: 1, 10 and 50 slams, one every 3 frames, each run to its end.
local function heapKb(): number
	collectgarbage("collect")
	return gcinfo()
end
local nextId = 100
local peak = 0
local heaps: { [number]: number } = {}
for _, n in { 1, 10, 50 } do
	for i = 1, n do
		nextId += 1
		player:play(Telegraph.cue(nextId, (i % 7) * 4, 0, (i % 5) * 4, clock, slam, "Perilous", newAnchor()))
		peak = math.max(peak, player:stats().Live)
		frames(3)
	end
	frames(200)
	local s = player:stats()
	heaps[n] = heapKb()
	check(n .. " triggers: no live telegraphs", s.Live == 0)
	check(n .. " triggers: frame connection released", s.Frame == 0 and frameConnections == 0)
	check(n .. " triggers: anchor watches released", s.Watches == 0 and watchConnections == 0)
	check(n .. " triggers: every visual destroyed", aliveVisuals == 0 and aliveInstances == 0)
	check(n .. " triggers: records bounded at 64", s.Records <= 64)
	print(string.format("accumulation after %d triggers: live %d, frame %d, watches %d, visuals %d, instances %d, records %d, seen %d, heap %d KB",
		n, s.Live, s.Frame, s.Watches, aliveVisuals, aliveInstances, s.Records, s.Seen, heaps[n]))
end
check("the 50-slam barrage overlapped (peak above 40 live)", peak > 40)
check("heap after 50 within 64 KB of after 1", heaps[50] - heaps[1] < 64)
check("seen ids bounded at 256", player:stats().Seen <= 256)

-- A cue that arrives 30 frames late still lands its fill on the impact time; its windup emit is stale and dropped.
local staleBefore = player.Counts.Stale
check("a late cue plays", (player:play(Telegraph.cue(500, 0, 0, 0, clock - 0.5, slam, nil, nil))))
frames(200)
local late = player:records()[#player:records()]
check("late cue still draws its impact on time", late.Id == 500 and near(late.ImpactDrawn, late.Impact, 1e-9))
check("late cue's windup emit dropped as stale", player.Counts.Stale == staleBefore + 1 and emittedCount("windup500") == 0)
check("late cue's impact emit fired", emittedCount("impact500") == 1)

local visualsBefore = aliveVisuals
check("an expired cue is refused", not player:play(Telegraph.cue(501, 0, 0, 0, clock - 3, slam, nil, nil)))
check("an expired cue draws nothing", aliveVisuals == visualsBefore and frameConnections == 0)

-- Server cancel mid-windup: a 9-frame fade, then gone; no impact or recovery emits.
player:play(Telegraph.cue(600, 0, 0, 0, clock, slam, nil, nil))
frames(20)
check("cancel accepted mid-windup", player:cancel(600))
check("second cancel ignored", not player:cancel(600))
frames(8)
check("cancelled telegraph still fading after 8 frames", player:stats().Live == 1)
frame()
check("cancelled telegraph gone after 9 frames", player:stats().Live == 0 and aliveVisuals == 0)
check("cancelled telegraph never emitted its impact", emittedCount("impact600") == 0 and emittedCount("recovery600") == 0)
-- A cancel just before impact holds the cancel moment while it fades, so a wave's front never appears.
player:play(Telegraph.cue(602, 0, 0, 0, clock, slam, nil, nil))
local held = lastVisual
frames(slam.WindupFrames - 3)
check("cancel just before impact accepted", player:cancel(602))
local heldFrame = held.LastSample.Frame
local stayedWindup = true
for _ = 1, 8 do
	frame()
	stayedWindup = stayedWindup and held.LastSample.Phase == "Windup" and held.LastSample.Frame == heldFrame
end
check("a cancel holds the cancel moment through its fade (no impact, no front)", stayedWindup)
frame()
check("the held cancel is gone after 9 frames", player:stats().Live == 0)
check("cancel for an unseen id refused", not player:cancel(601))
check("a cue arriving after its cancel is dropped", not player:play(Telegraph.cue(601, 0, 0, 0, clock, slam, nil, nil)))

-- The anchor streams out (or is destroyed) mid-windup. Out of the hit's reach the telegraph ends at once and releases
-- its watch; within reach it keeps drawing unanchored, because the server still resolves the hit.
check("an anchored cue says so; an unanchored one does not", Telegraph.cue(1, 0, 0, 0, 0, slam, nil, newAnchor()).Anchored == true and Telegraph.cue(1, 0, 0, 0, 0, slam).Anchored == nil)
position = { 200, 3, 0 }
local streamed = newAnchor()
check("a cue 200 studs away plays", (player:play(Telegraph.cue(700, 0, 0, 0, clock, slam, nil, streamed))))
frames(10)
loseAnchor(streamed)
local lost = player:records()[#player:records()]
check("lost anchor out of reach ends the telegraph at once", player:stats().Live == 0 and lost.Id == 700 and lost.Reason == "AnchorGone")
check("lost anchor releases its watch and frame connection", watchConnections == 0 and frameConnections == 0 and aliveVisuals == 0)
local absent = newAnchor()
absent.present = false
check("out of reach, a cue whose anchor is already gone is refused", not player:play(Telegraph.cue(701, 0, 0, 0, clock, slam, nil, absent)))
-- A streamed-out Instance argument reaches the client as nil; the packet's Anchored flag still says one was sent.
local arrivedNil = Telegraph.cue(702, 0, 0, 0, clock, slam, nil, newAnchor())
arrivedNil.Anchor = nil
check("out of reach, an anchored cue whose anchor arrived as nil is refused", not player:play(arrivedNil))
check("no visual left by the refusals", aliveVisuals == 0 and frameConnections == 0)

position = { 0, 3, 0 }
local keptBefore = player.Counts.AnchorKept
local held = newAnchor()
player:play(Telegraph.cue(703, 0, 0, 0, clock, slam, nil, held))
frames(10)
loseAnchor(held)
check("lost anchor within reach keeps the warning", player:stats().Live == 1 and player.Counts.AnchorKept == keptBefore + 1)
check("the kept warning drops its watch, keeps its frame", watchConnections == 0 and frameConnections == 1)
frames(200)
local keptRecord = player:records()[#player:records()]
check("the kept warning runs to its end and reads inside at impact", keptRecord.Id == 703 and keptRecord.Reason == "Finished" and keptRecord.InsideAtImpact == true)
local nilWithin = Telegraph.cue(704, 0, 0, 0, clock, slam, nil, newAnchor())
nilWithin.Anchor = nil
check("within reach, an anchored cue whose anchor arrived as nil plays", (player:play(nilWithin)) and watchConnections == 0 and player.Counts.AnchorKept == keptBefore + 2)
frames(200)

-- The reach boundary: the drawn radius plus AnchorReach.
position = { slam.Radius + Telegraph.AnchorReach + 1, 3, 0 }
local justOut = newAnchor()
player:play(Telegraph.cue(705, 0, 0, 0, clock, slam, nil, justOut))
frames(2)
loseAnchor(justOut)
check("one stud beyond the reach: ended", player:stats().Live == 0)
position = { slam.Radius + Telegraph.AnchorReach - 1, 3, 0 }
local justIn = newAnchor()
player:play(Telegraph.cue(706, 0, 0, 0, clock, slam, nil, justIn))
frames(2)
loseAnchor(justIn)
check("one stud inside the reach: kept", player:stats().Live == 1)
position = nil
local deadAnchor = newAnchor()
player:play(Telegraph.cue(707, 0, 0, 0, clock, slam, nil, deadAnchor))
frames(2)
loseAnchor(deadAnchor)
check("with no character (dead), a lost anchor ends that telegraph", player:records()[#player:records()].Id == 707 and player:records()[#player:records()].Reason == "AnchorGone")
position = { 0, 3, 0 }
frames(200)
check("boundary cases leave nothing behind", player:stats().Live == 0 and frameConnections == 0 and watchConnections == 0 and aliveVisuals == 0)

-- Respawn: the root goes away and comes back elsewhere; the player holds no character connection, so nothing grows.
local errorsBefore = player.Counts.Errors
player:play(Telegraph.cue(800, 0, 0, 0, clock, slam, nil, nil))
frames(5)
local visual800: any = nil
for _, entry in (player :: any)._live do
	visual800 = entry.Visual
end
check("inside while standing in the ring", visual800 and visual800.LastInside == true)
position = nil
frames(5)
check("dead (no root): drawn as outside, no error", visual800.LastInside == false and player.Counts.Errors == errorsBefore)
position = { 40, 3, 0 }
frames(5)
check("respawned outside reads outside", visual800.LastInside == false)
position = { 5, 3, 5 }
frames(5)
check("walked back in reads inside", visual800.LastInside == true)
check("respawn added no connections", frameConnections == 1 and watchConnections == 0)
frames(200)
position = { 0, 3, 0 }

check("a cue beyond maxDistance is culled", not player:play(Telegraph.cue(900, 1000, 0, 0, clock, slam, nil, nil)))
failNextDraw = true
check("a failed draw is refused", not player:play(Telegraph.cue(901, 0, 0, 0, clock, slam, nil, nil)))
check("a failed draw leaves nothing live", player:stats().Live == 0 and frameConnections == 0)

failImpactRun = true
local errorsBeforeRun = player.Counts.Errors
player:play(Telegraph.cue(902, 0, 0, 0, clock, slam, nil, nil))
frames(200)
failImpactRun = false
check("a failing emit is counted and the telegraph still ends", player.Counts.Errors == errorsBeforeRun + 1 and player:stats().Live == 0 and aliveVisuals == 0)

for id = 903, 905 do
	player:play(Telegraph.cue(id, 0, 0, 0, clock, slam, nil, newAnchor()))
end
frames(3)
player:clear()
check("clear ends every telegraph and releases everything", player:stats().Live == 0 and frameConnections == 0 and watchConnections == 0 and aliveVisuals == 0)

player:play(Telegraph.cue(906, 0, 0, 0, clock, slam, nil, nil))
player:pin(0.6)
frames(300)
check("a pinned telegraph holds", player:stats().Live == 1)
player:pin(nil)
frame()
check("released from the pin it ends", player:stats().Live == 0)
player:destroy()
check("destroy leaves no connections", frameConnections == 0 and watchConnections == 0)

-- The server director, on a fake clock and scheduler.
local dclock = 500
local sent: { any } = {}
local cancels: { number } = {}
local struck: { string } = {}
local scheduled: { any } = {}
local standing = {
	{ Who = "centre", X = 0, Y = 3, Z = 0 },
	{ Who = "edge", X = 18.9, Y = 3, Z = 0 },
	{ Who = "outside", X = 19.5, Y = 3, Z = 0 },
	{ Who = "airborne", X = 0, Y = 7, Z = 0 },
}
local director = Director.new({
	Telegraph = Telegraph,
	now = function()
		return dclock
	end,
	send = function(packet: any)
		table.insert(sent, packet)
	end,
	sendCancel = function(id: number)
		table.insert(cancels, id)
	end,
	after = function(seconds: number, run: () -> ())
		local handle = { At = dclock + seconds, Run = run, Cancelled = false, Done = false }
		table.insert(scheduled, handle)
		return handle
	end,
	cancelAfter = function(handle: any)
		handle.Cancelled = true
	end,
	targets = function()
		return standing
	end,
	onHit = function(who: any)
		table.insert(struck, who)
	end,
})
local function runDue()
	for _, handle in scheduled do
		if not handle.Cancelled and not handle.Done and handle.At <= dclock + 1e-9 then
			handle.Done = true
			handle.Run()
		end
	end
end
local first = director:slam(0, 0, 0)
check("a slam sends one packet", first ~= nil and #sent == 1)
check("the hit is scheduled on the impact frame", near(scheduled[1].At - 500, 1.2))
dclock = 501.2
runDue()
check("centre and edge struck; outside and airborne clear", #struck == 2 and struck[1] == "centre" and struck[2] == "edge")
check("resolved with no lateness on the fake clock", near(director:records()[1].LateFrames, 0, 1e-6))
check("nothing pending after the impact", director:pending() == 0)
local second = director:slam(0, 0, 0)
check("a pending slam cancels", second ~= nil and director:cancel(second.Id) and #cancels == 1)
dclock += 2
runDue()
check("a cancelled slam strikes nobody", #struck == 2)
check("a second cancel is refused", second ~= nil and not director:cancel(second.Id))
check("a windup under 39 frames is refused and not sent", director:slam(0, 0, 0, spec(30, 6, 48, 18)) == nil and #sent == 2)
check("a NaN position is refused", director:slam(0 / 0, 0, 0) == nil)
for i = 1, 50 do
	director:slam(i, 0, 0)
end
dclock += 2
runDue()
check("50 slams leave nothing pending", director:pending() == 0)
check("director records bounded at 64", #director:records() <= 64)

-- Ground tone: the fill for the ground under the slam. Base colours are sandbox.project.json's grounds, 0-255.
local GROUNDS = {
	grass = { 0.3 * 255, 0.4 * 255, 0.2 * 255 },
	snow = { 0.93 * 255, 0.95 * 255, 0.98 * 255 },
	sand = { 0.8 * 255, 0.68 * 255, 0.48 * 255 },
	basalt = { 0.16 * 255, 0.15 * 255, 0.15 * 255 },
	clay = { 0.55 * 255, 0.24 * 255, 0.18 * 255 },
}
local function toneOf(name: string)
	local c = GROUNDS[name]
	return GroundTone.fill(c[1], c[2], c[3])
end
local function predicted(fill: any, name: string): number
	local c = GROUNDS[name]
	return GroundTone.predicted(fill, c[1], c[2], c[3])
end
check("white has luminance 1", near(GroundTone.luminance(255, 255, 255), 1, 1e-9))
check("black has luminance 0", GroundTone.luminance(0, 0, 0) == 0)
check("white on black is 21:1", near(GroundTone.contrast(1, 0), 21, 1e-9))
check("no ground keeps the bright fill", GroundTone.fill(nil, nil, nil).Style == "Bright")
for _, name in { "grass", "basalt", "clay" } do
	check(name .. " keeps the bright fill", toneOf(name).Style == "Bright")
end
for _, name in { "sand", "snow" } do
	check(name .. " gets the dark fill", toneOf(name).Style == "Dark")
end
check("grey just above LightGround gets the dark fill", GroundTone.fill(126, 126, 126).Style == "Dark")
check("grey just below LightGround keeps the bright fill", GroundTone.fill(120, 120, 120).Style == "Bright")
-- The model reproduces the phone captures' light-ground contrast for the old fill (sand 1.32, snow 1.62 measured).
-- The fill the phone captures of 8 Dec 00:26 measured, before the dark fill and before the bright fill was lightened.
local OLD_BRIGHT = { Style = "Bright", R = 220, G = 35, B = 52, Material = "Neon", Base = 0.22, Gain = 0.25 }
check("model matches measured sand contrast within 0.1", math.abs(predicted(OLD_BRIGHT, "sand") - 1.32) <= 0.1)
check("model matches measured snow contrast within 0.1", math.abs(predicted(OLD_BRIGHT, "snow") - 1.62) <= 0.1)
check("dark fill reaches 3:1 on sand", predicted(GroundTone.Dark, "sand") >= 3)
check("dark fill reaches 3:1 on snow", predicted(GroundTone.Dark, "snow") >= 3)
check("fills stay below full opacity", GroundTone.Dark.Base + GroundTone.Dark.Gain < 1 and GroundTone.Bright.Base + GroundTone.Bright.Gain < 1)
print(string.format("ground tone: sand %.2f -> %.2f, snow %.2f -> %.2f (predicted full-fill contrast, bright -> dark)",
	predicted(OLD_BRIGHT, "sand"), predicted(GroundTone.Dark, "sand"), predicted(OLD_BRIGHT, "snow"), predicted(GroundTone.Dark, "snow")))

-- Dark ground. Over it the Neon fill renders as roughly its own colour, so the ratio is the fill's luminance against
-- the ground's rendered luminance (median of the masked pixels in the 8 Dec 08:26 captures, Galaxy A06, quality 1).
local RENDERED = { grass = 0.0279, basalt = 0.0137, clay = 0.0161 }
local MEASURED_OLD = { grass = 2.83, basalt = 3.42, clay = 3.35 }
for name, ground in RENDERED do
	check("neon model matches the old fill's measured contrast on " .. name .. " within 0.1",
		math.abs(GroundTone.predictedNeon(OLD_BRIGHT :: any, ground) - MEASURED_OLD[name]) <= 0.1)
	check("the lightened bright fill reaches 3.5:1 on " .. name, GroundTone.predictedNeon(GroundTone.Bright, ground) >= 3.5)
	check("the lightened bright fill is no worse than the old on " .. name,
		GroundTone.predictedNeon(GroundTone.Bright, ground) >= GroundTone.predictedNeon(OLD_BRIGHT :: any, ground))
end
check("sand and snow still get the dark fill, unchanged", toneOf("sand") == GroundTone.Dark and toneOf("snow") == GroundTone.Dark
	and GroundTone.Dark.R == 122 and GroundTone.Dark.G == 14 and GroundTone.Dark.B == 26)
check("the bright fill is still red: red dominates and green stays under a third of it",
	GroundTone.Bright.R == 255 and GroundTone.Bright.G < GroundTone.Bright.R / 3 and GroundTone.Bright.B < GroundTone.Bright.R / 3)
print(string.format("dark ground (neon model): grass %.2f -> %.2f, basalt %.2f -> %.2f, clay %.2f -> %.2f (old -> lightened bright fill)",
	GroundTone.predictedNeon(OLD_BRIGHT :: any, RENDERED.grass), GroundTone.predictedNeon(GroundTone.Bright, RENDERED.grass),
	GroundTone.predictedNeon(OLD_BRIGHT :: any, RENDERED.basalt), GroundTone.predictedNeon(GroundTone.Bright, RENDERED.basalt),
	GroundTone.predictedNeon(OLD_BRIGHT :: any, RENDERED.clay), GroundTone.predictedNeon(GroundTone.Bright, RENDERED.clay)))

-- The reference shockwave (ColossalHammer, timings from Combat Systems): a front that runs out from the boss.
local hammer = Telegraph.ColossalHammer
check("hammer is valid", (Telegraph.validate(hammer)))
local hm = Telegraph.marks(hammer)
check("hammer impact on frame 108 (1.8 s)", hm.Impact == 108 and near(Telegraph.seconds(hm.Impact), 1.8))
check("hammer active for 150 frames (65 / 26 = 2.5 s)", hm.ActiveEnd - hm.Impact == 150)
check("hammer has no recovery phase", hm.Done == hm.ActiveEnd)
local function hat(frame: number)
	return Telegraph.sample(hammer, frame / 60)
end
check("no front before impact", hat(107).Front == 0 and hat(107).Phase == "Windup")
check("front at the centre on the impact frame", hat(108).Front == 0 and hat(108).Phase == "Active")
check("front at 26 studs one second after impact", near(hat(168).Front, 26, 1e-9))
check("front stops at the radius", near(hat(258).Front, 65, 1e-9) and hat(258).Phase == "Done")
check("a slam has no front", at(80).Front == 0)
check("a wave too short to reach its radius is refused", not Telegraph.validate({ WindupFrames = 108, ActiveFrames = 149, RecoveryFrames = 0, Radius = 65, Speed = 26 }))
check("a zero speed is refused", not Telegraph.validate({ WindupFrames = 108, ActiveFrames = 150, RecoveryFrames = 0, Radius = 65, Speed = 0 }))
check("a NaN speed is refused", not Telegraph.validate({ WindupFrames = 108, ActiveFrames = 150, RecoveryFrames = 0, Radius = 65, Speed = 0 / 0 }))
local hcue = Telegraph.readCue(Telegraph.cue(7, 0, 0, 0, 100, hammer))
check("the cue carries speed and height", hcue ~= nil and hcue.Spec.Speed == 26 and hcue.Spec.Height == 7)

-- Parity with the live rule: Telegraph.waveStruck must agree with BossEncounterRules.waveHit everywhere.
local Encounter = require("../../../../src/shared/BossEncounterRules")
local disagreements = 0
if hcue then
	for step = 0, 160, 4 do
		local previous, elapsed = step / 60, (step + 4) / 60
		for distance = 0, 70, 0.5 do
			for _, height in { 0, 7, 7.5 } do
				local ours = Telegraph.waveStruck(hcue, distance, height, 0, elapsed, previous)
				local live = Encounter.waveHit(distance, height, elapsed, previous, 26, 65, 7)
				if ours ~= live then
					disagreements += 1
				end
			end
		end
	end
end
check("waveStruck matches BossEncounterRules.waveHit", hcue ~= nil and disagreements == 0)

-- The director sweeps a wave every frame and strikes each target once, as the front passes it.
local wclock = 900
local wqueue: { any } = {}
local wstruck: { any } = {}
local wtargets = {
	{ Who = "centre", X = 0, Y = 3, Z = 0 },
	{ Who = "mid", X = 26, Y = 3, Z = 0 },
	{ Who = "rim", X = 0, Y = 3, Z = 64.9 },
	{ Who = "beyond", X = 66, Y = 3, Z = 0 },
	{ Who = "high", X = -26, Y = 8, Z = 0 },
}
local waves = Director.new({
	Telegraph = Telegraph,
	now = function()
		return wclock
	end,
	send = function() end,
	sendCancel = function() end,
	after = function(seconds: number, run: () -> ())
		local handle = { At = wclock + seconds, Run = run, Cancelled = false, Done = false }
		table.insert(wqueue, handle)
		return handle
	end,
	cancelAfter = function(handle: any)
		handle.Cancelled = true
	end,
	targets = function()
		return wtargets
	end,
	onHit = function(who: any)
		table.insert(wstruck, who)
	end,
})
local function wrun(untilTime: number, stepSeconds: number)
	while wclock < untilTime - 1e-9 do
		wclock = math.min(untilTime, wclock + stepSeconds)
		local i = 1
		while i <= #wqueue do
			local handle = wqueue[i]
			if not handle.Cancelled and not handle.Done and handle.At <= wclock + 1e-9 then
				handle.Done = true
				handle.Run()
			end
			i += 1
		end
	end
end
local function hitNames(): string
	local names = table.clone(wstruck)
	table.sort(names)
	return table.concat(names, ",")
end
check("a hammer is sent", waves:slam(0, 0, 0, hammer) ~= nil)
wrun(900 + 1.8 + 0.5, 1 / 60)
check("half a second after impact only the centre is struck", hitNames() == "centre")
wrun(900 + 1.8 + 3, 1 / 60)
check("the front strikes centre, mid and rim, not beyond or high", hitNames() == "centre,mid,rim")
local wrecord = waves:records()[1]
check("the wave is recorded with three hits", wrecord ~= nil and wrecord.Wave == true and wrecord.Hits == 3)
check("no hit lands more than the band (6.9 frames) before the front", wrecord ~= nil and wrecord.FrontEarlyFrames >= -(3 / 26) * 60 - 1e-6)
check("no hit lands more than one frame after the front", wrecord ~= nil and wrecord.FrontLateFrames <= 1 + 1e-6)
check("nothing pending once the front has run out", waves:pending() == 0)
table.clear(wstruck)
local cancelled = waves:slam(0, 0, 0, hammer)
wrun(wclock + 1.8 + 0.5, 1 / 60)
check("a wave cancels after its impact", cancelled ~= nil and waves:cancel(cancelled.Id))
wrun(wclock + 3, 1 / 60)
check("a cancelled wave strikes nobody further out", hitNames() == "centre" and waves:pending() == 0)
table.clear(wstruck)
waves:slam(0, 0, 0, hammer)
wrun(wclock + 1.8, 1.8)
wrun(wclock + 2, 2)
check("one long server step still strikes everyone the front crossed", hitNames() == "centre,mid")

-- The wave's look (WaveLook), after the agy review of 8 Dec: only ground that can still be struck is drawn, the front
-- is the struck band in a colour the ground does not have, and the origin fills to its ring on the impact frame.
-- Look changes only: the hammer's frames and hit rule are checked unchanged above.
local WaveLook = require("./shared/WaveLook")
check("WaveLook's band is the hit rule's band", WaveLook.Band == Telegraph.WaveBand)
check("a slam has no wave look, so it keeps its full fill", WaveLook.frame(slam, at(40), GroundTone.Bright) == nil)
local hcentre = Telegraph.readCue(Telegraph.cue(8, 0, 0, 0, 0, hammer)) :: any
local OLD_FULL = { Bright = GroundTone.Bright.Base + GroundTone.Bright.Gain, Dark = GroundTone.Dark.Base + GroundTone.Dark.Gain }
for _, fill in { GroundTone.Bright, GroundTone.Dark } do
	local label = "wave look (" .. fill.Style .. "): "
	local function look(frame: number): any
		return WaveLook.frame(hammer, hat(frame), fill)
	end
	check(label .. "the origin is short of its ring before impact", look(107).Origin.Radius < WaveLook.OriginRadius)
	check(label .. "the origin reaches its ring on the impact frame", near(look(108).Origin.Radius, WaveLook.OriginRadius))
	check(label .. "the origin is at full fill on the impact frame", near(look(108).Origin.Opacity, fill.Base + fill.Gain))
	check(label .. "the hit starts at the origin on the impact frame", Telegraph.waveStruck(hcentre, 0, 0, 0, 0, 0))
	check(label .. "the origin clears once the front has left it", look(108 + Telegraph.WaveFrames).Origin.Opacity == 0)
	check(label .. "the ahead band covers the swept area during the windup", look(60).Ahead.Inner == WaveLook.OriginRadius
		and look(60).Ahead.Outer == hammer.Radius and near(look(60).Ahead.Opacity, fill.Base * WaveLook.AheadShare))
	check(label .. "the ahead band is under half the old full fill's opacity", fill.Base * WaveLook.AheadShare < OLD_FULL[fill.Style] / 2)
	check(label .. "no front before impact", look(107).Front.Opacity == 0)
	local clearBehind, drawnIsStruck, frontShown, strongShare = true, true, true, 0
	local drawnChecked = 0
	for f = 108, 257 do
		local s = hat(f)
		local l = look(f)
		if l.Ahead.Opacity > 0 and l.Ahead.Inner < s.Front + Telegraph.WaveBand - 1e-9 then
			clearBehind = false
		end
		-- The origin disc may show only while no ground behind the front exists (Front <= Band).
		if s.Front > Telegraph.WaveBand + 1e-9 and l.Origin.Opacity > 0 then
			clearBehind = false
		end
		if l.Front.Opacity < 0.5 then
			frontShown = false
		end
		local e = (f - 108) / 60
		-- Every active frame, the clamped ends included (agy 14:30: the first look drew past both clamps).
		if s.Front < hammer.Radius then
			local half = l.Front.Width / 2
			local lo, hi = l.Front.Radius - half, l.Front.Radius + half
			drawnIsStruck = drawnIsStruck and lo >= -1e-9 and hi <= hammer.Radius + 1e-9
				and near(lo, math.max(0, s.Front - Telegraph.WaveBand))
				and near(hi, math.min(hammer.Radius, s.Front + Telegraph.WaveBand))
				and Telegraph.waveStruck(hcentre, lo + 0.01, 0, 0, e, e)
				and Telegraph.waveStruck(hcentre, hi - 0.01, 0, 0, e, e)
				and (lo < 0.01 or not Telegraph.waveStruck(hcentre, lo - 0.01, 0, 0, e, e))
				and not Telegraph.waveStruck(hcentre, hi + 0.01, 0, 0, e, e)
			drawnChecked += 1
		end
		if f >= 108 + Telegraph.WaveFrames then
			local outer = math.min(hammer.Radius, l.Front.Radius + l.Front.Width / 2)
			local inner = math.max(0, l.Front.Radius - l.Front.Width / 2)
			strongShare = math.max(strongShare, (outer * outer - inner * inner) / (hammer.Radius * hammer.Radius))
		end
	end
	check(label .. "nothing is drawn behind the front while it runs", clearBehind)
	check(label .. "the drawn front is exactly the struck band on every active frame", drawnIsStruck and drawnChecked >= 140)
	check(label .. "the front shows on every active frame", frontShown)
	check(label .. "at most a fifth of the disc is strongly marked while the front runs (was all of it)", strongShare <= 0.2)
	local done = look(258)
	check(label .. "nothing is drawn once done", done.Origin.Opacity == 0 and done.Ahead.Opacity == 0 and done.Front.Opacity == 0)
	local gone = WaveLook.frame(hammer, (Telegraph.cancelled(hat(150), 1)), fill) :: any
	check(label .. "a cancelled wave draws nothing", gone.Origin.Opacity == 0 and gone.Ahead.Opacity == 0 and gone.Front.Opacity == 0)
	local full = look(150)
	local half = WaveLook.frame(hammer, (Telegraph.cancelled(hat(150), Telegraph.CancelFrames / 2 / Telegraph.Fps)), fill) :: any
	check(label .. "a cancel half way fades the front and the ahead band without moving them", half.Front.Opacity > 0
		and half.Front.Opacity < full.Front.Opacity and half.Ahead.Opacity < full.Ahead.Opacity
		and half.Front.Radius == full.Front.Radius and half.Ahead.Inner == full.Ahead.Inner)
	print(string.format("%sstrongest share of the disc while running %.3f", label, strongShare))
end
-- A wave narrower than the origin disc (agy 14:30): everything stays inside its radius and nothing is NaN.
local narrow = table.clone(hammer) :: any
narrow.Radius = 4
local narrowOk = true
for f = 0, 300 do
	local l = WaveLook.frame(narrow, Telegraph.sample(narrow, f / Telegraph.Fps), GroundTone.Bright) :: any
	for _, v in { l.Origin.Radius, l.Origin.Opacity, l.Ahead.Inner, l.Ahead.Outer, l.Ahead.Opacity, l.Front.Radius, l.Front.Width, l.Front.Opacity } do
		if v ~= v then
			narrowOk = false
		end
	end
	narrowOk = narrowOk and l.Origin.Radius <= narrow.Radius and l.Ahead.Inner <= l.Ahead.Outer
		and (l.Front.Opacity == 0 or (l.Front.Radius - l.Front.Width / 2 >= -1e-9 and l.Front.Radius + l.Front.Width / 2 <= narrow.Radius + 1e-9))
end
check("a wave narrower than the origin disc stays inside its radius", narrowOk)
-- The front's colour against each ground. The front is a Beam with LightInfluence 0, so it renders as its own colour:
-- on dark ground its luminance is set against the rendered ground's, on light ground against the base colour's.
local OLD_FRONT = { 255, 196, 160 }
local function frontContrast(rgb: { number }, name: string): number
	local ground = RENDERED[name]
	if ground == nil then
		local c = GROUNDS[name]
		ground = GroundTone.luminance(c[1], c[2], c[3])
	end
	return GroundTone.contrast(GroundTone.luminance(rgb[1], rgb[2], rgb[3]), ground)
end
local frontLine = {}
for _, name in { "grass", "basalt", "clay", "sand", "snow" } do
	local tone = toneOf(name)
	local new = frontContrast({ tone.R, tone.G, tone.B }, name)
	check("the wave front reaches 3:1 on " .. name, new >= 3)
	table.insert(frontLine, string.format("%s %.2f -> %.2f", name, frontContrast(OLD_FRONT, name), new))
end
check("the old cream front was within 1.5:1 of sand, as agy saw", frontContrast(OLD_FRONT, "sand") < 1.5)
print("wave front contrast (old cream -> fill colour): " .. table.concat(frontLine, ", "))

print(string.format("test_slam_telegraph: %d passed, %d failed", passed, failed))
