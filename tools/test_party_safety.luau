--!strict
local _fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local Rules = require("../src/shared/PartyRules")
local BellCalls = luau.load(_fs.readFile("src/shared/BellCallRules.luau"), {
	environment = { Vector3 = Vector3 },
})()

local A, B, C = 1001, 1002, 1003
local passed, failed = 0, 0

local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function rejects(result: Rules.Result, reason: string): boolean
	return not result.ok and result.reason == reason
end

local function allow(): boolean
	return true
end

local party = assert(Rules.create("alpha", A, 10).party)
local store: Rules.Store = { alpha = party }
check("rejects removal from a missing party", rejects(Rules.remove(store, "missing", A, B), "no_party"))
check("rejects solo leader removing self", rejects(Rules.remove(store, "alpha", A, A), "self"))
assert(Rules.join(store, "alpha", B, allow).ok)
assert(Rules.join(store, "alpha", C, allow).ok)
check("only the leader can remove a member", rejects(Rules.remove(store, "alpha", B, C), "not_leader"))
check("rejects a target outside the party", rejects(Rules.remove(store, "alpha", A, 1004), "not_member"))
check("rejection preserves membership", table.concat(party.members, ",") == "1001,1002,1003")
local removed = Rules.remove(store, "alpha", A, B)
check("leader removes a member and keeps the party", removed.ok and removed.party == party
	and party.leaderId == A and table.concat(party.members, ",") == "1001,1003")
check("removal ends the party at one", Rules.remove(store, "alpha", A, C).ok and store.alpha == nil)

local origin = Vector3.new(0, 0, 0)
check("accepts Danger", BellCalls.validate("Danger", nil, nil))
check("accepts Rest", BellCalls.validate("Rest", nil, nil))
check("accepts LookHere", BellCalls.validate("LookHere", origin, origin))
check("rejects unknown calls", not BellCalls.validate("Look here", origin, origin))
check("rejects non-string calls", not BellCalls.validate({}, nil, nil))
check("Danger rejects a position", not BellCalls.validate("Danger", origin, origin))
check("Rest rejects a position", not BellCalls.validate("Rest", origin, origin))
check("LookHere requires a position", not BellCalls.validate("LookHere", nil, origin))
check("LookHere requires a Vector3", not BellCalls.validate("LookHere", { X = 0, Y = 0, Z = 0 }, origin))
check("LookHere requires the caller's position", not BellCalls.validate("LookHere", origin, nil))
check("rejects NaN", not BellCalls.validate("LookHere", Vector3.new(0 / 0, 0, 0), origin))
check("rejects infinity", not BellCalls.validate("LookHere", Vector3.new(0, math.huge, 0), origin))
check("rejects negative infinity", not BellCalls.validate("LookHere", Vector3.new(0, 0, -math.huge), origin))
check("rejects positions beyond 60 studs", not BellCalls.validate("LookHere", Vector3.new(0, 0, 60.01), origin))
check("accepts positions at 60 studs", BellCalls.validate("LookHere", Vector3.new(36, 48, 0), origin))
check("display text matches the calls", BellCalls.Display.Danger == "Danger" and BellCalls.Display.Rest == "Rest"
	and BellCalls.Display.LookHere == "Look here")

local bucket = BellCalls.newBucket(10)
for index = 1, 3 do
	check("accepts burst call " .. index, BellCalls.take(bucket, 10))
end
check("rejects fourth rapid call", not BellCalls.take(bucket, 10))
check("rejects call before two seconds", not BellCalls.take(bucket, 11.99))
check("refills one token after two seconds", BellCalls.take(bucket, 12))
check("only one token refills after two seconds", not BellCalls.take(bucket, 12))

local function body(path: string, signature: string): string
	local source = _fs.readFile(path):gsub("\r\n", "\n")
	local finish = assert(select(2, source:find(signature, 1, true)))
	local last = source:find("\nend\n", finish, true)
	return source:sub(finish + 1, assert(last))
end

-- The server predicate is local to CharacterService and needs no engine state.
local hostilityWorld = roblox.Instance.new("Folder")
hostilityWorld:SetAttribute("AsuraOpenPvP", true)
local serverHostile = luau.load("return function(a, b)"
	.. body("src/server/CharacterService.luau", "local function hostile(a: Entity, b: Entity): boolean") .. "end",
	{ environment = { Workspace = hostilityWorld } })()
