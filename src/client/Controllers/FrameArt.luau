--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/FrameArt
-- Hung Bronze: cast-bronze frames for the objective tracker, the minimap with its three buttons and the Arsenal button,
-- made to sit beside the Bell Rail (HotbarArt). Sprites and numbers: outputs/concepts/interface/tools/sprites.py.
-- Two conditions: all four ids are set (after the creator's yes for the exact files), and the switch below is on. Else every
-- piece keeps today's drawn look. In Studio the workspace attribute AsuraNewFrames = true turns it on, live, for one Play.
-- Touch keeps today's look too: each owner calls show(false) there.
local RunService = game:GetService("RunService")
local Art = {}

Art.Enabled = false -- OFF until the creator has seen both looks filmed in the game
Art.Attribute = "AsuraNewFrames"
Art.Ids = { Tracker = "rbxassetid://112685956774083", Ring = "rbxassetid://127512636152011", Button = "rbxassetid://75348564703427", Arsenal = "rbxassetid://140562732918973" }

-- Authored pixels, before each piece's UIScale.
Art.PanelTop = 40 -- the tracker's top edge with the frame on (64 without): the frame hangs from a rail above it
Art.Tracker = { X = -14, Y = -31.4, W = 389.2, H = 153.1 } -- from the panel's top-left corner; the plain field is the 360 x 98 panel
Art.Ring = { X = -5.8, Y = -9, W = 207.6, H = 211.1 } -- in the 190 x 190 minimap root; its opening is 138 across, over the disc's edge
Art.Letters = 8 -- how much further in the compass letters stand, clear of the ring's lip
Art.Seats = { { 180, 123.5 }, { 162.2, 157.7 }, { 132.3, 178.8 } } -- centres of the ring's three button seats: map, help, menu
Art.Button = 35.5 -- one bronze seat, over a 30 px button
Art.RowStep = 42 -- the open world's button row, where each button has its own seat
Art.Arsenal = { W = 104, H = 119.2, Bottom = 88, Tab = 0.9 } -- the seal stands on the caption line; Tab is the key plate's centre
local REST = Color3.fromRGB(226, 222, 214) -- a little under full, so a hovered or selected piece can brighten

function Art.ready(): boolean
	return Art.Ids.Tracker ~= "" and Art.Ids.Ring ~= "" and Art.Ids.Button ~= "" and Art.Ids.Arsenal ~= ""
end

-- Whether the frames show now; every owner asks each frame.
function Art.on(): boolean
	return Art.ready() and (Art.Enabled or (RunService:IsStudio() and workspace:GetAttribute(Art.Attribute) == true))
end

function Art.image(parent: Instance, name: string, id: string, position: UDim2, w: number, h: number, zindex: number): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name, image.Image, image.BackgroundTransparency, image.BorderSizePixel = name, id, 1, 0
	image.Position, image.Size, image.ZIndex, image.ImageColor3 = position, UDim2.fromOffset(w, h), zindex, REST
	image.Active = false
	image.Parent = parent
	return image
end

-- Brightens `image` while `button` is hovered or selected (the drawn rims it covers used to do this).
function Art.focus(button: GuiButton, image: ImageLabel)
	local hovered, selected = false, false
	local function refresh() image.ImageColor3 = if hovered or selected then Color3.new(1, 1, 1) else REST end
	button.MouseEnter:Connect(function() hovered = true; refresh() end)
	button.MouseLeave:Connect(function() hovered = false; refresh() end)
	button.SelectionGained:Connect(function() selected = true; refresh() end)
	button.SelectionLost:Connect(function() selected = false; refresh() end)
end

return Art
