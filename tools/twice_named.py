"""One name for two things in a long script (ticket 1276: `b_` held Anselm's mesh, a loop further down counted with the same name, and the function
that draws him read the number).   python tools/twice_named.py SCRIPT.py ..      exit 1 and one line for each such name; --selftest
Told: a name that a function reads, that the main script fills in one place and that a loop of the main script also counts with, where the function
is called after or inside that loop. Two plain fillings of one name are common and mostly meant (12 of 195 good jobs, 26 Dec 2026): not told."""
import ast
import sys

INNER = (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef, ast.Lambda, ast.ListComp, ast.GeneratorExp, ast.DictComp, ast.SetComp)
LOOPS = (ast.For, ast.AsyncFor)


def names(node, kind):
    return [x for x in ast.walk(node) if isinstance(x, ast.Name) and isinstance(x.ctx, kind)]


def twice(text):
    tree, filled, counted, calls = ast.parse(text), {}, {}, {}

    def main(node):
        """What the main script itself does, without looking into functions."""
        for c in ast.iter_child_nodes(node):
            if isinstance(c, INNER):
                continue
            if isinstance(c, LOOPS):
                for x in names(c.target, ast.Store):
                    counted.setdefault(x.id, []).append(c.lineno)
            elif isinstance(c, (ast.Assign, ast.AnnAssign)):
                for t in getattr(c, "targets", [getattr(c, "target", None)]):
                    for x in names(t, ast.Store):
                        filled.setdefault(x.id, []).append(c.lineno)
            if isinstance(c, ast.Name) and isinstance(c.ctx, ast.Load):
                calls[c.id] = max(calls.get(c.id, 0), c.lineno)
            main(c)

    main(tree)
    found = {}

    def look(node, own, top):
        for c in ast.iter_child_nodes(node):
            mine, name = set(), top
            if isinstance(c, INNER):
                said = {n for x in ast.walk(c) if isinstance(x, ast.Global) for n in x.names}
                mine = {x.id for x in names(c, ast.Store)} | {a.arg for x in ast.walk(c) if isinstance(x, ast.arguments) for a in [*x.posonlyargs, *x.args, *x.kwonlyargs, x.vararg, x.kwarg] if a}
                mine -= said
                name = top or getattr(c, "name", None)
                if isinstance(c, ast.FunctionDef):
                    for x in names(c, ast.Load):
                        if x.id not in own | mine and x.id in filled and x.id in counted:
                            found.setdefault(x.id, set()).add(name)
            look(c, own | mine, name)

    look(tree, set(), None)
    # a function used only before the loop still reads the first thing: `reach` follows functions that call each other
    uses = {f.name: {x.id for x in names(f, ast.Load)} for f in tree.body if isinstance(f, ast.FunctionDef)}
    def last(f, seen=()):
        return max([calls.get(f, 0)] + [last(g, (*seen, f)) for g, u in uses.items() if f in u and g not in seen and g != f])
    out = []
    for n, by in sorted(found.items()):
        loop = [l for l in counted[n] if any(last(f) >= l for f in by) and min(filled[n]) < l]
        if loop:
            out.append(f"'{n}' is filled in line {min(filled[n])}, a loop in line {loop[0]} counts with the same name, and {', '.join(sorted(by))}() reads it")
    return out


def selftest():
    bad = "b = {'a': 1}\ndef draw(t):\n    return b['a'] + t\nfor b in range(3):\n    pass\nprint(draw(1))\n"
    through = "b = [1]\ndef one():\n    return b[0]\ndef two():\n    return one()\nfor b in range(3):\n    two()\n"
    assert len(twice(bad)) == 1 and "line 4" in twice(bad)[0], twice(bad)
    assert len(twice(through)) == 1, twice(through)
    for good in (bad.replace("for b", "for c"), bad.replace("def draw(t):", "def draw(t, b=b):"), "b = [1]\ndef draw():\n    return b[0]\ndraw()\nfor b in range(3):\n    pass\n",
                 "b = [1]\ndef draw():\n    for b in range(2):\n        print(b)\nfor b in range(3):\n    draw()\n", "for i in range(3):\n    pass\ndef draw():\n    return i\ndraw()\n",
                 "b = 1\nb = 2\ndef draw():\n    return b\ndraw()\n", "b = [1]\ndef draw():\n    return b[0]\nx = [b for b in range(3)]\ndraw()\n"):
        assert not twice(good), (good, twice(good))
    print("twice_named: 2 bad scripts told, 7 good ones not")


if __name__ == "__main__":
    if sys.argv[1:] == ["--selftest"]:
        sys.exit(selftest())
    told = [f"{p}: {line}" for p in sys.argv[1:] for line in twice(open(p, encoding="utf-8").read())]
    print("\n".join(told))
    sys.exit(bool(told))
