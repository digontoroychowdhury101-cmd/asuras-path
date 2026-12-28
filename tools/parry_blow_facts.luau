--!nonstrict
-- See tools/qa/parry_blow.py: what the game itself says about one blow. Everything is read out of the game's own files, nothing is written down here a second time.
local fs, luau, rb = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local Scene = require("./rig_scene")
local ask = require("./_blow_ask")
local Weapons = require("../src/simulation/WeaponSchema")
local Rules = require("../src/shared/BossEncounterRules")
local Contacts = require("../src/shared/BossAnimationRules").Contacts
local boss = require("../src/shared/WorldDefinitions").Bosses[ask.boss]
local Rigs = Scene.load("src/shared/BossRigs.luau", {})
local function between(path, from, to)
	local text = string.gsub(fs.readFile(path), "\r", "")
	local a = assert(string.find(text, from, 1, true), path .. ": no " .. from)
	return string.sub(text, a, assert(string.find(text, to, a, true), path .. ": no " .. to) - 1)
end
local function json(x)
	if type(x) == "table" then
		local out = {}
		if #x > 0 then for _, v in x do table.insert(out, json(v)) end return "[" .. table.concat(out, ",") .. "]" end
		for k, v in x do table.insert(out, string.format("%q:%s", k, json(v))) end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return if type(x) == "string" then string.format("%q", x) else tostring(x)
end
local function pt(v) return { v.X, v.Y, v.Z } end
local CLASH = "src/client/Controllers/ParryClash.luau"
local STEEL = luau.load(between(CLASH, "local STEEL", "local UPPER") .. "\nreturn STEEL", { environment = { Vector3 = rb.Vector3 } })()
local lands = luau.load("local Weapons, Workspace = ...\n" .. between(CLASH, "local HELD = ", "-- Whether the server will call this press") .. "\nreturn lands", { environment = { string = string, tonumber = tonumber, type = type } })(
	Weapons, { GetAttribute = function(_, name) return name == "AsuraAnselmStrings" end })
local ai = luau.load("local Tempo, PERILOUS_LEAD = ...\n" .. between("src/server/Services/AIService.luau", "local Telegraph = {}", "AIService.Telegraph = table.freeze(Telegraph)") .. "\nreturn Telegraph")(require("../src/simulation/Tempo"), 0.65)

local told = { boss = boss ~= nil, scale = boss and boss.Scale or 1, contacts = (Contacts[ask.boss] or {})[ask.blow] or {}, bodies = {}, cuts = {} }
-- The blow: a swing of his weapon, or a row of his own attacks; one with Cuts has several, and the ending is chosen by where they stand.
local move, moments, class = Weapons.findMove(Weapons.get("Guandao"), ask.blow), {}, nil
if move then
	class = ai.classify(move)
	table.insert(told.cuts, { heavy = move.Kind == "Heavy", exact = (ai.Reach[ask.boss] or {})[ask.blow] ~= nil })
	table.insert(moments, 0)
else
	local row = nil
	pcall(function() row = require("../src/shared/AnselmStrings").Moves[ask.blow] end)
	for _, list in require("../src/shared/BossAttackCatalog") do
		if type(list) == "table" then for _, one in list do if type(one) == "table" and one.Id == ask.blow then row = row or one end end end
	end
	if row then
		class = Rules.warning(row.Kind)
		for _, cut in row.Cuts or { row } do table.insert(told.cuts, { heavy = not cut.Light, exact = true }); table.insert(moments, cut.At or 0) end
		for _, ending in row.Ends or {} do for _, cut in ending.Cuts do table.insert(told.cuts, { heavy = not cut.Light, exact = true, ending = ending.Id }); table.insert(moments, cut.At) end end
	end
end
-- Does the player's machine take it for a blow to be met, and at the moment that counts? ParryClash's own `lands`, asked with the warning the server writes: one, at the first cut.
for n, at in moments do
	local when = lands({ Actor = { GetAttribute = function(_, name)
		return if name == "AsuraBossPhase" then ask.form elseif name == "AsuraTelegraph" then string.format("%s|%s|%.3f", class, ask.blow, 1000) else nil
	end } })
	told.cuts[n].seen = when ~= nil and math.abs(when - 1000 - at) < 0.002
end
for template, steel in STEEL do
	local def = Rigs.ByTemplate[template]
	if string.find(template, "^AsuraBoss_" .. ask.boss .. "_P" .. ask.form .. "%f[^%d]") then
		local body = { steel = { pt(steel[1]), pt(steel[2]), pt(steel[3]), pt(steel[4]) }, joints = {}, weapon = "", hung = "" }
		if def and def.Grip then
			body.weapon = def.Grip.Weapon
			for _, one in def.Joints do body.joints[one.Bone] = { pt(one.At), one.Parent } end
			for _, one in def.Helpers do if one.Bone == def.Grip.Weapon then body.joints[one.Bone] = { pt(one.At), one.Parent }; body.hung = one.Parent end end
			body.onehand = def.Grip.OneHand[ask.boss .. "_P" .. ask.form .. "_" .. ask.blow] == true
			-- the three points lie on the weapon the hands hold: the point down the wood on the haft's middle line, the steel's foot beyond its end
			local function beside(q)
				local near = 9
				for n = 2, #def.Grip.Line do
					local a, b = def.Grip.Line[n - 1], def.Grip.Line[n]
					local u, from = rb.Vector3.new(b.X - a.X, b.Y - a.Y, b.Z - a.Z), rb.Vector3.new(q.X - a.X, q.Y - a.Y, q.Z - a.Z)
					near = math.min(near, (from - u * math.clamp(from:Dot(u) / u:Dot(u), 0, 1)).Magnitude)
				end
				return near
			end
			body.wood, body.palm = beside(steel[3]), beside(def.Grip.Right)
		end
		told.bodies[template] = body
	end
end
print("FACTS" .. json(told) .. "FACTS")
