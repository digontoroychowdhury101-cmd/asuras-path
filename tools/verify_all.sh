#!/usr/bin/env bash
# Local regression runner. Evidence type: local regression / engine emulation only; a pass here
# says nothing about Studio physics, appearance, real play, audio, hardware or live services.
# The place is built to a temporary file so the saved outputs/AsurasPath.rbxlx (which may hold
# Studio edits) is never overwritten. Set ASURA_BUILD_OUTPUT to choose another path; run
# `python3 tools/build.py` on its own to deliberately rebuild the saved place.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$DIR"
# Every tools/test_*.luau must run: --all takes the ones whose text has "@lune/", and this file names the rest
# (20 Dec 2026: four suites had neither, so no verify ever ran them).
for t in tools/test_*.luau; do
    grep -q "@lune/" "$t" && continue
    grep -q "$(basename "$t" .luau)" "${BASH_SOURCE[0]}" || { echo "verify_all: $t has no @lune/ import and is not named in verify_all.sh, so nothing runs it"; exit 1; }
done

# One run at a time across sessions: runs share generated files under work/ and tools/, and a second run's cleanup
# unlinks or locks files the first still reads (FileNotFoundError, WinError 32). mkdir is atomic. A lock older than
# 30 minutes is stale and removed; set ASURA_SESSION to name the holder.
VERIFY_LOCK="work/verify.lock"
mkdir -p work
verify_release() {
    rm -f "$VERIFY_LOCK/owner"
    rmdir "$VERIFY_LOCK" 2>/dev/null || true
}
verify_waited=0
until mkdir "$VERIFY_LOCK" 2>/dev/null; do
    if [ -n "$(find "$VERIFY_LOCK" -maxdepth 0 -mmin +30 2>/dev/null)" ]; then
        echo "verify_all: removing stale lock ($(cat "$VERIFY_LOCK/owner" 2>/dev/null || echo unknown))"
        verify_release
        continue
    fi
    if [ "$verify_waited" -ge 1800 ]; then
        echo "verify_all: lock still held after 30 min by $(cat "$VERIFY_LOCK/owner" 2>/dev/null || echo unknown)"
        exit 1
    fi
    if [ $((verify_waited % 60)) -eq 0 ]; then
        echo "verify_all: waiting for another run ($(cat "$VERIFY_LOCK/owner" 2>/dev/null || echo unknown))"
    fi
    sleep 5
    verify_waited=$((verify_waited + 5))
done
echo "${ASURA_SESSION:-unnamed} $(date +%Y-%m-%dT%H:%M:%S%z) pid $$" > "$VERIFY_LOCK/owner"
trap verify_release EXIT

LUAU="work/bin/luau/luau"
LUAU_COMPILE="work/bin/luau/luau-compile"

if [ ! -f "$LUAU" ]; then
    if command -v luau >/dev/null 2>&1; then
        LUAU="luau"
        LUAU_COMPILE="luau-compile"
    else
        echo "Error: Luau binary not found in work/bin/luau/luau or on PATH."
        exit 1
    fi
fi

BUILD_OUTPUT="${ASURA_BUILD_OUTPUT:-${TMPDIR:-/tmp}/AsurasPath_verify.rbxlx}"

echo "=========================================================="
echo " Running Full Verification Suite for Asura's Path"
echo "=========================================================="

# From here a red step no longer ends the run: each one is noted, and the end lists them all (26 Dec 2026: 20 runs hid later red steps behind the first).
# tools/test_verify_all.py lets every step fail at once and asks for each of them in that list. A step must stay a plain line of its own:
# behind "||", "&&", "!" or "if", bash does not count it as failed.
set +e
RED=()
trap 'RED+=("exit $?: $BASH_COMMAND")' ERR

echo "[1/14] Testing Asura Stage 1..."
"$LUAU" tools/test_asura_stage1.luau

echo "[2/14] Testing Asura Stage 2..."
python3 tools/test_asura_stage2.py

echo "[3/14] Testing Asura Stage 3..."
"$LUAU" tools/test_asura_stage3.luau

echo "[4/14] Testing Weapons & Spells Contracts and Omnidirectional Combat..."
"$LUAU" tools/test_weapons_and_spells.luau
"$LUAU" tools/test_perilous_guard.luau # perilous strikes never read as Blocked under a held or tap-spammed guard
"$LUAU" tools/test_combat_styles.luau # deflect chain cap, deflect recoil, clean-dodge reward and the dodge counter window
python3 tools/lune_compat.py tools/test_omni_combat.luau

echo "[5/14] Testing Weapons & Spells Server Runtime..."
python3 tools/test_weapons_and_spells_runtime.py

echo "[6/14] Testing Profile Integrity & Migrations..."
"$LUAU" tools/test_profile_integrity.luau
"$LUAU" tools/test_persistence_migration.luau
"$LUAU" tools/test_transaction_semantics.luau # a lost reply debits once; refusals, the busy lock and the byte budget

