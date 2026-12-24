--!nonstrict
-- Run the Sanctuary touch handler on a virtual clock. It must wait for the far end before the veil falls, and never touch a fighter it lost.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local src = fs.readFile("src/server/Services/SanctuaryService.luau")
local constants = src:match("(local PORTAL_FADE .-)local CATCH_DEPTH")
local chunk = constants .. src:match("(local function onPortal%(.-)%s*local function poll%(")
	.. "\nreturn onPortal, PORTAL_FADE, PORTAL_COOLDOWN"

local passed, failed = 0, 0
local function check(name, ok)
	if ok then passed += 1 else failed += 1 end
	print((if ok then "PASS " else "FAIL ") .. name)
end

-- interrupt runs halfway through the wait for the stream, or with `early` halfway through the wait for the glade.
local function run(glade, stream, interrupt, early)
	local w = { now = 0, cues = 0, pivots = 0, starts = 0, held = true }
	local player, model = { UserId = 7 }, {}
	local hit = { FindFirstAncestorOfClass = function() return model end }
	w.entity = { Model = model, Fighter = { State = "Idle" }, Root = { Position = 0 } }
	local function advance(seconds)
		-- The old handler spends this time in the fade because it skips the waiter.
		if (w.start or early) and interrupt then
			local action = interrupt
			interrupt = nil
			w.now += seconds / 2
			action(w)
			seconds /= 2
		end
		w.now += seconds
		if w.lockUntil < w.now then w.held = false end
	end
	local overworld = {
		Ready = function() return glade == 0 end,
		WaitReady = function(limit, area)
			assert(area == "Glade")
			advance(math.min(glade, limit))
			w.written = w.now
			return glade <= limit
		end,
	}
	local env = {
		running = true, transit = {}, Overworld = { Active = glade ~= nil },
		script = { Parent = { WaitForChild = function() return overworld end } },
		require = function(module) return module end,
		DESTINATION = { Id = "gate", Name = "Glade", Position = 500 },
		arrivalCFrame = function(altar) return altar end,
		os = { clock = function() return w.now end },
		task = { wait = advance, delay = function(s, fn) advance(s); fn() end },
		Players = {
			GetPlayerFromCharacter = function() return player end,
			GetPlayerByUserId = function() return player end,
		},
		result = function(p, ok, message)
			if p == player and not ok then w.refusal = message end
		end,
		Characters = {
			GetEntity = function() return w.entity end,
			IsInDuel = function() return w.duel end,
			Cinematic = function(_, s)
				local e = w.entity
				if not e or e.Fighter.State == "KO" or e.Respawning or w.duel then w.meddled = true end -- not the portal's to hold any more
				w.lockUntil = w.now + s
			end,
			Cue = function(kind, id, data)
				assert(kind == "PortalTransit" and id == 7 and data.to == "gate" and data.name == "Glade" and data.fade == w.fade)
				w.cues += 1
				w.cue, w.waited = w.now, w.done
			end,
			Teleport = function(id, cf)
				assert(id == 7 and cf.Position == 500)
				w.pivots += 1
				w.pivot = w.now
			end,
		},
		PreStream = { start = function(p, _, to)
			assert(p == player and to == 500)
			w.starts += 1
			w.start = w.now
			return function(budget)
				local duration = math.min(stream, budget)
				advance(duration)
				w.done = w.now
				return stream <= budget
			end
		end },
	}
	local touch, fade, cooldown = luau.load(chunk, { environment = env })()
	w.fade, w.env = fade, env
	function w.touch() touch(hit) end
	w.touch()
	w.canRetry = (env.transit[7] or 0) <= w.now + cooldown
	w.arrived = w.held and w.cues == 1 and w.pivots == 1 and w.waited == w.cue and w.pivot == w.cue + fade
		and w.lockUntil == w.pivot + fade -- still held under the dark veil
	return w
end

local w = run(nil, 0.25)
check("fast stream finishes before the cue", w.arrived and w.cue == 0.25)
w = run(0, math.huge)
check("missing stream costs one second", w.arrived and w.cue == 1)
w = run(6, 0.25)
check("glade is written before streaming", w.arrived and w.written == 6 and w.start == 6 and w.cue == 6.25)
w = run(math.huge, 0.25)
check("unwritten glade refuses and releases", w.starts == 0 and w.cues == 0 and w.pivots == 0
	and w.lockUntil == w.now and w.canRetry and w.refusal == "The glade is not ready")

for _, early in { false, true } do for _, reason in { "KO", "duel", "leave", "respawn", "stop" } do
	w = run(6, 0.5, function(state)
		if reason == "KO" then state.entity.Fighter.State = "KO"
		elseif reason == "duel" then state.duel = true
		elseif reason == "leave" then state.entity = nil
		elseif reason == "respawn" then state.entity.Respawning = true
		else state.env.running = false end
	end, early)
	check(reason .. (if early then " during the glade wait" else " during the stream") .. " cancels transit and leaves the fighter alone",
		w.cues == 0 and w.pivots == 0 and w.canRetry and not w.meddled)
end end
w = run(math.huge, 0.5, function(state) state.entity.Fighter.State = "KO" end, true)
check("KO while the glade never comes: refused, and stays down", w.refusal ~= nil and w.pivots == 0 and not w.meddled)
for _, seconds in { 0, 6 } do
	w = run(seconds, 0.5, function(state) state.touch() end)
	check("second touch ignored after " .. seconds .. "s glade wait", w.starts == 1 and w.cues == 1 and w.pivots == 1)
end
w = run(0, 0.75)
check("wait then cue then one fade to teleport", w.arrived and w.cue == 0.75 and w.pivot == 1.25)
print(string.format("portal stream: %d passed, %d failed", passed, failed))
if failed > 0 then error("portal stream failed") end
