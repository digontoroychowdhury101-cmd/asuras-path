# Two-player harness, part 1 (O-03)

Drives the two-player checks owed by M2-01 to M2-05 with two real local clients in Studio.

- Inject in memory only, never saved to the place: `Part1.server.luau` as a Script, `Part1.client.luau` as a LocalScript, and a RemoteEvent named `TwoPlayerQA` in ReplicatedStorage.
- Launch with `StudioTestService:ExecuteMultiplayerTestAsync(2, {})`, as `tools/qa/BossScaleMultiClient.*` does.
- Output is `[TwoPlayer] PASS|FAIL|INFO <name> <json>` lines and one `[TwoPlayer RESULT] <json>`, also returned through `EndTest`.
- A check that needs a real hand (a held prompt on a friend's client, a real Roblox friendship, a ranked Colosseum match) prints INFO with `{"owed":"needs a hand"}`. It is never faked.
- Test profiles only: Studio profiles are the in-memory mock, and the harness refuses to run if they are not. Profile and session fields it touches are snapshotted and restored, nothing is saved, and the mobs and the RemoteEvent are destroyed before `EndTest`.
- Run the Windows single-client and multiplayer results separately in the card notes.

## Part 2 (O-03)

`Part2.server.luau` and `Part2.client.luau` drive the two-player checks owed by M3-01, M3-03, M4-01, M4-02 (items 1, 3 and 5), M4-05, M5-01 and M5-02. Same launch, output and hygiene as part 1; inject the same three objects (Script, LocalScript, RemoteEvent `TwoPlayerQA`) and run it on its own, not with part 1.

- Studio test accounts are not Roblox friends, so no party forms. None of these checks needs one.
- It writes no profile. `WorldService.ReadFind` is swapped for a stand-in that marks the live session only (no save is queued), `Chars.Cue` is wrapped to count cues, and both are restored. The session tables it edits (Bosses, Minibosses, Discoveries, Hearth) are snapshotted and put back, with each player's KO protection and the hearth attribute.
- Deaths and wipes in M4-02 are seeded through `Entity.Respawning` for one gate tick, as the one-player M4-02 probe does. Completing the fight (the second fall, and the clear paid to each player) is owed: it would write both profiles.
- Two things are not clearable and are stated in the run's cleanup note: the crows' heard halves (service memory, gone when the players leave) and each client's title screen, which the hearth section closes so the scene may start.
- Order: M3-01, M5-01, M3-03, M4-01, M4-02 with M4-05, M5-02. Each section runs on its own; a failure in one does not stop the next.
- Owed (INFO `needs a hand`): real swings if the queued ones do not open the wall, the real Listen and gate prompt presses, the Warden fight beside a cleared player, a hearth skip by key or tap, real deaths, the second fall and its pay, the overhead tag after a stream-out, and the Twins' sounds.
