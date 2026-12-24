--!nonstrict
-- Offline harness for the boss effects controller (expansion M4-03; not a test itself). Loads the real
-- src/client/Controllers/BossEffects.luau with a recording TweenService and a task.delay that runs on demand,
-- so a suite can read where each drawn ring, lane and wave ends. This is emulated geometry from the
-- controller's own code, not a Studio view.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")

local Harness = {}

-- The source with `env` as its globals (as rig_scene's Scene.load; inlined here because lune_compat cannot nest helpers).
local function load(path: string, env: { [string]: any }): any
	local base = { Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Instance = roblox.Instance, Enum = roblox.Enum, Color3 = roblox.Color3,
		math = math, table = table, string = string, type = type, typeof = typeof, tostring = tostring, tonumber = tonumber, pairs = pairs,
		ipairs = ipairs, next = next, pcall = pcall, error = error, assert = assert, select = select, setmetatable = setmetatable,
		print = print, warn = function() end, require = function(m) return m end }
	for k, v in env do base[k] = v end
	return luau.load(fs.readFile(path), { debugName = path, environment = base })()
end

function Harness.new()
	local camera = roblox.Instance.new("Folder")
	local tweens, delayed, lives = {}, {}, {}
	local clock = 0 -- the server time a cue arrives at (BossEffects counts down to the server's impact instant)
	local TweenService = {}
	function TweenService:Create(part, info, goal)
		table.insert(tweens, { Part = part, Info = info, Goal = goal, Start = part.CFrame })
		return { Play = function() end }
	end
	local services = {
		TweenService = TweenService,
		Debris = { AddItem = function(_, part, life) lives[part] = life end },
		ReplicatedStorage = { AsurasPath = { Shared = {
			EffectsPreference = { flash = function(x) return x end },
			BossEncounterRules = Rules,
			BossAttackCatalog = Catalog,
		} } },
	}
	local Effects = load("src/client/Controllers/BossEffects.luau", {
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { WorldStateController = {} } },
		workspace = { CurrentCamera = camera, GetServerTimeNow = function() return clock end, GetAttribute = function() return nil end },
		TweenInfo = { new = function(time, style) return { Time = time, Style = style } end },
		task = {
			delay = function(t, fn)
				local thread = coroutine.create(fn)
				table.insert(delayed, { At = t, Thread = thread })
				return thread
			end,
			cancel = function(thread)
				for i, item in delayed do
					if item.Thread == thread then table.remove(delayed, i); return end
				end
			end,
		},
	})
	local h = { Effects = Effects, Camera = camera, Tweens = tweens, Delayed = delayed }
	local state = { LocalId = 7 }
	function state:Get() return nil end
	-- Sends one cue as the client receives it (Kind, Source, Time, Data) and returns the tweens it started.
	function h.cue(kind: string, data: { [string]: any }, time: number?, source: number?)
		local first = #tweens + 1
		clock = time or 0
		Effects.cue({ Kind = kind, Source = source or -5, Time = time or 0, Data = data }, state)
		for _, item in table.clone(delayed) do
			table.remove(delayed, table.find(delayed, item))
			local ok, problem = coroutine.resume(item.Thread)
			if not ok then error(problem, 0) end
		end
		local started = {}
		for i = first, #tweens do table.insert(started, tweens[i]) end
		return started
	end
	-- A drawn ring, a travelling wave or a held warning boundary: the centre of its floor pieces where they end up, the
	-- farthest flat distance they reach from it, how many there are, and how long it runs (each piece lives 0.2 s past it).
	-- Floor pieces are the lowest of the ring's parts (a boundary's height line sits above them); lanes and areas are not.
	function h.ring(started): (any, number, number, number)
		local ends, low = {}, math.huge
		for _, t in started do
			local part = t.Part
			if ends[part] == nil and part.Size.X <= 1 and (t.Goal.Position or t.Goal.Transparency) then
				local at = t.Goal.Position or part.Position
				ends[part] = at
				low = math.min(low, at.Y - part.Size.Y / 2)
			end
		end
		local floor, sum = {}, nil
		for part, at in ends do
			if at.Y - part.Size.Y / 2 < low + 0.05 then
				table.insert(floor, { Part = part, At = at })
				sum = if sum then sum + at else at
			end
		end
		if #floor == 0 then return nil, 0, 0, 0 end
		local centre = sum / #floor
		local radius, duration = 0, 0
		for _, piece in floor do
			local d = piece.At - centre
			radius = math.max(radius, math.sqrt(d.X * d.X + d.Z * d.Z))
			duration = math.max(duration, (lives[piece.Part] or 0.2) - 0.2)
		end
		return centre, radius, #floor, duration
	end
	function h.named(name: string): { any }
		local found = {}
		for _, d in camera:GetDescendants() do
			if d.Name == name then table.insert(found, d) end
		end
		return found
	end
	function h.clearCamera()
		for _, c in camera:GetChildren() do c:Destroy() end
	end
	return h
