--!nonstrict
-- Unmapped Studio-only client half of tools/qa/UiMultiClient.server.luau (December 2026 UI rebuild, two real clients).
-- Observational: from its first line it polls for the title (so a title that is gone by report time is still seen), then
-- on the server's "Report" cue it reports the title kit, the forged HUD, how every character looks from this client, and
-- whether another player's private GUI is visible. It changes nothing in the game.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local player = Players.LocalPlayer
local event = RS:WaitForChild("UiQA", 120)
if not event or not game:GetService("RunService"):IsStudio() then return end

-- Title poll, started at once and kept for ~25 s. Instance names:
--   AsurasPathLoading  src/loading/Loading.client.luau:26 (ScreenGui in PlayerGui)
--   AsuraTitle         src/client/Controllers/TitleScreen.luau:48 (ScreenGui in PlayerGui)
--   AsuraTitleScene    src/loading/TitleScene.luau:761 (Folder, parented to Workspace at :801)
local seen = { loading = false, title = false, scene = false, firstAt = nil, polls = 0 }
local t0 = os.clock()
task.spawn(function()
	while os.clock() - t0 < 25 do
		seen.polls += 1
		local pg = player:FindFirstChild("PlayerGui")
		local l = pg ~= nil and pg:FindFirstChild("AsurasPathLoading") ~= nil
		local t = pg ~= nil and pg:FindFirstChild("AsuraTitle") ~= nil
		local s = workspace:FindFirstChild("AsuraTitleScene") ~= nil
		seen.loading, seen.title, seen.scene = seen.loading or l, seen.title or t, seen.scene or s
		if (l or t or s) and not seen.firstAt then seen.firstAt = os.clock() - t0 end
		task.wait(0.1)
	end
end)

-- Kit: ReplicatedFirst.AsurasTitle.TitleKit with five MeshParts (src/loading/TitleScene.luau:147 FIELD_PIECES, :201 torii/mound).
local KIT = { "SM_TitleTorii", "SM_TitleMound", "SM_TitleGround_C", "SM_TitleGround_L", "SM_TitleGround_R" }
local function kitReport()
	local folder = ReplicatedFirst:FindFirstChild("AsurasTitle")
	local kit = folder and folder:FindFirstChild("TitleKit")
	local found, missing = {}, {}
	for _, name in KIT do
		local piece = kit and kit:FindFirstChild(name)
		if piece and piece:IsA("MeshPart") then table.insert(found, name) else table.insert(missing, name) end
	end
	return { folder = folder ~= nil, kit = kit ~= nil, found = found, missing = missing }
end

-- Attire: FighterAppearance.Apply builds Folder "AsuraAttire" of Parts (src/server/FighterAppearance.luau:115); attributes
-- are Appearance.Attributes (:22) AsuraSkin/AsuraHair/AsuraWrap/AsuraAccessory, plus Trunks and Gloves (CharacterService.luau:746-747).
-- ArmorSkin's folder is "AsuraArmor" (src/server/ArmorSkin.luau:10).
local ATTRS = { "AsuraSkin", "AsuraHair", "AsuraWrap", "AsuraAccessory", "Trunks", "Gloves" }
local function view(character)
	if not character then return { character = false } end
	local attire = character:FindFirstChild("AsuraAttire")
	local armor = character:FindFirstChild("AsuraArmor")
	local counts = {}
	if attire then for _, c in attire:GetChildren() do counts[c.Name] = (counts[c.Name] or 0) + 1 end end
	local names = {}
	for name, n in counts do table.insert(names, name .. ":" .. n) end
	table.sort(names)
	local attrs = {}
	for _, a in ATTRS do attrs[a] = character:GetAttribute(a) end
	return { character = true, attire = attire ~= nil, signature = table.concat(names, ","),
		pieces = attire and #attire:GetChildren() or 0, armor = armor ~= nil, attrs = attrs }
end

local function parseHealth(text)
	local a, b = string.match(text or "", "^%s*(%d+)%s*/%s*(%d+)%s*$")
	return tonumber(a), tonumber(b)
end

event.OnClientEvent:Connect(function(op, arg)
	if op ~= "Report" then return end
	arg = arg or {}
	local pg = player:WaitForChild("PlayerGui")
	-- HUD: ScreenGui "AsuraHUD" (InterfaceController.luau:565), Frame "Vitals" (:348), TextLabel "HealthValue" (:369),
	-- written "%d / %d" = ActiveHP / (MaxHP - PermanentDeficit) at InterfaceController.luau:1375.
	local deadline = os.clock() + 15
	local expectAttire = arg.attire or {}
	local hud, vitals, healthText
	repeat
		hud = pg:FindFirstChild("AsuraHUD")
		vitals = hud and hud:FindFirstChild("Vitals")
		healthText = vitals and vitals:FindFirstChild("HealthValue")
		local matched = true
		for uid, want in expectAttire do
			local other = Players:GetPlayerByUserId(tonumber(uid))
			local v = view(other and other.Character)
			if want > 0 and not (v.character and v.pieces == want) then matched = false end
		end
		local text = healthText and healthText.Text or ""
		if text ~= "" and matched then break end
		task.wait(0.25)
	until os.clock() > deadline
	local current, ceiling = parseHealth(healthText and healthText.Text)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local guiNames = {}
	for _, g in pg:GetChildren() do table.insert(guiNames, g.Name) end
	table.sort(guiNames)

	-- Views of every character this client can see, keyed by userId (string).
	local views, leaks = {}, {}
	for _, p in Players:GetPlayers() do
		views[tostring(p.UserId)] = view(p.Character)
		if p ~= player then
			-- Another player's PlayerGui must not exist on this client, and nothing in ours may be named after them.
			if p:FindFirstChild("PlayerGui") then table.insert(leaks, "PlayerGui of " .. p.Name) end
			for _, d in pg:GetDescendants() do
				if string.find(d.Name, p.Name, 1, true) or string.find(d.Name, tostring(p.UserId), 1, true) then
					table.insert(leaks, d:GetFullName())
				end
			end
		end
	end

	event:FireServer("Report", {
		userId = player.UserId, name = player.Name,
		title = { kit = kitReport(), loading = seen.loading, titleGui = seen.title, scene = seen.scene, firstAt = seen.firstAt,
			polls = seen.polls, pollSeconds = math.round((os.clock() - t0) * 10) / 10,
			loadingNow = pg:FindFirstChild("AsurasPathLoading") ~= nil, titleNow = pg:FindFirstChild("AsuraTitle") ~= nil,
			sceneNow = workspace:FindFirstChild("AsuraTitleScene") ~= nil },
		hud = { hud = hud ~= nil, vitals = vitals ~= nil, healthValue = healthText ~= nil, text = healthText and healthText.Text or nil,
			current = current, ceiling = ceiling, humanoidHealth = humanoid and humanoid.Health, humanoidMax = humanoid and humanoid.MaxHealth,
			hasCharacter = character ~= nil },
		views = views, guiNames = guiNames, creationGui = pg:FindFirstChild("AsuraCreation") ~= nil, leaks = leaks,
	})
end)

local deadline = os.clock() + 180
repeat task.wait(0.2) until player:GetAttribute("AsuraClientReady") or os.clock() > deadline
event:FireServer("Ready")
