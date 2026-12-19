"""wyrm_export.py refuses bakes older than wyrm_clips.py (20 Dec: 14 Dec bakes would have written old motion over five
committed clips). A stale bake stops main() before it writes anything; a fresh one passes the guard."""
import os, sys, tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "animation" / "wyrm"))
import wyrm_export as W

src = (W.HERE / "wyrm_clips.py").stat().st_mtime
with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    for name, dt in (("Old", -60), ("Fresh", 60)):
        (d / (name + ".json")).write_text("{}")
        os.utime(d / (name + ".json"), (src + dt, src + dt))
    assert W.stale_bakes(d) == ["Old"], W.stale_bakes(d)
    W.BAKE = d
    try:
        W.main()
        raise AssertionError("main() exported a stale bake")
    except SystemExit as e:
        assert "Old" in str(e) and "Fresh" not in str(e), e
print("wyrm export guard: stale bake refused, fresh bake passes")
