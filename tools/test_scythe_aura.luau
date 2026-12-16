--!strict
-- ScytheAura (Unrung Midnight's aura): dressing from the glTF attachment names, the four aspects as data, the trail only in
-- active frames, the heavy-reap flare and rune flash (never faster than MinRamp), distance culling and cleanup.
local Scene = require("./rig_scene")
local Instance, V3 = Scene.Instance, Scene.V3

local passed, failed = 0, 0
local function check(ok: boolean, label: string)
	if ok then passed += 1 else failed += 1; print("FAIL " .. label) end
end

local reduced = false
local shared: any = {
	PresentationAssets = { Textures = { Smoke = "rbxassetid://1", Ash = "rbxassetid://2" } },
	EffectsPreference = { reduced = function() return reduced end, MinRamp = 0.35 },
}
function shared.WaitForChild(self, name) return self[name] end
local root: any = { Shared = shared }
function root.WaitForChild(self, name) return self[name] end
local rs: any = { AsurasPath = root }
function rs.WaitForChild(self, name) return self[name] end
local Aura = Scene.load("src/client/Controllers/ScytheAura.luau", {
	game = { GetService = function() return rs end },
	ColorSequenceKeypoint = require("@lune/roblox").ColorSequenceKeypoint,
})

-- a stand-in scythe with the model's glTF attachment points (tip, blade_mid, collar) and a Runes part
local function scythe(): any
	local model = Instance.new("Model")
	local blade = Instance.new("Part")
	blade.Name, blade.Parent = "Blade", model
	for name, at in { tip = V3.new(4.6, 0, -2.9), blade_mid = V3.new(2.53, 0, -3.905), collar = V3.new(0, 0.2, -3.55) } do
		local a = Instance.new("Attachment")
		a.Name, a.Position, a.Parent = name, at, blade
	end
	local runes = Instance.new("Part")
	runes.Name, runes.Parent = "Runes", model
	return model
end

-- Aspects are data: every paid aura is a full row
local fields = { "RuneLow", "RuneHigh", "Wisp", "WispCore", "Ash", "Light", "Haft", "Edge" }
local count = 0
for name, aspect in Aura.Aspects do
	count += 1
	for _, f in fields do
		check(typeof(aspect[f]) == "Color3", name .. "." .. f .. " is a colour")
	end
end
check(count == 4 and Aura.Aspects.BloodMoon and Aura.Aspects.AshenVigil and Aura.Aspects.Starless and Aura.Aspects.BellBronzeEmber ~= nil, "four aspects")
check(Aura.Default == "BloodMoon", "Blood Moon is the free aura")
local pink = 0
for _, f in fields do
	local c = Aura.Aspects.BloodMoon[f]
	if c.B > c.G + 0.05 then pink += 1 end
end
check(pink == 0, "Blood Moon is crimson, never magenta (no colour's blue tops its green)")
local bronze = Aura.Aspects.BellBronzeEmber
for _, f in fields do -- bronze-no-verdigris rule: no green-led colour
	local c = bronze[f]
	check(not (c.G > c.R and c.G > c.B), "Bell-Bronze " .. f .. " has no verdigris")
end

-- Dressing
local model = scythe()
local rig = Aura.dress(model)
check(rig.Aspect == Aura.Aspects.BloodMoon, "default aspect")
local base = model:FindFirstChild("blade_base", true)
check(base ~= nil and (base.Position - V3.new(0.46, 0, -4.91)).Magnitude < 1e-3, "blade_base mirrored from tip through blade_mid")
check(rig.Trail.Attachment0 == base and rig.Trail.Attachment1.Name == "tip", "trail runs haft side to tip")
check(math.abs(rig.Trail.Lifetime - 0.4) < 1e-6 and not rig.Trail.Enabled, "trail 0.4 s, off at rest")
check(#rig.Wisps == 2 and rig.Wisps[1].Parent.Name == "blade_mid" and rig.Wisps[2].Parent.Name == "tip", "wisps at blade_mid and tip")
check(rig.Wisps[1].Rate >= 8 and rig.Wisps[1].Rate <= 12 and not rig.Wisps[1].LockedToPart, "wisp rate 8-12, free-floating")
check(rig.Ash.Parent.Name == "collar" and rig.Ash.Rate == 4, "ash at the collar, rate 4")
check(rig.Light.Parent.Name == "collar" and rig.Light.Range == 6 and math.abs(rig.Light.Brightness - 0.6) < 1e-6, "collar light range 6, brightness 0.6")
check(rig.Runes ~= nil and rig.Runes.Material == Scene.Enum.Material.Neon, "runes turn Neon")
for _, d in model:GetDescendants() do
	check(d:IsDescendantOf(model), "everything is parented under the weapon model")
end
check(Aura.dress(scythe(), "Starless").Aspect == Aura.Aspects.Starless, "named aspect")
check(Aura.dress(scythe(), "Unknown").Aspect == Aura.Aspects.BloodMoon, "unknown aspect falls back to Blood Moon")
check(not pcall(Aura.dress, Instance.new("Model")), "a model without attachments is refused")

-- Swing: the trail only in the active frames
Aura.swing(rig, 10, 0.2)
Aura.step(rig, 10.1)
check(rig.Trail.Enabled, "trail on inside the active frames")
check(rig.Edge.Enabled and rig.Edge.Attachment1.Name == "tip" and rig.Edge.Lifetime < rig.Trail.Lifetime and rig.Edge.LightEmission == 1,
	"a hot thin rim at the tip, shorter-lived than the body")
Aura.step(rig, 10.25)
check(not rig.Trail.Enabled, "trail off after them")

-- Runes breathe at 0.5 Hz between the two colours
local b0 = Aura.runeLevel(rig, 0)
local b1 = Aura.runeLevel(rig, 1)
check(math.abs(b0) < 1e-6 and math.abs(b1 - 1) < 1e-6, "breath low at 0 s, high at 1 s (0.5 Hz)")

-- Heavy reap: flare x6 for 0.3 s, runes flash rising over MinRamp and fading back
Aura.reap(rig, 20)
Aura.step(rig, 20.1)
check(rig.Wisps[1].Rate == 60 and rig.Wisps[2].Rate == 60, "wisps flare to x6")
check(math.abs(rig.Trail.Lifetime - 0.6) < 1e-6, "the reap's trail lasts 0.6 s")
check(rig.Ash.Rate == 4, "ash does not flare")
local _, f0 = Aura.runeLevel(rig, 20)
local _, fRise = Aura.runeLevel(rig, 20 + 0.35 / 2)
local _, fPeak = Aura.runeLevel(rig, 20.35)
local _, fEnd = Aura.runeLevel(rig, 20.35 + 0.61)
check(f0 == 0 and math.abs(fRise - 0.5) < 1e-6 and math.abs(fPeak - 1) < 1e-6 and fEnd == 0, "flash ramps up over MinRamp, back down after")
local steepest = 0
for i = 0, 200 do
	local _, a = Aura.runeLevel(rig, 20 + i / 200)
	local _, b = Aura.runeLevel(rig, 20 + (i + 1) / 200)
	steepest = math.max(steepest, math.abs(b - a) * 200)
end
check(steepest <= 1 / 0.35 + 1e-6, "no rune change faster than full scale per MinRamp")
Aura.step(rig, 20.4)
check(rig.Wisps[1].Rate == 10, "flare ends after 0.3 s")

-- Distance: other players' scythes halve past 40 studs and stop past 80; your own is always full
Aura.step(rig, 30, 60)
check(rig.Wisps[1].Rate == 5 and rig.Light.Enabled, "half rate past 40")
Aura.step(rig, 30, 90)
check(rig.Wisps[1].Rate == 0 and rig.Ash.Rate == 0 and not rig.Light.Enabled, "off past 80")
Aura.swing(rig, 30, 1)
Aura.step(rig, 30.1, 90)
check(not rig.Trail.Enabled, "no trail past 80")
Aura.step(rig, 30.2, nil)
check(rig.Wisps[1].Rate == 10 and rig.Trail.Enabled, "own scythe is full")

-- Reduced effects: half the smoke, no flare
reduced = true
Aura.reap(rig, 40)
Aura.step(rig, 40.1)
check(rig.Wisps[1].Rate == 5, "reduced: half rate and no flare")
reduced = false

-- Cleanup
Aura.undress(rig)
local left = 0
for _, d in model:GetDescendants() do
	if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("PointLight") then left += 1 end
end
check(left == 0, "undress removes every effect")

print(string.format("scythe_aura: %d passed, %d failed", passed, failed))
if failed > 0 then error("scythe_aura failed") end
