--!strict
local hasScript=pcall(function() return script.Parent end)
local Overworld: any=if hasScript then require(script.Parent.Overworld) else require("./Overworld")
local Camp=if hasScript then require(script.Parent.GraveRobberCamp) else require("./GraveRobberCamp")
local Crews=if hasScript then require(script.Parent.RobberCrews) else require("./RobberCrews")
export type Requires={Kind: string,Name: string?,Min: number?,Set: string?}
export type Choice={Label: string,Next: string?,Action: string?,Close: boolean?,Requires: Requires?}
export type Node={Text: string,Choices: {Choice}}
export type NPC={Name: string,X: number,Y: number,Z: number,Color: {number},Start: string,Unplaced: boolean?,Nodes: {[string]: Node}}
export type Lore={Title: string,Region: string,X: number,Y: number,Z: number,Qi: number,Text: string}
export type Carving={Court: string,Text: string,Oath: string?,After: string?} -- a line cut into a court's stone: read in place, never collected, pays nothing. Oath: the carving's own clause, shown under the survivor's enrage banner. After: its second reading once the court's sovereign is felled (CourtAftermath)
export type Find={Region: string,Object: string,Title: string,Line: string} -- a thing left in the world: read in place once (WorldService.ReadFind under the same id, saved set-only, never a POI id), pays nothing. The service that places it shows Title and Line
export type Trade={Name: string,Price: number,Sell: number} -- Sell (what the Hermit pays back) stays below Price, so buying to sell back always loses Essence
local Catalog: {Premise: string,NPCs: {[string]: NPC},Lore: {[string]: Lore},Trades: {[string]: Trade},Sovereigns: {string},LoreOrder: {string},Carvings: {[string]: Carving},Finds: {[string]: Find}}={Premise="",NPCs={},Lore={},Trades={},Sovereigns={},LoreOrder={},Carvings={},Finds={}}
Catalog.Premise="Anselm, the Fallen Abbot, devoured his disciples and shattered the celestial pillars. You are the Emissary: a wandering phantom barred from the afterlife until the six Fallen Sovereigns are laid to rest."
Catalog.NPCs={
 Gao={Name="Master Smith Gao",X=-86,Y=603,Z=899,Color={74,57,49},Start="Greeting",Nodes={
  Greeting={Text="I lost my eyes to the <i>Splintering</i>. Still, I can hear the blood upon your blade. What burden have you brought?",Choices={
   {Label="Reinforce or infuse my weapon",Next="Forge",Action="Forge"},{Label="See to my armour",Next="Armor",Action="Armor"},{Label="What can a sovereign's soul become?",Next="Remembrance"},{Label="Farewell",Close=true}}},
  Armor={Text="A suit does not spare you the blow you could have stepped from. It spares you the one you could not. Weigh it.",Choices={{Label="Return",Next="Greeting"},{Label="Farewell",Close=true}}},
  Forge={Text="Iron remembers every wound. Bring ore, starfall, and dragonite; I will teach your steel to remember you.",Choices={{Label="Return",Next="Greeting"},{Label="Farewell",Close=true}}},
  Remembrance={Text="A fallen sovereign leaves a remembrance. Discover one and its weapon or sorcery becomes yours to forge. One soul, one choice.",Choices={{Label="Show discovered remembrances",Next="Greeting",Action="Arsenal"},{Label="Return",Next="Greeting"}}},
 }},
 Lin={Name="Lady Lin · Keeper of the Censers",X=8,Y=603,Z=918,Color={145,121,117},Start="Greeting",Nodes={
  Greeting={Text="Your soul cannot cross while six chains hold it.",Choices={
   {Label="Guide my Ascension",Next="Ascend",Action="Level"},{Label="Tell me of Anselm",Next="Shen"},{Label="Farewell",Close=true}}},
  Ascend={Text="Vigor shelters the soul. Endurance steadies the stance. Strength and Dexterity guide steel; Arcane Qi gives sorrow a voice.",Choices={{Label="Return",Next="Greeting"},{Label="Farewell",Close=true}}},
  Shen={Text="He called it salvation. Six disciples became sovereigns, their souls chained to the broken pillars. Lay all six to rest, and the road beyond death may open.",Choices={{Label="Return",Next="Greeting"}}},
 }},
 Hermit={Name="Wandering Hermit",X=-14,Y=3,Z=-738,Color={77,86,70},Start="Greeting",Nodes={
  Greeting={Text="The gate remembers footsteps that have yet to fall. A talisman, phantom? Or the price of knowing?",Choices={
   {Label="Trade for talismans and gems",Next="Trade",Action="Trade"},{Label="Whisper a sovereign's weakness",Next="Weakness"},{Label="Farewell",Close=true}}},
  Trade={Text="A ward may turn a fatal blow. Ore will never rust in a phantom's hand. My prices are fixed; the Abyss has had enough chance.",Choices={{Label="Return",Next="Greeting"},{Label="Farewell",Close=true}}},
  Weakness={Text="Deflect the Abbot's discipline, evade his hunger. Leap the frost beast's sweep. Strike the colossus at the ankles; separate the twin sentinels before their grief becomes one.",Choices={{Label="Return",Next="Greeting"}}},
 }},
}
-- Batches 17/20: the Bamboo and Pagoda tablets stand on their regions' authored routes (layout marks;
-- Wraith had stood inside Baize's arena and Dawn on Wu's arena wall). Y is the floor + 3.
Catalog.Lore={
 Pillars={Title="I · The Six Pillars",Region="DesecratedMonastery",X=13,Y=3,Z=-740,Qi=100,Text="Six celestial pillars held the Abyss beneath the jade mountain. Each bore a disciple's vow. Anselm alone was trusted with their names."},
 Feast={Title="II · The Last Supper",Region="DesecratedMonastery",X=48,Y=3,Z=-830,Qi=125,Text="The bowls were set for seven. At dawn, only the master's shadow remained. It cast six faces upon the wall."},
 Bell={Title="III · A Bell Without Echo",Region="DesecratedMonastery",X=-55,Y=3,Z=-918,Qi=125,Text="The monastery bell rang once when the first pillar fell. The second swallowed its echo. The sixth silenced the dead."},
 Emissary={Title="IV · The Uncrossed River",Region="DesecratedMonastery",X=72,Y=3,Z=-1070,Qi=150,Text="A phantom stood at the river of souls. The ferryman counted six chains around its heart. 'Return them to rest,' he said, 'and I shall return for you.'"},
 Bamboo={Title="V · Jade in the Roots",Region="BambooPass",X=-18,Y=3,Z=-1140,Qi=150,Text="Jade splinters fell like rain. Bamboo drank the scattered Qi, and its leaves began to whisper the disciples' forgotten prayers."},
 Founder={Title="The Founders' Ledger",Region="BambooPass",X=-76,Y=9,Z=-1244,Qi=125,Text="Seven bells were poured in this yard. Six went up to the temples. The seventh rang flat, so we hung it on the terrace, where no pilgrim would ask why it stayed silent."},
 Wraith={Title="VI · What Death Cannot Keep",Region="BambooPass",X=128,Y=21.2,Z=-1428,Qi=175,Text="The Emissary left a crimson wraith where its borrowed body fell. One memory could be reclaimed. A second death erased the first."},
 Pagoda={Title="VII · The Empty Throne",Region="CelestialPagoda",X=-132,Y=17,Z=-2262,Qi=200,Text="Above the clouded stair, the throne stood empty. Sovereignty was never a crown. It was the wound left where a soul had been."},
 Dawn={Title="VIII · The Unwritten Dawn",Region="CelestialPagoda",X=-20,Y=3,Z=-2500,Qi=250,Text="Gao forged no chain for the seventh soul. Lin kept no incense for its passing. The hermit alone smiled: 'Some endings must be chosen by the dead.'"},
}
Catalog.Trades={SpiritIronOre={Name="Spirit Iron Ore",Price=80,Sell=10},StarfallShard={Name="Starfall Shard",Price=240,Sell=60},DragoniteCore={Name="Dragonite Core",Price=700,Sell=175},
 CrimsonFireGem={Name="Crimson Fire Gem",Price=600,Sell=150},CelestialLightningGem={Name="Celestial Lightning Gem",Price=600,Sell=150},AbyssalVoidGem={Name="Abyssal Void Gem",Price=600,Sell=150},
 LastBreathTalisman={Name="Last Breath Talisman · prevents one fatal blow for 30s",Price=400,Sell=100}}
