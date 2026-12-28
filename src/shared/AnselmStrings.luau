--!strict
-- Anselm's strings (25 Dec 2026): which of his blows may follow which, from where, and what he wants each one for. Only data and pure rules;
-- Services.AnselmMind plays them. A blow is a row of BossAttackCatalog (Move) or one of his own cuts with the guandao (Swing, in
-- WeaponSchema; Cut: the intent it is thrown with). A row here whose blow the catalogue does not have yet is left out, and opens by itself with it.
local hasScript = pcall(function() return script.Parent end)
local Catalog: any
if hasScript then Catalog = require(script.Parent.BossAttackCatalog) else Catalog = require("./BossAttackCatalog") end

-- In, Out: the way the blade goes in the first and the last cut of the blow. No blow may begin the way the one before it ended.
-- From, To: studs to whoever he fights as it begins. Ways: how he may come in when it opens a string (none: only inside one).
-- Great: a blow warned for a second or more, or one that breaks a whole stance (the Cyclone). Three quick ones lie between two of them, so he stays fast and a great one still means something.
-- Doubt: one blow of theirs stops him while he raises it; no blow stops any other once it is warned.
-- Comes: the way of the blade before each of its hits, as whoever faces him sees it (FallRight: from their upper right to their lower left), measured in the
-- clips of today; a new clip changes it here. Carry: how he may be holding the glaive when it opens a string. Run: the cut is his running thrust. Needs: thrown only when he sees this. Next: what may follow. Ends: a string may stop here, because it leaves him open. Good: what he sees that makes it a better choice.
export type Blow = { Move: string?, Cut: string?, Run: boolean?, New: boolean?, Shows: boolean?, Swing: string?, Carry: { string }?, Comes: { string }, In: string, Out: string, From: number, To: number, Ways: { string }?, Next: { string }, Ends: boolean?, Doubt: boolean?, Needs: string?, Great: boolean?, Throws: number?,
	Good: { [string]: number }? }
export type Reads = { [string]: boolean }
export type Opening = { Way: string, Blow: string, Score: number }
export type Follow = { Blow: string, Score: number }
-- Way: how the last string came in. Since: strings since each blow was last used, 0 for those of the last one. Fast: quick blows since the last great one.
-- Lately: the ways his last blows came. Carried: strings since he last held the glaive each way.
export type Past = { Way: string?, Since: { [string]: number }, Fast: number, Lately: { string }, Carried: { [string]: number } }

local Strings = {}

