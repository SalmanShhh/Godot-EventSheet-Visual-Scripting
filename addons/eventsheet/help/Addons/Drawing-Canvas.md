# Drawing Canvas - Draw Shapes, Trails, and Line of Sight from the Sheet

A texture your event sheet draws onto with actions: lines, circles, rings, rects, cones,
texture stamps, textured ribbons, and a raycast **line-of-sight fan** that hugs your walls.
Two personalities in one behavior: **persistent** (strokes stay until you clear - paint,
blood splats, skid marks) and **auto-clear** (redrawn every frame - attack telegraphs,
vision cones). The canvas's live texture is an expression, so the same drawing can feed a
`TextureRect`, a shader, a particle, or a 3D `Decal` (the Decal Painter pack accepts it
directly).

## Where this pack shines

- **Circle shadows with zero assets.** One `Draw Circle` in soft black under each character.
- **Attack telegraphs.** Auto Clear on + `Draw Cone` each tick = the classic red warning
  wedge that tracks the attacker's facing.
- **Line of sight you can SEE.** `Draw Line Of Sight` casts a fan of rays against your wall
  collision mask (picked from a checkbox list of your named layers) and fills the exact
  visible area - guard vision cones, stealth lighting, fog reveals.
- **Textured ribbons.** `Start Ribbon` trails any node with a round-capped, texturable
  stroke - sword swooshes, skid marks, comet tails.
- **Paint that stays.** Persistent mode bakes strokes onto the texture: splatter, footprints,
  spray-paint mechanics, damage decals - without a growing draw list (strokes render once and
  the render target keeps them).

## Setup

1. Attach `DrawingCanvas` as a child of any Node2D (the canvas centers on it and follows).
2. Pick a canvas size in the Inspector (512 x 512 default) and a mode: `auto_clear` off for
   paint, on for per-frame drawings.
3. Add draw rows. In `world` coordinates (default) you pass scene positions - draw at the
   player's x/y and it lands under the player.

```
On Ready       -> Player | Drawing Canvas: Set Auto Clear  true
On process     -> Player | Drawing Canvas: Draw Line Of Sight
                  Player.X, Player.Y, facing_deg, 90, 300, [Walls], Color(1, 0.9, 0.4, 0.35)
```

**What is doing the drawing.** The pack ships a second folder, `canvas_surface/`, holding
`CanvasSurface` - the offscreen render target, the command queue and the self-updating ribbons that
every draw row writes into. You never attach it and it publishes no rows of its own: one is created
on first use and cached on the host, so every "… on *node*" draw in your project shares that host's
one surface. It is named here only so that a `CanvasSurface` appearing under a node in the Scene
dock, or in an opened script, is not a mystery.

## ACE reference

### Actions

![The picker filtered to "Paste": the four Drawing Canvas paste rows offered like any other action](../images/paste-picker.png)

