--!strict
-- Run from the project root: lune run tools/test_hearth_banner.luau
local fs = require("@lune/fs")
local Kit = require("../src/shared/HearthScene")

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end
local function src(path: string): string
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end

local client = src("src/client/Controllers/HearthScene.client.luau")
local start = client:match("function scene%.start%b()(.-)\n\tend") or ""
local finish = client:match("local function finish%b()(.-)\n\tend") or ""
local interface = src("src/client/Controllers/InterfaceController.luau")
local discoveries = interface:match("local function discoveries%b()(.-)\n\tend") or ""
local deferred = discoveries:match("task%.spawn%(function%b()(.-)\n\t\t\t\tend%)") or ""

check("the shared kit names the local playing attribute", Kit.PlayingAttribute == "AsuraHearthPlaying")
check("starting the scene sets the attribute", has(start, "player:SetAttribute(Kit.PlayingAttribute, true)"))
check("finishing the scene clears the attribute", has(finish, "player:SetAttribute(Kit.PlayingAttribute, false)"))
check("the newest hearth discovery waits for playback", has(discoveries, "local id = new[#new]")
	and discoveries:match("if id == Kit%.Id then%s*task%.spawn%(") ~= nil
	and has(deferred, "player:GetAttribute(Kit.PlayingAttribute)"))
check("other discoveries call the banner and stinger immediately", discoveries:match("else%s*showDiscovery%b()%s*end%s*end$") ~= nil
	and has(discoveries, 'self:ShowBanner(string.upper(WorldMap.placeName(id)), "Discovered", 3)')
	and has(discoveries, 'Audio.group(Audio.play("Discovery", SoundService, 0.40, false, 1), "Music")'))
check("the deferred path has a 75-second fallback", deferred:match("%f[%d]75%f[%D]") ~= nil)

print(string.format("hearth banner: %d passed, %d failed", passed, failed))
if failed > 0 then error("hearth banner failed") end
