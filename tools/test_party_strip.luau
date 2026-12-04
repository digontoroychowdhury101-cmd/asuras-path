--!nonstrict
-- Lune regression for PartyStrip: Rojo mapping, Bootstrap wiring, source rules, the pure helpers,
-- and a stubbed run of start() (a party of three draws two rows, the leader tag, FALLEN, no party hides it).
-- Run from the project root: python3 tools/lune_compat.py tools/test_party_strip.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")
local roblox = require("@lune/roblox") :: any

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function read(path: string): string
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(text: string, needle: string): boolean
	return string.find(text, needle, 1, true) ~= nil
end

local STRIP_PATH = "src/client/Controllers/PartyStrip.luau"
local hasStrip = fs.isFile(STRIP_PATH)
local strip = if hasStrip then read(STRIP_PATH) else ""
local project = read("default.project.json")
local boot = read("src/client/Bootstrap.client.luau")
local service = read("src/server/Services/PartyService.luau")

-- 1. Mapped and started.
check("default.project.json maps PartyStrip",
	string.find(project, '"PartyStrip":%s*{%s*"$path":%s*"src/client/Controllers/PartyStrip.luau"') ~= nil)
check("bootstrap requires PartyStrip", has(boot, 'controllers:WaitForChild("PartyStrip"'))
check("bootstrap starts PartyStrip with the HUD", has(boot, "PartyStrip.start(state, ui.Gui)"))
check("bootstrap stops PartyStrip in destroy", has(boot, "stopPartyStrip()"))

-- 2. Reads the attributes PartyService writes.
for _, name in { "PartyId", "PartyLeader", "PartyMembers" } do
	check("PartyService sets " .. name, has(service, 'SetAttribute("' .. name .. '"'))
	check("PartyStrip reads " .. name, has(strip, '"' .. name .. '"'))
end

-- 3. Source rules.
check("starts with --!strict", string.sub(strip, 1, 9) == "--!strict")
check("registered with HudVisibility under Vitals", has(strip, 'Visibility.register(layer, "Vitals")'))
check("no gilt colour (gilt is for focus)", hasStrip and not has(strip, "Gilt"))
check("built with HudForge", has(strip, '"HudForge"') and has(strip, "Forge.trough"))
local stripped = strip:gsub("%-%-%[%[.-%]%]", ""):gsub("%-%-[^\n]*", "")
check("task library only", hasStrip
	and not string.find(stripped, "%f[%w_.]wait%s*%(")
	and not string.find(stripped, "%f[%w_.]spawn%s*%(")
	and not string.find(stripped, "%f[%w_.]delay%s*%("))

-- 4. Behaviour, with Roblox services stubbed.
local function makeSignal()
	local links = {}
	local s = {}
	function s:Connect(fn)
		table.insert(links, fn)
		local conn = { Connected = true }
		function conn:Disconnect()
			if not self.Connected then return end
			self.Connected = false
			local i = table.find(links, fn)
			if i then table.remove(links, i) end
		end
		return conn
	end
	function s:Fire(...) for _, fn in table.clone(links) do fn(...) end end
	function s:Count() return #links end
	return s
end