| Action | Parameters | Description |
|---|---|---|
| Clear Canvas | (none) | Wipes the canvas (persistent mode wipes next frame, then keeps strokes again). |
| Set Auto Clear | `enabled` (bool) | On: self-wiping every frame (re-issue draws each tick). Off: strokes accumulate. |
| Set Canvas Visible | `visible_now` (bool) | Shows/hides the on-host display sprite. |
| Draw Line | `from_x`, `from_y`, `to_x`, `to_y`, `width`, `color` | A line segment - aim guides, lasers. |
| Draw Circle | `x`, `y`, `radius`, `color` | Filled circle - the classic blob shadow. |
| Draw Ring | `x`, `y`, `radius`, `width`, `color` | Circle outline - selection rings, blast previews. |
| Draw Rect | `x`, `y`, `width`, `height`, `color` | Filled rectangle (x/y = top-left). |
| Draw Dashed Line | `from_x`, `from_y`, `to_x`, `to_y`, `dash_length`, `gap_length`, `width`, `color` | A dashed line segment - aim guides, tethers, boundary previews. |
| Draw Dashed Ring | `x`, `y`, `radius`, `dash_length`, `gap_length`, `width`, `color` | A dashed circle outline - range rings, dashed selection markers. |
| Draw Dashed Rect | `x`, `y`, `width`, `height`, `dash_length`, `gap_length`, `line_width`, `color` | A dashed rectangle outline - selection boxes, zone markers, build-placement previews. |
| Draw Cone | `x`, `y`, `facing_deg`, `fov_deg`, `radius`, `color` | Filled wedge - the attack telegraph. |
| Draw Stamp | `texture`, `x`, `y`, `scale_factor`, `rotation_deg` | Stamps a texture - bullet holes, footprints. |
| Draw Line Of Sight | `origin_x`, `origin_y`, `facing_deg`, `fov_deg`, `max_range`, `collision_mask`, `color` | Raycast fan against the mask, filled - vision cones that hug the level. The mask param opens the layer PICKER (named project layers as checkboxes). |
| Draw Prefab | `prefab` (Resource), `x`, `y`, `scale_factor`, `rotation_deg` | Replays a DrawingPrefabResource's steps IN ORDER at a position, scaled and rotated - reusable formations from a .tres. |
| Paste Node | `node` (Node) | Bakes a node's CURRENT visual onto the canvas at its own world transform - rotation, scale, flip, frame and tint preserved. Non-destructive (the node stays). Sprites, animated sprites and texture rects; a textureless node is skipped. |
| Paste Node At | `node` (Node), `x`, `y`, `scale_factor`, `rotation_deg` | Bakes a node's visual at an EXPLICIT spot (like the other draw coordinates) - stamp an off-screen template sprite anywhere, any number of times. |
| Paste Layer On Screen | `layer` (Node) | Bakes every visible texture-bearing node under `layer` that is currently ON SCREEN - flatten a layer of decor into one texture. `layer` is any parent (a CanvasLayer, a container, or the scene root). |
| Paste Layer In Box | `layer` (Node), `x`, `y`, `width`, `height` | Bakes every visible texture-bearing node under `layer` whose world rect falls inside the box (world coordinates) - flatten a region regardless of the camera. |
| Start Ribbon | `follow` (Node), `point_count`, `width`, `color` | A trail following a node (last N frames of history). |
| Set Ribbon Texture | `follow`, `texture` | Skins a running ribbon, stretched along its length. |
| Stop Ribbon | `follow` | Ends that node's ribbon. |
| Set Draw Style | `style` (Resource) | Hands the canvas a draw style. Every STYLED row after it draws with that file's thickness, caps, colour and dashes, until it is replaced, popped or reset. |
| Push Draw Style | `style` (Resource) | The same, with the style in force kept underneath it. |
| Pop Draw Style | (none) | Back to the style that was in force before the last Push. |
| Reset Draw Style | (none) | Drops the whole stack: the canvas draws in its own defaults again. |
| Draw Arc | `x`, `y`, `radius`, `from_degrees`, `to_degrees` | An arc of a circle in the current style - the cooldown sweep, the turn radius, the range band. |
| Draw Pie | `x`, `y`, `radius`, `from_degrees`, `to_degrees` | A filled wedge: the same two angles as an arc, filled in. |
| Draw Rounded Rect | `x`, `y`, `width`, `height`, `corner_radius`, `filled` | A rectangle with rounded corners, from its CENTRE. |
| Draw Regular Polygon | `x`, `y`, `radius`, `sides`, `angle_degrees`, `filled` | N equal sides at a radius - the hex cell, the warning triangle. |
| Draw Polygon | `points` (Array), `filled` | A closed outline through a list of positions. Concave outlines are allowed. |
| Draw Polyline | `points` (Array), `closed` | A path through a list of positions - the route preview, the drawn trail. |
| Draw Text | `message`, `x`, `y`, `size` | A line of text in the style's colour - the state name over an enemy, the number over a tile. |
| Draw Texture | `texture`, `x`, `y`, `width`, `height` | A texture stretched into a box, from its centre, tinted by the style's colour. |
| Draw Grid | `x`, `y`, `width`, `height`, `cell_size` | Rulings filling a box - the editor floor, the overlay's ruler. |
| Draw Cross | `x`, `y`, `arm_length`, `angle_degrees` | A cross - the marker on a spot, the refusal over a placement. |
| Draw Arrow | `from_x`, `from_y`, `to_x`, `to_y`, `head_size` | An arrow between two points - a force, a facing, a debug vector. |

### Conditions and expressions

| Kind | Name | Description |
|---|---|---|
| Condition | Is Auto Clear | The canvas is in per-frame redraw mode. |
| Expression | Canvas Texture | The LIVE texture - assign to materials, UI, particles, or a 3D Decal. |

### Inspector properties

| Property | Default | What it does |
|---|---|---|
| `canvas_width` / `canvas_height` | `512` | Texture size in pixels. |
| `auto_clear` | `false` | Per-frame wipe (telegraphs) vs accumulate (paint). |
| `coordinates` | `world` | `world`: draw at scene positions (canvas follows the host). `canvas`: raw texture pixels. |
| `display_on_host` | `true` | Show the canvas on the host via a centered Sprite2D child. |