-- What he can see of whoever he fights: Stands (still), Backs (away from him), Drinks, Swings (at him), Guards (without end), Beat (parries
-- always after the same time), Flank (stands beside or behind him), Close, Blocked (he has just turned a cut of theirs aside), Counted (he has woken lights since his last string: after the last bead he comes with his great blow), Parries (three parries in a few
-- seconds), Sides (steps sideways), Rolls (two dashes in a few seconds), Walls (keeps to the edge, further out than he goes). To each its own way of the blade: a side step meets the flat cut, whoever backs off
-- the thrust, whoever stands the cut straight down, whoever rolls early the one that hangs.
-- A light cut leads only into the next one while the blade is still swinging (CombatRules): Reap, then Tide, then Cleave.
Strings.Forms = {
	{
		Flowing = { Move = "FlowingJian", Carry = { "Shoulder", "Staff" }, Comes = { "FallRight", "FallLeft", "RiseRight", "Down" }, In = "Slant", Out = "Overhead", From = 0, To = 28, Ways = { "Front", "Ahead" }, Next = { "Reap", "Reaping", "Cyclone", "Sweep", "Rope" }, Ends = true, Good = { Backs = 1, Guards = 1 } },
		Moon = { Move = "HesitantMoon", Great = true, Doubt = true, Carry = { "Shoulder", "Beads" }, Comes = { "FallLeft" }, In = "Overhead", Out = "Overhead", From = 0, To = 28, Ways = { "Front" }, Next = { "Reap", "Reaping", "Cyclone" }, Ends = true, Good = { Rolls = 3, Beat = 3, Stands = 2, Parries = 1 } },
		Wheel = { New = true, Move = "WheelOfHeaven", Great = true, Throws = 8, Carry = { "Trailing" }, Comes = { "FallRight", "RiseLeft" }, In = "Slant", Out = "Rising", From = 0, To = 13, Ways = { "Front" }, Next = { "Reap", "Reaping", "Cyclone" }, Ends = true, Good = { Rolls = 1, Beat = 1, Flank = 1, Close = 1 } },
		Sweep = { Move = "AbbotSweep", Great = true, Throws = 10, Carry = { "Trailing", "Beads" }, Comes = { "FlatRight" }, In = "Flat", Out = "Flat", From = 0, To = 10, Ways = { "Front" }, Next = { "Reap", "Flowing", "Cyclone" }, Ends = true, Good = { Parries = 3, Sides = 2, Guards = 2, Close = 1 } },
		Pursuit = { Move = "Pursuit", Great = true, Carry = { "Shoulder", "Trailing" }, Comes = { "Down" }, In = "Above", Out = "Overhead", From = 14, To = 40, Ways = { "Front" }, Next = { "Reap", "Reaping", "Cyclone", "Flowing" }, Ends = true, Good = { Parries = 1, Backs = 1, Drinks = 1 } },
		Reap = { Cut = "Light", Swing = "Guandao_L1", Carry = { "Shoulder", "Staff" }, Comes = { "FallRight" }, In = "Slant", Out = "Slant", From = 0, To = 10, Ways = { "Front", "Ahead" }, Next = { "Tide", "Reaping", "Moon", "Sweep", "Rope" }, Good = { Swings = 2, Close = 1, Blocked = 2 } },
		Tide = { Cut = "Light", Swing = "Guandao_L2", Comes = { "FallRight" }, In = "Rising", Out = "Rising", From = 0, To = 11, Next = { "Cleave", "Reaping", "Cyclone", "Moon" }, Good = { Close = 2, Swings = 1 } },
		Cleave = { Cut = "Light", Swing = "Guandao_L3", Comes = { "FallRight" }, In = "Overhead", Out = "Overhead", From = 0, To = 11, Next = { "Reaping", "Flowing", "Cyclone", "Sweep" }, Ends = true, Good = { Stands = 2, Close = 2, Swings = 1 } },
		Reaping = { Cut = "Heavy", Swing = "Guandao_Heavy", Throws = 8, Carry = { "Trailing", "Shoulder" }, Comes = { "FallRight" }, In = "Flat", Out = "Flat", From = 0, To = 11, Ways = { "Front", "Ahead" }, Next = { "Reap", "Flowing", "Cyclone", "Moon", "Wheel", "Rope" }, Ends = true, Good = { Sides = 3, Swings = 2, Guards = 1, Blocked = 2 } },
		Cyclone = { Cut = "WeaponArt", Swing = "Guandao_Art", Great = true, Throws = 10, Carry = { "Staff", "Shoulder" }, Comes = { "FlatRight" }, In = "Round", Out = "Round", From = 0, To = 10, Ways = { "Front", "Ahead" }, Next = { "Reap", "Reaping", "Flowing", "Moon" }, Ends = true, Good = { Flank = 3, Sides = 1, Swings = 1, Close = 1, Blocked = 1 } },
		-- One movement, three cuts, and the third in several ways (Moves.Unbroken): flat to the right, without a stop round and slanting down to the low left, then
		-- upright out of that place. It is a string by itself.
		Unbroken = { New = true, Shows = true, Move = "UnbrokenGlaive", Carry = { "Shoulder" }, Comes = { "FlatRight", "FallLeft" }, In = "Flat", Out = "Overhead", From = 0, To = 8.5, Ways = { "Front", "Ahead" }, Next = {}, Ends = true, Good = { Beat = 2, Stands = 1, Parries = 1, Close = 1, Rolls = 1 } },
		-- Up out of the water, straight down, and a thrust out of the low blade.
		Rising = { New = true, Move = "RisingLake", Carry = { "Beads" }, Comes = { "RiseLeft", "Down", "Jab" }, In = "Rising", Out = "Thrust", From = 0, To = 8.5, Ways = { "Front", "Ahead" }, Next = {}, Ends = true, Good = { Beat = 1, Guards = 1, Stands = 1, Swings = 1 } },
		-- The butt end straight back at whoever stands there, one whole turn with a step in, and the blade flat round.
		TurningStaff = { New = true, Move = "TurningStaff", Carry = { "Shoulder", "Beads" }, Comes = { "FlatRight" }, In = "Shaft", Out = "Round", From = 0, To = 9, Ways = { "Front", "Ahead" }, Next = {}, Ends = true, Good = { Flank = 3, Close = 1, Rolls = 1 } },
		-- Flat, round and flat back, a breath coiled low, and one wide low sweep: he walks through all of it.
		TurningTide = { New = true, Move = "TurningTide", Carry = { "Shoulder" }, Comes = { "FlatRight", "FlatLeft", "FlatRight" }, In = "Flat", Out = "Flat", From = 0, To = 8, Ways = { "Front", "Ahead" }, Next = {}, Ends = true, Good = { Rolls = 2, Sides = 2, Backs = 1 } },
		-- After the last bead: he lets go of them, takes the shaft in both hands and splits the lake (Moves.SplitLake).
		Split = { New = true, Move = "SplitLake", Great = true, Needs = "Counted", Carry = { "Beads" }, Comes = { "Down" }, In = "Above", Out = "Overhead", From = 0, To = 55, Ways = { "Front", "Ahead" }, Next = {}, Ends = true, Good = { Counted = 10 } },
		-- For whoever keeps away: a thrust as long as the glaive and his arm, and a fall from the air.
		Rope = { Cut = "Light", Run = true, Swing = "Guandao_Running", Carry = { "Staff", "Beads" }, Comes = { "RiseRight" }, In = "Thrust", Out = "Thrust", From = 6, To = 19, Ways = { "Front", "Ahead" }, Next = { "Flowing", "Moon", "Reap", "Reaping" }, Ends = true, Good = { Backs = 3, Drinks = 3 } },
		Heron = { Move = "HeronFall", Great = true, Carry = { "Staff", "Beads" }, Comes = { "Down" }, In = "Above", Out = "Overhead", From = 12, To = 36, Ways = { "Front" }, Next = { "Reap", "Reaping", "Cyclone" }, Ends = true, Good = { Backs = 2, Drinks = 1 } },
		Butt = { Move = "ButtStrike", Needs = "Blocked", Comes = { "Butt" }, In = "Shaft", Out = "Shaft", From = 0, To = 8, Ways = { "Front" }, Next = { "Reap", "Reaping", "Cyclone" }, Ends = true, Good = { Blocked = 2, Close = 1 } },
	},
	{
		Rending = { Move = "RendingArc", Carry = { "Trailing" }, Comes = { "FallRight", "FallLeft", "Down" }, In = "Slant", Out = "Overhead", From = 0, To = 13, Ways = { "Front", "Behind", "Ahead" }, Next = { "Reaping", "Reap", "Cyclone", "Drift", "Dragged" }, Ends = true, Good = { Beat = 2, Sides = 2, Stands = 1, Close = 1 } },
		Drift = { Move = "PhantomDrift", Great = true, Carry = { "Shoulder" }, Comes = { "FallRight" }, In = "Slant", Out = "Slant", From = 0, To = 30, Ways = { "Front", "Behind" }, Next = { "Reaping", "Cyclone", "Skyfall" }, Ends = true, Good = { Backs = 2, Drinks = 1, Rolls = 1 } },
		Embrace = { Move = "CrimsonEmbrace", Great = true, Throws = 12, Carry = { "Beads" }, Comes = { "Jab" }, In = "Hand", Out = "Hand", From = 0, To = 18, Ways = { "Front" }, Next = { "Reap", "Reaping", "Rending" }, Ends = true, Good = { Parries = 3, Guards = 3, Stands = 1 } },
		Skyfall = { Move = "GuandaoSkyfall", Great = true, Carry = { "Shoulder", "Beads" }, Comes = { "Down" }, In = "Above", Out = "Overhead", From = 6, To = 60, Ways = { "Front" }, Next = { "Reap", "Reaping", "Cyclone", "Rending" }, Ends = true, Good = { Walls = 4, Rolls = 3, Parries = 2, Backs = 1, Stands = 2 } },
		Wave = { Move = "BloodWave", Great = true, Carry = { "Trailing" }, Comes = { "RiseRight" }, In = "Rising", Out = "Rising", From = 10, To = 60, Ways = { "Front" }, Next = { "Reaping", "Reap", "Cyclone", "Vow" }, Ends = true, Good = { Walls = 4, Parries = 1, Backs = 1, Swings = 1 } },
		Pursuit = { Move = "Pursuit", Great = true, Carry = { "Staff", "Trailing" }, Comes = { "Down" }, In = "Above", Out = "Overhead", From = 14, To = 40, Ways = { "Front" }, Next = { "Reap", "Reaping", "Cyclone", "Rending" }, Ends = true, Good = { Parries = 1, Backs = 1, Drinks = 1 } },
		Reap = { Cut = "Light", Swing = "Guandao_L1", Carry = { "Shoulder", "Staff" }, Comes = { "FlatRight" }, In = "Slant", Out = "Slant", From = 0, To = 10, Ways = { "Front", "Ahead" }, Next = { "Tide", "Reaping", "Embrace", "Skyfall", "Rope" }, Good = { Swings = 2, Close = 1, Blocked = 2 } },
		Tide = { Cut = "Light", Swing = "Guandao_L2", Comes = { "FlatRight" }, In = "Rising", Out = "Rising", From = 0, To = 11, Next = { "Cleave", "Reaping", "Cyclone", "Drift" }, Good = { Close = 2, Swings = 1 } },
		Cleave = { Cut = "Light", Swing = "Guandao_L3", Comes = { "FallRight" }, In = "Overhead", Out = "Overhead", From = 0, To = 11, Next = { "Reaping", "Rending", "Cyclone", "Embrace" }, Ends = true, Good = { Stands = 2, Close = 2, Swings = 1 } },
		Reaping = { Cut = "Heavy", Swing = "Guandao_Heavy", Throws = 8, Carry = { "Trailing", "Shoulder" }, Comes = { "FallRight" }, In = "Flat", Out = "Flat", From = 0, To = 11, Ways = { "Front", "Behind", "Ahead" }, Next = { "Reap", "Rending", "Cyclone", "Drift", "Skyfall", "Rope" }, Ends = true, Good = { Sides = 3, Swings = 2, Guards = 1, Blocked = 2 } },
		Cyclone = { Cut = "WeaponArt", Swing = "Guandao_Art", Great = true, Throws = 10, Carry = { "Staff", "Shoulder" }, Comes = { "FlatRight" }, In = "Round", Out = "Round", From = 0, To = 10, Ways = { "Front", "Behind", "Ahead" }, Next = { "Reap", "Reaping", "Rending", "Drift", "Embrace" }, Ends = true, Good = { Flank = 3, Sides = 1, Swings = 1, Close = 1, Blocked = 1 } },
		Rope = { Cut = "Light", Run = true, Swing = "Guandao_Running", Carry = { "Staff", "Beads" }, Comes = { "RiseRight" }, In = "Thrust", Out = "Thrust", From = 6, To = 19, Ways = { "Front", "Ahead" }, Next = { "Drift", "Reaping", "Rending", "Reap" }, Ends = true, Good = { Backs = 3, Drinks = 3 } },
		Dragged = { Move = "DraggedBlade", Great = true, Carry = { "Trailing" }, Comes = { "RiseLeft" }, In = "Rising", Out = "Rising", From = 8, To = 34, Ways = { "Front" }, Next = { "Drift", "Rending", "Reaping" }, Ends = true, Good = { Backs = 2, Drinks = 2 } },
		Vow = { Move = "ThrownVow", Great = true, Carry = { "Beads" }, Comes = { "Jab" }, In = "Thrust", Out = "Thrust", From = 14, To = 45, Ways = { "Front" }, Next = { "Wave", "Reaping", "Cyclone" }, Ends = true, Good = { Backs = 2, Drinks = 2 } },
		Butt = { Move = "ButtStrike", Needs = "Blocked", Comes = { "Butt" }, In = "Shaft", Out = "Shaft", From = 0, To = 8, Ways = { "Front" }, Next = { "Reap", "Reaping", "Cyclone" }, Ends = true, Good = { Blocked = 2, Close = 1 } },
	},
} :: { { [string]: Blow } }

