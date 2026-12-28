# FPS Controller

FPS Controller is a complete first-person / third-person character controller you attach under a
`CharacterBody3D` and drive from event-sheet rows. It handles mouse look (yaw on the body, pitch
on the head), arrow-key movement relative to where you look, Shift sprint, Space jump with
gravity and **coyote time** (the ground jump still fires for a tenth of a second after you walk
off a ledge, so presses never feel dropped), landing detection, and a one-action camera-mode switch
between first and third person.
Movement tech is built in: **crouch** (hold Ctrl - the capsule physically shrinks, and standing
is ceiling-checked so you cannot pop up inside a vent), **crouch slide** (crouch while
sprinting), **wall ride** (hold forward against a wall mid-air to glide along it), and
**wall jump** (press jump mid-air against any wall) - each with its own triggers, so a camera
lean or a sound is one row away.
The bundled **FPS Arena** showcase (`demo/showcase/fps_arena/`) is the reference setup - open it,
press play, and walk around before wiring your own. **Boomer Level** (`demo/showcase/boomer_level/`)
is the same rig with the feel knobs turned up: a weapon under the Head that bobs and sways, air
control and the bunny hop on, and a keycard, a locked door and two grunts to use them on.

It ships as the **`FPSController`** behavior: add it as a child of your player and the pack's
vocabulary appears in every sheet's picker, node-targeted at that player.

## Table of Contents

