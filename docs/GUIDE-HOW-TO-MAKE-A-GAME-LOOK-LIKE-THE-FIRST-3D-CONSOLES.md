# How to Make a Game Look Like the First 3D Consoles

The 3D games of the nineties have a look people still love: a small, blocky picture, walls that
tremble as you walk, textures that bend, fog a few steps away. This guide gives a Godot 4 game that
look in four short steps. Your models stay ordinary Godot models, and every step can be undone.

![The same courtyard twice: on the left with ordinary materials, on the right with the look, where the lines of the floor and of the crate bend](images/retro-room-showcase.png)

To see it before you build it, open the **Retro Room** showcase from the start page and run it. **Tab**
switches the materials between the look and the ordinary ones.

## Contents

- [What makes the look](#what-makes-the-look)
- [Step 1: a small picture](#step-1-a-small-picture)
- [Step 2: wobbling corners and bending textures](#step-2-wobbling-corners-and-bending-textures)
- [Step 3: fog that starts close by](#step-3-fog-that-starts-close-by)
- [Step 4: few colours](#step-4-few-colours)
- [Models and textures that suit it](#models-and-textures-that-suit-it)
- [Which Juice cards suit it](#which-juice-cards-suit-it)
- [Make the look your own](#make-the-look-your-own)
- [When something looks wrong](#when-something-looks-wrong)

## What makes the look

| What you see | Why it was so | What does it here |
|---|---|---|
| Big, sharp pixels | The picture was about 320 by 240 | A project setting (step 1) |
| Corners that tremble, textures that bend | The hardware rounded corners to whole pixels and stretched textures without depth | The **Retro 3D** behavior (step 2) |
| Fog close by | The machine could not draw far | An `Environment` with depth fog (step 3) |
| Speckled colours | There were 32 steps of each colour, and dots hid the rest | The **Dither** effect of Screen FX (step 4) |

Each step works without the others. Step 1 does the most, so start there.

## Step 1: a small picture

This is a setting of your project, so you make it yourself. Nothing in the plugin changes it for you.

1. Open **Project > Project Settings** and choose **Display > Window** on the left.
2. Set **Viewport Width** to `320` and **Viewport Height** to `240`. For a wide screen use `426` by `240`.
3. Under **Stretch**, set **Mode** to `viewport`. Godot now draws 320 by 240 pixels and enlarges them, with
   sharp edges.
4. Set **Scale Mode** to `integer`, so every pixel is enlarged by the same whole number.
5. So that the game does not start in a tiny window, turn on **Advanced Settings** at the top right and set
   **Window Width Override** to `960` and **Window Height Override** to `720`.

![Project Settings on Display, Window: Viewport Width 320, Viewport Height 240, and under Stretch the Mode viewport and the Scale Mode integer](images/retro-3d-project-settings.png)

For 2D pictures on top of the game, such as hearts and menus, also set **Rendering > Textures > Default
Texture Filter** to `Nearest`.

Everything the game draws is small now, the text too. Use a pixel font, or a font size of 10 and up.

## Step 2: wobbling corners and bending textures

Bring the behavior into your project first, once for each project: open **Menu > Sheet > Behaviour library…**, find
**Retro 3D** and press **Add to project**. The files of steps 3 and 4 come with it.

Put a `Retro3DBehavior` under the root node of your level: right-click the object in the Object bar, choose
**Add behavior** and type `Retro3D`. Godot's own **Add Child Node** works too. Everything below that node wears
the look when the game runs, with its own textures and colours.

Nothing in your models changes. Turn **Retro Enabled** off and the old materials are back. The dials
**Wobble**, **Warp** and **Grid Height** are in the Inspector. With a picture 240 pixels high, leave Grid Height at 240.

One row shakes every corner of the level for a moment:

```
On Player Hit
  -> Level | Retro3DBehavior: Pulse wobble by 6 for 0.4 s
```

## Step 3: fog that starts close by

The fog is an ordinary Godot `Environment` file, and it comes with the Retro 3D pack of step 2.

1. Select the `WorldEnvironment` node of your level, or add one.
2. In the Inspector, click the arrow beside **Environment**, choose **Load**, and pick
   `res://eventsheet_addons/retro_3d/retro_3d_world_look.tres`.

The fog begins 4 metres from the camera and hides everything beyond 18. The background has the colour of
the fog, so walls fade away instead of ending. Glow is off.

To change to it while the game runs, use a row on the `WorldEnvironment`:

```
On Cave Entered
  -> World | Blend to world look "res://eventsheet_addons/retro_3d/retro_3d_world_look.tres" over 2 s
```

## Step 4: few colours

Open **Menu > Sheet > Behaviour library…** again, find **Screen FX** and press **Add to project**. Add it to your scene
with **Add behavior**, like the Retro 3D behavior, then wear the look file that came with the Retro 3D pack:

```
On Ready
  -> ScreenFx | Use the look preload("res://eventsheet_addons/retro_3d/retro_3d_screen_look.tres")
```

```gdscript
func _ready() -> void:
	$ScreenFx.use_look(preload("res://eventsheet_addons/retro_3d/retro_3d_screen_look.tres"))
```

It leaves 32 steps of each colour and mixes them with small dots, each the size of one pixel of your small
picture. **Blend To Look** fades it in, and **Clear Look** takes it off. **Draw Post Effects Below** with the layer of
your hearts and score keeps those free of dots.

Lines like those of an old television wait in the same file, switched off. This row turns them on:

```
On Ready
  -> ScreenFx | Set scanlines strength to 0.2
```

## Models and textures that suit it

- **Small textures.** 64 by 64 or 128 by 128 pixels is plenty.
- **Few triangles.** A character of 500 to 1000 triangles looks right. The wobble shows on corners, and a
  model with very many corners hides it.
- **Cut floors and walls into pieces of about a metre.** Textures bend one triangle at a time, so one huge floor
  tile bends wildly near the camera. A `PlaneMesh` or `BoxMesh` has **Subdivide Width** and **Subdivide Depth**
  for this.
- **Colour the corners.** Painted vertex colours come along, and they were the cheap way to make a corner dark.

## Which Juice cards suit it

A Juice Player plays a list of cards for one moment, such as a hit. These suit the look:

| Card | Use it for |
|---|---|
| **Hitstop** | A blow that lands. A few frames are enough. |
| **Shake** | Doors, explosions, a monster's steps. In 3D, put a Juice 3D node beside the player of the cards. |
| **Flash** | A white screen for a blow or a camera. |
| **Fade** | Hearts and words on the screen that come and go. |
| **Sprite Animation** | Smoke, fire and sparks as small animated pictures. |
| **Sound** and **Vibrate** | Everything. Rumble arrived with these consoles. |
| **Tween Property** on the behavior's `wobble` | The Pulse Wobble of step 2, in step with the other cards. |

These look modern, so leave them out or keep them small:

- **Pulse** with bloom: a soft glow needs far more colours than this picture has.
- **Shockwave** and **Chromatic Shake**: a picture that bends or splits smoothly gives a newer machine away.

A **Pulse** of dither shows nothing while the screen look is on, because its dither is already at full strength.

## Make the look your own

Both files are ordinary Godot files. Double-click one in the FileSystem dock to change it in the Inspector.
Choose **Save As** first and keep your copy in a folder of your own, such as `res://looks/`, so that an update
of the pack does not write over it.

| To get | Change |
|---|---|
| Thicker fog | **Depth End** under Fog in the world look, for example 10 |
| Night, or a red sky | **Light Color** under Fog and **Color** under Background, both to the same colour |
| Rougher colours | `levels` of the dither in the screen look: 16 or 8 instead of 32 |
| A calmer picture | **Wobble** and **Warp** at about 0.5 |

## When something looks wrong

- **The editor's 3D view looks ordinary.** The behavior, the picture size and the dither show when the game runs.
- **The mouse turns the view too slowly.** Mouse movement is counted in pixels of the small picture. Raise **Mouse
  Sensitivity** on the FPS Controller, to about 0.4.
- **Lamps throw no shadows.** In the Mobile and Forward+ renderers, a surface lit per corner shows the
  shadows of the sun only. The Compatibility renderer shows those of lamps too, and suits this look well.
- **The scanlines are invisible or uneven.** A line needs about three pixels. In a picture 240 pixels high, keep
  `line_count` at 80.
- **Edges look soft.** Turn antialiasing off: **Rendering > Anti Aliasing** in the Project Settings.
- **`Retro3D` or `ScreenFx` is not in the list of Add behavior.** It is not in the project yet: **Menu > Sheet >
  Behaviour library…**, then **Add to project**.
- **Set Colour stops with an error, or a new colour does not show.** While a model wears the look, its surfaces have
  a shader material. The **Material** rows (Set Colour, Set Texture, the Fade rows and the others) and scripts that set
  `albedo_color` do not work on it. Set the shader value of the same name instead. This turns the mesh
  `Body` red, and `Color.WHITE` gives a texture its own colours back:

  ```gdscript
  $Body.get_active_material(0).set_shader_parameter("albedo_color", Color.RED)
  ```

  Models under one behavior that use the same material change together. For an enemy that flashes alone, put a
  behavior in the enemy's own scene.
- **A model that appears later wears no look.** Turn Retro Enabled off and on again, or put the behavior in
  that model's own scene.

The dials, the rows and the shaders are described one by one in the [Retro 3D pack guide](Addons/Retro-3D.md).
