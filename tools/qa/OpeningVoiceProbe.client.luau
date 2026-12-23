--!nonstrict
-- Studio-only client half of tools/qa/OpeningVoiceProbe.server.luau (8 Dec 2026, the voiced prologue). Injected for one
-- Play session and never saved; tools/qa/opening_voice_check.py drives it.
-- 1. Enters the way a newcomer does: a real click on Begin Journey, then on Enter the Path (VirtualInputManager, so the
--    Studio window must have focus), with the menus' keyboard Confirm as a fallback.
-- 2. Samples the prologue every frame: each card's line and second line (set, shown, faded), Lin's clips in SoundService
--    (made, loaded, playing, removed), the veil lift and the handoff banner. Times are seconds from card 1's start.
-- 3. After the veil: holds W for one second and reports how far the character walked.
-- The plan is a comma list of modes, the first for the real entry, the rest replayed in the same session through
-- PrologueController.Play(force) with stub ui and input (the Respite path, minus the camera and the banner):
--   full     play through
--   skip     press Space 2 s into card 2
--   missing  before the prologue, blank clip 2 and point clip 3 at a non-audio id (restored afterwards)
--   respawn  the server kills the character 1 s into card 2
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local GuiService = game:GetService("GuiService")
local Http = game:GetService("HttpService")
local VIM = game:GetService("VirtualInputManager")
local UIS = game:GetService("UserInputService")

if not RunService:IsStudio() then return end
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local event = RS:WaitForChild("OpeningVoiceQA", 120)
if not event then return end

local function log(text: string) print("[OpeningVoiceQA] " .. player.Name .. " " .. text) end

local planText = player:GetAttribute("OVQA_Plan")
local waited = os.clock()
while planText == nil and os.clock() - waited < 20 do task.wait(0.1); planText = player:GetAttribute("OVQA_Plan") end
local plan = string.split(planText or event:GetAttribute("Plan") or "full", ",")
log("plan " .. table.concat(plan, ","))

local Controllers = player:WaitForChild("PlayerScripts"):WaitForChild("AsurasPath"):WaitForChild("Controllers")
local Prologue = require(Controllers:WaitForChild("PrologueController"))
local Voice = require(Controllers:WaitForChild("OpeningVoice"))
local Assets = require(RS:WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("PresentationAssets"))

local function r2(x: number?): number? return if x then math.round(x * 100) / 100 else nil end

-- Input. A script injected through execute_luau may not call VirtualInputManager ("lacking capability RobloxScript"),
-- so a refused call is posted as the OVQA_Req attribute (JSON) and opening_voice_check.py performs it with the Studio
-- MCP's user_mouse_input or user_keyboard_input, then sets OVQA_Done to the request id. Gives up after 15 s.
local requests = 0
local function request(fn: () -> (), spec: { [string]: any })
	if pcall(fn) then return end
	requests += 1
	spec.id = requests
	player:SetAttribute("OVQA_Req", Http:JSONEncode(spec))
	local deadline = os.clock() + 15
	while player:GetAttribute("OVQA_Done") ~= requests and os.clock() < deadline do task.wait(0.05) end
	player:SetAttribute("OVQA_Req", nil)
end
local function clickGui(object: GuiObject)
	local screen = object:FindFirstAncestorWhichIsA("ScreenGui")
	local inset = GuiService:GetGuiInset()
	local offset = if screen and not screen.IgnoreGuiInset then Vector2.new(inset.X, inset.Y) else Vector2.zero
	local at = object.AbsolutePosition + object.AbsoluteSize / 2 + offset
	request(function()
		VIM:SendMouseMoveEvent(at.X, at.Y, game)
		task.wait(0.15)
		VIM:SendMouseButtonEvent(at.X, at.Y, 0, true, game, 1)
		task.wait(0.08)
		VIM:SendMouseButtonEvent(at.X, at.Y, 0, false, game, 1)
	end, { kind = "click", x = math.round(at.X), y = math.round(at.Y) })
end
local function key(code: Enum.KeyCode, hold: number?)
	request(function()
		VIM:SendKeyEvent(true, code, false, game)
		task.wait(hold or 0.05)
		VIM:SendKeyEvent(false, code, false, game)
	end, { kind = "key", key = code.Name, hold = hold or 0.05 })
end
local function findButton(root: Instance?, text: string): GuiButton?
	if not root then return nil end
	for _, d in root:GetDescendants() do
		if d:IsA("TextButton") and d.Text == text and d.Visible and d.AbsoluteSize.X > 0 then return d end
	end
	return nil
end

