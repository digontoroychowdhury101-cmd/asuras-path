# Status report, Friday 11 December 2026

Written by the orchestrator at about 03:20 on 11 Dec. It covers 9 Dec 12:45 to now. You paused every chat at 10 Dec 21:17 and said "Keep going." at about 03:10 today. All chats are running again. The 9 Dec report ([FINAL_REPORT_2026-12-09.md](FINAL_REPORT_2026-12-09.md)) stops at 12:44 on 9 Dec; the usage limit cut it off (section 5).

Sources: git on `origin/ux/onboarding-overhaul`, the orchestrator's running notes, `work/STUDIO_QUEUE.md` from its 11 Dec resume line, and `PROJECT_STATE.md`. Where a source and git disagree, git wins and the report says so.

One thing to know first. The notes say the Development place was v572 at the pause. When canon-world opened it at 03:12 today, Studio read version 580. Nobody has yet found out what made versions 573 to 580. canon-world found 13 scripts in v580 that differ from our code and left them untouched. Nobody saves the place until those and the 22 material variants are compared. Nothing has been published.

## 1. Decisions waiting for you

Each line is one question. "Provisional" means the orchestrator has already picked an answer so work can move. You can overturn any of them.

1. Hotbar: what did you mean by intricate? The lion end cap is rejected. game-ui is studying reference UIs and will bring you three directions, with no figurine. After that, the seven questions in the spec's section 13. This unblocks all hotbar art.
2. Drust's ears: should Drust (VenerableBaize) get ear bones? It needs a change to his skeleton and to how his skin follows it, and a body re-upload later. Nothing is built until you answer.
3. Hit freeze: how long should a hit freeze? The reference video holds about 133 ms and we hold 40 ms. Three captures (40, 50 to 100, and 67 to 133 ms) are queued. You pick after you see them. This unblocks Combat's pilot branch and the hit sounds.
4. Blood moon (provisional): it opens the second phase of Hester (SovereignWu), lasts 9 to 10 s, and you keep the camera. Keep that? It is not wired into combat yet.
5. Hester's mask: the sheet is with you. For phase 1, pick A Sealed Seer (cinnabar), B Starless Gaze (black) or C Broken Wheel (ivory); the orchestrator and Wu lean to A. For phase 2: no mask, or a broken remnant over the brow and eyes? Provisional: the mask breaks at Vow Unmade. The chosen mask gets a detail pass before any upload ask.
6. Hester's clips: upload her 26 flight and teleport clips (plus Death and reactions) after you see the preview? The preview runs in her Studio slot this morning.
7. Skarn's effect textures (seven, held): you said "After I see it". The first side-by-sides are done but fall well short of the references (agy scored them 1 to 4 out of 10), so they were not sent to you. Next is DescendingThunder rebuilt to reference level on a copy of Skarn's court, then the other moves. You get the upload ask after you see a passing redo.
8. Swipe sounds: upload the three swipe whooshes and the tip glint together with the swipe visuals, once styl-vfx has a swipe?
9. Bellwood bark: re-upload the tree with the new bark? Provisional pick: option A at 4 px (the texture sharpness tier), about 229 images and 686 meshes (today it is 620 maps). Pilot 6 and a matched close-up come first.
10. Cairn's body: re-upload Cairn (SlumberingTitan) after the arm is split from the back boulder? The orchestrator read your "titan is fine" as a yes once the fix is proven. Please confirm.
11. Cairn looks near-black: provisional answer is to light his dais first (no upload) and lift his colour map only if he still reads flat. The map lift would need one image upload and your yes.
12. Ossuary glow (provisional): the stronger porch glow is kept. Keep it, or go back to the modest one?
13. Stinger picks (open since 9 Dec): 22 boss stingers with two takes each (6aa18cf2), and pre-roll versions of the 11 short ones (6b66eee6).
14. World look: how far should the world look change go? Only Bellwood has a look pilot so far (9aa812c2).
15. Flash rule (provisional): your effects setting governs boss warnings and other players' effects, and your own hits keep a kit cap (a limit per move set). Codex's notes add a 0.05 flash cap (a limit on how fast the screen may brighten). Cairn's full-floor yellow warning failed the flash check: its brightness jumps 0.16 in one frame against the 0.05 cap, and its ramp is 33 ms instead of 0.35 s. It also skips the comfort setting. styl-vfx is fixing it today. Keep this flash rule?
16. Magic pathway: we read it as spells that chain over several beats, with no change to progression. Is that what you meant?
17. Boss voices: the estimate is ready (a44d58b7, BOSS_VOICE_SFX.md section 4). Per boss: Cairn 322, Drust 57, Hester 512, Skarn 37, Voss 424, Bulwark 155 credits, 1,507 in total, and about 1,200 more if the four speaking bosses get designed voices. 1,322 credits are free until the 14 Dec reset. Choose NOW: 22 sounds plus spoken lines for Cairn, Voss and the Bulwark on library voices, 1,042 credits, inside the floor. Or AFTER the 14 Dec reset: everything with Voice Design, about 2,700 credits (elevenlabs-sfx recommends this).
18. Models: Combat and the orchestrator both run on Fable 5.2. Your 10 Dec rule keeps Fable for hard decisions. Move both to Opus?
19. Shen's 64 clips (open since 9 Dec): they pass the joint rule (00d9f5b9) but are not uploaded. Upload after your check?
20. Two small ones: the access card for the Effekseer effects tool in kense's chat, and a question waiting in the landmark chat (the orchestrator has not read it).

