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
		and look(60).Ahead.Outer == hammer.Radius and near(look(60).Ahead.Opacity, WaveLook.AheadOpacity[fill.Style]))
	-- 20b (8 Dec 15:28): 0.13 on grass read as olive-brown mud over half the view; agy asked for 0.10 and 0.18.
	check(label .. "the ahead band is at most a quarter of the old full fill's opacity", look(60).Ahead.Opacity <= OLD_FULL[fill.Style] / 4 + 1e-9)
	check(label .. "the origin ring marks the disc's target through the windup", near(look(1).OriginRing.Radius + look(1).OriginRing.Width / 2, WaveLook.OriginRadius)
		and near(look(1).OriginRing.Opacity, WaveLook.OriginRingOpacity, 0.02) and near(look(107).OriginRing.Opacity, WaveLook.OriginRingOpacity, 0.02))
	check(label .. "the origin ring sits on the disc's edge on the impact frame", near(look(108).OriginRing.Radius + look(108).OriginRing.Width / 2, look(108).Origin.Radius))
	check(label .. "no front before impact", look(107).Front.Opacity == 0)
	local clearBehind, drawnIsStruck, frontShown, strongShare = true, true, true, 0
	local drawnChecked = 0
	for f = 108, 257 do
		local s = hat(f)
		local l = look(f)
		if l.Ahead.Opacity > 0 and l.Ahead.Inner < s.Front + Telegraph.WaveBand - 1e-9 then
			clearBehind = false
		end
		-- The origin disc and its ring may show only while no ground behind the front exists (Front <= Band).
		if s.Front > Telegraph.WaveBand + 1e-9 and (l.Origin.Opacity > 0 or l.OriginRing.Opacity > 0) then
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
	check(label .. "nothing is drawn once done", done.Origin.Opacity == 0 and done.OriginRing.Opacity == 0 and done.Ahead.Opacity == 0 and done.Front.Opacity == 0)
	local gone = WaveLook.frame(hammer, (Telegraph.cancelled(hat(150), 1)), fill) :: any
	check(label .. "a cancelled wave draws nothing", gone.Origin.Opacity == 0 and gone.OriginRing.Opacity == 0 and gone.Ahead.Opacity == 0 and gone.Front.Opacity == 0)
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
	for _, v in { l.Origin.Radius, l.Origin.Opacity, l.OriginRing.Radius, l.OriginRing.Width, l.OriginRing.Opacity, l.Ahead.Inner, l.Ahead.Outer, l.Ahead.Opacity, l.Front.Radius, l.Front.Width, l.Front.Opacity } do
		if v ~= v then
			narrowOk = false
		end
	end
	narrowOk = narrowOk and l.Origin.Radius <= narrow.Radius and l.OriginRing.Radius + l.OriginRing.Width / 2 <= narrow.Radius + 1e-9 and l.Ahead.Inner <= l.Ahead.Outer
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

