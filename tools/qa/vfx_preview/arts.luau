-- Preview job: weapon arts, one after another, each with its wind-up. --set 'LIST={"Jian","Dao"}' picks which; the names are the
-- weapons of ArtLooks. The timings are WeaponSchema's own (frames at 60): startup, active, reach.
local ARTS = {
	Unarmed = { 20, 4, 5 }, Jian = { 20, 12, 8 }, Dao = { 22, 14, 7.5 }, Guandao = { 26, 16, 11.5 }, Odachi = { 42, 7, 13 }, TwinDaggers = { 26, 7, 5 },
	ChainScythe = { 31, 7, 15 }, Catalyst = { 29, 7, 8 }, IronBullMaul = { 40, 6, 13 }, SeventhClapper = { 44, 7, 12 },
}
local ORDER = { "Jian", "Dao", "Guandao" }
local GAP = 1.7
return function(w)
	local V3, C = w.V3, w.Controllers
	w.Workspace:SetAttribute("AsuraNewHitLooks", true)
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Foe", V3.new(1.2, 3, -6.5), V3.new(0, 0, 1), w.C3.fromRGB(96, 84, 74), 1)
	local list = LIST or ORDER
	for i, weapon in list do
		local a = ARTS[weapon]
		w.at((i - 1) * GAP + 0.1, function()
			C.ArtLooks.strike(w.Workspace, weapon, w.Entities[1].Model, w.Entities[1].Root, V3.new(0, 0, -1), a[3], a[1] / 60, a[2] / 60, function() return true end, function() end, function() end)
		end)
	end
	return #list * GAP + 0.5
end
