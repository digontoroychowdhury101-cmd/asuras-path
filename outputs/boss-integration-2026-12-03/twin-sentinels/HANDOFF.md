# Twin Sentinels: Iron Bull retexture, 5 Dec 2026

Session 709512818842. The creator's verdict on the before/after sheet, relayed verbatim by the orchestrator: "for iron bull adopt it".

## What changed

The Bull's meshes, mesh IDs and normal map (72440714638359) are unchanged. The four maps were edited texel by texel at 2048 on the fixed UVs (`tools/blender/bull_import/retexture.py`): battered dark iron with rust in the cavities, leather kept, and a narrow amber glow on the eyes, mouth and shield sigil. The sigil now glows across its full triangle.

| Map | Old | New (Approved) |
|---|---|---|
| ColorMap | 120589600990397 | 132957148862696 |
| RoughnessMap | 130831958238580 | 89000544266220 |
| MetalnessMap | 94938773043996 | 132155581028320 |
| EmissiveMaskContent | none | 128887816488551 |

EmissiveStrength is 2 and EmissiveTint is amber (255, 170, 60), set on all 39 SurfaceAppearances. The emissive mask works in the live Studio build: the eyes and the shield sigil glow amber in an Edit capture. The persistent copy is `assets/models/AsuraBoss_IronBull.rbxmx`, which Rojo maps; only these fields changed.

## Play, single client (5 Dec 2026): PASS

- With the Shen flag granted, walking into the court's trigger starts the duo fight (`AsuraEncounter = TwinSentinels`). The HUD shows "The Twin Sentinels" with both bars: Marshal Voss (Zhao template) and The Horned Bulwark.
- The Bulwark wears `AsuraBoss_IronBull` in Play. All 39 SurfaceAppearances carry the emissive mask.
- Both sentinels fight, raising perilous Deflect and Air Glide prompts.
- No script errors.

## Play, two players (5 Dec 2026): PASS, 9/9

`tools/qa/BossScaleMultiClient` with `BossScaleQA_Boss = "TwinSentinels"`, run in memory with two local clients and never saved.

- Both clients see both sentinel models.
- Marshal Voss scales to x1.2 health (1200) and x1.08 posture, and each client shows "Sized for 2".
- When A falls, he returns to his base 1000 and 240 within 0.03 s.

## Not covered

- The fuller two-player Twins pass (expansion loop O-03: M4-01, M4-02 and M4-05) still checks the duo's shared beats. This run covers only spawn, scaling and both clients' view.
