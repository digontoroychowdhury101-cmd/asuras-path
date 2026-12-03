# Boss rig runtime: how Baize (and later Titan, Wyrm, Bull) should be driven

Read-only research, 3 Dec 2026. Paths are under `src/`.

## 1. How bosses animate today

- **Every boss actor is an R15 Humanoid model**, even beasts. `CharacterService.luau:70` stores `Humanoid`. `AIService.luau:1127` reads `entity.Humanoid.HipHeight`.
- **Shen** (`BossSkin.luau:76-94`, `BossCloth.luau`):
  - Each skin MeshPart carries `AsuraBone` (an R15 limb) and an `AsuraBind` attachment. It is welded to that limb with a `Weld` (`BossSkin:87-91`).
  - `BossRigs.apply` (`BossRigs.luau:~123`) moves the limb pivots of the actor's **AnimationConstraint** joints (not Motor6D) to Shen's real joint points. `Rigs.rest` (`BossRigs:106-117`) requires `AnimationConstraint`.
  - R15 clips play on the Humanoid's Animator (`BossAnimations.luau:64,75`). The limbs move.
  - `BossCloth` runs per client every Heartbeat. Each `Sk_<limb>` Bone gets `Transform = f(limb CFrame)` (`BossCloth:93`), and the cloth bones get a `ClothSim` result (`BossCloth:131`).
  - So the bones **follow the R15 limbs**. They are not keyed by clips.
  - `BossCloth.clothData` (`BossCloth:25-28`) returns data **only for GrandmasterShen**. `build` returns nil otherwise (`BossCloth:38`), so no session starts for any other boss.
- **Baize, Wyrm and Titan** (`LooksBeasts.luau:61`, `LooksSovereigns.luau:114`; `CostumeKit.luau:73-81,92`):
  - `Rig="Creature"`, `HideBody=true`. The R15 body is invisible.
  - The look is built from procedural Parts in `AsuraAttire`, welded to HumanoidRootPart.
  - `CreatureMotion.luau:61-72,83-102` rewrites `Weld.C1` on pieces that carry `AsuraJoint` (`LegFL..`, `Tail1-5`, `Neck`, `Jaw`, `Mane`, `Wing*`). The roles come from `CostumeSchema.Joints` (`CostumeSchema:~28`). Poses are sine-based and client-only.
  - There are no clips. `Rules.resolve` returns Source "Procedural" for a Creature with nothing authored (`BossAnimationRules.luau:~214`).
  - `BossSkin` can replace the look. For a Creature template, `RequiredBones.Creature = {HumanoidRootPart}` (`CostumeSchema:35`), and skinned templates skip the coverage check (`BossSkin:96`).

## 2. Clip contract

- **Slot key:** `<Look>_P<n>_<Action>`, then `<Look>_<Action>` (`BossAnimationRules.luau:keys`).
- **Actions:**
  - `Idle` and `Strike`.
  - `Transform` for phase > 1.
  - Every move id in `BossAttackCatalog` for the look's set. Baize's are `MeteorPounce`, `FeralClaws` and `RidgeMaw` (`BossAttackCatalog.luau:33-37`).
  - Reactions: `PostureBreak`, `HitLightFront/Back/Left/Right`, `DeathblowVictim`, `Death` (`Rules.Reactions`).
  - Gait: `WalkForward`, `RunForward`, `WalkBackward`, `StrafeLeft`, `StrafeRight`, `TurnLeft`, `TurnRight`, `GuardLoop`, `GuardHit`. Gait clips only exist for looks listed in `Rules.Locomotion`. Baize is not listed.
