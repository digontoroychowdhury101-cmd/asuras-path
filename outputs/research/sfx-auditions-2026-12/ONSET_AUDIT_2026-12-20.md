# Onset audit of live attack one-shots (20 Dec 2026)

Read-only audit. Nothing was trimmed, re-encoded or uploaded. A trim means a re-upload, which needs the creator's yes.

- **Live attack key:** a key in `src/shared/PresentationAssets.luau` with an rbxassetid that is a swing, hit, block or parry, impact, boss attack, whoosh, telegraph or break. Loops, ambience, music, stingers, voices, footsteps, movement and blink sounds are left out. Keys that share one id (the `GuardBreak_*` aliases, `Swing_CalamityBoneCleaver`, `Swing_HeavenPiercingGuandao`) are one row.
- **Onset and peak:** the house measurement (SFX_AUDITIONS section 38, the 19 Dec onset rule): onset is the first sample at 25 % of max |x| (all channels); peak is the argmax of |x|. Both are from the file's first sample. `process_auditions.py` also has a -40 dB onset, but it is measured in the raw take before its cut, so the -40 dB onset of the file is given for the trim rows too.
- **LUFS:** integrated, ffmpeg `ebur128` (pyloudnorm is not installed). It does not read clips under 0.4 s. **Peak dBFS** is sample peak.
- **Recorded:** a file-relative onset/peak already exists (groupb20 `metrics.json`, or the SFX_AUDITIONS tables in sections 36 and 37). The `metrics.json` of the other sets holds `cut.onset_ms` from the raw take, not the uploaded file, and no peak, so those keys were measured now.
- **Source match:** by ledger sha256 where the ledger has one. The Godot/Superpowers (`assets/github/...`) and Shen (`assets/build/shen_audio/`) files are matched by key name only: their ledgers carry no hash or path.

## 1. Live attack sounds

