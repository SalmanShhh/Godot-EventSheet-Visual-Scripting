# Screen FX - Full-Screen Effects as Ordinary Rows

Screen FX is a Godot EventSheets pack for the effects that happen to the whole screen: a shockwave
ring from a point in the world, a fade to a colour you can wait on, a blur, and a chromatic pulse -
and on top of those, the **post stack**: a named list of full-screen effects drawn in order, fourteen
of them shipped, any of them one row away.

A full-screen effect in Godot is a CanvasLayer holding a ColorRect whose shader reads
`hint_screen_texture`. That is three nodes and a shader before a game gets its first flash of white,
which is why most projects never get one. This pack ships that scene. Adding it to an object puts
`screen_fx.tscn` into the scene as a child, with its shader already on it, and everything it can do is
ordinary rows from then on.

**Fade To is awaited**, which is the part worth knowing before anything else: the rows under it run
when the fade has landed. That is a scene transition, spelled as two rows in one event.

---

## Table of Contents

1. [Where this pack shines](#where-this-pack-shines)
2. [Core concepts](#core-concepts)
3. [Setup](#setup)
4. [The post stack](#the-post-stack)
5. [Looks - a whole screen as one file](#looks---a-whole-screen-as-one-file)
6. [Colour vision and reduced flashing](#colour-vision-and-reduced-flashing)
7. [Put an effect on some objects only](#put-an-effect-on-some-objects-only)
8. [Keep an effect on until the player turns it off](#keep-an-effect-on-until-the-player-turns-it-off)
9. [ACE reference](#ace-reference)
10. [Reading it from expressions](#reading-it-from-expressions)
11. [Use cases](#use-cases)
12. [Tips and common mistakes](#tips-and-common-mistakes)

---

## Where this pack shines

- **Scene transitions.** Fade to black, change the scene, fade back, in one event.
- **Impacts.** A shockwave ring from the thing that exploded.
- **Pause menus.** Blur the world behind the menu, sharpen it when the menu closes.
- **Knockouts.** Blur and fade together as the player goes down.
- **Boss deaths.** A ring, a white fade, and the credits.
- **Hit feedback.** A chromatic pulse on the frame a big attack lands.
- **Cutscene punctuation.** A slow fade to white between beats.
- **Dream and underwater states.** A held blur while the state lasts.
- **Photo finishes.** A fade to white the frame a race is won.
- **Damage vignetting.** A held vignette that deepens as health falls.
- **Old-machine looks.** Scanlines, dither and a little grain, saved once as a look.
- **Cutscenes.** Letterbox bars walk in, the grade warms, the bars walk out.
- **Accessibility.** See As while you build, Correct Colours For behind a settings row.

---

## Core concepts

**One rectangle, four effects.** All four live in one shader on one ColorRect, so the screen is read
once per frame rather than once per effect.

**It costs nothing at rest.** A rectangle covering the viewport redraws every pixel of it through the
shader every frame. The pack hides the rectangle whenever every effect has finished and shows it again
the moment one starts, and a hidden Control is not drawn at all. The plugin's health checks look for
exactly the opposite shape - a visible screen rectangle with every dial at rest - so if you build your
own, hide it.

**The shockwave takes a world point.** `shockwave(Boss.position, 1.0)` is a ring where the boss is,
not where the ring's own coordinates happen to be. The camera transform is applied, so the ring stays
on the thing that caused it however the camera moves.

**Fade To and Fade Back wait.** Both are awaited rows: the event continues when the fade has landed.
Fade To goes to the colour, Fade Back comes from it, and a transition is one of each with the scene
change between them.

**Blur is a state, the others are moments.** Blur holds at whatever you set it to until something sets
it back. Shockwave and Chromatic Pulse time themselves out. Fade holds where it lands. Set Screen Effect
keeps one of five effects on until you turn it off.

**Clear Screen Effects is the panic button.** It puts every dial back to rest at once, which is the
row a pause menu closing or a scene change wants.

---

## Setup

**1. Add the pack.** Right-click an object in the Object bar, **Add behavior**, Screen FX. Because
this pack ships a scene, that instantiates `screen_fx.tscn` rather than adding a bare node: a
CanvasLayer named `ScreenFx` with a hidden ColorRect named `Screen` under it, already wearing the
shader. Nothing is copied into the project, because the scene has dressed itself - which is the
difference between this pack and the five that go under a node.

**2. Move it if you want to.** A full-screen layer usually belongs at the root of the scene rather
than under one object. Drag it there; the rows carry an **On node** parameter, so point them at
wherever it ended up.

| Property | Default | What it does |
|---|---|---|
| `ring_seconds` | `0.55` | How long a shockwave ring takes to cross the screen. |

**3. Use it.**

```
On Boss Died
  -> ScreenFx: Shockwave at Boss.position, strength 1.0
  -> ScreenFx: Fade to black over 1.5 s
  -> change scene to Credits
```

The scene change runs when the fade has landed, because the fade row waits.

---

## The post stack

The four verbs above all live on ONE rectangle and one shader, which is what makes them cheap. The
post stack is the other half: a **named list** of effects, each with its own full-screen rectangle
and its own shader, drawn in the order the list holds them.

**One row is the whole thing.** `Pulse Post Effect  glitch  0.8  0.25` needs no setup: if the stack
does not hold a glitch it borrows one, flashes it, and gives it back. That is the jam form, and it is
the row to reach for first.

**Fourteen effects ship with the pack**, each one shader file beside the script:

| Word | What it looks like | Its own dials |
|---|---|---|
| `vignette` | The corners go dark, so the middle is where the eye goes. | `vignette_color`, `softness` |
| `film grain` | A fine moving speckle, the way film stock looks. | `grain_size`, `grain_speed` |
| `scanlines` | Dark horizontal lines, the way a tube television drew one. | `line_count`, `roll_speed` |
| `pixelate` | The picture resampled into big square blocks. | `pixel_size` |
| `colour grade` | Every colour looked up in an image and replaced. | `grade_table`, `lut_size` |
| `dither` | A few levels per channel, an ordered pattern deciding the rounding. | `levels`, `dot_size` |
| `fisheye` | The picture bulges out of the middle, or pinches into it. | `bulge`, `zoom` |
| `glitch` | Bands jump sideways and the colour channels come apart. | `band_height`, `jump`, `colour_split`, `glitch_speed` |
| `letterbox` | Solid bars close in from the top and the bottom. | `bar_depth`, `bar_colour`, `feather` |
| `bloom` | The bright parts spill light into what is around them. | `threshold`, `spread` |
| `saturate` | The colours get stronger, the way a win should feel. | - |
| `desaturate` | The colours drain away, the way danger should feel. | - |
| `ghosting` | The picture from a moment ago stays and fades while the new one shows through. | `linger`, `echo_gap` |
| `double vision` | Everything is drawn twice, and the two copies drift slowly. | `apart`, `drift_speed`, `phase` |

Every one also has `strength`, which is the dial the rows turn: 0 hands the screen back untouched, 1
is the whole effect.

**Order is the look.** The first entry is applied to the screen first and the last one has the last
word. A colour grade UNDER a vignette grades the game; the same grade OVER it grades the vignette
too. **Move Post Effect Before** is how you say which.

**Names.** Add an effect without a name and it is called after itself, which is what one of each
wants. Give it a name (`Add Post Effect  vignette  danger  0.0`) when you want two of the same
effect, or when a later row should be able to find this one without knowing what it is.

**What it costs.** Every effect that is on works on every pixel of the screen, every frame, and most of
them need a copy of the whole screen first. The stack takes as few copies as it can. `vignette`,
`letterbox` and `scanlines` need none: they are laid over the picture. `saturate`, `desaturate`,
`colour grade`, `dither`, `film grain` and the two colour-vision effects share one copy and one pass
when they follow each other in the stack, up to eight of them. The shader for that pass, and the
one of the layer itself, are built while the layer loads, so a second effect or the first shockwave starts
without a stutter. Every other effect builds its own when it is added: add it at strength 0 behind a
loading screen and it is ready when the strength goes up. `bloom`, `pixelate`, `fisheye`,
`glitch`, `ghosting` and `double vision` take one each, and part the ones on either side of them. Two
or three effects is a look; all fourteen is a bill, and the frame rate will say so. **Post Effect
Count** reads how many are on right now.

**It costs nothing at rest.** An entry whose strength is 0 is not drawn at all, exactly like the first
four effects.

**The shader files work without the pack too.** Each `post_<effect>.gdshader` can be worn by a
full-screen ColorRect of your own, with a BackBufferCopy before it. Vignette, letterbox and scanlines
need no BackBufferCopy. `post_shared.gdshader` is the one the stack uses for several at once, and is
no use by itself. Change one of these files and the stack draws your version, on a pass of its own.

**Where the stack draws.** The whole stack lives on the `ScreenFx` CanvasLayer, so anything on a
layer above it is untouched by every effect at once. **Draw Post Effects Below** and **Draw Post
Effects Above** take a CanvasLayer and put the stack on the right side of it: below keeps a health
bar sharp while the game behind it is graded, above puts the letterbox over everything. The Doctor
says so as a quiet note when a scene has an interface layer and no row has settled the question.

---

## Looks - a whole screen as one file

A **look** is the post stack written down: which effects, in which order, how far each one goes, and
what its own dials are set to. It is a `ScreenLookResource` - an ordinary Godot resource file - and its
`look_name` is what the look answers to: **Look Is** and **Current Look** compare it, so two files holding
the same name are the same look to them.

**Nothing here is a preset.** There is no dropdown of house styles. The one file that comes with the pack is
`clean.tres`, which holds no rows at all - the screen as the game drew it. The Retro 3D pack brings one more,
with dither for the look of the first 3D consoles. Every other look in your project is one you made.

**How a look is authored:**

1. Build it live. Add effects with rows until the screen is right.
2. **Save Look**, once, with a path and a name. An effect that is fading is saved at the strength it is
   going to, and one that is only there for a pulse is left out.
3. From then on, **Use Look** wears it and **Blend To Look** walks to it.

Edit it afterwards in the Inspector like any other resource, rename it, put it in version control,
send the file to somebody else. It is yours.

**Blend To Look crosses rather than cuts.** Effects both looks hold walk from one strength to the
other, effects only the old look had fade out and go, and effects only the new look has fade in from
nothing.

**A settings screen of looks** needs no seam of its own: point a Game Settings choice at a folder of
`.tres` files, and the row that applies the choice is `Use Look` with the chosen file. **Current
Look** reads back the name of the one on the screen, which is what a settings screen shows as the
current value, and **Look Is** is the condition for a rule that should only run under one of them.

---

## Colour vision and reduced flashing

**See As** is the designer's row. Turn it on, walk the level, and the health bar that vanishes into
the background is the bug you came to find. It simulates protanopia, deuteranopia or tritanopia;
`normal` takes it off again. The matrices are the usual published approximation of a thing that
varies between people, so it is a check rather than a certificate.

**Correct Colours For** is the player's row, and it belongs behind a settings choice rather than on
by default. It puts each colour through that same simulation, works out what would be lost, and
pushes that difference into the channels the viewer can still tell apart. The picture stops being
accurate and starts being readable, which is the trade the setting is making.

Both are ordinary stack entries under reserved names, so a look records them, Clear Look takes them
away, and Move Post Effect Before can put the correction last where it usually belongs.

**Reduced flashing is already a project-wide setting**, so this pack does not add a second one. The
built-in **Set No Flashing** action and **No Flashing** condition write and read the one answer the
whole project shares, and the post stack obeys it: every strength it is asked for is held under a
ceiling, and every walk it is asked for is held over a floor. A player who asked for no flashing
still gets the rows - the pulse pulses and the look lands - and nothing the stack draws can strobe.
The built-in **Set Effect Strength** dial scales every post strength too, so a player who turns
effects down turns these down with them.

---

## Blur, smear and invert

Five rows flash an effect on the layer's own shader and let it go. Each counts game seconds, or real seconds when asked. Effect strength scales all of them.

| Row | A use |
| --- | --- |
| **Pulse Blur** (`pulse_blur(amount, seconds, real_time)`) | A knock to the head: `pulse_blur(3.0, 0.4)`. |
| **Pulse Directional Blur** (`pulse_directional_blur(amount, angle, seconds, real_time)`) | A dash to the side: `pulse_directional_blur(16.0, 0.0, 0.2)`. |
| **Pulse Motion Blur** (`pulse_motion_blur(amount, longest, seconds, real_time)`) | A boost or a whip pan, smeared the way the camera moves: `pulse_motion_blur(1.0, 32.0, 1.0)`. |
| **Pulse Radial Blur** (`pulse_radial_blur(amount, from, seconds, real_time)`) | A shockwave you feel, rushing out from the boss: `pulse_radial_blur(0.1, boss, 0.3)`. |
| **Pulse Invert** (`pulse_invert(amount, seconds, real_time)`) | The one hit that matters. With no flashing on the colours never flip: the screen dims slowly, at most half way. |

A Juice Player's Pulse card plays the same five, and Ghosting and Double vision, and its Stop ends them. A layer that leaves the scene ends its own pulses, and keeps what Set Screen Effect turned on.

## Grayscale: the whole screen, or a circle of it

Grayscale puts the colour out of the screen. It is the shipped Desaturate effect of the post stack under its own name (`grayscale`), so the effect-strength dial scales it and, while no flashing is on, its amount is held under the ceiling and its times over the floor. Use the Grayscale behaviour to grey one object; use this to grey the screen.

- **Grayscale** (`grayscale(amount, seconds, fade_in, fade_out, stay)`): the colour drains over Fade in, stays grey, and comes back over Fade out, all of it lasting Seconds. With **stay** on it stays grey until told, for a death or a flashback. An amount of 0 puts the colour back.
- **Grayscale From Point** (`grayscale_from(point, reach, seconds, amount, softness, colour_inside, fade_out, stay, in_screen)`): a circle of grey grows from a world point (a screen place, 0 to 1 across and down, with `in_screen`) to Reach pixels over Seconds, then fades away, or stays. **Colour inside** turns it round: a circle of colour opens in a grey world.
- **Clear Grayscale** (`clear_grayscale(seconds)`): brings the colour back and takes the entry away. Nothing happens when the screen is not grey.

A Juice Player's Grayscale card calls these, and its Stop brings the colour back. Which of the two Grayscale tools to use: the Grayscale behaviour changes one object's own picture; Screen FX Grayscale changes what the whole screen shows, whatever is under it, over a 2D or a 3D view.


## Put an effect on some objects only

Everything above changes the whole screen. To blur only the far mountains, or grey out only the enemies, use
Godot's own **CanvasGroup**: a node that draws everything under it as one picture. Four ready-made materials for it
come with this pack. No `ScreenFx` layer is needed, only the files: a project without the pack gets them with
**Menu > Sheet > Behaviour library…**, **Screen FX**, **Add to project**.

1. Add a `CanvasGroup` to the scene and drag the 2D objects under it.
2. In the Inspector open **CanvasItem > Material**, press the folder button beside **Material** (Quick Load) and type
   `group`.
3. Choose one. It shows at once, in the editor too.
4. To change a dial in the Inspector, first open the arrow beside the Material and choose **Make Unique**. Otherwise
   the pack's own file changes, and with it every group that uses it.

![Godot's editor with a night scene: under the CanvasGroup FarAway stand the moon, the mountains, the hills and the trees, its Material is group_blur.tres, and they are out of focus while the player and the ground stay sharp](../images/group-effect-scene-tree.png)

| Material | What it does | Its own dials |
|---|---|---|
| `group_blur.tres` | Out of focus. | `blur_size` |
| `group_pixelate.tres` | Big square blocks. | `pixel_size` |
| `group_desaturate.tres` | The colour drains out. | - |
| `group_dither.tres` | A few colours and a pattern of dots. | `levels`, `dot_size` |

Each also has `strength`: 0 leaves the group as it is, 1 is the whole effect. Sizes count screen pixels.

**Turn it from a sheet** with the effect rows. Type `strength` in the picker and they are at the top, under
**Effects in this scene**:

```
On Ready
  -> FarAway: Set effect.strength to 0

On Boss Appears
  -> FarAway: Fade effect.strength to 1 over 0.5 s
```

The On Ready row is needed: the material starts at 1, and Godot keeps the last value when a level starts again.

```gdscript
func _ready() -> void:
	$FarAway.material.set_shader_parameter(&"strength", 0.0)


func _on_boss_appears() -> void:
	create_tween().tween_method(func(v): $FarAway.material.set_shader_parameter(&"strength", v), 0.0, 1.0, 0.5)
```

**Or pulse it with a Juice Player:** a **Shader Value** card with the CanvasGroup as its Node, `strength` as its Value
and 1 as To. Keep the On Ready row above, so there is something to pulse.

- **Two groups with the same material file change together.** For one alone use **Make Unique**, or put **Make The Effect
  This Node's Own** in On Ready. The Shader Value card does that by itself while Only This Object is on.
- **A blur of more than 10 is cut off at the edge** until the CanvasGroup's **Fit Margin** and **Clear Margin** are at
  least as big as `blur_size`. For `pixel_size` half of it is enough.
- **An object with another Z Index is not in the picture.** Leave Z Index alone under the group.
- **Y Sort Enabled on the CanvasGroup itself turns the effect off.** Put a `Node2D` with Y Sort under the group and the
  objects under that.
- **In the Compatibility renderer** Godot keeps only four steps of see-through in any CanvasGroup, so a soft glow shows
  rings. **Project Settings > Rendering > Viewport > Transparent Background** gives it all of them. Where the game draws
  nothing the window is then black, so give the level a background.

---

## Keep an effect on until the player turns it off

**Set Screen Effect** (`set_screen_effect(effect, on, strength, angle)`) turns one effect on and leaves it on. **Screen Effect Is On** asks whether it is.

| Word | What a strength of 1 is | Most it goes to |
| --- | --- | --- |
| `chromatic` | 0.6, as a Chromatic Pulse | 1.0 |
| `directional blur` | a smear of 12 pixels, at `angle` degrees | no limit |
| `motion blur` | the camera's whole move in a frame, smeared at most 24 pixels | no limit |
| `radial blur` | 0.08 of the way to the middle of the screen | 1.0 |
| `invert` | every colour flipped | 1.0 |

`strength` is 1 when the row says nothing, 0.5 is half and 2 is twice. `angle` is 30 and only directional blur reads it.

An options menu with a CheckButton for motion blur is one event on its `toggled` signal:

```
On Toggled (toggled_on)
  -> ScreenFx: Set Screen Effect "motion blur", toggled_on
```

In GDScript:

```gdscript
func _on_motion_blur_button_toggled(toggled_on: bool) -> void:
	$ScreenFx.set_screen_effect("motion blur", toggled_on)
```

- A kept effect costs graphics card time in every frame while it is on. With all of them off the layer draws nothing again.
- A pulse of a kept effect (from a row or a Juice Player card) rises from the kept amount and comes back to it. Stopping the card does the same.
- Clear Screen Effects turns kept effects off too.
- The effect-strength dial scales a kept effect. With no flashing on, a kept invert is a half dim that fades in and out. Both choices are read when the effect is written, as with Add Post Effect: after changing one in an options menu, run Set Screen Effect again for the effects that are on.
- The layer does not remember the choice between scenes or between runs. Save the checkbox's value with your other settings and run the row when the level starts, or make the layer an autoload. A copy of the layer made while an effect is on has it on too.

## ACE reference

All rows carry an **On node** parameter (default `$ScreenFx`), so a project with a layer per viewport
picks which one it means.

### Actions

| Row | Parameters | What it does |
|---|---|---|
| **Shockwave** | `at` (Vector2, world point), `strength` (float, default `1.0`) | Sends a ring out from that point, travelling and fading over `ring_seconds`. |
| **Fade To** | `colour` (Color, default black), `seconds` (float, default `1.0`) | Fades the whole screen to the colour, and WAITS for it to land. |
| **Fade Back** | `colour` (Color, default black), `seconds` (float, default `1.0`) | Starts fully at the colour and fades back to the game, and waits. |
| **Blur** | `amount` (float, default `2.0`), `seconds` (float, default `0.3`) | Blurs the screen over a time. 0 is sharp again. |
| **Chromatic Pulse** | `strength` (float, default `0.6`), `seconds` (float, default `0.35`) | Pulls the colour channels apart and lets them snap back. |
| **Set Screen Effect** | `effect` (one of five words, default `motion blur`), `on` (default on), `strength` (float, default `1.0`), `angle` (float, default `30.0`) | Keeps an effect on, or turns it off again. |
| **Grayscale** | `amount` (`1.0`), `seconds` (`1.0`), `fade_in` (`0.2`), `fade_out` (`0.4`), `stay` (off) | Puts the colour out of the whole screen and brings it back; with stay it holds until Clear Grayscale. Search words: grey, gray, black and white, monochrome, desaturate. |
| **Grayscale From Point** | `point`, `reach` (`800` px), `seconds` (`1.0`), `amount`, `softness` (`0.2`), `colour_inside`, `fade_out`, `stay`, `in_screen` | A circle of grey grows from a point. |
| **Clear Grayscale** | `seconds` (`0.4`) | Brings the colour back after either Grayscale row. |
| **Clear Screen Effects** | none | Ends every effect at once, the kept ones too. |
| **Set Ring Seconds** | `value` (float) | How long a ring takes to cross. |
| **Add Post Effect** | `effect` (one of the fourteen words), `called` (String, default empty), `strength` (float, default `0.6`) | Adds one effect to the top of the post stack and turns it on. An empty name calls it after its effect. |
| **Pulse Post Effect** | `effect`, `strength` (float, default `0.6`), `seconds` (float, default `0.35`) | Turns an effect up and lets it fall back in one row, borrowing an entry and giving it back if the stack did not hold one. |
| **Remove Post Effect** | `called` (String) | Takes one entry off the stack and frees its rectangle, so it stops costing anything. |
| **Enable Post Effect** | `called` (String) | Turns one entry back on at the strength it already holds. |
| **Disable Post Effect** | `called` (String) | Turns one entry off without forgetting how far up it was. |
| **Set Post Strength** | `called` (String), `strength` (float, default `1.0`) | Sets how far one entry goes, at once. |
| **Set Post Dial** | `called` (String), `dial` (String), `value` (any) | Sets one of that effect's OWN dials - the vignette's colour, the letterbox's depth, the colour grade's lookup image. The careful control, one dropdown deeper than strength. |
| **Fade Post Strength** | `called`, `to` (float), `seconds` (float, default `0.5`), `then_back_seconds` (float, default `0.0`) | Walks one entry's strength to a value over a time, and back again afterwards if a second time is given. |
| **Move Post Effect Before** | `called` (String), `before` (String, empty for last) | Moves one entry so it is drawn before another, which is what decides whose look wins. |
| **Keep Sharp** | `box` (Control), `on` (bool, default on) | Leaves one part of the interface out of Ghosting, up to 8 at once, and follows it as it moves. |
| **Draw Post Effects Below** | `other` (CanvasLayer) | Draws the whole post stack under that layer, so the interface on it stays sharp. |
| **Draw Post Effects Above** | `other` (CanvasLayer) | Draws the whole post stack over that layer, so the interface is graded along with the game. |
| **See As** | `vision` (normal / protanopia / deuteranopia / tritanopia) | Redraws the screen the way a player with that kind of colour blindness sees it. Normal takes it off. |
| **Correct Colours For** | `vision` (normal / protanopia / deuteranopia / tritanopia) | Redraws the screen so colours that would land on top of each other can be told apart. Normal takes it off. |
| **Save Look** | `path` (file path), `called` (String) | Writes the live stack out as a look file: every entry, in order, with its strength and its own dials. A fade is saved where it is going, and a pulse is left out. |
| **Use Look** | `look` (ScreenLookResource) | Wears a look at once: the stack becomes exactly what the look says, in its order. |
| **Blend To Look** | `look` (ScreenLookResource), `seconds` (float, default `1.0`) | Walks from the look on the screen to another one, crossing rather than cutting. Awaited. |
| **Clear Look** | none | Takes every effect off the stack and puts the screen back the way the game drew it. |

### Conditions

| Row | What it answers |
|---|---|
| **Screen Effect Is Running** | True while any effect is running - a fade held on, a blur, a ring still travelling. |
| **Screen Effect Is On** | True while Set Screen Effect keeps that effect on. A pulse that is passing does not count. |
| **Post Effect Is On** | True while that entry is on the stack, enabled and actually drawing something. |
| **Look Is** | True while that look is the one on the screen, compared by the look's own name. |

### Expressions

| Row | What it reads |
|---|---|
| **Ring Seconds** | How long a shockwave takes to cross the screen. |
| **Post Strength** | How far one entry currently goes, 0 to 1, after the accessibility dials have had their say. |
| **Post Dial** | What one of that effect's own dials holds - the other half of Set Post Dial, for a row that nudges a value rather than naming one. Takes `called` and `dial`. |
| **Post Effect Count** | How many post effects are drawing right now - the number to look at when the frame rate has gone. |
| **Current Look** | The name of the look on the screen, or empty when the stack was built row by row. |
| **Post Effect Words** | Every effect word the stack knows, so a settings screen can list them without a second copy. |

### The shader's own dials

| Dial | Type | Starts at | What it is |
|---|---|---|---|
| `blur` | 0 to 6 | `0.0` | How far the blur reaches. |
| `fade_color` | colour | black | The colour the screen fades towards. |
| `fade_amount` | 0 to 1 | `0.0` | How far it has faded. |
| `shock_center` | vector | `(0.5, 0.5)` | Where the ring started, in screen coordinates. |
| `shock_radius` | 0 to 2 | `0.0` | How far the ring has travelled. |
| `shock_strength` | 0 to 1 | `0.0` | How hard the ring pushes. |
| `chromatic` | 0 to 1 | `0.0` | How far the colour channels are pulled apart. |

---

## Reading it from expressions

The ƒx **Expressions** panel lists this pack's settings and readings under the object's own name
once the pack is attached, and they insert as `$ScreenFx.` chains.

`$ScreenFx.ring_seconds` is there where a timer should match the ring.
`$ScreenFx.screen_effect_is_running()` is a yes/no reading, which the panel does not list: pick it
as a condition in the picker, or type it by hand. It suits a rule that should hold off while a
transition is in flight.

---

## Use cases

Each example targets the `ScreenFx` layer.

### 1. Scene transition, both halves

```
On Exit Reached
  -> ScreenFx: Fade to black over 0.6 s
  -> change scene to NextLevel
  -> ScreenFx: Fade back from black over 0.6 s
```

Every row after a fade runs when that fade has landed, which is why this reads top to bottom.

### 2. Boss death

```
On Boss Died
  -> ScreenFx: Shockwave at Boss.position, strength 1.0
  -> ScreenFx: Fade to white over 2.0 s
  -> change scene to Credits
```

### 3. Explosion ring

```
On Barrel Exploded
  -> ScreenFx: Shockwave at Barrel.position, strength 0.8
```

The world point is the whole argument; the ring lands on the barrel.

### 4. Ring strength from distance

```
On Explosion
  -> ScreenFx: Shockwave at Blast.position, strength clampf(1.0 - Player.position.distance_to(Blast.position) / 600.0, 0, 1)
```

A blast far away barely moves the screen, which is what makes a near one feel near.

### 5. Pause blur

```
On Pause Pressed
  -> ScreenFx: Blur to 3 over 0.2 s
On Pause Closed
  -> ScreenFx: Blur to 0 over 0.2 s
```

### 6. Knocked out

```
On Player Died
  -> ScreenFx: Blur to 5 over 1.2 s
  -> ScreenFx: Fade to Color(0.2, 0, 0) over 1.5 s
  -> show game over screen
```

### 7. Big hit landed

```
On Heavy Attack Connected
  -> ScreenFx: Chromatic pulse at 0.7
```

### 8. Chained hits, escalating

```
On Combo Increased  -> count
  -> ScreenFx: Chromatic pulse at clampf(count / 10.0, 0.2, 1.0)
```

### 9. Low health vignette

```
On Health Changed
  Condition: Player.hp / Player.max_hp  <  0.25
    -> ScreenFx: Fade to Color(0.5, 0, 0, 0.35) over 0.4 s
  Else
    -> ScreenFx: Fade to Color(0.5, 0, 0, 0.0) over 0.4 s
```

The fade colour's own alpha limits how far the fade can go, so a red wash can hold at a quarter.

### 10. Underwater blur

```
On Entered Water
  -> ScreenFx: Blur to 1.5 over 0.5 s
On Left Water
  -> ScreenFx: Blur to 0 over 0.5 s
```

### 11. Cutscene punctuation

```
On Beat Ended
  -> ScreenFx: Fade to white over 0.4 s
  -> set up next beat
  -> ScreenFx: Fade back from white over 0.4 s
```

### 12. Do not start a transition inside a transition

```
On Exit Reached
  Condition: NOT ScreenFx: Screen Effect Is Running
    -> ScreenFx: Fade to black over 0.6 s
    -> change scene to NextLevel
```

### 13. Panic button when a menu closes

```
On Menu Closed
  -> ScreenFx: Clear Screen Effects
```

### 14. A faster ring for a small game

```
On Ready
  -> ScreenFx: Set Ring Seconds  0.3
```

### 15. Landing impact from the player's own feet

```
On Landed From Height  -> fall_distance
  Condition: fall_distance  >  200
    -> ScreenFx: Shockwave at Player.position, strength 0.5
```

### 16. A hit that costs one row

```
On Player Hurt
  -> ScreenFx: Pulse glitch at 0.7 for 0.2 s
```

Nothing was added, nothing has to be cleaned up, and the screen is exactly as it was afterwards.

### 17. A vignette that deepens as health falls

```
On Ready
  -> ScreenFx: Add vignette at 0.0
On process
  -> ScreenFx: Set vignette strength to (1 - Player.health / 100) * 0.7
```

### 18. Keep the interface out of it

```
On Ready
  -> ScreenFx: Draw post effects below Hud
```

One row, and every effect for the rest of the game leaves the health bar alone.

### 19. Cutscene bars

```
On Cutscene Started
  -> ScreenFx: Add letterbox at 0.0
  -> ScreenFx: Fade letterbox to 1.0 over 0.6 s
On Cutscene Ended
  -> ScreenFx: Fade letterbox to 0.0 over 0.6 s
  -> ScreenFx: Remove post effect letterbox
```

### 20. An old-machine look, saved once

```
On Debug Key Pressed
  -> ScreenFx: Add scanlines at 0.4
  -> ScreenFx: Add dither at 0.6
  -> ScreenFx: Add film grain at 0.2
  -> ScreenFx: Save the look as res://looks/old_machine.tres
```

Run it once while you tune the numbers, then delete the event and use the file. Save to `res://` to
author a look you keep in the project and share; save to `user://` when a running game is writing a
look for one player.

### 21. Wearing that look on start

A look field takes the RESOURCE, not a path, so what goes in the slot is the line that loads one.
Press **Browse…** beside the field and pick the file - it writes the line for you:

```
On Ready
  -> ScreenFx: Use the look preload("res://looks/old_machine.tres")
```

`preload` for a file in your project; `load("user://...")` for one only the player's machine has.

### 22. Crossing between two looks at nightfall

```
On Night Fell
  -> ScreenFx: Blend to the look preload("res://looks/night.tres") over 4.0 s
On Day Broke
  -> ScreenFx: Blend to the look preload("res://looks/day.tres") over 4.0 s
```

### 23. Underwater, held for as long as it lasts

```
On Entered Water
  -> ScreenFx: Add fisheye at 0.5
  -> ScreenFx: Add colour grade at 0.8
On Left Water
  -> ScreenFx: Remove post effect fisheye
  -> ScreenFx: Remove post effect colour grade
```

### 24. The grade goes under the vignette, not over it

```
On Ready
  -> ScreenFx: Add vignette at 0.4
  -> ScreenFx: Add colour grade at 1.0
  -> ScreenFx: Draw colour grade before vignette
```

### 25. A dying machine

```
On Reactor Failing
  -> ScreenFx: Add glitch at 0.0
  -> ScreenFx: Fade glitch to 0.9 over 8.0 s
```

### 26. Pausing without a second overlay

```
On Menu Opened
  -> ScreenFx: Add pixelate at 0.5
On Menu Closed
  -> ScreenFx: Remove post effect pixelate
```

### 27. Checking your own colours while you build

```
On Key F9 Pressed
  -> ScreenFx: See as deuteranopia
On Key F10 Pressed
  -> ScreenFx: See as normal
```

### 28. The player's own colour setting

```
On Colour Setting Changed  -> choice
  -> ScreenFx: Correct colours for  choice
```

### 29. Do not stack a second one on top

```
On Big Hit
  Condition: NOT ScreenFx: vignette is on
    -> ScreenFx: Pulse vignette at 0.8 for 0.3 s
```

### 30. Watch what the stack is costing

```
Every 1.0 seconds
  Condition: ScreenFx: Post Effect Count  >  4
    -> print "the post stack is drawing " & ScreenFx.Post Effect Count & " effects"
```

### Other use cases

**Photo finish.** A race won fades to white over two frames and back over half a second, so the
winning moment is punctuated rather than narrated.

**Rhythm game downbeat.** A very small chromatic pulse on every bar keeps the screen breathing with
the music without ever getting in the way.

**Teleport arrival.** A ring centred on the destination the frame the player appears, so the arrival
has weight.

**Dream sequences.** A held blur at about 1 for the length of the sequence, cleared on waking, reads
as memory without a filter over the art.

**Loading covers.** Fade to black, load, fade back - and because both halves wait, the load never
shows a half-faded frame.

---

## Tips and common mistakes

- **Put the layer where a layer belongs.** Adding the pack drops it under the object you picked. A
  full-screen effect usually wants to be at the root of the scene, or in an autoload scene if it
  should survive scene changes.
- **Fade To waits, and that is the feature.** If you do not want to wait, do not use Fade - set
  `effect.fade_amount` from a dial row instead.
- **Fade Back starts fully faded.** It sets the fade to 1 and walks it down, so calling it on a clear
  screen will flash the colour first. Use it as the second half of a transition.
- **Blur holds.** Nothing turns it off but a row. That is deliberate, because underwater is a state.
- **The ring is in world coordinates.** Pass `SomeNode.position`, not a screen position. The camera
  transform is applied for you.
- **The rectangle hides itself, so do not hide it yourself.** Setting `visible` by hand fights the
  pack's own switch and will surprise you the next time an effect starts.
- **One layer is usually enough.** Every effect shares the rectangle, so there is no reason for a
  second unless you have a second viewport.
- **To change what the effects look like, make the scene yours.** The layer is an instance of
  `screen_fx.tscn`, which lives in the pack and belongs to the pack. Right-click the node and turn on
  **Editable Children** to change one project's layer, or copy `screen_fx.gdshader` into your own
  folder and point a new material at it if you want a shader an update cannot touch. This is the one
  place the effect packs differ: the five that go under a node copy their shader into `res://effects/`
  for you, because there is no scene of theirs to own it.
- **A blur above about 4 shows the mip levels.** That is the technique, not a bug; keep it low for
  realism and high for dreams.
- **A post effect reads the whole screen.** One is cheap, three is a look, nine is a bill. Post
  Effect Count is the number to check when the frame rate has gone.
- **Say which side of the interface the stack draws on, once.** Otherwise it is decided by two layer
  numbers that were picked for other reasons, and you find out when your health bar goes dark.
- **Order decides the look.** Two entries in the other order are a different picture. Move Post
  Effect Before is how you say which, and the row reads as the sentence it is.
- **A pulse gives back what it borrowed.** It is safe to fire from a rule that runs often, because it
  leaves the stack exactly as it found it - unless you asked for zero seconds, which is a set. A row that
  sets the strength of the same effect ends the pulse, and a dial a row sets in the middle of one stays set
  when the effect was already on.
- **A look is your file, not a preset.** Nothing here ships a named style. Build one live, save it,
  and it belongs to your project like any other resource. The only one that comes with the pack is
  the empty Clean.
- **A colour grade needs its table before it does anything.** With no image assigned, `lut_size`
  rests at 0 and the effect hands the screen back untouched however far up its strength is. That is
  deliberate: mapping every pixel through a blank image would paint the screen white. Two Set Post
  Dial rows are the whole setup: `grade_table` to your lookup image, `lut_size` to the number of
  levels it holds.
- **A held Blur costs more than the other effects of its rectangle.** While something blurs, Godot makes softer copies
  of the whole screen in every frame. Put it back to 0 when the pause menu closes.
- **Reduced flashing is not this pack's setting.** Use the built-in Set No Flashing row; the stack
  reads it and holds every amplitude and every rate under it for you.