-- How he carries the glaive between two strings: over the shoulder in one hand, the blade trailing behind him through the water, set down like a staff
-- while he stands for a moment and lets them come, or low in one hand while the other counts the beads. He takes it up when a string is over, and only what begins
-- there can open the next: whoever learns the four knows what may come. Bosses' clips and his mind read this one table (the attribute AsuraGlaiveCarry).
Strings.Carries = {
	Shoulder = { Good = { Rolls = 1, Stands = 1, Parries = 0.5 } },
	Trailing = { New = true, Good = { Sides = 1, Guards = 1, Parries = 0.5 } },
	Staff = { New = true, Still = true, Good = { Close = 0.5, Flank = 1, Swings = 0.5 } },
	Beads = { Good = { Backs = 1, Drinks = 1, Walls = 3 } },
} :: { [string]: { Still: boolean?, New: boolean?, Good: { [string]: number } } }

-- The ways in. Front: from where he stands. Ahead: in one bound to where they are going, whoever runs meets him there. Behind: over them, to their
-- back; only the second form does it. He never steps back or aside on his way in: between strings he walks. From, To: how near they must be; Lands: how far from them he comes down.
Strings.Ways = {
	Front = { From = 0, To = math.huge, Good = { Drinks = 1, Swings = 1, Blocked = 3 } },
	Behind = { From = 4, To = 20, Lands = 9, Good = { Stands = 2, Guards = 2, Close = 2 } },
	Ahead = { From = 14, To = math.huge, Lands = 8, Good = { Backs = 3, Drinks = 3 } },
} :: { [string]: { From: number, To: number, Lands: number?, Good: { [string]: number } } }