### Inspector properties are ACEs too

Every property this pack exposes in the Inspector is also reachable from the picker, generated for you:
an expression named after the property reads it, a **Set ...** action writes it, and for number properties
**Add To ...** and **Subtract From ...** adjust it by an amount. They sit in the pack's own category
alongside the vocabulary above, so any knob you can set in the Inspector is also something a sheet can read and
change while the game runs.

## The draw style, and the shapes drawn in it

The rows at the top of the table each carry their own width and their own colour, which is right
for one line and tiring for thirty. The rows at the bottom carry NEITHER: the canvas keeps a
**style**, and they draw in whatever it is.

```
Debug Overlay is on -> Canvas | Set Draw Style: debug_thin.tres
For each Enemy      -> Canvas | Draw Arc: Enemy.x, Enemy.y, Enemy.range, -45, 45
                    -> Canvas | Draw Text: Enemy.state, Enemy.x, Enemy.y - 40, 14
```

The style is a **Shape Style** file - the same resource a placed Vector Shape node wears, so a look
tuned on a node is the look the rows draw in. Any resource with the same field names does: the
canvas reads them by name, and a field the file has not got is left at the canvas's own default.
**Push** and **Pop** nest, so a section of an overlay can borrow a style and hand it back.

### How they draw

Two paths, one set of rows, and nothing to choose between them in the sheet:

- **Instanced.** When the Vector Shapes pack is installed AND the canvas is in per-frame redraw
  mode (`auto_clear` on), every styled shape of one kind in one style goes into a single MultiMesh
  wearing that pack's distance-field shader. Two hundred arcs in a frame are **one draw call**, and
  they are the same crisp arcs a placed Disc draws.
- **Raster.** Without that pack, and in the persistent mode that bakes strokes into the surface
  once, exactly the same shapes are drawn the ordinary way instead - one primitive each. The rows,
  the numbers and the style are identical; the arc is solved with segments rather than per pixel.

Two shapes worth knowing about: a **polygon** and a **polyline** are meshes rather than distance
fields, so they always take the raster path (drawing hundreds of them is what Godot's own
`Line2D` and `Polygon2D` are for), and so do **text** and **texture**, which are neither.

Instanced shapes are drawn after the raster ones in a frame, and each kind lands in one batch, so
two batched kinds in one frame do not interleave with each other. When the order between two styled
shapes matters, draw them in different frames or turn the canvas persistent.

## Reading it from expressions

The ƒx **Expressions** panel lists this pack's settings and readings under the object's own name
once the behaviour is attached (under **Other behaviours** until then), ready to insert:

- `$DrawingCanvas.canvas_width` inserts the **Canvas Width** entry straight into any expression
- `$DrawingCanvas.canvas_height` inserts the **Canvas Height** entry straight into any expression

The `$DrawingCanvas` token stays selected after insert, so retargeting to your child's actual name
is one keystroke, or a node drag. Attaching this behaviour at runtime instead? Set **Behaviour
lookups** in **EventSheets Settings** to `get_node_or_null` and the same entries insert as
`get_node_or_null("DrawingCanvas")` chains. These find the child only by that name, and a child added from code
gets a name such as `@Node@3` unless you give it one: set its `name` to `DrawingCanvas` before `add_child()`, or
put the running node's real name in the entry. While **Live Values**
streams from a running game, the list is read from the running node, so a behaviour attached at
runtime appears under its real name. With your node selected in the Scene dock, or its scene open,
the list is read from that node's own children before you press Run.

## Use cases

### 1. A guard's vision cone (stealth)

```
On Ready    -> Guard | Drawing Canvas: Set Auto Clear  true
On process  -> Guard | Drawing Canvas: Draw Line Of Sight
               Guard.X, Guard.Y, guard_facing, 70, 340, [Walls], Color(1, 1, 0.5, 0.25)
```

Walls carve the fan exactly - the player can read safe shadows at a glance. Pair with the
Line of Sight pack's `Has Line Of Sight` condition for the actual detection logic.

### 2. Blob shadows for a whole platoon

One persistent canvas on the level root (coordinates `canvas`), redrawn on a timer:

```
Every 0.05s -> Level | Drawing Canvas: Clear Canvas
            -> For each Soldier: Level | Drawing Canvas: Draw Circle
               Soldier.X, Soldier.Y + 14, 12, Color(0, 0, 0, 0.4)
```

### 3. Boss attack telegraph

