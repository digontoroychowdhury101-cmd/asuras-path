--!nonstrict
-- Unmapped Studio-only harness: the December 2026 UI rebuild (title kit, forged combat HUD, appearance replication,
-- no leaked private GUIs) with TWO real local clients. Evidence type: observational Studio diagnostic; changes no rule,
-- writes no profile data and creates nothing that persists.
-- Launch (in memory only, never saved): inject this Script, UiMultiClient.client.luau as a LocalScript and a RemoteEvent
-- "UiQA" in ReplicatedStorage, then StudioTestService:ExecuteMultiplayerTestAsync(2, {}).
-- Results: "[UiQA] PASS|FAIL|INFO name {json}" lines and one "[UiQA RESULT] {json}", also returned through EndTest.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("UiQA", 15)
if not event then return end

local ready, reports = {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Report" then reports[p.UserId] = data end
end)

local result = { kind = "Observational Studio diagnostic: UI rebuild, 2 local clients", checks = {}, info = {} }
local function check(ok, name, details)
	table.insert(result.checks, { name = name, passed = ok == true, details = details })
	print(string.format("[UiQA] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function info(name, details)
	table.insert(result.info, { name = name, details = details })
	print(string.format("[UiQA] INFO %s %s", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.2) until os.clock() > deadline
	return false
end

-- Same attire reading as the client's: Folder "AsuraAttire" (src/server/FighterAppearance.luau:115) child counts, and the
-- look attributes (FighterAppearance.luau:22; Trunks/Gloves from src/server/CharacterService.luau:746-747).
local ATTRS = { "AsuraSkin", "AsuraHair", "AsuraWrap", "AsuraAccessory", "Trunks", "Gloves" }
local function view(character)
	if not character then return { character = false } end
	local attire = character:FindFirstChild("AsuraAttire")
	local counts = {}
	if attire then for _, c in attire:GetChildren() do counts[c.Name] = (counts[c.Name] or 0) + 1 end end
	local names = {}
	for name, n in counts do table.insert(names, name .. ":" .. n) end
	table.sort(names)
	local attrs = {}
	for _, a in ATTRS do attrs[a] = character:GetAttribute(a) end
	return { character = true, attire = attire ~= nil, signature = table.concat(names, ","),
		pieces = attire and #attire:GetChildren() or 0, armor = character:FindFirstChild("AsuraArmor") ~= nil, attrs = attrs }
end
local function sameAttrs(a, b)
	for _, k in ATTRS do if a[k] ~= b[k] then return false end end
	return true
end

local ok, err = xpcall(function()
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() == 2 end, 900), "both players joined")
	local S = game:GetService("ServerScriptService").AsurasPath
	local C = require(S:FindFirstChild("CharacterService", true))
	local list = Players:GetPlayers(); table.sort(list, function(a, b) return a.UserId < b.UserId end)
	local A, B = list[1], list[2]
	local function spawned(p)
		local e = C.GetEntity(p.UserId)
		return ready[p.UserId] and e ~= nil and p.Character ~= nil and p.Character:FindFirstChild("HumanoidRootPart") ~= nil
	end
	local spawnedOk = untilTrue(function() return spawned(A) and spawned(B) end, 300)
	check(spawnedOk, "both players joined, both characters spawned, both clients booted",
		{ A = A.UserId, B = B.UserId, readyA = ready[A.UserId] == true, readyB = ready[B.UserId] == true })
	assert(spawnedOk, "players did not spawn")

	-- The attire is built after the spawn (CharacterAppearanceLoaded); give it time before taking the server's own view.
	untilTrue(function()
		return A.Character:FindFirstChild("AsuraAttire") ~= nil and B.Character:FindFirstChild("AsuraAttire") ~= nil
	end, 20)
	task.wait(1)
	local serverView = { [tostring(A.UserId)] = view(A.Character), [tostring(B.UserId)] = view(B.Character) }
	info("server's own view of both characters", serverView)
	local expectAttire = {}
	for uid, v in serverView do expectAttire[uid] = v.pieces or 0 end

	-- Ask each client for its report (both at once; each polls up to 15 s), then wait up to 60 s for both.
	for _, p in { A, B } do event:FireClient(p, "Report", { attire = expectAttire }) end
	local got = untilTrue(function() return reports[A.UserId] ~= nil and reports[B.UserId] ~= nil end, 60)
	check(got, "both clients reported within 60 s", { A = reports[A.UserId] ~= nil, B = reports[B.UserId] ~= nil })
	assert(got, "client reports timed out")

	for _, p in { A, B } do
		local r, tag = reports[p.UserId], "client " .. p.UserId
		local entity = C.GetEntity(p.UserId)

		-- a. Title: kit pieces named in src/loading/TitleScene.luau:147,201; GUI/scene names as in the client file.
		local kit = r.title.kit
		check(kit.folder and kit.kit and #kit.found == 5, tag .. " has ReplicatedFirst.AsurasTitle.TitleKit with its 5 MeshParts", kit)
		local sawTitle = r.title.loading or r.title.titleGui or r.title.scene
		if sawTitle then
			check(true, tag .. " ran the title (AsurasPathLoading / AsuraTitle / AsuraTitleScene seen)",
				{ loading = r.title.loading, titleGui = r.title.titleGui, scene = r.title.scene, firstAt = r.title.firstAt })
		else
			info(tag .. " title never observed (the poll started after it ended, or the title did not run)", r.title)
		end
		info(tag .. " title state at report time", { loadingNow = r.title.loadingNow, titleNow = r.title.titleNow, sceneNow = r.title.sceneNow })

		-- b. HUD: AsuraHUD > Vitals > HealthValue (InterfaceController.luau:565, :348, :369); text "%d / %d" (:1375).
		check(r.hud.hud and r.hud.vitals and r.hud.healthValue, tag .. " has the forged HUD (AsuraHUD > Vitals > HealthValue) in its PlayerGui", r.hud)
		local f = entity and entity.Fighter
		if f and r.hud.current and r.hud.ceiling then
			local wantCur = math.floor(f.ActiveHP + 0.5)
			local wantCeil = math.floor(math.max(f.MaxHP, 1) - (f.PermanentDeficit or 0) + 0.5)
			-- The HUD runs a few frames behind the server and health may tick (regen), so allow a small window.
			local near = math.abs(r.hud.current - wantCur) <= math.max(3, wantCeil * 0.03) and math.abs(r.hud.ceiling - wantCeil) <= 1
			check(near, tag .. " HUD health readout matches its own fighter (not the other player's)",
				{ hud = r.hud.text, serverActiveHP = wantCur, serverCeiling = wantCeil })
			local other = C.GetEntity((if p == A then B else A).UserId)
			if other and other.Fighter and math.floor(other.Fighter.ActiveHP + 0.5) == wantCur and math.floor(other.Fighter.MaxHP + 0.5) == math.floor(f.MaxHP + 0.5) then
				info(tag .. " both players have the same health, so this check cannot tell own from other", { hp = wantCur })
			end
		else
			info(tag .. " HUD health text not readable or no server fighter", { text = r.hud.text, hasFighter = f ~= nil })
		end
		info(tag .. " Humanoid health on its own client", { health = r.hud.humanoidHealth, max = r.hud.humanoidMax })

		-- c. Appearance: this client's view of every character against the server's own view.
		for uid, sv in serverView do
			local cv = r.views[uid]
			local who = tag .. " sees " .. (if uid == tostring(p.UserId) then "its own" else "the other player's") .. " character " .. uid
			if not cv or not cv.character then
				info(who .. " (character not present on this client, perhaps streamed out)", cv)
			elseif sv.attire and cv.signature == sv.signature and sameAttrs(sv.attrs, cv.attrs) and cv.armor == sv.armor then
				check(true, who .. " with the same attire and looks as the server", { pieces = cv.pieces, attrs = cv.attrs })
			elseif not sv.attire then
				info(who .. " (server itself has no AsuraAttire yet)", { server = sv, client = cv })
			else
				check(false, who .. " with the same attire and looks as the server", { server = sv, client = cv })
			end
		end

		-- d. Private GUIs: no other player's PlayerGui, no instance named after them. AsuraCreation (CharacterCreation.luau:93)
		-- may exist only in its own client's PlayerGui; seeing it here is that client's own business.
		check(#r.leaks == 0, tag .. " sees no other player's private GUI", { leaks = r.leaks })
		info(tag .. " own ScreenGuis", { names = r.guiNames, asuraCreation = r.creationGui })
	end
end, debug.traceback)

result.passed = ok
result.error = if ok then nil else err
local failed = 0
for _, c in result.checks do if not c.passed then failed += 1 end end
result.failed = failed
if not ok then print("[UiQA] FAIL harness aborted " .. tostring(err)) end
local encoded = Http:JSONEncode(result)
print("[UiQA RESULT] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
