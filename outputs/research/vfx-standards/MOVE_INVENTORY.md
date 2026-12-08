# VFX move inventory (work list for the anime-style VFX pass)

Built from the code on disk, branch ux/onboarding-overhaul, 8 Dec 2026. Read-only audit; nothing else touched.
Quality scale (from the code only, not from a Play check): 0 none, 1 single basic part or emitter, 2 a few layers, 3 layered with timing, 4 layered plus camera and impact frame.
A row is one move, or one named chain of lights when the lights share all their VFX. "Sanguine" = the client layer SanguineController (src/client/Controllers/Sanguine*.luau) that adds a crescent to every swing, sparks on hits, a parry cross, a dodge afterimage, phase/impact/death motifs and a spell ring. It runs on every client unless workspace attribute AsuraSanguineVFXEnabled is false (SanguineController.luau:23).

## Counts (158 rows)

| Category | Rows | Q0 | Q1 | Q2 | Q3 | Q4 |
|---|---|---|---|---|---|---|
| 1 Bosses | 45 | 6 | 15 | 13 | 11 | 0 |
| 2 Regular enemies and minibosses | 11 | 3 | 1 | 4 | 3 | 0 |
| 3 Player combat | 50 | 8 | 9 | 30 | 3 | 0 |
| 4 Player abilities | 20 | 2 | 2 | 10 | 3 | 3 |
| 5 Movement | 13 | 9 | 3 | 1 | 0 | 0 |
| 6 Feedback and world | 19 | 13 | 3 | 3 | 0 | 0 |
| Total | 158 | 41 | 33 | 61 | 20 | 3 |

Only three things reach quality 4: Celestial Supernova, Blazing Sun Awakening (both showcase spells with camera, ImpactFrame and MangaFx) and nothing else; Sutra of Mending, Wu, Wyrm, Shen's beads/wave/skyfall, deflect and the Jian heavy are the 3s. Everything else is at or below the shared ring/trail/burst level.

## Five weakest high-visibility moves (seen most, least VFX)

1. Boss perilous strikes of Baize, Titan and the Twins (FeralClaws, RidgeMaw, CryptHand, WorldTremor, MagmaWake, Lightning Spear, Quickstep, Iron Charge, Hammer): the warning is one 32-bar neon ring or lane (BossEffects.luau:34, :56), and nothing is drawn at impact (BossAttackService.strike sends no cue).
2. Every player weapon art and heavy (12 weapons, about 20 moves): only the shared ribbon and Sanguine crescent; no art-specific effect. Pull, Launch and Odachi "ground-shattering" have none at all.
3. Mob and miniboss telegraphs (Hollow-Bell Warden, Grave-Robber Captain, Toll Captain, every mob heavy): HUD mark only, no ground warning, because AIService cues carry no `kind`.
4. Level up, pickups, altar rest, gate/route opening, reinforce, heal gourd: toast or banner only (InterfaceController.luau:1254-1368).
5. Dash, double jump (flip only), sprint, landing, hit reactions and stagger: no effect beyond a faint afterimage; these happen constantly.

Also worth knowing: Shen phase 2 periodic shockwave is removed in BossRoster.luau:94, so it needs no VFX; the WeaponTrails colour keys TwinShadowSai and JadeCatalyst probably do not match weapon ids; the Whiff reach arc (CombatVfx.arc) exists but is never called.

## Reading guide: how a boss or enemy effect reaches the screen

- Server sends cues through Characters.Cue (CharacterService.luau:2179). Boss moves: Telegraph, BossHazard, BossTeleport, BossSwing, BossProjectile, BossPhase, BossEnrage, BossIntro, BossFinish, BossKneel, BossGrab (BossAttackService.luau, AIService.luau, BossHazards.luau, BossTactics.luau, BossDuo.luau).
- BossEffects.cue (BossEffects.luau:133) is the generic drawer. It hands Wyrm cues to WyrmEffects and Wu cues to WuEffects. Shen has ShenPresentation (sound, trails, beads, wave). Everything else falls to the generic 32-part neon ring (BossEffects.luau:34 ring) or a neon lane (:45, :56) or a flat cylinder disc (:191-195).
- The strike moment of a perilous move (BossAttackService.strike, :340-363) applies damage and sends no cue. Only moves with a hazard or the Wyrm draw anything at impact.
- AIService telegraphs (AIService.luau:489 publishTelegraph, :737 scheduleShockwave) send no `kind`, and BossEffects only draws for Telegraph cues that carry `kind` (BossEffects.luau:171). So mob and phase-shockwave warnings are HUD-only (ThreatMarks), with no ground effect.
- Cue "Shockwave" (AIService.luau:752) is drawn by GameFeelController.OnCue (:261-277): ring, rupture decals, camera impulse, sound. Thrown salt gets a puff, a pole thrust gets sound only.

## 1. Bosses

Boss display names in code differ from the old ids: VenerableBaize = Drust, SlumberingTitan = Cairn, SovereignWu = Hester, TwinSentinels = Marshal Voss + Horned Bulwark (Zhao + Bull ids), AzureWyrm = Skarn, GrandmasterShen = Anselm. There is no separate "Wu twin" boss in code; the twins are the Twin Sentinels (Zhao and Bull). Roster: BossRoster.luau:61-67 (boss calls), Shen in WorldDefinitions.luau:~781-880. Attacks: BossAttackCatalog.luau.

