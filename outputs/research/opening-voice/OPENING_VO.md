# Opening voice: the prologue, read by Lin

7 December 2026. The first-journey opening is the four-card prologue a new player sees after "Begin Journey" (`src/client/Controllers/PrologueController.luau`, started from `src/client/Bootstrap.client.luau:268-283`). Until now it was text only. This file records the voiced version: the script, the line table, the files, and how the timing works without audio.

Status (8 Dec 2026, 00:50 AEDT): wired and uploaded. `src/client/Controllers/OpeningVoice.luau` holds the cards and their timing; `PrologueController.luau` plays one clip per card (claim agreed with the UI rebuild owner). The four clips are Audio assets, all Approved, and their ids are in `PresentationAssets.Audio`. `tools/test_opening_voice.luau` passes 89 of 89, and `verify_all` passed on a clean copy of 6f48cdf plus this change (rebased onto 8b66385, focused tests and the place build pass again). Studio checks are next (see "Still owed").

## 1. Which script is approved

The approved script is the prologue's own text at HEAD 7c78258 (`PrologueController.luau:22-27`), with the two naming calls made since:

| Change | Source | State in the game |
|---|---|---|
| "Shen" becomes "Anselm" | Boss names Option 1, applied 4 Dec in 42b3810 (`outputs/research/boss-names/PROPOSAL.md`; orchestrator decision, "creator may overrule") | Applied to the prologue's first line |
| "the Jade Cataclysm" becomes "the Splintering" | Creator, 2 Dec: "the Splintering: yes" (`asuras-path-development/PLAN.md:399`); listed for this card in `story-decisions.md` section 5, group B | Gao's voiced greeting and `NarrativeCatalog.luau:17` say it. The prologue's card 1 still read "THE JADE CATACLYSM" (missed in 1b582b2); this change fixes it. `CodexView.luau:14` still says it too (outside the opening; follow-up for its owner) |
| "an Asura Emissary" becomes "the Emissary" | Creator's naming calls, 2 Dec (1b582b2) | Already applied |

`outputs/claude-followup-2026-10-21/08_opening-tutorial.txt` sets the behaviour around the script (opaque veil, skip on any device, replay from Respite, no trap for veterans). It has no script of its own. `story-decisions.md` (table in section 1.3) calls the prologue "the order's version": six disciples, six chains. That is the Hearth's telling, so Lin reads it.

The handoff banner after the veil ("WALK THE ASURA'S PATH" / "Kneel at the bonfire to rest · then train at the Gateway Glade") is an on-screen instruction shown while the player already has control. It stays unvoiced.

## 2. Reconciliation with the voice auditions

`audio/voice/` holds 13 dialogue clips (Gao 4, Lin 6, Hermit 3) and 5 townsfolk barks. `audio/voice_v2/` holds the 11 bell-errand lines and the 2 monk barks. `audio.md` lists the text of every file. None of them is a prologue line, so all eight prologue lines were missing.

| Prologue line | In `voice/` | In `voice_v2/` | Result |
|---|---|---|---|
| 1a "Anselm devoured the souls of his disciples." | no | no | generated, `opening_1` |
| 1b "THE SPLINTERING" | no | no | generated, `opening_1` |
| 2a "The celestial pillars shattered. The Abyss awoke." | no | no | generated, `opening_2` |
| 2b "Six Fallen Sovereigns bind the living to the dead." | no | no | generated, `opening_2` |
| 3a "You are the Emissary, a phantom without an afterlife." | no | no | generated, `opening_3` |
| 3b "The ferryman will not carry a soul still bound by six chains." | no | no | generated, `opening_3` |
| 4a "Lay the six sovereigns to rest." | no | no | generated, `opening_4` |
| 4b "Harvest Qi. Kindle the altars. Choose your path beyond death." | no | no | generated, `opening_4` |

## 3. Line table