- **Binding:** the ids are `Animation` objects in `ServerStorage.AsuraAssets.AsuraBossAnimations` named by slot key. `BossAppearance.bindAnimations` (`:55-67`) copies them to `AsuraBossAnimation_<key>` attributes. Paste ids into `Rules.Custom` if you prefer.
- **Priorities:** Idle, Movement, Action, Action3 for reactions, Action4 for Transform.
- **Attack timing:** attacks are phase-locked to `Rules.Contacts[look][move]`. Baize has no entry.
- **Beast hurtboxes** (`BossBodies.luau:20-29`):
  - Static root-relative capsules: head z -2.25 to -2.75, torso z -1.25 to 1.45, forelegs z -1.2, hind legs z 1.25. Reach 3.6. Forward is -Z.
  - Hull box 2.2 x 1.5 x 5.0, centred (0, -0.45, 0.05) (`BossBodies:42`). It collides only with world geometry.
  - **Hurtboxes never follow animation** (`CreatureMotion` header). Clips must keep head, torso and feet near the capsules, and root motion stays on the server. The Wyrm tail (z 2.2 to 5.2) and the Titan are likewise static.
  - Roster scale for Baize is 1.5 (`BossRoster.luau:61`).

## 3. Skinned bone hierarchy: what breaks

The path: Bones inside the skin MeshParts, a clip keying the Bone names, played by the Animator that already exists on the actor's Humanoid.

**Already compatible**
- `AnimationConstraint` and R15 names are only read through `BossRigs.ByTemplate[template]`. Baize has no entry, so `BossSkin.attach` skips `Rigs.apply` (`BossSkin:157-161`).
- `bindClone` only needs `AsuraBone = HumanoidRootPart` plus an `AsuraBind` attachment per MeshPart. It welds every skinned part to the root, so one skeleton can span several parts.
- `BossAnimations.play` needs only a Humanoid with an Animator (`:64`). It already supports an authored clip on a Creature: `AsuraAuthoredMotion` makes CreatureMotion release its welds (`:94`, `CreatureMotion:76-80`).
- `EnemyDissolve` skips the procedural fall when `AsuraAuthoredDeath` is set (`:91,104`).

**Needs changing**
- `BossCloth.build` (`:36-66`) hard-requires `clothData`, R15 limbs `actor:FindFirstChild(name)` and `Sk_<limb>` bones.
  - Baize has no cloth session. The mane, ears and tail tip need their own driver (see below).
  - Writing `Bone.Transform` from BossCloth on a bone that a clip also keys is a double write. Keep the two sets of bone names disjoint.
- `Rules.Locomotion` and `Rules.Turns` lack Baize (no gait layer).
- `Rules.Contacts` lacks Baize.
- `CostumeSchema.Joints` and the look pieces are the procedural fallback. Leave them in place until the skin is live.
- Unverified: `PbrAssets.validate` only checks PBR maps. Nothing in code checks triangle counts, so the 20k per-mesh limit is enforced only by export.
- **Spike needed in Studio before committing:** whether the Humanoid's Animator drives Bones in MeshParts that are not R15 parts. Docs say Animator plays animations for rigs and the Animation Editor poses Bone objects, but I found no explicit statement for Humanoid actors. The fallback is a client-created AnimationController plus Animator in the skin Model.

## 4. Roblox facts

| Fact | Answer | Source |
|---|---|---|
| Triangles per mesh | 20,000 ("Individual meshes can not exceed 20,000 triangles") | https://create.roblox.com/docs/building-and-visuals/external-modeling/mesh-requirements and https://create.roblox.com/docs/art/modeling/specifications |
| Influences per vertex | 4 | same two pages; also https://create.roblox.com/docs/art/modeling/skin-a-humanoid-model |
| Bones per mesh or per model | **No limit documented**. Root bone should receive no influences | https://create.roblox.com/docs/avatar/character-bodies/specifications |
| One skeleton over several MeshParts | **Not documented for custom rigs**. Shen already runs one skeleton over several welded parts (`BossSkin:87`). R15 is 15 meshes on one rig | https://create.roblox.com/docs/art/modeling/rigging |
| Animations keying Bones | Bone instances can be posed and animated in the Animation Editor. Non-humanoid rigs use AnimationController plus Animator | https://create.roblox.com/docs/animation/editor and https://create.roblox.com/docs/building-and-visuals/animation/using-animations |
| Bone class | `Transform` is settable and does not replicate | https://create.roblox.com/docs/reference/engine/classes/Bone |
| Export | FBX, Blender "Add Leaf Bones" off | https://create.roblox.com/docs/art/modeling/export-requirements |

