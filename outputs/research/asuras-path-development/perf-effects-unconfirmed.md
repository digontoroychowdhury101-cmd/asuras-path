# P2 Unconfirmed Leads Verification (U1–U3)

Static source trace against the current `src/` tree and `default.project.json`. Local regression, Studio integration, multiplayer, and device profiling were not run; runtime streaming frequency and Roblox engine instance-reuse details remain unmeasured.

Shared streaming context: `default.project.json:8,15-19` enables `StreamingEnabled = true`, `StreamOutBehavior = "Opportunistic"`, `StreamingMinRadius = 128`, `StreamingTargetRadius = 1024`, and `FallenPartsDestroyHeight = -400`. Neither players nor enemies/bosses set `ModelStreamingMode` (`src/server/CharacterService.luau:702-752,762,822-890`, `src/server/Services/BossSkin.luau`), leaving all fighter models in `Enum.ModelStreamingMode.Default` where `BasePart` children can detach while their parent `Model` stays in `Workspace`.

---

## U1 — Corpse replay after stream-in (`EnemyDissolve`)

**Verdict:** CONFIRMED

**Evidence:**
- `src/server/CharacterService.luau:850-851,872,1424-1430,1452-1465`, `src/shared/CombatSettings.luau:209`: on enemy KO, the server pins `e.Root.Anchored = true`, sets `AsuraDissolve = simTime` (never cleared), and destroys `e.Model` (`src/server/CharacterService.luau:581-583`) after `EnemyCorpseTime = 4.0` s. Enemy IDs are monotonically decreasing negative integers and are never reused.
- `src/client/Controllers/EnemyDissolve.luau:35-37,39-61,63-74,76-104`: `Playing` is the only state map (`Playing[model]`). Loop 1 (`78-87`) starts a dissolve whenever `entity.Kind == "Enemy" and root and not self.Playing[model] and model.Parent and model:GetAttribute("AsuraDissolve") ~= nil` (`80`), calling `emitAsh(root)` for non-authored enemies (`85`). Loop 2 (`88-103`) checks `model.Parent and model:FindFirstChild("HumanoidRootPart")` (`89`) and deletes `self.Playing[model] = nil` when absent (`90-92`).
- `src/client/Controllers/WorldStateController.luau:215-219,305-316`: `Track` updates `entity.Root` on `ChildAdded` and untracks only on `model.AncestryChanged(_, nil)`; there is no `ChildRemoved` handler to clear `entity.Root`.

**Failure scenarios:**
1. **Replay on detach and stream-in:** Kill an enemy (`AsuraDissolve` set), detach the corpse or its `HumanoidRootPart` (e.g., move >128 studs or teleport/respawn under opportunistic stream-out), then bring it back within 4.0 s. Loop 2 clears `Playing[model]` on detach (`EnemyDissolve.luau:91`); on re-entry `AsuraDissolve` is still present, so Loop 1 starts a second full sequence — second collapse pose (`96`), second `fade` tweens (`99`, 1.3 s), extra `DissolveAsh` emitters (`85,100`), and a second `EssenceWisp` part/light/tweens (`101`, 1.2 s `Debris`). Bounded to the 4.0 s corpse window plus 1.3 s fade / 1.2 s wisp `Debris` (~5.3 s max).
2. **Per-frame `emitAsh` loop during root-only stream-out:** While `model.Parent ~= nil` and `HumanoidRootPart` is streamed out, `entity.Root` stays non-nil (stale). Every `Update` frame, Loop 1 (`80-85`) inserts `Playing[model]` and calls `emitAsh(root)` (for non-authored enemies), creating a new `DissolveAsh` `ParticleEmitter` on the detached root, and Loop 2 (`89-92`) immediately clears `Playing[model]`. This accumulates one `ParticleEmitter` per frame until `HumanoidRootPart` streams back in (overwriting `entity.Root` at `WorldStateController.luau:309`) or the server destroys `model` at 4.0 s. (Whether Roblox keeps prior client emitters on a re-entering root is engine-dependent, but new emitters and a second sequence are created regardless.)

**Smallest fix (same player-facing visuals):**
- In `src/client/Controllers/EnemyDissolve.luau`: require `root.Parent == model` at line 80, track started enemy IDs in `self.Seen[entity.Id] = now` (skipping IDs already in `self.Seen`), prune `self.Seen` entries older than `EnemyCorpseTime + 2` (6 s) in `Update`, and `table.clear(self.Seen)` in `Destroy` (`106-108`). Pair with `ChildRemoved` cleanup in `WorldStateController.Track` (see U2/U3).

---

## U2 — Partial streaming during a live showcase (`WorldState.Track`, caster trove, `VoidStage`)

