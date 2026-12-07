--!nonstrict
-- Unmapped Studio-only probe for the three combat answers (deflect, dodge, strike). Insert into
-- ServerScriptService during Play (never save); answers ServerStorage.StylesQA:Invoke(op, ...).
-- Evidence types: placement, weapon, heal and KO protection are a seeded Studio diagnostic. The player's
-- Deflect, Dash and Light go through the real CharacterService intent path at exact offsets from a live
-- enemy's windup (server-timed, so also seeded, and with no network delay). The enemy's attacks, guards and
-- deflects are the game's own AI. Reads authoritative state only; changes no rule.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local Characters = require(SSS.AsurasPath.Services.CharacterService)

local log, count = {}, 0
Characters.Subscribe(function(event)
	count += 1
	log[count] = { t = Characters.Now(), k = event.Kind, s = event.Source, g = event.Target, v = event.Value }
	log[count - 1200] = nil
end)

local function own()
	local p = Players:GetPlayers()[1]
	return p and Characters.GetEntity(p.UserId)
end

local protect = false
task.spawn(function()
	while true do
		local me = own()
		if me and protect then me.Fighter.KOProtected = true end
		task.wait(0.2)
	end
end)

local function refill(e)
	local f = e.Fighter
	if f.State == "KO" then return end
	f.ActiveHP, f.RecoverableHP, f.PermanentDeficit, f.Posture, f.Stamina = f.MaxHP, 0, 0, 0, f.MaxStamina
end

-- First event after `from` (a log index) and at or after `since` whose kind, source and target fit.
local ANSWER = { Hit = true, CounterHit = true, Armored = true, Block = true, GuardBreak = true, DeflectSpark = true, Evade = true, KO = true }
local function first(from: number, since: number, attacker: number, defender: number): (string, number)
	for i = from + 1, count do
		local r = log[i]
		if r and r.t >= since - 1e-3 and ANSWER[r.k] then
			-- DeflectSpark and Evade are emitted by the defender; the rest by the attacker.
			local mine = if r.k == "DeflectSpark" or r.k == "Evade" then r.s == defender and r.g == attacker else r.s == attacker and r.g == defender
			if mine then return r.k, r.v end
		end
	end
	return "None", 0
end

local ops = {}

function ops.info()
	local e = own()
	if not e then return "no player" end
	local out = { string.format("player %d %s at (%.1f,%.1f,%.1f) %s", e.Id, e.Fighter.Weapon, e.Root.Position.X, e.Root.Position.Y, e.Root.Position.Z, e.Fighter.State) }
	for id, other in Characters.Entities() do
		if other.Kind == "Enemy" and other.Root.Parent and (other.Root.Position - e.Root.Position).Magnitude < 90 then
			local p = other.Root.Position
			table.insert(out, string.format("%d %s %s (%.1f,%.1f,%.1f) %s hp %.0f", id, other.Model.Name, other.Fighter.Weapon, p.X, p.Y, p.Z, other.Fighter.State, other.Fighter.ActiveHP))
		end
	end
	return table.concat(out, "\n")
end

function ops.protect(on) protect = on == true; return "protect " .. tostring(protect) end

-- Stand `distance` studs in front of the nearest living foe whose name contains `kind`, facing it.
function ops.station(kind: string, x: number, z: number, distance: number, weapon: string?)
	local me = own()
	if not me then return "no player" end
	local best, gap = nil, math.huge
	for _, e in Characters.Entities() do
		if e.Kind == "Enemy" and e.Root.Parent and e.Fighter.State ~= "KO" and string.find(e.Model.Name, kind, 1, true) then
			local d = (Vector3.new(e.Root.Position.X, 0, e.Root.Position.Z) - Vector3.new(x, 0, z)).Magnitude
			if d < gap then best, gap = e, d end
		end
	end
	if not best then return "no living " .. kind end
	local look = best.Root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then look = Vector3.zAxis end
	local spot = best.Root.Position + look.Unit * distance
	if weapon then Characters.ForceWeapon(me.Id, weapon) end
	Characters.Teleport(me.Id, CFrame.lookAt(spot, Vector3.new(best.Root.Position.X, spot.Y, best.Root.Position.Z)))
	Characters.RestoreFighter(me.Id)
	protect = true
	return string.format("foe %d %s %s", best.Id, best.Model.Name, best.Fighter.Weapon)
end

