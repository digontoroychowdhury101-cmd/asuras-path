# Queue 12: attribution turn, 8 Dec 2026, Studio single-client (quiet PC)

The write-up is in `../../BASELINE.md`, section 3.4. The files here are the raw data behind it.

- **Build.** 9cb92690 (391 scripts, digest 464608259). Play Solo with Studio focused, QualityLevel 21. Nothing saved.
- **Run 1** ran the travel route cold and then warm, and stopped at the boss on a harness name clash (since fixed).
- **Run 2** ran the boss route with the hold at arrival.
- **Profiles.** The `run2_profile_*` files are ScriptProfiler summaries for the control, arrival and fight windows,
  server and client. Each holds the 30 functions with the largest `TotalDuration` plus the category totals. The
  captures were started and stopped from the MCP; a game script may not start them.
- **Paging.** OS log medians: 1,125 MB available, 733 pages in a second.
- **Redaction.** The player name is replaced by `PLAYER` and the user id by `USERID`.
- **Format.** Each JSON file starts with the MCP client's `CALL execute_luau ok` line.
