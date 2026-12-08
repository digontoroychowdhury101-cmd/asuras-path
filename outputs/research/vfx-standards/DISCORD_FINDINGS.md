# Discord findings: YorusDevs, Patrick's Brain, Vanta Studios

Read on 8 December 2026 in the creator's Discord desktop app, read only: nothing was posted, reacted to, downloaded or joined. Private messages were not opened, and neither was Patrick's Brain's "honeypot" channel. This builds on [PIPELINE_RESEARCH.md](PIPELINE_RESEARCH.md), which covers the yorusdevs VFX pipelines and @momentumcash's TikTok.

## What the three servers are

| Server | Who runs it | What is useful | What is not |
| --- | --- | --- | --- |
| YorusDevs | yorusdevs (YouTube) | `ai-tools` forum: tool and skill links, an SFX prompt method, the Skill Vault repo | `vfx-sharing` and `animation-sharing` show clips with no method; several "dump" posts of ripped assets |
| Patrick's Brain | momentum (@momentumcash) | `prompts`: 79 one-line agent prompts for testing and improving a game | `show-your-game` and `help` (beginner simulators); the paid shop |
| Vanta Studios | Eugene | free `starter-course`: a model-sheet-to-Blender prompt and a UI fix-and-test prompt | anime IP fan art (Luffy, Naruto); a shared texturing-skill zip with no licence; the owner wrote on 5 Dec that he had "removed the leaks" |

None of the three is about combat design or souls-like bosses. What they offer is method: how to brief agents, how to review their output, and how to test a game through simulated players.

## Recommendations, in order of value

### 1. A model sheet before every Blender model
Vanta's lesson 6 and momentum's prompt 58 ("Blueprint first") make the same point: decide the model on one sheet before building it.
- **The sheet:** perspective hero view; flat front, side, back and top views in one pose with no clipping; a row of detail close-ups; size in studs; the triangle target; colours as hex; a materials list; exact feature counts; and a list of what must not appear.
- **Measurements:** mark measured sizes apart from estimates.
- **One folder per model:** `references/`, `blender/` (build script and .blend), `renders/`, `exports/` and `evidence/` (measurements and checks), plus a generation log with a fingerprint for each output. Keep rejected outputs and label them. Never pick an output just because it is the newest.
- **Image budget:** open at most about five images per model: the sheet, two combined review pictures, one export check and one Studio shot. Check sizes and pixels with code instead of opening images.
- **For us:** `docs/modeling/0XKENSE1_NOTES.md` and the plate side-by-side rule already cover part of this. A sheet step before the blockout would have caught the Storm Crown gate rejection earlier. **Proposal:** add a sheet template (our own, drawn in code) and a "sheet first" line to the model checklist.

### 2. Simulated-player playtests
Momentum's prompts 1–14, 50–56 and 34 run the game through invented players. The ones that suit our game:
- **10-second test:** is the goal clear before the player reads any text? (Our onboarding branch.)
- **Sound off:** which events does a deaf player miss? Every boss telegraph needs a visual cue as well as a sound.
- **Map explorer:** which areas would a new player overlook or find confusing? Fix them with landmarks and light, not signs.
- **Screenshot test:** from which angles does the map look empty? Our Vesperhold-scale landmarks should pass this.
- **Two friends:** where does the second player have nothing to do? This applies to co-op bosses.
- **YouTuber test:** find three moments worth clipping.
- **AI detector:** a 16-year-old looks for giveaways of AI-made work: generic UI, mixed art styles, models that don't match. This fits our antislop rule.

**Proposal:** one Sonnet subagent per test, each reading our docs and Play recordings and writing findings. Nothing changes without the orchestrator's say.

### 3. Game feel: hits, weapons and sound
- **Pitch spread:** momentum's prompt 64 varies the pitch of every hit, footstep and pickup between 0.92 and 1.08. `src/client/Controllers/SpatialAudio.luau:123` already varies it, but only from 0.95 to 1.05. Widen the spread for hits and footsteps only (prompt 64's 0.92–1.08) and leave voices alone. Combat Systems owns this file.
- **Weapon feel:** prompt 67 has recoil, camera shake, speed and sound scale with each weapon's weight. For us that means heavy weapons (the guandao, the hammer) get longer hit-stop, more shake and a lower-pitched impact than the jian.
- **One SFX style line:** YorusDevs appends one fixed style line to every SFX prompt so the set sounds like one game. Use one line for combat and one for menus and rewards. This goes in the elevenlabs-sfx brief, within the included characters.
- **Nintendo feel:** prompt 20 improves the three most common actions first: light attack, dodge and guard.

