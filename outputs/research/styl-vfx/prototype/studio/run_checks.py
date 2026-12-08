"""Studio checks for the STYL VFX slam telegraph prototype, run against the sandbox Studio only.

Needs work/styl-vfx-sandbox.rbxl open in its own Studio window with Play running (the MCP start_stop_play tool).
Every other Studio is refused. Results are merged into captures/studio_checks.json, so sections can be rerun alone.

    python outputs/research/styl-vfx/prototype/studio/run_checks.py [--only timing,accumulation] [--out FILE]

Evidence type: sandbox Studio single-client Play, a seeded diagnostic. It is not a device check or real play.
"""
from __future__ import annotations

import argparse
import base64
import json
import re
import statistics
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[4]
sys.path.insert(0, str(REPO / 'tools'))
from studio_mcp import Client  # noqa: E402

CHECKS = (HERE / 'checks.luau').read_text(encoding='utf-8')
CAPTURE_ROOT = REPO / 'outputs/research/styl-vfx/captures'
FPS = 60
SECTIONS = ('timing', 'hammer', 'accumulation', 'respawn', 'streamout', 'cancel', 'lag')
# Slam centres on each ground (sandbox.project.json swatches; grass is clear of the spawn), and the pinned phases
# captured: seconds after the cue's start.
GROUNDS = {'grass': (-30, -40), 'snow': (80, 0), 'sand': (-80, 0), 'basalt': (0, 80), 'clay': (80, 80)}
PHASES = (('onset', 0.15), ('mid', 0.6), ('late', 1.1), ('impact', 1.25))
# ColossalHammer phases (impact at 1.8 s, front at 26 studs per second): mid windup, the impact frame, and the front
# at about 10 and 21 studs, inside the 52-stud ground swatches. The player view is shot only with the front near.
HAMMER_PHASES = (('hwindup', 0.9), ('himpact', 1.8), ('hnear', 2.2), ('hfar', 2.6))
PLAYER_VIEW = ('grass', 'snow')
# Where sandbox.project.json puts each prototype file; --sync copies them in when Rojo is not serving the sandbox.
SOURCES = {
    'ReplicatedStorage.StylVfxProto.Shared.SlamTelegraph': 'shared/SlamTelegraph.luau',
    'ReplicatedStorage.StylVfxProto.Shared.EmitPlan': 'shared/EmitPlan.luau',
    'ReplicatedStorage.StylVfxProto.Shared.GroundTone': 'shared/GroundTone.luau',
    'ReplicatedStorage.StylVfxProto.Shared.WaveLook': 'shared/WaveLook.luau',
    'ReplicatedStorage.StylVfxProto.Client.TelegraphPlayer': 'client/TelegraphPlayer.luau',
    'ReplicatedStorage.StylVfxProto.Client.RobloxDraw': 'client/RobloxDraw.luau',
    'ReplicatedStorage.StylVfxProto.Shared.EmberLook': 'shared/EmberLook.luau',
    'ReplicatedStorage.StylVfxProto.Shared.KitTimeline': 'shared/KitTimeline.luau',
    'ReplicatedStorage.StylVfxProto.Client.EmberDraw': 'client/EmberDraw.luau',
    'ReplicatedStorage.StylVfxProto.Client.InkDraw': 'client/InkDraw.luau',
    'ReplicatedStorage.StylVfxProto.Shared.HeroTimeline': 'shared/HeroTimeline.luau',
    'ReplicatedStorage.StylVfxProto.Client.HeroFx': 'client/HeroFx.luau',
    'ReplicatedStorage.StylVfxProto.Shared.SoundCues': 'shared/SoundCues.luau',
    'ReplicatedStorage.StylVfxProto.Client.CuePlayer': 'client/CuePlayer.luau',
    'ServerScriptService.StylVfxProto.SlamDirector': 'server/SlamDirector.luau',
    'ServerScriptService.StylVfxProto.SlamServer': 'boot/SlamServer.server.luau',
    'StarterPlayer.StarterPlayerScripts.StylVfxProtoClient': 'boot/TelegraphClient.client.luau',
}


