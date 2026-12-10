# Boss voices and sound identities: audit and plan (10 Dec 2026)

**What the creator asked for (10 Dec):** "All bosses should have unique animations as well as their own sfx and voices, which should be taken from the lore research as each boss should have their own lore and story and voice that matches."

**Where the direction comes from:** the per-boss sheets in `docs/canon/BOSS_SHEETS.md` (boss-storytelling, a686e8f1). Section 2 of each sheet sets the voice, section 3 the candidate lines, and section 4 the boss's own sounds. canon-world owns the final wording.

**Who owns what:** elevenlabs-sfx makes the audition files. Nothing uploads without the creator's yes for that batch.

## 1. What each boss has today

Read from `src/shared/PresentationAssets.luau`, `ShenPresentationData.luau`, `TwinsPresentationData.luau`, `GameFeelController.luau` and `BossMusic.luau` at 3f1483a2.

| Boss (id) | Voice lines | Its own SFX | Shared or stock sounds it plays |
|---|---|---|---|
| Anselm, the Host (`GrandmasterShen`) | None. Wordless growls and a roar only (`ShenGrowlExhale`, `ShenFalter`, `ShenRoar`). | 17 `Shen*` keys (6 Nov, `build_shen_audio.py`), in 20 cue slots in `ShenPresentationData`: beads, bronze, breath, cloth, roar and so on. | Every slot has a stock fallback (`GithubMonsterGrowl`, `GithubWhoosh*`, `NovaVoid`, `Wind`, `Bell`). The player's Mend skill reuses `ShenBeadClick`, `ShenBowedMetal` and `ShenJadeChime`. |
| Twin Sentinels (`TwinSentinels`) | None. | None. | Six stock keys in `TwinsPresentationData`: `AnvilHammer` ×2, `GithubHeavyImpact`, `GithubWhooshLight`, `NovaCharge`, `NovaInk`, `Stone`. |
| Drust (`VenerableBaize`) | None. | None. | Generic hits and whooshes (`GameFeelController`). His palette and SFX were auditioned 10 Dec (breath, two roars, transform, circling sounds, hiss, call, paws): SFX_AUDITIONS.md section 15. None is uploaded yet. |
| Cairn (`SlumberingTitan`) | None. | None. | Generic hits and whooshes. |
| Hester (`SovereignWu`) | None. | None. | Generic hits and whooshes. Blink auditions (gather, vanish, arrive, with P2 versions) made 10 Dec: SFX_AUDITIONS.md section 14, not uploaded. |
| Skarn (`AzureWyrm`) | None. | 6 uploaded 10 Dec (WingBeatA, GlideWind, DiveScream, Roar, BreathRoar, WingSweepWhoosh; `assets/SKARN_SFX_UPLOADED.json`), for the Wyrm chat to wire. Still on disk, not uploaded: the 8 Dec auditions (`auditions/skarn`: wing whump and push, bolt, hiss, roar, storm bed; SFX_AUDITIONS.md section 12), and the 10 Dec `Skarn_<Cue>` set for the Wyrm chat's v2 clips (`auditions/skarn2`: 21 sounds, with the voice cues from sheet 6; section 13). | Generic hits and whooshes. |
| Hollow-Bell Warden (miniboss) | None. | None. | Generic hits and whooshes. |
| All bosses | — | — | Each has its own music since 10 Dec (`BOSS_MUSIC_UPLOADED.json`); the stingers wait for the creator's pick. |

## 2. Gaps

- **Voices.** None of the seven voiced characters has a line: Anselm, the Host, Voss, the Bulwark, Cairn, Hester and the Warden. Nor do the two wordless vocal palettes, Drust and Skarn. The game also has no boss voice playback: each line needs a cue in that boss's presentation code, owned by Combat Systems and the boss owners.
- **SFX identities.** Five bosses have no sound of their own: the Twins, Drust, Cairn, Hester and the Warden. Skarn's auditions predate the sheet. Two of them conflict with it:
  - roar c is a roar, and the sheet says "never a stock dragon roar";
  - there is no chain-on-jade sound.