| Move | Who | Where defined | VFX today | Q | Notes |
|---|---|---|---|---|---|
| FlowingJian (4 cuts) | Shen P1 | BossAttackCatalog.luau:20 | ShenPresentation.cue:358-364 (sounds, trailWindow Trail via openTrail :96-108) plus generic ring (BossEffects :187; Shen returns false so ring stays) | 2 | Windup 0.8, 4 hits at 0.65; whoosh pitch escalates |
| HesitantMoon | Shen P1 | BossAttackCatalog.luau:22 | ShenPresentation Cut branch :376-383: trail + crescent() at impact (:157) + ring | 2 | Windup 1.3; shares branch with WheelOfHeaven, RendingArc, PhantomDrift |
| WheelOfHeaven | Shen P1 | BossAttackCatalog.luau:23 | same Cut branch: trail, crescent, ring | 2 | Pulses 0 and 0.38 |
| PrayerBeads | Shen P1 | BossAttackCatalog.luau:24 | ShenPresentation gather() :118 (wooden bead parts with Trails), stepBeads :139, hit puff, BossProjectile cues from BossHazards.luau:63 | 3 | 7 beads, windup 1.1, jade puff on hit |
| AbbotSweep | Shen P1 | BossAttackCatalog.luau:25 | ShenPresentation :371-374 sound + trailWindow + generic ring | 2 | Windup 1.0 |
| Feint, Flourish | Shen | BossEncounterRules.luau:104; BossAttackService.feint :192 | Cue BossSwing only: sound + trail (ShenPresentation :404-407) | 1 | Feint 1.05 s, Flourish 1.6 s, no warning |
| BloodWave | Shen P2 | BossAttackCatalog.luau:28 | ShenPresentation startWave :228 / stepWaves :246 (layered wave parts), sounds, trailWindow | 3 | Radius 90, speed 38, density tiers from tier() |
| GuandaoSkyfall | Shen P2 | BossAttackCatalog.luau:29 | ShenPresentation crown() :179 (shards at landing) + trail + rise/land sounds | 3 | Windup 1.5, Aerial motion |
| CrimsonEmbrace | Shen P2 | BossAttackCatalog.luau:31 | ShenPresentation :392-401: red neon bars at BeadHand 0.1 s before impact | 2 | Grab, radius 12 |
| RendingArc | Shen P2 | BossAttackCatalog.luau:32 | Cut branch: trail + crescent + ring | 2 | 3 pulses (0, 0.42, 1.05) |
| PhantomDrift | Shen P2 | BossAttackCatalog.luau:33 | Cut branch: trail + crescent + ring | 2 | Lunge motion |
| Phase 2 transition "The Sundered Host" | Shen | WorldDefinitions.luau:~862-873 (Transition, Reveal 0.9, Shockwave r22); AIService.luau:838 BossPhase | ShenPresentation :433-444 burst() :201 at reveal + 3 sounds; BossEffects bloom (:219-241); GameFeel camera impulse (:280); Sanguine phase ascension | 3 | Duration 2.4; unblockable r22 wave has HUD warning only |
| Phase 2 periodic shockwave | Shen P2 | WorldDefinitions.luau:~870 Special | none: BossRoster.luau:94 sets Special = nil, so it never fires | 0 | Listed so nobody builds VFX for a dead move |
| Intro / entry | Shen | AIService.luau:1712 BossIntro | HUD banner and camera shot only (InterfaceController.luau:1274) | 0 | HandoffRules shot "Intro" |
| Deathblow phase break, finish | Shen | AIService.luau:1880-1888 BossFinish; CharacterService.luau:1096 | Camera BossShot (InterfaceController.luau:1294) + MasteryEffects ring if signature | 1 | Fighter_Deathblow clips carry the show |
| MeteorPounce (frost leap) | Baize P1/P2 | BossAttackCatalog.luau:36 | BossEffects ring (telegraph :187) then flat frost cylinder disc (:191-195, duration 2.6) | 1 | Radius 100, frost colour 115,220,255 |
| FeralClaws | Baize | BossAttackCatalog.luau:37 | Telegraph ring only; nothing at impact | 1 | Sweep r18 |
| RidgeMaw | Baize | BossAttackCatalog.luau:38 | Telegraph ring only; nothing at impact | 1 | Grab r13 |
| Phase change "Vow Unmade" | Baize | BossRoster.luau:47; BossEncounterRules.luau:6 PhaseCover | BossEffects.phaseCover :82-111: one Ice ball shell closes and opens over 1.19 s (Reveal 0.76) | 2 | BossPhase bloom skipped for Baize (BossEffects :147) |
| Intro / death | Baize | AIService.luau:1712 / BossDefeated | HUD only; Sanguine death ring | 1 | |
| WorldTremor (x2 rings) | Titan | BossAttackCatalog.luau:41 | BossEffects ring r240 twice (:200-213), earth colour not set (default red) | 1 | Windup 1.5, repeat 1.15; no camera shake from this cue |
| CryptHand | Titan | BossAttackCatalog.luau:42 | Telegraph ring only | 1 | Grab r22, 48 damage |
| MagmaWake | Titan | BossAttackCatalog.luau:43 | Flat cylinder disc, 4 s (BossEffects :191-195) | 1 | Ritual r135; COLORS has no Earth or Magma entry |
| Kneel (stance break) | Titan | BossTactics.luau:49 BossKneel | Toast "Ankles shattered" (InterfaceController.luau:1297) | 0 | AsuraKneeling pose only |
| SoulSpears | Wu | BossAttackCatalog.luau:46 | WuEffects gather() :306 (spear silhouettes), projectile() :337 (Trail + PointLight per spear) | 3 | 5 spears, void purple (spearColor :301) |
| StarlessSingularity | Wu | BossAttackCatalog.luau:47 | WuEffects gravity() :182 (Beam circle arcs, dust emitter, collapse/slit timing) | 3 | Radius 32, 4 s |
| BloodflameRitual | Wu | BossAttackCatalog.luau:48 | WuEffects ritual() :261 (flame emitters, ground circle) | 3 | Radius 130, windup 2.5 |
| Shadow-step (cornered) | Wu | BossTactics.luau:88 BossTeleport | WuEffects.teleport :436 + BossEffects shade and bloom (:224-241) | 2 | Void colour; teleport has no fade of body |
| Phase change | Wu | BossRoster.luau:47; BossEncounterRules.luau:9 (Reveal 0.55) | BossEffects bloom ball only | 1 | Transform clips P1/P2 in assets/animations/sovereign_wu |
| LightningSpear (3 thrusts) | Twins: Zhao | BossAttackCatalog.luau:51 | BossEffects chargeLane :56 (neon lane + moving fill), lightning colour | 1 | Windup 0.8, repeat 0.7, TwinsPresentation adds sound only |
| ThunderQuickstep | Zhao | BossAttackCatalog.luau:52 | chargeLane | 1 | ShieldCharge r35 |
| IronCharge | Twins: Bull | BossAttackCatalog.luau:55 | chargeLane, iron colour | 1 | r50 |
| ColossalHammer | Bull | BossAttackCatalog.luau:56 | BossEffects ring "TwinsWave" (:182-184, :208) | 1 | Wave speed 26, r65 |
| Oath of the Fallen (enrage) | Survivor Twin | BossDuo.luau:80 BossEnrage | BossEffects bloom; affinity colour "Lightning+Iron" (BossEffects :23); Sanguine phase | 1 | Duration 2 s |
| Entrance | Twins | TwinsPresentation.luau (Entrance); AIService.luau:1712 | Animation + camera shot, sounds only | 0 | M4-05 |
| Orbit (circle then dive) | Skarn (Wyrm) | BossAttackCatalog.luau:61; BossAttackService.startWyrm :123 | WyrmEffects mark() :90 (outline + opening line + growing disc) then strike() :144 outline fade | 2 | Recovery 2.5; thunder blue |
| AzureTail | Skarn | BossAttackCatalog.luau:64 | WyrmEffects mark + strike outline | 2 | Arc 360, r34 |
| WingSweep | Skarn | BossAttackCatalog.luau:65 | mark (arc wedge) + strike; gust push has no VFX (BossAttackService :235-258) | 2 | Gust 40 |
| DescendingThunder (7 bolts) | Skarn | BossAttackCatalog.luau:66 | WyrmEffects mark rings walking at 1.2 s lead (:107) + bolt() :125 jagged 8-segment lightning from 115 studs up (:151-154) | 3 | 0.24 s apart |
| StormVanish | Skarn | BossAttackCatalog.luau:67 | WyrmEffects.teleport :265: stormCloud emitter :194, bolt, body fade (:282-300), warn ring + gathering storm :244 | 3 | Depart 1.2 s, invulnerable until arrival |
| HeavenlyBreathRun | Skarn | BossAttackCatalog.luau:68 | WyrmEffects breath() :164 (ground lane, halo, white core, impact disc, follows jaw Muzzle) + mouthGlow :223 (last 0.8 s) | 3 | Duration 3 s, arc 100; CreatureMotion drives jaw |
| Intro / death | Skarn | AIService.luau:1712; BossDefeated | HUD only; WyrmApexAtmosphere is ambient | 0 | |
| Gap closers (Pillar, Lunge, Aerial, Teleport) | all | BossRoster.luau:60 motions; BossMotion.luau | no VFX; BossMotion moves the body | 0 | Baize Pillar leap, Cairn none, Wu Teleport |
| Boss death | all | CharacterService / AIService:1888 BossFinish, BossDefeated | Sanguine Magic.death (ring, forks, 24 particles); camera finish shot | 2 | BossDefeated clears BossEffects (BossEffects.luau:136) |
| Boss weapon skin trails | Unrelieved Guard, Hollow-Bell Warden looks | SkinWeaponFx.luau:16-21 | Trail + embers + smoke + flame + PointLight on the skinned weapon during swings | 3 | Only these two looks have a LOOKS entry; Shen, Zhao, Bull, Wu get none |