-- The ember-and-stone look (EmberLook, 8 Dec rework after the creator rejected the flat look). Look only: these check
-- that what it draws still matches the hit, opens on the impact frame, cancels and cleans up in order.
local Ember = require("./shared/EmberLook")
do
	local function hf(frame: number): any
		return Ember.frame(hammer, hat(frame))
	end
	check("ember: no front line before impact", hf(107).FrontRadius == nil)
	check("ember: the crack sigil reaches the origin exactly on impact", hf(107).Reach < 6 and near(hf(108).Reach, 6))
	check("ember: the flash peaks on the impact frame and is gone by 0.2 s", near(hf(108).Flash, 1) and hf(107).Flash == 0 and hf(120).Flash == 0)
	check("ember: qi gathers through the windup", hf(30).Gather < hf(90).Gather and hf(108).Gather == 0)
	local lineIsHit, shown = true, 0
	for f = 108, 257 do
		local s = hat(f)
		local l = Ember.frame(hammer, s)
		if s.Front < hammer.Radius then
			local e = (f - 108) / 60
			shown += if l.FrontRadius then 1 else 0
			lineIsHit = lineIsHit and l.FrontRadius ~= nil and math.abs(l.FrontRadius - math.max(0.5, s.Front)) < 1e-9
				and Telegraph.waveStruck(hcentre, l.FrontRadius, 0, 0, e, e)
		end
	end
	check("ember: the front line sits inside the struck band on every active frame", lineIsHit and shown >= 140)
	check("ember: no front line once the wave is done", hf(258).FrontRadius == nil and hf(300).FrontRadius == nil)
	check("ember: cracks are hot at impact and dark once cooled", hf(108).Heat == 1 and hf(108 + math.ceil((Ember.CoolDelay + Ember.CoolSeconds) * 60)).Heat == 0)
	local doneAt = (hammer.WindupFrames + hammer.ActiveFrames + hammer.RecoveryFrames) / 60
	local endFrame = math.floor((doneAt + Ember.linger(hammer)) * 60) - 3
	check("ember: everything has faded before cleanup", hf(endFrame).Settle == 0)
	local cancelled = Ember.frame(hammer, (Telegraph.cancelled(hat(90), 9 / 60)))
	check("ember: a cancel in the windup dims the qi, light and sigil to nothing", cancelled.Alive == 0 and cancelled.Gather == 0 and cancelled.Light == 0)
	local slamOn = Ember.frame(slam, at(72))
	check("ember: a slam's cracks reach its hit radius on impact", near(slamOn.Reach, slam.Radius) and Ember.frame(slam, at(71)).Reach < slam.Radius)
	check("ember: a slam has no wave front", slamOn.FrontRadius == nil)
	local a, b = Ember.cracks(123, 14), Ember.cracks(123, 14)
	local same, outward = #a == #b and #a > 20, true
	for i, seg in a do
		same = same and seg.X1 == b[i].X1 and seg.Z1 == b[i].Z1
		outward = outward and seg.From < 14 and seg.Length > 0
	end
	check("ember: the crack pattern is the same on every client", same and outward)
	local landedOk = true
	for _, c in Ember.chunks(7, 12) do
		local _, up, landed = Ember.chunkAt(c, 2)
		landedOk = landedOk and landed and up == 0
	end
	check("ember: every debris chunk has landed 2 s after impact", landedOk)
	check("ember: a pebble hops once and settles", Ember.hop(-0.1) == 0 and Ember.hop(0.17) > 1 and Ember.hop(0.5) == 0)
end

