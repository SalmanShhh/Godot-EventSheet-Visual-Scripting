# Juice - Screenshake, Recoil, Head Bob, Zoom, Squash, Slowmo and Hitstop in One Behavior

Juice is a Godot EventSheets behavior pack that adds game feel to a scene without a line of tween code. You attach a `JuiceBehavior` to a node - a sprite, the player, a UI panel, anything drawn on screen - and that node gains a toolbox of camera and squash effects you fire straight from event rows. The host must be a `CanvasItem` (that means a `Node2D` like a sprite, or a `Control` like a UI panel). Camera effects (Shake, Zoom) find the active `Camera2D` on their own, so Shake and Zoom "just work" from wherever you place the behavior with no path to wire. Squash effects animate the node the behavior is attached to. Slowmo and Hitstop drive `Engine.time_scale` globally. Every effect is fire-and-forget and, where it has a lifetime, ends by emitting an "On X Finished" trigger so you can chain the next beat.

---

## Table of Contents

1. [Where this pack shines](#where-this-pack-shines)
2. [Core concepts](#core-concepts)
3. [Setup](#setup)
4. [Moments - a whole beat in one row](#moments---a-whole-beat-in-one-row)
5. [The Juice Player - the list an object carries](#the-juice-player---the-list-an-object-carries)
6. [The sixty cards, one small resource each](#the-sixty-cards-one-small-resource-each)
7. [Channels - a shake heard by everything listening](#channels---a-shake-heard-by-everything-listening)
8. [ACE reference](#ace-reference)
9. [Reading it from expressions](#reading-it-from-expressions)
10. [Use cases](#use-cases)
11. [Tips and common mistakes](#tips-and-common-mistakes)

---

## Where this pack shines

- **Impact feedback on every hit.** Fire Shake with a small strength each time a bullet lands or an enemy takes damage; the trauma stacks and decays on its own so a burst of hits reads as a rising, settling rumble.
- **Platformer jump and land.** Spring Squash the character tall as it leaves the ground and squash it wide the frame it touches down, so a plain jump gains weight.
- **Finisher slow motion.** Slowmo the whole game to a crawl for a beat on a killing blow or a perfect dodge, then let it ease back to normal on its own.
- **Punchy melee hits.** Hitstop the game for a few frames the instant a sword connects, the brief freeze that makes a blow feel like it landed.
- **Cinematic zoom-ins.** Zoom By Percent to punch the camera in on a special move or a dramatic line, then zoom back out when it finishes.
- **Framing a spot.** Zoom To Position glides the camera so a boss door, a treasure, or a cutscene actor becomes the screen centre in one action.
- **Strategy and map zoom.** Zoom Toward Point keeps the world point under the cursor pinned as you zoom, the mouse-wheel-to-cursor feel players expect from a map view.
- **UI that feels alive.** Attach the behavior to a `Control` and Spring Squash a button when it is pressed or a panel when it pops open.
- **Explosions and screen kicks.** Scale Shake strength by distance to the blast so a nearby explosion rocks the camera and a far one barely nudges it.
- **Chained beats.** React to On Hitstop Finished or On Slowmo Finished to sequence a hit-pause into a slow-motion follow-through without a timer.
- **Split-screen and custom rigs.** Use Camera pins the effects to one specific `Camera2D` when the auto-found camera is not the one you want.
- **HUD rumble readouts.** Read the Trauma expression to drive a controller-rumble strength or a shaking HUD element that matches the camera.

---

## Core concepts

The pack is small. Learn these ideas and every ACE falls into place.

**The node is where you attach, the camera is found for you.** You drop a `JuiceBehavior` on a node and place all its ACEs on that node. Shake and the three Zoom actions do not care which node holds the behavior: they act on the active `Camera2D` (`get_viewport().get_camera_2d()`), found automatically. So you can put Juice on your player and still shake the camera. The squash actions are the exception: they scale the host node itself, so put the behavior on the thing you want to pop.

**Screenshake is trauma-based and additive.** Shake does not set a shake amount, it adds `strength` (0 to 1) to a hidden trauma value that then decays every second. The camera offset and roll are driven from trauma squared, so the shake ramps in perceptually and eases out as trauma bleeds off. Because it is additive on top of the camera's own offset and rotation, it composes with a follow camera instead of fighting it. Fire a little Shake on each hit and it stacks and settles by itself. When trauma reaches zero, On Shake Stopped fires.

**A shake for a length is the other kind of shake.** Shake For and Shake With Curve last exactly the seconds you give them, whatever Shake Decay says, and have a shape: Fade out goes down to nothing, Fade in rises from nothing, both swell and die away, neither holds the full amount and then stops, and a Curve is any shape you draw with Godot's own curve editor. The shape is applied to the amount before the camera squares it, so the shake still ramps in perceptually. A timed shake adds to the trauma and to other timed shakes and never passes the top of 1; only the trauma decays. Stop Shake ends both kinds and fires On Shake Stopped once, and On Shake Stopped fires when the last shake of either kind has ended. The accessibility dial and a play's strength scale the amount, never the time. A Juice node freed in the middle of a shake hands the camera back exactly where it was.

**The Inspector knobs are the feel.** You tune how the effects look in the Inspector, not in the event rows. `max_offset`, `max_roll_degrees`, `shake_decay` and `shake_frequency` shape the shake; `min_zoom` and `max_zoom` clamp every zoom; the `slowmo_fade_*` knobs and the `squash_stiffness` / `squash_damping` knobs shape slowmo ramps and the spring bounce. The action rows carry only the "what and how much" - the "how it feels" lives on the node.

**Zoom comes in three flavors.** All three read a `percent` where 100 means no change, 150 means zoom in to 1.5x, and 50 means zoom out to half, and all three clamp the result to `min_zoom` / `max_zoom`. Zoom By Percent just changes the zoom. Zoom To Position also glides the camera so a world point ends up centred. Zoom Toward Point keeps a world point pinned under the same screen spot as it zooms (the cursor-anchored feel). Each ends with On Zoom Finished.

**Squash and stretch is volume-preserving, in two flavors.** Both take a `stretch`: positive stretches the host tall (a jump), negative squashes it wide (a landing), and the other axis compensates so the shape keeps its volume. Squash & Stretch uses a tween that springs back elastically over a `duration` you pass. Spring Squash uses a real spring driven by the `squash_stiffness` and `squash_damping` knobs, so it is bouncier and more organic and takes no duration - it settles on its own. Both end with On Squash Finished. On a `Control`, the pivot is centred for you so the pop reads from the middle.

**Slowmo ramps in, holds, then ramps out.** Slowmo eases `Engine.time_scale` down to your `target_scale`, holds it for `hold_duration`, then eases it back to 1.0. The ramp lengths and curves are Inspector knobs (`slowmo_fade_in_secs`, the trans/ease enums, and so on), separate from the hold. The `duration_clock` you pass picks whether the hold is measured in `realtime` (unaffected by the slowdown) or `gametime` (scaled). It emits On Slowmo Finished when it returns to normal. Clear Slowmo cancels it and snaps back to 1.0.

**Hitstop is a hard, brief freeze.** Hitstop slams `Engine.time_scale` to `freeze_scale` (0 is a full stop) for `freeze_duration`, then restores whatever the time scale was before. It runs on a realtime timer, so it un-freezes even at a full stop; it ignores a repeat call while already frozen; and it pauses any running Slowmo for the freeze so the two do not fight. It emits On Hitstop Finished. This is the tiny pause you feel on a connecting blow.

**Effects are fire-and-forget and announce when they end.** You never hold or await an effect. You fire it and, if you want to sequence the next beat, react to its finished trigger: On Shake Stopped, On Zoom Finished, On Squash Finished, On Slowmo Finished, On Hitstop Finished. That is how you chain a hitstop into a slowmo, or a zoom-in into a zoom-out.

---

## Setup

**1. Attach the behavior.** Add a `JuiceBehavior` as a child of the node you want to affect. Put it on the player (or any node) for camera Shake and Zoom; put it on the exact sprite or `Control` you want to pop for Squash. The host must be a `CanvasItem`, which every `Node2D` and every `Control` is. Camera effects need an active `Camera2D` somewhere in the scene.

**2. Tune the feel in the Inspector.** Select the behavior node and set the knobs (all have sensible defaults):

| Property | Default | What it does |
|---|---|---|
| `max_offset` | `(24, 16)` | Peak camera shake offset in pixels at full trauma. |
| `max_roll_degrees` | `3.0` | Peak camera roll (rotation) in degrees at full trauma. |
| `shake_decay` | `1.4` | Trauma lost per second - higher means shorter, snappier shakes. |
| `shake_frequency` | `25.0` | How fast the shake jitter scrolls. |
| `min_zoom` | `0.2` | Clamp: the most zoomed-out any zoom may go. |
| `max_zoom` | `5.0` | Clamp: the most zoomed-in any zoom may go. |
| `squash_stiffness` | `250.0` | Spring Squash stiffness - higher snaps back faster. |
| `squash_damping` | `0.6` | Spring Squash damping - lower is bouncier. |

**3. Fire an effect.** Here is a complete first setup - a shake on every hit, with a squash on the player when it lands:

```
On Player Damaged
  -> Player | JuiceBehavior: Shake  0.4

On Player Landed
  -> Player | JuiceBehavior: Spring Squash  -0.4
```

Shake adds trauma to the auto-found camera and it decays by itself; Spring Squash pops the player node wide and springs it back. No timers, no tweens, no cleanup.

---

## Moments - a whole beat in one row

A hit does not feel like a hit because of one effect. It feels like a hit because four things happen
at once: the camera kicks, time stops for a few frames, the colour splits, and the edges of the
screen darken. Writing those four rows out is easy. Writing them out again in the ten other places
something can be hit, and keeping all ten in step when the feel changes, is not.

A **moment** is that beat written down once, as a file. It is a list of steps - each step one word,
how much, and how long - and the **Moment** action plays it:

```
On Enemy Hit
  -> Enemy | JuiceBehavior: Moment  "impact"  1.0
```

The second parameter is the strength, and it scales every amount a player SEES. A glancing blow is
`Moment "impact" 0.4`; a critical is `Moment "impact" 1.5`. One file, one number, and every hit in
the game shares a feel you can retune in one place.

### The six starters

Six moment files ship beside this pack, in `res://eventsheet_addons/juice/`. They are not a house
style and nothing in the plugin depends on them: they are ordinary resources, and you are expected
to open them. Retune the numbers, duplicate one into a moment of your own, rename it, or delete the
ones your game has no use for.

| Moment | What it is | The steps it holds |
|---|---|---|
| `impact` | A hit that landed. | shake 0.45, hitstop 0.06 s, chromatic 0.55, vignette pulse 0.5 |
| `kill` | The same, bigger, with a ring and a beat of slow motion. | shake 0.7, hitstop 0.12 s, shockwave at the object, chromatic 0.7, vignette pulse 0.7, slowmo to 0.35 for 0.25 s |
| `triumph` | A win: the screen swells and brightens. | bloom pulse 0.8, saturate pulse 0.6, white flash 0.5 |
| `danger` | Held, not fired: the edges close in and the colour drains. | vignette held at 0.55 over 0.8 s, desaturate held at 0.7 over 1.2 s |
| `calm` | Everything back over a second - the other half of `danger`. | vignette, desaturate, bloom and saturate all walked to 0 over 1 s |
| `cut` | A single white frame and a snap zoom. | white flash for 0.06 s, zoom to 115% over 0.12 s |

`danger` and `calm` are a pair on purpose: one moment turns the pressure on and holds it there, and
the other takes it off. That is how a low-health state, a boss phase or a storm is authored - two
rows, no per-frame logic.

### The step words

A step is a dictionary with four keys: `verb`, `amount`, `effect` and `seconds`. These are the words
a `verb` may be, and what its `amount` means:

| Word | What it does | `amount` | `seconds` | `effect` |
|---|---|---|---|---|
| `shake` | Screenshake on the active camera. | trauma added, 0 to 1 | - | - |
| `hitstop` | The hit-pause: freezes time and lets go. | the freeze scale (0 is a full stop) | how long the freeze lasts | - |
| `slowmo` | Slow motion, held and eased back. | the time scale to fall to | how long it is held | - |
| `flash` | Pops the host towards a colour and fades back. | how far towards it, 0 to 1 | how long the fade back takes | the colour, by name or hex |
| `punch` | Kicks the host's scale and springs it back. | how hard | how long | - |
| `zoom` | Zooms the camera. | per cent (100 is no change) | how long the glide takes | - |
| `shockwave` | A ring from the object the behaviour is on. | how strong, 0 to 1 | - | - |
| `chromatic` | The colour channels split and snap back. | how far, 0 to 1 | how long the settle takes | - |
| `pulse` | A screen effect flashed up and let fall. | how far, 0 to 1 | how long it falls over | which effect |
| `hold` | A screen effect walked to a strength and LEFT there. | where it lands, 0 to 1 | how long the walk takes | which effect |

The `pulse` and `hold` words take one of the Screen FX post-stack effects in `effect`: vignette, film
grain, scanlines, pixelate, colour grade, dither, fisheye, glitch, letterbox, bloom, saturate,
desaturate, ghosting, double vision. `pulse` also takes `blur`, `directional blur`, `motion blur`, `radial blur` and `invert`. They draw on the Screen FX layer if the scene has one, so a moment never builds a second
full-screen rectangle to fight with the one already there. Without a Screen FX layer, a vignette
pulse falls back to this pack's own overlay and the other screen effects quietly do nothing - add
`screen_fx.tscn` to the scene and they all light up.

### Making your own

Two ways, and neither of them is code:

1. **Duplicate a starter.** Copy `impact.tres`, rename it `boss_hit.tres`, open it in the Inspector
   and change the numbers. `Moment "boss_hit"` finds it by file name, because the Moment row looks in
   the pack folder for a file of that name. The first change you make turns your copy into a Juice
   list, in place and with one undo; it plays the same.
2. **Keep it wherever you like and name it once.** Make a new `MomentResource` in your own folder
   (right-click, New Resource, MomentResource), fill in its steps, and point a name at it:

The moment slot takes the RESOURCE, not a path, so what goes in it is the line that loads one.
Press **Browse…** beside the field and pick the file - it writes the line for you:

```
On Ready
  -> Game | JuiceBehavior: Define Moment  "hit"  preload("res://moments/my_hit.tres")

On Enemy Hit
  -> Enemy | JuiceBehavior: Moment  "hit"  1.0
```

Define Moment is game-wide: one row at startup and every Juice node's Moment row finds that name.
Point the same name at a different file later - during a boss fight, in a nightmare level - and every
row that plays it changes with it.

### A moment written as rows

A file is the right home for a beat whose steps all happen at once. A beat with TIMING in it - the
shake now, the sound a frame later, the scale settling only once the sound has finished - wants to
be read in order, and that is what a **Moment block** is: a block of rows in the sheet whose
children are its steps, a timing word on the left and any actions at all on the right.

```
Moment  impact  (strength, from)
  At 0 s          -> Enemy | JuiceBehavior: Moment Step  "shake"  0.4
  At 0.05 s       -> Enemy | Audio: Play Sound  "hit.ogg"
  Hold, then 0.1 s -> Enemy | Tween: Scale To  1.0  over  0.2 s
```

The four timing words are the whole grammar:

| Word | When the step runs |
|---|---|
| At | That many seconds after the moment began. Two steps At the same number happen together. |
| Then | That many seconds after the step above it started. |
| Hold | When the slowest step above has finished, plus a delay of its own. |
| Loop Back | Back to the last Hold (or the top) for that many more passes. |

A step that says how long it lasts is what a Hold waits for; a step that says nothing counts as
instant, which is the common case. Reorder the steps by dragging the rows, the way you reorder any
rows - there is no widget in the block to press.

The block compiles to one ordinary coroutine on the host - `func moment_impact(strength: float =
1.0, from: Node = null)` - so what a sheet plays is a function a hand-written script could have
held, and a hand-written one of that shape opens back as the block. **Moment "impact"** plays it:
the row looks for a moment written as rows on the host first and falls through to a file when there
is none, so a game can keep some of its beats in files and write the rest down in the sheet without
either row knowing the difference.

**Starting one.** Right-click empty space in the sheet and pick **New Moment…**; the name you give
it is the name the Moment row plays it by. **Add Step…** on the block head (or on any of its steps)
asks for the timing word, its number, and the first thing the step does - everything after that is
the sheet's own gestures: more actions on the row, drag to reorder, **Delete Step** to take one off.
Every one of them is a single Ctrl+Z.

Right-click the block head for the two doors between the homes:

- **Save Moment As File…** writes the steps out as a `MomentResource`. A file has no timing and
  knows only the ten step words, so a block with a Hold in it, or a step that spawns something, is
  named in the refusal rather than quietly dropped - keep that beat as a block.
- **Open Moment File As Block…** reads a file back as a block whose steps all start together, which
  is exactly what the file meant. Give them a Then or a Hold afterwards and the beat is yours. The
  same item sits on the sheet's empty-space menu, for the first block in a sheet that has none.

### Where it happened, and how far it reaches

A moment played on every enemy in a room is one beat felt ten times over. **Play Moment At** takes a
place and a range instead: the strength falls off between the two, and a moment that happened
outside the range does not play at all.

```
On Explosion
  -> Player | JuiceBehavior: Moment "kill" at 1.0 from *Bomb* within 600 (smooth)
```

The falloff is a word on the row - `linear` is a straight line to the edge, `smooth` rounds the
shoulders so a near blast keeps more of itself, `none` holds full strength right up to the edge -
and the distance is measured once per play, from the place to whoever is watching (the active
camera, or the host itself in a game with no camera). A range of 0 is no range: the moment plays
everywhere at full strength, exactly as Moment does.

**Set Moment Strength** is the other dial: one number every moment this node plays is scaled by,
for a quiet scene at 0.4, a boss fight at 1.5, or whatever the player chose in the options menu.
**Moment Strength** answers what that number is.

### Backwards, reverted, skipped, put back

A hover-in and a hover-out are one moment played two ways, and an intro somebody has seen twenty
times is a moment they want to be over. Four rows cover all of it, and none of them needs a second
moment kept in step with the first by hand.

```
On Card mouse entered
  -> Card | JuiceBehavior: Moment "hover" at 1.0
On Card mouse exited
  -> Card | JuiceBehavior: Revert moment "hover"
On Skip pressed
  -> Game | JuiceBehavior: Skip moment "intro" to the end
On Level exiting
  -> Game | JuiceBehavior: Restore what moment "" changed
```

**Play Moment Backwards** plays the file from its last step to its first. Every step is in the walk
either way - a beat in reverse is still the whole beat - and the amounts are scaled and held to the
no-flashing ceiling exactly as they are forwards.

**Revert Moment** turns a moment that is STILL PLAYING around from where it is. Every value its
steps wrote walks home to what it was when the beat began, over the beat's own length, so a
hover-out does not have to know how far the hover-in got. The steps that cannot be undone - a shake
already felt, a hitstop already let go, a shockwave already crossed - are stepped over on the way
back rather than fired again.

**Skip Moment To End** ends the beat now, on the values it would have finished on: a held effect
lands at its full strength, a freeze lets time go, a shake settles.

**Restore Moment Values** puts back every value a moment moved - to what it was the FIRST time that
moment touched it, not what the last play left behind. Leave the name empty and every moment this
node has played is put back, which is what a scene wants on the way out. It plays nothing, and it
never undoes anything that was not a moment's doing.

What a moment can put back is the five things its step words write: the host's tint (a flash), the
host's scale (a punch), the camera's zoom (a zoom), the time scale (a slowmo or a hitstop), and the
strength of each post effect it holds (a hold or a pulse). A pulse that is still playing is ended, so
an effect it had only borrowed is gone again and a strength or a setting a row gave the effect in the
meantime stays; on a Revert it falls back by itself first. A value this game has no way to reach - a
camera zoom with no camera, a post effect with no post stack - is simply not recorded, and is
therefore never written over.

### What a moment says while it plays

A moment used to happen and the sheet heard nothing. Four triggers and three expressions fix that,
and they are ordinary signals on the behaviour, so anything that can hang off a trigger can hang off
a beat.

```
On JuiceBehavior moment finished
  -> Music | MusicBehavior: Fade layer "drums" to 0 over 2 s
On JuiceBehavior moment step
  -> Debug | Print: "step " & Juice.MomentStepName("intro")
```

**On Moment Started** fires as the beat opens, **On Moment Step** once per step with the step's own
name, **On Moment Skipped** when a Skip To End cuts it, and **On Moment Finished** when the beat is
over - carrying whether it was cut short. A step is named by its own `label` key when it has one,
else by the word it is made of (`shake`, `flash`), else by where it sits in the list, so a trigger
always carries something you can find in the file.

**Moment Is Playing** is true between the first step and the end of the longest one; **Moment Is
Reverting** is true only while a beat is walking home; **Moment Was Cut Short** answers for the LAST
play of a name, so it is still askable inside On Moment Finished. **Moment Progress** runs 0 to 1,
**Moment Elapsed** counts the seconds, and **Moment Step Name** answers what the last step was
called. The name may be left empty on the two conditions that ask about any moment at all.

A beat whose steps are all instant has no length: it starts and finishes in the same frame, which is
the honest answer rather than a made-up tail.

### Moments and Reduce Flashing

Every moment obeys the player's accessibility answer. When the built-in **Set No Flashing** row has
turned it on, a moment still plays - the hit still hits - but every amount a player sees is held
under a ceiling and every time is held over a floor, so nothing a moment does can strobe. A slowmo's
time scale, a hitstop's freeze and a zoom's percentage are left alone, because they are not
amplitudes: half a zoom is not half of anything. You do not have to author a second set of moments
for it.

---

## The Juice Player - the list an object carries

A moment file is shared between objects. Sometimes the beat belongs to ONE object - this enemy's
hit, that button's hover - and lives better on the object itself. That is the **Juice Player**:
a node you add under any object, holding the list of juice cards that object plays. Its Inspector is
the list; the sheet's side of it is one row that never changes as the list is tuned.

```
Add a Node under the enemy, attach JuicePlayer, add a Juice node beside it.
Fill the list. Then, once, in the sheet:

  Enemy: On damaged
      -> HitJuice: Play juice at 0.6
```

The list holds the SAME steps a moment file holds - the ten words, each with how much, which extra
word and how long - so a beat is one shape in three homes: the node for this object, the file for
sharing, the Moment block for the sheet. All three time themselves through the same runner, so a
beat behaves identically wherever it was written.

### The card list

Each effect is a **card**: a stripe coloured by its family, a drag handle to reorder it, a fold
arrow, a tick box, its label, a badge saying how long it takes, and a menu. Under the list sits
**Add card**, a searchable dropdown grouped by family, and a strip of buttons.

```
7 juice cards - 0.95 s total
  | Sound              hit_crunch      0.00 s
  | Punch Scale        1.3             0.30 s
  | Hold               until the above finish
  | Shake              0.4             0.20 s
  | Loop Start
  | Pulse Post Effect  chromatic 0.6   0.15 s     (unticked - skipped)
  | Loop Back          2 times         0.25 s
  Add a juice card  |  Play  Stop  Skip  Debug view  Save as file  Load from file
```

![The Juice Player's Inspector: four cards, one of them unfolded](../images/juice-player-inspector.png)

The head counts the cards and adds up the **longest path** through the list: cards between two
holds run at once, so a stretch is as long as its slowest card, and the holds and pauses add up.
That is the same number the **Juice Duration** expression answers, so a row can wait exactly as
long as the beat lasts.

### What a card can be

The ten moment words - shake, hitstop, slowmo, flash, punch, zoom, shockwave, chromatic, pulse and
the screen-effect hold - are played by the Juice behaviour beside the player, which is why one goes
under the same object. Those cards are derived from the pack's own verbs: their titles, their help
lines and their fields are the words the picker already reads out, so a pack that grows a word
grows a card with it.

Four more words move the head instead of being felt:

| Card | What it does |
| --- | --- |
| **Pause** | Waits this long before the next card, whatever the cards above are still doing |
| **Hold** | Waits for the slowest card above to finish, then this long; set **Waits for** to one card and it waits for that card alone |
| **Loop Start** | Marks where a Loop Back below sends the head |
| **Loop Back** | Moves the head back to the last Hold or Loop Start, a number of times, pausing each time it lands |

Three more are for sound and the hand: **Stop Sound** ends a sound an earlier Sound card started (with a fade if you want one), **Fade Bus** moves a bus volume over a time and Restore puts it back, and **Vibrate** rumbles a controller or buzzes a phone for a time (nothing on the web). They are not felt in the editor; Debug view says so.

And three are neither a feeling nor a wait:

| Card | What it does |
| --- | --- |
| **Tween Property** | Walks one property of the object to a value, over a time. Restore Initial Values puts it back |
| **Emit Signal** | Says one word out of the player's **On Juice Signal** trigger, so a sheet can hang anything off a point in the list |
| **Play Player** | Plays another Juice Player from inside this one, at a share of this play's strength |

### The unfolded card

Click a card's arrow and it opens: a line saying what that juice card does, **Active**, **Label**,
**Chance**, a **Timing** foldout, then the card's own fields drawn with the real drawers - seconds
get a unit dropdown, a fixed choice gets its toggles - and then, while the game runs, the values
the play is writing back, greyed. A Loop Back shows its **Loops left** counting down in the
Inspector of the running node, through Godot's own remote Inspector, with no plugin machinery in
the middle.

The Timing foldout is the same on every card: initial delay, cooldown, repeat count and interval,
the clock (game time or real time), a strength window the card only plays inside, and skip on stop.
Every one of them is a key that is ABSENT by default, which is what keeps a plain card identical to
a moment file's step.

### The player's own settings

| Setting | What it does |
| --- | --- |
| **Steps** | The list itself |
| **Strength** | What every amount in the list is scaled by, before the strength on the row |
| **Direction** | Which end of the list a play starts from |
| **While playing** | What a second play does while the first runs: restart, ignore, or overlap |
| **Cooldown** | The shortest gap between two plays, so a rapid hit stops stacking its own juice |
| **Autoplay** | Plays the list once, at full strength, when the node enters the scene (`autoplay` in a script) |
| **Loop** | Plays the whole list again and again until Stop Juice or Set Looping turns it off. Each pass waits at least a frame, so a list with nothing in it that takes time cannot lock the game |
| **Loop times** | How many passes a loop makes before it stops by itself; 0 is until stopped |
| **Loop wait** | Seconds between one pass and the next; 0 waits one frame |
| **Moment file** | Optional: a moment file to play INSTEAD of the list |

**Save as file** writes the list out as a moment file, naming any card whose timing a file cannot
carry rather than writing it down half. **Load from file** fills the moment-file slot, and the list
underneath is left exactly as it was.

### Playing it without running the game

The strip under the list is a row of icon buttons; rest the pointer on one to read its name. The
**Play** button samples the list in the editor and applies it to the object, and **Stop** stops
the preview and puts everything back as it was - the scene's saved bytes are never touched.
Only the three things an editor can honestly show are drawn: a shake as a wobble, a punch as a
swell, and a tweened property walking to its value. A hitstop and a flash are things a running game
does to time and to the screen, so they are left out rather than guessed at. **Debug view** draws
the timeline of the plan - a bar per card at the time it starts, holds as the gaps - which is how
you see why the flash came late.

### The rows on the node

The player publishes its own vocabulary in the **Juice Player** category, read on the node:

| Row | Kind | What it does |
| --- | --- | --- |
| Play Juice | action | Plays the list and carries on with the rows under it |
| Play Juice And Wait | action | Plays the list and waits for the last card |
| Play Juice Backwards | action | Plays it from the far end |
| Play Juice On Channel | action | Plays every juice card player in a group at once |
| Stop Juice | action | Stops the play where it is |
| Skip To End | action | Does everything that is left at once |
| Restore Initial Values | action | Puts back what the tween cards changed |
| Revert | action | Stops and puts it back, the last change first |
| Pause Juice / Resume Juice | actions | Hold the play, then carry on from the same card |
| Is Playing | condition | True while a play is running |
| Has Played | condition | True once it has played at least once |
| On Juice Started / On Juice Finished | triggers | The two ends of a play |
| On Juice Signal | trigger | The word an Emit Signal card said |
| Juice Progress | expression | How far down the list the play has got, 0 to 1 |
| Juice Duration | expression | The longest path through the list, in seconds |

### Editing the list while the game runs

Everything the Inspector's list does has a row, and every one of them names ONE card by its
**label** - the name you typed on the card, or, for a card you never named, its own word. That is
the whole addressing scheme: a list you tuned in the Inspector and a list your sheet retunes can
never disagree about which step is meant.

The weapon-change beat, in two rows:

| Lane | Row |
| --- | --- |
| condition | Player: **On weapon changed** |
| action | FireJuice: **Replace juice card "kick" with** `{"verb": "recoil", "amount": Weapon.recoil}` |
| action | FireJuice: **Set juice card "shot" effect to** `Weapon.sound` |

The replacement keeps the old card's name unless it brings one of its own, so every other row that
addressed it goes on working.

| Row | Kind | What it does |
| --- | --- | --- |
| Add Juice Card | action | Adds a card, at the end or after the one you name |
| Insert Juice Card Before | action | Adds a card immediately above the one you name |
| Replace Juice Card | action | Swaps one card for another, in place, keeping its name |
| Remove Juice Card | action | Takes one card out |
| Move Juice Card To | action | Moves a card to a place in the list (the first is 1) |
| Enable Juice Card / Disable Juice Card | actions | The card's tick box, both ways |
| Set Juice Card Field | action | Writes one value on one card: amount, effect, seconds, delay, interval, repeat, chance, loops |
| Set Juice Card Timing | action | Delay, repeats, the gap between them, and which clock |
| Set Juice Card Chance | action | How often that card is felt at all, as a percentage |
| Rename Juice Card | action | Renames a card - and with it what the rest of the sheet says |
| Duplicate Juice Card | action | Copies a card in under a name of its own |
| Clear Juice Cards | action | Empties the list |
| Copy Juice Cards From | action | Takes another player's whole list, as a copy |
| Load Moment File / Save Moment File | actions | The two doors between this list and a file |
| Set Juice Player Strength / Set Juice Player Cooldown | actions | The object's own volume knob, and the shortest gap between plays |
| Set Can Play While Playing | action | Restart, ignore, or overlap |

The Add, Insert and Replace rows each take a **juice card**, and the parameter opens the card - the
same card the Inspector's list unfolds, with the same kinds and the same fields. What ends up in the
box is the dictionary the row emits, so an expression can be typed straight in instead.

An edit row never writes into a moment file: a player whose file slot is filled is playing a beat
other objects may be playing too, so the first edit takes a copy of it into this list and lets the
slot go. The beat is unchanged; it is this object's own now.

### And then some

The rows a designed list cannot have, because they are about a game that is running:

| Row | Kind | What it does |
| --- | --- | --- |
| Mute Juice Family | action | Silences a whole family at once - audio, transform, camera, screen, pause, loop, signal. THE accessibility option: one row per switch |
| Mute Juice Family On Channel | action | The same switch, thrown for every player in a group |
| Scale Juice Amounts | action | Multiplies how much a family does - the effect-strength slider, where half is still the same beat |
| Scale Juice Timing | action | Multiplies every length, wait and gap - a snappier version with nothing retuned |
| Shuffle Juice Cards Between | action | Reorders the stretch between two cards at random |
| Pick One Juice Card Starting With | action | Ticks one of `shake_a`, `shake_b`, `shake_c` and unticks the rest |
| Jump To Juice Card | action | Moves the head of a running play to a card |
| Skip Juice Card Once | action | Steps over one card next time, then forgets about it |
| Set Loop Count | action | How many times a Loop Back card goes round |
| Set Looping | action | Turns the node's Loop tick on or off from a row. Off, the pass that is running finishes and the list stops |
| Stop All Juice Players | action | Stops every Juice Player in the scene and ends what they started; with `and_restore` every object goes back to how it was |
| Set All Juice Players Enabled | action | The one switch for the whole game: while it is off a Play does nothing, whichever player it is asked of |
| Toggle Juice Paused | action | Pauses the play if it runs and resumes it if it is paused |
| Hold Here / Release Hold | actions | Stops the head where it is, and carries on from the same card. Nothing ticks while it waits |

### Asking, and hearing

| Row | Kind | What it answers |
| --- | --- | --- |
| Juice Card Is Playing | condition | True while the head is on that card |
| Has Juice Card | condition | True when the list holds a card by that name |
| Juice Card Is Enabled | condition | True when that card's box is ticked |
| For Each Juice Card | looping condition | Runs the actions under it once per card, with each label in hand |
| Juice Card Count | expression | How many cards the list holds |
| Juice Card Label At | expression | The name of the card at a place (the first is 1) |
| Juice Card Field | expression | What one card says at one of its fields |
| Juice Card Progress | expression | How far through ONE card the play is, 0 to 1 |
| Juice Card Duration | expression | How long ONE card lasts, its own wait included |
| Current Juice Card | expression | The label of the card the head is on |
| Loops Left | expression | How many times round a Loop Back still has to go |
| On Juice Card Started / On Juice Card Finished | triggers | The two ends of one card, carrying its label |
| On Juice Card Skipped | trigger | The label and why: off, muted, chance, strength, or skipped once |
| On Hold Reached | trigger | A Hold card began waiting |
| On Loop | trigger | A Loop Back sent the head round, with the loops left |

A settings screen is **For Each Juice Card** over the list, one switch per label, each one
**Disable Juice Card** on the label it is about.

### Where the buttons are

The sheet never grows one. Select a row about a beat - a player row, a Moment row, a Moment block's
head - and the resting toolbar shows a **Moment** segment: Play, Stop, Skip, Open, and a
strength. It plays through the very same preview the Inspector strip drives, on the player selected
in the Scene dock (or the first one in the open scene), so the two can never show different pictures
of one list. The segment goes away when the selection moves.

![The resting toolbar with a player row selected: a Moment segment of Play, Stop, Skip, Open and a strength](../images/toolbar-moment-segment.png)

### When a label names nothing

Rename a card and every row that named it goes on compiling, goes on running, and does nothing. The
editor says so before the game runs: the row takes the quiet amber state, and the sentence is in the
Doctor's **Juice Players** section and in the row's help strip once the row is selected. It stays quiet
without evidence - a sheet no scene runs, a scene with no Juice Player in it, and a label that
comes from an expression all earn nothing rather than a guess.

---

## The sixty cards, one small resource each

A Juice Player, a Juice list and a moment file keep their cards in `cards`, an `Array[JuiceCard]`: one small resource for each card, of its own kind. Every card has a Name (the resource's own), `turned_off` (the list steps over it) and `timing` (a small `JuiceTiming` holding its `delay`, `repeat`, `interval`, `clock`, `chance`, `min_strength` and `max_strength`; empty means straight away, once, every time). Each kind adds the settings below, which are the words the card editor shows for it. A card also holds `unread`, hidden stored words an older list wrote that the kind does not read (a Pause written with an amount), kept as they were so nothing is lost. A shake, a sound and a spawn card can hold a Curve, a sound or a scene made inside the card, with no file of its own.

- `JuiceAnimationCard`: Plays a clip of an animation player you pick, stretched to this card's length. Settings: `node`, `animation`, `seconds`.
- `JuiceAnimationParameterCard`: Moves one parameter of an AnimationTree to a value and brings it back: a blend amount, a speed, a condition. It lists only the parameters the tree really has and lets you set. The play buttons move it in the editor, and an active tree moves the scene with it. Settings: `node`, `parameter`, `to`, `seconds`, `back`, `back_seconds`.
- `JuiceBusEffectCard`: Holds an effect of an audio bus for a time and puts it back: a low-pass that muffles the world when you are hurt. An effect the bus lacks is added at its end for the card and taken off again when the card is done, so the bus is left as it was. Never shown in the editor. Settings: `bus`, `how`, `to`, `slot`, `delay_ms`, `seconds`, `back_seconds`.
- `JuiceCallMethodCard`: Tells a node to act: calls a function of its script with the values below. For whatever no card covers: pop a score label, open a door, start your own effect. Settings: `node`, `method`, `args`.
- `JuiceChromaticCard`: Splits the screen's color channels for an instant and settles back - the AAA impact frame. Fire with Shake + Hitstop on explosions and heavy hits. Settings: `amount`, `seconds`.
- `JuiceChromaticShakeCard`: Splits the red, green and blue of the screen apart along a direction for a moment, then lets them close again: the colour fringe of a hit, a dash or a landing. It plays through the Juice node beside the player, with the same no-flashing and reduced-effects choices as its Chromatic Shake row. The play buttons draw the split over the editor's view. Settings: `amount`, `seconds`, `mode`, `direction`, `angle`.
- `JuiceCollisionForCard`: Switches a collision shape off for a time, then on again: the moment after a hit when nothing can hurt you. Godot refuses a shape's disabled tick in the middle of a physics step, so the card waits for the safe moment. Settings: `node`, `seconds`.
- `JuiceCollisionLayerForCard`: Takes a body or an area off a collision layer, or stops it seeing one, for a time: a ghost that walks through walls, a platform you drop through. It is changed at the safe moment, so it is fine to play from a collision. Settings: `node`, `part`, `layer`, `on`, `seconds`.
- `JuiceCountToCard`: A label counts from the number it shows to a number. The number is a plain number or a name from your game, such as GameState.score. Settings: `node`, `to`, `seconds`.
- `JuiceDrawOrderCard`: Brings a 2D node in front of the rest for a time, or sends it behind. 2D only: a 3D node is drawn by its distance from the camera. Settings: `node`, `z_index`, `seconds`.
- `JuiceEmitSignalCard`: Fires a signal when the list reaches this card. Left on this player it says one word out of the player's On Juice Signal trigger; pick a node and a signal its script declares to fire that instead. Settings: `node`, `effect`, `signal_name`, `args`.
- `JuiceFadeBusCard`: Moves a bus volume to a value over a time: duck the music under a big hit. Restore puts the volume back. Settings: `effect`, `amount`, `seconds`.
- `JuiceFadeCard`: Fades a node in or out through its modulate. Settings: `node`, `amount`, `seconds`.
- `JuiceFillBarCard`: A progress bar or slider glides to a value. The value is a plain number or a name from your game, such as Player.health. Settings: `node`, `to`, `seconds`.
- `JuiceFlashCard`: Pops the host to a solid color, then fades back to how it looked (tints included) - THE damage-hit read. Fire with Hitstop + Shake for a complete hit-confirm. Emits On Flash Finished. Settings: `amount`, `effect`, `seconds`.
- `JuiceForceForATimeCard`: A steady force on a RigidBody for a time: wind, a tractor beam, a rocket kick. It is taken away again when the time is up or on Restore. Settings: `body`, `x`, `y`, `z`, `seconds`.
- `JuiceFreezeBodyCard`: Holds one RigidBody still for a time: hitstop for a single object while the rest of the game runs. Settings: `body`, `seconds`.
- `JuiceGrabFocusCard`: Moves keyboard and gamepad focus to a control: the first button of a menu that just popped in. Settings: `node`.
- `JuiceGravityForATimeCard`: Changes the gravity scale of a RigidBody for a time, then puts it back: a floaty moment at the top of a hit. Settings: `body`, `amount`, `seconds`.
- `JuiceGrayscaleCard`: Puts the colour out of the screen: all of it, or a circle of grey that grows from this object or from a place on the screen (or the other way round, a circle of colour in a grey world). It can stay grey until told, for a death or a flashback, and Stop brings the colour back. It plays through the scene's Screen FX layer, so the no-flashing and reduced-effects choices hold it. To grey one object, use the Grayscale behaviour instead. Settings: `amount`, `shape`, `seconds`, `fade_in`, `fade_out`, `stay`, `screen_x`, `screen_y`, `reach`, `softness`, `colour_inside`.
- `JuiceHitstopCard`: The punchy hit-pause you feel on a connecting blow: freezes Engine.time_scale (0 = full stop) for a few frames, then snaps back to what it was. Uses a realtime timer so it un-freezes even at a full stop, ignores repeat hits already mid-freeze, pauses any active Slowmo for the duration, and emits On Hitstop Finished. Fire it the instant a hit lands. Settings: `amount`, `seconds`.
- `JuiceHoldCard`: What this step does - the same ten words a moment file's steps are made of. Settings: `amount`, `effect`, `seconds`.
- `JuiceHoldUntilCard`: Waits for the slowest card above to finish, or for the one card you pick, then this long. What is under a hold is what happens AFTER the hit rather than during it. Settings: `waits_for`, `seconds`.
- `JuiceLightCard`: Flares a light to a brightness and a colour and lets it go back by itself: a muzzle flash. It works on the 2D and 3D lights, and a light that was off is switched on for the flare. Settings: `node`, `energy_from`, `energy_to`, `colour_from`, `colour_to`, `seconds`, `back`, `back_seconds`, `easing`.
- `JuiceLookAtCard`: Turns a node to face another node over a time: in 2D its right points at it, in 3D it turns the way Godot's own look at does. Settings: `node`, `target`, `seconds`.
- `JuiceLoopBackCard`: Moves the head back to the last Hold or Loop Start above, a number of times, pausing each time it lands. Settings: `seconds`, `to_hold`, `to_loop_start`, `loops`.
- `JuiceLoopStartCard`: Marks where a Loop Back below sends the head. A list with no Loop Start loops back to its last Hold instead. Settings: none.
- `JuiceParticlesCard`: Restarts, starts or stops a particles node you pick. Its length is the node's lifetime when it is one shot. Settings: `node`, `do`, `seconds`.
- `JuicePauseCard`: Waits this long before the next card, whatever the cards above are still doing. Settings: `seconds`.
- `JuicePausePlayerCard`: Pauses, resumes or flips another Juice Player, or this one: a looping alarm that holds while a door is open. A paused list holds at the card it is on until it is resumed. Settings: `other_player`, `mode`.
- `JuicePlayPlayerCard`: Plays another Juice Player from inside this one, at a share of this play's strength - which is how a whole object's beat is built out of the beats of its parts. Settings: `other_player`, `effect`, `amount`.
- `JuicePopCard`: Scales a node up from its middle and lets it settle back. The pivot is set for you. Settings: `node`, `amount`, `seconds`.
- `JuicePositionShakeCard`: Shakes ONLY the position of a node - never the camera, its angle or its size - for a time, and puts it back exactly where it was, so a node that is moving meanwhile keeps its own motion. Jitter a crate, tremble a door, rattle a button. The amount is in pixels for a 2D node or a Control and in metres for a 3D node. For the camera, use Shake; in a 3D game put a Juice 3D node beside the Juice Player and Shake shakes the 3D camera. Settings: `node`, `amount`, `seconds`, `fade_in`, `fade_out`, `curve`, `weight_x`, `weight_y`, `weight_z`, `jumps`.
- `JuicePulseCard`: Turns one screen effect up and lets it fall back. Needs a Screen FX layer in the scene. Settings: `amount`, `effect`, `seconds`, and for the screen effects that take them `angle` (directional blur), `longest` (motion blur), `from` (radial blur), `linger` and `echo_gap` (ghosting) and `apart` (double vision).
- `JuicePunchCard`: Kicks the host's scale up (or down, negative) and springs it back elastically - button pops, pickups, flinches, beat pulses. Composes with Flash + Hitstop for melee hits. Emits On Punch Finished. Settings: `amount`, `seconds`.
- `JuicePunchPositionCard`: Kicks the position of the object this player is under and springs it back, through the Juice node beside it. Settings: `x`, `y`, `seconds`.
- `JuicePunchRotationCard`: Kicks the rotation of the object this player is under and springs it back, through the Juice node beside it. Settings: `amount`, `seconds`.
- `JuicePushCard`: Gives a body a shove when the list reaches this card. A RigidBody takes it as an impulse; a CharacterBody has it added to its velocity once and carries on moving itself, so a script that sets its velocity every frame will overwrite it. Settings: `body`, `direction`, `from`, `x`, `y`, `z`, `speed`, `scaled`.
- `JuiceRemoveNodeCard`: Removes a node: handed back to its pool when it came from one, freed when it did not. After this list ends is ticked to begin with, so the sound and the particles of a death are not cut off. Settings: `node`, `after_list`.
- `JuiceRevealTextCard`: The letters of a label appear one after another at a speed. The card's length is the label's text divided by the speed. Settings: `node`, `speed`.
- `JuiceRotateByCard`: Turns a node by an angle over a time. On the sprite or mesh of a physics body, never on the body. Settings: `node`, `degrees`, `seconds`.
- `JuiceRotateToCard`: Turns a node to an angle over a time, the short way round. On the sprite or mesh of a physics body, never on the body. Settings: `node`, `degrees`, `seconds`.
- `JuiceRotationShakeCard`: Wobbles the angle of a node, not its place, and settles it: a sign that rattles. It has the same fade ticks and curve as Shake. Settings: `node`, `degrees`, `seconds`, `fade_in`, `fade_out`, `curve`.
- `JuiceSceneLookCard`: Moves one value of the look of the scene to a number and back: glow, brightness, contrast, saturation, exposure, fog. It changes the scene's own copy, so no other scene changes. In a 2D game the glow needs a WorldEnvironment whose background is set to Canvas. Settings: `node`, `property`, `to`, `seconds`, `back_seconds`.
- `JuiceShaderValueCard`: Moves one value of the shader on a node to a number, a colour or a vector, over a time, and back again. Restore puts it back. Settings: `node`, `parameter`, `to`, `seconds`, `trans`, `back`, `only_this`.
- `JuiceShakeCard`: Adds screenshake to the active camera (0 = none, 1 = max). Stacks and decays automatically - fire it on every hit. Settings: `amount`, `seconds`, `fade_in`, `fade_out`, `curve`.
- `JuiceShockwaveCard`: What this step does - the same ten words a moment file's steps are made of. Settings: `amount`, `seconds`.
- `JuiceShowHideCard`: Shows a node, hides it, or shows it for a time and hides it again: a hit spark, a muzzle flash, a warning icon. A card that picks no node acts on the object this player is under. Settings: `node`, `do`, `seconds`.
- `JuiceSlowObjectCard`: Slows the animations and particles under a node for a time, then puts their speed back. Scripts of your own keep their speed, because Godot has nothing to slow them with. It multiplies with Slowmo: half speed here under a Slowmo of 0.5 is a quarter. The play buttons slow what is moving in the editor, such as particles that are emitting. Settings: `node`, `speed`, `seconds`.
- `JuiceSlowmoCard`: Briefly slows Engine.time_scale to the target, HOLDS for a duration, then eases back to normal. Fade curves are Inspector knobs; pick whether the hold counts in realtime or scaled game time. Emits On Slowmo Finished. The words for duration_clock are the constants DURATION_CLOCK_REALTIME, DURATION_CLOCK_GAMETIME. Settings: `amount`, `seconds`.
- `JuiceSoundCard`: Plays a sound when the list reaches this card. Muted with the Sound family, retimed with the rest, and scaled by the play strength when you tick Follows strength. Settings: `stream`, `volume_db`, `volume_spread_db`, `pitch`, `pitch_spread`, `bus`, `heard_from`, `follows_strength`.
- `JuiceSoundSpeedCard`: Plays every sound of the game slower or faster for a time, music too, then gives back the speed the game had. Settings: `speed`, `seconds`, `back_seconds`, `follow_time`.
- `JuiceSpawnSceneCard`: Adds a copy of a scene to the running game, at this object or at a node: a damage number, a decal, a dust puff. It takes the copy from the object pool when that scene has one. Settings: `scene`, `at`, `node`.
- `JuiceSpringCard`: Kicks a value of a 2D node and lets its Spring node bounce it back to rest: a button that squashes when pressed, a sign that swings. It needs a Spring node under the node. The kick is in the value's own units, a second each: for a scale 3 stretches it a fifth of the way. The play buttons swing it in the editor as the Spring node would. Settings: `node`, `property`, `kick`, `damping`, `frequency`.
- `JuiceSpriteAnimationCard`: Plays an animation of an animated sprite you pick, stretched to this card's length. Settings: `node`, `animation`, `seconds`.
- `JuiceSquashStretchCard`: Squashes and stretches the object this player is under, through the Juice node beside it. Put it on the sprite or mesh under a body, never on the body. Settings: `amount`, `seconds`.
- `JuiceStopSoundCard`: Stops the sound an earlier Sound card started, by that card's name, with a fade if you want one: a charge-up hum that ends on release. Pick no card to stop every sound this player has going. Settings: `effect`, `seconds`.
- `JuiceSwitchNodeCard`: Godot has no active tick, so this does the three things it means, each with its own tick: hide it, stop its scripts, disable its collision. Off for a time, off for good, or back on. Settings: `node`, `do`, `visible`, `stops_scripts`, `collision`, `seconds`.
- `JuiceTweenPropertyCard`: Moves a property of a node to a value over a time. Restore Initial Values puts it back. Settings: `node`, `effect`, `from`, `to`, `seconds`, `trans`, `easing`, `back`, `relative`.
- `JuiceVibrateCard`: Rumbles a controller, the weak motor and the strong one, and buzzes a phone, for a time. Does nothing on the web. Scaled by the strength of the play. For a pulse pattern, open the card's Timing foldout and set Repeat and Every: it buzzes that many times, one start every so many seconds. Stop ends the pattern and quiets the motors. Settings: `controller`, `weak`, `strong`, `seconds`.
- `JuiceZoomCard`: Smoothly zooms the camera (100 = no change, 150 = zoom in 1.5x, 50 = zoom out). Clamped to the min/max zoom knobs. Settings: `amount`, `seconds`.

## Channels - a shake heard by everything listening

A quake should shake every prop in the level. A hit should shake the health panel. Neither wants a
list of references, and neither is really about the camera. **A channel is a GROUP** - the same
groups the Node dock shows - so one row says the shake and everything listening hears it.

```
On Truck passed
  -> Truck | JuiceBehavior: Shake channel "props" with 0.5 for 0.6 s
```

Nothing new is invented for this. Shake Channel is one `call_group`; a listener is a node in that
group; and the Node dock already tells you which groups a node is in.

### Becoming a listener

**Listen On Channel** puts this node in the group and says what it shakes when the channel speaks:

| Word | What moves |
|---|---|
| **the camera** | The camera the player is looking through - the pack's own screenshake, held up for as long as the broadcast asked for |
| **this node** | The node the behavior is attached to, riding the same noise around the pose it was found in - a HUD panel, a lamp, a sign |
| **the screen** | The screen's own colour channels, through this pack's Chromatic Shake |

```
On Fridge ready
  -> Fridge | JuiceBehavior: Listen on channel "props" and shake "this node"
On HealthPanel ready
  -> HealthPanel | JuiceBehavior: Listen on channel "hud" and shake "this node"
On Camera ready
  -> Camera | JuiceBehavior: Listen on channel "world" and shake "the camera"
```

The answer is the node's, not the channel's: a lamp that listens on `props` and on `quake` rattles
the same way for both. A node that wants to do two different things is two nodes.

**Stop Listening On Channel** takes it off one channel and settles it back to the pose it was found
in. Every other channel it listens on is left alone.

### What it costs

Nothing, until something shakes. Listening is a group membership, which costs no frames at all; a
broadcast wakes the tick the behavior already had, and the tick parks itself again the frame the
shake has faded to nothing. A level full of shakers is free while the level is quiet.

The player's effect-strength dial is applied once. A node listener and a screen listener scale by it
as the broadcast arrives; a camera listener does not, because the camera mixer applies the same dial
itself and doing it twice would square it. That is also why a camera listener holds the trauma the
mixer already reads up rather than drawing a second shake over it - two shakes on one camera never
look like one hit.

The Juice 3D pack answers the same broadcast with the same three words, so a single Shake Channel
row reaches a prop in a 3D level and a panel on the 2D interface and shakes both.

---

## Position Shake: only an object's own position

Shake moves the camera. **Shake Position** shakes ONLY the position of the object the Juice node is on (never the camera, its rotation or its size) for exactly the seconds you give it, then puts it back exactly where it was: jitter, tremble, rumble or wobble a crate, a door or a button. The amount is in pixels. Fade in, Fade out and a Curve of your own shape it as they do a Shake For; the X and Y weights shake it sideways only (Y weight 0) or up and down only; Jumps per second is how often it moves to a new place. It is an offset added when the frame is built and taken off once the frame is drawn, so scripts and physics see the object at its own place, a node that is moving meanwhile keeps its own motion, two shakes at once add, and a Punch Position at the same time still works. While no flashing is on the amount is held to a third and the time over the floor, and the effect-strength dial scales it. **Stop Position Shake** ends them all. Do not use it on the node that carries the camera: the camera follows it, so the shake would move the world instead.


## ACE reference

On the canvas these rows read as styled sentences - parameter values in **bold**, node references in *italic*, exactly as the rows draw them:

- Shake at **strength**
- Hitstop for **freeze_duration** s at scale **freeze_scale**
- Flash **color** for **seconds** s

All ACEs live in the **Juice** category and target the `JuiceBehavior` on the node they are placed on. The camera actions act on the active camera; the squash actions act on the host node. The numbers shown in parameter descriptions are the values the picker opens with; you can change any of them per row.

### Actions

| Action | Parameters | Description |
|---|---|---|
| Shake | `strength` (float) | Adds screenshake to the active camera (0 = none, 1 = max). Stacks and decays automatically - fire it on every hit. Opens at 0.4. |
| Stop Shake | (none) | Cancels any shake immediately, of either kind, and fires On Shake Stopped once (the camera returns to rest unless another effect - recoil, bob, jitter, tilt - is still holding it). |
| Shake Position | `amount` (px, `8`), `seconds` (`0.4`), `fade_in`, `fade_out` (on), `curve`, `x_weight`, `y_weight`, `jumps_per_second` (`30`) | Shakes only this object's position (jitter, tremble, rumble, wobble) and puts it back exactly. |
| Stop Position Shake | (none) | Ends every position shake and puts the objects back. |
| Shake For | `amount` (float), `seconds` (float), `fade_in` (bool), `fade_out` (bool) | Shakes the active camera for exactly this long. Fade in rises from nothing to the amount, Fade out goes down from the amount to nothing, both swell and die away, and neither holds the full amount and then stops. The amount adds to a Shake already running, up to the same top of 1, and Stop Shake ends it. Opens at 0.4, 0.5, no, yes. |
| Shake With Curve | `amount` (float), `seconds` (float), `curve` (Curve) | Shakes the active camera for exactly this long, following a Curve you drew: left to right is the time of the shake, and how high the line is says how much of the amount is felt. Opens at 0.4, 0.5, no curve. |
| Use Camera | `camera_path` (NodePath) | Pins the effects to a specific `Camera2D` by path. Leave it unset to auto-target whichever camera is active. |
| Recoil | `angle_degrees` (float), `strength` (float) | Kicks the camera `strength` pixels in a direction (-90 = up, 0 = right) and springs it back at the Recoil Recovery rate. Fire on every shot - kicks stack, so rapid fire climbs. Opens at -90, 12. |
| Start Head Bob | `amplitude` (float), `frequency` (float) | Starts a walking head-bob: a figure-8 sway (side at half rate, one vertical dip per step). Pixels and steps-per-second. Call while moving; Stop Head Bob when halting. Opens at 6, 2.2. |
| Stop Head Bob | (none) | Stops the head bob. |
| Start Jitter | `amount` (float) | A continuous nervous wobble (pixels) that runs until Stop Jitter - unlike Shake it never decays. Idling engines, drunk vision, building earthquakes, low-health unease. Opens at 3. |
| Stop Jitter | (none) | Stops the jitter wobble. |
| Tilt To | `degrees` (float), `duration` (float) | Eases the camera roll to an angle and HOLDS it - lean into a drift, a hill, a dutch angle. Tilt back to 0 to level out. Opens at 6, 0.3. |
| Zoom By Percent | `percent` (float), `duration` (float) | Smoothly zooms the camera (100 = no change, 150 = zoom in 1.5x, 50 = zoom out). Clamped to the min/max zoom knobs. Opens at 150, 0.4. |
| Zoom To Position | `world_position` (Vector2), `percent` (float), `duration` (float) | Zooms in while gliding the camera so a world position becomes the screen centre - frame a spot in one action. Opens at 150, 0.4. |
| Zoom Toward Point | `world_position` (Vector2), `percent` (float), `duration` (float) | Zooms while keeping a world position pinned under the same screen spot (mouse-wheel-to-cursor style) - great for strategy/map zoom. Opens at 150, 0.4. |
| Squash & Stretch | `stretch` (float), `duration` (float) | Pops the host (Node2D or Control) with a volume-preserving stretch that springs back elastically over `duration`. Positive = stretch tall (a jump), negative = squash wide (a landing). Opens at 0.3, 0.4. |
| Set Host Tint | `color`, `strength` | Blends the host's colors toward the tint (0 = untouched, 1 = fully the color) - the object tint with strength as the opacity dial. |
| Clear Host Tint | (none) | Back to the host's own colors. |
| Set Screen Tint | `color`, `strength` | Washes the whole screen with a color at Strength opacity - damage red, poison green, flashback sepia. |
| Fade Screen Tint | `seconds` | Fades the screen tint to nothing - the damage-flash pattern (Set red 0.4, Fade 0.3). |
| Clear Screen Tint | (none) | Removes the wash instantly. |
| Spring Squash | `stretch` (float) | Pops the host with a volume-preserving stretch that springs back via a real spring (the stiffness/damping knobs) - bouncier and more organic than Squash & Stretch, and it needs no duration. Opens at 0.3. |
| Slowmo | `target_scale` (float), `hold_duration` (float), `duration_clock` (String) | Eases `Engine.time_scale` down to `target_scale`, holds for `hold_duration`, then eases back to normal. `duration_clock` picks `realtime` or `gametime` for the hold. Fade curves are Inspector knobs. Opens at 0.15, 0.25, realtime. |
| Clear Slowmo | (none) | Cancels any slowmo and snaps `Engine.time_scale` back to 1.0 immediately (call on scene exit if a slowmo might still be running). |
| Hitstop | `freeze_duration` (float), `freeze_scale` (float) | The punchy hit-pause on a connecting blow: freezes `Engine.time_scale` (0 = full stop) for `freeze_duration`, then snaps back to what it was. Ignores repeat hits already mid-freeze and pauses any active Slowmo. Opens at 0.06, 0.0. |
| Flash | `color` (Color), `seconds` (float) | Pops the host to a solid color, then fades back to how it looked (tints included) - THE damage-hit read. Fire with Hitstop + Shake for a complete hit-confirm. Opens at white, 0.12. |
| Start Blinking | `times_per_second` (float), `min_alpha` (float) | Strobes the host's opacity (full / faint) - invulnerability frames, low-health warnings, interactable highlights. Runs until Stop Blinking. Opens at 8, 0.15. |
| Stop Blinking | (none) | Stops the blink and restores the host's opacity. |
| Punch Scale | `strength` (float), `duration` (float) | Kicks the host's scale up (or down, negative) and springs back elastically - button pops, pickups, flinches, beat pulses. Opens at 0.25, 0.35. |
| Punch Rotation | `degrees` (float), `duration` (float) | Kicks the host's rotation and springs back - wobbling signs, chest jolts, portrait reactions. Opens at 8, 0.35. |
| Punch Position | `offset` (Vector2), `duration` (float) | Kicks the host's position and springs back - knockback reads, UI nudges, shoves away from an attacker. Opens at (6, 0), 0.35. |
| Kick Camera Away From Point | `world_position` (Vector2), `strength` (float) | Kicks the camera AWAY from a world position (an explosion, a hit source) and springs back - Recoil's directional sibling when you know the cause's location. Opens at 14. |
| Start Ghost Trail | `stamps_per_second` (float), `fade_seconds` (float), `tint` (Color) | Stamps fading afterimages of the host's sprite behind it - dashes, teleports, speed power-ups. Works on a Sprite2D/AnimatedSprite2D host or the host's first Sprite2D child. Opens at 20, 0.4, translucent white. |
| Stop Ghost Trail | (none) | Stops stamping (the ghosts already out finish fading). |
| Pulse Vignette | `strength` (float), `color` (Color), `seconds` (float) | Darkens the screen edges to a color, then fades back out - taking damage, a near miss. Opens at 0.6, dark red, 0.5. |
| Chromatic Kick | `strength` (float), `seconds` (float) | Splits the screen's color channels for an instant and settles back - the AAA impact frame. Opens at 0.5, 0.25. |
| Chromatic Shake | `magnitude` (float), `duration` (float), `mode` (String), `angle_degrees` (float) | Shakes the screen's color channels apart along a direction that MOVES - the Shake you feel, on the screen instead of the camera. A reducing shake falls to nothing over the duration; a constant one holds and then stops dead. An angle below zero lets the split wander with the same noise the camera shake uses; an angle pins the line and lets only the amount breathe. Firing again restarts it, slow motion glides it, a hitstop freezes it, and no flashing halves it. Opens at 12, 0.3, reducing, -1. |
| Stop Chromatic Shake | (none) | Takes the chromatic shake off the screen at once - the way out of a constant one, and the way to end a reducing one early. |
| Set Speed Lines | `intensity` (float) | Radial anime-style speed streaks that HOLD until you set 0 - sprints, dashes, adrenaline. Opens at 0.5. |
| Play Sound Varied | `path` (String), `pitch_jitter` (float), `volume_jitter_db` (float) | Plays a sound with a random pitch/volume wobble - the #1 trick against repetitive footsteps, hits, coins, clicks. Opens at 0.08, 2. |
| Play Sound With Intensity | `path` (String), `intensity` (float) | Plays a sound scaled by a 0-1 intensity: quiet and low when light, full and bright when heavy - drive it, Shake, and Punch Scale from ONE hit-power value. Opens at 0.5. |
| Count To | `ticker_name` (String), `target` (float), `duration` (float) | Eases a named display value toward a target - scores and gold ROLL instead of snapping. Read it with the Ticker Value expression. Opens at score, 100, 0.6. |
| Set Ticker | `ticker_name` (String), `value` (float) | Sets a display value instantly (cancelling any roll) - initialise at 0, or snap on reset. |
| Moment | `moment_name` (String), `strength` (float) | Plays a moment - a whole beat of feedback written down as a file: a hit's shake and freeze and flash, a win's swell, danger draining the colour out. The strength scales every amount a player sees, so a light hit and a heavy one are one moment at two numbers. Six starters ship beside the pack. Opens at impact, 1. |
| Define Moment | `moment_name` (String), `moment` (Resource) | Points a name at a moment file, for the whole game: every Juice node's Moment row finds it afterwards. Use it for a moment kept elsewhere in the project, or to swap which file a name means (a boss fight that hits harder). An empty slot takes the name away again. |
| Play Moment At | `moment_name` (String), `strength` (float), `from` (Node), `within` (float), `falloff` (String) | Plays a moment WHERE it happened, so a far explosion is felt less than a near one. The strength falls off between that place and the edge of the range, and a moment outside the range does not play at all. Leave the range at 0 and it plays everywhere at full strength, exactly as Moment does. Opens at impact, 1, 600, linear. |
| Set Moment Strength | `value` (float) | Turns every moment this node plays up or down by one number - a quiet scene at 0.4, a boss fight at 1.5, an accessibility setting at whatever the player chose. The moments themselves are untouched. Opens at 1. |
| Moment Step | `verb` (String), `amount` (float), `effect` (String), `seconds` (float), `strength` (float) | Plays ONE step of a moment with no file behind it - the same step a moment file holds, played by the same code. Use it to write a beat straight into a sheet, or as the step of a Moment block. Opens at shake, 0.4, 0, 1. |
| Play Moment Backwards | `moment_name` (String), `strength` (float) | Plays a moment from its LAST step to its first - a hover-out is the hover-in read the other way. Every step is played either way, and the amounts are scaled and held to the no-flashing ceiling exactly as they are forwards. Opens at hover, 1. |
| Revert Moment | `moment_name` (String) | Turns a moment that is still playing around from WHERE IT IS: every value its steps wrote walks home over the beat's own length, and the steps that cannot be undone are stepped over. Opens at hover. |
| Skip Moment To End | `moment_name` (String) | Ends a moment now, on the values it would have finished on: a held effect lands at full strength, a freeze lets time go, a shake settles. Fires On Moment Skipped, then On Moment Finished with Moment Was Cut Short true. Opens at intro. |
| Restore Moment Values | `moment_name` (String) | Puts back every value a moment moved, to what it was the first time that moment touched it. Leave the name empty and every moment this node has played is put back - what a scene wants on the way out. |
| Shake Channel | `channel` (String), `magnitude` (float), `seconds` (float) | Says one shake to a whole channel: everything listening on it shakes, and nothing else hears a thing. A channel is a GROUP, so a quake reaches the props and a hit reaches the HUD with no reference between them. Opens at props, 0.5, 0.6. |
| Listen On Channel | `channel` (String), `shakes` (String) | Makes this node a listener on that channel, and says what it shakes when the channel speaks: the camera, this node, or the screen. One answer per node, for every channel it listens on. Opens at props, this node. |
| Stop Listening On Channel | `channel` (String) | Takes this node off a channel and settles it back to the pose it was found in. Every other channel it listens on is left alone. Opens at props. |

### Conditions

| Condition | Parameters | Description |
|---|---|---|
| Is Shaking | (none) | Whether the camera is currently shaking (trauma is above zero). |
| Is Hitstopped | (none) | Whether a hitstop freeze is active right now. |
| Is Chromatic Shaking | (none) | Whether a chromatic shake is running right now - true from the row that fires it until the duration is up or Stop Chromatic Shake takes it off. |
| Moment Is Playing | `moment_name` (String) | Whether a moment is still in the air on this node - between its first step and the end of its longest one. Leave the name empty to ask about any moment at all. |
| Moment Is Reverting | `moment_name` (String) | Whether a moment is walking back to where it started rather than playing forwards - so a hover-in row can refuse to fire again while the hover-out is on its way home. |
| Moment Was Cut Short | `moment_name` (String) | Whether the LAST play of this moment did not run its course - it was skipped to the end, or reverted. Ask it inside On Moment Finished. Opens at intro. |

### Expressions

| Expression | Parameters | Returns | Description |
|---|---|---|---|
| Trauma | (none) | float | The current trauma level, 0 to 1 - drive a rumble strength or a shaking HUD element from it. |
| Ticker Value | `ticker_name` (String) | float | What a ticker currently SHOWS - the eased value Count To is rolling. Print or draw this instead of the real variable. |
| Chromatic Shake Magnitude | (none) | float | How wide the split is right now, in pixels: the magnitude after the falloff, the wander, the no-flashing halving and the player's effect-strength dial - the width the screen is showing. Zero when nothing is shaking - drive a rumble or a HUD wobble from it and the whole hit reads as one thing. |
| Moment Strength | (none) | float | The number every moment this node plays is scaled by - what Set Moment Strength last wrote, and 1 until it has been written. |
| Moment Progress | `moment_name` (String) | float | How far through a moment this node is, 0 at its first frame to 1 at its last. A moment that is not playing answers 0. |
| Moment Elapsed | `moment_name` (String) | float | How many seconds a moment has been playing. Draw a bar over a long beat, or hold a row back until a beat is a certain way in. |
| Moment Step Name | `moment_name` (String) | String | What the LAST step of a moment was called - its own label when it has one, else the word it is made of. The same name On Moment Step carries. |

### Triggers

| Trigger | Fires when |
|---|---|
| On Shake Stopped | The last shake of either kind has ended and the camera settles back to rest, or Stop Shake ended a shake. |
| On Tilt Finished | A Tilt To ease reaches its target angle. |
| On Flash Finished | A Flash has faded back to the host's own look. |
| On Punch Finished | A Punch Scale / Rotation / Position has sprung back to rest. |
| On Ticker Finished | A Count To roll lands on its target (carries the ticker's name). |
| On Zoom Finished | Any of the three zoom actions finishes its glide. |
| On Squash Finished | A Squash & Stretch tween or a Spring Squash spring settles back to rest. |
| On Slowmo Finished | Slowmo has ramped back to normal time scale. |
| On Hitstop Finished | A hitstop freeze ends and the previous time scale is restored. |
| On Moment Started | A moment opens on this node (carries the moment's name). |
| On Moment Step | One step of a moment is taken (carries the moment's name and the step's own name). |
| On Moment Skipped | A Skip Moment To End cuts a beat short (carries the moment's name). |
| On Moment Finished | A moment is over (carries the moment's name and whether it was cut short). |

### Inspector properties

| Property | Type | Default | Range |
|---|---|---|---|
| `max_offset` | Vector2 | `(24, 16)` | any |
| `max_roll_degrees` | float | `3.0` | 0.0 - 30.0 |
| `shake_decay` | float | `1.4` | 0.1 - 10.0 |
| `shake_frequency` | float | `25.0` | 1.0 - 60.0 |
| `min_zoom` | float | `0.2` | 0.05 - 1.0 |
| `max_zoom` | float | `5.0` | 1.0 - 16.0 |
| `slowmo_fade_in_trans` | String | `sine` | linear, sine, quad, cubic, expo, circ, back |
| `slowmo_fade_in_ease` | String | `out` | in, out, in_out, out_in |
| `slowmo_fade_out_trans` | String | `sine` | linear, sine, quad, cubic, expo, circ, back |
| `slowmo_fade_out_ease` | String | `in` | in, out, in_out, out_in |
| `slowmo_fade_in_secs` | float | `0.15` | 0.0 - 2.0 |
| `slowmo_fade_out_secs` | float | `0.35` | 0.0 - 2.0 |
| `squash_stiffness` | float | `250.0` | 1.0 - 1000.0 |
| `squash_damping` | float | `0.6` | 0.0 - 1.0 |
| `recoil_recovery` | float | `140.0` | 10.0 - 2000.0 |
| `screen_fx` | ScreenFx node | none | the Screen FX this node's moments play on; empty is the first one in the scene |

All camera effects (shake, recoil, bob, jitter, tilt) sum around ONE captured rest pose, so they
compose freely - a recoil during a shake during a head bob just works, and the camera is handed
back exactly where it started once everything settles. For a `Camera3D`, use the **Juice 3D**
pack - the same vocabulary, plus FOV punch/zoom and lean.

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

- `$JuiceBehavior.max_offset` inserts the **Max Offset** entry straight into any expression
- `$JuiceBehavior.max_roll_degrees` inserts the **Max Roll Degrees** entry straight into any expression

The `$JuiceBehavior` token stays selected after insert, so retargeting to your child's actual name
is one keystroke, or a node drag. Attaching this behaviour at runtime instead? Set **Behaviour
lookups** in **EventSheets Settings** to `get_node_or_null` and the same entries insert as
`get_node_or_null("JuiceBehavior")` chains. These find the child only by that name, and a child added from code
gets a name such as `@Node@3` unless you give it one: set its `name` to `JuiceBehavior` before `add_child()`, or
put the running node's real name in the entry. While **Live Values**
streams from a running game, the list is read from the running node, so a behaviour attached at
runtime appears under its real name. With your node selected in the Scene dock, or its scene open,
the list is read from that node's own children before you press Run.

## Use cases

Each example places the ACEs on a node that carries a `JuiceBehavior`. Camera effects reach the active camera; squash effects animate the node named.

### 1. Screenshake on every hit

The classic. A small Shake per hit stacks into a rising rumble and decays on its own, so you never manage a timer.

```
On Enemy Took Damage
  -> Enemy | JuiceBehavior: Shake  0.3
```

Because trauma clamps at 1, a flurry of hits builds to a hard shake and then settles as `shake_decay` bleeds it off.

### 2. Jump and land squash on a platformer

Stretch the character tall as it leaves the floor, squash it wide the moment it lands. Spring Squash needs no duration, so both are one row.

```
On Player Jumped
  -> Player | JuiceBehavior: Spring Squash  0.35

On Player Landed
  -> Player | JuiceBehavior: Spring Squash  -0.45
```

Positive stretches tall, negative squashes wide; the spring back is shaped by `squash_stiffness` and `squash_damping` in the Inspector.

### 3. Finisher slow motion

Drop the whole game to a crawl for a beat on a killing blow, then let it ease back on its own.

```
On Enemy Killed
  Condition: Enemy  Is Last Enemy
    -> Player | JuiceBehavior: Slowmo  0.15, 0.4, realtime
```

The hold is measured in `realtime` so a 0.4-second hold really lasts 0.4 seconds of your life, not 0.4 of scaled game time.

### 4. Hitstop on a connecting blow

The tiny freeze that sells a hit. Fire it the instant a strike lands.

```
On Sword Hit Enemy
  -> Player | JuiceBehavior: Hitstop  0.06, 0.0
```

A full stop (`freeze_scale` 0) for 60 milliseconds. A second Hitstop during the freeze is ignored, so overlapping hits do not stack the pause.

### 5. Zoom punch-in on a special move

Punch the camera in as a special charges, then let On Zoom Finished cue the release.

```
On Special Triggered
  -> Player | JuiceBehavior: Zoom By Percent  150, 0.3

On Zoom Finished
  -> Player: release special beam
```

Zoom in to 1.5x over 0.3 seconds; the result is clamped to `max_zoom` so it never overshoots.

### 6. Frame a boss on spawn

Glide the camera so the boss ends up centred while zooming in a touch, in one action.

```
On Boss Spawned
  -> Camera | JuiceBehavior: Zoom To Position  Boss.global_position, 130, 0.8
```

Zoom To Position both zooms and recentres, so you frame the arrival without a separate camera move.

### 7. Zoom back out to reveal the arena

After the intro, pull the camera back out. A percent below 100 zooms out.

```
On Zoom Finished
  Condition: GameState  Is Boss Intro
    -> Camera | JuiceBehavior: Zoom By Percent  70, 1.0
```

Chaining off On Zoom Finished sequences the pull-back right after the punch-in with no timer.

### 8. Strategy map zoom toward the cursor

On a map or RTS view, keep the world point under the mouse pinned as you zoom - the wheel-to-cursor feel.

```
On Mouse Wheel Up
  -> Camera | JuiceBehavior: Zoom Toward Point  Mouse.world_position, 120, 0.15
```

Zoom Toward Point anchors the passed world position under the same screen spot, unlike Zoom To Position which recentres on it.

### 9. UI button pop

Attach the behavior to a `Control` and pop it when pressed. The pivot is centred for you, so the button scales from its middle.

```
On Button Pressed
  -> StartButton | JuiceBehavior: Spring Squash  0.25
```

The same behavior works on any `Control` - a panel that slides in, an icon that reacts to a hover.

### 10. Chain hitstop into slow motion for a big finisher

Freeze on impact, then, when the freeze ends, drop into slow motion for the follow-through.

```
On Finisher Landed
  -> Player | JuiceBehavior: Hitstop  0.12, 0.0

On Hitstop Finished
  -> Player | JuiceBehavior: Slowmo  0.2, 0.5, realtime
```

Hitstop pauses any running Slowmo, and here it hands off cleanly by starting the Slowmo only after On Hitstop Finished.

### 11. Explosion shake scaled by distance

A nearby blast rocks the screen, a distant one barely registers. Feed a distance-based strength into Shake.

```
On Explosion
  -> Player | JuiceBehavior: Shake  clamp(1.0 - Player.global_position.distance_to(Explosion.global_position) / 500.0, 0, 1)
```

The expression falls off with distance, so the same event gives near and far explosions different weight.

### 12. Pin the effects to a specific camera

In split screen or a custom rig, tell Juice which camera to drive instead of the auto-found one.

```
On Ready
  -> Player | JuiceBehavior: Use Camera  "../CameraRig/PlayerCamera"

On Player Damaged
  -> Player | JuiceBehavior: Shake  0.4
```

Once Use Camera is set, every Shake and Zoom targets that camera. Leave Use Camera out entirely and Juice targets whatever camera is active.

### 13. Rumble strength from the Trauma expression

Match a controller rumble or a shaking HUD element to the camera by reading Trauma each frame.

```
Every 0.05 seconds
  Condition: Player | JuiceBehavior  Is Shaking
    -> Input: start rumble at strength Player | JuiceBehavior.Trauma
```

Is Shaking gates the loop so you only push rumble while the camera is actually moving, and Trauma gives the matching intensity.

### 14. Charge-up pulse

Squash the host a little on each tick while a charge is held, building an anticipatory pulse before the release.

```
Every 0.2 seconds
  Condition: Player  Is Charging
    -> Player | JuiceBehavior: Spring Squash  0.15
```

Each pulse springs back before the next, so a held charge reads as a rhythmic breathing rather than a single pop.

### 15. Clean up slowmo on a scene change

If a slowmo could still be running when you leave a scene or open a menu, snap the time scale back so the next scene is not stuck slow.

```
On Level Exit
  -> Player | JuiceBehavior: Clear Slowmo
```

Clear Slowmo cancels the ramp and forces `Engine.time_scale` back to 1.0 immediately.

### 16. Elastic pop for a pickup

Use the tween Squash & Stretch when you want a fixed-duration, snappy elastic pop rather than a spring that settles on its own.

```
On Coin Collected
  -> Coin | JuiceBehavior: Squash & Stretch  0.5, 0.3

On Squash Finished
  -> Coin: queue free
```

Squash & Stretch runs over the `duration` you pass and fires On Squash Finished when the elastic settle completes, a clean hook to remove the coin.

---

### 17. Gun recoil that climbs under sustained fire

Each shot kicks the camera up 12 pixels; the spring-back is slower than the fire rate, so holding the trigger walks the view upward exactly like a real spray pattern.

```
On Shoot
  -> Player | Juice: Recoil  -90, 12
```

### 18. Footsteps you can feel

Bob while moving, stop when idle - two rows and the camera walks with the character.

```
On process
  Condition: Player  is moving
    -> Player | Juice: Start Head Bob  6, 2.2
  Else
    -> Player | Juice: Stop Head Bob
```

### 19. A drift lean

Tilt into the corner while drifting, level out on exit - the roll eases both ways.

```
On Drift Started
  -> Car | Juice: Tilt To  8, 0.3

On Drift Ended
  -> Car | Juice: Tilt To  0, 0.4
```

### 20. Low-health unease

A permanent subtle wobble below 25% health that vanishes on heal - jitter never decays, so it reads as a STATE, not an event.

```
On Health Changed
  Condition: Player.health < 25
    -> Player | Juice: Start Jitter  2
  Else
    -> Player | Juice: Stop Jitter
```

### 21. One row for every hit in the game

Instead of four rows on each of ten hit events, play the same moment and change one number.

```
On Enemy Hit
  -> Enemy | JuiceBehavior: Moment  "impact"  1.0

On Enemy Grazed
  -> Enemy | JuiceBehavior: Moment  "impact"  0.35
```

When the game's feel changes, you retune `impact.tres` once instead of editing twenty rows.

### 22. Danger held, then let go

The pressure comes on while the player is in trouble, and comes off when they are not - two rows and
no per-frame logic.

```
On Health Dropped Below 25
  -> Player | JuiceBehavior: Moment  "danger"  1.0

On Health Healed Above 25
  -> Player | JuiceBehavior: Moment  "calm"  1.0
```

`danger` holds the vignette and the drained colour where they land; `calm` walks all of it back over
a second.

### Other use cases

**Rhythm-synced pulses.** Fire a small Spring Squash on the album art or the whole HUD panel on every beat, and a slightly larger one on downbeats. The spring settles before the next beat at sensible tempos, so the interface breathes with the music using no tween code.

**Speed-sensitive racing cameras.** Map the car's velocity to Zoom By Percent so the view pulls back as speed climbs and tightens when braking, with the min/max zoom knobs keeping it sane. A nitro burst layers a quick Recoil kick backwards for the launch feel.

**Earthquake set pieces.** A collapsing mine or a rumbling titan approach is Start Jitter at low amount, escalated by re-calling it with bigger values as the scene builds, then Stop Jitter when the dust settles. Unlike Shake it never decays, so the ground keeps trembling exactly as long as the script says.

**Pinball table feedback.** Bumpers fire a tiny Shake, slingshots add a touch more, and a jackpot ramps a Zoom By Percent punch on the playfield camera - the trauma model sums a fast multiball into one satisfying rumble instead of discrete twitches. Nudging the table is a single Recoil in the shove direction.

**Jackpot celebrations.** A slot-machine or wheel-spin minigame lands its top prize with a chained beat: Hitstop the reels the instant the third symbol locks, then On Hitstop Finished rolls into a short Slowmo while coins burst and the camera Zoom To Position frames the payout counter.

## Tips and common mistakes

- **Keep it off a physics body.** This pack changes the position and scale of the node it moves every frame, and a `RigidBody2D` is moved by the physics engine too, so the two fight: the body jitters, snaps back or passes through walls. Under one it still does what it does, but says so once in the Debugger's Errors tab, naming the node. Put it on a node that is not a physics body, such as the `Sprite2D` inside the body, or move the body with Apply Central Impulse or its linear velocity instead.
- **A moment is a file, so edit the file.** The six starters are yours: open `impact.tres` and change
  the numbers rather than adding rows around the Moment call. If you want two feels, duplicate the
  file rather than branching in the sheet.
- **Strength scales what a player sees, and only that.** A shake, a flash, a pulse and a punch all
  scale with the number on the row. A slowmo's time scale, a hitstop's freeze and a zoom's percentage
  do not - doubling those would not mean twice as much of anything, and a moment at 0.5 would break
  in a way you could not read off the file.
- **The screen steps want a Screen FX layer.** `pulse` and `hold` draw on the Screen FX post stack.
  Add `screen_fx.tscn` to the scene once and every moment that touches the screen works; without it a
  vignette pulse falls back to this pack's own overlay and the rest go quiet.
- **`hold` leaves the effect where it lands.** That is the point of it - `danger` is meant to stay on.
  Play `calm` (or your own version of it) to take it off again; a held effect at strength 0 costs
  nothing, so there is no need to remove it by hand.
- **Camera effects need an active Camera2D.** Shake and the three Zoom actions drive `get_viewport().get_camera_2d()`. If nothing is happening on Shake, confirm a `Camera2D` in the scene is set as current (or pin one with Use Camera). No camera means the action quietly does nothing.
- **Squash acts on the host, not the camera.** Squash & Stretch and Spring Squash scale the node the behavior is attached to. Put the behavior on the exact sprite or `Control` you want to pop - attaching it to a parent and expecting a child to move will not work.
- **Do not fight the shake by writing camera offset yourself.** The shake is additive on the camera's own offset and rotation and restores them when it settles. If your own code also writes `camera.offset` every frame, the two will overwrite each other. Let the follow logic set the base and let Juice add the shake on top.
- **Shake stacks, so keep per-hit strengths small.** Trauma clamps at 1, and a small `strength` per hit (say 0.2 to 0.4) builds naturally across a burst. Passing 1.0 on every hit pins it at maximum and you lose the sense of escalation.
- **Slowmo and Hitstop are global.** Both change `Engine.time_scale` for the whole game, not just this node. That is the point, but it means anything that must keep real-time speed (music, a realtime UI animation) needs its own handling. Hitstop already pauses a running Slowmo so the two do not compound.
- **Pick the right clock for a Slowmo hold.** `realtime` measures the hold in wall-clock seconds regardless of the slowdown; `gametime` measures it in scaled game time, so a deep slowmo makes the hold feel much longer. Reach for `realtime` when you want a predictable beat length.
- **Always have a way back from a freeze or a slowmo.** A Hitstop restores the previous time scale on its own, and a Slowmo ramps back by itself, but if a scene can be torn down mid-effect, call Clear Slowmo on exit so you never leave the game stuck slow. Repeated Hitstop calls during a freeze are ignored, so you cannot accidentally trap yourself frozen.
- **Positive stretch is tall, negative is wide.** For a jump you usually want a positive `stretch` (tall and thin); for a landing you want a negative one (short and wide). Passing the wrong sign makes a jump look like a squash. The value is clamped to the -0.9 to 5.0 range.
- **Choose Spring Squash for organic, Squash & Stretch for timed.** Spring Squash settles on its own using the stiffness and damping knobs and reads bouncier; Squash & Stretch runs for the exact `duration` you pass and springs back elastically. Use the spring for character feel, the tween when you need a fixed-length pop that ends with On Squash Finished.
- **React to the finished triggers instead of guessing timing.** To sequence a beat after an effect, wire On Zoom Finished, On Squash Finished, On Slowmo Finished, On Hitstop Finished or On Shake Stopped rather than an approximate `Every N seconds`. The triggers fire exactly when the effect ends, so chained sequences stay in sync.