## 2. What you asked for and where it stands

### The 12 reference videos, then four more

- Done: notes for all seven groups and an index (6826ff63). Each was checked against the frames after agy's review (116bcbe0, 29d09876, e1db1eae), then Codex reviewed them (e2ea56c9).
- Done: notes for the four new videos (46abf7f8): the shark rig's follow-through, the five sword swipes, the motion rules, and the moon domain as our blood moon.
- What the study found: the "hotbar" video is a pixel-art speedrun of one slot sprite, so our layout and keys are our own spec in its look. The "cartoon rules" video gives us timing, anticipation and follow-through, not a cel look.
- In flight: owners are working from the lists in INDEX.md.

### Every boss gets its own animation, sound and voice

- Done: one lore sheet per boss with voice direction and sound identity (a686e8f1, c5885087, d890d6df, 09e3e7ae).
- Done: Cairn's 21 clips (b30b0483), uploaded and registered, that is, listed in the game's clip table (5c2131c2). Drust's full set of 30 clips (15 per phase, phase 2 now on its own rig) (a9939684), registered (f3679d91). Skarn's 26 flight clips (617b57c5).
- Done: boss footsteps play on each clip's footfall marker (6abc1261, 61e5e1f5). They stay silent until the step takes are uploaded.
- Done, not uploaded: Hester's 26 flight and teleport clips (3654a186). Voice and SFX auditions for Drust, Hester, Skarn and Cairn's rock magic (149bdc0f, 566b40ed, dae0bd45, 4831d804, c23ec362, 98741f71).
- Uploaded: the 11 boss-music loops (edfdeea8) and Skarn's first 6 sounds (7ced19f2), both approved by Roblox. Still held: the 11 music intros and all the other auditions.
- Gaps: on 10 Dec Hester had no walk set and no reactions of her own. Her flight clips cover part of that. Hester's reactions and Death are authored and being verified for commit (not uploaded). Drust is missing seven slots (guard, light hits, deathblow). Boss voices wait on your choice in decision 17.
- Not confirmed: where Zhao's grip retune stands. The last note (10 Dec 15:41) says 34 of 61 clips were exported.

### Cairn doubled

- Your answer: "Yes, double him", then "Yes, rock grows" (from the forearm; the arm never stretches).
- Done: scale 5.8 with his retune and clips (3048c602). The Titan session saved him into Development v568.
- Done, not live: his rock magic as three server attacks (efb0912d, c094cb29). His fight still uses the old set.
- First take on v572: he deforms, his arm raise reads, and he is huge beside the player. But he renders near-black, and one warning is a flat yellow fill over the whole floor (it fails the flash rule; decision 15).
- Combat first said his three big moves (WorldTremor, CryptHand, MagmaWake) can't be guarded by design, then corrected itself at 03:23: 9 of the 16 hits were ordinary fist strikes you can guard. Guarding them is untested. WorldTremor reaches 240 studs, so it covers the whole hall. Jumping and gliding clear MagmaWake's 9-stud ring for only about 1 s of 4 s, so that answer probably fails. The fix would be to his attack numbers, and Combat sends those to the orchestrator first.
- In flight: the arm and boulder split (in the heavy lane, the one-at-a-time queue for Blender and full test runs). The back boulder smears because his right arm is fused into it.

