# Removing Godot EventSheets Without Breaking Your Game

The plugin's core promise is **zero runtime dependency**: every sheet compiles to plain, typed GDScript that references no EventForge/EventSheet class, so a shipped game keeps running after the plugin is gone. This guide makes that removal safe and deliberate: how the contract is enforced, the order to remove things in, exactly what to keep, and how to come back later.

## Table of Contents

1. [How the Contract Is Enforced](#1-how-the-contract-is-enforced)
2. [Recommended Removal Order](#2-recommended-removal-order)
3. [Keep vs Remove](#3-keep-vs-remove)
4. [Re-installing Later](#4-re-installing-later)
5. [Exporting With the Plugin Installed](#5-exporting-with-the-plugin-installed)
6. [Scenarios Where Clean Removal Matters](#6-scenarios-where-clean-removal-matters)
7. [Tips and Common Mistakes](#7-tips-and-common-mistakes)

---

## 1. How the Contract Is Enforced

A CI test (`tests/clean_removal_test.gd`) enforces the zero-runtime-dependency contract on every push: it parses every generated script *with the plugin's `class_name`s off the path* and scans for any banned `EventForge*` / `EventSheet*` / `EventForgeBridge` symbol. If that test is green, the removal below is safe.

---

## 2. Recommended Removal Order

1. **Check the project while the plugin is still installed.** In the EventSheet tab, open
   **Menu > Tools > Project Doctor…**. If the Tools menu is short and does not list it, choose
   **Show everything** at the foot of that menu first. The window is titled **Check the project**.
   Wait until the line that starts with **Checking the project** is gone: the numbers still change
   until then. The line at the top of the window then begins like this:

   ```text
   Project Doctor: 0 errors, 2 warnings, 5 notes.
   ```

   Go on when it says **0 errors**. Warnings and notes do not stop you. A generated script that no
   longer matches its sheet is an error: open it from the finding and save the sheet, then run the
   checks again.
   If the Project Doctor lists tables or drawings that hold their rows the older way, update your
   behaviours and press **Turn it over** first. Without the plugin those rows still work in the game,
   but the Inspector does not show them.
2. **Disable the plugin** (Project → Project Settings → Plugins → Godot EventSheets → off),
   or just delete the addon folders - `_exit_tree` cleanly removes the
   inspector/export/debugger plugins, the context menus, and the main-screen editor. The plugin adds
   nothing to your Autoload list.
3. **Delete** `addons/eventforge/`, `addons/eventsheet/` and `addons/eventsheet_library/`.
4. **Remove the `EventForgeBridge` autoload** only if a project from an older version of the plugin
   still lists it (Project Settings → Globals → Autoload). Current versions do not add it, and take
   the old line out the first time the plugin starts, saying so in the Output.
5. **The plugin's settings stay in `project.godot`**, in a section named `[eventsheets]`. They are plain
   values that nothing reads once the plugin is gone. Close Godot and delete the section if you want
   the file clean; keep it if you may install the plugin again. Keep a section named `[eventforge]` if
   there is one: it holds `tile_size`, which the Tiles expression reads in your running game.
6. Done. Your game runs on the generated scripts alone.

---

## 3. Keep vs Remove

| Keep (your game needs these) | Remove (plugin-only) |
|---|---|
| `*_generated.gd` - the compiled scripts your scenes attach | `addons/eventforge/` |
| `eventsheet_addons/**/*.gd` - behavior packs, and the helper scripts beside them that rows call (`bus_mix.gd`, `free_spot.gd`, `haptic_pattern.gd`, `haptics.gd`, `pooled_nodes.gd`, `sequence.gd`, `sequencer.gd`, `world_look.gd`), are plain `class_name` classes the game uses | `addons/eventsheet/` |
| Your **autoload-sheet singletons** (they point at compiled `.gd`, not at the plugin) | Nothing in your Autoload list: the plugin adds no autoload (an old `EventForgeBridge` line is removed on first start) |
| Generated scenes (`.tscn`) and resources | The legacy `.tres` sheet sources, if any (optional - default `.gd` sheets stay editable as plain code; a `.tres` is only needed to re-edit those specific sheets) |
| | `addons/eventsheet_library/`: the packs the Behaviour library adds from. The ones you added are copies in `eventsheet_addons/` |

The one subtlety: an **autoload sheet** registers a singleton pointing at its *compiled* `.gd`. That singleton stays - deleting it would break your game. The plugin has no autoload of its own to remove.

---

## 4. Re-installing Later

Drop `addons/eventforge/`, `addons/eventsheet/` and `addons/eventsheet_library/` back in and re-enable the plugin. The `.tres` sources (if you kept them) re-open as sheets; any `.gd` opens as a GDScript-backed sheet. Nothing was lost - the code was always the source of truth.

---

## 5. Exporting With the Plugin Installed

You do not have to remove the plugin to export. While it is switched on, an export leaves out the files of `addons/eventforge/` and `addons/eventsheet/` by itself, about 20 MB that a game does not need. Everything under `eventsheet_addons/` and your other folders is part of your game and is exported as always.

One line in the Output panel says what happened, for example:

```text
[Godot EventSheets] export: left out 1050 of the plugin's own files (28.81 MiB in the project folder), which the game does not need. Kept 2 (6.40 KiB) because of res://main.gd.
```

- **Kept files.** A file of the plugin that your game uses is exported, with everything it needs in turn. The line names the file of yours that asks for it. A sheet saved as a `.tres`, or a sheet theme, needs nearly the whole plugin, but only when something of the game names it or its folder. A script that builds a path from where it or its scene is saved (`scene_file_path.get_base_dir()`) can mean any of them, so all of them count then.
- **The plugin is switched off.** Then it cannot leave anything out, and its files are exported again. Open **Project > Export**, choose the preset, and on its **Resources** tab write `addons/eventforge/*, addons/eventsheet/*` in the field for filters that exclude files. `addons/*` is shorter and does the same when no other plugin in that folder is part of your game.
- **The smallest export.** That filter also helps with the plugin on: without it, Godot still writes the names of the plugin's classes into the game, about 0.2 MB. Do not use it when the game needs a file of the plugin, because a filter leaves out everything it matches.
- **You want the files in the game.** Turn off **Project Settings > Eventsheets > Export > Leave Out Plugin Files** (`eventsheets/export/leave_out_plugin_files`; switch on Advanced Settings to see it).

---

## 6. Scenarios Where Clean Removal Matters

- **The jam is over and you are handing off the `.zip`.** A judge or teammate opens your project with no plugin installed; because every sheet already compiled to plain GDScript, the game boots and plays exactly as it did on your machine, with zero "missing addon" errors.
- **A client or publisher forbids third-party editor plugins in the delivered build.** You author everything with EventSheets, run Project Doctor, delete `addons/eventforge/`, `addons/eventsheet/` and `addons/eventsheet_library/`, and ship a repo that contains only stock Godot and your own generated `.gd` - the contract test proves nothing plugin-shaped leaked into runtime.
- **You are trimming the git repo before a public open-source release.** Removing the three addon folders drops tens of thousands of editor-only lines from the tree while your gameplay scripts stay byte-identical, so the published project is lean and self-contained.
- **A teammate on the project does not run the editor at all - they only touch code.** They pull, and the compiled sheets plus behavior packs under `eventsheet_addons/` are just ordinary classes to them; they never install the plugin and never hit a wall because of it.
- **You are evaluating EventSheets on a real project and want an exit ramp before committing.** Because removal is reversible and the code was always the source of truth, you can pull the plugin out mid-evaluation, confirm the game still runs untouched, and drop it back in later with nothing lost.
- **CI builds the shipping game on a machine that never had the editor plugin.** The headless export runs against the generated scripts alone; there is no autoload to register and no `EventForgeBridge` to resolve, so the pipeline stays clean and fast.

## 7. Tips and Common Mistakes

- **Run Project Doctor first, every time.** It recompiles every sheet. Do not delete anything until the check is finished and the line at the top of its window says **0 errors**.
- **Do not delete your autoload-sheet singletons.** They point at compiled `.gd` files, not at the plugin; removing them breaks the game. The plugin itself adds no autoload.
- **Behavior packs stay, and so does the runtime the rows call.** Everything under `eventsheet_addons/` is plain `class_name` GDScript the game uses at runtime; it is not part of the plugin. That includes the helper scripts at the top of that folder, which spawn, retire, world look, sound bus, vibration and sequence rows name by class. They are why those rows keep working after the plugin is gone, so keep every one your project has.
- **Legacy `.tres` sources are optional to keep.** Default `.gd` sheets stay editable as plain code; a `.tres` is only needed if you want to re-edit those specific sheets after re-installing.
- **Removal is reversible.** The code was always the source of truth, so re-installing the plugin recovers full sheet editing with nothing lost.
