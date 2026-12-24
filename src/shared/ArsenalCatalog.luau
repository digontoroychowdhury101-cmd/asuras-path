--!strict
local hasScript=pcall(function() return script.Parent end)
local Overworld: any=if hasScript then require(script.Parent.Overworld) else require("./Overworld")
-- Discovery and transmutation rewards are authored here, never supplied by clients.
export type Recipe={Boss: string,Kind: string,Reward: string,Name: string}
export type Cache={Name: string,Region: string,X: number,Y: number,Z: number,Weapon: string?,Spells: {string},Extras: {string}?,Materials: {[string]: number}?}
local Catalog={}
Catalog.Recipes={
 -- Every sovereign's remembrance offers one weapon or one sorcery (One soul, one choice). Shen's
 -- duel also yields the Demonic Chimera token for his second phase. Recipe ids are stable.
 PrayerOfTheDefiled={Boss="GrandmasterShen",Kind="Weapon",Reward="PrayerOfTheDefiled",Name="Prayer of the Defiled"},
 AbbotDirge={Boss="GrandmasterShen",Kind="Spell",Reward="AbbotDirge",Name="Abbot's Dirge"},
 CalamityBoneCleaver={Boss="DemonicChimera",Kind="Weapon",Reward="CalamityBoneCleaver",Name="Calamity Bone Cleaver"},
 FissureSlam={Boss="DemonicChimera",Kind="Spell",Reward="FissureSlam",Name="Fissure Slam"},
 BaizeTessen={Boss="VenerableBaize",Kind="Weapon",Reward="WarFan",Name="Iron Tessen of the Frosted Ridge"},
 BaizeWindSlash={Boss="VenerableBaize",Kind="Spell",Reward="WindSlash",Name="Wind-Cutting Slash"},
 TitanOdachi={Boss="SlumberingTitan",Kind="Weapon",Reward="Odachi",Name="Colossal Odachi of the Crypt"},
 TitanGraveTendrils={Boss="SlumberingTitan",Kind="Spell",Reward="GraveTendrils",Name="Grave Tendrils"},
 WuSpellStaff={Boss="SovereignWu",Kind="Weapon",Reward="Catalyst",Name="Starless Jade Spell Staff"},
 WuBlackflameSurge={Boss="SovereignWu",Kind="Spell",Reward="BlackflameSurge",Name="Blackflame Surge"},
 HeavenPiercingGuandao={Boss="TwinSentinels",Kind="Weapon",Reward="HeavenPiercingGuandao",Name="Heaven-Piercing Guandao"},
 Thunderfall={Boss="TwinSentinels",Kind="Spell",Reward="Thunderfall",Name="Thunderfall"},
 WyrmChainScythe={Boss="AzureWyrm",Kind="Weapon",Reward="ChainScythe",Name="Azure Chain Scythe"},
 WyrmDragonsMaw={Boss="AzureWyrm",Kind="Spell",Reward="DragonsMaw",Name="Dragon's Maw"},
} :: {[string]: Recipe}
-- Batch 16: the two Sanctuary caches moved onto deliberate routes (SanctuaryRoutes): the eaves deck
-- past the loggia roof line (it sat inside the roof ridge) and the cloud isle off the descent pavilion.
Catalog.Caches={
 WaterfallAlcove={Name="Waterfall Alcove",Region="DesecratedMonastery",X=-140,Y=5,Z=-840,Weapon="ChainScythe",Spells={"HeavenlyLightningSpear"}},
 PagodaRafters={Name="High Pagoda Rafters",Region="DesecratedMonastery",X=92,Y=30,Z=-1000,Weapon="TwinDaggers",Spells={"DragonsMaw"},Extras={"Dao"}},
 SealedMausoleum={Name="Sealed Mausoleum",Region="DesecratedMonastery",X=-110,Y=3,Z=-1060,Weapon="Odachi",Spells={"GraveTendrils","BlackflameSurge"},Extras={"Guandao"}},
 -- Route batch: pays in what armour costs (Iron Oath takes two shards) instead of another weapon. Materials land inside the claim's transaction.
 FoundersKiln={Name="Founders' Kiln",Region="BambooPass",X=-170,Y=13.2,Z=-1336,Spells={},Materials={StarfallShard=2,SpiritIronOre=3}},
 SanctuaryEaves={Name="Loggia Eaves",Region="Sanctuary",X=-76,Y=617,Z=923,Weapon="WarFan",Spells={"JadeAegis","CelestialSupernova"}},
 SanctuaryReliquary={Name="Cloud Reliquary",Region="Sanctuary",X=46,Y=605,Z=988,Weapon="Catalyst",Spells={"EmberCataclysm","BlazingSunAwakening"}},
} :: {[string]: Cache}
-- Overworld cutover: the old caches move onto the new ground and two new ones appear, so only a world
-- that has the cache places it. A profile holding a cache id this world lacks drops it on migrate. Spells
-- are a set, so a cache paying a spell the profile owns grants no duplicate.
if Overworld.Active then
 for id,entry in {FrostWatchpost={"Frost Watchpost","WindSlash"},SaltCaravan={"Salt Caravan","Thunderfall"}} do
  Catalog.Caches[id]={Name=entry[1],Region="",X=0,Y=0,Z=0,Spells={entry[2]}}
 end
 for id,at in Overworld.Caches do
  local c=Catalog.Caches[id]
  c.Region=at.Region;c.X,c.Y,c.Z=Overworld.chestAt(id)
 end
