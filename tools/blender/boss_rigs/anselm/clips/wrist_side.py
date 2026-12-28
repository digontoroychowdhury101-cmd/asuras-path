"""The bend of Anselm's wrist split into sideways and forwards, and how fast a hand turns.   from wrist_side import split, turn
split(L, H, side): L, H = the 3x3 of LowerArm and Hand, moves from rest as in D -> (sideways, forwards) in degrees.
   sideways: + to the thumb's side, - to the little finger's side.   forwards: + towards the palm, - towards the back of the hand.
turn(H): (pictures,3,3) -> degrees from each picture to the next"""
import json, os
import numpy as np
unit = lambda v: v / np.linalg.norm(v); _at = {j["name"]: np.array(j["at"], float) for j in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "joints_form1.json")))["joints"]}
AX = {}
for s in ("Right", "Left"):
    a = unit(_at[s + "Middle1"] - _at[s + "Hand"]); r = _at[s + "Index1"] - _at[s + "Little1"]; r = unit(r - a * (r @ a)); p = np.cross(a, r); p = p if p @ (_at[s + "Middle3"] - _at[s + "Middle1"]) > 0 else -p
    AX[s] = dict(forearm=unit(_at[s + "Hand"] - _at[s + "LowerArm"]), along=a, thumb=r, palm=p)


def split(L, H, side="Right"):
    x = AX[side]; f = H.T @ L @ x["forearm"]; return float(-np.degrees(np.arcsin(np.clip(f @ x["thumb"], -1, 1)))), float(np.degrees(np.arctan2(-(f @ x["palm"]), f @ x["along"])))


def turn(H): return np.degrees(np.arccos(np.clip((np.einsum("nij,nij->n", H[1:], H[:-1]) - 1) / 2, -1, 1)))


if __name__ == "__main__":
    for s in AX: print(s, {k: v.round(4).tolist() for k, v in AX[s].items()}, "at rest", np.round(split(np.eye(3), np.eye(3), s), 1))
    for s in AX:      # a hand turned by hand: 30 degrees to the little finger, then 20 to the palm
        x = AX[s]; R0 = np.eye(3); c = np.cross(x["along"], -x["thumb"]); K = np.array([[0, -c[2], c[1]], [c[2], 0, -c[0]], [-c[1], c[0], 0]]); R = lambda d: np.eye(3) + np.sin(np.radians(d)) * K + (1 - np.cos(np.radians(d))) * K @ K; a, b = split(R0, R0, s), split(R0, R(30), s); assert b[0] < a[0] - 20, (a, b)
        c = np.cross(x["along"], x["palm"]); K = np.array([[0, -c[2], c[1]], [c[2], 0, -c[0]], [-c[1], c[0], 0]]); b = split(R0, R(20), s); assert b[1] > a[1] + 14, (a, b)
    print("signs ok")
