# Composing Juice: The Beat A Hit Is Made Of

A hit that lands well is never one thing. It is a shake, a freeze, a flash, a crunch, a rumble in
the hand and the health bar catching up a moment later, and the reason it feels good is that those
things happen in an order, at different strengths, at different distances. Writing that out as six
timers and a boolean per effect is how most games do it, and it is why nobody ever tunes it twice.

This guide is the other way: **a beat is written down, once, as rows**, and then it is played by
name. It covers the Moment block and its four timing words, the Juice Player and the list of
cards an object carries, the rows that edit that list while the game runs, strength and place and
range, playing a beat backwards or turning it around mid-play, channels, springs and curves under
any property, blink patterns, audio sweeps and mix snapshots, haptics, the sequencer, and a bar
whose underlay trails the value down. It closes with what all of it costs on a phone and in a
browser tab.

Everything here is ordinary Godot underneath: signals, groups, tweens, resources and plain typed
GDScript in your own project folder. Nothing invents a parallel environment to learn.

## Table of Contents

- [Three homes, one shape](#three-homes-one-shape)
- [The Moment block, and its four timing words](#the-moment-block-and-its-four-timing-words)
- [Where it happened, and how far it reaches](#where-it-happened-and-how-far-it-reaches)
- [Backwards, reverted, skipped, put back](#backwards-reverted-skipped-put-back)
- [What a beat says while it plays](#what-a-beat-says-while-it-plays)
- [The Juice Player: the list an object carries](#the-juice-player-the-list-an-object-carries)
- [Share one list between many objects](#share-one-list-between-many-objects)
- [Which controller a Vibrate card rumbles](#which-controller-a-vibrate-card-rumbles)
- [A card of your own](#a-card-of-your-own)
- [Finding what went wrong](#finding-what-went-wrong)
- [Every card, by its label](#every-card-by-its-label)
- [Channels: one row heard by everything listening](#channels-one-row-heard-by-everything-listening)
- [Springs under any property](#springs-under-any-property)
- [Curves you own](#curves-you-own)
- [Blink: a rhythm as a file](#blink-a-rhythm-as-a-file)
- [The room going under: audio sweeps and snapshots](#the-room-going-under-audio-sweeps-and-snapshots)
- [Haptics: a shape in the hand](#haptics-a-shape-in-the-hand)
- [The sequencer: a grid of moments on a beat](#the-sequencer-a-grid-of-moments-on-a-beat)
- [A bar that lags](#a-bar-that-lags)
- [Load juice early, behind a loading screen](#load-juice-early-behind-a-loading-screen)
- [What a beat costs on a phone and in a browser](#what-a-beat-costs-on-a-phone-and-in-a-browser)

---

## Three homes, one shape

A beat is a list of felt things, each with how much, which extra word, and how long. That list has
three homes, and they hold the same shape:

| Home | What it is | Best for |
| --- | --- | --- |
| A **moment file** (`MomentResource`) | A `.tres` in your project holding the steps | A beat several objects share: the standard hit, the standard death |
| A **Juice list** (`JuiceList`) | A `.tres` holding every card a Juice Player can hold, edited with the same card editor | A whole list several objects share, sounds and timing included |
| A **Juice Player** node | A node under one object, whose Inspector is the list | This object's own beat: this enemy's hit, this button's hover |
| A **Moment block** | A block of rows in the sheet, its children the steps | A beat with timing in it, read in the sheet beside the event that fires it |

All three are played by the same runner, so a beat behaves identically wherever it was written, and
there are doors between them: **Save Moment As File** writes a block or a player's list out, and
**Open Moment File As Block** and **Load Moment File** read one back in.

Pick the home by who the beat belongs to, not by what it does. Six starter files ship beside the
Juice pack - `impact`, `kill`, `triumph`, `danger`, `calm` and `cut` - and they are ordinary
resources: open one, retune it, rename it, duplicate it, or delete all six. There is no house set of
beats anywhere in the plugin, because how a game feels is the game's.

---

## The Moment block, and its four timing words

A file is the right home for a beat whose steps all happen at once. A beat with **timing** in it -
the shake now, the sound a frame later, the scale settling only once the sound has finished - wants
to be read in order. That is a **Moment block**: a block whose children are its steps, a timing word
on the left and any actions at all on the right.

```
Moment  impact  (strength, from)
  At 0 s            -> Enemy | JuiceBehavior: Moment Step  "shake"  0.4
  At 0.05 s         -> Enemy | Audio: Play Sound  "hit.ogg"
  Then 0.02 s       -> Enemy | JuiceBehavior: Moment Step  "flash"  1.0
  Hold, then 0.1 s  -> Enemy | Tween: Tween Property  "scale"  Vector2(1, 1)  over 0.2 s
```

| Word | When the step runs |
| --- | --- |
| **At** | That many seconds after the moment began. Two steps At the same number happen together. |
| **Then** | That many seconds after the step above it started. |
| **Hold** | When the slowest step above has finished, plus a delay of its own. |
| **Loop Back** | Back to the last Hold (or the top) for that many more passes. |

In a Juice Player's list a Hold can also be told to wait for one card above it, by name, and then it waits for that card alone. A step that says how long it **lasts** is what a Hold waits for; a step that says nothing counts as
instant, which is the common case. Each step also picks its clock: game time follows `time_scale`,
so a slowmo stretches the beat with everything else, while real time ignores it, which is what the
step after a hitstop wants.

The block compiles to one ordinary coroutine on the host,
`func moment_impact(strength: float = 1.0, from: Node = null)`, so what the sheet plays is a
function a hand-written script could have held - and a hand-written one of that shape opens back as
the block. **Moment "impact"** plays it: the row looks for a moment written as rows on the host
first and falls through to a file when there is none, so a game can keep some of its beats in files
and write the rest down in the sheet without either row knowing the difference.

Reorder the steps by dragging the rows, the way you reorder any rows. There is no widget inside the
block to press: the play, stop, skip and restore buttons live on the resting toolbar's **Moment**
segment, which appears while a row about a beat is selected.

---

## Where it happened, and how far it reaches

A moment played on every enemy in a room is one beat felt ten times over. **Play Moment At** takes a
place and a range instead: the strength falls off between the two, and a moment that happened
outside the range does not play at all.

```
On Bomb exploded
  -> Player | JuiceBehavior: Play Moment At  "kill"  1.0  from *Bomb*  within 600  (smooth)
  -> Player | JuiceBehavior: Set Moment Strength  Settings.effect_strength
```

The falloff is a word on the row: `linear` is a straight line to the edge, `smooth` rounds the
shoulders so a near blast keeps more of itself, and `none` holds full strength right up to the edge.
The distance is measured once per play, from the place to whoever is watching - the active camera,
or the host itself in a game with no camera. A range of `0` is no range at all: the moment plays
everywhere, at full strength.

**Set Moment Strength** is the other dial: one number every moment this node plays is scaled by, for
a quiet scene at `0.4`, a boss fight at `1.5`, or whatever the player chose in the options menu.
**Moment Strength** answers what that number currently is, which is what the options slider reads to
draw itself.

---

## Backwards, reverted, skipped, put back

A hover-in and a hover-out are one beat played two ways. An intro somebody has seen twenty times is
a beat they want to be over. A scene on its way out wants everything a beat moved put back. Four
rows cover all of it, and none of them needs a second beat kept in step with the first by hand.

```
On Card mouse entered
  -> Card | JuiceBehavior: Moment  "hover"  1.0
On Card mouse exited
  -> Card | JuiceBehavior: Revert Moment  "hover"
On Skip pressed
  -> Game | JuiceBehavior: Skip Moment To End  "intro"
On Level exiting
  -> Game | JuiceBehavior: Restore Moment Values  ""
```

**Play Moment Backwards** plays the beat from its last step to its first. Every step is in the walk
either way, and the amounts are scaled and held to the no-flashing ceiling exactly as they are
forwards.

**Revert Moment** turns a beat that is *still playing* around from where it is. Every value its
steps wrote walks home to what it was when the beat began, over the beat's own length, so a
hover-out does not have to know how far the hover-in got. The steps that cannot be undone - a shake
already felt, a hitstop already let go - are stepped over on the way back rather than fired again.

**Skip Moment To End** ends the beat now, on the values it would have finished on: a held effect
lands at full strength, a freeze lets time go, a shake settles.

**Restore Moment Values** puts back every value a beat moved, to what it was the FIRST time that
beat touched it rather than what the last play left behind. Leave the name empty and every moment
this node has played is put back, which is what a scene wants on the way out. It plays nothing, and
it never undoes anything that was not a beat's doing: a strength a row gave a pulsed screen effect
during the beat stays, through a Skip and a Revert as well.

---

## What a beat says while it plays

A beat used to happen and the sheet heard nothing. Four triggers and three readings fix that, and
they are ordinary signals on the behaviour, so anything that can hang off a trigger can hang off a
beat.

```
On JuiceBehavior moment finished
  -> Music | MusicBehavior: Fade Layer  "drums"  to 0  over 2 s
On JuiceBehavior moment step
  -> HUD | HUDKitBehavior: Set Label  "debug"  JuiceBehavior.Moment Step Name
```

| Row | Kind | What it says |
| --- | --- | --- |
| On Moment Started / On Moment Finished | triggers | The two ends of a play. The finish carries whether it was cut short |
| On Moment Step | trigger | Each step as it is reached, carrying the step's own label |
| On Moment Skipped | trigger | Somebody skipped it to the end |
| Moment Is Playing / Moment Is Reverting | conditions | Whether a beat is running, and whether it is running backwards home |
| Moment Was Cut Short | condition | The last play ended early rather than finishing |
| Moment Progress / Moment Elapsed | expressions | How far through, `0` to `1`, and how many seconds in |
| Moment Step Name | expression | The label of the step the beat is on |

A second play of the same beat while the first is in the air closes the first one, cut short, rather
than running two copies of it over each other.

---

## The Juice Player: the list an object carries

A moment file is shared between objects. Sometimes the beat belongs to ONE object, and lives better
on the object itself. That is the **Juice Player**: a node you add under any object, holding the
list of juice cards that object plays. Its Inspector is the list; the sheet's side of it is one row
that never changes as the list is tuned.

```
On Enemy damaged
  -> HitJuice | JuicePlayer: Play Juice  at 0.6
On Enemy died
  -> HitJuice | JuicePlayer: Play Juice And Wait  at 1.0
  -> Enemy | Object: Destroy
```

Each effect is a **card**: a small tile in its family's colour, a drag handle to reorder it, a fold
arrow, a tick box, its label, a badge saying how long it takes, and a menu. Under the list sits
**Add card**, a searchable dropdown grouped by family (Sound, Scene, Object, Device, Camera, Screen,
Time and Flow).

![The Juice Player's Inspector: four cards, one of them unfolded](images/juice-player-inspector.png)

The head counts the cards and adds up the **longest path** through the list: cards between two holds
run at once, so a stretch is as long as its slowest card, and the holds and pauses add up. That is
the same number the **Juice Duration** expression answers, so a row can wait exactly as long as
the beat lasts without the number being typed twice.

Ten of the card words are the same words a moment file holds - shake, hitstop, slowmo, flash, punch,
zoom, shockwave, chromatic, pulse and the screen-effect hold - and they are played by the Juice
behaviour beside the player, which is why one goes under the same object. Four more move the head
rather than being felt (**Pause**, **Hold**, **Loop Start**, **Loop Back**), and three are neither a
feeling nor a wait (**Tween Property**, **Emit Signal**, **Play Player**, which plays another player
from inside this one at a share of this play's strength). The last is the **Sound** card, described
next. Three more are for sound and the hand: **Stop Sound** ends a sound an earlier Sound card started (with a fade if you want one), **Fade Bus** moves a bus volume over a time and Restore puts it back, and **Vibrate** rumbles a controller or buzzes a phone. Tick **Autoplay** on the node and the list plays once, at full strength, when the node enters the scene. Select cards with a click, Shift+click or Ctrl+click, then copy, cut, paste, duplicate and delete them with Godot's own keys.

A new card starts with numbers that do something: a Hitstop freezes time completely for 0.08 s, a
Slowmo slows to 0.3 for 0.3 s and a Zoom zooms in to 110 percent over 0.2 s. The amount means a
different thing for each of those (the time scale it freezes to, the time scale it slows to, a
percentage), so a card added with 1 and 0 s would have done nothing. Cards already in a list keep the
numbers they were saved with.

### The Sound card

A hit is a sound as much as a shake, so the list holds one. Pick the sound with Godot's own resource
picker; the card keeps the file's uid, so it still finds the file after you move it. Then set **Volume**
and **Random volume** (decibels), **Pitch** and **Random pitch** (every play lands somewhere between the
two ends, and a grey line says where, so one file sounds like several), the **Bus** (the project's
audio buses, read the way Godot's own audio player nodes read them), **Heard from** (this object, which
places the sound in space, or everywhere), **Follows strength** (quieter at a lighter play) and an
optional **Delay**. **Listen** on the open card plays that one card alone in the editor with its own
settings and a new random pitch each press, shows how long it lasts and stops on a second press. In
Godot pitch and playback speed are one setting, so a higher pitch is also a shorter sound, and the
card's length is the file's length at its pitch.

In the game the card plays through four reusable voices on the Juice Player (a positioned player where
the object is a 2D or 3D node, a flat one for Everywhere), so a fast run of hits does not make a node
each, and it is muted with the Sound family, retimed with the rest, and counted by the head line, the
badge and Hold. A card with no sound, or whose file has gone from the project, says so in quiet amber
and plays nothing. Save as file keeps a Sound card like every other card, because a Juice list holds
all of them. A Skip does not play a sound late: a sound is not a place the beat can jump to. For several
different takes of one sound, put a Godot AudioStreamRandomizer in a file and pick that.

### The Bus Effect card

**Bus Effect For A Time** changes an audio bus for a moment and puts it back. Pick the **Bus**, pick the
**Way**, give the way's one number **To**, and say how long it lasts **For** and how long it takes to go
**Back over**. The card shows only the settings of the way you picked, and picking a way writes a number to
start from.

| Way | To | What it is for |
| --- | --- | --- |
| Muffle | cutoff in Hz (400) | behind a wall or a door |
| Dive | level in dB (-12) | everything drops away under a big hit |
| Wash | reverb wet, 0 to 1 (0.5) | a big room for a moment |
| Switch an effect on | the effect's number on the bus | an effect you set up yourself |
| Thin | high-pass cutoff in Hz (2000) | a radio voice, or ringing ears after a blast |
| Crunch | distortion drive, 0 to 1 (0.6) | grit on a heavy hit |
| Echo | echo level, 0 to 1 (0.5), with **Delay** in ms (250) | a shout in a cave, a thought that repeats |
| Pan sweep | where it ends, -1 to 1 (1) | something rushes past, left to right |
| Wobble | chorus wet, 0 to 1 (0.6) | dizzy, stunned or under water |
| Pitch | pitch scale, 1 unchanged (0.7) | the effects bus sags in a slow moment |

A bus that lacks the effect gets one at its end while the card holds, and loses it again. A bus that already
has that kind of effect has that one moved and put back exactly, switched off again if it was. Two cards on
one bus share the effect, and it goes home when the last one lets go. That holds for **Switch an effect on**
too, and for a bus that is renamed in the middle of a card. The project's bus layout file is never
written. Pitch is the heaviest way for the computer, so give it a bus of its own. From code:
`juice.bus_effect_for("SFX", JuicePlayer.JuiceBusWay.PAN_SWEEP, 1.0, 0.4)`.

### The Sound Speed card

**Sound Speed** plays every sound of the game slower or faster for a moment, music too, then gives back the
speed the game had. Godot does not slow sound when the game's time scale drops, so without this card a
Slowmo leaves the music at full speed.

| Setting | Starts at | What it is for |
| --- | --- | --- |
| Speed | 0.5 | the tape stop under a knockout: half as fast and an octave lower. Above 1 for a rush, such as a power-up |
| For | 0.5 s | how long it holds, as long as the moment on screen |
| Back over | 0.3 s | the slide home, long enough to hear the music wind back up |
| Match Slowmo and Hitstop | off | bullet time and hit freezes that are heard: the sound keeps to the game's time scale while the card holds, and Speed is not asked for |

To follow a Slowmo, put a Sound Speed card with the tick next to it. **For** counts game time, so it lasts
longer on the clock while the game is slowed: at a time scale of 0.2, 0.3 s takes a second and a half. The
**Clock** under Timing is for the card's Delay and Repeat, and does not change For. Godot takes no speed of nothing, so
a freeze to 0 is heard at 0.01. Two cards at once: the one that started last is heard, and the game's own
speed comes back after the last one. To slow the effects and leave the music alone, use Bus Effect with
**Pitch** on the effects bus instead. From code: `juice.sound_speed_for(0.5, 0.5)`.

Each card head wears a small tile in its family's colour (Sound, Scene, Object, Device, Camera,
Screen, Time or Flow), the way a variable row shows its type, and the Add box groups by the same
names. A card is still saved and muted by the family word it always had.

Unfold a card and it opens: what that juice card does, **Active**, **Label**, the card's own fields drawn
with the real Inspector drawers, and, under them, a **Timing** foldout that is closed until you open it. It
is the same on every kind of card: **Delay** (seconds before the card plays), **Repeat** and **Every** (how
many times it is felt and how far apart), **Clock** (game time, which a slowmo slows, or real time, which it
never does), **Chance** (the share of plays that feel it) and **Only at strength** (a card for the big hits
or the small ones; leave the top empty for no limit). A grey line under the fold says in words what the
numbers do, and a card whose timing is not the default wears a small clock mark on its head. The fold
writes nothing until you change a number, so a card you never open stores nothing new. A Delay and a Repeat
hold up that card only; to make everything under a card wait, put a Pause card above them. While the game
runs, the values the play is writing back are shown greyed, through Godot's own remote Inspector.

The strip of icon buttons sits under the cards; rest the pointer on one to read its name. The **Play** button
samples the list in the editor and applies it to
the object, and **Stop** stops the preview and puts everything back as it was. What it moves is
written down before it starts (the object's position, rotation, scale and colour, and every property a
Tween Property card names) and put back on Stop, at the end of each pass and when the
editor saves or runs the scene, so the scene's saved bytes are never the middle of a preview. It plays
for real what Godot can play - a shake as a wobble, a punch as a swell, a tweened property walking to its
value, a sound, and the cards that move another node (a label's text, a bar, a particles node, a clip). A Spring card swings its value as the Spring node would, Slow One Object slows what is moving, Animation
Parameter moves the tree's value, and Chromatic Shake draws its split over the editor's view. It shows the waits and the two time cards (Hitstop and Slowmo) as time. A flash, a
zoom and the screen effects are drawn by the running game, a signal runs your own code and another
Juice Player runs its own list, so the editor skips those and says so. **Debug view** draws the
timeline of the plan, a bar per card at the time it starts, which is how you see why the flash came
late, and writes one line under it per card: played, shown as time, or not shown in the editor and why.

To hear or see one card, press the play mark on its head; it plays alone on the real object (whether
or not its box is ticked) and turns into a stop mark while it sounds. The menu of an open card adds
**Play from here**, which plays that card and everything under it. **Repeat the preview**, on the strip, is a toggle that plays the list again each
time it ends and reads the list as it is then, so a number you change while it repeats is the number the
next pass uses. **Try at strength** plays at any strength; it is the same number the toolbar's "at" box
sets, and neither is saved on the player.

---

## Share one list between many objects

A Juice list is a file that holds a Juice Player's whole list: every kind of card, with every
setting, including sounds, timing words, loops, signals and the cards that reach other nodes. A
moment file holds only the ten moment words; a Juice list holds everything.

1. In the FileSystem dock, right-click, choose **Create New > Resource** and pick **JuiceList**, or
   press the **Save as file** button under a Juice Player's list. The second one writes the player's list out as
   a Juice list with every card in it.
2. Double-click the file. Its Inspector is the same card editor a Juice Player has: add cards, drag
   them into order, open one to tune it, tick it off. A file has nothing to play on by itself, so it
   looks in the scene you have open for the Juice Players that hold it (step 3) and plays on one of
   them. Until a player holds it, the buttons are replaced by one line saying to drop the file on a
   player's slot.
3. Drop the file on the **Moment File** slot of every Juice Player that should play it. Now the file
   opened on its own shows Play, Stop and Skip, and its node pickers work. With one such
   player in the open scene it plays on that one. With several, a **Play on** choice above the
   buttons names each by its path in the scene, and the first in the Scene dock is chosen until you
   pick another (the choice lasts until the editor closes and is never saved in the file or the
   scene). Switch to another scene tab and the file looks again. Select a player and open its slot,
   and the buttons play the file on that player.

Edit the file once and every player using it changes, in the editor and in a running game, because a
player only reads the file while it plays. What a play counts down (the loops left, a chance roll) is
kept by the player and never written into the file, so two players can play the same file at the
same moment without stepping on each other.

An old moment file keeps working in the same slot, and it turns into a Juice list by itself:

- **On the first edit.** Open the file, or its slot on a player, and its steps already show as
  cards. Change anything and the file becomes a Juice list as part of that same edit, in place: the
  same path and the same uid, so every scene and script pointing at it keeps working. One **Ctrl+Z**
  gives you the old file back. A file you only look at is never rewritten.
- **All at once.** The Project Doctor says "N old moment files can become Juice lists" and the button
  under it converts every one of them in one undo step. Right-click an old moment file in the
  FileSystem dock and choose **Make a Juice list** for just that file.

The converted file plays the same cards, because a card of four keys is already a valid card. A
running game never converts anything; it only reads. One thing does change: a script that loads the
file and casts it to the old class, `load("res://hit.tres") as MomentResource`, gets nothing back from
a Juice list. Handing the file to a Juice Player's Moment File slot, or reading its `cards` (or its `steps`, for a list kept the older way), works
the same as before.

### Cards are small resources

A Juice Player, a Juice list and a moment file hold their cards in `cards`, an `Array[JuiceCard]`: one
small resource for each card, of its own kind. A shake is a `JuiceShakeCard` with an `amount`, `seconds`,
`fade_in`, `fade_out` and `curve`; a sound is a `JuiceSoundCard`; there is one for each of the sixty
kinds, and every name begins with `Juice` and ends with `Card`. In a script:

```gdscript
var shake := JuiceShakeCard.new()
shake.amount = 0.2
shake.seconds = 0.6
juice.cards.append(shake)
```

After `shake.` the editor offers the words that card takes, and a word that does not exist stops the
game on that line with its name, where a misspelt word in a Dictionary was quietly ignored. Every
card has `turned_off`, a Name (the resource's own) and `timing`, a small `JuiceTiming` holding its
delay, repeat, gap, clock, chance and strength window. A card with no timing plays straight away,
once, every time.

The editor looks the same as it did when the cards were Dictionaries: the card editor shows the
steps the cards stand for and writes cards back, in one undo step. A list saved the older way keeps
playing and turns into cards on its first edit, from the Doctor, or from the FileSystem menu, only
when every card in it can move whole. A word an older card leaves out has its own meaning (a shake
with no `amount` is full strength, a new one is 0.4), so turning a list over writes down what each
missing word played as. A sound or a curve made inside a card, with no file of its own, is kept.

A list is read once, when its player enters the scene or its cards are assigned, and again after a
card changes (every setting of a card tells the list). A card of your own that changes an export
while the game runs calls `emit_changed()` after it. Appending a card to `cards` from a script is
seen at the next play.

When ONE object needs its own tweaks, use Godot's own **Make Unique** in the slot's menu: that
object gets a private copy of the file and the others stay on the shared one. There is no
separate override system, because Godot already has one. A row that edits the list (Scale Juice
Amounts, Set Juice Card Field and the like) never writes into the shared file either: the first
edit takes a copy into that player's own list and lets the slot go.

Card settings that name a node, such as a Tween Property or a Spawn Scene card, are read from the
player that plays the file, so the same file works on every object whose nodes carry those names.
**Pick** stores the path from the player you are playing on, the same way the slot does. The file is
shared, so right after a pick (and whenever the card is shown) every other player of the open scene
that holds the same file is asked to find that node by that path; one that cannot is named in a quiet
line under the field. It is a note only: nothing is rewritten, so you decide whether to rename a node,
move the player or give that player its own copy with Make Unique.
From a script, `player.moment_file = load("res://hit.tres")` is the whole door.

---

## Which controller a Vibrate card rumbles

A **Vibrate** card has a **Controller** choice: every controller (the default, what older cards do),
the one used last, or controller 1 to 4. A script reaches the same choice with `vibrate()` for every
controller, `vibrate_controller(number, weak, strong, seconds)` for one by number (0 is the first),
and `vibrate_last_used(weak, strong, seconds)` for the one the player touched last. The last one
used is the controller that most recently sent a button press or a clear stick push; before any was
touched, or after it was unplugged, every controller rumbles instead.

A phone has one motor, so it buzzes at the stronger of the two strengths, and an iPhone may ignore
the strength and just buzz. Choosing one controller leaves the phone quiet. A web page cannot rumble
at all.

An Android game also needs the **Vibrate** permission ticked in its export preset (Project > Export,
under Permissions). Without it the phone never buzzes and nothing says why, so the Project Doctor
warns when an Android preset has it off and the project vibrates. It only reads
`export_presets.cfg`; ticking the box is yours to do. A pulse pattern needs no extra card: open the
card's **Timing** foldout and set **Repeat** (how many buzzes) and **Every** (seconds from the start of
one buzz to the start of the next, so keep it longer than **For** to leave a gap). The badge and the
list's length count every buzz. **Stop Juice**, **Restore Initial Values** and leaving the scene end the pattern and quiet
the motors the player started; a phone cannot be told to stop, so its last buzz finishes. In a script,
call `vibrate_pattern(times, every, weak, strong, seconds, controller)`, which takes the same Repeat (`times`) and Every (`every`) and ends the same way. `controller` is `EVERY_CONTROLLER` (the default), a controller number, or `LAST_USED_CONTROLLER`. `times` of 1 is one buzz, exactly `vibrate()`; an `every` shorter than `seconds` lets the buzzes overlap; an `every` of 0 buzzes once a frame. A second call while a pattern runs starts another pattern beside it, so a call made every frame piles up: call it once when the hit lands.

---

## A card of your own

When no card that ships fits, write one. A card of your own is a script that extends `JuiceCard`: its exports are the card's fields, its `play(target, strength)` is what happens when the list reaches it, and the Add card box lists it by itself under **Yours** as soon as the project knows the class. The Juice Player page of this pack shows the whole card (a screen flash of twenty lines) and the doors it can answer (`length`, `stop`, `restore`).

Three things about it that a plain list of cards would not tell you:

- **It is one more entry in the same list.** The card is saved as its class name, the address of its script and a key per export, so copying it, pasting it onto another object, moving the script and renaming the class all keep working, and a row can address it by its label like any other card.
- **Godot draws its fields.** Each export is drawn by Godot's own editor for its type, so a colour is a colour button, a range is a slider with its suffix, and a file is a file picker. The `##` line above an export is its tooltip.
- **The editor plays it only if it is a tool script.** That is Godot's rule for any script that runs in the editor, and Debug view says which of your cards it played and which it did not. In the game it always plays.

The same card can be written as an event sheet: a Custom Resource sheet that extends `JuiceCard`, whose editable variables are the fields and whose `play` function holds the actions. `eventsheet_addons/juice/screen_flash_card.gd` is exactly that, and it is the same plain script a person would write by hand, with a version line on top.

## Finding what went wrong

A card that does nothing is the hardest thing in a beat to see, so the player says so in words you can act on. Every warning it prints names the player, the card's label and the reason, once per card: a property the object does not have, a bus the project does not have, a sound that is not there, a node the card points at that is gone, a field no card holds.

Before the game runs, the Doctor reads each saved scene for the same two mistakes (a card that points at a node the scene does not have, and a card that names a file the project does not have) and files a warning for each. It reads the scene's saved bytes without instancing it, and it says nothing about a path it cannot judge from the file.

Between a sheet and its cards there are two doors. **Show its cards**, on the right-click menu of a row that plays a Juice Player, opens the scene the sheet runs in and selects that player so its list is in the Inspector. **Find what plays this**, on the strip under the list, lists the sheets that play the player and opens the one you pick.

## Every card, by its label

Everything the Inspector's list does has a row, and every one of them names ONE card by its
**label** - the name you typed on the card, or, for a card you never named, its own word. That is
the whole addressing scheme, so a list you tuned in the Inspector and a list your sheet retunes can
never disagree about which step is meant.

```
On Weapon changed
  -> FireJuice | JuicePlayer: Replace Juice Card  "kick"  with  {"verb": "recoil", "amount": Weapon.recoil}
  -> FireJuice | JuicePlayer: Set Juice Card Field  "shot"  "effect"  Weapon.sound
On Options screen shake changed
  -> FireJuice | JuicePlayer: Scale Juice Amounts  "camera"  Settings.shake_percent
```

The rows fall into four groups. The **editing** rows are the Inspector's own gestures: Add Juice Card,
Insert Juice Card Before, Replace Juice Card, Remove Juice Card, Move Juice Card To, Enable Juice Card and
Disable Juice Card, Set Juice Card Field, Set Juice Card Timing, Set Juice Card Chance, Rename Juice Card,
Duplicate Juice Card, Clear Juice Cards, Copy Juice Cards From, Load Moment File and Save Moment File, Set
Juice Player Strength, Set Juice Player Cooldown and Set Can Play While Playing.
A row that changes a card changes it for that object, for that run: enemies made from one scene each
keep their own list, so retuning one never retunes another, and the saved scene is never touched.

The **running-game** rows are the ones a designed list cannot have: Mute Juice Family (and Mute
Juice Family On Channel) silences a whole family at once, which is the accessibility option -
one row per switch; Scale Juice Amounts is the effect-strength slider, where half is still the
same beat; Scale Juice Timing multiplies every length and wait, so a snappier version needs nothing
retuned; Shuffle Juice Cards Between reorders a stretch; Pick One Juice Card Starting With ticks one of several and
unticks the rest; Jump To Juice Card, Skip Juice Card Once, Set Loop Count, Hold Here and Release Hold
move the head of a play that is already running.

The **asks** are Juice Card Is Playing, Has Juice Card, Juice Card Is Enabled, the looping condition For
Each Juice Card, and the readings Juice Card Count, Juice Card Label At, Juice Card Field, Juice Card Progress,
Juice Card Duration, Current Juice Card and Loops Left. A settings screen is For Each Juice Card over the
list, one switch per label, each one Disable Juice Card on the label it is about.

The **triggers** are On Juice Started and On Juice Finished, On Juice Card Started, On Juice Card
Finished and On Juice Card Skipped (which carries why: off, muted, chance, strength, or skipped once),
On Juice Signal, On Hold Reached and On Loop.

An edit row never writes into a moment file. A player whose file slot is filled is playing a beat
other objects may be playing too, so the first edit takes a copy of it into this list and lets the
slot go: the shared beat is unchanged, and this one is this object's own.

**When a label names nothing.** Rename a card and every row that named it goes on compiling, goes on
running, and does nothing. The editor says so before the game runs: the row takes the quiet amber
state, and the sentence is in the Doctor's Juice Players section and in the row's help strip once the
row is selected. It stays quiet without evidence, so a sheet no scene runs, a scene with no Juice
Player in it, and a label that comes from an expression all earn nothing rather than a guess.

---

## Channels: one row heard by everything listening

A quake should shake every prop in the level. A hit should shake the health panel. Neither wants a
list of references, and neither is really about the camera. **A channel is a group** - the same
groups the Node dock shows - so one row says the shake and everything listening hears it.

```
On Fridge ready
  -> Fridge | JuiceBehavior: Listen On Channel  "props"  and shake  "this node"
On Camera ready
  -> Camera | JuiceBehavior: Listen On Channel  "world"  and shake  "the camera"
On Truck passed
  -> Truck | JuiceBehavior: Shake Channel  "props"  with 0.5  for 0.6 s
```

A listener says what it shakes when the channel speaks: **the camera** (the pack's own screenshake,
held up for as long as the broadcast asked), **this node** (the node the behaviour is on, riding the
same noise around the pose it was found in - a HUD panel, a lamp, a sign), or **the screen** (the
colour channels, through Chromatic Shake). The answer is the node's, not the channel's, so a lamp
listening on two channels rattles the same way for both; a node that wants to do two different
things is two nodes. **Stop Listening On Channel** takes it off one channel and settles it back,
leaving every other channel it listens on alone.

The same three words answer on the Juice 3D pack, so one Shake Channel row reaches a prop in a 3D
level and a panel on the 2D interface and shakes both. **Play On Channel** does the same for a whole
group of Juice Players.

Nothing new is invented for any of this: Shake Channel is one `call_group`, a listener is a node in
that group, and the Node dock already tells you which groups a node is in.

---

## Springs under any property

A tween knows where it is going. A **spring** does not: it is pulled toward a value and overshoots,
which is why a spring reads as alive and a tween reads as animated. **Spring Property To** and
**Bump Property** take a property path, spelled exactly as the Inspector shows it - `modulate`,
`position`, `rotation_degrees`, `scale:x` - and write that property every frame until the spring
settles.

```
On Coin collected
  -> HUD | SpringBehavior: Bump Property  "scale"  Vector2(0.35, 0.35)
  -> HUD | SpringBehavior: Set Spring Damping And Frequency  "scale"  0.35  6.0
On Menu opened
  -> Panel | SpringBehavior: Spring Property To  "position:y"  240
```

Any number, `Vector2`, `Vector3` or `Color` property works. The type is read once, on the first row
that names the property, and the spring hands the same type back - so a camera's zoom, a light's
energy, a post effect's strength, a label's font size and a bar's value are all the same row with a
different path in it. There is no pack per target.

A **Bump** is the fastest juice there is: it adds velocity and never moves the target, so the
property leaves where it was and comes back on its own. One row, no duration, nothing to undo.
**Set Spring Damping And Frequency** is the two numbers a spring really has (how fast the bounce
dies out, and how many swings a second it wants), **Clamp Spring Between** stops it dead at a wall
instead of pushing through, and **Spring Is Settled**, **Spring Value Of** and **Spring Velocity Of**
read it back - drive a lean or a stretch off the velocity and the motion shows its own speed.

---

## Curves you own

Godot's transitions and easings are a fixed set. A **Curve** resource is not: it is a file in your
project, drawn in the Inspector, and **Tween Property Along Curve** reads it four ways.

```
On Chest opened
  -> Lid | TweenBehavior: Tween Property Along Curve  "rotation_degrees"  -95  over 0.4 s  (overshoot, to destination)
On Chest closed
  -> Lid | TweenBehavior: Tween Property Back  "rotation_degrees"  over 0.25 s
```

| Mode | What the property does |
| --- | --- |
| `to destination` | Travels from where it is to the final value along the curve. The everyday one |
| `relative` | Adds the final value times the curve to where it started - a nudge that returns if the curve does |
| `absolute` | Takes the final value times the curve outright: the curve *is* the motion |
| `remap` | Maps the curve's `0` and `1` onto two numbers you name |

A curve that rises past `1` and settles back is an overshoot; one that spikes early and falls away is
a flare. Two starter curves ship beside the Tween pack, and they are ordinary files: open one, drag
its points, rename it, duplicate it, or delete both. Nothing in the pack names them.

The first curve tween on a property records what that property held, and **Tween Property Back**
returns to that number however many tweens have run since - which is what a hover-out, a lid closing
or a panel sliding home is, without the number being typed twice. **Tween Property And Wait** is the
same tween with the rows under it waiting on it, so a beat reads as one column of rows rather than a
timer guessed to match.

---

## Blink: a rhythm as a file

Flash has one rhythm, its interval. A **blink pattern** has as many as you like: it is a
`BlinkPatternResource` holding a list of phases, and a phase is *on for this long, off for that long,
this many times*. Six fast winks and then three slow ones is two phases.

```
On Player hurt
  -> Player | FlashBehavior: Blink  starter_blink_invulnerable  for 1.5 s
On Player invulnerability ended
  -> Player | FlashBehavior: Stop Blink
```

**Blink Phase** answers which phase is playing, counting from `1`, so a row can tell the fast winks
from the slow ones that follow them, and **Is Blinking** is the guard. One starter file ships beside
the pack; retune it, rename it, duplicate it into the rhythm this game actually wants, or delete it.

A pattern is never a strobe. When the project has asked for no flashing - the plain `no_flashing`
metadata on `Engine` that every flashing thing here reads - no part of a blink is allowed to be
shorter than `0.4` seconds, and the host stays on the screen and steps between full and faint
opacity instead of disappearing. The pattern still plays, at a rate nobody can be hurt by. The same
ceiling holds every amount a moment's steps write, so a beat cannot be turned into a strobe by
raising its strength either.

---

## The room going under: audio sweeps and snapshots

Switching a bus is one thing (dry, then underwater). Moving it is what a hit actually sounds like:
the room going under for a tenth of a second and coming back.

```
On Boss hit
  -> Game | Audio Server: Muffle Bus  "Master"  to 400 Hz  over 0.08 s
  -> Game | Audio Server: Dive Bus Volume  "SFX"  to -8 dB  over 0.08 s
  -> Game | JuiceBehavior: Hitstop  0.12
On JuiceBehavior hitstop finished
  -> Game | Audio Server: Restore Bus  "Master"  over 0.25 s
  -> Game | Audio Server: Restore Bus  "SFX"  over 0.25 s
```

**Muffle Bus** walks a low-pass filter's cutoff down, **Dive Bus Volume** walks a level down through
an amplify effect, and **Wash Bus** grows a reverb's wet amount behind the sound with its dry left
alone. **Restore Bus** walks every kind this bus was swept by back to where it rested *before the
first sweep touched it* - home is where the mix was to start with, not where the last beat left it,
which is why a beat can muffle and dive without ever saying how to come back. **Bus Is Sweeping** is
the guard before a second sweep over the top of the first.

Three things worth knowing. The effect is **added once and kept**: the first Muffle on a bus adds a
low-pass filter opened so wide it does nothing, and every later Muffle reuses it, so your bus layout
gains one slot per kind and never gains another. The player's own volume is **never touched**,
because that number is theirs and a beat that moved it would leave their setting wherever the beat
happened to end. And **no snapshot ships**: **Snapshot Buses As** writes down every bus's level, mute
and solo under a name you choose, **Recall Bus Snapshot** puts it back (levels walked, mutes and
solos cut), and **Bus Snapshot Exists** is the guard. Take the first one at startup, call it
`normal`, and every later recall has somewhere honest to come back to.

---

## Haptics: a shape in the hand

A game does not think in motor strengths. It thinks in shapes: this is a tap, this is an alarm, the
car is on gravel. A shape is a **HapticPatternResource** you own - how hard, how long, how many
times, and the air between the pulses - and one row plays it on whatever the player is holding.

```
On Weapon fired
  -> Game | Vibration: Haptic  pattern_recoil
On Options haptics slider changed
  -> Game | Vibration: Set Haptic Strength  Settings.haptics_percent
```

**Haptic Emphasis** is one short strong knock with no file behind it; **Haptic Continuous Start** and
**Haptic Continuous Stop** are the engine rumble; **Haptic Is Playing** and **Haptics Can Be Felt**
are the two questions. **Set Haptic Strength** is the player's own dial, and every haptic row
multiplies itself by it, so `0` turns the whole vocabulary off with no branch anywhere in a sheet.
No Flashing does not touch it: a rumble is not light.

Nothing ships. There is no house "success" and no house "failure", because how a game feels in the
hand is the game's; a new pattern opens on the one shape that is not a taste, a single short tap at
full strength. The gap is what makes a repeat a repeat, so the air between pulses sits beside the
repeat count in the file.

**The silence is deliberate.** On the web there is nothing to rumble, and on a desktop with no pad
there is nothing either, so the rows do nothing at all, quietly, with no warning per hit. The
Doctor's ship-it section says it once for the whole project, because it is one decision: carry the
same beat in sound or picture too.

---

## The sequencer: a grid of moments on a beat

Lights that pulse on the beat are, in most games, a counter and a modulo in a per-frame row, and
changing the pattern means rewriting the arithmetic. What the pattern actually is is a grid: a track
per thing that can fire, a step per beat subdivision, and a name in the cells that should fire. A
**SequenceResource** is that grid, and these rows play it.

```
On Level ready
  -> Stage | Sequencer: Play Sequence  chorus_grid  at 0 bpm
On Sequence Step
  -> HUD | HUDKitBehavior: Set Label  "beat"  str(Sequencer.Current Sequence Step)
```

A crossed cell is said twice, both times in the engine's own plumbing: once as this node's
`sequence_stepped` signal, which **On Sequence Step** connects to (a plain signal your sheet declares
for itself, `sequence_stepped(track, step, name)`), and once to the **group the track is named
after**, so a `lights` track reaches every light listening on it and no reference is held anywhere.
A light in that group with a moment of that name plays it.

**The song is the clock.** With a Music autoload in the tree the grid reads the song's own beat
position and cannot drift from what the player hears; with no song it counts its own beats from the
tempo it was given, which is what keeps a browser tab that throttles frames landing on the beat. A
tempo of `0` on the row means the one the file was saved with. **Set Sequence Tempo** changes it
without restarting, **Jump To Sequence Step** moves the head (the step named is the next one said out
loud, so `0` starts the pattern again), **Stop Sequence** parks the head, and **Sequence Is Playing**
and **Current Sequence Step** read it back. Tracks are their own length, so a four-cell track and a
three-cell track run against each other and a cross-rhythm costs nothing.

Nothing ships here either: a new grid is empty, and the first track is the first thing you add.

---

## A bar that lags

A bar with a lag is the one HUD element every game has, and it is the cheapest juice in this guide.

```
On Game ready
  -> HUD | HUDKitBehavior: Set Bar Lag  "HealthBar"  0.6  Color(0.4, 0.05, 0.05)
On Player damaged
  -> HUD | HUDKitBehavior: Set Bar  "HealthBar"  Player.health
```

Run **Set Bar Lag** once at startup and the bar grows an underlay that stays where the value used to
be, waits those seconds, then slides down to the new value. The player sees how much they just lost
rather than only how much they have left. A bar going UP has nothing to trail, so the underlay lands
with it. **Bar Lag Value** reads where the underlay has got to, and **Is Bar Lagging** is true while
it is still catching up - the pair a "you are about to die" flash reads.

The lag **watches the bar** rather than being told, so it does not matter whether the value came
from a Set Bar row, from a sheet writing the Range directly, or from an animation. Seconds of `0`
takes the underlay away again.

---

## Load juice early, behind a loading screen

The first time a game needs a Juice list, Godot reads the file, its card kinds, its sounds and the scenes it
spawns. That happens once, in the frame it is needed in. On the PC this was measured on, the first play of a list
with six kinds of cards made one frame of about 30 ms, and one with twenty kinds about 90 ms. Loaded early, the
same first play took 1 ms and 4 ms.

What is in the level already needs nothing: a Juice Player in the scene is loaded with the scene. Load early what
comes later, such as an enemy that is spawned in the middle of the game, or a moment played by its name.

```
On Ready
  -> System: Load "res://enemies/slime.tscn" in the background
  -> System: Load "res://moments/big_hit.tres" in the background

On Process
  Condition: System: "res://enemies/slime.tscn" has finished loading
  Condition: System: "res://moments/big_hit.tres" has finished loading
    -> System: Change scene "res://levels/level_1.tscn"
```

- The rows are **Load File In The Background** and **File Has Finished Loading**, in the Scene section. They take
  any file, so sounds, looks and scenes load the same way. In a script it is Godot's own line:
  `ResourceLoader.load_threaded_request("res://moments/big_hit.tres")`.
- Nothing else changes. Spawn the enemy and play the moment as always, and Godot uses what is there. It stays
  loaded, also after a change of scene, until the game ends. A game started from the editor then closes with a
  warning about leaked objects, which is harmless.
- A play that comes before the file is ready works too: it waits for the rest, as it would without the row. Asking
  twice does no extra work. A file that does not exist is one error in Output, and File Has Finished Loading stays
  false for it, so a loading screen that waits for a misspelled path never ends.
- **A web game exported without threads cannot load in the background.** There the row loads the file at once and the
  game stands still until it is done. Behind a loading screen that is fine. With **Thread Support** on in the web
  export the game keeps running.

A screen effect also takes a little longer in its first frame, because the graphics card builds its shader then. The
Screen FX layer builds the one that several colour effects share while its scene loads. The others are built when
they are first used.

---

## What a beat costs on a phone and in a browser

Every piece in this guide was built to the same three rules, because a beat that stutters is worse
than no beat at all.

**On process parks itself.** A behaviour that is not doing anything calls `set_process(false)` and
costs exactly zero frame time. A Juice Player with no play running, a Juice behaviour whose shake
has faded to nothing, a spring bank where every spring has settled, a stopped sequencer head, a HUD
with no bar lagging, and a level full of channel listeners with nothing shaking are all free. A
channel listener in particular is a group membership, which costs no frames at all until a broadcast
wakes the tick the behaviour already had.

**Nothing allocates per frame.** The per-frame work in a play is arithmetic on values the play
already holds. Where a walk is a tween it is one `Tween`, which the engine parks and frees the moment
it lands, so a swept audio bus and a curve tween both cost nothing at rest.

**The costs that are real, named honestly.** A screen effect works on every pixel of the screen, so it
is the one thing in here that is measured in fill rate rather than in a few floats. Most of them also
copy the whole screen first, every frame they are on. A vignette, a letterbox and scanlines do not:
they are laid over the picture, so a vignette pulse is the cheap one to reach for. Colour effects that
follow each other in the Screen FX stack (saturate, desaturate, colour grade, dither, film grain)
share one copy. A chromatic shake, a bloom, a double vision or a ghosting takes a copy of its own.
None of this has been measured on a phone or in a browser, so there play one effect that copies the
screen at a time, and watch the frame rate on the weakest device you mean to run on. A reverb Wash is the costliest of the three audio
sweeps, being a real effect on a bus. And a screen reader is a cost, counted once for the project
rather than once per beat.

**Lighter effects** are one row of the Screen FX pack: **Set Effect Quality**, Lighter. Bloom takes fewer reads
of the screen and glows a little coarser. Shockwaves, fades, smears, inverts and colour splits look the same for
less work, and so does what the Juice behaviours draw over the screen. The beat stays the same: its timing, its
strength, its sounds and its signals. It is a graphics setting for slow devices, and the Screen FX guide shows it in
an options menu. The player's own comfort setting is Scale Juice Amounts, and neither changes the other.

**On the web specifically:** there is no rumble, so the haptics rows are silent and say so once in
the Doctor rather than warning per hit; no threads are assumed anywhere, so nothing in a beat waits
on one; and a tab that throttles frames is exactly why the sequencer reads the song's own playback
position rather than counting frames. A dropped frame never eats a beat - a frame long enough to
cross three steps says all three, in order.

**Two habits that pay for themselves.** Scale Juice Amounts and Mute Juice Family give a
mobile build a lighter version of the same beat with nothing rewritten and no second list to keep in
step. And a beat that reaches far - a quake, an explosion - is one Play Moment At with a range,
which does its distance arithmetic once per play, rather than one moment per object in earshot.
