---
name: land
description: Use when any session is about to commit and push its work to the shared branch ux/onboarding-overhaul in the shared AsurasPath checkout. It lands exactly the listed paths as one commit on origin's tip through a private index and leaves the shared checkout's ref, index and files level with origin.
---

# Land work on ux/onboarding-overhaul

About fifteen sessions share this checkout and its git index. Never run `git add`, a plain `git commit`, or push from a temporary worktree. Land through `tools/land.sh` only.

## Order

1. If any path is under `src/` or `assets/`, or is `default.project.json`, queue verification under heavy.lock through the lane helpers first:
   `ASURA_BUILD_OUTPUT=work/verify.rbxlx bash tools/verify_all.sh`
   Changes to a registry, clip ledger or manifest (for example `published.json`, `AsuraBossAnimations.model.json`, `assets/animations/*/manifest.json`) need the FULL verify_all, not a guard script alone.
2. Write the commit message to a file in your scratchpad. It must have no attribution lines (no `Co-Authored-By`, no "Generated with").
3. Run it with explicit paths. A listed path that no longer exists lands as a deletion:
   ```
   bash tools/land.sh --dry-run --msg-file <msg> --state "<PROJECT_STATE line, at most 60 words>" [--verified "<what ran and its result>"] <path>...
   bash tools/land.sh --msg-file <msg> --state "..." [--verified "..."] <path>...
   ```
   `--verified` is required when step 1 applied. Its text becomes the last line of the commit message. PROJECT_STATE.md is built from origin's copy plus your `--state` line. Do not list it; the script also adds the line to the top of the working copy.
4. Read the output. `LANDED <hash>` is printed only when the local ref and origin match. The line before it shows both hashes.
5. Before posting DONE, confirm `git rev-parse refs/heads/ux/onboarding-overhaul origin/ux/onboarding-overhaul` prints the same hash twice.

The script does not run verify_all or take heavy.lock. It never publishes and never saves to Roblox.

## Refusals and what to do

Each refusal prints `LAND REFUSED: <reason>`, exits non-zero, and changes nothing.
- No paths given, or a listed path that looks like a secret (`.env`, credentials, `*.pem`, `auth.json`): fix the path list.
- `places/AsurasPath.rbxlx` or `outputs/AsurasPath.rbxlx` is listed or edited: never land these. Find out who changed the file and stop.
- Message file missing or empty, or it has an attribution line: rewrite the message.
- `--state` over 60 words: shorten it.
- `.git/index.lock` exists: check for a running git.exe. Remove a stale lock only under an age guard (see app-restart-recovery memory).
- `src/`, `assets/` or `default.project.json` listed without `--verified`: queue the verify under heavy.lock, then rerun.
- Local ref ahead of or diverged from origin: stop and ask the orchestrator. Do not force anything.
- `<path> changed on origin ... merge by hand`: another session landed a change to your file. Merge their version into your working copy by hand, then rerun.
- Push rejected: someone landed first. Rerun; it refetches.

## After a landing

- `LOCAL EDIT KEPT, needs owner: <path>`: the catch-up left another session's uncommitted edit in place. Tell that file's owner.
- `PUSHED ... but local ... moved` (exit 2): the push went through but the local ref changed underneath. Fix the ref by hand with `git update-ref`, then do step 5.
- Obsidian sync runs for every listed document, script and note. A failed sync is only a warning; rerun `python tools/obsidian_sync.py --path <file>`.
- Self-check of the script itself: `bash tools/test_land.sh <scratch dir>`.
