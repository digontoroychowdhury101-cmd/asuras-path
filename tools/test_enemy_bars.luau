--!strict
-- Lune regression: EnemyBars, the overhead plate for ordinary foes. A broken stance must hold one posture
-- colour (the project rule is that nothing flashes), and that colour must differ from the near-break crimson
-- so the break still reads. Drives the real module over a second of 12 Hz steps with stub plates and layout.
-- Run: python3 tools/lune_compat.py tools/test_enemy_bars.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local passed, failed = 0, 0
local function check(ok: boolean, message: string)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. message)
	end
end

local clock = 0
local Colors = { Ivory = "Ivory", Crimson = "Crimson", Gold = "Gold" }
local function plate(): any
	return { Gui = { Destroy = function() end }, Posture = {}, Fill = {}, Trail = {}, Name = {}, Trailing = 1, OpenMark = { Visible = false }, Hand = { Visible = false }, OpenShown = false }
end
local knotDraws: { any } = {}
local modules: { [string]: any } = {
	SakuraKit = { Colors = Colors },
	KnotPips = { draw = function(_row: any, model: any) table.insert(knotDraws, model) end },
	EnemyPlate = { build = plate, telegraph = function() end, warning = function() return nil end, mode = function() end },
	PlateLayout = {
		arrange = function(list: { any })
			local out = {}
			for _, c in list do out[c.Id] = { Mode = "Full", Lift = 0 } end
			return out
		end,
	},
}
local workspace = { CurrentCamera = nil, GetServerTimeNow = function() return clock end }
local env: { [string]: any } = {
	script = { Parent = { WaitForChild = function(_, name: string) return name end } },
	require = function(name: string) return modules[name] end,
	game = { GetService = function() return workspace end },
	os = { clock = function() return clock end },
	Vector3 = Vector3,
	UDim2 = { fromScale = function(x: number, y: number) return { X = x, Y = y } end },
}
setmetatable(env, { __index = getfenv() })
local path = "src/client/Controllers/EnemyBars.luau"
local Bars = luau.load(fs.readFile(path), { debugName = path, environment = env })() :: any

local own = { Root = { Position = Vector3.new(0, 0, 0) } }
local stance, thinks = nil, nil
local foeModel = { Name = "GuardModel", GetAttribute = function(_, name) return if name == "AsuraFoeStance" then stance elseif name == "AsuraFoeTactics" then thinks else nil end }
local foe = { Id = 2, Model = foeModel, Root = { Position = Vector3.new(10, 0, 0) },
	Snapshot = { ActiveHP = 50, MaxHP = 100, Posture = 100, PostureCapacity = 100, State = "StanceBroken" } }
local state = {
	Entities = { own, foe },
	Own = function() return own end,
	IsAlive = function() return true end,
	IsHostile = function(_, entity: any) return entity ~= own end,
}
local view = Bars.new({}, state)

local function colours(): { [string]: boolean }
	local seen = {}
	for i = 0, 11 do
		clock = i / 12
		Bars.step(view, 1 / 12, nil, nil)
		seen[view.Plates[foe].Posture.BackgroundColor3] = true
	end
	return seen
end

local broken = colours()
local count, brokenColour = 0, nil
for colour in broken do count += 1; brokenColour = colour end
check(count == 1, "a broken stance holds one posture colour across a second of steps")
check(view.Plates[foe].Posture.Size.X == 1, "a broken stance shows the full posture bar")

