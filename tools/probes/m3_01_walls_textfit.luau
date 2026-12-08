-- Client probe for expansion card M3-01 ("Walls that remember"): the text-fit check the server probe cannot do.
-- A server cannot measure GUI layout (it reads the reading card as 0x0), so this runs on the client. Inject it as a
-- LocalScript (tools/qa/qa_inject.py, file name m3_01_walls_textfit.client.luau). It only reads properties, plus one
-- temporary ScreenGui of its own (see below) that it removes again.
--
-- What it checks, on the note the server opens in this player's PlayerGui (BillboardGui "HiddenWallNote", made by
-- HiddenWallService.showNote):
--   1. the note reaches the client, enabled, with its Adornee (the find's prop) resolved;
--   2. the note is drawn: the Card has a non-zero AbsoluteSize. A BillboardGui is laid out only while Roblox draws
--      it, which needs the adornee in front of the camera and the CAMERA within MaxDistance. Until the 8 Dec fix
--      MaxDistance was 16, shorter than the camera's boom behind a reader at the prompt's edge. The server probe
--      teleports the character but the camera keeps its yaw, so the prop can sit behind the lens: that case is a
--      NOTE, not a FAIL, and the fit is measured on a copy (3);
--   3. the text fits: Card, Title and Lines have a size, Lines (TextScaled) has TextFits, Title's TextBounds sit
--      inside its AbsoluteSize, and the Lines text sits inside the Card. Measured on the live note when it is drawn,
--      otherwise on a copy of its Card in a temporary ScreenGui at the note's pixel size (layout is the same: the
--      note's Size is in offset pixels).
--
-- HOW TO RUN (order matters). The server probe m3_01_walls.luau opens the note at its "the find in the room reads"
-- step (Walls.Read), holds it about 3 s, then walks the player back to Front - 8, and the service's sweep closes it.
--   1. Inject this probe first, in the same Play session. It waits up to 120 s (Stage "Waiting").
--   2. Then start the server probe. Keep Studio focused (an unfocused client steps at about 5 Hz).
--   3. Read Done, Log and Stage from this LocalScript's attributes. Done is "PASS" or "FAIL n".
-- Alternative (no race): read the find by hand in Play, standing within 6 studs of the prop, and leave the note open
-- (40 s); this probe measures it the same way.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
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
local function finish()
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
	script:SetAttribute("Done", if failures == 0 then "PASS" else "FAIL " .. failures)
	setStage("Done")
end

setStage("Waiting")
local playerGui = player:WaitForChild("PlayerGui")

-- 1. Arrival: any HiddenWallNote in PlayerGui (drawn or not).
local note: BillboardGui? = nil
local deadline = os.clock() + 120
while os.clock() < deadline do
	local gui = playerGui:FindFirstChild("HiddenWallNote")
	if gui and gui:IsA("BillboardGui") then
		note = gui
		break
	end
	task.wait() -- one frame, so a short-lived note is not missed
end
if not note then
	check("the reading note reaches the client within 120 s", false, "no HiddenWallNote in PlayerGui")
	finish()
	return
end
setStage("Measuring")
check("the reading note reaches the client", true, note:GetFullName())
check("the note is enabled", note.Enabled, "Enabled " .. tostring(note.Enabled))
local card = note:WaitForChild("Card", 2) :: GuiObject?
if not card then
	check("the Card exists", false, "no Card under HiddenWallNote")
	finish()
	return
end

-- 2. Drawn: wait up to 2.5 s (while the note stays open) for the Card to be laid out.
local adornResolved = false
local settle = os.clock() + 2.5
while note.Parent and card.AbsoluteSize.X <= 0 and os.clock() < settle do
	adornResolved = adornResolved or note.Adornee ~= nil
	task.wait()
end
adornResolved = adornResolved or note.Adornee ~= nil
check("the note's Adornee resolves on the client (the prop streamed in)", adornResolved,
	"Adornee " .. tostring(note.Adornee and note.Adornee:GetFullName()))
local drawn = card.AbsoluteSize.X > 0
if drawn then
	log("NOTE the live note is drawn; measuring it")
else
	local camera = Workspace.CurrentCamera
	local adornee = note.Adornee
	if camera and adornee and adornee:IsA("BasePart") then
		local at = adornee.Position + note.StudsOffset
		local screen, onScreen = camera:WorldToViewportPoint(at)
		local far = (camera.CFrame.Position - adornee.Position).Magnitude
		local culled = far > note.MaxDistance
		check("the camera is within the note's MaxDistance", not culled,
			string.format("camera %.1f studs from the prop, MaxDistance %s", far, tostring(note.MaxDistance)))
		if onScreen and screen.Z > 0 and not culled then
			check("the note is drawn while its prop is on screen", false, "Card 0x0 with the prop on screen")
		else
			log(string.format("NOTE the note is not drawn: prop on screen=%s (depth %.1f); the camera keeps its yaw "
				.. "after the server teleport. Measuring a copy instead.", tostring(onScreen), screen.Z))
		end
	end
end

-- 3. Fit. A copy of the Card at the note's pixel size when the live note is not drawn (or already closed).
local holder: ScreenGui? = nil
local measureCard: GuiObject = card
if not drawn or not note.Parent then
	local copy = card:Clone()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "M3_01_FitProbe"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(note.Size.X.Offset, note.Size.Y.Offset)
	frame.Parent = screenGui
	copy.Parent = frame
	screenGui.Parent = playerGui
	holder = screenGui
	measureCard = copy
end
local body = measureCard:FindFirstChild("Lines", true) :: TextLabel?
local title = measureCard:FindFirstChild("Title", true) :: TextLabel?
local textSettle = os.clock() + 1.5
while body and body.TextBounds.X <= 0 and os.clock() < textSettle do
	task.wait()
end

-- Take every reading in one go (no yields) so the numbers belong to the same frame.
local cardSize = measureCard.AbsoluteSize
check("the Card has a size", cardSize.X > 0 and cardSize.Y > 0, "Card " .. fmt(cardSize) .. (if holder then " (copy)" else ""))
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
if holder then
	holder:Destroy()
end
finish()