class Sandbox:
    def __init__(self) -> None:
        self.client = Client()
        ok, text = self.client.call('list_roblox_studios', {})
        studios = json.loads(text).get('studios', []) if ok else []
        match = [s for s in studios if 'styl-vfx-sandbox' in f"{s.get('name') or ''} {s.get('file') or ''}"]
        if not match:
            self.client.close()
            raise SystemExit(f'No sandbox Studio open; refusing. Open: {[s.get("name") for s in studios]}')
        self.sid = match[0]['id']
        self.label = 'desktop'

    def luau(self, model: str, call: str) -> str:
        code = f'local Checks = (function()\n{CHECKS}\nend)()\nreturn {call}'
        ok, text = self.client.call('execute_luau', {'code': code, 'datamodel_type': model, 'studio_id': self.sid})
        if not ok:
            raise RuntimeError(f'{model}: {call}: {text[:400]}')
        return text

    def data(self, model: str, call: str):
        return json.loads(self.luau(model, call))

    def mode(self) -> str:
        return self.client.call('get_studio_state', {'studio_id': self.sid})[1]

    def close(self) -> None:
        self.client.close()


def frames(seconds: float) -> float:
    return round(seconds * FPS, 3)


def spread(values: list[float]):
    if not values:
        return None
    return {'n': len(values), 'min': round(min(values), 3), 'median': round(statistics.median(values), 3), 'max': round(max(values), 3)}


def pick(state: dict) -> dict:
    stats, engine, memory = state['Stats'], state.get('Engine') or {}, state.get('Memory') or {}
    keep = ('FxChildren', 'FxDescendants', 'FxFolders', 'WorkspaceDescendants', 'InstanceCount', 'InstancesMb', 'LuaHeapMb', 'TotalMb')
    out = {k: stats[k] for k in ('Live', 'Watches', 'Frame', 'Seen', 'Records')}
    out.update({k: engine.get(k) for k in keep})
    out['ScriptHeapKb'] = memory.get('LuaHeapKb')
    return out


def record(state: dict, ident: int):
    return next((r for r in state['Records'] if r['Id'] == ident), None)


def timing(box: Sandbox, count: int = 10, gap: float = 0.4) -> dict:
    box.luau('Client', 'Checks.pin(nil)')
    box.luau('Client', 'Checks.clear()')
    box.data('Client', 'Checks.settle(5)')
    ids = box.data('Server', f'Checks.burst({count}, {gap}, 6)')
    state = box.data('Client', 'Checks.settle(20)')
    server = box.data('Server', 'Checks.report()')
    client_rows = []
    for r in state['Records']:
        if r['Id'] not in ids:
            continue
        span = (r['Ended'] - r['FirstDrawn']) if r.get('FirstDrawn') else 0
        client_rows.append({
            'Id': r['Id'],
            'Reason': r['Reason'],
            'CueToFirstDrawFrames': frames(r['FirstDrawn'] - r['Start']) if r.get('FirstDrawn') else None,
            'ImpactDrawLateFrames': frames(r['ImpactDrawn'] - r['Impact']) if r.get('ImpactDrawn') else None,
            'InsideAtImpact': r.get('InsideAtImpact'),
            'FramesStepped': r['Frames'],
            'StepHz': round(r['Frames'] / span, 1) if span > 0 else None,
        })
    server_rows = [{'Id': r['Id'], 'ResolveLateFrames': round(r['LateFrames'], 3), 'Hits': r['Hits']}
                   for r in server['Records'] if r['Id'] in ids]
    return {
        'slams': ids,
        'client': client_rows,
        'server': server_rows,
        'summary': {
            'impactDrawLateFrames': spread([r['ImpactDrawLateFrames'] for r in client_rows if r['ImpactDrawLateFrames'] is not None]),
            'cueToFirstDrawFrames': spread([r['CueToFirstDrawFrames'] for r in client_rows if r['CueToFirstDrawFrames'] is not None]),
            'serverResolveLateFrames': spread([r['ResolveLateFrames'] for r in server_rows]),
            'stepHz': spread([r['StepHz'] for r in client_rows if r['StepHz']]),
            'insideAtImpact': sum(1 for r in client_rows if r['InsideAtImpact']),
            'serverHits': sum(r['Hits'] for r in server_rows),
            'reasons': sorted({r['Reason'] for r in client_rows}),
        },
    }


