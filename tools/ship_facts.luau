-- The game's own tables as plain lines for tools/ship_check.py: bosses and their gates, weapons and where each is won.
local World = require("../src/shared/WorldDefinitions")
local Weapons = require("../src/simulation/WeaponSchema")
local Arsenal = require("../src/shared/ArsenalCatalog")
local Cues = require("../src/shared/CombatCueNames")
local Assets = require("../src/shared/PresentationAssets")
for id, boss in World.Bosses do
	local gate = World.FogGates[boss.FogGate]
	print("boss", id, if not boss.Inactive and gate and gate.Boss == id then "open" else "shut")
end
local won = { Unarmed = "start", Jian = "start" }
for _, r in Arsenal.Recipes do
	local boss = World.Bosses[r.Boss]
	-- the Chimera token comes with Shen's second phase (ArsenalCatalog.BossTokens)
	if r.Kind == "Weapon" and (r.Boss == "DemonicChimera" or boss and not boss.Inactive) then won[r.Reward] = "remembrance" end
end
for _, c in Arsenal.Caches do
	if c.Weapon then won[c.Weapon] = "cache" end
	for _, w in c.Extras or {} do won[w] = "cache" end
end
for _, key in Weapons.WeaponKeys do print("weapon", key, won[key] or "nowhere") end
for key in Weapons.Unreleased do print("weapon", key, "unreleased") end
-- who a combat sound can be named for (CombatCueNames: <Action>_<Actor>[_<Move>])
for action in Cues.Actions do print("action", action, "") end
for _, list in { Weapons.WireKeys, { "Player" } } do for _, key in list do print("actor", key, "") end end
for id in World.Bosses do print("actor", id, "") end
for _, s in World.Spawns do print("actor", s.Mob, "") end
for key, id in Assets.Audio do print("audio", key, if id == "" then "blank" else id) end
