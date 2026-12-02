# Asura's Path: what exists today (context for the expansion research, 2 Dec 2026)

Read this before you research. Every proposal you make must attach to something below, or say plainly that it is new.

## The game
- A Roblox action RPG written in Luau. Third-person melee, played on PC, mobile and console.
- The creator vibe-codes and does not read code. Write for them in plain English.
- Quality bar: "stunning". The creator wants the world very lively: a lot to do, endless lore, small easter eggs, mini quests, and play with friends.
- The feel to aim for: Phantom Blade Zero (stylish wuxia action), with Sekiro's deflect-and-posture duels, Elden Ring's open-world discovery, and Baldur's Gate 3's reactive quests.

## Combat and progression (built)
- Stamina, posture (`PostureCapacity`, `PoiseArmor`), guard and deflect, perilous attacks, light and heavy attacks, stance break.
- Signature spells (the Nova and Blazing Sun sets) and weapons: Jian, Guandao, maul, catalyst.
- Essence is the one currency. It is earned from kills and from reading lore tablets, once per tablet.
  - Carried Essence drops where you die. You get one run to recover it.
  - You rest at incense altars.
- Levels cost `150 * n^1.4` Essence. Five attributes: Vigor, Endurance, Strength, Dexterity, ArcaneQi (save schema version 4).
- Forge tiers +1 to +10 are bought at Gao's forge.
- Ascension happens at Lin.
- Remembrances: each boss soul becomes one weapon or one sorcery ("One soul, one choice").
- Measured pacing (`level-hours.md`): past level 10, a level takes 2 to 5 hours of mob farming. Fifty hours of farming reaches about level 21 to 26.
  - The game is short on things to do other than farming.

## World (one open world, `Map_Overworld`)
| Region | Character |
|---|---|
| The Bellwood | Forest, the order's colossal temple, bells, the Bell Terrace pavilion, gatehouses |
| Amberfall Ravine | Cliff monastery, rope bridges, a village and market street, aqueducts, a waterfall |
| The Saltreach | Desert; Qasr Melh bazaar town, the cistern court, the Colossal Sword, the Canyon Tomb, the Buried Salt Palace |
| Frostmere Heads | Snow, chapels, fishing huts, an ossuary |
| The Ashen Stair | An alpine climb, chained rocks, a guard post, a pilgrim shelter, the summit temple |
| Vesperhold | A Gothic citadel, precincts, a charnel house, graves built over older graves |
| Ash Colosseum | Shen's sealed sanctum at the summit |

## Bosses
- Live: Grandmaster Shen, in two phases (Disciplined Master, then Demonic Chimera).
- Reserved and not yet built: Baize the Frostbound (beast), the Slumbering Titan (colossus), Wu the Starless Oracle (sorcerer), General Zhao and the Iron Ox (a duo), and the Azure Wyrm (dragon).
- The creator: "Other bosses like Baize to be integrated later". The creator also wants "small mini mini bosses like grave robbers, bandits, etc."

## Foes today (the whole roster)
- Oath-Bound Monk.
- Unrelieved Guard.
- Hollow-Bell Warden: one named elite at the Bell Graves.
- Sparring Phantom: training only.

The world is thin on foes, encounters, mini-bosses and side content.

## NPCs, quests and lore
- **Lin**, Keeper of the Censers: Ascension.
- **Gao**: a blind master smith who judges iron by sound; the forge.
- **The Wandering Hermit**: sells information at fixed prices.
- **Townsfolk** walk Qasr Melh.
- **One voiced quest**, the Bell quest: a monk on the Bell Terrace road guards a bell, and its ore goes to Gao.
- **Systems behind them:**
  - dialogue with choices;
  - set-only story flags;
  - an objective card with one next step and a waypoint;
  - nine lore tablets.
