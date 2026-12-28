"""Wait until the PC is calm enough for a check: CPU under 70% (3 s average) and enough free memory. python calm.py [GB=2] [minutes=9]; exit 0 calm, 1 gave up"""
import ctypes, sys, time
class M(ctypes.Structure): _fields_ = [("n", ctypes.c_ulong), ("load", ctypes.c_ulong)] + [(k, ctypes.c_ulonglong) for k in ("total", "free", "a", "b", "c", "d", "e")]
def free(): m = M(); m.n = ctypes.sizeof(m); ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m)); return m.free / 2**30
def cpu(s=3):
    def t(): v = [ctypes.c_ulonglong() for _ in range(3)]; ctypes.windll.kernel32.GetSystemTimes(*map(ctypes.byref, v)); return [x.value for x in v]
    a = t(); time.sleep(s); b = t(); idle, total = b[0] - a[0], b[1] - a[1] + b[2] - a[2]; return 100 * (1 - idle / max(total, 1))
gb, mins = float((sys.argv + ["2"])[1]), float((sys.argv + ["2", "9"])[2] if len(sys.argv) > 2 else 9); end = time.time() + mins * 60
while True:
    c, f = cpu(), free()
    if c < 70 and f > gb: print("calm: cpu %.0f%%, %.1f GB free" % (c, f)); sys.exit(0)
    if time.time() > end: print("still busy: cpu %.0f%%, %.1f GB free" % (c, f)); sys.exit(1)
    time.sleep(5)
