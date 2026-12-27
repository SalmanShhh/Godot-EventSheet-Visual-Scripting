# Saving and Loading Your Game

Almost every game needs to remember something between play sessions: the player's coins, their level, which doors they have opened, how far an idle factory has ticked while they were away. Godot EventSheets ships a complete save-and-load workflow that handles all of this with plain, readable data and almost no wiring. This guide explains how the pieces fit together and walks through more than twenty concrete recipes you can copy into your own project.

The whole system is built on one small idea, the save-state seam, and one drop-in addon, the Save System. Once you understand those two things, everything else is a variation on the same pattern.

## Table of Contents

- [Core concepts](#core-concepts)
  - [The save-state seam](#the-save-state-seam)
  - [The persist group](#the-persist-group)
  - [The lifecycle broadcast](#the-lifecycle-broadcast)
  - [Targeted saving vs whole-game saving](#targeted-saving-vs-whole-game-saving)
  - [The six save formats](#the-six-save-formats)
  - [Is this save newer or older?](#is-this-save-newer-or-older)
  - [The first time in THIS save](#the-first-time-in-this-save)
  - [Save Studio](#save-studio)
  - [Where a file goes: user:// and res://](#where-a-file-goes-user-and-res)
- [Use cases](#use-cases)
- [Other use cases](#other-use-cases)
- [Tips and common mistakes](#tips-and-common-mistakes)

## Core concepts

### The save-state seam

Every stateful bundled addon exposes two plain methods:

- `save_state() -> Dictionary` returns a plain-data snapshot of everything the addon is tracking at runtime.
- `load_state(state: Dictionary)` puts that snapshot back, tolerating missing keys so an old save never crashes a newer build.

There is no base class to inherit from and nothing to register. The Save System recognises these methods by duck typing: it simply asks each node `has_method("save_state")` and, if the answer is yes, calls it. That means any node can join the convention, including your own scripts. Add the two methods to a script you wrote and the Save System will snapshot and restore it exactly the same way it handles the bundled packs.

The following bundled packs already ship the seam, so their state is savable out of the box:

StatForge (buffs and stats), Health, Currency Ledger, Skin Vault, Timer, State Machine, Idle Generator, Click Power, Boosts, Upgrades, Prestige, Milestones, Weapon Kit (ammo), Storylet Weaver, Loot Table (pity counters), Advanced Random (RNG seed and state), Proc Room (run state), and Abilities (cooldowns and stacks).

### The persist group

The Save System has an Inspector property named `persist_group`, which defaults to `"persist"`. Any node you place in that scene-tree group is automatically included when the whole game is saved or loaded. You add a node to the group the ordinary Godot way, either through the Node dock's Groups tab in the editor or by calling `add_to_group("persist")` in a sheet. When Save Game runs, the Save System snapshots every node in the group by calling its `save_state`, and it also walks that node's behavior children so the behaviors attached to it are captured too. Load Game reverses this, matching each snapshot back to its node by node path. This is the zero-row path to whole-scene persistence: mark the nodes that matter, and saving just works.

### The lifecycle broadcast

Save Game and Load Game do not only touch the persist group. They also broadcast triggers so that every event sheet in your project can contribute its own piece of the save:

- **On Before Save** fires at the start of Save Game, giving each sheet a chance to write its values with Save Number, Save Text, or Save Value before the file is committed.
- **On Save Written** fires after the file has been written, which is the right moment to flash a "Game saved" message.
- **On After Load** fires at the end of Load Game, once every snapshot has been restored, so sheets can read their values back with Load Number and friends and refresh the interface.

Because these are ordinary triggers, saving is never centralised in one giant sheet. Each system writes and reads its own data close to where that data lives.

### Targeted saving vs whole-game saving

There are two ways to save. Whole-game saving (Save Game and Load Game) captures the entire persist group plus everything the On Before Save sheets write, all in one file. Targeted saving captures one specific thing on demand:

- **Save Node State** and **Load Node State** persist a single node together with its behavior children, under a key you choose.
- **Save Group State** and **Load Group State** persist every node in a named scene-tree group, matching each one back by node path on load.
- **Save Singleton State** and **Load Singleton State** persist an autoload addon by its autoload name, for example `CurrencyLedger`.

Targeted actions are ideal when you want to snapshot one enemy, one squad, or one global system without saving the entire game.

### The six save formats

The `format` Inspector property picks how bytes hit the disk. All six round-trip through the same actions and preserve exact types, so you can switch formats without changing a single sheet:

- **config** is Godot's ConfigFile format and the default. It preserves full Variant fidelity, so integers stay integers and Vector2 stays Vector2.
- **json** produces human-readable text, which is perfect for modding and hand-editing. Variants that JSON cannot represent natively, such as Vector2 and Color, are wrapped so they round-trip exactly, and integers are wrapped too so a whole number stays an integer instead of reloading as a float (floats, strings, and booleans stay bare, so the file is still easy to read).
- **binary** uses compact `store_var` output. It is small and fast but not meant to be hand-edited.
- **csv** writes spreadsheet-friendly `key,value` rows and can also load a CSV you authored by hand, which makes it handy for balancing tables.
- **ini** writes a plain, portable `[section]` header with `key=value` lines. It is the format other tools and INI libraries can read the structure of, while still preserving exact types.
- **xml** writes structured `<entry key="...">value</entry>` tags inside a `<save>` root. It is the pick when a pipeline, importer, or external tool expects XML.

Related Inspector properties: `encryption_key` (any non-empty value turns on encrypted saves, and covers the slot picture too), `slot` (which numbered file to use), `save_directory` (defaults to `user://`), `file_pattern` (the filename template, which must contain `{slot}`), `section` (the section/namespace name), `autosave_interval` (seconds between automatic saves, `0` means off), `save_version` (the shape number this build writes - see "Shipping an update that changes the save" below, `1` means nothing to migrate), and `backup_count` (how many earlier versions of each slot to keep, `0` means off).

### A load menu that never loads the game

A save file carries a small **card** beside the game's own keys: the header a menu tile shows. **Set Slot Detail** writes one line of it (chapter, hero name, percent), **Slot Detail** reads one line of ANY slot straight off disk, and **Slot Playtime** answers with the seconds that slot has been played - the pack accumulates that itself, per slot, so nobody wires a timer. **Capture Slot Thumbnail** photographs the viewport into a picture beside the save (which Copy Slot brings along and Delete Slot takes away), and **Slot Thumbnail** hands it back as a texture. Nothing here loads a game or applies anything, so a menu can draw every tile from one pass.

`For Each Saved Slot` is that menu as one row: it runs its actions once per slot that has a file, with the slot number to hand. **Copy Slot** branches a save onto another slot, and **Slot Path** gives out the path the pack uses so File Size or Read Save File can work on it.

### An autosave the sheet can veto

Connect **On Autosave Due** and the interval stops saving by itself: the trigger fires instead, and the event's conditions decide whether now is a good moment (mid boss phase, mid cutscene). With nothing connected the pack saves on the interval exactly as it always did. In the not-now branch, **Delay Autosave By** defers the beat without dropping it, **Pause Autosave** / **Resume Autosave** hold and release the clock, **Seconds Until Autosave** feeds a countdown pip, and **Safe To Save Now** answers whether writing right now would lose nothing.

### Shipping an update that changes the save

Bump `save_version` whenever your saved data changes shape. Load Game then fires **On Save Needs Upgrade** for every older file BEFORE anything reads it, handing your rows the raw record and the version that wrote it. Fix it with the record rows (**Data Is Older Than Version**, **Rename Field**, **Stamp Data Version**), then finish with **Use Upgraded Save** - the one write that stamps the file as current, so the trigger stops firing for it. **Slot Save Version** asks what wrote a slot. An ordinary write never stamps: a settings save from the main menu cannot mark an un-migrated file as migrated.

### Is this save newer or older?

"Newer" has three meanings, and each has its own row:

- **The shape of the data.** `save_version` in the Save System's Inspector is a number you raise by hand when saved data changes shape. **Slot Save Version** reads it, and **On Save Needs Upgrade** fires for an older one.
- **The version of the game.** Set it once in **Project Settings > Application > Config > Version**, for example `1.4.0`, and raise it for each release. Every save records it by itself, also a single Save Value. **Slot Game Version** reads it. Versions compare number by number: `1.10.0` is newer than `1.9.0`, `1.2` equals `1.2.0`, and `1.0.0-beta` is older than `1.0.0`. An empty version, or a text that is not a version like these, is never newer.
- **The time.** Every save records it too. **Slot Saved Time** gives it as a Unix time, like **Slot Modified Time**. The difference: the recorded time stays right when the file is copied or synced.

A load menu needs no Load Game for any of this. Inside **For Each Saved Slot**, write **Slot Game Version** and **Slot Saved Time** on the tile, and disable the button when **Slot Is From A Newer Version** is true. That condition is true when the game version or the Save Version in the file is above this game's, and false again once this game has gone on with the slot and saved it. It never looks at the time.

If the player loads a newer save anyway, **On Save Is From A Newer Version** fires inside Load Game before anything is applied. **Stop This Load** in that event leaves the save alone: nothing is loaded, **On After Load** does not fire, and nothing writes over that slot until the game goes on with it (a load that is not stopped, Start New Run, Delete Slot, Restore Slot From Backup or a copy onto the slot). Run it in the event itself, before any wait. Without it the load goes on, and **On Save Needs Upgrade** comes next when the file has a lower Save Version. A game that does not use the trigger loads a newer save as it always did, with one warning in Output.

One value saved from the main menu, such as the volume, makes this game the last one that wrote the file, but the slot still counts as newer until the game goes on with it: a full Save Game, or any save after a load that was not stopped. From then on the slot is this game's own and later sessions load it without a question, also when the file has a higher Save Version. **Slot Save Version** still gives that higher number, because it says which shape the data has. When the newer version of the game saves the slot again, it counts as newer again. Saves made before the pack kept this record answer with an empty version and a time of 0, and are never newer by game version.

### When a save goes wrong, out loud

A failed read has always refused to overwrite a good file; now it says so. **On Load Failed** and **On Save Failed** carry a plain sentence, **Slot Is Readable** and **Slot Problem** answer for one tile (the tooltip on a greyed-out Continue button), and **Last Save Problem** holds the most recent failure - and clears itself the moment a save or load works again.

### Autoloads, backups, and what the file costs

**Save All Addons** snapshots every autoload exposing the `save_state` seam, each under its own autoload name, with no list to maintain; **Load All Addons** puts them back and **Addon Saves Itself** (or `For Each Saveable Addon`) tells you which packs take part. The current scene is deliberately not one of them - scene state belongs to the persist group, keyed by node path.

Every write copies the slot's previous bytes into a ring beside the save, two versions deep unless you change `backup_count` (set it to `0` to turn backups off), so one bad write never costs the save before it. **Restore Slot From Backup** puts an earlier version back (`1` is the save before this one), reading the backup back first so a damaged entry leaves the live slot alone; the current file is backed up before the swap, so a restore is never one-way. **Slot Backup Count** and `For Each Backup Of Slot` report the ring. **Never Save This Key** keeps a throwaway key out of every write, **Save Size** gives the file's real byte count, and **Save Report** ranks the heaviest keys.

### New Game Plus

**Carry Value Into Next Run** marks the keys that survive (unlocked skins, a best time, the settings), then **Start New Run** wipes the slot, writes back only those, bumps the run counter and fires **On New Run Started**. **Run Number** is `1` on a fresh save, `2` after the first NG+.

### The first time in THIS save

A save remembers more than the numbers a Save Value row writes. It remembers what the player has
already met: the first kill of a kind, the room they have already walked into, the tutorial they have
already been shown. Four builtin rows on the **Run Context** shelf ask the save that question, so
none of it needs a variable of its own.

- **First Time In This Save** (Name) is true the FIRST time this save reaches that name, and never
  again for that save.
- **Has Seen** asks the same question without using it up - the row a codex page or a greyed-out list
  entry wants, because drawing a list asks a hundred times a frame.
- **Mark Seen** and **Forget Seen** are the write half: a story flag carried over from the previous
  chapter, a debug key, a chapter that resets its own flags.

The Name is an expression, which is what makes one row cover a whole bestiary: `"kill:" + kind` is
one memory per kind of enemy.

**Where the memory lives, and the one thing to know.** With the Save System registered as the
`SaveSystem` autoload, these rows write a `seen:` key into the SLOT. Each save answers for itself, and
Start New Run clears them along with everything else in the slot - which is exactly what New Game Plus
wants, since a second playthrough should get to discover things again. Without that autoload they fall
back to `user://remembered.cfg`, the same file the per-machine **Only Once Ever** row uses. They still
work there, but they answer a different question from the one on the label: one answer for the whole
computer, and nothing clears it. The Project Doctor says so once per script as a NOTE rather than a
warning, because a single-save game may have chosen that deliberately.

**Which of the two you want.** Only Once Ever is per COMPUTER, in a file beside the game: the right
row for a first-launch hint. First Time In This Save is per SAVE: the right row for anything a new
game should see again.

### Reading a whole save

Beyond reading one key at a time with Load Value, three helpers read a save in bulk:

- **Read All** returns the whole active slot as one Dictionary - every key and value at once.
- **List Save Keys** returns the keys in the active slot, so you can loop them (for a debug dump, a save-migration pass, or a "what's in this file" inspector).
- **Read Save File** reads ANY save file at a path in a given format (`config`, `json`, `binary`, `csv`, `ini`, `xml`, or blank to use the active format) and returns its Dictionary. Point it at an imported save, a backup, or a file another tool wrote.

### Save Studio

Save Studio is a tool window you open from the editor's Tools menu (it is titled "Saving Your Game"). It has three tabs (for a full walkthrough, see the "Using the Save Studio" guide):

1. **What Gets Saved** gives each variable of the open sheet a Save and Load choice (Never, Auto, Load only, Save only, Manually) and writes the `save_state` / `load_state` pair for it. The documentation button on its Object row opens the page that says which step writes which file.
2. **Save File** holds the Save System node's own settings (file format, folder, encryption key, backups, autosave interval), and a button that keeps the node in a scene.
3. **Save Slots** lists the slot files in `user://` with what the chosen one holds, opens the folder, copies a slot out and deletes one. **Not in a file**, its second group, shows what the selected node or a bundled pack would save.

The files that live apart from the slots - options, key bindings, graphics - and the rows that write them are described in the Player settings section of the "Using the Save Studio" guide.

### Where a file goes: user:// and res://

Everything above is about a GAME SAVE, and a game save is the Save System addon's job: it picks the slot, the format and the folder for you, and you never type a path. The Files vocabulary is for the other kind of file - a level you export, a log you write while testing, a CSV a designer drops in, a screenshot the player asks for. Reach for Save Value and Load Value for progress; reach for Write Text File and Read Text File for a file you chose the name of yourself. Neither one duplicates the other, and a save written through Write Text File loses the slots, the backups and the format conversion that come with the seam.

Once you are typing a path, there are exactly two places to type it, and the difference is the single commonest way a game that runs perfectly here fails on the first machine you send it to:

| Place | What it is | Writable? |
| --- | --- | --- |
| `user://` | The player's own folder, one per player. Survives the game being updated. | Yes - this is where a game writes |
| `res://` | The game's own files, packed into the build. | No - READ-ONLY once exported |

`res://` is a folder while you are in the editor and a packed archive afterwards, so a write there works every time you test it and silently does nothing in an exported build. Every path field in the Files vocabulary says which of the two you are in, under the box, as you type; the Parameters strip adds where `user://` really lives on each desktop platform, and the **Open The Player's Data Folder** action opens that folder on the player's machine while the game runs.

![The Write Text File parameters window: the Path field holding "user://save.dat" with a muted lead under it naming the place the path is in, and a help strip explaining both places, user:// and res://](images/file-place-field.png)

The Doctor's **Files** section runs seven checks over your project. Three of them are about a path that will not work, and each carries a one-click fix that shows you the before and the after and lands as a single undo step:

- **A write aimed at `res://`** - the export trap above. The fix rewrites the path under `user://`.
- **An absolute path** (`D:/games/...`, `/home/...`) - a folder that exists on one computer and on no other. The fix rewrites it under `user://`.
- **An unguarded read of `user://`** - the first run of a game has no save, no settings and no log, and Godot answers a missing file with empty text rather than an error. This one is a note, not a warning, and its fix is a respelling: **Read Text File (or a fallback)** takes what to use when the file is missing as its second parameter, and compiles to the `file_exists` check written into the line where you can see it. Leave that second parameter blank and it compiles to the plain read, unchanged.

The other four are about content that came from outside the game rather than about the save system, so they live where that story does: three trust checks about a path handed to `load()` or built into a scene, and a note about a folder watch nothing ever stops. [Files and Folders](GUIDE-FILES-AND-FOLDERS.md) has all seven with what each one can and cannot see.

The guard is never behind your back. Opened as a sheet, a guarded read reads as the question and its two answers, with the exact line of code echoed beside each row:

![A sheet that reads a save file only when it exists: Set data to text of file user://save.dat under the condition that the file exists, a make directory row under Else, then the write as plain rows](images/file-guarded-read.png)

**Write Text File (in a folder)** covers the other half of the same lesson: Godot will not create a folder on the way to opening a file, so a write into `user://runs/latest.txt` fails until something makes `runs`. The row carries the choice - make the folder first, or the folder is already there - and the `make_dir_recursive_absolute` line it adds is emitted above the write and shown on the row, never behind your back.

## Use cases

### 1. Persist coins and score across sessions

In a sheet that reacts to picking up a coin, add one to your running total, then on the same frame or at a checkpoint call `SaveSystem: Save Number` with a key like `coins`. When the game starts, in an On Ready or menu sheet call `SaveSystem: Load Number` with the same key and feed the result back into your coin counter. This is the smallest possible save loop and a good first thing to wire up.

### 2. Persist the whole scene with the persist group

Select the nodes that hold meaningful state (the player, movable crates, opened chests) and add each of them to the `persist` group through the Node dock's Groups tab. Now a single `SaveSystem: Save Game` snapshots all of them and their behavior children, and `SaveSystem: Load Game` restores every one by node path. You did not write a save row per object, and adding a new persistent object later is just a matter of dropping it into the group.

### 3. Save one enemy's StatForge buffs

When a boss reaches a scripted pause, call `SaveSystem: Save Node State`, target the boss node, and give it a key such as `boss_alpha`. Because Save Node State walks the node's behavior children, the StatForge behavior riding on that boss is captured, so its active buffs, stacks, and modified stats are all in the snapshot. Later, `SaveSystem: Load Node State` with the same node and key brings the exact buff situation back.

### 4. Save an entire squad at once

Put every unit in your party into a scene-tree group named, for example, `squad`, then call `SaveSystem: Save Group State` with that group name. Every unit's node, plus each unit's Health, StatForge, and Weapon Kit behaviors, is written in one call. `SaveSystem: Load Group State` restores the whole squad, matching each snapshot back to its unit by node path, so a mid-mission save captures the party's full condition.

### 5. Persist an autoload economy with the Currency Ledger

If your game routes money through the Currency Ledger autoload, you do not need it to be in any scene group. Call `SaveSystem: Save Singleton State` with the autoload name `CurrencyLedger`, and the ledger's balances are snapshotted through its `save_state`. On load, `SaveSystem: Load Singleton State` with the same name restores every account. This keeps global economy state out of your scenes entirely.

### 6. Keep idle and incremental progress across a restart

Idle and incremental games lean hardest on saving. Add the Idle Generator, Upgrades, Prestige, and Milestones addons to the persist group (or save them as singletons if they are autoloads), then call `SaveSystem: Save Game`. Each pack's `save_state` records its own numbers: generator rates, purchased upgrades, prestige multipliers, and completed milestones. On the next launch, `SaveSystem: Load Game` restores all of it so the player picks up exactly where they left off.

### 7. Remember weapon ammo between levels

The Weapon Kit behavior seams its ammo counts. Before a level transition, call `SaveSystem: Save Node State` on the player (or Save Game if the player is in the persist group). The player's Weapon Kit behavior child is captured, so magazine and reserve counts survive. On the next level's load, the ammo comes back rather than resetting to full.

### 8. Restore a State Machine's current state

The State Machine behavior reports its current state through `save_state`. When you save a node that carries a State Machine (via Save Node State or the persist group), the active state name is stored. On load, `load_state` puts the machine back into that state, so a guard that was mid-patrol resumes patrolling rather than snapping back to its idle default.

### 9. Keep RNG deterministic across save and load

Add the Advanced Random autoload to your save (as a singleton with `SaveSystem: Save Singleton State`, or in the persist group). Its `save_state` records the seed and the current generator state. When you later load, `load_state` restores that exact position in the random sequence, so a loaded game produces the same rolls it would have produced without the interruption. This matters for reproducible runs and for fair daily challenges.

### 10. Save roguelike run state with Proc Room

Proc Room seams the current run's state. At the end of each room, call `SaveSystem: Save Game` (with Proc Room in the persist group or saved as a singleton) so the run's layout progress and flags are recorded. If the player quits mid-run, `SaveSystem: Load Game` on next launch resumes the same run instead of forcing a fresh seed. Pair this with use case 9 so the enemy rolls also stay consistent.

### 11. Switch a save to JSON for modding

If you want players to open and tweak their saves, set the Save System's `format` Inspector property to `json`. Every save and load action behaves the same, but the file on disk becomes readable text. Vector2 and Color values are wrapped so they round-trip exactly, and integers are wrapped so they stay integers rather than reloading as floats, so your saved values come back with the same types you wrote.

### 12. Export a CSV for a balancing spreadsheet

Set `format` to `csv` (or export a slot to CSV from Save Studio's Save Slots tab) to get `key,value` rows you can open in any spreadsheet program. Designers can eyeball economy numbers, adjust them, and because CSV also loads hand-authored files, feed a tuned table straight back into the game.

### 13. Ship with compact binary saves

For a shipping build where you do not want players hand-editing progress, set `format` to `binary`. This uses `store_var` for a small, fast file that is not meant to be edited by hand. Your sheets do not change; only the on-disk representation does.

### 14. Turn on encrypted saves

Set the `encryption_key` Inspector property to any non-empty string and every save is written encrypted with that key, and loaded transparently with it. This raises the bar against casual save tampering. Keep the key stable across builds, because a save written with one key cannot be read with another.

### 15. Offer three save slots

Expose three buttons in your menu, each of which sets the Save System's `slot` property (0, 1, or 2) before calling Save Game or Load Game. Because `file_pattern` contains `{slot}`, each slot writes to its own file such as `save_0.cfg`. The player can keep three independent playthroughs without any of them colliding.

### 16. Build a save and load menu

Populate a slot menu with `SaveSystem: List Slots` to discover which files exist, and call `SaveSystem: Slot Modified Time` on each to show a "last played" timestamp next to it. When the player clicks a slot, set `slot` and call Load Game. This turns the raw file list into a friendly, informative picker.

### 17. Gate a Continue button on Slot Exists

On the main menu, call `SaveSystem: Slot Exists` for the player's current slot. If it returns false, disable or hide the Continue button so a fresh player is not offered a save that is not there. If it returns true, enable Continue and wire it to Load Game. This is a two-row way to make the menu feel correct.

### 18. Autosave on a timer

Set the `autosave_interval` Inspector property to a number of seconds, for example `120`, and the Save System will automatically run a save on that cadence, firing On Before Save first so every sheet contributes its state. Set it back to `0` to turn autosave off. This gives you crash protection without a single autosave row in your sheets.

### 19. Create checkpoints

At each checkpoint trigger in a level, call `SaveSystem: Save Game` (or Save Node State on the player if you only want to snapshot them). Because On Before Save broadcasts to every sheet, the checkpoint captures the full game state at that moment. On death, call Load Game to send the player back to the last checkpoint with everything as it was.

### 20. Add save support to your own sheet

Open Save Studio from the Tools menu, stay on What Gets Saved, and give the variables worth keeping a Save choice - Auto for progress that should come back by itself, Manually for what only Save Game should write. Saving the sheet writes a matching `save_state` and `load_state` pair into its script. From that moment your node is part of the seam and the Save System will snapshot it exactly like a bundled pack.

### 21. Preview a format before committing

Before you settle on a format, open Save Studio's Save File tab, choose a format, and hover the dropdown. Its tooltip shows the file name and a sample of what lands on disk. This lets you compare config, json, binary, csv, ini, and xml side by side and pick the one that fits your modding, size, and readability goals without touching your project.

### 22. Convert an existing save between formats

If you started in config but decide you want readable json, open Save Studio's Save Slots tab, select the existing slot, and use **Copy To...** with the target format's ending. Save Studio reads the current file and writes it out converted, so you migrate a real save without regenerating the game state by hand.

### 23. Combine custom On Before Save rows with automatic persistence

You do not have to choose between the persist group and manual saving. Put your physical objects in the `persist` group so their positions and behaviors snapshot automatically, and in the same project respond to On Before Save with Save Number and Save Text rows for the loose values that do not belong to any node, such as the current quest name or difficulty setting. One Save Game call captures both, and On After Load lets your sheets read the loose values back.

### 24. Persist Loot Table pity and Storylet Weaver history

Add the Loot Table and Storylet Weaver addons to your save (persist group or singletons). Loot Table's `save_state` records its pity counters so a player who was close to a guaranteed rare does not lose that progress on reload, and Storylet Weaver's snapshot keeps which story beats have already fired so the narrative does not repeat itself after a load.

### 25. Write portable INI or XML saves for external tools

Set `format` to `ini` when another tool or an INI library needs to read your save's structure, or to `xml` when a pipeline expects XML. Both keep exact types (an integer stays an integer, a Vector2 stays a Vector2), so switching to them costs nothing on the Godot side while giving you a file shape other software understands.

### 26. Read a whole save at once for a debug panel or migration

Call Read All to pull the entire active slot into one Dictionary, or List Save Keys to loop the keys. This is the fast way to build a "what's in this save" debug panel, dump a slot to the output log, or run a one-time migration that rewrites old keys into a new shape before saving again.

### 27. Import a save file that another tool or an older build wrote

Point Read Save File at any path and pass the format it was written in (or leave the format blank to use the active one). It returns that file's Dictionary without touching the active slot, so you can inspect a backup, accept an imported save, or read a file from a companion app and copy the values you want into the current game.

### 28. Read a dropped-in save without knowing its format up front

When a player imports a save file and you do not know how it was written, call Save File Format to detect it (config, json, binary, csv, ini, or xml), then hand that result straight to Read Save File. Or branch with the Save File Is Format condition - "if the file is xml, run the XML import path" - and use Save Format Is to check what the game itself is currently set to write. Together these let a load flow accept whatever file it is handed instead of assuming one format.

### 29. Give a first kill, a first room and a tutorial back to a new game

Reach for First Time In This Save rather than a saved boolean per thing. The memory is in the slot, so
Start New Run clears it and a second playthrough gets its first kill back, and the Name is an
expression, so one event covers every kind of enemy in the game.

```
On enemy died  kind
  Condition: First Time In This Save  ( "kill:" & kind )
    -> Codex: Discover  "enemies", kind
    -> Set Text  Banner, "First " & kind & " defeated"
```

Ask it again later without spending it with Has Seen, and hand it over by hand with Mark Seen when a
chapter is meant to start already knowing something.

## Other use cases

- **Skin selection.** Save the Skin Vault addon so a player's chosen and unlocked cosmetics survive a restart.
- **Click Power upgrades.** Include Click Power and Boosts in the persist set so a clicker game remembers earned multipliers and active boosts.
- **Timers that keep running.** Persist a Timer behavior so a countdown resumes at the correct remaining time rather than restarting.
- **Ability cooldowns.** Save the Abilities behavior so cooldowns and charge stacks are exactly where the player left them.
- **Quick settings persistence.** Use Save Value and Load Value for a handful of options such as volume or control scheme without any addon at all.
- **Has-key branching.** Call Has Save Key to decide whether to show a first-run tutorial or jump straight into the saved game.
- **Deleting a slot.** Wire a "Delete save" menu button to Delete Slot so players can wipe a playthrough cleanly.
- **New Game Plus.** Save a singleton economy, start a fresh scene, then load that singleton state to carry currency into a new run.
- **Per-boss snapshots.** Use Save Node State with a distinct key per boss to bank each encounter's state independently.
- **A toast on write.** React to On Save Written to flash a brief "Saved" confirmation so the player knows it landed.
- **Refresh the HUD after load.** React to On After Load to repaint health bars and counters from the freshly restored values.
- **Directory tidiness.** Point `save_directory` at a subfolder so all slot files live in one place under `user://`.

## Tips and common mistakes

- **Keep your keys stable across versions.** The key you pass to Save Number or Save Node State is the contract with old files. If you rename a key in a later build, existing saves lose that value. Add new keys rather than renaming old ones, and let `load_state` tolerate the missing ones.
- **Node references are not saved, only plain data.** The seam snapshots plain values. A saved dictionary should never contain a live node, a Callable, or another non-data object. If you need to remember which node something pointed at, store a stable identifier such as a name or path and re-resolve it after load.
- **The persist group is matched back by node path.** On load, each snapshot is reunited with its node by that node's path in the scene tree. The node must already exist at the same path when Load Game runs, so restore into the same scene layout you saved from, or spawn the nodes before loading.
- **All six formats preserve exact types.** An integer comes back as an integer, a float as a float, a Vector2 as a Vector2, in every format including json, csv, ini, and xml. You do not need to convert numbers on load. If you hand-edit a json save, note that a value you write as a wrapped object is how the system stores an integer or a rich type.
- **`save_state` must return plain data only.** When you write your own `save_state`, build the dictionary from numbers, strings, booleans, arrays, dictionaries, and the wrapped Variants the system understands. Returning anything that cannot be serialised will break the save. Save Studio's What Gets Saved tab only offers plain-data variables, which is the easiest way to stay on the right side of this rule.
- **The Project Doctor nudges you when a stateful behavior has no seam.** If a behavior or autoload declares State (non-exported) variables but ships no `save_state`/`load_state`, the Doctor lists it as an info-level "save-support" finding, since that runtime state would not survive Save Game. It is advisory - transient state that does not need saving is fine to ignore - and the fix is a Save choice on those variables in Tools > Save Studio > What Gets Saved.
