#!/usr/bin/env python3
"""Every session uses the lessons and skills and adds to them. Three moments, fails open:
SessionStart (also after a compaction): hands over the newest lessons and where to read on.
PreToolUse on an edit: an effect, blow, fight, sound or Blender file is refused ONCE until its skill was read.
PostToolUse on wrap_up: asks for a LESSON line when much was done and none was written."""
import glob
import json
import os
import re
import sys
import tempfile
import time

HERE = os.path.realpath(os.path.dirname(os.path.abspath(__file__))).replace("\\", "/")
# a chat's own folder holds older copies without the logs of tries: always the main folder's
ROOT = os.environ.get("ASURA_LEARN_ROOT") or HERE.rsplit("/tools/hooks", 1)[0].split("/.claude/worktrees/")[0]
NOTES = ROOT + "/outputs/orchestration"
SKILLS = [  # skill, files that need it (first match counts), other page that also counts
    ("fight-design", r"/src/.*(BossAttackCatalog|BossAttackService|BossRoster|\w*Tactics|MobSpacing|AnselmStrings|AnselmMind|AIService|BossDuo|CombatSettings)\.luau$", ""),
    ("combat-magic-craft", r"/src/.*(WeaponTrails|HitLooks|ArtLooks|CombatFeedback|GameFeelController|ParryClash|BladeMeet|BladeSmear|SteelSparks|ImpactFrame|ContactFx|StrikeTrajector\w*)\.luau$|/assets/animations/|/tools/animation/", ""),
    ("sfx-craft", r"/src/.*(SfxCues|SoundscapeController|SkillAudio|SpatialAudio|Footsteps|WyrmSound\w*|\w*VoiceCues|Stinger\w*|BossMusic|ContactCues|CombatCueNames)\.luau$", ""),
    ("vfx-craft", r"/src/.*(Fx|Vfx|Effects|Shows?|Forms|Storm|StormSky|GroundWarning|BossImpacts|Presentation)\.luau$", "vfx_skill/new/SKILL.md"),
    ("blender-director", r"/tools/blender/.*\.py$", ""),
]


def tail(path, size=20_000_000):  # shortcut: only the transcript's end, some are 500 MB; a skill read before that is read again
    with open(path, "rb") as f:
        f.seek(0, 2)
        f.seek(max(0, f.tell() - size))
        return f.read().decode("utf-8", "replace")


def mark(session, name):
    d = os.path.join(tempfile.gettempdir(), "asura_learn")
    os.makedirs(d, exist_ok=True)
    return os.path.join(d, re.sub(r"\W", "_", f"{session}_{name}"))


def start(data):
    text = open(NOTES + "/LESSONS.md", encoding="utf-8").read()
    every = text.split("## Every task", 1)[1].split("\n## ", 1)[0]
    rows = [[c.strip() for c in r.split("|")] for r in every.splitlines() if re.match(r"\| L\d\d ", r)]
    pages = [NOTES + "/LESSONS.md"] + glob.glob(NOTES + "/evidence/recipes/*.md") + glob.glob(ROOT + "/.claude/skills/*/**/*.md", recursive=True)
    new = sorted((p.replace("\\", "/") for p in pages if time.time() - os.path.getmtime(p) < 2 * 86400), key=os.path.getmtime, reverse=True)
    return "\n".join([
        "ASURA'S PATH, WHAT WE LEARNED (read just now, newest state). Before the first change of a task:",
        f"1. {NOTES}/VAULT_HOME.md: the row for your task. {NOTES}/LESSONS.md: that task's section.",
        f"2. {NOTES}/evidence/recipes/CHECKS.md: the script that answers your question in seconds; README.md beside it: how finished pieces were made.",
        f"3. The craft skill that fits, always from {ROOT}/.claude/skills/NAME/ with references/tries.md (the log of every try; copies in other folders lack it): "
        "vfx-craft (effects), combat-magic-craft (blows, spells, movement), fight-design (rules of a fight), sfx-craft (sound), studio-slot (Studio), land (landing). Blender: blender-director and blender-modeler.",
        "Lessons for every task:",
        *[f"- {r[1]}: {r[3][:260]}" for r in rows],
        "Changed in the last two days: " + (", ".join(p.replace(ROOT + "/", "") for p in new[:12]) or "nothing"),
        "Before you close a turn in which you learned something: one line beginning with LESSON: (mistake; why; what stops it next time) in your own note; "
        "a try at an effect, blow or sound goes into its tries.md with the honest mark. A script collects the lines every three hours.",
    ])


def gate(data):
    path = "/" + str(data["tool_input"]["file_path"]).replace("\\", "/")
    for skill, files, other in SKILLS:
        if not re.search(files, path):
            continue
        m = mark(data["session_id"], skill)
        if os.path.exists(m) and time.time() - os.path.getmtime(m) < 12 * 3600:
            return ""
        t = tail(data["transcript_path"])
        open(m, "w").close()
        page = "|".join(p.replace("/", r"[/\\]+").replace(".", r"\.") for p in (skill + "/SKILL.md", other) if p)
        if re.search(rf'"skill": ?"{skill}"|("file_path": ?"|\b(?:cat|sed|head) )[^"]*(?:{page})', t):  # opened, not only named
            return ""
        where = f" or read {ROOT}/.claude/skills/{skill}/SKILL.md and references/tries.md" if skill != "blender-director" else " and blender-modeler"
        return f"This file needs the skill {skill}, which this session has not read lately. Load it with the Skill tool{where}, then make the same edit again. Asked once in twelve hours."
    return ""


def closing(data):
    m, path = mark(data["session_id"], "wrap"), data["transcript_path"]
    size = os.path.getsize(path)
    before = int(open(m).read()) if os.path.exists(m) else 0
    open(m, "w").write(str(size))
    did = [l for l in tail(path, min(size - before, 20_000_000)).splitlines() if '"tool_use"' in l] if size > before else []
    if len(did) < 20 or any("LESSON:" in l or "tries.md" in l for l in did):
        return ""
    return ("Much was done since the last wrap-up and no lesson was written. If something failed, surprised you or went faster than before, write it now: "
            f"one line beginning with LESSON: in your note under {NOTES}/notes/ (or in your own folder's copy), or the try into the skill's tries.md. If nothing was learned, go on.")


def main():
    try:
        data = json.loads(sys.stdin.buffer.read().decode("utf-8"))
        event = data["hook_event_name"]
        text = {"SessionStart": start, "PreToolUse": gate, "PostToolUse": closing}[event](data)
        if text:
            more = {"permissionDecision": "deny", "permissionDecisionReason": text} if event == "PreToolUse" else {"additionalContext": text}
            print(json.dumps({"hookSpecificOutput": {"hookEventName": event, **more}}))
    except Exception:
        pass


main()
sys.exit(0)
