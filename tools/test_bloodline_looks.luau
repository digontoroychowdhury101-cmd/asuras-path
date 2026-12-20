-- Bloodline look proofs (styl-vfx, 19 Dec): the art rules a look must keep, read off the source.
local fs = require("@lune/fs")
local source = fs.readFile("src/client/Controllers/BloodlineLooks.luau")
local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then passed += 1 else failed += 1 print("FAIL " .. name) end
end

local red = {}
for r, g, b in string.gmatch(source, "Color3%.fromRGB%((%d+),%s*(%d+),%s*(%d+)%)") do
	local R, G, B = tonumber(r) :: number, tonumber(g) :: number, tonumber(b) :: number
	if R >= 150 and G < 0.6 * R and B < 0.6 * R then table.insert(red, r .. "," .. g .. "," .. b) end
end
check("nothing red (" .. table.concat(red, " ") .. ")", #red == 0)
check("uploaded ids only, no local kit path", not string.find(source, "rbxasset://textures/asuras/", 1, true))
check("no fast sine flicker", string.find(source, "math%.sin%(%s*[%w_]+%s*%*%s*%d") == nil)
local lights, capped = 0, 0
for line in string.gmatch(source, "[^\n]+") do
	if string.find(line, "%.Brightness = ") and not string.find(line, "glow.Brightness, glow.Shadows", 1, true) then
		lights += 1
		if string.find(line, "Comfort.flash", 1, true) then capped += 1 end
	end
end
check("every light peak goes through Comfort.flash", lights > 0 and lights == capped)
check("both proof looks exist", string.find(source, 'look == "Stormcrowned"', 1, true) ~= nil and string.find(source, 'look == "Ashpalm"', 1, true) ~= nil)
check("each look names its sounds", string.find(source, "Bloodline_Stormcrowned_", 1, true) ~= nil and string.find(source, "Bloodline_Ashpalm_", 1, true) ~= nil)

check("leaves Combat's strike arcs alone", not string.find(source, "AsuraStrikeArcs", 1, true))
check("blade trail lives 0.3 s (dictionary trail-renderers 0.2-0.4)", string.find(source, "local TRAIL_LIFE = 0.3", 1, true) ~= nil)
check("nothing re-strikes: no math.random in a frame step", string.find(source, "math%.random") == nil)

-- destroy() leaves nothing drawn behind (g1r4: 336 orphaned crown Beams and 24 blade Trails stacked on the character).
-- Runs the real module on a shim character, so it proves the instance count, not how anything looks.
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local quiet = { Connect = function() return { Disconnect = function() end, Connected = true } end }
local function finder(t) return setmetatable(t, { __index = { WaitForChild = function(self, n) return rawget(self, n) end } }) end
local Preference = { flash = function(v) return v end, motion = function(v) return v end, reduced = function() return false end }
local services = {
	RunService = { RenderStepped = quiet, Heartbeat = quiet },
	Debris = { AddItem = function() end },
	Workspace = roblox.Instance.new("Workspace"),
	ReplicatedStorage = finder({ AsurasPath = finder({ Shared = finder({ EffectsPreference = Preference }) }) }),
}
local env = {
	game = { GetService = function(_, n) return assert(services[n], n) end },
	script = nil, require = function(m) return m end,
	Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum, Instance = roblox.Instance,
	ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, NumberRange = roblox.NumberRange, Random = roblox.Random, Vector2 = roblox.Vector2,
	task = { defer = function() end, delay = function() end, spawn = function() end, cancel = function() end },
}
local Looks = luau.load(source, { debugName = "BloodlineLooks", environment = env })()
local function drawn(root: any): number
	local n = 0
	for _, d in root:GetDescendants() do if d:IsA("Beam") or d:IsA("Trail") or d:IsA("ParticleEmitter") then n += 1 end end
	return n
end
for _, look in { "Stormcrowned", "Ashpalm" } do
	local character = roblox.Instance.new("Model")
	for _, name in { "Head", "HumanoidRootPart", "LeftHand", "RightHand", "AsuraWeapon" } do
		local p = roblox.Instance.new("Part")
		p.Name, p.Parent = name, character
	end
	character.Parent = services.Workspace
	local before = drawn(character)
	for _ = 1, 3 do -- reapplied, as a respawn or a look swap would
		local handle = Looks.apply(character, look)
		check(look .. " draws something while applied", drawn(character) > before)
		handle.destroy()
	end
	check(look .. " leaves 0 Beams/Trails/emitters after 3 apply+destroy (" .. drawn(character) - before .. " left)", drawn(character) == before)
end

print(string.format("bloodline looks: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_bloodline_looks failed") end
