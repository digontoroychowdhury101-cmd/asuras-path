--!nonstrict
-- Bellwood's cavern lights are built in slices (perf-lag, Studio queue 5c, 8 Dec 2026). LandmarkWorld.cavernLights cast its
-- vault rays and built about 1,400 lights in one call: 202 ms of server Lua at t 93, felt by the client as a 211 ms frame.
-- It now hands the frame back whenever a slice has run World.LightsBudget seconds. This runs it on the real Bellwood layout
-- with a fake terrain raycast and a fake clock that advances one tick per ray, and checks:
--   * the paced build is identical to the unpaced one (same instances, in order, same places, sizes, colours and lights,
--     and the same stalactite fills): the pauses consume no random numbers and keep the ray order;
--   * it pauses, and never runs more than the budget (plus one ray) between pauses;
--   * the Bellwood carve parents the lights through Trickle.
-- Run from the project root: python3 tools/lune_compat.py tools/test_cavern_lights_pace.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Instance, Vector3, CFrame, Enum = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Enum

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local O = require("../src/shared/Overworld")
local LL = require("../src/shared/LandmarkLayout")
local source = fs.readFile("src/server/Services/LandmarkWorld.luau")

local rays = 0
local ws = {
	-- Terrain everywhere: a ray hits halfway along, facing back along it (deterministic, so two builds can be compared).
	Raycast = function(_, origin, direction)
		rays += 1
		return { Position = origin + direction * 0.5, Normal = -direction.Unit }
	end,
	Terrain = {},
}
local env = {
	game = { GetService = function(_, n) if n == "Workspace" then return ws end return {} end },
	Instance = Instance, Enum = Enum, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, Random = roblox.Random,
	NumberRange = roblox.NumberRange, NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	ColorSequence = roblox.ColorSequence, Vector2 = roblox.Vector2, UDim2 = roblox.UDim2, typeof = typeof, warn = function() end,
	RaycastParams = { new = function() return {} end },
	task = { wait = function() error("cavernLights must yield through World.Yield") end },
}
local W = luau.load(source, { debugName = "LandmarkWorld", environment = setmetatable(env, { __index = _G }) })()
W.Layout, W.Height = LL, O.heightAt
local bw = LL.Landmarks.Bellwood
check("Bellwood has a cavern and a colossal temple to light", bw.Basin and bw.Basin.Cavern ~= nil and bw.Basin.ColossalTemple ~= nil)

-- What a build made: every descendant in creation order, with the properties that place and colour it.
local function r(v: number): number return math.round(v * 1000) / 1000 end
local function v3(v: any): string return string.format("%.3f,%.3f,%.3f", r(v.X), r(v.Y), r(v.Z)) end
local function rgb(c: any): string return string.format("%.3f,%.3f,%.3f", r(c.R), r(c.G), r(c.B)) end
local function digest(model: any, fills: { any }): { string }
	local out = {}
	for _, d in model:GetDescendants() do
		local row = d.ClassName .. ":" .. d.Name
		if d:IsA("BasePart") then
			row ..= " p=" .. v3(d.Position) .. " s=" .. v3(d.Size) .. " c=" .. rgb(d.Color)
		elseif d:IsA("PointLight") then
			row ..= string.format(" r=%.2f b=%.2f c=%s", d.Range, d.Brightness, rgb(d.Color))
		end
		table.insert(out, row)
	end
	for _, f in fills do
		table.insert(out, "fill " .. v3(f.CFrame.Position) .. " " .. v3(f.Size) .. " " .. f.Material.Name .. tostring(f.Ball))
	end
	return out
end