One clip per card. A card's first line is on screen from the card's start; its second line (the subtitle under the gold rule) fades in when Lin reaches it. Start is seconds on the sequence clock, where 0 is card 1 beginning to fade in (after the veil's load wait). Duration is the spoken length measured on the normalised file. Clip offset is where the line's speech starts inside its clip.

| Line | Card | Subtitle text | Spoken as | File (normalised, uploaded) | Asset id | Start (s) | Duration (s) | Clip offset (s) |
|---|---|---|---|---|---|---|---|---|
| 1a | 1 | Anselm devoured the souls of his disciples. | as written | `normalised/voice_opening/opening_1.mp3` | `103522478670124` | 0.41 | 3.06 | 0.06 |
| 1b | 1 | THE SPLINTERING | "The Splintering." | same clip | `103522478670124` | 4.93 | 0.98 | 4.58 |
| 2a | 2 | The celestial pillars shattered. The Abyss awoke. | as written | `normalised/voice_opening/opening_2.mp3` | `73913776420918` | 7.99 | 3.92 | 0.10 |
| 2b | 2 | Six Fallen Sovereigns bind the living to the dead. | as written | same clip | `73913776420918` | 13.19 | 3.26 | 5.30 |
| 3a | 3 | You are the Emissary, a phantom without an afterlife. | as written | `normalised/voice_opening/opening_3.mp3` | `98789531685352` | 18.42 | 4.06 | 0.04 |
| 3b | 3 | The ferryman will not carry a soul still bound by six chains. | as written | same clip | `98789531685352` | 23.96 | 4.12 | 5.58 |
| 4a | 4 | Lay the six sovereigns to rest. | as written | `normalised/voice_opening/opening_4.mp3` | `100419246892003` | 30.13 | 2.16 | 0.06 |
| 4b | 4 | Harvest Qi. Kindle the altars. Choose your path beyond death. | "Qi" sent as IPA /tʃiː/ | same clip | `100419246892003` | 33.45 | 5.34 | 3.38 |

Card timing (seconds on the same clock):

| Card | Card starts | Lin starts | Subtitle fades in | Card fades out | Next card |
|---|---|---|---|---|---|
| 1 | 0.00 | 0.35 | 4.93 | 6.77 | 7.54 |
| 2 | 7.54 | 7.89 | 13.19 | 17.26 | 18.03 |
| 3 | 18.03 | 18.38 | 23.96 | 28.95 | 29.72 |
| 4 | 29.72 | 30.07 | 33.45 | 39.60 | veil lifts at 40.37 |

Rule per card: Lin starts 0.35 s after the card; the subtitle fades in at 0.35 s plus its clip offset; the card fades out 0.70 s after the clip's end and takes 0.77 s. The story runs 40.4 s against 27.4 s before. Any key, button or tap still skips at any moment.

## 4. Timing without audio

The card clock comes from the table, never from the sound. So:
- A blank or missing asset id: no clip plays, and the cards and subtitles keep the same times.
- A clip that has not started 0.7 s after its cue (slow or blocked asset) is stopped for that card. 0.7 s is the card's hold after the clip, so a clip that starts as late as allowed still ends before its card fades and never runs over the next card. (It was 0.4 s until Studio measured 0.31-0.45 s to load a fresh, cached clip on 8 Dec; see section 10.)
- A skip stops the clip at once; the veil lifts as before.
- The clips are fetched behind the veil (`ContentProvider:PreloadAsync`) once the prologue knows it is telling the story. The first card waits for that fetch for 1.5 s at most. A returning player, who sees only the load veil, fetches nothing.
- The clip plays on the client through `SpatialAudio` on the Dialogue bus, so music and ambience duck 5 dB under it, as they do for NPC lines. Other players never hear it.

## 5. Generation record

- Account: ElevenLabs Starter (the `b76f1136` connector). The other connector is a separate free workspace with no commercial licence; nothing was generated there.
- Voice: Simone, `UrHwYe995WqRWGlA4spv` (Lin's voice, `audio.md:54`). Model `eleven_v4`, one generation per clip, no retakes. Flow `CzLVimyaVQ86cferRSiK`.
- Prompts (the `[pause]` tag sets the beat before each card's second line; tags are billed as characters):

| Clip | Prompt sent | Credits (listed) |
|---|---|---|
| opening_1 | Anselm devoured the souls of his disciples. [pause] The Splintering. | 68 |
| opening_2 | The celestial pillars shattered. The Abyss awoke. [pause] Six Fallen Sovereigns bind the living to the dead. | 108 |
| opening_3 | You are the Emissary, a phantom without an afterlife. [pause] The ferryman will not carry a soul still bound by six chains. | 123 |
| opening_4 | Lay the six sovereigns to rest. [pause] Harvest /tʃiː/. Kindle the altars. Choose your path beyond death. | 105 |

- Counter: 11,129 of 40,000 before; overage 0 USD. These four clips cost their listed 404. The counter read 11,759 afterwards because the ElevenLabs SFX chat generated its set (226) on the shared account in the same minutes: its before-reading, 11,533, is 11,129 plus 404 (`audio.md`, wave 6).
- Word timing: ElevenLabs Scribe alignment (0 credits) agrees with the measured pauses to within 0.05 s. It echoes the prompt text, so it confirms timing, not pronunciation. "Harvest Qi." lasts 1.04 s, which fits one spoken syllable for "Qi", not a read-out of the IPA.

## 6. Files and loudness

Raw takes: `outputs/research/asuras-path-development/audio/voice_opening/opening_1..4.mp3` (128 kbps, 44.1 kHz mono).
Normalised for upload: `audio/normalised/voice_opening/`, made by `audio/normalised/normalise_opening.py` (Lin's recorded group gain, +7.3 dB, then a -2.0 dBFS limiter; no trim). Rows in `audio/normalised/manifest_opening.csv`.

| File | Length (s) | LUFS raw | LUFS normalised | Peak (dBFS) | sha256 (normalised) |
|---|---|---|---|---|---|
| opening_1.mp3 | 5.72 | -27.1 | -20.3 | -2.4 | `21ece4db…` |
| opening_2.mp3 | 8.67 | -26.3 | -19.6 | -3.0 | `ab705407…` |
| opening_3.mp3 | 9.87 | -27.5 | -20.8 | -2.4 | `bb6b6436…` |
| opening_4.mp3 | 8.83 | -26.4 | -19.6 | -2.4 | `cb081424…` |

Lin's dialogue clips sit at -19.5 to -21.3 LUFS (`manifest.csv`), so the narrator and Lin at the bonfire play at the same level.

Uploaded 8 Dec 2026, about 00:30 AEDT, as Audio assets through Open Cloud `assets/v1`, sent from the Development Studio window (`open_cloud_invoke`). The creator is the place's owner account, which also owns Lin's other lines. Display names are "AP Voice Lin Prologue 1" to "4", after "AP Voice Lin Greeting". All four were Approved at the readback a few minutes later. Ids, operation ids, sha256 and moderation state are in `assets/OPENING_VO_UPLOADED.json`. The test checks that each slot in `PresentationAssets.Audio` holds its Approved ledger id, or stays blank for any other state.

## 7. Still owed

- Studio checks: done 8 Dec, saved as Development v461 (section 10).
- agy listening audit: done 8 Dec, about 12:35, with all six clips KEEP (section 11).

## 8. Pattern for later story beats

- One narrator clip per card or beat, generated from the exact on-screen text, with `[pause]` where the screen adds a line.
- The screen keeps its own clock from the line table. Audio follows the clock; the clock never waits for audio.
- Measure each clip's phrase starts locally and record them as clip offsets.
- Upload only normalised files; ledger rows first, ids into `PresentationAssets` only once Approved.

## 9. Canon re-voices C9 and C2/C4 (8 Dec 2026)

The creator approved re-recording these two lines (orchestrator, 01:26 on 8 Dec). Canon-world wrote the text and keeps the wiring: it changes the subtitle text in `NarrativeCatalog.luau` and swaps the ids in `PresentationAssets.Audio` in one commit. Each clip replaces its key's id in place, and there are no new keys.

| Key | Canon | Text (subtitle, word for word) | Voice | Normalised file | Length (s) | LUFS raw → normalised | Peak (dBFS) | Asset id | Moderation |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `Voice_Lin_Greeting` | C9 | Your soul cannot cross while six chains hold it. | Lin (Simone, `UrHwYe995WqRWGlA4spv`) | `voice_revoice/lin_greeting_c9.mp3` | 3.63 | -27.1 → -20.3 | -3.3 | `95251951403090` | Approved |
| `Voice_Hermit_Weakness` | C2 with C4 | Deflect the Abbot's discipline, evade his hunger. Leap the frost beast's sweep. Strike the colossus at the ankles; separate the twin sentinels before their grief becomes one. | Hermit (Arkadius, `O4uxPTtvgxrA0QCLHI1J`) | `voice_revoice/hermit_weakness_c2.mp3` | 13.17 | -24.5 → -20.2 | -2.3 | `119655910739138` | Approved |

- **Settings:** the same as each speaker's current clips. Model `eleven_v4`, plain text, no tags, one generation each, no retakes.
- **Normalising:** `audio/normalised/normalise_revoice.py` applies each speaker's group gain from `manifest.csv` (Lin +7.3 dB, Hermit +5.1 dB), then the -2.0 dBFS limiter. No trim. The rows are in `manifest_revoice.csv`, and the raw takes are in `audio/voice_revoice/`.
- **Counter:** 11,759 of 40,000 before and 12,199 after, with overage 0 USD. That is exactly the listed 48 + 392 = 440; the estimates were 48 and 391.5.
- **Check:** ElevenLabs Scribe, at 0 credits, returns both texts word for word. Lin's take is 3.68 s spoken and the Hermit's 13.2 s. Scribe confirms the wording and timing, not pronunciation.
- **Playback:** the Hermit's clip is over 12 s, but NPC lines play with `"ClipLength"` (`SpatialAudio.luau:167`), so nothing cuts it short.
- **Ledger:** `assets/CANON_REVOICE_UPLOADED.json`, in the same row format as `OPENING_VO_UPLOADED.json`.
- **Owed:** nothing. Canon-world wired both clips (aff44de), and the agy audit (section 11) keeps both.

## 10. Studio results, queue item 11 (8 Dec 2026)

Development place, single client and two players run apart. Saved as **v461** from `f1dd6d18` (SourceDigest 393 / 5,830,121 / 2054541051 before Play and before the save; PreSaveAssetCheck PASS 52). Never published.

**Harness.** `tools/qa/opening_voice_check.py` injects `tools/qa/OpeningVoiceProbe.{server,client}.luau`. A script can't fake input, so the client probe posts each click or key as a request, and the driver performs it through the Studio MCP input tools. Begin Journey and Enter the Path are real clicks, and Space and W are real keys. Each check compares a record with the line table in `OpeningVoice.luau`, so a change to the table moves the expectations with it. The results are in `studio/`.

**First run, on `db23869` (`studio/20261208-075156-single.json`): 101 of 119.** A new clip took 0.31–0.45 s to load in Studio even when cached. The 0.4 s late cut therefore stopped clips 1–3 of the first entry, and three of the four in the respawn replay, just before they arrived. The cards kept their timing, as designed. Fix `f1dd6d18`: the cut equals the card's hold after the clip (0.7 s). A clip that starts d late ends inside its card whenever d is at most the hold (section 4). The probe's end check also counted from the cue, where it should count from the load.

| Run | Build | What it does | Result |
| --- | --- | --- | --- |
| Single client, Play 1 | `f1dd6d18`, Studio focused, heavy.lock free | First entry (real clicks), then replays: skip (real Space), missing audio (slot 2 blank, slot 3 a dead id), respawn (killed at 8.8 s, back at 12.9 s) | PASS 35 + 18 + 31 + 35. Every card on the table's beat. Each clip is made once, loads 0.27–0.51 s after its cue, and ends inside its card. Skip stops the clip and lifts the veil within 0.02 s. Missing audio keeps the timing. After the veil, 1 s of W walks. |
| Single client, Play 2 (rejoin) | same | A fresh join (Studio's mock persistence makes every Play a newcomer): real entry with a skip | PASS 19/19, then walks |
| Two players | same, heavy.lock held 08:19–08:23 | `ExecuteMultiplayerTestAsync(2)`: Player1 the full prologue, Player2 missing audio. Test clients take no clicks, so the probe calls `PrologueController.Play(force)` | PASS 34 + 31. Both clients reported, and no clip reached the server. Paging-bound: free memory fell to 40 MB, and page-ins ran at a median of 3,732/s. So this run is functional evidence, not timing. |

The two-player harness prints one report a line. The first run's single summary line nested JSON inside JSON, and the console garbled it.

## 11. Listening audit (agy, 8 Dec 2026)

agy (Gemini) listened to the six normalised clips directly; its report is `AGY_LISTENING_AUDIT.md`. It heard every word as written in all six clips, and marks every clip **KEEP**.

| Clip | What agy checked | Verdict |
| --- | --- | --- |
| Clip 1 | "Anselm" is stressed AN-selm | KEEP |
| Clip 4 | "Qi" is "chee" | KEEP |
| All six | Emissary, Sovereigns, Abyss, Abbot, colossus and sentinels are clear; no clicks, clipping or cut endings; the tone fits a grave narration; C9 matches Lin's prologue voice and loudness | KEEP |

**Did it really listen?** Its by-ear onsets for each clip's second line fall 0.3–0.4 s before the offsets measured in section 3:

| Clip | Phrase | agy | Measured |
| --- | --- | --- | --- |
| 1 | "The Splintering" | ~4.2 s | 4.58 s |
| 2 | "Six Fallen Sovereigns" | ~5.0 s | 5.30 s |
| 3 | "The ferryman" | ~5.2 s | 5.58 s |
| 4 | "Harvest Qi" | ~3.1 s | 3.38 s |

The offset is the same in every clip, and the differences between clips match the audio, so the report is taken as heard rather than guessed. agy read the lengths from the MP3 headers, so they are not evidence of listening. No re-voice is needed, and no ElevenLabs credits were spent.