### 4. A critic agent for every animation, model and UI pass
Prompts 57 and 59 and both Vanta lessons use a separate agent that reviews frame by frame and fails the work until it passes.
- **Animation:** look for stiff movement, awkward poses, bad timing and odd transitions.
- **Models:** compare against the sheet.
- **For us:** this matches the creator's rule that agy-worker critiques every combat Play recording, and `tools/test_animation_rigidity.py`. **Proposal:** extend the critic step to every model and UI change.

### 5. The UI test list (Vanta lesson 4)
Click every control in Studio, not in a preview. Check these states:
- open, close and scroll;
- locked, owned and sold out;
- long names and very large numbers.

Report before and after pictures, say whether a simulator or a real device was used, and list what could not be tested. Fix only the real cause of a bug, then recheck the buttons next to it. Mobile is deferred, so leave out the phone and tablet sizes for now.

### 6. Agent working habits
- **Mistakes to rules:** turn each mistake into a one-line CLAUDE.md rule every week (prompt 46). Our memory files already do this, so no change.
- **List needs first:** before a research prompt, have the agent list what it needs to see and know. This comes from Patrick's patricks-thoughts channel.
- **Three roles:** researcher, builder and reviewer, sharing a running file of mistakes (prompt 45).

## Repos and tools, with licence verdicts
Each licence was checked through the GitHub API on 8 Dec 2026.

| Repo or tool | Licence | Verdict |
| --- | --- | --- |
| `Guilherme-M-Mateus/keyframe-coach` (Blender animation audits and cycles) | MIT | **Usable**, from upstream. It is the "keyframe coach" inside Yoru's mocap skill. |
| `colinurbs/claude-modeling-skills` (reference-image modelling with a review loop) | MIT | **Usable** from upstream; its review HDR is CC0. |
| `majidmanzarpour/blender-game-skills` (concept art to rigged game asset, measured against references) | MIT | **Usable** from upstream. 241 stars, active. |
| `ifBars/blender-agent-studio` (Blender plugin and character workflow) | MIT | **Usable** from upstream. |
| `capybala18/capybala-bpy-skill` (object anatomy sheets, geometry QA) | MIT | **Usable** from upstream. |
| `pbakaus/impeccable` (design vocabulary, slop audit) | Apache-2.0 | **Usable** as a local agent skill; keep its NOTICE. |
| `TemporaryLooker22/Stud-UI-Clean-Roblox` | MIT | Licence is fine, but the chunky stud style does not suit our game. Skip. |
| `yorusd1/yoruskills` (Skill Vault) | NOASSERTION | **Do not copy the vault.** Its own files (`uv-guided-texturing`, `video-to-roblox-mocap`) have no licence. Take the MIT parts from their upstream repos above. Its `lowpoly-tree-generation` is PolyForm Noncommercial and CC BY-NC-SA, so it is barred. |
| RGB MoCap body models (SMPL, SMPL-X and others) | noncommercial | Barred. |
| `momentumcash/free-swim-system` | none | Barred: a repo with no licence is off limits, even though the post says "free". |
| `AveniumProject/Check-UI-Clean-Roblox` | none | Barred. |
| ambientCG, Poly Haven | CC0 | **Usable** for textures; check each asset's page. |
| Vanta "stylizedtexture.zip", "Jjs VFX dump", "UI dump", free "Eclipse Animator" | unknown, ripped or pirated | Barred. Not downloaded. |
| Solune (text to animation), Customuse, Tripo, Kling | no stated licence, or paid | Not used. |

## Next steps (for the orchestrator)
1. Model sheet template and a "sheet first" checklist line: Claude, Opus, under the Blender skills.
2. Simulated-player tests as read-only Sonnet subagents, starting with 10-second, sound off and map explorer.
3. A wider hit and footstep pitch spread, plus weight-scaled weapon feel: Combat Systems decides.
4. One SFX style line in the ElevenLabs brief.
5. Trial keyframe-coach (MIT) on one Shen clip against `test_animation_rigidity.py`. Do not vendor it into the repo before the orchestrator agrees.
