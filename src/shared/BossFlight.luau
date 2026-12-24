--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/BossFlight
-- The flying boss's gait contract (Skarn, the Azure Wyrm; orchestrator 8 Dec 19:11: "Nothing may move him without a travel
-- clip"). BossAnimations' gait layer asks this module, beside BossAnimationRules, what a look listed here plays while the
-- server moves him: aloft he hovers, flies forward on powered beats, or glides (banking into a turn) when fast or descending
-- (creator, 10 Dec: natural flying wings), on the airborne edge he takes off or lands, and on the
-- ground he walks or lopes forward (a quadruped has no strafe or backward clip; the server's MoveTo turns him to his travel).
-- An authored attack whose windup would freeze its first frame for long (the Orbit's lap holds about 20 s before its first
-- contact) starts late instead, so the flight loop carries the wait and the clip's first contact lands at speed 1.
-- Times and rates come from the clip manifest, assets/animations/azure_wyrm/manifest.json (tools/animation/wyrm/wyrm_clips.py).
-- Pure; cosmetic only: no gameplay reads it.
local hasScript = pcall(function() return script.Parent end)
local Rules: any
if hasScript then Rules = require(script.Parent.BossAnimationRules) else Rules = require("./BossAnimationRules") end

local Flight = {}

export type Look = {
	Contacts: { [string]: { number } }, -- seconds into each authored attack clip at speed 1
	Ground: { [string]: number }, -- the bake's planted-paw ground speed, studs/s at scale 1 and playback 1
	GlideAt: number, GlideStand: number, -- studs/s of travel aloft that starts and keeps forward flight (below: hover)
	GlideFast: number, GlideFastHold: number, -- studs/s at which forward flight locks into a glide, and keeps it
	DiveVy: number, -- studs/s of descent that glides at any travel speed (a descending animal stops beating)
	FlapFor: number, GlideFor: number, -- a long fast run flap-glides: seconds of beats, then seconds of glide (whole beats)
	Beat: number, -- seconds a wing-beat takes in the beating clips (Hover, FlyForward, FlyBank*, Glide*), to carry its phase over
	BankAt: number, BankHold: number, -- degrees/s of yaw aloft that starts and keeps a bank (+ to his left)
	Takeoff: number, Land: number, -- seconds the edge clips own the gait after leaving or touching the ground
	TakeoffBeat: number, -- seconds into the beat where Takeoff ends: a beating clip after it starts there, mid-stroke
	AirVy: number, -- studs/s of climb or fall that counts as airborne when the root is not anchored (BossBones' rule)
	MaxSpeed: number, -- a faster jump between frames is a teleport, not travel
	DeferHold: number, -- a first-frame hold longer than this starts the attack late instead
}

Flight.Looks = table.freeze({
	AzureWyrm = table.freeze({
		Contacts = table.freeze({
			Strike = { 0.5 }, WingSweep = { 1.15 }, AzureTail = { 1.15 }, Orbit = { 1.0, 2.3 }, StormVanish = { 2.7 },
			HeavenlyBreathRun = { 2.0 }, DescendingThunder = { 1.2, 1.44, 1.68, 1.92, 2.16, 2.4, 2.64 },
		}),
		Ground = table.freeze({ WalkForward = 0.974, RunForward = 2.551 }),
		GlideAt = 16, GlideStand = 10, GlideFast = 45, GlideFastHold = 36, DiveVy = 8, FlapFor = 4.8, GlideFor = 2.4, Beat = 2.4, BankAt = 12, BankHold = 7, Takeoff = 1.3, TakeoffBeat = 1.0, Land = 1.6, AirVy = 12, MaxSpeed = 160, DeferHold = 1.0,
	} :: Look),
} :: { [string]: Look })

-- The authored contact times for a look's attack, or nil.
function Flight.contacts(look: string, action: string): { number }?
	local f = Flight.Looks[look]
	return if f then f.Contacts[action] else nil
end

-- Which clip carries a flying look between attacks, and at what rate (nil: nothing; stand still). airborne: the root is anchored
-- aloft or climbing/falling fast; speed: horizontal travel in studs/s; yawRate: radians/s, + to his left; current: the gait action
-- now playing (hysteresis); sinceEdge: seconds since he left or touched the ground while the gait owned the body, or nil;
-- vy: studs/s of climb (+) or descent (-), nil for level; travelFor: seconds of unbroken travel aloft, nil when not travelling.
-- A cruise beats its wings; a descent glides; a long fast run (the Orbit's lap) flap-glides, two beats then a glide, the way
-- a large animal circles: two beats, then one beat-length of glide, so the wings never lock for long (creator, 10 Dec: "flying natural looking wing animations").
function Flight.gait(look: string, airborne: boolean, speed: number, scale: number, yawRate: number, current: string?, sinceEdge: number?, vy: number?, travelFor: number?): (string?, number)
	local f = Flight.Looks[look]
	if not f then return nil, 1 end
	if sinceEdge and airborne and sinceEdge < f.Takeoff then return "Takeoff", 1 end
	if sinceEdge and not airborne and sinceEdge < f.Land then return "Land", 1 end
	if airborne then
		local banking = current == "GlideBankLeft" or current == "GlideBankRight" or current == "FlyBankLeft" or current == "FlyBankRight"
		local gliding = current == "Glide" or current == "GlideBankLeft" or current == "GlideBankRight"
		local travelling = banking or gliding or current == "FlyForward"
		if speed < (if travelling then f.GlideStand else f.GlideAt) then return "Hover", 1 end
		local deg = math.deg(yawRate)
		local side = nil
		if math.abs(deg) >= (if banking then f.BankHold else f.BankAt) then side = if deg > 0 then "Left" else "Right" end
		local diving = (vy or 0) < -(if gliding then f.DiveVy * 0.5 else f.DiveVy)
		local fast = speed >= (if gliding then f.GlideFastHold else f.GlideFast)
		local resting = fast and (travelFor or 0) % (f.FlapFor + f.GlideFor) >= f.FlapFor -- the glide half of a flap-glide
		if diving or resting then
			return if side then "GlideBank" .. side else "Glide", 1
		end
		return if side then "FlyBank" .. side else "FlyForward", 1
	end
	-- on the ground: forward only, paced so the planted paws keep up with the root (Rules.gait's thresholds)
	local moving = current == "WalkForward" or current == "RunForward"
	if speed < (if moving then Rules.GaitRate.Stand - Rules.GaitRate.StandGrace else Rules.GaitRate.Stand) then return nil, 1 end
	local s = math.max(scale, 0.1)
	local running = speed > f.Ground.WalkForward * s * (if current == "RunForward" then 1.35 else 1.6)
	local action = if running then "RunForward" else "WalkForward"
	return action, math.clamp(speed / (f.Ground[action] * s), Rules.GaitRate.Min, Rules.GaitRate.Max)
end

-- The clip a flight action falls back to while its own is not registered (a place saved before the clip was uploaded).
Flight.Fallback = table.freeze({ FlyForward = "Hover", FlyBankLeft = "GlideBankLeft", FlyBankRight = "GlideBankRight" } :: { [string]: string })

-- The beating clips share one beat, so a change between them (a turn begins, a hover becomes a cruise) keeps the wings'
-- phase instead of restarting the stroke.
-- The glides beat too since 11 Dec (creator: "skarn's wings should always be flapping if he is midair"), lighter, on the same 2.4 s.
Flight.Beating = table.freeze({ Hover = true, FlyForward = true, FlyBankLeft = true, FlyBankRight = true, Glide = true, GlideBankLeft = true,
	GlideBankRight = true } :: { [string]: boolean })

-- The server anchors a flying body for its whole flight, and also for the two sweeps it makes standing on its paws and for the storm's
-- rest (AsuraResting, passed here as "Rest"), so an anchored root alone does not mean aloft. `was`: the last answer, held while he is still anchored after the move's name is cleared.
local STANDING = { Tail = true, WingSweep = true, Rest = true } -- AsuraBossAttack of AzureTail and WingSweep
function Flight.standing(was: boolean?, attack: any, anchored: boolean): boolean
	if attack == nil then return was == true and anchored end
	return STANDING[attack] == true
end

-- When (server clock) a flying look's authored attack should start so its first contact lands on `impact` at speed 1, or nil to
-- start it now through Rules.startPlan (a short hold is the windup's anticipation; a long one would freeze him in the air).
function Flight.deferredStart(look: string, action: string, impact: number, now: number): number?
	local f = Flight.Looks[look]
	local contacts = f and f.Contacts[action]
	if not f or not contacts then return nil end
	local _, _, hold = Rules.startPlan(contacts[1], impact - now)
	if hold <= f.DeferHold then return nil end
	return impact - contacts[1]
end
-- A deferred attack fades in over this long, not the 0.1 s every other attack takes: it starts on whatever stroke the gait is
-- in, and 0.1 s snapped the wings about 8 deg a heartbeat (in game 9.7-12.9; w35, 14 Dec 2026). 0.4 s brings it to about 3.5,
-- near the gait's own 2-3, and still ends 0.6 s before the Orbit dives.
Flight.DeferFade = 0.4

return table.freeze(Flight)