```
On Windup Started -> Boss | Drawing Canvas: Set Auto Clear  true
On process (while winding up)
  -> Boss | Drawing Canvas: Draw Cone  Boss.X, Boss.Y, Boss.facing, 45, 220, Color(1, 0.2, 0.2, 0.35)
```

### 4. Skid marks that stay

Persistent canvas + a ribbon per wheel while drifting (`Start Ribbon` on On Drift Started,
`Stop Ribbon` on On Drift Recovered - the Car pack provides both triggers). In persistent
mode the ribbon smears onto the texture as it moves: instant tire marks.

### 5. Drawing prefabs - author once, stamp everywhere

Create a **DrawingPrefabResource** (.tres), fill its ordered list of shapes in the Inspector (one
card per shape) - circle, ring, rect, line, cone, stamp, arc, pie, rounded rectangle or regular polygon, each with a position, a
color and the settings its own kind has - and replay it anywhere:

```
On Ready       -> Level | Drawing Canvas: Draw Prefab  preload("res://fx/target_marker.tres"), 400, 300, 1.0, 0
On Spell Cast  -> Level | Drawing Canvas: Draw Prefab  preload("res://fx/target_marker.tres"), cast_x, cast_y, 0.8, cast_angle
```

The Inspector shows a **live preview** of the composed drawing at the top of the resource (it redraws
as you edit the shapes), and the saved `.tres` gets a matching **thumbnail** in the FileSystem dock and
the Draw Prefab prefab picker - so you choose a formation by its picture, not its filename.

Beside the shapes the resource has one more field, `prefab_name` (a label for your own reference - the canvas does not read it). The whole-formation scale and rotation are not on the resource: Draw Prefab takes them as the scale and rotation parameters of its row, and a **DrawingPrefabStamp** node (the placeable viewport stamp) has them as its own `prefab_scale` (a uniform scale for the whole formation, 1 by default) and `prefab_rotation` (the rotation of the whole formation, in degrees, 0 by default).

Shapes draw top to bottom (the formation is ordered), and the whole prefab translates,
scales, and rotates as one - rings-and-crosshair markers, explosion scorches, magic circles,
minimap icons. The Draw Lab showcase stamps one .tres at three scales plus wherever you
press Space.

**What each shape means.** Each shape is a small resource of its own kind, and every one of them has a
`position` and a `color`. All of them are measured from the prefab's origin, and each holds the settings its kind
has under the names it has them:

| Shape | Class | Its settings | The older step's `p1`, `p2`, `p3` |
|---|---|---|---|
| Circle | `DrawingCircle` | `radius` | radius |
| Ring | `DrawingRing` | `radius`, `thickness` | radius, thickness |
| Rect | `DrawingRect` | `size` | width, height |
| Line | `DrawingLine` | `end`, `thickness`, `fixed_thickness`, `caps`, `dashed`, `dash_size`, `dash_spacing`, `dash_offset`, `dash_style` | end x, end y, thickness |
| Cone | `DrawingCone` | `facing`, `fov`, `radius` | facing, FOV, radius |
| Stamp | `DrawingStamp` | `texture`, `scale`, `spin` | scale, spin |
| Arc | `DrawingArc` | `radius`, `start_angle`, `end_angle`, `thickness`, `fixed_thickness` | radius, start angle, end angle |
| Pie | `DrawingPie` | `radius`, `start_angle`, `end_angle` | radius, start angle, end angle |
| Rounded rectangle | `DrawingRoundedRect` | `size`, `corner_radius` | width, height, corners |
| Regular polygon | `DrawingRegularPolygon` | `radius`, `sides`, `angle` | radius, sides, angle |

All ten extend `DrawingShape` (the position and the color) and draw themselves with `draw(canvas)`. In a script a shape
is read and changed by its own name, and the drawing is told by itself:

```gdscript
var ring: DrawingRing = marker.shapes[0]
ring.radius = 60.0
```

- **Circle** and **Ring** are centred on the position; a ring's `thickness` is how thick its outline is.
- **Rect** is drawn from the position as its top-left corner, right and down by its `size`.
- **Line** runs from its position to its `end`. The end is a point in the prefab's own space,
  measured from the prefab's origin - not a length added to the position - so a line from -60,0 with an end of
  60,0 crosses the origin and is 120 long.
