# Two-player Studio attempt 1: degraded by system memory, not a baseline (7 Dec 2026, 23:52 to 00:01 AEDT)

Evidence type: Studio multiplayer (StudioTestService:ExecuteMultiplayerTestAsync(2, {}), a separate server process and two
client processes), the same in-memory harness and routes as the single-client run. ABORTED in the generation phase.

Why it is not a baseline: the PC (Ryzen 7 7800X3D, 8 logical cores, 15.1 GB physical RAM) was paging hard. With the test
running: available memory 1,347 MB, committed 61.3 GB of a 65.6 GB limit, 24,682 pages/s, 262k page faults/s; WMI calls
failed with "Out of memory". The test server process held 7.9 GB private bytes with only 470 MB resident and used 0.6 of a
core while its heartbeat ran at 4 to 15 Hz. Process memory by name at the time: claude x26 11.5 GB private, Roblox Studio
x5 about 22 GB (Edit 4.5 GB, styl-vfx-sandbox Play session 3.2 GB, test server 7.9 GB, two test clients 3.3 GB each),
Discord 1.8 GB, node x29 1.8 GB, Defender 1.3 GB, ChatGPT 1.2 GB. After the test closed: 1.8 GB available, 46 GB committed.

What it still shows (all under paging, so upper bounds of nothing):
- Server heartbeat ms: boot n573 mean 49.0 p95 136.9 max 4680; join n1807 mean 102.9 p50 61.9 p95 338.8 max 1882 (538
  frames over 100 ms); settle mean 227 ms; generation n2760 mean 93.7 p95 385 max 4191. Combat step max 2,565 ms.
- Terrain generation reached 2,663 of 4,356 tiles in 502 s (single-client run: all 4,356 in 44.7 s).
- PerfBudget log: hb 4.3 to 15 Hz for minutes; Bellwood warmed in 115.2 s (single-client: 76.2 s).
- Client 1 (focused window) entry: loading gone 6.28 s, menu ready 8.83 s, Begin to title closed 0.82 s, creation shown
  0.21 s later; control 172.9 s (after operator steps). Client 2 (background window) drew 742 frames in 177 s, about 4 fps:
  Studio throttles a background test window, so its frame times are not usable.

Reproduction: Development place in Studio, inject tools/qa/PerfQA.server.luau, PerfQA.client.luau and the PerfQA
RemoteEvent with PerfQA_Players=2, run ExecuteMultiplayerTestAsync(2, {}) from the Edit DM, press Return on each client's
title and click AsuraCreation.Confirm. Needs about 14 GB of free RAM on top of the Edit Studio to be valid.
Owner: orchestrator (local_49bb5ffa) to schedule a quieter machine window; lag pass reruns it.
