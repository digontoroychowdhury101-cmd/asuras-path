# Genre videos for Asura's Path (card G1, agy)

Date: 2026-12-01. 12 videos. Every video had English captions retrieved by agy (YouTube player API) and timestamps were read from those captions. No timestamp was invented. Timestamps are agy-reported and have not been independently re-checked by Claude; spot-check before quoting. Where a finding lists extra mm:ss marks in parentheses, they point to the supporting line in the captions.

## (a) Soulslike and action-RPG core loops and combat feel

### What Makes a Good Combat System?
- Channel: Game Maker's Toolkit
- URL: https://www.youtube.com/watch?v=8X4fx-YncqA
- Length: 17:25
- Findings (2 to 4), each with an mm:ss timestamp:
  - 03:19: Every attack has anticipation, contact, and recovery phases (02:38); Dark Souls removes animation cancelling (03:42), locking players out of dodging, blocking, or attacking during both long wind-ups (nearly two seconds on a Black Knight Greatsword heavy) and recovery (03:32), forcing deliberate move commitment.
  - 07:54: Dark Souls separates block and dodge into distinct trade-offs—blocking is reliable but drains heavy stamina and can be guard-broken (07:56), while rolling grants invincibility frames during the roll at the cost of stamina, stricter timing, recovery vulnerability, and forced repositioning (08:05).
  - 12:00: Enemy anticipation frames need clear exaggeration to telegraph incoming strikes, paired with audio/visual tells such as weapon glints (12:08), while enemy poise/super armour (10:32) and stamina limits (10:42) prevent players from stunlocking foes indefinitely.
  - 15:13: Crunchy impact feel pairs a large anticipation wind-up (14:55) and a very fast strike that skips frames (15:02) with a brief impact pause/hit-stop—such as holding both characters' poses for three frames on contact (15:13)—followed by a heavy recovery (15:21).
- Evidence type: captions
- Implication for a Roblox wuxia soulslike (one line): Enforce un-cancelable attack phases, readable weapon-glint telegraphs, enemy poise thresholds, and brief 3-frame hit-stop pauses so martial strikes feel weighty without letting light combos stunlock bosses.

### A Closer Look - The Stamina System of Dark Souls (almost Spoiler free)
- Channel: ThePhilosophersGames
- URL: https://www.youtube.com/watch?v=lwlBb_lJ9-s
- Length: 12:20
- Findings (2 to 4), each with an mm:ss timestamp:
  - 00:46: Stamina functions as an options budget—nearly every action except walking costs stamina (attacking, sprinting, rolling, backstepping, blocking, parrying, and some spells) (01:04), so full stamina grants all options while empty stamina leaves only walking (00:51).
  - 07:46: Stamina costs directly govern combat pacing (lower costs in Dark Souls 3 make fights feel faster) and turn attack order into a commitment, because opening with a heavy strike leaves fewer follow-up options in the remaining pool (08:02).
  - 09:29: Making block drain the same stamina bar balances offense and defense—blocking heavy hits leaves no stamina to counterattack, over-committing to attacks prevents blocking, and players must sometimes risk a dodge roll to create an opening (09:35).
  - 09:52: Negative stamina allows starting an action with 1 stamina left (e.g., spending 40 stamina drops the bar to -39) at the cost of longer regeneration back to zero, rewarding players who budget swings to keep at least 1 stamina for an emergency roll into neutral recovery (10:13).
- Evidence type: captions
- Implication for a Roblox wuxia soulslike (one line): Route light/heavy strikes, sprints, guards, and evasive steps through one shared stamina bar with negative-stamina debt so players must reserve a sliver of stamina to disengage instead of mashing combos.


### Redesigning Death
- Channel: Game Maker's Toolkit
- URL: https://www.youtube.com/watch?v=6WyalnKQIpg
- Length: 5:31
- Findings (2 to 4), each with an mm:ss timestamp:
  - 00:52 — Overly lenient checkpoints that rewind a few seconds or leave enemies dead trivialize failure and drain tension from action combat, while rote repetition makes setbacks feel tedious.
  - 01:56 — Failure penalties can push tactical variety rather than pure setback: in *Transistor*, dying temporarily locks one of four equipped powers, forcing players to adjust their loadout and strategy.
  - 02:22 — Letting deaths leave a mark on the world—like *Middle-earth: Shadow of Mordor* promoting and empowering the enemy that killed you—creates personal stakes and a revenge goal.
  - 02:53 — *Dark Souls* and *Bloodborne* pair bonfire resets with corpse-running for dropped currency (souls/Blood Echoes), giving death real weight while keeping it fair through a single recovery chance.