| Key | Asset id | Source file | Onset ms | Peak ms | Length s | Peak dBFS | LUFS | Measured now / recorded where |
|---|---|---|---|---|---|---|---|---|
| GithubLightImpact | 84168306022631 | `assets/github/ready/GithubLightImpact.wav` | 32.4 | 33.4 | 0.97 | -6.0 | -31.0 | measured now (key-name match) |
| GithubHeavyImpact | 75064735099891 | `assets/github/ready/GithubHeavyImpact.wav` | 2.0 | 172.9 | 1.05 | -6.0 | -19.0 | measured now (key-name match) |
| GithubWhooshLight | 110795098552792 | `assets/github/superpowers/ready/GithubWhooshLight.wav` | 15.6 | 28.4 | 0.21 | -6.0 | n/a (<0.4 s) | measured now (key-name match) |
| GithubWhooshHeavy | 128390103310574 | `assets/github/superpowers/ready/GithubWhooshHeavy.wav` | 74.8 | 106.0 | 0.34 | -6.0 | n/a (<0.4 s) | measured now (key-name match) |
| GithubSwordHeavy | 134923760317969 | `assets/github/superpowers/ready/GithubSwordHeavy.wav` | 45.5 | 100.7 | 0.34 | -6.0 | n/a (<0.4 s) | measured now (key-name match) |
| GithubSwordLight | 90713694021705 | `assets/github/superpowers/ready/GithubSwordLight.wav` | 127.4 | 176.6 | 1.36 | -6.0 | -22.2 | measured now (key-name match) |
| ShenAirTear | 99024352933650 | `assets/build/shen_audio/ShenAirTear.wav` | 574.8 | 1095.8 | 1.15 | -3.0 | -18.3 | measured now (key-name match) |
| ShenBeadLaunch | 137249132163870 | `assets/build/shen_audio/ShenBeadLaunch.wav` | 2.0 | 18.4 | 0.45 | -3.0 | -18.4 | measured now (key-name match) |
| ShenBronzeContact | 86716304278496 | `assets/build/shen_audio/ShenBronzeContact.wav` | 0.8 | 4.4 | 0.85 | -3.0 | -21.5 | measured now (key-name match) |
| ShenLandImpact | 88151905530507 | `assets/build/shen_audio/ShenLandImpact.wav` | 1.5 | 4.0 | 1.80 | -3.0 | -26.2 | measured now (key-name match) |
| ShenLowSweep | 95100296507983 | `assets/build/shen_audio/ShenLowSweep.wav` | 115.2 | 217.6 | 0.55 | -3.0 | -16.1 | measured now (key-name match) |
| ShenScrape | 72889003724215 | `assets/build/shen_audio/ShenScrape.wav` | 43.8 | 111.9 | 0.85 | -3.0 | -15.8 | measured now (key-name match) |
| ShenSteelAir | 112456288497359 | `assets/build/shen_audio/ShenSteelAir.wav` | 71.5 | 196.8 | 0.34 | -3.0 | n/a (<0.4 s) | measured now (key-name match) |
| BladeClash | 73188102636175 | `outputs/research/asuras-path-development/audio/normalised/sfx/blade_clash.mp3` | 25.1 | 26.3 | 1.51 | -3.8 | -19.0 | measured now |
| Deflect | 86842949803985 | `outputs/research/asuras-path-development/audio/normalised/sfx/deflect.mp3` | 126.7 | 188.9 | 1.23 | -5.1 | -18.2 | measured now |
| HeavyImpactArmour | 125569388428401 | `outputs/research/asuras-path-development/audio/normalised/sfx/heavy_impact_armour.mp3` | 62.7 | 189.8 | 1.51 | -6.1 | -18.0 | measured now |
| StanceBreak | 100901454652715 | `outputs/research/asuras-path-development/audio/normalised/sfx/stance_break.mp3` | 25.3 | 182.7 | 2.04 | -4.7 | -18.2 | measured now |
| Deathblow | 128601330262161 | `outputs/research/sfx-auditions-2026-12/auditions/deathblow_c.ogg` | 32.5 | 230.6 | 1.47 | -3.4 | -18.2 | measured now |
| TelegraphDeflect | 125898685756737 | `outputs/research/sfx-auditions-2026-12/auditions/tele_deflect_a.ogg` | 0.6 | 41.4 | 0.98 | -3.6 | -19.6 | measured now |
| Skarn_WingSweepWhoosh | 129394466913284 | `outputs/research/sfx-auditions-2026-12/auditions/skarn2/Skarn_WingSweepWhoosh_a_phone.ogg` | 22.6 | 112.1 | 0.71 | -3.2 | -20.4 | measured now |
| Swing_VenerableBaize_MeteorPounce | 101423138854409 | `outputs/research/sfx-auditions-2026-12/auditions/dec19drust/Drust_MeteorPounce_a.ogg` | 29.0 | 647.0 | 1.22 |  |  | SFX_AUDITIONS.md section 36 |
| Swing_VenerableBaize_FeralClaws | 96296948195883 | `outputs/research/sfx-auditions-2026-12/auditions/dec19drust/Drust_FeralClawsOne_a_trim.ogg` | 21.0 | 169.0 | 0.41 |  |  | SFX_AUDITIONS.md section 36 (trim) |
| Swing_VenerableBaize_RidgeMaw | 110619763184629 | `outputs/research/sfx-auditions-2026-12/auditions/dec19drust/Drust_RidgeMaw_a.ogg` | 28.0 | 147.0 | 0.94 |  |  | SFX_AUDITIONS.md section 36 |
| Skarn_BoltStrike | 118518405704228 | `outputs/research/sfx-auditions-2026-12/auditions/skarnfx/Skarn_BoltStrike_b.ogg` | 23.7 | 122.4 | 2.14 | -8.7 | -24.2 | measured now |
| Skarn_GroundImpact | 96399514653831 | `outputs/research/sfx-auditions-2026-12/auditions/skarnfx/Skarn_GroundImpact_a.ogg` | 40.4 | 71.8 | 0.96 | -8.2 | -24.0 | measured now |
| Cairn_BoulderBurst | 108775058670144 | `outputs/research/sfx-auditions-2026-12/auditions/groupb20/Cairn_BoulderBurst_c.ogg` | 14.0 | 41.0 | 1.62 | -3.3 | -23.7 | auditions/groupb20/metrics.json |
| Cairn_HammerBite | 103886835792031 | `outputs/research/sfx-auditions-2026-12/auditions/groupb20/Cairn_HammerBite_b.ogg` | 26.0 | 31.0 | 2.07 | -3.1 | -22.5 | auditions/groupb20/metrics.json |
| Cairn_RipHeave | 96728780944894 | `outputs/research/sfx-auditions-2026-12/auditions/groupb20/Cairn_RipHeave_b.ogg` | 9.0 | 51.0 | 1.84 | -6.2 | -24.5 | auditions/groupb20/metrics.json |
| Cairn_RockGrow | 95232452892270 | `outputs/research/sfx-auditions-2026-12/auditions/groupb20/Cairn_RockGrow_a.ogg` | 239.0 | 720.0 | 1.44 | -8.8 | -24.0 | auditions/groupb20/metrics.json |
| Swing_Unarmed | 115420092686081 | `outputs/research/sfx-auditions-2026-12/auditions/swings/Swing_Unarmed_b.ogg` | 95.0 | 101.5 | 0.55 | -3.2 | -24.7 | measured now |
| Swing_Jian | 92648432885997 | `outputs/research/sfx-auditions-2026-12/auditions/swipes/SwipeWhooshLight_pick.ogg` | 48.3 | 97.3 | 0.47 | -4.7 | -17.3 | measured now |
| Swing_Dao | 81957573210662 | `outputs/research/sfx-auditions-2026-12/auditions/swings/Swing_Dao_b.ogg` | 53.2 | 142.4 | 0.55 | -6.0 | -18.2 | measured now |
| Swing_Guandao = Swing_HeavenPiercingGuandao | 124946293459473 | `outputs/research/sfx-auditions-2026-12/auditions/swipes/SwipeWhooshHeavy_pick.ogg` | 41.2 | 89.7 | 0.55 | -2.8 | -17.2 | measured now |
| Swing_Odachi = Swing_CalamityBoneCleaver | 73959971437834 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Swing_Odachi_e.ogg` | 29.9 | 54.2 | 0.26 | -3.0 | n/a (<0.4 s) | measured now |
| Swing_TwinDaggers | 119174462037252 | `outputs/research/sfx-auditions-2026-12/auditions/swings/Swing_TwinDaggers_c.ogg` | 82.8 | 98.1 | 0.44 | -3.8 | -22.5 | measured now |
| Swing_ChainScythe | 83336534539607 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Swing_ChainScythe_d.ogg` | 143.5 | 246.4 | 0.50 | -3.1 | -18.1 | measured now |
| Swing_WarFan | 116746534551730 | `outputs/research/sfx-auditions-2026-12/auditions/swings/Swing_WarFan_b.ogg` | 43.2 | 106.9 | 0.55 | -2.9 | -18.9 | measured now |
| Swing_Catalyst | 126902673225177 | `outputs/research/sfx-auditions-2026-12/auditions/swings/Swing_Catalyst_c.ogg` | 25.6 | 108.6 | 0.55 | -3.3 | -18.7 | measured now |
| Swing_PrayerOfTheDefiled | 77435502167545 | `outputs/research/sfx-auditions-2026-12/auditions/swings/Swing_Censer_a.ogg` | 51.5 | 97.2 | 0.55 | -2.8 | -21.0 | measured now |
| GuardBreakShatter (+28 GuardBreak_* aliases) | 124353211336715 | `outputs/research/sfx-auditions-2026-12/auditions/actions/GuardBreak_c.ogg` | 30.9 | 136.2 | 0.87 | -4.9 | -18.2 | measured now |
| Hit_Unarmed | 77966556000519 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_Unarmed_a.ogg` | 0.4 | 31.5 | 0.55 | -3.1 | -26.6 | measured now |
| Hit_Unarmed_Heavy | 121267215231649 | `outputs/research/sfx-auditions-2026-12/auditions/dec19hit/Hit_Unarmed_Heavy_c.ogg` | 0.0 | 1.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Block_Unarmed | 96101672651593 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Block_Unarmed_b.ogg` | 3.0 | 4.0 | 0.33 | -3.7 | n/a (<0.4 s) | measured now |
| Hit_Jian | 119610002957909 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Hit_Jian_a.ogg` | 1.0 | 12.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_Jian_Heavy | 88159522763815 | `outputs/research/sfx-auditions-2026-12/auditions/dec19hit/Hit_Jian_Heavy_b.ogg` | 13.0 | 36.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Block_Jian | 131196534426734 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Block_Jian_c.ogg` | 0.4 | 0.9 | 0.60 | -3.1 | -20.2 | measured now |
| Hit_Dao | 101417118576496 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Hit_Dao_b.ogg` | 2.0 | 12.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_Dao_Heavy | 120468197086514 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_Dao_Heavy_b.ogg` | 1.0 | 61.8 | 0.88 | -3.4 | -21.0 | measured now |
| Block_Dao | 136230725962260 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Block_Dao_c.ogg` | 2.0 | 12.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_Guandao | 100420658087533 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Hit_Guandao_c.ogg` | 2.0 | 70.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_Guandao_Heavy | 83776528754720 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_Guandao_Heavy_f.ogg` | 3.0 | 12.0 | 0.63 | -3.7 | -20.5 | measured now |
| Block_Guandao | 105483076341287 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Block_Guandao_a.ogg` | 0.6 | 7.3 | 0.60 | -3.3 | -26.7 | measured now |
| Hit_Odachi | 70410962932289 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Hit_Odachi_a.ogg` | 1.0 | 12.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_Odachi_Heavy | 112641780059398 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Hit_Odachi_Heavy_a.ogg` | 2.0 | 12.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Block_Odachi | 85148626983501 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Block_Odachi_f.ogg` | 3.0 | 15.2 | 0.60 | -3.0 | -19.4 | measured now |
| Hit_TwinDaggers | 77634546057229 | `outputs/research/sfx-auditions-2026-12/auditions/dec19hit/Hit_TwinDaggers_c.ogg` | 1.0 | 5.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_TwinDaggers_Heavy | 72919982490621 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Hit_TwinDaggers_Heavy_b.ogg` | 1.0 | 49.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Block_TwinDaggers | 133774374428041 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Block_TwinDaggers_a.ogg` | 3.0 | 3.6 | 0.39 | -3.9 | n/a (<0.4 s) | measured now |
| Hit_ChainScythe | 131826344744777 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Hit_ChainScythe_b.ogg` | 2.0 | 40.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_ChainScythe_Heavy | 120177589397754 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Hit_ChainScythe_Heavy_a.ogg` | 1.0 | 35.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Block_ChainScythe | 104137824823164 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Block_ChainScythe_a.ogg` | 2.0 | 12.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_WarFan | 87489754332304 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_WarFan_b.ogg` | 3.0 | 34.6 | 0.44 | -3.8 | -18.9 | measured now |
| Hit_WarFan_Heavy | 119938460148849 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_WarFan_Heavy_b.ogg` | 0.8 | 4.5 | 0.71 | -3.0 | -25.6 | measured now |
| Block_WarFan | 102241361811075 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Block_WarFan_b.ogg` | 3.0 | 12.9 | 0.55 | -3.6 | -21.0 | measured now |
| Hit_Catalyst | 127608282166907 | `outputs/research/sfx-auditions-2026-12/auditions/dec19hit/Hit_Catalyst_a.ogg` | 0.0 | 4.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_Catalyst_Heavy | 100481814353511 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_Catalyst_Heavy_a.ogg` | 3.0 | 16.9 | 0.71 | -2.9 | -21.4 | measured now |
| Block_Catalyst | 81245032355619 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Block_Catalyst_a.ogg` | 3.0 | 4.3 | 0.46 | -3.6 | -24.2 | measured now |
| Hit_PrayerOfTheDefiled | 90093114623156 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Hit_PrayerOfTheDefiled_a.ogg` | 2.0 | 12.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_PrayerOfTheDefiled_Heavy | 109064052387869 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_PrayerOfTheDefiled_Heavy_f.ogg` | 7.9 | 15.2 | 0.72 | -3.1 | -21.0 | measured now |
| Block_PrayerOfTheDefiled | 118736900880463 | `outputs/research/sfx-auditions-2026-12/auditions/dec19late/Block_PrayerOfTheDefiled_b.ogg` | 1.0 | 12.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Hit_CalamityBoneCleaver | 74979156476000 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_CalamityBoneCleaver_b.ogg` | 2.9 | 3.7 | 0.52 | -4.2 | -26.0 | measured now |
| Hit_CalamityBoneCleaver_Heavy | 94605457156457 | `outputs/research/sfx-auditions-2026-12/auditions/dec19hit/Hit_CalamityBoneCleaver_Heavy_c.ogg` | 1.0 | 6.0 |  |  |  | SFX_AUDITIONS.md section 37 |
| Block_CalamityBoneCleaver | 84014687011149 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Block_CalamityBoneCleaver_a.ogg` | 3.0 | 35.0 | 0.51 | -2.6 | -20.0 | measured now |
| Hit_HeavenPiercingGuandao | 133250176761845 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_HeavenPiercingGuandao_f.ogg` | 4.5 | 50.3 | 0.45 | -4.5 | -19.9 | measured now |
| Hit_HeavenPiercingGuandao_Heavy | 112043719432121 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Hit_HeavenPiercingGuandao_Heavy_a.ogg` | 0.4 | 28.8 | 0.70 | -3.1 | -20.6 | measured now |
| Block_HeavenPiercingGuandao | 96557013608168 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Block_HeavenPiercingGuandao_e.ogg` | 3.0 | 9.2 | 0.49 | -3.8 | -23.6 | measured now |
| Swing_MidnightScythe | 118301392508005 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Swing_MidnightScythe_b.ogg` | 193.7 | 331.5 | 0.88 | -4.2 | -18.1 | measured now |
| Swing_MidnightScythe_Heavy | 96616615416729 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Swing_MidnightScythe_Heavy_b.ogg` | 73.4 | 208.0 | 1.33 | -4.1 | -18.0 | measured now |
| Swing_MidnightScythe_WeaponArt | 135204073175532 | `outputs/research/sfx-auditions-2026-12/auditions/dec17/final/Swing_MidnightScythe_WeaponArt_a.ogg` | 154.7 | 1335.2 | 2.04 | -3.1 | -18.2 | measured now |

