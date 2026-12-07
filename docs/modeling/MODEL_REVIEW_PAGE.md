# Model review page

`tools/review/make_review_page.py` turns one GLB, or two side by side, into a single HTML page the creator can open without Blender or Studio. Use it for approval rounds and for the matched before/after proofs that boss decimation needs.

## What the page shows

- The model, lit with a soft room light, a warm key and two coloured rim lights, so dark bronze and black scales still read.
- Two models on one shared camera when you give two files. Orbit one and both turn. Each is centred, with its base on the floor.
- Shading buttons: Lit, No normal map (shows what the baked normal map adds), Clay (shape only) and Wireframe (topology).
- Dark, grey and light backdrops, Spin and Reset view, and a clip menu when the GLB carries animation.
- The numbers we judge models by: total triangles and the change against the first model, the largest mesh, every mesh flagged near or over the 18,000–20,000 sub-mesh rule, materials, each texture's size against 2048, clips and height.

## Use

```powershell
python tools/review/make_review_page.py assets/github/optimized/AsuraGuardianLion.glb assets/github/optimized/AsuraGuardianLion_LOD1.glb --labels "LOD0" "LOD1" --title "Guardian lion, LOD0 and LOD1"
```

- Output goes to `work/review/<name>.html` unless you pass `--out`.
- One file gives a single-model page with the label "Model".
- Export the model from Blender as GLB (glTF binary) with its textures packed.

## Sharing it with the creator

Publish the HTML as a private artifact with `publish_files` (`as: index.html`), then give the creator the link. The page loads three.js r170 (MIT) from cdn.jsdelivr.net, which artifacts allow, so it needs a network connection.

- The GLBs are embedded as base64, which adds about a third to their size. An artifact file is capped at 32 MiB, and the script warns when a page passes it.
- For bigger models, pass `--separate`. It writes a folder with `index.html` and the GLBs beside it; publish all of the files. A separate-files page will not open from disk by double-click, because browsers block local fetches; serve the folder (`python -m http.server --directory <folder>`) to view it locally.

## Origin

The idea came from reviewing ruizitoestudioso-png/Blender-in-html (section 14 of `0XKENSE1_NOTES.md`). That repository has no licence, so none of its code is used here. This page is our own, built on three.js (MIT).
