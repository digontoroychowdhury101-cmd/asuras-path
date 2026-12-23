"""Skarn's tail and wings never go through the floor (orchestrator, 20 Dec: 15 clips put the tail tip up to 9 studs under it,
6 sank a wing up to 21). Every clip, baked as wyrm_clips bakes it, keeps the tail's underside (its bones less the measured tail
depth) and the wings' skin within 0.1 studs of the floor on grounded frames, and a held pose's chin within CHIN_SLACK.
The bake is deterministic from its inputs, so a pass stamps their hash in data/floor_pass.txt and a later run with the same
inputs skips the three-minute bake. Commit the stamp with any change to wyrm_clips.py or its data. --full ignores the stamp."""
import hashlib
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent / "animation" / "wyrm"
STAMP = HERE / "data" / "floor_pass.txt"
digest = hashlib.sha256()
for f in (HERE / "wyrm_clips.py", HERE / "data" / "rest.json", HERE / "data" / "underside.json"):
    digest.update(f.read_bytes().replace(b"\r\n", b"\n"))
key = digest.hexdigest()
if "--full" not in sys.argv and STAMP.exists() and STAMP.read_text().strip() == key:
    print("wyrm floor: inputs unchanged since the last full pass (%s), skipped" % key[:12])
    sys.exit(0)

sys.path.insert(0, str(HERE))
import wyrm_clips as W

assert W.UNDERSIDE, "tools/animation/wyrm/data/underside.json is missing: run wyrm_underside.py in Blender"
bad, seen = [], []
for name, spec in W.clip_specs().items():
    grounded = [f for f in W.bake(spec) if W.on_ground(spec, f)]
    for key_, bones, sink, fail in (("tail", W.TAIL, W.FLOOR_SINK, True), ("wing", W.WINGS, W.FLOOR_SINK, True),
                                    ("jaw", ("Jaw",), W.CHIN_SLACK + 1e-6, spec["held"])):
        low = min(((W.over_floor(f, b), b, f["t"]) for f in grounded for b in bones), default=None)
        if low and low[0] < -sink:
            line = "%s %s %.2f studs under at %.2f" % (name, low[1], -low[0] * W.STUDS * W.GAME_SCALE, low[2])
            (bad if fail else seen).append(line)
for line in seen:
    print("NOTE", line)
assert not bad, "through the floor: " + "; ".join(bad)
STAMP.write_text(key + "\n")
print("wyrm floor: tails and wings on or over the floor, held chins within 1 stud, in %d clips (stamped)" % len(W.clip_specs()))
