-- Preview job: a boss who will not flinch (FirmLook) while a spell is warned, with two blows landing on her. --set PLAIN=true leaves the
-- attribute out, so the same blows can be seen without it; --set PALM=true ends it with Thunderclap Palm at 2.6 s.
return function(w)
	local V3 = w.V3
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Boss", V3.new(1.4, 4.1, -8), V3.new(0, 0, 1), w.C3.fromRGB(64, 52, 66), 1.35)
	local land
	w.State.OnEvent = function(_, fn) land = fn; return function() land = nil end end
	local cast
	w.State.OnCue = function(_, fn) cast = fn; return function() end end
	w.Controllers.FirmLook.start(w.State)
	local model = w.Entities[2].Model
	w.at(0.3, function() if not PLAIN then model:SetAttribute("AsuraFirm", true) end end)
	for n, t in { 1.2, 1.75 } do
		w.at(t, function() land({ Kind = "Hit", Source = 1, Target = 2, Point = V3.new(1.1 + n * 0.4, 4 + n * 0.5, -7.1) }) end)
	end
	w.at(2.6, function()
		if PALM then cast({ Kind = "SpellHit", Source = 1, Time = w.Now(), Data = { spell = "ThunderclapPalm", position = V3.new(1.4, 4, -7.4) } }) end
		model:SetAttribute("AsuraFirm", nil)
	end)
	return 4.2
end
