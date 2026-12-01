# GEN Checks Audit

Read-only audit of selected GEN rows from `outputs/research/asuras-path-development/IMPLEMENTATION-BACKLOG.md` against the current codebase in `C:\Users\disha\AsurasPath`.

Verdicts:
- `HOLDS`: the code already satisfies the check.
- `GAP`: the code does not satisfy the check.
- `PARTIAL`: the code satisfies part of the check.
- `STUDIO`: only a Studio playtest can determine the result.


---

## GEN-2

**Check:** Each just-in-time hint must accurately back up its paired training step and trigger when that lesson first matters to a player who missed it.

**Verdict:** `PARTIAL`

**Evidence:**
- `src/shared/TutorialRules.luau:14-35` defines ten training steps (`LockOn`, `Light`, `Guard`, `Deflect`, `Dodge`, `Rally`, `Heal`, `Perilous`, `Deathblow`, `Glide`).
- `src/shared/TutorialRules.luau:44-49` defines four just-in-time hints:
  - Line 45: `{ Id = "Rally", Lesson = "Rally", Text = "The pale part of your bar is recoverable · strike back with {Light} before it fades" },` — matches step `Rally` at line 25 (`Do = "Take a hit, then strike back with {Light} while the pale part of your bar remains."`).
  - Line 46: `{ Id = "Ceiling", Lesson = "Rally", Text = "A heavy wound lowered your ceiling (▼) · resting at an altar restores it" },` — matches the second sentence of step `Rally`'s `Why` at line 26 (`Why = "That pale part is recoverable. Heavy blows lower your ceiling (▼) until you rest."`).
  - Line 47: `{ Id = "Heal", Lesson = "Heal", Text = "Drink from your gourd with {Heal} · resting at an altar refills it" },` — matches step `Heal` at lines 27–28 (`Do = "While wounded, drink from the gourd with {Heal}."`, `Why = "Drinking at full health keeps the charge. Resting at an altar refills the gourd."`).
  - Line 48: `{ Id = "Deathblow", Lesson = "Deathblow", Text = "Its posture is broken · finish it with {Heavy}" },` — matches step `Deathblow` at lines 31–32 (`Do = "Break its posture, then finish it with {Heavy}."`, `Why = "Deflects and steady hits fill posture; a broken foe takes a deathblow."`).
- `src/shared/TutorialRules.luau:50-55` sets the trigger predicates:
  - Line 51: `Rally = function(s: any) return s.RecoverableHP > 0 end,`
  - Line 52: `Ceiling = function(s: any) return s.PermanentDeficit > 0 end,`
  - Line 53: `Heal = function(s: any) return s.ActiveHP < s.MaxHP * 0.5 end,`
  - Line 54: `Deathblow = function(_: any, foeBroken: boolean) return foeBroken end,`
- `src/shared/TutorialRules.luau:61`: `if not seen[hint.Id] and not done[hint.Lesson] and HINT_DUE[hint.Id](snapshot, foeBroken) then` — suppresses `Ceiling` whenever `done["Rally"]` is true, even though `TutorialRules.luau:107-108` (`elseif kind == "Rally" then return if source == player then "Rally" else nil`) only proves a Blood Rally hit and never proves `PermanentDeficit > 0`.
- `src/client/Controllers/TutorialController.luau:113-115`:
  - Line 113: `local locked = self.Camera:LockedEntity()`
  - Line 114: `local foe = locked and locked.Snapshot`
  - Line 115: `local hint = Rules.hint(done, snapshot, foe ~= nil and foe.State == "StanceBroken", self.Hints)` — a player who skipped `LockOn` and breaks a foe's posture without locking on never gets the `Deathblow` hint.
- Seven training steps (`LockOn`, `Light`, `Guard`, `Deflect`, `Dodge`, `Perilous`, `Glide`) have no entry in `Rules.Hints` (`src/shared/TutorialRules.luau:44-49`). Only boss counter hints (`CombatHud.luau:52`) cover `Perilous` and `Glide` in boss fights.

**Smallest change to close it:**
1. Decouple `Ceiling` from `done["Rally"]` (e.g. give it `Lesson = "Ceiling"` or always allow it once per session when `PermanentDeficit > 0`), and check elixir charges > 0 on the `Heal` hint if charges are passed in.
2. In `TutorialController.Update`, pass `foeBroken` as true if either the locked target or any nearby hostile in `self.State` has `Snapshot.State == "StanceBroken"`.
3. Decide if any of the seven uncovered steps (especially `LockOn` and `Deflect`) should get a one-line hint in `Rules.Hints`.

**Files touched:** `src/shared/TutorialRules.luau`, `src/client/Controllers/TutorialController.luau`.

**Risk:** Low. Client HUD toast and shared hint table only; does not touch the lobby, combat, progression, persistent IDs, the Shen barrier, or saves.

---

## GEN-3

**Check:** Show the Essence stakes card once before the player's first death/loss, rather than repeating across sessions while only the opening altars are kindled.

**Verdict:** `PARTIAL`

**Evidence:**
- `src/shared/TutorialRules.luau:40-41`:
  `Rules.Stakes = "Essence you carry is dropped where you fall. Return to your bloodstain to reclaim it; fall again first and it is lost."`
  `.. " Spend Essence at an altar to keep it safe. The courtyard beyond is not training."`
- `src/shared/TutorialRules.luau:136-142`:
  `function Rules.onlyOpeningAltars(text: any): boolean`
  `if type(text) ~= "string" then return true end`
  `for id in string.gmatch(text, "[^,]+") do`
  `if id ~= "Altar_SanctuaryBonfire" and id ~= "Altar_MonasteryGate" then return false end`
  `end`
  `return true`
  `end`