**Verdict:** CONFIRMED

**Evidence:**
- `src/client/Controllers/WorldStateController.luau:305-316`: `Track` listens to `model.ChildAdded` (`305-311`) and `model.AncestryChanged(_, nil)` (`312-316`), with no `ChildRemoved` handler.
- `src/client/Controllers/SkillShowcase.luau:17,33-37,49-51,68`: showcases run for casters up to `RANGE = 220` studs (> `StreamingMinRadius = 128`) and only call `stop` on `OnEntityRemoved` (full model removal) or `Humanoid.Died`.
- `src/client/Controllers/BlazingSunShow.luau:29,37-45,70-75,78-91,122-150`, `src/client/Controllers/SunForms.luau:38-65,68-87,90-111`, `src/client/Controllers/SkillKit.luau:15-64,147-151`, `src/simulation/SpellSchema.luau:53-55`:
  - `sparkles` (`BlazingSunShow.luau:37-45`) captures `r = root(cast)` and schedules 6 delayed `Kit.attach(trove, r, ...)` calls (`0..0.60 s`) without checking `r:IsDescendantOf(Workspace)`.
  - Startup chest callbacks (`78-91`, up to `w * 0.88` on a 428-frame windup) attach `Sun.ember`, `Sun.thorns`, `Bb.starburst` (`Heartbeat` loops), and `Kit.light` to `chest` without checking `chest:IsDescendantOf(Workspace)`. At `w * 0.39` (`71`), `local base = root(cast) or r` explicitly falls back to the captured detached `r` for `Stage.key`.
  - Release captures `head = Kit.head(model)` (`122`), then after `EYES = 3.55 s` (`123-128`) checks only `if not head` before calling `Sun.eyes(eyes, head, 2.3)`. `SunForms.luau:38-65` creates two `BlazingEyeFlare` folders directly in `Workspace` (`39`, 26 Neon parts) whose `Heartbeat` guard is `if not camera or not at.Parent` (`48`). Because `at.Parent == head` stays non-nil when `head` detaches (`head.Parent == nil`), `BulkMoveTo` keeps ticking and rendering those 26 parts in `Workspace` at the detached head's last position.
  - `Sun.gauntlet` (`SunForms.luau:90-111`, started at `FISTS = 5.45 s`) loops `while true` (`108-110`) attaching `FistSparkle` every `0.22–0.42 s` without checking `hand:IsDescendantOf(Workspace)`.
- `src/client/Controllers/VoidStage.luau:38-53,67-75,81-88,111-116`, `src/client/Controllers/SupernovaShow.luau:52,142-152`, `src/client/Controllers/EnemyDissolve.luau:63-74`: `blackout` saves `BasePart`/`Decal` `Transparency` (`46-48`) and `ParticleEmitter`/`Beam`/`Trail`/`Light`/`LayerCollector` `Enabled = true` (`49-52`) across `Workspace:GetDescendants()`, and restores at `Stage.remove` / trove cleanup checking only immediate `if d.Parent` (`69-70`).

