# 01 Models: the "Depth Method" video (creator reference, 10 Dec 2026)

Creator's note on the video: "this video is about blender models looking better". Watched by the Opus watcher for group 01_models on 10 Dec 2026. Owners: every Blender model session; `kense-3d-study` keeps [0XKENSE1_NOTES.md](../../modeling/0XKENSE1_NOTES.md).

Source file: `C:/Users/disha/Downloads/v12044gd0000dccs2pfog65qkeuqke8g.mov`. Frames and sheets: `C:/Users/disha/Downloads/asura-creator-videos/01_models/`.

| Property | Value |
|---|---|
| Duration | 23.12 s (693 frames, 0-692; ffprobe nb_frames) |
| Video | H.264, 480 x 854 portrait, 30 fps |
| Audio | AAC, 44.1 kHz stereo, mean -18.5 dB, peak 0 dB |
| Origin | TikTok repost; the watermark on every tile and the end-card search bar name the account `@oddblockstudios` (provenance only; nothing of theirs is copied) |

Sheets for agy-worker and codex-worker (every tile stamped with time and source frame number):
- `v12044gd0000dccs2pfog65qkeuqke8g_sheet_01..06.jpg`: the whole video at 4 fps (92 frames, 16 per sheet). Their stamps run 3 frames early: each tile shows the frame about 0.1 s after its stamp (pixel match: the tile stamped 1.000 s src#30 equals burst src#33, 4.500 s equals src#138, 10.750 s equals src#326). Use the burst stamps, which the table below follows.
- `v12044gd0000dccs2pfog65qkeuqke8g_burst_t{0.8,4.5,10.6,13.5,17.0,18.8}_sheet_01.jpg`: 30 fps bursts over each card change.
- `v12044gd0000dccs2pfog65qkeuqke8g/cards/card_t*.png`: each card cropped and enlarged 3x so its text can be read.

## 1. What the video shows

A man in a dark hood talks to a phone camera under a ceiling vent. When the cards start at 1.10 s the title block disappears; each white card, with a dark title pill on its top edge, covers frame rows about 132 to 465 of 854 (about 16% to 55% of the height, measured on the 4 fps frames at 2, 6, 12, 15 and 18 s) and explains one method in five steps. Every card change is a hard cut in one frame, with no fade (measured on the burst JPEGs, whole-frame mean absolute grey difference: 24 to 117 levels on the cut frame, 13 or less on every other frame of each 0.5 s burst).

| Time (s) | Source frames | On screen (text read exactly) |
|---|---|---|
| 0.00-1.07 | 0-32 | Three app icons (Claude's mark, a crop of the sword's own depth guide around the guard, the Blender logo). Title "The Depth Method", subtitle "(show claude what sticks out)". |
| 1.10-4.73 | 33-142 | Card "from one picture to a 3d model". Left "reference image": a stylised dark sword with a teal channel, gold guard and teal gem. Right "finished 3d model": the Blender render of it. |
| 4.77-10.83 | 143-325 | Card "how to read a depth map". Left "original picture", right "riftblade depth guide" (white sword on black). Under it a black-to-white ramp labelled "darker = farther" and "lighter = closer". Footnote: "riftblade guide authored from its reference". |
| 10.87-13.70 | 326-411 | Card "what sticks out?". Left "riftblade depth guide", zoomed on the guard; right "blender model", a three-quarter close-up of the guard. Callouts: "1 raised gem" (yellow badge), "2 recessed blade channel" (pale blue badge); each badge is pinned to the same feature on both panels. Footnote: "depth guide authored from the reference". |
| 13.73-17.23 | 412-517 | Card "build it in blender". "picture + depth guide" side by side, an arrow, then "editable 3d model". Caption: "blade · guard · grip · pommel". The right panel is the same front render as card 1; no exploded or separated view is shown. |
| 17.27-19.07 | 518-572 | Card "copy this prompt", headed "claude code". Text below. |
| 19.10-23.12 | 573-692 | TikTok end card (logo, then a search bar with the account name). |

The prompt card at 17.27-19.07 s reads in full:

> Run Depth Anything V2 Small locally on my attached reference. Save an aligned grayscale depth map.
> https://github.com/DepthAnything/Depth-Anything-V2
> Before modeling, mark what's raised, what's recessed, and which parts sit in front. Check those calls against the reference.
> Use the depth guide to build one editable Blender model. Render the reference angle and a three-quarter view so I can check the outline and depth.

**Speech.** One male voice talks with no break from 0.0 to about 19.0 s (no gap longer than 0.25 s below -35 dB). A loud sting at 19.0-19.5 s (-6.7 dB RMS) marks the TikTok outro, then silence from 20.1 s to the end. (Rechecked 10 Dec on the extracted `audio.wav`, 16 kHz mono: whole-file RMS -18.5 dB, peak 0 dB, longest 50 ms-window run below -35 dB before 19 s is 0.15 s, 19.0-19.5 s RMS -6.7 dB.) There is no transcript: the video-analyzer `get_transcript` tool reported no speech-to-text backend, and Whisper is not installed. The cards carry the method in full, but the speech may add caveats or tool advice nobody has heard, so a transcript is still wanted before the method is treated as complete. Whether a music bed sits under the voice is unverified.

## 2. The technique, step by step

1. **One reference picture.** A clean front view of the object on a plain light background (`#fffffd`), the whole object in frame.
2. **Depth guide.** Run a monocular depth model (Depth Anything V2, the Small checkpoint) on that picture and save a greyscale map at the same pixel size and alignment. Convention: **lighter = closer, darker = farther**, background pure black. Values sampled from the guide at 6.0 s:

   | Region | Grey | Reading |
   |---|---|---|
   | Background | `#000000` | farthest |
   | Blade flat | `#8a8a8a` | base plane; shaded across its width, about `#69` to `#a5` grey away from the channel and edge highlights |
   | Blade channel | `#4f4f4f` | 59 levels darker than the blade: recessed |
   | Grip | `#b2b2b2` | in front of the blade (rechecked: grip core 170 to 185 grey at 6.0 s and 12.0 s, lighter than the blade flat) |
   | Spikes above the crossguard | about `#0f0f0f` to `#464646` | far darker than the blade: they sit behind it |
   | Guard and gem | `#e8e8e8` | 94 levels lighter than the blade: closest, sticks out most |

   Values are read from 480p JPEG frames and carry about 15 levels of error; the channel is only 3 to 4 px wide, so it blends with its walls. Read them as an order (background < spikes < channel < blade < grip < guard), not exact greys.

   Both footnotes say the guide was "authored from its reference". The guide is cleaner than raw monocular output usually is (crisp channel edges, flat background), so it may have been cleaned up by hand or by script. Unverified.
3. **Relief calls before modelling.** Name every part as raised, recessed or flush, and say which parts sit in front of which. The video's two worked calls: the gem is raised (callout 1) and the blade channel is recessed (callout 2). Check each call against the picture by eye, because the depth model can be fooled by painted highlights.
4. **Build by parts.** blade, guard, grip, pommel, each its own editable piece, with the relief calls deciding which features are cut in and which stand proud. The channel is a real groove in the mesh, not paint. The gem sits forward of the guard face.
5. **Two check renders.** The reference angle, to compare the outline, and a three-quarter view, to show that the depth is real. A front view hides relief; the three-quarter view at 10.87 s shows the channel's walls and the gem's thickness.

Colours sampled from the reference and the result (each a 3 x 3 average; the parts are shaded, so neighbouring samples vary by about 15 levels, and agy's independent read of `#3e424a` and `#1e2b36` for the two blades agrees within that):

| Part | Reference | Their model | Difference |
|---|---|---|---|
| Blade | `#46434e` (grey-violet) | `#1f2b3b` (blue-black) | darker and bluer |
| Channel or gem | `#419f99` / `#7dc8c4` | `#92b5b1` | paler, less saturated |
| Guard | `#939672` | `#b3a47e` | warmer gold |
| Background | `#fffffd` | `#e9eff4` | cool grey render backdrop |

**Their result has faults the method did not catch.** At 2.0 s the model's tip has a barb the reference does not have, and the blade colour drifted. Measured silhouettes (4 fps frames at 2.0, 2.75 and 3.5 s, background-difference mask): the model is 4% shorter (232 against 242 px), its blade about 20% narrower (17 against 22 px at 20% to 35% of the height), its collar zone under the guard wider (20 against 16 px at 70%), its spikes about the same length (within 3 px) but about 2 px wider, and its outline area about 10% smaller. A depth guide gives relief, not outline or colour. Our silhouette score and colour check are still needed beside it.

## 3. What it adds to our modelling notes

| Against [0XKENSE1_NOTES.md](../../modeling/0XKENSE1_NOTES.md) | Verdict |
|---|---|
| Section 2, references you can measure | **Adds** a third kind of reference measurement: relative depth, read from the plate itself. Our references so far give outline (silhouette mask) and size (parts list), never relief. |
| Section 3, parts list before geometry | **Adds** relief calls to the parts list: raised, recessed or flush, and front-to-back order, written and checked before any mesh. |
| Section 4, one part at a time and check renders | **Consistent with** it, not proof of it: card 4's caption names blade, guard, grip and pommel, but the render shown is one front view with no separated parts. |
| Section 4, check render from the reference's view | **Adds** a mandatory three-quarter render. Our checklist renders matched views only, and those hide relief. |
| Section 2, "three or four views, never one" | **Contradicts.** The video claims "from one picture to a 3d model". Our rule stands: the depth guide adds to the views, and it does not replace side and back views. |
| Section 6, silhouette score 0.85 or better | **Confirms by its absence.** The video has no outline score, and its model drifted from the outline. |
| Storm Crown gate ("reliefs never primitives", creator 8 Dec) | **Directly useful.** The creator rejected flat clay reliefs; a depth guide on the gate plate shows which carved parts stand out and how far, before a single block is placed. |

### How it lands in our game

We keep the method: depth guide, relief calls, build by parts, and a three-quarter check. We do not take the look. The video's sword is a flat-coloured, hard-edged stylised prop. Ours stay "stunning": PBR at 2048 through SurfaceAppearance, bevels with Weighted Normals, our own designs. Nothing from the video is copied, including the sword, its name and its colours.

| Target | Concrete change | Files | Done looks like |
|---|---|---|---|
| Reference stage, all hero models | Run Depth Anything V2 **Small** on each creator plate. Save `plate_depth.png` (8-bit, lighter = closer) and `plate_depth.npy` (float) beside the plate's other analysis, at the plate's exact pixel size. | New `tools/modeling/depth_guide.py`; outputs in `work/<asset>/refanalysis/` | The map is at the plate's exact size and its edge offset against the plate is measured and recorded. Pilot target 2 px; enforced only after the Storm Crown and Bellwood pilots show raw output can meet it (the video's guide was hand-authored, raw monocular output is softer). |
| Parts list | Each part in `parts.json` gains `"relief": "raised" / "recessed" / "flush"`, `"in_front_of": [...]` and a depth band read from the map. The session checks each call against the plate by eye and records who checked it. | Each asset's `parts.json` (for example `work/storm-crown/...`, Bellwood `stair_reference*.py` inputs) | Every part visible in the plate has a call. No call is left as a guess. |
| Matched-camera compare | Render a Z (or Mist) pass from the fitted plate camera. Normalise it inside the shared mask to the same convention. Score the depth order and the sign of every call. Add a depth panel to the side-by-side sheet. | `work/storm-crown/compare_gate_plate.py` (extend), or a shared `tools/modeling/compare_depth.py` | The sheet shows plate, depth guide, our depth and a difference map, with silhouette IoU, Spearman rho and a count of call mismatches printed. |
| Check renders | Add a three-quarter render (yaw 35 degrees, pitch 15 degrees, same lighting; our house choice, not from the video) beside the matched view, at 768 px. For large assets (landmarks, gates, stairs) add three-quarter close-ups of each hero relief zone, framed like the video's guard close-up at 10.87 s, since a whole-object view at 768 px cannot resolve carved walls. | Each build script's render step | Every model report has both renders, plus the relief close-ups for large assets. Recessed features show walls; raised ones show thickness. |
| Storm Crown gate | First user and depth pilot. Depth guide on `kit_03_crown_gate.jpg`, then relief calls for the carved panels, then rebuild the reliefs as real geometry. | `tools/blender/landmarks/storm_crown_gate.py`, `work/storm-crown/` | IoU 0.85 or better and zero call mismatches (hard gates); rho and edge offset recorded against the 0.80 and 2 px pilot targets; three-quarter render and relief close-ups approved beside the plate. |
| Bellwood temple stair | Depth pilot on a painted plate. Depth guide on `creator-stair-reference.png` to fix the front-to-back order of the stair tiers, plinths, guardians and tree. | `assets/source/landmarks/bellwood_temple_colossal/stair_reference*.py` | Every tier's call matches (hard gate, checked by eye because painted light can fool the model). Rho of our matched-camera Z pass against the guide is recorded against the 0.80 pilot target. |
| Hero weapons and props | Same steps on each weapon reference. | Weapon build scripts | Channels, fullers and inlaid gems are geometry wherever the three-quarter view would show their walls. |

## 4. Ordered work list per owner session

**kense-3d-study** (keeps the notes)
1. Check Depth Anything V2's licences on the repository page and the model cards, and record them with the date in section 13. Acceptance: the table row names the Small checkpoint's licence and marks Base, Large and Giant as not allowed if they are non-commercial.
2. Ask the orchestrator to get the creator's yes to download the Small checkpoint (file name, source and size stated). Acceptance: the yes is quoted in the notes before any download.
3. Add a "Depth guide" entry to section 2 and relief calls to section 3, and append the checklist lines at the end of this file to the checklist. Acceptance: the diff touches only those sections and the checklist.
4. Write `tools/modeling/depth_guide.py` (plate to aligned png and npy) and `tools/modeling/compare_depth.py` (Z-pass render plus plate depth plus mask to rho, call signs and a labelled sheet). Acceptance: run on `creator-stair-reference.png` and `kit_03_crown_gate.jpg`, it writes a map at the plate's size, reports the measured edge offset and rho, and a sheet laid out plate | guide | ours | difference. After both pilots, propose the enforced thresholds (2 px and 0.80 are pilot targets) to the orchestrator with the measured values.

**Every Blender model session** (after loading `blender-director` and `blender-modeler`)
1. Storm Crown gate reliefs: guide, calls, rebuild, compare. Acceptance: one render sheet showing IoU 0.85 or better and zero call mismatches, rho printed beside its 0.80 pilot target, and the three-quarter render plus relief close-ups beside the plate.
2. Bellwood stair and foundations: guide on the creator's stair reference, tier calls, compare from the matched camera. Acceptance: the same numbers on the sheet (IoU and call mismatches as gates, rho as pilot), plus the three-quarter render and close-ups.
3. Every new hero model: the depth guide and relief calls go in before geometry. Acceptance: the model report opens with the guide, the call table and who checked it.
4. Existing hero props on their next touch: add the three-quarter check render. Acceptance: the render exists in the report and any feature painted on that should be cut in is listed and fixed.

## 5. Review rubric for agy-worker and codex-worker

Compare our renders and sheets with these video sheets. Each question is yes or no.

1. Is there a depth guide at the plate's exact size, lighter = closer? Measure the edge offset of a plate overlay and report it. Pilot target 2 px or less: report, do not fail, until the pilots set the enforced value.
2. Does every part visible in the plate have a raised, recessed or flush call with an in-front-of list, and a named checker? Count the parts with no call; pass at 0.
3. Does our matched-camera depth agree with the guide in order? Spearman rho inside the shared mask. Pilot target 0.80 or better: report, do not fail, until the pilots set the enforced value.
4. Does every relief call have the same sign in the guide and in our render? Count the mismatches; pass at 0.
5. Is the outline still right? Silhouette IoU from the matched camera; pass at 0.85 or better.
6. Is there a three-quarter render (yaw about 35 degrees, pitch about 15 degrees) at 768 px beside the matched view, and for large assets a three-quarter close-up of each hero relief zone? Yes or no.
7. In that view, do recessed features have visible walls and raised features visible thickness, as the channel and gem do at 10.87 s? Measure recess depth and proud height in centimetres against the depth band in the parts list.
8. Are features bigger than the bevel width built as geometry, not left to the normal map or paint? List any that are only paint.
9. Do the sampled colours match the plate (not drift as the video's blade did from `#46434e` to `#1f2b3b`)? Report the hex of each main part beside the plate's.
10. Does the material meet our bar: SurfaceAppearance at 2048, bevels with Weighted Normals, no flat toon fills, and, on any bronze part, aged dark bronze with no green? Yes or no (the bronze clause is not applicable where there is no bronze).

## 6. Conflicts with the standing rules, and what is unverified

**Conflicts**
- **Licence.** From memory, and **to verify** on the repository page: the Depth Anything V2 code and the **Small** checkpoint are Apache-2.0, while the **Base, Large and Giant** checkpoints are CC-BY-NC-4.0. NC is never allowed, so only Small may be used. Apache-2.0 is not named in CLAUDE.md's allowed list (CC0, CC-BY, MIT-style), but section 13 of the notes already accepts Apache-2.0 tools (OpenCV, `<model-viewer>`). The orchestrator should confirm that it counts as MIT-style. The depth maps are made from our own plates, so they are our output. No code from the repository is copied into ours.
- **Downloading the checkpoint** is a download and needs the creator's yes, with file name, source and size, before anyone fetches it.
- **"From one picture"** contradicts our "three or four views, never one" rule. Our rule wins. The guide supplements the views and never stands in for side and back views.
- **The look.** The video's flat, hard-edged stylised prop falls short of "stunning". We take the method only.
- **The video's prompt** asks for a single editable model in one go. Our rules say one part per script and session, three fix rounds, and the mandatory Blender skills. Our rules win.

**Unverified**
- The speech: there was no transcript, because no speech-to-text backend is installed. The method is read from the cards.
- Whether the guide shown is raw Depth Anything output or was cleaned up afterwards (both footnotes say it was "authored from its reference").
- Whether the Small checkpoint runs at a usable speed on this PC's CPU (15.1 GB RAM). Not tested.
- Monocular depth on painted plates (the Bellwood stair reference is a painting) can mistake painted light for relief. That is why each call is checked by eye. How reliable it is on our plates is untested.
- Monocular depth is relative, not metric. Only order and sign are compared, never absolute distances. Sizes still come from the parts list.
- The 2 px edge offset and rho 0.80 are pilot targets, and yaw 35, pitch 15 and 768 px are house choices; none comes from the video. The video's guide is hand-authored (both footnotes), so raw Depth Anything output on our plates may not reach them. The pilots on the Storm Crown gate and Bellwood stair plates set the enforced values.

## Checklist lines ready to append to 0XKENSE1_NOTES.md

17. Depth guide: run Depth Anything V2 **Small** only (licence checked; never the NC checkpoints) on each plate. Save an aligned greyscale map, lighter = closer, at the plate's pixel size, and record its edge offset (pilot target 2 px until the pilots set the enforced value).
18. Relief calls: before geometry, every visible part in `parts.json` is marked raised, recessed or flush, with what it sits in front of and a depth band. Each call is checked against the plate by eye, and the checker is named.
19. Depth check: render a Z pass from the matched camera. Zero relief-call sign mismatches and silhouette IoU 0.85 or better are gates. Record Spearman rho against the guide inside the shared mask (pilot target 0.80 until the pilots set the enforced value).
20. Three-quarter render (yaw about 35 degrees, pitch about 15 degrees, 768 px) beside every matched view, plus three-quarter close-ups of each hero relief zone on large assets. Recesses show walls and raised parts show thickness; anything larger than the bevel width is geometry, not paint.
21. One picture is never enough: the depth guide adds to the front, side and back views and does not replace them.

## agy second review, 10 Dec 2026

agy-worker reviewed these notes from the contact sheets alone; an Opus reviewer settled each claim against the extracted frames (`f4/`, `burst/`, `cards/`, `audio.wav`) with Pillow and numpy. Regions are named in each line.

- Middle title icon is the sword's depth guide, not a figure: **confirmed** (4 fps frame at 0.0 s, icon crop x 120-370, y 50-180, enlarged: the guard and grip of the guide). Table row fixed.
- Card sits "below the title" over "the top third": **confirmed in part.** The title disappears when the cards start. agy's span of 8% to 47% is **refuted**: white-pixel rows put the pill top at y 128-132 and the card bottom at y 463-475 of 854 (about 16% to 55%) on the 2, 6, 12, 15 and 18 s frames. Section 1 fixed.
- Grip depth is darker than the blade, about `#727272`-`#888888`: **refuted.** Grey profiles across the guide (6.0 s frame, rows 350-370, x 300-336; 12.0 s zoomed guide, rows 360-390, x 135-186) give a grip core of 170 to 185, against a blade flat of about 105 to 165 and a guard of 220 to 244. `#b2b2b2` stands; an error note was added.
- Model's crown spikes are wider, and the whole silhouette drifted thicker: **spikes confirmed (about 2 px wider), whole-silhouette claim refuted.** Background-difference masks on the 2.0, 2.75 and 3.5 s frames (reference x 110-200, model x 280-370, y 188-445): the model is 4% shorter, its blade about 20% narrower and its area about 10% smaller; only the collar zone is wider (20 against 16 px). "Spikes shorter" is not supported (within 3 px), so it was replaced with the measurements.
- 4 fps sheet stamps disagree with the bursts by about 3 frames: **confirmed.** Pixel matching finds each 4 fps tile identical to the burst frame 3 to 4 frames later (src#30 tile equals burst src#33; mean difference 1.8 against 43 or more for the others). The bursts and the table are right; a warning was added to the sheet list.
- Source handle `@oddblockstudios` omitted: **confirmed** (watermark on every tile, end-card search bar). Added to the Origin row as provenance only.
- Callout badges sit on both panels: **confirmed;** agy's "dark grey" for badge 2 is **refuted** (it is pale blue on `cards/card_t12.0.png`). Card 3 row updated.
- Spiked crown reads darker (farther) in the guide: **confirmed** (12.0 s zoomed guide rows 285-315: spikes 15 to 70 grey, blade 100 to 190). Row added to the depth table.
- The three-quarter view is a close-up crop, so large assets need relief close-ups: **confirmed** (card 3 at 10.87 s is a guard close-up). Close-ups added to the check-render row, rubric item 6, checklist line 20 and the Storm Crown and Bellwood acceptance.
- Card 4 shows no part separation: **confirmed** (`cards/card_t15.0.png`: one front render, the caption alone names the parts). Card 4 row and the section 3 verdict ("Confirms" became "Consistent with") changed.
- The guide is hand-authored, so the 2 px and rho 0.80 gates are untested on raw output: **confirmed.** Both are now pilot targets that are reported, not failed, until the Storm Crown and Bellwood pilots set enforced values. Zero call mismatches and IoU 0.85 stay hard gates.
- Rubric item 10's bronze clause applies to every model: **confirmed.** Scoped to bronze parts.
- Audio claims unsupported: **refuted for the numbers, confirmed for the caveat.** `audio.wav` reproduces every level (RMS -18.5 dB, peak 0 dB, longest quiet run 0.15 s before 19 s, sting -6.7 dB). "Nothing depends on the speech" was softened: a transcript is still wanted.
- Frame-difference and 3 x 3 colour values cannot be confirmed from JPEG sheets: **frame difference confirmed as a hard cut, numbers corrected;** whole-frame differences on the burst JPEGs are 24 to 117 on the cut frame and 13 or less elsewhere, replacing "39 to 69" and "under 12". **Colours confirmed** within about 15 levels (blade profiles at y 250 and 270 on the 2.0 s frame); an error note was added. agy's own `#3e424a` / `#1e2b36` / `#b5a57a` agree.
- Depth Anything V2 licences are from memory: **already labelled "to verify"**; it stays an open blocker for kense-3d-study item 1. No change.
- Thresholds (2 px, rho 0.80, 35/15 degrees, 768 px, bevel width) are not from the video: **confirmed.** The first two became pilot targets; the angles and size are labelled house choices in section 3 and the unverified list.