- `src/client/Controllers/TutorialController.luau:22`: `Controller.StakesRadius = 160 -- this far from the glade, before kindling any altar beyond it: the first lethal ground`
- `src/shared/Overworld.luau:147`: `Overworld.Training = { Spawn = "DM_Sparring_Phantom", Region = "Forest", Placement = at(-2185, 60, -1385, 200), Radius = 3 }` and `:174`: `group("Fo01", "Forest", "Altar_MonasteryGate>Altar_BellTerrace", { { "Fo01_A", "CorruptWanderingMonk", -2540, -1606, 83.8, 263, 5 } })` — 160 studs triggers well before the first lethal foe (~418 studs away).
- `src/client/Controllers/TutorialController.luau:41`: `StakesShown = false` — session-only flag; not persisted.
- `src/client/Controllers/TutorialController.luau:50` (on Skip) and `:60` (on Complete) call `self:Stakes()` unconditionally without checking whether the player has already died or already seen it in an earlier session.
- `src/client/Controllers/TutorialController.luau:103-105`:
  `if p and not self.StakesShown and p.X >= F.MinX and p.X <= F.MaxX and p.Z >= F.MinZ and p.Z <= F.MaxZ and Vector2.new(p.X - HOME.X, p.Z - HOME.Z).Magnitude > Controller.StakesRadius`
  `and Rules.onlyOpeningAltars(player:GetAttribute("AsuraAltars")) then`
  `self:Stakes()`
  — Because `StakesShown` resets every session and `onlyOpeningAltars` ignores death count, a player who dies before kindling a third altar and rejoins sees the card again after already losing Essence.
- `src/server/ProfileStore.luau:251`: `deaths = 0,` and `:851`: `souls.deaths = math.min(MAX_SAFE_INTEGER, souls.deaths + 1)`. However, `src/server/Services/WorldService.luau:215-267` never publishes `record.deaths` as a player attribute; `src/server/Bootstrap.server.luau:226` only increments `AsuraDeaths` on KOs in the current session (`player:SetAttribute("AsuraDeaths", (tonumber(player:GetAttribute("AsuraDeaths")) or 0) + 1)`).

**Smallest change to close it:**
1. Publish `record.deaths` to `AsuraDeaths` inside `WorldService` `publish(s)` so the client knows lifetime deaths on join.
2. Persist a `"StakesSeen"` entry in `souls.world.tutorial` (via `TutorialIntent` / `TutorialRules.ClientSignals`) or gate `TutorialController:Stakes()` on `(tonumber(player:GetAttribute("AsuraDeaths")) or 0) == 0` AND not already marked seen in `AsuraTutorial`.

**Files touched:** `src/shared/TutorialRules.luau`, `src/client/Controllers/TutorialController.luau`, `src/server/Services/WorldService.luau` (and `src/server/Services/TutorialService.luau` if persisting `"StakesSeen"`).

**Risk:** Low. Adding a flag to `souls.world.tutorial` touches the saved `tutorial` set (schema stays v4; `validFlagSet` in `ProfileStore.luau:272-284` accepts any identifier), so verify `ProfileStore` validation tests; does not affect the lobby, combat, progression, persistent IDs, or the Shen barrier.

---

## GEN-9

**Check:** The objective card must never contradict an active training step.

**Verdict:** `GAP`

**Evidence:**
- `src/client/Controllers/TutorialController.luau:110`:
  `self.Card.Visible = step ~= nil and root ~= nil and not hidden and (root.Position - HOME).Magnitude <= Controller.ShowRadius` — shows `TrainingCard` whenever training has an unfinished step and the player is within 70 studs of the Sparring Phantom.
- `src/client/Controllers/ObjectiveController.luau:151-154`:
  `local guidance = Visibility.of(self.Ui).Guidance`
  `local shown = self.Current ~= nil and guidance`
  `if self.Panel.Visible ~= shown then self.Panel.Visible = shown end` — does not hide `ObjectiveTracker` while `TrainingCard` is visible.
- `src/shared/Objectives.luau:268-271`:
  `local errand = bellStep(facts)`
  `if errand then return errand end`
  `local road = opening(facts)`
  `if road then return road end`
  — `bellStep(facts)` has higher priority than `opening(facts)` (which contains `"Training"` at line 198).
- `src/shared/QuestRules.luau:42-44`:
  `function Quest.linNode(story: Story?): string?`
  `local stage = Quest.stage(story)`
  `if stage == "Offer" then return "BellOffer" end`
  — Lady Lin offers the bell errand in the Sanctuary before the player leaves. Once accepted (`Stage == "Seek"`), `Objectives.luau:174-176` returns `Key = "Bell"`, `Title = "Take the iron from under the bell"`, `Detail = "A monk keeps the tongueless bell on the Bell Terrace road, past the glade · he will not step aside"`, contradicting the active Sparring Phantom training card.
- Two more contradictions occur even without the bell errand:
  1. `src/shared/Objectives.luau:192`: `if not done or not facts.Altars[PORTAL_ARRIVAL.Id] or facts.Altars[ROUTE[4].Id] or facts.Altars[ROUTE[5].Id] or next(facts.Bosses or {}) ~= nil then return nil end` — if a newcomer walks to the Sparring Phantom before kindling `Altar_MonasteryGate`, `opening(facts)` returns `nil` and line 290 emits `Kindle the Monastery Gate` while `TrainingCard` is active.
  2. `src/server/Services/TutorialService.luau:93-94` lets a player trigger `Replay` (`s.Done = {}`), making `facts.Training` true and showing `TrainingCard`, while `Objectives.luau:198` (`if facts.Training and not done.Fought then`) skips `"Training"` once `done.Fought` is true, showing an unrelated objective alongside `TrainingCard`.

**Smallest change to close it:**
Either (a) in `Objectives.resolve`, check active training before `bellStep` when the player is in the training glade / `facts.Training` is active, or (b) have `TutorialController` expose a flag (e.g. `ui.TrainingCardVisible`) and suppress `ObjectiveController.Panel` (and waypoint) while the training card is shown on screen. Option (b) avoids all contradictions, including Replay and un-kindled gate altar.

**Files touched:** `src/client/Controllers/TutorialController.luau`, `src/client/Controllers/ObjectiveController.luau` (and optionally `src/shared/Objectives.luau`).

**Risk:** Low. Client HUD visibility / objective priority only; does not touch the lobby, combat, progression, persistent IDs, the Shen barrier, or saves.

---

## GEN-22

**Check:** Keep the forge, infusion, and lore menus hidden until they are first needed on the opening road.

