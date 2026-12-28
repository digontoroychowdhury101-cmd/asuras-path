--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/BossSkin
-- Production skin binding. A template is a Model in ServerStorage.AsuraAssets named by
-- CostumeSchema.templates (AsuraBoss_<LookKey>_P<phase>, then AsuraBoss_<LookKey>, then the legacy
-- encounter names). Each MeshPart carries an AsuraBone attribute (R15 limb, or HumanoidRootPart for
-- creatures) and an AsuraBind Attachment aligned to that limb; skin geometry never collides,
-- queries or touches. Audit (batch 11): the library held no AsuraBoss_* templates at all, both
-- Twins resolved the same encounter template, and a missing/invalid template returned silently, so
-- every boss showed its bare block rig. Now each actor resolves its own look key, every outcome is
-- written to the AsuraSkinStatus attribute (and warned once), and the authored CostumeKit look
-- remains the visible fallback until a valid template is imported.
local ServerStorage = game:GetService("ServerStorage")
local Schema = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared.CostumeSchema)
local Rigs = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared.BossRigs)
local Pbr = require(script.Parent.PbrAssets)
local Scenes = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared.AnselmScenes)
local Bodies = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared.BossBodies)

local Skin = {}

-- (3 Dec 2026) A skin with its own proportions (Bodies.ByTemplate) brings its own hurt capsules and world hull, so a hit
-- on the body players see in that phase is a hit the server sees; a skin without one puts the archetype's body back.
-- Both are scaled with the actor, as at spawn (BossAppearance.apply, CharacterService.ScaleEnemy).
local function applyBody(actor: Model, templateName: string)
	local key = Bodies.ByTemplate[templateName]
	local current = actor:GetAttribute("AsuraBody")
	if key == current then return end
	local archetype = actor:GetAttribute("AsuraArchetype")
	local bodyKey = key or (if type(archetype) == "string" then archetype else nil)
	local shape = if bodyKey then Bodies.shape(bodyKey) else nil
	local spec = if bodyKey then (Bodies.Hulls :: any)[bodyKey] else nil
	if not shape then return end
	local Characters = require(script.Parent:WaitForChild("CharacterService") :: ModuleScript) :: any
	local id = Characters.GetEntityByModel(actor)
	if not id then return end
	local scale = actor:GetScale()
	Characters.ScaleEnemy(id, scale, shape)
	local hull = actor:FindFirstChild("AsuraHull")
	local weld = hull and hull:FindFirstChild("AsuraBind")
	if spec and hull and hull:IsA("BasePart") and weld and weld:IsA("Weld") then
		hull.Size = Vector3.new(spec[1], spec[2], spec[3]) * scale
		weld.C0 = CFrame.new(Vector3.new(spec[4], spec[5], spec[6]) * scale)
	end
	actor:SetAttribute("AsuraBody", key)
end
local reported: { [string]: boolean } = {}

local function report(actor: Model, status: string)
	actor:SetAttribute("AsuraSkinStatus", status)
	local key = tostring(actor:GetAttribute("AsuraLookKey")) .. "|" .. status
	if not reported[key] and string.sub(status, 1, 9) ~= "Template:" then
		reported[key] = true
		warn("[Asura AV] " .. actor.Name .. " skin " .. status)
	end
end

-- A newer body that waits for its own switch: without this Workspace attribute it stays unused, also when it lies in the library (Studio saves Edit by itself).
local SWITCHED: { [string]: string } = { AsuraBoss_GrandmasterShen_P1_V1 = "AsuraAnselmBody", AsuraBoss_GrandmasterShen_P2_V1 = "AsuraAnselmBody" }