-- Blanks clip 2 and points clip 3 at asset 1 (a model, so it never loads as audio). Returns the undo.
local function breakClips(): () -> ()
	local before = Assets.Audio.Voice_Opening_2
	Assets.Audio.Voice_Opening_2 = ""
	local folder = SoundService:FindFirstChild("AsuraAudio")
	local made = folder == nil
	if made then
		folder = Instance.new("Folder")
		folder.Name = "AsuraAudio"
		folder.Parent = SoundService
	end
	local template = Instance.new("Sound")
	template.Name, template.SoundId, template.Parent = "Voice_Opening_3", "rbxassetid://1", folder
	return function()
		Assets.Audio.Voice_Opening_2 = before
		template:Destroy()
		if made then folder:Destroy() end
	end
end

-- Watches one prologue from its veil to its removal and acts on the mode. Returns the record.
local function observe(mode: string, path: string, bannerSeen: (() -> boolean)?)
	local rec = { mode = mode, path = path, cards = {}, clips = {}, altars = player:GetAttribute("AsuraAltars") }
	local gui
	local deadline = os.clock() + 90
	while os.clock() < deadline do
		gui = pg:FindFirstChild("AsuraPrologue")
		if gui then break end
		task.wait()
	end
	if not gui then rec.error = "no AsuraPrologue gui within 90 s"; return rec end
	local veil = gui:FindFirstChildWhichIsA("Frame")
	local story = veil and veil:FindFirstChild("Story")
	local line, sub
	for _, d in (story and story:GetChildren() or {}) do
		if d:IsA("TextLabel") then
			if d.TextSize == 38 then line = d elseif d.TextSize == 18 then sub = d end
		end
	end
	if not (veil and line and sub) then rec.error = "prologue labels not found"; return rec end
	local seen0 = os.clock()
	local t0: number? = nil
	local function now(): number return os.clock() - (t0 or seen0) end
	local card: any = nil
	local tracked = {}
	local acted = false
	local liftAt, goneAt
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if not t0 and line.Text == Voice.Cards[1].Line then t0 = os.clock() end
		if t0 then
			if not card or card.line ~= line.Text then
				if line.Text ~= "" then
					card = { line = line.Text, sub = sub.Text, setAt = r2(now()) }
					table.insert(rec.cards, card)
				end
			end
			if card then
				if not card.lineShown and line.TextTransparency < 0.99 then card.lineShown = r2(now()) end
				if not card.subShown and sub.TextTransparency < 0.99 then card.subShown = r2(now()) end
				if card.lineShown and not card.out and line.TextTransparency > (card.peak or 1) + 0.02 then card.out = r2(now()) end
				card.peak = math.min(card.peak or 1, line.TextTransparency)
			end
		end
		for _, s in SoundService:GetChildren() do
			if s:IsA("Sound") and string.sub(s.Name, 1, 19) == "Asura_Voice_Opening" and not tracked[s] then
				local c = { name = s.Name, made = r2(now()), id = s.SoundId }
				tracked[s] = c
				table.insert(rec.clips, c)
				s.AncestryChanged:Connect(function(_, parent) if parent == nil and not c.gone then c.gone = r2(now()); c.pos = r2(s.TimePosition) end end)
			end
		end
		for s, c in tracked do
			if s.IsLoaded and not c.loaded then c.loaded = r2(now()); c.length = r2(s.TimeLength) end
			if s.IsPlaying and not c.playing then c.playing = r2(now()) end
			if c.playing and not s.IsPlaying and not c.stopped then c.stopped = r2(now()); c.pos = r2(s.TimePosition) end
		end
		if veil.BackgroundTransparency > 0.01 and not liftAt then liftAt = r2(now()) end
		if not gui.Parent and not goneAt then goneAt = r2(now()) end
	end)
	local spaceWatch = UIS.InputBegan:Connect(function(input)
		if mode == "skip" and input.KeyCode == Enum.KeyCode.Space and t0 and not rec.actAt then rec.actAt = r2(now()) end
	end)
	-- The mode's action, timed from card 2's start.
	task.spawn(function()
		while gui.Parent and not (card and card.line == Voice.Cards[2].Line) do task.wait() end
		if not gui.Parent then return end
		if mode == "skip" then
			task.wait(2)
			-- actAt is the moment the Space press arrives (the InputBegan watch below), not when it was asked for.
			if gui.Parent then key(Enum.KeyCode.Space); acted = rec.actAt ~= nil end
		elseif mode == "respawn" then
			task.wait(1)
			local character = player.Character
			rec.actAt = r2(now()); event:FireServer("Kill"); acted = true
			local respawned = os.clock() + 15
			while os.clock() < respawned and (player.Character == character or player.Character == nil) do task.wait(0.1) end
			rec.respawnedAt = if player.Character ~= character then r2(now()) else nil
		end
	end)
	while gui.Parent do task.wait() end
	task.wait(0.2)
	conn:Disconnect()
	spaceWatch:Disconnect()
	rec.liftAt, rec.goneAt, rec.acted = liftAt or goneAt, goneAt, acted
	for _, c in rec.clips do c.left = c.gone == nil end -- a clip still in SoundService after the veil is a leak
	if bannerSeen then rec.banner = bannerSeen() end
	return rec