## 2. Trim list

### Onset over 50 ms (16)

Suggested cut: 15 ms before the 25 % onset, so the new file's onset lands near 15 ms. "Level at cut" is the 2 ms envelope there against the file's peak. Above about -30 dB the cut lands mid-swell: use a 40-80 ms fade-in, or cut earlier at a quieter point (the Intro_Shen lesson, section 38). Below that, an 8 ms fade-in is enough.

| Key | Onset ms (-40 dB onset) | Peak ms | Suggested cut | Level at cut | Note |
|---|---|---|---|---|---|
| ShenAirTear | 574.8 (134.7) | 1095.8 | 560 ms | -16.6 dB | A 1.15 s tear that swells; check whether Shen's clip times it to the swell before trimming |
| Cairn_RockGrow | 239.0 | 720.0 |  |  | Exempt: growth from the RockGrow1 marker, not an impact (section 38) |
| Swing_MidnightScythe | 193.7 (0.7) | 331.5 | 179 ms | -13.6 dB | mid-swell: long fade-in |
| Swing_MidnightScythe_WeaponArt | 154.7 (2.3) | 1335.2 | 140 ms | -20.7 dB | mid-swell: long fade-in |
| Swing_ChainScythe | 143.5 (4.0) | 246.4 | 128 ms | -20.9 dB | mid-swell: long fade-in |
| GithubSwordLight | 127.4 (1.6) | 176.6 | 112 ms | -17.3 dB | mid-swell: long fade-in |
| Deflect | 126.7 (25.0) | 188.9 | 112 ms | -17.4 dB | mid-swell: long fade-in |
| ShenLowSweep | 115.2 (34.6) | 217.6 | 100 ms | -21.0 dB | mid-swell: long fade-in |
| Swing_Unarmed | 95.0 (49.3) | 101.5 | 80 ms | -18.6 dB | mid-swell: long fade-in |
| Swing_TwinDaggers | 82.8 (28.6) | 98.1 | 68 ms | -18.1 dB | mid-swell: long fade-in |
| GithubWhooshHeavy | 74.8 (3.3) | 106.0 | 60 ms | -19.2 dB | mid-swell: long fade-in |
| Swing_MidnightScythe_Heavy | 73.4 (5.4) | 208.0 | 58 ms | -24.3 dB | mid-swell: long fade-in |
| ShenSteelAir | 71.5 (24.0) | 196.8 | 56 ms | -17.5 dB | mid-swell: long fade-in |
| HeavyImpactArmour | 62.7 (37.8) | 189.8 | 48 ms | -21.4 dB | mid-swell: long fade-in |
| Swing_Dao | 53.2 (1.5) | 142.4 | 38 ms | -12.3 dB | mid-swell: long fade-in |
| Swing_PrayerOfTheDefiled | 51.5 (2.4) | 97.2 | 36 ms | -15.3 dB | mid-swell: long fade-in |