-- Unpaced reference: a budget that is never reached.
local yields = 0
W.Clock = function() return rays end
W.Yield = function() yields += 1 end
W.LightsBudget = math.huge
rays = 0
local refModel, refFills = W.cavernLights(bw)
local ref = digest(refModel, refFills)
local refRays = rays
check("the reference build casts its rays and makes its lights", refRays > 100 and #refModel:GetDescendants() > 1000)
check("the reference build never pauses (budget never reached)", yields == 0)
local lightCount = 0
for _, d in refModel:GetDescendants() do if d:IsA("PointLight") then lightCount += 1 end end
check("the reference build has lights", lightCount > 0)

-- Paced: one tick per ray, a budget of three rays.
local BUDGET = 3
yields = 0
rays = 0
local worst, lastRays = 0, 0
W.Yield = function()
	yields += 1
	worst = math.max(worst, rays - lastRays)
	lastRays = rays
end
W.LightsBudget = BUDGET
local model, fills = W.cavernLights(bw)
worst = math.max(worst, rays - lastRays)
local got = digest(model, fills)
print(string.format("  cavern lights: %d rays, %d instances, %d lights, %d fills; paced build paused %d times, at most %d rays between pauses",
	refRays, #refModel:GetDescendants(), lightCount, #refFills, yields, worst))
check("the paced build casts the same rays", rays == refRays)
check("the paced build pauses many times (it held the server for 202 ms in one call)", yields >= refRays / (BUDGET + 1) - 1)
check("no slice runs more than the budget plus one ray between pauses", worst <= BUDGET + 1)
local same = #got == #ref
for i = 1, math.min(#got, #ref) do
	if got[i] ~= ref[i] then
		same = false
		print("  first difference at " .. i .. ":\n    " .. ref[i] .. "\n    " .. got[i])
		break
	end
end
check("the paced build is identical to the unpaced one (instances, order, places, colours, lights, fills)", same)
check("the build stays off-world while it pauses (the caller parents it)", model.Parent == nil)

-- The iris shaft (9 Dec): one 26-150 stud quad drew a hard-edged tan slab over the approach. Now nested faint beams with a
-- narrow foot, each faded out by half the drop, so the roots and roofs below keep their own values.
local shafts = {}
for _, d in refModel:GetDescendants() do
	if d.ClassName == "Beam" and d.Name:find("^IrisShaft") then table.insert(shafts, d) end
end
local narrow, faded, faint = #shafts > 0, #shafts > 0, #shafts > 0
for _, b in shafts do
	narrow = narrow and b.Width0 <= 20 and b.Width1 <= 60
	for _, k in b.Transparency.Keypoints do
		if k.Time >= 0.5 and k.Value < 1 then faded = false end
		if k.Value < 0.8 then faint = false end
	end
end
check("the iris shaft is nested beams, not one hard-edged quad (" .. #shafts .. ")", #shafts >= 3)
check("every shaft layer is narrow (at most 20 at the pupil, 60 at the lake)", narrow)
check("every shaft layer has faded out by half the drop", faded)
check("every shaft layer is faint on its own (transparency at least 0.8)", faint)

-- The defaults: a budget of a few milliseconds, paused through task.wait, timed by os.clock.
check("LightsBudget is a few milliseconds", source:find("World.LightsBudget = 0.004", 1, true) ~= nil)
check("World.Yield defaults to task.wait", source:find("World.Yield = function() task.wait() end", 1, true) ~= nil)
check("World.Clock defaults to os.clock", source:find("World.Clock = os.clock", 1, true) ~= nil)

-- The caller: the lights reach the world through Trickle, after the stalactite fills.
local block = source:match("local lights, stalactites = World%.cavernLights%(lm%)(.-)model:SetAttribute%(\"Cavern\", true%)")
check("the Bellwood carve parents the lights with Trickle.into", block ~= nil and block:find("trickle.into(lights, model)", 1, true) ~= nil)
check("Trickle is required from the Services folder in game", block ~= nil and block:find("require(script.Parent:WaitForChild(\"Trickle\")", 1, true) ~= nil)
check("the stalactite fills are written before the lights are parented", block ~= nil
	and (block:find("fill(f)", 1, true) or math.huge) < (block:find("trickle.into", 1, true) or 0))
check("the lights are no longer parented in one assignment when Trickle is there", block ~= nil
	and block:find("if trickle then trickle.into(lights, model) else lights.Parent = model end", 1, true) ~= nil)

-- The vault veins (15 Dec): the creator saw bright yellow dashes "in the sky". They glow a dim amber, and a vein joint or bar
-- that is not on the vault's own face is dropped, so none hangs off the ceiling or sits on terrain outside the Hollow.
local veins, dim = 0, true
for _, d in refModel:GetDescendants() do
	if d:IsA("BasePart") and d.Name:find("^Vein") then
		veins += 1
		dim = dim and math.max(d.Color.R, d.Color.G, d.Color.B) <= 0.55 and d.Color.R > d.Color.G and d.Color.G > d.Color.B
	end
end
check("the vault has veins (" .. veins .. ")", veins > 50)
check("every vein glows a dim amber, not the bright iris amber", dim)
W.LightsBudget = math.huge
local far = ws.Raycast
ws.Raycast = function(_, origin, direction) -- every ray runs 40 studs past the drawn vault: terrain behind a gap
	rays += 1
	return { Position = origin + direction * 0.875, Normal = -direction.Unit }
end
local outside = 0
for _, d in W.cavernLights(bw):GetDescendants() do
	if d:IsA("BasePart") and d.Name:find("^Vein") then outside += 1 end
end
check("no vein is laid on terrain well past the vault's face", outside == 0)
local k = 0
ws.Raycast = function(_, origin, direction) -- a stepped vault: every third ray lands 6 studs deeper
	rays += 1
	k += 1
	return { Position = origin + direction * (0.5 + (if k % 3 == 0 then 0.075 else 0)), Normal = -direction.Unit }
end
local stepped = 0
for _, d in W.cavernLights(bw):GetDescendants() do
	if d:IsA("BasePart") and d.Name:find("^Vein") then stepped += 1 end
end
check("a bar whose middle is off the stepped vault is dropped (" .. stepped .. " of " .. veins .. " kept)", stepped > 0 and stepped < veins)
ws.Raycast = far

print(string.format("test_cavern_lights_pace: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_cavern_lights_pace failed") end