-- A crooked furrow in the lake, `angle` degrees off the blade: three straight lanes, one out of the end of the other, that all burst at `delay`.
-- None begins less than 8 studs from him: whoever stepped in beside the shaft is out of all of them.
local function furrow(parts: { any }, angle: number, delay: number, bends: { { number } })
	local turn = math.rad(angle)
	for i = 1, #bends - 1 do
		local a, b = bends[i], bends[i + 1] -- studs out, and studs aside
		table.insert(parts, { Lane = true, Delay = delay, Speed = 3600, HalfWidth = 4, Length = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2), Angle = angle + math.deg(math.atan2(b[2] - a[2], b[1] - a[1])),
			Forward = a[1] * math.cos(turn) - a[2] * math.sin(turn), Right = a[1] * math.sin(turn) + a[2] * math.cos(turn) })
	end
end
local furrows = {}
furrow(furrows, 0, 0.45, { { 12, 0 }, { 26, 2.5 }, { 43, -2 }, { 60, 1.5 } })
-- The other two begin further out, each from its own distance and in its own moment: from one distance the three were an arch.
furrow(furrows, 41, 0.72, { { 15, 0 }, { 25, 2.5 }, { 36, -1.5 }, { 46, 1 } })
furrow(furrows, -30, 0.95, { { 22, 0 }, { 34, -3 }, { 46, 1 }, { 58, -1.5 } })

