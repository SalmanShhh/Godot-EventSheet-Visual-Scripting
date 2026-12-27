# Building Custom Resources (Data Assets)

A custom resource is a data asset: a file that holds numbers, names, and tables instead of code. A loot table's drops, a boss's stats, a shop's stock, a quest's steps - anything that is "rows of data someone tunes" belongs in a custom resource. You design the shape once (the columns), and then designers fill in as many `.tres` files as the game needs, entirely in Godot's Inspector, without ever opening a script or an event sheet.

Godot EventSheets makes this a two-minute job. **Sheet > New Data Table…** is a small spreadsheet: name what one row is, give each column a kind, type a few rows, and Insert writes a Resource script whose exported grid IS the Inspector - a real table with typed and dropdown columns and an optional "a row is missing a value" warning - plus a `.tres` holding the rows you typed (when every column is Text, a number or True/false, the rows are small resources of their own: see the end of section 2). Godot treats your class like any built-in resource type, and the FileSystem dock can stamp out more `.tres` variants of it all day.

This guide covers the wizard, the column language, validation, designing the whole Inspector, adding logic to a resource, the `.tres` workflow, and the APIs pack authors use to build the same things in code.

## Table of Contents

1. [What is a custom resource?](#1-what-is-a-custom-resource)
2. [Your first data asset in 60 seconds (the wizard)](#2-your-first-data-asset-in-60-seconds-the-wizard)
3. [The column language](#3-the-column-language)
4. [Required fields and live validation](#4-required-fields-and-live-validation)
5. [Designing the whole Inspector](#5-designing-the-whole-inspector)
6. [Adding logic: functions on a resource](#6-adding-logic-functions-on-a-resource)
7. [The .tres workflow](#7-the-tres-workflow)
8. [Reading and copying assets at runtime](#8-reading-and-copying-assets-at-runtime)
9. [Use cases](#9-use-cases)
10. [For pack authors: the APIs behind the wizard](#10-for-pack-authors-the-apis-behind-the-wizard)
11. [Troubleshooting](#11-troubleshooting)

---

## 1. What is a custom resource?

In Godot, a `Resource` is a saveable data container. The engine's own `.tres` files (themes, materials, curves) are resources; a *custom* resource is one whose fields you define yourself. Three things make them the right home for game data:

- **Data lives outside scenes and scripts.** A designer balances the goblin's loot table by editing `goblin_loot.tres`, not by hunting through event sheets. Code and content stop stepping on each other.
- **One class, many assets.** You define `LootTable` once; the project can hold `wooden_chest.tres`, `boss_chest.tres`, and `fishing_spot.tres` - all the same shape, all separately tunable, all shareable between scenes.
- **The Inspector is the editor.** Nobody writes dictionaries by hand. Rows of a table drawer, dropdowns for choices, sliders for numbers - the Inspector becomes a tiny purpose-built tool for exactly your data.

Three resources that ship with this plugin show the pattern at full scale, and each one is an ordinary Resource-host sheet like the ones you will build:

- **`LootTableResource`** (`eventsheet_addons/loot_table_resource/`) - a drops table (`item`, `weight`, `tags` columns) plus pity settings. Drop a saved `.tres` onto a Loot Table Loader behavior and the LootBox autoload serves those drops.
- **`DrawingPrefabResource`** (`eventsheet_addons/drawing_prefab_resource/`) - an ordered list of shapes (a small resource of its own kind for each - `DrawingRing`, `DrawingRect` and so on - shown in the Inspector as one card per shape: position, sizes, color) that the Drawing Canvas replays as a reusable stamp.
- **`UHTNPlanResource`** (`eventsheet_addons/uhtn_plan_resource/`) - an entire AI planner's brain as four grids (tasks, methods, preconditions, utility scorers). A whole hierarchical-task-network plan, authored in the Inspector, dropped onto a planner node.

If a grid of rows can describe an AI's decision-making, it can describe your shop stock.

---

## 2. Your first data asset in 60 seconds (the wizard)

Open the EventSheet dock and pick **Sheet > New Data Table…**. The window is one small spreadsheet:

1. **One row is a** - name a single row of your data as one word, `LootDrop`. Everything else is derived from it: the grid variable becomes `loot_drops`, and the **Name** (the class name) defaults to `LootDropTable` - type another name there if you want one, like `LootTable`.
2. **The grid** - the table starts with one Text column called `name`. Click **+ Column** (the last header) to add one; click a header to select its column, and the panel beside the grid sets that column's **Name** and **Kind**: Text, Number (whole), Number, True/false, Choice (a dropdown - list its words in **Choices**), Colour, Translation key, or Texture (a picture: the cell holds its `res://` path, and the picture shows beside it). Each kind says what it holds when the pointer rests on it. The panel also gives the column a **Default** - what a new row starts with in it, here and on the Inspector's Add Row - and a **Description**, said on the column's header in the Inspector. Double-click a header to rename its column; drag a column's right edge to make it wider or narrower, and double-click the edge to fit it to its contents. **+ Row** adds a row; click a cell to type, tick, or pick. Delete removes the selected row.
3. **Import from CSV… / Export to CSV…** - a CSV's header line becomes the columns (a column whose every cell is a number becomes a number column) and its lines become the rows; Export writes the rows back out for a spreadsheet.
4. **Warn in the Inspector when a row is missing a value** - generates a `validate_loot_drops` function on the sheet, and makes the script a tool script so the Inspector can run it while the table is edited: it warns until the table has rows, and names the first row with an empty text cell.

The strip under the grid says what the selected column holds and the exact declaration the script will carry, and the foot of the window names the two files Insert writes - into the folder open in the FileSystem dock.

Press **Insert**. When every column is Text, Number, Number (whole) or True/false, three files are written: `loot_drop.gd` (one row: a small Resource whose fields are your columns, each column's Description above its field), `loot_drop_table.gd` (the table, opened in the dock: `@export var loot_drops: Array[LootDrop]`, drawn as the same grid by the table look, which sits on a comment line above Godot's own line) and `loot_drop_table.tres` (your rows, one `LootDrop` each). In Godot's Inspector each row has named boxes, and a sheet reads `drop.item` instead of `row["item"]`. With a Choice, Colour, Translation key or Texture column the older form is written instead: `loot_drop_table.gd` and `loot_drop_table.tres`, the rows as Dictionaries. Tables made before this stay exactly as they are. The sheet starts with a comment row that re-explains the whole workflow right where you will see it.

That is genuinely all of it. No annotations, no hint strings, no `@export_custom` syntax - the wizard writes those for you.

---

## 3. The column language

Each String in the `resource_grid` API is one column of the table (the New Data Table window builds the same columns from its grid). The whole syntax is four small rules:

| You type | You get |
|---|---|
| `name` | A text column named `name` (plain words = String). |
| `weight: float` | A number column (decimals). `int` gives whole numbers, `bool` gives checkboxes, `String` is explicit text. |
| `kind: coin\|gem\|key` | A **dropdown** column - each row picks one of the listed choices. Spaces around the `\|` are forgiven. |
| `tint: color` | Any other hint after the colon passes through as-is, for column types the shorthand does not name (`icon: texture` is a picture column holding a `res://` path). |

Some worked examples, straight from shipped resources:

A loot drops table:

```
item
weight: float
tags
```

A drawing prefab's older shape steps (note the dropdown for the shape kind); the shipped prefab now keeps a small resource for each shape instead, and this is still the pattern for a table of your own:

```
kind: circle|ring|rect|line|cone|stamp
x: float
y: float
color: color
```

A dialogue line table:

```
speaker
line
emotion: neutral|happy|angry|sad
```

A dropdown choice can also carry a **label**, written `key=Label`, so the designer reads one thing and the data stores another: `rarity: rare=Rare drop|epic=Epic drop` shows "Rare drop" in the dropdown and keeps `rare` in the row. Rewording a choice then never touches the logic that compares it.

Column names become the keys of each row's Dictionary at runtime, so keep them short and snake_case-friendly (`weight`, not `How heavy is it`). A plain dropdown column stores the chosen text (`"gem"`) and a labelled one stores the key (`"rare"`) - either way it is a String your logic compares.

---

## 4. Required fields and live validation

**Required** is half of the window's warn tick. It marks the grid so the Inspector warns until the table has at least one row. Use it whenever an empty asset is a broken asset - a loot table with no drops, a wave plan with no waves. The same idea appears on loader behaviors like the Loot Table Loader and Skin Catalog Loader: their resource slots are marked required, so the Scene dock warns until a `.tres` is actually attached. Between a required grid and a required slot, "I forgot to fill it in" gets caught in the editor, not in a playtest.

**Validation** goes further: it checks the *content*, live. Ticking **Warn in the Inspector when a row is missing a value** also creates a function named `validate_<grid>` on the sheet:

- It returns a **String**: a warning message when something is wrong, or `""` when the data is fine.
- It runs **while the table is edited in the Inspector**, and the returned message shows above the field immediately.
- The generated body warns while the table is empty and names the first row with an empty text cell; you extend it with your own condition rows.

For example, a loot table that requires weights to be positive - the validator is ordinary sheet logic:

```gdscript
func validate_loot_drops() -> String:
	if loot_drops.is_empty():
		return "Add at least one row."
	for drop in loot_drops:
		if float(drop.get("weight", 0)) <= 0.0:
			return "Every drop needs a weight above zero."
	return ""
```

Rules like "the boss wave must come last", "no two entries may share a name", "the total must sum to 100" all fit this shape: loop the rows, return a sentence when something is off. Designers see the sentence the moment they type the mistake, in the exact place they are typing it.

You can attach a validator to any variable later, too - see [section 10](#10-for-pack-authors-the-apis-behind-the-wizard) for `EventSheets.attach_validator`.

---

## 5. Designing the whole Inspector

The grid is usually the star, but most resources also carry a few loose fields (a display name, a toggle, a tuning number). Every variable on the sheet can shape its own Inspector presence through the variable dialog's attributes:

- **Tooltip** - hover text on the field. Your variable's comment doubles as the tooltip, so describing a field once describes it everywhere.
- **Group** - collapsible headings that bundle related fields (`Identity`, `Task Network`, `Utility Scorers` - the UHTN plan resource uses groups to keep four grids readable).
- **Required** - the warn-until-set marker, available on any field, not just grids.
- **Drawers** - how a value is presented: the `table` drawer is the grid; others include ranges/sliders for numbers, file pickers for paths, progress bars, and more. The **Code** row of the Variable window shows the exact annotation each choice emits.
- **Validate** - wire any variable to a validate function by name (what the wizard's checkbox does for the grid).

Five of those drawers and two decor lines are worth knowing by name the first time a data asset outgrows a grid. Each is an editor convenience only: the emitted `.gd` is plain GDScript, and a `.tres` opened without the plugin edits as ordinary fields and saves the bytes it opened with.

- **A number that carries its unit.** `# @inspector_look unit:kinds=s|ms|frames,store=s` over `@export_range(0, 1, 0.001, "or_greater", "or_less", "hide_slider", "suffix:s") var wind_up: float = 0.25` shows a spin box with a unit dropdown at its edge. The value is stored in the unit the export names and shown in whichever the dropdown says, so a designer reading a wind-up in frames never moves the number the game reads in seconds.
- **A list of a Resource of your own.** `# @inspector_look table:weight=weight` over Godot's own `@export var drops: Array[LootTableEntry] = []` draws the same grid for any list of a Resource script you wrote: one column for each exported field of the entry (its `##` comment as the column's note), one row for each entry, and `weight=` names the number column the chance of each row is worked out from (leave it off for no chances). Without the plugin Godot shows the list with a named box for each field. Write the entry script without `@tool`, and never type an old list in place (`var entries: Array[Entry]` over a saved file of Dictionaries opens empty and the next save loses the rows): add a new typed list beside it and keep the old one as `@export_storage`. A misspelt field on a typed entry (`drop.wieght`) is a run-time error that names the word.
- **The shipped tables use it.** Loot, random, price, stat sheet, ability set, skin catalog, quest, skill tree and encounter files each hold their rows as a typed list of small Resources (`drops`, `outcomes`, `items`, `starting_stats` and `stat_buffs`, `loadout`, `rarity_tiers` and `skin_list`, `goals`, `nodes`, `waves`). Files saved before keep their rows in the older list (`entries`, `bases`, `buffs`, `abilities`, `rarities`, `skins`, `objectives`, `skills`), still load and work, and turn over on the first change you make to them, from the Project Doctor, or from the FileSystem dock's **Turn table over**. Turn them over before taking the plugin out of a project.
- **A list of things, each of a kind.** When the entries of a list are *not* the same shape (a shape step, a feedback step, a spawn rule), the grid is the wrong picture. `@export_custom(PROPERTY_HINT_NONE, "eventsheet:cards:kind=kind,schema=<name>,stripes=category") var steps: Array[Dictionary] = []` draws it as reorderable **cards**, each with its own fields, a stripe by category, an enable box and a badge. The vocabulary comes from a schema the pack registers with `EventSheets.register_card_schema(name, provider)`, so nothing hard-codes a pack; a list whose schema is absent still draws and still round-trips.
- **Four corners in one number.** `"eventsheet:corners"` on a `Vector4` is one box while the four agree and four labelled boxes when they should not - corner radii, margins, padding.
- **Choices as pictures.** A toggle row can carry `:segmented` (equal widths) or `:icons=res://art/cap_%s.svg` (a picture per option), which is what a mode field wants when its words are a trade's names rather than a description.
- **A picture of the asset, and handles in the viewport.** A `# @inspector_preview` comment anywhere in the sheet puts a live card at the top of the asset's Inspector, re-drawn as it is edited; `# @inspector_handle <property> <kind> [from <property>]` makes a position, length, angle or point list draggable in the 2D and 3D viewports, one undo step per drag. Both are plain comments and emit nothing.

Two more fields earn their keep on a bigger asset. Both are in the **When It Changes** window, behind **More…** on the Variable window's **On change** row: **Show group if** hides a whole `@export_group` behind one bool (a Dashed tick that reveals its seven fields), and **Link with** draws an equals button between two neighbouring numbers that should stay in proportion.

To see every exported field in one place, open **Sheet > Inspector Designer…**. It lists them as a tree under their groups; pick one for a preview of its control, its choices and its code. It is a live view, not a separate editor: the pencil button opens the same variable dialog you already know, and the arrow buttons reorder fields, all through the normal undo system. When the Inspector is the product (and for a data asset, it is), this window is where you check your work.

A good habit: after the wizard creates your sheet, open the Inspector Designer once, read your Inspector like a designer would, and fix whatever needs a tooltip or a group before anyone else sees it.

---

## 6. Adding logic: functions on a resource

A resource is not a node: it has **no `_ready`, no `_process`, no signals firing every frame**. It is data plus, optionally, *questions you can ask the data*. Those questions are functions on the sheet:

- `roll()` on a loot table - pick one entry by weight.
- `find_by_name(name)` on a catalog - fetch one row.
- `total_cost()` on a recipe - sum a column.

The **Custom Resource (data + logic)** starter template (the New-Sheet template menu, under "Custom Resources - data assets") models this flavor: a small `LootTable` with exported fields and a `roll()` function that picks a random entry, published as an ACE. Two things in it are worth copying:

**Expose a function as an ACE.** In the function dialog, publish the function to the picker ("Roll Loot" in the starter). Any sheet that holds one of your `.tres` assets can then call it from the picker like built-in vocabulary - the resource stops being inert data and becomes a thing other sheets can *ask*.

**Give a function an Inspector button.** The function dialog has an **Inspector button** field: type a label (like `Re-bake` or `Validate now`) and the function appears as a one-click button in the Inspector (it ships as `@export_tool_button`). Pressing the button runs the function's rows. This is the beginner path to editor tooling: a "sort rows by weight" or "fill missing ids" chore becomes a button on the asset itself, and its behavior stays ordinary, readable event rows.

Keep resource functions **pure-ish**: read the resource's own fields, return an answer. Anything that needs the scene tree (spawning, sounds, nodes) belongs in the sheet that *loads* the resource, not in the resource.

---

## 7. The .tres workflow

Once your sheet compiles, the class is registered and the asset production line opens:

1. **Compile the sheet** (and save the generated `.gd`). Your `class_name` - say `LootTable` - now exists project-wide.
2. **FileSystem dock > right-click > New Resource… > LootTable.** Godot creates a `.tres` file of your class.
3. **Fill it in the Inspector.** The grid, the dropdowns, the tooltips - everything you designed. Save.
4. **One asset per variant.** `wooden_chest.tres`, `boss_chest.tres`, `event_chest.tres` - each is one file, cheap to copy, easy to diff, safe to hand to a designer.
5. **Drop it where it is used.** Onto an exported variable of one of your sheets, or onto a behavior's slot - the Loot Table Loader takes a `LootTableResource`, the Skin Catalog Loader takes a `SkinCatalogResource`. Loaders with a required slot warn in the Scene dock until you do.

Because `.tres` files are plain text, they play nicely with version control: a balance patch that changes three weights is a three-line diff, reviewable at a glance.

### Editing a whole folder as one table

The Inspector edits one asset at a time, which is exactly the wrong shape for balancing. So a `.tres`
opens as a **table sheet** instead: right-click it in the FileSystem dock and choose **Open as Event
Sheet**, or pick it from **Sheet ▸ Open…**. The sheet is one row per field - `hp`, `speed`, `drops` -
with the value editable in place through the same editors an event row's parameters use. The tab is
named after the asset, and it is not a read-only preview: what you type goes back to the file.

Right-click the **folder** instead and every asset of that type opens as ONE grid - a row per asset,
a column per field, so twelve enemies are twelve lines you can read down. A new row writes a new
`.tres` beside the others; deleting a row deletes the file, behind a confirm that names it. A folder
holding more than one type is not a table and does not offer the entry, because a column half the
rows do not have would be a lie about the data.

The one promise the view rests on: **opening a table and saving it with nothing edited leaves every
byte where it was.** Writes go through `ResourceSaver` - the same writer the Inspector uses - and a
value that already equals what is on disk is not written at all, so looking at a designer's folder
never turns into a diff.

Two habits that pay off:

- **Name assets after their role**, not their contents: `goblin_loot.tres` beats `table_2.tres` forever.
- **Keep a `data/` folder** (or one folder per system: `data/loot/`, `data/waves/`) so designers always know where the tunable files live.

---

## 8. Reading and copying assets at runtime

Authoring the asset is half the job. The other half is a sheet reading a folder of them, and not
corrupting them once it does.

### A folder of assets IS your content

Four expressions in the **Files** picker folder mean there is no registry to maintain: adding an item
is dropping a `.tres` in a folder.

| Name | Gives you |
| --- | --- |
| **Resources In Folder** | every `.tres` / `.res` in a folder, already loaded, as a list |
| **Resource In Folder** | one of them by file name, or nothing when there is no such file |
| **Load Resource Or Default** | a load that hands back your fallback instead of a red error |
| **Count Of Resources In** | how many there are, counted without loading any |

```
On Ready
  -> Set Property   "weapon" of Player to Resource In Folder("res://data/weapons", "rusty_sword")
  -> Set Property   "stats" of Boss   to Load Resource Or Default("res://mods/boss.tres", fallback_stats)
```

The looping form is **For Each Resource In Folder** (folder: **Loops**), which walks the folder as a
real loop row with the current asset available as `entry`. A folder that does not exist walks nothing
quietly, and a file that fails to load is skipped rather than arriving as nothing.

### The trap: a .tres on ten nodes is ONE object

This is the single most expensive thing to learn late. Writing to a resource at runtime edits the
asset every holder sees - and in a `@tool` sheet, it writes back to disk:

```
Enemy   On Ready
  -> Set Property   "stats.health" of Enemy to stats.health * difficulty_scale   # WRONG
```

That line just scaled every enemy in the game, and your repository's copy of `enemy_stats.tres` with
it. Take a private copy first:

```
Enemy   On Ready
  -> Set Property   "stats" of Enemy to Copy Resource (Independent) of enemy_stats
  -> Set Property   "stats.health" of Enemy to stats.health * difficulty_scale   # safe
```

- **Copy Resource (Independent)** (folder: **Helpers**) copies the resource AND the resources inside
  it, so nothing the copy does can reach the asset.
- **Copy Resource (Share Sub-Resources)** is the cheap copy whose inner resources stay shared - pick
  it only when you want that sharing.
- **Is The Same Object** (Add Condition › **Compare: Objects**) is the detector: point it at a node's
  resource and the asset, and a true means edits would leak.

### Presets: pouring an asset onto a node

**Apply Preset To Node** (folder: **Helpers**) writes a resource's fields onto the same-named
properties of a node, so difficulty tiers, weapon tunings and boss phases become a data edit rather
than a wall of Set Property rows. **Fill Blanks From** writes only into fields the target left empty,
which is the base-plus-variant override chain.

```
Enemy   On Ready
  -> Apply preset     difficulty_presets[chosen_difficulty]   to Enemy
  -> Fill blanks in   Enemy   from base_enemy_tuning
```

Both address fields by NAME and skip a name the receiving node does not have, so one preset can serve
several kinds of node.

### Assets written by an older build

When you rename a field on a resource, the `.tres` files a designer already saved still carry the old
name. **Data Is Older Than Version**, **Rename Field** and **Stamp Data Version** (folder:
**Variables: Dictionary**) are the three-row migration for that, and they read and write a
**record** - a Dictionary. Point them at the Dictionary field the old data lives in (the rows a
grid property holds, the record a save handed you), one row per entry:

```
On loaded a data asset
  Data Is Older Than Version   entry   version   2
  -> Rename Field   entry   "hp"   "health"
  -> Stamp Data Version   entry   version   2
```

They are not object rows: `Rename Field` emits `has`/`erase` and `Data Is Older Than Version` emits
a two-argument `get`, none of which a Resource answers to. To version the resource ITSELF, add a
plain exported `data_version` integer to your class and compare it with an ordinary condition row
(**Compare Variable**), then fix the fields with **Set Property** rows. The three rows above stay
for the Dictionary records inside it.

---

## 9. Use cases

Each one is a real shape you can build with the New Data Table window today. The column sketch is the column phrases `resource_grid` takes - in the window, one column per line of the sketch, its kind set from the header.

### 1. A loot table

The classic. One entry is a "Loot Drop"; the loader behavior or your own sheet rolls it.

```
item
weight: float
tags
```

Tick **required** (an empty loot table is a bug) and add a validator that rejects zero weights. Compare with the shipped `LootTableResource` - same shape.

### 2. Dialogue lines

One entry is a "Dialogue Line". A conversation is one `.tres`; your dialogue sheet steps through the rows in order.

```
speaker
line
emotion: neutral|happy|angry|sad
portrait
```

One asset per conversation means writers edit dialogue without ever seeing an event sheet.

### 3. A wave plan

One entry is a "Wave". Your spawner sheet reads row N when wave N starts.

```
enemy
count: int
delay: float
boss: bool
```

Add a validator: warn when `count` is zero or when two boss waves are adjacent. Difficulty variants (`easy_waves.tres`, `nightmare_waves.tres`) are just different files on the same spawner.

### 4. A stat sheet

One entry is a "Stat". A character's whole numeric identity in one asset - drop different `.tres` files on the same enemy scene to make the grunt and the elite.

```
stat: health|damage|speed|armor|luck
base: float
per_level: float
```

The dropdown column keeps stat names typo-proof: `helth` cannot happen.

### 5. A shop catalog

One entry is a "Shop Item". The shop UI sheet loops the rows to build its shelves.

```
item
price: int
stock: int
category: weapon|armor|consumable|junk
featured: bool
```

Seasonal sales are alternate `.tres` files swapped on a date check - zero logic changes.

### 6. Quest definitions

One entry is a "Quest Step". A quest is one asset; your quest tracker advances through rows.

```
step
description
target
count: int
```

Add a `find_step(index)` function and expose it as an ACE so any sheet can ask "what is the player's current objective text?".

### 7. An ability loadout

One entry is an "Ability". A class or character kit as data - the paladin and the rogue are two `.tres` files on the same player scene.

```
ability
cooldown: float
cost: int
slot: primary|secondary|ultimate|passive
```

A validator that warns when two rows claim the same `slot` catches broken kits at edit time.

### 8. A skin catalog

One entry is a "Skin". The shipped `SkinCatalogResource` plus the Skin Catalog Loader behavior is exactly this pattern - cosmetics as data, dropped onto a loader with a required slot.

```
skin
texture
rarity: common|rare|epic|legendary
price: int
```

### 9. Crafting recipes

One entry is an "Ingredient". One recipe per `.tres`; the crafting sheet checks the player's inventory against the rows.

```
ingredient
amount: int
consumed: bool
```

A `total_items()` function (sum the `amount` column) makes the UI's "requires 7 items" label one call.

### 10. Enemy spawn tables per biome

One entry is a "Spawn". Each biome gets one asset; the director sheet rolls the table when a spawn is due.

```
enemy
weight: float
min_wave: int
night_only: bool
```

Because assets are files, modders can add a biome by adding a `.tres` - no code shipped.

### 11. Achievement definitions

One entry is an "Achievement". The tracker sheet loads one catalog asset and checks stats against it.

```
id
title
description
threshold: int
stat: kills|deaths|coins|jumps|playtime
hidden: bool
```

### 12. Level and biome settings

One entry is a "Setting Row", or skip the grid entirely: a resource can be a handful of loose typed fields (gravity, tint, music path) with groups and tooltips - the Inspector Designer makes a tidy settings page of it. One `.tres` per level; the level loader applies whichever it is handed.

```
key
value: float
```

### 13. Difficulty presets

One entry is a "Tuning Value". `easy.tres`, `normal.tres`, `brutal.tres` - the settings menu just swaps which asset the game state sheet points at.

```
knob: enemy_health|enemy_damage|player_healing|drop_rate
multiplier: float
```

A validator that warns when a multiplier is `0` prevents the classic "enemies have 0 health on easy" patch note.

### 14. A hint and tip deck

One entry is a "Tip". The loading screen rolls a random row; a `random_tip()` function exposed as an ACE makes it one picker row from anywhere.

```
tip
category: combat|economy|movement|lore
min_playtime: float
```

### 15. Reusable drawing stamps

One entry is a "Shape Step". This is the form the shipped `DrawingPrefabResource` kept its shapes in before each shape became a small resource of its own (it still reads this form): an ordered list of steps the Drawing Canvas replays at any position, scale, and rotation - a spell circle or minimap marker authored as rows. It is the data a table or a card list edits; the Inspector shows each step as a card.

```
kind: circle|ring|rect|line|cone|stamp
x: float
y: float
p1: float
p2: float
p3: float
color: color
texture
```

### 16. An AI plan

One entry is a "Task" (plus sibling grids for methods and scorers). The shipped `UHTNPlanResource` proves the ceiling: a full utility-driven hierarchical task network - tasks, decomposition methods, preconditions, response curves - authored entirely in Inspector grids and dropped onto a planner node. Start smaller: a patrol route table (`x: float`, `y: float`, `wait: float`) is the same idea at day one scale.

```
name
kind: primitive|compound
```

### Other use cases

**Card and unit databases.** A deckbuilder's every card - cost, attack, health, a rules-text column, a rarity dropdown - is one grid asset the whole game reads; balance patches become `.tres` diffs a designer can review line by line.

**Cutscene and camera scripts.** A sequence of rows (target, duration, easing dropdown, dialogue reference) that a director sheet plays back in order, so cinematic timing is tuned in the Inspector instead of re-compiled.

**Procedural generation palettes.** A biome's tile weights, prop lists, and color fields as one asset per biome; the generator sheet rolls against whichever palette the level hands it, and adding a biome never touches the generator.

**Sound and music banks.** Rows of event name, audio file path, volume, and pitch-variance columns; the audio sheet resolves "play footstep" through the bank, so swapping a whole soundscape is swapping one file.

**Tutorial and onboarding flows.** Step rows (trigger, message, highlight target, a completes-when dropdown) that the tutorial sheet walks through, letting a designer reorder or reword the first five minutes of the game without programmer time.

---

## 10. For pack authors: the APIs behind the wizard

Everything the wizard does goes through two static methods on the `EventSheets` API (`addons/eventsheet/api/eventsheets.gd`), so pack builders, editor extensions, and tests can build the same assets in code. Like the rest of the API, their shapes are stable once shipped.

### `EventSheets.resource_grid(columns, options)`

Builds one Inspector-grid variable descriptor (the `"drawer": "table"` payload) from plain column phrases - the same columns the New Data Table window builds, because this method is the one owner of that syntax:

```gdscript
var sheet: EventSheetResource = EventSheets.new_sheet({"host_class": "Resource", "class_name": "LootTable"})
sheet.variables["drops"] = EventSheets.resource_grid(
	["item", "kind: coin|gem|key", "weight: float"],
	{"tooltip": "One drop per row.", "group": "Loot", "required": true})
```

- **`columns`**: an Array of String phrases (`"name"`, `"weight: float"`, `"kind: coin|gem|key"`) or pass-through Dictionaries (`{"name": ..., "type": ...}`) for column types the shorthand does not cover. A Dictionary can also carry the column's own `"default"` (the text a new row starts with) and `"about"` (its Description).
- **`options`** (all optional): `tooltip` (String), `group` (String), `required` (bool).
- **Returns** a full variable descriptor - `{"type": "Array", "default": [], "exported": true, "attributes": {...}}` - ready to drop into `EventSheetResource.variables` under the grid's name.

Because the wizard, pack builders, and your extension all call this one method, the column syntax can never drift between them.

### `EventSheets.attach_validator(sheet, variable_name)`

Gives a variable a live validation check without the caller learning the machinery:

```gdscript
var function_name: String = EventSheets.attach_validator(sheet, "drops")
# -> "validate_drops"
```

It creates a `validate_<variable>` function on the sheet (returning a warning String, `""` meaning valid, with a ready-to-edit skeleton body - for Array variables it starts as an is-empty check), and wires the variable's `validate` attribute to that function so the Inspector shows the returned message above the field while the value is edited. If a function of that name already exists it is reused, never duplicated. Returns the function name, or `""` when the sheet or variable does not exist. The wizard's "Add a validation check" box is literally this call.

### The three Inspector seams a pack registers

A pack that owns a vocabulary publishes it rather than teaching the plugin about itself. All three are static, one entry per name, last registration wins, and none of them reaches generated game code:

```gdscript
# The kinds behind a card-list property (an Array of Dictionaries drawn as cards).
EventSheets.register_card_schema("prefab_steps", my_provider)   # provider() -> the schema Dictionary
EventSheets.unregister_card_schema("prefab_steps")
EventSheets.card_schema("prefab_steps")                         # {} when nothing is registered

# One line instead of a hand-written schema: a card per verb, derived from your ACE descriptors.
EventSheets.register_card_schema("my_steps", EventSheets.card_schema_from_aces.bind(my_aces))

# The picture at the top of an object's Inspector, for a script that cannot ship
# inspector_preview_texture(size) itself.
EventSheets.register_inspector_preview(script_path, my_renderer)  # renderer(object, size) -> Texture2D
EventSheets.unregister_inspector_preview(script_path)

# Pictures on a toggle row's buttons, when the options only exist as your own shader or material.
EventSheets.register_toggle_icon_provider("shapes_dash", my_icon_renderer)  # (option, size) -> Texture2D
EventSheets.unregister_toggle_icon_provider("shapes_dash")
```

`card_schema_from_aces` is the one worth reaching for first: it takes each card's label and help from the words your picker already reads out and its fields from the verb's own parameters, so a pack that adds a verb gets a card for it with no editor code at all.

A card list can shape how its cards look and how they are added with a few more schema keys, all optional and all ignored when absent, so an existing schema draws exactly as before: `head_tile` (a callable that returns the small picture on a card's line, given the card and whether the ground is light), `live_head` (repaint that picture and the line's summary in place as numbers change), `order_captions` (two quiet words for the first and last card), `flat_add` with `kind_icon`, `add_word`, `add_hint` and `open_new` (the Add box as one flat list with a picture per kind, its own button words, and the new card opening with its first field ready), `help_in_body` set to false (keep a kind's explanation for the Add box's hover and say nothing above its fields), `fold_open` (a callable that opens a field fold by itself), `badge_warn` (a callable, given the card, that turns the line's summary the quiet amber when the card needs attention), `fold_word` (what the list's fold bar says, a format with one `%d` for the count, in place of "Cards (%d)"), `link_before_unit` (a field tied to another with "=" shows the tie between the box and its unit), and `fallback_entry` (the card a step of an unknown kind is shown as). A field may use the drawers `pair` (two numbers on one row, the second named by `pair`), `tick_words` (a tick over two stored words) and `color_button`, and may carry `full_width` (a line of words with no title column), `redraw` (draw the card again when it changes), `option_icon` (a picture per choice of an `options` drawer) and `blank_unknown` (a word that is none of the choices shows as nothing chosen). Entries of the list that are not Dictionaries are kept where they were by every edit.

### Rounding out a pack

A data-driven pack usually ships three pieces: the resource sheet (a grid built with `resource_grid`), a **loader behavior** with a required resource slot (the Loot Table Loader and Skin Catalog Loader in `eventsheet_addons/` are the templates - a `# @inspector_required` exported `Resource` slot, applied on `_ready`), and a **Load From Resource** action so sheets can load assets at runtime too. Author packs as builders under `tools/pack_builders/`, and pin your emission with `EventSheets.round_trips()` in a test like every built-in does.

---

## 11. Troubleshooting

**My class does not appear under New Resource… in the FileSystem dock.**
The class exists only after the sheet compiles and the generated `.gd` is saved. Compile first; if it still does not show, check the sheet has a class name (the window's Name field) and that its host is `Resource`. A freshly added `class_name` can also need an editor restart to enter Godot's class cache.

**The window's Insert button complains at me.**
It needs a row name ("One row is a"), columns whose names are GDScript names (letters, digits and `_`, each one different), a class name nothing else in the project has, and no `.gd` or `.tres` of that name already in the folder. It says which on the window.

**The grid shows in the Inspector but the columns are wrong.**
Re-read the column line syntax: the type goes *after* a colon (`weight: float`), and only `float`, `int`, `bool`, and `String` are the built-in words - anything else after the colon passes through as a raw hint. A choices column needs the `|` separators (`kind: coin|gem|key`).

**My validation message never appears.**
Three checks: the validate function must return a `String` (`""` for valid), the variable's validate attribute must name that exact function (the wizard and `attach_validator` wire this for you), and live Inspector validation runs on `@tool` sheets - the compiled script must be a tool script for the editor to execute it while editing.

**The required warning does not show on my behavior's slot.**
Required slots on loader behaviors come from the resource slot being marked required in the pack; the warning appears in the Scene dock on the node, not in the Inspector panel. For your own sheet's variables, set required in the variable dialog (or pass `"required": true` to `resource_grid`).

**Editing a `.tres` at runtime changes every user of it.**
By design: a resource is shared by everyone who loads it. If a function on your resource mutates its own fields (consuming stock, shuffling entries), call `duplicate(true)` on the asset first when each user needs an independent copy.

**My function needs the scene tree and cannot get it.**
Resources are not in the tree - there is no `get_node`, no `_process`, no signals from gameplay. Keep resource functions to reading and answering; do the spawning, sounds, and node work in the sheet or behavior that loaded the asset.

**I renamed a column and old `.tres` files kept the old key.**
Rows store their column name as the Dictionary key, so old assets keep old keys. After a rename, sweep existing assets (an Inspector button running a "migrate old key to new key" function on the resource is a tidy way to do it), or read both keys during a transition.