def hammer(box: Sandbox, count: int = 10, gap: float = 0.4, distance: float = 26.0) -> dict:
    """ColossalHammer, Combat Systems' reference move: the client's windup must close on the server's impact frame,
    and the server's swept front must strike the player as it passes (distance / 26 s after impact, within the band)."""
    box.luau('Client', 'Checks.pin(nil)')
    box.luau('Client', 'Checks.clear()')
    box.data('Client', 'Checks.settle(5)')
    ids = box.data('Server', f'Checks.hammer({count}, {gap}, {distance})')
    state = box.data('Client', 'Checks.settle(20)')
    server = box.data('Server', 'Checks.report()')
    client_rows = []
    for r in state['Records']:
        if r['Id'] not in ids:
            continue
        span = (r['Ended'] - r['FirstDrawn']) if r.get('FirstDrawn') else 0
        client_rows.append({
            'Id': r['Id'],
            'Reason': r['Reason'],
            'CueToFirstDrawFrames': frames(r['FirstDrawn'] - r['Start']) if r.get('FirstDrawn') else None,
            'ImpactDrawLateFrames': frames(r['ImpactDrawn'] - r['Impact']) if r.get('ImpactDrawn') else None,
            'FramesStepped': r['Frames'],
            'StepHz': round(r['Frames'] / span, 1) if span > 0 else None,
        })
    server_rows = [{'Id': r['Id'], 'Hits': r['Hits'], 'SweepEndLateFrames': round(r['LateFrames'], 3),
                    'FrontEarlyFrames': round(r.get('FrontEarlyFrames') or 0, 3), 'FrontLateFrames': round(r.get('FrontLateFrames') or 0, 3)}
                   for r in server['Records'] if r['Id'] in ids]
    return {
        'move': 'ColossalHammer',
        'playerDistanceStuds': distance,
        'slams': ids,
        'client': client_rows,
        'server': server_rows,
        'summary': {
            'impactDrawLateFrames': spread([r['ImpactDrawLateFrames'] for r in client_rows if r['ImpactDrawLateFrames'] is not None]),
            'cueToFirstDrawFrames': spread([r['CueToFirstDrawFrames'] for r in client_rows if r['CueToFirstDrawFrames'] is not None]),
            'frontEarlyFrames': spread([r['FrontEarlyFrames'] for r in server_rows if r['Hits'] > 0]),
            'frontLateFrames': spread([r['FrontLateFrames'] for r in server_rows if r['Hits'] > 0]),
            'sweepEndLateFrames': spread([r['SweepEndLateFrames'] for r in server_rows]),
            'stepHz': spread([r['StepHz'] for r in client_rows if r['StepHz']]),
            'serverHits': sum(r['Hits'] for r in server_rows),
            'reasons': sorted({r['Reason'] for r in client_rows}),
        },
    }


def accumulation(box: Sandbox) -> list:
    rows = []
    for n in (1, 10, 50):
        box.luau('Client', 'Checks.clear()')
        before = box.data('Client', 'Checks.settle(5)')
        world_before = box.data('Server', 'Checks.serverWorld()')
        box.data('Server', f'Checks.burst({n}, 0.05, 20)')
        peak = box.data('Client', 'Checks.measure()')
        world_peak = box.data('Server', 'Checks.serverWorld()')
        after = box.data('Client', 'Checks.settle(20)')
        server = box.data('Server', 'Checks.report()')
        world_after = box.data('Server', 'Checks.serverWorld()')
        rows.append({
            'triggers': n,
            'before': pick(before),
            'peak': pick(peak),
            'after': pick(after),
            'clientCounts': after['Stats']['Counts'],
            'drawCounts': after.get('Draw'),
            'serverPending': server['Pending'],
            'serverCounts': server['Counts'],
            'serverWorld': {'before': world_before, 'peak': world_peak, 'after': world_after},
        })
    return rows


def respawn(box: Sandbox) -> dict:
    box.luau('Client', 'Checks.clear()')
    before = box.data('Client', 'Checks.settle(5)')
    hits_before = box.data('Server', 'Checks.serverWorld()')['SlamHits']
    cue = box.data('Server', 'Checks.slam({AtPlayer = true, OffsetX = 0, OffsetZ = -6, Windup = 420})')
    time.sleep(1.0)
    killed = box.luau('Server', 'Checks.kill()')
    time.sleep(0.5)
    dead = box.data('Client', 'Checks.measure()')
    time.sleep(3.5)
    back = box.data('Client', 'Checks.measure()')
    after = box.data('Client', 'Checks.settle(15)')
    server = box.data('Server', 'Checks.report()')
    hits_after = box.data('Server', 'Checks.serverWorld()')['SlamHits']
    return {
        'cue': cue,
        'killed': killed,
        'before': pick(before),
        'dead': pick(dead) | {'Root': dead.get('Root')},
        'respawned': pick(back) | {'Root': back.get('Root')},
        'after': pick(after),
        'record': record(after, cue['Id']),
        'serverRecord': next((r for r in server['Records'] if r['Id'] == cue['Id']), None),
        'slamHitsDelta': hits_after - hits_before,
    }


