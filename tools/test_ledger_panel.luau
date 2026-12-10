--!nonstrict
-- Lune regression for LedgerPanel: Rojo mapping, Bootstrap wiring, source checks, and runtime
-- open/close behaviour when GraveRobberLedger enters or leaves PlayerGui.
-- Run from the project root: python3 tools/lune_compat.py tools/test_ledger_panel.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function read(path: string): string
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(text: string, needle: string): boolean
	return string.find(text, needle, 1, true) ~= nil
end

local LEDGER_PATH = "src/client/Controllers/LedgerPanel.luau"
local hasLedger = fs.isFile(LEDGER_PATH)
local ledger = if hasLedger then read(LEDGER_PATH) else ""
local project = read("default.project.json")
local boot = read("src/client/Bootstrap.client.luau")

-- 1. default.project.json maps LedgerPanel to src/client/Controllers/LedgerPanel.luau.
check("default.project.json maps LedgerPanel",
	string.find(project, '"LedgerPanel":%s*{%s*"$path":%s*"src/client/Controllers/LedgerPanel.luau"') ~= nil)

-- 2. Bootstrap.client.luau requires LedgerPanel and calls LedgerPanel.start().
check("bootstrap requires LedgerPanel", has(boot, 'controllers:WaitForChild("LedgerPanel"'))
check("bootstrap starts LedgerPanel", has(boot, "LedgerPanel.start()"))

-- 3. Watches for GraveRobberLedger and disables the billboard locally.
check("LedgerPanel.luau exists", hasLedger)
check("watches for GraveRobberLedger", has(ledger, '"GraveRobberLedger"'))
check("disables the billboard locally", has(ledger, "Enabled = false"))

-- 4. Reads Camp.Ledger and does not read text from the billboard's labels.
check("reads Camp.Ledger.Title and Camp.Ledger.Lines", has(ledger, "Ledger.Title") and has(ledger, "Ledger.Lines"))
check("does not look up billboard Title or Lines labels", hasLedger
	and not has(ledger, 'FindFirstChild("Title"')
	and not has(ledger, 'FindFirstChild("Lines"')
	and not has(ledger, 'WaitForChild("Title"')
	and not has(ledger, 'WaitForChild("Lines"'))

-- 5. Requires HudForge and uses Garamond.
check("requires HudForge", has(ledger, '"HudForge"'))
check("uses Garamond", has(ledger, "Enum.Font.Garamond") or has(ledger, "Forge.TitleFont"))

-- 6. Closes on removal and on Escape; never on ButtonB, which is Dash.
check("closes on ChildRemoved", has(ledger, "ChildRemoved"))
check("closes on Escape, not on ButtonB (Dash)", has(ledger, "Enum.KeyCode.Escape") and not has(ledger, "Enum.KeyCode.ButtonB"))

-- 7. Uses only the task library (no bare wait/spawn/delay calls in code).
local stripped = ledger:gsub("%-%-%[%[.-%]%]", ""):gsub("%-%-[^\n]*", "")
check("no bare wait/spawn/delay calls", hasLedger
	and not string.find(stripped, "%f[%w_.]wait%s*%(")
	and not string.find(stripped, "%f[%w_.]spawn%s*%(")
	and not string.find(stripped, "%f[%w_.]delay%s*%("))

-- 8. Module starts with --!strict.
check("starts with --!strict", string.sub(ledger, 1, 9) == "--!strict")

-- 9. Behavioural check: stub Roblox services, fire ChildAdded with GraveRobberLedger, verify
-- one row per ledger line, Escape close, ChildRemoved close, and stop() teardown.
local function makeSignal()
	local links: { (...any) -> () } = {}
	local s: any = {}
	function s:Connect(fn: (...any) -> ())
		table.insert(links, fn)
		local conn = { Connected = true }
		function conn:Disconnect()
			if not self.Connected then return end
			self.Connected = false
			local idx = table.find(links, fn)
			if idx then table.remove(links, idx) end
		end
		return conn
	end
	function s:Fire(...)
		for _, fn in table.clone(links) do
			fn(...)
		end
	end
	function s:Count(): number
		return #links
	end
	return s