- **The lore is already researched and decided. Use it; do not research it again.** Earlier subagents wrote it, and the creator approved it.
  - **Canon premise:** `../story-decisions.md` section 1.3, "The Seventh Seat".
    - Shen, the Fallen Abbot, set bowls for seven disciples who had poured seven bells and sworn vows to keep the pillars that held the Abyss shut. Before dawn he ate the six who held vows. The seventh vow never held, and that disciple was gone by morning.
    - Swallowing the vows broke the pillars. Jade splintered and fell like rain in **the Splintering**; it took Gao's eyes, and the Abyss woke.
    - The six eaten souls are chained to the broken pillars as the six sovereigns: Shen, Baize, the Titan, Wu, the Twin Sentinels (Zhao and the Ox share one chain) and the Azure Wyrm.
    - The seventh died later, unmourned. The ferryman counted six chains around its heart and sent it back in a borrowed body: the Emissary, who is the player.
    - Endings: Cross leaves the seventh seat empty; Remain takes it.
    - Never state why the seventh vow failed, or whether resting the six opens the Abyss.
  - **Names:** `../story-decisions.md` section 2.3. Display names only; ids never change.
  - **Factions:** `../story.md` section 2.
    - The Hearth (Lin, Gao) wants the six laid to rest.
    - The Bell Wardens want the bells kept ringing.
    - The Salt Compact wants the sovereigns chained so ore keeps seeping; it sells ore and buys remembrances.
    - The Ossuary Chapter wants the dead buried, not rung.
    - The Hermit is neutral and sells everything at fixed prices.
    - The incentive map (`../story.md` section 2.6) has the Chapter calling the Compact **"grave robbers"**. The creator's grave-robber mini-bosses already have a place in the lore.
  - **History layers** (`../story.md` section 1), dug up in order, Malazan-style:
    1. the nameless first keepers;
    2. Shen's order, with its seven bells and seven bowls;
    3. the Feast and the Splintering;
    4. the Emissary's borrowed body and the bloodstain wraith;
    5. the present road.
  - **Staged reveals and props:** `../story.md` sections 3 and 5, and `../story-grimdark.md` section 5. Eight stages; the tablets can be read in any order.
- **Earlier game research, to build on and not repeat:**
  - `../genre-research.md` and `../genre-videos-agy.md`: combat feel, onboarding, HUD and Roblox retention talks.
  - `../../../research-2026-11-25/genre-top-games.md`: a live snapshot of Roblox action RPGs (Blox Fruits, Deepwoken, Grand Piece Online, Type Soul, Peroxide, Rogue Lineage, Arcane Odyssey) and top action RPGs.
  - `../../../research-2026-11-25/aesthetics-grand-soul.md`: the look of Elden Ring, Black Myth: Wukong, Where Winds Meet and Sekiro.
  - `../shen-vfx-style.md` and `../vfx-animation.md`: VFX and animation.
  - `../economy.md`, `../monetization-integration.md` and `../level-hours.md`: economy, money and pacing.
- **Malazan integration** (`../story-grimdark.md` section 3) works at the level of patterns only:
  - stacked histories, the cost of ascension, powers using mortals as pieces;
  - vows that outlive their cause, a soldier's-eye record, unreliable historians;
  - convergence, witness as the moral centre, consequence outliving its cause.
  - **Hard rule:** borrow no names, races, gods, places, factions, plot events or named systems from the series.

## Multiplayer today
- **Shared servers**, so players see each other in the overworld.
- **Ash Colosseum PvP:** ranked 1v1 duels (ELO) and casual spars.
- **Wagers on duels.**
- **An ally-heal Sutra.**
- **Not designed yet:** co-op (parties, summoning a friend, shared bosses, shared quest progress).
- **Not tested yet:** the two-player Play check.

## Money
- Free to play.
- A cosmetic-only VIP pass is under consideration.
- Paid progression offers were retired: no pay-to-win.

## Limits every proposal must respect
- **Roblox audience:**
  - many players are young;
  - follow Roblox policy on paid random items;
  - no dark patterns (no fake scarcity, no streak punishment, no pressure to buy).
- **Health and performance:**
  - nothing may flash or strobe;
  - mobile performance matters.
- **Assets:** only CC0, CC-BY (credited) or MIT. Never Creator Store models.
- **No copying:**
  - never copy a studied game's names, characters, story, art, music, levels or UI;
  - extract mechanics and design principles, then rebuild them around this game's bells, bowls, pillars, ore, vows and sovereigns.
- **Do not break:** the lobby, combat, progression, persistent ids or the Shen barrier.