- **Cone** is a wedge at the position: `facing` is which way it points, `fov` how wide it opens (degrees), `radius` how far it reaches.
- **Stamp** is a texture centred on the position: `scale` scales it, and `spin` turns it about its centre, in degrees. The texture is a real picture slot, so Godot lists the picture as a file the drawing needs when a game is exported.
- **Arc** and **Pie** are centred on the position: `start_angle` and `end_angle` are in degrees, 0 pointing right and growing clockwise on the screen. The sweep runs from the start to the end, an end below the start sweeps back, and a sweep is held to one full turn. A pie is the filled slice; an arc is only the outline, and has a `thickness` (3 px for a new one, 2 px for an arc moved over from a step that said nothing), with the same **Follows scale** choice a line has.
- **Rounded rectangle** is drawn from the position as its top-left corner, like a Rectangle, right and down by its `size`, with its corners rounded by `corner_radius`. A corner larger than half the shorter side is drawn at half of it.
- **Regular polygon** is centred on the position: `radius` is the distance from the centre to a corner, `sides` the number of sides (a whole number, drawn as 3 at least and 32 at most) and `angle` the angle of the first corner in degrees. At -90 the first corner points up.

A shape cannot be misspelt in the list (it is a class, picked from a menu), a colour is Godot's own colour box, and a stamp's
texture is a picture slot.

Every picture of a prefab - Draw Prefab in a game, the DrawingPrefabStamp node in the viewport and in a
game, the Inspector picture, the FileSystem thumbnail and the 3D billboard - draws these the same way.

![A Drawing Prefab in the Inspector: a preview of the target marker above its list of eight shape cards, two rings, two lines and four circles, each with its picture, its plain name and a summary such as radius 46, 5 px thick, with the captions Drawn first, underneath and Drawn last, on top, and the Add shape button under the list](../images/drawing-prefab-cards.png)

**The step card.** Each step in the Inspector is a card. Folded, its line shows a small picture of the
shape in the step's own colour, the shape's plain name (a `rect` step reads Rectangle) and a quiet
summary in that shape's words: `radius 46, 5 px thick`, `24 x 16`, a line's true length (`120 px
long`), `60° wide`, a stamp's file name. Open, the card is one surface: **Shape** first (changing it
keeps its position and colour, and the numbers it can use under the new shape's names), **Offset** as one row of x and y, the shape's own
named fields with their units as small text, and the colour as a button that opens Godot's colour
picker. A Stamp's texture is picked with Godot's resource picker and is a real picture slot, so
it survives a move. A line has a
**Line look** fold (end caps, **Follows scale**, **Dashed** and the dash settings, the dash tied to
its gap with the "=" beside them), open by itself when the line is not plain. The first and last
cards carry two quiet captions, "Drawn first, underneath" and "Drawn last, on top". **Add shape**
opens one flat list of the ten shapes, each with its picture; typing narrows it, Enter adds the
highlighted one, and the new card goes last and opens. Reordering is described just below.
A shape that would draw nothing (a stamp with no texture or one that does not load, a size of
0, a line with no length, an arc or pie whose start and end are the same angle) says so in one quiet amber line, and a step whose shape is none of the ten
shows as an Unknown shape card and is kept as it is (it can only be there in a drawing saved the older way, see below). An older copy of the Drawing Canvas, Drawing Prefab Stamp and Drawing Prefab Resource packs in a project does not know the four newest shapes and draws nothing for them; add the three packs again from the behaviour library to draw them in a game. **Open as a table** under the list shows the same
list as a table for bulk edits, and the table's **Show as cards** link comes back; nothing about the
choice is saved in the file.

**Changing the order.** The order of the list is the draw order, so the first card is underneath and
the last is on top. Three ways to change it, each one undo step:

- **Drag** a card. The card's own line rides under the pointer, its old place stays faint, and a line
  in the editor's accent colour shows the gap it will land in: in front of a card when the pointer is
  in its upper half, behind it in its lower half. Dragging a card that is selected moves the whole
  selection.
- **Alt+Up and Alt+Down** move the selected cards one place and keep them selected, so holding the key
  walks them, the way those keys walk lines in Godot's script editor. A card at the edge waits there
  while the others move, and a press that would change nothing does nothing.
- **The card menu** (a right click on a card, or the menu in an open card) has Move to top, Move up,
  Move down and Move to bottom, with the Alt keys written beside Move up and Move down. They act on
  every selected card when the card you clicked is one of them.

Only the order of the list changes; each shape keeps every number it had.

**Selecting from the picture.** Click a shape in the picture at the top of the Inspector to select
its card: the list scrolls to it (and opens if it was folded). Shift+click and Ctrl+click select the
way they do in the list. Where shapes overlap, the click takes the one drawn last, on top, which is
the one you see; a click on empty space clears the selection. While cards are selected the picture
draws their shapes at full strength and every other shape quietened, with no ring or outline.
Dragging in the picture does nothing. A selection is a view: nothing is written to the file.

