# Recipes - Build Something, End to End

Short, concrete walkthroughs that each build one real thing - a platformer character, a health system, an auto-attacking shooter with game feel - and show the exact GDScript it compiles to. Each recipe assumes the plugin is enabled and you've opened the **EventSheet** tab. New to the vocabulary? Keep the [glossary](REFERENCE-GLOSSARY.md) open. Coming from Construct 3? The [migration guide](GUIDE-MOVING-FROM-ANOTHER-EVENT-SHEET-EDITOR.md) maps every concept.

![A game sheet in the editor: typed variables with their descriptions above two-lane condition and action rows, and an object and an icon beside every word](previews/editor-event-sheet.png)

## Table of Contents

1. [Scenarios Where These Recipes Help](#1-scenarios-where-these-recipes-help)
2. [The Golden Loop](#2-the-golden-loop)
3. [Hello, Jump - A Platformer Character in Minutes](#3-hello-jump---a-platformer-character-in-minutes)
4. [Health and Damage](#4-health-and-damage)
5. [A Pickup Counter](#5-a-pickup-counter)
6. [Debugging 101](#6-debugging-101)
   - [Making It Faster - The Costs In The Gutter](#6a-making-it-faster---the-costs-in-the-gutter)
   - [When It Breaks On Somebody Else's Machine](#6b-when-it-breaks-on-somebody-elses-machine)
   - [Before You Ship - The Ship It Audit](#6c-before-you-ship---the-ship-it-audit)
   - [The Doctor's Front Page Is A Triage Inbox](#6d-the-doctors-front-page-is-a-triage-inbox)
7. [Author Your Own Behavior and ACEs](#7-author-your-own-behavior-and-aces)
8. [Helper ACEs That Save a Code Drop](#8-helper-aces-that-save-a-code-drop)
9. [Coordinating Many Nodes - With Node, Groups and Aggregates](#9-coordinating-many-nodes---with-node-groups-and-aggregates)
10. [Building the Godot Way - A Steering Tour](#10-building-the-godot-way---a-steering-tour)
11. [Auto-Attack with Game Feel - Picking, Line of Sight and the Juice Pack](#11-auto-attack-with-game-feel---picking-line-of-sight-and-the-juice-pack)
12. [Crowds Without the Hitch - Frame-Spreading](#12-crowds-without-the-hitch---frame-spreading)
13. [The Game-Feel Toolkit - Hit-Stop, Screenshake, Squash and Punch-Zoom](#13-the-game-feel-toolkit---hit-stop-screenshake-squash-and-punch-zoom)
14. [Designer Knobs - First-Class Variables and Inspector Drawers](#14-designer-knobs---first-class-variables-and-inspector-drawers)
15. [Reuse and Scale - Extract-to-Function and Families](#15-reuse-and-scale---extract-to-function-and-families)
16. [Tips and Common Mistakes](#16-tips-and-common-mistakes)

---

## 1. Scenarios Where These Recipes Help

- **Your first sheet, a blank editor.** [Hello, Jump](#3-hello-jump---a-platformer-character-in-minutes) gets a playable platformer character moving in minutes, pack or from the ground up.
- **The classic game-loop pieces.** Health and damage, pickups and a score HUD - recipes [4](#4-health-and-damage) and [5](#5-a-pickup-counter) cover the staples every game needs.
- **Something misbehaves and you're about to add `print()`.** [Debugging 101](#6-debugging-101) shows the built-in lint, breakpoints, Live Values + Watch, and Event Trace instead.
- **You keep re-typing the same rows.** [Extract-to-Function and Families](#15-reuse-and-scale---extract-to-function-and-families) turn repetition into named, reusable abstractions; [recipe 7](#7-author-your-own-behavior-and-aces) turns your logic into a shareable pack.
- **Hits don't *land*.** The [game-feel toolkit](#13-the-game-feel-toolkit---hit-stop-screenshake-squash-and-punch-zoom) layers hit-stop, trauma screenshake, squash & stretch, and punch-zoom, all fire-and-forget.
- **The game stutters under crowds.** [Frame-spreading](#12-crowds-without-the-hitch---frame-spreading) spreads heavy work across frames with a budget - three tools, easiest first.
- **You want to build the Godot way, not the polling way.** The [steering tour](#10-building-the-godot-way---a-steering-tour) walks every nudge: signals over polling, autoloads, behavior components.
- **A twin-stick horde shooter, and you want it to feel great.** The [auto-attack recipe](#11-auto-attack-with-game-feel---picking-line-of-sight-and-the-juice-pack) picks the nearest *visible* enemy with no per-frame scan, then layers the [game-feel toolkit](#13-the-game-feel-toolkit---hit-stop-screenshake-squash-and-punch-zoom) so each kill kicks, slows, and squashes.
- **A boss fight that reacts to its minions.** [Coordinating many nodes](#9-coordinating-many-nodes---with-node-groups-and-aggregates) reads a group's average HP and broadcasts a retreat with two loop-free group queries - the boss enrages off a signal, not a tick.
- **A jam build hitting a wave-spawner wall on the last night.** [Frame-spreading](#12-crowds-without-the-hitch---frame-spreading) drops an 800-enemy AI recompute into a Time Slicer queue with one Inspector tick, so the crunch-hour horde stops stuttering without a rewrite.
- **Your designer wants to tune values without touching the sheet.** [Designer knobs](#14-designer-knobs---first-class-variables-and-inspector-drawers) turns a variable into an @export with a live drawer - a direction dial for a Vector2, a swatch for a Color - so balancing happens in the Inspector at Play time.
- **You built one great mechanic and want the whole team to reuse it.** [Author your own behavior and ACEs](#7-author-your-own-behavior-and-aces) exports your dash or shield logic as a published pack that drops into any teammate's project as picker rows, with `@ace_expose_all` surfacing a script's whole API at once.
- **One rule that should run across every enemy in the scene.** [Families](#15-reuse-and-scale---extract-to-function-and-families) set the Sheet Type to Family so a single sheet iterates the whole group, instead of copy-pasting the same on-death flash onto forty separate enemy sheets.

---

## 2. The Golden Loop

![A new sheet before anything is added: its head row, Untitled, a Script extending Node, and the + Add event link, with the getting-started words under them - this event sheet is empty, how to add the first event, and a tip](images/blank-start.png)

Every recipe below rides the same loop: **New sheet (a `.gd`) → set what it works on (Sheet Type) → add events (pick
Conditions + Actions) → save → set the `.gd` as your node's script → Run.** A sheet *is* just
GDScript now (no `.tres` needed) - so "Open in Godot" edits the same file in the script editor, and
any `.gd` auto-previews as an event sheet. A new sheet starts as the head row and the **+ Add event** line,
with a few lines of getting-started words under them; they go away with your first event or variable.

---

## 3. Hello, Jump - A Platformer Character in Minutes

The fast path is the bundled **Platformer** behavior pack (coyote time, jump buffering, variable
jump height, wall jump - all the juice).

1. Make a `CharacterBody2D` scene with a sprite + a collision shape, and give it a floor to stand on.
2. Attach the **Platformer** pack as a child node (open the pack sheet and use Tools ▸ Attach to Selected Node, or drop the pack node in);
   set its speed/jump in the Inspector.
3. Press Play. The pack moves the body and needs no sheet: every physics step it reads left and right
   (`ui_left` / `ui_right`), applies gravity and calls `move_and_slide`. Do not add a **Move And Slide** of your
   own, which would move the body a second time.
4. Jumping is the one thing you ask for. New sheet → **Sheet Type** → **Works on** `CharacterBody2D`, then one
   event: **On Physics Process** with the condition **On Action Just Pressed** (`ui_accept`) → the pack's **Jump**
   action. **Save** - the sheet *is* the `.gd`; set it as the body's script.

Want it from the ground up instead of the pack? Leave the pack off, make a sheet for the same body as in
step 4, and add four events, all **On Physics Process** (the step a moving body belongs in), in the order of
Godot's own `CharacterBody2D` template:

1. **Fall:** condition **Is On Floor**, then right-click it ▸ **Invert Condition** → **Add To Velocity**, Amount
   `get_gravity() * delta`. This is what brings a jump back down.
2. **Jump:** conditions **Is On Floor** and **On Action Just Pressed** (`ui_accept`) → **Set Velocity Y** to
   `-400.0`. Up is negative.
3. **Run:** **Set Velocity X** to `Input.get_axis("ui_left", "ui_right") * 300.0`.
4. **Move:** **Move And Slide**, once and last, because it moves the body by the velocity the others set.

---

## 4. Health and Damage

Use the **Health** pack for HP, damage absorption, decaying shield **pools**, and
On Damaged / On Death triggers - or roll your own with a variable.

**With the pack:** attach **Health**, set max HP in the Inspector. On a hit, call its *Take
Damage* action. Add an event: trigger **On Death** → action *Queue Free* (or play an animation).

**From the ground up:** add a global **Variable** `health : int = 100`. On a hit event → *Subtract from
variable* `health`, amount `10`. Add an event: condition `health <= 0` → action *Queue Free*.

---

## 5. A Pickup Counter

1. Global **Variable** `score : int = 0`.
2. Give coins an `Area2D` in the `"coins"` group.
3. Event: trigger **On Area Entered** (or condition **Overlaps Body**) → actions: *Add to
   variable* `score` by `1`, then *Queue Free* the coin.
4. Show it: a `Label` + an event *On Process* → **Set Property** `text` = `"Score: %d" % score`.

---

## 6. Debugging 101

![The event trace pulse at three intensities: an event that just fired, one mid-fade, and one almost gone](images/live-pulse.png)

**One window, two tabs.** **View ▸ Debugger** opens what Godot's own Debugger does not have:
**Watch** (any expression over the sheet's variables, such as `health <= 0` or `score + lives`,
evaluated every frame, in the same list the *Why didn't this fire?* panel adds to) and **Trail**
(what this object's state machine has just done, as sentences, with how the game got to the mode it
is in above them). Both are views over a stream you arm from Tools, and an empty tab says which one
to turn on rather than showing a table of zeroes.

Look at a running object's variables in Godot's own **Debugger > Remote** (the Scene dock's Remote
tab), or **Stack Variables** when paused; the breakpoints you set with F9 are listed in Godot's
**Debugger > Breakpoints**; and the time per event is drawn on the rows themselves after **Tools ▸
Run With Profiler**. The values also show beside the variable rows while Live Values streams.

A word about the profiler's numbers, because a profiler that lies is worse than none: a fire is timed
by how long it ran before the *next* event started in the same frame - its **self time**, so a
parent event is charged only for the part before its first sub-event. The last event of a frame has
no successor in that frame, so it is **counted but not timed** and reads `-` rather than `0.00`.

When something misbehaves, you have five tools - no `print()` required.

- **Check the sheet first.** Tools ▸ **Check Sheet for Errors** lints every ƒx expression and
  GDScript block; a bad one gets a **red marker on its row** and the editor jumps to it (hover the
  row for the reason + a "did you mean …?"). This also runs automatically on save.
- **Breakpoints.** Click the gutter (or F9) to pause the Godot debugger on a row in a debug run.
  Need it to stop only sometimes? **More ▸ Set Breakpoint Condition…** (e.g. `health <= 0`) - it
  pauses only on the frame that matters.
- **Live Values + Watch.** Tools ▸ Live Values streams the sheet's variables while it runs; they
  show beside the variable rows, and Godot's own **Debugger > Remote** lists and edits any object's
  variables. The **Watch** tab of **View ▸ Debugger** evaluates any expression over those variables
  each frame - e.g. `health <= 0` or `score + lives` - so you can see a condition flip in real time
  without adding a label.
![The runtime-error strip under a sheet: a dot, the failure re-said as the row said it, and Jump to event, Explain and Godot's words beside it](images/friendly-runtime-error.png)

- **Errors in the sheet's words.** When the running game hits a runtime error on a line one of
  your rows emitted, the sheet says it again the way the row said it - a strip under the canvas
  reads `player.gd · event 12 · Enemy ▸ Call Hit: target is empty (nothing was picked before this
  action)`, and the same two lines land in the Output panel. **Jump to event** lands on the row,
  **Explain** opens the Manual page behind that kind of failure (picking and existence for an
  empty target, lists for a position that is not there), and **Godot's words** shows the engine's
  own message unchanged - it is never hidden, because it is what every search and every issue
  tracker speaks. A message the table does not recognise is repeated verbatim rather than guessed
  at. It works for every sheet, a `.gd` sheet and a hand-written script included: the sheet reads
  the errors the editor's own debugger already receives, so nothing is added to your file or your
  game. If the sheet was edited after its file was written, the sentence still appears but points
  at no row, rather than the wrong one. Godot itself takes you to the Script screen when a game
  fails; the strip is waiting under the sheet when you come back. You can also paste any error or stack-trace line straight into the Go to window
  (Ctrl+P): it jumps to the row *and* re-says the message there.
- **Event Trace.** Tools ▸ Event Trace highlights the rows whose events *fire* during a debug run
  (a cyan PULSE: full glow the instant an event fires, fading over half a second, held bright while it keeps firing) - so "is this event even running?" AND "what just fired?" are answered at a glance. It
  rides the Live Values stream, so turn that on too.
- **Why didn't this fire?** Right-click an event with conditions. The answer opens with what the run
  counted for the row itself - a trigger that never arrived is the whole answer - then each condition
  with the value it was tested against, then the plain facts from elsewhere in the sheet: which group
  the row is in, whether it is switched off, and whether another row switches it off while the game
  runs. Facts, never a story joining them into a cause. **Jump to this row** and **Watch hp** are
  beside the answer. With no run to read from, the menu item says so.

---

## 6a. Making It Faster - The Costs In The Gutter

**Run with profiler** (on the run strip, and in Tools) arms the trace, clears the old numbers and
plays. Play for thirty seconds, stop, and every row wears what one fire of it cost: a small number in
the left margin, amber over 1 ms and red over 4. **View ▸ Sheet display ▸ Costs In The Sheet** turns that on and off;
**View ▸ Sheet display ▸ Row Hit Counts** puts the fire counts in the same chip instead. Hovering an event number
says both, plus which run they came from - and the numbers survive closing the editor, because the
run is written to disk when the game stops and read back once when the sheet opens. Nothing is ever
measured in the editor itself.

**Tools ▸ Optimise This Sheet…** reads the sheet rather than the run, and finds the six classic ways
a frame gets spent: a node path resolved every frame, a group scanned every frame, a distance
measured with a square root, a big literal loop in one tick, one row making copies while another
frees them, and a label rewritten every frame. The same findings appear as notes under their rows
(while the costs lens is on) and in **Doctor ▸ Performance**.

Two of them the plugin fixes for you, and both are ordinary sheet edits you can undo:

- **Remember it once** turns `get_node("UI/Bar")` into a variable resolved at ready time. The row
  keeps reading exactly the way it read; only the emitted line changes.
- **Re-check every 0.2 s** adds the *Every X Seconds* condition to a per-frame scan - a row you could
  have added yourself, where you would have added it.

The confirm shows the line now and the line after, so what you approve is what happens. Safe fixes
apply together as one undo step; the ones that change *when* something happens stay one at a time,
with the reason they are not in the batch written beside them. And the loop closes: after the next
profiled run, a fixed row wears its receipt - `Fixed: 2.40 -> 0.30 ms a fire` - or says the fix did
not help, just as plainly, with **Put it back** next to it.

---

## 6b. When It Breaks On Somebody Else's Machine

The error strip above catches script errors while *you* are running the game. Players are not in the
editor. One trigger closes that gap: **On Something Went Wrong**, which hands your rows a `report`
saying what failed and where, in a shipped build as well as in the editor.

```
On something went wrong (report)
    Game   → Save text report to "user://last_error.txt"
    HUD    → Show ErrorToast for 4 s
```

A sheet carrying that trigger declares the signal, arms a logger with the engine in `_ready`, and
hears about each failing line once per run - so a row that fails every tick cannot drown the handler
it feeds. A sheet without the trigger emits not one line of any of it. The Doctor asks about it once
per project when nothing in the game handles it, and **Never ask again** is remembered in the
project, because a game that swallows its own errors on purpose is a decision rather than an
oversight.

---

## 6c. Before You Ship - The Ship It Audit

Every other section of **Tools ▸ Project Doctor…** asks whether a sheet is right. **Ship It** asks a
different question: can this project be handed to somebody else? It reports seven things nobody is
looking at on the day the game is finally finished.

| What it says | Why it stops a release |
| --- | --- |
| **Nothing to build from** | there is no export preset, so there is no release to make |
| **A console line a player would see** | a script writes to the console where an exported release build still runs it |
| **It still looks like a new project** | the game has no name of its own, or still wears the engine's icon, so the taskbar shows Godot's logo |
| **A language that is short** | a translation catalog is missing keys the game asks for, so a player reads the raw key |
| **The frame it has to fit in** | the last measured run does not fit the 16.7 ms a 60 fps frame has, named as a share of it - *"36% of the 16.7 ms a 60 fps frame has"* |
| **A file name in other capitals** | a path says `res://art/hero.png` and the file is `res://Art/Hero.png`, which works in the editor on Windows and in no exported game |
| **What gets saved** | a page, not a warning: the values a save slot of this game actually holds, so "does my save keep the coins" is read rather than guessed |

Three of them do more than tell you.

**The console line has a one-click answer, and it is a word that already ships.** *Only log in debug
builds* swaps the sheet's plain Log rows for **Log (Debug Builds Only)** in one undoable edit, keeping
the message and the stream you typed. The line then compiles to `if OS.is_debug_build(): print(…)`
and is skipped entirely in a release build. The receipt is shown before anything is touched:

```
print("hit")   ->   if OS.is_debug_build(): print("hit")
```

A line you already guarded yourself - in either spelling, or commented out - is not accused. A check
that cries wolf gets switched off, so the passing cases were the ones worth getting right.

**A short catalog comes back as a file.** Forty missing keys is a job, not a sentence, so *Write the
missing keys out* writes a ready-to-fill translation CSV into the user directory - one row per key,
one column per catalog - instead of listing them in a report line. It is byte-deterministic, and a
project whose catalogs answer everything writes no file at all.

**A file name is put right where it is written.** *Use the real name* on a `ship-file-names` finding
changes only the capitals of that path, in that file. The old version of a script or a sheet is in Sheet Backups, and a project setting
is one Ctrl+Z. The check reads scripts, event sheets, scenes, resources, shaders, `project.godot` and
import settings. A line in a scene that also carries a `uid://` Godot knows is left alone, because the
file is found through that. It cannot see a path put together from pieces, such as `"res://art/" + name`, nor one
that starts in a table (CSV, JSON), a C# script or a binary scene (`.scn`, `.res`).

Two lists here obey the band scale law: a save page naming five values says three of them and counts
the rest, and a file with several console lines names the first and counts the rest. A hundred names
is not a report.

## 6d. The Doctor's Front Page Is A Triage Inbox

The audit grew sections faster than it grew a way to read them, so it opens on a page rather than a
list: worst first, then a fixed order inside each severity, with the sections themselves ordered by
the worst thing in them. Two audits of an unchanged project read exactly the same, which is the only
reason the **new** mark can be trusted.

The summary line is one sentence and says both halves:

```
Project Doctor: 2 error(s), 2 warning(s), 1 note(s). 5 new since you last looked.
```

Read it and the second half goes away, because a finding's identity is the finding itself - its
check, its file and its subject - not where it sits on the page. A finding that moved is not new. A
finding whose wording changed is not new. The same warning about a **different** file is.

### Telling it which folders your project is

The Doctor has never walked `addons/`: a plugin's code is not your game, and a finding you are not
going to fix is noise. Most projects hold a second kind of that code - a test tree, a folder of
build scripts, a folder of samples imported from somewhere else. Name those folders and the audit
stops walking them:

```
Project Settings ▸ EventSheets ▸ Doctor ▸ Skipped Folders

eventsheets/doctor/skipped_folders = ["tests", "tools"]
```

Entries are folder **names**, matched at any depth, the same way `addons` always has been - so
`tests` covers `res://tests/` and `res://demo/tests/` alike. A leading `res://` and a trailing slash
are trimmed if you write them. The list is **empty by default**: a project that sets nothing is
audited exactly as it was before the setting existed.

This is a real trade rather than a display filter. Those files stop being read at all, so the
findings about them go, and so does anything the audit could only have learned by reading them - a
pack used only from a folder you skipped now looks unused. What you get back is time: opening
scripts as sheets is most of what an audit costs, so a project whose own code is the minority of its
files gets the seconds back along with the quiet.

One thing stays in wherever it lives: an event sheet saved as a `.tres`. Those reach the audit
through the same project-wide sheet listing that **Find in Project** reads, which a Doctor setting
has no business narrowing, and what they carry is an error rather than a note - a committed
generated script that no longer matches the sheet it came from.

---

## 7. Author Your Own Behavior and ACEs

No JSON, no boilerplate. Every bundled behaviour pack is a single `.gd` file that compiles with
**zero GDScript blocks** - you can author yours the same way. Start from **Sheet ▸ New
behaviour…** (it makes a ready-to-edit one), and **`@ace_expose_all`** exposes a whole script's
public API as ACEs at once. Full walkthrough: [GUIDE-MAKE-A-BEHAVIOUR-WITHOUT-CODE.md](GUIDE-MAKE-A-BEHAVIOUR-WITHOUT-CODE.md).
Two routes:

- **A behavior pack:** build the logic as an event sheet, then **Export Addon…** publishes it
  through the same pipeline the bundled packs use - the exported `.gd` IS the pack (editable
  sheet and runtime script in one), its vocabulary lives in every picker.
- **Custom ACEs from a script:** drop a `.gd` into `res://eventsheet_addons/`. Its `class_name`
  becomes the provider; methods/exported vars become Actions/Conditions/Expressions; annotated
  signals become Triggers. One `@ace_param(id, default: 1.0, options: low=Slow|high=Fast, hint: comparison)`
  shapes a parameter field: what the row shows the moment it is dropped, a dropdown whose labels read
  as English while the key is what gets inserted, and `hint: comparison` for the whole labeled
  operator dropdown in one word. (`@ace_param_options` / `@ace_param_autocomplete` / `@ace_param_hint`
  remain as the single-purpose spellings.) It registers project-wide automatically.

Prefer to see the vocabulary before committing to it? **Sheet ▸ Custom Actions…** lists everything a
script gives sheets as plain sentences, lets you untick what sheets should not see and change how a
function reads, and writes those choices back into the file as `# @ace_*` comments (after a backup).

---

## 8. Helper ACEs That Save a Code Drop

The picker has a row for most things you'd otherwise hand-write. A few that come up constantly:

- **HUD text** - `Set Text (formatted)` writes `"Score: %d  Lives: %d" % [score, lives]` to any
  Label / RichTextLabel in one row (no GDScript block).
- **Hit flashes & fades** - the **Color** category composes: `Lerp Color`, `Lighten` / `Darken`,
  `Color With Alpha`, `Color From HSV`. Feed the result straight into `Set Color Tint` (modulate).
- **Spawning** - `Instantiate Scene (Full)` instances a scene and sets position + rotation + an optional
  group tag in one action; `Instantiate Scene At` when you only need a position.
- **Timing without a Timer node** - `Call After Delay` / `Tween Callback` fire a method after N
  seconds without suspending the event; `Wait` (await) when you *do* want to suspend it.
- **Scene-tree queries** - `Get Parent`, `Find Child`, `Has Node`, `Get Child Count`, plus node
  **Groups** (Add / Is In / Call Method On Group) - no `get_node(...)` boilerplate.
- **Signals at runtime** - `Connect` / `Disconnect` / `Emit Signal On` / `Signal Is Connected`,
  without a `_ready` block.

Everything compiles to the exact one-liner you'd type by hand, so it stays a searchable, editable
row instead of a raw block.

---

## 9. Coordinating Many Nodes - With Node, Groups and Aggregates

A boss enrages: flash it, then sound the retreat if the wave it commands is nearly dead. One event,
three Godot idioms - react to a **signal**, scope to a **node**, query a **group** with no loop.

**Setup:** enemies are nodes in the `"enemies"` group (each with a `health`); a `Boss` node with an
`enraged` signal; a HUD `Label` at `$HUD/Label`.

1. **React to the signal, don't poll.** Event → trigger **On Signal** `enraged`, source `Boss`. The
   compiler wires the `_ready` connection for you - no per-frame check.
2. **Scope the boss's actions once.** Right-click the event → **Scope Actions To Node… → `$Boss`**. A
   `With node  $Boss` chip appears in the condition lane. Add **Play Animation** `"roar"` and **Set
   Color Tint** red - you set the target *once*, not on every action. (Need one action on a *different*
   node? Give just that action an explicit **On node** - it wins over the scope.)
3. **Show the wave's average HP** (no loop): a HUD event → **Set Text (formatted)** on `$HUD/Label`,
   value `"Avg HP: %d"` with the **Average In Group** expression (`"enemies"`, `health`) as the arg.
4. **Broadcast a retreat** when the weakest is nearly dead: a sub-event → condition **Lowest In Group**
   `"enemies"` `health` `< 10` → action **Call Method On Group** `"enemies"` → `retreat`.

Compiles to plain, readable GDScript - exactly what you'd hand-write:

```gdscript
func _ready() -> void:
    get_node("Boss").enraged.connect(_on_boss_enraged)

func _on_boss_enraged() -> void:
    $Boss.play(&"roar")            # both lines scoped by "With node $Boss"
    $Boss.modulate = Color.RED
    $HUD/Label.text = "Avg HP: %d" % [get_tree().get_nodes_in_group("enemies").reduce(func(__acc, __n): return __acc + __n.health, 0.0) / maxf(float(get_tree().get_nodes_in_group("enemies").size()), 1.0)]
    if get_tree().get_nodes_in_group("enemies").reduce(func(__acc, __n): return min(__acc, __n.health), INF) < 10:
        get_tree().call_group("enemies", "retreat")
```

No god-object reaching out every frame, no manual node lists - a signal handler, a scoped target, and
two group queries, all as editable rows.

---

## 10. Building the Godot Way - A Steering Tour

The plugin actively *nudges* a Construct user toward Godot idioms (signals over polling, small
scenes-as-components, the Inspector, one source of truth) - always as suggestions with the old path one
click away. This tour builds a tiny coin game using each nudge. The biggest shift from C3 is *reacting*
instead of *polling*: rather than checking a condition every tick (a per-frame `for`/overlap scan), you
connect to a signal that fires only when the thing actually happens - fewer wasted checks, and the intent
reads straight off the event row.

**1. A coin is a behavior component, not a god-sheet.** **Menu ▸ Sheet ▸ New…**, then **Behavior Component (signal-driven)**.
You get a `PickupBehavior` you attach as a *child* of each Coin's `Area2D` (the Godot answer to a C3
behavior). It *reacts* to the host's `body_entered` signal - no per-frame overlap check - and *emits*
`collected`; `value` is an exported knob you tune per coin in the Inspector. It compiles to:

<!-- no-figure -->
```gdscript
extends Node
class_name PickupBehavior

@export var value: int = 1
signal collected(by: Node, amount: int)
var host: Area2D = null

func _ready() -> void:
    host = get_parent() as Area2D
    if host != null:
        host.body_entered.connect(func(body: Node) -> void:
            collected.emit(body, value)
            host.queue_free())
```

**2. The score lives in one place - an autoload.** Don't declare `score` in five sheets. **Menu ▸ Sheet ▸ New…**, then
**Game State (Autoload)**, add `score`, register it (Project > Project Settings > Globals > Autoload). If you *do* sprinkle it
around, keep an eye on it yourself: the **Project Doctor** notes a global declared in more than one `.tres` sheet,
and it does not look for this in `.gd` scripts, which is what a new sheet is.

**3. Internal state vs designer knobs.** When you add a variable, the **"Show in the Inspector"**
tick is *off* by default - so an internal `_combo_count` stays a private `var`,
and you tick the box only for values a designer should tune. Your Inspector stays a clean panel of real
knobs, not an everything-bucket.

**4. React, and reference by name.** On a Game sheet: trigger **On Signal** `collected` (source: a coin)
→ `GameState.score += amount`. Update the HUD without a brittle path: in the scene tree mark the deep
`ScoreLabel` **Access as Unique Name**, then write `%ScoreLabel` - type `%` in a ƒx field and it
autocompletes; typo it and it warns amber. And when you reach for a polling condition like *Overlaps
Body*, the picker tips you toward **On Body Entered** and lands "overlap" + Enter on the reactive
trigger by default.

**5. React to coins *appearing*, don't poll.** Spawning coins at runtime? Instead of checking
`IsInsideTree` every frame, use **On Child Added** (source: the coins container) to act the
moment a coin is added.

**6. Stay composed.** If a sheet starts reaching into a dozen different nodes, the Doctor's *fan-out*
advisory suggests splitting into per-node behaviors or naming it a coordinator - flagged by **node
count, never row count** (a long, focused state machine on one host is fine).

Every step has an escape hatch: the polling condition, the global, the deep `$path`, the one big sheet
all still compile and work. The plugin just makes the Godot way the *easy default*.

---

## 11. Auto-Attack with Game Feel - Picking, Line of Sight and the Juice Pack

A top-down shooter that auto-fires at the closest enemy it can actually *see*, and makes every hit land:
the screen kicks, the kill drops into slow motion, and the player squashes on recoil. Every piece here
shipped together - the **Nearest** picking expressions, the **Line of Sight** pack's occlusion-correct
target, and the **Juice** behavior (whose camera effects auto-find the active camera, so nothing is wired).

**Setup:** enemies are `Area2D`s in the `"enemies"` group (each with a **Health** behavior); the player
has a **Line of Sight** and a **Juice** behavior attached as children.

1. **Target only what you can see.** On a 0.2s Timer → set a local `target` = **Nearest Visible In Group**
   `"enemies"`. The LoS pack scans the group and range/cone/raycasts each candidate, so a closer enemy
   *behind a wall* is skipped in favour of a visible farther one - exactly what auto-attack AI wants. (No
   LoS behavior? Compose it: **Nearest Node In Group** then a **Has Line Of Sight To** condition on it.)
2. **Fire at it.** Sub-event `if target != null` → spawn a bullet toward `target.global_position`.
3. **Kick the screen on each hit.** On the bullet's **On Body Entered** → **Shake** `0.3`. Trauma *stacks*,
   so a burst of hits builds a bigger shake, then decays on its own.
4. **Slow-mo the kill.** On the enemy Health's **On Death** → **Slowmo** `target_scale 0.15`, `hold 0.12`,
   clock **realtime** - a 120 ms hit-stop that makes the kill land. The fade curves are tuned once in the
   Inspector, not per call.
5. **Squash the player on recoil.** On fire → **Spring Squash** `-0.2` (a quick wide squash that springs
   back bouncily), or **Squash & Stretch** `-0.2, 0.15` for the tween version.
6. **Punch in on the boss.** When the boss spawns → **Zoom To Position** `boss.global_position, 130, 0.4`
   to frame it; pull back with **Zoom By Percent** `100, 0.3` when it dies.

It compiles to plain, readable GDScript - the pick is a one-line `reduce`, the camera is found for you:

```gdscript
func _on_attack_timer_timeout() -> void:
    var target = $LOSBehavior.nearest_visible_in_group("enemies")
    if target != null:
        _fire_at(target.global_position)
        $JuiceBehavior.spring_squash(-0.2)          # recoil

func _on_bullet_body_entered(body: Node) -> void:
    $JuiceBehavior.shake(0.3)                        # screen kick (stacks + decays)
    body.take_damage(10.0)

func _on_enemy_died() -> void:
    $JuiceBehavior.slowmo(0.15, 0.12, "realtime")   # 120 ms hit-stop
```

No per-frame target scan, no camera wiring, no hand-rolled tweens - a loop-free pick, an auto-found
camera, and a handful of fire-and-forget juice calls. Want it bouncier or snappier? Every feel knob
(shake decay, slowmo curves, squash stiffness) lives in the Inspector.

---

## 12. Crowds Without the Hitch - Frame-Spreading

A wave of 800 enemies all recomputing their AI on one frame, a big level streaming in, a navmesh baking -
do it all in a single frame and the game **stutters**. The fix is to spread the work across frames within a
per-frame **budget**. Three tools, easiest first; pick by how heavy the work is. (Not sure a loop needs it?
**Tools ▸ Project Doctor…** flags a heavy For Each running every frame that isn't capped or budgeted.)

**The easy path - the Time Slicer pack (no loop, no `await`).** Attach **Time Slicer** as a child (or make
it an autoload for one global slicer, through a small scene: see the [Time Slicer Setup](Addons/Time-Slicer.md#setup)). It owns a queue and drains it within a per-frame budget:

1. **Enqueue** the work in one event - **Enqueue Group** `"enemies"` (every node in a group), **Enqueue
   Items** (an array), or **Enqueue Item** (one).
2. **React** to **On Process Item(item)** in another event and do the per-item work - like reacting to a
   signal. The slicer hands you items only as fast as the budget allows.
3. **On Drained** fires the frame the queue empties.

Tune `frame_budget_ms` / `max_items_per_frame` / `mode` (ms, count, or both) in the Inspector. An 800-item
queue self-spreads across as many frames as the budget needs, no hitch - the right tool for ~90% of cases.

```gdscript
# Enqueue once, then react per item - the slicer paces it to the budget:
func _ready() -> void:
    $TimeSlicer.enqueue_group("enemies")

func _on_time_slicer_process_item(item) -> void:
    item.recalculate_ai()        # runs for only as many enemies as fit this frame's budget
```

**The one-liner - Budgeted For Each.** Already have a **For Each** loop? Don't attach anything - on the
loop's pick filter set **frame_spread_count** (items/frame) and/or **frame_spread_budget_ms** (a wall-clock
fence) in the Inspector. The loop then does a slice each frame and resumes on the next, over a snapshot
taken once per pass, skipping anything freed mid-pass. Drive it from **On Process** (that's what re-enters
the loop each frame to continue the pass):

```gdscript
# A For Each over "enemies" with frame_spread_count = 50 compiles to a self-pacing loop -
# ~50 per frame, resuming next frame (the cursor + snapshot persist as members):
while __loop_cursor < __loop_items.size():
    if __done > 0 and __done >= 50:
        break
    var enemy = __loop_items[__loop_cursor]
    __loop_cursor += 1
    __done += 1
    ...                          # your loop body
```

**Too heavy even to spread - Run In Background.** When the work is pure CPU crunching (procedural
generation, a pathfinding bake), spreading still blocks the main thread each frame. **Run In Background**
hands a **pure** function to a worker thread; **On Done(result)** fires on the main thread when it finishes:

```gdscript
# On Ready: kick off the bake off-thread
run_in_background(_bake_navmesh.bind(grid))   # _bake_navmesh touches NO nodes - data in, data out

# On Done(result): apply it on the main thread (safe to touch the scene here)
$NavRegion.navigation_polygon = result
```

> The background callable must be **pure** - no scene-tree / node access, since it runs off the main
> thread. Compute off-thread, then apply the result in the On Done handler.

**Which one?**

| The work | Reach for |
| --- | --- |
| Touch many nodes, spread over frames | **Time Slicer**, or tick a **Budgeted For Each** |
| An existing For Each that hitches | **Budgeted For Each** (one Inspector tick) |
| Pure number-crunching, no nodes | **Run In Background** |
| A hand-rolled loop, want raw control | **Begin Frame Budget** + **Await If Over Budget** (advanced) |

---

## 13. The Game-Feel Toolkit - Hit-Stop, Screenshake, Squash and Punch-Zoom

*Game feel* is the difference between a hit that registers and one that *lands*. The **Juice** behavior packs
the whole toolkit into fire-and-forget actions: attach it as a child (its camera effects **auto-find the
active camera**, so nothing is wired) and tune every knob - decay, fade curves, spring stiffness - in the
Inspector. Nothing here needs scheduling or cleanup: the shake decays, the slow-mo eases back, the squash
springs home on its own.

**Hit-stop / slow motion.** *Slowmo* `target_scale, hold, clock` drops `Engine.time_scale` to `target_scale`
for `hold` seconds, then eases back (fade curves are Inspector knobs; it emits *On Slowmo Finished*). Set
`clock` to **realtime** so the hold isn't itself slowed - that's true hit-stop:

```gdscript
$JuiceBehavior.slowmo(0.05, 0.08, "realtime")   # an 80 ms freeze on a big hit
```

**Screenshake (trauma-based).** *Shake* `amount` (0-1) adds **trauma**; the shake is trauma-*squared* (small
= subtle, big = violent), **decays on its own**, and **stacks** - a burst of hits builds a bigger shake. Fire
it on every hit and forget it:

```gdscript
$JuiceBehavior.shake(0.4)
```

**Squash & stretch.** Two flavours, both volume-preserving (negative = squash wide for a landing, positive =
stretch tall for a jump): *Squash & Stretch* `amount, duration` is a tween; *Spring Squash* `amount` uses a
real spring (the stiffness/damping knobs) - bouncier and more organic.

```gdscript
$JuiceBehavior.squash_and_stretch(-0.3, 0.2)   # land: a quick wide squash
$JuiceBehavior.spring_squash(0.25)             # jump: a bouncy stretch
```

**Punch-zoom.** *Zoom To Position* `pos, zoom%, duration` glides the camera so a world point becomes screen
centre; *Zoom By Percent* `%, duration` is relative (100 = no change); *Zoom Toward Point* pins a point under
the same screen spot (map-zoom style).

```gdscript
$JuiceBehavior.zoom_to_position(boss.global_position, 130, 0.4)   # frame the boss…
$JuiceBehavior.zoom_by_percent(100, 0.3)                          # …then pull back
```

**Layer them.** A satisfying impact is all of these at once, each one fire-and-forget - the only thing you
tune is *feel*:

```gdscript
func _on_big_hit() -> void:
    $JuiceBehavior.shake(0.5)
    $JuiceBehavior.slowmo(0.05, 0.08, "realtime")
    $JuiceBehavior.spring_squash(0.3)
```

---

## 14. Designer Knobs - First-Class Variables and Inspector Drawers

Turn a variable into a tunable knob your designers see in the Inspector, with a **live widget** for
its type - no custom editor code.

1. Add a **Variable** (e.g. `aim_dir : Vector2`). In the window, tick **"Show in the Inspector"**
   (`@export`) - an **@export badge** appears on the row.
2. Turn on **Advanced** and pick a **Look** for the type: a Vector2 can be a **Direction dial** (its
   reach, e.g. `150`, is the **Range** row), a Color a **Swatch row**, an
   `int`/`float` a **Progress bar** (its ends are the **Range** row), a Texture2D a **Texture preview**,
   a Curve a **Curve preview**. Hover the row afterwards for a preview of it in the Inspector.
3. Organize many knobs with the **Group** row, and **Subgroup** behind its **More…** (`@export_group` /
   `@export_subgroup`) - they show a **"Group › Subgroup"** chip on the row and nest in the Inspector.
4. Select the node and the Inspector shows the rich, grouped drawers; press Play and the game reads
   from those same designer-tweaked values. The **Inspector Playground** showcase
   (`demo/showcase/inspector_playground/inspector_playground.tscn`) demonstrates five of the eight drawers at once - the curve editor, progress bar, swatch row, texture preview and vector dial.

Without the editor plugin (or in an exported game) each property is just a plain field - the parity
covenant is untouched. New here? The window starts simple, and **Advanced** opens by itself only when the variable you edit
already uses something behind it; first run also offers a **Simple Mode**.

---

## 15. Reuse and Scale - Extract-to-Function and Families

Two ways to stop repeating yourself.

- **Extract-to-Function.** Select a run of actions you keep re-typing → **Extract to Function…** →
  name it. The selection becomes one named, reusable **ƒ function** you can call anywhere; the original
  rows are replaced by the call. It's the "create an abstraction" gesture - a named function, not a copy.
- **Families.** When the same logic should run across *many* objects, set **Sheet Type → Family**:
  the sheet's events iterate over a whole **family** of nodes (family-scoped), so one sheet drives the
  group. The **Family Arena** showcase (`demo/showcase/family_arena/family_arena.tscn`) shows it end to end.

### 15a. Reshaping what you already wrote - Refactor

Creating structure was always fast; changing it was not. **Refactor ▸** on any row's right-click menu
holds the gestures that go the other way. Each one produces ordinary condition and action rows and
lands as **one undo step**, so a refactor is something you try, look at, and undo.

![The row menu's Refactor submenu on a real sheet: Wrap in Condition, a greyed-out Unwrap Event, and Duplicate as Variant](images/refactor-row-menu.png)

- **Wrap in Condition…** takes the run of actions you have selected (or all of the event's actions if
  you select none), opens the ACE picker, and moves them inside a fresh sub-event guarded by the
  condition you pick. Before: three unguarded actions under *On Process*. After: *On Process* with
  no actions of its own and one child, *Player is moving*, holding all three.
  The picker lists triggers as well as conditions, because an ordinary sub-event may have one -
  but a wrap may not, and picking a trigger here is refused in one line. A trigger says when an
  event *starts*; it does not decide whether these actions run, so a trigger-headed guard would show
  you a guarded row and emit unguarded code.
- **Unwrap Event** is the inverse: a sub-event's rows are lifted into the event above it and the
  empty shell is dropped. A guard added by reflex is removable by reflex. A guard that was carrying
  something of its own - it is turned off, or it is scoped with **With node** - keeps that: its
  actions travel in a row that is still off, or still pointed at that node, rather than quietly
  joining the parent and changing what your game does.
- **Inline This Call** (on a **Call** row's own right-click menu, beside *Extract All Actions to
  Function…*) replaces the call with the function's own rows.
- **Inline Everywhere and Remove** (on a function's **Define** row) does that at every call site and then
  deletes the function, so one published too early can be un-published without leaving broken calls.
- **Duplicate as Variant…** copies the selection with names swapped.

**What it refuses, and why.** A guard runs *after* the actions above it, so **Wrap** only takes the
**last** run of actions; a gapped or mid-block selection would silently reorder your program, and is
refused with that reason instead. **Unwrap** refuses on a top-level row (there is nothing above it to
lift into), on a **For Each** sub-event (its rows would run once instead of per item), and on one
whose **Else** sits below it. **Inline** refuses a function whose body is not a plain run of actions, and
a call passing an expression such as `speed * 2` rather than a plain name. Every refusal appears as
the disabled item's tooltip, so you read it before you click.

Use cases:

1. **Add a difficulty guard to rows you already wrote.** Select the actions, Wrap in Condition…,
   pick *Is Hard Mode*. No retyping, and undo puts it back.
2. **Split a grown tick event into per-state branches.** Wrap the trailing run behind
   *State is "chasing"*, then wrap the next run behind the next state.
3. **Add the null or alive guard exactly where it crashed.** Wrap the offending actions behind
   *Health > 0* on the rows the stack trace named.
4. **Take a guard back off.** A debug-only `if` you no longer need: Unwrap Event, and the rows return
   to the parent in the same order.
5. **Undo a premature abstraction.** You extracted a function, then found the shape was wrong. Inline
   Everywhere and Remove folds it back and the sheet reads as it did before extraction.
6. **Make one caller differ.** Inline This Call at that one site, edit the rows there, and the other
   callers stay on the function.
7. **Flatten helper functions before Export Addon Pack**, so the pack ships a flat, readable body.
8. **Read a stranger's sheet.** Inline once to see what a function actually does, then undo.
9. **Un-publish a function** without hunting down its call rows first.
10. **Recover from the extract refusal.** Extract-to-Function refuses when a captured local is not
    visible; wrap the run behind a condition instead and keep the shape you wanted.

### 15b. The second of everything - Duplicate as Variant…

Player 2, the second weapon, the third upgrade tier: the same rows with one object and one name
swapped. That used to be two gestures (**Duplicate**, then **Replace Object References…**). Select
the rows, right-click ▸ **Refactor ▸ Duplicate as Variant…**, and the dialog does both in one undo
step: one *find X, replace with Y* field per object reference and per variable the rows use, a live
preview of the rows it will produce, and an **Again with…** button that keeps the form open so the
third and fourth variant are one edit each.

![The Duplicate as Variant window: a find-and-replace field per object and variable, and a live preview of the rows it will produce, with Create Variant, Close and Again with…](images/duplicate-as-variant.png)

Object references are rewritten token-safely (`$Player` never touches `$PlayerSpawner`). A variable
name this sheet already has is **reused**; one it lacks is **created**. The sentence beside each
field says which, before you commit.

Use cases:

11. **Players 2, 3 and 4** from the player 1 block, one click each.
12. **Enemy variants** differing by scene, speed and sound.
13. **Per-level or per-difficulty copies** of one rules block.
14. **The same UI block wired to a second panel.**
15. **A/B experiment variants** kept side by side and disabled alternately.

### 15c. Snippets with blanks

Snippets already cross projects and chat clients as text (**More ▸ Save Selection as Snippet…**,
then **Insert Snippet…**). They are literal, so every reuse used to be insert-then-fix-the-values.
Write `{{blank:Label}}` into any parameter value before saving (or `{{blank:Label|default}}` to
demonstrate a default), and **Insert Snippet…** shows a small fill-in form instead: one field per
label, filled once. What lands on the sheet is plain rows with your answers substituted, with no
placeholder left behind anywhere. A snippet without blanks inserts exactly as it always did.

![Insert Snippet's fill-in form for a snippet with three blanks, each seeded with the author's default](images/snippet-blanks.png)

One label can stand for a value used on five rows: every occurrence is filled from the one field.
A blank left empty is refused by name, because a placeholder that reached the sheet would be a row
that does not run.

Use cases:

16. **Any idiom you retype more than twice** that never earns a published function.
17. **Onboarding**, by shipping your project's house patterns so a newcomer cannot get the shape wrong.
18. **Jam speed**, with a personal library of pickup, door, checkpoint and menu blocks.
19. **Tutorials**, where a snippet with labelled blanks is a runnable teaching example.
20. **Team standards**, since the text form already crosses projects and chat clients unchanged.

---

## 16. Tips and Common Mistakes

- **Naming a variable after a host member.** Calling a variable `position` on a `Node2D` sheet
  shadows the node's own `position` - the generated script won't load. The **variable dialog now
  warns + blocks** this as you type, and **Rename Everywhere…** fixes existing references safely.
- **A ƒx expression that doesn't compile.** You'll see the red row marker (recipe 6). The ƒx field
  also has live validation + autocomplete as you type.
- **"What can I even write here?"** Type `self` in the ƒx field (or press its ƒx button) and the
  Expressions dictionary opens scoped to the **Self section** - your variables, your object's
  common properties under both spellings (`X · position.x`), your value-returning functions, and
  your attached behaviours as `$PackName.knob` chains. Double-click to insert; everything it
  inserts is plain GDScript, so the section is also how you learn what to type by hand.
- **"It compiled but nothing happens."** Check the script is actually **attached** to the node
  (Tools ▸ Attach to Selected Node) and the sheet's **Works on** class (Sheet Type) matches the node type.
- **Editing the `.gd` in Godot's script editor.** Go ahead - a sheet *is* its `.gd`, so your edits
  round-trip back to events (function bodies, `if/else`, loops, and `match` all de-code into rows);
  re-open it as a sheet to keep editing visually. (Only the *output* of a legacy `.tres`-sourced sheet
  is overwritten on recompile - there, edit the sheet, not the output. For verbatim code that should
  stay untouched, a **GDScript block** row is still emitted as-is and round-trips.)
- **Run In Background needs a pure callable.** No scene-tree or node access inside it - it runs off
  the main thread. Compute off-thread, then apply the result in the On Done handler (main thread).
- **A Budgeted For Each only advances when re-entered.** Drive it from **On Process** - that's what
  resumes the pass each frame. It works over a snapshot taken once per pass and skips anything freed
  mid-pass.
- **Event Trace rides the Live Values stream.** If the cyan fire markers never appear, turn on
  Tools ▸ Live Values too.
- **For true hit-stop, set the Slowmo clock to realtime.** Otherwise the hold duration is itself
  slowed by the time scale.
- **Don't wire the Juice camera.** Its camera effects auto-find the active camera; attach the
  behavior and call the actions.
- **A long sheet is not automatically a bad sheet.** The Project Doctor's fan-out advisory flags by
  **node count, never row count** - a long, focused state machine on one host is fine.

---

More vocabulary in the generated [EVENTSHEETS-VOCABULARY.md](../EVENTSHEETS-VOCABULARY.md); the
honest pros/cons + scope are in the [README](../README.md).