### Skarn too small and wings still, then "skarn vfx look awful"

- Size: measured fine on 10 Dec at 81 studs long, 14.7 player heights.
- Still wings, first cause: between attacks he flew a lap on a clip with locked wings. Fixed in the v2 clips (617b57c5).
- Still wings, second cause: his skin never moved at all (see section 4). Fixed in the place at v571. The orchestrator watched the 60 fps take: the wings spread, rise, fold and spread again.
- agy's verdict: the wing beat passes, but the flight still looks like hovering on a rail. A rebake adds body heave, a quicker downstroke and a breathing glide. It is in progress and not uploaded.
- Effects: styl-vfx owns the redo. His colours are white-hot with iron-grey arcs, never blue. The first side-by-sides fell short and were not sent to you. DescendingThunder is being rebuilt to reference level on a copy of Skarn's court first. Seven textures are held.

### Hester's lacquered mask

- The mask is a rigid piece on her head bone. Three designs went to the orchestrator first, and nothing is uploaded before your yes.
- The phase 1 mask fits. Phase 2 has a different head, so it gets a remnant or nothing. The sheet has been sent to you (decision 5).

### The hotbar

- Done: the eight-slot row, with Parry and Block merged into Guard, Lock off the bar and two spells (88ccc90a). Also the study and spec (eeb74a13).
- Rejected by you: the first slot look ("boring and not intricate", a08a296e) and the lion end cap.
- In flight: three directions led by reference UIs. Not confirmed that game-ui has read this brief.

### 60 fps floor, 120 the aim

- Your Twins lag report: the 12 to 15 fps came from Studio slowing itself down while its window was in the background. With Studio in front, the same fight held 60 fps. The Twins' meshes cost 0.8 to 1.4 ms of GPU time.
- Scene sweep (faf94824): standing still, every scene holds 60. Only the Bellwood approach misses 120. Two cases fail 60: arriving after a teleport without waiting for the world to load in (worst frame 419 ms), and the title screen while the world builds.
- Done: Bellwood maps now load 64 at a time with retries (43f6508b). In Studio 865 of 865 loaded, where only 112 loaded before.
- Superseded: every boss-fight reading taken before the v571/v572 repair (d9bcea92). The quiet-window rerun is last in the Studio queue on purpose.

### The aqueduct line

- Your answer: "Aqueduct line".
- Done: the spec (af45fe75), the grey blocks (f597ad42) and step 2 from the stills (cacbd6ff). The foothills gap fell from 76 empty cells to 42.
- In flight: a walk in Studio over the water, the decks and the two climbs.
- Not confirmed: whether you have seen the aqueduct stills.

### Scripts over screen control

- Saved as a standing rule and passed to the chats that drive Studio. Nobody has checked that every chat follows it.

### NeDO cloth add-on

- The real repo is zhojyu/nedo, which needs Linux and an NVIDIA card, so it cannot run here. The Blender port (GPL-3, Windows) was checked and installed into Blender 5.3. It is not switched on, and a smoke test passed.
- Wu/Twins does cloth after the mask sheet: Blender cloth first, NeDO for layered cloth. No cloth work has started yet.

### Other asks since 9 Dec

