# v0.22.0 - Every Script a Sheet

Open any script of the plugin, its tools, its behaviours or its showcases as an event sheet and none of its functions is a block of code any more. Tables, drawings and juice cards are typed resources you can edit in Godot's own Inspector, held keys and double presses are rows, and the screen effects cost less. The plugin also runs on Godot 4.8. **Godot 4.7 is now the oldest version it supports.** Please read "Before you upgrade" below.

## What you can do now

- **Open your scripts as events.** All 1,868 scripts of the plugin, its tools, the behaviours and the showcases open with no row and no function drawn as code, and save back byte for byte. In your own scripts a few kinds of line, such as a loop with a note behind its header, still open as an editable line of code.
- **Add what you mean.** The add window lists your open scene's own nodes, reads `player touches coin` or `if score greater than 10` with the values filled in, offers behaviours you have not added yet, and highlights nothing when no row says what you typed.
- **Learn GDScript on your own events.** Every row names the idea it is in GDScript. Write an event yourself in GDScript and have it checked, edit a selected event in the GDScript panel, or take one of eight short tours.
- **Use input gestures.** On Double Press, On Held For, On Tap, On Pressed Together, On Pressed In Order and more, on your Input Map's actions. Times and controls can come from a variable, a player option or a save.
- **Edit tables as typed resources.** Loot, random, price, stat, quest, skill and encounter tables, storylets, the plans of the UHTN Planner, Drawing Prefab shapes and juice cards are small resources with named, typed settings.
- **Add more feel.** New screen effects: directional, motion and radial blur, Invert, Ghosting and Double Vision. Each can play for a moment or stay on until you turn it off. New juice cards: Sound Speed, Grayscale and Position Shake. Bus Effect has six more ways, and a Vibrate card can repeat and pick its controller. Also Juice list files many objects share, effects on some 2D objects only, and Retro 3D, the look of the first 3D consoles.
- **Find a way.** Grid Pathfinding rows are new. Platformer Pathfinding gains patrols between marker nodes, crushers, hazard groups, one-way slopes, portals that follow nodes, and levels that build without freezing the game.
- **Save with more care.** Every save records the version of your game that wrote it, so an older game can leave a newer save alone.
- **Make editor tools start to finish**, with starters for docks, panels and Inspector add-ons, a form that asks for a tool's values, and a showcase.
- **Update your behaviours from the Behaviour library**, one at a time or all at once. Nothing is updated by itself.
- **On Godot 4.8**, the EventSheet tab can float as its own window, and new ray, point and shape checks fill a result you keep.

## Safer and calmer

- **Copy, cut and paste keep the whole event**: its loop, its `match`, its With node target, its comments and its breakpoint. Conditions and actions can be copied by themselves.
- **Text from somebody else cannot run a script.** A pasted event, pasted Juice cards or a script opened as a sheet can no longer make the editor run another script it names.
- **Quitting with only sheets unsaved asks about them and saves them.** When a scene or a resource is unsaved too, Godot does not name the sheets. Sheets left unsaved are offered at the next start.
- **Undo and redo say what changed and show it**, and a long sheet keeps its place when you zoom, switch tabs or edit.
- **Plain windows.** Most of the plugin's windows are shorter, without explaining paragraphs, and the toolbars are icons. Simple mode shortens the menus too.
- **Exports leave the plugin out.** An exported game no longer carries about 20 MB of plugin files. A file your game uses still ships, and one line in Output says so. **Project Settings > Eventsheets > Export > Leave Out Plugin Files** (Advanced Settings) turns this off.
- **Less work for the graphics card.** Among the screen effects only Blur still needs softer copies of the screen, and colour effects that follow each other share one pass.
- **A little faster.** The first sheet tab of a session takes 20.2 to 20.3 s in this repository's own large project; v0.21.0 was measured at 20.7 to 20.8 s. Building the rows of a large sheet takes about a third less time.

## Before you upgrade

1. Close Godot and **copy your project first**.
2. Replace the three folders `addons/eventforge/`, `addons/eventsheet/` and `addons/eventsheet_library/`.
3. Open the project, go to the EventSheet tab, open **Menu > Sheet > Behaviour library...**, press **Updates** and then **Update all**. Save open sheets, scenes and scripts first. A file you changed yourself looks like an old one there, and Ctrl+Z does not undo an update, so read the names first.
4. Play your levels again.

- **Godot 4.7 is the oldest version supported.** v0.21.0's README said 4.5.
- **Update all behaviours before you edit a table.** Old tables keep working. A table, drawing or Juice list moves to the new form on its first edit in the Inspector, from the Project Doctor or with **Turn table over** in the FileSystem menu, and a behaviour that has not been updated cannot read the new form.
- **A table that has moved leaves its old list empty.** A script of yours that reads `table.entries` and `row["item"]` has to read the new list, for example `table.drops` and `drop.item`. The Project Doctor names scripts that load such a table by its path.
- **Several repairs reach your game only when its behaviour is updated**, among them Save System making its save folder.
- **An updated behaviour can act a little differently.** Platformer Pathfinding changed most: agents may take other routes, and On Path Complete can fire a few frames later. Waits in juice cards count in real time when a game is started with `--fixed-fps` without Movie Maker.
- **The Timer behaviour has no `_process` any more.** A script of yours that extends `TimerBehavior` and calls `super(delta)` in its own `_process` does not load after the update. Remove that line.
- **Four inner classes of behaviours are renamed** so they cannot clash with an autoload of yours: `Walker`, `Mark`, `Beat` and `Storylet`. Only a script that names one of them needs a change.
- **Events copied in v0.22.0 cannot be pasted into an older version.** Events copied in v0.21.0 can be pasted into this one.
- **Whole functions can no longer be copied**, because parts of them were lost. In a sheet that is a script, Ctrl+/ switches off only events, groups, comments, conditions and actions; other rows switched off there used to vanish at the next save. The status line says why something is refused.
- No row, signal or exported variable of v0.21.0 is gone, and the code your sheets compile to keeps its form.

## Known limits

- The first sheet tab of a session is still slow in a large project, and each edit of a very long sheet (8,588 lines in our test) takes 10 to 17 s.
- Godot 4.7 can crash while it imports a project for the very first time, before anything of yours is open: 2 of 5 tries with the demos and behaviours in the project, and 3 of 5 with v0.21.0. Open the project again; the import goes on.
- A group with nothing in it disappears at the first save as a script. Put an event in it first.
- A signal event copied out of some scripts, such as the Carousel showcase, can be connected twice after the paste. Check the `connect` lines.
- Trying to copy a whole function is refused, but what you copied before is still there, so Ctrl+V pastes that.
- Q adds a comment without starting to type in it. Press F2.
- A `for` line typed in the add window is refused. Use For Each.
- Not tried: the editor on Linux and macOS, and web and phone exports. Automatic tests run on Linux.

## Tested

- The full test suite passes on Godot 4.7 and on Godot 4.8.
- Shortly before the release, all 397 scripts that v0.21.0 shipped as demos, behaviours and test files were read and written back byte for byte, and all 44 scenes of its demo project started without an error in a Godot 4.8 export pack made with the new plugin.
- A first hour on Godot 4.7, in the real editor with a new project, worked from switching the plugin on to taking it out again.