- **A threat-mark clash to settle.** Shen's `PrayerBeads_Launch` plays `ShenJadeChime`, which is also the Dodge threat mark (`ThreatCode.luau:24`). Under the sheet's rule a boss's own sound never borrows a threat mark. Combat Systems decides whether the launch really is a Dodge cue; if it isn't, the launch needs another chime.
- **Shared with the player.** The Mend skill plays three of Shen's sounds. That is harmless today, but it blurs his identity.

## 3. Plan

1. **Voices.** One voice per character, chosen to fit sheet section 2, from the account's library voices or Voice Design (the account has 0 of 10 slots in use). The Host is Anselm's take layered with five other library voices, offset by a few tenths of a second; no extra slots are needed. The lines are section 3's candidates, 2 takes each. canon-world's final wording goes first where it has changed.
2. **Vocal palettes** (Drust, Skarn, the Bulwark's breaths, everyone's hit reactions) as SFX v3 takes, 2 each.
3. **SFX identities.** Section 4's two or three sounds per boss, 2 takes each, checked against the three threat marks (Bell, ShenJadeChime, BasinGong) by pitch and spectrum, not only by ear. Skarn reuses his 8 Dec takes where they fit.
4. **Animation cues.** Cue names and timings from the animation owners (Wyrm: wing downstrokes, roar, landing; Titan: footfalls, slow swings; Wu: flight, vanish, arrival) set the lengths and the onsets. Every sound is cut to its cue.
5. Auditions go on a listening page, with agy-worker's ear ranking and the creator's pick, then an upload batch for each yes.

**Budget, checked 10 Dec 14:50:**
- Usage: 32,926 of 40,000 characters, so 7,074 left. Overage $0; the reset is 14 Dec.
- Estimate:
  - Lines: about 60 short lines, about 1,500 characters, at 2 takes: about 3,000.
  - Voice Design previews, if used: up to about 1,500.
  - Palettes and identities: about 70 SFX v3 takes at about 3.3 credits a second: about 900.
  - Total: about 5,400. That stays inside what is left, but it crosses the 4,900 floor set on 9 Dec, so the orchestrator approves the batch first.

**Update, 10 Dec 16:45.**
- Usage is now 33,411 of 40,000, so 6,589 credits are left, with no overage.
- Spent since 14:50, on takes the orchestrator asked for:
  - Cairn footfalls: 18 credits (SFX_AUDITIONS section 16).
  - Cairn's rock magic: 75 credits (SFX_AUDITIONS section 18).
- The estimate above stands, at about 5,400 for lines, design and palettes. Spending it all would leave about 1,190 credits, which is under the 4,900 floor, so the orchestrator still has to approve this batch.
- **Uploads in this ask:**
  - Cairn's rock magic: 4 sounds, CairnRockGrow, CairnRipHeave, CairnBoulderBurst and CairnHammerBite.
  - Footfalls: 2 sounds, CairnFootfall and DrustPaw.
  - The voice lines and identities on top.
  - Blood Moon domain (styl-vfx): 14 sounds, picks agy-ranked (SFX_AUDITIONS section 19). Pillar take b uploads separately as `BloodMoonPillarB`, because styl-vfx plays it on pillars 2, 4 and 6.
  - Skarn storm effects (styl-vfx): 7 sounds (SFX_AUDITIONS section 20). StormGather uploads as `Skarn_StormGather_short_pick.ogg`, which fits the 1.6 s tell.
  - Swipe whooshes ×3 and TipGlint (SFX_AUDITIONS section 21): held for the orchestrator's combined swipe ask, which shows the sounds and the visuals together. The 159 + 9 credits spent leave usage at 33,618 of 40,000, 1,482 above the floor.
  - The 6 approved Skarn sounds went up at 19:16 on 10 Dec and read back Approved (`assets/SKARN_SFX_UPLOADED.json`). That used the free slots, so every other upload in this ask waits for the 30-day window to reset.

## 4. Costed estimate per boss, for the creator (11 Dec 2026, 03:25)

**Usage.** 33,778 of 40,000 used, so 6,222 are left. That is 1,322 above the 4,900 floor. Overage is $0. Usage resets on 14 Dec at 21:18 AEDT.