-- The bound with which every boss closes in on somebody who keeps away (BossTactics), here with an opening after it like his other blows.
Strings.Moves = {
	Pursuit = { Id = "Pursuit", Kind = "Leap", Motion = "Lunge", Windup = 1.2, Depart = 0.37, Radius = 18, Damage = 22, Posture = 30, Height = 4, Recovery = 0.8 },
	-- One cut straight down, and what it leaves in the lake (Opens: a Pattern, laid the way they stand as the blade lands and told then; BossAttackService).
	SplitLake = { Id = "SplitLake", Kind = "PerilousCut", DisplayName = "Split Lake", Windup = 1.3, Radius = 9.5, Arc = 40, Damage = 24, Posture = 24, Recovery = 1.3, Turned = 0.9,
		Cuts = { { At = 0, Arc = 40, Radius = 9.5, Height = 12, Damage = 24, Posture = 24, Step = 0 } },
		Opens = { Id = "SplitLake", Kind = "Pattern", Radius = 60, Height = 12, Damage = 24, Posture = 16, Last = 0.95, Parts = furrows } },
	-- Radius: 2.5 studs past the farthest place of the blade's point in the clip, no more. Aim: degrees he turns further to his left than straight at them, where the blade
	-- of that cut comes by. Walk: his way through the whole blow where it is not one step a cut (Step, From, Till, seconds after the first cut).
	-- Cuts: At, seconds after the first; Step, studs he comes on with it at most, From and Till the seconds it takes (else from the cut before); Light, whoever it strikes can still answer the next. Ends: BossAttackService
	-- takes the one for the place where they are 0.07 s after the second cut (When; BossEncounterRules.place), each told 0.45 s ahead or more.
	-- Recovery: open so long after it; Turned: longer, if they parried its last cut. Near: whoever stands further off than that counts as backing away.
	UnbrokenGlaive = { Id = "UnbrokenGlaive", Kind = "PerilousCut", DisplayName = "Unbroken Glaive", Windup = 0.8, Radius = 8.6, Arc = 160, Damage = 12, Posture = 8, Near = 17,
		Cuts = {
			{ At = 0, Arc = 160, Radius = 8.6, Height = 8, Damage = 12, Posture = 8, Light = true, Step = 0 },
			{ At = 0.55, Arc = 120, Radius = 9.5, Height = 8, Damage = 14, Posture = 8, Light = true, Aim = 15, Step = 1.2, From = 0.15, Till = 0.45 },
		},
		Ends = {
			-- The head stays in the water and is levered straight up over his front hand: early, and high enough for whoever hangs in the air.
			{ Id = "Up", When = { Front = true, Air = true }, Recovery = 0.6, Turned = 0.6,
				Cuts = { { At = 1.1, Arc = 60, Radius = 9, Height = 16, Damage = 24, Posture = 24, Step = 1.1, From = 1.1, Till = 1.4 } } },
			-- It leaves the water behind him, comes round over his head and falls: late, with everything he has.
			{ Id = "Down", When = { Front = true, Back = true, Behind = true }, Recovery = 0.9, Turned = 0.9,
				Cuts = { { At = 1.37, Arc = 60, Radius = 9.5, Height = 8, Damage = 24, Posture = 24, Step = 0.7, From = 1.27, Till = 1.43 } } },
		} },
	-- The turning staff and the turning tide are played a little slower than their clips, so that no two cuts lie closer than 0.55 s.
	RisingLake = { Id = "RisingLake", Kind = "PerilousCut", DisplayName = "Rising Lake", Windup = 0.8, Radius = 8.6, Arc = 120, Damage = 12, Posture = 8, Recovery = 0.9, Turned = 0.9,
		Cuts = {
			{ At = 0, Arc = 120, Radius = 8.6, Height = 12, Damage = 12, Posture = 8, Light = true, Aim = 22, Step = 0 },
			{ At = 0.73, Arc = 60, Radius = 9.5, Height = 8, Damage = 14, Posture = 8, Light = true, Step = 0 },
			{ At = 1.3, Arc = 50, Radius = 9.5, Height = 8, Damage = 24, Posture = 24, Step = 0 },
		} },
	TurningStaff = { Id = "TurningStaff", Kind = "PerilousCut", DisplayName = "Turning Staff", Windup = 0.8, Radius = 6.2, Arc = 60, Damage = 12, Posture = 8, Recovery = 0.9, Turned = 0.9,
		Walk = { { Step = 2.1, From = 0.24, Till = 0.55 }, { Step = 0, From = 0.55, Till = 1.09 } }, -- the second part only turns him
		Cuts = {
			{ At = 0, Arc = 60, Radius = 6.2, Height = 8, Damage = 12, Posture = 8, Light = true, Back = true, Step = 0 },
			{ At = 1.09, Arc = 160, Radius = 7.6, Height = 8, Damage = 24, Posture = 24 },
		} },
	TurningTide = { Id = "TurningTide", Kind = "PerilousCut", DisplayName = "Turning Tide", Windup = 0.82, Radius = 7.6, Arc = 160, Damage = 12, Posture = 8, Recovery = 0.9, Turned = 0.9,
		Walk = { { Step = 1.2, From = -0.1, Till = 0.15 }, { Step = 0.8, From = 0.15, Till = 0.83 }, { Step = 2.2, From = 0.83, Till = 1.58 }, { Step = 2, From = 1.58, Till = 1.84 } },
		Cuts = {
			{ At = 0, Arc = 160, Radius = 7.6, Height = 8, Damage = 12, Posture = 8, Light = true },
			{ At = 0.65, Arc = 160, Radius = 8.6, Height = 8, Damage = 14, Posture = 8, Light = true },
			{ At = 1.45, Arc = 200, Radius = 8.6, Height = 2.5, Damage = 24, Posture = 24 },
		} },
} :: { [string]: any }
for _, list in { Catalog.Shen, Catalog.Chimera } :: { { any } } do
	for _, move in list do Strings.Moves[move.Id] = move end