**Verdict:** `GAP`

**Evidence:**
- Forge and Infusion are exposed immediately at Master Smith Gao in the Sanctuary before the player leaves the lobby:
  - `src/shared/NarrativeCatalog.luau:12-14`:
    `Gao={Name="Master Smith Gao",X=-86,Y=603,Z=899,Color={74,57,49},Start="Greeting",Nodes={`
    `Greeting={Text="I lost my eyes to the <i>Jade Cataclysm</i>. Still, I can hear the blood upon your blade. What burden have you brought?",Choices={`
    `{Label="Reinforce or infuse my weapon",Next="Forge",Action="Forge"},{Label="See to my armour",Next="Armor",Action="Armor"},{Label="What can a sovereign's soul become?",Next="Remembrance"},{Label="Farewell",Close=true}}},`
  - `src/client/Controllers/DialogueView.luau:102-135`: when `p.panel == "Forge"`, it renders both reinforcement (`line 110`) and all three elemental infusion buttons (`lines 132-135`: `for _,affinity in {"CrimsonFire","CelestialLightning","AbyssalVoid"} do`) with no progression gate, even at 0 Essence, 0 ore, and 0 gems.
  - `src/client/Controllers/ArsenalPanel.luau:18-19`: `local TABS = { "Weapons", "Armor", "Spells", "Forge" }` / `local TAB_TEXT: { [string]: string } = { Weapons = "Weapons", Armor = "Armour", Spells = "Qi Sorcery", Forge = "Transmute" }` — the Arsenal HUD button (`src/client/Controllers/SpellHud.luau:127-130`) and `B` key (`src/client/Controllers/SpellController.luau:82`) expose the sovereign-remembrance Transmute tab from minute 1.
- Lore (Codex) is exposed immediately on the HUD, hotkey, and pause menu before any inscription is found:
  - `src/client/Controllers/DialogueController.luau:31-33`:
    `local codex=Instance.new("TextButton");codex.Name="CodexButton";codex.Text="Codex";codex.Size=UDim2.fromOffset(92,30)`
    `codex.Parent=ui.Gui;self.Codex=codex;Visibility.register(codex,"Pointer")`
  - `src/client/Controllers/DialogueController.luau:47`: `if CODEX_KEYS[key.KeyCode] and not input.MenuOpen and Visibility.of(ui).Guidance then self.Remote:FireServer({action="Codex"})`
  - `src/server/Services/DialogueService.luau:71`: `if p.action=="Codex" then remote:FireClient(player,{action="Codex",view=Actions.view(id)});return end` — no check for `next(lore) ~= nil`.
  - `src/client/Controllers/PauseMenu.luau:98`: `route(main, 5, "Codex", function() self:Close(); if ui.OpenCodex then ui.OpenCodex() end end)` — unconditionally shown.

**Smallest change to close it:**
1. Hide `CodexButton` (and ignore `Codex` hotkey / Respite shortcut) until `AsuraOpening` contains `"Read"` (first inscription discovered; `CodexView.luau:73-75` already announces `[J]` on first reading).
2. In `DialogueView.render` (`p.panel == "Forge"`), hide the infusion section until the player holds at least one infusion gem (or has reinforced once / reached the Hermit).
3. In `DialogueService` / `NarrativeCatalog`, hide Gao's `"Forge"` and `"Remembrance"` choices before the player holds ore or a remembrance (or has reached `BellOre`), and hide the `"Forge"` ("Transmute") tab in `ArsenalPanel` until a sovereign is felled.

**Files touched:** `src/client/Controllers/DialogueController.luau`, `src/client/Controllers/DialogueView.luau`, `src/client/Controllers/PauseMenu.luau`, `src/client/Controllers/ArsenalPanel.luau`, `src/server/Services/DialogueService.luau`, `src/shared/NarrativeCatalog.luau`.

**Risk:** Low. UI and dialogue choice gating only; keep server purchase validation unchanged and ensure returning players who already hold ore, gems, inscriptions, or remembrances still see every menu. Does not affect the lobby, combat, persistent IDs, the Shen barrier, or saves.

---

## GEN-32

**Check:** Present obstacles before introducing the matching tool ("locks before keys"), and re-prompt keybinds at 15 to 20 minutes when combat escalates.

**Verdict:** `GAP`

**Evidence:**
- "Locks before keys" does not hold for the opening tutorial or starter kit:
  - `src/shared/TutorialRules.luau:14-35` teaches all ten mechanics upfront in fixed order on the non-lethal Sparring Phantom (`LockOn`, `Light`, `Guard`, `Deflect`, `Dodge`, `Rally`, `Heal`, `Perilous`, `Deathblow`, `Glide`) before the player encounters real road obstacles or bosses (for example, line 33-34 teaches `Air Glide` to jump over a boss sweep before the player meets any sweeping boss).
  - `src/server/ProfileStore.luau:244`: `spells = {ThunderclapPalm=true,GaleStep=true}, spellSlots={"ThunderclapPalm","GaleStep"}` — both starter spells are granted before any obstacle calls for them.
  - `src/shared/TutorialRules.luau:44-67` (`Rules.Hints`) triggers four hints on live states (`RecoverableHP > 0`, `PermanentDeficit > 0`, `ActiveHP < MaxHP * 0.5`, `foeBroken`), which partially resembles obstacle-triggered prompting, but line 61 (`if not seen[hint.Id] and not done[hint.Lesson]`) disables them for anyone who completed those training steps.
- No 15-to-20-minute (or escalating-combat) keybind re-prompt exists:
  - `src/client/Controllers/TutorialController.luau:93-137` tracks no session play time and never re-prompts completed steps.
  - `src/client/Controllers/ControlsCard.luau:16, 71, 136-144`: `local AUTO_HIDE = 25` / `Open = true, Timer = AUTO_HIDE` — shows the controls modal once at fresh spawn for up to 25 seconds (or until the first combat input at line 85) and never re-prompts later unless manually opened via `H` or the `Controls` pill.
  - `src/client/Controllers/CombatHud.luau:52` re-prompts boss-specific counter keys during boss telegraphs (up to `BossRules.CounterHintCount`), which does not cover general keybinds (menus, heal, guard, spells) at 15–20 minutes.