Catalog.Sovereigns={"GrandmasterShen","VenerableBaize","SlumberingTitan","SovereignWu","TwinSentinels","AzureWyrm"}
Catalog.LoreOrder={"Pillars","Feast","Bell","Emissary","Bamboo","Founder","Wraith","Pagoda","Dawn"}
-- Expansion M4-05: the pair's clue, carved into the Twin Sentinels' empty west guard plinth (Overworld.courtDressing, BossArenas).
Catalog.Carvings={TwinOath={Court="TwinSentinels",Text="Two names were cut into this stone, and one oath beneath them: what the first lays down, the second takes up.",Oath="What the first lays down, the second takes up.",After="Both have laid it down."}}
-- ROUTE_STUDY 7.1 (ruled 8 Dec 09:40): the find on the Gate Terrace's south-shoulder lookout, over Drust's ossuary court.
-- The id is its ReadFind discovery id and never an Overworld POI id: a POI records and pays on arrival, so the first
-- read would answer Known. The landmark loop raises the slate under the ledge lantern (its place is in FindSites). The Chapter buries and does not ring (CANON_MAP 1.4), and the
-- frost beast paid his voice (1.3): "silent" holds both without naming him or promising a fight (C11).
Catalog.Finds={OssuaryLookout={Region="Snowfields",Object="slate",Title="Chapter watcher's slate",Line="Frozen to the rock under the lantern. One scratch for each night someone watched the court, and beside every scratch the same word: silent."},WardenRopeWard={Region="Forest",Object="rope ward",Title="Warden's rope ward",Line="Ring at dusk, ring at dawn. Chained, they cannot wake."},ScrapedStarChart={Region="GoldenRavine",Object="star chart",Title="Star chart, all wrong",Line="Charted by a blind hand. Every star sits in the wrong place."},CompactBuyersTag={Region="AridBasin",Object="buyer's tag",Title="Compact buyer's tag",Line="Keep the chains shut, the ore keeps seeping. Buy every remembrance."},RingedScale={Region="MountainAscent",Object="scale",Title="Ringed scale",Line="A shed scale, grown around a man's iron ring."}}
-- Batch 22: the six-sovereign ending (EndingRules picks the node). Release is spoken in person beside her
-- bonfire; Cross and Remain are server-recorded choices (story flags) that grant nothing and can be repeated.
Catalog.NPCs.Lin.Nodes.Release={Text="Six chains have fallen silent. The ferryman waits beyond the jade dawn. You may cross, Emissary, or remain a little longer, and carry their names where the living have forgotten.",Choices={{Label="Cross the river of souls",Next="Release",Action="Cross"},{Label="Remain a little longer",Next="Release",Action="Remain"},{Label="Guide my Ascension",Next="Ascend",Action="Level"},{Label="Farewell",Close=true}}}
Catalog.NPCs.Lin.Nodes.Summons={Text="Six chains have fallen silent. The crossing cannot be made through incense smoke, Emissary. Come home to the Primal Bonfire; I will be waiting beside it.",Choices={{Label="Guide my Ascension",Next="Ascend",Action="Level"},{Label="Farewell",Close=true}}}
Catalog.NPCs.Lin.Nodes.Postgame={Text="You crossed, and the river carried you back to the incense. Your path is your own now, Emissary. Walk it as long as you wish.",Choices={{Label="Walk the crossing again",Next="Postgame",Action="Cross"},{Label="Guide my Ascension",Next="Ascend",Action="Level"},{Label="Farewell",Close=true}}}
-- R&D slice (Dec 2026): the opening errand, "The Bell With No Tongue" (QuestRules picks Lin's and Gao's opening node;
-- QuestAccept, QuestShow and QuestClose are server-recorded story flags). Lines are the grimdark v2 set
-- (outputs/research/asuras-path-development/story-grimdark.md section 1, Q1-Q4, Q8-Q14), voiced as Voice_<Npc>_<Node>.
-- ShenLate (Q14) replaces Shen once the Feast and Founder tablets are read (QuestRules.shenNode, DialogueService).
do
 local lin,gao,hermit=Catalog.NPCs.Lin.Nodes,Catalog.NPCs.Gao.Nodes,Catalog.NPCs.Hermit.Nodes
 lin.BellOffer={Text="Gao's forge is out of ore. A monk on the Bell Terrace road guards a bell with its tongue cut out.",Choices={
  {Label="I will bring the ore",Next="BellAccepted",Action="QuestAccept"},{Label="Who hung the bell?",Next="BellWho"},{Label="Something else",Next="Greeting"},{Label="Farewell",Close=true}}}
 lin.BellWho={Text="I do not know. I count six and stop there.",Choices={{Label="I will bring the ore",Next="BellAccepted",Action="QuestAccept"},{Label="Return",Next="BellOffer"}}}
 lin.BellAccepted={Text="Take what is under the bell. Bring it to Gao.",Choices={{Label="Something else",Next="Greeting"},{Label="Farewell",Close=true}}}
 lin.BellReminder={Text="The monk is past the glade, where the road bends. Gao has nothing to hammer until you return.",Choices={{Label="Something else",Next="Greeting"},{Label="Farewell",Close=true}}}
 lin.BellDone={Text="Gao says the iron rang. Spend what it earned and ask no questions.",Choices={{Label="I will spend it",Next="Greeting",Action="QuestClose"}}}
 lin.ShenLate={Text="I told you six disciples. The table says otherwise.",Choices={{Label="Return",Next="Greeting"}}}
 gao.BellOre={Text="Put it in my hand. I know that weight.",Choices={{Label="Give him the iron",Next="BellRing",Action="QuestShow"},{Label="Something else",Next="Greeting"},{Label="Farewell",Close=true}}}
 gao.BellRing={Text="It rings. This was a bell, and a man gave himself to it.",Choices={{Label="Go on",Next="BellForge"}}}
 gao.BellForge={Text="Bring me more. I will make your blade worth what it cost.",Choices={{Label="Reinforce my blade",Next="Forge",Action="Forge"},{Label="Farewell",Close=true}}}
 -- GreetingBells is his greeting, spoken the same, with one more choice once the iron is lifted (QuestRules.hermitNode).
 -- Each choice is copied: freeze below would otherwise meet a shared choice twice and refuse to freeze it again.
 local bells={};for _,c in hermit.Greeting.Choices do table.insert(bells,table.clone(c)) end
 table.insert(bells,#bells,{Label="Ask about the bells",Next="SevenPoured"})
 -- M2-06: the crew rumour is sold from the Weakness reply, so both greetings keep their choices and order.
 table.insert(hermit.Weakness.Choices,1,{Label="Ask where robbers are digging ("..Crews.Price.." Essence)",Next="CrewAsked",Action="CrewRumour"})
 hermit.CrewAsked={Text="There are three diggers. Bring a friend.",Choices={{Label="Return",Next="Greeting"},{Label="Farewell",Close=true}}}
 hermit.GreetingBells={Text=hermit.Greeting.Text,Choices=bells}
 hermit.SevenPoured={Text="Seven were poured. Six still hang.",Choices={{Label="And the seventh?",Next="SeventhBell"},{Label="Return",Next="Greeting"}}}
 hermit.SeventhBell={Text="The seventh is on the Terrace. Nobody wants to explain it.",Choices={{Label="Return",Next="Greeting"}}}
end
-- Expansion M1-06: "The Chapter's ledger" (Frostmere ossuary road story with three doors and stand-in).
-- The figures stand beside the approach lane. NarrativeWorld places their feet 1.8 studs below the portrait point.
local function diggerY(x: number,z: number): number return Overworld.heightAt(x,z)+2+1.8 end
local primaryX,standinX,forecourtZ=-2200,-2232,-4696
local function ledgerChoices(offer: boolean): {any}
 local choices: {any}={
  {Label="I took this ledger from the captain",Next="LedgerThanks",Action="LedgerBreak",Requires={Kind="Flag",Set="GraveRobberCaptain"}},
  {Label="The digger gave me this ledger",Next="LedgerThanks",Action="LedgerRelease",Requires={Kind="Flag",Set="LedgerFromDigger"}},
  {Label="Lay the robbed bowl before him",Next="LedgerThanks",Action="LedgerSettle",Requires={Kind="Flag",Set="CarryingRobbedBowl"}},
  {Label="Farewell",Close=true},
 }
 if offer then table.insert(choices,1,{Label="I will bring you the ledger",Next="LedgerAccepted",Action="LedgerAccept"}) end
 return choices
end
Catalog.NPCs.Gravedigger={Name="Chapter Gravedigger",X=primaryX,Y=diggerY(primaryX,forecourtZ),Z=forecourtZ,Color={92,86,78},Start="LedgerAsk",Unplaced=not Overworld.Active,Nodes={
 LedgerAsk={
  Text="Salt Compact men opened the graves by Canyon Tomb. They wrote down what they took. Bring me their ledger so I can mark the graves again.",
  Choices=ledgerChoices(true),
 },
 LedgerAccepted={
  Text="Their camp is outside Canyon Tomb. Bring the captain's ledger, ask the digger for it, or bring back the bowl from the open grave.",
  Choices=ledgerChoices(false),
 },
 LedgerThanks={
  Text="The stones will keep their names again. The Chapter buries, and our watch over these graves is done.",
  Choices={{Label="Farewell",Close=true}},
 },
}}
Catalog.NPCs.ChapterDigger={Name="Chapter Digger",X=standinX,Y=diggerY(standinX,forecourtZ),Z=forecourtZ,Color={84,79,72},Start="LedgerAsk",Unplaced=not Overworld.Active,Nodes={
 LedgerAsk={
  Text="The elder left me the ossuary roll. The Compact took goods from the graves at Canyon Tomb. Bring me their ledger so I can fill in the missing names.",
  Choices=ledgerChoices(true),
 },
 LedgerAccepted={
  Text="Look outside Canyon Tomb. The captain keeps a ledger. One of the diggers knows it, too. If you find a bronze bowl in the open grave, bring it here.",
  Choices=ledgerChoices(false),
 },
 LedgerThanks={
  Text="I have the names in the roll now. The Mourning Bell will not ring for them, only earth and stone as the Chapter promised.",
  Choices={{Label="Farewell",Close=true}},
 },
}}
local campDiggerX,campDiggerZ=Camp.toWorld(46,-34)
Catalog.NPCs.FrightenedDigger={Name="Frightened Digger",X=campDiggerX,Y=diggerY(campDiggerX,campDiggerZ),Z=campDiggerZ,Color={112,86,58},Start="LedgerCamp",Unplaced=not Overworld.Active,Nodes={
 LedgerCamp={Text="I only kept count. There is a name under that bowl. Can you read it?",Choices={
  {Label="ArcaneQi 12: name the bowl",Next="LedgerHandover",Action="LedgerPersuade",Requires={Kind="Attribute",Name="ArcaneQi",Min=12}},
  {Label="Farewell",Close=true},
 }},
 LedgerHandover={Text="Here. Take the ledger to the Chapter. The grave numbers are in it.",Choices={{Label="Farewell",Close=true}}},
}}
-- Overworld cutover: the nine inscriptions keep their ids and rewards (so found entries stay found) and
-- the Hermit moves to his hut; Overworld.Lore / POIs hold the placements.
if Overworld.Active then
 for id,at in Overworld.Lore do
  local l=Catalog.Lore[id]
  l.Region,l.X,l.Y,l.Z=at.Region,at.Position.X,at.Position.Y,at.Position.Z
 end
 for _,poi in Overworld.POIs do
  -- Y from the ground, not the POI's round 160: NarrativeWorld stands the figure's feet 1.8 below Y, and the
  -- written surface is 2 over heightAt, so the feet land on it (at Y 160 the torso sat inside the hill and
  -- the Speak prompt never drew; Studio item 27, 9 Dec).
  if poi.Id=="HermitHut" then local h=Catalog.NPCs.Hermit;h.X,h.Z=poi.Position.X,poi.Position.Z;h.Y=Overworld.heightAt(h.X,h.Z)+2+1.8 end
 end
end
local function freeze(t: any) for _,v in t do if type(v)=="table" then freeze(v) end end;table.freeze(t) end
freeze(Catalog)
return Catalog