local storage = { WaitForChild = function(self) return self end }
local worldState = luau.load(_fs.readFile("src/client/Controllers/WorldStateController.luau"), { environment = {
	game = { GetService = function(_, name) return if name == "Workspace" then hostilityWorld else storage end },
	require = function() return {} end,
} })()
local function fighter(id: number): any
	return { Id = id, Kind = "Player", Model = roblox.Instance.new("Model") }
end

local own, other = fighter(A), fighter(B)
local state = { LocalId = A, Own = function() return own end }
check("server rejects open PvP", not serverHostile(own, other))
check("client rejects open PvP", not worldState.IsHostile(state, other))
own.Duel = "match"
own.Model:SetAttribute("AsuraDuel", own.Duel)
check("server isolates a duelist from players outside the match", not serverHostile(own, other) and not serverHostile(other, own))
check("client isolates a duelist from players outside the match", not worldState.IsHostile(state, other))
other.Duel = "other match"
other.Model:SetAttribute("AsuraDuel", other.Duel)
check("server rejects opponents in separate matches", not serverHostile(own, other))
check("client rejects opponents in separate matches", not worldState.IsHostile(state, other))
other.Duel = own.Duel
other.Model:SetAttribute("AsuraDuel", other.Duel)
check("server accepts opponents in the same match", serverHostile(own, other))
check("client accepts opponents in the same match", worldState.IsHostile(state, other))

local KeyCode = setmetatable({}, { __index = function(_, name) return name end })
local InputMap = luau.load(_fs.readFile("src/shared/InputMap.luau"), { environment = { Enum = { KeyCode = KeyCode } } })()
check("bell calls use Y", InputMap.BellCallKey == KeyCode.Y)
check("player prompts use N", InputMap.PlayerPromptKey == KeyCode.N)
check("input bindings have no conflicts", #InputMap.conflicts() == 0)
for _, binding in InputMap.Bindings do
	check(binding.Command .. " does not claim N or Y", not table.find(binding.Keys, "N") and not table.find(binding.Keys, "Y"))
end
local prompt: any = { Enabled = true }
InputMap.applyPrompt(prompt, "Player")
InputMap.applyPrompt(prompt)
check("player prompt keeps N and no pad key when shown", prompt.KeyboardKeyCode == KeyCode.N and prompt.GamepadKeyCode == KeyCode.Unknown)
local rest = { Enabled = true, Key = InputMap.PromptKey, Pad = InputMap.PromptPad }
local playerPrompt = { Enabled = true, Key = "N", Pad = "Unknown" }
local route, index = InputMap.routeInteract("Touch", { rest, playerPrompt }, false)
check("player prompt does not steal touch Interact from Rest", route == "Prompt" and index == 1)

local function signal(): any
	local event = {}
	function event:Connect(listener: (...any) -> ())
		self.fire = listener
		return { Disconnect = function() self.fire = nil end }
	end
	return event
end

local actions: { [string]: any } = {}
local castCount = 0
local Enum = roblox.Enum
local high = Enum.ContextActionPriority.High.Value
actions.Spell = { priority = high + 1, inputs = { Enum.KeyCode.One }, run = function()
	castCount += 1
	return Enum.ContextActionResult.Sink
end }
local sent: { any } = {}
local remote = {
	IsA = function() return true end,
	OnClientEvent = signal(),
	FireServer = function(_, message) table.insert(sent, message) end,
}
local gui = roblox.Instance.new("PlayerGui")
local guiService = { MenuIsOpen = false }
local inputBegan, destroyed = signal(), signal()
local deferred: (() -> ())? = nil
local rayDistance = 0
local hit = Vector3.new(0, 0, -40)
local workspace = {
	CurrentCamera = { ViewportPointToRay = function() return { Origin = origin, Direction = Vector3.new(0, 0, -1) } end },
	Raycast = function(_, _, direction)
		rayDistance = direction.Magnitude
		return { Position = hit }
	end,
}
local shared = {
	Net = { WaitForChild = function() return remote end },
	Shared = {
		BellCallRules = BellCalls,
		InputMap = luau.load(_fs.readFile("src/shared/InputMap.luau"), { environment = { Enum = Enum } })(),
		EffectsPreference = { MinRamp = 0.35 },
	},
}
local services: { [string]: any } = {
	Players = { LocalPlayer = { WaitForChild = function() return gui end } },
	ReplicatedStorage = { AsurasPath = shared },
	GuiService = guiService,
	UserInputService = {
		InputBegan = inputBegan,
		GetFocusedTextBox = function() return nil end,
		GetMouseLocation = function() return roblox.Vector2.zero end,
	},
	ContextActionService = {
		BindActionAtPriority = function(_, name, callback, _, priority, ...)
			actions[name] = { run = callback, priority = priority, inputs = { ... } }
		end,
		UnbindAction = function(_, name) actions[name] = nil end,
	},
}
local wheel = luau.load(_fs.readFile("src/client/Controllers/BellCalls.luau"), { environment = {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = { FindFirstChild = function() return nil end } },
	require = function(module) return module end,
	task = { defer = function(fn, value) deferred = function() fn(value) end end },
	TweenInfo = { new = function() return {} end },
	RaycastParams = { new = function() return {} end }, workspace = workspace,
	Enum = Enum, Instance = roblox.Instance, Vector2 = roblox.Vector2, Vector3 = Vector3,
	UDim2 = roblox.UDim2, Color3 = roblox.Color3,
} })()
wheel.Start({ Parent = true, Destroying = destroyed })

