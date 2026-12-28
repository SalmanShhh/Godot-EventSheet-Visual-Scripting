# Juice Player - The List Of Juice Cards An Object Carries

Juice Player is a Godot EventSheets node you add under any object so that object carries its own beat of game feel. You add a `JuicePlayer` as a child, fill its Inspector list with cards - a shake, a flash, a hold, a loop, a property walked to a value, a word said out loud - and one row plays the lot. The sheet's side never changes as the list is tuned: `Play Juice` is the same row on the day the list holds one card and on the day it holds twelve. The list holds the same steps a moment file holds, so a beat can be saved out as a file, shared with other objects, and loaded back. The strength on the play row scales every amount in the list, so a light hit and a heavy hit are one list at two numbers. A Juice node does one effect when a row asks; a Juice Player plays a list of juice cards, one after another. It was called Feedback Player before version 0.21.0, and a scene or script that still says `FeedbackPlayer` keeps working. It is a per-node behavior, not an autoload: every Action, Condition, Expression and Trigger targets the `JuicePlayer` living under the object you dropped it on.

---

## Table of Contents

1. [Where this pack shines](#where-this-pack-shines)
2. [Core concepts](#core-concepts)
3. [Setup](#setup)
4. [What a card can be](#what-a-card-can-be)
5. [ACE reference](#ace-reference)
6. [Reading it from expressions](#reading-it-from-expressions)
7. [Use cases](#use-cases)
8. [Tips and common mistakes](#tips-and-common-mistakes)

---

## Where this pack shines

- **One hit, felt everywhere.** An enemy's damage beat is a list on the enemy, played by one row, so the sheet says "it was hit" and the node says what that feels like.
- **Beats an artist can tune without opening a sheet.** The list is an Inspector list with a Play button on it. Somebody who never opens the event sheet can reorder cards, retime them and preview the result.
- **Buttons that respond.** A hover beat and a press beat on the same button, each one a player node, each one two rows in the sheet.
- **Weapons whose feel changes with the weapon.** One tuned beat, and one row that swaps the kick card out when the weapon changes. Everything else in the beat stays exactly as it was tuned.
- **Accessibility that costs one row per switch.** Cards belong to families, and a whole family can be silenced at once, on one object or on every player in a group.
- **Effect-strength sliders that keep the timing.** Scaling amounts leaves the beat the same length, so half strength is still the same beat rather than a shorter one.
- **Variety out of the list itself.** Three shake cards named `shake_a`, `shake_b` and `shake_c`, one row that ticks exactly one of them, and a repeated hit stops sounding repeated.
- **Charge-ups and holds.** A loop that goes round while the button is held, and a head parked on a card until the sheet says to let go.
- **Cutscene-safe beats.** A play that can be skipped to its end, stopped where it is, or reverted so everything it moved goes back the way it found it.
- **Squads and menus.** A group of players played at once so the whole squad flinches or every button in a menu bounces on one row.

---

## Core concepts

**A card is one felt thing.** Each entry in the list is a card: a word saying what it does, how much of it, an extra word for the two kinds that need one, and how long it lasts. That is the same four keys a moment file's step holds, which is what lets a list be saved out as a file and a file be loaded into a list without either being converted.

**The label is the whole addressing scheme.** Every row that names one juice card names it by its **label** - the name typed on the card, or, for a card nobody named, its own word. A list tuned in the Inspector and a list retuned by rows can never disagree about which step is meant, and a label that is not in the list is said out loud in a warning rather than quietly ignored.

**A play is a walk down the list.** The head starts at one end, takes each card, and moves on. Cards between two holds run at once, so a stretch of the list is as long as its slowest card. A **Hold** waits for the slowest card above it; a **Pause** waits a flat time whatever is still running. That is why the list has a duration at all, and it is the number `Juice Duration` answers.

**Strength multiplies twice.** The player's own `Strength` scales every amount in the list, and then the strength on the play row scales it again. One is the object's volume knob; the other is how hard this particular hit was.

**Families, not cards, are what a settings screen switches.** Every word belongs to a family: `audio`, `transform`, `camera`, `screen`, `scene`, `device`, `pause`, `loop` or `signal`. Muting a family skips every card in it without anybody having to find and untick cards one at a time.

**The felt words come from the Juice behaviour beside it.** The ten moment words - shake, hitstop, slowmo, flash, punch, zoom, shockwave, chromatic, pulse and the screen-effect hold - are played by the Juice node under the same object. A list of those words with no Juice behaviour beside it warns once and does nothing, rather than warning ten times a frame.

**A channel is a group.** `Play On Channel` plays every Juice Player in a named group at one strength. No references are held anywhere: the players join the group, and the row names the group.

**Edits copy, never write into a shared file.** A player whose moment-file slot is filled is playing a beat other objects may be playing too. The first edit row takes a copy of that beat into this list and lets the slot go, so the file is never changed underneath somebody else.

---

## Setup

**1. Add the node.** Add a plain `Node` as a child of the object that should carry the beat, and attach `JuicePlayer` to it (Create Node lists it as **JuicePlayer**; the `FeedbackPlayer` entry nested under it is the old name, kept so projects made before version 0.21.0 keep working). A node you add is called `JuicePlayer`, and you can name it after what it is for (`HitJuice`, `HoverJuice`): a row you place starts on the one Juice Player in the open scene, whatever it is called, and on `$JuicePlayer` when there are none or several. The player acts on its parent, so the parent is the object the beat is about.

**2. Put a Juice node beside it.** The ten felt words are played by the Juice behaviour, found beside the player (a sibling under the same parent, or a child of the player). Without one, the shake, flash and hitstop cards do nothing and the player says so once. Over a 3D view put a Juice 3D node beside it instead: it plays the shake, zoom, punch, flash, hitstop, slowmo and screen cards, and when both sit beside the player the one for 2D is used.

**3. Fill the list.** Select the player node and use **Add card** under the list. Each card gets a small tile in its family's colour, a drag handle, a fold arrow, a tick box, its label and a badge saying how long it takes. The head of the list counts the cards and adds up the longest path through them.

```
7 juice cards - 0.95 s total
  | Sound              hit_crunch      0.00 s
  | Punch Scale        1.3             0.30 s
  | Hold               until the above finish
  | Shake              0.4             0.20 s
  | Loop Start
  | Pulse Post Effect  chromatic 0.6   0.15 s     (unticked - skipped)
  | Loop Back          2 times         0.25 s
  Add card  |  Play  Stop  Skip  Debug view  Save as file  Load from file
```

**4. Play it from the sheet, once.** The row never changes again as the list is tuned:

```
Enemy: On damaged
  -> HitJuice | Juice Player: Play Juice  0.6
```

**5. Preview without running the game.** The strip of icon buttons sits under the cards; rest the pointer on one to read its name. The **Play** button samples the list in the editor and applies it to the object; **Stop** stops the preview and puts everything back as it was. Everything a preview may move (position, rotation, scale and colour, and each property a Tween Property card names) is written down first and put back on Stop, at the end of each pass and when the editor saves or runs the scene, so the scene's saved bytes are never the middle of a preview. It plays for real a shake, a punch, a tweened property, a Sound card, a Spring, Slow One Object, an Animation Parameter, a Chromatic Shake (its split is drawn over the editor's view) and the cards that move another node (the property of every node they point at is written down too), and shows the waits, Hitstop and Slowmo as time; a flash, a zoom and the screen effects are drawn by the running game, a signal runs your own code and another Juice Player runs its own list, so those are skipped and named. **Debug view** draws the timeline of the plan, a bar per card at the time it starts, which is how you see why the flash came late, and writes a line per card saying which of those it is. The play mark on a card head plays that one card alone, the card menu's **Play from here** plays it and everything under it, **Repeat the preview** plays again each time the list ends (reading the list as it is then; the game's own loop is the Loop tick on the node), and **Try at strength** plays at any strength. None of the three is saved. The line over the list says how long ONE pass takes: cards between two Pauses or Holds start together, so their times do not add up, and what a Loop Back or Loop repeats comes on top.

---

## What a card can be

![The Juice Player in the Inspector with its Cards (4) list: the first card, Shake, open to show its Amount, Seconds, Fade in and Fade out ticks and its curve, and under them its Timing fold open with Delay, Repeat, Every, Clock, Chance and Only at strength](../images/juice-player-cards-timing.png)

The three dots on a card open its menu: Duplicate, Cut, Copy, Paste, Paste over, Move to top, Move up, Move down, Move to bottom and Remove, then Play from here, then Show as rows, Show as GDScript and Open in Godot help.

![A card's menu open in the Inspector: Duplicate, Cut, Copy, Paste, Paste over, the four Move entries and Remove, then Play from here, then Show as rows, Show as GDScript and Open in Godot help](../images/juice-card-menu.png)

**The ten felt words**, played by the Juice behaviour beside the player: `shake`, `hitstop`, `slowmo`, `flash`, `punch`, `zoom`, `shockwave`, `chromatic`, `pulse` and `hold` (the screen-effect hold, titled **Hold Effect** on a card so it is not confused with the list's own Hold). Each carries an amount and a length; `flash`, `pulse` and `hold` also read the extra word, which is the colour a flash goes to and the name of the post effect a pulse or a hold reaches for.

![The Juice Player in the Inspector with its Grayscale card open: the Shape set to a circle from this object, Over, Colour returns over, Stay grey until told, Grows to and Edge softness, and a line saying a circle of grey grows to 800 pixels over 1 s](../images/juice-card-grayscale.png)

![The Position Shake card open under the Grayscale card: Node, Amount in pixels, Over, the Fade in and Fade out ticks, a custom curve with its bars, the Sideways, Up and down and Depth weights and Jumps a second](../images/juice-card-position-shake.png)

**In a 3D game put a Juice 3D node beside the Juice Player and the Shake card shakes the 3D camera.** The Shake card shakes the camera; Position Shake shakes one object.

**The Shake card has two ticks and a curve of your own.** **Fade in** makes the shake rise from nothing to its Amount, and **Fade out** (ticked on a new card) makes it go down to nothing, so a card with a tick shakes for exactly its Seconds and has the shape the ticks say: Fade out falls, Fade in rises, both swell and die away, neither holds the full amount and then stops. **Custom curve** takes a Godot Curve file picked with Godot's own resource picker: left to right is the time of the shake, how high the line is says how much of the Amount is felt, and while one is set it is the shape and the two ticks are greyed. **New Curve** in that picker asks where to save the file first, because the card keeps the file's uid and never a hidden copy, and clicking the curve opens it in the Inspector with Godot's own curve editor (save the curve file there to keep an edit). A small drawing under the fields shows the shape, and the editor's Play preview draws the same one. A Shake card saved before the ticks existed has none of those keys and shakes as it always did, by the Juice node's Shake Decay, and says so in one quiet line until you tick one. A timed shake adds to a Shake already running and to other timed shakes, up to the same top of 1; Stop Shake ends both kinds and fires On Shake Stopped once. The play's strength and the accessibility dial scale the amount, never the time. Save Moment File names these keys when it leaves them off, because a moment file holds no ticks. A project that keeps an older copy of the Juice pack, one that cannot shake for a length, is not offered the ticks.

**Four words that move the head** instead of being felt:

| Card | Fields | What it does |
| --- | --- | --- |
| **Pause** | Pause (default `0.25` s) | Waits this long before the next card, whatever the cards above are still doing. |
| **Hold** | Waits for (all the cards above, or one of them), Then wait (default `0.0` s) | Waits for the slowest card above to finish, then this long; or, with **Waits for** set to one card, for that card alone, so the others carry on beside what comes next. What is under a hold is what happens after the hit rather than during it. The head says how long it will wait, and the line under its fields says for which card. Typing `wait` in the Add box finds it, and Pause. |
| **Loop Start** | (none) | Marks where a Loop Back below sends the head. A list with no Loop Start loops back to its last Hold instead. |
| **Loop Back** | Pause (`0.25` s), Loop to last Hold (`true`), Loop to last Loop Start (`true`), Loops (`2`) | Moves the head back to the last Hold or Loop Start above, a number of times, pausing each time it lands. Shows **Loops left** counting down while the game runs. |

**Three that end or move a sound, or move a hand (Stop Sound, Fade Bus, Vibrate):** the player plays these itself too. None of them is felt in the editor; Debug view names each as skipped.

| Card | Fields | What it does |
| --- | --- | --- |
| **Stop Sound** | Sound card (one of the Sound cards above, or every sound of this player), Fade out (`0.0` s) | Stops the sound an earlier Sound card started, by that card's name, with a fade if you want one: a charge-up hum that ends on release. It belongs to the `audio` family. |
| **Fade Bus** | Bus, To (`-12` dB), Over (`0.3` s) | Moves a bus volume to a value over a time, and Restore Initial Values puts it back. A bus the project does not have is said once and left alone. It belongs to the `audio` family. |
| **Vibrate** | Weak motor (`0.5`), Strong motor (`0.5`), For (`0.2` s) | Rumbles every connected controller and buzzes a phone for the time, each motor scaled by the strength of the play. Does nothing on the web, and nothing when no controller is connected (it has been tried on a desktop with none, not on a real controller or a phone). It belongs to the `device` family. |

**Cards that point at something in the scene.** A card that acts on a node keeps the way to it as a node path written from this player, picked with Godot's own node picker, so a renamed or moved node is followed and a scene copied elsewhere still finds its nodes. A card that picks no node acts on the object this player is under. When a picked node is gone the card says so in quiet amber, and when the game runs a card that finds nothing says so once in the Output panel and does nothing: it never raises an error. Particles, Animation, Sprite Animation, Show or Hide, Squash And Stretch, Punch Position, Punch Rotation, Pop, Fade, Count To, Reveal Text, Fill Bar, Shader Value and a Tween Property card that points at another node play in the editor's preview, on the nodes they point at, and everything they moved is put back before the scene is saved. Look At, Rotate By, Rotate To, Rotation Shake, Draw Order For A Time and Light play there too, on the node they point at. Spawn Scene, the body cards, the collision cards, Remove Node, Switch Node On Or Off, Scene Look, Bus Effect For A Time, Grab Focus, Call Method, Emit Signal and Play Player are not shown in the editor, and Debug view says why.

| Card | Fields | What it does |
|---|---|---|
| **Particles** | Node, Do (restart, start, stop), Length (`0.4` s) | Restarts, starts or stops a particles node. Picking a one-shot node sets the length to its lifetime. `scene` family. |
| **Spawn Scene** | Scene, Drop it at (this object, a node), Node | Adds a copy of a scene to the running game, taking it from the object pool when that scene has a pool. `scene` family. |
| **Animation** | Player, Animation, Length (`0.4` s) | Plays a clip of an animation player, stretched to the card's length. Choosing a clip sets the length to the clip's. |
| **Sprite Animation** | Sprite, Animation, Length | The same for an animated sprite. |
| **Show or Hide** | Node, Do (show, hide, show for a time), For (`0.2` s) | Shows or hides a node, or shows it for a time. |
| **Tween Property** | Node, Property, From (where it is now, or a value), To, Over, Transition, Ease, Then come back, Add to the value | Walks any property of any node to a value of its own kind: a number, a colour or a vector. A card saved with only a property, a number and a time is the one-number tween on this object it always was. |
| **Squash And Stretch, Punch Position, Punch Rotation** | Stretch, Across and Down, Degrees; Over | Done by the Juice node beside the player, on the object the player is under. Put them on the sprite under a body, never on the body. |
| **Push** | Body, Direction (away from a node, the way it is moving, fixed), Speed, Scaled by strength | A RigidBody takes an impulse; a CharacterBody has the speed added to its velocity once and carries on moving itself, so a script that sets velocity every frame overwrites it. |
| **Force For A Time, Gravity For A Time, Freeze Body** | Body and the numbers | A force, a gravity scale or a hold on a RigidBody for a time, put back when the time is up or on Restore. Freezing is asked for at the end of the frame, the safe moment. |
| **Pop, Fade, Grab Focus, Count To, Reveal Text, Fill Bar** | Node and the numbers | Cards for a Control: scale from the middle, fade the modulate, take focus, count a label to a number (a plain number or a name from the game such as `GameState.score`), reveal letters over the length, glide a bar to a value. They change scale, colour and text, never position, because a container owns that. Reveal Text takes a speed in letters a second and sets the card's length to the label's text divided by it. |
| **Shader Value** | Node, Value, To, Over, Transition, Then come back, Only this object | Moves one value of the node's shader. With Only this object on, the node gets a copy of its material for the play and Restore gives it back, so the others that share the file are left alone. |
| **Emit Signal, Call Method** | Node, Signal or Method, and its values | Fire a signal or call a method of the picked node's script. Left on this player, Emit Signal says one word out of On Juice Signal as before. |

Play Player now picks the other player instead of asking for its name; an older card that typed a name still plays. A player will not play itself or one that is playing it.

### The Pulse card's screen effects

Pick the **Effect** on a Pulse card and it shows only the settings that effect takes. Picking one of these seven puts its starting numbers on the card. All of them are played by the scene's Screen FX layer, so its effect-strength dial and no-flashing choice hold them, and the card's strength scales **Amount** only. With the card's **Clock** on real time they count real seconds.

In a scene with two Screen FX, choose one in the player's **Screen Fx** property and every card of that player plays on it. A player in a scene that is spawned gets it from a row: `Set Screen Fx`.

| Effect | Settings | A use |
| --- | --- | --- |
| **Blur** | Amount (`2.0`, up to 6), Seconds (`0.3`) | A knock to the head, or a menu opening over the game. |
| **Directional Blur** | Amount (`12` pixels), Angle (`30` degrees), Seconds (`0.25`) | A dash or a sideways hit. |
| **Motion Blur** | Amount (`1.0`), Longest (`24` pixels), Seconds (`0.6`) | A boost, a fall or a whip pan: it smears the way the current camera moves, and a still camera shows nothing. |
| **Radial Blur** | Amount (`0.08`), From (this object, or the middle of the screen), Seconds (`0.3`) | A charge, a warp, or a big hit seen from where it landed. |
| **Invert** | Amount (`1.0`), Seconds (`0.08`) | The heaviest hit, or a world that turns wrong. With no flashing on the screen dims slowly instead. |
| **Ghosting** | Amount (`0.6`), Linger (`0.45` s until an old picture is nearly gone), Echo gap (`0.1` s between two of them), Seconds (`3.0`) | A strong drink, a flash grenade. It only shows when something moves. |
| **Double Vision** | Amount (`0.6`), Apart (`3` % of the screen width), Seconds (`3.0`) | A blow to the head. It shows while everything stands still too. |

A folded Pulse or Hold Effect card names its effect beside its time, as in `Ghosting - 3.00 s`. In a narrow Inspector the name is shortened or left out, and the time stays.

The other effects (vignette, film grain, scanlines, pixelate, colour grade, dither, fisheye, glitch, letterbox, bloom, saturate, desaturate) take an amount and a length. From code, `$JuicePlayer.post_effect_for("directional blur", 12.0, 0.25, 30.0)` plays one.

When a Pulse card is over, or Stop Juice, Restore Initial Values or Revert ends it, the screen has the strength and the settings it had before the card. A row that sets the strength of the same effect ends the card's pulse, and a setting a row changes meanwhile keeps the row's value if the effect was on before the card.

**Five that the player plays itself, because they are neither a moment word nor a wait (a sound, a value walked, a word said, another player played):**

| Card | Fields | What it does |
| --- | --- | --- |
| **Sound** | Stream (a file picked with Godot's resource picker, kept as its uid), Volume (dB), Random volume (dB), Pitch, Random pitch, Bus, Heard from (`here` or `everywhere`), Follows strength | Plays a sound when the list reaches the card, through one of four reusable voices on the player. Each play lands somewhere between the two ends of the random volume and pitch. Its length is the file's length at its pitch, it is muted with the `audio` family, and a card with no sound says so and plays nothing. Listen on the open card plays it alone in the editor. A moment file cannot hold it. |
| **Tween Property** | Property (`rotation`), To (`1.0`), Over (`0.2` s) | Walks one property of the object this player is under to a value, over a time. Restore Initial Values puts it back. |
| **Emit Signal** | Word | Says one word out of the player's **On Juice Signal** trigger, so a sheet can hang anything at all off a point in the list. |
| **Play Player** | Player, Strength (`1.0`) | Plays another Juice Player from inside this one, at a share of this play's strength. |
| **Pause Or Resume A Juice Player** | Player (empty is this player), Do (`pause`, `resume` or `toggle`) | Pauses, resumes or flips another Juice Player, or this one: a looping alarm that holds while a door is open. A paused list holds at the card it is on. It belongs to the `signal` family. |

**Cards that change the scene, the light, the look and the sound.** Thirteen cards act on a node, a light, the look of the scene or an audio bus for a time, and put it back by themselves. A card that changes something for a time writes down what it was before the FIRST card touched it and gives that back when the LAST card holding it is done, even when two cards (or two Juice Players) changed the same thing, so a shape that was switched off by a hit and again by a dodge cannot stay off for good. Stop Juice, Revert, Restore Initial Values and the player leaving the scene give everything back at once. A Skip To End leaves these cards out, because the skip is already past their time; Remove Node and the two turning cards do their whole job at once. Where Godot refuses a change in the middle of a physics step (a shape's disabled tick, a layer, a mask), the card makes it at the safe moment, so a list played from a collision is safe.

| Card | Fields | What it does |
|---|---|---|
| **Collision For A Time** | Shape, For (`0.5` s) | Switches a collision shape or polygon, in 2D or 3D, off for a time, then on again: the moment after a hit when nothing can hurt you. `scene` family. |
| **Collision Layer For A Time** | Body, Change (what it sees: mask, or what it is on: layer), Layer number (1 to 32), Switch it on, For (`0.5` s) | Takes a body or an area off a layer, or stops it seeing one, for a time (a ghost that walks through walls, a platform you drop through), or puts it on one. The layer is picked from a list of the thirty-two, each read as its number and the name Project Settings gives it (`3 - Walls`); a layer nobody named reads as its number. `scene` family. |
| **Remove Node** | Node (empty is this object), After this list ends (ticked) | Frees a node, or hands it back to its object pool when it came from one. After the list ends is ticked to begin with, so the sound and the particles of a death are not cut off with it; a node that holds this player waits for the end whatever the tick says, because freeing it would end the list. A Stop before the end cancels it. `scene` family. |
| **Draw Order For A Time** | Node (empty is this object), Z index (`10`, between -4096 and 4096), For (`0.5` s) | Brings a 2D node in front of the rest, or sends it behind, for a time. Godot refuses a z index past 4096, so the number is held inside it. 2D only: a 3D node is drawn by its distance from the camera. `scene` family. |
| **Switch Node On Or Off** | Node (empty is this object), Do (off for a time, off, back on), Hide it, Stop its scripts, Disable its collision, For (`0.5` s) | Godot has no active tick, so this does the three things it means, each with its own tick: hidden, not processing, and the collision shapes under it disabled. A player under the node freezes with it while it is off. Restore puts the node back as it was. `scene` family. |
| **Look At** | Node (empty is this object), Look at, Over (`0.2` s) | Turns a node to face another over a time: in 2D the angle that points its right at it, in 3D the way Godot's own look at turns it, with the head up. A node at the same place as its target has nothing to face and says so once; a target straight above looks along the forward axis instead of flipping. `transform` family. |
| **Rotate By, Rotate To** | Node (empty is this object), Turn by or Turn to (`45` or `90` degrees), Over (`0.2` s) | Turns a node over a time. A 2D node and a Control turn by their rotation (a Control about its middle), a 3D node about its up axis. Rotate To takes the short way round. On the sprite or mesh of a physics body, never on the body: a RigidBody is refused with a plain message. `transform` family. |
| **Rotation Shake** | Node (empty is this object), Swing (`10` degrees), Over (`0.3` s), Fade in, Fade out (ticked), Custom curve | Wobbles the angle of a node, not its place, and settles it, with the same ticks and curve as the Shake card. The angle it had is put back exactly. A Camera2D that ignores rotation is told that the shake cannot be seen. `transform` family. |
| **Light** | Light (empty is this object), Energy (from where it is, or a number) to (`3`), Colour (from where it is, or a colour) to (orange), Over (`0.08` s), Go back (ticked), Back over (`0.2` s), Curve | Flares a light to a brightness and a colour and lets it go back: a muzzle flash. It works on PointLight2D, DirectionalLight2D, OmniLight3D, SpotLight3D and DirectionalLight3D, and reads the right property for each (`energy` and `color`, or `light_energy` and `light_color`). A light that was off is switched on for the flare (`enabled` in 2D, `visible` in 3D) and off again after. Energy and Colour each start as "From where it is", which is what every card saved before the starts existed does; type a number or pick a colour to begin somewhere else, and the flare goes back to where the light was. The card's length is the flare plus the time back. `scene` family. |
| **Scene Look** | Node (empty is the scene's WorldEnvironment), Value, To (`2`), Over (`0.1` s), Back over (`0.3` s) | Moves one value of the look of the scene to a number and back: the glow strength, and every value of the environment and the lens the Set rows can fade (brightness, contrast, saturation, exposure, fog and more). It works on the scene's own copy of the look, because an Environment is a file many scenes share: no other scene changes, nothing is written to disk, and the original is put back when the time is up. A value that does nothing until a switch is on (the glow, the colour adjustments, the fog) switches it on for the time. In 2D the glow needs a WorldEnvironment whose background is set to Canvas. Never shown in the editor. `screen` family. |
| **Bus Effect For A Time** | Bus, Way (muffle, dive, wash, switch an effect on, thin, crunch, echo, pan sweep, wobble, pitch), To, Delay (for echo), Effect number (for switch), For (`0.5` s), Back over (`0.2` s) | Holds an effect of an audio bus for a time and puts it back: a low-pass that muffles the world when you are hurt, a reverb in a cave. Muffle is a cutoff in hertz, dive a level in decibels (held between -80 and 24, so a number meant for a muffle cannot turn a bus up by 400), wash a share of reverb from 0 to 1; switch turns an effect that is already on the bus on and puts it back. A bus with no such effect gets one added at its end for the card, which moves none of the others; it is taken off again when the card's way back is done, on Stop and Restore, and when the player is freed, so the bus layout ends as it began. An effect that was on the bus already is moved and put back exactly, its switch too, and two cards that need the same effect share it until the last is done. The way back survives the player being freed. Never shown in the editor. `audio` family. |
| **Sound Speed** | Speed (`0.5`), For (`0.5` s), Back over (`0.3` s), Match Slowmo and Hitstop | Plays every sound of the game, music too, slower or faster for a time, then gives back the speed the game had. With Match Slowmo and Hitstop ticked the sound keeps to the game's time scale while the card holds, and Speed is not asked for. Stop, Restore and a freed player give the speed back too. Never shown in the editor. `audio` family. |

**Cards for springs, time and animation.** Three more cards, each saying plainly what Godot lets it reach.

| Card | Fields | What it does |
|---|---|---|
| **Spring** | Node (a 2D node, empty is this object), Property (`scale`), Kick, Damping, Swings a second | Kicks a value of a 2D node and lets the Spring node under it bounce it back to rest: a button that squashes when pressed, a sign that swings. The Kick is in the value's own kind, a number, a Vector2, a Vector3 or a colour, and in its own units a second (3 on a scale stretches it about a fifth of the way). Damping and Swings a second are the Spring node's own two numbers; left alone, the node's own are used. It needs a Spring node under the node, and a Control or a 3D node cannot be sprung: each says so in quiet amber. Stop settles the spring at rest at once, and Restore puts back the value from before the card. `transform` family. The play buttons swing the value in the editor the way the Spring node under it would. |
| **Slow One Object** | Node (empty is this object), Speed (`0.3`), For (`0.5` s) | Slows the animation players, animated sprites and particles at or under a node for a time, through their `speed_scale`, then puts it back. A line under the card lists what it found. Scripts of your own, and movement, keep their speed, because Godot has nothing to slow them with. The speed multiplies with Slowmo: half speed under a Slowmo of 0.5 is a quarter. `pause` family. The play buttons slow what is moving in the editor, such as particles that are emitting; with nothing moving there is nothing to see. |
| **Animation Parameter** | Animation tree, Parameter, To, Over (`0.2` s), Go back (ticked), Back over (`0.2` s) | Moves one parameter of an AnimationTree to a value and brings it back: a blend amount, a speed, a condition. It lists only the parameters the tree really has and lets you set: numbers, whole numbers, ticks and a Vector2, never a read-only time, the playback object of a state machine, or the timers a one-shot keeps for itself. A number or a Vector2 is walked; a tick or a whole number (a one-shot's request) is set and put back when the time is up. `transform` family. The play buttons move the parameter in the editor, and an active tree moves the scene with it. |
| **Chromatic Shake** | Amount (`12` px), Seconds (`0.3`), Ends (closes steadily, or holds then snaps shut), Direction (wanders, or along an angle), Angle (degrees, shown only for along an angle) | Pulls the red and the blue of the screen apart, one each way, along a direction, for a moment, and lets them close again: the colour fringe of a hit, a dash or a landing. Wandering turns the direction as it goes, the way the camera shake turns; an angle keeps it on one line and only lets it breathe. Closes steadily falls to nothing over the Seconds; holds then snaps shut keeps the full Amount and stops dead. It is played by the Juice node's own Chromatic Shake row, so the no-flashing choice halves it and the reduced-effects dial scales it exactly as it does the row, and the player's strength scales the Amount. A small picture under the fields draws the split and a sentence says how far it goes and when it is back together; a quiet amber line says when there is no Juice node beside the player. Beside a Juice 3D node it plays over the 3D view. Stop, Restore, Skip To End and a player leaving the scene put the colours together at once. `screen` family. The play buttons draw the split over the editor's view with the Juice node's own screen shader; without a Juice node beside the player nothing shows. |
| **Grayscale** | Grayness (`1`), Shape (whole screen, circle from this object, circle from a place on the screen), Over (`1` s), Colour drains over (`0.2` s), Colour returns over (`0.4` s), Stay grey until told, Across and Down the screen (for a screen place), Grows to (`800` px), Edge softness (`0.2`), Colour inside and grey outside | Puts the colour out of the whole screen, or out of a circle that grows from this object or from a place on the screen, or the other way round: a circle of colour in a grey world. It plays through the scene's Screen FX layer, so the no-flashing and reduced-effects choices hold it. Stay grey until told holds it for a death or a flashback, and Stop, a second Grayscale card of grayness 0 or Clear Grayscale ends it. In the editor the play button greys the object the player is under as a stand-in. `screen` family. |
| **Position Shake** | Node (empty is this object), Amount (`8` px, metres in 3D), Over (`0.4` s), Fade in, Fade out, Custom curve, Sideways, Up and down, Depth (3D), Jumps (`30` a second) | Shakes ONLY a node's position, never the camera, its angle or its size, and puts it back exactly: a crate, a door, a button. A node that moves meanwhile keeps its own motion and two at once add. A Juice node beside the player does it (a Juice 3D node for a 3D node). Played in the editor, and the scene is left as it was. `transform` family. |

**Learning Godot from a card.** A card is a shortcut, not a wall. Under each field that sets something Godot has, in small print, is its Godot name (`Light2D.energy`); hover it for a line on what it is, and the **?** beside it opens that member's page in Godot's own help. The card's menu has three more entries: **Show as rows** shows the line that adds this card from a sheet or from code (the Add Juice Card row, with the card as its value) and puts it on the clipboard; **Show as GDScript** shows the same effect written by hand in plain GDScript, ready to paste into the script of the object the player is under, and puts it on the clipboard; **Open in Godot help** opens the page of the first Godot name the card has. The GDScript is the plain version, and says so: the card also handles its strength, the accessibility setting, its timing and the way back that Stop and Restore use, none of which a pasted copy has. Nothing in it needs the plugin. The screen effects (Shockwave, Chromatic Kick, Pulse Vignette, Hold Effect) draw over the whole screen with a shader, and Stop Sound, Hold, Loop Start and Loop Back move the head of a list, so those have no short plain version and Show as GDScript is greyed for them.

**Selecting cards.** Click a card to select it, Shift+click for the run from the last click, Ctrl+click to add or take one out. **Alt+Up and Alt+Down** move the selected cards one place and keep them selected, so holding the key walks them (a card at the edge waits while the others move). Dragging a card carries its own line under the pointer, leaves its old place faint and draws a line where it will land; dragging a selected card moves the whole selection. A selected card is filled the way a selected row is in the Scene dock. Ctrl+C copies the selected cards, Ctrl+X cuts them, Ctrl+V pastes them under the last selected card (or at the end when none is selected, and nothing is replaced), Ctrl+D duplicates them in place and Delete removes them; each is one change, so one Ctrl+Z takes it back. A right click on a card opens its menu, which acts on everything selected when the card is part of the selection: Duplicate, Cut, Copy, Paste, Paste over, Move to top, Move up (Alt+Up), Move down (Alt+Down), Move to bottom, Remove, Play from here, Show as rows, Show as GDScript and Open in Godot help. The four moves act on everything selected when the card is part of the selection, and each is one change. Cards are copied as text, so select the other object, click in its list and paste: a card that pointed at a node by name may find no such node under the new object. Cards that start together sit on one faint band.

**The unfolded card.** Click a card's arrow and it opens: a line saying what that juice card does, **Active**, **Label**, the card's own fields drawn with the real drawers, a **Timing** foldout under them (closed until you open it), and, while the game runs, the values the play is writing back, greyed. The Timing foldout is the same on every card, including a card of your own: **Delay** in seconds, **Repeat** and **Every** (how many times it is felt and how far apart), **Clock** (Game time or Real time), **Chance** as a percentage, and **Only at strength** (from, to; the top empty means no limit). A grey line under the fold says what the numbers do ("Waits 0.05 s, then is felt 3 times, 0.08 s apart."), and a card whose timing is not the default shows a small clock mark on its head. Every one of those keys is absent until you change it, which is what keeps a plain card identical to a moment file's step, and they are the keys Set Juice Card Timing, Set Juice Card Chance and Set Juice Card Field write. A Delay and a Repeat hold up that card only; a Pause card holds up everything under it.

**A card of your own.** The cards that ship are words the player knows. When none fits, write one: a script that extends `JuiceCard`, anywhere in the project.

```gdscript
class_name ScreenFlashCard
extends JuiceCard
## Flashes the whole screen a colour.

## The colour to flash.
@export var colour: Color = Color.WHITE
## How long the flash lasts.
@export_range(0.0, 2.0, 0.01, "suffix:s") var seconds: float = 0.1


func play(target: Node, strength: float) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	var flash: ColorRect = ColorRect.new()
	flash.color = Color(colour, strength)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(flash)
	target.add_child(layer)
	await target.get_tree().create_timer(seconds).timeout
	layer.queue_free()
```

- **It lists itself.** A script with a `class_name` that extends `JuiceCard` appears in Add card under a **Yours** heading, named from the class (`ScreenFlashCard` reads Screen Flash, a closing Card is dropped), with the line under the class as its help. Delete the file and the card is gone from the box.
- **Its icon.** Every kind of card that ships has a small drawing in Godot's icon style (a camera shake is a box with tremble marks, a Sound card is a speaker), shown where the card is named: at the head of its line in the list, tinted with its family's colour where the small coloured square used to be, and beside its name in Add card, where the family headings keep their coloured square. A card of yours wears the icon its script names with `@icon("res://path/to/icon.svg")` on the first line, in the icon's own colours; a script that names none wears a plain blank-card drawing in the Yours colour, and a script that names an icon the project does not have wears that drawing too. A muted card's icon is quietened the way its name is. The drawings live in the pack's own `cards` folder, one svg per kind, so a project that has the pack has them; a project without the folder keeps the small coloured square.
- **The exports are the fields.** Each export is drawn with Godot's own editor for its type, as it would be in the Inspector: a colour button, a range with its suffix, a file picker, a drop-down for an enum. A `NodePath` export is the node picker the built-in cards use, kept as a path from the player so a renamed node is followed. The `##` line above an export is its tooltip, and the field is named as you wrote the variable.
- **`play(target, strength)` is the only function you must write.** `target` is the object the player is under and `strength` is the strength of this play. `length()` says how long the card takes so a Hold card and the length of the list can wait for it; a card that exports a number called `seconds` is that long without it. `stop()` is called when Stop Juice is pressed and `restore()` when Restore Initial Values is. The player hands itself over as `player` just before `play` runs, so a card that exports a `NodePath` finds its node with `player.get_node_or_null(path)`.
- **How it is saved.** A card of yours is one more entry in the same list: its class name, the address of its script and a key for each export. Moving the script file is safe, because the address is the file's uid, and renaming the class works too, because the card is found by its script first. When the script is gone the card stays in the list with the values it holds and does nothing, and the game says so once in the Output panel.
- **Rows reach it.** Add Juice Card, Replace Juice Card and Set Juice Card Field work on a card of yours by its label and its export names. Type the export's name in the field box of Set Juice Card Field (it offers the eight shipped names and takes any other the card holds); the word of a card and the script it holds are the two it refuses to change.
- **The preview.** Play in the editor runs a card of yours only when its script is marked `@tool`, which is Godot's rule for any script that runs in the editor, and Debug view says which. A tool card is told to `stop` and `restore` when the pass ends, so put back there whatever it changed.
- **As an event sheet.** `eventsheet_addons/juice/screen_flash_card.gd` is this same card written as a Custom Resource sheet that extends `JuiceCard`: two variables marked editable, a `play` function and a `length` function. It is the plain script above with nothing of the plugin in it but its version line, so a card written as code opens as a sheet and a card made as a sheet can be read, shared and edited as code. Copy the file and rename the class to make another card.

**When a card goes wrong.** Every message a running Juice Player prints in the Output panel names the player, the card's label and the reason, for example `the card "Spin" on HitJuice points at Crate, which has no property called "wobble", so it did nothing`, and says it once per card. Three more doors lead from the message to the cause:

- **The Doctor** reads every saved scene for a card that points at a node the scene does not have, or names a sound, scene or card script the project does not have, and files a warning for each (two short sentences: what it points at, and to pick it again). It reads the scene's saved bytes without instancing anything, so it finds a lost node without running the game, and it stays quiet about a path that leads into a scene instanced inside this one or out of this one, because those cannot be judged from the file.
- **Show its cards** is an entry on the right-click menu of a row that plays a Juice Player (Play Juice, Play Juice And Wait, Play Juice Backwards, written in the sheet or as a line of code the sheet shows as one). It opens the scene the sheet runs in if it is not open, selects that player and leaves the Inspector on its list. It is offered only when the scene the sheet runs in holds a Juice Player of that name.
- **Find what plays this** is the magnifier on the strip under the list. It lists the sheets of the project that play this player and opens the one you pick, or says in one quiet line that no sheet does.

---

## Juice from code

Every card is a thin reader of one typed function, so a line of hand-written GDScript reaches exactly the work a card does. Put a typed variable on the node and Godot's script editor lists every juice effect after the dot, each with named, typed arguments and a description; a misspelt name is a parse error, not a silent nothing.

```gdscript
extends Node2D

@onready var juice: JuiceBehavior = $Juice
@onready var player: JuicePlayer = $JuicePlayer
@onready var screen: ScreenFx = $ScreenFx

func _on_hit() -> void:
	juice.shake_timed(0.5, 0.4, false, true)          # a shake that lasts 0.4 s and dies away
	juice.shake_position(6.0, 0.3)                     # only this object's position, put back after
	player.pop($Sprite, 1.3, 0.15)                     # scale up from the middle and settle
	screen.grayscale_from(global_position, 700.0, 0.6) # colour drains out in a circle from here

func _on_death() -> void:
	screen.grayscale(1.0, 0.0, 0.8, 0.0, true)         # grey, and stay grey until told
```

**Why a typed variable matters.** `@onready var juice: JuiceBehavior = $Juice` tells Godot what `juice` is, so the editor can complete `juice.` and check every call before the game runs. `$Juice.shake_timed(...)` on its own is an untyped node: nothing is completed and a typo shows up as an error in the middle of play.

**What the functions return.** Nothing. Each effect is fire and forget: a handle to a tween would be empty whenever the target is missing, and waiting on an empty handle is a crash. When a script needs to wait, it waits the seconds it passed (`await get_tree().create_timer(0.4).timeout`), or plays a list with `await player.play_and_wait(1.0)`.

**When a target is missing.** A call on a Juice Player whose node is missing or the wrong kind says why once in the Output panel and does nothing; a card in a list says the same in its own words and tells On Juice Card Skipped.

**The picker.** These functions are for scripts. They are hidden from the sheet picker because the Add Juice Card row and the card list already reach them; Grayscale and Position Shake have their own rows as well.

| Card | Typed function | On |
|---|---|---|
| Shake (a plain amount) | `shake(strength)` | `JuiceBehavior`, `Juice3DBehavior` |
| Shake (with ticks or a curve) | `shake_timed(amount, seconds, fade_in, fade_out, curve, at_strength)` | `JuiceBehavior`, `Juice3DBehavior` |
| Position Shake | `shake_position(amount, seconds, fade_in, fade_out, curve, x_weight, y_weight, jumps_per_second)` (`z_weight` too in 3D); `shake_position(node, ...)` on a Juice Player | `JuiceBehavior`, `Juice3DBehavior`, `JuicePlayer` |
| Hitstop, Slowmo, Flash, Punch Scale, Zoom By Percent | `hitstop`, `slowmo`, `flash`, `punch_scale`, `zoom_by_percent` | the Juice nodes |
| Squash And Stretch, Punch Position, Punch Rotation | `squash_and_stretch`, `punch_position`, `punch_rotation` | the Juice nodes |
| Shockwave, Chromatic Kick, Pulse Vignette, Hold Effect | `shockwave`, `chromatic_pulse`, `pulse_post_effect`, `hold_post_effect` | `ScreenFx` |
| Chromatic Shake | `chromatic_shake(magnitude, duration, mode, angle_degrees)` | the Juice nodes |
| Grayscale | `grayscale(amount, seconds, fade_in, fade_out, stay)`, `grayscale_from(point, reach, seconds, amount, softness, colour_inside, fade_out, stay, in_screen)`, `clear_grayscale(seconds)` | `ScreenFx` |
| Tween Property | `tween_property(target, property, to, seconds, from, trans, ease_type, comes_back, relative)` | `JuicePlayer` |
| Emit Signal | `emit_signal_on(node, signal_name, args)`, `emit_juice_signal(word)` | `JuicePlayer` |
| Play Player | `play_player(other, at_strength)` | `JuicePlayer` |
| Sound, Stop Sound | `play_sound(stream, volume_db, pitch, bus, heard_from_here, label)`, `stop_sound(label, fade)` | `JuicePlayer` |
| Fade Bus | `fade_bus(bus, to_db, seconds)` | `JuicePlayer` |
| Vibrate | `vibrate(weak, strong, seconds)`, `vibrate_controller(controller, weak, strong, seconds)`, `vibrate_last_used(weak, strong, seconds)`, `vibrate_pattern(times, every, weak, strong, seconds, controller)` | `JuicePlayer` |
| Particles | `restart_particles(node)`, `start_particles(node)`, `stop_particles(node)` | `JuicePlayer` |
| Animation, Sprite Animation | `play_animation(player, animation, seconds)`, `play_sprite_animation(sprite, animation, seconds)` | `JuicePlayer` |
| Show Or Hide | `show_node(node)`, `hide_node(node)`, `show_node_for(node, seconds)` | `JuicePlayer` |
| Call Method | `call_method(node, method, args)` | `JuicePlayer` |
| Spawn Scene | `spawn_scene(scene, at)` | `JuicePlayer` |
| Push | `push_away_from(body, from, speed)`, `push_along_motion(body, speed)`, `push_towards(body, way, speed)` | `JuicePlayer` |
| Force, Gravity, Freeze | `force_for_a_time(body, force, seconds)`, `gravity_for_a_time(body, gravity_scale, seconds)`, `freeze_body(body, seconds)` | `JuicePlayer` |
| Pop, Fade | `pop(node, scale_to, seconds)`, `fade_node(node, alpha, seconds)` | `JuicePlayer` |
| Grab Focus | `focus_control(control)` | `JuicePlayer` |
| Count To, Reveal Text, Fill Bar | `count_label_to(label, to, seconds)`, `reveal_text(label, seconds, letters_per_second)`, `fill_bar_to(bar, to, seconds)` | `JuicePlayer` |
| Shader Value | `tween_shader_value(node, parameter, to, seconds, trans, comes_back, only_this)` | `JuicePlayer` |
| Collision For A Time, Collision Layer For A Time | `disable_collision_for(shape, seconds)`, `set_collision_bit_for(body, layer, on, seconds, as_mask)` | `JuicePlayer` |
| Remove Node, Draw Order | `remove_node(node, after_list)`, `draw_order_for(node, z_index, seconds)` | `JuicePlayer` |
| Switch Node On Or Off | `switch_node_off_for(node, seconds, hidden, processing, collision)`, `switch_node_off(...)`, `switch_node_on(...)` | `JuicePlayer` |
| Look At, Rotate By, Rotate To, Rotation Shake | `turn_to_face(node, target, seconds)`, `rotate_by(node, degrees, seconds)`, `rotate_to(node, degrees, seconds)`, `rotation_shake(node, degrees, seconds, fade_in, fade_out, curve)` | `JuicePlayer` |
| Light | `flare_light(light, energy_to, colour_to, seconds, comes_back, back_seconds, trans, ease_type, energy_from, colour_from)` | `JuicePlayer` |
| Scene Look, Bus Effect | `tween_scene_look(property, to, seconds, back_seconds, holder)`, `bus_effect_for(bus, how, to, seconds, back_seconds, slot, delay_ms)` | `JuicePlayer` |
| Sound Speed | `sound_speed_for(speed, seconds, back_seconds, follow_time)` | `JuicePlayer` |
| Pulse | `post_effect_for(effect, amount, seconds, angle, longest, from, real_time, linger, echo_gap, apart)` | `JuicePlayer` |
| Spring, Slow One Object | `kick_spring(node, property, kick, damping, frequency)`, `slow_object(node, speed, seconds)` | `JuicePlayer` |
| Animation Parameter | `tween_animation_parameter(tree, parameter, to, seconds, comes_back, back_seconds)` | `JuicePlayer` |
| Pause Or Resume A Juice Player | `pause_feedbacks()`, `resume_feedbacks()`, `toggle_juice_paused()` on the other player | `JuicePlayer` |
| A card of your own | `play(target, strength)` on your `JuiceCard` script | your script |
| Pause, Hold, Loop Start, Loop Back | none: they only move the head of the list; `play`, `stop`, `pause_feedbacks`, `hold_here`, `release_hold` and `set_loop_count` already do that from code | `JuicePlayer` |

A card dictionary is still accepted exactly as before (`add_feedback({...})`, a list saved in a scene or a moment file), and plays the same.

## ACE reference

All rows live in the **Juice Player** category and are read on the player node.

### Actions

| Action | Parameters | Description |
|---|---|---|
| Play Juice | `at_strength` (float, `1.0`) | Plays this node's list of juice cards and carries straight on with the rows under this one. The strength scales every amount in the list, so a light hit and a heavy one are one list at two numbers. |
| Play Juice And Wait | `at_strength` (float, `1.0`) | Plays the list and WAITS for the last card to finish - the rows under this one are what happens afterwards. Use it when the hit has to land before the death animation starts. |
| Play Juice Backwards | `at_strength` (float, `1.0`) | Plays the list from the far end, so the last juice card is felt first. The other half of a beat that has to undo itself - a door that opened, closing. |
| Play Juice On Channel | `channel` (String, `juice_players`), `at_strength` (float, `1.0`) | Plays every juice card player in a group at once, at one strength - the whole squad flinching, every button in a menu bouncing. Put the players in the group and name it here. |
| Stop Juice | (none) | Stops the play where it is and ends what its cards started, even when the list has already been walked: a shake, a slowmo, a hold on the clock, a tween part of the way, a sound, a force, the screen effect of a Pulse card. A value a card was moving stays where it had got to; Restore Initial Values puts it back. A loop stops too. |
| Skip To End | (none) | Stops waiting and does everything that is left at once - the cutscene skip of a juice card list. Every card from the head down is felt, without the pauses between them. |
| Restore Initial Values | (none) | Puts every value this player's cards changed back to what it was before the FIRST card touched it, and ends the shake, the slowmo and the other effects the Juice node was holding for them. The undo of a list that moved the object rather than flashing it. |
| Stop All Juice Players | `and_restore` (bool, `false`) | Stops every Juice Player in the scene and ends what they started: sounds, shakes, a slowmo, a fade on a bus, a force. With `and_restore` every object goes back to how it was before its player first touched it. It acts on every player whichever object the row is on, by one call to the players' own group. |
| Set All Juice Players Enabled | `enabled` (bool, `true`) | The one switch for the whole game, for a cutscene or an options menu: while it is off a Play does nothing, whichever player it is asked of. It does not stop a play already running; Stop All Juice Players does that. |
| Toggle Juice Paused | (none) | Pauses the play if it is running and resumes it if it is paused. |
| Set Looping | `on` (bool, `true`) | Turns the Loop tick on or off from a row. Turned off, the pass that is running finishes and the list stops there; Stop Juice ends it at once. Turning it on does not start a play. |
| Revert | (none) | Stops the play and puts back what it changed, the LAST change first - so a stack of tweens unwinds in the order it was built rather than all at once. |
| Pause Juice | (none) | Holds the play where it is without losing its place. Resume Juice carries on from the same card. |
| Resume Juice | (none) | Carries on from where Pause Juice left off. |
| Add Juice Card | `step` (card, `{"verb": "shake", "amount": 0.4, "seconds": 0.2}`), `after_label` (String, empty) | Adds one juice card to this player's list while the game runs - the same card the Inspector adds, with the same fields. Leave the after box empty to put it at the end, or name a card to put it straight after that one. |
| Insert Juice Card Before | `step` (card, `{"verb": "flash", "amount": 1.0, "seconds": 0.1}`), `before_label` (String, `shake`) | Puts a juice card into the list immediately ABOVE the card you name - the other half of Add Juice Card, for a step that has to be felt before something already in the beat. |
| Replace Juice Card | `label` (String, `kick`), `step` (card, `{"verb": "punch", "amount": 1.0, "seconds": 0.1}`) | Swaps one card in the list for another, in place. THE weapon-change row: the beat the designer tuned stays the beat, and only the kick inside it changes. The new card keeps the old one's label unless it brings its own. |
| Remove Juice Card | `label` (String, `shake`) | Takes one card out of the list. What an upgrade that drops a part of a beat does, and the undo of Add Juice Card. |
| Move Juice Card To | `label` (String, `shake`), `position` (int, `1`) | Moves one card to a place in the list - the drag handle, as a row. The first card is 1; a number past the end puts it last. |
| Enable Juice Card | `label` (String, `shake`) | Ticks one card's box, so it is felt again from the next play on. The enable box in the Inspector, as a row. |
| Disable Juice Card | `label` (String, `shake`) | Unticks one card's box, so the play steps over it. What an accessibility option that drops the screen shake and keeps the sound does with one row. |
| Set Juice Card Field | `label` (String, `shake`), `field` (`amount` \| `effect` \| `seconds` \| `delay` \| `interval` \| `repeat` \| `chance` \| `loops` \| `clock` \| `min_strength` \| `max_strength` or any value the card holds, default `amount`), `value` (`1.0`) | Retunes ONE value on one card: how much, how long, which extra word, or any value the card holds under that name (the export of a card of your own). The field box offers the keys of the card the label box names when the scene the sheet runs in is saved (with the Inspector's word beside each), and the eight common names when it is not. The number box in the Inspector, as a row, so a weapon or a difficulty can move an amount without a second list. |
| Set Juice Card Timing | `label` (String, `shake`), `delay` (float, `0.0`), `repeat` (int, `1`), `interval` (float, `0.0`), `clock` (`game` \| `real`, default `game`) | Moves one card in time: how long it waits first, how many times it repeats and how far apart, and which clock it counts on. The card's Timing foldout, as a row. |
| Set Juice Card Chance | `label` (String, `shake`), `percent` (float, `100.0`) | How often one card is felt at all, as a percentage. 100 is every time, 25 is a quarter of the hits - the cheapest variety there is. |
| Rename Juice Card | `label` (String, `shake`), `new_label` (String, `big shake`) | Renames one card. Every other row addresses cards by this name, so renaming one is renaming what the rest of the sheet has to say. |
| Duplicate Juice Card | `label` (String, `shake`), `new_label` (String, empty) | Copies one card and puts the copy straight under it, under a name of its own. Two shakes a frame apart out of one tuned card. |
| Clear Juice Cards | (none) | Empties the list. What a player that is about to be handed a whole beat by Copy Juice Cards From or Load Moment File wants first. |
| Copy Juice Cards From | `other` (Node) | Takes another player's whole list and makes it this one's - a copy, so retuning either afterwards leaves the other alone. One tuned enemy hit, given to every enemy that spawns. |
| Load Moment File | `path` (String, `res://eventsheet_addons/juice/impact.tres`) | Brings a moment file's beat INTO this player's list, as a copy - so it can be retuned by rows afterwards without ever writing to the file two other objects may be playing. |
| Save Moment File | `path` (String, `user://my_moment.tres`) | Writes this list out as a moment file, so a beat tuned while the game ran can be shared, shipped or loaded back. Only the four keys a file holds are written: a card that is switched off, and the timing words a list adds, are named in a warning and left out. |
| Set Juice Player Strength | `value` (float, `1.0`) | Turns this whole player up or down without retuning a single card - the object's own volume knob, on top of the strength the play row asks for. |
| Set Juice Player Cooldown | `seconds` (float, `0.1`) | The shortest gap between two plays, in seconds. A play asked for sooner is refused, which is how a rapid-fire hit stops stacking its own juice. |
| Set Can Play While Playing | `answer` (`restart` \| `ignore` \| `overlap`, default `restart`) | What a second play does while the first is still running: start again from the top, be ignored, or run alongside it. |
| Mute Juice Family | `category` (`audio` \| `transform` \| `camera` \| `screen` \| `pause` \| `loop` \| `signal`, default `screen`), `muted` (bool, `true`) | Silences a whole family of cards at once and lets them back with the same row. THE accessibility option: one row per switch on the settings screen, and no card has to be found and unticked. A Pause, a Hold and the loop cards only wait, so they are never muted and the beat keeps its length. |
| Mute Juice Family On Channel | `channel` (String, `juice_players`), `category` (same seven, default `screen`), `muted` (bool, `true`) | The same switch, thrown for every Juice Player in a group at once - which is what a settings screen wants, because the option is about the game rather than about one object. |
| Scale Juice Amounts | `category` (empty \| the seven families, default empty), `factor` (float, `0.5`) | Multiplies how much every card in a family does - the effect-strength slider on a settings screen, where half is still the same beat and not a shorter one. Leave the family empty to move the whole list. |
| Scale Juice Timing | `factor` (float, `0.5`) | Stretches or squeezes the whole beat in time: every length, every wait and every gap multiplied by the same number. Half makes a snappier version of a beat nobody has to retune card by card. |
| Shuffle Juice Cards Between | `first_label` (String, `shake_a`), `last_label` (String, `shake_c`) | Reorders the stretch of the list between two cards, both included, at random. The cheapest variety a repeated hit can have: the same juice cards, in a different order every time. |
| Pick One Juice Card Starting With | `prefix` (String, `shake_`) | Ticks exactly one of the cards whose label starts with what you type and unticks the rest, so shake_a, shake_b and shake_c become one shake chosen fresh each time. Variety out of the list itself, with no branch in the sheet. |
| Jump To Juice Card | `label` (String, `impact`) | Moves the head of a RUNNING play to the card you name, so the rest of the beat starts there. What a hit that interrupts its own wind-up wants. |
| Skip Juice Card Once | `label` (String, `shake`) | Steps over one card the NEXT time the play reaches it, and then forgets about it. The one-off exception a disable would have to be undone after. |
| Set Loop Count | `label` (String, `loop_back`), `loops` (int, `2`) | How many times a Loop Back card sends the head round. A charge that gets longer the further it is held, without a second list. |
| Hold Here | (none) | Stops the head where it is and leaves it there - a charge held, a beat waiting on the player. Release Hold carries on from the same card, and nothing ticks while it waits. |
| Release Hold | (none) | Lets a held play carry on from the card it stopped on. |

### Conditions

| Condition | Parameters | Description |
|---|---|---|
| Is Playing | (none) | True while a play is running - between the started and the finished trigger. |
| Has Played | (none) | True once this player has played at least once, and stays true. The "they have seen this already" question, with nothing to store. |
| Juice Card Is Playing | `label` (String, `shake`) | True while the head is on that card - the moment the hit is being felt rather than the whole beat around it. |
| Has Juice Card | `label` (String, `shake`) | True when this player's list holds a card by that name. The question a row asks before it retunes one. |
| Juice Card Is Enabled | `label` (String, `shake`) | True when that card's box is ticked, so a settings screen can show the switch the way the list actually has it. |
| For Each Juice Card | (none) | A LOOPING condition: runs the actions under it once per juice card in this player's list, top to bottom, with the label of each one in hand. |

### Expressions

| Expression | Parameters | Returns | Description |
|---|---|---|---|
| Juice Progress | (none) | float | How far down the list the play has got, 0 at the first card and 1 when the last one is done. |
| Juice Duration | (none) | float | The longest path through the list in seconds - the same number the head of the Inspector shows, so a row can wait exactly as long as the beat lasts. |
| Juice Card Count | (none) | int | How many cards this player's list holds, ticked or not - the number the head of the Inspector shows. |
| Juice Card Label At | `position` (int, `1`) | String | The name of the card at a place in the list. The first card is 1; a number past the end answers with nothing. |
| Juice Card Field | `label` (String, `shake`), `field` (`amount` \| `effect` \| `seconds` \| `delay` \| `interval` \| `repeat` \| `chance` \| `loops` \| `clock` \| `min_strength` \| `max_strength` or any value the card holds, default `amount`) | Variant | What one card says at one of its fields. The read half of Set Juice Card Field, so a slider can be shown at the value the list actually holds. |
| Juice Card Progress | `label` (String, `shake`) | float | How far through one card the play is, 0 before it starts and 1 once it is done. Read off the plan rather than off a tick, so asking it costs nothing. |
| Juice Card Duration | `label` (String, `shake`) | float | How long ONE card lasts, its own wait included - beside Juice Duration, which is how long the whole beat lasts. |
| Current Juice Card | (none) | String | The label of the card the head is on right now, or nothing when no play is running. |
| Loops Left | `label` (String, `loop_back`) | int | How many times round a Loop Back card still has to go in the play that is running. |

### Triggers

| Trigger | Carries | Fires when |
| --- | --- | --- |
| On Juice Started | `at_strength` (float) | A play begins, with the strength it began at. |
| On Juice Finished | (nothing) | The last card of a play is done. |
| On Juice Signal | `word` (String) | An Emit Signal card said its word. |
| On Juice Card Started | `label` (String) | The head reached one card. |
| On Juice Card Finished | `label` (String) | That one card is done. |
| On Juice Card Skipped | `label` (String), `why` (String) | A card was stepped over, and why: off, muted, chance, strength, or skipped once. |
| On Hold Reached | (nothing) | A Hold card began waiting. |
| On Loop | `loops_left` (int) | A Loop Back sent the head round, with the loops it still has to go. |

### Inspector properties

| Property | Type | Default | What it does |
|---|---|---|---|
| `steps` | Array[Dictionary] | empty | The card list itself, in order. |
| `strength` | float | `1.0` | What every amount in the list is scaled by, before the strength on the row is applied. |
| `direction` | `top to bottom` / `bottom to top` | `top to bottom` | Which end of the list a play starts from. |
| `while_playing` | `restart` / `ignore` / `overlap` | `restart` | What a second play does while the first is still running. |
| `cooldown` | float | `0.0` | The shortest gap between two plays, in seconds. A play asked for sooner than this is refused. |
| `autoplay` | bool | `false` | Plays the list once, at full strength, when the node enters the scene: a spawn pop, a pickup shimmer. Off, nothing is written into the scene for it. |
| `loop` | bool | `false` | Plays the whole list again and again while the node is in the scene, until Stop Juice or Set Looping turns it off. Each pass waits at least a frame, so a list with nothing that takes time cannot lock the game; the Inspector says so when that is the case. Off, nothing is written into the scene for it. |
| `loop_times` | int | `0` | How many passes a loop makes before it stops by itself. 0 is until stopped. |
| `loop_wait` | float | `0.0` | Seconds between one pass and the next. 0 waits one frame. |
| `moment_file` | Resource | none | Optional: a moment file to play INSTEAD of the list. Drop one here to share a beat between objects. |
| `screen_fx` | ScreenFx node | none | The Screen FX all cards of this player play on, in a scene with more than one. Empty: the first one in the scene. |

### Inspector properties are ACEs too

Every property this pack exposes in the Inspector is also reachable from the picker, generated for you:
an expression named after the property reads it, a **Set ...** action writes it, and for number properties
**Add To ...** and **Subtract From ...** adjust it by an amount. They sit in the pack's own category
alongside the vocabulary above, so any knob you can set in the Inspector is also something a sheet can read and
change while the game runs.

---

## Reading it from expressions

The ƒx **Expressions** panel lists this pack's settings and readings under the object's own name
once the node is attached (under **Other behaviours** until then), ready to insert:

- `$JuicePlayer.strength` inserts the **Strength** entry straight into any expression
- `$JuicePlayer.cooldown` inserts the **Cooldown** entry straight into any expression

The `$JuicePlayer` token stays selected after insert, so retargeting to your child's actual name is
one keystroke, or a node drag. Attaching this node at runtime instead? Set **Behaviour lookups** in
**EventSheets Settings** to `get_node_or_null` and the same entries insert as
`get_node_or_null("JuicePlayer")` chains. These find the child only by that name, and a child added from code
gets a name such as `@Node@3` unless you give it one: set its `name` to `JuicePlayer` before `add_child()`, or
put the running node's real name in the entry. While **Live Values**
streams from a running game, the list is read from the running node, so a behaviour attached at
runtime appears under its real name. With your node selected in the Scene dock, or its scene open,
the list is read from that node's own children before you press Run.

---

## Use cases

Each example names the player node the rows are read on. The list itself lives in that node's Inspector, so the rows below never change as the beat is tuned.

### 1. The hit beat, played at the size of the hit

An enemy has one damage beat, and how hard the hit was is a number on the row rather than a second list.

```
Enemy: On damaged
  -> HitJuice | Juice Player: Play Juice  Damage.amount / Enemy.max_hp
```

A glancing hit plays a light version of the same beat, a finisher plays it at full strength, and the list was tuned once.

### 2. Wait for the beat before the death animation

The hit has to land before anything else happens, so the rows under the play are what happens afterwards.

```
Enemy: On killed
  -> HitJuice | Juice Player: Play Juice And Wait  1.0
  -> Enemy: play "death" animation
  -> Loot: spawn drops
```

Play Juice And Wait holds the rows under it until the last card is done, including a card still running when the head has walked past it (a 0.3 s shake on its own makes the rows under it wait 0.3 s). The plain Play Juice would have run them the same frame.

### 3. A door that closes by playing its opening backwards

The undo of a beat is the beat read the other way, so no second list has to be kept in step with the first.

```
Player: On interact with Door
  Condition: Door: is closed
    -> DoorJuice | Juice Player: Play Juice  1.0
  Else
    -> DoorJuice | Juice Player: Play Juice Backwards  1.0
```

Play Backwards starts at the far end of the list. Every card is still played, so it is the whole beat rather than a trimmed one.

### 4. The whole squad flinches on one row

Put every enemy's player node in a group, and one row reaches all of them without a single reference.

```
On Ready
  -> Enemy: add to group  "squad"

Boss: On slam
  -> AnyJuice | Juice Player: Play Juice On Channel  "squad", 0.8
```

Play On Channel plays every Juice Player in the group at one strength. It is the engine's own groups underneath, which is why nothing has to be registered.

### 5. A rapid-fire weapon that stops stacking its own juice

A cooldown on the player refuses a play asked for sooner than the gap, which is cheaper than a guard in the sheet.

```
On Ready
  -> FireJuice | Juice Player: Set Juice Player Cooldown  0.08
  -> FireJuice | Juice Player: Set Can Play While Playing  "ignore"

Player: On fire
  -> FireJuice | Juice Player: Play Juice  1.0
```

With `ignore`, a second play while the first runs is dropped rather than restarting it, so a held trigger reads as one continuous feel instead of a stutter.

### 6. The weapon-change beat, in two rows

The beat the designer tuned stays the beat; only the kick inside it changes.

```
Player: On weapon changed
  -> FireJuice | Juice Player: Replace Juice Card  "kick", {"verb": "punch", "amount": Weapon.recoil, "seconds": 0.12}
  -> FireJuice | Juice Player: Set Juice Card Field  "shot", "effect", Weapon.flash_colour
```

The replacement keeps the old card's name unless it brings one of its own, so every other row that addressed `kick` goes on working.

### 7. A settings screen built out of the list

For Each Juice Card walks the list and hands you each label, so a screen that lists a beat's parts needs to know nothing about what is in it.

```
On Settings Opened
  Condition: HitJuice | Juice Player: For Each Juice Card
    -> UI: add a switch labelled  feedback_label
    -> UI: set that switch to  HitJuice | Juice Player: Juice Card Is Enabled  feedback_label

On Switch Toggled
  Condition: UI.switch_on  is false
    -> HitJuice | Juice Player: Disable Juice Card  UI.switch_label
  Else
    -> HitJuice | Juice Player: Enable Juice Card  UI.switch_label
```

Juice Card Is Enabled is what makes the screen show the list as it actually is rather than as it was when the screen was built.

### 8. One accessibility switch for every screen effect in the game

Families are what a settings screen switches, and a channel throws the switch for every player at once.

```
On Ready
  -> HitJuice: add to group  "juice_players"

On Reduce Screen Effects Toggled
  -> AnyJuice | Juice Player: Mute Juice Family On Channel  "juice_players", "screen", Settings.reduce_screen_effects
```

Nobody has to find and untick a card. The seven families are audio, transform, camera, screen, pause, loop and signal.

### 9. An effect-strength slider that keeps the timing

Scaling amounts leaves every length alone, so half strength is the same beat felt less rather than a shorter beat.

```
On Effect Strength Changed
  -> HitJuice | Juice Player: Scale Juice Amounts  "", Settings.effect_strength
```

Leaving the family empty moves every card. Naming one moves only that family, which is how "keep the sound, soften the camera" is one row.

### 10. A snappier version of a whole beat, with nothing retuned

Retiming multiplies every length, wait and gap by the same number.

```
On Difficulty Set To Fast
  -> HitJuice | Juice Player: Scale Juice Timing  0.6
```

The shape of the beat survives: the holds still hold, the loops still loop, everything just arrives sooner.

### 11. Variety out of three cards and one row

Name three shakes `shake_a`, `shake_b` and `shake_c`, and let the list pick between them.

```
Enemy: On damaged
  -> HitJuice | Juice Player: Pick One Juice Card Starting With  "shake_"
  -> HitJuice | Juice Player: Play Juice  1.0
```

Pick One Juice Card Starting With ticks exactly one of them and unticks the rest, so a repeated hit stops sounding repeated with no branch in the sheet.

### 12. Shuffle a stretch of the beat

The same juice cards in a different order is variety that costs nothing to author.

```
Enemy: On damaged
  -> HitJuice | Juice Player: Shuffle Juice Cards Between  "shake_a", "shake_c"
  -> HitJuice | Juice Player: Play Juice  1.0
```

Both ends of the stretch are included, and the cards outside it are left exactly where they are.

### 13. A charge-up that holds until the button is let go

Hold Here parks the head; Release Hold carries on from the same card. Nothing ticks while it waits.

```
Player: On charge pressed
  -> ChargeJuice | Juice Player: Play Juice  1.0

On Hold Reached
  -> ChargeJuice | Juice Player: Hold Here

Player: On charge released
  -> ChargeJuice | Juice Player: Release Hold
```

The Hold card in the list is what raises On Hold Reached, so where the beat waits is a decision made in the Inspector rather than in the sheet.

### 14. A charge whose loop gets longer the further it is held

Set Loop Count moves the number on a Loop Back card, so one list covers every charge level.

```
Player: On charge level changed
  -> ChargeJuice | Juice Player: Set Loop Count  "loop_back", Player.charge_level

On process
  -> ChargeMeter: value = ChargeJuice | Juice Player: Loops Left  "loop_back"
```

Loops Left counts down in the running play, which is what a meter should be reading rather than a variable the sheet keeps in step by hand.

### 15. Hang anything at all off a point in the beat

An Emit Signal card says one word, and the sheet answers it.

```
On Juice Signal  (word = "impact")
  -> Camera: spawn impact particles
  -> Audio: play "crunch"
```

The card is where in the beat it happens; the rows are what happens. Moving the card in the Inspector moves the moment without touching the sheet.

### 16. A hit that interrupts its own wind-up

Jump To Juice Card moves the head of a running play, so the rest of the beat starts from the card you name.

```
Player: On hit landed
  Condition: SwingJuice | Juice Player: Is Playing
    -> SwingJuice | Juice Player: Jump To Juice Card  "impact"
  Else
    -> SwingJuice | Juice Player: Play Juice  1.0
```

Without the jump, a fast second hit would restart the wind-up the player had already seen.

### 17. Skip a card exactly once

A one-off exception that a Disable would have to be undone after.

```
Player: On first tutorial hit
  -> HitJuice | Juice Player: Skip Juice Card Once  "hitstop"
  -> HitJuice | Juice Player: Play Juice  1.0
```

The card is stepped over the next time the play reaches it, and the player forgets about it afterwards.

### 18. Undo everything a beat moved

Tween Property cards move real values on the object, so a cancelled beat needs a way back.

```
Player: On menu closed
  -> PanelJuice | Juice Player: Revert

Player: On scene left
  -> PanelJuice | Juice Player: Restore Initial Values
```

Revert stops the play and unwinds the changes last-first. Restore Initial Values puts every tweened value back without caring about order.

### 19. A cutscene skip for a beat

Skip To End does everything that is left at once, without the pauses between the cards.

```
On Skip Pressed
  Condition: IntroJuice | Juice Player: Is Playing
    -> IntroJuice | Juice Player: Skip To End
```

Every card from the head down is still felt, so the state the beat leaves behind is the state it would have left anyway.

### 20. One tuned beat, given to every enemy that spawns

Copy Juice Cards From takes another player's whole list as a copy, so retuning either afterwards leaves the other alone.

```
On Enemy Spawned
  -> NewEnemy.HitJuice | Juice Player: Clear Juice Cards
  -> NewEnemy.HitJuice | Juice Player: Copy Juice Cards From  Template.HitJuice
```

Clearing first is what stops the template's cards landing on top of whatever the new node was carrying.

### 21. Save a beat tuned while the game ran

The list writes out as a moment file, so a beat found by playing can be shipped.

```
On Debug Save Beat Pressed
  -> HitJuice | Juice Player: Save Moment File  "user://tuned_hit.tres"

On Ready
  -> HitJuice | Juice Player: Load Moment File  "res://eventsheet_addons/juice/impact.tres"
```

Only the four keys a file holds are written: a card that is switched off, and the timing words a list adds, are named in a warning and left out rather than written down half.

### 22. Wait exactly as long as the beat lasts

Juice Duration is the longest path through the list, so a wait can be written once and stay right as the list is tuned.

```
Enemy: On killed
  -> HitJuice | Juice Player: Play Juice  1.0
  -> System: wait  HitJuice | Juice Player: Juice Duration  seconds
  -> Enemy: queue free
```

Reorder the cards, add a hold, retime the whole thing, and the wait is still exactly right.

### 23. A progress bar for a long beat

Juice Progress runs 0 to 1 down the list, and Current Juice Card says which card the head is on.

```
On process
  Condition: IntroJuice | Juice Player: Is Playing
    -> IntroBar: value = IntroJuice | Juice Player: Juice Progress
    -> IntroLabel: text = IntroJuice | Juice Player: Current Juice Card
```

Both are read off the plan rather than off a tick, so asking them every frame costs nothing.

### 24. Tell the player why a card did nothing

On Juice Card Skipped carries the label and the reason, which is what turns a beat that felt wrong into a beat you can debug.

```
On Juice Card Skipped
  -> Debug Overlay: watch  label + " skipped: " + why
```

The reason is one of off, muted, chance, strength, or skipped once.

### 25. A beat built out of the beats of its parts

A Play Juice Player card plays another Juice Player from inside this one, at a share of this play's strength.

```
Boss: On phase change
  -> BossJuice | Juice Player: Play Juice  1.0
```

With `HeadJuice`, `ArmJuice` and `CameraJuice` named on Play Juice Player cards inside `BossJuice`, one row moves the whole boss. A nested play obeys the outer one, so stopping, skipping or restoring the outer list does the same to them.

### 26. A list built On ready

A player can start with no cards at all, and a sheet builds the list the moment the object arrives. Every kind of card a row's card box offers is the same card the Inspector adds, with the same fields, and a row changes the object it is on and no other, so two copies of one scene build their own lists. Nothing a row does while the game runs is written back to the saved scene.

```
On ready
  -> HitJuice | Juice Player: Clear Juice Cards
  -> HitJuice | Juice Player: Add Juice Card  {"verb": "shake", "label": "shake", "amount": 0.4, "seconds": 0.2}  after ""
  -> HitJuice | Juice Player: Add Juice Card  {"verb": "hitstop", "label": "stop", "amount": 0.0, "seconds": 0.06}  after "shake"
  -> HitJuice | Juice Player: Set Juice Card Timing  "shake"  delay 0.05, 3 times, 0.08 s apart, game
  -> HitJuice | Juice Player: Set Juice Card Field  "shake"  min_strength  0.5

Enemy: On damaged
  -> HitJuice | Juice Player: Play Juice  0.6
```

The label box of every one of these rows lists the labels of the cards the player holds in the saved scene, so a list laid out in the Inspector cannot be misspelled from a sheet; a label typed still works, because a list built while the game runs is not in the scene. A label that names no card says so once, with the player and the row, and Project Doctor lists such rows before you run. Each row is one plain method call (`$HitJuice.set_feedback_timing("shake", 0.05, 3, 0.08, "game")`), so a teammate who writes code reads the same thing. The Timing keys the foldout draws are the keys Set Juice Card Timing, Set Juice Card Chance and Set Juice Card Field write, so a card a row retimed opens retimed in the Inspector.

### Other use cases

**Vehicle surfaces.** A player per surface type, each list holding its own shake, rumble and audio cards, and one row on the surface-changed trigger swapping which player the wheels talk to.

**Menu focus.** Every focusable control carries a hover player and a press player, and one channel row on the settings screen mutes the camera family across the whole menu without touching a single card.

**Boss telegraphs.** A wind-up list with a Loop Start and a Loop Back that goes round while the boss decides, and a Jump To Juice Card that leaves the loop the instant the attack commits.

**Crafting and looting.** A rarity beat per drop, played at a strength read off the item's tier, so a common and a legendary are the same list at two numbers rather than two lists that drift apart.

**Photosensitivity presets.** One switch on the settings screen throwing Mute Juice Family On Channel for the screen family, and a second slider running Scale Juice Amounts over the camera family, covering every beat in the game with two rows.

---

## Tips and common mistakes

- **The player needs a Juice behaviour beside it for the felt words.** The ten moment words are played by the Juice node under the same object. Without one, those cards do nothing and the player warns once, by name. The timing cards, Tween Property, Emit Signal and Play Player all work regardless.
- **Rename a card and every row that named it stops finding it.** Rows address cards by label. A renamed card leaves those rows compiling, running and doing nothing. The editor says so before the game runs, in the row's quiet amber state and in the Doctor's Juice Players section, but Rename Juice Card is still a rename of what the rest of the sheet has to say.
- **Stop Juice ends what the cards started, and leaves a moved value where it had got to.** A shake, a slowmo and a sound end; a property a Tween Property card was walking stops part of the way. Use Revert, or Restore Initial Values, when the point is to put back what the beat changed. A player that leaves the scene does the same, so a slowmo cannot outlive the enemy that began it; a bus fade is left alone then, so music that was fading out is not brought back by a scene change.
- **Restore puts back the first value.** Two cards that moved one property are put back to what it was before the first, not to what the first left. The values the Juice node holds for the player (the host's colour and scale, the time scale, the camera zoom, a screen effect) are put back the same way; a hitstop or a shockwave is something the screen did, and there is nothing to restore.
- **A loop with nothing that takes time is caught at edit time.** A Loop Back whose cards take no time and whose count would run into the step limit says so under the card, and a node whose Loop is ticked on a list with no time says so under the list.
- **A cooldown of 0 lets every play through.** If a held trigger is stacking its own feedback, the fix is a cooldown, a `while_playing` of `ignore`, or both. Restarting is the default because a fresh hit usually should restart the beat.
- **Hold and Pause are not the same wait.** A Hold waits for the slowest card above it to finish and then waits its own time; a Pause waits a flat time whatever is still running. Getting these the wrong way round is the commonest reason a beat feels late.
- **A Loop Back with nothing to end it is caught, not hung.** A play gives up after its step limit and says so rather than looping forever, but a Loop Back always wants either a Loop Start or a Hold above it and a loop count that ends.
- **Editing a player whose moment-file slot is filled takes a copy first.** The file two other objects may be playing is never written into. The beat is unchanged; from the first edit row on, it is this object's own list.
- **Save Moment File cannot carry the whole list.** Only the four keys a file holds are written, so a switched-off card and the timing words a list adds are named in a warning and left out. Keep the list on the node when the timing words matter.
- **Preview shows most things, not everything.** In the editor, a shake, a punch, a tweened property and the cards that move another node are drawn; a hitstop and a flash are left out because they are things a running game does to time and to the screen. A beat that looks thin in preview is not necessarily thin.
- **Scale Juice Amounts and Scale Juice Timing change the list.** They are not a temporary lens: they multiply the values the cards hold. Scaling by 0.5 twice leaves the amounts at a quarter, so drive them from a setting's absolute value rather than applying them repeatedly.