- "Yes, upload them" (Skarn's sounds): 6 uploaded and approved (7ced19f2); the rest wait for upload room.
- "Use agy-worker and codex-worker": both in use. agy looked signed out at 03:25 today and was back at 03:27.
- Ponytail mode, "apply to them too": sent to 12 chats.
- The paused Bellwood fork ("game better fork session has not started"): resumed, now on bark pilot 6.
- "Blender should be reconnected": reconnected 10 Dec at about 20:00.
- Boss music ("Yes, upload"): 11 loops uploaded and wired (edfdeea8).

## 3. What landed

90 commits from 9 Dec 12:45 to a44d58b7 (03:23 today), not counting 54671adc, the 9 Dec report's last update. 14 of them are merges that bring in Combat's separate line of work. Every hash below was checked against git.

- Combat (10, plus the merges): Drust's walking rules and a speed cap. The running charge stays switched off. Hester's two-beat blink. A limit on Drust's MeteorPounce. Music intros. Cairn at 5.8 and his rock magic. Plus test records. (f5b1f5d5, e7029dd0, be233573, 808d1469, e9299d54, 6d6a091a, d6a17885, 9bb6539e, 97226982, efb0912d; landed through a0aa5d33, df6f2392, 3048c602 and c094cb29.)
- Bosses and clips (13): a6ff0d5d, 617b57c5, 5c2131c2, eee65570, 3654a186, b30b0483, f3679d91, a9939684, 3f1483a2, 3102f8e0, ebed840f, 9d983e08, 7849b006.
- Sound (13): edfdeea8, 7ced19f2, 61e5e1f5, 6abc1261, 98741f71, c23ec362, 96c7ec47, 149bdc0f, 2de12511, 566b40ed, dae0bd45, 4831d804, a44d58b7. 149bdc0f and 2de12511 carry the same message.
- Boss lore sheets (4): a686e8f1, c5885087, d890d6df, 09e3e7ae.
- World and map (12): f1884e0d, 70c4da2d, 7cb54fbb, 76fa561b, e44b3d3d, d3a9d361, af45fe75, f597ad42, cacbd6ff, 059c7f7d, 00727b2b, 9aa812c2.
- Performance (6): 031f919c, b055e1da, faa99f71, faf94824, 43f6508b, d9bcea92.
- Effects (3): 7e0523cd, 4059681a, 793438c0.
- Hotbar (3): a08a296e, eeb74a13, 88ccc90a.
- Video study (7): 6826ff63, 116bcbe0, 29d09876, e1db1eae, e2ea56c9, 46abf7f8, 855c8afa.
- Expansion loop (4): 0db3a5ae, fc672753, be352d4b, 6d92a999.
- Depth tools pilot (1): 1393da0f.

Development place saves recorded in the notes and git: v558, v565, v568, v571, v572. None was published. For the 580 reading, see the top of this report.

## 4. Found and fixed

- Frozen boss skins. The tool that builds boss templates (BuildBossTemplate) deleted every mesh joint but one. So Skarn, Drust (both phases), Cairn and Hester (both phases) never deformed in game: the bones moved and the skin stayed still. This was a real cause of "wings still" and of the Titan's glide. Fixed in the place at v571 (Skarn) and v572 (the rest), and in the tool at a6ff0d5d, which also adds a check that fails a template missing a joint. Every boss reading taken before v571/v572 is void (d9bcea92). Shen and the Twins were not affected.
- Drust's walk, run and turn clips never played, because the rules table had no entries for him (f5b1f5d5).
- Bellwood's white patches were texture loads failing and never retried, not a bad bake. Fixed in 43f6508b.
- Roblox name tags showed over all 65 enemies that streamed in late (6d92a999).
- Footsteps preload fix (61e5e1f5).
- A test suite had crashed since e9299d54. Fixed in 9d983e08.
- Bark diamonds on the Bellwood tree: the bark's texture layout was cut into about 1,244 pieces on one chunk. Diagnosed, not fixed. The re-pack waits on decision 9.

## 5. Mistakes and hazards

- On 9 Dec at about 13:16 the weekly limit stopped every chat. The map fixes, the music upload and kense's bake were left unlanded, and both Studio locks stayed held. The 9 Dec report was never updated after 12:44.
- The orchestrator twice said a chat had duplicate waiters (styl-vfx at 20:59, the Titan session at 21:01). Both times it was one waiter plus its parent shell. Both calls were retracted.
- The orchestrator's Skarn brief said azure; Skarn is never blue (corrected 19:33).
- The orchestrator told you shadows explained the Twins' extra triangles; that was wrong (17:40).
- The orchestrator's own test fix (eee65570) and the Cairn pair merge (3048c602) landed without a full verify of their own.
- The Studio queue stalled 15:14 to 16:34 on a missing marker, and styl-vfx's Skarn slot was skipped until 20:56.
- At 20:52 game-ui killed other chats' Studio waiters by matching a name pattern. Three chats lost their place in the queue and had to be re-pointed.
- The Wyrm chat ran Play inside Combat's slot from 20:54 to 20:57. Nothing was saved, and Combat had to retake.
- The hit-freeze captures were spoiled because the title screen was still up. They are queued again (hitfeel2).
- Cairn's clip registration landed without a full verify, and mainline failed its tests from 18:29 to 18:37 on 10 Dec. Fixed by eee65570.
- 3102f8e0 landed from a stale copy and dropped Combat's Drust checks. Restored in ebed840f.
- A Blender path slip left folders under C:\work. The notes call them empty, but only `hotbar-art` is: `claude-bellwood-v22` holds 5 files, `expansion` 1 and `storm-crown` 2 (counted at writing). Check them before you delete anything.
- Combat's sync rewrote MaterialService's 22 material variants in an unsaved Studio session. Studio was closed overnight, which should have thrown that away. The notes say the reopened place was clean. Given the 580 reading and the 13 scripts in v580 that differ from our code, this is not confirmed.
- The hidden Rojo server restarted at 14:13 on 10 Dec through a Windows startup task. On your yes, the task was disabled at 15:26.
- This PC has 15.1 GB of RAM. Two Studio clients on the full overworld push it into heavy disk swapping, so two-player checks are functional only, and frame rates come from real devices.
- From 9 Dec, still open: old test copies may hold links into the real assets, so they must be removed carefully. Zhao's half-finished clip files are not to be committed or uploaded.

## 6. Running now

Studio lane (the one-at-a-time queue for Studio), in order. Each slot waits for the one before it.

1. Done: canon-world's Bellwood look-card after-stills (03:25, nothing saved).
2. Combat: three hit-freeze captures and Cairn's glide-and-dash test, recorded. Next.
3. Titan session: Drust's recorded Play check, and Cairn and Drust side by side in the same light.
4. Wu/Twins: Hester's Play check on her 12 already uploaded clips, plus a preview of five new ones.
5. styl-vfx: a Skarn effects retake if needed, then blood moon look work in the sandbox.
6. Wyrm: a preview of Skarn's rebake in a copy of the place, no upload.
7. Expansion loop: O-03 (the two-player check).
8. Landmark: the aqueduct walk (water, 22 decks, two climbs).
9. perf-lag: quiet-window frame readings, about 55 minutes.

Heavy lane (Blender and full test runs), in order:

1. Done: Wu/Twins' Hester mask renders (sheet sent to you). The Death arm variant has three candidates rendered.
2. Done: Wyrm's Skarn review renders across 5 clips. The motion pops were accepted.
3. Bellwood fork: pilot 6 of the bark at option A.
4. Wu/Twins: verify and commit Hester's reactions and Death, Zhao's anticipations and the mask tools (about 15 min).
5. Titan session: the arm and boulder split and spine ramp, with see-through renders.

## 7. Not checked

- What made the place go from v572 to v580, and whether the MaterialService rewrite got saved in that gap.
- Every boss in game after the joint repair, except Skarn's wings and one Cairn take. That includes Drust, Hester, Cairn's glide and toe slip, and all boss frame rates.
- Skarn's powered flight after the rebake. His new effects. The court, which is still very dark.
- Why Cairn renders near-black, beyond his dark colour map (mean 0.23 against Drust's 0.74).
- RootFollow (the smoothing for boss movement on the client) is still off. Its last Studio rerun failed (b055e1da).
- Real travel arrivals against the 60 fps floor, and the Cairn and Skarn fights.
- The hotbar row in Play. Whether game-ui got the new brief.
- Whether the Effekseer pilot has run.
- The music intros in a real fight (held, not uploaded (edfdeea8)).
- Two players together: O-03 has not run.

## 8. Added at 03:35

- Bellwood light pilot, first Studio check: the olive sky and yellow cast are gone and shade reads blue, but noon is still dark (frame brightness 58.8 to 77.5, target 140 to 170) and sunlit faces came out cool. The same fill washed out the Underhall (sconce wall 36.7 amber to 68.2 blue-grey). Ruled: keep the cool tone to outdoor light only, then a second pass that warms the sun and lifts brightness. You see it after that pass.
- Place version 580: the Titan chat runs a read-only check at the start of its Studio slot (boss joints, leftover test scripts, duplicates, materials). Nobody saves before that is recorded.
- agy: one chat reported a Google sign-in prompt at 03:25. The orchestrator tested agy at 03:30 and it answered, so nothing is needed from you.
- Boss voices: every line is now mapped to the moment it plays (9a13dbba, BOSS_VOICE_SFX.md section 5). Two wiring questions went to Combat: a taunt cue and a wipe flag.
- Skarn's rebaked flight passed a frame-by-frame audit of its five fastest wing moves: fast strokes on one arc, no pose jumps. Not uploaded.