foe.Snapshot.State = "Idle"
local near = colours()
check(near.Crimson == true and brokenColour ~= "Crimson", "the broken colour differs from the near-break crimson")
foe.Snapshot.Posture = 20
local calm = colours()
check(calm.Gold == true, "a calm posture bar is gold")
check(#knotDraws > 0 and knotDraws[#knotDraws] == foeModel, "the plate reads the foe's own model for its knots")

-- KnotPips.count: what a published KnotsLeft value draws (pure, no instances).
local pipsEnv = setmetatable({ game = { GetService = function() return {} end },
	Color3 = { fromRGB = function(r: number, g: number, b: number) return { R = r / 255, G = g / 255, B = b / 255 } end } }, { __index = getfenv() })
local Pips = luau.load(fs.readFile("src/client/Controllers/KnotPips.luau"), { debugName = "KnotPips", environment = pipsEnv })() :: any
local total, left = Pips.count(2, 0)
check(total == 2 and left == 2, "a fresh guard with two knots draws two filled")
total, left = Pips.count(1, 2)
check(total == 2 and left == 1, "after one knot is cut, two marks with one filled")
total, left = Pips.count(nil, 0)
check(total == 0 and left == 0, "a foe without the attribute draws nothing")
total, left = Pips.count(0 / 0, 2)
check(total == 0, "a NaN value draws nothing")
total, left = Pips.count(9, 0)
check(total == 4 and left == 4, "no more than four marks")

-- The "OPEN" mark follows the snapshot's Open flag (counter window), steady while it holds.
foe.Snapshot.Open = true
Bars.step(view, 1 / 12, nil, nil)
check(view.Plates[foe].OpenMark.Visible == true, "an open foe shows the OPEN mark")
Bars.step(view, 1 / 12, nil, nil)
check(view.Plates[foe].OpenMark.Visible == true, "the OPEN mark holds steady while the foe stays open")
foe.Snapshot.Open = nil
Bars.step(view, 1 / 12, nil, nil)
check(view.Plates[foe].OpenMark.Visible == false, "the OPEN mark clears with the flag (and stays off before the field exists)")
-- HAND OPEN: a foe that will turn light attacks aside says so; OPEN wins over it.
-- A thinking foe's words stand over its head, large; everyone else's OPEN stays small beside the bar.
stance, thinks = "Listening", true
Bars.step(view, 1 / 12, nil, nil)
check(view.Plates[foe].Hand.Visible == true and view.Plates[foe].Hand.Text == "HAND OPEN" and not view.Plates[foe].OpenMark.Visible, "a listening hand shows on the plate")
stance = "Reach"
Bars.step(view, 1 / 12, nil, nil)
check(view.Plates[foe].Hand.Text == "REACHING", "and so does one reaching for a heavy")
stance = "Last"
Bars.step(view, 1 / 12, nil, nil)
check(view.Plates[foe].Hand.Text == "NO GUARD", "and one making its last offer")
foe.Snapshot.Open = true
Bars.step(view, 1 / 12, nil, nil)
check(view.Plates[foe].Hand.Text == "OPEN", "an opening is never hidden by the hand")
foe.Snapshot.Open = nil
stance = nil
Bars.step(view, 1 / 12, nil, nil)
check(view.Plates[foe].Hand.Visible == false, "and it clears")
local callouts = fs.readFile("src/client/Controllers/CombatCallouts.luau")
check(string.find(callouts, "snapshot.Open ~= true", 1, true) ~= nil, "an open fighter's Blockstun never reads as guarding")

-- The parry cue follows the combat rule's deflect window plus a reaction lead, never a bare literal.
local plateSource = fs.readFile("src/client/Controllers/EnemyPlate.luau")
local CombatSettings = require("../src/shared/CombatSettings")
local lead = tonumber(string.match(plateSource, "Plate%.ReactionLead = ([%d%.]+)"))
check(string.find(plateSource, "PARRY_WINDOW = Settings.Posture.DeflectWindow + Plate.ReactionLead", 1, true) ~= nil,
	"the parry cue is read from CombatSettings.Posture.DeflectWindow")
check(lead ~= nil and lead >= 0.12 and lead <= 0.25, "the reaction lead is a human reaction time")
check(lead ~= nil and math.abs(lead - 0.17) < 1e-9, "the lead is the timing contract's 0.17 s (gold 0.27 s before impact at today's window)")

print(string.format("enemy bars: %d passed, %d failed", passed, failed))
if failed > 0 then error("enemy bars regression failed") end