-- The candidate names for this actor and the first one present in the library. A foe's newer body (the same name with _V1) takes the old one's place
-- wherever he stands, from the moment it is in the library. AsuraStockBody keeps the old one: an actor who borrows the look but fights with a held weapon.
function Skin.resolve(library: Instance?, actor: Model): (Model?, { string })
	local encounter = actor:GetAttribute("AsuraEncounter")
	local key = actor:GetAttribute("AsuraLookKey")
	local phase = actor:GetAttribute("AsuraBossPhase")
	local set = actor:GetAttribute("AsuraAnimationSet")
	local lookKey = if type(key) == "string" then key elseif type(encounter) == "string" then encounter else actor.Name
	local names = Schema.templates(lookKey, if type(phase) == "number" then phase else 1,
		if type(encounter) == "string" then encounter else nil, if type(set) == "string" then set else nil)
	for _, name in names do
		local newer = if library and not actor:GetAttribute("AsuraStockBody") then library:FindFirstChild(name .. "_V1") else nil
		if newer and SWITCHED[newer.Name] and workspace:GetAttribute(SWITCHED[newer.Name]) ~= true then newer = nil end
		local found = newer or (library and library:FindFirstChild(name))
		if found and found:IsA("Model") then return found, names end
	end
	return nil, names
end

-- Loads the next form's meshes and maps ahead of its reveal: one copy per template in ReplicatedStorage (not the world, never rendered) that every
-- client preloads (ShenPresentation), so the swap under the camera never shows untextured geometry. Bounded: at most one copy per template, ever.
function Skin.prewarm(actor: Model, library: Instance?, phase: number)
	local look = actor:GetAttribute("AsuraLookKey")
	local template = library and type(look) == "string" and library:FindFirstChild("AsuraBoss_" .. look .. "_P" .. (phase + 1))
	if not template or not template:IsA("Model") then return end
	local replicated = game:GetService("ReplicatedStorage")
	local folder = replicated:FindFirstChild("AsuraSkinPrewarm")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "AsuraSkinPrewarm"
		folder.Parent = replicated
	end
	if not folder:FindFirstChild(template.Name) then template:Clone().Parent = folder end
end

local STAGED = "AsuraBossSkinStaged"
-- (11 Dec) Cairn's raised arm opens see-through gaps in his back; drawn double-sided they read as dark stone (Play probe:
-- frame time 16.67 ms off, 16.68 ms on)
-- (19 Dec) Skarn's wing membranes are single sheets: from behind or below the near wing vanished (W41 probe, pair_fill)
-- (20 Dec) all 16 of Skarn's chunks double-sided cost up to 1.6 ms render CPU (W42): only the six that are mostly membrane
-- (rig chunks SM_06, 08-12 by wing-bone weight share, imported as these names) draw their back faces
-- (20 Dec) plus his neck chunks SM_04/05 (model.005/006): the most decimation holes over 3 px of any single-sided chunk;
-- stopgap until the closed jaw rig (work/wyrm_v/jaw/upload4) replaces the skin
local DOUBLE_SIDED = { AsuraBoss_SlumberingTitan_P1 = true, AsuraBoss_AzureWyrm_P1 = {
	["model.005"] = true, ["model.006"] = true, ["model.007"] = true, ["model.009"] = true, ["model.010"] = true, ["model.011"] = true, ["model.012"] = true, ["model.013"] = true } }