**Failure scenarios:**
1. **Remote partial stream-out during Blazing Sun:** An observer (within 220 studs) watches a remote caster whose `HumanoidRootPart`, `Head`, or hands stream out while `Model` remains in `Workspace`. `OnEntityRemoved` never fires, so delayed startup/eye/gauntlet callbacks parent new attachments/billboards/emitters to detached limbs, and `BlazingEyeFlare`'s 26 `Workspace` Neon parts stay visible and run `BulkMoveTo` every `Heartbeat` at the frozen head position. Bounded to cast cleanup (`FINISH + 1.6 = 10.2 s` after release, `BlazingSunShow.luau:150`) because all resources are trove-owned (`SkillKit.luau:45-57`).
2. **Stale `VoidStage` restore (no streaming needed for corpses):** During a local Supernova (~10–13 s) or Blazing Sun (~12.8 s) blackout, (a) any descendant of a streamed-out part/model still has `d.Parent ~= nil`, so `VoidStage.luau:69-70` writes stale `Transparency` / `Enabled = true` to detached instances at restore; and (b) any enemy in `Workspace` killed and faded by `EnemyDissolve.fade` during the blackout (e.g., killed by Supernova pulses before whiteout's `Stage.remove` at `+1.55 s`, inside the 4.0 s `EnemyCorpseTime` window) has its faded parts and disabled model `BillboardGui`/`SurfaceGui` restored back to pre-blackout opacity and `Enabled = true` until server destruction. References clear immediately (`VoidStage.luau:72-74`); the visible un-faded corpse lasts until server despawn (up to ~4 s after KO).

**Smallest fix (same player-facing visuals):**
- In `src/client/Controllers/WorldStateController.luau:305-311`: connect `model.ChildRemoved` in `entity.Connections` to nil `entity.Humanoid` / `entity.Root` when the cached instance is removed.
- In `src/client/Controllers/BlazingSunShow.luau` (`41,71,79,83,87,124`) and `src/client/Controllers/SunForms.luau` (`48,108`): check `:IsDescendantOf(Workspace)` on captured limbs/attachments before attaching or ticking (`flare` returns early when `not at:IsDescendantOf(Workspace)`, `gauntlet` exits its loop when `not hand:IsDescendantOf(Workspace)`).
- In `src/client/Controllers/VoidStage.luau:69-70`: replace `if d.Parent` with `if d:IsDescendantOf(Workspace)` and skip restoring instances whose ancestor `Model` has `GetAttribute("AsuraDissolve") ~= nil`.

---

## U3 — Boss shot during root-only removal (`BossCinematics` and the camera shot record)

**Verdict:** CONFIRMED (bounded to `shot.Duration`; no post-shot leak)

**Evidence:**
- `src/client/Controllers/WorldStateController.luau:267-272,305-316,368-374`: `Track` has no `ChildRemoved` handler to clear `entity.Root`, and `Get(id)` checks only `entity and entity.Model.Parent`.
- `src/client/Controllers/BossCinematics.luau:14-44`: `begin` registers `PlaybackScale.request(entity.Model, "Finish", SLOW_MOTION, os.clock() + duration, true)` when `finish == true` (`16-20`). `step` checks `elapsed >= shot.Duration or not entity or not entity.Root or not own or not own.Snapshot or own.Snapshot.State == "KO"` (`33`) — never checking `entity.Root.Parent` or `:IsDescendantOf(Workspace)` — then reads `entity.Root.Position` / `entity.Root.CFrame` (`37-38`) to write `camera.CFrame`, `camera.Focus`, and `camera.FieldOfView` (`40-42`).
- `src/client/Controllers/CameraController.luau:351-374,506-507`, `src/client/Controllers/PlaybackScale.luau:11-54`: `CameraController` relies on `BossCinematics.step` returning `false` to clear `self.BossShotState` (`372-373`). `Finish` requests are cleared on restore (`BossCinematics.luau:26`), replacement (`CameraController.luau:352`), explicit end (`358`), teardown (`507`), or expiry in `PlaybackScale.of` (`40-52`), and `requests` uses weak model keys (`11`).
- Reachability: fighter models stay in `Default` `ModelStreamingMode` (`CharacterService.luau:702-752,822-890`); boss arenas (`src/shared/LandmarkLayout.luau:188` ShenLake `180x170`, `src/shared/BossRoster.luau:46` / `src/shared/Overworld.luau:279-283` `180x180`) span up to ~255 studs > `StreamingMinRadius = 128` (opportunistic stream-out is possible under memory pressure even inside `StreamingTargetRadius = 1024`), and `FallenPartsDestroyHeight = -400` (`default.project.json:8`) destroys `HumanoidRootPart` without immediately destroying `Model` (enemy despawn waits `EnemyCorpseTime = 4.0` s after `Died`, `CharacterService.luau:508-510,1457-1464`; `SignatureFinisher` calls `BossShot` on any target at `src/client/Controllers/MasteryEffects.luau:13-18`).

**Failure scenario:**
Start any `BossShot` (`BossFinish` 1.3 s at `InterfaceController.luau:1275`, `BossPhase`/`BossEnrage` up to 2.4 s at `1272` or `EncounterHandoffController.luau:42`, `BossGrab` 1.2 s at `InterfaceController.luau:1279`, or `SignatureFinisher` 1.1 s at `MasteryEffects.luau:18`) and remove only the target's `HumanoidRootPart` while `entity.Model` stays in `Workspace`. `WorldStateController.Get` still returns `entity` with the detached `entity.Root`, so `BossCinematics.step` keeps driving `camera.CFrame`, `camera.Focus`, and `camera.FieldOfView` toward the absent root's frozen transform and holds `Finish` slow-motion active until `elapsed >= shot.Duration` (up to 1.1–2.4 s), `EndBossShot`, local KO, or `CameraController.Destroy`. No camera state or `PlaybackScale` entry leaks once the shot ends.

**Smallest fix (same player-facing visuals):**
- In `src/client/Controllers/BossCinematics.luau:33`: add `or not entity.Root.Parent` (or `not entity.Root:IsDescendantOf(workspace)`) to the termination guard so `step` calls `Cinematics.restore(shot)` and returns `false` on the first frame after root detachment, paired with `ChildRemoved` cleanup of `entity.Root` in `WorldStateController.Track` (`WorldStateController.luau:305-311`).
