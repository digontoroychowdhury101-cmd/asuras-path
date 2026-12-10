-- Usage: run on the Play client (execute_luau Client, or sr.py `lua Client tools/qa/OpeningFlow.luau`) in a loop:
--   "CLICK x y <what>" -> user_mouse_input click there; "SPACE prologue" -> press Space; "WAIT ..." -> poll again.
--   "DONE camera <type>" only once the title scene is gone; set _G.QA_TitleOnly = true first for just TITLE_GONE / TITLE_UP.
-- Walks the opening flow (title Begin Journey, creation Enter the Path, Understood, the prologue). No names in the output.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

-- What TitleScene.build leaves behind until TitleScene.destroy runs (src/loading/TitleScene.luau).
local left = {}
for _, name in { "AsuraTitleSky", "AsuraTitleAtmosphere" } do
	if Lighting:FindFirstChild(name) then table.insert(left, name) end
end
if workspace:FindFirstChild("AsuraTitleScene") then table.insert(left, "AsuraTitleScene") end
for _, name in { "AsuraTitleDOF", "AsuraTitleBloom", "AsuraTitleSunRays", "AsuraTitleGrade" } do
	if camera and camera:FindFirstChild(name) then table.insert(left, name) end
end
local titleState = if #left == 0 then "TITLE_GONE" else "TITLE_UP " .. table.concat(left, ",")
if _G.QA_TitleOnly then return titleState end

local function at(d)
	local screen = d:FindFirstAncestorWhichIsA("ScreenGui")
	local inset = GuiService:GetGuiInset()
	local p = d.AbsolutePosition + d.AbsoluteSize / 2 + (if screen and not screen.IgnoreGuiInset then inset else Vector2.zero)
	return string.format("%.0f %.0f", p.X, p.Y)
end
local function find(root, text)
	if not root then return nil end
	for _, d in root:GetDescendants() do
		if d:IsA("TextButton") and d.Text == text and d.Visible and d.AbsoluteSize.X > 0 then return d end
	end
	return nil
end

local title = gui:FindFirstChild("AsuraTitle")
local begin = if title and title.Enabled then find(title, "Begin Journey") else nil
if begin then return if begin.TextTransparency <= 0.05 then "CLICK " .. at(begin) .. " begin" else "WAIT title fading in" end
local confirm = find(gui:FindFirstChild("AsuraCreation"), "Enter the Path")
if confirm then return "CLICK " .. at(confirm) .. " enter" end
local understood = find(gui, "Understood")
if understood then return "CLICK " .. at(understood) .. " understood" end
if gui:FindFirstChild("AsuraPrologue") then return "SPACE prologue" end
if title or gui:FindFirstChild("AsuraCreation") then return "WAIT flow busy" end
if #left > 0 then return "WAIT " .. titleState end
return "DONE camera " .. tostring(camera and camera.CameraType)
