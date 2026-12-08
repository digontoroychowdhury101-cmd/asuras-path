# Queue 5d: fix 4's carve, the cold-glide stall and the boot, 8 Dec 2026, Studio single-client

The write-up is in `../../FIXES.md` (section 4, Studio single-client row) and `../../BASELINE.md` (section 7, 13:17). The
files here are the raw data behind them.

- **Build.** a0d28018, a git-archive snapshot. The studio_sync dry run showed 0 differing: the Development save v486
  already matched. Digest 398 / 5,871,881 / 852804250, before Play and again after cleanup. Play Solo, Studio focused
  for the whole run (`focusedShare` 1 in every phase), QualityLevel 21 set on the client. Nothing saved.
- **Harness.** PerfQA from a0d28018 with routes `entry,travel`, a 60 s delay, `PerfQA_CarveProbe` and
  `PerfQA_GlideGate`. heavy.lock was held from 13:10:41 to 13:16:48.
- **Boot.** `[Asura] Boot 0.45s to ready; slowest: Sanctuary 0.20s, Overworld 0.15s, World 0.03s, CombatAndDialogue
  0.02s, RoofsTownsfolk 0.02s`. ExpansionServices is not among the slowest, so the 10 s FindService wait (fixed in
  27ae3c76) is gone. AsuraReady came at t 0.33; the player was in control at t 114.7. 5b, on 5925446d, had AsuraReady at
  t 10.1.
- **(a) Fix 4, the carve: PASS.**
  - `carve cavernShell` at t 81.43 and `carve AsuraCavern` at t 88.57. The probe's `cavernLights` reads 869.6 ms. Since
    fix 4 that is wall time across its slices, not one call.
  - Server: no step over 50 ms in that window. The nearest are 119.5 ms at t 75.18, before the window, during the
    basin carve, and 57.0 ms at t 97.83, after it.
  - Client: no frame over 50 ms between client t 80.9 and 88.1 (the window on the client clock). The nearest are
    115.2 ms at 74.69 and 53.9 ms at 140.51.
  - 5c, before the fix, had a 215.9 ms server step and a 211.4 ms client frame at the lights.
- **(b) The cold glide: the 479 ms stall did not recur.**
  - `tools/qa/MicroTrap.luau` was armed on the server at the glide gate. It watched every Heartbeat step from before
    `PerfQA_Go` to after the glide ended, for any step of 250 ms or more.
  - Its one catch, 482 ms at trap t 0.0, is its own arming step (turning the MicroProfiler on while the server held at
    the gate). The harness logs it as a 481.5 ms spike at t 223.63 in `travelColdSetup`; the client saw it as a
    484.9 ms frame. `microtrap_report.txt` shows that copy: nothing over 20 ms, workers asleep.
  - The glide ran from t 232.48 to 282.38, 1,592 studs. The worst server step was 57.7 ms (t 248.71).
  - The client, at 60 fps, had p50 16.6 ms, p99 20.7 ms and a max of 57.7 ms, with one frame over 50 and none over 100.
  - ScriptProfiler ran on both sides across the glide (1000 Hz). The top functions were the usual frame loops
    (CharacterService step, AIService, LandscapeBudget.Step), with no single dominant script. Only those summaries
    were read; the full captures were not kept.
  - The warm glide had a client p99 of 19.5 ms and a max of 25.0 ms.
- **(c) Altar travel: not run.** The test player's `AsuraAltars` lists only `Altar_SanctuaryBonfire`. Kindling a second
  altar is a rest, and that writes ActivateAltar to the save. The run sheet says to stop there.
- **PC.** `os_sampler.csv`, one row a second: free memory median 719 MB (min 0), page-ins median 2,053 a second (p95
  23,020, max 67,646), longest gap between samples 1.67 s. Memory was tight, but the glide's frames stayed clean.
- **Tool note.** MicroTrap's first Heartbeat step after arming includes turning the profiler on, so it catches itself.
  The next MicroTrap change ignores the first second after arming. An Edit dry run also showed that MicroTrapReport
  could pick a frame with no start or end in the copy; that is fixed too. Both changes come in a later, verified commit.
- **Redaction.** The player name is replaced by `PLAYER` and the user id by `USERID`.
