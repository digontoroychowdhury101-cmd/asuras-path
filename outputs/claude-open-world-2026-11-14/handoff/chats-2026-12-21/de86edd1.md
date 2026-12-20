# forest-look (de86edd1, lane id forest01): pause handoff, 20 Dec 23:50

## TASKS NOT COMPLETED

1. **st10 take: not filmed.**
   - How far: the build is complete, reviewed and committed (c13 bee7e9c3), and the five suites pass. The take was queued at 21:26 (9th, TAKE_WAIT_S=14400) and never claimed. On the pause order I killed the waiter and removed the queue entry.
   - Nothing of mine is held: no lane token, no studio or heavy lock, no codex or agy slot.
   - Exact next step: requeue with `TAKE_WAIT_S=14400 bash work/orch_v/lane_take.sh forest01 st10 "forest st10 take (c13 bee7e9c3): floor, fog, base, gradeup at A,B,C + bark, ~12 min"` (background), then wait for CLAIMED.
   - At the claim:
     - `install_kit.ps1`;
     - sync c13's SliceDressing, EnvironmentProfiles and Overworld with `sync_one.py C:/Users/disha/AsurasPath/work/forest_v/c13 <studio id> <Module> --revert --apply` (this pushes c13 HEAD). Check `studio==HEAD` against the shared root first.
     - Play, `pass_title`, `wait_perf` + 60 s. CPU must be under 80%, else the take is void.
     - `looks.py <studio id> st10 floor,fog,base,gradeup ''`;
     - the bark still (Hero_A01, as in st9);
     - stop Play, revert the three modules with the shared root, check all six modules `studio==HEAD`, then `lane_take_done.sh forest01 st10`.
   - Studio id was `45a8c03f-b5a7-4be5-9367-f8ac9ffc5af9`; check that it is still current.
2. **st10 scoring and sheet: not started.**
   - Next: `lstar.py "work/forest_v/stills/st10_*_1.jpg"`, then `blind_sheets.py st10 C:/Users/disha/Downloads/forest_look/st10 floor,fog,base,gradeup`.
   - agy blind read: `sed 's/st9/st10/g'` on `scratchpad/agy-forest-st9-blind.txt`. Four tiles per eye now, so change "three tiles" and the code ranges (AA..AD). Claim `agy.slot1` or `agy.slot2` and post the board lines.
   - Greyscale: `scratchpad/grey9.py` (sed st9_ to st10_).
   - Sheet: `scratchpad/sheet9.py` (it reads `st9_` stills; sed to `st10_`), with st9's best tile beside each eye instead of st8c.
   - Report which lever helps or hurts each view; drop any lever that makes a view worse (the orchestrator's rule).
   - The scratchpad is `C:/Users/disha/AppData/Local/Temp/claude/s/319160089065/scratchpad/` and may be cleared on reboot. The brief copies are in the shared notes folder.
3. **Codex run report: incomplete.** codex-worker-astra hit its usage limit (reset 22:59) after writing the code, before its final report. I reviewed the diff and ran all five suites myself (results below). No Codex run is active and the slot is released.

## The bar (unchanged)

- agy blind against the reference: 7 at A, 7 at B, 6 at C, at 60 fps.
- The sheet goes to the orchestrator first. Nothing lands before it is seen.

## Unlanded work

- **c13, `forest/round9-floor` @ bee7e9c3** (pushed, not landed). Off st9.
  - **Floor:**
    - `Overworld.materialAt` returns `"Moss"` on the Bellwood lane verge, and `Paint.Moss = "LeafyGrass"`: plain LeafyGrass, no blades, stock global tint, so no global tint change.
    - The Mud tread is now `2 + 0.8*(dither-0.5)` half-width, about 4 studs, on the road centreline the thread follows. The thread hangs 3 studs up, so it looks offset from a 5-stud eye.
    - Verge pieces (Exposed_Roots_A/B, Boulder_Granite_C, Fern_Bracken) sit off the tread: A 3, B 4, C 3 within 40 studs.
  - **Fog:**
    - DeepWood atmosphere: Density 0.5, Haze 2.4, Offset 0.05, Color 200,208,202, Decay 178,188,182.
    - LaneMist: Color 200,208,202, Decay 186,196,190.
    - DeepWood exposure 0.35 → 0.05 (lane total 0.25).
  - **Grade:** DeepWood saturation −0.45, tint 222,232,236. The stronger strength (−0.75) is a look only (`gradeup` in looks.luau).
  - **Planting:**
    - Groves of the kept tree models on the open left slopes, plus bracken and shrubs. Open sky in the left half: B 0.63 → 0.30 (4 trees), C 0.57 → 0.32 (5 trees).
    - The st9 canopy lift is kept.
    - Budget: 1687 placements, 9.02M tris, 5.30M with Lod sub-meshes dropped. That is AT the 5.3M cap, so watch fps.
  - **Suites:** slice dressing 15898/0, terrain 320/0, weather 590/0, ambience 39/0, birds 3881/0.
- **c12, `forest/round8-levers` @ 9ab974a8** (st9, pushed, not landed). Filmed and failed: agy A 6.0, B 5.5, C 4.0. Parked.
- **c11 06bd5570** (st8d, dropped). Keep the branch `forest/round7-hero`; do not delete it.
- **Look tool (gitignored, mine):** `work/forest_v/tools/looks.luau` gained the looks `floor`, `fog` and `gradeup`. `floor` and `fog` hold st9's lane-composed air and grade (density 0.54, haze 2.8; saturation −0.30). At C, if C is not on a sunken lane, they only approximate st9.

## Landed hashes

None this card. Nothing from st8d, st9 or st10 has landed.

## Files in flight

None. c13's tree is clean after the commit. Studio holds HEAD for all six of my modules (checked 21:15). No waiter, Codex or agy run is active.

## Records

- st9 sheet and grey: `forest_st9_sheet.jpg` and `forest_st9_grey.jpg` in the shared notes folder.
- st9 stills: `work/forest_v/stills/st9_*`.
- st10 Codex brief: `forest_st10_codex_brief.md` in the shared notes folder.

## Open questions to the orchestrator

- If the moss verge (stock LeafyGrass tint) reads too bright or green, the floor's colour target (35–50 per channel) needs either a global LeafyGrass tint change (which affects landmark terrain, so a held card with a basin still) or a new MaterialVariant upload (needs the creator's typed yes).
- If the planted slopes push fps under 60 at B or C, which goes first: fewer grove trees or fewer verge pieces?
