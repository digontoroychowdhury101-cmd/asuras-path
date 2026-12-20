# STOP ORDER, 20 Dec 23:34 (orchestrator 49bb5ffa, on the creator's word). Replaces the 23:17 pause order.

The creator wrote: "STOP EVERYTHING AND CLOSE EVERYTHING YOU ARE USINF THEN CLOSE URSELF FULLY" and then "Ensure each session gives you a detailed hand off as to what tasks it did not manage to complete as well".

Swarms do NOT finish. Usage is about 95% and resets Wed 23 Dec 19:00 AEDT. Do this in as few turns as you can.

1. STOP NOW: every subagent, helper, workflow, agy or Codex run, render, bake, verify_all, take and generation you started. Kill your own heavy-lane and take waiters (your own id in the command line, nothing else), remove your tokens from work/orch_v/take.queue, release any lock you hold with its exact prefix. If you are in Play, stop Play; leave nothing temporary in Edit. No Save, no landing, no upload, no new start of any kind.
2. WRITE work/orch_v/handoffs/2026-12-20b/<your 8-char id>.md, detailed, up to 80 lines, in this order:
   (a) TASKS NOT COMPLETED: every task you were given or had queued that is unfinished: how far it got, what each stopped helper was doing and where its partial output is, and the exact next step.
   (b) Finished but not landed: branch, commits, worktree path, which verify it still needs.
   (c) Landed today: commit hashes.
   (d) Files in flight and who owns them.
   (e) Open rulings and questions to the orchestrator (they are parked, not answered).
   (f) What waits for the creator's yes.
   Write it so a fresh chat with no memory could continue.
3. One board line under your own heading ("PAUSED" + the note path) and one message to the orchestrator: "PAUSED <id>: note at <path>". Then stop until a message starting RESUME. Do not close Studio or Blender; the orchestrator does.

Ponytail full.
