# Combat cue names (12 Dec 2026)

Every combat action now fires a named cue of its own. elevenlabs-sfx builds sounds to these names and styl-vfx builds effects to them. The full audit of what plays today is in [CUE_INVENTORY_agy.md](CUE_INVENTORY_agy.md), written by agy and spot-checked.

## How a name is used

- **Format.** A name is `<Action>_<Actor>_<Move>` or `<Action>_<Actor>`.
  - Actor is a player's weapon key, `Player` for the player's own body, or an enemy's Definition.
  - Move is the strike's kind: `Light`, `Heavy`, `RunningAttack` or `WeaponArt`.
- **Order tried.** GameFeel tries the move name first, then the actor name. The first one that exists plays.
- **Sound.** Add an id under the name in `PresentationAssets.Audio`. It then plays in place of the stock sound, at the stock gain and at the same moment.
- **Effect.** Call `CombatCueNames.register(name, fn)` from a client effect module. The handler gets `{ Kind, Point, Direction, Source, Target }`, where Source and Target are models. It replaces the stock effect. If the handler errors, the stock effect plays.
- **No name defined.** Today's cue plays, unchanged. Nothing goes silent and no timing moves.

Code: `src/shared/CombatCueNames.luau`, `src/client/Controllers/GameFeelController.luau`. Tests: `tools/test_slice_audio_hooks.luau`, the "Named per-action cues" section.

## Actions

| Action | Fires when | Named after | Stock today (the fallback) |
| :--- | :--- | :--- | :--- |
| `Swing` | a nearby strike's active window opens | attacker, with move | none (only the Jian heavy has its own release whoosh) |
| `Whiff` | the window closed touching no one | attacker, with move | `GithubWhooshHeavy`, or `GithubWhooshLight` when unarmed. Skipped when a named Swing already sounded |
| `Hit` | Hit, CounterHit or Armored lands | attacker, with move | `Flesh` + blood; `HeavyImpactArmour` on heavies and armour; `GithubLightImpact` + dust when unarmed |
| `Deathblow` | the finisher lands | attacker | the `Deathblow` slice |
| `Block` | a guard takes the strike | defender | `BladeClash` + embers |
| `Deflect` | a timed guard turns it | defender | `Deflect` + `ParryBass`, gold burst and ring |
| `GuardBreak` | the guard breaks | defender | `BladeClash` + embers |
| `StanceBreak` | the stance breaks | defender | `StanceBreak` + embers |
| `Hurt` | an enemy takes damage | the struck enemy | none (bosses also speak through BossVoiceCues) |
| `Death` | an enemy is knocked out | the enemy | `EnemyDefeat`. The dissolve plays either way |
| `Dodge` | a strike meets the dodger's invulnerable frames | the dodger (`Player` or enemy) | none (the dash trail is MovementEffects) |

## Actors

- **Player weapons (12):** Unarmed, Jian, Dao, Guandao, Odachi, TwinDaggers, ChainScythe, WarFan, Catalyst, PrayerOfTheDefiled, CalamityBoneCleaver, HeavenPiercingGuandao.
- **Enemies on the map (10):** CorruptWanderingMonk, CursedSwordsman, GraveRobberDigger, SaltRoadBandit, StairDeserter, SparringPhantom, HollowBellWarden, GraveRobberCaptain, TollCaptain, DeserterQuartermaster.
- **Bosses (6 definitions):** GrandmasterShen, VenerableBaize, SlumberingTitan, SovereignWu, TwinSentinels, AzureWyrm.
  - Both twins carry `TwinSentinels`, so they share names. Their own attack layers stay in TwinsPresentationData.
  - Boss specials keep their own presenters (ShenPresentation, WyrmSounds, BossEffects). This hook covers their melee strikes, contacts, hurt and death.

Examples: `Swing_Jian_Light`, `Hit_GraveRobberCaptain_Heavy`, `Hit_SaltRoadBandit`, `Hurt_GraveRobberDigger`, `Death_GraveRobberCaptain`, `Block_Dao`, `Deflect_Guandao`, `Deathblow_Odachi`, `Dodge_Player`, `Hurt_VenerableBaize`.

## Where the creator hears one generic cue today (agy's audit, section 5)

1. A swing that connects plays no whoosh, for 11 of 12 weapons and every ordinary enemy.
2. Every armed miss shares one whoosh.
3. Light hits share `Flesh` for 10 of 12 weapons. Heavies and armour share `HeavyImpactArmour`.
4. Block, deflect, the two breaks and the deathblow sound the same for every weapon.
5. A dodge has no sound.
6. Ordinary enemies have no hurt sound, and boss hurt voices have no ids yet.
7. Every enemy death shares `EnemyDefeat` and one dissolve.

Footsteps are not part of this hook. The player's steps already pick a sound by ground material (`SfxCues.Step`: snow, stone, else the Roblox default on grass, wood, mud and sand). Enemies on the R15 rig step through the same path. Boss feet use `SfxCues.BossStep`, which covers Cairn and Drust; the other bosses have none. A step sound for grass, mud and wood is one new row in `SfxCues.StepRegions`, owned by elevenlabs-sfx.