if hasStrip then
	local env = {
		Instance = roblox.Instance, Color3 = roblox.Color3, Vector2 = roblox.Vector2, UDim2 = roblox.UDim2, UDim = roblox.UDim,
		Enum = roblox.Enum, NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		utf8 = utf8, string = string, table = table, math = math,
	}
	local Forge = luau.load(read("src/client/Controllers/HudForge.luau"), { debugName = "HudForge", environment = env })()

	local registered = {}
	local Visibility = { register = function(object, layer) registered[object] = layer end }

	-- Local player 100 is in a party of three with 200 (the leader) and 300, who has fallen.
	local attrs = { PartyId = "p1", PartyLeader = "200", PartyMembers = "100,200,300" }
	local signals = {}
	local localPlayer = {
		UserId = 100,
		GetAttribute = function(_, name) return attrs[name] end,
		GetAttributeChangedSignal = function(_, name)
			signals[name] = signals[name] or makeSignal()
			return signals[name]
		end,
	}
	local function setAttr(name, value)
		attrs[name] = value
		if signals[name] then signals[name]:Fire() end
	end
	local others = { [200] = { DisplayName = "Mei", Character = nil }, [300] = { DisplayName = "Tobin", Character = nil } }
	local snapshots = {
		[200] = { ActiveHP = 60, MaxHP = 120, State = "Idle" },
		[300] = { ActiveHP = 0, MaxHP = 100, State = "KO" },
	}
	local state = { Get = function(_, id) local s = snapshots[id] return s and { Snapshot = s } or nil end }
	local services = {
		Players = { LocalPlayer = localPlayer, GetPlayerByUserId = function(_, id) return others[id] end },
		UserInputService = { TouchEnabled = false },
	}
	local stripEnv = table.clone(env)
	stripEnv.game = { GetService = function(_, name) return services[name] end }
	stripEnv.script = { Parent = { WaitForChild = function(_, name)
		return if name == "HudForge" then Forge elseif name == "HudVisibility" then Visibility else nil
	end } }
	stripEnv.require = function(m) return m end
	stripEnv.task = task
	stripEnv.type = type
	stripEnv.tonumber = tonumber
	local PartyStrip = luau.load(strip, { debugName = "PartyStrip", environment = stripEnv })()

	-- Pure helpers.
	local list = PartyStrip.others(100, "p1", "100,200,300")
	check("others: party of three gives the two others in order", #list == 2 and list[1] == 200 and list[2] == 300)
	check("others: no party gives none", #PartyStrip.others(100, "", "100,200") == 0 and #PartyStrip.others(100, nil, nil) == 0)
	check("others: never more than MaxRows", #PartyStrip.others(1, "p", "2,3,4,5") == PartyStrip.MaxRows)
	local ax, _, x = PartyStrip.place(800, 600, 480, 118, 1920, false)
	check("place: beside the plate on a wide screen", ax == 1 and x == 800 - PartyStrip.Gap)
	local tax, _, _, ty = PartyStrip.place(800, 600, 480, 118, 1920, true)
	check("place: above the plate on touch", tax == 0 and ty < 600)
	local nax = PartyStrip.place(150, 300, 315, 80, 640, false)
	check("place: above the plate when the left side is too narrow", nax == 0)

	-- start(): the strip lives in a layer wrapper inside the HUD.
	local hud = roblox.Instance.new("ScreenGui")
	local stop = PartyStrip.start(state, hud)
	check("start returns a stop function", type(stop) == "function")
	task.wait(0.25)
	local layer = hud:FindFirstChild("PartyLayer")
	check("layer wrapper registered under Vitals", layer ~= nil and registered[layer] == "Vitals")
	local root = layer and layer:FindFirstChild("PartyStrip")
	local function rowOf(i) return root and root:FindFirstChild("Member" .. i) end
	check("strip shows with a party", root ~= nil and root.Visible == true)
	check("two rows shown for a party of three", rowOf(1) and rowOf(1).Visible and rowOf(2) and rowOf(2).Visible)
	local r1, r2 = rowOf(1), rowOf(2)
	check("row 1 names the leader and tags it", r1 and r1.MemberName.Text == "Mei" and r1.Status.Text == "leader")
	local fill1 = r1 and r1:FindFirstChild("Health"):FindFirstChild("Fill")
	check("row 1 trough at half", fill1 and math.abs(fill1.Size.X.Scale - 0.5) < 0.01)
	check("row 2 reads FALLEN over an empty trough", r2 and r2.Status.Text == "FALLEN"
		and r2:FindFirstChild("Health"):FindFirstChild("Fill").Size.X.Scale == 0)

	-- Health moves; a fallen member rises; then the party breaks up.
	snapshots[300] = { ActiveHP = 50, MaxHP = 100, State = "Idle" }
	task.wait(0.25)
	check("a risen member loses FALLEN", r2 and r2.Status.Text == "")
	setAttr("PartyMembers", "100,200")
	task.wait(0.25)
	check("a member who leaves loses the row", r2 and r2.Visible == false and r1 and r1.Visible == true)
	setAttr("PartyId", "")
	setAttr("PartyMembers", "")
	task.wait(0.25)
	check("no party hides the strip", root and root.Visible == false)

	stop()
	stop()
	check("stop removes the layer and disconnects", hud:FindFirstChild("PartyLayer") == nil
		and signals.PartyId:Count() == 0 and signals.PartyMembers:Count() == 0)
else
	check("behavioural: PartyStrip module available", false)
end

print(string.format("party strip: %d passed, %d failed", passed, failed))
if failed > 0 then error("party strip failed") end