-- `trials` exchanges against one live enemy. At `lead` seconds before each of its impacts the player answers
-- with `mode`: "deflect", "dash" (sideways), "guard" (held from the windup) or "none". With `punish` the player
-- then presses Light at the foe: after a deflect, 30 ms past the foe's active frames; after a dash, when the
-- dash ends. One line per exchange: the foe's move, the lead actually achieved, how the foe's attack resolved
-- on the player, how the punish resolved on the foe, and the gap between them when the punish was pressed.
function ops.exchange(mode: string, enemyId: number, trials: number, lead: number, punish: boolean?, timeout: number?)
	local me, foe = own(), Characters.GetEntity(enemyId)
	if not me or not foe then return "missing" end
	local rows, tally = {}, {}
	local deadline = os.clock() + (timeout or trials * 8)
	local handled = {}
	while #rows < trials and os.clock() < deadline do
		local f = foe.Fighter
		if f.State == "KO" or not foe.Root.Parent then table.insert(rows, "foe gone"); break end
		if f.State == "Startup" and f.Move and not handled[f.MoveStart] then
			local impact = f.MoveStart + f.Move.Timing.StartupSeconds
			local now = Characters.Now()
			if mode == "guard" and not handled["g" .. f.MoveStart] then
				handled["g" .. f.MoveStart] = true
				Characters.SetGuard(me.Id, true)
			end
			if now >= impact - lead then
				handled[f.MoveStart] = true
				local mark, moveId, active = count, f.Move.Id, f.Move.Timing.ActiveSeconds
				local d = me.Root.Position - foe.Root.Position
				local side = Vector3.new(-d.Z, 0, d.X).Unit
				if mode == "deflect" then
					Characters.PushIntent(me.Id, "Deflect")
				elseif mode == "dash" then
					Characters.PushIntent(me.Id, "Dash", nil, side.X, side.Z)
				end
				local achieved = impact - now
				local pressedAt, gap = nil, 0 / 0
				if punish then
					if mode == "dash" then
						local stop = os.clock() + 1.2
						task.wait(0.05)
						while me.Fighter.State == "Dashing" and os.clock() < stop do task.wait() end
					else
						task.wait(math.max(0, impact - Characters.Now()) + active + 0.03)
					end
					if mode == "guard" then Characters.SetGuard(me.Id, false) end
					local a = foe.Root.Position - me.Root.Position
					gap = Vector3.new(a.X, 0, a.Z).Magnitude
					pressedAt = Characters.Now()
					Characters.PushIntent(me.Id, "Light", nil, a.X / a.Magnitude, a.Z / a.Magnitude)
				end
				task.wait(0.9)
				if mode == "guard" then Characters.SetGuard(me.Id, false) end
				local defence, defenceValue = first(mark, impact - 0.25, foe.Id, me.Id)
				local answer, answerValue = "-", 0
				if pressedAt then answer, answerValue = first(mark, pressedAt, me.Id, foe.Id) end
				local key = defence .. " / " .. answer
				tally[key] = (tally[key] or 0) + 1
				table.insert(rows, string.format("%s lead %.3f | foe->me %s %.1f | me->foe %s %.1f | gap %.1f", moveId, achieved, defence, defenceValue, answer, answerValue, gap))
				refill(me); refill(foe)
				Characters.RestoreFighter(me.Id)
			end
		end
		task.wait()
	end
	local keys = {}
	for key in tally do table.insert(keys, key) end
	table.sort(keys)
	local summary = {}
	for _, key in keys do table.insert(summary, string.format("%s: %d", key, tally[key])) end
	return string.format("mode %s lead %.3f punish %s trials %d\n%s\n-- tally (foe->me / me->foe) --\n%s", mode, lead, tostring(punish == true), #rows,
		table.concat(rows, "\n"), table.concat(summary, "\n"))
end

-- Press Deflect `rate` times a second for `seconds` beside a live enemy and count how its attacks resolve.
function ops.taps(enemyId: number, seconds: number, rate: number)
	local me, foe = own(), Characters.GetEntity(enemyId)
	if not me or not foe then return "missing" end
	local mark, started, presses = count, Characters.Now(), 0
	local stop = os.clock() + seconds
	while os.clock() < stop do
		Characters.PushIntent(me.Id, "Deflect")
		presses += 1
		refill(me); refill(foe)
		task.wait(1 / rate)
	end
	task.wait(0.5)
	local tally = {}
	for i = mark + 1, count do
		local r = log[i]
		if r and ANSWER[r.k] then
			local onMe = if r.k == "DeflectSpark" or r.k == "Evade" then r.s == me.Id and r.g == foe.Id else r.s == foe.Id and r.g == me.Id
			if onMe then tally[r.k] = (tally[r.k] or 0) + 1 end
		end
	end
	local out = { string.format("taps %d in %.1f s (%.2f a second)", presses, Characters.Now() - started, presses / (Characters.Now() - started)) }
	for _, kind in { "DeflectSpark", "Block", "GuardBreak", "Hit", "CounterHit", "Evade", "KO" } do
		if tally[kind] then table.insert(out, string.format("%s: %d", kind, tally[kind])) end
	end
	return table.concat(out, "\n")
end

-- Planar travel of the player's next dash: seconds from its start, state, studs.
function ops.dashTrack(seconds: number, dirX: number?, dirZ: number?)
	local me = own()
	if not me then return "no player" end
	local rows, origin, started = {}, nil, nil
	local conn = Run.Heartbeat:Connect(function()
		local f = me.Fighter
		if not started and f.State == "Dashing" then started, origin = Characters.Now(), me.Root.Position end
		if started then
			local d = me.Root.Position - origin
			table.insert(rows, string.format("%.3f %s %.2f", Characters.Now() - started, f.State, Vector3.new(d.X, 0, d.Z).Magnitude))
		end
	end)
	if dirX and dirZ then Characters.PushIntent(me.Id, "Dash", nil, dirX, dirZ) end
	task.wait(seconds)
	conn:Disconnect()
	return if #rows > 0 then rows[1] .. "\n...\n" .. rows[#rows] .. string.format("\nrows %d", #rows) else "no dash seen"
end

local old = game:GetService("ServerStorage"):FindFirstChild("StylesQA")
if old then old:Destroy() end
local fn = Instance.new("BindableFunction")
fn.Name = "StylesQA"
fn.OnInvoke = function(op, ...)
	local handler = ops[op]
	if not handler then return "unknown op" end
	local ok, result = pcall(handler, ...)
	return if ok then result else "error: " .. tostring(result)
end
fn.Parent = game:GetService("ServerStorage")
print("[StylesQA] probe ready")