## 2. Regular enemies and minibosses

All mobs are in WorldDefinitions.luau World.Mobs (:396-). Their ordinary attacks are the weapon moves in section 3 (Unarmed, Dao, Guandao, Jian) with the shared trail. Signature shockwaves are listed here. Robber crews and camp guards (RobberCrews.luau, RobberCrewService.luau, GuardRoster.luau, SaltRoadCamp.luau, GraveRobberCamp.luau) reuse these same mob ids; they add no moves of their own.

| Move | Who | Where defined | VFX today | Q | Notes |
|---|---|---|---|---|---|
| Light/heavy swings (Unarmed) | Oath-Bound Monk, Sparring Phantom | WorldDefinitions.luau:400 / :697 | Section 3 Unarmed rows | 2 | Hanging Palm alt heavy WeaponSchema.luau:374 (92-tick hang) |
| Dao swings | Unrelieved Guard (CursedSwordsman), Grave-Robber Digger, Salt-Road Bandit, Stair Deserter | WorldDefinitions.luau:425 / :545 / :612 / :671 | Section 3 Dao rows; Unrelieved Guard also gets the red skin-weapon fire (SkinWeaponFx.luau:16) | 2 (3 for the Guard) | |
| Jian swings | Quartermaster Seln | WorldDefinitions.luau:642 | Section 3 Jian rows | 2 | |
| Guandao swings | Hollow-Bell Warden, Grave-Robber Captain, Toll Captain | WorldDefinitions.luau:456 / :497 / :573 | Section 3 Guandao rows; Warden also bell-ember skin fx (SkinWeaponFx.luau:19) | 2 (3 Warden) | |
| HollowToll | Hollow-Bell Warden | WorldDefinitions.luau:477-482 | Cue Shockwave (AIService.luau:752): GameFeel ring + rupture decals + camera impulse + sound (GameFeelController.luau:261-277); Sanguine ground impact | 3 | Radius 13, windup 1.1; no ground warning before it (HUD only) |
| LowSweep | Grave-Robber Captain | WorldDefinitions.luau:520-527 | same Shockwave path | 3 | Radius 9, uses the Warden's Guandao heavy clip |
| ThrownSalt | Grave-Robber Captain | WorldDefinitions.luau:528-537 | GameFeelController saltPuff (:~252) : low pale smoke emitter, 4-10 motes | 1 | Radius 6, deliberately quiet |
| TollThrust | Toll Captain | WorldDefinitions.luau:596-603 | Sound only (GameFeelController.luau:268) | 0 | Radius 14 thrust, deflectable |
| Telegraph for any mob heavy/art | all mobs | AIService.luau:489 publishTelegraph | HUD ThreatMarks + animation; no world effect | 0 | Class "Light" has none at all |
| Death burn-away | all mobs | EnemyDissolve.luau (header) | Fold forward 0.85 s, ash fade 1.3 s, gold Essence wisp, emitter + part + PointLight | 3 | Authored death clips still use the shared burn |
| Spawn / aggro / alert | all mobs | AIService (modes Alert, Engage) | none | 0 | |