**Smallest change to close it:**
1. Move late/situational tutorial steps (`Perilous`, `Deathblow`, `Glide`, and spells) out of the upfront glade sequence and trigger their prompts when the player first faces the matching obstacle (first sweeping/perilous foe, first posture break, first gap/sweep).
2. Add a session-elapsed reminder in `TutorialController` (using pure rules in `TutorialRules`) that re-prompts unused or combat-critical keybinds once after 15–20 minutes of play when an escalating trigger occurs (e.g., entering a second region or taking heavy damage without blocking/healing/opening Codex).

**Files touched:** `src/shared/TutorialRules.luau`, `src/client/Controllers/TutorialController.luau`, `src/server/Services/TutorialService.luau`.

**Risk:** Low. Onboarding order and client toast reminders only; changing `TutorialRules.Steps` requires keeping existing `souls.world.tutorial` IDs valid in `TutorialRules.parse` (`src/shared/TutorialRules.luau:124-132`) so existing saves stay compatible. Does not touch the lobby, combat rules, persistent IDs, or the Shen barrier.

---

## GEN-35

**Check:** Start new players with only two or three inputs instead of exposing the full control set at spawn.

**Verdict:** `GAP`

**Evidence:**
- `src/shared/InputMap.luau:31-55` binds 22 commands (`Light`, `Heavy`, `Guard`, `Jump`, `Dash`, `Slide`, `Aim`, `Lock`, `Heal`, `Interact`, `WeaponArt`, `Swap`, `SpellOne`, `SpellTwo`, `Arsenal`, `Sprint`, `Codex`, `Map`, `Shoulder`, `Cursor`, `Controls`, `Pause`), all active immediately from spawn in `src/client/Controllers/InputController.luau:56-89, 313-346`.
- `src/client/Controllers/ControlsCard.luau:22-27, 71, 142`:
  - Lines 23-25: `for _, binding in InputMap.Bindings do if binding.Help then table.insert(ROWS, { binding.Command, binding.Help }) end end` (20 rows).
  - Line 71: `Open = true, Timer = AUTO_HIDE` — displays all 20 bindings in a two-column modal immediately on fresh spawn.
- `src/client/Controllers/ActionBar.luau:15-24` displays 8 combat move slots (`Light`, `Heavy`, `Parry`, `Block`, `Dash`, `WeaponArt`, `Heal`, `Lock`) from minute 1, while `src/client/Controllers/SpellHud.luau:96-130` adds 3 more (`SpellSlot1`, `SpellSlot2`, `Arsenal`) and `src/client/Controllers/DialogueController.luau:31-33` adds `CodexButton`.
- `src/client/Controllers/InputController.luau:93-106` (`TOUCH_LAYOUT`) shows all 12 touch combat buttons simultaneously from spawn (plus 3 spell/Arsenal buttons).
- `src/shared/TutorialRules.luau:14-35` runs 10 training steps spanning 8 distinct keys/inputs (`Lock`, `Light`, `Guard` hold/tap, `Dash`, `Heal`, `Heavy`, `Jump`, `Aim`) in one opening glade block (though it presents one step at a time and makes the ring non-lethal via `KOProtected` in `src/server/Services/TutorialService.luau:114-116`).

**Smallest change to close it:**
1. Trim the opening `TutorialRules.Steps` glade sequence to 3 starter inputs (e.g., `Light`, `Guard`/deflect, `Dash`) and move the rest to just-in-time prompts.
2. On fresh profiles (while `AsuraTutorial` is unfinished and `AsuraOpening` is empty), do not auto-open the 20-row `ControlsCard` on spawn (`Open = false`), and hide non-starter slots in `ActionBar`, `SpellHud`, and `InputController` touch layout until unlocked or after the opening glade.

**Files touched:** `src/shared/TutorialRules.luau`, `src/client/Controllers/ControlsCard.luau`, `src/client/Controllers/ActionBar.luau`, `src/client/Controllers/SpellHud.luau`, `src/client/Controllers/InputController.luau`.

**Risk:** Low. Presentation and onboarding input order only; keep all combat bindings working on the server so veterans who skip training are unaffected. Does not affect the lobby, combat resolution, progression, persistent IDs, the Shen barrier, or saves.

---

## GEN-15

**Check:** Combat rules enforce uncancellable attack phases (anticipation, contact, recovery), enemy poise/hyper-armour against stunlock, and brief hit-stop on contact.

**Verdict:** `PARTIAL`

**Evidence:**
- **Attack phases and cancelling:**
  - `src/simulation/CombatRules.luau:767-776, 954-958` splits every weapon attack into `Startup`, `Active`, and `Recovery`.
  - `src/simulation/MoveSchema.luau:143-145`:
    - Line 143: `Startup = set({} :: { Action }),`
    - Line 144: `Active = set({} :: { Action }),` — `Active` is completely uncancellable (no entries in `COMBO_UNLOCKS` or `CANCEL_UNLOCKS`).
    - Line 145: `Recovery = set({ "Deflect", "Block" } :: { Action }),` — **Recovery is unconditionally cancellable into `Deflect` or `Block` on frame 1 of Recovery** (no cancel-frame wait).
  - `src/simulation/MoveSchema.luau:161-168`:
    - Line 162: `Recovery = set({ "Light", "Heavy" } :: { Action }),` (`COMBO_UNLOCKS`, open from recovery start via `CombatRules.luau:541-547`).
    - Line 167: `Recovery = set({ "Roll", "Dash", "WeaponArt" } :: { Action }),` (`CANCEL_UNLOCKS`, open mid-recovery at `CancelFrame` via `CombatRules.luau:571-573`; e.g. `Jian_L1` has `Recovery = 12, CancelFrom = 6` at `WeaponSchema.luau:377`, `Jian_Heavy` has `Recovery = 26, CancelFrom = 16` at `WeaponSchema.luau:410`).
  - `src/simulation/CombatRules.luau:963-983` (`Rules.tryFeint`) and `src/shared/CombatSettings.luau:177-180` (`Window = 0.15, Kinds = { Heavy = true, WeaponArt = true }`) allow cancelling `Heavy` and `WeaponArt` `Startup` via feint during the first `0.15 s` (triggered by pressing Guard in `src/client/Controllers/InputController.luau:471-472`).
