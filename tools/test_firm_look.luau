--!nonstrict
-- A boss who will not flinch (FirmLook): it shows exactly while AsuraFirm is on the model, never on the body itself, a blow on her parts
-- round her and no other event does, and nothing stays behind. The real module on the viewer's shim; how it looks is for
-- tools/qa/vfx_preview/firm.luau and Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local passed, failed = 0, 0
local function check(name: string, ok: any, note: any?) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end end
local function sources(folder)
	return setmetatable({}, { __index = function(_, name) local ok, text = pcall(fs.readFile, folder .. "/" .. name .. ".luau"); return if ok then text else nil end })
end
local left: string? = nil
local function play(job)
	luau.load(fs.readFile("tools/qa/vfx_preview/preview.luau"), { debugName = "preview", environment = { __JOB = job, __CAM = { 0, 6, 14, 0, 3, 0 }, require = function() return require("./roblox_shim") end,
		__SOURCES = { Shared = sources("src/shared"), Simulation = sources("src/simulation"), Controllers = sources("src/client/Controllers") },
		print = function(line) left = left or string.match(line, "^LEFT (%d+)$") end } })()
end
play(function(w)
	local V3 = w.V3
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", V3.new(1.4, 4.1, -8), V3.new(0, 0, 1), w.C3.fromRGB(64, 52, 66), 1.35)
	w.Entities[3] = w.Figure("Far", V3.new(0, 4.1, -300), V3.new(0, 0, 1), w.C3.fromRGB(64, 52, 66), 1.35)
	local land, cast
	w.State.OnEvent = function(_, fn) land = fn; return function() land = nil end end
	w.State.OnCue = function(_, fn) cast = fn; return function() cast = nil end end
	local stop = w.Controllers.FirmLook.start(w.State)
	local boss, far = w.Entities[2].Model, w.Entities[3].Model
	local body = #boss:GetDescendants()
	local function look() -- what it has in the world: folders, emitters that still give, streaks, parts that can be seen
		local out = { Folders = 0, Giving = 0, Streaks = 0, Solid = 0, Stones = {} }
		for _, f in w.Workspace:GetDescendants() do
			if f.Name ~= "FirmLook" then continue end
			out.Folders += 1
			for _, d in f:GetDescendants() do
				if d:IsA("ParticleEmitter") and d.Rate > 0 then out.Giving += 1
				elseif d:IsA("Beam") then out.Streaks += 1
				elseif d:IsA("BasePart") and d.Transparency < 1 then if d.Name == "Stone" then table.insert(out.Stones, d) else out.Solid += 1 end end
			end
		end
		return out
	end
	local function hit(kind, target, value, kinds)
		land({ Kind = kind, Source = 1, Target = target, Point = V3.new(1.4, 4, -7), Value = value or 24, Presentation = if kinds then { Kinds = kinds } else nil })
	end
	w.at(0.2, function() hit("Hit", 2); check("without the attribute nothing shows, not even for a blow", look().Folders == 0) end)
	w.at(0.3, function() boss:SetAttribute("AsuraFirm", true); far:SetAttribute("AsuraFirm", true) end)
	w.at(0.45, function()
		local l = look()
		check("a tenth of a second later it shows, for the near one only", l.Folders == 1 and l.Giving == 2, l.Folders .. " " .. l.Giving)
		check("nothing solid but broken stones", l.Solid == 0 and #l.Stones == 8, #l.Stones)
		local root, close, sides, heights = w.Entities[2].Root.Position, math.huge, { 0, 0 }, {}
		for _, s in l.Stones do
			local d = V3.new(s.CFrame.Position.X - root.X, 0, s.CFrame.Position.Z - root.Z)
			close = math.min(close, d.Magnitude - s.Size.Magnitude / 2)
			heights[math.floor(s.CFrame.Position.Y * 4)] = true
			for _, o in l.Stones do local e = V3.new(o.CFrame.Position.X - root.X, 0, o.CFrame.Position.Z - root.Z); if s == l.Stones[1] then local k = if d.Unit:Dot(e.Unit) > 0 then 1 else 2; sides[k] += 1 end end
			check("a stone neither collides nor can be hit", not s.CanCollide and not s.CanQuery and not s.CanTouch)
		end
		local levels = 0; for _ in heights do levels += 1 end
		check("they hang clear of her body, most on one side, at many heights", close > 1.5 and sides[1] >= 5 and sides[2] >= 1 and levels >= 5, close .. " " .. sides[1] .. "/" .. sides[2] .. " " .. levels)
		check("nothing is hung on her body", #boss:GetDescendants() == body + 1 or #boss:GetDescendants() == body, #boss:GetDescendants() - body) -- + 1: the sound
		for _, kind in { "Block", "Whiff", "StanceBreak", "DeflectSpark" } do hit(kind, 2) end
		hit("Hit", 1)
		check("only a blow that lands on her parts round her", look().Streaks == 0)
		hit("Hit", 2, 6)
		check("a tick of burning is no blow", look().Streaks == 0)
		hit("Hit", 2, 40, { "Hit", "StanceBreak" })
		check("nor is the blow that breaks her stance shrugged off", look().Streaks == 0)
		hit("Armored", 2)
	end)
	w.at(0.5, function() check("then it does, on both sides", look().Streaks == 4, look().Streaks) end)
	w.at(1, function() check("and is over at once", look().Streaks == 0 and look().Giving == 2) end)
	w.at(1.1, function() boss:SetAttribute("AsuraFirm", nil) end)
	w.at(1.15, function() check("it lets go with the attribute", look().Giving == 0); hit("Hit", 2); check("a blow after that is an ordinary one", look().Streaks == 0) end)
	w.at(3.2, function() check("and clears", look().Folders == 0, look().Folders) end)
	-- broken by a spell that interrupts: the stones burst at once, whichever of the two arrives first
	local function spell(id, at) cast({ Kind = "SpellHit", Source = 1, Time = w.Now(), Data = { spell = id, position = at or V3.new(1.4, 4, -8) } }) end
	w.at(3.3, function() boss:SetAttribute("AsuraFirm", true) end)
	w.at(3.6, function() check("it can come again", look().Folders == 1); spell("ThunderclapPalm"); hit("Hit", 2, 16); check("the palm that breaks her is not shrugged off first", look().Streaks == 0); boss:SetAttribute("AsuraFirm", nil) end)
	w.at(3.7, function() check("Thunderclap Palm bursts every stone at once", #look().Stones == 0 and look().Folders == 1, #look().Stones) end)
	w.at(5.7, function() check("and that clears too", look().Folders == 0); boss:SetAttribute("AsuraFirm", true) end)
	w.at(6, function() boss:SetAttribute("AsuraFirm", nil) end)
	w.at(6.1, function() check("let go, they still hang for a moment", #look().Stones == 8); spell("ThunderclapPalm") end)
	w.at(6.2, function() check("the spell's word may come second", #look().Stones == 0, #look().Stones) end)
	w.at(8.2, function() boss:SetAttribute("AsuraFirm", true) end)
	w.at(8.4, function() spell("DragonsMaw"); spell("ThunderclapPalm", V3.new(1.4, 4, 40)); boss:SetAttribute("AsuraFirm", nil) end)
	w.at(8.5, function() check("a spell that does not interrupt, or one far off, leaves the ordinary end", #look().Stones == 8, #look().Stones) end)
	w.at(9, function() spell("ThunderclapPalm") end)
	w.at(9.1, function() check("a palm long after it let go changes nothing", #look().Stones > 0) end)
	w.at(10.6, function() boss:SetAttribute("AsuraFirm", true) end)
	w.at(10.8, function() stop() end)
	w.at(10.9, function() check("stopping takes everything with it", look().Folders == 0 and land == nil and cast == nil) end)
	return 11.1
end)
local boot = fs.readFile("src/client/Bootstrap.client.luau")
check("the client starts it and stops it", string.find(boot, "FirmLook.start(state)", 1, true) and string.find(boot, "stopFirmLook()", 1, true))
check("the module is in the place", string.find(fs.readFile("default.project.json"), "src/client/Controllers/FirmLook.luau", 1, true))
print(string.format("firm look: %d passed, %d failed", passed, failed))
if failed > 0 then error("failed") end
