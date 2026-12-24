-- Preview job: what a hit throws today, exactly as the game stacks it (the Sanguine spark, ContactFx, the stain on the floor): a cut, a stab, a
-- blunt blow and the finishing blow, one every 1.2 s. --set ASH=true is the same without blood (Workspace.AsuraNoBlood).
-- --set SWORD=true is what the sword, the sabre and the glaive throw today: the stock drops, without ContactFx's mist.
local GAP = 1.2
return function(w)
	local V3, C = w.V3, w.Controllers
	w.Workspace:SetAttribute("AsuraNoBlood", ASH == true)
	w.Entities[1] = w.Figure("Player", V3.new(0, 3, 0), V3.new(0, 0, -1), w.C3.fromRGB(74, 70, 78))
	w.Entities[2] = w.Figure("Foe", V3.new(1.5, 3, -7), V3.new(0, 0, 1), w.C3.fromRGB(96, 84, 74), 1)
	local ctx, vfx = C.SanguineRuntime.new(w.Workspace), C.CombatVfx.new(w.Workspace)
	w.Run.Heartbeat:Connect(function(dt) ctx:Update(dt) end)
	local on, toward, bodies = V3.new(0.9, 3.8, -5.4), V3.new(0, 0, -1), { w.Entities[1].Model, w.Entities[2].Model }
	for i, kind in { "Slash", "Pierce", "Blunt", "Deathblow" } do
		w.at((i - 1) * GAP + 0.2, function()
			if kind == "Deathblow" then
				C.SanguineCombat.deathblow(ctx, on, toward)
				vfx:blood(on, toward, bodies)
			else
				C.SanguineCombat.hit(ctx, on, false, false, toward, { DamageType = kind, Kind = "Light" })
				if SWORD then vfx:blood(on, toward, bodies) else C.ContactFx.wound(vfx, on, toward, kind, bodies) end
			end
		end)
	end
	return 4 * GAP + 0.8
end