**Drawings saved the older way.** A drawing saved before shapes had classes keeps its shapes in `steps`, a list of
Dictionaries (`kind`, `x`, `y`, `p1`, `p2`, `p3`, `color`, `texture`, and the optional `scale_mode`, `caps`,
`dashed`, `dash_size`, `dash_spacing`, `dash_offset`, `dash_style` and an arc's `thickness`). It still loads, draws
and shows the same cards, byte for byte untouched until you change it. The first change you make in the Inspector
moves every step into a shape in the same undo step (Ctrl+Z gives the older drawing back with its steps); the Project
Doctor's old-tables page turns every old drawing over in one undo step, and **Turn table over** in the FileSystem
dock's menu does one file. A drawing holding a step that cannot move whole is left exactly as it is and named, with the
row and the reason: a shape that is none of the ten, a setting the shape has no field for, a colour Godot cannot read, a texture that does not load, or a number
in a place that kind does not use. It still draws, and keeps being edited the older way. Code that adds a Dictionary to
`steps` while a game runs still draws, after the shapes. A thickness is read
in whichever unit its own dropdown is showing (px, world, screen) and is always STORED in pixels, so
switching the view never moves a stored value.

Godot lists the shape script among the files a drawing needs whenever it saves one, so a drawing saved by the editor
gains one line naming `drawing_shape.gd`. It carries no data.

**Every field on the card changes the picture.** Draw Prefab, the stamp node and the off-thread
thumbnail all draw what a step says, and one normaliser feeds them - so the card offers a field only
when a draw call reads it: a line's ends, its dashes, the scale rule (a line's and an arc's: it says whether
the thickness grows with the prefab's scale or holds its own width) and one colour. Draw Prefab draws
a line's end caps, dashes and scale rule the way the stamp node does; a line that carries none of
those keys draws the plain line it always did. There is deliberately no per-step blend and no second colour: a draw call has no blend
mode of its own (blending is a material on the whole node), and a ramp needs a Gradient to point at,
which a step of numbers has nowhere to keep. Those looks are what the **Vector Shapes** nodes are
for - each is its own node, so each carries its own material and its own ramp - and a shape you
place is the right tool when the picture matters more than the stamping.

**Scales to thousands.** A prefab reads its shapes (colors, kinds, stamp textures) once and caches the
result, so Draw Prefab and the DrawingPrefabStamp node stay cheap when a thousand-plus stamps share one
prefab - each draw reuses the compiled steps instead of re-parsing. The cache refreshes when the resource
changes. A shape tells its drawing when one of its settings changes, so a script that sets `ring.radius` needs
nothing more; if game code edits a Dictionary in `steps` at runtime, call `emit_changed()` on the prefab afterwards
(the Inspector does this for you when you edit in the cards).

**Place it in the editor.** Set a Drawing Canvas's **Editor Preview** knobs (`preview_prefab`,
`preview_scale`, `preview_rotation`) and select the node: the formation draws right in the 2D viewport
at the host, so you can line up a target marker or scorch before wiring Draw Prefab. The preview shows
while the node is selected and disappears when you deselect - it is a design aid only, never saved into
the scene and never drawn in the running game. (For a standalone, always-visible gizmo, drop a
`DrawingPrefabStamp` node instead.)

**Preview any node that references a prefab.** You do not need a Drawing Canvas: give any node an
`@export var marker: DrawingPrefabResource` (however you name it) and select it. A **2D node** draws
the formation at its origin in the 2D viewport; a **3D node** shows it as a camera-facing billboard at
its origin in the 3D viewport - so a target ring, a scorch mark, or a cone reads in the scene the same
way the Decal Painter stamps these formations onto 3D surfaces. Both are selection-driven design aids:
transient, never serialized into the scene, gone the instant you deselect.

### 6. Draw onto the 3D world

Draw a target ring on the canvas, then `Spawn Canvas Decal` from the **Decal Painter** pack
projects the live texture onto your 3D floor - the 2D drawing actions become 3D ground markings.

### 7. The one-row shadow (simplest start)

The smallest useful canvas: auto-clear on, one circle a frame.

```
On Ready   -> Player | Drawing Canvas: Set Auto Clear  true
On process -> Player | Drawing Canvas: Draw Circle  Player.X, Player.Y + 14, 10, Color(0, 0, 0, 0.35)
```