def streamout(box: Sandbox) -> dict:
    box.luau('Client', 'Checks.clear()')
    box.data('Client', 'Checks.settle(5)')
    anchored = box.data('Server', 'Checks.slam({X = 0, Z = -18, Windup = 600})')
    time.sleep(0.5)
    live = box.data('Client', 'Checks.measure()')
    moved = box.luau('Server', 'Checks.teleport(1600, 8, 0)')
    watch = box.data('Client', 'Checks.watchStream(9)')
    # Anchored to the boss while it is absent here: a streamed-out Instance argument arrives as nil.
    near = box.data('Server', 'Checks.slam({X = 1600, Z = -20, Windup = 120})')
    time.sleep(0.4)
    near_state = box.data('Client', 'Checks.measure()')
    # 1600 studs from this client: refused as far.
    far = box.data('Server', 'Checks.slam({X = 0, Z = -18, Anchor = false})')
    time.sleep(0.4)
    far_state = box.data('Client', 'Checks.measure()')
    box.luau('Server', 'Checks.teleport(0, 8, 0)')
    time.sleep(2.5)
    home = box.data('Client', 'Checks.measure()')
    result = {
        'anchoredCue': anchored,
        'liveBeforeMove': pick(live),
        'teleport': moved,
        'streamWatch': watch,
        'recordAnchored': record(far_state, anchored['Id']),
        'nearCueWhileBossAbsent': {'cue': near, 'stats': near_state['Stats'], 'bossPresent': near_state.get('Boss')},
        'farCue': {'cue': far, 'counts': far_state['Stats']['Counts']},
        'home': {'bossPresent': home.get('Boss'), 'stats': home['Stats']},
    }
    # Client-side stand-in for a stream-out: the boss leaves Workspace on this client only, then comes back.
    # The player stands at the spawn: 18 studs from the first slam (within reach, the warning stays) and 120 studs
    # from the second (out of reach, it ends).
    simulated = {}
    for label, z in (('withinReach', -18), ('outOfReach', -120)):
        box.luau('Client', 'Checks.clear()')
        box.data('Client', 'Checks.settle(5)')
        sim = box.data('Server', f'Checks.slam({{X = 0, Z = {z}, Windup = 600}})')
        time.sleep(0.5)
        hidden = box.luau('Client', 'Checks.hideAnchor()')
        time.sleep(0.3)
        sim_state = box.data('Client', 'Checks.measure()')
        restored = box.luau('Client', 'Checks.showAnchor()')
        simulated[label] = {
            'cue': sim, 'hidden': hidden, 'restored': restored, 'root': sim_state.get('Root'),
            'stats': sim_state['Stats'], 'record': record(sim_state, sim['Id']),
        }
    box.luau('Client', 'Checks.clear()')
    result['simulated'] = simulated
    result['after'] = pick(box.data('Client', 'Checks.settle(5)'))
    return result


def cancel(box: Sandbox) -> dict:
    box.luau('Client', 'Checks.clear()')
    box.data('Client', 'Checks.settle(5)')
    hits_before = box.data('Server', 'Checks.serverWorld()')['SlamHits']
    cue = box.data('Server', 'Checks.slam({AtPlayer = true, OffsetZ = -6, Windup = 300})')
    time.sleep(1.0)
    cancelled = box.data('Server', f'Checks.cancel({cue["Id"]})')
    time.sleep(0.4)
    state = box.data('Client', 'Checks.measure()')
    time.sleep(4.5)
    server = box.data('Server', 'Checks.report()')
    hits_after = box.data('Server', 'Checks.serverWorld()')['SlamHits']
    rec = record(state, cue['Id'])
    return {
        'cue': cue,
        'cancelled': cancelled,
        'record': rec,
        'fadeSecondsAfterCancelCall': None if not rec else round(rec['Ended'] - cue['Start'] - 1.0, 3),
        'state': pick(state),
        'serverPending': server['Pending'],
        'serverResolvedThisId': any(r['Id'] == cue['Id'] for r in server['Records']),
        'slamHitsDelta': hits_after - hits_before,
    }