end
for _, blows in Strings.Forms do -- what the catalogue has not got yet is not there, and nothing leads to it
	for name, blow in blows do
		if blow.Move and not Strings.Moves[blow.Move] then blows[name] = nil end
	end
	for _, blow in blows do
		for i = #blow.Next, 1, -1 do
			if not blows[blow.Next[i]] then table.remove(blow.Next, i) end
		end
	end
end

-- Where the cuts of the players' weapons come from, for the shaft with which he meets them: from above, from below, or flat and straight on (Side,
-- everything not named here). Taken from the blades' own paths (StrikeTrajectoryData), or from the clip where a weapon has none.
local HIGH = { Dao_L1 = true, Dao_L2 = true, Dao_L4 = true, Guandao_L3 = true, Odachi_L3 = true, TwinDaggers_L4 = true, WarFan_L3 = true, CalamityBoneCleaver_L3 = true }
local LOW = { Jian_L2 = true, Jian_Running = true, Guandao_L2 = true, TwinDaggers_L2 = true, TwinDaggers_L3 = true, WarFan_L2 = true }
export type Guard = "High" | "Low" | "Side"
function Strings.guard(cut: string): Guard return if HIGH[cut] then "High" elseif LOW[cut] then "Low" else "Side" end

Strings.Longest = { 4, 5 } -- blows in a string
local WITHIN = 0.75 -- luck decides only between choices this close to the best one

