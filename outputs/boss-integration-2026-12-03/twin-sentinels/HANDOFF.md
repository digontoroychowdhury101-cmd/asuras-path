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

## Not covered

- Play with the Twins (single client): owed in this Studio turn.
- The two-player Twins check belongs to expansion loop O-03 (M4-01, M4-02 and M4-05).