-- A clone of the template, scaled to the actor and bound to its limbs; nil and the reason if a piece cannot be bound.
local function bindClone(actor: Model, template: Model): (Model?, string?, boolean, boolean)
	local rig = actor:GetAttribute("AsuraRig")
	local required = Schema.RequiredBones[if type(rig) == "string" then rig else "Humanoid"] or Schema.RequiredBones.Humanoid
	local model = template:Clone()
	model:ScaleTo(actor:GetScale())
	local coverage: { [string]: boolean } = {}
	-- a body that is its own weapon (the Titan's stone fists) says so on the template: no costume weapon or held blade shows
	local ownsWeapon, anySkinned = template:GetAttribute("AsuraOwnsWeapon") == true, false
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		if part:GetAttribute("AsuraRole") == "Glow" then part.CastShadow = false end
		-- three beads float round the head of his sculpted second form; since the change tears his rosary (AnselmScenes) he wears none
		if string.find(part.Name, "^Shen2_Bead%d") and Scenes.on("Change") then part.Transparency, part.CastShadow = 1, false end
		part.Anchored, part.Massless, part.CanCollide, part.CanQuery, part.CanTouch = false, true, false, false, false
		if not part:IsA("MeshPart") then continue end
		local sided = DOUBLE_SIDED[template.Name]
		if sided == true or (sided and sided[part.Name]) then part.DoubleSided = true end
		local bone = part:GetAttribute("AsuraBone")
		local limb = if type(bone) == "string" then actor:FindFirstChild(bone) else nil
		local bind = part:FindFirstChild("AsuraBind")
		local skinned = part:GetAttribute("AsuraSkinned") == "true"
		if not limb or not limb:IsA("BasePart") or not bind or not bind:IsA("Attachment") then
			model:Destroy()
			return nil, part.Name .. " unbound (AsuraBone " .. tostring(bone) .. ")", false, false
		end
		coverage[bone :: string] = true
		ownsWeapon = ownsWeapon or part:GetAttribute("AsuraRole") == "Weapon"
		part.CFrame = limb.CFrame * bind.CFrame:Inverse()
		if skinned then -- one skeleton carries all the limbs. Roblox skins parts together through a Weld or Motor6D, so the piece holds to the root by a Weld; BossCloth drives the bones
			anySkinned = true
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0, weld.Parent = limb, part, bind.CFrame:Inverse(), part
		else
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = limb, part, part
		end
	end
	for _, bone in (if anySkinned then {} else required) do
		if not coverage[bone] then
			model:Destroy()
			return nil, "missing " .. bone, false, false
		end
	end
	model:SetAttribute("Template", template.Name)
	return model, nil, ownsWeapon, anySkinned
end

-- (2026-11-06) The next form, staged before its reveal. A phase change used to destroy the old skin and parent the new one in the same server step,
-- so clients drew the boss with half his pieces for several frames while the rest replicated, then stalled on first use of the new meshes and maps:
-- the "white, see-through" swap. The transition (AIService, Transition.Reveal) now binds the next form hidden as soon as it begins; every piece and
-- bone reaches every client and BossCloth starts simulating it, and attach() at the reveal shows it and removes the old skin in one step.
-- Bounded: one staged skin per actor, replaced or removed by the next attach (a reset drops it).
function Skin.stage(actor: Model, phase: number): boolean
	local library = ServerStorage:FindFirstChild("AsuraAssets")
	local look = actor:GetAttribute("AsuraLookKey")
	local template = library and type(look) == "string" and library:FindFirstChild("AsuraBoss_" .. look .. "_P" .. phase)
	if not template or not template:IsA("Model") then return false end
	local existing = actor:FindFirstChild(STAGED)
	if existing then
		if existing:GetAttribute("Template") == template.Name then return true end
		existing:Destroy()
	end
	if not Pbr.validate(template) then return false end
	local model, _, ownsWeapon, anySkinned = bindClone(actor, template)
	if not model then return false end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part:SetAttribute("AsuraStagedT", part.Transparency)
			part:SetAttribute("AsuraStagedShadow", part.CastShadow)
			part.Transparency, part.CastShadow = 1, false
		end
	end
	model:SetAttribute("OwnsWeapon", ownsWeapon)
	model:SetAttribute("AsuraAnySkinned", anySkinned)
	model.Name, model.Parent = STAGED, actor
	if anySkinned then game:GetService("CollectionService"):AddTag(model, "AsuraSkinnedBoss") end
	return true
end

function Skin.attach(actor: Model): boolean
	local library = ServerStorage:FindFirstChild("AsuraAssets")
	local phase = actor:GetAttribute("AsuraBossPhase")
	Skin.prewarm(actor, library, if type(phase) == "number" then phase else 1)
	local template, names = Skin.resolve(library, actor)
	local old = actor:FindFirstChild("AsuraBossSkin")
	local staged = actor:FindFirstChild(STAGED)
	if template and old and old:GetAttribute("Template") == template.Name then return true end
	if staged and (not template or staged:GetAttribute("Template") ~= template.Name) then -- staged for a form this actor is not becoming (a reset): drop it
		staged:Destroy()
		staged = nil
	end
	if not template then
		if not old then report(actor, "Fallback:Costume (no " .. names[1] .. " or " .. names[2] .. ")") end
		return old ~= nil
	end
	local valid, reason = Pbr.validate(template)
	if not valid then report(actor, "Invalid:" .. template.Name .. " " .. tostring(reason)); return false end
	-- a sculpt that does not share the stock joints moves the pivots and adds its helper bones before any piece is placed
	local rigDef = (Rigs.ByTemplate :: { [string]: Rigs.Def })[template.Name]
	if rigDef then
		local applied, why = Rigs.apply(actor, rigDef)
		if not applied then report(actor, "Invalid:" .. template.Name .. " " .. tostring(why)); return false end
	end
	local model: Model, ownsWeapon: boolean, anySkinned: boolean
	if staged and staged:IsA("Model") then
		model, ownsWeapon, anySkinned = staged, staged:GetAttribute("OwnsWeapon") == true, staged:GetAttribute("AsuraAnySkinned") == true
	else
		local built, why, owns, skinnedAny = bindClone(actor, template)
		if not built then report(actor, "Invalid:" .. template.Name .. " " .. tostring(why)); return false end
		model, ownsWeapon, anySkinned = built, owns, skinnedAny
	end
	if anySkinned then
		game:GetService("CollectionService"):AddTag(model, "AsuraSkinnedBoss") -- BossCloth on every client; ends with the skin
		-- effect points on a limb ride that limb, in its rest frame; the old form's go with its limbs' next attach
		local rest = if rigDef then Rigs.rest(actor, rigDef) else {}
		for _, point in model:GetDescendants() do
			local name = if point:IsA("Attachment") then point:GetAttribute("AsuraFxLimb") else nil
			local limb = if type(name) == "string" then actor:FindFirstChild(name) else nil
			if limb and rest[name :: string] then
				local old_ = limb:FindFirstChild(point.Name)
				if old_ then old_:Destroy() end
				local attachment = point :: Attachment
				local bind = (attachment.Parent :: BasePart):FindFirstChild("AsuraBind") :: Attachment
				attachment.CFrame = rest[name :: string]:Inverse() * bind.CFrame:Inverse() * attachment.CFrame
				attachment.Parent = limb
			end
		end
	end
	-- A template that carries its own weapon meshes (AsuraRole=Weapon) replaces the costume weapon too;
	-- otherwise the costume weapon stays visible, so the drawn blade never doubles or vanishes.
	model:SetAttribute("OwnsWeapon", ownsWeapon)
	if anySkinned and not (rigDef and rigDef.FreeTurn) then actor:SetAttribute("AsuraTurnRate", Rigs.TurnRate) end
	-- the swap is one step: the old form goes and the new one shows together, so no client draws a half-built body
	if old then old:Destroy() end
	if model == staged then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				local t, shadow = part:GetAttribute("AsuraStagedT"), part:GetAttribute("AsuraStagedShadow")
				part.Transparency, part.CastShadow = if type(t) == "number" then t else 0, shadow ~= false
				part:SetAttribute("AsuraStagedT", nil)
				part:SetAttribute("AsuraStagedShadow", nil)
			end
		end
		model.Name = "AsuraBossSkin"
	else
		model.Name, model.Parent = "AsuraBossSkin", actor
	end
	for _, part in actor:GetDescendants() do
		if part:IsA("BasePart") and not part:IsDescendantOf(model) and (ownsWeapon or (part.Name ~= "AsuraWeapon" and not part:FindFirstAncestor("ArsenalWeapon")
			and part:GetAttribute("AsuraRole") ~= "Weapon")) then
			part.Transparency, part.CastShadow = 1, false
		elseif not ownsWeapon and part:GetAttribute("AsuraRole") == "Weapon" and part:IsDescendantOf(actor:FindFirstChild("AsuraAttire") or model) then
			-- a weapon-owning skin of the previous phase may have hidden this phase's costume weapon
			local tag, base = part:GetAttribute("AsuraPhase"), part:GetAttribute("AsuraOpacity")
			if tag == nil or tag == (phase or 1) then part.Transparency = if type(base) == "number" then base else 0 end
		end
	end
	actor:SetAttribute("AsuraClipSet", if rigDef then rigDef.Clips else nil)
	applyBody(actor, template.Name)
	report(actor, "Template:" .. template.Name)
	return true
end

return Skin