end

if hasLedger then
	local instanceWrap = {
		new = function(className: string, parent: any)
			local inst = roblox.Instance.new(className)
			if className == "ScreenGui" then
				inst.AbsoluteSize = roblox.Vector2.new(1280, 720)
			elseif className == "BillboardGui" then
				inst.Enabled = true
			end
			if parent then inst.Parent = parent end
			return inst
		end,
	}
	local Forge = luau.load(read("src/client/Controllers/HudForge.luau"), {
		debugName = "HudForge",
		environment = {
			Instance = instanceWrap,
			Color3 = roblox.Color3,
			Vector2 = roblox.Vector2,
			UDim2 = roblox.UDim2,
			UDim = roblox.UDim,
			Enum = roblox.Enum,
			NumberSequence = roblox.NumberSequence,
			NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
			ColorSequence = roblox.ColorSequence,
			ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
			utf8 = utf8,
			string = string,
			table = table,
			math = math,
		},
	})()
	local Camp = luau.load(read("src/shared/GraveRobberCamp.luau"), {
		debugName = "GraveRobberCamp",
		environment = { table = table, math = math, string = string },
	})()

	local playerGui = roblox.Instance.new("PlayerGui")
	playerGui.Signals.ChildAdded = makeSignal()
	playerGui.Signals.ChildRemoved = makeSignal()
	local inputBegan = makeSignal()
	local tweens: { any } = {}
	local TweenInfoStub = {
		new = function(time: number, style: any, direction: any)
			return { Time = time, EasingStyle = style, EasingDirection = direction }
		end,
	}
	local TweenServiceStub = {
		Create = function(_, target: any, info: any, props: any)
			local t = { Target = target, Info = info, Props = props, Played = false, Cancelled = false }
			function t:Play() self.Played = true end
			function t:Cancel() self.Cancelled = true end
			table.insert(tweens, t)
			return t
		end,
	}
	local sharedFolder = { WaitForChild = function(_, name: string) return if name == "GraveRobberCamp" then Camp else nil end }
	local asurasFolder = { WaitForChild = function(_, name: string) return if name == "Shared" then sharedFolder else nil end }
	local services = {
		Players = { LocalPlayer = { WaitForChild = function(_, name: string) return if name == "PlayerGui" then playerGui else nil end } },
		ReplicatedStorage = { WaitForChild = function(_, name: string) return if name == "AsurasPath" then asurasFolder else nil end },
		TweenService = TweenServiceStub,
		UserInputService = { InputBegan = inputBegan },
	}
	local readingNow = false -- what the panel last told HudVisibility (10 Dec: the page hides plates and hints)
	local VisibilityStub = { setReading = function(open: boolean) readingNow = open end }
	local LedgerPanel = luau.load(ledger, {
		debugName = "LedgerPanel",
		environment = {
			game = { GetService = function(_, name: string) return services[name] end },
			script = { Parent = { WaitForChild = function(_, name: string) return if name == "HudForge" then Forge elseif name == "HudVisibility" then VisibilityStub else nil end } },
			require = function(m) return m end,
			Instance = instanceWrap,
			TweenInfo = TweenInfoStub,
			Color3 = roblox.Color3,
			Vector2 = roblox.Vector2,
			UDim2 = roblox.UDim2,
			UDim = roblox.UDim,
			Enum = roblox.Enum,
			NumberSequence = roblox.NumberSequence,
			NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
			table = table,
			math = math,
			string = string,
			tostring = tostring,
		},
	})()

	local stop = LedgerPanel.start()
	check("start returns a stop function", type(stop) == "function")

	local bb1 = instanceWrap.new("BillboardGui")
	bb1.Name = "GraveRobberLedger"
	bb1.Parent = playerGui

	check("billboard is disabled on open", bb1.Enabled == false)
	check("an open page tells HudVisibility it is reading", readingNow == true)
	local panel = playerGui:FindFirstChild("AsuraLedger")
	check("AsuraLedger ScreenGui opens with expected flags", panel ~= nil and panel.ClassName == "ScreenGui"
		and panel.IgnoreGuiInset == true and panel.ResetOnSpawn == false and panel.DisplayOrder == 9)

	local lineMatches = 0
	local expectedLines: { [string]: number } = {}
	for _, line in Camp.Ledger.Lines do expectedLines[line] = (expectedLines[line] or 0) + 1 end
	local seenLines: { [string]: number } = {}
	local hasTrackedTitle = false
	if panel then
		for _, desc in panel:GetDescendants() do
			if desc.ClassName == "TextLabel" then
				if desc.Text == Forge.tracked(Camp.Ledger.Title) and desc.Font == Forge.TitleFont then
					hasTrackedTitle = true
				end
				if expectedLines[desc.Text] then
					seenLines[desc.Text] = (seenLines[desc.Text] or 0) + 1
					lineMatches += 1
				end
			end
		end
	end
	local exactPerLine = lineMatches == #Camp.Ledger.Lines
	for line, want in expectedLines do
		if seenLines[line] ~= want then exactPerLine = false end
	end
	check("exactly one TextLabel row per ledger line", exactPerLine)
	check("title uses tracked Garamond", hasTrackedTitle)
	check("fade tween runs over 0.25s to GroupTransparency 0", #tweens >= 1
		and tweens[1].Info.Time == 0.25 and tweens[1].Props.GroupTransparency == 0 and tweens[1].Played)

	-- Escape closes locally, disconnects input, and keeps the billboard disabled.
	check("input is connected while open", inputBegan:Count() == 1)
	inputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.Escape }, false)
	check("Escape destroys panel and disconnects input", playerGui:FindFirstChild("AsuraLedger") == nil
		and inputBegan:Count() == 0 and bb1.Enabled == false)
	check("a closed page clears the reading flag", readingNow == false)
	-- Removal after local close is idempotent.
	playerGui.ChildRemoved:Fire(bb1)
	check("ChildRemoved after local close is idempotent", playerGui:FindFirstChild("AsuraLedger") == nil)

	-- Second open: ButtonB (Dash) leaves the page open; Escape then closes it.
	local bbBtn = instanceWrap.new("BillboardGui")
	bbBtn.Name = "GraveRobberLedger"
	bbBtn.Parent = playerGui
	check("ButtonB re-open creates panel", playerGui:FindFirstChild("AsuraLedger") ~= nil)
	inputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.ButtonB }, false)
	check("ButtonB (Dash) does not close the page", playerGui:FindFirstChild("AsuraLedger") ~= nil)
	inputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.Escape }, false)
	check("Escape then closes it and disconnects input", playerGui:FindFirstChild("AsuraLedger") == nil
		and inputBegan:Count() == 0 and bbBtn.Enabled == false)

	-- Third open: ChildRemoved closes the panel.
	local bb2 = instanceWrap.new("BillboardGui")
	bb2.Name = "GraveRobberLedger"
	bb2.Parent = playerGui
	check("re-adding GraveRobberLedger opens panel again", playerGui:FindFirstChild("AsuraLedger") ~= nil)
	playerGui.ChildRemoved:Fire(bb2)
	check("ChildRemoved closes the open panel and disconnects input", playerGui:FindFirstChild("AsuraLedger") == nil
		and inputBegan:Count() == 0)

	-- Third open: stop() destroys panel and disconnects all listeners.
	local bb3 = instanceWrap.new("BillboardGui")
	bb3.Name = "GraveRobberLedger"
	bb3.Parent = playerGui
	stop()
	stop()
	check("stop destroys open panel and disconnects listeners", playerGui:FindFirstChild("AsuraLedger") == nil
		and playerGui.Signals.ChildAdded:Count() == 0 and playerGui.Signals.ChildRemoved:Count() == 0
		and inputBegan:Count() == 0)
else
	check("behavioural: LedgerPanel module available", false)
end

print(string.format("ledger panel: %d passed, %d failed", passed, failed))
if failed > 0 then error("ledger panel failed") end
