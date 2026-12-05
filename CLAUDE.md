# Claude Vibe-Coding Rules & Instructions: AsurasPath

## User Context
The creator is entirely vibe-coding this Roblox game and does not write code manually. 

## Efficiency & Token-Saving Rules (CRITICAL)
1. **Direct file updates**: Use the Windows checkout for source edits. Use native filesystem tools or a Filesystem MCP scoped to that checkout. Keep large code changes in the files.
2. **Surgical Edits**: If outputting code in chat, NEVER reprint an entire 200+ line script. Provide only the specific function, block, or modified lines with precise placement instructions.
3. **Concise Explanations**: Provide test steps and instructions in 2 short bullet points. Avoid technical lectures or syntax breakdowns unless explicitly requested.
4. **Never Read Binaries**: Never open or inspect `.rbxl`, `.rbxlx`, `.glb`, `.obj`, or images with text-reading tools. Refer to `PROJECT_STATE.md`, `default.project.json`, and `docs/BUILD.md` instead.
5. **Scope Boundary**: Confine all edits strictly to this repository. Do NOT read, index, or touch external folders (`Codex`, `Obsidian Vault`, `Cagebound_Archive`).

## Project Layout & Architecture
- `src/`: All Luau source code (Server, Client, Shared, Simulation).
- `places/AsurasPath.rbxlx` and `outputs/AsurasPath.rbxlx`: Protected local baselines. Open the current Development place from Roblox and build test files under `work/`.
- `assets/`: Uploaded models (`assets/models/*.rbxmx`), JSON registries, and raw 3D sources (`assets/source/`).
- `tools/`: Automation tools (`start_sync.command`, `auto_pull.command`, Python build scripts).
- `default.project.json`: Rojo configuration mapping `src/` and `assets/models/` into Studio.

## Windows development and Git
- Claude on the Windows PC owns ongoing development, commits, pushes, Blender work, and Roblox Development saves. The Mac is retiring. Resolve all paths and MCP registrations on Windows.
- Active branch: `ux/onboarding-overhaul`. GitHub holds source and handoff notes. Roblox holds the saved Development place. Keep a private recovery copy of editable source assets and local-only work.
- **Zero-Stash Rule**: Commit your completed work and preserve unrelated changes and untracked files.
- **Before Concluding Any Turn/Batch**:
  1. If code, assets, or `default.project.json` changed, run `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh` to keep the saved places intact.
  2. Add at most 60 words at the top of `PROJECT_STATE.md` stating what was completed and what comes next.
  3. Stage explicit paths, commit, and push to `origin ux/onboarding-overhaul`.
  4. Confirm `git status` shows only preserved user files or unrelated work.
- **When Starting Any Session**:
  1. Run `git status`, fetch `origin`, and fast-forward `ux/onboarding-overhaul`.
  2. Read the top of `PROJECT_STATE.md` for the latest completed work and outstanding checks.
  3. Read `outputs/claude-open-world-2026-11-14/handoff/WINDOWS_HANDOFF_2026-11-26.md` for the current Windows workflow, recovery checklist, and ordered next work. Use `docs/BUILD.md` and `tools/toolchain.env` for the build.

## Standing creator decisions
- **Current handoff:** [Windows handoff, 26 November 2026](outputs/claude-open-world-2026-11-14/handoff/WINDOWS_HANDOFF_2026-11-26.md). Use the older handoffs for implementation details and evidence.
- **Always save to Roblox.** After Play verification, use File > Save to Roblox (As) to the Development place 118614906972571 (universe 10777041159). A saved place is what lets Studio grant the MCP and script permissions. **Never Publish.**
- **Quality bar: "stunning".**
  - There is no total triangle cap.
  - Keep upload sub-meshes under 18–20k tris, never decimate, and use 2048 maps.
  - Exception for the supplied boss sculpts (creator, 3 Dec 2026): Baize and the other bosses "can be slightly decimated without loss in visual appeal such that integration is easier". Keep the silhouette, face, eyes, claws and crest edges. Bake the lost detail into the normal map, and prove it with matched before/after renders. Kit and landmark geometry is still never decimated.
- **Sourcing.**
  - Allowed: CC0, CC-BY (credit in `outputs/vesperhold/THIRD_PARTY.md` and `assets/CREDITS.md`) and MIT-style open models or repos, plus ElevenLabs SFX.
  - Never allowed: NC, ND, paid or unclear licences, or Creator Store models.
  - Meshy: not available. The creator has no Pro account, so there is no API key (22 Nov 2026). Build hero props procedurally in Blender or from verified CC0/CC-BY/MIT sources. Never spend Meshy credits.
  - Verify each licence on the asset's own page before downloading.
  - GPL tools (creator, 5 Dec 2026): GPL Blender add-ons and other GPL tools may be installed locally and used to make assets, since GPL covers the tool's code, not what it makes. Never copy GPL code into this repository. Repos with no licence stay off limits.