## Recommendation

**Runtime path.** Baize is a fully skinned MeshPart set sharing one Bone skeleton. Gameplay clips key the Bone names and play on the actor's existing Humanoid Animator through the existing `BossAnimations` slot system. R15 limbs, `BossRigs` and `BossCloth` are not used for gameplay motion. Use a small new client module, `BossBones`, for the mane, ears and the tail tip: spring and secondary motion on bones that clips do not key. Hurtboxes, hull and AI stay as they are.

This is the only path that gives true four-leg wrist and hock joints, a jaw and an 8-bone tail. R15 retargeting cannot. It also covers the Wyrm (neck, tail and wing chains), the Titan and the Bull.

**Bone naming from Blender.** Names must be unique across the skeleton, with no spaces and ASCII only. One armature, with the root at the origin and no weights on it.
- Gameplay (keyed):
  - `Root`, `Hips`.
  - Spine: `Spine1`..`Spine5`.
  - Neck and head: `Neck1`..`Neck3`, `Head`, `Jaw`.
  - Legs: `FrontL_Shoulder`, `FrontL_Upper`, `FrontL_Wrist`, `FrontL_Paw`; `HindL_Hip`, `HindL_Upper`, `HindL_Hock`, `HindL_Paw`; the same for `R`.
  - Tail: `Tail1`..`Tail8`.
- Secondary (not keyed, driven by `BossBones`): prefix `Sec_`, e.g. `Sec_Mane1`..`Sec_Mane4`, `Sec_EarL`, `Sec_EarR`.
- Weights: at most 4 per vertex, and under 20k triangles per mesh.
- Skinned MeshParts carry the attributes `AsuraBone = "HumanoidRootPart"`, `AsuraSkinned = "true"` and an `AsuraBind` Attachment. These are the same as Shen's.
- Template name: `AsuraBoss_VenerableBaize_P1` and `_P2`, with the same bone names in both phases.
- Clip names: `VenerableBaize_P1_Idle` and so on, per section 2.

**Code changes**
1. `shared/BossAnimationRules.luau`
   - Add a Baize entry to `Rules.Locomotion` (walk, run, back, strafe rates) and a Turns entry.
   - Add `Rules.Contacts.VenerableBaize` for `MeteorPounce`, `FeralClaws`, `RidgeMaw` and `Strike`.
   - Add a Baize clip manifest for the slots listed in section 2.
2. `server/Services/BossAppearance.luau` (and the studio asset setup)
   - Import the clips into `AsuraAssets.AsuraBossAnimations`. The existing `bindAnimations` already copies them.
3. `client/Controllers/BossAnimations.luau`
   - Probably none. Only if the spike shows the Humanoid's Animator does not drive Bones: create an AnimationController plus Animator inside the skin and use it in `play` and `syncGait` (`:64`, `:195`).
4. `client/Controllers/BossCloth.luau`
   - Make `build` tolerate a skin with no `clothData` and no R15 limbs (skip `rest` and `Rigs.rest`), or leave Baize out of it entirely.
   - Add the new `client/Controllers/BossBones.luau` for the `Sec_` bones, tagged `AsuraSkinnedBoss` like BossCloth, and register it in `client/Bootstrap.client.luau`.
5. `server/Services/BossSkin.luau`
   - No change is expected. Verify `attach` for a `Creature` actor (`bindClone` line 66 uses `AsuraRig = "Creature"`; skinned parts bypass the coverage check).
6. `shared/BossRigs.luau`
   - No Baize entry. Do not add one.
7. `shared/BossBodies.luau`
   - Optional: check the clip extents against the `Beast` capsules and hull before authoring clips.
8. Studio spike first, before building clips: import a tiny skinned MeshPart with 2 bones, key the bone names in a KeyframeSequence, play it through the Humanoid's Animator in a Creature actor, and record the result. Record the pass or fail in `PROJECT_STATE.md`.