- Evidence type: captions
- Implication for a Roblox wuxia soulslike (one line): Pair shrine respawns with a single-chance Qi recovery run—and optionally empower the enemy or rival that killed the player—so death carries tension without feeling arbitrary.

### Dead Cells: What the F*n!?
- Channel: GDC Festival of Gaming
- URL: https://www.youtube.com/watch?v=OfSpBoA6TWw
- Length: 33:43
- Findings (2 to 4), each with an mm:ss timestamp:
  - 09:14 — Players drop unbanked currency (cells) on death, but investing cells at checkpoints (the Collector) locks permanent progress toward weapon and skill unlocks so failed runs still move progression forward.
  - 11:54 — Keeping the loop from death back into play short (~10 seconds, with no confirmation prompts or lengthy stats screens) lowers frustration and makes repeated failure tolerable.
  - 18:49 — Small hidden execution helpers (such as auto-turning the character when swinging away from an enemy directly behind them) prevent unfair misses, allowing encounters to demand harder tactical decisions without players blaming controls.
  - 32:16 — Weapon risk and reward are paced around a ~2-second baseline kill time: slow, high-commitment weapons kill in ~1 second (~200 DPS), standard fast weapons sit near ~120 DPS, and safer ranged/turret options take 3–4 seconds (~100 DPS).
- Evidence type: captions
- Implication for a Roblox wuxia soulslike (one line): Keep shrine respawns fast with minimal UI friction, let players bank incremental martial progress at shrines, add subtle melee facing forgiveness for Roblox latency, and reward slower high-commitment stances with clear time-to-kill advantages over safer pokes.


## (b) Roblox RPG retention, progression and monetisation

