"""MEASURE: chain_test.luau inside one short Play, no film, nothing saved. python chain_test.py OUTFILE"""
import sys, time
from pathlib import Path
sys.path.insert(0, "C:/Users/disha/AsurasPath/tools/qa")
import film_preflight as fp

t = fp.Take(str(Path(sys.argv[1]).parent)); t.ready()
try:
    t.tool("start_stop_play", is_start=True); t.playing = True; time.sleep(25)
    got = t.luau(Path(__file__).with_suffix(".luau").read_text("utf-8"), "Server"); Path(sys.argv[1]).write_text(got, "utf-8"); print(got)
finally: t.__exit__()
