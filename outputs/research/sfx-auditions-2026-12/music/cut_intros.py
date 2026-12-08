"""Cut each boss take's intro, 0 s to the loop start's sample, as NAME_intro.wav (no fade), and record it in loops.json.

python -I cut_intros.py LIBS RAW_DIR LOOP_DIR OUT_DIR   (after seams.py; encode the wavs to .ogg with ffmpeg libvorbis)

The loop master starts at sample round(loop_start_s * sr) of the same take (make_loops.py / seams.py), so the intro
ends on the sample before it and the game hands off intro -> loop exactly as the take plays.
"""
import json, os, sys
sys.path.insert(0, sys.argv[1])
import soundfile as sf  # noqa: E402
RAW, LOOPS, OUT = sys.argv[2], sys.argv[3], sys.argv[4]
P = os.path.join(LOOPS, "loops.json")
L = json.load(open(P, encoding="utf-8"))
for name, v in L.items():
    x, sr = sf.read(os.path.join(RAW, name + ".mp3"), always_2d=True)
    s0 = int(round(v["loop_start_s"] * sr))
    sf.write(os.path.join(OUT, name + "_intro.wav"), x[:s0].astype("float32"), sr, subtype="PCM_24")
    v["intro_end_s"] = v["loop_start_s"]
    v["intro"] = name + "_intro.ogg"
    v["intro_samples"] = s0
    v["intro_note"] = "Play the intro once, then the loop master; the intro ends on the sample before the loop's first (same take), no fade."
    print(name, sr, s0, round(s0 / sr, 3))
json.dump(L, open(P, "w", encoding="utf-8"), indent=1)