## 3. Player combat

Weapons: WeaponSchema.luau (Unarmed :299, Jian :385, Dao :458, Guandao :531), WeaponExpansion.luau (Odachi :27, TwinDaggers :31, ChainScythe :34, WarFan :36, Catalyst :39, PrayerOfTheDefiled :41, CalamityBoneCleaver :44, HeavenPiercingGuandao :47; boss-only IronBullMaul :64-74). Shared VFX for every swing: WeaponTrails ribbon (WeaponTrails.luau:105 draw, :32 beam, 0.15 s fade, default gold, per-weapon colours at :19-20) plus Sanguine slash crescent (SanguineCombat.luau:7, blue or red per combo index, gold for heavy/art) plus hit embers/blood (CombatVfx.burst/blood, GameFeelController.luau:226-233). WeaponTrails colour table keys TwinShadowSai and JadeCatalyst do not match the weapon ids TwinDaggers and Catalyst (verify in Play; those two likely fall back to gold). Arc is clamped to 160 degrees in the crescent, so 360 degree arts draw a partial arc.

| Move | Who | Where defined | VFX today | Q | Notes |
|---|---|---|---|---|---|
| Lights L1-L4: Flicker Jab, Snapping Cross, Temple Hook, Collapsing Palm | Unarmed (fists) | WeaponSchema.luau:313-337 | shared trail + crescent + burst | 2 | Reach 4.5, no hand trail attachments |
| Heavy: Iron Mountain Elbow | Unarmed | WeaponSchema.luau:346 | shared | 2 | |
| Heavy alt: Hanging Palm | Unarmed (monk) | WeaponSchema.luau:374 | shared | 2 | 1.1 s hang, strong tell candidate |
| Running: Flying Knee | Unarmed | WeaponSchema.luau:354 | shared | 2 | |
| Art: Sundering Qi Palm | Unarmed | WeaponSchema.luau:362 | shared; no Effect field | 1 | 35 Qi, hyper armour, unblockable |
| Lights L1-L4: Darting Thrust, Rising Willow Cut, Horizon Sweep, Piercing Heron Lunge | Jian | WeaponSchema.luau:399-423 | shared | 2 | |
| Heavy: Falling Star Thrust | Jian | WeaponSchema.luau:432 | Authored: own trace style (WeaponTrails.luau:30), ThrustEmbers emitter (CombatVfx.thrust :113), whoosh, hitstop 0.04, camera impulse (GameFeelController.luau:24, :99-113) | 3 | Only move with its own contact cue; the model for the rest |
| Running: Swallow Skims Water | Jian | WeaponSchema.luau:440 | shared | 2 | |
| Art: Seven Star Flurry | Jian | WeaponSchema.luau:448 | shared | 1 | |
| Lights L1-L4: Rising Crescent, Descending Crescent, Whirling Butcher Cut, Tiger Tail Cleave | Dao | WeaponSchema.luau:472-496 | shared | 2 | |
| Heavy: Butcher's Moon Arc | Dao | WeaponSchema.luau:505 | shared | 2 | |
| Running: Charging Tiger | Dao | WeaponSchema.luau:513 | shared | 2 | |
| Art: Crimson Gale Massacre | Dao | WeaponSchema.luau:521 | shared | 1 | |
| Lights L1-L3: Crescent Reap, Returning Tide, Heaven-Splitting Cleave | Guandao | WeaponSchema.luau:545-561 | shared | 2 | |
| Heavy: Green Dragon Reaping | Guandao | WeaponSchema.luau:570 | shared | 2 | |
| Running: Charging Dragon Thrust | Guandao | WeaponSchema.luau:578 | shared | 2 | |
| Art: Crescent Moon Cyclone (360) | Guandao | WeaponSchema.luau:586 | shared; 360 arc drawn as 160 | 1 | 50 Qi |
| Lights: Mountain Sweep, Iron Horizon, Earthshatter | Odachi | WeaponExpansion.luau:27 | shared, default gold | 2 | Hyper armour lights |
| Heavy: Ground-Shattering Overhead; Running: Pursuing Cut; Art: Qi Release | Odachi | WeaponExpansion.luau:28-29 | shared; no ground crack on the "shattering" heavy | 1 | Name promises more than the VFX gives |
| Lights: Shadow Fang, Twin Flurry, Rising Talon, Falling Sai | TwinDaggers (Twin Shadow Sai) | WeaponExpansion.luau:31 | shared (purple trail colour unlikely to apply, see note) | 2 | |
| Heavy: Airborne Launch (Effect Launch) | TwinDaggers | WeaponExpansion.luau:33; WeaponEffects.luau:41-49 | server pops target +40 y velocity; no VFX | 0 | |
| Art: Nightfall Flurry; Running: Pursuing Cut | TwinDaggers | WeaponExpansion.luau:33 | shared | 1 | |
| Lights: Reaping Arc, Weighted Crescent, Chain Reversal | ChainScythe | WeaponExpansion.luau:34 | shared; no chain drawn | 2 | |
| Heavy: Distant Snare (Effect Pull) | ChainScythe | WeaponExpansion.luau:35; WeaponEffects.luau:41-49 | LinearVelocity pull (WeaponEffects.luau:11-22), no chain or beam | 0 | A visible chain is the obvious gap |
| Art: Reaper's Orbit (360) | ChainScythe | WeaponExpansion.luau:35 | shared | 1 | |
| Lights: Silken Edge, Gale Turn, Wind-Cutting Finisher | WarFan (Iron Tessen) | WeaponExpansion.luau:36-37 | L1-2 shared; L3 Effect WindSlash = spell beam (see section 4) | 2 | Projectile parry has Sanguine parry only |
| Art: Tempest Ward (WindSlash) | WarFan | WeaponExpansion.luau:38 | SpellVfx generic ring + beam (SpellVfx.luau:100-102) | 2 | Qi cost 1 |
| Lights: Jade Tap, Seal Sweep, Spirit Thrust; Art Resonant Seal | Catalyst (Jade Spell Staff) | WeaponExpansion.luau:39-40 | shared; staff has no glow | 1 | Quick-cast staff |
| Lights: Censer Toll, Black Incense, Funeral Procession | PrayerOfTheDefiled | WeaponExpansion.luau:41-42 | shared | 2 | Posture reflect 0.25 |
| Art: Abbot's Dirge (Aura, 5 pulses) | PrayerOfTheDefiled | WeaponExpansion.luau:43; SpellSchema.luau:33 | SpellVfx ring per pulse (SpellVfx.luau:141); no aura | 1 | Drain, interrupt |
| Lights: Serrated Sweep, Chimera's Bite, Calamity Fall | CalamityBoneCleaver | WeaponExpansion.luau:44 | shared, red trail (WeaponTrails.luau:19) | 2 | |
| Art: Fissure Slam | CalamityBoneCleaver | WeaponExpansion.luau:46; SpellSchema.luau:35 | SpellVfx FissureSlam :137 rupture decals + ring + startup seal/glow | 2 | Caster hops 24 up (WeaponEffects.luau:34) |
| Lights: Ashen Crescent, Storm Coil, Heaven Piercer | HeavenPiercingGuandao | WeaponExpansion.luau:47 | shared, cyan trail (WeaponTrails.luau:19) | 2 | |
| Art: Thunderfall | HeavenPiercingGuandao | WeaponExpansion.luau:48; SpellSchema.luau:37 | SpellVfx thunder beam with Qi.tail, ring, hand light (see Thunderfall in section 4) | 3 | Teleports caster to target |
| Boss maul: Iron Hook, Shield Ram, Anvil Drop, Ox-Yoke Crush, Rampart Rush, Bell-Breaker | IronBullMaul (Bull) | WeaponExpansion.luau:68-74 | shared trail; Bull art-swing has no unique effect | 2 | Only the Bull; heavies have hyper armour |
| Guard / block | all | CombatRules EventKind "Block" (CombatRules.luau:48); GameFeelController.luau:213-216 | 12 ember burst + clash sound; Sanguine metal contact | 2 | Clip Guard / GuardImpact per weapon |
| Deflect / parry (DeflectSpark) | all | CombatRules.luau:47; GameFeelController.luau:208-212 | Burst 25-40 embers + Beam ring (CombatVfx.ring :33, 20 beams, 0.2 s) + wind billboard + ParryBass; Sanguine crimson/cobalt cross + gold ring + 20 particles; hitstop 0.05, FOV +1.2, camera impulse | 3 | The best-built combat cue; no screen frame |
| Guard break | all | CombatRules.luau:49 | Burst 30 + clash; Sanguine heavy contact; hitstop 0.06, FOV +3, impulse 0.5 | 2 | |
| Posture / stance break | all | CombatRules.luau:53 | Burst 30 + sound; hitstop 0.07, FOV -3, impulse 0.55 | 2 | No break shatter, no stagger glow |
| Hit (flesh) | all | CombatRules.luau:50; GameFeelController.luau:224-233 | Blood burst (18) + ground stain decal (CombatSurfaces.stain) + hitstop 0.04 + impulse; Sanguine spark | 2 | Stone/Unarmed/armour uses grey embers |
| Counter hit | all | CombatRules.luau:51 | as Hit; hitstop 0.07, FOV +2.5, weight 0.4; Sanguine heavy spark with forks | 2 | |
| Armored (hyper armour absorbed) | all | CombatRules.luau:52 | grey ember burst 22 + clash | 2 | |
| Deathblow / execution | player vs staggered foe | CombatRules.luau:54; Fighter_Deathblow* clips; GameFeelController.luau:221 | Deathblow sound; hitstop 0.08, FOV -8, impulse 0.9; blood burst; Sanguine heavy spark | 2 | No finisher flash, no ImpactFrame, no slow motion except boss finish shot |
| Signature finisher | player | CharacterService.luau:1096 SignatureFinisher; MasteryEffects.luau:55-72 | 24 gold neon bars flung to 17 studs, camera BossShot 1.1 s, boom sound | 2 | Unlock banner MasteryEffects.luau:52 |
| Whiff | all | CombatRules.luau:816 | whoosh sound only (GameFeelController.luau:206) | 0 | Reach arc code exists (CombatVfx.arc :64) but is not called from GameFeel |
| Hit reactions (light/heavy, 4 directions) | all | FighterAnimations.luau:630 Hitstun clips | animation only | 0 | |
| Staggered / stunned | all | CombatRules StanceBroken | animation only | 0 | |
| Player death (KO) | player | CombatRules.luau:835 KO | Death note UI; Sanguine clears | 0 | |
| Feint (player) | player | CombatRules.luau:1027 | none | 0 | |
| Rally (regain HP) | player | CombatRules.luau:753 | none | 0 | |

