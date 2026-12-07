--!strict
-- ModuleScript: ServerScriptService/StylVfxProto/SlamDirector
-- The server half of a slam: it sends one cue to every client and resolves the hit itself on the impact frame.
-- It never creates effect instances; each client draws from the cue and cleans up after itself.
-- Clock, sending, scheduling and targets are injected so the Luau CLI test can run it.
local Director = {}
Director.__index = Director

export type Target = { Who: any, X: number, Y: number, Z: number }
export type Deps = {
	Telegraph: any,
	now: () -> number,
	send: (packet: any) -> (),
	sendCancel: (id: number) -> (),
	after: (seconds: number, run: () -> ()) -> any,
	cancelAfter: (handle: any) -> (),
	targets: () -> { Target },
	onHit: (who: any, cue: any) -> (),
}

local RECORDS = 64

function Director.new(deps: Deps)
	local self = setmetatable({}, Director)
	self._deps = deps
	self._pending = {} :: { [number]: any }
	self._nextId = 0
	self._records = {} :: { any }
	self.Counts = { Sent = 0, Resolved = 0, Cancelled = 0, Hits = 0, Refused = 0 }
	return self
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- `y` is the ground height under the slam's centre. Returns the packet sent, or nil and the reason.
function Director:slam(x: number, y: number, z: number, spec: any?, element: string?, anchor: any?): (any?, string?)
	local deps: Deps = self._deps
	local T = deps.Telegraph
	local chosen = spec or T.GroundSlam
	local ok, why = T.validate(chosen)
	if not ok then
		self.Counts.Refused += 1
		return nil, why
	end
	if not (finite(x) and finite(y) and finite(z)) then
		self.Counts.Refused += 1
		return nil, "position must be finite"
	end
	self._nextId += 1
	local id = self._nextId
	local start = deps.now()
	local packet = T.cue(id, x, y, z, start, chosen, element, anchor)
	local cue = T.readCue(packet)
	if not cue then
		self.Counts.Refused += 1
		return nil, "cue did not survive its own check"
	end
	local impact = start + T.seconds(chosen.WindupFrames)
	self._pending[id] = deps.after(T.seconds(chosen.WindupFrames), function()
		self:_resolve(id, cue, impact)
	end)
	self.Counts.Sent += 1
	deps.send(packet)
	return packet, nil
end

function Director:_resolve(id: number, cue: any, impact: number)
	if self._pending[id] == nil then
		return
	end
	self._pending[id] = nil
	local deps: Deps = self._deps
	local hits = 0
	for _, target in deps.targets() do
		if deps.Telegraph.struck(cue, target.X, target.Y, target.Z) then
			hits += 1
			deps.onHit(target.Who, cue)
		end
	end
	local now = deps.now()
	self.Counts.Resolved += 1
	self.Counts.Hits += hits
	table.insert(self._records, { Id = id, Impact = impact, Resolved = now, LateFrames = (now - impact) * deps.Telegraph.Fps, Hits = hits })
	if #self._records > RECORDS then
		table.remove(self._records, 1)
	end
end

-- Stops a slam before its impact (the boss was staggered or killed). Clients fade the telegraph out.
function Director:cancel(id: number): boolean
	local handle = self._pending[id]
	if handle == nil then
		return false
	end
	self._pending[id] = nil
	self._deps.cancelAfter(handle)
	self._deps.sendCancel(id)
	self.Counts.Cancelled += 1
	return true
end

function Director:pending(): number
	local n = 0
	for _ in self._pending do
		n += 1
	end
	return n
end

function Director:records(): { any }
	return table.clone(self._records)
end

function Director:destroy()
	for id in table.clone(self._pending) do
		self:cancel(id)
	end
end

return Director
