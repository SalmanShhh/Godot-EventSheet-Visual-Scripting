# Simple Abilities - Cooldowns, Charges, and Tags, One Behavior Per Node

Simple Abilities is a Godot EventSheets behavior pack that gives any node a small ability manager. You attach a `SimpleAbilitiesBehavior` behavior to a host Node - a player, an enemy, a turret, a vehicle - and that node can now hold as many named abilities as you like: a `"dash"`, a `"fireball"`, a `"heal"`, a `"shield"`. Each ability is identified by a string id and carries its own cooldown, its own stack charges that regenerate over time, an optional auto-expire timer, custom key/value data, and any number of tags. You grant abilities, put them on cooldown, spend charges, and query how much time is left, all with plain event-sheet rows. Triggers fire when abilities are created, activated, become ready, gain or spend a stack, or get removed - and because one behavior manages many abilities, the triggers report which ability fired through the Current Ability ID expression. It is a per-node behavior, so there is no manager singleton to route through: every Action, Condition, and Expression targets the abilities on the node you drop it on.

---

## Table of Contents

1. [Where this pack shines](#where-this-pack-shines)
2. [Which clock do I want?](#which-clock-do-i-want)
3. [Core concepts](#core-concepts)
4. [Setup](#setup)
5. [Data-driven loadouts (AbilitySetResource)](#data-driven-loadouts-abilitysetresource)
6. [ACE reference](#ace-reference)
7. [Reading it from expressions](#reading-it-from-expressions)
8. [Use cases](#use-cases)
9. [Tips and common mistakes](#tips-and-common-mistakes)

---

## Where this pack shines

- **Player skill cooldowns.** A dash, a blink, or a grapple that rests for a fixed time after use, with a clean "ready again" trigger for the HUD.
- **Charge-based abilities.** A double or triple dash where each charge regenerates on its own timer, so the player can burst two in a row then wait.
- **Long-cooldown ultimates.** A big move on a 60-second timer, with Cooldown Progress driving a radial fill and On Ability Ready flashing the icon.
- **Temporary power-ups.** A pickup grants a `"rapid_fire"` ability that auto-removes after 8 seconds, firing On Ability Removed to clean up the effect.
- **Cooldown-reduction stats.** A haste buff sets the global cooldown multiplier to 0.8 so every future Set Ability Cooldown is 20% shorter, no per-ability math.
- **Reset-on-kill mechanics.** Score a kill and instantly refresh the dash charge, the classic aggressive-movement reward loop.
- **Spell hotbars.** Several named spells on one caster, each with its own cooldown and charges, read straight into a bar of HUD slots.
- **Silence and disable effects.** A silence disables every ability so activation fails until it lifts, without deleting any of them.
- **Toggle and channeled abilities.** A shield or a stealth that stays "active" until toggled off, tracked with the active flag instead of a loose boolean.
- **Class kits and loadouts.** Tag abilities `"fire"`, `"ice"`, or `"movement"` and enable, disable, or refresh a whole group in one row.
- **Roguelite ability grants.** Level up or pick a card to grant a new ability by id, and drop abilities you no longer have.
- **Limited-use items.** A potion belt with three charges that refills at a shop, using stacks as the count and On Max Stacks Reached for a "full" cue.

---

## Which clock do I want?

There are four ways to hold time in a project, and they do not overlap much. Pick by the question
you are actually asking:

| The question you are asking | The rows that answer it | Where they live |
| --- | --- | --- |
| "Do this once, N seconds from now, on THIS node" | Start Timer, Stop Timer, On Timer | the Timer pack (attach a behavior) |
| "Am I allowed to dash yet?", held by the pause menu and by slow motion | Put On Cooldown, Is Off Cooldown, Cooldown Fraction, Reduce Cooldown By, Clear Cooldown, On Cooldown Ready | built in, the Time shelf |
| The same question, but the clock must keep running whatever the game does | Start Cooldown, Cooldown Is Ready, Cooldown Time Left | built in, the Time shelf |
| "Show 01:23 counting down", pausable, with a finish to react to | Start Countdown, Countdown Text, Pause Countdown, Resume Countdown, On Countdown Finished | built in, the Time shelf |
| "How long did that take?", with laps | Start Stopwatch, Record Lap, Stopwatch Text, Lap Text | built in, the Time shelf |
| A cooldown that belongs to an ABILITY, with charges, tags and a loadout behind it | Activate Ability, Is Ability Ready, Set Ability Cooldown, On Ability Ready | the Simple Abilities pack |

The built-in Time rows take a NAME rather than a node, so a cooldown started in one event is asked
about in another with no wiring between them, and a HUD sheet on a different node can read the same
clock. The Timer pack takes no name because it IS the clock: one behavior, one countdown, and On
Timer fires on the node it is attached to. The built-in cooldown rows named "Put On Cooldown" and
"Is Off Cooldown" run on game time by default, which is what makes a pause menu and a slow-motion
moment hold them; the older "Start Cooldown" pair beside them is realtime and always has been, so
both spellings stay and the row you pick is the clock you get.

---

## Core concepts

The model is small. Learn these seven ideas and the rest is just calling the right row.

**An ability is a named slot on the node.** Everything is keyed by a string id you pick - `"dash"`, `"fireball"`, `"potion"`. One `SimpleAbilitiesBehavior` holds a whole dictionary of them, so a single player node can own every skill it has. You grant one with **Create Ability** (or one of the richer create actions), and remove it with **Remove Ability**. Passing an id that was never created is a safe no-op for most actions, so a typo fails quietly rather than crashing - if an ability never seems to work, check the id spelling first.

**Cooldown regenerates charges.** Readiness is gated by charges, not by the cooldown directly: **Is Ability Ready** is true when the ability is enabled and has at least one charge. When charges are below the max the cooldown timer runs and hands one back, then fires On Ability Ready. For a plain one-charge ability this behaves exactly like a rest timer - activating it spends the charge and starts the cooldown, and it stays unusable until the cooldown returns that charge. The create-with-cooldown actions bake the timer length in. **Set Ability Cooldown** starts a timer by hand; **Reset Cooldown** clears the timer, but it does not refill a spent charge - restore that with **Set Stacks** or **Add Stacks**.

**Stacks are charges that refill.** An ability can hold several charges (max stacks). Activating spends one charge; when charges are below the max, a cooldown timer runs and hands back one charge at a time. That is how "two dashes, then wait for each to come back" works with zero extra wiring. **Create Ability With Cooldown And Stacks** sets this up; **Add Stacks**, **Set Stacks**, and **Consume Ability Stack** adjust the count by hand.

**Activate is the "use it" action.** **Activate Ability** only succeeds if the ability is enabled and has at least one charge. On success it spends a charge, starts the regen cooldown if needed, and fires On Stack Consumed then On Ability Activated. If it is not ready, the call does nothing - so you can call it freely and let it self-gate, or guard it with the **Is Ability Ready** condition for feedback.

**Temporary abilities auto-expire.** **Create Temporary Ability** grants an ability that removes itself after N seconds (calling it again refreshes the timer). **Remove Ability After Duration** schedules that expiry on an ability you already have. When the timer runs out the ability is deleted and On Ability Removed fires.

**Tags group abilities for bulk work.** **Add Tag** labels an ability - `"fire"`, `"movement"`, `"consumable"`. Then one row can act on every ability carrying a tag: **Set Abilities With Tag Enabled**, **Remove All Abilities With Tag**, **Reset Cooldown For Abilities With Tag**. You can also count and list abilities by tag for a loadout screen.

**Triggers fire for any ability - read which one.** There is one On Ability Activated, one On Ability Ready, and so on, shared by every ability on the node. To tell which ability set off the trigger, read the **Current Ability ID** expression, or gate the reaction with the **Current Ability Is** condition. Enabled versus active is a related distinction worth pinning down: **enabled** means the ability is allowed to activate (a silence disables it); **active** is a free flag you set yourself for toggle or channeled abilities (a shield that is currently up).

---

## Setup

**1. Attach the behavior.** Add a `SimpleAbilitiesBehavior` behavior as a child of the node that should own the abilities - your player, an enemy, a vehicle (open the pack sheet and use Tools > Attach to Selected Node, or drop the pack node in). The behavior acts on its parent, and any Node works as the host. Each node that needs its own abilities gets its own behavior.

**2. Optional Inspector knobs.** Select the behavior node and set either property from the Inspector - neither is required to start:

| Property | Default | What it does |
|---|---|---|
| `cooldown_multiplier` | `1.0` | Multiplies every future Set Ability Cooldown. `0.8` = 20% shorter cooldowns; `1.5` = 50% longer. Also settable at runtime with Set Cooldown Multiplier. |
| `ability_set` | `null` | Optional data-driven loadout. Drop an `AbilitySetResource` (`.tres`) here and every ability listed in it is created automatically on ready - no Create rows needed. See [Data-driven loadouts](#data-driven-loadouts-abilitysetresource). |

**3. Grant, use, react.** Three moves: create your abilities on ready, activate them on input, and react in the triggers. Here is a complete first ability - a dash with a 2-second cooldown:

```
On Ready
  -> Player | Simple Abilities: Create Ability With Cooldown  "dash", 2.0, true

On "dash" key pressed
  Condition: Player | Simple Abilities  Is Ability Ready  "dash"
    -> Player | Simple Abilities: Activate Ability  "dash"

On Ability Activated
  Condition: Player | Simple Abilities  Current Ability Is  "dash"
    -> Player: apply dash velocity

On Ability Ready
  Condition: Player | Simple Abilities  Current Ability Is  "dash"
    -> HUD: flash the dash icon
```

`reset_instantly` true means the dash starts ready. Activating spends its single charge and starts the 2-second cooldown; when the timer ends the charge comes back and On Ability Ready fires. The Current Ability Is guards make sure each reaction only runs for its own ability, since the triggers are shared across everything on the node.

---

## Data-driven loadouts (AbilitySetResource)

The examples above build abilities with a burst of Create rows in `On Ready`. That is perfect for one player, but once you have several classes - a mage, a rogue, a knight - or you want a designer to tune numbers without touching the sheet, it is nicer to keep each loadout in a **data file**. That is what `AbilitySetResource` is for: a small Custom Resource that lists a whole set of abilities as a grid, saved as a `.tres` asset you edit in Godot's Inspector.

If you added Simple Abilities from the Behaviour library, add **Ability Set Resource** from it too (**Menu ▸ Sheet ▸
Behaviour library…**): adding Simple Abilities does not bring it, and without it there is no **AbilitySetResource** to
create.

**What the grid holds.** An `AbilitySetResource` has one row per ability in its `loadout` list, each a small `AbilitySetAbility` resource with these named boxes:

| Column | Type | Meaning |
|---|---|---|
| `id` | String | The ability id (`"dash"`, `"fireball"`). Blank rows are skipped. |
| `cooldown` | float | Cooldown / stack-regen time in seconds. `0` means no cooldown. |
| `max_stacks` | int | Charges the ability holds. `1` is a plain single-use ability. |
| `temporary` | float | Auto-expire lifetime in seconds. `0` means it never expires. |
| `tags` | String | Comma-separated tags, e.g. `"fire, offense"`. Whitespace around each tag is trimmed. |

**Older files.** A set saved before its abilities were typed entries holds them in `abilities` (a list of Dictionaries). It still loads and grants exactly as it did, shows its rows in the `loadout` grid with a quiet line saying so, and the first change you make there moves them across (Ctrl+Z takes it back). The Project Doctor can move every such file at once, and so can right-clicking one in the FileSystem dock (**Turn table over**). Turn old files over before taking the plugin out of a project: without it an old set's rows are kept and used, but its list shows as empty in the Inspector until it has been turned over.

**Authoring one.** In the FileSystem dock, create a new resource of type `AbilitySetResource` (Godot's Create Resource dialog), then fill in the abilities grid in the Inspector - one row per ability. Save it as, say, `mage_loadout.tres`. Because it is a plain Resource, no plugin is needed at runtime and you can keep a `.tres` per class.

**Auto-create on ready (the zero-event path).** Select your `SimpleAbilitiesBehavior` node, and drop the `.tres` onto its **Ability Set** slot in the Inspector. On ready the behavior reads the resource and creates every ability in it, each **ready to use** - no Create rows at all. Great for a fixed loadout that never changes.

**Swap loadouts at runtime.** To change kits mid-game (pick a class, transform, respec), call the **Load Ability Set** action with a different resource. Every ability in that resource is created ready. Existing abilities with the same id are updated to the resource's numbers; ids not in the resource are left alone, so clear the old set first if you want a clean swap.

```
On Ready
  -> Player | Simple Abilities: Load Ability Set  KnightLoadout

On "swap to mage" pressed
  -> Player | Simple Abilities: Clear All Abilities
  -> Player | Simple Abilities: Load Ability Set  MageLoadout
```

Each row of the resource becomes a live ability exactly as if you had called the matching Create action, so cooldowns, stacks, temporary timers, and tags all behave the same. Everything else in this guide - Activate Ability, the triggers, Current Ability Is, the tag bulk actions - works identically whether an ability came from a Create row or from a loadout resource.

---

## ACE reference

On the canvas these rows read as styled sentences - parameter values in **bold**, node references in *italic*, exactly as the rows draw them:

- Create ability **id** with **seconds** s cooldown, reset instantly **reset_instantly**
- Activate ability **id**

All ACEs live in the **Abilities** category and target the `SimpleAbilitiesBehavior` on the node they are placed on. Almost every one takes an ability `id` string as its first parameter; the tag actions take a `tag` instead.

### Actions

| Action | Parameters | Description |
|---|---|---|
| Create Ability | `id` (String) | Grants an empty ability (no cooldown, 1 charge, enabled). Fires On Ability Created if it is new. |
| Create Ability With Cooldown | `id` (String), `seconds` (float), `reset_instantly` (bool) | Grants an ability and sets its cooldown timer length. `reset_instantly` true starts the timer at 0; false starts it running. Either way a fresh one-charge ability still holds its charge, so it is usable until spent - use the stacks variant if you want it to start locked. |
| Create Ability With Cooldown And Stacks | `id` (String), `seconds` (float), `max_stacks` (int), `reset_instantly` (bool) | Grants a charge-based ability where each charge regenerates over `seconds`. `reset_instantly` true starts full; false starts empty. |
| Create Temporary Ability | `id` (String), `seconds` (float) | Grants an ability that auto-removes after `seconds`. Calling it again refreshes the timer. |
| Remove Ability After Duration | `id` (String), `seconds` (float) | Schedules removal of an existing ability after `seconds`. |
| Remove Ability | `id` (String) | Deletes an ability and all its data. Fires On Ability Removed. |
| Clear All Abilities | (none) | Removes every ability. Fires On Ability Removed for each. |
| Activate Ability | `id` (String) | Activates the ability if it is ready (enabled and has a charge): spends a charge, starts regen, fires On Stack Consumed then On Ability Activated. Does nothing if not ready. |
| Set Ability Cooldown | `id` (String), `seconds` (float) | Puts an ability on cooldown (scaled by the global cooldown multiplier). |
| Reset Cooldown | `id` (String) | Refreshes an ability: clears its cooldown and grants the next charge back, so a spent ability is ready again (the kill-refresh idiom). A full ability just has its timer cleared. |
| Set Max Stacks | `id` (String), `max_stacks` (int) | Changes the maximum charges; current charges clamp down to fit. |
| Set Stacks | `id` (String), `stacks` (int) | Sets the current charges (clamped 0 to max). |
| Add Stacks | `id` (String), `count` (int) | Adds charges up to the max. Fires On Stack Gained, and On Max Stacks Reached if it would overflow. |
| Consume Ability Stack | `id` (String) | Removes one charge without activating; starts regen if needed. Fires On Stack Consumed. |
| Set Ability Enabled | `id` (String), `enabled` (bool) | Enables or disables activation (a disabled ability cannot be activated). |
| Set Ability Active | `id` (String), `active` (bool) | Sets the active flag, for channeled or toggle abilities. |
| Set Ability Data | `id` (String), `key` (String), `value` (String) | Stores a custom string key/value on an ability. |
| Add Tag | `id` (String), `tag` (String) | Tags an ability (safe if it already has the tag). |
| Remove Tag | `id` (String), `tag` (String) | Removes a tag from an ability. |
| Clear All Tags | `id` (String) | Removes every tag from an ability. |
| Set Abilities With Tag Enabled | `tag` (String), `enabled` (bool) | Enables or disables every ability carrying a tag. |
| Remove All Abilities With Tag | `tag` (String) | Deletes every ability with a tag. Fires On Ability Removed for each. |
| Reset Cooldown For Abilities With Tag | `tag` (String) | Refreshes every ability with a tag: clears each cooldown and grants a charge back, so the group is ready again. |
| Set Cooldown Multiplier | `multiplier` (float) | Global cooldown scaling for all future Set Ability Cooldown calls (0.8 = 20% reduction). |
| Load Ability Set | `resource` (Resource) | Creates every ability listed in an `AbilitySetResource` (`.tres`): id, cooldown, max stacks, temporary duration, and comma-separated tags. Each is created ready. Call it to swap loadouts at runtime; the `ability_set` Inspector slot calls it once on ready. |
| Use Skill | `id` (String) | Uses a skill: consumes a charge, starts its cooldown and fires On Ability Activated. The skill wording for Activate Ability, so active skills and an Upgrades tree read alike. |

### Conditions

| Condition | Parameters | Description |
|---|---|---|
| Has Ability | `id` (String) | Whether an ability with this id exists on the node. |
| Is Ability Ready | `id` (String) | Whether the ability is enabled and has at least one charge. |
| Is Ability Active | `id` (String) | Whether the ability's active flag is set. |
| Is Ability Enabled | `id` (String) | Whether the ability is enabled. |
| Has Stacks Available | `id` (String) | Whether the ability has at least one charge. |
| Ability Has Tag | `id` (String), `tag` (String) | Whether the ability carries a tag. |
| Current Ability Is | `id` (String) | Whether the ability that last fired a trigger is this one. Use it inside trigger events. |
| Is Skill Ready | `id` (String) | The same readiness question in the skill words. A game whose active skills and whose passive tree are one vocabulary asks Is Skill Ready beside Upgrades' Is Unlocked and never has to remember that one of them is spelled "ability". |

### Expressions

| Expression | Parameters | Returns | Description |
|---|---|---|---|
| Current Ability ID | (none) | String | The id of the ability that last fired a trigger (empty if none). |
| Cooldown Remaining | `id` (String) | float | Seconds left on the ability's cooldown (0 if ready). |
| Cooldown Progress | `id` (String) | float | Fraction of the cooldown still remaining, 0 to 1 (1 just started, 0 ready). |
| Stacks | `id` (String) | int | Current charges on the ability. |
| Max Stacks | `id` (String) | int | Maximum charges the ability can hold. |
| Stack Cooldown Remaining | `id` (String) | float | Seconds until the next charge regenerates. |
| Stack Progress | `id` (String) | float | Regen progress toward the next charge, 0 to 1. |
| Expiration Time | `id` (String) | float | Seconds left before a temporary ability auto-removes (0 if not temporary). |
| Expiration Progress | `id` (String) | float | How far through its lifetime a temporary ability is, 0 (fresh) to 1 (about to expire). |
| Max Expiration Time | `id` (String) | float | The full lifetime a temporary ability was granted. |
| Ability Count | (none) | int | How many abilities exist on the node. |
| List Active Abilities | (none) | String | A comma-separated list of every ability id on the node. |
| Ready Abilities | (none) | String | A comma-separated list of the ids that are currently ready. |
| Ability Data | `id` (String), `key` (String) | String | The stored value for a key on an ability (empty if unset). |
| Count Abilities By Tag | `tag` (String) | int | How many abilities carry a tag. |
| Ability By Tag Index | `tag` (String), `index` (int) | String | The id of the tagged ability at a position (empty past the end). |
| List Abilities By Tag | `tag` (String) | String | A comma-separated list of the ids carrying a tag. |
| Skill Charges | `id` (String) | int | A skill's remaining charges, in the skill words - the number a hotbar prints on the icon. |

### Triggers

| Trigger | Fires when |
|---|---|
| On Ability Created | A new ability is granted by one of the create actions. |
| On Ability Activated | Activate Ability succeeds on a ready ability. |
| On Ability Ready | A charge regenerates and the ability becomes usable again. |
| On Stack Consumed | A charge is spent (by Activate Ability or Consume Ability Stack). |
| On Stack Gained | A charge is added or regenerated. |
| On Max Stacks Reached | Adding stacks would push an ability past its max. |
| On Ability Removed | An ability is deleted (Remove Ability, Clear All Abilities, a tag removal, or an expiry). |

### Inspector properties

| Property | Type | Default | Range |
|---|---|---|---|
| `cooldown_multiplier` | float | `1.0` | 0 - 10 |
| `ability_set` | Resource | `null` | Drop an `AbilitySetResource` (`.tres`) to auto-create its whole loadout on ready. |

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

- `$SimpleAbilitiesBehavior.ability_set` inserts the **Ability Set** entry straight into any expression
- `$SimpleAbilitiesBehavior.cooldown_multiplier` inserts the **Cooldown Multiplier** entry straight into any expression

The `$SimpleAbilitiesBehavior` token stays selected after insert, so retargeting to your child's
actual name is one keystroke, or a node drag. Attaching this behaviour at runtime instead? Set
**Behaviour lookups** in **EventSheets Settings** to `get_node_or_null` and the same entries insert
as `get_node_or_null("SimpleAbilitiesBehavior")` chains. These find the child only by that name, and a child added from code
gets a name such as `@Node@3` unless you give it one: set its `name` to `SimpleAbilitiesBehavior` before `add_child()`, or
put the running node's real name in the entry. While
**Live Values** streams from a running game, the list is read from the running node, so a behaviour
attached at runtime appears under its real name. With your node selected in the Scene dock, or its
scene open, the list is read from that node's own children before you press Run.

## Use cases

Each example targets the `SimpleAbilitiesBehavior` on the named node. Create abilities in `On Ready`, activate them on input or a stimulus, and react in the trigger events. Guard trigger reactions with Current Ability Is so each one only runs for its own ability.

### 1. Dash on a cooldown

The staple movement skill: instant on the first press, then a short rest before it comes back.

```
On Ready
  -> Player | Simple Abilities: Create Ability With Cooldown  "dash", 2.0, true

On "dash" pressed
  -> Player | Simple Abilities: Activate Ability  "dash"

On Ability Activated
  Condition: Player | Simple Abilities  Current Ability Is  "dash"
    -> Player: apply dash impulse
```

Activate Ability self-gates - it does nothing while the dash is cooling down, so no explicit ready check is needed here.

### 2. Multi-charge dash

Two dashes back to back, then wait as each charge refills on its own timer.

```
On Ready
  -> Player | Simple Abilities: Create Ability With Cooldown And Stacks  "dash", 3.0, 2, true

On "dash" pressed
  -> Player | Simple Abilities: Activate Ability  "dash"

On Stack Gained
  Condition: Player | Simple Abilities  Current Ability Is  "dash"
    -> HUD: light up one dash pip
```

`max_stacks` 2 with `reset_instantly` true starts the player with both charges. Each activation spends one and a 3-second regen hands it back.

### 3. Long-cooldown ultimate with a HUD sweep

A powerful ultimate on a 60-second timer, with a radial fill and a "ready" flash.

```
On Ready
  -> Player | Simple Abilities: Create Ability With Cooldown And Stacks  "ultimate", 60.0, 1, false

On "ultimate" pressed
  Condition: Player | Simple Abilities  Is Ability Ready  "ultimate"
    -> Player | Simple Abilities: Activate Ability  "ultimate"
    -> Player: unleash ultimate

On process
  -> UltIcon: set radial fill to Player | Simple Abilities  Cooldown Progress  "ultimate"

On Ability Ready
  Condition: Player | Simple Abilities  Current Ability Is  "ultimate"
    -> UltIcon: play "ready" glow
```

The stacks variant with `reset_instantly` false starts the ultimate empty (0 charges), so Is Ability Ready is false until the 60-second timer regenerates its one charge. Cooldown Progress runs 1 down to 0, perfect for a draining radial. (Create Ability With Cooldown alone would leave the ultimate holding its charge and castable from the start - the empty stack is what locks it.)

### 4. Temporary power-up pickup

Grabbing a pickup grants rapid fire for 8 seconds, then it removes itself.

```
On Player picks up "rapid_fire" crate
  -> Player | Simple Abilities: Create Temporary Ability  "rapid_fire", 8.0
  -> Player: halve weapon fire interval

On Ability Removed
  Condition: Player | Simple Abilities  Current Ability Is  "rapid_fire"
    -> Player: restore normal fire interval
```

Grabbing a second crate before the first expires refreshes the 8-second timer instead of stacking.

### 5. Cooldown-reduction buff

A haste rune shortens every cooldown while it is active, using the global multiplier.

```
On Haste rune activated
  -> Player | Simple Abilities: Set Cooldown Multiplier  0.7

On Haste rune expired
  -> Player | Simple Abilities: Set Cooldown Multiplier  1.0
```

The multiplier only scales Set Ability Cooldown calls made while it is active. Cooldowns baked in by the create actions and the automatic charge-regen keep their own length, so put the abilities you want haste to affect on cooldown with Set Ability Cooldown.

### 6. Refresh the dash on a kill

Reward aggressive play by instantly refreshing the dash whenever the player scores a kill.

```
On Enemy killed by Player
  -> Player | Simple Abilities: Reset Cooldown  "dash"
  -> HUD: flash "dash refreshed"
```

Reset Cooldown refreshes the ability in one row: it clears the timer and hands back the spent charge, so the dash is ready again the same frame. (Readiness is charge-based, so Reset Cooldown grants the next charge rather than only zeroing the timer.)

### 7. Spell hotbar HUD

Read charges and cooldown straight into a bar of slots so the player always sees what is ready.

```
On process
  -> Slot1_Count: set text to Player | Simple Abilities  Stacks  "fireball"
  -> Slot1_Sweep: set fill to Player | Simple Abilities  Cooldown Progress  "fireball"
  -> Slot2_Count: set text to Player | Simple Abilities  Stacks  "frostbolt"
  -> Slot2_Sweep: set fill to Player | Simple Abilities  Cooldown Progress  "frostbolt"
```

One behavior holds every spell, so the whole hotbar reads from the same node with different ids.

### 8. Silence disables everything

A silence debuff blocks all activation without deleting any ability, then lifts cleanly.

```
On Player silenced
  -> Player | Simple Abilities: Set Ability Enabled  "fireball", false
  -> Player | Simple Abilities: Set Ability Enabled  "dash", false

On Silence expired
  -> Player | Simple Abilities: Set Ability Enabled  "fireball", true
  -> Player | Simple Abilities: Set Ability Enabled  "dash", true
```

While disabled, Is Ability Ready returns false and Activate Ability does nothing, so charges and cooldowns keep their state and resume when the silence ends.

### 9. Toggle a shield with the active flag

A shield that stays up until toggled off, tracked by the active flag rather than a loose variable.

```
On "shield" pressed
  Condition: Player | Simple Abilities  Is Ability Active  "shield"
    -> Player | Simple Abilities: Set Ability Active  "shield", false
    -> Shield sprite: hide
  Else
    -> Player | Simple Abilities: Set Ability Active  "shield", true
    -> Shield sprite: show
```

Create the `"shield"` ability once on ready with Create Ability; the active flag carries the on/off state.

### 10. Class kit via tags

Tag a mage's spells and disable the whole school during an anti-magic phase in one row.

```
On Ready
  -> Player | Simple Abilities: Create Ability With Cooldown  "fireball", 1.5, true
  -> Player | Simple Abilities: Create Ability With Cooldown  "meteor", 12.0, false
  -> Player | Simple Abilities: Add Tag  "fireball", "fire"
  -> Player | Simple Abilities: Add Tag  "meteor", "fire"

On Anti-magic zone entered
  -> Player | Simple Abilities: Set Abilities With Tag Enabled  "fire", false

On Anti-magic zone exited
  -> Player | Simple Abilities: Set Abilities With Tag Enabled  "fire", true
```

One tag row touches every fire spell, so adding a third fire spell later needs no change to the zone logic.

### 11. Refresh a whole group of abilities

A reset shrine refills every ability under a tag, making the group usable again at once.

```
On Player touches reset shrine
  -> Player | Simple Abilities: Reset Cooldown For Abilities With Tag  "skill"
  -> Shrine: play consumed animation
```

Reset Cooldown For Abilities With Tag refreshes every ability carrying the tag in one row - clearing each timer and handing back a spent charge - so the whole group is ready again at once. (If you need to force charges to a specific number instead, loop with Set Stacks using Count Abilities By Tag and Ability By Tag Index.)

### 12. Potion belt with limited charges

Three potions that deplete as they are used and refill to full at a shop, with a "full" cue.

```
On Ready
  -> Player | Simple Abilities: Create Ability  "potion"
  -> Player | Simple Abilities: Set Max Stacks  "potion", 3
  -> Player | Simple Abilities: Set Stacks  "potion", 3

On "drink potion" pressed
  Condition: Player | Simple Abilities  Has Stacks Available  "potion"
    -> Player | Simple Abilities: Consume Ability Stack  "potion"
    -> Player: heal 40

On Player buys refill
  -> Player | Simple Abilities: Add Stacks  "potion", 3

On Max Stacks Reached
  Condition: Player | Simple Abilities  Current Ability Is  "potion"
    -> HUD: show "belt full"
```

Consume Ability Stack spends a potion without the activate flow; Add Stacks past the cap fires On Max Stacks Reached for the full-belt message.

### 13. Store ability metadata

Keep an ability's damage and element on the ability itself, then read it back when it fires.

```
On Ready
  -> Player | Simple Abilities: Create Ability With Cooldown  "fireball", 1.5, true
  -> Player | Simple Abilities: Set Ability Data  "fireball", "damage", "35"
  -> Player | Simple Abilities: Set Ability Data  "fireball", "element", "fire"

On Ability Activated
  Condition: Player | Simple Abilities  Current Ability Is  "fireball"
    -> Spawn projectile with damage = Player | Simple Abilities  Ability Data  "fireball", "damage"
    -> Spawn projectile with element = Player | Simple Abilities  Ability Data  "fireball", "element"
```

Data values are strings, so convert to a number where the receiving side expects one.

### 14. Loadout screen listing abilities by tag

Build an equipped-skills panel by counting and walking the abilities under a tag.

```
On Loadout screen opened
  -> Set loop count to Player | Simple Abilities  Count Abilities By Tag  "equipped"
  For each index i
    -> SlotLabel[i]: set text to Player | Simple Abilities  Ability By Tag Index  "equipped", i

On Debug key pressed
  -> Console: print Player | Simple Abilities  List Abilities By Tag  "equipped"
```

Count Abilities By Tag gives the loop bound and Ability By Tag Index reads each id by position; List Abilities By Tag returns the whole comma-separated set at once.

### 15. Class loadout from a data file

Keep each class kit in its own `AbilitySetResource` and grant the whole thing with no Create rows.

```
On Ready
  -> Player | Simple Abilities: Load Ability Set  MageLoadout
```

`MageLoadout` is a `.tres` whose grid lists every mage ability - `"fireball"` with a 1.5s cooldown, `"blink"` on 6s, `"meteor"` on 12s tagged `"fire"`. Each is created ready. The simplest version needs no event at all: just drop the resource on the behavior's Ability Set slot and it loads on ready. Tuning a cooldown later means editing the `.tres`, not the sheet.

### 16. Swap loadouts when the player changes class

A class-select shrine (or a transform power-up) trades one whole kit for another at runtime.

```
On Ready
  -> Player | Simple Abilities: Load Ability Set  KnightLoadout

On Player picks "Rogue" at the shrine
  -> Player | Simple Abilities: Clear All Abilities
  -> Player | Simple Abilities: Load Ability Set  RogueLoadout
  -> HUD: rebuild the ability bar

On Ability Created
  -> HUD: add a slot for Player | Simple Abilities  Current Ability ID
```

Clear All Abilities wipes the old kit first, then Load Ability Set builds the new one from the rogue's `.tres`. On Ability Created fires once per ability the resource grants, so the HUD can rebuild its bar from the fresh loadout.

### Other use cases

**Boss move rotations.** Give the boss its own behavior with each attack as an ability on its own cooldown, then let the AI read Ready Abilities each think-tick and pick from whatever is off cooldown. The fight paces itself: the big slam simply is not in the list again until its timer returns the charge.

**Kart-racer item slots.** An item box grants a temporary ability like "red_shell" or "boost" that expires if unused, and firing it is one Activate Ability call. Stacks model a triple-item pickup naturally, with On Stack Consumed driving the shrinking item icons.

**Crafting station timers.** Each oven, forge, or brewing stand is a node with its own behavior, where "bake" is an ability whose cooldown is the craft time. Consume a charge when the player loads ingredients, show Cooldown Progress as the station's progress dial, and On Ability Ready is the ding that the bread is done.

**Companion command wheels.** A pet or summon exposes "fetch", "attack", and "heal" as abilities with independent cooldowns, so the command wheel greys out each order via Is Ability Ready. Silencing the whole pet when it is downed is one Set Abilities With Tag Enabled row.

**Tower-defense special attacks.** Every tower carries its base shot plus a special on a long cooldown, and an overcharge pickup can Reset Cooldown on just one tower or refresh a whole lane through a shared tag. Cooldown Progress feeds the little radial sweep on each tower's head.

---

## Tips and common mistakes

- **The node is the manager - abilities are keyed by id.** Every ability lives on the `SimpleAbilitiesBehavior` of the node you dropped it on, identified by the string id you pass. There is no separate manager singleton and no owner argument; the node is the owner, and the id picks the ability.
- **Spell the id the same way everywhere.** `"dash"` and `"Dash"` are two different abilities. An action handed an unknown id does nothing, and says so once in the Debugger's Errors tab as a warning that names the node, the row, the id and the abilities that do exist - if an ability never responds, read that warning, then compare the id in Create against the id in Activate and the conditions. (Conditions and expressions just answer no or zero.)
- **Create before you use.** Grant abilities in On Ready (or at spawn) before any Activate, condition, or expression touches them. Activating or querying an ability that was never created just returns the empty defaults and makes debugging harder.
- **Triggers are shared - gate them with Current Ability Is.** One On Ability Activated fires for every ability on the node. Read Current Ability ID or add a Current Ability Is condition so each reaction only runs for its own ability, otherwise the dash logic will also run when the fireball fires.
- **Activate self-gates; the ready check is for feedback.** Activate Ability already does nothing when an ability is on cooldown or disabled, so you can call it on every press. Add an Is Ability Ready condition only when you want to branch - for example to play an "on cooldown" buzzer on the failed press.
- **Enabled and active are different things.** Enabled controls whether an ability can activate at all (a silence disables it). Active is a free flag you set yourself for toggles and channels (a shield that is currently up). Disabling an ability does not clear its active flag, and setting active does not make a disabled ability usable.
- **Cooldown Progress counts down, not up.** It returns the fraction of the cooldown still remaining - 1 the instant it starts, 0 when ready - which suits a draining radial directly. If you want a filling bar instead, drive it from 1 minus the value.
- **A created cooldown does not lock a one-charge ability.** Create Ability With Cooldown hands the ability its charge immediately, so it is usable right away even with `reset_instantly` false - that flag only sets whether the regen timer starts full. To start an ability unusable, create it with Create Ability With Cooldown And Stacks and `reset_instantly` false, which starts it at 0 charges.
- **The multiplier only scales Set Ability Cooldown.** Cooldowns baked in by the create actions and the automatic charge-regen are not affected; only cooldowns you start with Set Ability Cooldown are multiplied, and only from the next call onward. An ability already resting keeps its current timer.
- **Temporary abilities refresh, they do not stack.** Calling Create Temporary Ability again on the same id resets the expiry timer rather than adding a second copy. If you want a longer duration from re-pickup, that refresh is the behavior you get; there is only ever one ability per id.
- **Tag actions act on whatever currently carries the tag.** Set Abilities With Tag Enabled, Remove All Abilities With Tag, and Reset Cooldown For Abilities With Tag hit every ability tagged at call time. Tag your abilities right after creating them so a later bulk row does not miss one.