- **Poise / hyper-armour (HOLDS):**
  - `src/shared/CombatSettings.luau:201-205`: `Poise = { LightThreshold = 0.5, HeavyThreshold = 0.9, PostureReduction = 0.5 }`.
  - `src/simulation/CombatRules.luau:1441-1443, 1503-1505`:
    `local poiseThreshold = if move.Kind == "Light" then poise.LightThreshold else poise.HeavyThreshold`
    `local armored = (defenderMove ~= nil and defenderMove.HyperArmor and (defenderState == "Startup" or defenderState == "Active")) or snap.DefenderPoise >= poiseThreshold`
    `if armored then return "Armored" end` (bypasses `Hitstun`).
  - Bosses use it (`src/shared/BossRoster.luau:37` `PoiseArmor = 0.5`, `:60` `PoiseArmor = 0.9`; `src/shared/WorldDefinitions.luau:591` `PoiseArmor = 0.65`). Note early mobs (`WorldDefinitions.luau:362, 387, 416`) have `PoiseArmor` of `0.1`, `0.2`, and `0.45` (all below `0.5`, so light hits still stagger them outside `HyperArmor` moves).
- **Hit-stop (HOLDS, client animation layer only):**
  - `src/client/Controllers/CombatFeedback.luau:9-17`: `HITSTOP = { Hit = 0.04, Armored = 0.04, CounterHit = 0.07, DeflectSpark = 0.05, GuardBreak = 0.06, StanceBreak = 0.07, Deathblow = 0.08 }` (~2.4 to 4.8 frames at 60 Hz), applied to both `Source` and `Target` models at lines 90–101 via `PlaybackScale.request(model, "HitStop", 0, now + duration)`.
  - `src/client/Controllers/GameFeelController.luau:105` applies `0.04 s` hitstop on authored moves (`Jian_Heavy`). As noted at `CombatFeedback.luau:77-78`, this freezes only visual animation playback, not server simulation clocks.

**Smallest change to close it:**
If strict Souls-like recovery commitment is desired, remove `"Deflect"` and `"Block"` from `ALLOWED.Recovery` in `src/simulation/MoveSchema.luau:145` (move them into `CANCEL_UNLOCKS.Recovery` after `CancelFrame`, or remove recovery cancels on Heavy/WeaponArt moves). Note: `MoveSchema.luau:145` and `CombatRules.tryFeint` are intentional Sekiro-style defensive design choices; confirm with the creator before changing them.

**Files touched:** `src/simulation/MoveSchema.luau` (and `src/simulation/WeaponSchema.luau` if adjusting `CancelFrom`).

**Risk:** High. Directly changes combat feel, defensive timing, AI combat balance, and existing simulation tests (`CombatRules` / `MoveSchema` suites). Does not affect the lobby, progression, persistent IDs, the Shen barrier, or saves.

---

## GEN-16

**Check:** Every combat/locomotion action spends from one shared stamina pool, with negative-stamina debt allowed when starting an action on remaining stamina.

**Verdict:** `PARTIAL`

**Evidence:**
- **Shared stamina pool for core melee/guard/evade/sprint:**
  - `src/simulation/CombatRules.luau:946` (`tryAttack`: `Rules.spendStamina(f, Rules.attackStaminaCost(f, move), now)`), `:978` (`tryFeint`), `:1093` (`tryDash` for `Roll`/`Dash`), `:824` (`Sprint`: `f.Stamina -= stamina.SprintCostPerSecond * dt`), `:1204, 1404, 1432` (`Block` and mistimed `Deflect`) all spend from `f.Stamina`.
- **Actions that do NOT spend stamina:**
  - `src/simulation/SpellRules.luau:21, 24`: `if f.Qi<s.QiCost then return nil,"Not enough Qi" end` / `f.Qi-=s.QiCost;f.Sprinting=false;f.Move=nil` — all spells (including movement/combat spells like `GaleStep` and `ThunderclapPalm`) spend only `Qi`, zero stamina.
  - `src/client/Controllers/MovementController.luau:81-168`: Jump (`:108-111`), Double Jump (`:112-118`), Slide (`:87-99`), Bullet Jump (`:102-107`), and Air Glide (`:161-165`) are client-owned and spend zero stamina (line 72 checks only `snapshot.State == "Idle" or snapshot.State == "Blocking"`).
  - `src/shared/CombatSettings.luau:126` (`DeflectSuccess = 0.0`) and `src/simulation/MoveSchema.luau:197` (`local STAMINA_FREE = set({ "Move", "Equip", "RestAtShrine", "Deathblow", "Heal" })`) are free by design.
- **Negative stamina is NOT supported for starting actions and is wiped on break:**
  - `src/simulation/MoveSchema.luau:500-503`:
    `local cost = Schema.staminaCost(action, ctx.ArmTier, ctx.StaminaCost)`
    `if stamina <= floor or stamina < cost then`
    `return false, reasons.InsufficientStamina`
    `end`
    — Refuses `Light`, `Heavy`, `RunningAttack`, `WeaponArt`, `Roll`, and `Dash` whenever `stamina < cost`, so starting an action on 1 stamina left is impossible.
  - Although `src/simulation/CombatRules.luau:620` (`f.Stamina = math.max(f.Stamina - amount, Settings.Stamina.BreakThreshold - f.MaxStamina)`) can push `f.Stamina` below 0 during block/deflect-miss, `staminaBreak` (`CombatRules.luau:630`: `f.Stamina = math.max(f.Stamina, 0)`) and guard break (`CombatRules.luau:1420`: `defender.Stamina = math.max(defender.Stamina, 0)`) immediately clamp it back to `0`.
  - `src/simulation/CombatRules.luau:1657`: `buffer.writeu16(b, 12, u16(math.max(f.Stamina, 0), 100))` — packed stamina is unsigned, so negative debt cannot replicate.

