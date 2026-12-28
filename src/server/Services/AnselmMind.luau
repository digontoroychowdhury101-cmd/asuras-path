--!strict
-- Anselm is the hunter (26 Dec 2026). Between two strings he only walks: one even pace, one way round, the ring a little closer with each step. He runs
-- after nobody; whoever keeps away meets one blow that ends the distance. Two speeds, nothing between them: the walk, and the blow. What they do decides
-- when it comes and which string of AnselmStrings it begins (watch), luck only between choices as good as each other. The next blow runs out of the last
-- one, early or late. After the string he stands open for the whole Recovery of its last blow. Whoever cuts at him the way they did before finds the
-- shaft there already: it stops one or two of them, and he answers out of it. The middle of the lake is his: nobody is pushed against its edge.
-- BossTactics hands him over to this while the Workspace attribute AsuraAnselmStrings is on (off: the fight of today, and nothing here runs).
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local World = require(Shared.Shared.WorldDefinitions)
local Strings = require(Shared.Shared.AnselmStrings)
local Rules = require(Shared.Shared.BossEncounterRules)
local Settings = require(Shared.Shared.CombatSettings)
local Weapons = require(Shared.Simulation.WeaponSchema)
local Combat = require(Shared.Simulation.CombatRules)
local Characters = require(script.Parent.CharacterService)
local Attacks = require(script.Parent.BossAttackService)
local Lights = require(script.Parent.AnselmLights)
local Motion = require(script.Parent.BossMotion)
local Handoff = require(script.Parent.EncounterHandoff)
-- Stance: a broken stance and the blow that follows take more than half his life, so two of them were the whole fight, 31 s for good hands (26 Dec 2026).
local Mind = { Switch = "AsuraAnselmStrings", Stance = 1.7 }