end

-- After the veil: a one-second W hold, the second try after clicking Understood if a card holds the controls.
local function walkTest()
	local function step(): number
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root then return -1 end
		local before = root.Position
		key(Enum.KeyCode.W, 1)
		task.wait(0.1)
		local after = root.Position
		return math.round(Vector3.new(after.X - before.X, 0, after.Z - before.Z).Magnitude * 10) / 10
	end
	task.wait(0.6)
	local first = step()
	local result = { first = first }
	if first < 4 then
		local ok = findButton(pg, "Understood")
		if ok then clickGui(ok); task.wait(0.5); result.clickedUnderstood = true; result.second = step() end
	end
	return result
end

local records = {}

-- 1. The real entry.
local first = plan[1]
local undo = if first == "missing" then breakClips() else nil
local entry = os.clock()
local title, creation
while os.clock() - entry < 120 do
	local t = pg:FindFirstChild("AsuraTitle")
	local begin = if t and t:IsA("ScreenGui") and t.Enabled and (t :: any).Block.Visible then findButton(t, "Begin Journey") else nil
	if begin and not title then
		task.wait(2.5) -- the menu fades in after the field and the name
		title = os.clock() - entry
		clickGui(begin)
		task.wait(1)
		if pg:FindFirstChild("AsuraTitle") and (pg.AsuraTitle :: ScreenGui).Enabled and findButton(pg.AsuraTitle, "Begin Journey") then key(Enum.KeyCode.Return) end
	end
	local c = pg:FindFirstChild("AsuraCreation")
	local enter = c and findButton(c, "Enter the Path")
	if enter and not creation then
		task.wait(1)
		creation = os.clock() - entry
		clickGui(enter)
		task.wait(1)
		if pg:FindFirstChild("AsuraCreation") and findButton(pg.AsuraCreation, "Enter the Path") then key(Enum.KeyCode.Return) end
	end
	if pg:FindFirstChild("AsuraPrologue") then break end
	task.wait(0.2)
end
local stubBanners = {}
local function bannerSeen(): boolean
	if #stubBanners > 0 then return true end
	for _, d in pg:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == Prologue.Handoff[1] and d.Visible then return true end
	end
	return false
end
-- If the clicks never reached the menus (another window had focus, as in a two-window test), the same module runs
-- through the Respite path instead, and the record says so.
local fellBack = pg:FindFirstChild("AsuraPrologue") == nil
if fellBack then
	local ui = { ShowBanner = function(_, a) table.insert(stubBanners, a) end }
	task.spawn(Prologue.Play, ui, { SetMenu = function() end }, nil, true)
end
local record = observe(first, if fellBack then "entry-fallback" else "entry", nil)
record.titleClickAt, record.creationClickAt = r2(title), r2(creation)
local bannerBy = os.clock() + 3
while os.clock() < bannerBy and not bannerSeen() do task.wait(0.1) end
record.banner = bannerSeen()
if not fellBack then record.walk = walkTest() end
if undo then undo() end
table.insert(records, record)
log("entry done: " .. #record.cards .. " cards, " .. #record.clips .. " clips")

-- 2. Replays in the same session (the Respite path through Play(force)), with stub ui and input.
for index = 2, #plan do
	local mode = string.match(plan[index], "^replay:(.+)$") or plan[index]
	local restore = if mode == "missing" then breakClips() else nil
	local banners = {}
	local ui = { ShowBanner = function(_, a, b, seconds) table.insert(banners, a) end }
	local input = { SetMenu = function() end }
	task.wait(1)
	task.spawn(Prologue.Play, ui, input, nil, true)
	local rec = observe(mode, "replay", function() return #banners > 0 end)
	if restore then restore() end
	table.insert(records, rec)
	log("replay " .. mode .. " done: " .. #rec.cards .. " cards, " .. #rec.clips .. " clips")
end

-- One record a message, so no output line grows past what the console keeps.
for index, rec in records do event:FireServer("Report", index, #records, Http:JSONEncode(rec)) end
log("reported " .. #records)