**Smallest change to close it:**
1. In `src/simulation/MoveSchema.luau:501`, allow starting attacks/evades whenever `stamina > floor` (remove `or stamina < cost`), remove the `math.max(f.Stamina, 0)` clamp in `CombatRules.luau:630, 1420` (and keep regenerating from negative back toward `MaxStamina`), and replicate signed stamina (or an offset) if the bar should display debt.
2. Decide whether kinetic locomotion (Slide / Bullet Jump / Double Jump) or spells should also spend stamina; changing `MovementController` would require server stamina sync.

**Files touched:** `src/simulation/MoveSchema.luau`, `src/simulation/CombatRules.luau` (and optionally `src/simulation/SpellRules.luau`, `src/client/Controllers/MovementController.luau`).

**Risk:** High. Alters stamina gating, `StaminaBroken` triggers, packet layout (`CombatRules.pack`), and combat pacing across PvE, bosses, and ranked Colosseum duels. Does not affect the lobby, progression, persistent IDs, the Shen barrier, or saves.

---

## GEN-33

**Check:** Slower, higher-commitment stances and heavy attacks have a clear time-to-kill (DPS) advantage over faster, safer weapons.

**Verdict:** `GAP`

**Evidence:**
- `src/simulation/WeaponSchema.luau:137-159` resolves every move's frames through `Tempo.scaleFrames` (`src/simulation/Tempo.luau:17, 66-72`: `SCALAR = 1.4`, `LightMinFrames = 5`, `HeavyMinFrames = 13`). `src/simulation/CombatRules.luau:541-547` and `src/simulation/MoveSchema.luau:162` open `COMBO_UNLOCKS` at recovery start, so light chains skip non-finisher recovery.
- `src/simulation/WeaponExpansion.luau:6-7, 15, 21`:
  - Line 6: `Startup=if heavy then 30+speed else 9+speed,`
  - Line 7: `Active=if heavy then 7 else 4, Recovery=if heavy then 32+speed else 16+speed,`
  - Line 15: `local m=move(id.."_L"..i,title,"Light",i,reach,speed,6+weight+i,8+weight*2+i)`
  - Line 21: `Heavy=move(id.."_Heavy","Crushing Overhead","Heavy",0,reach,speed,18+weight,28+weight*3)`
  - Lines 27-28 (`Odachi`, Colossal): `weight = 5, speed = 12`, `Light` BaseDamage = 12/13/14, `Heavy` BaseDamage = 23.
  - Lines 31-32 (`TwinDaggers`, Light): `weight = 0.5, speed = -4`, `Light` BaseDamage = 7.5/8.5/9.5/10.5, `Heavy` BaseDamage = 18.5.
  - Lines 44-45 (`CalamityBoneCleaver`, Colossal): `weight = 5, speed = 12` (same frame data and damage as `Odachi`).
- Exact computed DPS and TTK against an 85 HP `CorruptWanderingMonk` (`src/shared/WorldDefinitions.luau:362`: `Stats = { MaxHP = 85, ... }`), at base 1.0x scaling, show the **inverse** of the rule — fast weapons beat slow weapons on DPS and TTK, and Light chains beat Heavies on every weapon:
  - `TwinDaggers` (`WeaponExpansion.luau:31`, fast): **52.7 DPS** light chain (**1.58 s** TTK), Heavy **25.2 DPS** (**3.25 s** TTK), **67.3 posture/s**.
  - `Jian` (`WeaponSchema.luau:361-432`, balanced): **48.0 DPS** light chain (**1.77 s** TTK), Heavy **29.3 DPS** (**3.05 s** TTK).
  - `Dao` (`WeaponSchema.luau:434-505`, balanced): **47.1 DPS** light chain (**1.57 s** TTK), Heavy **31.4 DPS** (**2.42 s** TTK).
  - `Guandao` (`WeaponSchema.luau:507-570`, slow 2H): **42.1 DPS** light chain (**2.05 s** TTK), Heavy **36.0 DPS** (**2.05 s** TTK), **69.8 posture/s** (only slow weapon with a small posture/s lead).
  - `Odachi` (`WeaponExpansion.luau:27-30`, Colossal, +12 speed penalty): **31.6 DPS** light chain (**2.72 s** TTK — 72% slower than `TwinDaggers` and 54% slower than `Jian`), Heavy **20.9 DPS** (**3.80 s** TTK), **65.7 posture/s**.
  - `CalamityBoneCleaver` (`WeaponExpansion.luau:44-46`, Colossal): **31.6 DPS** light chain (**2.72 s** TTK), Heavy **20.9 DPS** (**3.80 s** TTK), **48.6 posture/s** (worse than `TwinDaggers` on both HP and posture).
- Root cause: `WeaponExpansion.luau` adds `speed` to both `Startup` and `Recovery` (+24 baseline frames for Colossal vs 0, +32 vs `TwinDaggers`), while damage grows only by `+weight` (+4.5 over `TwinDaggers`). Note `WeaponSchema.luau:174` also caps `BaseDamage` at `60` (`check(inRange(spec.BaseDamage, 0, 60))`).

**Smallest change to close it:**
Increase `BaseDamage` scaling with `weight` (and/or `speed`) in `src/simulation/WeaponExpansion.luau:15, 21` and tune `Guandao` / Heavy `BaseDamage` in `src/simulation/WeaponSchema.luau:524-550` so Colossal/Heavy weapons exceed fast weapons in DPS (keeping within the `BaseDamage <= 60` validator bound at `WeaponSchema.luau:174`, or raising that bound if needed).

**Files touched:** `src/simulation/WeaponExpansion.luau`, `src/simulation/WeaponSchema.luau`.

**Risk:** Medium. Rebalances weapon damage and TTK across PvE, bosses, and ranked Colosseum duels; check `WeaponSchema` validator tests and boss pacing. Does not affect the lobby, progression formulas, persistent IDs, the Shen barrier, or saves.

---

## GEN-5

**Check:** The boss counter-hint cap (`CounterHintCount = 3`) still helps a player who dies to a boss and returns for another attempt.

**Verdict:** `GAP`