def lag(box: Sandbox) -> dict:
    before = box.data('Client', 'Checks.lag(nil)')
    set_result = box.data('Client', 'Checks.lag(0.2)')
    if not set_result.get('Ok'):
        return {'available': False, 'before': before, 'set': set_result}
    try:
        time.sleep(1.0)
        measured = timing(box, count=5, gap=0.5)
    finally:
        reset = box.data('Client', f'Checks.lag({before.get("Lag", "0")})')
    return {'available': True, 'simulatedIncomingLagSeconds': 0.2, 'before': before, 'reset': reset, 'timing': measured}


def shoot(box: Sandbox, folder: Path, name: str, camera: list, target: list) -> str:
    ok, text = box.client.call('screen_capture', {
        'studio_id': box.sid, 'capture_id': name, 'camera_position': camera, 'look_at_position': target})
    if not ok or not box.client.images:
        raise RuntimeError(f'capture {name}: {text[:200]}')
    path = folder / f'{name}.jpg'
    path.write_bytes(base64.b64decode(box.client.images[0]))
    return path.name


def captures(box: Sandbox) -> dict:
    """Pinned phases on each ground from a fixed camera, each with a matching shot of the bare ground (readability.py)."""
    folder = CAPTURE_ROOT / f'readability-{box.label}'
    folder.mkdir(parents=True, exist_ok=True)
    box.luau('Client', 'Checks.stage()')
    environment = box.data('Client', 'Checks.environment()')
    names = []
    for ground, (cx, cz) in GROUNDS.items():
        views = {'over': ([cx, 22, cz + 38], [cx, 0, cz - 2])}
        if ground in PLAYER_VIEW:
            views['player'] = ([cx + 2, 9, cz + 16], [cx, 2, cz - 6])
        box.luau('Client', 'Checks.pin(nil)')
        box.luau('Client', 'Checks.clear()')
        time.sleep(0.5)
        for view, (camera, target) in views.items():
            names.append(shoot(box, folder, f'{ground}{view}_base', camera, target))
        box.luau('Client', f'Checks.pin({PHASES[0][1]})')
        box.data('Server', f'Checks.slam({{X = {cx}, Z = {cz}, Anchor = false}})')
        time.sleep(0.5)
        for phase, seconds in PHASES:
            box.luau('Client', f'Checks.pin({seconds})')
            time.sleep(0.4)
            for view, (camera, target) in views.items():
                if view == 'player' and phase not in ('mid', 'late'):
                    continue
                names.append(shoot(box, folder, f'{ground}{view}_{phase}', camera, target))
        box.luau('Client', 'Checks.clear()')
        box.luau('Client', f'Checks.pin({HAMMER_PHASES[0][1]})')
        box.data('Server', f'Checks.slam({{X = {cx}, Z = {cz}, Anchor = false, Move = "ColossalHammer"}})')
        time.sleep(0.5)
        for phase, seconds in HAMMER_PHASES:
            box.luau('Client', f'Checks.pin({seconds})')
            time.sleep(0.4)
            for view, (camera, target) in views.items():
                if view == 'player' and phase != 'hnear':
                    continue
                names.append(shoot(box, folder, f'{ground}{view}_{phase}', camera, target))
        box.luau('Client', 'Checks.clear()')
    box.luau('Client', 'Checks.pin(nil)')
    return {'folder': folder.relative_to(REPO).as_posix(), 'environment': environment, 'shots': names}


def sync(box: Sandbox) -> dict:
    """Copies the prototype's sources into the sandbox's Edit data model."""
    out = {}
    for place_path, rel in SOURCES.items():
        source = (HERE.parent / rel).read_text(encoding='utf-8')
        level = 1
        while f']{"=" * level}]' in source:
            level += 1
        eq = '=' * level
        names = ', '.join(json.dumps(name) for name in place_path.split('.'))
        code = (
            # A missing last step is a new ModuleScript (an older sandbox build without it); any other gap is an error.
            f'local names = {{ {names} }}\nlocal target: any = game\nfor i, name in names do\n'
            '\tlocal child = target:FindFirstChild(name)\n'
            '\tif not child and i == #names then\n\t\tchild = Instance.new("ModuleScript")\n\t\tchild.Name = name\n\t\tchild.Parent = target\n\tend\n'
            '\tassert(child, name)\n\ttarget = child\nend\n'
            f'local source = [{eq}[{source}]{eq}]\n'
            'if target.Source == source then return "same" end\n'
            'local ok = pcall(function() game:GetService("ScriptEditorService"):UpdateSourceAsync(target, function() return source end) end)\n'
            'if not ok then target.Source = source end\n'
            'return if target.Source == source then "updated" else "MISMATCH"'
        )
        ok, text = box.client.call('execute_luau', {'code': code, 'datamodel_type': 'Edit', 'studio_id': box.sid})
        out[place_path] = text if ok else f'error: {text[:200]}'
    return out


