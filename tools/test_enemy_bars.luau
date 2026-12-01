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
	return { Gui = { Destroy = function() end }, Posture = {}, Fill = {}, Trail = {}, Name = {}, Trailing = 1 }
end
local modules: { [string]: any } = {
	SakuraKit = { Colors = Colors },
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
local foe = { Id = 2, Root = { Position = Vector3.new(10, 0, 0) },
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

print(string.format("enemy bars: %d passed, %d failed", passed, failed))
if failed > 0 then error("enemy bars regression failed") end