## 4. Player abilities (spells, Qi, buffs, heals)

All spells: SpellSchema.luau. Cast flow: MagicService.luau:32 (SpellStartup) and SpellEffects.luau:95 (SpellRelease), :56/:68 (SpellPulse), :39 (SpellHit), :27 (ProjectileParry). Client: SpellController.luau:72 routes showcase spells to SkillShowcase, everything else to SpellVfx.cue (SpellVfx.luau:71). Generic SpellVfx stages: startup = ground ring + hand rune billboard (QiVfx.seal) + hand Highlight + hand PointLight (:79-99); release = ring + Beam with head Trail and smoke (:100-102, QiVfx.tail); pulse = ring (:141); hit = ring (:152). Discipline colours at SpellVfx.luau:13. Sanguine adds a ring or short lightning on each cue (SanguineMagic.luau:11).

| Move | Who | Where defined | VFX today | Q | Notes |
|---|---|---|---|---|---|
| Thunderclap Palm (Cone) | player | SpellSchema.luau:17 | generic startup + release ring + hit ring | 2 | Fast (startup 6), interrupt |
| Heavenly Lightning Spear (Line) | player | SpellSchema.luau:19 | generic + thunder-textured Beam with trail head (:102) | 3 | Speed 160, pierces |
| Dragon's Maw (Cone, burn x3) | player | SpellSchema.luau:21 | generic rings per pulse; no flame | 2 | Burn status has no VFX |
| Ember Cataclysm (Pillars x3) | player | SpellSchema.luau:23 | SorceryPillar fading part 12 high (:148-151) + rings | 2 | Pulse every 0.6 s |
| Blackflame Surge (Cone) | player | SpellSchema.luau:25 | generic | 2 | Ignores guard, void colour |
| Grave Tendrils (Pillars, root 2 s) | player | SpellSchema.luau:27 | 5 bone spikes rise (:142-147) + ring | 2 | Root status has no VFX |
| Jade Aegis (ward) | player | SpellSchema.luau:29 | follower talisman part for 30 s (:117-134) + generic | 2 | Ward hit has no flash |
| Gale Step (teleport + decoy) | player | SpellSchema.luau:31 | ghost clone of limbs fades 2 s (:103-116) + ring | 2 | Teleport itself has no trail |
| Abbot's Dirge (aura, 5 pulses) | player | SpellSchema.luau:33 | ring per pulse | 1 | Also a weapon art |
| Fissure Slam (Line) | player | SpellSchema.luau:35 | rupture decals (:137-140) + rings | 2 | Also a Cleaver art |
| Thunderfall (Impact, teleport) | player | SpellSchema.luau:37 | thunder beam with trail + rings + hand light | 3 | Also a guandao art |
| Wind-Cutting Slash (Line) | player | SpellSchema.luau:39 | beam + ring | 2 | Also WarFan finisher |
| Sutra of Mending (heal, 4 pulses) | player | SpellSchema.luau:44 | SutraShow.luau: 54 jade beads ring, wave per pulse, light on healed allies; no camera/Cinema | 3 | Only heal spell |
| Celestial Supernova | player | SpellSchema.luau:50 | SkillShowcase -> SupernovaShow.luau (planet, vortex, column, rocks, gold sparkles), SupernovaShots camera, ImpactFrame Celestial frames, MangaFx boom/streaks/whiteout, VoidStage, SkillAudio | 4 | Startup 395 ticks; the standard to match |
| Blazing Sun Awakening | player | SpellSchema.luau:53 | BlazingSunShow.luau + SunForms/SolarForms/FlameForms/FireStorm/FireCanvas/InkFrames, SunShots camera, ImpactFrame Fire frames, MangaFx | 4 | Startup 428 ticks |
| Jade-spell hand glow (all casts) | player | SpellVfx.luau:79-99 | Highlight + PointLight eased over MinRamp | 2 | Shared by every non-showcase spell |
| Skill-tree / mastery abilities | player | ProgressionRules.luau; RPGProfile.luau | no VFX hooks found (only SignatureFinisher, section 3) | 0 | Passive stat nodes |
| Buffs (Jade Aegis ward, stances) | player | SpellSchema.luau:29; WeaponSchema Stance field | ward talisman only; weapon stance names have no VFX | 1 | |
| Heal gourd use | player | InputController.luau:38 Heal; WorldService.luau:876 | none (toast on refusal) | 0 | |
| Ultimates | player | none exist beyond the two showcase sorceries | see Supernova, Blazing Sun | 4 | |

