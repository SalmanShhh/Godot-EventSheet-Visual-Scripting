# Godot EventSheets

**Visual event sheets for Godot 4 that compile to plain, readable GDScript.**

The point is **speed-to-game**: whether you've never written code, want logic to pour out faster, or you're mid-jam - events get you from idea to *playing it* in minutes, and keep up when the project balloons to thousands of events.

> [!NOTE]
> **Early.** Every feature ships with tests (over 1,400 test files gated in CI, byte-exact round-trip gates, performance-parity contracts), but the project hasn't yet earned real-world mileage and may see sweeping changes between releases. Pin a release tag and report what you hit - issues are read and acted on.

Godot EventSheets (engine codename *EventForge*, the prefix on internal class names) brings the C3 event-sheet workflow into the Godot editor: a fast visual editor where events read like sentences, and a compiler that turns every sheet into **typed, idiomatic GDScript** - no runtime interpreter, no plugin dependency in your exported game, and **zero performance difference from hand-written code** (a tested contract).

<picture>
  <source media="(prefers-color-scheme: light)" srcset="docs/previews/editor-hero-light.png">
  <img alt="The EventSheet workspace inside the Godot editor at a comfortable zoom: a small player.gd opened as a sheet, with its two variables, speed and health, above five short numbered events - print Spawned on ready; on each physics tick stop, take a velocity while the right action is held, and Move And Slide; and subtract 10 health when an enemy body enters the hitbox - the Scene dock on the left and the Inspector on the right showing its two exported variables." src="docs/previews/editor-hero.png">
</picture>

It is a real Godot workspace, beside 2D / 3D / Script, and it opens an ordinary `.gd` as events: the sheet above *is* the small `player.gd` in `demo/readme_example/`. Behaviours attach as child nodes and expose their knobs in the Inspector like any other node.

## What it compiles to

A sheet isn't interpreted - it **compiles to a plain `.gd` script** you attach and ship. Rows like:

- **On ready** → *Print* `"Spawned"`
- **On physics process** → *Set velocity* `Vector2.ZERO`, then *Keyboard* `"ui_right"` *is down* → *Set velocity* `Vector2(speed, 0)`, then *Move and slide*
- **Hitbox** · **On body entered** *(body)* · *body in* `"enemy"` → *Subtract* `10` *from health*

become exactly this - typed GDScript with zero references to the plugin:

```gdscript
extends CharacterBody2D

@export var speed: float = 200.0
@export var health: int = 100

func _ready() -> void:
	print("Spawned")

func _physics_process(_delta: float) -> void:
	velocity = Vector2.ZERO
	if Input.is_action_pressed(&"ui_right"):
		velocity = Vector2(speed, 0)
	move_and_slide()

func _on_hitbox_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemy"):
		health -= 10
```

The hit is wired in the scene, not in code: `player.tscn` has an `Area2D` child named `Hitbox` whose `body_entered` signal is connected to `_on_hitbox_body_entered`, so the sheet reads it as a real *On body entered* trigger on the `Hitbox`. The script does not have to sit on the scene's first node for that. The example lives in `demo/readme_example/`.

Delete the plugin and this script still runs. The reverse works too: **open *any* `.gd` as a sheet** - the round-trip is lossless and byte-identical, so you edit visually or in Godot's script editor with the two in sync. Measured with the project's own verify command over 2,382 of this repo's sheet and script files (the deliberately broken test fixtures left out), every one reopens and re-saves byte-for-byte with no answer owed; of the 436,347 rows drawn when this repository's 1,857 scripts (its showcases, behaviour packs, tools and plugin scripts) are opened, none is plain code, and no function is drawn as a card holding its code (measured by `tests/code_rows_test.gd`, which fails and names the file and line of any row or function left as code); anything the vocabulary cannot match stays an honest, editable row rather than being reformatted behind your back.

**View > GDScript Panel (toggle)** puts the compiled output beside the sheet, refreshed live as you edit:

<picture>
  <source media="(prefers-color-scheme: light)" srcset="docs/previews/editor-generated-code-light.png">
  <img alt="The same player sheet with the Generated GDScript panel open beside it in the Godot editor: the five event rows on the left, the typed GDScript they compile to on the right - extends CharacterBody2D, two @export vars, _ready, _physics_process and _on_hitbox_body_entered - captioned as read-only and refreshed live as you edit." src="docs/previews/editor-generated-code.png">