**Evidence:**
- `src/shared/BossEncounterRules.luau:22-24`:
  `Rules.CounterKeys = table.freeze({ ["Air Glide"] = "{Jump} {Jump}, hold {Jump}", ["Double Jump"] = "{Jump} then {Jump} in the air",`
  `Deflect = "tap {Guard} on impact", ["Slide Dash"] = "{Slide} away, then {Dash}", ["Bullet Jump"] = "{Slide} + {Jump}", Evade = "{Dash} through it" })`
  `Rules.CounterHintCount = 3`
- `src/client/Controllers/CombatHud.luau:24`:
  `local taught: { [string]: number } = {} -- boss counters warned this session (hint on the first few)`
- `src/client/Controllers/CombatHud.luau:48-54`:
  `if mine and type(data.counter) == "string" and type(data.impact) == "number" and Visibility.of(ui).Combat then`
  `local count = (taught[data.counter] or 0) + 1`
  `taught[data.counter] = count`
  `local keys = BossRules.CounterKeys[data.counter]`
  `local hint = if keys and count <= BossRules.CounterHintCount then TutorialRules.text(keys, function(c: string) return input:Hint(c) end) else nil`
  `Callouts.warn(self.Callouts, data.counter, data.impact - Workspace:GetServerTimeNow(), hint)`
- `taught` counts raw telegraph warnings seen across the entire session regardless of whether the player actually avoided or countered the attack. It is never reset on death, `BossReset`, `BossParticipantLeft`, `BossIntro`, or even `Controller.Destroy()` (`CombatHud.luau:95-105`).
- Consequence: if a player takes three hits from a boss attack on attempt 1 and dies, `taught[counter]` is already `3`; on attempt 2 and every retry in that session, `count > 3` and the keybind hint is permanently suppressed (only the counter name appears in `Callouts.warn`).

**Smallest change to close it:**
Move `taught` onto the `CombatHud` instance (so `Destroy` cleans it), and either reset a counter's count on `BossReset` / player death (or give at least 1 refresher hint per new attempt), or increment `taught[counter]` only when the player successfully avoids/deflects that attack rather than on every telegraph broadcast.

**Files touched:** `src/client/Controllers/CombatHud.luau` (and optionally `src/shared/BossEncounterRules.luau` if adding a retry-hint constant).

**Risk:** Low. Client HUD callout text only; does not affect the lobby, combat resolution, progression, persistent IDs, the Shen barrier, or saves.

---

## GEN-6

**Check:** Attackers outside the camera frame produce a visible directional or HUD cue.

**Verdict:** `GAP`

**Evidence:**
- `src/client/Controllers/EnemyPlate.luau:27-35`: every non-boss enemy attack warning (`Warn`, `Ring`, `Cue`) is built inside a world-space `BillboardGui` (`Adornee = entity.Root`, line 29). When the attacker is behind or outside the camera frustum, Roblox does not render its `BillboardGui`.
- `src/client/Controllers/EnemyBars.luau:58`:
  `local point = if camera then camera:WorldToViewportPoint(entity.Root.Position + Vector3.yAxis * 3.4) else Vector3.zero`
  — Discards the second return value (`onScreen`) and uses `point.X, point.Y` only for vertical lift de-overlapping in `PlateLayout.arrange` (`EnemyBars.luau:63-72`). No off-screen arrow or screen-edge indicator exists.
- `src/client/Controllers/CombatHud.luau:47-54`:
  `local mine = entity ~= nil and ui.BossId ~= nil and entity.Model:GetAttribute("AsuraEncounter") == ui.BossId`
  `if mine and type(data.counter) == "string" and type(data.impact) == "number" and Visibility.of(ui).Combat then`
  `Callouts.warn(...)`
  — Bosses trigger a centre-screen `CombatCallout` banner regardless of facing, but with no direction indicator (even in the two-boss `TwinSentinels` fight). Non-boss attackers (`mine == false`) get no screen-space cue at all when off-screen.
- `src/client/Controllers/TargetPlate.luau:74-115` displays only the focused foe's name, HP, and posture — no attack telegraph and no off-screen direction.

**Smallest change to close it:**
In `EnemyBars.step`, read `local point, onScreen = camera:WorldToViewportPoint(...)` for any hostile with `Plate.warning(plate, now) == true`; when `not onScreen` (or `point.Z < 0`), position a small directional chevron on a dedicated screen-edge indicator pool in `CombatHud` (crimson for `Perilous`, gold inside `PARRY_WINDOW`, ivory otherwise), and extend the same check to boss members during boss telegraphs. Reserve the indicator region/rules in `HudLayout`.

**Files touched:** `src/client/Controllers/CombatHud.luau`, `src/client/Controllers/EnemyBars.luau`, `src/client/Controllers/HudLayout.luau` (or a small helper module required by `CombatHud`).

**Risk:** Low. Client HUD presentation only; does not affect the lobby, combat resolution, progression, persistent IDs, the Shen barrier, or saves.

---

## GEN-18

**Check:** Peaceful exploration hides combat gauges so they appear only when relevant.

**Verdict:** `GAP`

**Evidence:**
- Contrary to the note in `genre-research.md:160` ("Visibility already hides the bar when not in combat"), `src/client/Controllers/HudVisibility.luau:23-36` has no combat-state flag at all:
  ```lua
  function Visibility.resolve(flags: Flags): Layers
  	local cinematic = flags.Death or flags.Prologue
  	local talking = flags.Dialogue
  	return {
  		Combat = not cinematic and not talking,
  		Vitals = not cinematic and not talking,
  		Boss = flags.Boss and not cinematic and not talking,
  		Decor = not cinematic and not talking,
  		Guidance = not cinematic and not talking and not flags.Altar,
  ```
  Both `Combat` and `Vitals` are `true` throughout peaceful exploration and in the Sanctuary lobby.
- `src/client/Controllers/CombatHud.luau:66-73`:
  `local layers = Visibility.apply(ui)` / `local hidden = not layers.Combat` / `local barVisible = not hidden and self.Bar.Device ~= "Touch"` / `if self.Bar.Root.Visible ~= barVisible then self.Bar.Root.Visible = barVisible end` — the 8-slot `ActionBar` remains visible during exploration.
