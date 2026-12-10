# 01 Models: the "Depth Method" video (creator reference, 10 Dec 2026)

Creator's note on the video: "this video is about blender models looking better". Watched by the Opus watcher for group 01_models on 10 Dec 2026. Owners: every Blender model session; `kense-3d-study` keeps [0XKENSE1_NOTES.md](../../modeling/0XKENSE1_NOTES.md).

Source file: `C:/Users/disha/Downloads/v12044gd0000dccs2pfog65qkeuqke8g.mov`. Frames and sheets: `C:/Users/disha/Downloads/asura-creator-videos/01_models/`.

| Property | Value |
|---|---|
| Duration | 23.12 s (693 frames, 0-692; ffprobe nb_frames) |
| Video | H.264, 480 x 854 portrait, 30 fps |
| Audio | AAC, 44.1 kHz stereo, mean -18.5 dB, peak 0 dB |
| Origin | TikTok repost; the end card names the account |

Sheets for agy-worker and codex-worker (every tile stamped with time and source frame number):
- `v12044gd0000dccs2pfog65qkeuqke8g_sheet_01..06.jpg`: the whole video at 4 fps (92 frames, 16 per sheet).
- `v12044gd0000dccs2pfog65qkeuqke8g_burst_t{0.8,4.5,10.6,13.5,17.0,18.8}_sheet_01.jpg`: 30 fps bursts over each card change.
- `v12044gd0000dccs2pfog65qkeuqke8g/cards/card_t*.png`: each card cropped and enlarged 3x so its text can be read.

## 1. What the video shows

A man in a dark hood talks to a phone camera under a ceiling vent. Below the title, a white card sits over the top third of the frame and explains one method in five steps. Every card change is a hard cut in one frame, with no fade (measured: mean frame difference 39 to 69 levels on the cut frame, under 12 on every other frame of each 0.5 s burst).

