--!strict
-- Server-authored enemy silhouettes for the opening regions, in the same welded-part language as
-- the player's FighterAppearance (no uploaded imagery). Each look colours the rig's body (skin vs.
-- cloth) and builds an "AsuraAttire" folder; CharacterService's tint skips that folder so boss
-- phase recolours never flatten the clothing.
local Appearance = require(script.Parent:WaitForChild("FighterAppearance") :: ModuleScript)
local Kit = require(script.Parent:WaitForChild("SanctuaryKit") :: ModuleScript) -- the captain's lantern mesh

local gear = Appearance.Gear
local EnemyAppearance = {}

local FABRIC, METAL, WOOD = Enum.Material.Fabric, Enum.Material.Metal, Enum.Material.Wood
local EMBER = Color3.fromRGB(255, 70, 40)

type Parts = { Head: BasePart, Torso: BasePart, Waist: BasePart, Model: Model, Outfit: Folder }

local function limb(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function colorBody(model: Model, skin: Color3, cloth: Color3)
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") and item.Name ~= "HumanoidRootPart" and item.Name ~= "AsuraWeapon" then
			local bare = item.Name == "Head" or string.find(item.Name, "Hand") ~= nil
			item.Color = if bare then skin else cloth
			-- Fabric's weave reads as wicker on whole limbs; keep it for the smaller attire pieces.
			item.Material = Enum.Material.SmoothPlastic
		end
	end
end

-- Corruption reads through the eyes: two faint embers under the brow.
local function emberEyes(p: Parts)
	local h = p.Head.Size
	for side = -1, 1, 2 do
		local eye = gear(p.Outfit, p.Head, "EmberEye", Vector3.new(0.13, 0.06, 0.05), CFrame.new(side * h.X * 0.18, h.Y * 0.08, -h.Z * 0.5 - 0.01), EMBER, Enum.Material.Neon)
		eye.CastShadow = false
	end
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = EMBER, 0.6, 5, false
	light.Parent = p.Head
end

local function splitSkirt(p: Parts, front: Color3, back: Color3, length: number)
	local w = p.Waist.Size
	for side = -1, 1, 2 do
		gear(p.Outfit, p.Waist, "RaggedSkirtBack", Vector3.new(w.X * 0.5, length, 0.12),
			CFrame.new(side * w.X * 0.26, -length * 0.5 - 0.1, w.Z * 0.5 + 0.08) * CFrame.Angles(math.rad(-7), 0, side * math.rad(6)), back, FABRIC)
		gear(p.Outfit, p.Waist, "RaggedSkirtFront", Vector3.new(w.X * 0.42, length * 0.8, 0.12),
			CFrame.new(side * w.X * 0.28, -length * 0.4 - 0.1, -w.Z * 0.5 - 0.08) * CFrame.Angles(math.rad(7), 0, side * math.rad(-8)), front, FABRIC)
	end
end

local LOOKS: { [string]: (p: Parts) -> () } = {
	-- Fallen temple monk: ash-grey skin, rust kasaya over one shoulder, rope belt, prayer beads.
	CorruptWanderingMonk = function(p)
		local rust, robe, rope = Color3.fromRGB(96, 40, 26), Color3.fromRGB(46, 34, 28), Color3.fromRGB(120, 104, 78)
		colorBody(p.Model, Color3.fromRGB(104, 98, 92), robe)
		local t, w = p.Torso.Size, p.Waist.Size
		gear(p.Outfit, p.Torso, "KasayaDrape", Vector3.new(t.X * 0.62, t.Y * 1.25, t.Z + 0.16),
			CFrame.new(-t.X * 0.12, 0, 0) * CFrame.Angles(0, 0, math.rad(24)), rust, FABRIC)
		gear(p.Outfit, p.Waist, "RopeBelt", Vector3.new(w.X + 0.12, 0.2, w.Z + 0.12), CFrame.new(0, 0.1, 0), rope, FABRIC)
		for bead = 0, 11 do
			local a = bead / 12 * math.pi * 2
			local b = gear(p.Outfit, p.Torso, "PrayerBead", Vector3.new(0.17, 0.17, 0.17),
				CFrame.new(math.sin(a) * t.X * 0.36, t.Y * 0.36 - math.abs(math.cos(a)) * 0.25, -math.cos(a) * t.Z * 0.55), Color3.fromRGB(34, 26, 22), WOOD)
			b.Shape = Enum.PartType.Ball
		end
		splitSkirt(p, robe, rust:Lerp(robe, 0.5), 1.25)
		-- Brawler role: bare forearms bound in stained wraps and iron-knuckled fists.
		for _, name in { "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand" } do
			local arm = limb(p.Model, name)
			if arm then
				local fist = string.find(name, "Hand") ~= nil
				gear(p.Outfit, arm, if fist then "IronKnuckles" else "StainedWraps", arm.Size + (if fist then Vector3.new(0.18, 0.12, 0.18) else Vector3.new(0.06, -0.2, 0.06)),
					CFrame.new(), if fist then Color3.fromRGB(70, 66, 62) else Color3.fromRGB(112, 100, 84), if fist then METAL else FABRIC)
			end
		end
		emberEyes(p)
	end,
	-- Ash Pagoda guard: dark iron lamellar, pauldrons, black kasa and a tattered cloak.
	CursedSwordsman = function(p)
		local iron, cloth, straw = Color3.fromRGB(66, 66, 70), Color3.fromRGB(24, 24, 28), Color3.fromRGB(58, 48, 34)
		colorBody(p.Model, Color3.fromRGB(88, 80, 74), cloth)
		local t, h = p.Torso.Size, p.Head.Size
		for row = 0, 3 do
			gear(p.Outfit, p.Torso, "Lamellar", Vector3.new(t.X + 0.14, t.Y * 0.22, t.Z + 0.14),
				CFrame.new(0, t.Y * (0.33 - row * 0.22), 0), if row % 2 == 0 then iron else iron:Lerp(cloth, 0.3), METAL)
		end
		for side = -1, 1, 2 do
			gear(p.Outfit, p.Torso, "Pauldron", Vector3.new(0.9, 0.22, t.Z + 0.35),
				CFrame.new(side * (t.X * 0.5 + 0.3), t.Y * 0.42, 0) * CFrame.Angles(0, 0, side * math.rad(-22)), iron, METAL)
		end
		for tier = 0, 9 do
			local radius = 1.6 * (1 - tier / 10.5)
			gear(p.Outfit, p.Head, "BlackKasa", Vector3.new(0.09, radius * 2, radius * 2),
				CFrame.new(0, h.Y * 0.42 + tier * 0.1, 0) * CFrame.Angles(0, 0, math.pi * 0.5), straw:Lerp(cloth, tier / 12), WOOD, true)
		end
		gear(p.Outfit, p.Torso, "TatteredCloak", Vector3.new(t.X * 1.05, t.Y * 2.1, 0.1),
			CFrame.new(0, -t.Y * 0.45, t.Z * 0.5 + 0.12) * CFrame.Angles(math.rad(-6), 0, 0), Color3.fromRGB(34, 22, 22), FABRIC)
		splitSkirt(p, cloth, iron, 1.1)
		-- Swordsman role: the dao's lacquered scabbard rides the left hip.
		gear(p.Outfit, p.Waist, "Scabbard", Vector3.new(0.22, 0.4, 3.4), CFrame.new(-p.Waist.Size.X * 0.62, -0.2, 0.3) * CFrame.Angles(math.rad(-28), 0, 0), Color3.fromRGB(40, 22, 20), WOOD)
		emberEyes(p)
	end,
	-- Salt Compact digger: a working man in from the forecourt after dark. Dark head wrap over a pale face cloth (the
	-- read at fight distance), sand linen tunic, satchel on a chest strap, a clay oil lamp at the belt, spoil to the knee.
	GraveRobberDigger = function(p)
		local wrap, face, tunic = Color3.fromRGB(78, 50, 36), Color3.fromRGB(222, 212, 190), Color3.fromRGB(156, 140, 112)
		local wool, cord, spoil = Color3.fromRGB(70, 60, 50), Color3.fromRGB(104, 84, 58), Color3.fromRGB(196, 170, 128)
		colorBody(p.Model, Color3.fromRGB(150, 112, 84), wool)
		local t, h, w = p.Torso.Size, p.Head.Size, p.Waist.Size
		gear(p.Outfit, p.Head, "HeadWrap", Vector3.new(h.X + 0.12, h.Y * 0.5, h.Z + 0.12), CFrame.new(0, h.Y * 0.3, 0), wrap, FABRIC)
		gear(p.Outfit, p.Head, "WrapTail", Vector3.new(0.32, 0.9, 0.12), CFrame.new(h.X * 0.17, -h.Y * 0.08, h.Z * 0.55) * CFrame.Angles(math.rad(8), 0, math.rad(-6)), wrap, FABRIC)
		gear(p.Outfit, p.Head, "FaceCloth", Vector3.new(h.X + 0.06, h.Y * 0.36, h.Z + 0.06), CFrame.new(0, -h.Y * 0.25, 0), face, FABRIC)
		gear(p.Outfit, p.Torso, "LinenTunic", Vector3.new(t.X + 0.12, t.Y * 0.95, t.Z + 0.12), CFrame.new(0, -0.05, 0), tunic, FABRIC)
		gear(p.Outfit, p.Waist, "CordBelt", Vector3.new(w.X + 0.1, 0.22, w.Z + 0.12), CFrame.new(0, 0.06, 0), cord, FABRIC)
		for side = -1, 1, 2 do
			gear(p.Outfit, p.Torso, "SatchelStrap", Vector3.new(0.22, t.Y * 1.35, 0.1), CFrame.new(0, 0, side * (t.Z * 0.5 + 0.07)) * CFrame.Angles(0, 0, side * math.rad(-38)), Color3.fromRGB(84, 58, 40), FABRIC)
		end
		gear(p.Outfit, p.Waist, "Satchel", Vector3.new(0.75, 0.75, 0.42), CFrame.new(-w.X * 0.58, -0.35, -0.05) * CFrame.Angles(0, 0, math.rad(4)), Color3.fromRGB(150, 128, 96), FABRIC)
		local lamp = gear(p.Outfit, p.Waist, "OilLamp", Vector3.new(0.26, 0.34, 0.26), CFrame.new(w.X * 0.45, -0.62, -w.Z * 0.45), Color3.fromRGB(150, 88, 58), Enum.Material.Slate)
		local light = Instance.new("PointLight") -- one small light per figure: a camp of four stays cheap
		light.Color, light.Brightness, light.Range, light.Shadows = Color3.fromRGB(255, 170, 90), 0.6, 6, false
		light.Parent = lamp
		for _, side in { "Left", "Right" } do
			for _, part in { "LowerArm", "LowerLeg" } do
				local l = limb(p.Model, side .. part)
				if l then gear(p.Outfit, l, "Wraps", l.Size + Vector3.new(0.06, -0.2, 0.06), CFrame.new(), Color3.fromRGB(166, 148, 116), FABRIC) end
			end
			local shin, thigh = limb(p.Model, side .. "LowerLeg"), limb(p.Model, side .. "UpperLeg")
			if shin then gear(p.Outfit, shin, "SpoilDust", Vector3.new(shin.Size.X + 0.1, shin.Size.Y * 0.42, shin.Size.Z + 0.1), CFrame.new(0, -shin.Size.Y * 0.3, 0), spoil, Enum.Material.Sand) end
			if thigh then gear(p.Outfit, thigh, "KneeDirt", Vector3.new(thigh.Size.X + 0.06, 0.35, 0.3), CFrame.new(0, -thigh.Size.Y * 0.37, -thigh.Size.Z * 0.37), spoil, Enum.Material.Sand) end
		end
	end,
	-- Compact crew captain: clearly senior and darker than his diggers. Tall black head wrap, face bare (he does not
	-- dig), long wool coat under a sacking mantle, the Compact's salt sash and weigher's token, a ledger case, and the
	-- crew's bronze lantern (the Bellwood kit mesh, scaled) on his back.
	GraveRobberCaptain = function(p)
		local black, coat, mantle = Color3.fromRGB(28, 24, 22), Color3.fromRGB(44, 36, 30), Color3.fromRGB(116, 96, 70)
		local leather, bronze = Color3.fromRGB(70, 46, 30), Color3.fromRGB(128, 96, 52)
		colorBody(p.Model, Color3.fromRGB(140, 104, 78), coat)
		local t, h, w = p.Torso.Size, p.Head.Size, p.Waist.Size
		gear(p.Outfit, p.Head, "TallWrap", Vector3.new(h.X + 0.16, h.Y * 0.75, h.Z + 0.16), CFrame.new(0, h.Y * 0.5, 0), black, FABRIC)
		gear(p.Outfit, p.Head, "WrapBand", Vector3.new(h.X + 0.24, 0.18, h.Z + 0.24), CFrame.new(0, h.Y * 0.2, 0), Color3.fromRGB(96, 70, 40), FABRIC)
		gear(p.Outfit, p.Head, "LoweredFaceCloth", Vector3.new(h.X + 0.08, 0.3, h.Z + 0.08), CFrame.new(0, -h.Y * 0.62, 0), Color3.fromRGB(214, 204, 182), FABRIC)
		gear(p.Outfit, p.Torso, "WoolCoat", Vector3.new(t.X + 0.24, t.Y * 1.02, t.Z + 0.24), CFrame.new(0, -0.02, 0), coat, FABRIC)
		gear(p.Outfit, p.Waist, "CoatSkirt", Vector3.new(w.X + 0.2, 1.9, w.Z + 0.24), CFrame.new(0, -0.85, 0), coat, FABRIC)
		gear(p.Outfit, p.Torso, "SackMantle", Vector3.new(t.X + 0.75, 0.34, t.Z + 0.5), CFrame.new(0, t.Y * 0.46, 0), mantle, FABRIC)
		gear(p.Outfit, p.Torso, "CompactSash", Vector3.new(t.X + 0.32, 0.32, t.Z + 0.32), CFrame.new(0, -t.Y * 0.38, 0), Color3.fromRGB(232, 230, 222), FABRIC)
		gear(p.Outfit, p.Torso, "WeigherToken", Vector3.new(0.36, 0.36, 0.1), CFrame.new(t.X * 0.18, -t.Y * 0.38, -t.Z * 0.5 - 0.2), bronze, METAL)
		gear(p.Outfit, p.Waist, "LedgerCase", Vector3.new(0.62, 0.84, 0.24), CFrame.new(w.X * 0.6, -0.42, -0.2) * CFrame.Angles(0, 0, math.rad(-5)), leather, FABRIC)
		for _, side in { "Left", "Right" } do
			local arm = limb(p.Model, side .. "LowerArm")
			if arm then gear(p.Outfit, arm, "Bracer", arm.Size + Vector3.new(0.1, -0.15, 0.1), CFrame.new(), leather, FABRIC) end
		end
		-- The lantern: the uploaded Bellwood Lantern_Hanging scaled to about 0.9 studs; a bronze box if the kit is absent.
		local back = p.Torso.CFrame * CFrame.new(t.X * 0.28, -t.Y * 0.35, t.Z * 0.5 + 0.28)
		local lantern = Kit.place(p.Outfit, "Lantern_Hanging", back, 0.12, false)
		local glowPart: BasePart
		if lantern and lantern:FindFirstChildWhichIsA("BasePart") then
			for _, part in lantern:GetChildren() do
				if part:IsA("BasePart") then
					part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
					local weld = Instance.new("WeldConstraint")
					weld.Part0, weld.Part1 = p.Torso, part
					weld.Parent = part
				end
			end
			glowPart = (lantern:FindFirstChild("Lantern_Hanging__Glow") or lantern:FindFirstChildWhichIsA("BasePart")) :: BasePart
		else
			if lantern then lantern:Destroy() end
			glowPart = gear(p.Outfit, p.Torso, "Lantern", Vector3.new(0.4, 0.62, 0.4), p.Torso.CFrame:ToObjectSpace(back) * CFrame.new(0, 0.31, 0), bronze, METAL)
		end
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = Color3.fromRGB(255, 176, 96), 0.8, 8, false
		light.Parent = glowPart
	end,
	-- Sparring Phantom: a translucent jade training spirit with a white sash; never mistaken for a foe.
	SparringPhantom = function(p)
		local jade = Color3.fromRGB(150, 220, 196)
		colorBody(p.Model, jade, jade)
		for _, item in p.Model:GetChildren() do
			if item:IsA("BasePart") and item.Name ~= "HumanoidRootPart" then item.Transparency, item.Material = 0.35, Enum.Material.Glass end
		end
		local sash = gear(p.Outfit, p.Waist, "TrainingSash", p.Waist.Size + Vector3.new(0.14, 0.2, 0.14), CFrame.new(), Color3.fromRGB(240, 240, 232), FABRIC)
		sash.Transparency = 0.1
		local glow = Instance.new("PointLight")
		glow.Color, glow.Brightness, glow.Range, glow.Shadows = jade, 0.8, 8, false
		glow.Parent = p.Torso
	end,
}

function EnemyAppearance.Has(definition: string?): boolean
	return definition ~= nil and LOOKS[definition] ~= nil
end

-- Returns true when a look was applied; callers fall back to the flat body tint otherwise.
function EnemyAppearance.Apply(model: Model, definition: string?): boolean
	local build = if definition then LOOKS[definition] else nil
	local head, torso = limb(model, "Head"), limb(model, "UpperTorso") or limb(model, "Torso")
	local waist = limb(model, "LowerTorso") or torso
	if not build or not head or not torso or not waist then
		return false
	end
	local outfit = Instance.new("Folder")
	outfit.Name = "AsuraAttire"
	outfit.Parent = model
	build({ Head = head, Torso = torso, Waist = waist, Model = model, Outfit = outfit })
	return true
end

return table.freeze(EnemyAppearance)