## 5. Movement

Movement: MovementController.luau, MovementEffects.luau. Combat dash: CombatRules.luau:1144 tryDash.

| Move | Who | Where defined | VFX today | Q | Notes |
|---|---|---|---|---|---|
| Dash / Roll / Dodge (3 directions) | player and AI | CharacterService.luau:1108; Fighter_DashForward/Left/Right clips | Sanguine afterimage: 8 limb ghosts fade 0.3 s (SanguineGhost.luau:7) | 1 | I-frame window has no read; AI dashes get it too |
| Backstep / Evade | player | CombatRules.luau:62 "Evade"; jian/Fighter_Backstep | none (Evade event is not handled by any VFX) | 0 | |
| Sprint | player | InputMap.luau Sprint | none | 0 | No dust, no speed lines |
| Jump | player | MovementController.luau:100-110 | none | 0 | |
| Double jump | player | MovementController.luau:111-117; MovementEffects.Launch :158 (non-bullet) | 0.4 s waist flip only (2 pi, MovementEffects.luau:187-188); no particles | 0 | The flip is the only effect |
| Landing | player | Footsteps.luau (sound) | footstep sound only; no dust | 0 | |
| Slide | player | MovementController.luau:87-95; MovementEffects.luau:147-154 | foot dust emitter (rate 35) while sliding grounded | 1 | |
| Glide | player | MovementEffects.luau:119-143 | two torso Trails while gliding; camera lean | 1 | Hold jump after double jump; GlideDuration setting |
| Bullet jump (slide into jump) | player | MovementController.luau:102-108; MovementEffects.Launch :158-178 | 18 neon wind streaks, FOV +10, camera impulse, 0.5 s roll | 2 | Best movement effect |
| Wall run / climb / grapple | none | not present in code | n/a | 0 | No such mechanics exist yet |
| Travel / portal / altar travel | player | OverworldService.luau:444, SanctuaryService.luau:333/349 PortalTransit; WorldService.luau:964 | screen fade + banner (InterfaceController.luau:1343) | 0 | |
| Lift, mist/ravine return, sanctuary catch | player | LiftService; CampaignBounds.luau:44; MonasteryBounds.luau:63; SanctuaryService.luau:379 | toasts only | 0 | |
| Enemy gap closers | bosses | BossRoster.luau motions, BossMotion.luau | none | 0 | See section 1 |

