# HUD Kit - Menus and HUDs by Node Name, Zero Wiring

HUD Kit is a Godot EventSheets behavior pack that drives a whole menu or HUD by node name, with no signal wiring and no NodePath dragging. You attach a `HudKitBehavior` behavior to your UI root - a `CanvasLayer` or a `Control` - and that node becomes the driver for everything under it. Every Action, Condition, and Expression targets a descendant by its plain node name: set a `Label`'s text, fill a `ProgressBar`, show or hide a panel, flip between menu screens, or pop a fading toast, all by passing the name string. On top of that, every descendant `Button` wires itself into one `On Button Pressed` trigger at startup, so a menu with twenty buttons needs zero connected signals - you branch on which one fired with a single condition. Name your nodes in the scene, drop the behavior on the root, and the sheet talks to them by name.

---

## Table of Contents

1. [Where this pack shines](#where-this-pack-shines)
2. [Core concepts](#core-concepts)
3. [Setup](#setup)
4. [ACE reference](#ace-reference)
5. [Reading it from expressions](#reading-it-from-expressions)
6. [Floating text styles - the file the manners live in](#floating-text-styles---the-file-the-manners-live-in)
7. [Use cases](#use-cases)
8. [Tips and common mistakes](#tips-and-common-mistakes)

---

## Where this pack shines

- **Live stat bars.** Fill a health, mana, stamina, or XP `ProgressBar` straight from your gameplay values every tick with one Set Bar row, max included.
- **Score and status labels.** Push score, ammo, timer, wave, or coin counts into named `Label`s with Set Text, no `@onready var` references to keep in sync.
- **Main menu screens.** Lay out Play, Options, and Credits as sibling panels and flip between them with a single Switch Screen call - it shows one and hides the rest.
- **Pause and inventory overlays.** Toggle Panel flips a pause screen or bag open and closed from one button, and Is Panel Visible lets you branch on its current state.
- **Menus with lots of buttons.** Every descendant `Button` reports through one On Button Pressed trigger, so a settings screen full of buttons needs no per-button signal connections.
- **Toast notifications.** Pop a bottom-centre "Saved", "Item acquired", or "Achievement unlocked" message that fades itself out after a couple of seconds.
- **Settings tabs.** Treat each settings page as a panel and use Switch Screen to move between Audio, Video, and Controls tabs from their tab buttons.
- **Boss and enemy health bars.** Set Bar takes a max value, so a boss bar can rescale when a new phase raises the boss's max health.
- **Dialogue boxes.** Drop the speaker name into one `Label` and the line into another with two Set Text rows as a conversation advances.
- **Quest and objective trackers.** Keep an on-screen objective `Label` current by writing the new goal text whenever the quest state changes.
- **Confirmation dialogs.** Show a "Are you sure?" panel on a destructive button, then hide it again on Yes or No, reading Button Is to tell them apart.
- **Runtime-spawned UI.** After you instance new buttons at runtime, one Connect Buttons call re-wires them into the same On Button Pressed trigger.

---

## Core concepts

The pack has a small, consistent mental model. Learn these ideas and every ACE reads the same way.

**The node you attach to is the driver.** You drop one `HudKitBehavior` under your UI root (a `CanvasLayer` or `Control`). Its parent is its "host", and every lookup happens beneath that host. You do not pass the behavior around or reference it by an id - the ACEs act on the behavior living on the node they are placed on.

**Everything works by name.** Instead of exported NodePaths or dragged signal connections, you pass the plain node name as a string. Set Text `"ScoreLabel"`, Show Panel `"PauseMenu"`, Set Bar `"HealthBar"` - each one finds the first descendant of the host with that name. The lookup is recursive (it searches the whole subtree, not just direct children) and cached, so repeated calls to the same name are cheap. This is why you name your UI nodes clearly in the scene: the name in the scene is the handle the sheet uses.

**Panels are any CanvasItem.** Show Panel, Hide Panel, Toggle Panel, and Switch Screen all accept anything that can be shown or hidden - a `Control`, a `Panel`, a `Node2D`, a `CanvasLayer` child. A "panel" here just means "a named thing with a visible flag", so the same four actions manage menu screens, overlays, popups, and HUD widgets alike.

**Switch Screen is the menu mover.** Switch Screen shows the named panel and hides its siblings - every other panel that shares the same parent. That is the one-call way to flip a menu from the Play screen to the Options screen: put your screens as siblings under one container, and Switch Screen `"OptionsScreen"` reveals it while hiding the rest. Show and Hide Panel touch only the one panel you name; Switch Screen touches the whole sibling group.

**A needle is a bar with a middle.** Some values are not a fill from empty to full - balance on a rail or in a manual, a tug-of-war, a lean, a tuning dial. What matters is how far from dead centre the value has drifted and which side it is on, which is a thing a bar physically cannot show. **Set Needle** takes a value from -1 to 1 and draws it as a needle inside any named Control, with a mark at the middle and a warning colour past the mark you name. The needle and the mark are built inside that Control the first time the row runs, so all the scene has to contain is an empty box of the right size. `needle_colour` and `needle_warning_colour` in the Inspector are the two colours it uses.

**Bars are any Range.** Set Bar and Bar Value work on `ProgressBar`, `TextureProgressBar`, or any other `Range` node. Set Bar writes the current value, and if you pass a `max_value` greater than zero it sets the maximum too - pass `0` for the max when you only want to move the fill and leave the range alone. Bar Value reads the current value back out (it returns `0` if the name is not a Range).

**A bar with a lag is the one HUD element every game has.** Run **Set Bar Lag** once at startup -
`"HealthBar"`, `0.6`, a dark red - and the bar grows an underlay that stays where the value used to
be, waits those 0.6 seconds, then slides down to the new value, taking the same 0.6 seconds to cross
the whole bar. A player sees how much they just lost rather than only how much they have left. A bar
going UP has nothing to trail, so the underlay lands with it. The underlay is one `ColorRect` built
inside the bar the first time it is needed, covering only the empty stretch between the two values,
and hidden whenever they agree; the tick that moves it parks itself the moment no bar is lagging, so
a HUD that never calls Set Bar Lag runs none of it. **Bar Lag Value** reads where the underlay has
got to and **Is Bar Lagging** is true while it is still catching up - the pair a "you are about to
die" flash reads. The lag watches the bar, so it does not matter whether the value came from Set Bar,
from a sheet writing the Range, or from an animation.

**Keep Above puts a control over a thing in the world.** **Keep Above** takes the nodes themselves,
not names, so every enemy can have its own bar: the control, the object (2D or 3D) and an offset in
screen pixels. The bottom middle of the control sits at the object's place plus the offset (default
`Vector2(0, -40)`), in the same drawn frame as the object, until **Stop Keeping Above**. Keeping the same
control again changes its object and offset. While the object is hidden or behind the camera the
control is not drawn; only the drawing is turned off, so its `visible` stays what your game set (and a
button kept this way can still be clicked where it last was). When the object is freed the control is
hidden with `hide()`. A Container or anchors would move the control; Keep Above puts it back every
frame, so give a kept control a parent that does not lay it out. With physics interpolation on, a bar
over a 2D object can run up to one physics tick ahead of it.

**A bar you use again needs Show.** When its object is freed, the bar is hidden and let go. **Keep Above** on a new
object moves the bar but does not show it, so add **Show Panel** (or Godot's own Show) beside it.

**With a SubViewport, keep the bar in the same one as the object.** Keep Above uses the object's place in the
viewport the object is in. A bar outside that SubViewport, for example on the main screen of a split screen game,
ends up in the wrong place. Put a CanvasLayer with the bar inside the SubViewport, next to the object's level.

The control may sit on a CanvasLayer that is moved, scaled, rotated or follows the view. One that follows
the view needs its Follow Viewport Scale at 1: at another scale Godot draws the layer somewhere else than
it reports. An enemy scene can carry its own HUD Kit: when it is freed, the control it kept is hidden with
it, wherever that control lives. When only the HUD Kit is freed, the control stays where it is and is
drawn again. Before another HUD Kit takes a control over, use **Stop Keeping Above** on the first one.

**Text targets are any node with a text property.** Set Text writes to a named `Label`, `RichTextLabel`, `Button`, or `LineEdit` - anything with a `text` property. One action covers captions, buttons, and input fields.

**One trigger for the whole button set.** At startup the behavior walks its host subtree, finds every `Button` (technically any `BaseButton`), and connects each one's pressed signal into a single `On Button Pressed` trigger. When any button is clicked, that one trigger fires and the button's name lands in Last Button Name. You react by branching with the Button Is condition (or reading Last Button Name), so a menu with many buttons needs exactly one trigger event and zero manual signal connections. The auto-wiring is controlled by the `auto_connect_buttons` Inspector toggle; if you spawn buttons after startup, re-run the wiring with the Connect Buttons action (it is idempotent - a button already connected is skipped).

**Toasts are fire-and-forget.** Show Toast creates a temporary bottom-centre `Label`, shows your message, waits `toast_seconds`, fades it out, and frees it - all on its own. You do not create or manage the label; you just hand it a string.

---

## Setup

**1. Attach the behavior.** Add a `HudKitBehavior` behavior as a child of your UI root node - a `CanvasLayer` or a `Control` that all your menu and HUD nodes live under (open the pack sheet and use Tools > Attach to Selected Node, or drop the pack node in). Its parent becomes the host it drives.

**2. Name your UI nodes.** Because every ACE targets a node by name, give your labels, bars, panels, and buttons clear names in the scene tree - `ScoreLabel`, `HealthBar`, `PauseMenu`, `StartButton`. Those exact strings are what you pass in the sheet.

**3. Set the Inspector knobs (optional).** Select the behavior node and adjust the two properties:

| Property | Default | What it does |
|---|---|---|
| `auto_connect_buttons` | `true` | On Ready, wires every descendant Button's pressed signal into On Button Pressed. Turn it off if you want to wire buttons yourself with Connect Buttons at a specific time. |
| `toast_seconds` | `2.0` | How long a toast stays on screen before it fades out (in seconds). |

**4. Drive the UI from the sheet.** Push values into named nodes, and react to button presses through the one trigger. Here is a complete first HUD - a score label, a live health bar, and a Start button, with no signals wired:

```
On Ready
  -> HUD | HUD Kit: Set Text  "ScoreLabel", "Score: 0"

On process
  -> HUD | HUD Kit: Set Bar  "HealthBar", Player.hp, Player.max_hp

On Button Pressed
  Condition: HUD | HUD Kit  Button Is  "StartButton"
    -> (start the game)
```

Because `auto_connect_buttons` is on, the `StartButton` wired itself at startup - you did not connect a thing. Set Bar passes `Player.max_hp` so the bar's range tracks the player's max, and the On Button Pressed / Button Is pair is the whole pattern for reacting to any button in the menu.

---

## ACE reference

On the canvas these rows read as styled sentences - parameter values in **bold**, node references in *italic*, exactly as the rows draw them:

- Set text of **control_name** to **text**
- Set bar **bar_name** to **value** of **max_value**
- Show toast **text**
- Pop floating text **text** as **style** at **at**

All ACEs live in the **UI** category and act on the `HudKitBehavior` behavior of the node they are placed on. Every target is passed by its node name string; the lookup is recursive under the host and cached.

### Actions

| Action | Parameters | Description |
|---|---|---|
| Connect Buttons | (none) | Wires every descendant Button's pressed signal into On Button Pressed. Idempotent (already-connected buttons are skipped) - re-run it after spawning new buttons. Runs automatically at startup when `auto_connect_buttons` is on. |
| Set Text | `control_name` (String), `text` (String) | Sets the text of a named Label, RichTextLabel, Button, or LineEdit. |
| Set Bar | `bar_name` (String), `value` (float), `max_value` (float) | Sets a named ProgressBar / TextureProgressBar (any Range) value. Also sets its max when `max_value` is greater than 0; pass 0 to leave the range untouched. |
| Set Bar Lag | `bar_name` (String), `seconds` (float), `lag_colour` (Color) | Gives a named bar an underlay that follows it DOWN after a delay, so a hit shows how much was just lost. It WATCHES the bar rather than being told, so any way the value is set trails the same. Seconds of 0 takes the underlay away again. |
| Set Needle | `needle_name` (String), `value` (float), `warn_at` (float) | Shows a value from -1 to 1 as a needle inside a named Control, with a mark at dead centre. The needle is built the first time this runs, so the scene only needs an empty box of the right size. Past the warning mark the needle turns `needle_warning_colour`. |
| Keep Above | `ui` (Control), `object` (Node), `offset` (Vector2) | Keeps a control above a 2D or 3D object on screen: the bottom middle of the control sits at the object's place plus the offset in screen pixels. Stays until Stop Keeping Above. On a CanvasLayer that follows the view, leave Follow Viewport Scale at 1. |
| Stop Keeping Above | `ui` (Control) | Lets go of a kept control: it stays where it is, shown or hidden as your game left it. |
| Show Panel | `panel_name` (String) | Makes a named panel (any CanvasItem) visible. |
| Hide Panel | `panel_name` (String) | Hides a named panel (any CanvasItem). |
| Toggle Panel | `panel_name` (String) | Flips a named panel's visibility on or off. |
| Switch Screen | `panel_name` (String) | Shows the named panel and hides its sibling panels - one call flips a whole menu screen. |
| Show Toast | `text` (String) | Pops a bottom-centre message that fades out after `toast_seconds`. Creates and frees the label for you. |
| Pop Floating Text | `text` (String), `at` (Vector2), `color` (Color) | Pops a damage number or a score in the colour you give it. It drifts up, fades out and frees itself. |
| Pop Floating Text As | `text` (String), `style` (String), `at` (Vector2) | Pops a damage number in the colour its kind is drawn in - fire orange, ice blue - taken from the DamageTypeSet in this behaviour's Inspector rather than typed into the row. The style `crit` draws the number `crit_text_scale` times bigger. Point Text Styles at a FloatingTextStyles file and the style also says how big, how far it rises, how hard it shakes and how long it stays. A style nothing names is drawn white and plain, so a game with neither file still gets its numbers. |

### Conditions

| Condition | Parameters | Description |
|---|---|---|
| Button Is | `button_name` (String) | Whether the button that most recently fired On Button Pressed has this name. |
| Is Panel Visible | `panel_name` (String) | Whether a named panel (any CanvasItem) is currently visible. |
| Is Bar Lagging | `bar_name` (String) | Whether a named bar's underlay is still catching up with the value - true while the trail is showing. |

### Expressions

| Expression | Parameters | Returns | Description |
|---|---|---|---|
| Last Button Name | (none) | String | The name of the button that most recently fired On Button Pressed ("" before any press). |
| Bar Value | `bar_name` (String) | float | The current value of a named Range (0 if the name is not a Range). |
| Bar Lag Value | `bar_name` (String) | float | Where the underlay has got to. The bar's own value when no lag is armed, so it is safe to read either way. |

### Triggers

| Trigger | Fires when |
|---|---|
| On Button Pressed | Any descendant Button (wired by Connect Buttons or automatically at startup) is pressed. The button's name is available through Last Button Name and Button Is. |

### Inspector properties

| Property | Type | Default | Range |
|---|---|---|---|
| `auto_connect_buttons` | bool | `true` | on / off |
| `toast_seconds` | float | `2.0` | 0.2 - 10 (step 0.1) |
| `needle_colour` | Color | light blue | the needle of Set Needle, inside its warning mark |
| `needle_warning_colour` | Color | red | the needle once the value is past the mark |
| `damage_types` | Resource | (none) | a DamageTypeSet, or empty |
| `crit_text_scale` | float | `1.6` | 1 - 4 (step 0.1) |
| `text_styles` | Resource | (none) | a FloatingTextStyles, or empty |

### Inspector properties are ACEs too

Every property this pack exposes in the Inspector is also reachable from the picker, generated for you:
an expression named after the property reads it, a **Set ...** action writes it, and for number properties
**Add To ...** and **Subtract From ...** adjust it by an amount. They sit in the pack's own category
alongside the vocabulary above, so any knob you can set in the Inspector is also something a sheet can read and
change while the game runs.

---

## Reading it from expressions

The ƒx **Expressions** panel lists this pack's settings and readings under the object's own name
once the behaviour is attached (under **Other behaviours** until then), ready to insert:

- `$HudKitBehavior.auto_connect_buttons` inserts the **Auto Connect Buttons** entry straight into any expression
- `$HudKitBehavior.toast_seconds` inserts the **Toast Seconds** entry straight into any expression

The `$HudKitBehavior` token stays selected after insert, so retargeting to your child's actual name
is one keystroke, or a node drag. Attaching this behaviour at runtime instead? Set **Behaviour
lookups** in **EventSheets Settings** to `get_node_or_null` and the same entries insert as
`get_node_or_null("HudKitBehavior")` chains. These find the child only by that name, and a child added from code
gets a name such as `@Node@3` unless you give it one: set its `name` to `HudKitBehavior` before `add_child()`, or
put the running node's real name in the entry. While **Live
Values** streams from a running game, the list is read from the running node, so a behaviour
attached at runtime appears under its real name. With your node selected in the Scene dock, or its
scene open, the list is read from that node's own children before you press Run.

## Floating text styles - the file the manners live in

A damage number, a heal, a coin, a critical: the same pop in different manners. **FloatingTextStyles**
is where a project writes that handful down - a plain Godot resource you own, in your own folder,
holding one row per manner:

If you added HUD Kit from the Behaviour library, add **Floating Text Styles Resource** from it too (**Menu ▸ Sheet ▸
Behaviour library…**): adding HUD Kit does not bring it, and without it there is no **FloatingTextStyles** to
create.
The damage colours come from a **DamageTypeSet**, which is **Damage Type Set Resource** in the library.

| Field | What it says |
| --- | --- |
| `style_names` | What the manners are called: `normal`, `crit`, `heal`, whatever yours are |
| `sizes` | How much bigger than the ordinary label each is drawn - 1 is the size you designed |
| `colors` | The colour each is drawn in |
| `rises` | How far the number floats up before it goes, in pixels |
| `shakes` | How hard it shakes on the way, in pixels - 0 is a clean rise |
| `lifetimes` | How long it stays, in seconds |
| `colour_from_damage_type` | The manners whose colour comes from the HIT rather than from this file |
| `set_name` | A label for your own reference - nothing reads it. Leave it blank and the file's own name is the set's name |

The six lists are read **in step**: the third name's size is the third size. A manner the file has
never heard of is answered with the plain default rather than an error, so a file half-written while
you are still deciding still works.

Point the behaviour's **Text Styles** property at your file and Pop Floating Text As draws by it:
the manner's own size, rise, shake and lifetime, and its colour - unless the manner is one of the
ones listed in `colour_from_damage_type`, which take the colour of the hit instead. A game that
names no file gets exactly the numbers it always had.

One starter ships beside the class - `normal`, `crit` and `heal` - and it is a file to edit, rename,
duplicate or delete. There is no list of manners inside the plugin, because a list of manners is a
list of somebody else's game.

**The colour has a second door.** A manner listed in `colour_from_damage_type` takes its colour from
the damage that caused it instead of from this file, which is what lets a fire number be orange and
an ice one blue without a colour being typed into either row. `colour_of(name, damage_colour)` simply
prefers the colour it was handed for those manners, so a project with no damage types at all passes
nothing, gets the file's own colours, and never notices the door is there. The **Pop Floating Text
As** action already takes its colour from the project's `DamageTypeSet`; this file is where the rest
of the manner - the size, the rise, the shake and how long it stays - is written down.

Reading it from a sheet is an ordinary expression on the resource:

```gdscript
var styles := load("res://ui/floating_text_styles.tres")
styles.size_of("crit")                       # 1.6
styles.lifetime_of("heal")                   # 0.8
styles.colour_of("normal", last_damage_hue)  # the hit's own colour
```

---

## Use cases

Each example targets the `HudKitBehavior` behavior on the named node (here a UI root called `HUD` or `Menu`). Node names in quotes are the scene names of descendants under that root.

### 1. Live health bar from gameplay

Fill a health bar straight from the player's values every frame. Passing the max keeps the bar's range in step if the max ever changes.

```
On process
  -> HUD | HUD Kit: Set Bar  "HealthBar", Player.hp, Player.max_hp
```

### 2. Score and ammo labels

Keep two labels current without holding any node references. Set Text finds each label by name.

```
On Score Changed
  -> HUD | HUD Kit: Set Text  "ScoreLabel", "Score: " + str(Game.score)

On Ammo Changed
  -> HUD | HUD Kit: Set Text  "AmmoLabel", str(Weapon.ammo) + " / " + str(Weapon.mag_size)
```

### 3. Main menu screen switching

![The Menu Starter showcase running: a title, Start, Settings and Quit, every button routed through one trigger](../images/menu-starter.png)

Lay out Play, Options, and Credits as sibling panels under one container. Switch Screen shows one and hides its siblings in a single call, so each tab button flips the whole screen.

```
On Button Pressed
  Condition: Menu | HUD Kit  Button Is  "OptionsButton"
    -> Menu | HUD Kit: Switch Screen  "OptionsScreen"
  Condition: Menu | HUD Kit  Button Is  "CreditsButton"
    -> Menu | HUD Kit: Switch Screen  "CreditsScreen"
  Condition: Menu | HUD Kit  Button Is  "BackButton"
    -> Menu | HUD Kit: Switch Screen  "MainScreen"
```

### 4. One trigger drives every menu button

You never connect a button signal. Every descendant button routes through On Button Pressed, and you branch on Button Is. Add a new button to the scene and it just works.

```
On Button Pressed
  Condition: Menu | HUD Kit  Button Is  "StartButton"
    -> (load first level)
  Condition: Menu | HUD Kit  Button Is  "QuitButton"
    -> (quit the game)
```

### 5. Pause overlay toggle

One button flips a pause panel open and closed. Toggle Panel does not care about its current state - it just inverts it.

```
On Button Pressed
  Condition: HUD | HUD Kit  Button Is  "PauseButton"
    -> HUD | HUD Kit: Toggle Panel  "PauseMenu"
```

### 6. Toast on item pickup

Pop a self-fading message when the player grabs something. No label to create, position, or clean up.

```
On Item Picked Up
  -> HUD | HUD Kit: Show Toast  "Picked up " + Item.display_name
```

### 7. Settings tabs

Treat each settings page as a sibling panel and let the tab buttons move between them. Switch Screen keeps exactly one page visible.

```
On Button Pressed
  Condition: Settings | HUD Kit  Button Is  "AudioTab"
    -> Settings | HUD Kit: Switch Screen  "AudioPage"
  Condition: Settings | HUD Kit  Button Is  "VideoTab"
    -> Settings | HUD Kit: Switch Screen  "VideoPage"
  Condition: Settings | HUD Kit  Button Is  "ControlsTab"
    -> Settings | HUD Kit: Switch Screen  "ControlsPage"
```

### 8. Inventory panel with a state guard

Open the bag on one button, and only show a "closing" toast when it was actually open. Is Panel Visible reads the current state before you flip it.

```
On Button Pressed
  Condition: HUD | HUD Kit  Button Is  "BagButton"
    Condition: HUD | HUD Kit  Is Panel Visible  "InventoryPanel"
      -> HUD | HUD Kit: Show Toast  "Bag closed"
    -> HUD | HUD Kit: Toggle Panel  "InventoryPanel"
```

### 9. Boss health bar that rescales on a phase change

Set Bar takes a max, so when a boss enters a new phase with more health, the same action both raises the range and sets the fill.

```
On Boss Phase Changed
  -> HUD | HUD Kit: Set Bar  "BossBar", Boss.hp, Boss.max_hp
  -> HUD | HUD Kit: Set Text  "BossNameLabel", Boss.phase_title
```

### 10. Low-health warning read from the bar

Read a bar's current value back with Bar Value and flash a warning when it drops. This reads the UI itself, so it stays true even if something else moved the bar.

```
Every 0.5 seconds
  Condition: HUD | HUD Kit  [Expression] Bar Value  "HealthBar"  <  20
    -> HUD | HUD Kit: Show Panel  "LowHealthVignette"
  Else
    -> HUD | HUD Kit: Hide Panel  "LowHealthVignette"
```

### 11. Confirmation dialog flow

A destructive button raises a confirm panel; Yes and No both hide it, and you act only on Yes. Button Is tells the three buttons apart under the one trigger.

```
On Button Pressed
  Condition: HUD | HUD Kit  Button Is  "DeleteSaveButton"
    -> HUD | HUD Kit: Show Panel  "ConfirmPanel"
  Condition: HUD | HUD Kit  Button Is  "ConfirmYesButton"
    -> (delete the save file)
    -> HUD | HUD Kit: Hide Panel  "ConfirmPanel"
    -> HUD | HUD Kit: Show Toast  "Save deleted"
  Condition: HUD | HUD Kit  Button Is  "ConfirmNoButton"
    -> HUD | HUD Kit: Hide Panel  "ConfirmPanel"
```

### 12. Re-wiring buttons after spawning UI

When you build a level-select grid at runtime, the new buttons are not wired yet. One Connect Buttons call folds them all into the same On Button Pressed trigger.

```
On Level Grid Built
  -> HUD | HUD Kit: Connect Buttons

On Button Pressed
  Condition: HUD | HUD Kit  Button Is  "Level_3"
    -> (load level 3)
```

### 13. Quest objective tracker

Keep an on-screen objective label current whenever the quest advances. One Set Text row per update.

```
On Objective Updated
  -> HUD | HUD Kit: Set Text  "ObjectiveLabel", Quest.current_objective_text
```

### 14. Dialogue box driven by name and line

Two labels, two Set Text rows: the speaker's name in one, their line in the other, updated as the conversation moves.

```
On Dialogue Line
  -> HUD | HUD Kit: Set Text  "SpeakerLabel", Line.speaker
  -> HUD | HUD Kit: Set Text  "DialogueLabel", Line.text
```

### 15. Level-complete banner and toast

Reveal a results panel and pop a celebratory toast at the same moment, then read a button to move on.

```
On Level Complete
  -> HUD | HUD Kit: Show Panel  "ResultsPanel"
  -> HUD | HUD Kit: Set Text  "ResultTimeLabel", "Time: " + Game.formatted_time
  -> HUD | HUD Kit: Show Toast  "Level complete!"

On Button Pressed
  Condition: HUD | HUD Kit  Button Is  "NextLevelButton"
    -> (load the next level)
```

### 16. Damage numbers that say what hurt

The Health pack's typed damage writes what kind the hit was and what it came to; this row draws it in that kind's colour without the sheet naming a colour anywhere. Point `damage_types` at your DamageTypeSet in the Inspector first.

```
On Damaged (Enemy)
  -> Action: UI | HUD Kit  Pop Floating Text As  Enemy.last_damage_dealt, Enemy.last_damage_type, Enemy.global_position
```

Add one condition and a critical reads as a critical:

```
On Damaged (Enemy)
  Condition: Health | Health  Last Hit Was A Crit
    -> Action: UI | HUD Kit  Pop Floating Text As  Enemy.last_damage_dealt, "crit", Enemy.global_position
```

### 17. One health bar for the enemy you hit last

The scene has one `EnemyBar` (a ProgressBar) under the HUD root, hidden at the start. Every enemy that is hit
borrows it.

```
On Ready
  -> HUD | HUD Kit: Hide Panel  "EnemyBar"

On Enemy Hit  (enemy)
  -> HUD | HUD Kit: Keep Above  $EnemyBar, enemy, Vector2(0, -40)
  -> HUD | HUD Kit: Set Bar  "EnemyBar", enemy.health, enemy.max_health
  -> HUD | HUD Kit: Show Panel  "EnemyBar"
```

In GDScript, on the HUD root:

```gdscript
func _on_enemy_hit(enemy: Node2D) -> void:
	$HudKitBehavior.keep_above($EnemyBar, enemy, Vector2(0, -40))
	$HudKitBehavior.set_bar("EnemyBar", enemy.health, enemy.max_health)
	$HudKitBehavior.show_panel("EnemyBar")
```

When that enemy is freed the bar hides by itself. Show Panel is what brings it back for the next one: Keep Above
alone moves the bar and leaves it hidden.

### Other use cases

**Combo meter.** Write the current combo count into a label with Set Text and mirror the decay timer in a bar with Set Bar, so the whole "keep the streak alive" readout is two rows fed from your combat variables.

**Tutorial hint overlays.** Keep each hint as a named panel and Show Panel it when the player enters a teaching zone, Hide Panel when they perform the move - contextual tips with no dedicated tutorial UI code.

**Racing HUD.** Lap counter and position go into labels, a speed or boost gauge into a Range bar, and the pause and results screens flip with Switch Screen, covering an entire racing overlay with the same four actions.

**Oxygen gauge that only appears underwater.** Show Panel the gauge when the player submerges, drive it with Set Bar every tick, and Hide Panel it back on the surface, so the HUD stays clean until the stat actually matters.

**Cutscene HUD hiding.** Put the whole gameplay HUD under one named panel and Hide Panel it when a cutscene starts, then Show Panel it after - one string toggles the entire interface instead of touching every widget.

---

## Tips and common mistakes

- **The node you attach to is the driver - there is no id to pass.** Every Action, Condition, and Expression acts on the `HudKitBehavior` of the node it is placed on, and searches the subtree under that node's parent. Attach it once to the root that holds your UI, not to each widget.
- **Names must match the scene exactly.** The string you pass is fed to a recursive name lookup, so `"HealthBar"` finds a node named `HealthBar` anywhere below the host. A typo or a renamed node finds nothing and the action quietly does nothing - if a bar will not fill or a panel will not show, check the name against the scene tree first.
- **Set Bar's third argument is the max, and 0 means "leave it".** Pass the real max (`Player.max_hp`) when you want the bar's range to track it, or pass `0` when you only want to move the fill and keep the max the node already has. Passing a small nonzero number by accident will shrink the whole range.
- **Switch Screen only hides siblings - lay your screens out as siblings.** Switch Screen shows the named panel and hides the other panels that share its parent. If your menu screens are scattered under different parents, it will not hide them; put all the screens for one group under a single container so one Switch Screen call flips between them cleanly.
- **Show, Hide, and Toggle touch only the one panel you name.** Unlike Switch Screen, these three do not affect any other panel. Use them for standalone overlays (pause, inventory, a popup) and use Switch Screen for a set of mutually exclusive screens.
- **You do not connect button signals - the pack does.** With `auto_connect_buttons` on, every descendant button is wired at startup into the single On Button Pressed trigger. Do not also connect a button's pressed signal by hand, or your handler and the pack will both fire.
- **Buttons spawned after startup need Connect Buttons.** The automatic wiring runs once, at ready. If you instance buttons later (a level grid, a dynamic list), call the Connect Buttons action once afterward. It is safe to call repeatedly - buttons already wired are skipped.
- **Branch on the button inside On Button Pressed, not with separate triggers.** There is one trigger for all buttons. React by nesting Button Is conditions (or reading Last Button Name) under a single On Button Pressed event, one condition per button you care about.
- **Set Text needs a node with a text property.** It writes to a Label, RichTextLabel, Button, or LineEdit. Pointing it at a plain container or a bar does nothing - use Set Bar for a Range and Set Text for text nodes.
- **Toasts manage themselves - do not build your own label.** Show Toast creates, positions, fades, and frees its label for you, timed by `toast_seconds`. Tune the duration in the Inspector rather than adding your own timer or cleanup logic.