local WALK = Settings.Movement.WalkSpeed
-- Between two strings, in each form. The first goes round them, patient, and the ring comes in over two or three calms. The second comes at them: one
-- turn of a spiral, nearer than the first ever walks, and hardly a halt in it. Pace: studs a second, what his own steps carry (Bosses' clips).
-- Ring: he walks in as far as this and never steps back out; Inwards, Closes: how much of his way leads inwards at most, from further off than WIDE and
-- from there on; Halts: seconds he stands with the shaft set down.
local STALK = {
	{ Pace = 3, Ring = 9, Inwards = 0.8, Closes = 0.45, Halts = 1 },
	{ Pace = 4.5, Ring = 7.5, Inwards = 0.95, Closes = 0.75, Halts = 0.5 },
}
local LUNGE = { 15, 18 } -- and on the last step into a cut he has already warned
local RING, WIDE = 9, 16 -- studs: within RING a cut of theirs reaches him; further off than WIDE they are out of his ring
local CLOSE = 7 -- studs: they stand at his chest
local OPENS = 0.3 -- seconds of a calm in which a light cut still staggers him; after that he walks on through it and answers
local QUARTER, TURNS = math.rad(90), 5 -- one way round for a quarter of it at least, and one change of it in so many seconds at most
-- Seconds from the last clash of either blade to the first sign of his next string, in each form. The longer while they only watch him; the shorter once they
-- turn their back, stand too long, or swing, at him or at the air. Whoever drinks waits for neither.
local CALM = { { 2, 4.5 }, { 1.5, 3 } }
-- Whoever stands at his chest this long into a calm is not walked round: one blow that throws them back (Blow.Throws), and he goes on. He never steps back for it.
local STICKS = 0.6
local FIRST, SIGN = 1.2, 0.25 -- seconds from the end of the scene of his change to the contact of his first blow, at the least; and his shortest warning
local OFF = 8 -- studs: so far they slide when they parry that blow; and when the shaft has caught a cut of theirs in the calm he pushes them off with it, no harm done, and goes on round them; the next one he answers
local THROW, FEELS = 0.35, 0.4 -- seconds the throw lasts; and until this long after the contact it may still take hold
local STRIDE = 0.5 -- without a step for so long he stood or struck: only then is his next one a first step
local HOLD, SLACK = 35, 4 -- studs from the edge of the lake he keeps outside a blow; and so many further out before he walks back there
local LAPS, PULL = 15, 20 -- studs a second: from there on somebody runs along the edge; and studs off his own ring from which he makes for it as much as along it
-- In the calm he moves a bead, and a light wakes under the lake and hunts them (AnselmLights). So many beads above two thirds of his life, above one third, and
-- below; so long after the last light is gone, sooner for whoever only keeps away. APART: between a leap of a light and a blow of his own.
local BEADS, DARK, SOONER, APART_LIGHTS = { 2, 3, 3 }, 14, 0, 0.9 -- never more than may be awake at once: a fourth would wait for one of them to go, and his next blow break the count off
local TAME, MORE = 8, 1 -- whoever has neither wounded him nor parried a blow of his own for so long: so many beads more, and SOONER
local ROW = 2 -- so many counts at most before he strikes himself; where the next one would begin, his great blow comes
local SETTLES = 4 -- nor does this count from the first moment: nobody is tame before 12 s
local GENTLE, EASY, SPARES = 20, { 1, 2 }, 30 -- the first seconds of the fight: so many blows in a string; and so long he finishes nobody, nor whoever breaks for the first time
local LONG = { 4, 3 } -- seconds after his last blow in which whoever keeps to the edge has the next one coming, from afar if need be
local PACES = 16 -- studs further off than need be: there he turns when he paces before somebody at the edge
local SLANT, INTO = math.rad(25), math.rad(18) -- on that way: his chest at most so far off them, and at least so far aside of straight at them
local SQUARE, TURNING = math.cos(math.rad(25)), 0.3 -- out of that walk he first turns his chest this near to them, for so many seconds at most, then he strikes
local SHIFT = 0.5 -- seconds he shows a new hold of the glaive before he strikes out of it
local HAND = 0.6 -- seconds until his hand is at the beads on every screen: the first of a count is not moved before that
local WOUND = 0.5 -- life lost in one tick: a blow. A burn takes less, and tells him nothing
local NEARS, HUNTS = 28, 25 -- the start of the fight: he only walks towards them until somebody is this near, has struck him, or so many seconds are over
local SPEAKS, GAP = 0.4, 15 -- seconds into a calm; and at most one line in so many (BossTactics' own)
local LENGTH = { { 3, 4 }, { 4, 5 } } -- blows he means to throw in a string
local EARLY, LATE = 0.05, 0.15 -- seconds from the last contact to the next blow's first movement; both inside the shortest Recovery
local PAUSE = 0.05 -- and after a cut of the glaive, once he stands
local UNSEEN, BLIND = 1, 0.3 -- seconds of warning at least for a blow at a turned back, the first of a string or a later one; turned: AIService's own line (unseen)
local OPEN = 0.85 -- the opening after a blow whose row has none
local STEP = { Crouch = 0.08, Least = 0.22, Speed = 60, Most = 2, Height = 0.6 } -- to where they are going; across the whole lake too, in Most seconds
local MEETS = 0.2 -- seconds further on their way, for they run on while he warns
local SHORT = 4 -- studs beyond its reach from which a string still goes on after the bound that begins it
local OVER = { Crouch = 0.12, Least = 0.45, Speed = 45, Most = 2, Height = { 9, 7 } } -- over them
-- His guard. He chooses it before the cut comes, from what he has seen of them (expects), never from the cut itself. The shaft needs Ready seconds to
-- stand, stays up this long and no longer, at most so often, and stands one way: high, low or to the side (Fighter.Covers). A cut that comes another way
-- or sooner, a heavy one, and one from beside him go past it: he looks where they stood when he raised it. After one cut stopped he answers, after two
-- while his stance is still good. Each one costs him stance and breath like anybody. What goes past hurts him, but no light cut
-- keeps him from raising it. Only a second heavy running is turned aside as it comes.
local GUARD = { Ready = 0.2, Lasts = 0.7, Again = 1, Answer = 0.6, Good = 0.5 }
local REMEMBERS = 16 -- their last cuts he has in mind
local APART = 1 -- seconds after the contact of a cut: the next one begins a new string of theirs
local WARY = 3 -- strings: once a heavy blow has stopped him, he strikes through them in so many; twice as many after the second, and so on
local PINNED = 0.7 -- seconds one light cut after another may hold him; then he strikes through them
local STANDS = 0.25 -- how long he stays open once he stands again after a string that ended with a cut of the glaive
local PATIENCE = 1.6 -- seconds a cut may wait for its moment before he gives the string up
local NOTICE = { Stands = 0.6, Guards = 1.2, Waits = 3 } :: { [string]: number } -- he answers what he has seen this long; anything else a quarter of a second
local SEEN, SWUNG = 0.25, 1.2 -- and their swing until this long after it began
local EVEN, BEAT = 0.12, 2 -- three pauses between their parries this alike, none longer than BEAT: they press by a beat and not by his blade
local ROLLS = 4 -- two dashes within so many seconds: they roll out of everything
local LATELY = 8 -- blows whose way he still has in mind
local JAB = 0.55 -- seconds his running thrust is warned
local HABIT = { Within = 4, Holds = 3 } -- three parries within so many seconds, and the last one no longer ago: they answer everything with it
local WINDED = 0.7 -- his stance this near to breaking: no guard, one more block would break it

type Cut = { Action: "Light" | "Heavy" | "WeaponArt", Swing: string, Lead: number?, Run: boolean? }
type Theirs = { Id: string, Way: Strings.Guard | "None", At: number, Lands: number, First: boolean } -- a cut of theirs, against which no shaft helps if its way is None: when it began, when it met him, the first of its string
type Sight = { Id: number, From: { [string]: number }, Swung: number, Heavy: boolean, Again: boolean, Pressed: number, Pauses: { number }, Cuts: { Theirs }, Rolled: number, Rolls: number }
type Mind = { Act: "Roam" | "Come" | "Blow" | "Cut", Gentle: boolean?, Dry: number?, Lets: number, Since: number, Soon: number, Until: number, Form: number, Side: number, Swept: number, Walked: number, Turn: number, Home: boolean, Meets: number?, Round: number?, Step: Vector3?, Squares: number?, Hunts: number?, Room: boolean, Roomed: boolean, From: number, Threw: { [number]: number }, Gait: string?, Health: number, Stung: number, Braved: number, Begun: number, Spared: { [number]: number }, Spoke: number,
	Past: Strings.Past, Carry: string, Way: string, First: string, Last: string, Used: { [string]: boolean }, Blows: number, Longest: number,
	Hit: number, Wary: number, Stopped: number, Pinned: number, Struck: number, Reeled: number, Quick: boolean, Cut: Cut?, Swung: boolean, Linked: boolean, Free: number?, Sight: Sight?,
	Guard: number?, Stands: number, Covers: Strings.Guard, Faces: Vector3, Blocks: number, Caught: number, Rearm: number, Answer: number, Pushed: boolean, Turned: number, Feint: number?, Whole: boolean?, Dark: number, Counted: number?, Hand: number? } -- Whole: his blow is a movement of several cuts, and nothing of theirs stops it
	-- Soon, Until: when his next string begins, if they give him a reason and if they do not; Swept, Walked, Turn: how far round he has gone this way, his last step,
	-- and when he last turned; Home: he is too near the edge and on his way back from it; Meets: they run along the edge, and which way round the lake leads towards them; Round: which way round it he walks before them; Step: his last step there; Squares: since when he has been turning to them to strike; Hunts: since when he has been walking towards them, before his first blow; Room, Roomed, From, Threw: this blow only makes room, and so did the last; when his last opening ends; and when each of them was last thrown; Gait: his own step round them; Health, Stung: his life a tick ago, and when it last fell;
	-- Hit: the last contact of the blow under way; Wary: strings for which a heavy blow does not stop him again; Stopped: how often one has; Pinned, Struck: since when
	-- their blows have held him, and the last moment they did; Reeled: the last stagger counted; Quick: what follows it comes early; Swung, Linked, Free: his cut has begun, has been
	-- asked for the next, is over; Guard: until when it is up; Stands, Covers, Faces: from when, against what, and to where; Blocks, Caught: how many it has stopped, and the last one; Rearm: not up again before
	-- this; Answer: until when he strikes out of it; Pushed: the last one he caught he pushed off; Turned: the heavy he has met; Feint: when he drops the blow he only began
local minds: { [number]: Mind } = {}
local NOTHING = table.freeze({}) :: { [string]: boolean }
local COVERS: { [string]: { [string]: boolean } } = { High = {}, Low = {}, Side = {} }
for _, weapon in Weapons.Weapons :: any do
	for id, move in weapon.Moves do
		if move.Kind == "Light" or move.Kind == "RunningAttack" then COVERS[Strings.guard(id)][id] = true end
	end
end

local function level(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function between(range: { number }): number return range[1] + math.random() * (range[2] - range[1]) end

-- What still waits for its picture or its clip stays out until its name stands in the Workspace attribute AsuraAnselmNew: "Lights", whatever is marked New in
-- Shared.AnselmStrings, "Staff", and "Second": until then today's second form follows this first one.
local function ready(name: string): boolean
	local names = workspace:GetAttribute("AsuraAnselmNew")
	return type(names) == "string" and table.find(string.split(names, " "), name) ~= nil -- the whole word: "TurningStaff" does not bring the staff
end
local function carries(): { [string]: boolean }
	local may = {}
	for name, carry in Strings.Carries do may[name] = not carry.New or ready(name) end
	return may
end
-- phase: nil asks for the fight as a whole (the walk before it, his ring).
function Mind.on(boss: World.BossDef, phase: number?): boolean
	return boss.Id == "GrandmasterShen" and workspace:GetAttribute(Mind.Switch) == true and (phase ~= 2 or ready("Second"))
end
local function lower(id: number)
	Characters.SetGuard(id, false)
	local e = Characters.GetEntity(id)
	if e then e.Model:SetAttribute("AsuraGuardWay", nil) end
end
-- How he holds the glaive while no blow is under way; nil: in both hands, for a blow or his guard. The body shows it by the attribute.
local function hold(id: number, carry: string?)
	local e = Characters.GetEntity(id)
	if e and e.Model:GetAttribute("AsuraGlaiveCarry") ~= carry then e.Model:SetAttribute("AsuraGlaiveCarry", carry) end
end
function Mind.reset(id: number)
	local m = minds[id]
	if not m then return end
	minds[id] = nil
	Lights.clear(id)
	local e = Characters.GetEntity(id)
	if e then e.Fighter.Firm, e.Fighter.ParryCost, e.Fighter.Covers = nil, nil, nil end
	hold(id, nil)
	if e then e.Model:SetAttribute("AsuraBossGait", nil) end
	Characters.Steer(id, false)
	Characters.SetSprint(id, false)
	if m.Guard then lower(id) end
	if m.Act == "Come" then Motion.cancel(id) end -- a flight of his own; a blow's belongs to BossAttackService
	Characters.SetPace(id, 1)
end
-- True while this chooses for him: AIService then only throws the cut he wants (Mind.cut), finishes a broken foe and guards.
-- Between his two forms he has no mind for a moment, and today's rules must not strike for him then.
function Mind.leads(id: number): boolean
	if minds[id] then return true end
	local e = if workspace:GetAttribute(Mind.Switch) == true then Characters.GetEntity(id) else nil
	return e ~= nil and e.Model:GetAttribute("AsuraEncounter") == "GrandmasterShen" and (e.Model:GetAttribute("AsuraBossPhase") ~= 2 or ready("Second"))
end
-- The first time he breaks somebody in his first form he lets them get up again, and walks round them.
function Mind.spares(id: number, prey: any): boolean
	local m = minds[id]
	return m ~= nil and prey.Fighter.State == "StanceBroken" and m.Spared[prey.Id] == prey.Fighter.StateStart
end
function Mind.cut(id: number): Cut?
	local m = minds[id]
	return if m and m.Act == "Cut" and not m.Swung then m.Cut else nil
end

-- Where the middle of the lake is, and how far from it he walks.
local function middle(): (Vector3, number)
	local arena = World.Bosses.GrandmasterShen.Arena
	return Vector3.new(arena.Center.X, arena.Center.Y, arena.Center.Z), math.max(math.min(arena.Size.X, arena.Size.Z) / 2 - HOLD, 20)
end

-- What he sees of whoever he fights, once it has lasted as long as a person needs to see it.
local function watch(m: Mind, e: any, prey: any, now: number): Strings.Reads
	local s = m.Sight
	if not s or s.Id ~= prey.Id then
		s = { Id = prey.Id, From = {}, Swung = -math.huge, Heavy = false, Again = false, Pressed = -math.huge, Pauses = {}, Cuts = {}, Rolled = -math.huge, Rolls = -math.huge } :: Sight
		m.Sight = s
	end
	local f = prey.Fighter
	local away = level(prey.Root.Position - e.Root.Position)
	local d = away.Magnitude
	local speed = level(prey.Root.AssemblyLinearVelocity)
	local centre, holds = middle()
	local out = level(prey.Root.Position - centre)
	local laps = if out.Magnitude > holds then (out.X * speed.Z - out.Z * speed.X) / out.Magnitude else 0 -- studs a second they run along the edge, and which way
	local reads: Strings.Reads = {}
	for what, is in {
		Stands = speed.Magnitude < 2 and (f.State == "Idle" or f.State == "Blocking"),
		Backs = d > 0.1 and speed:Dot(away.Unit) > 8,
		Drinks = f.State == "Recovery" and f.PendingHeal > 0,
		Guards = f.GuardHeld,
		Waits = d < WIDE and speed.Magnitude < 2 and (f.State == "Idle" or f.State == "Blocking"),
		Turned = d > 0.1 and level(prey.Root.CFrame.LookVector):Dot(away.Unit) > 0.2,
		Sides = d > 0.1 and d < WIDE * 1.5 and math.abs(speed:Dot(Vector3.new(away.Z, 0, -away.X).Unit)) > 8,
		Slips = d > 0.1 and d < WIDE * 1.5 and math.abs(laps) <= LAPS and speed:Dot(Vector3.new(away.Z, 0, -away.X).Unit) * m.Side < -8, -- round him against his way
		Laps = math.abs(laps) > LAPS,
		Edge = out.Magnitude > holds,
		Walls = out.Magnitude > holds and d > WIDE,
		Flank = d > 0.1 and level(e.Root.CFrame.LookVector):Dot(away.Unit) < 0.2,
		Close = d < CLOSE,
		Comes = d > 7 and d < WIDE and speed:Dot(away.Unit) < -8,
		Nears = d < WIDE and speed:Dot(away.Unit) < -8 or d < CLOSE and s.From.Nears ~= nil, -- comes, or came and is there: one clock for both. Whoever only stands where his blow ended has not come after him
	} do
		if is then s.From[what] = s.From[what] or now else s.From[what] = nil end
		reads[what] = is and now - s.From[what] >= (NOTICE[what] or SEEN)
	end
	if f.State == "Startup" and f.MoveStart ~= s.Swung then
		local heavy = f.Move ~= nil and f.Move.Kind == "Heavy"
		s.Again = heavy and s.Heavy
		s.Swung, s.Heavy = f.MoveStart, heavy
		if f.Move then
			local last, lands = s.Cuts[#s.Cuts], f.MoveStart + f.Move.Timing.StartupSeconds
			table.insert(s.Cuts, { Id = f.Move.Id, Way = if f.Move.Kind == "Light" or f.Move.Kind == "RunningAttack" then Strings.guard(f.Move.Id) else "None", At = f.MoveStart, Lands = lands, First = not last or lands > last.Lands + APART })
			if #s.Cuts > REMEMBERS then table.remove(s.Cuts, 1) end
		end
	end
	if f.State == "Dashing" and f.StateStart ~= s.Rolled then s.Rolls, s.Rolled = s.Rolled, f.StateStart end
	reads.Rolls = now - s.Rolled >= SEEN and now - s.Rolls <= ROLLS
	if e.Fighter.ActiveHP < m.Health - WOUND then
		m.Stung, m.Braved = now, math.max(m.Braved, now)
		if m.Act == "Roam" and e.Fighter.State ~= "Hitstun" then -- it no longer staggers him: he throws them off with one blow and goes on round them; who comes back at once gets a string
			if m.Roomed then m.Soon = math.min(m.Soon, now + SEEN) else m.From = math.min(m.From, now + SEEN - STICKS) end
		end
	end
	m.Health = e.Fighter.ActiveHP
	-- Any cut of his: in the middle of a movement as well. A light is not his body, and lights keep out of his blows.
	if f.LastDeflectPress < f.DeflectPressedAt and (math.abs(f.DeflectPressedAt - m.Hit) < 0.2 or (m.Act == "Blow" or m.Act == "Cut") and f.DeflectPressedAt >= m.Since) then m.Braved = math.max(m.Braved, f.DeflectPressedAt) end -- a press that has caught something is forgotten
	if f.State == "StanceBroken" and m.Form == 1 and (not m.Spared[prey.Id] or f.StateStart < m.Begun + SPARES) then m.Spared[prey.Id] = f.StateStart end
	m.Meets = if reads.Laps then -math.sign(laps) else nil
	reads.Stung = now - m.Stung <= SWUNG
	reads.Swings = now - s.Swung >= SEEN and now - s.Swung <= SWUNG
	reads.Blocked = now <= m.Answer
	reads.Counted = m.Counted ~= nil
	local press = f.DeflectPressedAt -- LastDeflectPress is forgotten when it catches a blow
	if press > s.Pressed then
		if s.Pressed > 0 then table.insert(s.Pauses, press - s.Pressed) end
		if #s.Pauses > 3 then table.remove(s.Pauses, 1) end
		s.Pressed = press
	end
	local n = #s.Pauses
	reads.Parries = n >= 2 and s.Pauses[n] + s.Pauses[n - 1] <= HABIT.Within and now - s.Pressed >= SEEN and now - s.Pressed <= HABIT.Holds
	if n == 3 then
		local most = math.max(table.unpack(s.Pauses))
		reads.Beat = most <= BEAT and most - math.min(table.unpack(s.Pauses)) <= EVEN and now - s.Pressed >= SEEN and now - s.Pressed <= BEAT * 2
	end
	return reads
end

local function known(s: Sight, now: number): number -- their last cut that he can have seen: begun long enough ago, and landed
	local n = #s.Cuts
	while n > 0 and now < math.max(s.Cuts[n].At + SEEN, s.Cuts[n].Lands) do n -= 1 end
	return n
end
-- The way his shaft has to stand to stop their next cut. He looks back for what came after the same cut before, or, when they come in, for how their
-- strings began: the way he finds twice first. Else the way of their last two cuts, if it was the same. Nil: he cannot tell.
local function expects(s: Sight, now: number): Strings.Guard?
	local n = known(s, now)
	if n == 0 then return nil end
	local last, before = s.Cuts[n], s.Cuts[n - 1]
	local fresh, found = now > last.Lands + APART, nil :: string?
	for j = n, 1, -1 do
		local cut, way = s.Cuts[j], nil :: string?
		if fresh then way = if cut.First then cut.Way else nil
		elseif j < n and cut.Id == last.Id then
			for k = j + 1, n do -- the first that would find the shaft standing
				local on = (s.Cuts[k].Lands - cut.Lands) - (now + GUARD.Ready - last.Lands)
				if on >= 0 then way = if on < GUARD.Lasts - GUARD.Ready then s.Cuts[k].Way else nil; break end
			end
		end
		if way and way == found then break end
		found = found or way
	end
	if not found and not fresh and before and before.Way == last.Way then found = last.Way end
	return if found == "None" then nil else found :: any
end

-- A heavy blow has staggered him: he strikes and walks through the next ones for a while.
local function wary(m: Mind, f: any): boolean
	if m.Wary > 0 or f.State ~= "Hitstun" or f.StateEnd - f.StateStart < Settings.Stun.HitstunHeavy - 1e-6 then return false end
	m.Stopped += 1
	m.Wary = WARY * m.Stopped
	return true
end
-- A new calm may go round them the other way, but only once he has walked a quarter of the ring.
local function around(m: Mind, now: number) m.Side, m.Swept, m.Turn, m.Round = -m.Side, 0, now, nil end
local function other(m: Mind, now: number)
	if m.Swept >= QUARTER and now - m.Turn >= TURNS then around(m, now) end
end
-- They have met his lights and still only get out of the way.
local function avoids(m: Mind, now: number): boolean return m.Dark > 0 and now > m.Braved + TAME end
-- The string is over, or was broken off: the calm begins.
local function rest(m: Mind, e: any, reads: Strings.Reads, now: number, broken: boolean?)
	local past = m.Past
	if m.Blows > 0 then
		for name, n in past.Since do if not m.Room or Strings.Forms[m.Form][name].Throws then past.Since[name] = n + 1 end end -- one blow for room is no string: only the others like it are rested by it
		for name in m.Used do past.Since[name] = 0 end
		past.Way = m.Way
	end
	local f = e.Fighter
	m.Reeled = f.StateStart
	if not wary(m, f) then m.Wary = math.max(m.Wary - 1, 0) end
	local free = now -- a blow of theirs that staggers him in his opening does not end it: neither the calm nor his guard begins before
	if broken and now > m.Hit then
		if m.Act == "Blow" then free = math.max(now, m.Hit + (Strings.Moves[Strings.Forms[m.Form][m.Last].Move :: string].Recovery or OPEN))
		elseif m.Act == "Cut" and m.Swung then free = math.max(now, m.Hit + Weapons.get(f.Weapon).Moves[(m.Cut :: Cut).Swing].Timing.RecoverySeconds) end
	end
	m.Rearm = math.max(m.Rearm, free)
	local calm = CALM[if avoids(m, now) then 2 else m.Form] -- whoever answers nothing gets no more rest than in his second form
	m.Act, m.Since, m.Room, m.Roomed, m.From, m.Dry = "Roam", now, false, m.Room, free, nil
	if m.Sight then m.Sight.From.Waits, m.Sight.From.Nears = nil, nil end -- how long they stand still, and whether they come after him, counts anew in every calm
	m.Round, m.Step = nil, nil
	m.Soon, m.Until = free + calm[1], free + between({ (calm[1] + calm[2]) / 2, calm[2] })
	other(m, now)
	-- His stance almost broken: he sets the shaft down and stands, and leaves nobody's reach for it.
	local may = carries()
	m.Carry = if may.Staff and f.Posture / math.max(Combat.maxPosture(f), 1) >= WINDED and past.Carried.Staff ~= 0 then "Staff" else Strings.carry(reads, past, math.random(), may) or "Shoulder"
	for name in Strings.Carries do past.Carried[name] = if name == m.Carry then 0 else (past.Carried[name] or 3) + 1 end
	m.Used, m.Blows, m.Cut = {}, 0, nil
end

-- What he does not throw now: a blow without its picture yet, and in the first seconds no whirl, which takes whoever does not know him all at once.
local function shut(m: Mind, name: string): boolean
	local blow = Strings.Forms[m.Form][name]
	return blow.New and not ready(name) or m.Gentle and blow.Cut == "WeaponArt" or false
end
-- Those of the choices he can pay for. A cut that is only thrown inside a string needs the swing before it still open (`linked`).
local function able(m: Mind, e: any, list: { any }, linked: boolean): { any }
	local f, some = e.Fighter, {}
	for _, choice in list do
		local blow = Strings.Forms[m.Form][choice.Blow]
		if shut(m, choice.Blow) then continue end
		local move = if blow.Swing then Weapons.get(f.Weapon).Moves[blow.Swing] else nil
		if blow.Swing and (not move or f.Qi < move.QiCost or f.Stamina < Combat.attackStaminaCost(f, move)) then continue end
		if blow.Cut and not blow.Ways and not linked then continue end
		table.insert(some, choice)
	end
	return some
end

local function turned(e: any, prey: any): boolean -- they look away from him now, or will when his sign begins, 0.05 s on: whoever runs past him
	local out, look = level(e.Root.Position - prey.Root.Position), level(prey.Root.CFrame.LookVector)
	if out.Magnitude <= 0.1 then return false end
	local goes = level(prey.Root.AssemblyLinearVelocity) * 0.05
	return look:Dot(out.Unit) < BLIND or look:Dot((out - goes + out.Unit * goes:Dot(out.Unit)).Unit) < BLIND
end
local function throw(id: number, m: Mind, name: string, prey: any, allowed: { [number]: boolean }, reads: Strings.Reads, now: number): boolean
	local blow = Strings.Forms[m.Form][name]
	m.Last, m.Used[name], m.Blows = name, true, m.Blows + 1
	if not m.Room then m.Counted = nil end
	m.Past.Fast = if blow.Great then 0 else m.Past.Fast + 1
	for _, way in blow.Comes do table.insert(m.Past.Lately, way) end
	while #m.Past.Lately > LATELY do table.remove(m.Past.Lately, 1) end
	hold(id, nil)
	m.Hand = nil
	m.Answer = 0
	m.Quick = if reads.Beat then not m.Quick else math.random() < 0.5 -- whoever parries by a beat never gets the same pause twice
	m.Since, m.Swung, m.Linked, m.Free = now, false, false, nil
	local blind = m.Blows == 1 and m.Way == "Behind" or turned(Characters.GetEntity(id), prey)
	if blow.Cut then
		m.Act, m.Cut = "Cut", { Action = blow.Cut :: any, Swing = blow.Swing :: string, Lead = if blind then UNSEEN elseif m.Blows == 1 and blow.Run then JAB else nil, Run = blow.Run }
		return false
	end
	local move = table.clone(Strings.Moves[blow.Move :: string])
	if blind then move.Windup = math.max(move.Windup, UNSEEN) end
	-- A parry costs him two and a half times a row's Posture: at the full value the four cuts of the Flowing Glaive, all parried, broke his whole
	-- stance. So a blow of several cuts, all parried, costs him what a single one does; what it does to their guard stays.
	-- Several cuts are one movement: whoever a cut in the middle strikes can still answer the next, a dodge is paid back once, and nothing of theirs
	-- stops him before the last one. (BossAttackService.) The cuts of a row with Cuts each have a price of their own.
	move.Whole = move.Cuts ~= nil or Rules.pulseCount(move) > 1 or nil
	Characters.GetEntity(id).Fighter.ParryCost = if move.Cuts then 1 else 1 / Rules.pulseCount(move)
	local late = Characters.Now(true) - now -- while the server makes a stall good, his blow is warned from the players' clock
	if not move.Recovery then move.Hold = late + move.Windup + OPEN end
	m.Act = "Blow"
	Attacks.start(id, move, prey.Id, allowed, now)
	m.Whole = move.Whole == true
	m.Hit = if m.Whole then Attacks.lastImpact(id, true) or now else now + late + move.Windup + Rules.pulseOffset(move, Rules.pulseCount(move) - 1)
	return true
end

local function flight(how: any, studs: number): number return how.Crouch + math.max(how.Least, math.min(studs / how.Speed, how.Most)) end
-- Where a way in sets him down, or nil when the edge of the lake is in the way.
local function lands(id: number, m: Mind, e: any, prey: any, way: string): Vector3?
	local w = Strings.Ways[way]
	local at, foe = e.Root.Position, prey.Root.Position
	local out = level(at - foe)
	if way == "Ahead" then -- where they will be when he gets there, and a little further on their way
		local going = level(prey.Root.AssemblyLinearVelocity)
		local centre, holds = middle()
		local rim = level(foe - centre)
		local on = if rim.Magnitude > holds then -rim.Unit elseif going.Magnitude > 2 then going.Unit else out.Unit -- beside their way and further in, if they keep to the edge
		local to = Vector3.new(foe.X, at.Y, foe.Z) + going * (flight(STEP, out.Magnitude) + MEETS)
		to += on * (w.Lands :: number)
		local from, most = level(to - centre), math.max(holds + SLACK, rim.Magnitude - w.Lands :: number) -- they turn along the edge while he flies: never out past them
		if from.Magnitude > most then to -= from.Unit * (from.Magnitude - most) end
		return Motion.clamp(id, to)
	end
	local from = math.atan2(out.Z, out.X)
	foe += level(prey.Root.AssemblyLinearVelocity) * flight(OVER, out.Magnitude) -- they walk on while he is in the air
	local centre, holds = middle()
	local most = math.max(holds + SLACK, math.min(level(at - centre).Magnitude, level(prey.Root.Position - centre).Magnitude)) -- not over them to the edge: there he would be the one with his back to it
	for _, side in { m.Side, -m.Side } do
		local angle = from + side * math.rad(155)
		local to = Vector3.new(foe.X, at.Y, foe.Z) + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (w.Lands :: number)
		local held = Motion.clamp(id, to)
		if level(held - to).Magnitude < 3 and level(held - centre).Magnitude <= most then return held end
	end
	return nil
end
local function come(id: number, m: Mind, e: any, prey: any, to: Vector3, now: number)
	local over = m.Way == "Behind"
	local how = if over then OVER else STEP
	local time = flight(how, level(to - e.Root.Position).Magnitude)
	m.Act, m.Since, m.Until = "Come", now, now + time
	Characters.SetGuard(id, false)
	Motion.begin(id, "Lunge", to, now, m.Until, if over then OVER.Height[m.Form] else STEP.Height, level(prey.Root.Position - to), now + how.Crouch)
	Motion.plant(id, level(e.Root.CFrame.LookVector))
end

local function stand(id: number, foe: Vector3) Characters.StopMoving(id); Characters.Face(id, foe) end

-- Where he walks for the sake of the place and not of them, back from the edge or before somebody who keeps to it, he goes sideways and never turns his back:
-- a slanting line, his chest at most SLANT off them. want: where to; least: how far aside of straight at them at least. Returns the way, and where his chest
-- points. If that line leads past their other side he takes the other foot; if he may not turn yet, he goes on as he went.
local function slant(m: Mind, them: Vector3, want: Vector3, least: number, may: boolean, now: number): (Vector3, Vector3)
	local aside = Vector3.new(them.Z, 0, -them.X) * m.Side -- the way his feet go round them
	local angle = math.atan2(want:Dot(aside), want:Dot(them))
	if angle < -INTO and angle > SLANT / 2 - math.pi then -- straight behind him either foot will do
		if may then
			m.Side, m.Swept, m.Turn = -m.Side, 0, now
			aside, angle = -aside, -angle
		else
			local on = m.Step or want
			angle = math.atan2(on:Dot(aside), on:Dot(them))
			if angle < 0 then angle = if angle < (least + SLANT - 1.5 * math.pi) / 2 then math.pi else least end -- as near to it as this foot can go
		end
	end
	angle = math.max(math.abs(angle), least)
	local off = math.clamp((angle - math.pi / 2) / 2, 0, SLANT)
	local on = math.min(angle, off + math.pi / 2)
	local step = them * math.cos(on) + aside * math.sin(on)
	m.Step = them * math.cos(angle) + aside * math.sin(angle) -- where to, not the step itself: read again next time, that would bend aside more and more
	return step, them * math.cos(off) + aside * math.sin(off)
end
-- One step of the calm: round them and in, his eyes on them; or, when the fight has drifted to the edge, slowly back from it; or round his own ring, to and fro
-- before whoever keeps to the edge, and against whoever runs along it: after them he would only be left behind.
local function roam(id: number, m: Mind, e: any, prey: any, d: number, now: number)
	local at, foe = e.Root.Position, prey.Root.Position
	local centre, holds = middle()
	centre = Vector3.new(centre.X, at.Y, centre.Z)
	local walk = STALK[m.Form]
	local may, since = m.Walked < m.Since - STRIDE or now - m.Turn >= TURNS, math.min(now - m.Walked, 0.1) -- his first step after a blow is free, then he turns no more often than that: a calm that begins while he already walks goes on as he went
	m.Walked = now
	Characters.SetPace(id, walk.Pace / (WALK * math.max(Combat.speedMultiplier(e.Fighter), 0.1))) -- as even as his clips: neither the glaive's weight nor his guard slows him
	local carry = if m.Guard or m.Act ~= "Roam" then nil else m.Carry
	m.Hand = if carry ~= "Beads" then nil else m.Hand or now -- since when his hand is on its way to the beads, or there
	hold(id, carry)
	local them, look = level(foe - at), level(e.Root.CFrame.LookVector)
	them = if them.Magnitude > 0.1 then them.Unit elseif look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local from, out = level(at - centre), level(foe - centre).Magnitude
	local ring = math.min(holds, out - walk.Ring) -- so far from the middle he walks before somebody near the edge: never nearer to them than round anybody
	local before = out > holds - walk.Ring and from.Magnitude > ring - PULL / 2
	local way, chest
	if m.Home or m.Meets or before then
		local rim = if from.Magnitude > 0.1 then from.Unit else -them
		local want = -rim
		if m.Meets or before and not m.Home then
			local round = Vector3.new(-rim.Z, 0, rim.X)
			local old = m.Round or (if Vector3.new(them.Z, 0, -them.X):Dot(round) * m.Side < 0 then -1 else 1)
			local new = m.Meets or (if d > out - ring + PACES and round:Dot(them) * old < 0 then -old else old)
			m.Round = if may then new else old
			if m.Round ~= old then m.Turn = now end
			want = round * m.Round + rim * math.clamp((ring - from.Magnitude) / PULL, -1, 1)
		end
		way, chest = slant(m, them, want, math.max(INTO, math.acos(math.clamp((d - walk.Ring) / 4, -0.4, 1))), may, now)
	elseif m.Last ~= "" and Strings.Carries[m.Carry].Still and now < m.Since + walk.Halts and d > CLOSE and d <= WIDE and not m.Guard then
		stand(id, foe) -- a form begins with a step; and nobody at his chest is answered by standing
		return
	else
		local inwards = if m.Hunts then 1 elseif d > WIDE then walk.Inwards else math.clamp((d - walk.Ring) / 4, 0, walk.Closes)
		local along = math.sqrt(1 - inwards * inwards)
		way, chest = Vector3.new(them.Z, 0, -them.X) * m.Side * along + them * inwards, them
		m.Round, m.Step = nil, nil
		m.Swept += along * walk.Pace * since / math.max(d, walk.Ring)
	end
	local to, most = from + way * 6, math.max(from.Magnitude, holds + SLACK) -- never further out than he is, but for the step it takes to get by them
	if to.Magnitude > most then to = to.Unit * most end
	if level(to - from).Magnitude <= 0.5 then -- no room to pass between them and the edge: he goes round the other way
		if m.Round and may then m.Side, m.Round, m.Turn, m.Swept = -m.Side, -m.Round, now, 0 end
		stand(id, foe)
		return
	end
	if not m.Guard and not m.Hunts then m.Gait = if m.Side > 0 then "StalkLeft" else "StalkRight" end
	Characters.MoveTo(id, centre + to)
	Characters.Face(id, at + chest * 20)
end

-- His guard, while he walks. True as long as it is up. Never while a blow of his own runs out: that is their turn.
local function defend(id: number, m: Mind, e: any, prey: any, reads: Strings.Reads, d: number, now: number): boolean
	local f, s = e.Fighter, m.Sight
	if prey and s and s.Again and m.Turned ~= s.Swung and prey.Fighter.State == "Startup" and prey.Fighter.MoveStart == s.Swung and f.State == "Idle" then
		local press = s.Swung + (prey.Fighter.Move :: any).Timing.StartupSeconds - f.DeflectWindow / 2
		if now >= press then
			m.Turned = s.Swung
			if press - s.Swung >= SEEN - 0.02 and d <= (prey.Fighter.Move :: any).Reach + 4 then Characters.PushIntent(id, "Deflect") end
		end
	end
	if m.Guard then
		if f.State == "Blockstun" and f.StateStart ~= m.Caught then m.Caught, m.Blocks = f.StateStart, m.Blocks + 1 end
		if f.State ~= "Blocking" and m.Stands == math.huge then Characters.SetGuard(id, true) end
		if f.State == "Blocking" and m.Stands == math.huge then
			m.Guard, m.Stands = now + GUARD.Lasts, now + GUARD.Ready
			e.Model:SetAttribute("AsuraGuardWay", m.Covers) -- which of the three clips
		end
		local good = f.Posture / math.max(Combat.maxPosture(f), 1) < GUARD.Good
		local coming = f.State == "Hitstun" and m.Stands == math.huge -- he is still reeling from the cut before
		local up = (f.State == "Blocking" or coming) and prey ~= nil and now < m.Guard :: number and m.Blocks < (if good then 2 else 1)
		if up or f.State == "Blockstun" then return true end
		lower(id)
		m.Guard, m.Rearm = nil, now + GUARD.Again
		if m.Blocks > 0 then
			m.Pushed = not m.Pushed and prey ~= nil and d < RING
			if not m.Pushed then
				m.Soon, m.Until, m.Answer = now, now, now + GUARD.Answer
			elseif prey then
				local off = level(prey.Root.Position - e.Root.Position)
				Attacks.push(prey, if off.Magnitude > 0.1 then off.Unit else level(e.Root.CFrame.LookVector).Unit, OFF, THROW)
				Characters.Cue("BossShove", id, { boss = "GrandmasterShen", target = prey.Id, at = now, way = m.Covers })
			end
		end
		return true
	end
	if not prey or not s or now < m.Rearm or f.State ~= "Idle" and f.State ~= "Hitstun" or f.Posture / math.max(Combat.maxPosture(f), 1) >= WINDED then return false end
	local last = s.Cuts[known(s, now)] -- never the cut they are only beginning: that would be an answer to their key
	local way = if last and now <= last.Lands + APART and d < RING or reads.Comes and now < m.Until and not m.Home then expects(s, now) else nil
	if not way then return false end
	m.Guard, m.Stands, m.Covers, m.Faces, m.Blocks = now + GUARD.Lasts, math.huge, way, prey.Root.Position, 0
	Characters.SetGuard(id, true)
	return true
end

local function think(id: number, m: Mind, e: any, prey: any, allowed: { [number]: boolean }?, now: number, waits: boolean?): boolean
	local f, dry = e.Fighter, m.Dry
	m.Dry = nil -- only a think that comes as far as his choice says it again
	local there = prey ~= nil and allowed ~= nil and allowed[prey.Id] == true and prey.Model.Parent ~= nil and prey.Fighter.State ~= "KO"
	local reads = if prey then watch(m, e, prey, now) else {}
	local d = if prey then level(prey.Root.Position - e.Root.Position).Magnitude else 0
	local function follow(linked: boolean): any?
		if not there or m.Blows >= m.Longest or prey.Fighter.State == "StanceBroken" then return nil end -- broken they can answer nothing: he finishes them, and no string goes on
		return Strings.pick(able(m, e, Strings.follows(m.Form, m.Last, m.Used, d, reads, m.Past, m.Longest - m.Blows), linked), math.random())
	end

	local phantom = if prey then prey.Model:GetAttribute("PhantomUntil") else nil
	local decoy = not waits and type(phantom) == "number" and now < phantom -- before the fight nobody would send him after it
	Characters.Steer(id, there and not decoy) -- his eyes stay on them whatever way he walks
	if there and m.Hunts and not waits then
		local near = false
		for one in allowed :: any do
			local other = Characters.GetEntity(one)
			near = near or other ~= nil and other.Fighter.State ~= "KO" and level(other.Root.Position - e.Root.Position).Magnitude <= NEARS
		end
		if near or reads.Stung or now >= m.Hunts + HUNTS or (World.Bosses.GrandmasterShen.Arena :: any).Radius then -- the round ring's own gate has counted already
			m.Begun, m.Braved = now, now + SETTLES
			m.Hunts, m.Soon, m.Until = nil, now, now + (if near and not reads.Stung then 1 else SEEN)
			e.Model:SetAttribute("AsuraBossRoused", true)
			Characters.Cue("BossRoused", id, { boss = "GrandmasterShen" }) -- the health bar appears (InterfaceController)
		end
	end
	if there and not m.Hunts then
		local centre, holds = middle()
		if m.Act == "Roam" and reads.Edge and m.Hit > 0 and m.Soon < m.Until then m.Until = math.clamp(m.Hit + LONG[m.Form], m.Soon, m.Until) end -- not while he shows a new hold: then the two are one
		m.Home = level(e.Root.Position - centre).Magnitude > holds + (if m.Home then 0 else SLACK)
	end

	if m.Act == "Blow" then
		local busy = Attacks.step(id, now)
		if m.Whole then m.Hit = Attacks.lastImpact(id, true) or m.Hit end -- he has chosen how it ends
		if f.State == "Idle" and now >= m.Hit + (if m.Quick then EARLY else LATE) then
			local next = follow(false)
			if next and (Attacks.runOn(id) or not busy) then return throw(id, m, next.Blow, prey, allowed :: any, reads, now) end
		end
		if busy then return true end
		rest(m, e, reads, now, f.State ~= "Idle")
	elseif Attacks.step(id, now) then
		if not m.Feint or now < m.Feint and there then return true end
		Attacks.cancel(id)
	end
	if m.Feint and now > m.Feint + SHIFT then m.Feint = nil end -- they got away from it: his lights would wait for ever for the blow that was to follow

	if m.Act == "Cut" then
		if not m.Swung then
			if f.State == "Startup" and f.Move and f.Move.Id == (m.Cut :: Cut).Swing then
				m.Swung, m.Hit = true, f.MoveStart + f.Move.Timing.StartupSeconds
			elseif not there or now > m.Since + PATIENCE or f.State == "Idle" and not Strings.Forms[m.Form][m.Last].Ways or f.State ~= "Idle" and f.State ~= "Recovery" and f.State ~= "Blocking" and f.State ~= "Blockstun" and f.State ~= "Deflecting" then
				rest(m, e, reads, now, true)
			else
				if (m.Cut :: Cut).Action == "Light" and not (m.Cut :: Cut).Run and d > 7 then -- he walks in while he warns, and stands to strike
					Characters.SetPace(id, LUNGE[m.Form] / WALK)
					Characters.MoveTo(id, Vector3.new(prey.Root.Position.X, e.Root.Position.Y, prey.Root.Position.Z))
				else Characters.StopMoving(id) end
				Characters.Face(id, prey.Root.Position + level(prey.Root.AssemblyLinearVelocity) * Settings.Tracking.AimLeadSeconds)
			end
			return false
		end
		if f.State == "Startup" or f.State == "Active" then
			if prey and f.State == "Startup" then Characters.Face(id, prey.Root.Position) end
			return false
		end
		if f.State == "Recovery" or f.State == "Blockstun" then -- a cut they turned aside costs him his stance and this moment, not the string
			if not m.Linked and Combat.comboWindowOpen(f, now + 1 / 60) then -- a tick before it opens: later in it the cut would come too late
				m.Linked = true
				local next = follow(true)
				if next and Strings.Forms[m.Form][next.Blow].Cut == "Light" and not turned(e, prey) then return throw(id, m, next.Blow, prey, allowed :: any, reads, now) end
			end
			return false
		end
		if f.State == "Idle" or f.State == "Blocking" or f.State == "Deflecting" then
			local free = m.Free or now
			m.Free = free
			local next = if f.State ~= "Idle" or now < free + (if m.Quick then 0 else PAUSE) then nil else follow(false)
			if next then return throw(id, m, next.Blow, prey, allowed :: any, reads, now) end
			if now < free + (if Strings.Forms[m.Form][m.Last].Ends then STANDS else PAUSE) then
				if there and f.State == "Idle" and now >= free + PAUSE then -- nothing follows: he walks out of it, open still
					other(m, now)
					roam(id, m, e, prey, d, now)
				else Characters.StopMoving(id) end
				return true
			end
		end
		rest(m, e, reads, now, f.State == "Hitstun")
		return false
	end

	if m.Act == "Roam" and not m.Hunts and defend(id, m, e, if there then prey else nil, reads, d, now) then
		if there and f.State == "Blocking" then -- behind the shaft too he keeps going round them
			roam(id, m, e, prey, d, now)
			Characters.Face(id, m.Faces)
		end
		return false
	end
	if not there or f.State ~= "Idle" then
		if m.Act == "Come" then
			Motion.cancel(id)
			rest(m, e, reads, now, true)
		end
		if not there then Characters.SetPace(id, 1) end
		return false
	end
	if m.Act == "Come" then
		Characters.StopMoving(id)
		Motion.step(id, now)
		if now < m.Until then return true end
		Motion.cancel(id)
		local first = Strings.Forms[m.Form][m.First]
		local cuts = first.Move and not first.Great and Strings.Moves[first.Move].Cuts
		if d > first.To + (if cuts then 0 else SHORT) then -- they got away: he strikes all the same, and that is all
			m.Longest = 1
			if cuts then -- but no movement of several cuts into the air: something that reaches them
				for _, choice in able(m, e, Strings.openings(m.Form, d, reads, m.Past, nil, nil, true, function(name) return shut(m, name) end), false) do
					if choice.Way == "Front" then m.First = choice.Blow; break end
				end
			end
		end
		return throw(id, m, m.First, prey, allowed :: any, reads, now)
	end
	if decoy then Characters.SetPace(id, 1); return false end -- AIService sends him after the decoy
	if prey.Fighter.State == "StanceBroken" and not Mind.spares(id, prey) then -- and lets him finish whoever is broken
		Characters.SetPace(id, 1)
		Characters.Face(id, prey.Root.Position)
		if d > 4 then Characters.MoveTo(id, Vector3.new(prey.Root.Position.X, e.Root.Position.Y, prey.Root.Position.Z)) else Characters.StopMoving(id) end
		return false
	end
	-- Never before his first string; near them never twice running with the beads in his hand, and not while he leans on the shaft.
	local counts = m.Carry == "Beads" or m.Past.Carried.Beads ~= 1 and (m.Carry ~= "Staff" or e.Fighter.Posture / math.max(Combat.maxPosture(e.Fighter), 1) < WINDED)
	local tame = avoids(m, now)
	local came = m.Hit > math.max(m.Dark, 0)
	local enough = (m.Counted or 0) >= ROW and Lights.awake(id) == 0 and not (dry and now > dry + SEEN) -- his great blow comes now, unless nothing of his reaches them
	if ready("Lights") and there and not m.Hunts and not enough and now >= m.Lets and (came or tame) and (counts or d > WIDE or tame) then -- after each count comes a blow of his own; but none while they keep away and answer nothing: count follows count
		if Lights.awake(id) > 0 then m.Dark = now
		elseif now >= math.max(m.Dark, Lights.last(id)) + (if tame or d > WIDE or reads.Backs or reads.Walls or reads.Laps then SOONER else DARK) then
			local life, from = f.ActiveHP / f.MaxHP, math.max(now, (m.Hand or now) + HAND)
			Lights.count(id, prey.Id, math.min((if life > 2 / 3 then BEADS[1] elseif life > 1 / 3 then BEADS[2] else BEADS[3]) + (if tame then MORE else 0), BEADS[3]), from)
			m.Counted, m.Carry, m.Past.Carried.Beads = (m.Counted or 0) + 1, "Beads", 0 -- one hand counts them
			m.Soon, m.Until = math.max(m.Soon, from + SHIFT), math.max(m.Until, from + SHIFT)
		end
	end
	local after = m.Home and now >= m.From + SEEN and reads.Nears -- whoever comes after him on his way back walks into one blow, each time they come
	local reason = reads.Swings or reads.Stung or not reads.Edge and (reads.Turned or reads.Waits)
	local lets = now >= m.Lets and prey.Fighter.State ~= "StanceBroken" and now >= Lights.last(id) + APART_LIGHTS - SIGN -- a scene has just let them go, or a light leaps at them: he only walks
	local hunt = d > WIDE and Lights.awake(id) > 0 -- far off the lights hunt for him, and he only walks
	local due = lets and not m.Hunts and not hunt and (reads.Drinks or enough or now >= m.Soon and reason or now >= m.Until)
	local room = lets and not due and not m.Hunts and (after or not m.Roomed and (reads.Close or reads.Stung) and now >= m.From + STICKS)
	if not due and reads.Slips and not m.Home and now - m.Turn >= TURNS then around(m, now) end -- they get out on the open side: he shuts it
	m.Dry = if due then dry or now else nil
	m.Squares = if (due or room) and (m.Home or m.Round) and level(e.Root.CFrame.LookVector):Dot(level(prey.Root.Position - e.Root.Position)) < SQUARE * d then m.Squares or now else nil
	if m.Squares and now < m.Squares + TURNING then
		stand(id, prey.Root.Position)
		return false
	end
	if due or room then
		local to: { [string]: Vector3? } = {}
		for way in Strings.Ways do to[way] = if way == "Front" then e.Root.Position else lands(id, m, e, prey, way) end
		local single = room or reads.Backs and reads.Turned or reads.Walls or reads.Laps and d > WIDE -- one blow, and on with his way; nearer it is a fight like any other
		local list = {}
		local function from(carry: string?)
			for _, choice in able(m, e, Strings.openings(m.Form, d, reads, m.Past, carry, room and (reads.Close or reads.Stung), single, function(name) return shut(m, name) end), false) do
				if to[choice.Way] then table.insert(list, choice) end
			end
		end
		from(if reads.Blocked then nil else m.Carry)
		local late = reads.Edge and m.Hit > 0 and now >= m.Hit + LONG[m.Form] + SHIFT -- they hug the wall and have been left alone long enough: he shows no second hold
		if #list == 0 and not reads.Blocked and not reads.Drinks and not after and not late then -- nothing he could begin so reaches them from here: he takes it another way, for them to see, and strikes out of that
			local others, may = {}, carries()
			for name in Strings.Carries do
				from(name)
				others[name] = #list > 0 and may[name]
				table.clear(list)
			end
			local carry = Strings.carry(reads, m.Past, math.random(), others)
			if carry then
				m.Carry, m.Past.Carried[carry] = carry, 0
				m.From = now + SHIFT - STICKS
				if due then m.Soon, m.Until = now + SHIFT, now + SHIFT end
				roam(id, m, e, prey, d, now)
				return false
			end
		end
		if #list == 0 then from(nil) end -- in both hands
		local opening = Strings.pick(list, math.random())
		if opening then
			local range = if m.Gentle then EASY else LENGTH[m.Form]
			m.Way, m.First, m.Room = opening.Way, opening.Blow, room
			m.Longest = if single then 1 else range[1] + math.floor(math.random() * (range[2] - range[1] + 1)) + (if tame then 2 else 0)
			local mix = World.Bosses.GrandmasterShen.Phases[m.Form].MixUp
			if m.Way == "Front" and mix and not room and not reads.Edge and not m.Home and not m.Feint and not reads.Blocked and not reads.Drinks and Attacks.lastImpact(id) == nil and Rules.mixChoice(mix, false, math.random()) == "Feint" then
				m.Feint = now + Rules.FeintMoves.Feint.Contact -- he begins a blow, drops it, and the real one comes with its whole warning
				Attacks.feint(id, "Feint", now)
				return true
			end
			m.Feint = nil
			if Strings.Forms[m.Form][m.First].Needs == "Counted" then Lights.hush(id) end
			if m.Way == "Front" then return throw(id, m, m.First, prey, allowed :: any, reads, now) end
			come(id, m, e, prey, to[m.Way] :: Vector3, now)
			return true
		end
	end
	roam(id, m, e, prey, d, now)
	if not due and now >= m.Since + SPEAKS and now >= m.Spoke + GAP and Attacks.lastImpact(id) == nil then
		m.Spoke = now
		Characters.Cue("BossTaunt", id, { boss = "GrandmasterShen", phase = m.Form })
	end
	return false
end

-- The last blow of a string throws whoever it struck, through their guard too, back off him: there is water between them again. A blow that only makes
-- room does so even when it is parried: they slide back unhurt, and it costs him what every parry does.
local function shove(m: Mind, e: any, allowed: { [number]: boolean }, now: number)
	local blow = Strings.Forms[m.Form][m.Last]
	if not blow or not blow.Throws or m.Blows < m.Longest or now < m.Hit - 0.05 or now > m.Hit + FEELS then return end
	for one in allowed do
		local them = Characters.GetEntity(one)
		local f = if them then them.Fighter else nil
		if not f then continue end
		local parried = m.Room and f.LastDeflectPress < f.DeflectPressedAt and f.DeflectPressedAt > m.Hit - 0.3 -- a press that has caught something is forgotten
		local since = if parried then f.DeflectPressedAt else f.StateStart
		if not parried and (f.State ~= "Hitstun" and f.State ~= "Blockstun" and f.State ~= "GuardBroken" or since < m.Hit - 0.05) or m.Threw[one] == since then continue end
		m.Threw[one] = since
		local off = level(them.Root.Position - e.Root.Position)
		Attacks.push(them, if off.Magnitude > 0.1 then off.Unit else level(e.Root.CFrame.LookVector).Unit, if parried then OFF else blow.Throws, THROW)
	end
end

-- True while a blow or a leap of his runs; false while he walks, or wants a cut of the glaive. waits: the fight has not begun (AIService.StalkBoss), he
-- only comes nearer.
function Mind.step(id: number, phase: number, targetId: number, allowed: { [number]: boolean }?, now: number, waits: boolean?): boolean
	local e = Characters.GetEntity(id)
	if not e then return false end
	local m = minds[id]
	if not m or m.Form ~= phase then -- a change of form begins with a new mind, and its wave lands first
		Lights.clear(id)
		lower(id) -- today's own rules may have raised it a moment before the switch went on
		local carry = "Shoulder" -- as his two scenes leave him
		local scene = if phase > 1 then Handoff.window(World.Bosses.GrandmasterShen.Id) else nil
		m = { Act = "Roam", Lets = if scene then scene.Ends + FIRST - SIGN else now, Dark = -math.huge, Hunts = if phase == 1 and not e.Model:GetAttribute("AsuraBossRoused") then now else nil, Since = now, Soon = now + 1, Until = now + CALM[phase][2], Form = phase, Side = if math.random() < 0.5 then 1 else -1, Swept = 0, Walked = now, Turn = now, Home = false, Room = false, Roomed = false, From = now, Threw = {}, Health = 0, Stung = -math.huge, Braved = now, Begun = now, Spared = {}, Spoke = now,
			Past = { Since = {}, Fast = 0, Lately = {}, Carried = { [carry] = 0 } }, Carry = carry, Way = "Front", First = "", Last = "", Used = {}, Blows = 0, Longest = 0, Hit = 0, Wary = 0, Stopped = 0, Pinned = 0, Struck = 0, Reeled = 0, Quick = false, Swung = false, Linked = false, Stands = 0, Covers = "Side", Faces = e.Root.Position, Blocks = 0, Caught = 0, Rearm = 0, Answer = 0, Pushed = false, Turned = 0 } :: Mind
		minds[id] = m
	end
	m.Gait, m.Gentle = nil, m.Form == 1 and now < m.Begun + GENTLE
	-- A light leaps only in his calm, never within APART of a blow of his own, and never so that he would have to wait for it; but if his blow is due and
	-- nothing he has reaches them (Dry), it is the light's turn. After whoever is tame they go first, until his own has waited LONG.
	local hunted = Characters.GetEntity(targetId)
	local far = hunted ~= nil and level(hunted.Root.Position - e.Root.Position).Magnitude > WIDE -- there he only walks while they are awake (hunt)
	Lights.step(id, e, now, function(at: number): boolean
		return m.Act == "Roam" and not m.Feint and now >= m.Lets and e.Fighter.State ~= "StanceBroken" and at >= math.max(m.Hit, Attacks.lastImpact(id) or 0) + APART_LIGHTS and (far or at + APART_LIGHTS - SIGN <= m.Until or m.Dry ~= nil and now > m.Dry + SEEN or avoids(m, now) and now < m.Since + LONG[m.Form])
	end)
	-- A count ends as the blow it was for lands, or at once if he was stopped before that.
	if m.Counted then -- that blow has yet to come
	elseif m.Act == "Roam" then if m.Since < m.Hit then Lights.over(id, m.Since) end
	elseif (m.Act == "Blow" or m.Swung) and now >= m.Hit then Lights.over(id, m.Hit) end
	if m.Swung or not m.Cut or not m.Cut.Run then Characters.SetSprint(id, false) end -- his running thrust sprints for one tick only
	local busy = think(id, m, e, Characters.GetEntity(targetId), allowed, now, waits)
	if allowed then shove(m, e, allowed, now) end
	if e.Model:GetAttribute("AsuraBossGait") ~= m.Gait then e.Model:SetAttribute("AsuraBossGait", m.Gait) end
	-- In the calm, on his way in and until the last blow of his string has landed a light cut does not stop him, or whoever cuts on and on would hold him where
	-- he is. A heavy one does, and then not again for a while.
	if e.Fighter.State == "Hitstun" then
		if now > m.Struck + PINNED / 2 then m.Pinned = now end
		m.Struck = now
		if m.Act == "Roam" then -- the calm counts from the last clash
			local f = e.Fighter
			if f.StateStart ~= m.Reeled then
				m.Reeled = f.StateStart
				wary(m, f)
			end
			if now < m.Pinned + PINNED then m.Soon, m.Until = math.max(m.Soon, now + CALM[phase][1]), math.max(m.Until, now + (CALM[phase][1] + CALM[phase][2]) / 2) end
		end
	end
	local more = m.Blows < m.Longest
	local calm = Characters.GetEntity(targetId) ~= nil and m.Act == "Roam" and e.Fighter.State ~= "Hitstun" and now > m.Struck + PINNED / 2 and now >= m.Since + OPENS
	local firm = calm or m.Guard ~= nil or m.Act == "Come" or now <= m.Struck + PINNED / 2 and now >= m.Pinned + PINNED -- held long enough: he strikes his way out
	if m.Act == "Blow" then
		local doubts = now < m.Hit and Strings.Forms[m.Form][m.Last].Doubt == true
		firm = firm or not doubts and now < m.Hit + (if more then LATE + 0.05 else 0)
	elseif m.Act == "Cut" then
		firm = firm or not m.Swung or e.Fighter.State == "Startup" or more
	end
	e.Fighter.Covers = if m.Guard and now >= m.Stands and now < m.Guard then COVERS[m.Covers] else NOTHING
	e.Fighter.Firm = if not firm then nil elseif m.Wary > 0 or m.Act == "Blow" and now < m.Hit and (m.Whole or not Strings.Forms[m.Form][m.Last].Doubt) then Settings.Poise.HeavyThreshold else Settings.Poise.LightThreshold
	return busy
end
return Mind
