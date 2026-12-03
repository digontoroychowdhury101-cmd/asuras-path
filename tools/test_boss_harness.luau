--!strict
-- Offline regression test for the boss-agnostic Studio QA harness pure helpers.
-- Run from the repo root: work\bin\luau\luau.exe tools\test_boss_harness.luau
-- Parameters: none. Mirrors pure helpers from tools/qa/BossProbe.server.luau,
-- tools/qa/BossFingerprint.luau, and tools/qa/boss_preview.luau because those files
-- access Roblox game services at load time and cannot be required offline.
-- Never saves the place, never uploads assets, and never publishes.

-- mirror of tools/qa/BossProbe.server.luau: keep in sync
local function parseCommand(text: string): (string?, string?, string?)
	local trimmed = string.match(text or "", "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		return nil, nil, nil
	end
	local matchedBody, nonce = string.match(trimmed, "^(.-)%s+x(%S+)$")
	local body: string
	if matchedBody then
		body = matchedBody
	else
		if string.match(trimmed, "^x%d*$") then
			return nil, nil, nil
		end
		body = trimmed
	end
	local op, arg = string.match(body, "^(%S+)%s+(.+)$")
	if not op then
		op = body
	end
	if op == "" or op == "x" then
		return nil, nil, nil
	end
	return op, arg, nonce
end

-- mirror of tools/qa/BossProbe.server.luau: keep in sync
local function isNewNonce(nonce: string?, lastNonce: string?): boolean
	if nonce == nil then
		return true
	end
	if lastNonce == nil then
		return true
	end
	if nonce == lastNonce then
		return false
	end
	local cur, prev = tonumber(nonce), tonumber(lastNonce)
	if cur and prev then
		return cur > prev
	end
	return true
end

-- mirror of tools/qa/BossProbe.server.luau: keep in sync
local function coerceArg(raw: string?): any
	if raw == nil then
		return nil
	end
	local n = tonumber(raw)
	if n ~= nil then
		return n
	end
	if raw == "true" then
		return true
	elseif raw == "false" then
		return false
	end
	return raw
end

-- mirror of tools/qa/BossFingerprint.luau: keep in sync
local function templateName(look: string, n: number): string
	return "AsuraBoss_" .. look .. "_P" .. tostring(n)
end

-- mirror of tools/qa/BossFingerprint.luau: keep in sync
local function propsName(look: string): string
	return "AsuraBoss_" .. look .. "_Props"
end

-- mirror of tools/qa/BossFingerprint.luau: keep in sync
local function num(x: number): string
	local s = string.format("%.4f", x)
	return if s == "-0.0000" then "0.0000" else s
end

-- mirror of tools/qa/BossFingerprint.luau: keep in sync
local function digest(rows: { string }): number
	local sorted = table.clone(rows)
	table.sort(sorted)
	local h = 0
	for _, s in sorted do
		local str = s .. "\0"
		for j = 1, #str, 4096 do
			for _, b in { string.byte(str, j, math.min(j + 4095, #str)) } do
				h = (h * 31 + b) % 2147483647
			end
		end
	end
	return h
end

-- mirror of tools/qa/boss_preview.luau: keep in sync
local function fmt5(x: number): string
	local s = string.format("%.5f", x)
	return if s == "-0.00000" then "0.00000" else s
end

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

-- 1. Command parsing (BossProbe.server.luau)
do
	local op, arg, nonce = parseCommand("damage 0.5 x7")
	check("parseCommand damage 0.5 x7 op", op == "damage")
	check("parseCommand damage 0.5 x7 arg", arg == "0.5")
	check("parseCommand damage 0.5 x7 nonce", nonce == "7")
end
do
	local op, arg, nonce = parseCommand("status x3")
	check("parseCommand status x3 op", op == "status")
	check("parseCommand status x3 has no arg", arg == nil)
	check("parseCommand status x3 nonce", nonce == "3")
end
do
	local op, arg, nonce = parseCommand("")
	check("parseCommand empty gives no op", op == nil and arg == nil and nonce == nil)
end
do
	local op, arg, nonce = parseCommand("x")
	check("parseCommand x gives no op", op == nil and arg == nil and nonce == nil)
end
do
	local op, arg, nonce = parseCommand("x7")
	check("parseCommand bare nonce gives no op", op == nil and arg == nil and nonce == nil)
end
do
	local op, arg, nonce = parseCommand("damage 0.5")
	check("parseCommand without nonce returns nil nonce", op == "damage" and arg == "0.5" and nonce == nil)
end
do
	local op, arg, nonce = parseCommand("status")
	check("parseCommand bare op without nonce", op == "status" and arg == nil and nonce == nil)
end

-- 2. Nonce freshness check (BossProbe.server.luau)
check("first nonce is new", isNewNonce("1", nil) == true)
check("repeated nonce is not new", isNewNonce("7", "7") == false)
check("lower nonce is not new", isNewNonce("6", "7") == false)
check("higher nonce is new", isNewNonce("8", "7") == true)
check("numeric nonce 10 beats 9", isNewNonce("10", "9") == true)
check("nil nonce is treated as new", isNewNonce(nil, "7") == true)

-- 3. Argument coercion (BossProbe.server.luau)
check("coerceArg decimal number", coerceArg("0.5") == 0.5 and type(coerceArg("0.5")) == "number")
check("coerceArg zero number", coerceArg("0") == 0 and type(coerceArg("0")) == "number")
check("coerceArg true boolean", coerceArg("true") == true)
check("coerceArg false boolean", coerceArg("false") == false)
check("coerceArg plain string", coerceArg("hello") == "hello")
check("coerceArg nil stays nil", coerceArg(nil) == nil)

-- 4. Template and props naming (BossFingerprint.luau)
check("templateName GrandmasterShen P1", templateName("GrandmasterShen", 1) == "AsuraBoss_GrandmasterShen_P1")
check("templateName GrandmasterShen P2", templateName("GrandmasterShen", 2) == "AsuraBoss_GrandmasterShen_P2")
check("propsName GrandmasterShen", propsName("GrandmasterShen") == "AsuraBoss_GrandmasterShen_Props")
check("templateName IronBull P1", templateName("IronBull", 1) == "AsuraBoss_IronBull_P1")
check("templateName IronBull P2", templateName("IronBull", 2) == "AsuraBoss_IronBull_P2")
check("propsName IronBull", propsName("IronBull") == "AsuraBoss_IronBull_Props")

-- 5. Digest stability and sensitivity (BossFingerprint.luau)
do
	local a = { "MeshPart|Body|Size=1.0000,2.0000,3.0000", "Bone|Root|CFrame=0.0000", "Animation|Idle|AnimationId=rbxassetid://1" }
	local b = { "Animation|Idle|AnimationId=rbxassetid://1", "MeshPart|Body|Size=1.0000,2.0000,3.0000", "Bone|Root|CFrame=0.0000" }
	local c = { "MeshPart|Body|Size=1.0000,2.0000,3.0001", "Bone|Root|CFrame=0.0000", "Animation|Idle|AnimationId=rbxassetid://1" }
	check("digest order independence", digest(a) == digest(b))
	check("digest changes on single character change", digest(a) ~= digest(c))
	check("digest empty list is 0", digest({}) == 0)
end

-- 6. Number formatters (BossFingerprint.luau and boss_preview.luau)
check("num formats 4 decimals", num(1.25) == "1.2500")
check("num never prints -0.0000", num(-0.0000001) == "0.0000")
check("fmt5 rounds 0.012344 to 0.01234", fmt5(0.012344) == "0.01234")
check("fmt5 formats tiny positive to 0.00000", fmt5(0.0000001) == "0.00000")
check("fmt5 never prints -0.00000 for tiny negative", fmt5(-0.0000001) == "0.00000")
check("fmt5 never prints -0.00000 for negative zero", fmt5(-0.0) == "0.00000")

print(string.format("boss harness: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("boss harness regression failed")
end
