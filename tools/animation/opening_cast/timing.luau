-- Prints the authoritative timing (built WeaponSchema: 1.4x tempo, 60 Hz ticks) of the opening cast's weapons as JSON,
-- keyed by move id, for the clip baker.
local W = require("../../../src/simulation/WeaponSchema")
local out = {}
local seen = {}
local function add(m)
	if seen[m.Id] then
		return
	end
	seen[m.Id] = true
	local t = m.Timing
	table.insert(out, string.format('"%s":{"kind":"%s","startup":%.6f,"active":%.6f,"recovery":%.6f,"combo":%.6f,"cancel":%d,"total":%.6f,"arc":%d,"reach":%.2f,"lunge":%.2f}',
		m.Id, m.Kind, t.StartupSeconds, t.ActiveSeconds, t.RecoverySeconds, t.ComboWindowSeconds, t.CancelFrame, t.TotalSeconds, m.Arc, m.Reach, m.Lunge))
end
for _, name in { "Unarmed", "Dao", "Guandao" } do
	local w = W.Weapons[name]
	for _, m in w.Light do add(m) end
	add(w.Heavy); add(w.RunningAttack); add(w.WeaponArt)
	-- Alternate heavies (CombatRules Stats.HeavyMove), such as the Oath-Bound Monk's Unarmed_HangingPalm, are only in Moves.
	local ids = {}
	for id in w.Moves do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		add(w.Moves[id])
	end
end
print("{" .. table.concat(out, ",") .. "}")