echo "[7/14] Testing Movement Controller & Kinetics..."
python3 tools/test_movement.py

echo "[8/14] Testing Boss Encounters & Runtime..."
"$LUAU" tools/test_boss_encounters.luau
"$LUAU" tools/test_miniboss_reward.luau
"$LUAU" tools/test_guard_roster.luau # expansion M1-01: guard ids, regions, lessons and reward flags (test_guard_knots runs in --all)
python3 tools/test_boss_runtime.py
python3 tools/test_shen_integration.py
python3 tools/test_gait_start.py # Baize: a gait clip starts from a stand where its planted paws match the idle stance (16 Dec)
python3 tools/test_wu_clip_motion.py # Hester: no clip may hold her hips or free arm frozen (census, 11 Dec)
python3 tools/test_monk_tells.py # the Monk: long and short hand rise alike, each tell is its own big shape (23 Dec)
python3 tools/test_export_upload_guard.py # boss export: faceless leftovers stripped, an unweighted face vertex refused (11 Dec)
python3 tools/test_wyrm_export_guard.py # Skarn: wyrm_export refuses bakes older than wyrm_clips.py (20 Dec)
python3 tools/test_wyrm_floor.py # Skarn: no grounded tail through the floor, every clip baked (20 Dec)
python3 tools/test_grave_robber_dig.py # M1-03: the diggers' dig clip loops, bites once on its Dig marker, moves joints only
"$LUAU" tools/test_boss_mixup.luau
python3 tools/test_vow_pictures.py # Anselm's gold warning: no dark gap a player fits into, no light past the reach, no line (26 Dec)
python3 tools/test_cloth_sim.py

echo "[9/14] Testing Objectives System..."
python3 tools/test_objectives.py
python3 tools/test_objectives.py test_objectives_overworld

echo "[10/14] Testing Progression, Lore, Review & Campaign Region Regressions..."
"$LUAU" tools/test_progression_and_lore.luau
python3 tools/test_progression_runtime.py
python3 tools/test_review_regressions.py
python3 tools/test_campaign_regions.py
python3 tools/test_campaign_build.py
"$LUAU" tools/test_overworld_data.luau
"$LUAU" tools/test_overworld_encounters.luau
"$LUAU" tools/test_overworld_terrain.luau
"$LUAU" tools/test_map_greybox.luau # MapGreybox fixes: beside their legs, off the roads, seated, clear of gameplay points
"$LUAU" tools/test_aqueduct_kit.luau # aqueduct art kit: every Line box classed, stacks seated and buried, bay pitches in range
"$LUAU" tools/test_find_sites.luau # ROUTE_STUDY 7.1: each find's site against the catalog and the ground
"$LUAU" tools/test_world_map.luau
python3 tools/test_retired_unreachable.py
python3 tools/test_bootstrap_services_mapped.py # every src module mapped (or listed retired); the boot's waits all resolve
python3 tools/test_overworld_handoff.py
"$LUAU" tools/test_biome_dressing.luau
"$LUAU" tools/test_biome_spine_index.luau # planner corridor: the grid spine index matches the full scan within reach
"$LUAU" tools/test_roof_fades.luau # walk-in roofs: survey keys against the kit registries, and the tagging watch
"$LUAU" tools/test_inspection.luau # item inspection: part presets, sorting, drag and zoom rules (InspectionShots)
"$LUAU" tools/test_boss_phase_transition.luau # boss phase 1 to 2: reveal timing, prewarm queue, timeline attribute, score crossfade
"$LUAU" tools/test_boss_harness.luau # boss QA harness: BossProbe command parsing, boss_preview deviation, BossFingerprint names
"$LUAU" tools/test_townsfolk.luau
"$LUAU" tools/test_townsfolk_shadows.luau
"$LUAU" tools/test_bell_swing.luau # ossuary bells: swing target, decay and strike times
"$LUAU" tools/test_bell_pull.luau # the player's rope pull (STYL trial) lands before each bell strikes
python3 tools/lune_compat.py --all # includes test_vesperhold_massing / _loader / _atmosphere, test_slice_dressing, test_weather_composition
python3 tools/lune_compat.py tools/test_landmark_layout.luau # no @lune/ import, so --all skips it
python3 tools/lune_compat.py tools/test_boss_steps_whole.luau # every boss fought through in every form: no step of theirs throws; no @lune/ import either
python3 tools/lune_compat.py tools/test_boss_windup_brake.luau # Drust's lead-in brake; no @lune/ import, so --all skips it
python3 tools/lune_compat.py tools/test_drust_true_blows.luau # Drust's claw and bite land where they look; the same
python3 tools/lune_compat.py tools/test_wu_spells.luau # Hester's spears and fire can be answered; the same
python3 tools/lune_compat.py tools/test_route_cues.luau # no @lune/ import, so --all skips it
python3 tools/lune_compat.py tools/test_route_face.luau # no @lune/ import, so --all skips it
python3 tools/lune_compat.py tools/test_wu_court.luau # no @lune/ import, so --all skips it
python3 tools/lune_compat.py tools/test_boss_hurl.luau # Cairn's thrown stone lands at the cue; no @lune/ import either
python3 tools/lune_compat.py tools/test_bellwood_fit.luau # colossal temple world fit, same reason
python3 tools/lune_compat.py tools/test_short_way_back.luau # expansion M1-08: altar within 40 s of each new arena; no @lune/ import
python3 tools/lune_compat.py tools/test_shen_lake.luau # Shen's lake trial (win-106), same reason
python3 tools/lune_compat.py tools/test_anselm_lake.luau # his hunting lights, the split lake and the wave, same reason
python3 tools/lune_compat.py tools/test_anselm_steps.luau # how he walks round the player, same reason
python3 tools/lune_compat.py tools/test_economy_slice.luau # first-hour economy: forge costs and the monk plus quest purse, same reason
python3 tools/lune_compat.py tools/test_frostmere_dragon.luau # Frostmere Ice Dragon slots (LANDMARK-BUILD-SPEC 4), same reason
python3 tools/lune_compat.py tools/test_frostmere_observatory.luau # Frostmere Ruined Observatory slots (LANDMARK-BUILD-SPEC 4), same reason
python3 tools/lune_compat.py tools/test_frostmere_ossuary.luau # Frostmere Ossuary bell tower slots (LANDMARK-BUILD-SPEC 4)
python3 tools/lune_compat.py tools/test_ossuary_bell_wiring.luau # Frostmere Ossuary bell wiring