| Time (s) | Source frames | On screen (text read exactly) |
|---|---|---|
| 0.00-1.07 | 0-32 | Three app icons (Claude's mark, a grey depth image of a figure, the Blender logo). Title "The Depth Method", subtitle "(show claude what sticks out)". |
| 1.10-4.73 | 33-142 | Card "from one picture to a 3d model". Left "reference image": a stylised dark sword with a teal channel, gold guard and teal gem. Right "finished 3d model": the Blender render of it. |
| 4.77-10.83 | 143-325 | Card "how to read a depth map". Left "original picture", right "riftblade depth guide" (white sword on black). Under it a black-to-white ramp labelled "darker = farther" and "lighter = closer". Footnote: "riftblade guide authored from its reference". |
| 10.87-13.70 | 326-411 | Card "what sticks out?". Left "riftblade depth guide", zoomed on the guard; right "blender model", a three-quarter close-up of the guard. Callouts: "1 raised gem", "2 recessed blade channel". Footnote: "depth guide authored from the reference". |
| 13.73-17.23 | 412-517 | Card "build it in blender". "picture + depth guide" side by side, an arrow, then "editable 3d model". Caption: "blade · guard · grip · pommel". |
| 17.27-19.07 | 518-572 | Card "copy this prompt", headed "claude code". Text below. |
| 19.10-23.12 | 573-692 | TikTok end card (logo, then a search bar with the account name). |

The prompt card at 17.27-19.07 s reads in full:

> Run Depth Anything V2 Small locally on my attached reference. Save an aligned grayscale depth map.
> https://github.com/DepthAnything/Depth-Anything-V2
> Before modeling, mark what's raised, what's recessed, and which parts sit in front. Check those calls against the reference.
> Use the depth guide to build one editable Blender model. Render the reference angle and a three-quarter view so I can check the outline and depth.

**Speech.** One male voice talks with no break from 0.0 to about 19.0 s (no gap longer than 0.25 s below -35 dB). A loud sting at 19.0-19.5 s (-6.7 dB RMS) marks the TikTok outro, then silence from 20.1 s to the end. There is no transcript: the video-analyzer `get_transcript` tool reported no speech-to-text backend, and Whisper is not installed. The cards carry the method in full, so nothing above depends on the speech. Whether a music bed sits under the voice is unverified.

## 2. The technique, step by step

1. **One reference picture.** A clean front view of the object on a plain light background (`#fffffd`), the whole object in frame.
2. **Depth guide.** Run a monocular depth model (Depth Anything V2, the Small checkpoint) on that picture and save a greyscale map at the same pixel size and alignment. Convention: **lighter = closer, darker = farther**, background pure black. Values sampled from the guide at 6.0 s:

   | Region | Grey | Reading |
   |---|---|---|
   | Background | `#000000` | farthest |
   | Blade flat | `#8a8a8a` | base plane |
   | Blade channel | `#4f4f4f` | 59 levels darker than the blade: recessed |
   | Grip | `#b2b2b2` | in front of the blade |
   | Guard and gem | `#e8e8e8` | 94 levels lighter than the blade: closest, sticks out most |

   Both footnotes say the guide was "authored from its reference". The guide is cleaner than raw monocular output usually is (crisp channel edges, flat background), so it may have been cleaned up by hand or by script. Unverified.
3. **Relief calls before modelling.** Name every part as raised, recessed or flush, and say which parts sit in front of which. The video's two worked calls: the gem is raised (callout 1) and the blade channel is recessed (callout 2). Check each call against the picture by eye, because the depth model can be fooled by painted highlights.
4. **Build by parts.** blade, guard, grip, pommel, each its own editable piece, with the relief calls deciding which features are cut in and which stand proud. The channel is a real groove in the mesh, not paint. The gem sits forward of the guard face.
5. **Two check renders.** The reference angle, to compare the outline, and a three-quarter view, to show that the depth is real. A front view hides relief; the three-quarter view at 10.87 s shows the channel's walls and the gem's thickness.

Colours sampled from the reference and the result (each a 3 x 3 average):

| Part | Reference | Their model | Difference |
|---|---|---|---|
| Blade | `#46434e` (grey-violet) | `#1f2b3b` (blue-black) | darker and bluer |
| Channel or gem | `#419f99` / `#7dc8c4` | `#92b5b1` | paler, less saturated |
| Guard | `#939672` | `#b3a47e` | warmer gold |
| Background | `#fffffd` | `#e9eff4` | cool grey render backdrop |

**Their result has faults the method did not catch.** At 2.0 s the model's tip has a barb the reference does not have, the guard's upward spikes are shorter, and the blade colour drifted. A depth guide gives relief, not outline or colour. Our silhouette score and colour check are still needed beside it.

## 3. What it adds to our modelling notes

| Against [0XKENSE1_NOTES.md](../../modeling/0XKENSE1_NOTES.md) | Verdict |
|---|---|
| Section 2, references you can measure | **Adds** a third kind of reference measurement: relative depth, read from the plate itself. Our references so far give outline (silhouette mask) and size (parts list), never relief. |
| Section 3, parts list before geometry | **Adds** relief calls to the parts list: raised, recessed or flush, and front-to-back order, written and checked before any mesh. |
| Section 4, one part at a time and check renders | **Confirms** it; the video builds blade, guard, grip and pommel as separate editable parts. |
| Section 4, check render from the reference's view | **Adds** a mandatory three-quarter render. Our checklist renders matched views only, and those hide relief. |
| Section 2, "three or four views, never one" | **Contradicts.** The video claims "from one picture to a 3d model". Our rule stands: the depth guide adds to the views, and it does not replace side and back views. |
| Section 6, silhouette score 0.85 or better | **Confirms by its absence.** The video has no outline score, and its model drifted from the outline. |
| Storm Crown gate ("reliefs never primitives", creator 8 Dec) | **Directly useful.** The creator rejected flat clay reliefs; a depth guide on the gate plate shows which carved parts stand out and how far, before a single block is placed. |

### How it lands in our game

We keep the method: depth guide, relief calls, build by parts, and a three-quarter check. We do not take the look. The video's sword is a flat-coloured, hard-edged stylised prop. Ours stay "stunning": PBR at 2048 through SurfaceAppearance, bevels with Weighted Normals, our own designs. Nothing from the video is copied, including the sword, its name and its colours.

| Target | Concrete change | Files | Done looks like |
|---|---|---|---|
| Reference stage, all hero models | Run Depth Anything V2 **Small** on each creator plate. Save `plate_depth.png` (8-bit, lighter = closer) and `plate_depth.npy` (float) beside the plate's other analysis, at the plate's exact pixel size. | New `tools/modeling/depth_guide.py`; outputs in `work/<asset>/refanalysis/` | Overlaying the map on the plate puts every edge within 2 px. |
| Parts list | Each part in `parts.json` gains `"relief": "raised" / "recessed" / "flush"`, `"in_front_of": [...]` and a depth band read from the map. The session checks each call against the plate by eye and records who checked it. | Each asset's `parts.json` (for example `work/storm-crown/...`, Bellwood `stair_reference*.py` inputs) | Every part visible in the plate has a call. No call is left as a guess. |
| Matched-camera compare | Render a Z (or Mist) pass from the fitted plate camera. Normalise it inside the shared mask to the same convention. Score the depth order and the sign of every call. Add a depth panel to the side-by-side sheet. | `work/storm-crown/compare_gate_plate.py` (extend), or a shared `tools/modeling/compare_depth.py` | The sheet shows plate, depth guide, our depth and a difference map, with silhouette IoU, Spearman rho and a count of call mismatches printed. |
| Check renders | Add a three-quarter render (yaw 35 degrees, pitch 15 degrees, same lighting) beside the matched view, at 768 px. | Each build script's render step | Every model report has both renders. Recessed features show walls; raised ones show thickness. |
| Storm Crown gate | First user. Depth guide on `kit_03_crown_gate.jpg`, then relief calls for the carved panels, then rebuild the reliefs as real geometry. | `tools/blender/landmarks/storm_crown_gate.py`, `work/storm-crown/` | IoU 0.85 or better, rho 0.80 or better, zero call mismatches, three-quarter render approved beside the plate. |
| Bellwood temple stair | Depth guide on `creator-stair-reference.png` to fix the front-to-back order of the stair tiers, plinths, guardians and tree. | `assets/source/landmarks/bellwood_temple_colossal/stair_reference*.py` | The tier order in our matched-camera Z pass agrees with the guide (rho 0.80 or better) and every tier's call matches. |
| Hero weapons and props | Same steps on each weapon reference. | Weapon build scripts | Channels, fullers and inlaid gems are geometry wherever the three-quarter view would show their walls. |

## 4. Ordered work list per owner session

**kense-3d-study** (keeps the notes)
1. Check Depth Anything V2's licences on the repository page and the model cards, and record them with the date in section 13. Acceptance: the table row names the Small checkpoint's licence and marks Base, Large and Giant as not allowed if they are non-commercial.
2. Ask the orchestrator to get the creator's yes to download the Small checkpoint (file name, source and size stated). Acceptance: the yes is quoted in the notes before any download.
3. Add a "Depth guide" entry to section 2 and relief calls to section 3, and append the checklist lines at the end of this file to the checklist. Acceptance: the diff touches only those sections and the checklist.
4. Write `tools/modeling/depth_guide.py` (plate to aligned png and npy) and `tools/modeling/compare_depth.py` (Z-pass render plus plate depth plus mask to rho, call signs and a labelled sheet). Acceptance: run on `creator-stair-reference.png`, it writes a map whose edges sit within 2 px of the plate's, and a sheet laid out plate | guide | ours | difference.

**Every Blender model session** (after loading `blender-director` and `blender-modeler`)
1. Storm Crown gate reliefs: guide, calls, rebuild, compare. Acceptance: one render sheet showing IoU 0.85 or better, rho 0.80 or better, zero call mismatches, and the three-quarter render beside the plate.
2. Bellwood stair and foundations: guide on the creator's stair reference, tier calls, compare from the matched camera. Acceptance: the same three numbers on the sheet, plus the three-quarter render.
3. Every new hero model: the depth guide and relief calls go in before geometry. Acceptance: the model report opens with the guide, the call table and who checked it.
4. Existing hero props on their next touch: add the three-quarter check render. Acceptance: the render exists in the report and any feature painted on that should be cut in is listed and fixed.

## 5. Review rubric for agy-worker and codex-worker

Compare our renders and sheets with these video sheets. Each question is yes or no.

1. Is there a depth guide at the plate's exact size, lighter = closer? Measure the edge offset of a plate overlay; pass at 2 px or less.
2. Does every part visible in the plate have a raised, recessed or flush call with an in-front-of list, and a named checker? Count the parts with no call; pass at 0.
3. Does our matched-camera depth agree with the guide in order? Spearman rho inside the shared mask; pass at 0.80 or better.
4. Does every relief call have the same sign in the guide and in our render? Count the mismatches; pass at 0.
5. Is the outline still right? Silhouette IoU from the matched camera; pass at 0.85 or better.
6. Is there a three-quarter render (yaw about 35 degrees, pitch about 15 degrees) at 768 px beside the matched view? Yes or no.
7. In that view, do recessed features have visible walls and raised features visible thickness, as the channel and gem do at 10.87 s? Measure recess depth and proud height in centimetres against the depth band in the parts list.
8. Are features bigger than the bevel width built as geometry, not left to the normal map or paint? List any that are only paint.
9. Do the sampled colours match the plate (not drift as the video's blade did from `#46434e` to `#1f2b3b`)? Report the hex of each main part beside the plate's.
10. Does the material meet our bar: SurfaceAppearance at 2048, bevels with Weighted Normals, no flat toon fills, and dark bronze with no green verdigris? Yes or no.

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

## Checklist lines ready to append to 0XKENSE1_NOTES.md

17. Depth guide: run Depth Anything V2 **Small** only (licence checked; never the NC checkpoints) on each plate. Save an aligned greyscale map, lighter = closer, at the plate's pixel size, with edges within 2 px.
18. Relief calls: before geometry, every visible part in `parts.json` is marked raised, recessed or flush, with what it sits in front of and a depth band. Each call is checked against the plate by eye, and the checker is named.
19. Depth check: render a Z pass from the matched camera. Spearman rho against the guide inside the shared mask must be 0.80 or better, with zero relief-call sign mismatches. Silhouette IoU 0.85 or better still applies.
20. Three-quarter render (yaw about 35 degrees, pitch about 15 degrees, 768 px) beside every matched view. Recesses show walls and raised parts show thickness; anything larger than the bevel width is geometry, not paint.
21. One picture is never enough: the depth guide adds to the front, side and back views and does not replace them.
