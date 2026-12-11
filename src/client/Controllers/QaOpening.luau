--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/QaOpening
-- A Studio-only test hook through the opening (title and appearance screen; the prologue plays out alone), for two-client
-- harnesses: a script cannot press those screens on each client (ContextActionService:CallFunction needs RobloxScript,
-- 11 Dec 2026). Each screen passes its OWN handler to watch, so the flow completes exactly as a press would. Off unless both hold:
-- RunService:IsStudio(), and the server has set ReplicatedStorage's ATTRIBUTE to true during Play. Nothing creates the
-- attribute in Edit, and tools/qa/PreSaveAssetCheck.luau fails if it is there, so a saved place never carries it.
local QaOpening = {}
QaOpening.ATTRIBUTE = "AsuraQAPassOpening"

function QaOpening.allowed(isStudio: boolean, value: any): boolean
	return isStudio and value == true
end

-- Calls press once, deferred so the screen is already waiting on its choice, when the gate is (or turns) open.
-- Returns a stop function; call it when the screen closes.
-- shortcut: one press per screen, so if the attribute turns true while the title's Settings page is open the press is
-- spent and lost; harness-only, upgrade to re-press on Settings close if a harness ever opens Settings first.
function QaOpening.watch(press: () -> ()): () -> ()
	local RunService = game:GetService("RunService")
	if not RunService:IsStudio() then return function() end end
	local store = game:GetService("ReplicatedStorage")
	local fired = false
	local function check()
		if not fired and QaOpening.allowed(true, store:GetAttribute(QaOpening.ATTRIBUTE)) then
			fired = true
			task.defer(press)
		end
	end
	local changed = store:GetAttributeChangedSignal(QaOpening.ATTRIBUTE):Connect(check)
	check()
	return function() changed:Disconnect() end
end

return QaOpening