echo "[11/14] Testing Backend Persistence & Commercial Systems (local mocks)..."
"$LUAU" tools/test_backend.luau
"$LUAU" tools/test_commercial_systems.luau
"$LUAU" tools/test_look_rules.luau
"$LUAU" tools/test_look_service.luau

echo "[12/14] Testing Audiovisual Modules & Imported Media (engine fakes)..."
"$LUAU" tools/test_perf_budget.luau
python3 tools/test_audiovisual.py
python3 tools/test_github_reuse.py
python3 tools/test_kit_registry.py
python3 tools/test_underhall_kit.py
python3 tools/test_underhall_shell_layout.py
python3 tools/lune_compat.py tools/test_underhall_runtime.luau
"$LUAU" tools/test_underhall_lights.luau # Underhall lights: oculus spot on the dais, 8 sconces, 3x3 fills over the fight, none buried, no green
python3 tools/lune_compat.py tools/test_drust_hunt.luau # Drust's hunt, switched off (AsuraDrustHunt): his mind, blows and leaps against stand-in players
python3 tools/lune_compat.py tools/test_pounce.luau # the pounce of a hunting beast: its mark, its circle, the longer opening after a deflect
python3 tools/test_vesperhold_layout_sizes.py
python3 tools/test_ancient_giant_spec.py
python3 tools/test_bellwood_tree_delta.py
python3 tools/test_registry_readback.py
python3 tools/test_ship_check.py
python3 tools/twice_named.py --selftest
python3 tools/qa/local_files.py selftest
python3 tools/test_obsidian_sync.py
python3 tools/test_qa_inject.py # a test script goes only into the Studio whose id is given (26 Dec)
python3 tools/test_upload_approved.py
python3 tools/test_listener_template.py
python3 tools/test_animation_rigidity.py # every exported clip: joints turn, they never slide or stretch (CLAUDE.md, animation rules)
python3 tools/test_verify_all.py # this script itself: no red step gets lost, and a green run says so
python3 tools/test_blender_job.py # the runner that takes a Blender job to this PC or to Colab

echo "[13/14] Syntax-compiling every source script..."
find src -name '*.luau' -print0 | xargs -0 "$LUAU_COMPILE" --null
python3 tools/test_unknown_globals.py "$LUAU_COMPILE"

echo "[14/14] Compiling Roblox Place to $BUILD_OUTPUT ..."
python3 tools/build.py --output "$BUILD_OUTPUT"

echo "=========================================================="
python3 tools/ship_check.py | grep -vE "^known" || true   # finished work that never reached the game: read the NEW lines
if [ ${#RED[@]} != 0 ]; then
    echo " ${#RED[@]} RED STEPS, all of them:"
    printf ' RED: %s\n' "${RED[@]}"
    exit 1
fi
echo " SUCCESS: All local checks passed; place built at $BUILD_OUTPUT"
echo " (saved outputs/AsurasPath.rbxlx left unchanged)"
echo "=========================================================="
