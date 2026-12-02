# Expansion research: five Sonnet briefs (2 Dec 2026)

Creator's request, verbatim: "The game itself needs to be very lively, there needs to be a lot to do, endless lore and small easter eggs and mini quests to do, using the malazan lore integration for this task to just make the world a lot more elaborate and fun to play. have sonnet agents research what makes games like elden ring, sekiro, baldur's gate so enoyable and how that can be adapted into the game ... We need to also incorporate a multiplayer aspect to because people fundamentally enjoy playing with their friends. research what makes these kinds of games addictive and begin incorporating into our game, it should resemble games like phantom blade zero – research the games listed ensure it is thorough ... we also need small mini mini bosses like grave robbers, bandits, etc."

Launch: `Agent`, `subagent_type: general-purpose`, `model: sonnet`, `run_in_background: true`. Run at most two at once. Then Opus 5.5 synthesises the results into the plan and the loop.

## Common brief (prepend to every slice)

You are a game-design researcher for Asura's Path, a Roblox action RPG. Repository: `C:\Users\disha\AsurasPath`, branch `ux/onboarding-overhaul`.

1. **Read these first:**
   - `.claude/tmp/rd2-agent-rules.md`: the rules. Obey them. You write only your one output file, run no git command that changes state, and never open Roblox Studio.
   - `outputs/research/asuras-path-development/expansion/CONTEXT.md`: what the game has today.
   - `outputs/research/asuras-path-development/story-grimdark.md` section 3: the Malazan patterns already adopted.
   - The lore is done and approved: `story-decisions.md` section 1.3 (the canon premise) and `story.md` sections 1 to 3 (history layers, factions, reveals). Do not research lore. Hang every proposal on this lore.
   - Skim the earlier game research that CONTEXT.md lists. Go deeper than it, and do not repeat it.
2. **Load the `ecc:deep-research` skill** with the Skill tool and follow its method. If it is unavailable, use WebSearch and WebFetch directly.
   - Use at least 15 distinct sources: critic reviews, developer interviews or GDC talks, design analyses, and player discussion (Reddit, Steam reviews, forums).
   - Cite a URL for every factual claim and mark anything unverified. You cannot watch video; use articles, transcripts and written breakdowns.
   - Keep the creator's personal details out of every search.
3. **Write your output file as you go,** section by section, so a timeout keeps your work. Use these sections:
   1. **What makes it enjoyable**, as players and critics describe it, with sources.
   2. **The mechanics behind that**: design analysis, the systems and numbers where known.
   3. **Why people keep playing**: compulsion and replay. Separate healthy loops (mastery, curiosity, social) from exploitative ones.
   4. **Multiplayer**: what exists, and what players love and hate about it.
   5. **Encounters and mini-bosses**: types, counts, placement, rewards, and how they pace the world.
   6. **Adaptation to Asura's Path**: 12 to 20 concrete proposals. Each gives:
      - what the player sees and does, in two sentences;
      - the region, faction or system it attaches to (from CONTEXT.md);
      - why it works, tied to your evidence;
      - build size S, M or L;
      - dependencies;
      - one Roblox-specific note (networking, mobile, performance or policy).
      - Lore hooks must use the story-grimdark patterns and this game's own bells, bowls, pillars, ore, vows and sovereigns.
   7. **What not to copy**: lines on intellectual property, and ideas that do not fit Roblox or a young audience.
   8. **Sources**: URL, title and date read.
4. **Never propose copying** a game's names, characters, story, art, music, levels or UI. Extract principles and rebuild them for this game.
5. **Writing style:** plain, short sentences. None of these words: delve, robust, seamless, game-changer, tapestry.
6. **Final response:** at most 200 words, then the Handoff block (`FILES_MODIFIED`, `VERIFICATION`, `BLOCKERS`). The detail belongs in the file.

## S1. Elden Ring (with Shadow of the Erdtree and Nightreign)
Output: `outputs/research/asuras-path-development/expansion/elden-ring.md`
- **Open-world discovery:**
  - sightlines and landmarks that pull the player on;
  - the density and spacing of points of interest (catacombs, caves, tunnels, ruins, forts, evergaols);
  - no quest log and no map icons until something is found;
  - Sites of Grace;
  - how it avoids checklist fatigue.
- **Field bosses, night bosses and dungeon bosses:**
  - how many, how varied, how often reused;
  - what they drop;
  - how they set the pace of a region.
  - Build a taxonomy of mini-boss roles.
- **NPC questlines:** structure (sparse, missable, cross-region), what players love, and what frustrates them (obscurity).
- **Lore delivery:**
  - item descriptions, environmental storytelling, messages and bloodstains;
  - why the lore-hunting community keeps people engaged.
- **Secrets and easter eggs:** illusory walls, hidden areas, secret bosses, rare finds.
- **Multiplayer:**
  - co-op summons, invasions, and asynchronous messages and bloodstains;
  - the popularity of the Seamless Co-op mod, as evidence that people want to play with friends;
  - Nightreign's three-player co-op: its reception, and what worked and what failed.
- **Replay:** builds, New Game Plus, challenge runs.

