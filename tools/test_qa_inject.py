#!/usr/bin/env python3
"""A test script goes only into the Studio whose id is given, never into one found by name, and into the saved Development place only when that is said on purpose.
On 26 Dec 2026 a film's script meant for a test copy was sent to the Development place: "Development" was looked for by name, and any open Studio would have done."""
import contextlib, io, json, re, sys, tempfile, unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE / "qa"), str(HERE)]
import film_preflight, human_playtest, qa_inject, studio_mcp  # noqa: E402

DEVELOPMENT = {"id": "dev-1", "name": "Asura Development (Place 118614906972571)", "placeId": 118614906972571}
COPY = {"id": "copy-1", "name": "test_copy.rbxlx"}


class Studio:
    """Stands in for studio_mcp.Client: remembers which Studio a script was sent to."""
    opened, sent = [], []

    def call(self, name, args):
        return True, json.dumps({"studios": self.opened}) if name == "list_roblox_studios" else "Server Client"

    def request(self, method, params, timeout=0):
        self.sent.append(params["arguments"]["studio_id"])
        return {"result": {"content": [{"type": "text", "text": "inserted"}]}}


class Inject(unittest.TestCase):
    def setUp(self):
        self.kept = studio_mcp.Client, sys.argv
        studio_mcp.Client = Studio
        self.script = Path(tempfile.mkdtemp()) / "Probe.server.luau"
        self.script.write_text("return 1")

    def tearDown(self):
        studio_mcp.Client, sys.argv = self.kept

    def run_tool(self, tool, opened, *args):
        """Where the script went; empty when it was refused."""
        Studio.opened, Studio.sent = opened, []
        sys.argv = ["tool", *map(str, args)]
        with contextlib.redirect_stdout(io.StringIO()), contextlib.suppress(SystemExit):
            tool.main()
        return sorted(set(Studio.sent))

    def test_a_name_is_refused(self):
        self.assertEqual(self.run_tool(qa_inject, [DEVELOPMENT, COPY], self.script, "Development"), [])
        self.assertEqual(self.run_tool(human_playtest, [DEVELOPMENT, COPY], "Development"), [])

    def test_no_id_is_refused(self):
        self.assertEqual(self.run_tool(qa_inject, [COPY], self.script), [])
        self.assertEqual(self.run_tool(human_playtest, [COPY]), [])

    def test_an_id_that_is_not_open_never_means_another_one(self):
        self.assertEqual(self.run_tool(qa_inject, [DEVELOPMENT], self.script, "copy-1"), [])

    def test_the_development_place_only_on_purpose(self):
        self.assertEqual(self.run_tool(qa_inject, [DEVELOPMENT, COPY], self.script, "dev-1"), [])
        self.assertEqual(self.run_tool(qa_inject, [dict(DEVELOPMENT, placeId="118614906972571")], self.script, "dev-1"), [])
        self.assertEqual(self.run_tool(qa_inject, [DEVELOPMENT, COPY], self.script, "dev-1", "--development"), ["dev-1"])
        self.assertEqual(self.run_tool(human_playtest, [DEVELOPMENT, COPY], "dev-1", "--development"), ["dev-1"])

    def test_the_copy_by_its_id(self):
        self.assertEqual(self.run_tool(qa_inject, [DEVELOPMENT, COPY], self.script, "copy-1"), ["copy-1"])

    def test_a_film_passes_the_studio_it_opened(self):
        asked, real = [], film_preflight.subprocess.run
        film_preflight.subprocess.run = lambda command, **_: asked.append(command[2:]) or type("Done", (), {"returncode": 0})
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                for development in (True, False):
                    take = film_preflight.Take(tempfile.mkdtemp())
                    take.sid, take.development = "copy-1", development
                    take.inject(self.script)
        finally:
            film_preflight.subprocess.run = real
        self.assertEqual(asked, [[str(self.script), "copy-1", "--development"], [str(self.script), "copy-1"]])

    def test_no_tool_takes_any_open_studio(self):
        for path in (HERE / "qa").glob("*.py"):
            self.assertIsNone(re.search(r"\bor studios\b", path.read_text(encoding="utf-8")), path.name)


if __name__ == "__main__":
    unittest.main()
