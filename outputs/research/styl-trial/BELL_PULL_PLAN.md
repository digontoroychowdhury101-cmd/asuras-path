# STYL trial: the bell-rope pull

The creator, 4 Dec 2026: "you have still yet to use styl editor and try it out, it is in the plugins section in robloxstudio, have an agy-worker audit whatever you do because it can watch video and listen to sound"

## Why this task

Ringing an ossuary bell (`BellService`, prompt "Ring", 0.4 s hold) moves the bell, but the player does nothing on screen. This trial gives the player a rope pull, authored in STYL's Animator.

## Timing, from `BellSwing`

| Bell | Swing added by one pull from rest | First strike after the prompt fires |
|---|---|---|
| GreatBell (period 3.4, damping 14, strike 18°) | 19.2° | about 0.83 s |
| MourningBell (period 1.7, damping 7, strike 12°) | 14.4° | about 0.42 s |

## The clip: `BellPull`, R15, about 1.4 s, Action priority, not looped

| Time | Pose |
|---|---|
| 0.00 | Both hands up on the rope, chest open, weight on the back foot. During the 0.4 s hold, the prompt has already shown intent. |
| 0.10 | Anticipation: a slight rise onto the toes, elbows straight. |
| 0.30 | The pull: hands drive down to the chest, knees bend, hips drop, head dips. This is the heaviest frame. |
| 0.42 | Settle at the bottom, arms still loaded. The mourning bell strikes here. |
| 0.83 | The great bell strikes: a small recoil through the shoulders and head. |
| 1.10 | Release: hands open and lift, weight comes back up. |
| 1.40 | Neutral, ready to move. |

Arcs on the hands, overlap on the head and spine, and no sliding feet (the root stays put).

## Steps

1. In Studio, under `work/studio.lock`, spawn a temporary R15 rig near a bell. Open STYL Animator (Plugins tab) and author `BellPull` from the table above.
2. Export it and upload it as an Animation asset owned by the experience's creator, through Studio's own dialog. Record the ID.
3. Wire it: the client plays `BellPull` on the local character when its own ring prompt fires. No server change is needed for animation replication, because Animator replicates the character's tracks. Add a pure test for the timing table.
4. Video capture in Play: a single-client pull on each bell, plus a two-player capture in which one player rings while the other watches.
5. agy-worker audit: it watches the video and listens to the audio for pull weight, foot sliding, sync between the pull and the strike, and the sound of v3b, and returns findings.
6. Clean the place before any save: delete `ServerStorage.StylAnimator`, the temporary rig and any `RBX_ANIMSAVES` entry.

## Results, 5 Dec 2026 (orchestrator, Studio v373)

- **Authored in STYL Animator.** The keyframes from the table above went in through `RBX_ANIMSAVES` on a temporary R15 rig, imported with STYL's "Show them" and played back in STYL (84 frames at 60 fps, 15 animated tracks). STYL's File > Export > Export to Roblox opened Studio's own upload dialog.
- **Uploaded:** "AsurasPath BellPull", `rbxassetid://127499684881582`, creator Me. `BellPull.animationId` now holds it, and test_bell_pull still passes 21/0.
- **Single-client Play check, PASS.** A temporary tagged GreatBell stood away from other prompts. Pressing Z fired `OssuaryBellPrompt`, and in the same frame the client played the clip (length 1.40 s, Action priority). The server then rang the bell at 19.2°.
  - Joint samples follow the key table: shoulder 172° on the rise, 42° at the 0.30 pull, 32° at the settle, then a release back to rest.
  - Video: `captures/bellpull_prompt_single_client_2026-12-05.mp4`.
- **Not yet done:**
  - No ossuary bells are placed in the world yet; the Frost_OssuaryBellTower is waiting on upload. So a check on each real bell, and the MourningBell timing, waits for placement.
  - The two-player capture (one player rings, one watches) is not done.
- **Queued agy-worker audit**, for after its quota resets at about 8 Dec 22:00. It should watch the video and listen to it for:
  - pull weight;
  - foot sliding;
  - whether the pull lands before the strike;
  - the v3b bell sound.
  Run it again on the two-player capture once the tower is placed.
- **Clean-up:** `StylAnimator` (STYL rewrote it once after the first delete), `RBX_ANIMSAVES`, the rig and the temporary bell were removed. PreSaveAssetCheck PASS (49 checks); saved to Development v373.
- **Fix that came with this:** Studio already had the new `Bells` client script, which waits for `BellPull`, but the module itself was missing. Bells would have stalled in Play; v373 now carries the module.
