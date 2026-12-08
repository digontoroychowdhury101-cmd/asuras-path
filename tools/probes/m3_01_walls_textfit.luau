-- Client probe for expansion card M3-01 ("Walls that remember"): the text-fit check the server probe cannot do.
-- A server cannot measure GUI layout (it reads the reading card as 0x0), so this runs on the client. Inject it as a
-- LocalScript (tools/qa/qa_inject.py, file name m3_01_walls_textfit.client.luau). It only reads properties.
--
-- What it checks, on the note the server opens in this player's PlayerGui (BillboardGui "HiddenWallNote", made by
-- HiddenWallService.showNote): the Card frame, the Title label and the Lines label each have a non-zero AbsoluteSize,
-- and the text fits. Lines is TextScaled, so its test is TextFits == true. Title is not scaled, so its test is
-- TextBounds inside AbsoluteSize. The Lines text must also sit inside the Card.
--
-- HOW TO RUN (order matters). The server probe m3_01_walls.luau opens the note at its "the find in the room reads"
-- step (Walls.Read) and checks it 0.2 s later, then walks the player back to Front - 8, which is more than
-- ReadDistance + 6 studs from the prop. The service's sweep then closes the note (it otherwise lasts 40 s). So the
-- note is on screen for only about a second, and this probe must already be waiting when it appears:
--   1. Inject this probe first, in the same Play session. It waits up to 120 s (Stage "Waiting").
--   2. Then start the server probe. When its log reaches the "find in the room reads" line, this probe samples the
--      note within a frame or two.
--   3. Read Done, Log and Stage from this LocalScript's attributes. Done is "PASS" or "FAIL n".
-- Alternative (no race): read the find by hand in Play, standing within 6 studs of the prop, and leave the note open
-- (40 s); this probe measures it the same way.
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local lines = {}
local failures = 0
local function setStage(name: string)
	script:SetAttribute("Stage", name)
end
local function log(text: string)
	table.insert(lines, text)
	script:SetAttribute("Log", table.concat(lines, "\n"))
end
local function check(name: string, ok: boolean, detail: string)
	if not ok then
		failures += 1
	end
	log((if ok then "PASS " else "FAIL ") .. name .. "  (" .. detail .. ")")
end
local function fmt(v: Vector2): string
	return string.format("%dx%d", math.round(v.X), math.round(v.Y))
end

setStage("Waiting")
local playerGui = player:WaitForChild("PlayerGui")

-- The note is visible once it is parented to PlayerGui, enabled, and the Card has been laid out (non-zero size).
local function findNote(): BillboardGui?
	local gui = playerGui:FindFirstChild("HiddenWallNote")
	if gui and gui:IsA("BillboardGui") and gui.Enabled then
		local card = gui:FindFirstChild("Card")
		if card and card:IsA("GuiObject") and card.Visible and card.AbsoluteSize.X > 0 then
			return gui
		end
	end
	return nil
end

local note: BillboardGui? = nil
local deadline = os.clock() + 120
while os.clock() < deadline do
	note = findNote()
	if note then
		break
	end
	task.wait() -- one frame, so a short-lived note is not missed
end

if not note then
	check("the reading note appears within 120 s", false, "no visible HiddenWallNote in PlayerGui")
	script:SetAttribute("Done", "FAIL " .. failures)
	setStage("Done")
	return
end

setStage("Measuring")
log("NOTE note seen at " .. tostring(note:GetFullName()))

-- Layout of text lands a frame or two after the gui appears; wait for non-zero TextBounds, but stop if it is closed.
local card = note:FindFirstChild("Card") :: GuiObject
local body = note:FindFirstChild("Lines", true) :: TextLabel?
local title = note:FindFirstChild("Title", true) :: TextLabel?
local settle = os.clock() + 1.5
while note.Parent and body and body.TextBounds.X <= 0 and os.clock() < settle do
	task.wait()
end

-- Take every reading in one go (no yields) so the numbers belong to the same frame.
local cardSize = card.AbsoluteSize
check("the Card has a size", cardSize.X > 0 and cardSize.Y > 0, "Card " .. fmt(cardSize))

if title then
	local size, bounds = title.AbsoluteSize, title.TextBounds
	check("the Title has a size", size.X > 0 and size.Y > 0, "Title " .. fmt(size))
	local fits = if title.TextScaled then title.TextFits else (bounds.X <= size.X + 1 and bounds.Y <= size.Y + 1)
	check("the Title text fits", fits, string.format("size=%s bounds=%s textsize=%d", fmt(size), fmt(bounds), title.TextSize))
else
	check("the Title label exists", false, "no Title under HiddenWallNote")
end

if body then
	local size, bounds = body.AbsoluteSize, body.TextBounds
	check("the Lines label has a size", size.X > 0 and size.Y > 0, "Lines " .. fmt(size))
	local fits = if body.TextScaled then body.TextFits else (bounds.X <= size.X + 1 and bounds.Y <= size.Y + 1)
	check("the Lines text fits (TextFits)", fits, string.format("TextFits=%s size=%s bounds=%s textsize=%d scaled=%s",
		tostring(body.TextFits), fmt(size), fmt(bounds), body.TextSize, tostring(body.TextScaled)))
	check("the Lines text sits inside the Card", bounds.X <= cardSize.X and bounds.Y <= cardSize.Y,
		string.format("bounds=%s card=%s", fmt(bounds), fmt(cardSize)))
	check("the Lines text is readable", body.TextSize >= 8, "TextSize " .. tostring(body.TextSize))
else
	check("the Lines label exists", false, "no Lines under HiddenWallNote")
end

log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
script:SetAttribute("Done", if failures == 0 then "PASS" else "FAIL " .. failures)
setStage("Done")