1. [Where this pack shines](#where-this-pack-shines)
2. [The rig it expects](#the-rig-it-expects)
3. [Setup](#setup)
4. [ACE reference](#ace-reference)
5. [Reading it from expressions](#reading-it-from-expressions)
6. [Use cases](#use-cases)
7. [Tips and common mistakes](#tips-and-common-mistakes)

---

## Where this pack shines

- **A playable 3D character in one attach.** No input code, no camera math - attach, add the
  camera rig, press play.
- **First AND third person from the same setup.** `Toggle Camera Mode` slides the camera along a
  spring arm; walls never clip through it (SpringArm3D does the work).
- **Sheet-driven feel tuning.** Speed, sprint, jump, sensitivity, and pitch clamps are exported
  knobs AND runtime actions - a speed-boost pickup is one `Set Move Speed` action.
- **Reactive hooks.** `On Jumped`, `On Landed`, and `On Camera Mode Changed` are triggers -
  play a sound on land, kick particles on jump, swap HUDs per camera mode.

## The rig it expects

```
Player (CharacterBody3D)          <- attach FPSController under this
├─ CollisionShape3D (capsule)
├─ MeshInstance3D (your model)
├─ Head (Node3D, at eye height)   <- pitch happens here
│  └─ Arm (SpringArm3D, yaw 180)  <- ~0 length = first person, Camera Distance = third
│     └─ Camera3D (yaw 180)
└─ FPSController (the behavior)
```

The two 180° turns make the SpringArm3D extend BEHIND the player while the camera still faces
forward. Copy the rig from the FPS Arena showcase if in doubt - names matter (`Head`, `Arm`):
the behavior finds them by name and quietly skips what's missing.

## Setup

1. Build the rig above (or copy the showcase's Player).
2. In the sheet editor: Tools → Attach to Selected Node, or drag
   `eventsheet_addons/fps_controller/fps_controller_behavior.gd` onto a child node of the player.
3. Press play. The arrow keys move (if you want WASD, add W, A, S, D to `ui_up`, `ui_left`, `ui_down`, `ui_right` in Project Settings > Input Map), the mouse looks, Shift sprints, Space jumps, Esc frees the
   mouse. Movement uses Godot's built-in `ui_*` actions, so it works in a fresh project with no
   Input Map edits.

## ACE reference

| Kind | Name | What it does |
|------|------|--------------|
| Trigger | On Jumped | Fires the moment a jump launches. |
| Trigger | On Landed | Fires the frame the host touches the floor again. |
| Trigger | On Camera Mode Changed | Fires when first/third person flips. |
| Action | Jump | Launches upward with Jump Velocity (also fires On Jumped). |
| Action | Set Gravity Direction | Points gravity along a new 3D direction (normalized for you). `(0, 1, 0)` walks on ceilings - floor detection and jumps follow. A tilted direction still pulls correctly but the run plane stays world-horizontal. |
| Action | Claim As Mine (node) | Marks something as belonging to this character - the round it just fired, the grenade it threw, the turret it dropped. Friendly fire is then refused, the kill is credited, and a turret this character placed still scores as its own. |
| Action | Add Look (x, y) | Turns the view by a mouse delta - the same action the built-in mouse look calls. |
| Action | Set Third Person (enabled) | Switches camera mode explicitly. |
| Action | Toggle Camera Mode | Flips first/third person. |
| Action | Apply Camera Mode | Re-applies the mode to the Arm (after swapping rigs at runtime). |
| Action | Capture Mouse / Release Mouse | Locks the cursor for looking / frees it (Esc also frees it). |
| Action | Set Move Speed / Set Sprint Multiplier / Set Mouse Sensitivity | Runtime feel tuning. |
| Action | Set Move Speed While Firing (speed, seconds) | Holds the host to a shooter's walking speed for a moment after a shot: sets Firing Move Speed and opens the firing window for the given seconds. |
| Action | Crouch / Stand Up / Set Crouching (enabled) | Crouches (capsule shrinks to Crouch Height, Head drops, speed drops to the crouch multiplier) / stands - refused while a ceiling blocks the headroom. Held Ctrl drives these automatically. |
| Action | Stop Sliding | Ends a crouch slide early (you stay crouched). |
| Action | Jump / Air Jump | Launches up with Jump Velocity: Jump fires On Jumped, Air Jump is the mid-air (double) jump firing On Air Jumped. The tick calls the right one automatically; call them for scripted or power-up jumps. |
| Action | Reset Jumps | Refills the mid-air jump budget now (e.g. a double-jump power-up) without landing. |
| Action | Set Coyote Time (seconds) | Retunes the coyote grace window at runtime (0 turns it off) - a floaty-feel power-up, a hard-mode toggle, a per-level tweak. |
| Action | Wall Jump | Kicks off the touched wall: Jump Velocity up + Wall Jump Push away (the push fades over ~0.5 s). Pressing jump mid-air against a wall does this automatically. |
| Action | Stop Wall Ride | Detaches from the wall; full gravity resumes. |
| Trigger | On Crouched / On Stood Up | Crouch state changes. |
| Trigger | On Slide Started / On Slide Ended | The crouch slide window - great for a camera tilt. |
| Trigger | On Wall Ride Started / On Wall Ride Ended | Wall contact glide begins/ends - lean the camera here. |
| Trigger | On Wall Jumped | A wall jump launched. |
| Trigger | On Air Jumped | A mid-air (double / triple) jump launched - fire dust or a sound here. |
| Action | Bob With Movement (weapon) | Bobs a node up and down as the host runs, Bob Amount tall and Bob Period long, scaled by how fast you are actually moving - so it fades to nothing when you stop. Run it every tick on your weapon node. |
| Action | Sway With Mouse (weapon) | Lets a node lag behind the view as you turn, by Sway Amount, catching back up at Sway Speed. Run it every tick on the same node. |
| Action | Set Air Control (share) | Retunes how much of the run the host keeps in mid-air (1 = full ground control, 0 = pure momentum). |
| Condition | Is Bunny Hopping | True on the frame a landing became the next hop instead - jump was still held as the feet touched down. |
| Condition | Is Sprinting | True while Shift is held. |
| Condition | Is Firing | True while the firing window opened by Set Move Speed While Firing is still open - the cue for a weapon-ready pose. |
| Condition | Is First Person | True in first-person mode. |
| Condition | Is Crouching / Is Sliding / Is Wall Riding | The movement-tech states. |
| Condition | Can Stand Up | True when there is headroom to stand (no ceiling above the crouched capsule). |
| Condition | Can Jump | True while some jump is available right now: on the floor, inside the coyote window just after leaving it, against a wall with Wall Jump enabled, or holding a mid-air jump. Show a jump prompt or gate a jump sound with it. |
| Expression | Current Speed | Horizontal speed in m/s (drive a speed HUD or FOV kick). |
| Expression | Look Yaw / Look Pitch | The current view angles in degrees. |
| Expression | Wall Normal X | The touched wall's outward normal, X component (zero off-wall) - the wall-jump push direction; feed it to a camera lean. |
| Expression | Wall Normal Z | The touched wall's outward normal, Z component (zero when not on a wall). |

Exported knobs (Inspector or sheet variables): Move Speed, Sprint Multiplier, Jump Velocity,
Max Jumps (1 = single, 2 = double jump, 3 = triple - the extras are mid-air),
Coyote Time (the grace window, 0.1 s by default, in which the GROUND jump still fires just after
walking off a ledge - it is the floor jump, so it never spends the air-jump budget, and taking it
closes the window so a coyote jump can never chain into a second ground jump; 0 turns it off),
Gravity, Gravity Direction, Mouse Sensitivity, Pitch Min/Max (`pitch_max` is the highest look angle in degrees, how far you can look up), Third Person, Camera Distance, Capture Mouse On Ready.
Feel knobs: Air Control (how much of the run survives into the air, as a share - 0.35 by default),
Keep Momentum (the bunny hop: landing with jump still held hops straight back off and the landing
frame keeps the speed it came in with), Bob Amount + Bob Period (the weapon bob), Sway Amount +
Sway Speed (how far a weapon lags behind the view and how fast it catches up), Firing Move Speed (`firing_move_speed`, the walking speed in metres per second while firing, 2.5 by default; it replaces Move Speed during the firing window), Gyro Aim (`gyro_aim`, off by default: aim with the device's gyroscope as well as the mouse, so the phone itself turns the view; on desktop the sensor reads 0 anyway) + Gyro Sensitivity (`gyro_sensitivity`, how far a turn of the device moves the view, in mouse pixels per radian per second, 220 by default; higher is twitchier).
Movement tech knobs: Crouch Height + Crouch Speed Multiplier; Slide Enabled + Slide Boost Speed +
Slide Min Speed (the speed a crouch must be moving at to slide - default just above walking, so
only a sprint-crouch slides) + Slide Duration; Wall Ride Enabled + Wall Ride Gravity Scale +
Wall Ride Max Time + Wall Ride Min Speed; Wall Jump Enabled + Wall Jump Push.

### How the tech reads your rig

- **Crouch** finds the host's capsule `CollisionShape3D` automatically, duplicates the shape
  resource on first use (so a capsule shared between scenes never shrinks globally), shortens it
  toward the floor, and drops the `Head` by the lost height. Standing sweeps the body upward
  first - blocked headroom keeps you crouched, and the stand retries each frame the key is up,
  so you pop up the moment you clear the vent.
- **Crouch slide** starts when you crouch while moving at Slide Min Speed or faster on the
  floor: direction locks, speed decays from Slide Boost Speed down to crouch-walk pace over
  Slide Duration. Jumping or Stop Sliding ends it early.
- **Wall ride** engages mid-air when you hold forward against a wall with enough speed: gravity
  drops to Wall Ride Gravity Scale and a slight stick keeps you glued until the timer, the wall,
  or your speed runs out.
- **Wall jump** works from a ride or any mid-air wall touch: up at Jump Velocity, away at Wall
  Jump Push, and the push decays over about half a second so air control comes back smoothly.
- **Coyote time** opens a Coyote Time window (0.1 s) the moment you leave the floor without
  jumping; a jump press inside it is the ordinary ground jump (On Jumped, not On Air Jumped) and
  spends none of the Max Jumps air budget. Taking it closes the window, and past the window a press
  falls through to a wall jump or an air jump exactly as before. Set Coyote Time 0 turns it off.

### Inspector properties are ACEs too

Every property this pack exposes in the Inspector is also reachable from the picker, generated for you:
an expression named after the property reads it, a **Set ...** action writes it, and for number properties
**Add To ...** and **Subtract From ...** adjust it by an amount. They sit in the pack's own category
alongside the vocabulary above, so any knob you can set in the Inspector is also something a sheet can read and
change while the game runs.

## Reading it from expressions

The ƒx **Expressions** panel lists this pack's settings and readings under the object's own name
once the behaviour is attached (under **Other behaviours** until then), ready to insert:

- `$FPSController.ai_controlled` inserts the **Ai Controlled** entry straight into any expression
- `$FPSController.camera_distance` inserts the **Camera Distance** entry straight into any expression

The `$FPSController` token stays selected after insert, so retargeting to your child's actual name
is one keystroke, or a node drag. Attaching this behaviour at runtime instead? Set **Behaviour
lookups** in **EventSheets Settings** to `get_node_or_null` and the same entries insert as
`get_node_or_null("FPSController")` chains. These find the child only by that name, and a child added from code
gets a name such as `@Node@3` unless you give it one: set its `name` to `FPSController` before `add_child()`, or
put the running node's real name in the entry. While **Live Values**
streams from a running game, the list is read from the running node, so a behaviour attached at
runtime appears under its real name. With your node selected in the Scene dock, or its scene open,
the list is read from that node's own children before you press Run.

## Use cases

1. **Landing thud.** `On Landed → PlaySound "thud"` - two rows, no state tracking.
2. **Speed pickup.** On the pickup's body_entered: `Set Move Speed 9` + `Every 5 seconds →
   Set Move Speed 5` to wear off.
3. **Sprint FOV kick.** `On process + Is Sprinting → set $Player/Head/Arm/Camera3D.fov to 85`,
   else back to 75 - Current Speed makes it proportional if you want.
4. **Cutscene control.** `Release Mouse` + `Set Third Person true` when dialogue starts;
   `Capture Mouse` + restore on end.
5. **Ladder / low-gravity zones.** An Area3D toggles the Gravity knob - the controller keeps
   working, just floatier.
6. **Slide dash with a camera kick.** `On Slide Started → Juice 3D: FOV Punch 8` and
   `On Slide Ended → (nothing - the punch recovers itself)`. Sprint, tap Ctrl, feel the speed.
7. **Wall-run lean.** `On Wall Ride Started → Juice 3D: Lean (Wall Normal X * -12, 0.2)` then
   `On Wall Ride Ended → Lean (0, 0.25)` - the camera banks into the wall and levels out.
8. **Vent crawl gate.** `Is Crouching + not Can Stand Up → show "find the exit" hint` - the
   ceiling check doubles as a "am I inside a crawlspace" test.
9. **Parkour chain telegraph.** `On Wall Jumped → Juice 3D: Recoil 1.0 0.3` + a whoosh sound -
   every kick off a wall gets tactile feedback.
10. **Speedometer HUD.** `On process → set SpeedLabel.text to round(Current Speed)` - the
   expression is horizontal m/s, so it reads zero at the top of a straight-up jump, which is
   exactly what a speed readout should do.
11. **Aim-down-sights.** While aim is held: `Is First Person → Set Mouse Sensitivity 0.08` (and
   narrow the camera FOV); on release `Set Mouse Sensitivity 0.25` - fine control while scoped,
   snappy turns when not.
12. **Stamina sprint.** `On process + Is Sprinting → subtract 1 from stamina`; at zero
   `Set Sprint Multiplier 1`, then once the Timer pack's regen delay refills the bar,
   `Set Sprint Multiplier 1.6` - Shift never stops working, it just stops being faster.
13. **Slide tackle.** On touching an enemy: `Is Sliding → hurt them with the Health pack` - the
   slide window doubles as the attack window, no extra hitbox state to track.
14. **Runtime rig swap.** Swapping the camera rig mid-game (a vehicle seat, then back on foot)?
   After re-adding the `Head`/`Arm` nodes call `Apply Camera Mode` - it re-applies the current
   mode to the new Arm, the edge case that otherwise leaves a first-person arm at third-person
   length.
15. **Compass strip.** `On process → scroll the compass texture by Look Yaw` - the expression is
   already in degrees, so 0-360 maps straight onto a wrap-around compass HUD.
16. **Ledge jumps that never feel dropped.** Nothing to build: with Coyote Time at its 0.1 s
   default, a jump pressed a hair after walking off a rooftop still fires as the ground jump.
   Tune it in the Inspector like Jump Velocity; set it to 0 for a strict "feet on the floor"
   game, or 0.15 for a floaty, forgiving one.
17. **Jump prompt.** `On process + Can Jump → show the A-button hint`, `else → hide it` - the
   condition already knows about the floor, the coyote window, walls and banked air jumps, so
   the prompt agrees with what a press would actually do.
18. **Hard mode / floaty power-up.** `On Setting Changed "hard_mode" → Set Coyote Time 0` and
   `On feather pickup → Set Coyote Time 0.25` + `Every 10 seconds → Set Coyote Time 0.1` to
   wear off - the same knob a designer tunes, driven by rows at runtime.

19. **A weapon with weight.** `On process → Bob With Movement $Head/Weapon` and
    `On process → Sway With Mouse $Head/Weapon` - two rows, and the thing in your hands starts
    behaving like an object rather than a decal on the camera. Bob Period is the footstep rhythm and
    Sway Speed is the weight: a pistol at 14 flicks, a rocket launcher at 5 wallows.
20. **Bunny hopping.** Keep Momentum is on by default: land with jump still held and the host hops
    straight back off, keeping the speed it came in with. `Is Bunny Hopping → play the chain sound`
    gives it a voice, and a counter on the same condition is a speedrun HUD.
21. **Ice level.** `On entering the ice zone → Set Air Control 0.05`, and back to `0.35` on the way
    out - the same run, with the steering taken away, which is what ice feels like.
22. **Rocket jumping that lands well.** Explode At throws the host with a real impulse, and Air
    Control decides whether the launch is preserved or steered away in the first half second. Leave
    it low for an arc a player has to commit to, raise it for a forgiving one.
23. **Grounded shooter.** Air Control 0.15, Keep Momentum off, Bob Amount up and Bob Period long -
    the parkour knobs untouched and the same controller reads as a heavy, planted soldier.
24. **Aim-down-sights that steadies the weapon.** While aim is held, `Set Sway Amount 0.0005` and
    `Set Bob Amount 0.01`; on release put them back. The weapon settles when you brace it, which is
    the whole visual grammar of aiming without a second animation.
25. **Sprint bob.** Bob Amount and Bob Period are ordinary knobs, so `Is Sprinting → Set Bob Period
    0.4` (and back to 0.6 otherwise) makes the run read faster in the hands as well as on the floor.

### Other use cases

**Horror flashlight walk.** Move Speed low, Sprint Multiplier barely above 1, Mouse Sensitivity soft, and the parkour knobs off - the same controller reads as dread instead of freerunning purely through the exported knobs.

**Speedrun practice room.** Timestamps taken on the jump and landing triggers grade bunny-hop timing on a HUD, while Current Speed paints a live speed graph for route optimization.

**Cozy third-person walker.** Set Third Person on ready with a long Camera Distance and a gentle Move Speed, and the pack becomes an over-the-shoulder controller for a farming or exploration game with no shooting at all.

**Moon base airlocks.** Rooms swap the Gravity knob as the player crosses between the artificial-gravity decks and the lunar surface, so the jump feel changes with one row per door.

**Kart hybrid.** Climbing into a kart releases the mouse and hides the player while the vehicle takes over; hopping out re-captures the cursor and the controller resumes exactly where it left off.

## Tips and common mistakes

- **The camera pitches from the Head, not the camera.** Put the Head at eye height and leave
  the Camera3D's transform alone (besides the rig's 180° yaw).
- **No `Head` child = no pitch, no camera modes.** The behavior still moves and jumps; it just
  skips what it can't find. Name the nodes exactly `Head` and `Arm`.
- **Mouse won't turn?** The cursor must be captured - Capture Mouse On Ready is on by default,
  and clicking Capture Mouse re-locks after an Esc.
- **Custom keys.** Movement reads `ui_left/right/up/down` and jump reads `ui_accept`; remap
  those actions in the Input Map, or call Jump / Add Look from your own input events for fully
  custom bindings. Crouch is held Ctrl the same way - or call Set Crouching from any input you
  like (a toggle-crouch is `Set Crouching (not Is Crouching)` on your keybind).
- **"My slide never triggers."** The slide needs Slide Min Speed at the moment you crouch - the
  default (6.5) sits between walk (5) and sprint (8) on purpose. Sprint first, then crouch. If
  you want every moving crouch to slide, lower Slide Min Speed below your walk speed.
- **"Wall ride won't start."** It needs all four: airborne, touching a wall, holding forward,
  and moving at Wall Ride Min Speed. Run ALONG the wall, not into it - a head-on push has no
  tangential speed left after the wall eats it.
- **Turn tech off per game.** Slide, wall ride, and wall jump each have an Enabled knob - a
  slower tactical game can keep crouch and drop the parkour without touching the sheet.