def slug(text: str) -> str:
    return re.sub(r'[^a-z0-9]+', '-', text.lower()).strip('-')


def start_play(box: Sandbox) -> None:
    box.client.call('start_stop_play', {'is_start': True, 'studio_id': box.sid})
    for _ in range(30):
        time.sleep(1.0)
        try:
            if box.luau('Client', 'Checks.ready()').strip() == 'ready':
                return
        except RuntimeError:
            continue
    raise RuntimeError('the client never became ready')


def main() -> int:
    parser = argparse.ArgumentParser(description='Slam telegraph Studio checks (sandbox only).')
    parser.add_argument('--only', default=','.join(SECTIONS))
    parser.add_argument('--out', default=str(CAPTURE_ROOT / 'studio_checks.json'))
    parser.add_argument('--sync', action='store_true', help='copy the prototype sources into the sandbox (Edit mode) and stop')
    parser.add_argument('--phone', help='device simulator preset, e.g. "Samsung Galaxy A06"; set in Edit, then Play, run, stop, reset')
    parser.add_argument('--quality', type=int, help='Studio QualityLevel for the run (1-21, 0 Automatic); restored afterwards')
    parser.add_argument('--tag', help='extra label for this run, e.g. focused or unfocused')
    args = parser.parse_args()
    box = Sandbox()
    if args.sync:
        try:
            if 'Current Studio Mode: Edit' not in box.mode():
                raise SystemExit('Stop Play in the sandbox before syncing.')
            print(json.dumps(sync(box), indent=1))
        finally:
            box.close()
        return 0
    managed = bool(args.phone) or args.quality is not None
    parts = [slug(args.phone) if args.phone else 'desktop']
    if args.quality is not None:
        parts.append(f'q{args.quality:02d}')
    if args.tag:
        parts.append(slug(args.tag))
    box.label = '-'.join(parts)
    results: dict = {
        f'when@{box.label}': time.strftime('%Y-%m-%d %H:%M:%S %z'),
        'evidence': 'sandbox Studio, single-client Play; seeded diagnostic, not a device check or real play',
    }
    restore_quality = None
    try:
        if managed:
            if 'Current Studio Mode: Edit' not in box.mode():
                raise SystemExit('Stop Play first: --phone and --quality set Studio up in Edit mode.')
            match = re.search(r'Level(\d+)', box.luau('Edit', 'Checks.quality(nil)'))
            restore_quality = int(match.group(1)) if match else 0
            if args.quality is not None:
                box.luau('Edit', f'Checks.quality({args.quality})')
            if args.phone:
                results[f'device@{box.label}'] = box.data('Edit', f'Checks.device({json.dumps(args.phone)})')
            start_play(box)
        elif 'Current Studio Mode: Play' not in box.mode():
            raise SystemExit('Start Play in the sandbox first.')
        box.luau('Client', 'Checks.stage()')
        results[f'environment@{box.label}'] = box.data('Client', 'Checks.environment()')
        for name in args.only.split(','):
            started = time.time()
            try:
                results[f'{name}@{box.label}'] = globals()[name](box)
            except Exception as error:  # one failed section must not lose the others
                results[f'{name}@{box.label}'] = {'error': f'{type(error).__name__}: {error}'}
            print(f'{name}@{box.label}: {time.time() - started:.1f}s', flush=True)
    finally:
        if managed:
            for step in ('stop', 'device', 'quality'):
                try:
                    if step == 'stop':
                        box.client.call('start_stop_play', {'is_start': False, 'studio_id': box.sid})
                        time.sleep(2.0)
                    elif step == 'device' and args.phone:
                        box.luau('Edit', 'Checks.device("default")')
                    elif step == 'quality' and restore_quality is not None:
                        box.luau('Edit', f'Checks.quality({restore_quality})')
                except Exception as error:
                    print(f'cleanup {step} failed: {error}', flush=True)
        box.close()
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    merged = json.loads(out.read_text(encoding='utf-8')) if out.exists() else {}
    merged.update(results)
    out.write_text(json.dumps(merged, indent=1), encoding='utf-8')
    print(out)
    return 0


if __name__ == '__main__':
    sys.exit(main())
