# Slide Movement

**Slide Movement** is a per-node `SlideMove` behavior you attach to a Node2D. It gives you grid movement
where a tap sends the character sliding until it slams into a wall - the feel of Tomb of the Mask. Give it
a grid size and tell it which physics layer counts as a wall, then press a direction (or let the arrow
keys drive it): it finds the farthest open tile in that direction, glides there at a constant speed, and
snaps to the grid when it stops. Walls are found with a physics ray, so it works with a TileMap collision
layer or plain StaticBody2D tiles. It is different from the step-per-press Tile Movement behavior, where
each press moves exactly one tile.

## Table of Contents

1. [Where this pack shines](#where-this-pack-shines)
2. [Core concepts](#core-concepts)
3. [Setup](#setup)
4. [ACE reference](#ace-reference)
5. [Reading it from expressions](#reading-it-from-expressions)
6. [Use cases](#use-cases)
7. [Tips and common mistakes](#tips-and-common-mistakes)

## Where this pack shines

- **Ice-sliding puzzles** - the classic "slide until you hit something" floor.
- **Tomb of the Mask style arcade movers** - fast, snap-to-grid, wall-to-wall dashing.
- **Sokoban-adjacent puzzles** where the player slides rather than steps.
- **Marble or hockey-puck toys** on a tile grid.
- **Roguelike movement variants** with a slide mechanic on certain floors.
- **Maze runners** where momentum carries you to the next junction.
- **Snake-like or trail games** that move in fixed directions until blocked.
- **Grid-based boss arenas** where the player repositions in quick slides.
- **Board-game pieces** that glide to the edge of the board.
- **Mobile swipe games** - map a swipe to a Slide in that direction.

## Core concepts

- **The grid.** Everything snaps to `grid_size` pixels. The character always comes to rest on a tile
  centre.
- **Slide to a wall, not one tile.** A Slide scans ahead tile by tile and stops at the last open tile
  before a wall. If the very next tile is a wall, it does not move and fires On Hit Wall.
- **Walls are a physics layer.** Set Wall Mask to the collision layer your walls use. Detection is a
  ray, so any StaticBody2D or TileMap collision on that layer counts.
- **One slide at a time.** While it is sliding, new Slide calls are ignored; it accepts the next
  direction once it stops.
- **Arrow keys for free.** With Default Controls on, the ui_left / ui_right / ui_up / ui_down actions
  start a slide, so it plays out of the box.

## Setup

Attach a **SlideMove** behavior to a Node2D that has a CollisionShape2D if you want it to be blocked by
solids. Build your walls as a TileMap with collision (or StaticBody2D tiles) on a layer, and set Wall
Mask to that layer.

Arrow-key sliding with a wall-hit sound:

```
Character | SlideMove  (Default Controls = on, Grid Size 64, Wall Mask = your wall layer)
Character On Hit Wall
  -> play a "thud" sound
```

## ACE reference

On the canvas these rows read as styled sentences - parameter values in **bold**, node references in *italic*, exactly as the rows draw them:

- Slide **direction**

### Actions

| Action | Parameters | Description |
|--------|-----------|-------------|
| Slide | direction (left/right/up/down) | Starts a slide: the character glides until the tile ahead is a wall, then stops snapped to the grid. Ignored while already sliding; fires On Hit Wall immediately if the next tile is a wall. |
| Stop Slide | (none) | Stops a slide immediately and snaps to the nearest tile. |
| Snap To Grid | (none) | Snaps the character to the nearest grid intersection right now. |
| Teleport To Tile | tile_x, tile_y | Jumps instantly to a tile coordinate (times the grid size), cancelling any slide. |
| Set Grid Size | pixels | Changes the tile size in pixels at runtime. |

### Conditions

| Condition | Parameters | Description |
|-----------|-----------|-------------|
| Is Sliding | (none) | Whether the character is mid-slide. |
| Can Slide | direction | Whether the tile next to the character in that direction is open (not a wall). |

### Expressions

| Expression | Returns | Description |
|-----------|---------|-------------|
| Slide Direction | String | The direction of the current or last slide ("left" / "right" / "up" / "down"). |
| Tile X | int | The character's current column on the grid. |
| Tile Y | int | The character's current row on the grid. |

### Triggers

| Trigger | Description |
|---------|-------------|
| On Slide Started | Fires when a slide begins. |
| On Slide Stopped | Fires when a slide reaches its stopping tile. |
| On Hit Wall | Fires when a slide stops against a wall (and immediately if the next tile was already a wall). |

### Inspector properties

| Property | Default | Description |
|----------|---------|-------------|
| Grid Size | 64.0 | Tile size in pixels; the character snaps to this grid. |
| Slide Speed | 400.0 | Slide speed in pixels per second. |
| Wall Mask | layer 1 | Which physics collision layer counts as a wall. |
| Default Controls | on | Let the arrow keys / ui_* actions start a slide automatically. |
| Max Slide Tiles | 64 | Safety cap on how many tiles a single slide may cross. |
| AI Controlled | off | AI drive: the held `ai_move_x`/`ai_move_y` intents start slides instead of the arrow keys - the dominant axis wins, same as the keys (see docs/GUIDE-PLAYER-AND-AI-INPUT.md). |

### Inspector properties are ACEs too

Every property this pack exposes in the Inspector is also reachable from the picker, generated for you:
an expression named after the property reads it, a **Set ...** action writes it, and for number properties
**Add To ...** and **Subtract From ...** adjust it by an amount. They sit in the pack's own category
alongside the vocabulary above, so any knob you can set in the Inspector is also something a sheet can read and
change while the game runs.

## Reading it from expressions

The ƒx **Expressions** panel lists this pack's settings and readings under the object's own name
once the behaviour is attached (under **Other behaviours** until then), ready to insert:

- `$SlideMove.grid_size` inserts the **Grid Size** entry straight into any expression
- `$SlideMove.slide_speed` inserts the **Slide Speed** entry straight into any expression

The `$SlideMove` token stays selected after insert, so retargeting to your child's actual name is
one keystroke, or a node drag. Attaching this behaviour at runtime instead? Set **Behaviour
lookups** in **EventSheets Settings** to `get_node_or_null` and the same entries insert as
`get_node_or_null("SlideMove")` chains. These find the child only by that name, and a child added from code
gets a name such as `@Node@3` unless you give it one: set its `name` to `SlideMove` before `add_child()`, or
put the running node's real name in the entry. While **Live Values**
streams from a running game, the list is read from the running node, so a behaviour attached at
runtime appears under its real name. With your node selected in the Scene dock, or its scene open,
the list is read from that node's own children before you press Run.

## Use cases

**1. Arrow-key sliding (default).** Leave Default Controls on and the player slides with the arrow keys
straight away.

**2. Swipe to slide (mobile).**

```
On swipe left
  -> Player | SlideMove: Slide  "left"
On swipe right
  -> Player | SlideMove: Slide  "right"
```

**3. Wall-hit feedback.**

```
Player On Hit Wall
  -> Camera: small shake
  -> play a thud
```

**4. Count moves for a puzzle par.**

```
Player On Slide Started
  -> add 1 to move_count
```

**5. Collect on arrival.**

```
Player On Slide Stopped
  Condition: a Gem is on tile (Player | SlideMove.Tile X(), Player | SlideMove.Tile Y())
    -> collect the gem
```

**6. Block a direction with a locked gate.**

```
On up pressed
  Condition: Player | SlideMove  Can Slide  "up"
    -> Player | SlideMove: Slide  "up"
  Else
    -> show "locked"
```

**7. Respawn at the start tile.**

```
On player died
  -> Player | SlideMove: Teleport To Tile  1, 1
```

**8. Turn-based feel (disable auto controls).** Turn Default Controls off and call Slide yourself only on
the player's turn.

**9. Speed-up power tile.**

```
Player On Slide Stopped
  Condition: standing on a boost tile
    -> Player | SlideMove: Set Grid Size  64   (or raise Slide Speed in the Inspector)
```

**10. Ice level, larger grid.** Set Grid Size to your ice-tile size so slides land on tile centres.

**11. Show which way you last went.**

```
On process
  -> set Arrow frame from Player | SlideMove.Slide Direction()
```

**12. Prevent input while sliding.**

```
On up pressed
  Condition: Player | SlideMove  Is Sliding  (inverted)
    -> Player | SlideMove: Slide  "up"
```

**13. Glue patch interrupts a slide mid-way.** A sticky tile that catches the player before the wall:
Stop Slide halts the glide and snaps to the nearest tile.

```
Player enters GluePatch  (area overlap)
  Condition: Player | SlideMove  Is Sliding
    -> Player | SlideMove: Stop Slide
    -> play a squelch sound
```

**14. Exit tile fades to the next maze with Fade.** Pair with the Fade pack: when a slide lands on the
exit, fade a black overlay in, then load the next level.

```
Player On Slide Stopped
  Condition: Player | SlideMove.Tile X() == exit_x and Player | SlideMove.Tile Y() == exit_y
    -> BlackOverlay | Fade: Fade In  0.4
BlackOverlay On Faded In
  -> load the next maze
```

**15. Portal pairs across the maze.** Landing on one portal pops the player out of its twin, ready for
the next input.

```
Player On Slide Stopped
  Condition: standing on the blue portal tile
    -> Player | SlideMove: Teleport To Tile  12, 3
```

Teleport To Tile cancels any slide and lands on a tile centre, so no extra snap is needed.

### Other use cases

**Replay ghosts.** Record Slide Direction on each On Slide Started and play the list back later, since a slide level's whole solution is just its sequence of directions.

**Par-move medals.** Compare the move counter you build from On Slide Started against a per-level par to award bronze, silver, and gold on the results screen.

**Directional tutorial arrows.** Light up on-screen arrows only for directions where Can Slide is true, teaching new players which moves are open right now.

**Enemy sliders.** Give patrolling enemies the same behavior with Default Controls off and issue Slide calls from their AI, so hunters obey the exact ice rules the player does.

**Daily puzzle seeds.** Generate a wall layout per day and verify it is solvable by simulating slides with Can Slide and tile coordinates before publishing the seed.

## Tips and common mistakes

- **Set Wall Mask to your walls' collision layer** - with no walls on that layer, a slide runs to the
  Max Slide Tiles cap.
- **Give the character a CollisionShape2D** if you want it to interact physically; the slide detection
  itself uses a ray on the wall layer.
- **This is slide-to-wall, not step-per-tile.** For one-tile-per-press movement, use the Tile Movement
  behavior instead.
- **A slide ignores new directions until it stops.** Check Is Sliding if you want to gate input.
- **The character always rests on a tile centre** - use Snap To Grid after a Teleport if you moved it by
  hand.
- **Max Slide Tiles is a safety cap** for open maps, so a slide never runs forever off the level.
- **Down is +Y** (screen axes), so "down" moves the character toward the bottom of the screen.
