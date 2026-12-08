# Queue 5e-1: boot-step trap and altar travel, 8 Dec 2026, Studio single-client

The raw data for the 5e-1 entry in `../../BASELINE.md` (section 7) and the 13:43 row of `work/STUDIO_QUEUE.md`'s ledger.

- **Build.** Development v486 as open in Studio, no sync. Digest 398 / 5,871,881 / 852804250 after cleanup (13:50:38),
  the same as the 5d, 18 and 22 rows. HEAD was db023715. Play Solo, Studio focused. Nothing saved.
- **Harness.** PerfQA from HEAD with route `entry`, delay 0 and `PerfQA_CarveProbe`, plus `tools/qa/AltarTravelQA.luau`
  (uncommitted then). Both were injected in Edit before Play and removed from Edit and Play afterwards. Both studio.locks
  were held from 13:43:25 and heavy.lock from 13:44:42, all released at 13:50:57.
- **Boot.** `[Asura] Boot 0.49s to ready; slowest: Sanctuary 0.22s, Overworld 0.15s, World 0.03s, CombatAndDialogue
  0.03s, TutorialPresentation 0.02s`. AsuraReady came at t 1.4; Begin was pressed at server t 24.5 (client t 23.17);
  the player was in control at t 71.3.
- **MicroTrap caught nothing.** It was armed on the server at about t 12.3 with a 200 ms threshold, and its worst step
  was 104 ms. It armed too late for the build steps below, and its one-second settle skipped the t 12.33 step.
- **t 10 to 12: two server steps, and they are the title-screen frames.**
  - The server stepped 498.6 ms at t 11.30 and 498.1 ms at t 12.33, at about 93.5k instances.
  - The client drew 491.8 ms at client t 9.9 and 534.5 ms at client t 11.0, both in the title phase, with client CPU
    of 2.4 and 2.3 ms. The client clock runs 1.38 s behind the server's (client t 0 = server t 1.38), so these are the
    same two moments.
  - Play Solo runs server and client in one process, so a long server step stops the client's frame too. These frames
    come from the server's world build, before the player pressed Begin. On a live server the player would not see
    them as frame drops, but the server would stall for half a second.
  - What built them is not attributed yet. The Overworld log has the altar terrain phase finishing 10.3 s after it
    began, which is the nearest match.
- **t 38 to 41: a cluster of server steps from 64 to 104 ms** (t 38.43 to 41.19, about 103k instances). The client saw
  them at client t 37 with CPU about 3.8 ms, so they are server work. The cluster ends with
  `terrain complete: 4356 tiles ... all 41.6 s after start`.
- **t 54: no step this run.** 5d had a 228 ms step there. SliceDressing finished at 53.6 s.
- **t 75: the basin carve follows the world build, not the player.** The server stepped 96.3 ms at t 76.96, during
  `carve basin` (12.1 ms by the probe, 10,220 cells), 0.9 s after LandmarkWorld reported Bellwood standing (75.9 s).
  The player had control from t 71.3, so the carve is timed by the Bellwood build.
- **Cavern lights.** `carve cavernLights` read 870 ms for 1,357 lights. Since fix 4 that is wall time across slices,
  as in 5d, and no step over 50 ms came near it.
- **Other steps.** 81.4 ms at t 99.69. 136 to 150 ms steps at t 207.2 to 207.8, when `AltarTravelQA` teleported the
  player to Altar_SnowRefuge, followed by the Snowfields biome dressing (854 placements, 3.3 s). That is an arrival cost
  for a far teleport, not the travel intent itself.
- **Altar travel: not measured.** The QA tool placed the player at Altar_SnowRefuge. The Rest prompt there uses Z with
  a 0.4 s hold and a 9-stud range. The first tries pressed E, and the player was 26 studs and then 13 studs away. The
  last try held Z at 5 studs, but the altar menu did not open before the 13:58 cap. It moves to 5e-2.
- **PerfBudget.** Its own `scan=` cost grew from 5.7 ms to 22.2 ms as the world filled (642 to 24.5k tracked
  instances). It also logged `HeartbeatHz=3.4 breaches min 55` during the boot. This is a lead for attribution, not a
  measured hitch.
- **Client frames** (Studio focused). Title: 794 frames, p50 17.9 ms, p99 32.8 ms, max 534 ms. Transition: 2,707
  frames, 57.9 fps, p50 16.9 ms, p99 28.6 ms, max 116.8 ms, one frame over 100 ms.
- **PC.** `os_sampler.csv`, 370 rows: free memory median 1,300 MB (min 273), page-ins median 1,256 a second (p95 38,356,
  max 98,805), longest gap between samples 1.23 s.
- **Redaction.** The player name is `PLAYER` and the user id is `"USERID"` in the JSON files.