local FACE = 2 -- a great blow begun in the face of whoever stands at sword's length only invites their heavy one: he takes his distance first
local SHOWN = 2 -- his own movement (Shows) comes first: nobody leaves his first form without having met it
local FAST = 3 -- quick blows between two great ones; from then on each further one makes a great one worth more, or his greatest moves would never come
-- Whoever parries everything meets them one sooner: what no parry stops is great.
local function fast(reads: Reads): number return if reads.Parries then FAST - 1 else FAST end
local function ripe(blow: Blow, past: Past): number return if blow.Great then math.clamp(past.Fast - FAST + 1, 0, 3) * 0.5 else 0 end

-- His own cuts come first: they are the quick half of his strings, every listed blow keeps its whole warning.
local CUT = 0.75
local function own(blow: Blow): number return if blow.Cut and not blow.Great then CUT else 0 end

local function sees(good: { [string]: number }?, reads: Reads): number
	local score = 0
	for read, worth in good or {} do
		if reads[read] then score += worth end
	end
	return score
end
-- What he has not shown for a while is worth more: up to one and a half points after four strings.
local function rested(past: Past, name: string): number return math.min(past.Since[name] or 4, 4) / 4 * 1.5 end
-- A way his blade has just come is worth less, and one that has come oftener than its share of his last blows (Past.Lately).
local function stale(past: Past, blow: Blow): number
	local n = 0
	for _, one in past.Lately do if one == blow.Comes[1] then n += 1 end end
	return (if past.Lately[#past.Lately] == blow.Comes[1] then 1 else 0) + math.max(n - 1, 0) * 0.4
end
local function best(list: { any }): { any }
	table.sort(list, function(a, b) return if a.Score == b.Score then (a.Way or "") .. a.Blow < (b.Way or "") .. b.Blow else a.Score > b.Score end)
	return list
end

-- Every way he may open a string from `d` studs, best first. Never with a blow of the last string, so no two strings running are the same and
-- no blow comes twice running; never from behind twice running. A great blow only after enough quick ones, unless fewer than two of those are left.
-- carry: how he holds the glaive; nil out of his guard, where he has it in both hands before him and any blow may come.
-- throws: only with one that throws them back. single: it is the whole string, so it must leave him open. shut: what he does not throw now, so it is no choice.
function Strings.openings(form: number, d: number, reads: Reads, past: Past, carry: string?, throws: boolean?, single: boolean?, shut: ((string) -> boolean)?): { Opening }
	local list: { Opening }, great: { Opening } = {}, {}
	for name, blow in Strings.Forms[form] do
		if blow.Needs and not reads[blow.Needs] or carry and not table.find(blow.Carry or {}, carry) or throws and not blow.Throws or single and not blow.Ends or shut and shut(name) then continue end
		for _, way in blow.Ways or {} do
			local w = Strings.Ways[way]
			local at = w.Lands or d
			if d < w.From or d > w.To or at < blow.From or at > blow.To then continue end
			if past.Since[name] == 0 or past.Way == way and way == "Behind" then continue end
			table.insert(if blow.Great and past.Fast < fast(reads) and not blow.Needs and not (reads.Walls and blow.Good.Walls) then great else list, { Way = way, Blow = name, Score = sees(blow.Good, reads) + sees(w.Good, reads) + rested(past, name) + ripe(blow, past) + own(blow) - stale(past, blow)
				- (if past.Way == way and way ~= "Front" and way ~= "Ahead" then 1 else 0)
				+ (if blow.Shows and not past.Since[name] then SHOWN else 0)
				- (if blow.Great and reads.Close and way == "Front" then FACE else 0) })
		end
	end
	local kinds, n = {}, 0
	for _, one in list do if not kinds[one.Blow] then kinds[one.Blow] = true; n += 1 end end
	if n < 2 then table.move(great, 1, #great, #list + 1, list) end -- one choice is none: they would know what comes
	return best(list)
end

-- What may follow `last` in the same string, best first. No blow twice in one string. left: how many blows the string may still have; its last
-- one must leave him open.
function Strings.follows(form: number, last: string, used: { [string]: boolean }, d: number, reads: Reads, past: Past, left: number): { Follow }
	local blows = Strings.Forms[form]
	local list: { Follow } = {}
	for _, name in blows[last].Next do
		local blow = blows[name]
		if used[name] or blow.Needs or blow.In == blows[last].Out or d < blow.From or d > blow.To or left <= 1 and not blow.Ends then continue end
		if blow.Great and past.Fast < fast(reads) then continue end
		table.insert(list, { Blow = name, Score = sees(blow.Good, reads) + rested(past, name) + ripe(blow, past) + own(blow) - stale(past, blow) })
	end
	return best(list)
end

-- One of the good choices. luck: 0 to 1. It falls on a blow first and then on the way in, so a blow with many ways is not thrown more often.
function Strings.pick(list: { any }, luck: number): any?
	local names: { string }, ways: { [string]: { any } } = {}, {}
	for _, choice in list do
		if choice.Score < list[1].Score - WITHIN then break end
		if not ways[choice.Blow] then
			ways[choice.Blow] = {}
			table.insert(names, choice.Blow)
		end
		table.insert(ways[choice.Blow], choice)
	end
	if #names == 0 then return nil end
	local at = math.min(luck, 0.999999) * #names
	local own = ways[names[1 + math.floor(at)]]
	return own[1 + math.floor((at % 1) * #own)]
end

-- How he takes the glaive up for the next calm: by what they have been doing, never the same way twice running, luck only between choices as good.
-- only: one of these. Nil when none of them is left.
function Strings.carry(reads: Reads, past: Past, luck: number, only: { [string]: boolean }?): string?
	local list = {}
	for name, carry in Strings.Carries do
		if past.Carried[name] ~= 0 and (not only or only[name]) then table.insert(list, { Blow = name, Score = sees(carry.Good, reads) + math.min(past.Carried[name] or 3, 3) / 3 }) end
	end
	local one = Strings.pick(best(list), luck)
	return if one then one.Blow else nil
end

-- Every string of a form, as the names of its blows in order. `timed`: the pause before each blow but the first counts too, early or late;
-- between two light cuts there is only one.
function Strings.all(form: number, timed: boolean?): { { string } }
	local blows, list = Strings.Forms[form], {}
	local function go(path: { string }, used: { [string]: boolean }, last: string, fast: number)
		if blows[last].Ends then table.insert(list, table.clone(path)) end
		if #path == Strings.Longest[form] then return end
		for _, name in blows[last].Next do
			local blow = blows[name]
			if used[name] or blow.In == blows[last].Out or blow.Great and fast < FAST then continue end
			used[name] = true
			for _, pause in if timed and not (blow.Cut == "Light" and blows[last].Cut == "Light") then { "early ", "late " } else { "" } do
				table.insert(path, pause .. name)
				go(path, used, name, if blow.Great then 0 else fast + 1)
				table.remove(path)
			end
			used[name] = nil
		end
	end
	for name, blow in blows do
		if blow.Ways then go({ name }, { [name] = true }, name, if blow.Great then 0 else FAST) end
	end
	return list
end
return Strings
