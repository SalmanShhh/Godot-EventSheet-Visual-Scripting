# Making Your Own Editor Tools

An editor tool is a sheet whose events run inside Godot's editor while you build your game: rename the nodes you selected, check the level for what it is missing, put a button in the Inspector. You work in your own sheet. When the tool has to live in the editor (a panel, a menu item, a button), a small second sheet that is already written switches yours on and off. You never write that one.

This is the one guide for the whole subject, in the order a person needs it. The three tools it walks through are a showcase you can open and change: **Start page > New > Showcases > Editor Tools** opens a small level, and the tools are in `demo/showcase/editor_tools/`.

## Table of Contents

1. [Your first tool](#1-your-first-tool)
2. [Add it to the editor](#2-add-it-to-the-editor)
3. [Change the scene safely](#3-change-the-scene-safely)
4. [Let Godot run it](#4-let-godot-run-it)
5. [Tools to copy](#5-tools-to-copy)
6. [Extending EventSheets itself](#6-extending-eventsheets-itself)

---

## 1. Your first tool

Open **Menu > Sheet > New editor tool** (it is also on the Start page and in Godot's own Create New window). One window asks "What do you want to make?" in three groups: a chore I run myself, something added to the editor, something that runs by itself. Each choice has one plain sentence, and the one you select names its Godot class. For a first tool pick **One-click chore**.

![The New editor tool window, with all fifteen editor shapes in three groups](images/new-sheet-editor-tool-shapes.png)

The sheet opens as the events it will be once saved. Press **Run now** (Ctrl+Shift+X) on the head bar. The first press asks for a name in one small window, saves the tool in `res://tools/` and runs it; tick **List it in Godot's Command Palette** and the tool is also in the palette (Ctrl+Shift+P) from any workspace, with no sheet open. What the tool printed is in **Output** on the same bar, and an error names the event it came from.

**Ask for values.** Tick **Show in the Inspector** on a variable of the chore and Run now asks for it. The Number Selection tool in the showcase has two, a prefix and a start number: select the crates in the level, press Run now, type a word and a number, and the form is filled in with what you used last time. Godot's File > Run runs the same tool with the values written in the file, because the form belongs to the sheet and nothing is added to the script.

## 2. Add it to the editor

A panel, a menu item and a button in the Inspector all need Godot to be told about them, which is what a plugin does. Pick the shape in the same window and the starter makes the whole folder for you the first time you press **Enable plugin**: it asks for a name once, then writes `res://addons/<name>/` with

- your sheet (`panel.gd` for a panel, `<name>.gd` for an add-on),
- for a panel, `panel.tscn`, a scene with a label and a button already wired to your sheet,
- `plugin.gd`, already written: it makes the dock, hangs your scene in it and takes it down again.

![The Dock panel starter: your sheet for the panel's button](images/editor-tool-dock-panel-skeleton.png)

Your sheet is the one that opens, because that is where the work is. **Enable plugin** and **Reload** are on both sheets. Change how the panel looks in Godot's scene editor, add events to your sheet, press Reload.

The Level Checklist tool in the showcase is a dock made this way: the button asks the open scene whether it has a player, an exit and a camera. The Dock panel puts it beside the Scene dock; the Bottom panel starter is the same with the bottom row as the place.

The same two-file layout is used for an **Inspector add-on**, a **Context menu item**, a **Thumbnail maker** and a **Debugger panel**: your sheet holds only what the add-on does, and the `plugin.gd` beside it registers it. The rows that do the registering are under **Editor Tools: Panels & menus** in the picker: Make Panel, Add Panel, Remove Panel and Add Scene for a panel, and an Add and a Remove row for each kind of add-on. For controls only known while the tool runs, such as one tick per file found, there are Add Label, Add Button, Add Text Box, Add Tick and Add Slider; a column or a row is Add New Node with the type VBoxContainer or HBoxContainer.

Panels use `EditorDock` and `add_dock`, which Godot added in 4.6, so a project that uses them needs Godot 4.6 or later. The older Add Dock and Add Bottom Panel rows still work in sheets that already use them and are no longer offered in the picker.

![An editor plugin sheet: the identity bar carries Reload, Output and Enable plugin](images/editor-tool-bar.png)

## 3. Change the scene safely

A tool that edits your scene should be one Ctrl+Z away from undone. The **Undoable** rows (Set Property, Add Node) write each change as a step in Godot's own undo history, and the Doctor's Tool edits section warns when a tool changes your scene without them. Snap Selection in the showcase is a chore that moves every selected 2D node onto a 16 pixel grid, and one Ctrl+Z puts every node back. To put a tool like it in Project > Tools, pick **Tools menu item** in the New editor tool window: the plugin adds the entry when it is switched on and removes it when it is switched off.

Everything On plugin enabled adds, On plugin disabled must take away again, or the editor keeps a panel nobody owns. The starters already pair them, and the rows read as plain sentences so a missing half is easy to see.

## 4. Let Godot run it

Some tools should not wait for a button. An **Importer add-on** runs when files are imported and an **Export hook** runs when the project is exported. A **Command tool** is a sheet the Godot binary runs from a terminal with `--script`, with arguments and no editor, which suits a nightly check. A **Test sheet** holds check rows and a verdict, and Tools > Run Tests runs it. They are all in the same window under "something that runs by itself" and "a chore I run myself".

## 5. Tools to copy

- The **Editor Tools showcase** (`demo/showcase/editor_tools/`) has the three tools above on a small level: Number Selection (a chore that asks for values), Level Checklist (a dock with its own scene) and Snap Selection (a chore that edits with undo). The two chores run from their own sheets with Run now. Level Checklist is a plain plugin folder: copy `level_checklist` into `res://addons/` and tick it in Project Settings > Plugins. Its `plugin.gd` hangs the scene from the showcase folder, so leave that folder where it is.
- The [Editor Tools guide](GUIDE-EDITOR-TOOLS.md) has eighteen worked tools as events, from a scene census to a loot-odds check, and the full list of rows.

## 6. Extending EventSheets itself

Tools can also reach the plugin's own public API to add a Command Palette entry, ship a Project Doctor check, register a new row type or generate whole sheets from code. That is the [Making Editor Tools from Code](GUIDE-BUILDING-EDITOR-TOOLS.md) guide.
