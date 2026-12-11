--!nonstrict
-- QaOpening, the Studio-only hook that lets a two-client harness pass the title and appearance screen (orchestrator,
-- 11 Dec 2026). Pins two things: the hook presses through each screen's OWN handler (the one the button and the Confirm
-- key run), and it stays off unless Studio AND the runtime attribute are both true.
-- Run from the project root: python3 tools/lune_compat.py tools/test_qa_opening.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function count(text, plain)
	local n, at = 0, 1
	while true do
		local i = string.find(text, plain, at, true)
		if not i then return n end
		n += 1; at = i + #plain
	end
end

-- 1. One handler per screen: the button, the Confirm key and the hook all go through it.
local title = fs.readFile("src/client/Controllers/TitleScreen.luau")
check("title: choice fired only inside pick", count(title, "choice:Fire(") == 1 and count(title, "local function pick(label: string) choice:Fire(label) end") == 1)
check("title: the button calls pick", count(title, "button.Activated:Connect(function() pick(label) end)") == 1)
check("title: the Confirm key calls pick", count(title, "pick(items[focus].Label)") == 1)
check("title: the hook calls pick with Begin Journey", count(title, 'QaOpening.watch(function() pick("Begin Journey") end)') == 1)
check("title: the hook stops when the title closes", count(title, "stopQa()") == 1)
local creation = fs.readFile("src/client/Controllers/CharacterCreation.luau")
check("creation: done fired only inside finish", count(creation, "done:Fire()") == 1)
check("creation: the button calls finish", count(creation, "confirm.Activated:Connect(finish)") == 1)
check("creation: the hook calls finish", count(creation, "QaOpening.watch(finish)") == 1)
check("creation: the hook stops when the screen closes", count(creation, "stopQa()") == 1)

-- 2. The gate, on a fake game: off without the attribute, off outside Studio, off for a non-true value, once when on.
local function run(isStudio, value, setLater)
	local listeners, presses = {}, 0
	local store = {
		GetAttribute = function(_, name) return if name == "AsuraQAPassOpening" then value else nil end,
		GetAttributeChangedSignal = function(_, _name)
			return { Connect = function(_, f) table.insert(listeners, f); return { Disconnect = function() table.clear(listeners) end } end }
		end,
	}
	local game = { GetService = function(_, name)
		if name == "RunService" then return { IsStudio = function() return isStudio end } end
		return store
	end }
	local env = { game = game, task = { defer = function(f) f() end } }
	local Q = luau.load(fs.readFile("src/client/Controllers/QaOpening.luau"), { debugName = "QaOpening", environment = env })()
	local stop = Q.watch(function() presses += 1 end)
	if setLater ~= nil then
		value = setLater
		for _, f in table.clone(listeners) do f() end
		for _, f in table.clone(listeners) do f() end -- a second change must not press again
	end
	stop()
	return presses, #listeners
end
check("gate off without the attribute", (run(true, nil)) == 0)
check("gate off outside Studio", (run(false, true)) == 0)
check("gate off for a non-true value", (run(true, "true")) == 0)
check("gate on: one press", (run(true, true)) == 1)
check("gate opened during Play: one press", (run(true, nil, true)) == 1)
local _, left = run(true, nil)
check("stop disconnects the listener", left == 0)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then error("test_qa_opening failed") end