end
-- What the player reads on opening a chest: everything it pays, by name, and what it is for. One line a chest.
Catalog.FoundLines={
 WaterfallAlcove="Chain Scythe and the scroll Heavenly Lightning Spear. Ready them in the Arsenal.",
 PagodaRafters="Twin Shadow Sai, Dao Sabre and the scroll Dragon's Maw. Ready them in the Arsenal.",
 SealedMausoleum="Colossal Odachi, Guandao Glaive and two scrolls: Grave Tendrils, Blackflame Surge. Ready them in the Arsenal.",
 FoundersKiln="3 Spirit Iron Ore and 2 Starfall Shards. Master Smith Gao forges with them.",
 FrostWatchpost="The scroll Wind-Cutting Slash, a quick cut thrown from afar. Ready it in the Arsenal.",
 SaltCaravan="The scroll Thunderfall: lightning that carries you where it strikes. Ready it in the Arsenal.",
 SanctuaryEaves="Iron Tessen and two scrolls: Jade Aegis, Celestial Supernova. Ready them in the Arsenal.",
 SanctuaryReliquary="Jade Spell Staff and two scrolls: Ember Cataclysm, Blazing Sun Awakening. Ready them in the Arsenal.",
} :: {[string]: string}
-- Practical use, authored as words only: every number on an Arsenal card is derived from
-- SpellSchema / WeaponSchema and the scaling rules (ArsenalFacts), never written here.
Catalog.SpellUses={
 ThunderclapPalm="Close-range burst that staggers whoever is in front of you; punishes a foe mid-swing.",
 HeavenlyLightningSpear="Long piercing bolt for picking off foes at range or lining up several at once.",
 DragonsMaw="Short flame cone that keeps burning; best against foes who stay in front of you.",
 EmberCataclysm="Calls fire pillars onto nearby foes in turn; strong against groups, slow to come out.",
 BlackflameSurge="Wide void sweep that hits through a raised guard.",
 GraveTendrils="Roots foes where they stand, opening them to follow-up strikes or escape.",
 JadeAegis="Defensive seal on yourself that saves you from one posture break.",
 GaleStep="Instant dash that leaves a phantom behind; repositions or escapes a combo.",
 AbbotDirge="Lingering dirge around you that interrupts and saps stamina from anyone close.",
 FissureSlam="Ground-splitting line that breaks posture hard and leaves burning ground.",
 Thunderfall="Hurls lightning at a distant point and carries you to it.",
 WindSlash="Cheap ranged cut for chip damage between melee exchanges.",
 SutraOfMending="The Fallen Abbot's beads: chant to mend yourself and allies close by. You walk slowly while chanting, and a stagger cuts it short.",
 CelestialSupernova="Rise into the void and call a column of starlight down on everything around you; a long, punishable channel.",
 BlazingSunAwakening="Clench, ignite and blast a fire shockwave, then keep burning heat rings pulsing where you stood.",
} :: {[string]: string}
Catalog.WeaponUses={
 Unarmed="Fast, close palm strikes; scales with Strength.",
 Jian="Balanced one-handed sword with quick strings; a reliable all-rounder.",
 Dao="Heavier one-handed sabre: slightly slower, harder-hitting cuts.",
 Guandao="Two-handed glaive that controls space with long sweeps; scales with Strength.",
 Odachi="Colossal blade: slow, very long reach and crushing hits; scales with Strength.",
 TwinDaggers="Light, fast sai built for aggression and devastating rear strikes.",
 ChainScythe="Longest reach in the arsenal; whips foes from a safe distance.",
 WarFan="Light defensive fan whose guard can turn projectiles aside.",
 Catalyst="Spell staff: strengthens and quickens sorcery, light in melee.",
 PrayerOfTheDefiled="Anselm's two-handed relic; reflects posture damage back at attackers.",
 CalamityBoneCleaver="The Sundered Host's colossal cleaver: slow, enormous hits; scales with Strength.",
 HeavenPiercingGuandao="Marshal Voss's lightning glaive; long reach, scales with Strength.",
} :: {[string]: string}
Catalog.BossTokens={GrandmasterShen={"GrandmasterShen","DemonicChimera"}} :: {[string]: {string}}
-- Retired encounter ids still found in old profiles map to the sovereign that now carries their
-- rewards: the Ash Pagoda General's lightning glaive and Thunderfall belong to General Zhao.
Catalog.LegacyBosses={AshPagodaGeneral="TwinSentinels"} :: {[string]: string}
-- Forge card state lines (words only; %s is the sovereign's name).
Catalog.ForgeStates={Ready="Remembrance held: forging is permanent and spends it",Spent="Already forged from this remembrance",
 Owned="Already yours: choose this soul's other gift",Locked="Defeat %s to earn its remembrance"} :: {[string]: string}
-- Display order in Gao's forge: the six sovereigns, Shen's Chimera token after Shen.
Catalog.TokenOrder={"GrandmasterShen","DemonicChimera","VenerableBaize","SlumberingTitan","SovereignWu","TwinSentinels","AzureWyrm"} :: {string}
-- What each soul paid for its power. Shown on its forge cards once its remembrance is held; the soul comes first,
-- so the line never reads as the player's cost (story-decisions.md section 3; text only).
Catalog.Prices={GrandmasterShen="Anselm paid with six vows that were not his",DemonicChimera="The Sundered Host paid with the last of Anselm",
 VenerableBaize="Drust paid with his voice",SlumberingTitan="Cairn paid with his waking",SovereignWu="Hester paid with her sight of the stars",
 TwinSentinels="Voss and the Bulwark paid with being two",AzureWyrm="Skarn paid with his human shape"} :: {[string]: string}
-- The soul's name on its forge cards (ids stay; the cards used to spell out the id).
Catalog.SoulNames={GrandmasterShen="Anselm",DemonicChimera="the Sundered Host",VenerableBaize="Drust",SlumberingTitan="Cairn",
 SovereignWu="Hester",TwinSentinels="the Twin Sentinels",AzureWyrm="Skarn"} :: {[string]: string}
local function freeze(t: any)
 for _,v in t do if type(v)=="table" then freeze(v) end end
 table.freeze(t)
end
freeze(Catalog)
return Catalog
