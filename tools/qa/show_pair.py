"""Joins two show_take.py films into one: today on the left, new on the right, the standing still cut out (24 Dec 2026).
    PYTHONUTF8=1 python tools/qa/show_pair.py TODAY_FOLDER NEW_FOLDER OUT_FOLDER [scene ...]
It keeps the frames that carry show_take's magenta square, stretch by stretch, so each blow or step starts level on both sides.
Strikes play back to back at full speed, then once at a third. Each scene gives SCENE.mp4 (1280 wide, small enough for a phone), SCENE_still.jpg for its place on a page, and SCENE.jpg, a
sheet to look it over by."""
import io, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FPS, SIDE = 30, (720, 604)
TITLES = {"moving": "Moving", "moving2": "Jump, slide, stop", "sword": "Sword", "fists": "Bare hands", "daggers": "Twin daggers", "glaive": "Glaive art", "sabre": "Sabre art", "guard": "Guard",
          "finish": "Finishing blow", "bulwark": "The Bulwark beside you"}
# Films from the player's own camera carry no mark: where the same moment starts in each (films 165 and 204), and how long.
VIEWS = {"finish": (6.95, 6.15, 2.4), "bulwark": (6.6, 6.6, 9.0)}
# Film 176 took today's strikes with a 33 degree lens, the new ones are taken with 25: today's are cut in to the same size.
CLOSER = dict.fromkeys(("sword", "fists", "daggers", "glaive", "sabre"), 1.336)
FONT = lambda n: ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", n)


def frames(path, zoom=1.0):
    """The middle of every frame, cut to half its width (and in by `zoom`), and whether it carries the mark."""
    w, h = map(int, subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v", "-show_entries", "stream=width,height", "-of", "csv=p=0", str(path)],
                                   capture_output=True, text=True, check=True).stdout.strip().split(",")[:2])
    pipe = subprocess.Popen(["ffmpeg", "-v", "error", "-i", str(path), "-r", str(FPS), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], stdout=subprocess.PIPE)
    wide = min(w, round(h * SIDE[0] / SIDE[1]))
    while len(raw := pipe.stdout.read(w * h * 3)) == w * h * 3:
        a = np.frombuffer(raw, np.uint8).reshape(h, w, 3)
        r, g, b = a[8:28, 8:28].reshape(-1, 3).mean(0)
        x, tall, broad = (w - wide) // 2, round(h / zoom), round(wide / zoom)
        a = a[(h - tall) // 2:(h + tall) // 2, x + (wide - broad) // 2:x + (wide + broad) // 2]
        small = io.BytesIO()  # kept small: a film's plain frames would fill the memory
        Image.fromarray(a).resize(SIDE).save(small, "JPEG", quality=95)
        yield small, r > 170 and b > 170 and g < 90
    pipe.wait()


def stretches(path, zoom=1.0):
    out, on = [], False
    for picture, marked in frames(path, zoom):
        if marked and not on:
            out.append([])
        if marked:
            out[-1].append(picture)
        on = marked
    out = [s for s in out if len(s) >= 0.3 * FPS]
    if not out:
        sys.exit(f"{path}: no frame carries the mark, so nothing was filmed doing anything")
    return out


def cut(path, start, seconds):
    return [p for i, (p, _) in enumerate(frames(path)) if start <= i / FPS < start + seconds]


def join(old, new, note):
    """One picture: both sides, with their names under them."""
    board = Image.new("RGB", (SIDE[0] * 2 + 8, SIDE[1] + 56), (14, 14, 16))
    board.paste(Image.open(old), (0, 0)); board.paste(Image.open(new), (SIDE[0] + 8, 0))
    d = ImageDraw.Draw(board)
    d.text((16, SIDE[1] + 8), "TODAY", font=FONT(30), fill=(240, 180, 90))
    d.text((SIDE[0] + 24, SIDE[1] + 8), "NEW", font=FONT(30), fill=(120, 215, 130))
    if note:
        d.text((SIDE[0] * 2 - 8, SIDE[1] + 14), note, font=FONT(22), fill=(200, 200, 200), anchor="ra")
    return board


def main():
    today, new, out = map(Path, sys.argv[1:4])
    out.mkdir(parents=True, exist_ok=True)
    for scene in sys.argv[4:] or [s for s in TITLES if (today / f"today_{s}.mp4").exists() and (new / f"new_{s}.mp4").exists()]:
        if scene in VIEWS:
            t, n, seconds = VIEWS[scene]
            a, b = [cut(today / f"today_{scene}.mp4", t, seconds)], [cut(new / f"new_{scene}.mp4", n, seconds)]
        else:
            a, b = stretches(today / f"today_{scene}.mp4", CLOSER.get(scene, 1.0)), stretches(new / f"new_{scene}.mp4")
        print(scene, "today", [round(len(s) / FPS, 1) for s in a], "new", [round(len(s) / FPS, 1) for s in b])
        if len(a) != len(b):
            sys.exit("  the two films do not have the same number of stretches, so they cannot be laid side by side: film that scene again")
        pairs = [[(x[min(i, len(x) - 1)], y[min(i, len(y) - 1)]) for i in range((min if scene in CLOSER else max)(len(x), len(y)))] for x, y in zip(a, b)]
        reel = [(o, n, TITLES[scene], 1) for pair in pairs for o, n in pair]
        if scene not in ("moving", "moving2", "guard", *VIEWS):
            reel += [(o, n, "A third of the speed", 3) for pair in (pairs[-1:] if scene == "sword" else pairs) for o, n in pair]
        elif scene == "finish":
            reel += [(o, n, "Half speed", 2) for o, n in pairs[0]]
        w, h = join(*reel[0][:3]).size
        pipe = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", str(FPS), "-i", "-",
                                 "-vf", "scale=1280:-2", "-threads", "2", "-c:v", "libx264", "-crf", "24", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out / f"{scene}.mp4")], stdin=subprocess.PIPE)
        for o, n, note, times in reel:
            pipe.stdin.write(join(o, n, note).tobytes() * times)
        pipe.stdin.close()
        if pipe.wait():
            sys.exit(f"{scene}: ffmpeg failed")
        every = [p for pair in pairs for p in pair]
        middle = every[len(every) // 3]
        join(*middle, TITLES[scene]).resize((1280, 584)).save(out / f"{scene}_still.jpg", quality=85)
        picks = [every[round(i * (len(every) - 1) / 11)] for i in range(12)]
        sheet = Image.new("RGB", (4 * 482, 3 * 222), (14, 14, 16))
        for i, (o, n) in enumerate(picks):
            sheet.paste(join(o, n, "").resize((478, 218)), (i % 4 * 482, i // 4 * 222))
        sheet.save(out / f"{scene}.jpg", quality=90)
        print("  ", out / f"{scene}.mp4", round(sum(r[3] for r in reel) / FPS, 1), "s")


if __name__ == "__main__":
    main()