**Rates.**
- **Sound effects:** about 3 credits per second of sound, measured on 10 Dec over about 60 takes.
- **Voice lines:** 1 credit per character, 3 takes per line.
- **Voice Design:** about 300 credits per new voice. This is an estimate and has not been measured on this account. A library voice costs 0 to pick, but fits the sheet less closely.

**Takes.** Each new sound gets 2 takes, and agy ranks every set before the creator picks.

| Boss | Voice lines (sheet §3) | New sounds to make (sheet §2 and §4) | Already made, held for upload | Credits: lines + new sounds | Voice Design |
|---|---|---|---|---|---|
| Cairn | 6 lines, 92 characters: "The bowls are set.", "Sit. Yes.", 3 taunts, "Sleep, then." | Sleeper's hit groan, waking breath at defeat, root creak on windups, amber ankle-cuff hum (loop) | Footfall and FootfallRun (§16); rock magic ×4 (§18; RockGrow and RipHeave still to build from layers, no new credits) | 276 + 46 = **322** | +300 (one voice) |
| Drust | None; he is wordless | Mourning Bell toll (never the Bell threat mark), ice cracking to open water, crimson crystal ring | Full vocal palette, 15 keys: breath, two roars, transform, huff, rumble, click, hiss, call, paws (§15) | 0 + 57 = **57** | none |
| Hester | 7 lines, 155 characters | Hit intake breath, P2 bloodflame hiss, five-chime star-charm flare (never ShenJadeChime), Singularity inhale and pressure hum, bloodflame hiss | Blink set, 6 keys (§14) | 465 + 47 = **512** | +300 |
| Skarn | None; he is wordless | Rain steam off his back, antler static before Descending Thunder, victory storm rise and drop | 21 `Skarn_<Cue>` keys including ChainGrind and ThunderRing (§13); 7 storm effects (§20); 6 already uploaded and Approved | 0 + 37 = **37** | none |
| Voss | 8 lines, 138 characters, including his "Hah." | Lightning crack like a struck spear shaft (Lightning Spear), a shorter one for Thunder Quickstep | None | 414 + 10 = **424** | +300 |
| The Bulwark | 2 lines, 29 characters: the unison "The gate is kept." and "Takes it up." | Bellows breath in the helm, snort with an iron ring, furnace breath going out, chain drag on stone (loop), shield rim biting the ground, the oath's furnace breath joining the lightning | None | 87 + 68 = **155** | +300 |
| **Total** | 23 lines, 414 characters | 22 sounds | about 60 held keys | **1,507** | **+1,200** (4 voices) |

**What fits when.**
- **Now, inside the floor (1,322):** all 22 sounds (265 credits) plus Cairn's, Voss's and the Bulwark's lines with library voices (777). That is 1,042 credits.
- **Held for the reset:** Hester's lines (465) wait for the reset, or her lines go first and one of the others waits.
- **After the 14 Dec reset:** all of it with Voice Design, about 2,700, well inside the new month.

**Recommendation:** make the 22 sounds now. Do the voices after the reset with Voice Design, because each sheet describes a specific voice that library voices would only approximate.

**Upload counts.** Each pick is one Roblox audio upload, each needing the creator's yes:
- New sounds: about 22.
- Lines: about 23. The game also needs one voice-playback cue per line in each boss's presentation code, owned by Combat Systems and the boss owners.
- Held keys: about 60.

**Upload quota.** The 6 Skarn uploads on 10 Dec used the free upload slots, so the batch may need to go in parts as the 30-day window frees slots.

**Not included:** Anselm and the Host, the Twins' looks beyond Voss and the Bulwark, the Hollow-Bell Warden, and the swipe, hit-layer and Blood Moon sets (those are separate asks).

**agy ranking of the held sets (§13 Skarn v2, §14 Hester's blink, §15 Drust, §16 Cairn's footfalls):** not done. agy needs a fresh Google sign-in, which only the creator can do; on 11 Dec at 03:25 both runs stopped at its login prompt. The briefs are ready, so the runs start again once it is signed in. The 8 Dec Skarn set (§12) is superseded by §13 and will not be ranked.