- `src/client/Controllers/InterfaceController.luau:1472-1474`:
  `local layers = Visibility.of(self)` / `setVisible(self.Vitals, layers.Vitals)` / `setVisible(self.Loadout, layers.Vitals)` — the player's Health, Stamina, Posture, Qi, Elixir, and Loadout bars remain visible during exploration even at full resources.
- `src/client/Controllers/SpellController.luau:94`: `self.View.Root.Visible=Visibility.of(self.Ui).Combat` — Qi spell slots and Arsenal button remain visible during exploration.
- `src/client/Controllers/EnemyBars.luau:49-51`: overhead HP/posture plates show for every living hostile within `SHOW_RANGE = 60` studs whether or not a fight has started.
- Only `BossFrame` (`InterfaceController.luau:1475`), `TargetPlate` (`CombatHud.luau:85, 92`), and `GuardEmblem` (`CombatCallouts.luau:140-141`) hide outside active combat.

**Smallest change to close it:**
Add an `InCombat` (or `Engaged`) boolean to `HudVisibility.Flags` — true when locked on, `FocusUntil > os.clock()`, `BossEntity ~= nil`, HP/Stamina/Posture/Qi not full (or recently changed), or an enemy is hunting/within aggro — and fade/hide `ActionBar`, `Vitals` (at full resources), and `SpellHud` when exploring peacefully (keeping a brief linger timer after combat ends).

**Files touched:** `src/client/Controllers/HudVisibility.luau`, `src/client/Controllers/InterfaceController.luau`, `src/client/Controllers/CombatHud.luau`, `src/client/Controllers/SpellController.luau` (and `tools/test_hud_layout.luau` for the pure `Visibility.resolve` tests).

**Risk:** Low. Client HUD visibility only; ensure touch controls and the Sanctuary/Altar loadout view still remain accessible when needed. Does not touch the lobby logic, combat rules, progression, persistent IDs, the Shen barrier, or saves.

---

## GEN-19

**Check:** The boss HUD handles two-boss and boss-plus-adds encounters cleanly without crowding or breaking the single boss strip.

**Verdict:** `PARTIAL`

**Evidence:**
- **Two-boss encounters already have dedicated multi-row UI (`DuoBars`):**
  - `src/client/Controllers/InterfaceController.luau:1257-1264` passes `self.BossMembers` into `DuoBars.bind(self.Duo, self.BossMembers, DuoBars.lockKey(self.Input.Device))` and updates it at lines 1446–1449.
  - `src/client/Controllers/DuoBars.luau:14-15, 74-96`: for `#members >= 2`, hides the merged single-boss widgets (`Duo.Replaced = { "Casing", "Health", "Posture", "HonoraryTitle" }`), splits `DuoStrip` horizontally by `share = 1 / #members`, assigns shape sigils (`{ "◆", "▲", "■", "●" }`), renders per-member HP/recoverable/posture/status (`FALLEN` / `BROKEN` / `◎ TARGET`), and attaches matching overhead `DuoTag` billboards (`lines 99-105`).
  - `src/client/Controllers/CombatCallouts.luau:49` shifts perilous banners below `DuoHint` via `DuoBars.below(view.Gui)` so warnings do not cover the duo strip.
  - `src/shared/BossRoster.luau:55-61` defines the only current multi-member boss (`TwinSentinels`: `General Zhao` + `The Iron Bull`, 2 members; no boss in `BossRoster.luau:52-63` spawns adds).
- **Boss-plus-adds separation:**
  - `src/client/Controllers/CombatHud.luau:84-85, 89`: when `BossFrame.Visible` is true, `TargetPlate` stays hidden (`plated = not hidden and not bossShown ...`) while `EnemyBars.step` still renders overhead `EnemyPlate`s for non-boss adds (`EnemyBars.luau:49`: `not entity.Boss`), preventing adds from colliding with the top boss strip.
- **Remaining layout gaps in `DuoBars` and `BossFrame`:**
  - `src/client/Controllers/HudLayout.luau:44`: `Layout.Regions.Boss = { ..., Size = { 900, 148 }, ..., MinWidth = 300, MaxWidth = 900 }` and `:122, 141-142` (Touch): `MinBoss = 240, BossHeight = 110`.
  - `src/client/Controllers/InterfaceController.luau:441, 445`: `Size = UDim2.new(0.5, 0, 0, 96)` and `MaxSize = Vector2.new(900, 96), MinSize = Vector2.new(300, 96)` — `BossFrame` is only 96 px tall while `DuoBars.luau:33` places `DuoHint` at `Position = UDim2.fromOffset(0, 94), Size = UDim2.new(1, 0, 0, 16)` (bottom = 110 px, overflowing `BossFrame`).
  - `src/client/Controllers/DuoBars.luau:79-84`: each member row has `Size = UDim2.new(share, -10, 1, 0)`, `Name` has `Size = UDim2.new(1, -96, 0, 20)` (fixed 17pt font, no `TextScaled`, no `TextTruncate`), and `Status` has `Size = UDim2.fromOffset(84, 16)`. At `MinWidth = 300` (or Touch `240`), two rows are 110–140 px wide, leaving only 14–44 px for the boss name; at 3+ members, `Name` width becomes negative.

**Smallest change to close it:**
1. In `DuoBars.bind`, add `TextScaled = true` with `UITextSizeConstraint` (`10..17`) and `TextTruncate = Enum.TextTruncate.AtEnd` on `Name`, shrink/scale `Status` width proportionally (or stack rows vertically when `BossFrame.AbsoluteSize.X / #members < 220`), and align `BossFrame` height in `InterfaceController.luau:441, 445` to accommodate `DuoHint` (`110` px or `HudLayout.Regions.Boss.Size[2]`).

**Files touched:** `src/client/Controllers/DuoBars.luau`, `src/client/Controllers/InterfaceController.luau`, `src/client/Controllers/HudLayout.luau`.

**Risk:** Low. Client boss-bar layout only; does not affect the lobby, combat rules, progression, persistent IDs, the Shen barrier, or saves.
