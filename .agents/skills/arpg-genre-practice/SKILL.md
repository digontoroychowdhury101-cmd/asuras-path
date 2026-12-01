---
name: arpg-genre-practice
description: Use when designing or reviewing Asura's Path core loops, progression, onboarding, HUD, retention or monetisation. Gives a check order, rules and anti-patterns from GDC and Roblox Developers Conference talks, each tied to a repo system and an evidence type.
---

# arpg-genre-practice

Full evidence, URLs and timestamps: `outputs/research/asuras-path-development/genre-research.md`. Ids (V1 to V14, G1 to G10) refer to its tables.

Evidence types: **captions (G1)** means agy read caption lines and I cross-checked timestamps against chapters. **chapters** means uploader chapter titles and description only. **inference** is our reading.

Monetisation is research only. Do not set live economy numbers or build offers from this skill.

## Check in this order

1. **Promise.** Write one line on how lethal the player and foes are. Check `src/shared/BossEncounterRules.luau` and `src/shared/TutorialRules.luau:40`. (V2 05:13 chapters)
2. **Loop step.** Name which step the change touches: read telegraph, counter, posture, rest, spend. If none, cut it. (V4 18:35, 37:22 chapters)
3. **First minutes.** Read `src/shared/TutorialRules.luau:14-67` and `src/shared/Objectives.luau:234` first.
4. **HUD.** Add a region in `src/client/Controllers/HudLayout.luau:28-44` before drawing. Check touch (`:116-149`).
5. **Progression.** Read `src/shared/ProgressionRules.luau`. Simulate hours to each cost before changing a curve.
6. **Measure.** Name the marker that shows whether it worked.
7. **Money.** Note only. Any idea must leave tiers, ore and Essence unbought (inference from V5).

## Rules a builder applies

Combat
- Give every dangerous attack anticipation, contact and recovery, with no cancelling out of recovery. (G1 03:19, captions G1)
- Telegraph with an exaggerated pose plus one audio or visual tell. (G1 12:00, captions G1)
- Add poise or super armour so light combos cannot stunlock foes. (G1 10:32, captions G1)
- Add a brief hit pause on contact. (G1 15:13, captions G1)
- Spend one stamina pool on attack, guard and evasion, so choices cost options. (G2 00:46, captions G1)
- Test that spamming guard or deflect cannot beat a perilous attack. (V3 07:04, 08:46 chapters)
- Cue attackers outside the camera. (V1 19:36 chapters; G8 01:25 captions G1)

Death and return
- One recovery run per death, then it is lost. (G3 02:53, captions G1)
- Keep the path from death back to play to seconds, with no prompts. (G4 11:54, captions G1)
- Bank progress at checkpoints so failed runs still count. (G4 09:14, captions G1)

Onboarding
- Advance a step only on proof of the action. (V7 26:49, captions G1; `TutorialRules.luau:97-113`)
- Teach each verb on a live foe, with a small reward. (G9 10:59, captions G1)
- Show the obstacle before the tool. (V7 51:15, captions G1)
- Do not punish failure while controls are new. (V7 31:58, captions G1)
- Re-prompt a keybind under combat pressure about 20 minutes in. (V7 44:09, captions G1)
- Log drop-off per step. (G7 08:18, captions G1)
- Hide late systems until first need. (G6 32:38, captions G1)

HUD
- Write one rule per element before drawing it. (V8 10:26 chapters)
- Show combat gauges only when relevant. (G8 08:06, captions G1)
- One tutorial region, one rule per prompt. (G10 18:02, captions G1)
- Plan boss bars for two or more foes early. (G10 28:33, captions G1, placement unconfirmed)
- Playtest the HUD for misreading, in stages. (V3 38:02 chapters)

Retention and progression
- Prove the core loop before retention layers. (G6 05:44, captions G1)
- Stagger finished content across updates. (G6 14:32, captions G1)
- Keep styles and classes few, since each class multiplies later content cost. (G5 06:46, captions G1)
- Keep exploration open, not a linear grind. (G5 03:32, captions G1)

## Anti-patterns

- Spammable defence that skips the intended risk. V3 07:04 (https://www.youtube.com/watch?v=1ih5BxnJu2I), chapters.
- Tutorial by text instead of action. V7 26:49 (https://www.youtube.com/watch?v=Paf6B1jleCo), captions (G1).
- Practice-free tutorial, such as notes with no foe to try them on. G9 09:12 (https://www.youtube.com/watch?v=JAsiVZ75G-k), captions (G1).
- Unmeasured first-time experience. G7 08:18 (https://www.youtube.com/watch?v=DxrLfwsfV1I), captions (G1).
- One global notification queue that delays combat alerts. G10 24:25 (https://www.youtube.com/watch?v=C5gfkeFXDq8), captions (G1).
- Paid offers added after a free-only launch. V11 23:04 (https://www.youtube.com/watch?v=MJ-zYfL10Ew), captions (G1).
- Linear predictable progression. G5 03:32 (https://www.youtube.com/watch?v=qLP05zvMsW0), captions (G1).
- HUD element with no rule or region. V8 10:26 (https://www.youtube.com/watch?v=pXGWJRV1Zoc), chapters.
- Selling power in a game about earned mastery. V5 06:37 (https://www.youtube.com/watch?v=vid5yZRKzs0), inference.

Open `genre-research.md` for the video tables and the per-file implications.
