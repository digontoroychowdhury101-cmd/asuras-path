# Monk voice: final recommendation (backlog AU-1)

Status: FINAL for the voice side, reconciled with `monk-voice-story-agy.md` on 2 Dec 2026. Nothing was generated and no credits were spent. I cannot hear audio, so every claim about how a voice sounds rests on library text and on what the model guide says, not on listening. The lead approves any spend.

## Decision

**Option (b): keep George, change only the delivery, and test it on Q5 first.** Do not run a fresh audition yet. If the creator hears the tagged Q5 and still rejects it, go to option (c) with the two voices named at the end.

## What agy and I disagreed on, and how it resolves

- agy wants a flat, weary watchman aged 38 to 52 with a low baritone, a neutral accent, no warmth and no humour (`monk-voice-story-agy.md:66-75`).
- My first note flagged that George's library text says "warmth" and "subtle dry humour". agy ranks him first of the ready auditions but says he sits "slightly off-brief" (`monk-voice-story-agy.md:122`).
- Where we agree: George's age (library label: middle-aged), depth, measured pace and "quietly authoritative" fit the brief. His warmth and humour are the mismatch. The German accent is the second mismatch, since agy asks for a neutral one.
- Where I differ from agy: the warmth is a delivery problem, and eleven_v4 can change delivery. It cannot change timbre or accent. So (b) can fix the first mismatch, and I cannot promise it fixes the accent.

## Can eleven_v4 express "tired and flat" through text alone?

Found in the model guide (read with `creative_get_model_guide`, free, 2 Dec):
- eleven_v4 supports audio tags in square brackets. Listed examples include `[tired]`, `[deep voice]`, `[softly]`, `[slowly]`, `[exhales]`, `[sighs]`, `[short pause]`.
- eleven_v4 and eleven_v3 have no `voice_settings`. The guide says to change tone with tags and "no `voice_settings`", and to pace with `[slowly]` and `[pause]` since there is no `speed`.
- Tags are placed right before the words they colour and hold until the next tag. The guide notes that one-line scripts give tags little room and suggests offering a few takes.

Correction to my earlier note: I listed stability, similarity and style values per voice. Those do not apply on eleven_v4. Drop them. The guide offers no way to control accent other than adding an accent tag, and I found nothing on removing one. That is unverified.

Earlier `audio.md` records "no audio tags" for all lines (`audio.md:49`). So tags are untried in this project.

## The test (needs lead approval)

- Model: `eleven_v4`. Voice: George, `oylComjHJMHCmqidJk2u`. generations_count 1. No `voice_settings`.
- Q5 first, exact words from `story-grimdark.md:17`, with two tags added:
  `[tired] Leave it hanging. [exhales] It has cost enough.`
- Q6, only if Q5 passes by ear: `[tired] [softly] Let it hang.`
- Why these tags: `[tired]` is the weariness agy asks for and works against the "warm" read. `[exhales]` gives the heavy-breath beat agy asks for on Q5 (`monk-voice-story-agy.md:70`). `[softly]` on Q6 gives the spent drop-off. I left out `[deep voice]` because George is already deep, and `[raspy]` because agy rules out heavy gravel.
- Cost, estimated: the monk auditions billed about 1 credit per character (Q5 audition 37 credits for 37 characters, Q6 12 credits for 12, `audio.md:274-275`). With tags, Q5 is about 55 characters, so about 55 credits. Q6 is about 29, so about 29. Total about 84 for both. Whether tags are billed as characters is unverified. `audio.md:277` shows the account counter ran about 1.5 times the listed prices in wave 2, so budget up to about 130. The account has 29,199 credits left (`audio.md:277`).
- Do Q5 alone first: about 55 credits, up to about 80.
- If Q5 and Q6 pass: normalise with the existing script (`audio/normalised/normalise.py`), re-upload, and update `assets/RD_SLICE_AUDIO_UPLOADED.json`, `assets/CREDITS.md` and `src/shared/PresentationAssets.luau:79-80` (I confirmed those two lines hold the current asset ids). Code change: the two asset ids only.
- Pass test for the creator: it sounds worn, not kindly; the accent is faint; and it reads clearly as a different person from Gao and the Hermit. If not, go to (c).

Before spending, the creator can listen to the existing `audio/voice_v2/monk_sighted.mp3` (untagged George, 2.77 s). If it already sounds flat and tired enough, choose (a) and spend nothing. I cannot make that call without hearing it.

## Fallback (c): at most two candidate voices

Only if the tagged George test fails. Both are library voices, middle-aged male, English, taken from the library text. Neither has been heard.

| Voice | Id | Library text | Why | Risk |
|---|---|---|---|---|
| Todd, Serious | `Zg3W3ZSRu0g2ehgdwXw5` | "A deep and direct voice." Canadian, middle-aged | Direct and plain. Near-neutral accent. No warmth or gravel claimed | Thinnest description, so least known |
| Michael, Deep Documentary Narrator | `ZuYe1w4DF55rHtH80pN1` | "Deep, dark, and resonant", "rich, grounded baritone", "deliberate pacing", "without sounding overly theatrical". American, middle-aged | Dark baritone with weight and no stated warmth | Documentary polish may sound like a narrator |

- Model: `eleven_v4`. No `voice_settings`. generations_count 1 each.
- Script: Q5 first, same tagged text as above: `[tired] Leave it hanging. [exhales] It has cost enough.`
- Cost: about 55 credits per voice, about 110 for both, up to about 165 with the observed counter gap. Q6 only for the winner, about 29 more.
- Tie-breaker: agy's longer line `Keep your hands off the iron. I am still on watch.` (`monk-voice-story-agy.md:160`), about 50 characters per candidate.

Rejected from my earlier shortlist, now that the brief says no warmth and no strong accent:
- Alan Ace: library text says "warm" and "intimate".
- James Marshall: Croatian accent, plus gravel that crowds Gao and the Hermit.
- Magnus: British accent is acceptable to agy, but the text says "gripping", which is theatrical for a flat watchman. Keep as a third reserve only.
- Grav, Joe Evil Villain, Angus: villain or Scottish.

## Contrast with the cast

| Character | Voice | Space | Monk contrast |
|---|---|---|---|
| Gao | Eldrin | old, gravelly sage | George is younger and cleaner. Tags push him drier |
| Lin | Simone | warm female contralto | male, drier, `[tired]` not serene |
| Hermit | Arkadius | old, raspy, Scottish, wry | different accent and no rasp. Risk: both have an accent, so the monk's German accent should stay faint |

## Licence (AU-16)

Unchanged and unresolved. The library listing shows no per-voice licence, sharing terms or commercial-use flag for George, Todd or Michael. All are category "professional". Treat all as unverified. Before release the creator should read each used voice's own library page for commercial and game use. George ships now in the approved barks, so his page is the first to check. Account-level terms are in `audio.md` section 8.

## Not verified

- All sound claims. No file was played.
- Whether bracket tags count toward the credit price.
- Whether tags can reduce an accent. Probably not; untested.
- agy's repo citations. I spot-checked only `src/shared/PresentationAssets.luau:79-80`. I did not re-read `WorldDefinitions.luau`, `GameFeelController.luau` or `RD_SLICE_AUDIO_UPLOADED.json`.
- Whether a library voice stays callable after being added to the workspace (carried over from `audio.md`).
