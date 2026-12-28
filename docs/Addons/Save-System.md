# Save System - Slot-Based Persistence Any Sheet Can Write To

Save System is a Godot EventSheets behavior pack that stores your game's values to disk and reads them back, keyed by name. It is an **autoload singleton**: you add it to the project's autoloads once as `SaveSystem` ([Setup](#setup)), and from then on every sheet in your project calls its ACEs as `SaveSystem: Save Number`, `SaveSystem: Save Game`, and so on. There is no save object to pass around. A save file is just a bag of `key -> value` pairs living in one **slot** (each slot is its own file), and where those files go, what they are named, whether they are encrypted, and whether they are config, JSON, binary, CSV, INI, or XML is all set once in the Inspector. The headline trick is the lifecycle broadcast: calling **Save Game** fires **On Before Save** so every sheet writes its own piece, then confirms with **On Save Written**; calling **Load Game** fires **On After Load** so every sheet reads its own piece back. No sheet needs to know what any other sheet saves. This pack is itself an event sheet, so its deepest extension point is opening it and adding your own functions.

---

## Table of Contents

1. [Where this pack shines](#where-this-pack-shines)
2. [Core concepts](#core-concepts)
3. [Setup](#setup)
4. [ACE reference](#ace-reference)
5. [Reading it from expressions](#reading-it-from-expressions)
6. [Use cases](#use-cases)
7. [Tips and common mistakes](#tips-and-common-mistakes)

---

## Where this pack shines

- **Coins, score, and currency that survive a restart.** Write a running total with **Save Number** and read it back with **Load Number** on the next launch.
- **Multiple save slots.** Each slot is its own file, so a three-slot menu is just three values of the `slot` property and one **Save Game** call.
- **A proper save/load menu.** **List Slots** gives you the filled slots, **Slot Exists** checks one, and **Slot Modified Time** stamps each entry with when it was last written.
- **Options and settings.** Volume, difficulty, and toggles persist with **Save Number** / **Save Text** and reload with their **Load** partners.
- **Checkpoints and autosave.** Set `autosave_interval` in the Inspector and the pack calls **Save Game** for you on a timer, firing **On Before Save** first.
- **Quest flags and unlocked levels.** Store booleans and progress markers as numbers or text under stable keys.
- **Whole inventories and structured data.** **Save Value** writes any type - a Vector2 position, a Color, or an entire Dictionary - so a bag of items is one key.
- **Every sheet contributes its own state.** A dozen unrelated sheets each answer **On Before Save** by writing their piece and **On After Load** by reading it, with zero central "save manager".
- **A behavior's own runtime state persists.** Stateful packs across the project expose `save_state` and `load_state`, so a StatForge node's buff stack or a Health node's pools ride into the save with **Save Node State** - no manual key-by-key copying.
- **One node, group, or autoload in a single row.** **Save Node State** snapshots an object and every behavior on it, **Save Group State** snapshots a whole squad by group, and **Save Singleton State** snapshots an autoload economy by name.
- **Whole-scene persistence with no extra rows.** Drop nodes into the `persist_group` and **Save Game** snapshots them (and their behaviors) automatically, restoring them on **Load Game**.
- **Continue vs New Game.** **Slot Exists** or **Has Save Key** decides whether the Continue button lights up.
- **Deleting a save.** **Delete Slot** removes the active slot's file straight from a manage-saves screen.
- **Tamper-resistant saves.** Set an `encryption_key` in the Inspector and the files are written encrypted with no change to your sheets.
- **Debuggable, spreadsheet-friendly, or compact saves.** Switch the `format` Inspector property to `json` or `csv` for readable text you can diff and hand-edit, or to `binary` for a compact ship build.

---

## Core concepts

The model is small. Learn these ideas and the rest of the pack is just calling the right row.

**One shared singleton, called by name.** Save System is registered as the `SaveSystem` autoload, so there is a single instance for the whole game. Any sheet reaches it the same way: `SaveSystem: Save Number`, `Condition: SaveSystem  Has Save Key`, or the inline expression `SaveSystem.Load Number("coins")`. You never create or pass around a save object.

**A save is keys and values.** Everything you store lives under a string **key** you choose - `"coins"`, `"level"`, `"player_pos"`. Writing the same key again overwrites it. Reading a key that was never written gives you the default you pass in. Keep your keys stable across versions and match them exactly between the save and the load.

**Slots are separate files.** The `slot` Inspector property (0 to 9) picks which file you are reading and writing. Slot 0 and slot 1 never see each other's keys. To move to a different slot, set the `SaveSystem.slot` property before you save or load - there is no per-call slot argument on the write and read rows. The metadata rows (**Slot Exists**, **List Slots**, **Slot Modified Time**) take a slot number directly so a menu can inspect every slot without switching the active one.

**Two ways to write, two ways to read.** The direct rows write and read immediately: **Save Number**, **Save Text**, and **Save Value** flush a single key to the active slot's file the instant you call them, and **Load Number**, **Load Text**, and **Load Value** read a single key back. You do not need **Save Game** to persist one value - a direct **Save Number** is already on disk.

**The lifecycle broadcast is the headline.** **Save Game** is the coordinator. It fires **On Before Save** (so every sheet that answers it writes its own piece with the direct actions), snapshots the persist group, flushes the file, then fires **On Save Written** (your cue for a "Saved!" toast). **Load Game** is its mirror: it restores the persist-group snapshots, then fires **On After Load** so every sheet reads its own keys back with the direct expressions. This is what lets a large project save without any one sheet knowing what the others store - each sheet owns its slice of the save.

**Behaviors carry their own state through the save-state seam.** Stateful addons across the project - StatForge, Health, Currency Ledger, Skin Vault, Timer, State Machine, the incremental packs, Weapon Kit, and more - now expose two plain methods, `save_state() -> Dictionary` and `load_state(state)`. The Save System duck-types these: any node with a `save_state` method participates, no registration needed. This is what lets a behavior's internal runtime state - a StatForge node's buff stack, a Health node's pools - survive a save. Before the seam existed, that state lived only in the behavior and was unreachable by the key-value rows, so you had to copy each field out by hand; now **Save Node State**, **Save Group State**, and **Save Singleton State** capture it whole.

**The persist group saves a whole scene for free.** The `persist_group` Inspector property (default `"persist"`) names a scene-tree group. **Save Game** automatically snapshots every node in that group (and every behavior on those nodes, through the same `save_state` seam), and **Load Game** restores those snapshots before it fires On After Load. Whole-scene persistence therefore needs zero extra rows - you just add the nodes you care about to the group and let Save Game find them.

**Load takes a default.** **Load Value** takes an explicit `default_value` returned when the key is missing, which is exactly the first-run case. The typed conveniences bake their own default in: **Load Number** returns `0` when missing and **Load Text** returns an empty string. Pair a load with **Has Save Key** when you need to tell "saved a zero" apart from "never saved".

**Storage strategy lives in the Inspector, not your sheets.** Where files go (`save_directory`), how they are named (`file_pattern`, which must contain `{slot}`), which section or namespace holds the values (`section`), the on-disk `format` (config, JSON, binary, CSV, INI, or XML), the `encryption_key`, the `persist_group`, and the optional `autosave_interval` are all Inspector knobs. Your sheets only ever deal in keys and values, so you can change storage strategy without touching a single event row.

**Six on-disk formats.** `config` is the native Godot ConfigFile and round-trips Godot types best. `json` is readable, diffable text, and it preserves rich types like Vector2 and Color through an internal wrapper, and wraps integers too so a whole number stays an integer instead of reloading as a float (floats, strings, and booleans stay bare and readable). `binary` is a compact `store_var` dump - the smallest files, but not meant to be hand-edited. `csv` writes plain `key,value` rows a spreadsheet can open, and a hand-authored CSV in the same shape loads straight back, which makes it a handy balancing surface. `ini` writes a plain, portable `[section]` header with `key=value` lines that other INI tools can read the structure of. `xml` writes structured `<entry>` tags for pipelines and tools that expect XML. Every format reloads your values with the exact types you saved.

---

## Setup

**1. Add the autoload.** Do this once per project. Adding the pack does not do it for you, and no row of the pack works before it.

1. Make a new scene. For its root choose **Other Node** and search for `SaveSystemAddon`. Save it as `save_system.tscn`.
2. In **Project > Project Settings > Globals > Autoload** press **Select Script/Scene** and pick `save_system.tscn`. Godot takes the name from the file, so the new line reads `SaveSystem`, the name every row uses.

Pick the scene, not `save_system_addon.gd`: Godot will not take that script as it is, because it would name the autoload `SaveSystemAddon`, and that is already the name of its class. After that every sheet can call the `SaveSystem` ACEs.

**2. Set the Inspector strategy.** Open `save_system.tscn`, select its root node and decide how saves are stored:

| Property | Default | What it does |
|---|---|---|
| `slot` | `0` | Active save slot (0 to 9). Each slot is its own file. Set this before Save Game / Load Game to target another slot. |
| `save_directory` | `user://` | Folder the save files live in. |
| `file_pattern` | `save_{slot}.cfg` | File name template. `{slot}` is replaced with the slot number, so keep it in the pattern. |
| `section` | `save` | The config section / JSON namespace the values are grouped under. |
| `format` | `config` | `config` (native ConfigFile), `json` (readable text, rich types preserved), `binary` (compact, not hand-editable), or `csv` (spreadsheet-friendly key,value rows). |
| `persist_group` | `persist` | Scene-tree group Save Game snapshots automatically (nodes plus their behaviors); Load Game restores it before On After Load. |
| `encryption_key` | (empty) | Non-empty means saves are written encrypted. Keep the key out of screenshots and shared code. |
| `autosave_interval` | `0` | Seconds between automatic Save Game calls (0 = off). Fires On Before Save first. |

**3. Wire the golden loop.** The pattern is four moves: each sheet writes its state on **On Before Save**, reads it back on **On After Load**, a Save button calls **Save Game**, and a Load button calls **Load Game**. Here is a complete first setup that persists coins and the current level:

```
On Before Save
  -> SaveSystem: Save Number  "coins", Player.coins
  -> SaveSystem: Save Number  "level", Level.index

On After Load
  -> Set Player.coins to  SaveSystem.Load Number("coins")
  -> Set Level.index to   SaveSystem.Load Number("level")

On Button Pressed "SaveButton"
  -> SaveSystem: Save Game

On Button Pressed "LoadButton"
  -> SaveSystem: Load Game

On Save Written
  -> HUD: show "Game saved" toast
```

**Save Game** broadcasts On Before Save, so both `Save Number` rows run and write to the active slot's file, then On Save Written pops the toast. **Load Game** broadcasts On After Load, so both values are read back into the game. Because the writing and reading live next to the objects that own them, you can add a third sheet that saves its own keys the same way without editing this one.

**The triggers need a line of GDScript each.** A sheet event with one of this pack's **On ...** triggers
compiles with the warning `connection skipped` and never runs, because the autoload is a scene. Make a
function in your sheet for the reaction instead (one that takes what the signal sends), and connect it
with a GDScript line in **On Ready**. Keep the lines you need:

```gdscript
SaveSystem.save_written.connect(when_save_written)  # On Save Written, sends slot_index
SaveSystem.before_save.connect(when_before_save)  # On Before Save, sends slot_index
SaveSystem.after_load.connect(when_after_load)  # On After Load, sends slot_index
SaveSystem.autosave_due.connect(when_autosave_due)  # On Autosave Due, sends slot_index
SaveSystem.save_needs_upgrade.connect(when_save_needs_upgrade)  # On Save Needs Upgrade, sends save_data and from_version
SaveSystem.save_is_from_a_newer_version.connect(when_save_is_from_a_newer_version)  # On Save Is From A Newer Version, sends slot_index, game_version and from_version
SaveSystem.load_failed.connect(when_load_failed)  # On Load Failed, sends slot_index and reason
SaveSystem.save_failed.connect(when_save_failed)  # On Save Failed, sends slot_index and reason
SaveSystem.new_run_started.connect(when_new_run_started)  # On New Run Started, sends slot_index and run_number
SaveSystem.key_saved.connect(when_key_saved)  # On Key Saved, sends key and slot_index
SaveSystem.key_loaded.connect(when_key_loaded)  # On Key Loaded, sends key and slot_index
SaveSystem.key_removed.connect(when_key_removed)  # On Key Removed, sends key and slot_index
SaveSystem.save_key_missing.connect(when_save_key_missing)  # On Save Key Missing, sends key and slot_index
```

---

## ACE reference

All ACEs live in the **Save System** category and are called on the `SaveSystem` autoload singleton. There is no save-object parameter anywhere.

### Actions

| Action | Parameters | Description |
|---|---|---|
| Save Value | `key` (String), `value` (any) | Writes any value - a number, text, Vector2, Color, or a whole Dictionary - under the key in the active slot (immediately on disk). |
| Save Number | `key` (String), `value` (float) | Writes a number under the key in the active slot. |
| Save Text | `key` (String), `value` (String) | Writes a string under the key in the active slot. |
| Save Node State | `node` (Node), `key` (String) | Snapshots a node and its behavior children (any child with a `save_state` method) under the key - one player, enemy, or interactive object with all its behaviors at once. |
| Load Node State | `node` (Node), `key` (String) | Restores the node and its behaviors from the snapshot stored under the key. |
| Save Group State | `group` (String), `key` (String) | Snapshots every node in a scene-tree group (plus their behaviors), keyed by scene path, under the key - whole-squad persistence in one row. |
| Load Group State | `key` (String) | Restores the group snapshot under the key, matching each entry back to the node at its saved scene path. |
| Save Singleton State | `singleton_name` (String), `key` (String) | Snapshots an autoload addon (such as CurrencyLedger, Upgrades, or Prestige) by its autoload name under the key. |
| Load Singleton State | `singleton_name` (String), `key` (String) | Restores the autoload named `singleton_name` from the snapshot stored under the key. |
| Delete Slot | (none) | Removes the active slot's save file. |
| Save Game | (none) | Broadcasts On Before Save so every sheet writes its state, snapshots the persist group, flushes the file, then broadcasts On Save Written. |
| Load Game | (none) | Restores the persist-group snapshots, then broadcasts On After Load so every sheet reads its state back. |
| Remove Save Key | `key` (String) | Takes one key out of the active slot and rewrites the file, then fires On Key Removed. A key the slot does not hold fires On Save Key Missing instead. |
| Clear Slot Keys | (none) | Empties the slot of everything the game saved, firing On Key Removed once per key. The file, its slot card, its version stamp, its run number and its backups all stay. |
| Check Save Key | `key` (String) | Asks whether the slot holds the key and answers with a row: On Key Loaded when it does, On Save Key Missing when it does not. |
| Set Slot Detail | `detail_name` (String), `value` (any) | Writes one line of the active slot's card - the header a load menu reads without ever calling Load Game (chapter, hero name, percent, difficulty...). Playtime rides along automatically. |
| Capture Slot Thumbnail | `width` (int), `height` (int) | Photographs the viewport, shrinks it to tile size and writes it beside the active slot's file, so the picture travels with the save - Copy Slot brings it along, Delete Slot takes it away, and an encryption key covers the picture exactly as it covers the save. Hide your pause menu first. |
| Copy Slot | `from_slot` (int), `to_slot` (int) | Duplicates one slot's save file (and its picture) onto another slot - branching a save as one row. The destination is overwritten. |
| Delay Autosave By | `seconds` (float) | Pushes the next autosave out by this many seconds. The beat is deferred, never dropped - use it in the not-now branch of On Autosave Due. |
| Pause Autosave | (none) | Stops the autosave clock without losing the interval - for a boss fight, a cutscene, or a scene transition. Resume Autosave starts it again. |
| Resume Autosave | (none) | Starts the autosave clock again after Pause Autosave, from a fresh interval. |
| Use Upgraded Save | `save_data` (Dictionary) | Writes the record the migration rows just fixed back to the slot, stamped with the current Save Version, and lets Load Game carry on with it. Run it once at the end of On Save Needs Upgrade - the stamp makes the trigger stop firing for that file. |
| Stop This Load | (none) | Stops the load that On Save Is From A Newer Version is asking about: nothing is applied and On After Load does not fire. No save writes over that slot until the game goes on with it. Run it inside that trigger, before any wait. |
| Load All Addons | (none) | Restores every autoload snapshot Save All Addons wrote, matched by autoload name. An addon the save knows but this build does not have is reported, never dropped in silence. |
| Restore Slot From Backup | `slot_index` (int), `how_many_back` (int) | Puts an earlier version of the slot back (1 = the save before this one, 2 = the one before that). The CURRENT file is backed up first, so a restore is never a one-way door. Needs Backup Count above 0. |
| Carry Value Into Next Run | `key` (String) | Marks one key to survive Start New Run - unlocked skins, a best time, the settings. Everything not marked is wiped. Marks last for the session, so declare them right before the reset. |
| Start New Run | `slot_index` (int) | Wipes the slot and writes back ONLY the carried keys, its slot card, and a run counter one higher than before, then fires On New Run Started. New Game Plus, a chapter reset, a seasonal wipe, or the Reset Progress button that must keep the settings. |
| Open Save Folder | (none) | Shows the folder that holds the saves (the Save Directory) in the player's own file manager - Explorer, Finder or Files - so they can back up, share or delete a save. On the web and on phones there is no folder to show, and it does nothing. |

### Conditions

| Condition | Parameters | Description |
|---|---|---|
| Has Save Key | `key` (String) | Whether the key exists in the active slot. |
| Slot Exists | `slot_index` (int) | Whether the given slot has a save file. |
| Save File Is Format | `path` (String), `expected_format` (String) | Whether the save file at the path is the given format (`config`/`json`/`binary`/`csv`/`ini`/`xml`). |
| Save Format Is | `expected_format` (String) | Whether the active save format (the Inspector `format` property) equals the given one. |
| Save Key Is | `key` (String), `value` (any) | Whether the stored key equals this value, with no variable in between. A key the slot does not hold matches nothing, so a missing key reads as false. |
| Is Saving | (none) | Whether a write is in flight right now - inside On Before Save, a Save All Addons sweep, or an autosave. The write is synchronous, so this is a re-entrancy guard, not a progress spinner. |
| Is Loading | (none) | Whether a load is in flight right now - the read, the migration gap and the On After Load broadcast are all inside the window. |
| Autosave Is Paused | (none) | Whether Pause Autosave is currently holding the clock. |
| Safe To Save Now | (none) | Whether writing the active slot right now would lose nothing: the slot either has no file yet, or its file reads back cleanly and is not a newer save that Stop This Load left alone. Guard Save Game with it (and read it inside On Autosave Due before you commit to a write). |
| Slot Is Readable | `slot_index` (int) | Whether that slot's file opens and parses. A slot with NO file reads as false, so pair it with Slot Exists to tell a slot with no save yet apart from a damaged one. |
| Slot Is From A Newer Version | `slot_index` (int) | Whether that slot belongs to a newer version of the game than this one: its game version or its Save Version is above this game's. Once this game has gone on with the slot and saved it, the answer is no, until a newer version saves it again. A slot that records neither is not newer. Nothing is loaded - grey out the tile with it. |
| Addon Saves Itself | `addon_name` (String) | Whether that autoload takes part in Save All Addons (it exposes save_state, itself or through a behavior child). Invert it to catch the pack somebody forgot to give a save seam. |
| Can Open Save Folder | (none) | Whether this platform has a save folder to show: true on Windows, macOS and Linux, false on the web and on phones. Hide the button that opens the folder where it cannot work. |
| For Each Saved Slot | (none) | Runs the event's actions once for every slot that has a save file. Read the slot as `slot_index`. |
| For Each Backup Of Slot | `slot_index` (int) | Runs the event's actions once for every earlier version kept of that slot, newest first. Read its file path as `backup_path`. |
| For Each Saveable Addon | (none) | Runs the event's actions once for every autoload that saves itself. Read its name as `addon_name`. |

### Expressions

| Expression | Parameters | Returns | Description |
|---|---|---|---|
| Load Value | `key` (String), `default_value` (any) | any | Reads any value under the key; returns your `default_value` when the key is missing. |
| Load Number | `key` (String) | float | Reads a number under the key; returns 0 when missing. |
| Load Text | `key` (String) | String | Reads a string under the key; returns an empty string when missing. |
| Read All | (none) | Dictionary | The whole active slot as one Dictionary - every saved key and value at once. |
| List Save Keys | (none) | Array | The keys stored in the active slot; loop them to read or migrate a whole save. |
| Read Save File | `path` (String), `file_format` (String) | Dictionary | Reads any save file at `path` in the given format (`config`/`json`/`binary`/`csv`/`ini`/`xml`; blank uses the active format) and returns its Dictionary, without touching the active slot. |
| Save File Format | `path` (String) | String | Detects the format of the save file at the path (by extension, then by content), or `""` when missing or unrecognised. Feed it to Read Save File. |
| List Slots | (none) | Array | The slot numbers that currently have a save file - build a save/load menu from it. |
| Slot Modified Time | `slot_index` (int) | int | Unix modified time of the slot's file, or 0 when the slot has no file. |
| Save Key Count | (none) | int | How many keys the active slot holds - the number a save inspector puts in its header. Counts exactly what List Save Keys lists. |
| Save Key At | `index` (int) | String | The key at that position in the active slot, for a numbered or paged list; an empty string when the position is past the end. |
| Slot Detail | `slot_index` (int), `detail_name` (String), `fallback` (any) | any | Reads one card field of any slot straight off disk (your fallback when that slot has no such detail). Nothing is loaded and nothing is applied - safe to call for every tile of a load menu. |
| Slot Playtime | `slot_index` (int) | float | Seconds played on that slot, accumulated by this pack and stamped on every save (0 when the slot has none). Feed it to Format Time for a 4h12m tile. |
| Slot Thumbnail | `slot_index` (int) | Texture2D | The picture saved beside that slot, ready to drop into a TextureRect (null when the slot has none). Read off disk, so a load menu never loads a game to draw its tiles. |
| Slot Path | `slot_index` (int) | String | Where that slot's file lives (built from the Save Directory and File Pattern properties). Feed it to Read Save File, File Size or Copy File - the paths the pack uses are no longer private. |
| Seconds Until Autosave | (none) | float | How long until the next autosave beat - for a countdown pip in the corner. 0 when autosave is off or paused. |
| Slot Save Version | `slot_index` (int) | int | Which Save Version wrote that slot's file. A file with no stamp counts as 1, so saves written before you ever bumped the number still answer. |
| Slot Game Version | `slot_index` (int) | String | Which version of the game last wrote that slot's file, as text ("" when the file has no record, or the project has no version). Every save records it by itself. |
| Slot Saved Time | `slot_index` (int) | int | When that slot was last saved, as a Unix time like Slot Modified Time (0 when the file has no record). It is stored in the save, so a copied or synced file keeps it. |
| Slot Problem | `slot_index` (int) | String | What is wrong with that slot's file, as one readable sentence ("" when it reads fine or does not exist) - the tooltip for a greyed-out Continue button. |
| Save Size | (none) | int | How many bytes the active slot's file takes on disk (0 when there is none) - the number nobody sees until a player reports a 40MB save. |
| Save Report | (none) | String | A plain-text breakdown of the active save: total bytes, key count, then the heaviest keys in order. Log it, or show it in a debug overlay when a player reports a save that will not stop growing. The total is the real size of the file on disk; the per-key numbers are relative WEIGHTS (each value written out as text, measured in characters), so they rank the keys against one another rather than adding up to the total. |
| Slot Backup Count | `slot_index` (int) | int | How many earlier versions of that slot are kept right now (0 when backups are off or nothing has been overwritten yet). |

### Triggers

| Trigger | Fires when |
|---|---|
| On Before Save | Save Game starts - your cue for every sheet to write its own state before the file is flushed. |
| On Save Written | Save Game has finished flushing the file (also fires per automatic autosave). |
| On After Load | Load Game is called - your cue for every sheet to read its own state back. |
| On Key Saved | One key's value has landed on disk - Save Value, Save Number and Save Text all raise it. A key held back by Never Save This Key never does, because it never reached the file. |
| On Key Loaded | Check Save Key found the key in the slot. |
| On Key Removed | Remove Save Key took the key out of the file - and once per key that Clear Slot Keys emptied out of it. |
| On Save Key Missing | A key was asked for and the slot does not hold it: Check Save Key came up empty, or Remove Save Key had nothing to remove. |
| On Autosave Due | Fires when the autosave clock comes round, INSTEAD of saving - so the conditions on this event decide whether now is a good moment (mid boss phase, mid scene change, mid death animation). With nothing connected the pack saves itself on the interval, exactly as it always did, so an existing project does not change behaviour. |
| On Save Needs Upgrade | Fires inside Load Game when the file on disk was written by an older Save Version, BEFORE anything reads it - so migration rows (Data Is Older Than Version, Rename Field, Stamp Data Version) rewrite the record in the gap. Hand it back with Use Upgraded Save. Nothing connected? Load Game behaves exactly as it does today. |
| On Save Is From A Newer Version | Fires inside Load Game when a newer version of the game wrote the file, before anything is applied and before On Save Needs Upgrade. It passes the slot, the `game_version` that wrote it ("" when the file does not say) and its Save Version as `from_version`. Stop This Load leaves the save alone. Nothing connected? The game loads it as before, with one warning in Output. |
| On Load Failed | Fires when Load Game meets a file it cannot read - a wrong encryption key, a truncated write from an older build, a hand-edited JSON. The reason is a plain sentence, ready to drop straight into a label. |
| On New Run Started | Fires when Start New Run has written the fresh slot - where the NG+ banner, the difficulty curve and the seeded map generation hang, instead of on whichever button happened to be pressed. |

Each slot-wide trigger passes the slot number that was saved or loaded, so a handler can tell which slot the broadcast is for. The four per-key triggers pass the `key` first and the slot second, so one trigger serves every key: the row reads `key` straight off the trigger, and a handler that wants exactly one key drops an ordinary condition on that captured value underneath. Nothing has to remember to check a "last saved key" variable afterwards.

### Inspector properties

| Property | Type | Default | Notes |
|---|---|---|---|
| `slot` | int | `0` | Active slot, 0 to 9. Each slot is a separate file. |
| `save_directory` | String | `user://` | Folder the files live in. |
| `file_pattern` | String | `save_{slot}.cfg` | File name; must contain `{slot}`. |
| `section` | String | `save` | Config section / JSON namespace for the values. |
| `format` | enum | `config` | `config`, `json`, `binary`, `csv`, `ini`, or `xml`. |
| `persist_group` | String | `persist` | Scene-tree group Save Game snapshots (and Load Game restores) automatically. |
| `encryption_key` | String | (empty) | Non-empty encrypts the saves. |
| `autosave_interval` | float | `0` | Seconds between automatic Save Game calls (0 = off). |
| `backup_count` | int | `2` | Earlier versions kept per slot; 0 turns backups off. |
| `save_version` | int | `1` | Save format number this build writes; raise it when saved data changes shape. |

### Inspector properties are ACEs too

Every property this pack exposes in the Inspector is also reachable from the picker, generated for you:
an expression named after the property reads it, a **Set ...** action writes it, and for number properties
**Add To ...** and **Subtract From ...** adjust it by an amount. They sit in the pack's own category
alongside the vocabulary above, so any knob you can set in the Inspector is also something a sheet can read and
change while the game runs.

---

## Reading it from expressions

Because the pack is an autoload there is no node to target: a reading is the autoload's name followed by the member, the same from every sheet. Type it that way in any ƒx field:

- `SaveSystem.autosave_interval` reads **Autosave Interval**
- `SaveSystem.encryption_key` reads **Encryption Key**

In the **Expressions** panel the **Gameplay** group writes these two settings as `SaveSystem.autosave_interval` and `SaveSystem.encryption_key`. The `$SaveSystemAddon...` entries under **Other behaviours** are for a copy of the pack placed as a child node. If the group shows that `$` form too, the panel read the pack before the autoload was registered: type the `SaveSystem.` form instead.

## Use cases

Each example calls the `SaveSystem` autoload. Direct writes and reads hit the active slot; Save Game / Load Game broadcast to every sheet.

### 1. Persist coins across sessions

The simplest possible save. Write the total on Before Save and read it on After Load, so it comes back on the next launch.

```
On Before Save
  -> SaveSystem: Save Number  "coins", Player.coins

On After Load
  -> Set Player.coins to  SaveSystem.Load Number("coins")
```

### 2. A Save button with a confirmation toast

Save Game does the work; On Save Written is the clean hook for feedback, so the toast fires only after the file is actually flushed.

```
On Button Pressed "SaveButton"
  -> SaveSystem: Save Game

On Save Written
  -> HUD: show "Progress saved" for 2 seconds
```

### 3. Three save slots from one menu

Each slot is a separate file, so switching slots is just setting the `SaveSystem.slot` property before you save. Point the active slot at the button that was pressed, then Save Game.

```
On Button Pressed "SlotButton1"
  -> Set SaveSystem.slot to  1
  -> SaveSystem: Save Game

On Button Pressed "SlotButton2"
  -> Set SaveSystem.slot to  2
  -> SaveSystem: Save Game
```

Set `SaveSystem.slot` the same way before Load Game to load a specific slot.

### 4. Build a save/load menu from the filled slots

List Slots returns only the slots that have files, and Slot Modified Time stamps each row so the player can see which save is newest.

```
On Menu Opened
  -> For each slot in  SaveSystem.List Slots()
       -> UI: add a slot row for  loop_value
       -> UI: set row timestamp to  SaveSystem.Slot Modified Time(loop_value)
```

### 5. A Continue button that only lights up with a save

Slot Exists checks the active slot without loading it, so the main menu can enable Continue only when there is something to continue.

```
On Ready
  Condition: SaveSystem  Slot Exists  0
    -> ContinueButton: enable
  Else
    -> ContinueButton: disable
```

### 6. Persist audio and difficulty settings

Options are just more keys. Save each control's value directly (these are on disk immediately) and read them back when the options screen opens.

```
On Button Pressed "ApplySettings"
  -> SaveSystem: Save Number  "master_volume", VolumeSlider.value
  -> SaveSystem: Save Text    "difficulty", DifficultyOption.selected_text

On Options Opened
  -> Set VolumeSlider.value to  SaveSystem.Load Number("master_volume")
  -> Set DifficultyLabel.text to  SaveSystem.Load Text("difficulty")
```

### 7. Autosave on a timer

Set `autosave_interval` to 60 in the Inspector and the pack calls Save Game every 60 seconds. Everything that answers On Before Save is written automatically.

```
On Before Save
  -> SaveSystem: Save Number  "coins", Player.coins
  -> SaveSystem: Save Value   "player_pos", Player.global_position

On Save Written
  -> HUD: flash a small "auto-saved" icon
```

### 8. Checkpoint save when the player reaches a zone

A checkpoint is just a Save Game triggered by gameplay. Store the position as a Vector2 with Save Value so respawning is exact.

```
On Body Entered "CheckpointZone"
  -> SaveSystem: Save Value  "checkpoint", Player.global_position
  -> SaveSystem: Save Game
```

### 9. Store the whole inventory as one Dictionary

Save Value writes any type, so an entire inventory Dictionary is a single key. Load Value reads it back with an empty Dictionary as the first-run default.

```
On Before Save
  -> SaveSystem: Save Value  "inventory", Inventory.items

On After Load
  -> Set Inventory.items to  SaveSystem.Load Value("inventory", {})
```

### 10. First-run defaults with Has Save Key

On a fresh install the key does not exist yet. Has Save Key lets you seed a starting value instead of loading a missing one.

```
On Ready
  Condition: SaveSystem  Has Save Key  "coins"
    -> Set Player.coins to  SaveSystem.Load Number("coins")
  Else
    -> Set Player.coins to  100
```

### 11. Delete a save slot from a manage-saves screen

Point the active slot at the one being deleted, call Delete Slot, then refresh the list so the removed slot drops out.

```
On Button Pressed "DeleteSlot"
  -> Set SaveSystem.slot to  SelectedSlot.index
  -> SaveSystem: Delete Slot
  -> UI: rebuild the slot list from  SaveSystem.List Slots()
```

### 12. Continue the most recently played slot

Slot Modified Time returns a comparable timestamp per slot, so a single Continue button can jump straight to the newest save.

```
On Button Pressed "Continue"
  Condition: [Expression] SaveSystem.Slot Modified Time(1)  >  SaveSystem.Slot Modified Time(2)
    -> Set SaveSystem.slot to  1
  Else
    -> Set SaveSystem.slot to  2
  -> SaveSystem: Load Game
```

### 13. Encrypted saves to deter casual tampering

Set a non-empty `encryption_key` in the Inspector and the files are written encrypted. Your sheets do not change at all - the same Save Game and Load Game just read and write encrypted files.

```
On Button Pressed "SaveButton"
  -> SaveSystem: Save Game
```

With the key set, the resulting `save_0.cfg` cannot be opened and hand-edited in a text editor.

### 14. Readable JSON saves for debugging

Switch the `format` Inspector property to `json` while you are developing, so you can open the save file and see exactly what each key holds.

```
On Before Save
  -> SaveSystem: Save Number  "coins", Player.coins
  -> SaveSystem: Save Number  "level", Level.index
  -> SaveSystem: Save Text    "last_zone", Level.zone_name
  -> SaveSystem: Save Value   "spawn", Player.global_position
```

The saved file is plain text you can read, diff, and sanity-check. JSON preserves rich Godot types through an internal wrapper, so the Vector2 you wrote as `"spawn"` reloads exactly as a Vector2, and integers reload as integers rather than floats, so your values come back with the same types you saved.

### 15. Many sheets, one save file

The point of the broadcast: unrelated sheets each own their keys. The player sheet, the quest sheet, and the settings sheet all answer On Before Save, and none of them knows about the others.

```
(player sheet)
On Before Save
  -> SaveSystem: Save Value  "player_pos", Player.global_position

(quest sheet)
On Before Save
  -> SaveSystem: Save Value  "quest_flags", QuestLog.flags

(settings sheet)
On Before Save
  -> SaveSystem: Save Number  "master_volume", VolumeSlider.value
```

One Save Game call from anywhere writes all three, and each sheet reads its own key back on On After Load.

### 16. Save one enemy's stats and health with Save Node State

A boss node carries a StatForge behavior and a Health behavior. Save Node State snapshots the node and every behavior on it under one key, and Load Node State brings all of it back - buff stack, pools, and all - without touching a single field by hand.

```
On Before Boss Despawn
  -> SaveSystem: Save Node State  Boss, "boss_state"

On Boss Restored
  -> SaveSystem: Load Node State  Boss, "boss_state"
```

### 17. Persist a whole squad with Save Group State

Put every squad member in a scene-tree group and Save Group State snapshots all of them (and their behaviors) at once, keyed by scene path. Load Group State restores by matching those paths, so the squad returns exactly as it was.

```
On Before Save
  -> SaveSystem: Save Group State  "squad", "squad_state"

On After Load
  -> SaveSystem: Load Group State  "squad_state"
```

### 18. Persist an autoload economy with Save Singleton State

CurrencyLedger, Upgrades, and Prestige are autoload addons with their own runtime state. Save Singleton State captures an autoload by its name, so the whole economy rides into the save in one row and returns intact.

```
On Before Save
  -> SaveSystem: Save Singleton State  "CurrencyLedger", "wallet"
  -> SaveSystem: Save Singleton State  "Upgrades", "upgrades"

On After Load
  -> SaveSystem: Load Singleton State  "CurrencyLedger", "wallet"
  -> SaveSystem: Load Singleton State  "Upgrades", "upgrades"
```

### 19. Whole-scene persistence with the persist group

Add every node that should survive a save to the `persist_group` (default `"persist"`) and Save Game snapshots them and their behaviors for you. There is nothing to write on On Before Save - Load Game restores the whole group before On After Load fires.

```
(no save rows needed - just tag the nodes)
On Level Ready
  -> Enemy: add to group  "persist"
  -> Chest:  add to group  "persist"

On Button Pressed "SaveButton"
  -> SaveSystem: Save Game
```

Every tagged node, with its behaviors, is captured and restored automatically.

### 20. A balancing spreadsheet from CSV saves

Set `format` to `csv` and each save is a plain `key,value` file a spreadsheet can open. Tweak the numbers in the sheet, save the CSV in the same shape, and it loads straight back - a quick balancing loop with no code.

```
On Before Save
  -> SaveSystem: Save Number  "enemy_hp", Balance.enemy_hp
  -> SaveSystem: Save Number  "coin_drop", Balance.coin_drop

On After Load
  -> Set Balance.enemy_hp to  SaveSystem.Load Number("enemy_hp")
  -> Set Balance.coin_drop to  SaveSystem.Load Number("coin_drop")
```

### 21. Compact binary saves for a shipped build

Switch `format` to `binary` for the release build and the same Save Game writes the smallest files, stored with `store_var`. Nothing in your sheets changes - only the on-disk shape, which is no longer meant to be hand-edited.

```
On Button Pressed "SaveButton"
  -> SaveSystem: Save Game
```

### 22. A save inspector that lists what a slot really holds

**Save Key Count** gives the header number and **Save Key At** gives the numbered rows, so a debug panel can show a slot's contents without loading a thing. Both read the same list **List Save Keys** loops - use the loop when you just want them all, and these two when you need a count or a position (a header, a numbered row, a paged list).

```
On Panel Opened  "SaveInspector"
  -> HUD Kit: Set text from  SaveSystem.Save Key Count & " keys in slot " & SaveSystem.slot

Repeat  SaveSystem.Save Key Count  times
  -> HUD Kit: Add list row  SaveSystem.Save Key At(loopindex) & " = " & SaveSystem.Load Text(SaveSystem.Save Key At(loopindex))
```

A position past the end reads as an empty string rather than faulting, so a paged list that asks for row 20 of a 12-key slot simply draws nothing.

### 23. Grey out the empty entries in that inspector

**Save Key Is** compares a stored key against a value with no variable in between - handy inside a loop, where a temporary variable would need clearing every pass.

```
Repeat  SaveSystem.Save Key Count  times
  Save System: Save Key Is  SaveSystem.Save Key At(loopindex), ""
    -> HUD Kit: Tint last row  Color.GRAY
```

A key the slot has never held matches nothing at all, so an absent key reads as false rather than accidentally equalling an empty default.

### 24. Forget one flag without deleting the player's save

**Remove Save Key** is the middle ground the pack was missing: **Never Save This Key** blocks a key forever, **Delete Slot** takes the whole file, and this takes exactly one key out and rewrites the rest.

```
On Button Pressed  "ForgetTutorial"
  -> SaveSystem: Remove Save Key  "tutorial_seen"

On Key Removed
  -> HUD Kit: Show Toast from  "Forgot " & key
```

If the slot never held that key, **On Save Key Missing** fires instead of On Key Removed - so a stale key from an old build that is already gone reports honestly instead of looking like a successful removal.

### 25. A reset-profile button that keeps the slot card and the backups

**Clear Slot Keys** empties everything the game saved but leaves the file, its slot card (chapter, hero, percent, playtime), its version stamp, its run number and its backup ring in place. That is the difference between "start this profile over" and "destroy this save".

```
On Button Pressed  "ResetProfile"
  -> SaveSystem: Clear Slot Keys
  -> HUD Kit: Show Toast  "Profile reset"
```

It reports one **On Key Removed** per key it actually emptied, so a sheet watching a single key hears about that key instead of decoding a slot-wide event. A slot with nothing to empty writes nothing and reports nothing.

### 26. A "saved" toast that is true because the write landed

**On Key Saved** fires when the value is on disk, carrying the key that was written. That is stronger than popping the toast next to the Save Value row, which only tells you the row ran.

```
On Action  "submit_score" pressed
  -> SaveSystem: Save Value  "high_score", score

On Key Saved
  Compare  key = "high_score"
    -> HUD Kit: Show Toast  "Score saved"

On Save Failed
  -> HUD Kit: Show Toast from  "Could not save: " & SaveSystem.Last Save Problem
```

The failure half is already shipped: **On Save Failed** and the **Last Save Problem** sentence. And a key you have excluded with Never Save This Key never raises On Key Saved, because it never reached the file.

### 27. Seed a first-run default once, instead of defaulting forever

**Load Number** returning 0 for a missing key is indistinguishable from a genuine saved zero, so a first run silently defaults every session. **Check Save Key** asks the question as a row and the answer comes back as a trigger.

```
On After Load
  -> SaveSystem: Check Save Key  "high_score"

On Save Key Missing
  Compare  key = "high_score"
    -> SaveSystem: Save Number  "high_score", 0
```

After the seed, the same ask answers **On Key Loaded** instead, so the branch runs exactly once per profile.

### 28. A quit button that lets the write finish

The write is synchronous - a temp file, then a rename - so **Is Saving** is true only inside that window. That window is precisely where an On Before Save handler, a Save All Addons sweep or a quit can do damage, which is what makes the condition worth asking.

```
On Quit Requested
  Save System: Is Saving
    -> System: Do After This Frame:  Quit Game
  Else
    -> System: Quit Game
```

The window is counted, not flagged: a sheet that saves its own key during On Before Save opens a second window inside the first, and finishing the inner write does not close the outer one.

### 29. Hold gameplay still while a load is in flight

**Is Loading** covers the whole restore - the read, the migration gap and the On After Load broadcast - so rows that must not fight the restore can stand aside for it.

```
On process
  Save System: Is Loading  (inverted)
    -> Enemy AI: Think
```

This is the honest scope: it is a re-entrancy guard over a synchronous window, not a progress bar for a background job.

### 30. Confirm a per-quest key really left the file

Packs that write one key per thing - **Quest**'s Save Quests, **Checkpoint**'s per-respawn keys, **Game Options**' per-setting writes - are exactly where a per-key trigger beats watching the whole slot.

```
On Quest Abandoned
  -> SaveSystem: Remove Save Key  "quest_" & quest_id

On Key Removed
  -> System: Log Value  "save", key
```

Because the key is the trigger's own captured value, one handler covers every quest and a condition on `key` narrows it to one.

### 31. Porting a Construct 3 Local Storage project

Almost every Local Storage row already had a home here; these fill the last gaps. Set item is **Save Value**, Get item is **Load Value**, Item exists is **Has Save Key**, Get all key names is **List Save Keys**, and ErrorMessage is **Last Save Problem**. Remove item is **Remove Save Key**, Clear storage is **Clear Slot Keys**, "on item set" and "on item missing" are **On Key Saved** and **On Save Key Missing**, and the browser round trip that made C3's version asynchronous simply does not exist here - this store is a file read, answered on the spot.

```
On Ready
  -> SaveSystem: Check Save Key  "profile_name"

On Save Key Missing
  -> SaveSystem: Save Text  "profile_name", "Player"
```

### 32. A load menu that shows the version and date, and greys out newer saves

Every save records the game version (Project Settings > Application > Config > Version) and the time, with no row for it. The tile reads both without loading the save.

```
On Menu Opened
  -> For Each Saved Slot
       -> SlotButton: set text to  "Version " + SaveSystem.Slot Game Version(slot_index) + ", " + Time.get_datetime_string_from_unix_time(SaveSystem.Slot Saved Time(slot_index), true)
       Condition: SaveSystem  Slot Is From A Newer Version  slot_index
         -> SlotButton: disable
```

The time is UTC, as Unix times are. For the player's own clock add `Time.get_time_zone_from_system().bias * 60` to it. A save from before the pack kept this record answers "" and 0, so show **Slot Modified Time** for those.

### 33. Stop a save from a newer version, and let the player decide

A player who goes back to an older version of the game can still press Continue. The trigger fires before anything is applied, so the row can stop the load and say why.

```
On Save Is From A Newer Version  (slot_index, game_version, from_version)
  Condition: load_anyway is false
    -> SaveSystem: Stop This Load
    -> Popup: show  "This save was made by version " + game_version + ". Update the game to load it."

On Button Pressed "Load anyway"
  -> Set load_anyway to  true
  -> SaveSystem: Load Game
```

After Stop This Load the newer save is safe: Save Game, the autosave, Save Value and the other writes to that slot are refused with **On Save Failed**, and **Safe To Save Now** is false. The game goes on with a load that is not stopped, **Start New Run**, **Delete Slot**, **Restore Slot From Backup** or a copy onto the slot. Any other slot saves as usual.

Once the game has gone on with the slot and saved, the slot is this game's own. The next session loads it without the question, also when the file has a higher Save Version, until the newer version of the game saves it again.

A save can also be newer by its Save Version alone. `game_version` is then empty or no higher than this game's, so a message that names it fits only when it is above your own.

### Other use cases

**Roguelike meta-progression.** Permanent unlocks - new characters, starting items, discovered recipes - are saved the moment a run ends and read back at the start of the next one, so death wipes the run but never the account.

**New Game Plus.** On finishing the game, write just the keys that should carry over (loadout, cosmetics, gold), start the campaign scene fresh, and load only those keys back - a curated carry-over instead of a full restore.

**Player-built levels.** A level editor stores the whole layout as one Dictionary under a single Save Value key, so sharing, listing, and reloading user creations rides the same slot machinery as normal saves.

**Daily bonus tracking.** Save a timestamp when the player claims the daily reward and compare it against the clock on launch to decide whether the bonus button lights up again.

**Lifetime stats profile.** Reserve one slot as the profile file for totals like playtime, kills, and achievements, switching to it briefly on save and load, so career stats persist no matter which campaign slot the player deletes.

---

## Tips and common mistakes

### Save Studio

Save Studio is an editor window on the Tools menu (Tools > Save Studio..., or the Command Palette) for working with saves without leaving Godot. It has three tabs. **What Gets Saved** gives each variable of the open sheet a Save and Load choice (Never, Auto, Load only, Save only, Manually) and writes the `save_state` / `load_state` pair for it, so a sheet you wrote joins the same seam the built-in behaviors use. **Save File** holds this node's own settings (file format, folder, encryption key, backups to keep, autosave) and the *Keep Them in a Scene* button. **Save Slots** lists the slot files in `user://` with what each holds, opens the save folder and copies a slot out. The **Options and Quick Save** showcase (`demo/showcase/options_and_quick_save/`) is the whole story on one screen: coins, player_spot and picked_coins set to Manually, F5 as Save Game and F9 as Load Game.

**Joining an existing project.** The pack writes only the files named by `save_directory` and `file_pattern` (`user://save_0.cfg` and so on) and never touches anything else, and a variable is saved only when you give it a Save choice. A teammate's loader needs nothing from the plugin: in the default `config` format the file is a Godot ConfigFile (`ConfigFile.load`), your values sit under the section `save`, the nodes in the persist group under `__persist` keyed by node path, and the pack's own bookkeeping under the reserved `__card`, `__version`, `__addons`, `__run` and `__saved_by` keys. `__saved_by` holds the game version and the time of the last write; it is in the file, and **Read All**, **List Save Keys** and **Save Key Count** leave it out. A sheet that already writes its own `save_state()` / `load_state()` pair keeps it.

- **Save Number / Save Text / Save Value are already on disk.** You do not need Save Game to persist a single key - the direct actions flush immediately. Save Game is the coordinator that asks every sheet to write via On Before Save and then confirms with On Save Written; reach for it when you want a full "save the game now" moment.
- **Load Game does not fill your objects by itself.** It broadcasts On After Load. If nothing seems to load, check that each sheet actually reads its keys back with Load Number / Load Text / Load Value inside an On After Load event - the pack cannot know where your values belong.
- **Match save and load keys exactly.** A key is a plain string, so `"coins"` and `"Coins"` are different keys. A mismatch silently returns the default (0, empty string, or whatever you passed to Load Value) instead of the value you thought you stored.
- **Give Load Value a sensible default.** The `default_value` is returned on the first run when the key is missing, so make it a valid starting value (an empty Dictionary, a zero Vector2, and so on). Use Has Save Key when you must tell "saved a zero" apart from "never saved".
- **Change the slot before you save or load, not during the call.** The write and read rows use the active `SaveSystem.slot` property; there is no per-call slot argument. Set `SaveSystem.slot` first, then call Save Game or Load Game. The metadata rows (Slot Exists, List Slots, Slot Modified Time) do take a slot number, so a menu can inspect other slots without switching the active one.
- **Keep `{slot}` in file_pattern.** If the pattern has no `{slot}` token every slot resolves to the same file name and they overwrite each other. The default `save_{slot}.cfg` is correct - preserve the token if you rename it.
- **Guard the encryption_key.** A non-empty key encrypts saves, but keep it out of screenshots and any code you share, and do not change it after players have saves - files written with the old key can no longer be read.
- **Pick the format for the job.** `config` stores Vector2, Color, and Dictionaries natively and is the safe default. `json` is readable and diffable, and it preserves rich Godot types and integer types through an internal wrapper so everything round-trips exactly. `csv` is the most hand-editable and doubles as a balancing spreadsheet, but it suits flat key/value data best. `binary` is the most compact and is the right pick for a shipped build, but it is not meant to be opened and edited by hand.
- **Behavior state rides along only through the state actions.** Save Node State, Save Group State, Save Singleton State, and the persist group capture a behavior's internal runtime state via its `save_state` method. The plain key/value actions (Save Number and friends) do not - they only store the exact value you pass. If a buff stack or a health pool is not surviving a save, you are probably copying fields by hand instead of snapshotting the node.
- **Pick your storage strategy early.** Changing `save_directory`, `file_pattern`, `section`, or `format` after players already have saves orphans the old files, because the pack will look in the new location and not find them. Settle these Inspector knobs before you ship.
- **Autosave writers should be cheap.** With `autosave_interval` set, On Before Save runs on a repeating timer. Keep those handlers light so the autosave tick never hitches the game.