### Slow to peak, over 150 ms (16)

A trim at the onset does not fix these: the loudest point sits late in the sound. The fix is a retake or a cut into the swell, judged by ear.

| Key | Onset ms | Peak ms | Note |
|---|---|---|---|
| Swing_MidnightScythe_WeaponArt | 154.7 | 1335.2 | also on the onset list |
| ShenAirTear | 574.8 | 1095.8 | A 1.15 s tear that swells; check whether Shen's clip times it to the swell before trimming |
| Cairn_RockGrow | 239.0 | 720.0 | Exempt: growth from the RockGrow1 marker, not an impact (section 38) |
| Swing_VenerableBaize_MeteorPounce | 29.0 | 647.0 | Recorded (section 36): padded thud first, the frost burst after it is louder |
| Swing_MidnightScythe | 193.7 | 331.5 | also on the onset list |
| Swing_ChainScythe | 143.5 | 246.4 | also on the onset list |
| Deathblow | 32.5 | 230.6 |  |
| ShenLowSweep | 115.2 | 217.6 | also on the onset list |
| Swing_MidnightScythe_Heavy | 73.4 | 208.0 | also on the onset list |
| ShenSteelAir | 71.5 | 196.8 | also on the onset list |
| HeavyImpactArmour | 62.7 | 189.8 | also on the onset list |
| Deflect | 126.7 | 188.9 | also on the onset list |
| StanceBreak | 25.3 | 182.7 |  |
| GithubSwordLight | 127.4 | 176.6 | also on the onset list |
| GithubHeavyImpact | 2.0 | 172.9 |  |
| Swing_VenerableBaize_FeralClaws | 21.0 | 169.0 |  |

## 3. Source file not found

| Key | Asset id | Ledger says |
|---|---|---|
| Clash | 112256493525265 | `assets/build/phase5_import/audio/Clash.wav` (PHASE5_IMPORT_QUEUE.json); the file is not in the checkout |
| ParryBass | 132244224106707 | `assets/build/phase5_import/audio/ParryBass.wav` (PHASE5_IMPORT_QUEUE.json); the file is not in the checkout |
| Flesh | 135539914951495 | `assets/build/phase5_import/audio/Flesh.wav` (PHASE5_IMPORT_QUEUE.json); the file is not in the checkout |
| Blunt | 96420173928383 | `assets/build/phase5_import/audio/Blunt.wav` (PHASE5_IMPORT_QUEUE.json); the file is not in the checkout |
| Stone | 99727362444008 | `assets/build/phase5_import/audio/Stone.wav` (PHASE5_IMPORT_QUEUE.json); the file is not in the checkout |