### Deep Systems, Deep Engagement: Building Complex RPG Mechanics | RDC 2026
- Channel: Roblox
- URL: https://www.youtube.com/watch?v=qLP05zvMsW0
- Length: 30:05
- Findings (2 to 4), each with an mm:ss timestamp:
  - 03:32 — Alexander Hicks (*World // Zero*, *Swordburst 2 & 3*) attributes *Swordburst 3*'s miss to making progression linear and predictable ("a bandit beater type simulator with a really nice art style thrown on top"), losing the open exploration that sustained *Swordburst 2* for over 10 years.
  - 06:46 — Adding classes drives short-term player and revenue spikes, but creates compounding maintenance cost: once a game reaches ~10 classes, every level-cap increase forces new weapons, skills, and armor sets across small fragmented cohorts.
  - 14:30 — To balance 8-hour free grinders against 1-hour paying adults, Hicks recommends front-loading roughly 90% of daily XP into the first hour and flattening the remaining seven hours to ~10%, then pricing boosters around time saved.
  - 27:07 — Maxed endgame players tolerate friction without quitting immediately; time-gated dungeon entries (such as three runs per day or hourly openings) chasing small (~5%) gear upgrades stretch content without doubling power creep.
- Evidence type: captions
- Implication for a Roblox wuxia soulslike (one line): Keep martial styles and weapon archetypes tightly scoped to avoid content-scaling debt, pair open exploration with front-loaded daily rewards, and gate repeatable endgame boss challenges around modest upgrades rather than power creep.

### Mastering Monetization: Turning Creativity into Revenue | RDC 2025
- Channel: Roblox
- URL: https://www.youtube.com/watch?v=MJ-zYfL10Ew
- Length: 34:27
- Findings (2 to 4), each with an mm:ss timestamp:
  - 14:09 — Jesse (*Adopt Me!*) explains that converting a new player early with a high-value, time-limited starter pack makes them sticky, and that predictable, templatized pricing lets casual spenders budget ahead for events rather than relying on whales.
  - 15:49 — Zach Letter (*SpongeBob Tower Defense*) notes that roughly 80% of Roblox players never spend Robux; progressive rewarded-video tracks ending in a tradable cosmetic mount (or older superseded passes) create inventory attachment for free players without cannibalizing payers.
  - 22:45 — Jesse emphasizes broad conversion over whale pricing: 10 users spending 100 Robux is better for long-term retention and Roblox discovery than one user spending 1,000 Robux.
  - 23:04 — Zach advises shipping intended monetization mechanics at launch rather than adding them retroactively, because introducing paid offers after a free-only period makes players perceive a pay-to-win pivot.
- Evidence type: captions
- Implication for a Roblox wuxia soulslike (one line): Ship affordable starter cosmetics and convenience offers on day one to build broad payer conversion for discovery, while never paywalling core combat/movement or retroactively charging for previously free mechanics.

### The Retention Playbook: Turning Players into Fans | RDC 2025
- Channel: Roblox
- URL: https://www.youtube.com/watch?v=YgyfcMfxQcI
- Length: 36:59
- Findings (2 to 4), each with an mm:ss timestamp:
  - 05:44 — Alex (*Jailbreak*) warns that optimizing retention mechanics cannot rescue a weak core loop ("2x of zero is still zero"); validate the early-game loop with real players first.
  - 14:32 — Colin (*Gunfight Arena*) notes that players barely distinguish between two and ten new weapons dropped in one week, so pacing ten finished items across ten weekly updates sustains community interest far better than releasing them all at once.
  - 17:25 — Pearson / Onett (*Bee Swarm Simulator*) warns that chasing trends and caving to short-term demands makes a game top-heavy until it collapses; deliberate, slower, cohesive updates build player trust and multi-year longevity.
  - 32:38 — Onett keeps *Bee Swarm Simulator*'s day-one experience close to its 2018 launch by hiding complex late-game systems behind progression gates, avoiding the bloat that makes the first 90% of older Roblox games irrelevant and overwhelms newcomers.
- Evidence type: captions
- Implication for a Roblox wuxia soulslike (one line): Prove the core melee combat loop before adding retention layers, stagger completed weapons and martial arts across updates, and gate deeper cultivation systems behind world progression so new players stay oriented.

### Finding Success with your LiveOps Strategy | RDC 2024
- Channel: Roblox
- URL: https://www.youtube.com/watch?v=DxrLfwsfV1I
- Length: 35:42
- Findings (2 to 4), each with an mm:ss timestamp:
  - 08:18 — The *Tower Defense Simulator* team (Paradoxum Games) uses Roblox native funnel analytics on each onboarding step, identifying a 24% drop-off at a single tutorial selection step compared to 5% at initial join and 72% overall tutorial completion.
  - 10:05 — They track wave-by-wave losses and win/loss ratios via external analytics (GameAnalytics and Grafana) to tune difficulty per mode, keeping win/loss ratios lower for hardcore modes and around 3–4 for easier modes.
  - 15:53 — To repair low first-session retention, they paired a reworked tutorial (letting new players try late-game towers) with an immediate discounted starter pack on completion, followed by a separate content update adding a new beginner tower.
  - 17:41 — Their Halloween 2023 story-driven boss event (*Lunar Overture*) staggered four missions 42 hours apart with limited-time character and UGC rewards, reaching 160,000 peak CCU and an 84.2% increase in returning users.
- Evidence type: captions
- Implication for a Roblox wuxia soulslike (one line): Instrument every onboarding step and boss fight with funnel drop-off and win/loss tracking so early difficulty walls do not silently kill D1 retention, preview aspirational late-game martial arts early, and stagger major story boss events with timers.


## (c) Onboarding and HUD in action RPGs

### The Power of Video Game HUDs
- Channel: Game Maker's Toolkit
- URL: https://www.youtube.com/watch?v=4Bv45aPMGyI
- Length: 16:29
- Findings:
  - 01:25 — Splits HUD elements into "gauges" (surfacing hidden state such as health, AI behavior, or off-screen threats) and "previews" (showing what an action will do before commitment, such as lock-on targets or range indicators) so players can make deliberate decisions.
  - 06:08 — Applies visual hierarchy (weight, color, scale, position, motion) and Zach Gage's "Three Reads" model (06:57) to rank combat information by urgency, promoting active alerts to the first read and letting them recede afterward.
  - 08:06 — Cuts cognitive load by displaying elements only when relevant, citing *Ghost of Tsushima* showing the health bar only when the sword is unsheathed (08:27) rather than during exploration.
  - 14:48 — Argues the HUD and combat rules must be designed together; *Into the Breach* removed enemy attacks and weapons that could not be communicated clearly on screen (15:05).
- Evidence type: captions
- Implication for a Roblox wuxia soulslike: Design posture, qi, and parry telegraphs alongside the moveset, hide combat gauges outside fights, and reserve highest visual priority for lethal or parryable enemy states.

### FromSoftware's Outstanding Tutorial Design in Souls Games
- Channel: Elaves
- URL: https://www.youtube.com/watch?v=JAsiVZ75G-k
- Length: 17:33
- Findings:
  - 03:58 — *Dark Souls* teaches new mechanics inside the flow of the Undead Asylum: retreating to obtain gear, introducing Estus healing, and placing a Plunging Attack prompt right before the boss fog gate (04:16) so players apply it immediately for heavy damage.
  - 09:12 — Points out a weakness in *Bloodborne*: mechanics like charge-attack stagger and weapon-transformation attacks are explained only via notes in Hunter's Dream (09:24), where there are no enemies to practice on.
  - 10:59 — *Dark Souls III* pairs tutorial prompts with tangible rewards (a Titanite Shard for completing the jump at 11:09), dedicated practice setups for backstabs and plunging attacks (11:33), and a boss encounter with no hints acting as a graduating test (11:51).
  - 14:26 — *Elden Ring* serves both newcomers and veterans by offering an optional Cave of Knowledge ending in an approachable boss (14:58), immediately followed by the optional Tree Sentinel (15:49) to teach players they can disengage, explore, and return later (16:16).
- Evidence type: captions
- Implication for a Roblox wuxia soulslike: Pair every taught combat verb with a live enemy and a small reward, and separate a low-friction optional tutorial from an early optional hard boss so new players stay while genre veterans are challenged.

### 'God of War Ragnarök': Building the UI for a AAA Sequel
- Channel: GDC Festival of Gaming
- URL: https://www.youtube.com/watch?v=C5gfkeFXDq8
- Length: 1:03:24
- Findings:
  - 18:02 — Recommends showing in-game tutorials in one consistent screen region with uniform styling, teaching one mechanic at a time (18:13), delaying prompts briefly so observant players can discover actions on their own (18:29), and keeping in-menu tutorials to seven steps or fewer before players mash through them (19:13).
  - 24:25 — Notes that routing all HUD notifications through one global queue caused visible delays during heavy loot drops; recommends regional queues (upper-left and upper-right) that can run concurrently or yield to high-priority banners (24:56).
  - 28:33 — Shows why boss HUD elements must be planned for encounter scaling: building for one boss bar broke down when two- and three-boss fights hit screen-space limits (29:17), requiring a shared twin-boss bar (29:44) and explicit screen-budget constraints with combat designers.
  - 33:27 — Enforced a 24pt minimum body font with text-scaling options and dynamic layouts (34:10); telemetry showed nearly 60% of players increased text size to Large (34:00).
- Evidence type: captions
- Implication for a Roblox wuxia soulslike: Anchor tutorials to one screen spot with one rule per prompt, keep loot/area banners off the combat alert queue, plan boss bars for multi-enemy fights early, and scale UI text cleanly across desktop, console, and mobile.

### The Gamer's Brain, Part 2: UX of Onboarding and Player Engagement
- Channel: GDC Festival of Gaming
- URL: https://www.youtube.com/watch?v=Paf6B1jleCo
- Length: 57:08
- Findings:
  - 07:51 — Cites *Warframe* playtime data showing even a successful free-to-play game loses about 20% of players in the first hour (08:08), while human working memory holds roughly three items at once when learning unfamiliar controls (16:19).
  - 26:49 — Favors learning by doing with immediate context and purpose over static text (27:31), and warns against punishing failure states while players are still learning controls (31:58), noting *Fortnite* alpha data linked early deaths to player drop-off (32:22).
  - 42:29 — Demonstrates from playtest footage that a player who successfully completed a crafting tutorial forgot how to reopen the screen 20 minutes later under combat pressure (44:09), motivating spaced reminders across escalating contexts such as stationary, moving, and dodging targets (45:06).
  - 50:40 — Recommends "locks before keys" (51:15)—showing an obstacle or locked reward before introducing the tool or ability—so players understand why a mechanic matters before learning how to execute it.
- Evidence type: captions
- Implication for a Roblox wuxia soulslike: Because Roblox is free-to-play, avoid harsh failure penalties while teaching at most two or three starter inputs, present an obstacle before granting the matching martial technique, and re-prompt keybinds when combat escalates 15–20 minutes in.