end

-- Checks a drawn charge lane against the server's strike for (origin, aim): BossAttackService hits a player whose root is
-- within `reach` of the segment from origin to aim (BossEncounterRules.segmentHit). Every point the server strikes must lie
-- inside the drawn lane, and the lane may only over-reach at its square corners. Returns ok and a description.
function Harness.laneMatches(lane: any, origin: any, aim: any, reach: number): (boolean, string)
	if not lane then return false, "no lane drawn" end
	local length = math.sqrt((aim.X - origin.X) ^ 2 + (aim.Z - origin.Z) ^ 2)
	local size, frame = lane.Size, lane.CFrame
	local detail = string.format("lane %.2f x %.2f for a %.2f-stud segment, reach %.2f", size.X, size.Z, length, reach)
	if math.abs(size.X - reach * 2) > 1e-6 or math.abs(size.Z - (length + reach * 2)) > 1e-6 then return false, detail end
	local missed, spare = 0, 0
	for i = -12, 62 do
		for j = -12, 12 do
			local along, side = i, j * 0.5
			local u = if length > 0.01 then roblox.Vector3.new((aim.X - origin.X) / length, 0, (aim.Z - origin.Z) / length) else roblox.Vector3.new(0, 0, 1)
			local v = roblox.Vector3.new(-u.Z, 0, u.X)
			local p = roblox.Vector3.new(origin.X, frame.Position.Y, origin.Z) + u * (along * (length + 2 * reach) / 50 - reach) + v * side
			local struck = Rules.segmentHit(p.X, p.Z, origin.X, origin.Z, aim.X, aim.Z, reach)
			local l = frame:PointToObjectSpace(p)
			local inside = math.abs(l.X) <= size.X / 2 + 1e-6 and math.abs(l.Z) <= size.Z / 2 + 1e-6
			if struck and not inside then missed += 1 end
			-- outside the server's capsule but inside the lane: allowed only near the four square corners
			if inside and not struck then
				local t = math.clamp(((p.X - origin.X) * (aim.X - origin.X) + (p.Z - origin.Z) * (aim.Z - origin.Z)) / math.max(length * length, 1e-3), 0, 1)
				local d = math.sqrt((p.X - origin.X - (aim.X - origin.X) * t) ^ 2 + (p.Z - origin.Z - (aim.Z - origin.Z) * t) ^ 2)
				if d > reach * math.sqrt(2) + 1e-6 then spare += 1 end
			end
		end
	end
	return missed == 0 and spare == 0, string.format("%s; %d struck points outside, %d drawn points past the corners", detail, missed, spare)
end

-- A Telegraph cue carrying what BossAttackService.start sends: origin (ox, oz), aim (x, z), floor y, impact, radius.
function Harness.telegraph(attack: any, origin: any, aim: any, rootY: number, now: number): { [string]: any }
	local warning = Rules.warning(attack.Kind)
	local _, counter = Rules.classify(attack.Kind)
	return { class = warning, move = attack.Id, kind = attack.Kind, counter = counter, impact = now + math.max(Rules.MinimumWarning, attack.Windup),
		radius = attack.Radius, ox = origin.X, oz = origin.Z, x = aim.X, y = rootY - 3, z = aim.Z, duration = attack.Duration, element = attack.Element,
		motion = attack.Motion, pulse = 1 } -- the server marks a ritual at its arena's centre; this harness has no arena, so the caller's aim stands in
end

-- A BossHazard cue carrying what BossAttackService.step sends when a wave leaves its origin.
function Harness.hazard(attack: any, origin: any, aim: any, now: number): { [string]: any }
	return { move = attack.Id, start = now, kind = attack.Kind, radius = attack.Radius, speed = attack.Speed or 36, duration = attack.Duration,
		repeats = attack.Repeats or 1, interval = attack.Interval or 1, element = attack.Element, x = origin.X, y = origin.Y - 3 + 0.3, z = origin.Z,
		ax = aim.X, az = aim.Z }
end

-- The cue field lists the harness mirrors, as the server writes them (a suite checks they still match).
-- `ground` is rootY - 3, one stud higher on a court's stone; a bound's lane starts at From (its Lane), here the caller's origin.
Harness.TelegraphFields = "else attack.Radius, ox = (active[id].From or origin).X, oz = (active[id].From or origin).Z, x = mark.X, y = ground(active[id]), z = mark.Z," -- a sweep, cut or grab also sends cx, cz, yaw and arc
Harness.HazardFields = "repeats = a.Repeats or 1, interval = a.Interval or 1, element = a.Element, x = origin.X, y = ground(current) + 0.3, z = origin.Z,"

return Harness
