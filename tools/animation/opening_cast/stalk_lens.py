"""The player's locked-on camera as the game has it, for every drawing of a foe: nothing but numpy, travels with a cloud job."""
import numpy as np

HALF = 35.0  # degrees, half of the 70 degree lens (Config.Camera.FOV)
# measured by Player feel from CameraController.luau, 26 Dec 2026: studs to the foe; the lens to the right of, above and behind the player; its way (the player looks along -z)
TODAY = np.array([
    [5, 6.161, 4.370, 9.746, -.3632, .0028, -.9317], [7, 6.270, 4.369, 10.261, -.3456, .0028, -.9384], [8, 6.326, 4.368, 10.524, -.3381, .0028, -.9411],
    [9, 5.266, 4.367, 11.195, -.2404, .0028, -.9707], [12, 1.800, 4.365, 12.703, 0, .0028, -1], [16, 1.800, 4.965, 13.799, 0, -.0409, -.9992]])


def lens(away, back=None, tilt=None):
    """studs from the player -> place of the lens and its way, in studs, the foe at 0 looking along -z at the player; while he moves the lens has not everywhere arrived: back and tilt are the studs it stands back and is tipped for"""
    side, x, z = (np.interp(away, TODAY[:, 0], TODAY[:, k]) for k in (1, 4, 6))
    (up, back), y = (np.interp(away if back is None else back, TODAY[:, 0], TODAY[:, k]) for k in (2, 3)), np.interp(away if tilt is None else tilt, TODAY[:, 0], TODAY[:, 5])
    f = np.array([-x, y, -z])
    return np.array([-side, up, -(away + back)]), f / np.linalg.norm(f)


def follow(want, pace, most=np.inf, dt=1 / 30):
    """The game's critically damped spring (CameraController.stepSpring) after a wish that itself moves at most `most` a second; pace: one, or one a picture"""
    aim, at, speed, out, h = want[0], want[0], 0.0, [], dt / 4
    for w, pace in zip(want, np.broadcast_to(pace, len(want))):
        aim += np.clip(w - aim, -most * dt, most * dt)
        for _ in range(4):
            speed += (pace * pace * (aim - at) - 2 * pace * speed) * h
            at += speed * h
        out.append(at)
    return np.array(out)


def watch(way, dist, dt=1 / 30):
    """The game's locked view after a foe that moves, from the way to him (radians) and his studs, a picture each -> its yaw, and the studs for which it stands aside, stands back and is tipped: lens(*row[1:])"""
    way = np.unwrap(way)
    lead = np.clip(follow(np.gradient(way, dt), 22, dt=dt) * 2 / 22, -np.radians(24), np.radians(24))  # it leads him as he circles
    nearer = np.r_[False, np.diff(dist) <= 0]
    return np.c_[follow(way + lead, 22, np.radians(400), dt), follow(dist, np.where(nearer, 5, 2), dt=dt), follow(dist, 8, dt=dt), follow(dist, 22, dt=dt)]


def posts(n=46, seed=3):
    """Dark stumps far out in the lake, uneven, only so that one sees who goes: (x, z, half width, height), studs, the player's first place in the middle"""
    r = np.random.default_rng(seed)
    a, q = np.sort(r.uniform(0, 2 * np.pi, n)), r.uniform(58, 120, n)
    return np.c_[np.sin(a) * q, np.cos(a) * q, r.uniform(.8, 3.4, n), r.uniform(5, 30, n) * r.uniform(.4, 1, n)]


if __name__ == "__main__":
    q = follow(np.r_[0.0, np.ones(60)], 22)
    assert abs(q[-1] - 1) < .01 and q.max() < 1.01 and .3 < q[4] < .95, q[:8]  # comes after, arrives, never swings past
    assert np.ptp(np.diff(follow(np.arange(90) * .01, 22))[30:]) < 1e-6
    way = np.arange(960) / 240 * np.radians(20)  # he circles 20 degrees a second: with its lead the view does not trail him, without it nearly 2 degrees
    q = watch(way, np.linspace(16, 9, 960), 1 / 240)  # in fine steps; at 30 pictures a second the last picture is .4 degrees ahead
    assert abs(np.degrees(q[-1, 0] - way[-1])) < .1 and np.degrees(way[-1] - follow(way, 22, dt=1 / 240)[-1]) > 1.5 and 9 < q[-1, 3] < q[-1, 2] < q[-1, 1] < 11, q[-1]
    e, f = lens(12)
    assert np.allclose(e, lens(12, 12, 12)[0])
    assert np.allclose(e, (-1.8, 4.365, -24.703)) and f[2] > .99
    print("ok")