-- The reference-standard kit timings (KitTimeline, 8 Dec, after the creator's nine reference clips).
do
	local Kit = require("./shared/KitTimeline")
	check("kit: the impact frame is the full capped lift for two frames, then gone by 0.1 s",
		Kit.flash(0) == Kit.FlashLift and Kit.flash(1.5 / 60) == Kit.FlashLift and Kit.flash(0.1) == 0 and Kit.FlashLift <= 0.35)
	check("kit: the picture dips just before the hit and not earlier", Kit.flash(-0.05) < 0 and Kit.flash(-0.3) == 0)
	local big = Kit.flare(0.03)
	local later = Kit.flare(0.2)
	check("kit: the flare pops then collapses fast", big == 1 and later < 0.35 and select(2, Kit.flare(0.4)) == 0)
	local s0 = Kit.shard(0.03, 0)
	local s1, sink1 = Kit.shard(0.3, 0)
	local _, sink2, o2 = Kit.shard(1.25, 0)
	check("kit: a shard peaks on its first frame, holds, then shrinks and sinks", s0 > 1 and s1 >= 1 and sink1 == 0 and sink2 > 0.8 and o2 < 0.2)
	check("kit: the flare is full size on the first frame", (Kit.flare(0)) == 1)
	check("kit: the impact frame is one frame only", Kit.impactFrame(0) == 1 and Kit.impactFrame(1.5 / 60) == 0 and Kit.impactFrame(-0.01) == 0)
	check("kit: a shard waits for its delay", (Kit.shard(0.01, 0.03)) == 0)
	check("kit: the lead shock arc is the server front itself", Kit.arcRadius(1, 20, 26) == 20)
	check("kit: trailing arcs lag behind and are hidden near the centre",
		near(Kit.arcRadius(2, 20, 26), 20 - 0.08 * 26) and Kit.arcRadius(3, 2, 26) == nil and Kit.arcRadius(1, nil, 26) == nil)
	check("kit: arcs thin as they grow", Kit.arcWidth(1, 60, 65) < Kit.arcWidth(1, 5, 65))
	check("kit: the brush ring closes exactly at commit", Kit.brush(1) == 1 and Kit.brush(0.5) < 0.5 and Kit.brush(0) == 0)
	check("kit: shake is trauma squared and ends", Kit.trauma(0) == 1 and near(Kit.trauma(Kit.ShakeSeconds / 2), 0.25) and Kit.trauma(Kit.ShakeSeconds) == 0)
	check("kit: crawling arcs only in the last 0.6 s before the hit", Kit.crawl(-0.7) == 0 and Kit.crawl(-0.3) > 0 and Kit.crawl(0) == 0)
	local lowest, highest = 1, 0
	for i = 0, 100 do
		local h = Kit.ridge(i / 30, 0.3)
		lowest, highest = math.min(lowest, h), math.max(highest, h)
	end
	check("kit: the ridge spikes flicker between half and full height", lowest >= 0.55 and highest <= 1 and highest - lowest > 0.3)
end

-- The three hero recreations (HeroTimeline, 8 Dec): ink X hit, wind dash, crimson ultimate.
do
	local Hero = require("./shared/HeroTimeline")
	local X, D, U = Hero.X, Hero.Dash, Hero.Ult
	local f = 1 / 60
	local o0, w0 = Hero.slash(0)
	local o1, w1 = Hero.slash(X.SlashLife)
	check("hero X: the crescent starts opaque, wipes across and is gone at its life", o0 == 1 and w0 == 0 and o1 == 0 and w1 == 1)
	check("hero X: nothing of the X before it lands", Hero.cross(X.CrossAt - f) == 0 and Hero.crossGlow(X.CrossAt - f) == 0)
	local cw, cs = Hero.cross(X.CrossAt)
	check("hero X: the X is at full width with no slide on its first frame", cw == 1 and cs == 0)
	check("hero X: it holds two frames", Hero.cross(X.CrossAt + 1.5 * f) == 1)
	local lw, ls = Hero.cross(X.CrossAt + X.CrossLife * 0.6)
	check("hero X: then it thins and its halves slide apart", lw < 0.5 and lw > 0 and ls > 0 and ls < X.Slide)
	local gw, go = Hero.crossGlow(X.CrossAt + X.CrossLife + 0.02)
	check("hero X: the jade rim outlives the ink core", Hero.cross(X.CrossAt + X.CrossLife) == 0 and gw > 0 and go > 0)
	check("hero X: everything is over before the effect's duration", Hero.crossGlow(X.CrossAt + X.GlowLife) == 0 and X.CrossAt + X.GlowLife < X.Duration)

	check("hero dash: the body leaves at once and arrives at Travel", Hero.dashBody(0) == 0 and Hero.dashBody(D.Travel * 0.25) > 0.5 and Hero.dashBody(D.Travel) == 1)
	local roundTrip = true
	for i = 1, 9 do
		if not near(Hero.dashBody(Hero.dashPass(i / 10)), i / 10, 1e-6) then
			roundTrip = false
		end
	end
	check("hero dash: dashPass inverts dashBody", roundTrip)
	local early = true
	for i = 1, D.Rings do
		local born = Hero.dashPass(Hero.dashRingAt(i, D.Rings))
		local _, before = Hero.dashRing(i, D.Rings, born - 0.002)
		local scale, at = Hero.dashRing(i, D.Rings, born)
		if before ~= 0 or at ~= 1 or scale ~= 1 then
			early = false
		end
	end
	check("hero dash: each ring appears at full opacity the moment the body passes it", early)
	local s2, o2 = Hero.dashRing(1, D.Rings, Hero.dashPass(Hero.dashRingAt(1, D.Rings)) + D.RingLife * 0.5)
	check("hero dash: rings grow and fade", s2 > 1 and s2 < D.RingGrow and o2 > 0 and o2 < 1)
	local h1, t1, a1 = Hero.dashTrail(D.Travel)
	local h2, t2, a2 = Hero.dashTrail(D.Travel + D.TrailHold + D.TrailLife)
	check("hero dash: the trail is whole on arrival, then its tail catches the head", h1 == 1 and t1 == 0 and a1 == 1 and t2 == 1 and a2 == 0 and h2 == 1)
	check("hero dash: the bursts peak on their first frame", select(2, Hero.dashBurst(0)) == 1 and select(2, Hero.dashBurst(D.BurstLife)) == 0)

	check("hero ult: the dim builds through the charge, holds, and clears by the end",
		Hero.ultDim(0) == 0 and Hero.ultDim(U.Charge * 0.5) > 0.4 and Hero.ultDim(U.Charge) == 1 and Hero.ultDim(U.Collapse) == 1 and Hero.ultDim(U.Duration) == 0)
	local pw0 = Hero.pillar(U.Charge - f)
	local pw1, po1 = Hero.pillar(U.Charge)
	check("hero ult: the pillar erupts at full size (with overshoot) on the burst frame", pw0 == 0 and pw1 > 1 and po1 == 1)
	local pw2 = Hero.pillar(U.Charge + 0.5)
	local pw3, po3 = Hero.pillar(U.Collapse + U.CollapseLife * 0.5)
	check("hero ult: it roars steady, then thins and is gone after the collapse",
		pw2 == 1 and pw3 > 0 and pw3 < 0.5 and po3 < 1 and Hero.pillar(U.Collapse + U.CollapseLife) == 0)
	check("hero ult: the gathering ring closes in over the charge and is gone at the burst",
		Hero.ultRing(0) == U.RingFrom and (Hero.ultRing(U.Charge * 0.9) :: number) < U.RingFrom and Hero.ultRing(U.Charge) == nil)
	local r1, so1 = Hero.ultShock(U.Charge)
	local r2, so2 = Hero.ultShock(U.Charge + U.ShockLife * 0.5)
	check("hero ult: the shock ring leaves the base at once and fades as it grows", so1 == 1 and r1 == 4 and r2 > 15 and so2 < 1 and select(2, Hero.ultShock(U.Charge + U.ShockLife)) == 0)
	local lo, hi = 1, 0
	for i = 0, 120 do
		local v = Hero.strand(i / 60, 0.37)
		lo, hi = math.min(lo, v), math.max(hi, v)
	end
	check("hero ult: the strands churn between 0.4 and full", lo >= 0.4 and hi <= 1 and hi - lo > 0.4)

	-- Hero fixes, 9 Dec (orchestrator 00:33 and 00:44).
	local body = X.BodyHeight
	check("hero X: each stroke is about 2.5 body heights", X.Length >= 2.3 * body and X.Length <= 2.7 * body)
	check("hero X: the arms lean 45 to 55 degrees from vertical", X.Tilt >= math.rad(45) and X.Tilt <= math.rad(55))
	check("hero X: a thick ink core, at least half the rim's width", X.InkFrac >= 0.5 and X.InkFrac < 0.8)
	-- Crossing at the upper chest of a target standing on the ground (hit point 3 studs up), level and looking-down cameras.
	local clear = true
	for _, pitch in { 0, 15, 30, 45 } do
		local drop = math.cos(X.Tilt) * math.cos(math.rad(pitch))
		local height = 3 + X.Lift
		local up, low = Hero.xArms(height, drop)
		if height - low * drop < X.Clearance - 1e-6 or not near(up + low, X.Length, 1e-6) or low > up + 1e-6 then
			clear = false
		end
	end
	check("hero X: both lower arms clear the ground, the stroke keeps its length", clear)
	local upFlat, lowFlat = Hero.xArms(100, math.cos(X.Tilt))
	check("hero X: with room below, the X is symmetric", near(upFlat, X.Length / 2, 1e-6) and near(lowFlat, X.Length / 2, 1e-6))

	local wide = true
	for i = 1, 70 do
		local t = U.Charge * i / 100
		local r = Hero.ultRing(t) :: number
		local vr, vo = Hero.ultVortex(t)
		if t >= 0.25 and (2 * r < 15 or 2 * r > 20 or 2 * vr < 15 or 2 * vr > 20 or vo < 0.99) then
			wide = false
		end
	end
	check("hero ult: the charge vortex holds 15 to 20 studs across until it pulls in", wide)
	local vEnd = Hero.ultVortex(U.Charge - f)
	check("hero ult: the vortex folds into the core and is gone at the burst",
		vEnd < 0.3 * U.Vortex and select(2, Hero.ultVortex(U.Charge)) == 0 and (Hero.ultRing(U.Charge - f) :: number) < U.RingTo + 1)
	check("hero ult: the burst flash only cancels the dim, so the sky cannot white out",
		U.FlashLift <= U.Dim and U.FlashFrames <= 2 and Hero.ultFlash(U.Charge + U.FlashFrames * f) == 0 and U.Overshoot <= 1.15)

	local spreads, opens = true, true
	for i = 2, D.Rings do
		local gapHead = Hero.dashRingAt(i, D.Rings) - Hero.dashRingAt(i - 1, D.Rings)
		local gapTail = if i > 2 then Hero.dashRingAt(i - 1, D.Rings) - Hero.dashRingAt(i - 2, D.Rings) else math.huge
		if gapHead >= gapTail then
			spreads = false
		end
		if Hero.dashRingSize(i, D.Rings) >= Hero.dashRingSize(i - 1, D.Rings) then
			opens = false
		end
	end
	check("hero dash: rings pack tight at the head and spread toward the tail", spreads and Hero.dashRingAt(D.Rings, D.Rings) < 1)
	check("hero dash: rings are smallest at the head and open toward the tail", opens
		and near(Hero.dashRingSize(D.Rings, D.Rings), D.RingRadius, 0.05) and Hero.dashRingSize(1, D.Rings) > 1.4 * D.RingRadius)
	check("hero dash: the start burst is the bigger one", D.StartScale >= 1.5)
end

-- Sound cues (VFX rule 15, 8 Dec): every beat names a cue; the times match the timelines they sit on.
do
	local Cues = require("./shared/SoundCues")
	local Hero = require("./shared/HeroTimeline")
	local Kit = require("./shared/KitTimeline")
	local Ember = require("./shared/EmberLook")
	local slam = Cues.slam(Telegraph.ColossalHammer.WindupFrames / 60)
	local by = {}
	for _, cue in slam do
		by[cue.beat] = cue
	end
	check("cues: the slam names a sound on all six beats", #slam == 6 and by.Impact.sound == "Slam_Impact")
	check("cues: slam windup is the spec's first frame, commit and drop sit on the kit's numbers",
		near(by.Windup.at, -1.8, 1e-9) and near(by.Commit.at, -Telegraph.CommitFrames / 60, 1e-9) and by.Drop.at == -Kit.DipSeconds)
	check("cues: slam settle is when the cracks have cooled", near(by.Settle.at, Ember.CoolDelay + Ember.CoolSeconds, 1e-9))
	check("cues: hero times match HeroTimeline", Cues.InkX[2].at == Hero.X.CrossAt and Cues.Dash[2].at == Hero.Dash.Travel
		and Cues.Ascend[2].at == Hero.Ult.Charge and Cues.Ascend[3].at == Hero.Ult.Collapse)
	local fired = {}
	local last = -math.huge
	for i = -110, 240 do
		for _, cue in Cues.due(slam, last, i / 60) do
			fired[cue.beat] = (fired[cue.beat] or 0) + 1
		end
		last = i / 60
	end
	local once = true
	for _, cue in slam do
		once = once and fired[cue.beat] == 1
	end
	check("cues: stepping the slam at 60 fps plays each cue exactly once", once)
	check("cues: scrubbing backwards plays nothing", #Cues.due(slam, 1, 0) == 0)
	check("cues: no assets until the audio owner adds them, so cues stay silent", next(Cues.Assets) == nil and Cues.asset("Slam_Impact") == nil)
end

-- v10: the wave band as brush strokes and the ridge flicks (orchestrator v9 check).
do
	local Kit = require("./shared/KitTimeline")
	local function seeded(seed: number): () -> number
		-- A small LCG (plain Luau has no Random), 0 to 1.
		local state = seed * 7919 + 17
		return function()
			state = (state * 1103515245 + 12345) % 2147483648
			return state / 2147483648
		end
	end
	local function lowest(): number
		return 0
	end
	local function highest(): number
		return 1
	end
	local allGood, gapsGood, coverGood, thickGood, depthGood, lineGood, tipGood = true, true, true, true, true, true, true
	for seed = 1, 200 do
		for _, shape in { { 5, 3 }, { 4, 2 }, { 6, 3 } } do
			local count, subs = shape[1], shape[2]
			local strokes = Kit.brushStrokes(count, subs, seeded(seed))
			allGood = allGood and #strokes == count
			local covered = 0
			for i, st in strokes do
				covered += st.Span
				local nextStart = strokes[i % count + 1].Start + (if i == count then 2 * math.pi else 0)
				local gap = math.deg(nextStart - (st.Start + st.Span))
				gapsGood = gapsGood and gap >= 10 - 1e-6 and gap <= 20 + 1e-6
				allGood = allGood and #st.Thick == subs + 1 and #st.Fade == subs + 1 and #st.Line == subs + 1
				for j = 2, subs do
					local taper = Kit.strokeTaper((j - 1) / subs)
					local t = st.Thick[j] / taper
					thickGood = thickGood and t >= 1.5 - 1e-9 and t <= 4 + 1e-9
					local depth = (st.Thick[j] + st.Fade[j]) / taper
					depthGood = depthGood and depth >= 4 - 1e-9 and depth <= 6 + 1e-9
					local line = st.Line[j] / taper
					lineGood = lineGood and line >= 0.6 - 1e-9 and line <= 0.8 + 1e-9
				end
				for _, j in { 1, subs + 1 } do
					tipGood = tipGood and st.Thick[j] <= 4 * Kit.StrokeTip + 1e-9 and st.Line[j] <= 0.8 * Kit.StrokeTip + 1e-9
				end
			end
			local gapTotal = 2 * math.pi - covered
			coverGood = coverGood and gapTotal >= count * math.rad(10) - 1e-6 and gapTotal <= count * math.rad(20) + 1e-6
		end
	end
	check("band v10: the requested number of strokes, each with one width per piece boundary", allGood)
	check("band v10: every gap between strokes is 10 to 20 degrees", gapsGood)
	check("band v10: strokes and gaps together close the circle", coverGood)
	check("band v10: ink thickness is 1.5 to 4 studs along each stroke before the taper", thickGood)
	check("band v10: the wash fades out over 4 to 6 studs behind the line", depthGood)
	check("band v10: the leading ember line is 0.6 to 0.8 studs before the taper", lineGood)
	check("band v10: both ends of every stroke taper to a quarter or less", tipGood)
	local lo, hi = Kit.brushStrokes(5, 3, lowest), Kit.brushStrokes(5, 3, highest)
	check("band v10: thickness varies with the random draw (thin 1.5, thick 4 mid-stroke)",
		near(lo[1].Thick[2] / Kit.strokeTaper(1 / 3), 1.5, 1e-9) and near(hi[1].Thick[2] / Kit.strokeTaper(1 / 3), 4, 1e-9))
	check("band v10: taper is a quarter at the ends and full mid-stroke",
		near(Kit.strokeTaper(0), 0.25, 1e-9) and near(Kit.strokeTaper(1), 0.25, 1e-9) and near(Kit.strokeTaper(0.5), 1, 1e-9))
	local g0 = Kit.flick(0)
	local gRise = Kit.flick(0.15)
	local gMid, cMid = Kit.flick(0.075)
	local gHold, cHold = Kit.flick(0.3)
	local gSink, cSink = Kit.flick(0.6)
	check("ridge v10: a flick rises over 0.15 s, eased, and holds", g0 == 0 and gRise == 1 and gMid > 0.5 and gMid < 1 and gHold == 1)
	check("ridge v10: the tip cools from ember to ash between the top of the rise and the end of the sink",
		cMid == 0 and cHold > 0 and cHold < 1 and gSink == 0 and cSink == 1)
end

-- v10 polish: the quiet beat's dim starts on the Slam_Drop cue and is front-loaded.
do
	local Kit = require("./shared/KitTimeline")
	local start, early, mid, floor = Kit.hush(-Kit.DipSeconds), Kit.hush(-Kit.DipSeconds + 0.02), Kit.hush(-0.12), Kit.hush(-Kit.DipSeconds + Kit.HushDrop)
	check("quiet v10: full until the dip, which starts on the drop cue (-0.15 s)", Kit.hush(-0.3) == 1 and start == 1 and Kit.DipSeconds == 0.15)
	check("quiet v10: front-loaded, past half way 0.03 s in and at 15 percent 0.06 s in", early < 1 and mid < 0.55 and near(floor, 0.15, 1e-9))
	local mono, held = true, true
	local last = 1
	for i = 0, 150 do
		local h = Kit.hush(-0.15 + i / 1000)
		mono = mono and h <= last + 1e-12
		last = h
		if -0.15 + i / 1000 >= -0.09 then
			held = held and near(h, 0.15, 1e-9)
		end
	end
	check("quiet v10: the dim never rises again and holds 15 percent to the impact", mono and held and Kit.hush(0) == 0.15)
end
print(string.format("test_slam_telegraph: %d passed, %d failed", passed, failed))
