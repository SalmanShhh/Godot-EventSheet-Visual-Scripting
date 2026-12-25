# Using the Save Studio

Working on a game's save files usually means running the game, saving, hunting for the file under `user://`, and opening it in a text editor to see what actually landed on disk. The Save Studio collapses that whole loop into one editor window, titled "Saving Your Game". It has three tabs: choose when each variable of a sheet is saved, set how the save files are written, and look at the slot files your project has already written, or at what a node or a pack would save. It is built directly on the Save System pack and the project-wide save-state seam, so everything it shows you is the real thing, not an approximation.

This guide walks through each tab, says which file each step writes, shows the separate files a game keeps for its player - options, key bindings and graphics - with the rows that write them, and finishes with a playable example, concrete use cases and a list of common pitfalls. For the bigger picture of how saving works across a whole project - the persist group, the lifecycle triggers, targeted versus whole-game saving - see the "Saving and Loading Your Game" guide, which is the companion to this one.

![The Save Studio's What Gets Saved tab: the open sheet's variables, each with its description and its Save and Load choice](images/save-studio.png)

## Table of Contents

1. [Opening the Save Studio](#1-opening-the-save-studio)
2. [Background you need first](#2-background-you-need-first)
3. [Tab 1: What Gets Saved](#3-tab-1-what-gets-saved)
4. [Tab 2: Save File](#4-tab-2-save-file)
5. [Tab 3: Save Slots](#5-tab-3-save-slots)
6. [Where each step is kept](#6-where-each-step-is-kept)
7. [Player settings: the files apart from the slots](#7-player-settings-the-files-apart-from-the-slots)
8. [Try it: options, controls and a quick save](#8-try-it-options-controls-and-a-quick-save)
9. [Doing it from code](#9-doing-it-from-code)
10. [Use Cases](#10-use-cases)
11. [Joining an existing project](#11-joining-an-existing-project)
12. [Tips and Common Mistakes](#12-tips-and-common-mistakes)

## 1. Opening the Save Studio

There are two ways to open the window.

- In the event sheet dock, open the **Tools** menu and choose **Save Studio...**.
- Press **Ctrl+Shift+P** to open Godot's Command Palette, type **Save Studio**, and run the matching command.

Either route opens the same window. It does not need the game to be running, and it does not modify your project just by being open. The three tabs across the top are **What Gets Saved**, **Save File** and **Save Slots**. Right-clicking a variable on the sheet and choosing **Save Choice...** opens the same window on the first tab.

The game never calls this window. A game calls the **SaveSystem** and **Settings** globals (the Save System and Game Settings packs); the window shows you what those write.

## 2. Background you need first

Two ideas make the rest of the window make sense.

The first is the **save-state seam**. A node takes part in saving by exposing two plain methods: `save_state() -> Dictionary`, which returns a plain-data snapshot of everything it is tracking, and `load_state(state: Dictionary)`, which puts that snapshot back. There is no base class to inherit and nothing to register. The Save System recognises the pair by duck typing - any node that has both methods participates automatically. Every stateful bundled behavior (StatForge, Health, Currency Ledger, and many more) already ships this pair.

The second is the set of **save formats**. The Save System writes its slot files to `user://`, and its `format` Inspector property picks how the data is laid out on disk. There are six choices, and all six preserve exact value types:

- **config** - a Godot ConfigFile, extension `.cfg`.
- **json** - readable JSON text, extension `.json`.
- **binary** - compact `store_var` bytes, extension `.sav`.
- **csv** - spreadsheet-style rows, extension `.csv`.
- **ini** - a portable `[section]` `key=value` file, extension `.ini`.
- **xml** - structured entry tags, extension `.xml`.

## 3. Tab 1: What Gets Saved

**Quick start:** set a variable's **Save** to **Auto**. That is the whole job: the variable is saved when the object leaves the game and loaded when it comes back.

![The What Gets Saved tab on the Options and Quick Save showcase: coins, player_spot and picked_coins, each set to Manually](images/save-studio-what-gets-saved.png)

The **Object** dropdown lists the open sheets; picking one switches the editor to it. Under it is one row per variable of that sheet - its name exactly as written with its type's icon, its own description, and its **Save and Load** choice. Click the choice, or press Enter on it, to open the list. Constants and object references (a Node, a Texture, anything that points at a thing rather than holding a value) are not listed, because there is nothing in them to save. Hover any choice in the list to read what it does and what it is usually for; the closed choice's own tooltip is the chosen one's sentence.

| Save and Load | What it does | Use for |
|---|---|---|
| **Never** | Not saved. It starts from its default every time. | timers, cooldowns, anything worked out again each run |
| **Auto** | Loaded when the object enters the game, saved when it leaves (and when the game quits). | health, coins, unlocked doors |
| **Load only** | Loaded automatically, but only saved when your events say Save Game. | settings you write yourself at a menu |
| **Save only** | Saved automatically, never loaded back. | play time, total jumps, stats you read elsewhere |
| **Manually** | Only when your events say Save Game / Load Game. | checkpoint position, quick save, save-slot games |

Every pick is one undo step. A sheet with no variable to save says *Nothing is saved* where the list would be.

A variable that a script still remembers through the code an older version wrote reads **Older style** instead of a choice, and an **Update to Auto** button stands beside the object: one undo step, the same file and names, so values players already saved keep loading.

The documentation button at the end of the Object row opens [Where each step is kept](#6-where-each-step-is-kept) on this page.

**What it writes.** The choice is stored on the variable, and saving the sheet writes plain Godot code for it at the end of the script - nothing in it needs the plugin:

```gdscript
## Saved by each variable's Save choice (Save Studio > What gets saved) - change the choice, not these lines.
@onready var __ef_save_boot: bool = _ef_load_saved()

func _ef_load_saved() -> bool:
	add_to_group("persist")
	var __remember_cfg: ConfigFile = ConfigFile.new()
	if __remember_cfg.load("user://remembered.cfg") == OK:
		health = __remember_cfg.get_value("Player", "health", health)
	tree_exiting.connect(_ef_store_saved)
	return true

func _ef_store_saved(at_save_game: bool = false) -> void:
	var __remember_cfg: ConfigFile = ConfigFile.new()
	__remember_cfg.load("user://remembered.cfg")
	__remember_cfg.set_value("Player", "health", health)
	__remember_cfg.save("user://remembered.cfg")

func save_state() -> Dictionary:
	return {
		"health": health,
		"position": position
	}

func load_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	health = int(state.get("health", health))
	position = state.get("position", position)
```

When every choice is Manually there is no store function and the block is shorter: just `_ef_load_saved()` (which joins the `persist` group) and the `save_state()` / `load_state()` pair.

## 4. Tab 2: Save File

![The Save File tab: format, folder, encryption key, backups and autosave interval](images/save-studio-file-and-format.png)

This tab holds the Save System node's own settings, so they also show in its Inspector. Each change is saved into that scene at once, and undo does not reach it.

- **Format** - the kind of file each slot is written as (the six formats above). The file name follows from it (`save_0.cfg`, the number being the slot); the dropdown's tooltip shows the name and a sample of the file.
- **Folder** - where save files go. `user://` is the player's own data folder, and the folder button picks one inside it.
- **Encryption key** - optional. With a key the file is encrypted, so players cannot read or edit it in a text editor.
- **Backups** - how many older copies of each slot to keep, for Restore Slot From Backup.
- **Autosave every** - save by itself every few seconds; 0 is off, so the game saves only when your events say Save Game.

While the `SaveSystem` global is still a bare script, or not a global at all, the fields are off and one button, **Keep Them in a Scene**, saves the node as `res://save_system.tscn` and points the global at it. If that file already exists, nothing is overwritten and the window says so. Without the Save System pack the tab offers the Behaviour library instead.

## 5. Tab 3: Save Slots

![The Save Slots tab: the slot files on the left, and what the chosen one holds on the right](images/save-studio-save-slots.png)

Each save slot is one file on the player's computer. Saves live in Godot's `user://` folder, not in your project.

- **The slot list** shows every file that matches the file name pattern, with when it was saved and how big it is. The bin button, or the Delete key, asks first, and Ctrl+Z cannot bring a deleted save back.
- **Open Folder** shows the folder in your operating system's file manager.
- **Copy To...** copies the chosen slot anywhere on disk, for a bug report or a backup. Another format's ending converts it.
- **The right side** lists each name the chosen slot holds with its value (`coins  12`, `player_spot  Vector2(320, 96)`). The slot card the Save System keeps for a load menu is a group of its own, **Load menu card**. **As text** shows the file as Godot writes it, or a short hex preview for a binary file.
- **Not in a file**, the second group of the list, shows what Save Game would write right now for the node selected in the scene, or for a bundled pack from its default values.
- **Players Can Open Their Save Folder**, a tick in the slot list's right-click menu (or the Menu key), adds an **Open Save Folder** action, so a button in your menu can show players where their saves are. It changes what Add Action offers, not the game. On the web and on phones there is no folder to show; the **Can Open Save Folder** condition lets you hide the button.

## 6. Where each step is kept

Which step writes which file:

| When | What happens | File |
|---|---|---|
| In the editor, once | A variable's Save choice adds `save_state()` and `load_state()` to the object's script, listing exactly those variables. | the object's script |
| In the editor, once | The same script puts the object in the `persist` group as it starts, so Save Game finds it. | the object's script |
| Every run | Auto and Load only variables load when their object enters the tree (`_ready`); Auto and Save only ones save when it leaves (`_exit_tree`) or the game quits. | `user://remembered.cfg` |
| Every run | Save Game asks every `persist` object for `save_state()` and writes one file per slot. | `user://save_0.cfg` |
| Every run | Load Game reads that slot, hands each object its part through `load_state()`, then fires On After Load. | `user://save_0.cfg` |
| Every run | Save Number / Save Value keep single values in the same slot file, under their own name. | `user://save_0.cfg` |

Everything a save holds lives on the player's computer, never in `res://`: deleting a save never touches your project. The slot file's name and folder are the ones on the Save File tab.

## 7. Player settings: the files apart from the slots

Options, key bindings and graphics are kept in their own files, apart from save slots, so starting a new game never resets the volume or the controls.

| File | What is in it | Written by | Read by |
|---|---|---|---|
| `user://save_0.cfg` | The game itself: where the player is, what they carry. One file per slot. | Save Game, Save Value | Load Game |
| `user://settings.cfg` | Every declared setting: volume, subtitles, fullscreen, quality. One file for the whole game. | Save All Settings, Save Setting | Load All Settings |
| `user://bindings.cfg`, and `user://settings.cfg` under `[bindings]` | Keyboard ▸ Save bindings writes `user://bindings.cfg`; Settings ▸ Save Bindings keeps them in `user://settings.cfg` under `[bindings]`, beside the options. | Keyboard ▸ Save bindings, or Settings ▸ Save Bindings | the Load bindings row of the same pair |

The bindings can be kept either way: the Keyboard object's rows write their own file, and the Game Settings pack keeps them in its settings file, beside the options. Use one pair or the other, never half of each. The settings file's name is the pack's `settings_file` property (default `user://settings.cfg`).

This is what the three files look like. A key in `bindings.cfg` is stored as its whole object, every field spelled out; its class says enough here.

```ini
; user://save_0.cfg
[save]

player={
"coins": 42,
"health": 3
}
```

```ini
; user://settings.cfg
[settings]

master_volume=80
fullscreen=true
quality="High"
```

```ini
; user://bindings.cfg
[bindings]

jump=[Object(InputEventKey, ...)]
```

Six common uses follow. Each block has a copy button, and pasting one into a sheet gives its rows.

### Name each setting once, then load them

At start: declare each setting with its default, read the saved values, apply them, and put the saved keys back.

```gdscript
func _ready() -> void:
	Settings.declare_setting("master_volume", 80, "percent", "", "", "")
	Settings.declare_setting("fullscreen", false, "toggle", "", "", "")
	Settings.load_all_settings()
	Settings.apply_all_settings()
	# Load Bindings: the Input Map gets the saved keys back from user://bindings.cfg
```

### Do what a setting means

One reaction per setting. Start-up and the options screen both arrive here, so they never disagree.

```gdscript
func _on_setting_changed(setting_name: String, value: Variant) -> void:
	if Settings.changed_setting_is("master_volume"):
		AudioServer.set_bus_volume_db(0, linear_to_db(value / 100.0))
```

### A slider on the options screen

Dragging it changes the setting; the reaction above does the rest.

```gdscript
func _on_volume_slider_value_changed(value: float) -> void:
	Settings.set_setting("master_volume", value)
```

### Keep them when the menu closes

Writes settings.cfg. Save slots are not touched.

```gdscript
func _on_back_button_pressed() -> void:
	Settings.save_all_settings()
	$Options.hide()
```

### Let players rebind a key

The button sets `waiting_for` to "jump"; the next key pressed becomes the new jump key and is saved.

```gdscript
func _unhandled_input(event: InputEvent) -> void:
	if waiting_for != "" and event is InputEventKey and event.pressed:
		InputMap.action_erase_events(waiting_for)
		InputMap.action_add_event(waiting_for, event)
		# Save Bindings writes user://bindings.cfg
		waiting_for = ""
```

### Graphics with a way back

Apply a quality preset with a 10 second countdown; if the screen goes wrong, it goes back by itself.

```gdscript
func _on_apply_button_pressed() -> void:
	Settings.apply_quality("High")
	Settings.keep_a_way_back(10.0)
```

## 8. Try it: options, controls and a quick save

The **Options and Quick Save** showcase (`demo/showcase/options_and_quick_save/`) keeps the three kinds of thing a game saves, each where this window says it goes. Open its scene and press play.

1. Press **Tab** (or the pad's Y) to open the options. Drag **Master volume** to 30 and tick **Fullscreen**. On the controls page, click the keyboard button of **Open Options** and press **O**. Press **Back**. That wrote `user://settings.cfg`: the two settings under `[settings]` and the controls under `[bindings]`.
2. Walk with the arrow keys and pick up two coins. Press **F5**: *Saved (slot 0)* appears. That wrote `user://save_0.cfg` with `coins`, `player_spot` and `picked_coins`.
3. Stop the game and run it again. The volume is 30, the window is fullscreen, and **Tab** opens the options: the options and the controls came back by themselves. The tick follows the window as the page opens, so it still matches after Alt+Enter (Godot 4.8). You have no coins and the player is at the start, because the game itself comes back only when you ask.
4. Press **F9**. The coins, the places you picked them up and where the player stood are back.

Now open this window on the showcase's sheet. **What Gets Saved** shows coins, player_spot and picked_coins all set to **Manually**, which is why F5 and F9 do all the work. **Save Slots** lists Slot 0, and choosing it shows `coins 2` and the `player_spot`.

The quick save keys are ordinary controls (`quick_save` and `quick_load`), so the player can rebind them on the controls page, and the strip along the bottom reads the live binding. In your own project the packs are the `Settings` and `SaveSystem` autoloads, so the rows read `Settings.save_all_settings()` and `SaveSystem.save_game()`; in the showcase they sit under a plain `Services` node, standing in for the autoloads, so the rows read `$Services/Settings.` and `$Services/SaveSystem.`.

## 9. Doing it from code

Everything the Save Studio does by hand is also available on the public `EventSheets` API, which is what build tools and tests call:

- `EventSheets.save_state_code(fields)` returns a `save_state` / `load_state` pair for any list of fields, in the same convention the Save choices write.
- `EventSheets.persistable_fields(path)` scans a script and returns its variables with the plain-data / object-reference classification.
- `EventSheets.preview_save(data, format)` renders a snapshot in a chosen format, the same text the file previews show.
- `EventSheets.save_capable_scripts()` lists the bundled addons that ship the seam.

If you want to fold any of this into your own build scripts or automated checks, the "Building on EventSheets" guide documents the full API surface.

## 10. Use Cases

1. **Compare JSON and binary before shipping.** Pick a format on Save File, run the game, save, and read the slot on Save Slots with **As text**. Switch the format and save again; you can decide with your own eyes whether the readability of json is worth the extra bytes.

2. **Convert an existing config save to readable JSON for modders.** Set the format to json, save in the game, and use **Copy To...** to hand modders a clean JSON file they can read and edit, without touching the game code.

3. **Send a player's save to a bug report.** Ask for their save file, drop it under `user://`, open Save Slots, choose it to read it, and **Copy To...** to attach it to the ticket. The exact save that reproduces the bug travels with the report.

4. **Check what a StatForge node actually stores.** On Save Slots, pick StatForge under **Not in a file**. The right side shows precisely which fields StatForge writes and in what shape, far faster than reading the pack source.

5. **Keep coins and health between play sessions in one click each.** Open the player's sheet, go to What Gets Saved, and set `coins` and `health` to **Auto**. Close the game and start it again: they come back by themselves.

6. **Hand a sample of the XML to an external pipeline.** If a separate tool in your pipeline consumes XML, set the format to xml, save once, and hand over the slot file as the sample of the exact tag structure it will receive.

7. **Hand-inspect a live save file.** Run the game, save, come back to the Save Slots tab and choose the newest slot to read its real contents. This is how you confirm live gameplay data actually made it to disk.

8. **Open a save in a spreadsheet.** Set the format to csv, save, and copy the slot out. Opening the CSV in a spreadsheet program lets you scan rows of saved values in a familiar grid, useful for balancing or sanity-checking numbers.

9. **A checkpoint that only moves when you say so.** Set the player's `position` to **Manually** and put Save Game on the checkpoint's On Enter event. The position is written only there, and Load Game puts the player back on it.

10. **A quick save and a quick load.** Set the variables to **Manually**, make `quick_save` and `quick_load` controls, and put Save Game under **Event is action pressed quick_save** and Load Game under **quick_load**. The Options and Quick Save showcase does exactly this on F5 and F9.

11. **Verify a node's behaviors all persist.** Select your composed scene node in the editor so it shows up as **Selected node: ...** under **Not in a file**. Because it walks the node plus its behavior children, you can confirm every behavior you expected to save is present.

12. **Open the save folder to back up or clear saves.** Use **Open Folder** on the Save Slots tab to jump straight to `user://` in your file browser, where you can copy the saves somewhere safe or delete them to test a fresh first-run.

13. **Keep the volume when a new game starts.** Declare the volume as a setting and save it with **Save All Settings**. It lives in `user://settings.cfg`, apart from the slots, so deleting a save or starting over never resets it.

14. **Remember the player's controls.** Rebind with the Game Settings controls page and **Save Bindings**, then **Load Bindings** at start. The Input Rebind showcase shows the whole screen.

15. **Let players find their own saves.** Tick **Players Can Open Their Save Folder** and put the **Open Save Folder** action on a button, so a player can back up or share a save without hunting for the folder.

16. **Point the options at a file of their own.** In a project that already has a `user://settings.cfg`, set the Settings node's `settings_file` to another path (in the Inspector once the node is in a scene, or in code before Load All Settings), and the two systems stop sharing one file.

17. **A settings page that survives a crash.** Call **Save All Settings** and **Save Bindings** from the Back button, as the showcase does, not only at quit, so a closed window or a crash never costs the player their choices.

**Other use cases**

- **Seeing what a teammate's loader will read.** The Save Slots tab shows the keys exactly as written, so a teammate who reads the file with `ConfigFile` knows what to ask for.
- **Testing a first run.** Delete the slot from Save Slots, run again, and the game starts from its defaults.
- **Checking an upgrade.** Keep an old slot, change the shape of a saved variable, and choose it to see what the new build will find.
- **Teaching the three files.** Open the Player settings section of this page to explain slots, settings and bindings to a new teammate in one picture.
- **Choosing Manually for a roguelike.** Set run state to **Manually** so only the Save and Quit door writes it, and never a crash mid-run.

## 11. Joining an existing project

- **Nothing is rewritten unless you ask.** The Save System only writes the files its `file_pattern` names in its `save_directory` (`user://save_0.cfg` by default), the plugin never writes `project.godot`, and a variable is saved only when you give it a Save choice.
- **A sheet that already writes its own pair keeps it.** A hand-written `save_state()` / `load_state()` is never replaced; the choices add only the loading and storing beside it.
- **A teammate without the plugin reads plain Godot.** The scripts hold plain typed code (`SaveSystem.save_game()`, the `save_state()` pair under a line saying *change the choice, not these lines*). In the default `config` format a slot is a ConfigFile: your values are under the section `save`, the nodes in the `persist` group are under `__persist` keyed by node path, and the pack's own bookkeeping is under `__card`, `__version`, `__addons` and `__run`.
- **The files on disk** are `user://save_0.cfg` (the slot), `user://settings.cfg` (options, and bindings if the Settings pair is used), `user://bindings.cfg` (bindings, if the Keyboard pair is used) and `user://remembered.cfg` (only when a variable is set to Auto, Load only or Save only).
- **A project that already keeps `user://settings.cfg`.** The Settings pack loads the file first and rewrites only its own sections, so another section survives; code that writes a fresh ConfigFile there without loading it first would wipe them. Give the pack its own file with `settings_file`.

## 12. Tips and Common Mistakes

- **Object references are left out on purpose.** What Gets Saved does not list a Node, Resource, or RandomNumberGenerator variable. Those are live pointers, not plain data, and forcing one into a save file would store something meaningless.

- **Manually saves nothing by itself.** A variable set to Manually is written only by Save Game and read only by Load Game. If your quick save does nothing, check that Save Game is actually called, and that the sheet is the one in the `persist` group.

- **Hidden things do not come back by themselves.** Only the variables you save are saved. In the showcase a picked-up coin stays picked up because its name is kept in `picked_coins`; a coin you forgot to track would reappear.

- **Use one bindings pair.** The Keyboard rows write `user://bindings.cfg` and the Settings rows write `user://settings.cfg`. Saving with one and loading with the other finds nothing.

- **Change the choice, not the generated lines.** The block at the end of the script is rewritten from the Save choices every time the sheet is saved. If your script needs to save something a variable cannot hold, or to massage a value on the way in or out, write your own `save_state()` / `load_state()` instead - a sheet that has its own pair keeps it, and the choices then add only the loading and storing beside it.

- **The slot list reads the folder when you open it.** If you saved in a running game and do not see the file, click back into the window to re-read `user://`.