</picture>

## Quick start

1. Copy `addons/eventforge/`, `addons/eventsheet/` and `addons/eventsheet_library/` into your Godot **4.7+** project (4.7 is the oldest version tested; the test suite also runs on **4.8 stable**, and does not pass on 4.6). The library holds the 141 behavior packs in a folder Godot never imports (it carries a `.gdignore`), so none of them reach the picker or your exported game until you add one: the Behaviour library (**Sheet > Behaviour library**) and Godot's own **Create Node** window add the ones you pick to `eventsheet_addons/`. A few built-in rows (a free-spot spawn, a retire that works whether the Object Pool is an autoload or a child node of a scene, a bus mix) call a small script of their own; the plugin carries those too and copies one into `eventsheet_addons/` the moment you apply a row that needs it. Removal is clean - see [uninstall](docs/GUIDE-UNINSTALL.md).
2. **Project Settings → Plugins** → enable **Godot EventSheets**.
3. Open the **EventSheet** tab in the main editor strip (next to 2D/3D/Script). The first time, it asks three short questions, one a page: how you make games, what you are making, and what to start with.
4. **Menu > Sheet > New…**, then pick **Platformer Starter**. The note at the top of the sheet says what the scene needs: a CharacterBody2D with a CollisionShape2D and a Sprite2D (give it a picture), and a floor under it. Make those, save the sheet, attach it to the CharacterBody2D and Run. Then add events (live search also understands other editors' words like *"every tick"*).

Everything else is in the **[documentation index](docs/README.md)** and inside the editor (**Menu > Manual**, or F1 on anything selected) - including the [migration guide for Construct users](docs/GUIDE-MOVING-FROM-ANOTHER-EVENT-SHEET-EDITOR.md), [common game patterns](docs/GUIDE-COMMON-GAME-PATTERNS.md), and [using EventSheets with your existing code](docs/GUIDE-USING-WITH-EXISTING-CODE.md).

## Why event sheets in Godot? (honest pros & cons)

**Pros**

- **You ship GDScript, not a black box.** Delete the plugin and your game still runs, at the speed of hand-written code. Both are test-enforced. An export leaves the plugin's own files out by itself.
- **Your existing scripts open as sheets.** Any `.gd` opens as rows and saves back byte for byte, so you can adopt it one file at a time and leave at any time.
- **It teaches Godot while you use it.** Every row shows the GDScript it writes, expressions are GDScript, and mistakes are explained on the row with a fix beside them.
- **Familiar if you come from another event-sheet editor.** The grammar, the picker, behaviours as components and picking work the way you expect, on Godot's own nodes, signals and groups. The sheet speaks Godot's words by default; the other editors' words are one opt-in away.
- **Debug it like any script.** Real breakpoints (F9 compiles to Godot's own `breakpoint`), paused-at-row, values shown beside the variable rows while the game runs, an Event Trace that lights the rows that fire, and Watch and Trail tabs beside Godot's own Debugger.
- **It stays fast.** A custom-drawn sheet keeps 10,000+ rows fluid, and the Doctor, saving, renaming a file and opening the first sheet were reworked to stay quick on a project of thousands of files.

**Cons**

- **It is a bridge, not a wall.** Complex logic eventually pulls you toward GDScript, by design.
- **2D-first.** The 3D vocabularies are real, but deeper 3D still reaches for expressions.
- **The first sheet tab of a session is slow** on a large project (about 21 s on our test machine, in this repository's own project, as measured at `v0.21.0`). After that, editing is smooth.
- **Experimental.** A large CI suite stands in for mileage it has not earned yet.

## Feature tour

- **The editor** - two-lane event rows, groups, regions, comments, drag and drop, full undo; Find and Replace, find all references, a Go to window (Ctrl+P) with every command on Godot's own Command Palette, themes that follow Godot's light and dark editor, a Theme Editor that saves your own theme with a dark and a light side, and a project-wide replace that lists every change first and can be put back whole.
- **Getting unstuck** - a failure is said beside what you pressed, with its next step; Run Scene on a sheet that is on no node offers to attach it (one undo step); and Simple mode shortens the menus, with every key still working.
- **The language** - events, sub-events, Else, loops and picking, typed functions, enums, signals, `match`, `await`, and a Custom Block API for your own row kinds.
- **Any script opens as a sheet** - handlers as triggers, input branches as events, signal wiring as triggers; every reading is gated by saving back the same bytes.
- **2,384 native ACEs** (111 triggers) across scenes, spawning, tweens, audio, cameras, lights, shaders, collisions, raycasts, files, multiplayer, UI, particles, tilemaps and input (holds, double presses and two controls at once among them). Add Event, Add Condition and Add Action list the open scene's own nodes: pick one and its rows are already written on it, with no path to type. Rows name a node the way your scene does, with its icon, instead of by its path. The picker finds a row by what you would call it (typing `slow`, `lag`, `fps` or `profiler` finds the measuring rows) and pre-selects the best match, so a word and Enter adds it. It reads your own words (`player touches coin`, `make invisible`, `add 1 to score`), lists behaviours you have not added beside your rows, and highlights nothing when no row says what you typed.
- **141 behavior packs**, all authored as event sheets: movement, AI, combat, narrative, drawing, lighting, shaders. See [docs/Addons/](docs/Addons/README.md).
- **Game feel and drawing** - a Juice Player holds a list of juice cards you can play, copy and reorder without running the game (or keep in a Juice list file that many objects share; an old moment file turns into one on its first edit or from the Doctor), each card is a small resource of its own kind with named settings (`JuiceShakeCard` with `amount` and `seconds`), and every card is a typed function a script can call too; a Drawing Prefab draws shapes from a list of small resources, one for each shape, with names like `radius` and `size`; eighteen behaviours have a Preview button; your own numbers can go in Godot's Monitors tab.
- **Your own code is vocabulary** - the picker lists your classes and autoloads as actions, conditions and expressions with zero setup, and a call you wrote by hand (`$Enemy.take_damage(25.0)`) offers to become the matching row from the right-click menu.
- **Learn GDScript by doing** - every row is named for the idea it is in GDScript (`if statement`, `for loop`, `await`) with the words to search for and a link to Godot's own page, on the strip under the sheet, in the hover and on the F1 page. Type a line of GDScript where you add a row, or in the Parameters window's Code line, and the sheet reads it back as the row it means (or keeps it as code when no row writes it). Right-click an event to write it yourself in GDScript and have it checked, or pick one of eight short tours from the Start page's Learn tab.
- **Rows say what they are about.** A line the sheet has no sentence for still reads as the object it is about and the words of what is done to it (`directory | current is dir`, `button | pressed is on`), with the line one hover away; across the plugin, its tools, the packs and the showcases a few hundred distinct lines are left as their own words, counted without comparisons, which keep their symbol.
- **Mistakes caught as you type** - type checking with Godot's own analyzer, autocomplete that follows the code, checks for the errors Godot only reports when the game runs, and the behaviours a sheet calls declared once with their type (`@onready var hud_kit: HudKitBehavior = $HudKit`), so Godot lists what a node can do the moment you type its name and a dot.

  <picture>
	<source media="(prefers-color-scheme: light)" srcset="docs/previews/editor-type-check-light.png">
	<img alt="The parameters window with a string typed where a number belongs: the exact span is underlined and a plain sentence plus Godot's own words explain why it would be refused, and Done is greyed out." src="docs/previews/editor-type-check.png">
  </picture>

- **Tooling** - Project Doctor (dock, CLI, CI; runs in the background on a large project, with a search box), live debugging, Tools > Run Tests for your test sheets (they run in a second copy of Godot and report back in the same window), Save Studio, Translation Studio (nine editor languages; the tutorials and the Doctor read in the editor's language too), the Manual inside the editor, a public [`EventSheets` API](docs/GUIDE-BUILDING-ON-EVENTSHEETS.md) and an [MCP server](docs/REFERENCE-MCP-SERVER.md) for AI tools that is on from the start, listens on this computer only and can be switched off (**Menu > View > MCP Server (AI tools)**, after **Show everything** when the menus are short).
- **Updating never rewrites your sheets** - a superseded row keeps working forever and carries the address of its replacement. ([guide](docs/GUIDE-UPDATING-AND-REFACTORING.md))

## Current status

The latest tagged release is **`v0.21.0` - "Small to Large"** ([release notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/releases/tag/v0.21.0), [full notes](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/blob/main/docs/changelog/v0.21.0.md)): a plugin that holds up on a project of thousands of files, finishes the move to Godot's own words and tools, and never overwrites a script you wrote. The one before it was `v0.20.0` - "Feel Native".

### New in v0.21.0

Each item is in the [CHANGELOG](docs/changelog/v0.21.0.md); the release notes list what you must know when you upgrade (nine renamed plugin classes, no plugin autoload, panels and windows removed because Godot has them, some older rows that now say "N rows ask you").

- **Game feel and drawing.** A Juice Player holds a list of juice cards you can play, copy and reorder without running the game, a Drawing Prefab draws shapes from a list, your own numbers can go in Godot's Monitors tab, and a guide called "Is my game slow" walks from a doubt to the fix.
- **Godot's words by default.** On ready, On process, scene, group, Queue free, Instantiate; the other editors' words are an opt-in Familiar preset and still work as search.
- **Behaviours are added through Godot's own Create Node window** and a Behaviour library, and the ones you tune by eye have a Preview button that never changes your saved scene.
- **The everyday object rows**, a correct on-screen check, and Godot groups in place of marks.
- **Fewer panels.** The plugin panels that repeated Godot's own docks are gone, and a Doctor check warns when a behaviour sits under the wrong kind of node (with an optional "Acts on").
- **More of your code opens as rows**, plus stacks, queues and lists of instances, Godot's own drawing calls as actions, and your own functions editing like events.
- **Saving never costs you a script.** A sheet saved as a resource writes its script beside it, and the plugin now writes over a script only when it can prove it wrote that script for the same sheet; one you wrote, or one another sheet made, is left exactly as it was and one sentence says what to do (a script an older version wrote still counts as the plugin's own). The same rule holds for `EventSheets.compile()`, the export pass and the MCP compile tool.
- **Renaming a file keeps your work.** Rename, move or delete a sheet's file in Godot's FileSystem dock and the open tab follows it with its unsaved edits, its compiled script goes with it, a sheet deleted behind unsaved edits keeps them (a copy goes into the backups), and what the editor remembered about it follows too: folds, locks, the look you chose, the sheets it includes. Your own scripts are never rewritten; the editor tells you how many still name the old path.
- **Safer rewrites.** Replace in Project lists what it will change, leaves your own scripts alone by default and can be put back whole; Sheet > Tidy This Script shows every line before it writes an older script the way the editor writes it today.
- **Two new examples** (rebind the controls, save options and a quick save), a Juice Player that plays over a 3D view, and a bug form, a documentation form and a Report an Issue link that fill in your plugin and Godot versions for you.
- **Building at run time with rows.** Add New Node and Add Behaviour put what you made under the running scene and keep its name for the rows after it, Remove Behaviour takes one away, Pause Node and Unpause Node switch a node or a behaviour off and on, and Keep As Prefab packs a branch of what you built into a prefab.
- **Inspector looks made as event sheets.** Sheet > New inspector look writes a small working look and opens it as a sheet, so a look is made and improved with the same rows as anything else.

**Measured** at `v0.21.0` on our test machine: enabling the plugin takes **440 to 450 ms**; the first sheet tab of a session **about 21 s** (20.7 to 20.8 s in three runs of `tools/measure_editor_boot.gd` inside a real editor; about 30 s at `v0.18.0`).

**Quality** - the full test suite and CI run on every push; byte-exact round-trips guard your files; generated code never depends on the plugin. **Verified on Godot 4.7 stable; the test suite also passes on 4.8 stable.**

### Coming in v0.22.0

Not released yet. On `main` now:

- **Your tables as typed resources.** Loot tables, random tables, storylets and plans are lists of small resources you edit in the Inspector, and a Drawing Prefab's shapes are small resources with names like `radius` and `size`, with a thumbnail in the FileSystem.
- **Juice cards as resources.** Each card is a resource of its own kind (`JuiceShakeCard` has `amount` and `seconds`) and a typed function for scripts, many objects can share one Juice list file (an old moment file turns into one), Bus Effect can also thin, echo, wobble or sweep a bus, and Sound Speed slows every sound under a slow motion.
- **Every script opens as events.** Opening any script in the repo shows no function as a block of code, and a row that only repeated its own line now names its object and says what it does, such as `directory | current is dir`. An Every X Seconds row reads back as one row with its clock inside it, and a group of rows in the middle of a script reopens as the group.
- **Input gestures as rows.** On Double Press, On Held For, Is Held For, On Tap, On Pressed Together and On Pressed In Order (its controls shown as chips), plus the Count Hold Time action for a charge bar, on your Input Map's actions, with a playable showcase. Times and controls can come from a variable, a player option or a save, in these rows and in the input rows that already ship.
- **Editor tools, start to finish.** One "What do you want to make?" window, starters that open as the file they save as, a name-and-save prompt the first time you press Run now, errors in Output that name the event they came from, a form on Run now that asks for a chore's values, one Ctrl+Z for a tool that edits a whole selection, an Editor Tools showcase, and panels and add-ons (Dock panel, Bottom panel, Inspector add-on and the other add-on starters) that make their scene, their sheet and an already written plugin.gd together, on Godot's current EditorDock calls.
- **A quicker Doctor on big projects.** On 10,000 files no frame of the audit takes over about 100 ms (it was about 300).
- **Practice windows** that let you write GDScript beside your own events and see it become rows.
- **Showcases that read like the code you would write.** Starfall, Platformer-Shooter, Swarm and Family Arena spawn from a scene slot the Inspector shows, and nine showcases beat on a Timer node in the scene instead of a clock kept by hand; Every X Seconds stays where its clock has a reason, and says why.
- **Screen effects for one moment, and a drunk player.** Blur, Directional Blur, Motion Blur, Radial Blur, Invert, Ghosting and Double Vision on the Pulse card and as rows, two screen effects at once are both seen, and a guide example of a player whose drinks wear off.
- **Screen effects that ask less of the graphics card.** Only Blur still needs softer copies of the screen, and only while it plays; there is nothing to set. Load File In The Background loads a Juice list behind a loading screen, so its first play makes no stutter.
- **More for your game.** Retro 3D, the look of the first 3D consoles (Godot 4.7 and newer); Set Screen Effect, which stays on until you turn it off; blur and other effects on some 2D objects only; Grid Pathfinding rows and more in Platformer Pathfinding; saves that know which version of the game wrote them, so a newer one can be left alone; and HUD Kit's Keep Above for a health bar over an object, with rows between UI and world positions.
- **In the editor.** The Add toolbar is icons; quitting Godot with only sheets unsaved now asks about them and saves them; the Behaviour library updates the behaviours a project already has; and on Godot 4.8 the EventSheet tab can float as its own window and there are ray, point and shape checks that fill a result you keep.

## Milestones

Every release has full notes under [docs/changelog](https://github.com/SalmanShhh/Godot-EventSheet-Visual-Scripting/tree/main/docs/changelog), indexed in [CHANGELOG.md](CHANGELOG.md).

| Release | Theme |
|---|---|
| `v0.1` - `v0.9.5` | The editor, the compiler and lossless `.gd` pairing; 3D, audio, UI, tilemaps, shaders; `.gd` as the default sheet format |
| `v0.10` - `v0.13` | In-sheet authoring, the Custom Block API, the public `EventSheets` API, the Inspector Designer, genre toolkits |
| `v0.14` - `v0.16` | Pathfinding and game feel, save anything, nine editor languages, raycasting |
| `v0.17.0` | Adopt anything: real `.gd` files open as rows byte-exact, your classes as vocabulary |
| `v0.18.0` | Refactor anything, render anything, feel everything |
| `v0.20.0` | Feel native: the Editor Native look, type checking, autocomplete and mistake checks |
| `v0.21.0` | Small to large: the Doctor, saves, renames and the first open stay quick on thousands of files; the Juice Player and Drawing Prefab; saves never overwrite your scripts; the sheet reads in Godot's own words |
| `v0.22.0` (next) | Tables as typed resources, every script opens as events, input gestures, editor tools start to finish, more juice cards and screen effects, Retro 3D, grid pathfinding, save versions, behaviour updates |

## Project layout

| Path | What it is |
|---|---|
| `addons/eventforge/` | Data model, compiler, importer, builtin ACEs, runtime bridge |
| `addons/eventsheet/` | The editor: dock, virtualized viewport, renderer, picker, themes, lint, the Manual, MCP server |
| `eventsheet_addons/` | Zero-config ACE addons + the 141 behavior packs, as this repository's own project uses them (built from `tools/pack_builders/`) |
| `addons/eventsheet_library/` | The same packs as the library a game adds them from, behind a `.gdignore` (written by `tools/build_library.gd`) |
| `demo/` | 35 showcases (each a `.gd` that is BOTH the sheet and the compiled script, with a scene where it is playable) and the bundled themes |
| `tests/` | Headless suite - `run_tests.gd` (full) and `run_perf.gd` (fast gate) |
| `docs/` | Contract specs + guides (migration, recipes, MCP, glossary, uninstall) |

## Verifying a change

```text
godot --headless --path . --script tests/run_perf.gd     # fast, headless-safe suite
godot --headless --path . --script tests/run_tests.gd    # full suite
```

Every feature lands with tests, a CHANGELOG entry, and its spec updated. Pushes and PRs run the headless suite; pushing a `v*` tag stamps `plugin.cfg` and publishes a GitHub Release.

## Contributing & license

[CONTRIBUTING.md](CONTRIBUTING.md) has the dev setup, the compatibility covenant, and how to add ACEs, addons, packs, and themes. The project improves fastest through real-world reports - [open an issue](../../issues/new/choose) if something breaks, a page of the Manual is wrong, or a workflow you know from another event-sheet editor feels wrong. MIT licensed (`LICENSE`).

## 🙏 Acknowledgments

This plugin stands on the shoulders of the tools that made visual, code-optional game logic mainstream:

- **[Construct](https://www.construct.net/)** - the direct inspiration. The event-sheet grammar, the ACE (Action / Condition / Expression) model, the picker, and behaviors-as-components are all designed against Construct 3's conventions on purpose, so C3 muscle memory carries over.
- **[Clickteam Fusion 2.5](https://www.clickteam.com/clickteam-fusion-2-5)** - a foundational event-editor whose event-grid lineage shaped the whole "events read like sentences" idea.
- **[Scratch](https://scratch.mit.edu/)** - for proving that visual, block-based programming is a real on-ramp to building software, not a toy.
- **[Godot Engine](https://godotengine.org/)** - the open-source engine this is built on and for; every sheet compiles to plain, idiomatic GDScript that runs with zero dependency on this plugin.

These are independent projects and trademarks of their respective owners; this plugin is not affiliated with or endorsed by any of them.

## 🤖 AI Use Disclosure

**This project is built with heavy use of AI tooling, and I want that to be completely clear
up front - not something you discover later.** Much of the implementation work across the
plugin's code, the bundled behavior packs, the documentation, and the test suite was produced
with large language models. The direction, design, and domain knowledge are mine: what to
build, how event sheets should feel, which C3 conventions matter and why, what is correct
Godot practice, and what ships versus what gets rejected. Every change is reviewed and gated
by the project's own verification: the full test suite, byte-exact round-trip checks on
generated code, and rendered previews of UI work.

It started as a pet project and it still is one: an experiment to see whether a full
visual-scripting solution could actually be built this way - steering AI with deep
domain-specific knowledge of event sheets (Construct, Clickteam Fusion, GDevelop lineage)
and of Godot itself - and how far that approach could carry a real, working tool. This
repository is the honest answer so far.

**If you choose not to use this addon because of ethical concerns about AI, that is a
completely legitimate choice and I respect it fully - no argument, no judgment, and no hard
feelings.** People draw this line in different places for real reasons, and I do not fault
anyone for drawing it somewhere other than where I did. The project is MIT licensed and will
still be here if that ever changes; if it does not, I wish you well and thank you for reading
this far.