## 6. Feedback and world

| Move | Who | Where defined | VFX today | Q | Notes |
|---|---|---|---|---|---|
| Level up | player | WorldService.luau:906 LevelUp | toast "X deepens" (InterfaceController.luau:1260) | 0 | At the altar only |
| Essence gain on kill | player | EnemyDissolve.luau | gold wisp rises from corpse | 2 | Part of the 3-quality death burn |
| Essence lost / reclaimed | player | WorldService.luau:742/768 | death note, toast | 0 | |
| Material pickup | player | LootService.luau:68; WorldService.luau:439 MaterialFound | toast (InterfaceController.luau:1364) | 0 | |
| Weapon reinforced | player | ForgeService.luau:33 | anvil sound (GameFeelController.luau:278) + banner | 0 | |
| Altar rest / bonfire | player | WorldService.luau:848; SanctuaryBonfire.luau:37 | banner + rest clip; static fire emitter and light on the bonfire | 1 | No kindle burst |
| Gourd refilled | player | WorldService.luau:2002 | toast | 0 | |
| Fog gate sealed / route opened | player | WorldService.luau:1277; RouteGates.luau:66 | banner or toast | 0 | |
| Miniboss reward, signature unlocked | player | WorldService.luau:1498/441 | banner | 0 | |
| Objective complete / waypoint | player | ObjectiveController.luau; WaypointMarker.luau | gold diamond GUI + distance | 0 | UI, not VFX |
| Bleed proc | any | CombatRules.luau:1624 BleedProc | damage popup + blood burst (GameFeelController.luau:185-233) | 1 | No bleed DoT effect |
| Burn (spell DoT) | any | SpellEffects.luau:35; CombatRules.luau:930 | none | 0 | Stacks up to 5 |
| Root | any | SpellEffects.luau:34 RootUntil attribute | none | 0 | |
| Stun / hitstun | any | FighterAnimations.luau:630 | animation only | 0 | |
| Injury tiers (head/torso/limbs) | player | CombatRules.luau:783 InjuryTier; CombatFeedback.luau:33-37 | screen blur, red vignette, FOV clamp, camera sway | 2 | Not a hit effect; a state effect |
| Stamina break, Rally | any | CombatRules.luau:672/753 | none | 0 | |
| Damage numbers | any | CombatCallouts.luau (POPUP_TIME 0.85 s) | UI text popups, 16 max | 1 | HUD, not world VFX |
| Boss HUD intro/phase banners | player | InterfaceController.luau:1274-1294 | UI banners | 0 | |
| Ambient (not move VFX) | world | MonasteryFx.luau (mist, leaves, embers, lanterns), ArenaAsh.luau, WeatherController.luau, SanctuaryBonfire.luau, ShenLakeController.luau | emitters | 2 | Leave alone unless the pass includes atmosphere |