- **Anti-slop craft rules (creator, 22 Nov 2026).** Use antislop when making anything in the project, including models, world art, UI, in-game text, docs and code comments. Mode is "during": apply it while building, without asking. The vendored MIT copy and a guide to which skill fits which job are in `.agents/skills/antislop/` (start with `SOURCE.md`).
- **Animation rules (creator, 5 Dec 2026).** Animate limbs as joint chains:
  - The forearm turns at the elbow under the upper arm, the shin at the knee and the hand at the wrist. Never move a limb as a loose attachment, and never put translation or scale on a limb joint. Only the root or hips and held props may move position.
  - Keep the character's proportions; nothing stretches or leaves its socket.
  - Apply the 12 principles of animation, staging and anticipation above all.
  - Feet planted in a pose must not slide or sink.
  - Study a licensed animation pack (CC0, CC-BY or MIT) as reference, reverse-engineering how the limbs move against the torso in R6 and R15. Author original clips from that study, and record what it teaches for other agents.
  - Apply all of this to Shen and to every existing clip and model.
  - `tools/test_animation_rigidity.py` enforces the joint rule.
- **Modelling study (creator, 5 Dec 2026).** Every Blender model task also reads `docs/modeling/0XKENSE1_NOTES.md` (what @0xkense1's posts teach) and runs its end-of-file checklist on the model before export. Where those notes and these rules disagree, these rules win (its section 11 lists the cases).
- **Bellwood temple.**
  - `assets/source/landmarks/bellwood_temple_colossal/creator-stair-reference.png` is the target, recreated closely. It overrides older temple art direction.
  - The bare hero tree comes first.
  - Guardian lions (creator, 22 Nov, final): use the CC0 Zenodo lion scan as-is, with its face and carving untouched, as in Sol's audition. Keep the shield, with our own wheel emblem carved shallowly on it. Make the pair distinct only by mirroring, yaw, moss and wear, on proper tiered plinths. Do not resculpt the scan; heavy resculpting is what spoiled the faces. A broken-head variant exists in `guardians.py` but was not chosen.
  - Current Bellwood work order: `outputs/claude-open-world-2026-11-14/handoff/CLAUDE_BELLWOOD_REPLACEMENT_HANDOFF.md`. Finish the art (tree, root grip, both guardians, side and rear foundations) before building the Roblox replacement.
  - The creator wants Vesperhold-scale landmarks and larger arenas.
- **Hard limits.**
  - Never modify `places/AsurasPath.rbxlx` or `outputs/AsurasPath.rbxlx`.
  - Never break the lobby, combat, progression, persistent IDs or the Shen barrier.
  - Stage explicit paths only.
  - Run one heavy Blender job at a time, under `work/vesperhold-claude/heavy.lock`.
  - Blender skills are imperative (creator, 3 Dec 2026). Before any Blender modelling, repair, rig, render or export, through the MCP or a headless script, invoke both `blender-director` and `blender-modeler` with the Skill tool, fresh for each model task, then the specialists it routes to. Only Opus 5.5 builds models.
  - Run single-client and multiplayer checks on Windows and record their results separately.

## Modern Luau Standards
- Always use the `task` library (`task.wait()`, `task.spawn()`, `task.delay()`). NEVER use deprecated `wait()`, `spawn()`, or `delay()`.
- Use modern physics constraints (`LinearVelocity`, `VectorForce`, `AlignOrientation`) instead of deprecated BodyMovers (`BodyVelocity`, `BodyGyro`).
- Use `workspace:Raycast()` with `RaycastParams` instead of deprecated `FindPartOnRay`.
- Keep ModuleScripts modular and clean.
- Follow Schema version 4 with attributes: Vigor, Endurance, Strength, Dexterity, ArcaneQi.

## Agent skills

### Ro-Engineer

For Roblox/Luau implementation and review and whenever the user mentions ro-engineer, load `/ro-engineer:ro-engineer` from the Claude Code plugin at v1.0.2 or newer. If that plugin is unavailable or older, read the project copy at `.agents/skills/ro-engineer/SKILL.md`.

### Issue tracker

Issues live in GitHub Issues (`gh` CLI). See `docs/agents/issue-tracker.md`.

### Triage labels

Default five labels: needs-triage, needs-info, ready-for-agent, ready-for-human, wontfix. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: root `GLOSSARY.md` + `docs/adr/` (created lazily). See `docs/agents/domain.md`.