## S2. Sekiro: Shadows Die Twice
Output: `outputs/research/asuras-path-development/expansion/sekiro.md`
- **Combat:**
  - posture, deflect timing, perilous attacks and their counters;
  - deathblows, prosthetic tools, combat arts;
  - the rhythm and why mastering it feels good;
  - difficulty as design.
- **Mini-bosses** (the core of this slice):
  - how many and what kinds (generals, headless spirits, shinobi hunters, lone shadows, spearmen, ogres, apes);
  - two deathblow marks;
  - a stealth opener that takes one mark;
  - prayer beads: each mini-boss drops a bead, and four beads raise vitality and posture, which makes mini-bosses a progression path;
  - placement as area guards;
  - how often they recur.
- **Verticality and stealth:** the grappling hook, and choosing how to open a fight.
- **Death:**
  - resurrection;
  - the Dragonrot sickness that spreads to NPCs as a social consequence of dying;
  - short runbacks.
- **Side quests and NPCs:** small, sincere stories, and multiple endings.
- **The "one more try" learning loop** and clear feedback.
- **No official multiplayer:** what fans asked for, and any mods.

## S3. Phantom Blade Zero (S-GAME), with wuxia and Chinese-myth action peers
Output: `outputs/research/asuras-path-development/expansion/phantom-blade-zero.md`
- **Basics:** verify the release date, platforms and reception (review aggregates, player reviews). Mark what is from previews rather than the released game.
- **Combat:**
  - parries and deflects, executions;
  - the extra weapons summoned alongside the main one (check the official name);
  - weapon variety, stylish combos, enemy aggression;
  - boss design, difficulty options.
  - Choreography: martial-artist motion capture, camera, hit-stop, sound.
- **World and story:** structure (linear, semi-open or interconnected), the "kungfupunk" look, how story and lore reach the player.
- **Reception:** what players praise and criticise.
- **Peers, briefly:**
  - Black Myth: Wukong, for its count of bosses and mini-bosses and its chapter pacing;
  - Where Winds Meet, for a wuxia open world with multiplayer;
  - Wo Long, Stellar Blade and Lies of P, for their parry-centred action.
- **How Asura's Path can resemble Phantom Blade Zero inside Roblox limits:** animation, hit-stop, camera, VFX and sound. Read `outputs/research/asuras-path-development/shen-vfx-style.md` and `vfx-animation.md` first, and do not repeat them.

## S4. Baldur's Gate 3
Output: `outputs/research/asuras-path-development/expansion/baldurs-gate-3.md`
- **Quest design:**
  - reactivity, where the world notices what you did;
  - many solutions (fight, sneak, talk, items, environment);
  - consequences that carry across acts;
  - side quests that interlock;
  - missable content.
- **NPCs and companions:**
  - personal quests and approval;
  - camp conversations, adaptable as Sanctuary hub scenes;
  - memorable minor NPCs, such as talking animals and speaking with the dead. Speaking with the dead fits this game's ghosts, ore and vows.
- **Density:**
  - hidden chests;
  - notes and books that tell micro-stories;
  - environmental puzzles, secret areas, odd encounters;
  - the drama of the dice roll and skill check. This game's attributes could serve as dialogue checks.
- **Co-op:**
  - up to four players, drop-in and drop-out, each player in their own conversation;
  - the shared chaos of friends making choices;
  - what players love and hate about it.
- **Replay:** origins, builds, choices, Honour Mode.
- **Adapting all of this to Roblox:** lightweight branching mini-quests, and short sessions.

## S5. Why these games are compulsive, and multiplayer on Roblox
Output: `outputs/research/asuras-path-development/expansion/engagement-and-multiplayer.md`
- **Psychology:**
  - core and compulsion loops;
  - variable rewards;
  - competence, autonomy and relatedness (self-determination theory);
  - flow;
  - unfinished business, where open quests pull players back;
  - collection completion;
  - social obligation.
  - Mark which uses are exploitative for a young audience and must be avoided.
- **Roblox action RPGs and soulslike-adjacent games:** Deepwoken, Type Soul, Arcane Odyssey, Blox Fruits, Grand Piece Online, Rogue Lineage, Dungeon Quest, and others you find. For each:
  - its retention mechanics: daily rewards, timed world bosses, raids, events, guilds, trading, PvP ladders, permadeath, wipes;
  - concurrent-player evidence;
  - praise and complaints.
- **Multiplayer patterns:**
  - parties with shared loot and progress;
  - summon signs;
  - world bosses and server-wide events;
  - guilds and factions;
  - trading;
  - ranked duels and spectating;
  - friends joining a session;
  - enemy health scaled to party size;
  - revives;
  - protection from griefing.
- **Roblox platform features:**
  - friends join and parties;
  - voice chat;
  - Experience Notifications, Badges and Events;
  - AnalyticsService funnels;
  - private and reserved servers through TeleportService, for instanced dungeons.
  - Check the current docs.
- **Policy:** Roblox rules on paid random items and minors. Healthy engagement against dark patterns.
- **Deliverable:** a multiplayer plan for Asura's Path covering:
  - co-op exploration;
  - faction world events;
  - mini-boss hunts with friends;
  - co-op boss fights;
  - how it fits the existing Colosseum PvP and wagers.
  - Give a server-authority note for each piece.