## Shared VFX building blocks that already exist

| Module | What it does |
|---|---|
| src/client/Controllers/SkillKit.luau | Trove-based builders: part, ring, shockwave, emitter, light, hands/head attachments, tween. Everything cleans up in one call. |
| src/client/Controllers/SkillFx.luau | sigil, beam, branching lightning, ground cracks, rays, flash, converging motes, burst. |
| src/client/Controllers/SkillCinema.luau | Caster-only camera director: blends into authored shots, trauma shake, dutch angle. |
| src/client/Controllers/ImpactFrame.luau | Screen colour grades (flash and mood tiers with luminance caps), 2D anime impact frames with the caster silhouette (Fire, Celestial palettes plus negatives), Screen.pulse, settle, reserve. |
| src/client/Controllers/MangaFx.luau | 2D beats: ground ink band, "BOOM" bubble, swoop streaks, full-screen colour dissolve. |
| src/client/Controllers/InkFrames.luau, NovaInk.luau | Ink splatter and shard overlays. |
| src/client/Controllers/BillboardFx.luau, BillboardShapes.luau | Camera-facing rings, 4-point sparkles, starbursts, spinning crescents drawn as BillboardGui. |
| src/client/Controllers/VoidStage.luau | Caster silhouette (Highlight), neon void backdrop and key light for cinematics. |
| src/client/Controllers/SkillShowcase.luau | Routes spell cues to show timelines (SHOWS table at :16); add a new show by registering it here. |
| src/client/Controllers/SkillAudio.luau | Sound score slots for showcase spells. |
| src/client/Controllers/CombatVfx.luau | Impact carriers with budget: ring (Beam), reach arc, ember/blood burst, jian thrust embers, shard physics, blood stain and rupture decals. |
| src/client/Controllers/CombatSurfaces.luau | Ground-aware stain and rupture decals. |
| src/client/Controllers/QiVfx.luau | Hand rune seal billboard, Beam head trail (Trail + smoke emitter), rupture. |
| src/client/Controllers/WeaponTrails.luau | Server-truth swing ribbon from baked blade paths (StrikeTrajectories); per-weapon colour and per-move style table. |
| src/client/Controllers/SkinWeaponFx.luau | Blade Trail + embers + smoke + flame + PointLight on skinned weapons; add a LOOKS entry per boss weapon. |
| src/client/Controllers/Sanguine*.luau | Existing layered presentation set: Runtime (budgeted groups, 192 parts), Geometry (line, pulse, ring, lightning, forks), Combat, Magic, Ghost. Easiest place to add per-move motifs. |
| src/client/Controllers/BossEffects.luau | Generic telegraph ring, lane, charge lane, disc, phase cover shell; entry point for new boss cues. |
| src/client/Controllers/WuEffects.luau, WyrmEffects.luau, ShenPresentation.luau | Per-boss show modules with bounded part counts (Wu plan/cost tables :76; Shen density tiers). Copy their group/animate pattern for Baize, Titan, Twins. |
| src/client/Controllers/GameFeelController.luau, CombatFeedback.luau | Hit-stop (PlaybackScale), camera impulse + FOV punch tables (CombatFeedback.luau:11-37), contact cue table (GameFeelController.luau:26). |
| src/client/Controllers/EnemyDissolve.luau | Enemy death burn-away with essence wisp. |
| src/shared/EffectsPreference.luau | Reduced-effects, motion and flash switches; flash(), motion(), MinRamp and luminance caps. Every new effect must route through it. |
| src/shared/EffectEasing.luau | Effekseer start/end speed cubic easing for particle envelopes. |
| src/shared/SfxCues.luau | Footstep and combat cue rules (Deathblow key, threat-mark sound gap). |
| src/shared/PresentationAssets.luau | Texture and audio ids and effect budgets (Limits.Bursts, Shards, TrailActors). |
| src/shared/StrikeTrajectories.luau | Baked blade tip paths per clip; the data a better trail or slash mesh should follow. |
