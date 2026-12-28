# Retro 3D - Give a Model the Look of the First 3D Consoles

Retro 3D makes a 3D model look the way models looked on the first 3D consoles of the nineties: its
corners **wobble** as it moves, its textures **bend** on surfaces seen at an angle and show their
pixels, and light falls on corners instead of on every pixel.

Put a `Retro3DBehavior` under a model you already have. When the game runs, every surface of the model
wears the look with its own texture and colour. Nothing in the model's files changes, and switching
**Retro Enabled** off gives the model its own materials back.

---

## Table of Contents

1. [Where this pack shines](#where-this-pack-shines)
2. [Core concepts](#core-concepts)
3. [Setup](#setup)
4. [ACE reference](#ace-reference)
5. [Reading it from expressions](#reading-it-from-expressions)
6. [Using the shader without the behavior](#using-the-shader-without-the-behavior)
7. [The two look files](#the-two-look-files)
8. [Use cases](#use-cases)
9. [Tips and common mistakes](#tips-and-common-mistakes)

---

## Where this pack shines

- **Horror and adventure games** in the style of the nineties.
- **A whole level at once.** One behavior under the root of the level covers everything in it.
- **Imported models.** Characters with a skeleton, models with several materials, trees with leaves.
- **A hit that shakes the picture of an object** instead of the camera.
- **Dreams, memories and old screens** inside a game that looks modern everywhere else.

---

## Core concepts

**Wobble.** An early console could only put the corner of a model on a whole pixel of a coarse screen.
A moving model therefore trembles a little. **Wobble** is how far a corner goes to its place on that
grid: 0 is not at all, 1 is all the way. **Grid Height** is how many lines the grid has from top to
bottom of the screen. Fewer lines, more wobble.

**Warp.** The same consoles stretched textures without looking at the distance to the camera, so a
floor bends as you walk over it. **Warp** 0 is Godot's own picture, 1 is the full bend.

**The light is Godot's own light per vertex.** It is the same as **Shading Mode: Per-Vertex** on a
StandardMaterial3D. Lights and fog work, and the sun (a `DirectionalLight3D`) casts shadows. In the Mobile
and Forward+ renderers Godot draws no shadow of an `OmniLight3D` or `SpotLight3D` on a surface lit this
way; the Compatibility renderer does. Only the picture of a corner moves, so a shadow stands still while
the model above it wobbles.

**Every model has its own dials.** The behavior makes its own materials for its own model. A pulse on
one enemy does not touch another enemy made from the same file.

**What it covers.** The node it is under and everything below that node: `MeshInstance3D` (with a
skeleton or without), `MultiMeshInstance3D` and `GridMap`. It works in the Compatibility, Mobile and
Forward+ renderers, and needs Godot 4.7 or newer.

**What it leaves alone.** A surface with a shader of your own, a material that adds light (blend mode Add,
Subtract, Multiply), a billboard, a triplanar texture and an outline hull (cull mode Front, or Grow) keep their own
material, because they would look wrong without it. An outline or a see-through layer in the **Next Pass** of a
material comes along. The outline itself does not wobble. Normal maps, metal and glow of a material
do not come along: these consoles had none.

---

## Setup

**1. Bring the pack into your project, once for each project.** Open **Menu > Sheet > Behaviour library…**, find
**Retro 3D** and press **Add to project**.

**2. Add the behavior to the model.** Right-click the object in the Object bar, **Add behavior**, and type
`Retro3D`. Or use Godot's own Add Child Node on the model and pick `Retro3DBehavior`. To cover a whole
level, put it under the root node of the level instead.

**3. Run the game.** The look is put on when the game starts. The editor's 3D view keeps showing the model as
it is.

**4. Set the dials (optional).**

| Property | Default | What it does |
|---|---|---|
| `retro_enabled` | `true` | Off gives the model its own materials back. Off and on again also takes in meshes that were added since. |
| `wobble` | `1.0` | How far corners go to the screen grid. 0 is off. |
| `grid_height` | `240` | Lines of the screen grid from top to bottom. |
| `warp` | `1.0` | How much textures bend at an angle. 0 is off. |

---

## ACE reference

All rows target the `Retro3DBehavior` on the node they are placed on, through the **On node**
parameter every pack row carries (default `$Retro3DBehavior`). If the node has another name in your scene,
pick it there.

### Actions

| Row | Parameters | What it does |
|---|---|---|
| **Pulse Wobble** | `amount` (float, default `6.0`), `seconds` (float, default `0.4`) | Throws the corners off their places and lets them settle over the time given. It is added to Wobble, so it shows on a model whose Wobble is 0 too. |
| **Set Retro Enabled** | `value` (bool) | Puts the look on, or gives the model its own materials back. |
| **Set Wobble**, **Set Grid Height**, **Set Warp** | `value` | Turns one dial, on every surface of the model at once. Each has an Add To and a Subtract From too. |

### Expressions

| Row | What it reads |
|---|---|
| **Retro Enabled**, **Wobble**, **Grid Height**, **Warp** | The four properties. |

---

## Reading it from expressions

The ƒx **Expressions** panel lists this pack's settings and readings under the object's own name
once the pack is attached, and they insert as `$Retro3DBehavior.` chains: `$Retro3DBehavior.wobble`,
`$Retro3DBehavior.grid_height`.

---

## Using the shader without the behavior

The look is an ordinary Godot shader, so a `ShaderMaterial` can wear it too, and then you see it in the
editor. Load `res://eventsheet_addons/retro_3d/retro_3d.gdshader` as its shader and set **Albedo Texture**
under Material. There are four files, because the difference between them is a render mode:

| Shader | For |
|---|---|
| `retro_3d.gdshader` | Ordinary surfaces. **Alpha Scissor Threshold** above 0 cuts out the clear parts of the texture. |
| `retro_3d_double_sided.gdshader` | The same, drawn from both sides: leaves, flags, fences. |
| `retro_3d_see_through.gdshader` | Glass and water. The alpha of **Albedo Color** is how solid it is. |
| `retro_3d_see_through_double_sided.gdshader` | The same, drawn from both sides. |

The behavior leaves such a material alone.

---

## The two look files

The rest of the look, the picture around the models, comes as two ordinary files in
`res://eventsheet_addons/retro_3d/`:

| File | What it holds | Who wears it |
|---|---|---|
| `retro_3d_world_look.tres` | An `Environment`: fog from 4 to 18 metres, a background in the colour of the fog, soft light from all sides, no glow | A `WorldEnvironment`: load it in the Inspector, or use the **Use World Look** or **Blend To World Look** row |
| `retro_3d_screen_look.tres` | A screen look: dither with 32 steps of each colour, and scanlines that start switched off (strength 0) | Screen FX, through **Use Look** or **Blend To Look** |

Neither is put on by itself. [How to Make a Game Look Like the First 3D Consoles](../GUIDE-HOW-TO-MAKE-A-GAME-LOOK-LIKE-THE-FIRST-3D-CONSOLES.md)
shows the whole look step by step, and the **Retro Room** showcase wears all of it.

---

## Use cases

Each example targets the `Retro3DBehavior` on the named node.

### 1. The whole level

Put the behavior under the root node of the level. There is no row to write.

### 2. One old thing in a modern world

Put the behavior under a single prop, a toy or a haunted doll, and leave the rest as it is.

### 3. An enemy that is hit

```
On Enemy Damaged
  -> Enemy | Retro3DBehavior: Pulse wobble by 6 for 0.4 s
```

### 4. An explosion that shakes everything

```
On Bomb Exploded
  -> Level | Retro3DBehavior: Pulse wobble by 8 for 0.8 s
```

### 5. A switch in the options menu

```
On Retro Look Toggled
  -> Level | Retro3DBehavior: Set Retro Enabled to RetroCheck.button_pressed
```

### 6. A slider for people who dislike the wobble

```
On Wobble Slider Changed
  -> Level | Retro3DBehavior: Set Wobble to WobbleSlider.value
```

### 7. A quiet version of the look

```
On Ready
  -> Level | Retro3DBehavior: Set Wobble to 0.4
  -> Level | Retro3DBehavior: Set Warp to 0.5
```

### 8. A dream that comes apart

```
On Dream Started
  -> Tween Level | Retro3DBehavior property "warp" to 1.0 over 4 s
  -> Tween Level | Retro3DBehavior property "wobble" to 1.0 over 4 s
```

Both dials start at 0 in the Inspector, so the dream begins as an ordinary room.

### 9. Fear that coarsens the world

```
On process
  -> Level | Retro3DBehavior: Set Grid Height to roundi(lerpf(240, 80, Player.fear))
```

### 10. A model that is loaded while the game runs

```
On Weapon Picked Up
  -> Player: add child WeaponScene.instantiate()
  -> Player | Retro3DBehavior: Set Retro Enabled to false
  -> Player | Retro3DBehavior: Set Retro Enabled to true
```

Off and on again takes in the new meshes.

### 11. Enemies that are spawned

Put the behavior inside the enemy's own scene. Every enemy that is spawned wears the look and has its own pulse.

### 12. Textures that bend, corners that stand still

Set `wobble` to 0 and leave `warp` at 1. Good for a calm puzzle game.

### 13. A heavy landing

```
On Player Landed
  Condition: Player.fall_speed > 12
    -> Level | Retro3DBehavior: Pulse wobble by 4 for 0.25 s
```

### 14. A forest of a thousand trees

Put the behavior under the `MultiMeshInstance3D`. Trunk and leaves keep their own textures.

### 15. In step with a Juice Player

Give the Juice Player a **Tween Property** card, pick the `Retro3DBehavior` as its node, type `wobble` as the property and
turn on that it comes back. The wobble now plays with the shake, the flash and the sound of the same hit.

### Other use cases

**A game inside the game.** Only the model on the arcade cabinet's screen wears the look.

**A flashback.** The level switches the look on for one scene and off again.

**A corrupted hologram.** A see-through model with a grid height of 80.

**A broken robot.** Pulse Wobble on a timer that gets shorter as it loses health.

**A comparison picture.** Switch Retro Enabled with a key to see the model before and after.

---

## Tips and common mistakes

- **Cut a big floor into smaller pieces.** Warp bends one triangle at a time, so a floor of two huge
  triangles bends wildly right in front of the camera. A `PlaneMesh` has Subdivide Width and Subdivide
  Depth for this. A piece of about a metre looks right.
- **Few corners wobble best.** On a model with thousands of corners the wobble is too fine to see.
- **The look belongs to a small picture.** At 320 by 240 the pixels, the grid and the textures all match. The
  guide above shows the project setting for it. In a large picture lower Grid Height until you like it.
- **Meshes added later are not covered by themselves.** Switch Retro Enabled off and on again.
- **The Material rows do not work on a model while it wears the look.** Set Colour, Set Surface Opacity, Set Texture, Set
  Glow, Set Transparency, Set Sides and the Fade rows write to a StandardMaterial3D, and so does a script that sets
  `albedo_color`. The surfaces have a shader material now, so the row stops with an error or changes nothing
  you see. Set the shader value of the same name instead, for example to flash the mesh `Body` red:

  ```gdscript
  $Body.get_active_material(0).set_shader_parameter("albedo_color", Color.RED)
  ```

  Models under one behavior that use the same material change together. For an enemy that flashes alone, put a
  behavior in the enemy's own scene.
- **A copy made with Clone Into or Duplicate Node wears the look too.** With a behavior of its own it has its own
  dials. Below the behavior of the level it follows the dials of the level.
- **A layer that adds light can show in patches.** A Next Pass with blend mode Add, or with a shader of your own, lies
  right on the surface and does not wobble with it. Set Wobble to 0 for that model, or let the layer grow a little.
- **A script that keeps a `MultiMesh` in a variable** should read it from the node after the behavior is
  ready: the node gets a copy of it, and the original comes back when the look is switched off.
- **The shadow of a lamp is gone from the floor.** In Mobile and Forward+ a surface lit per vertex shows only the
  shadows of the sun. If a room needs the shadows of its lamps, use the Compatibility renderer, or put
  the behavior under the models and not under the floor and walls.
- **Glass can get a shadow.** A see-through surface is drawn the way Godot draws the see-through parts of an
  imported model, which lets it throw a shadow. Turn off Cast Shadow on the mesh to remove it.