The canvas follows the host, so in world coordinates the shadow just tracks the player.

### 8. A laser aim line

One live line from the muzzle to the cursor, redrawn every tick in auto-clear mode.

```
On process -> Player | Drawing Canvas: Draw Line
              Player.X, Player.Y, Mouse.X, Mouse.Y, 2, Color(1, 0, 0, 0.6)
```

Drop the alpha to taste - a faint line reads as a sight, a solid one reads as a beam.

### 9. Grenade blast preview

While the throw button is held, ring the landing spot so the player can read the blast before
committing.

```
On process (while aiming)
  -> Player | Drawing Canvas: Draw Ring  throw_x, throw_y, 96, 3, Color(1, 0.5, 0, 0.8)
```

Match the ring radius to the grenade's real damage radius - a lying telegraph is worse than none.

### 10. Bullet holes that stay

Persistent canvas on the level root + Draw Stamp: each hit renders once onto the texture, so a
thousand holes cost the same as one.

```
On Bullet Hit
  -> Level | Drawing Canvas: Draw Stamp
     preload("res://fx/bullet_hole.png"), hit_x, hit_y, 1.0, randf_range(0, 360)
```

The random rotation is what stops the wall from looking rubber-stamped.

### 11. A sword swoosh

```
On Swing Started -> Hero | Drawing Canvas: Start Ribbon  $Hero/SwordTip, 14, 18, Color(1, 1, 1, 0.9)
                 -> Hero | Drawing Canvas: Set Ribbon Texture  $Hero/SwordTip, preload("res://fx/swoosh.png")
On Swing Ended   -> Hero | Drawing Canvas: Stop Ribbon  $Hero/SwordTip
```

Keep the canvas in auto-clear mode for a clean arc - a persistent ribbon smears.

### 12. Spray paint with a wash

Persistent painting plus the cleanup action: Clear Canvas is the bucket of water that wipes the
wall and then keeps accumulating again.

```
On process
  Condition: MOUSE_BUTTON_LEFT is down
    -> Wall | Drawing Canvas: Draw Circle  Mouse.X, Mouse.Y, 8, spray_color
On "c" pressed
  -> Wall | Drawing Canvas: Clear Canvas
```

### 13. A minimap in the corner

Canvas Texture makes the drawing portable: hide the world copy, hand the live texture to a HUD
TextureRect, and redraw blips on a timer (coordinates `canvas`, so you plot scaled pixels).

```
On Ready    -> Level | Drawing Canvas: Set Canvas Visible  false
            -> (assign Level | Drawing Canvas: Canvas Texture to $HUD/Minimap.texture)
Every 0.1s  -> Level | Drawing Canvas: Clear Canvas
            -> For each Enemy: Level | Drawing Canvas: Draw Rect  Enemy.X / 8, Enemy.Y / 8, 4, 4, Color(1, 0, 0, 1)
```

### 14. Fog of war

A persistent canvas is a memory: draw a reveal circle wherever the player walks and feed
Canvas Texture into your fog shader as the mask - explored ground stays revealed.

```
On Ready   -> Level | Drawing Canvas: Set Canvas Visible  false
On process -> Level | Drawing Canvas: Draw Circle  Player.X, Player.Y, 80, Color(1, 1, 1, 1)
```

Persistent mode means the reveal never has to be re-issued - one pass over the ground is enough.

### 15. Freeze-frame debugging

Is Auto Clear plus the toggle makes a one-key pause for per-frame drawings: freeze the last
vision-cone frame to study it, unfreeze to go live again.

```
On "F3" pressed
  Condition: Level | Drawing Canvas: Is Auto Clear
    -> Level | Drawing Canvas: Set Auto Clear  false
  Else
    -> Level | Drawing Canvas: Set Auto Clear  true
```

Gate your On process draw rows on the same state, or new strokes pile onto the frozen frame.

### 16. Build-placement preview (dashed)

While the player drags a building over the grid, an auto-clear dashed rectangle marks the footprint
and a dashed ring shows its effect radius - dashed so it reads as "not placed yet" and never hides the
terrain under it.

```
On process
  On placing a building
    -> Player | Drawing Canvas: Set Auto Clear  true
    -> Player | Drawing Canvas: Draw Dashed Rect  ghost_x, ghost_y, tile_w, tile_h, 16, 10, 3, place_color
    -> Player | Drawing Canvas: Draw Dashed Ring  ghost_x, ghost_y, effect_radius, 14, 10, 2, place_color
```

