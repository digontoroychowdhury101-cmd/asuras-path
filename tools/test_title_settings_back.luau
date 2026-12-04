--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local process = require("@lune/process")
local enum = roblox.Enum

local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local buttons: { [string]: () -> () } = {}
local bindings: { [any]: (string, any) -> any } = {}
local actions = {
	BindAction = function() end,
	BindActionAtPriority = function(_: any, _: string, callback: (string, any) -> any, _: boolean, _: number, ...: any)
		for _, key in { ... } do bindings[key] = callback end
	end,
	UnbindAction = function() table.clear(bindings) end,
}
local function waitForChild(_: any, name: string): string
	return name
end
local services: { [string]: any } = {
	ContextActionService = actions,
	GuiService = {},
	UserInputService = {},
	ReplicatedStorage = { WaitForChild = function()
		return { WaitForChild = function(_: any, name: string)
			return if name == "Shared" then { WaitForChild = waitForChild } else name
		end }
	end },
}

local comfort = false
local dependencies: { [string]: any } = {
	Config = { Camera = { FOVStep = 5, MinFOV = 50, MaxFOV = 100, SensitivityStep = 0.1, SensitivityMin = 0.1, SensitivityMax = 3 } },
	InputMap = { get = function() return { Keys = { "Escape" } } end },
	HudKit = {
		make = function(_: string, _: any, properties: any) return properties end,
		label = function(_: any, text: string) return { Text = text } end,
	},
	UiKit = {
		Theme = {},
		button = function(_: any, text: string, _: string, activate: () -> ())
			buttons[text] = activate
			return {}
		end,
	},
	UiWindow = {
		new = function() return { Root = { Visible = false }, Body = {}, Title = {} } end,
		isOpen = function(window: any) return window.Root.Visible and not window.FinishClose end,
		open = function(window: any) window.Root.Visible = true end,
		close = function(window: any, done: () -> ())
			window.FinishClose = function()
				window.Root.Visible = false
				window.FinishClose = nil
				done()
			end
		end,
	},
	ComfortSettings = { build = function() return function() end end },
	EffectsPreference = {
		get = function() return comfort end,
		set = function(value: boolean) comfort = value end,
	},
}
local path = "src/client/Controllers/PauseMenu.luau"
local PauseMenu = luau.load(fs.readFile(path), { debugName = path, environment = {
	game = { GetService = function(_: any, name: string) return assert(services[name], name) end },
	script = { Parent = { WaitForChild = waitForChild } },
	require = function(name: string) return assert(dependencies[name], name) end,
	Enum = enum, Vector2 = roblox.Vector2, UDim = roblox.UDim, UDim2 = roblox.UDim2,
} })()

local camera = { Fov = 70, Sensitivity = 1 }
local signal = { Connect = function() return {} end }
local menu = PauseMenu.new(camera, { SetMenu = function() end }, {}, { OnClientEvent = signal }, {}, {
	GetPropertyChangedSignal = function() return signal end,
})
local mainShown = false
menu.Show = function(self: any, name: string)
	PauseMenu.Show(self, name)
	mainShown = mainShown or self.Pages.Main.Visible
end

local function finishClose()
	if menu.Window.FinishClose then menu.Window.FinishClose() end
end

local hasOpenSettings = type(menu.OpenSettings) == "function"
check("title Settings entry point exists", hasOpenSettings)
local function openFromTitle()
	mainShown = false
	if hasOpenSettings then
		menu:OpenSettings(true)
	else
		-- Exercise the old title callback on the red run.
		menu:Open()
		menu:Show("Settings")
	end
end

for _, input in { "Back", "ButtonB", "Backspace" } do
	local function goBack()
		if input == "Back" then
			buttons.Back()
		else
			local callback = assert(bindings[enum.KeyCode[input]], input .. " is unbound")
			callback("AsuraRespiteBack", enum.UserInputState.Begin)
		end
	end

	openFromTitle()
	check(input .. " starts on title Settings", menu.Window.Root.Visible and menu.Pages.Settings.Visible)
	camera.Fov, camera.Sensitivity, comfort = 80, 1.5, true
	goBack()
	if input == "Back" then goBack() end
	finishClose()
	check(input .. " closes title Settings", menu.Window.Root.Visible == false)
	check(input .. " never shows Main from title Settings", not mainShown and not menu.Pages.Main.Visible)
	check(input .. " reverts title Settings", camera.Fov == 70 and camera.Sensitivity == 1 and not comfort)
	menu:Close()
	finishClose()

	menu:Open()
	buttons.Settings()
	check(input .. " starts on in-game Settings", menu.Window.Root.Visible and menu.Pages.Settings.Visible)
	camera.Fov, camera.Sensitivity, comfort = 80, 1.5, true
	goBack()
	check(input .. " returns to open Main in-game", menu.Window.Root.Visible and menu.Pages.Main.Visible and not menu.Pages.Settings.Visible)
	check(input .. " reverts in-game Settings", camera.Fov == 70 and camera.Sensitivity == 1 and not comfort)
	menu:Close()
	finishClose()
end

openFromTitle()
menu:Close()
finishClose()
menu:Open()
menu:Show("Settings")
buttons.Back()
check("direct Close clears the title entry flag", menu.Window.Root.Visible and menu.Pages.Main.Visible)

print(string.format("title settings back: %d passed, %d failed", passed, failed))
process.exit(if failed == 0 then 0 else 1)