local function press(key: any): boolean
	local name, selected = nil, nil
	for action, binding in actions do
		if table.find(binding.inputs, key) and (not selected or binding.priority > selected.priority) then
			name, selected = action, binding
		end
	end
	local sunk = selected ~= nil and selected.run(name, Enum.UserInputState.Begin, { KeyCode = key }) == Enum.ContextActionResult.Sink
	local resume = deferred
	deferred = nil
	if resume then
		resume()
	end
	return sunk
end

local function openWheel()
	inputBegan.fire({ KeyCode = Enum.KeyCode.Y }, false)
end

guiService.MenuIsOpen = true
openWheel()
check("Roblox menu blocks the bell wheel", actions.AsuraBellWheel == nil)
guiService.MenuIsOpen = false
for _, name in { "AsuraTitle", "AsuraPrologue" } do
	local screen = roblox.Instance.new("ScreenGui")
	screen.Name, screen.Enabled, screen.Parent = name, true, gui
	openWheel()
	check(name .. " blocks the bell wheel", actions.AsuraBellWheel == nil)
	screen:Destroy()
end
local hud = roblox.Instance.new("ScreenGui")
hud.Name, hud.Enabled, hud.Parent = "AsuraHUD", true, gui
local respite = roblox.Instance.new("Frame")
respite.Name, respite.Visible, respite.Parent = "RespiteMenu", true, hud
openWheel()
check("Respite menu blocks the bell wheel", actions.AsuraBellWheel == nil)
respite.Visible = false

openWheel()
check("wheel binds the five modal keys at high priority", actions.AsuraBellWheel.priority == high
	and table.find(actions.AsuraBellWheel.inputs, Enum.KeyCode.One) ~= nil
	and table.find(actions.AsuraBellWheel.inputs, Enum.KeyCode.Two) ~= nil
	and table.find(actions.AsuraBellWheel.inputs, Enum.KeyCode.Three) ~= nil
	and table.find(actions.AsuraBellWheel.inputs, Enum.KeyCode.Y) ~= nil
	and table.find(actions.AsuraBellWheel.inputs, Enum.KeyCode.Escape) ~= nil)
check("wheel consumes 1 before the spell action", press(Enum.KeyCode.One) and castCount == 0
	and #sent == 1 and sent[1].call == "Danger")
check("closing the wheel releases both input actions", actions.AsuraBellWheel == nil and actions.AsuraBellWheelSpellInput == nil)
openWheel()
check("Escape closes the wheel without sending a call", press(Enum.KeyCode.Escape) and actions.AsuraBellWheel == nil and #sent == 1)
openWheel()
check("Look here ray stops at the 60-stud limit", press(Enum.KeyCode.Three) and rayDistance == 60
	and rayDistance == BellCalls.MaxRange and #sent == 2 and sent[2].call == "LookHere" and sent[2].position == hit)
destroyed.fire()

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