Tint `place_color` red when the spot is blocked, green when it is clear. The dash length and gap are the
last numbers before the color (rect takes a line width, ring/line take a width). All three dashed actions -
line, ring, rect - share one dash rhythm, so they read as a set.

### 17. Flatten a layer of decor (performance bake)

![The Draw Lab running: a gem layer baked onto the canvas at load, plus the stamp trail an orbiting comet leaves](../images/draw-lab-paste.png)

Hundreds of individual grass, rock, and prop sprites are cheap to author but cost draw calls. A level-wide
persistent canvas on a static root bakes the whole decor layer into ONE texture at load, then you free the
originals - the scene renders one sprite instead of hundreds.

```
On level ready
  -> World | Drawing Canvas: Paste Layer On Screen  DecorLayer
  -> World | System: Destroy  DecorLayer
```

`Paste Layer On Screen` walks every visible sprite under `DecorLayer` and stamps each at its exact
position, rotation, scale, flip and tint; `System: Destroy` then removes the now-redundant nodes. Use
`Paste Layer In Box` instead to bake only a region - a chunk you are about to stream out, say.

### 18. A corpse that stays after the enemy is gone

When an enemy dies, paste its current sprite onto a persistent battlefield canvas so the body lingers as a
decal, then free the actual node - the corpse then costs nothing to keep on screen.

```
On enemy died
  -> World | Drawing Canvas: Paste Node  the enemy
  -> World | System: Destroy  the enemy
```

`Paste Node` bakes the enemy's last frame - facing, flip and death tint included - at its world spot. Pair
it with a slow fade on the whole canvas texture for bodies that decay over time. `Paste Node At` does the
same from an off-screen template sprite when you want the decal somewhere other than the node's position.

### 19. A debug overlay that is one style and then shapes

Canvas with `auto_clear` on, so the overlay is redrawn every frame.

```
Debug is on -> Canvas | Set Draw Style: debug_thin.tres
For each Enemy in enemies -> Canvas | Draw Arc: Enemy.x, Enemy.y, Enemy.range, -45, 45
                          -> Canvas | Draw Cross: Enemy.target_x, Enemy.target_y, 8, 45
                          -> Canvas | Draw Text: Enemy.state, Enemy.x, Enemy.y - 40, 14
```

Thirty rows carrying a width and a colour become one style and three shapes. With the Vector Shapes
pack installed, every arc in that loop is one draw call and every cross is another.

### 20. A level editor's floor grid

```
On ready -> Canvas | Set Auto Clear: true
On process -> Canvas | Set Draw Style: grid_faint.tres
           -> Canvas | Draw Grid: 0, 0, 2048, 2048, Editor.cell_size
           -> Canvas | Draw Rounded Rect: Cursor.x, Cursor.y, Editor.cell_size, Editor.cell_size, 4, false
```

**Draw Grid** is one shape however many rulings it has, and the rounded rect under the cursor is
the placement preview - both in the same faint style, so the two cannot drift apart.

### Other use cases

**Footprints in snow.** A persistent canvas under the winter level plus a small Draw Stamp on a step timer leaves tracks everywhere anyone walks, and Clear Canvas is the fresh snowfall.

**Tower range preview.** While the player hovers a build spot, an auto-clear Draw Ring shows the tower's exact reach, tinted red when the spot is invalid.

**Damage direction hints.** A brief auto-clear Draw Cone at the player aimed toward the latest attacker tells the player where the hit came from without any HUD art.

**Boss arena choreography.** Author each attack's floor markings once as a DrawingPrefabResource and Draw Prefab it at the strike point, rotated to the boss's facing, so every telegraph stays consistent.

**Mouse gesture spells.** In persistent mode the player literally draws a rune with Draw Line segments while the mouse button is held; Clear Canvas wipes the slate after the cast resolves.

## Tips and common mistakes

- **Auto Clear drawings must be re-issued every tick.** A one-shot `Draw Cone` in auto-clear
  mode shows for a single frame. Put live shapes under On process; put permanent marks in
  persistent mode.
- **Ribbons want auto-clear.** In persistent mode a moving ribbon smears onto the texture -
  great for paint trails, wrong for a clean swoosh.
- **The canvas is a fixed-size window centered on the host.** Drawing 600px away from the
  host on a 512-canvas lands outside the texture. Size the canvas to the effect, or put a
  level-wide canvas on a static root node.
- **The mask picker reads your Project Settings layer names.** Name your 2D physics layers
  (Project Settings > Layer Names) and Draw Line Of Sight's mask param becomes a checkbox
  list of "Walls", "Enemies"... instead of a mystery integer.
