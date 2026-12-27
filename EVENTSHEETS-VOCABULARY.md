# Project vocabulary - Godot EventSheets

> Generated - do not edit. Regenerate via the dock (Tools → Vocabulary Doc…) or
> `godot --headless --path . --script tools/vocabulary_doc.gd`.

## Sheets

### compiler_golden_sheet (`res://tests/fixtures/compiler_golden_sheet.tres`)
Node script extending `CharacterBody2D`.

#### Properties
- `health: int` (default `100`)
- `speed: float` (default `200.0`)

## Script packs

### SimpleAbilitiesBehavior (`res://eventsheet_addons/abilities/abilities_behavior.gd`)
@ace_category("Abilities") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Ability Activated**
- **On Ability Ready**
- **On Ability Created**
- **On Ability Removed**
- **On Stack Consumed**
- **On Stack Gained**
- **On Max Stacks Reached**

#### Conditions
- **Has Ability** (`id: String`)
- **Is Ability Ready** (`id: String`)
- **Is Ability Active** (`id: String`)
- **Is Ability Enabled** (`id: String`)
- **Has Stacks Available** (`id: String`)
- **Ability Has Tag** (`id: String, tag: String`)
- **Current Ability Is** (`id: String`)
- **Is Skill Ready** (`id: String`) - The same readiness question in the skill words. A game whose active skills and whose passive tree are one vocabulary asks Is Skill Ready beside Upgrades' Is Unlocked and never has to remember that one of them is spelled "ability".

#### Actions
- **Create Ability** (`id: String`) - Grants an empty ability (no cooldown, 1 stack, enabled). Fires On Ability Created if new.
- **Create Ability With Cooldown** (`id: String, seconds: float, reset_instantly: bool`) - Grants an ability and sets its cooldown. reset_instantly=true starts it ready.
- **Create Ability With Cooldown And Stacks** (`id: String, seconds: float, max_stacks: int, reset_instantly: bool`) - Grants a charge-based ability; each stack regenerates over `seconds`. reset_instantly=true starts full.
- **Create Temporary Ability** (`id: String, seconds: float`) - Grants an ability that auto-removes after `seconds`. Calling again refreshes the timer.
- **Remove Ability After Duration** (`id: String, seconds: float`) - Schedules removal of an existing ability after `seconds`.
- **Remove Ability** (`id: String`) - Deletes an ability and all its data. Fires On Ability Removed.
- **Clear All Abilities** - Removes every ability. Fires On Ability Removed for each.
- **Activate Ability** (`id: String`) - Activates an ability if it is ready: consumes a stack, starts regen, fires On Ability Activated.
- **Use Skill** (`id: String`) - Uses a skill: consumes a charge, starts its cooldown and fires On Ability Activated. The skill wording for Activate Ability, so active skills and an Upgrades tree read alike.
- **Set Ability Cooldown** (`id: String, seconds: float`) - Puts an ability on cooldown (scaled by the global cooldown multiplier).
- **Reset Cooldown** (`id: String`) - Refreshes an ability: clears its cooldown AND grants the next charge back, so a spent ability is ready again (readiness is charge-based). The kill-refresh / cooldown-reset mechanic. On a full ability it just clears the timer.
- **Set Max Stacks** (`id: String, max_stacks: int`) - Changes max charges (current stacks clamp down).
- **Set Stacks** (`id: String, stacks: int`) - Sets current charges (clamped 0..max).
- **Add Stacks** (`id: String, count: int`) - Adds charges up to max. Fires On Stack Gained, and On Max Stacks Reached if it would overflow.
- **Consume Ability Stack** (`id: String`) - Removes one charge without activating; starts regen if needed.
- **Set Ability Enabled** (`id: String, enabled: bool`) - Enables or disables activation.
- **Set Ability Active** (`id: String, active: bool`) - Sets the active flag (for channeled / toggle abilities).
- **Set Ability Data** (`id: String, key: String, value: String`) - Stores a custom key/value (string) on an ability.
- **Add Tag** (`id: String, tag: String`) - Tags an ability (safe if it already has the tag).
- **Remove Tag** (`id: String, tag: String`) - Removes a tag from an ability.
- **Clear All Tags** (`id: String`) - Removes every tag from an ability.
- **Set Abilities With Tag Enabled** (`tag: String, enabled: bool`) - Enables/disables every ability carrying a tag.
- **Remove All Abilities With Tag** (`tag: String`) - Deletes every ability with a tag. Fires On Ability Removed for each.
- **Reset Cooldown For Abilities With Tag** (`tag: String`) - Refreshes every ability with a tag: clears each cooldown and grants a charge back, so a whole group is ready again.
- **Set Cooldown Multiplier** (`multiplier: float`) - Global cooldown scaling for all future Set Cooldown calls (0.8 = 20% cooldown reduction).
- **Load Ability Set** (`resource: Resource`) - Creates every ability listed in an AbilitySetResource (.tres): id, cooldown, max stacks, temporary duration, and comma-separated tags. Each is granted ready. Drop the resource in the Inspector to auto-load on ready, or call this to swap loadouts at runtime.

#### Expressions
- **Current Ability ID**
- **Cooldown Remaining** (`id: String`)
- **Cooldown Progress** (`id: String`)
- **Stacks** (`id: String`)
- **Skill Charges** (`id: String`) - A skill's remaining charges, in the skill words - the number a hotbar prints on the icon.
- **Max Stacks** (`id: String`)
- **Stack Cooldown Remaining** (`id: String`)
- **Stack Progress** (`id: String`)
- **Expiration Time** (`id: String`)
- **Expiration Progress** (`id: String`)
- **Max Expiration Time** (`id: String`)
- **Ability Count**
- **List Active Abilities**
- **Ready Abilities**
- **Ability Data** (`id: String, key: String`)
- **Count Abilities By Tag** (`tag: String`)
- **Ability By Tag Index** (`tag: String, index: int`)
- **List Abilities By Tag** (`tag: String`)

### AdvancedRandomAddon (`res://eventsheet_addons/advanced_random/advanced_random_addon.gd`)
@ace_tags(random, noise, procedural) @ace_version(1.0.0)

#### Conditions
- **Chance** (`percent: float`) - True roughly percent of the time (0-100) - e.g. Chance(5) for a 5% event.
- **One In** (`n: int`) - True with a 1-in-n probability.
- **Roll With Pity** (`counter_name: String, base_chance: float, step: float, cap: int`) - True on a win. Every miss raises the odds by the step, and reaching the cap guarantees it - the win resets the counter for you. Name the counter and one autoload keeps as many as your project needs.

#### Actions
- **Set Seed** (`seed_value: int`) - Sets the seed for BOTH numbers and noise - same seed reproduces the same sequence.
- **Randomize Seed** - Picks a fresh, unpredictable seed (non-reproducible).
- **Set Noise Type** (`noise_type: int`) - FastNoiseLite.NoiseType: 0 Simplex · 1 Simplex Smooth · 2 Cellular · 3 Perlin · 4 Value Cubic · 5 Value.
- **Set Noise Frequency** (`frequency: float`) - Lower = smoother/larger features; higher = noisier (default 0.01).
- **Set Noise Octaves** (`octaves: int`) - Fractal detail layers - more octaves add fine detail (fractal/fBm noise).
- **Generate Permutation Table** (`size: int`) - Builds a shuffled 0..size-1 table (read with the Permutation expression) - a fixed deck order.
- **Make Shuffle Bag** (`bag_name: String, items: Array`) - Creates a named bag of items - Shuffle Bag Pick draws each once before any repeats.
- **Reset Pity** (`counter_name: String`) - Puts a named pity counter back to zero - for a new run, a new chest, a new banner.

#### Expressions
- **Random (0-1)** - A uniform float in [0, 1).
- **Random Range** (`minimum: float, maximum: float`) - A uniform float between min and max.
- **Random Int** (`minimum: int, maximum: int`) - A uniform integer between min and max (inclusive).
- **Roll Dice** (`sides: int`) - Rolls a die with the given number of sides (1..sides).
- **Random Sign** - Either -1 or +1.
- **Normal (Gaussian)** (`mean: float, deviation: float`) - A normally-distributed float around mean with the given deviation.
- **Noise 1D** (`x: float`) - Smooth noise along a line at x - returns [-1, 1].
- **Noise 2D** (`x: float, y: float`) - Smooth noise at (x, y) - great for terrain/heightmaps; returns [-1, 1].
- **Noise 3D** (`x: float, y: float, z: float`) - Smooth noise at (x, y, z) - returns [-1, 1].
- **Permutation Value** (`index: int`) - Reads index (wrapped) from the permutation table - generate it first.
- **Pick From** (`options: Array`) - A uniformly-random element of the array (null if empty).
- **Weighted Index** (`weights: Array`) - An index chosen in proportion to the weights array (heavier = likelier).
- **Pick From Table** (`table: Resource`) - A weighted-random value from a RandomTableResource (.tres, its outcomes, or the rows an older file kept in entries) - author your odds as a data asset and draw from it. "" if the table is empty.
- **Shuffle Bag Pick** (`bag_name: String`) - Draws the next item from a named bag - every item appears once before any repeat.
- **Pity Count** (`counter_name: String`) - How many misses a named pity counter has piled up since its last win.

### AnchorBehavior (`res://eventsheet_addons/anchor/anchor_behavior.gd`)
@ace_tags(ui, layout) @ace_category("Anchor") @ace_version(1.0.0)

#### Triggers
- **On Anchored** (`corner: String`)

#### Conditions
- **Is Anchored To** (`corner: String`) - True while the host is anchored to the given corner - what a row asks before moving it somewhere else.

#### Actions
- **Set Margins** (`left: float, top: float, right: float, bottom: float`) - Sets the gap in pixels between the host and the corner it is anchored to - left, top, right, bottom.
- **Set Keep Size** (`enabled: bool`) - Whether anchoring keeps the host's current size instead of letting the corner stretch it.
- **Set Follow Resizes** (`enabled: bool`) - Whether the host is placed again every time its parent changes size.
- **Anchor To** (`corner: String`) - Puts the host on a corner, an edge or the whole rectangle of its parent - the one action this behavior exists for.

#### Expressions
- **Anchored Corner** - The corner the host is anchored to right now, as its word - what a row shows or compares.

### BackgroundRunner (`res://eventsheet_addons/background_runner/background_runner_behavior.gd`)
@ace_tags(performance, threading) @ace_category("Background") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Done** (`result: Variant`)

#### Conditions
- **Is Running**

#### Actions
- **Run In Background** (`work: Callable`) - Runs a PURE callable off the main thread; On Done(result) fires when it finishes. WARNING: the callable must NOT touch nodes / the scene tree / non-thread-safe resources - data in, data out only.
- **Run Batch In Background** (`items: Array, work: Callable`) - Fans an array across worker threads: runs work.bind(item) for each item (On Done fires per item). The callable must be PURE.

#### Expressions
- **Tasks Running**

### BigNumberAddon (`res://eventsheet_addons/big_number/big_number_addon.gd`)
@ace_tags(incremental, idle, format) @ace_category("Big Numbers") @ace_version(1.0.0)

#### Conditions
- **Is Bigger** (`a: Array, b: Array`) - Whether Decimal a is strictly bigger than Decimal b.
- **Is At Least** (`a: Array, b: Array`) - Whether Decimal a is at least as big as Decimal b.

#### Expressions
- **Format Short** (`value: float, decimals: int`) - A compact string with a short-scale suffix: 1250 -> "1.25K", 1250000 -> "1.25M", on through Qa/Qi/.../Dc, then scientific past 1e36. Pass how many decimals.
- **Format Scientific** (`value: float, decimals: int`) - Scientific notation: 1250000 -> "1.25e6". Pass how many decimals for the mantissa.
- **Format Engineering** (`value: float, decimals: int`) - Engineering notation - the exponent is always a multiple of 3: 1250000 -> "1.25e6", 12500 -> "12.50e3".
- **Format Time** (`seconds: float`) - Seconds as a friendly duration: 3725 -> "1h 2m 5s". Drops leading zero units (90 -> "1m 30s").
- **Format Time Short** (`seconds: float`) - Seconds as a clock: 3725 -> "1:02:05", 90 -> "1:30".
- **Format Ordinal** (`number: int`) - An ordinal string: 1 -> "1st", 2 -> "2nd", 13 -> "13th", 21 -> "21st".
- **Format Comma** (`value: float`) - Thousands separators on the whole-number part: 1234567 -> "1,234,567".
- **Format Percent** (`value: float, decimals: int`) - A fraction as a percent: 0.25 -> "25%". Pass how many decimals.
- **Format Multiplier** (`value: float, decimals: int`) - A multiplier label: 1.5 -> "x1.5", 2.0 -> "x2.0".
- **Suffix For** (`magnitude: int`) - The short-scale suffix for an order of magnitude: 6 -> "M", 9 -> "B". "" past Dc.
- **Order Of Magnitude** (`value: float`) - The power of ten of a value (floor log10): 1250 -> 3, 1000000 -> 6.
- **Make** (`mantissa: float, exponent: float`) - Builds a Decimal from a mantissa and an exponent: Make(1.5, 100) is 1.5e100. Normalized automatically.
- **From Number** (`value: float`) - Turns a plain number into a Decimal so it can grow past the float ceiling.
- **To Number** (`decimal: Array`) - Turns a Decimal back into a plain number (may be Infinity if it is above 1.8e308).
- **Add** (`a: Array, b: Array`) - Adds two Decimals. When one is more than ~15 orders of magnitude larger, the smaller is negligible and dropped.
- **Subtract** (`a: Array, b: Array`) - Subtracts Decimal b from Decimal a.
- **Multiply** (`a: Array, b: Array`) - Multiplies two Decimals (mantissas multiply, exponents add).
- **Divide** (`a: Array, b: Array`) - Divides Decimal a by Decimal b (returns 0 if b is 0).
- **Power** (`decimal: Array, power: float`) - Raises a Decimal to a power: Power(d, 2) squares it. Works in log space so a big power never overflows.
- **Scale** (`decimal: Array, factor: float`) - Multiplies a Decimal by a plain number - the easy way to apply a multiplier.
- **Compare** (`a: Array, b: Array`) - Compares two Decimals: -1 if a < b, 0 if equal, 1 if a > b.
- **Format Big** (`decimal: Array, decimals: int`) - Formats a Decimal with a short-scale suffix, falling through to scientific past Dc: Make(1.5, 100) -> "1.50e100".

### BlendModesAddon (`res://eventsheet_addons/blend_modes/blend_modes_addon.gd`)
@ace_tags(visual, shader, juice, effects, blend) @ace_category("Blend Modes") @ace_version(1.0.0)

#### Conditions
- **Blend Mode Is** (`item: CanvasItem, mode: String = "screen"`) - True while this item is blending the way the row says. Reads the same record Blend Mode does, so an item nothing here has touched answers to "normal" rather than to nothing at all.
- **Is Blended As One** (`item: CanvasItem`) - True while this node's children are drawn as one picture - either because a row asked for it, or because the node in the scene IS a CanvasGroup already.

#### Actions
- **Blend As** (`item: CanvasItem, mode: String = "screen", strength: float = 1.0`) - Blends this item into whatever has already been drawn under it. The five native modes are the ones Godot draws by itself and cost nothing; the other fifteen read the screen back through a shader, which costs one screen read for every pixel the item covers - a look for the few things that want it rather than for every sprite in the scene.
- **Set Blend Strength** (`item: CanvasItem, strength: float = 1.0`) - Turns the blend up or down without changing which mode it is - the same dial Blend As set when it put the look on. An item in a native mode has nothing to turn, so this does nothing to one.
- **Fade Blend Strength** (`item: CanvasItem, strength: float = 0.0, seconds: float = 0.4`) - Walks the blend to a new strength over time instead of jumping to it - a look coming on as the boss appears, a mask opening, a glow settling. One tween, and nothing kept between frames.
- **Mask With** (`item: CanvasItem, shape: Texture2D = null, mode: String = "inside"`) - Lets a second picture decide where this one is allowed to be. The mask's transparency is what is read, so any sprite, any drawn shape and any texture with a hole in it works as one - a torn edge, a spotlight, a wipe that moves.
- **Mask With Node** (`item: CanvasItem, shape_node: CanvasItem = null, mode: String = "inside"`) - The same mask, taken off ANOTHER NODE's picture - the sprite in the scene that is already the shape you want. Reads that node's own texture, so moving or swapping the sprite changes the mask.
- **Unmask** (`item: CanvasItem`) - Takes the mask off and puts back whatever the item was wearing before it - its own material, or none at all. An item that was never masked is left exactly as it is.
- **Blend As One** (`item: CanvasItem`) - Draws this node's children into one picture first and puts THAT on the screen, so where they overlap they stop showing through each other. It is what a half-faded character made of six sprites wants, and what a blend mode on a group of things wants. Wraps the children under a CanvasGroup, which is Godot's own answer.
- **Blend Separately** (`item: CanvasItem`) - Puts the children back the way they were, each drawn on its own. The node's own class is never changed by either of these, so a node that was already a CanvasGroup in the scene stays one.

#### Expressions
- **Blend Mode** (`item: CanvasItem`) - The word this item is blending by, for any value field - "screen", "multiply", "normal". An item no row here has touched reads back "normal", which is what it is doing.

### BoostAddon (`res://eventsheet_addons/boosts/boosts_addon.gd`)
@ace_tags(incremental, idle, boost) @ace_category("Boosts") @ace_version(1.0.0)

#### Triggers
- **On Boost Started**
- **On Boost Expired**

#### Conditions
- **Is Active** (`id: String`) - Whether a boost with this id is currently running.
- **Any Active** - Whether any boost is currently running.

#### Actions
- **Start Boost** (`id: String, multiplier: float, duration: float`) - Starts (or restarts) a timed multiplier by id for `duration` seconds and fires On Boost Started.
- **Start Tagged Boost** (`id: String, multiplier: float, duration: float, tag: String`) - Like Start Boost, but with a tag so Multiplier For Tag can group it (e.g. "production", "click").
- **Extend Boost** (`id: String, seconds: float`) - Adds seconds to an active boost's timer (does nothing if it is not active).
- **Stop Boost** (`id: String`) - Ends a boost immediately (no On Boost Expired - that is for timers running out).
- **Clear Boosts** - Ends every active boost at once.

#### Expressions
- **Total Multiplier** - The product of every active boost's multiplier (1.0 if none) - fold it into production.
- **Multiplier For Tag** (`tag: String`) - The product of active boosts that share this tag (1.0 if none).
- **Multiplier Of** (`id: String`) - One boost's multiplier (1.0 if it is not active).
- **Time Left** (`id: String`) - Seconds remaining on a boost (0 if not active) - for a countdown label.
- **Active Count** - How many boosts are currently running.
- **Last Expired** - The id of the boost that just ran out (read inside On Boost Expired).

### BoundToBehavior (`res://eventsheet_addons/bound_to/bound_to_behavior.gd`)
@ace_tags(movement, screen) @ace_category("Bound To") @ace_version(1.0.0)

#### Triggers
- **On Hit Bound** (`side: String`)

#### Conditions
- **Is At Bound** (`side: String = "any"`) - True while the host is pressed against a bound. side: left / right / top / bottom / any, named BOUND_SIDE_LEFT, BOUND_SIDE_RIGHT, BOUND_SIDE_TOP, BOUND_SIDE_BOTTOM and BOUND_SIDE_ANY.

#### Actions
- **Set Bound Enabled** (`enabled: bool`) - Turns the binding on or off at runtime (off = the host moves freely).
- **Set Custom Bounds** (`x: float, y: float, width: float, height: float`) - Sets the custom rectangle (world-space pixels) and switches the binding to it - your level's playable area.
- **Set Bound Extents** (`new_half_width: float, new_half_height: float`) - Sets the host's half-size used by edge binding (half the sprite's width and height).
- **Set Bound Space** (`space: String`) - Switches what the host is kept inside: the on-screen camera view, or the custom rectangle.

### BulletBehavior (`res://eventsheet_addons/bullet/bullet_behavior.gd`)
@ace_category("Bullet") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Bullet Hit** (`collider: Object, point: Vector2, normal: Vector2`)

#### Actions
- **Set Bullet Speed** (`value: float`) - Changes speed, keeping the current direction.
- **Set Angle Of Motion** (`degrees: float`) - Redirects the bullet (degrees).
- **Set Gravity Angle** (`angle: float`) - Points gravity in a new direction, in degrees (90 = down, 270 = up, 0 = right) - the arc bends that way from now on. Magnet fields, wind wells, and upside-down zones in one action.
- **Set Bullet Enabled** (`is_enabled: bool`) - Pauses or resumes the movement.
- **Fired By** (`shooter: Node`) - Marks who fired this shot. Drop it on the row that spawns the bullet and every ownership row afterwards can answer: Hit Is Not My Owner stops it hurting its own shooter, Take Damage From credits the kill to the person rather than the projectile, and a turret's shot still traces back to whoever built the turret.

### Bullet3DBehavior (`res://eventsheet_addons/bullet_3d/bullet_3d_behavior.gd`)
@ace_category("Bullet 3D") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Bullet Hit** (`collider: Object, point: Vector3, normal: Vector3`)

#### Actions
- **Launch Forward** - (Re)launches along the host's current forward direction.
- **Set Bullet 3D Speed** (`value: float`) - Changes speed, keeping the current direction.
- **Set Gravity Direction** (`x: float, y: float, z: float`) - Points gravity along a new 3D direction (it is normalized for you) - the arc bends that way from now on. (0, -1, 0) is normal down, (0, 1, 0) pulls up, (1, 0, 0) pulls along +X.
- **Fired By** (`shooter: Node`) - Marks who fired this shot. Drop it on the row that spawns the bullet and every ownership row afterwards can answer: Hit Is Not My Owner stops it hurting its own shooter, Take Damage From credits the kill to the person rather than the projectile, and a turret's shot still traces back to whoever built the turret.

### CameraRailBehavior (`res://eventsheet_addons/camera_rail/camera_rail_behavior.gd`)
@ace_tags(camera, cinematic, path) @ace_category("Camera Rail") @ace_version(1.0.0)

#### Triggers
- **On Shot Finished**
- **On Blend Finished**

#### Conditions
- **Is Flying** - True while a Fly Along run is actually travelling. A Hold and a blend are not flights, so this stays false through both - the gate for a skip prompt or a letterbox that only belongs on a dolly.

#### Actions
- **Fly Along** (`path: Path2D, seconds: float, ease: String`) - Flies the rail's camera along a drawn Path2D, start to end, over a number of seconds - the dolly shot. The rail's own camera takes the view as the flight starts, so a flight begun after a Cut To is seen rather than played off screen. Write null for the path to walk the route set in the Inspector, and 0 seconds to use the rail's default pace. On Shot Finished fires at the end of the run.
- **Cut To** (`camera: Camera2D`) - Hands the view to another camera immediately - the hard cut. Whatever shot the rail was running stops where it stands, without firing On Shot Finished, because the cut is the ending.
- **Blend To** (`camera: Camera2D, seconds: float, ease: String`) - Travels the rail's camera onto another camera - position, rotation and zoom together - over a number of seconds, then hands the view to it. The soft cut between two framed shots. The travel starts from whatever shot is on screen: if the rail had handed the view away, its own camera stands on that shot first and takes the view back, so the blend is continuous rather than a jump. On Blend Finished fires at the handover.
- **Hold** (`seconds: float`) - Parks the rail for a number of seconds and then fires On Shot Finished - the beat between two moves. It leaves the view exactly where it is, so a hold after a Cut To is the beat on THAT camera. 0 seconds falls back to the rail's default pace.
- **Stop Rail** - Halts the shot where it stands, WITHOUT firing On Shot Finished - a cutscene the player skipped, a chase that ended early. The next Fly Along, Hold or Blend To starts a fresh shot.

#### Expressions
- **Rail Progress** - How far through the current shot the rail has come, from 0 at its start to 1 when it finished - the progress bar of a cutscene, or the driver for a fade that tracks the move. It is the time through the shot, before the ease bends it, and it keeps its last value once the shot ends.

### CameraRail3DBehavior (`res://eventsheet_addons/camera_rail_3d/camera_rail_3d_behavior.gd`)
@ace_tags(camera, cinematic, path) @ace_category("Camera Rail 3D") @ace_version(1.0.0)

#### Triggers
- **On Shot Finished**
- **On Blend Finished**

#### Conditions
- **Is Flying** - True while a Fly Along run is actually travelling. A Hold and a blend are not flights, so this stays false through both - the gate for a skip prompt or a letterbox that only belongs on a dolly.

#### Actions
- **Fly Along** (`path: Path3D, seconds: float, ease: String, look_at: Node3D`) - Flies the rail's camera along a drawn Path3D, start to end, over a number of seconds - the dolly shot. Name a node to keep in frame and the camera turns to face it the whole way; write null and the camera keeps the heading it was left with. The rail's own camera takes the view as the flight starts, so a flight begun after a Cut To is seen rather than played off screen. Write null for the path to walk the route set in the Inspector, and 0 seconds to use the rail's default pace. On Shot Finished fires at the end of the run.
- **Cut To** (`camera: Camera3D`) - Hands the view to another camera immediately - the hard cut. Whatever shot the rail was running stops where it stands, without firing On Shot Finished, because the cut is the ending.
- **Blend To** (`camera: Camera3D, seconds: float, ease: String`) - Travels the rail's camera onto another camera - position, rotation and field of view together - over a number of seconds, then hands the view to it. The soft cut between two framed shots. The travel starts from whatever shot is on screen: if the rail had handed the view away, its own camera stands on that shot first and takes the view back, so the blend is continuous rather than a jump. On Blend Finished fires at the handover.
- **Hold** (`seconds: float`) - Parks the rail for a number of seconds and then fires On Shot Finished - the beat between two moves. It leaves the view exactly where it is, so a hold after a Cut To is the beat on THAT camera. 0 seconds falls back to the rail's default pace.
- **Stop Rail** - Halts the shot where it stands, WITHOUT firing On Shot Finished - a cutscene the player skipped, a chase that ended early. The next Fly Along, Hold or Blend To starts a fresh shot.

#### Expressions
- **Rail Progress** - How far through the current shot the rail has come, from 0 at its start to 1 when it finished - the progress bar of a cutscene, or the driver for a fade that tracks the move. It is the time through the shot, before the ease bends it, and it keeps its last value once the shot ends.

### CarBehavior (`res://eventsheet_addons/car/car_behavior.gd`)
@ace_category("Car") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Drift Started**
- **On Drift Recovered**

#### Actions
- **Stop Car** - Kills all momentum.

### CheckpointBehavior (`res://eventsheet_addons/checkpoint/checkpoint_behavior.gd`)
@ace_category("Checkpoint") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Respawned**

#### Actions
- **Set Checkpoint Here** - Marks the spot the host is standing on right now as its checkpoint.
- **Set Checkpoint At** (`point: Vector2`) - Marks any point in the world as the checkpoint, without moving the host.
- **Respawn At Checkpoint** - Teleports the host back to its checkpoint and fires On Respawned. If the host defines a reset() method it is called too - the same duck-typed seam the Object Pool uses when it wakes a pooled node - so velocity, health, and timers clear without this behavior knowing about them.

#### Expressions
- **Checkpoint Position** - The point the host respawns at.

### ClickPowerAddon (`res://eventsheet_addons/click_power/click_power_addon.gd`)
@ace_tags(incremental, idle, clicker) @ace_category("Click Power") @ace_version(1.0.0)

#### Triggers
- **On Click**
- **On Crit**

#### Conditions
- **Was Crit** - Whether the last click critted (read after Do Click / inside On Click).

#### Actions
- **Configure** (`base_click: float`) - Sets the base value of one click.
- **Set Multiplier** (`multiplier: float`) - Sets the click multiplier - feed it your composed prestige x upgrade x boost value.
- **Set Flat Bonus** (`bonus: float`) - Adds a flat amount to every click before the multiplier (from an upgrade).
- **Set CPS Fraction** (`fraction: float`) - Makes each click also worth this fraction of current production per second (Cookie-Clicker's "clicking is worth X% of CpS"; 0 = off).
- **Set Crit** (`chance: float, multiplier: float`) - Sets the crit chance (0 to 1) and its multiplier (e.g. 10 for a lucky x10 click).
- **Do Click** (`current_cps: float`) - Resolves one tap: computes the yield (pass your current total production per second, or 0), rolls a crit, records Last Click / Was Crit, and fires On Click (and On Crit). Then Add Last Click to your wallet.

#### Expressions
- **Click Yield** (`current_cps: float`) - What one click earns right now, without a crit (pass current production per second, or 0) - for a "per click" label.
- **Last Click** - What the last Do Click earned (after any crit) - Add this to your wallet.
- **Total Clicks** - How many clicks have been resolved.
- **Click Multiplier** - The current click multiplier.
- **Crit Chance** - The current crit chance, 0 to 1.

### CodexAddon (`res://eventsheet_addons/codex/codex_addon.gd`)
@ace_tags(collection, codex, progression, unlocks) @ace_category("Codex") @ace_version(1.0.0)

#### Triggers
- **On First Discovered** (`set_name: String, entry_id: String`) - Fires the FIRST time an entry is discovered, and never again for that entry - the toast, the page-turn sound, the achievement. A second Discover of the same entry is silent, so the row that fills the codex and the row that celebrates it can be the same row.

#### Conditions
- **Has Discovered** (`set_name: String, entry_id: String`) - Whether that entry of that set has been found - show the page, unlock the recipe, grey the silhouette out.
- **For Each Discovered** (`set_name: String`) - Runs this event's actions once per DISCOVERED entry of a set, in name order - the codex page itself, as one row. Read the current one as `entry`, then take its `entry_name`, `picture` and `text` straight off it. An entry that has been discovered but has no file behind it any more is skipped rather than arriving as null.

#### Actions
- **Discover** (`set_name: String, entry_id: String`) - Records that the player has found an entry of a set. The first Discover of an entry fires On First Discovered; every one after it is silent, so the row that fills the codex and the row that celebrates it can be the same row.
- **Forget Entry** (`set_name: String, entry_id: String`) - Takes one entry back out of the set, so Has Discovered says no again and the page leaves For Each Discovered. The other half of Discover: a cheat menu that locks a page again, a chapter that takes its own notes back, a run-only discovery cleared between runs. An entry that was never found is left alone.
- **Forget Set** (`set_name: String`) - Empties one whole set, so nothing in it counts as found any more and its count reads zero. What a New Game in the same session wants, and what a save that carries no codex of its own deliberately does NOT do by itself.

#### Expressions
- **Discovered Count** (`set_name: String`) - How many entries of a set have been found - the left-hand number of a 14-out-of-60 line.
- **Total Entries** (`set_name: String`) - How many entries a set HOLDS, counted from the files in its folder - the right-hand number of a 14-out-of-60 line. A page added to the folder joins the total with no sheet edit.

### ComboBoxAddon (`res://eventsheet_addons/combo_box/combo_box_addon.gd`)
@ace_tags(input, combo) @ace_category("ComboBox") @ace_version(1.0.0)

#### Triggers
- **On Combo Matched**
- **On Combo Failed**
- **On Partial Progress**
- **On Buffer Cleared**

#### Conditions
- **Has Combo** (`id: String`) - Whether a combo id is registered.
- **Is Combo Enabled** (`id: String`) - Whether a combo is registered and enabled.
- **Is Buffer Empty** - Whether the input buffer has no tokens.
- **Combo Has Tag** (`id: String, tag: String`) - Whether a combo carries a tag.
- **Combo Has Animation** (`id: String`) - Whether a combo has been wired to an animation.

#### Actions
- **Register Combo** (`id: String, sequence: String, timing_window: float`) - Registers (or replaces) a combo: a unique id and its sequence as comma-separated tokens (for example "down,forward,punch"). timing_window is the seconds allowed between inputs (-1 = use the default, 0 = no time limit). Use "*" as a token to match any input.
- **Set Combo Tags** (`id: String, tags: String`) - Tags a registered combo with comma-separated tags, so you can enable or disable it in batches (for example "ground_move").
- **Set Combo Priority** (`id: String, priority: int`) - Sets a combo's priority. When more than one combo completes on the same input, the highest priority wins (ties go to the longest, then to the first registered).
- **Set Combo Strict** (`id: String, strict: bool`) - When strict is on, the combo's inputs must be adjacent in the buffer (no unrelated input allowed between them). Off (the default) tolerates stray inputs in between, like a fighting-game motion.
- **Set Default Timing** (`seconds: float`) - Sets the default seconds allowed between inputs, used by any combo whose own timing window is -1.
- **Set Buffer Length** (`length: int`) - Sets how many recent inputs to remember. Older inputs drop off, so stale history cannot complete a combo.
- **Press Input** (`token: String`) - Pushes one input token into the buffer and checks every combo. Call this from your own input events (a key, a gamepad button, a swipe, a network packet). Fires On Combo Matched / On Partial Progress / On Combo Failed as needed.
- **Clear Buffer** - Empties the buffer and resets all partial progress (fires On Buffer Cleared). Call it on a context change - entering a cutscene or menu - so old inputs cannot leak into new combos.
- **Enable Combo** (`id: String`) - Enables a combo so it takes part in matching.
- **Disable Combo** (`id: String`) - Disables a combo so it is skipped in matching (its registration is kept).
- **Enable Combos By Tag** (`tag: String`) - Enables every combo carrying a tag (for example all "air_move" combos).
- **Disable Combos By Tag** (`tag: String`) - Disables every combo carrying a tag.
- **Remove Combo** (`id: String`) - Permanently removes a combo from the registry.
- **Add To Chain** (`hit: String, points: float`) - Scores a hit into the chain running right now: the points are multiplied by the current multiplier, then the multiplier climbs by one. Nothing is safe until the chain is banked.
- **Bank Chain** - Cashes the chain in: everything it is worth moves into the banked total and the multiplier goes back to one. This is what landing the finisher is worth.
- **Drop Chain** - Throws the running chain away and puts the multiplier back to one. The banked total is untouched - this is what dropping the combo costs.
- **Set Animation For Combo** (`id: String, player: AnimationPlayer, animation: String`) - Wires a registered combo to an animation: when that combo matches, the player you name plays that clip, and On Combo Matched still fires for everything else the move does. One row per move - the whole move list is a table.
- **Clear Animation For Combo** (`id: String`) - Unwires a combo from its animation. The combo keeps matching and keeps firing its trigger; it simply stops playing a clip of its own.

#### Expressions
- **Matched Id** - The id of the combo that just matched (inside On Combo Matched).
- **Matched Tags** - The matched combo's tags as a comma-separated string (inside On Combo Matched).
- **Match Time** - The clock time in seconds when the combo matched (inside On Combo Matched).
- **Failed Id** - The id of the combo that just failed (inside On Combo Failed).
- **Fail Index** - How many inputs deep the failed combo had reached before it broke (inside On Combo Failed).
- **Buffer Length** - How many tokens are in the buffer right now.
- **Buffer Token** (`index: int`) - The token at a buffer index (0 = oldest); "" if out of range.
- **Buffer Time** (`index: int`) - The clock time in seconds of the token at a buffer index (0 if out of range).
- **Cleared Count** - How many tokens were in the buffer when it was last cleared (inside On Buffer Cleared).
- **Chain Score** - What the chain running right now is worth. Banking it moves this into the total and resets it.
- **Multiplier** - What the next hit in the chain will be multiplied by. Starts at 1 and climbs by one per hit.
- **Banked Score** - Everything banked so far this fight. A dropped chain never reaches it.
- **Chain Last Hit** - The name of the last hit added to the chain, or "" before the first one.
- **Partial Count** - How many combos are part-way matched after the last input (inside On Partial Progress).
- **Partial Id** (`index: int`) - The id of the part-way combo at an index (use with Partial Count to loop).
- **Partial Progress** (`index: int`) - How many inputs of the part-way combo at an index are matched so far.
- **Partial Length** (`index: int`) - The total length of the part-way combo at an index (pair with Partial Progress for a fill bar).
- **Combo Count** - How many combos are registered.
- **Combo Id At** (`index: int`) - The registered combo id at an index (use with Combo Count to list them).
- **Animation For Combo** (`id: String`) - The animation a combo is wired to play; "" when it is wired to none.

### CurrencyLedgerAddon (`res://eventsheet_addons/currency_ledger/currency_ledger_addon.gd`)
@ace_tags(economy, currency) @ace_category("Currency") @ace_version(1.0.0)

#### Triggers
- **On Amount Changed**
- **On Spend Failed**
- **On Cap Hit**
- **On Daily Cap Hit**
- **On Offline Gain**

#### Conditions
- **Has Currency** (`id: String`) - Whether a currency with this id has been defined or touched.
- **Can Afford** (`id: String, amount: float`) - Whether the current balance is at least the amount.
- **Is At Cap** (`id: String`) - Whether the balance is at its max (false when there's no cap).
- **Is Daily Cap Reached** (`id: String`) - Whether today's earnings have hit the daily cap (false when there's none).
- **Is In Debt** (`id: String`) - Whether the balance is below zero (only possible after Allow Debt).

#### Actions
- **Define Currency** (`id: String, starting_amount: float, max_amount: float`) - Creates (or resets) a currency with a starting amount and a max (-1 = no cap). Min is 0 and there's no daily cap until you set one.
- **Set Max** (`id: String, max_amount: float`) - Changes the hard cap (-1 = no cap). If the current amount is above the new cap it clamps down.
- **Set Daily Cap** (`id: String, daily_cap: float`) - Caps how much can be EARNED (added) per day (-1 = no daily cap). You decide when a day rolls over by calling Reset Daily Caps.
- **Allow Debt** (`id: String, minimum: float`) - Lets a currency go negative down to this floor (e.g. -50). Use it for hunger, heat, or overdraft. Default floor is 0 (no debt).
- **Set Offline Rate** (`id: String, rate_per_second: float`) - Passive income per real second, used by Apply Offline Gain (0 = off).
- **Add** (`id: String, amount: float`) - Adds a SIGNED amount (negative subtracts) and clamps to the currency's min and max. Positive amounts also respect the daily cap. Fires On Amount Changed, plus On Cap Hit / On Daily Cap Hit if a limit bit.
- **Spend** (`id: String, amount: float`) - Subtracts the amount only if it can be afforded; otherwise nothing changes and On Spend Failed fires (read Failed Id / Requested Amount / Available Amount there).
- **Set Amount** (`id: String, amount: float`) - Forces the amount to a value, clamped to the currency's min and max. Fires On Amount Changed.
- **Reset Daily Caps** - Zeroes the earned-today counter for every currency (call this at your day rollover).
- **Apply Offline Gain** (`id: String, elapsed_seconds: float`) - Credits offline_rate * seconds to the currency (respecting caps) and fires On Offline Gain. One call - no separate Add needed.

#### Expressions
- **Balance** (`id: String`) - The current amount of a currency (0 if undefined).
- **Cap** (`id: String`) - The hard cap of a currency (-1 if none).
- **Daily Cap** (`id: String`) - The daily earn cap (-1 if none).
- **Daily Earned** (`id: String`) - How much has been earned today.
- **Debt Floor** (`id: String`) - The minimum a currency may reach (0 unless Allow Debt was used).
- **Currency Count** - How many currencies are defined.
- **Currency Id At** (`index: int`) - The currency id at a position (for menus); "" out of range.
- **Format Amount** (`value: float, decimals: int`) - A short display string with a K/M/B/T suffix (e.g. 12500 -> "12.5K").
- **Changed Id** - The currency that changed (inside On Amount Changed).
- **New Amount** - The amount after the change (inside On Amount Changed).
- **Previous Amount** - The amount before the change (inside On Amount Changed).
- **Amount Delta** - The signed change (inside On Amount Changed).
- **Failed Id** - The currency of the failed spend (inside On Spend Failed).
- **Requested Amount** - The amount that was asked for (inside On Spend Failed).
- **Available Amount** - What was actually available (inside On Spend Failed).
- **Offline Id** - The currency credited (inside On Offline Gain).
- **Offline Gain** - The amount credited offline (inside On Offline Gain).

### DayNightCycleBehavior (`res://eventsheet_addons/day_night_cycle/day_night_cycle_behavior.gd`)
@ace_tags(lighting, time, day-night) @ace_category("Day/Night Cycle") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Sunrise** - Fires as the clock passes Sunrise Hour - the moment to put the torches out.
- **On Sunset** - Fires as the clock passes Sunset Hour - the moment to light the streetlamps.
- **On Midnight** - Fires as the clock passes 0:00 - one whole game day has gone by.
- **On The Hour** (`hour: int`) - Fires every time the clock reaches a whole hour, carrying the hour it reached (0 to 23). Compare it to branch on one hour in particular.

#### Conditions
- **It Is Day** - True between sunrise and sunset. The comparison is made in hours SINCE sunrise so that a day running past midnight (sunrise 20:00, sunset 4:00) reads the same as an ordinary one.
- **It Is Night** - True between sunset and sunrise - the other half of the same question, written as one row so a sheet never has to invert anything.

#### Actions
- **Set The Time** (`hour: float`) - Jumps the clock to an hour on the 24 hour clock - the row a cutscene, a bed or a debug key uses. The hours it skips over do NOT ring: a jump is one moment, not the twelve it passed.
- **Run The Clock Faster** (`times_faster: float`) - Changes how fast the clock runs without changing the day it is set to - what a game uses for a rest at an inn, or for a sky that races while a menu is open.
- **Pause The Clock** - Stops the clock where it is. The sky keeps whatever it is showing - nothing is reset.
- **Resume The Clock** - Starts the clock again from where it was paused.

### DebugOverlayAddon (`res://eventsheet_addons/debug_overlay/debug_overlay_addon.gd`)
@ace_tags(debug, overlay, hud, profiling, profiler, fps, framerate, performance) @ace_category("Debug Overlay") @ace_version(1.0.0)

#### Triggers
- **On Overlay Toggled** (`shown: bool`)

#### Conditions
- **Overlay Is Visible** - True while the overlay is on screen. False in a release build, before any row has drawn to it, and while the toggle key has it hidden.

#### Actions
- **Watch Value** (`watch_name: String, value: Variant`) - Shows name = value in the on-screen list, refreshed every time you set it. Call it from an On Process row and it reads like a live watch window over the running game. Debug builds only.
- **Clear Watch** (`watch_name: String`) - Drops one named value from the on-screen list, for when a watch has served its purpose and is just taking up a line.
- **Show Bar** (`bar_name: String, fraction: float, bar_color: Color`) - Draws a named meter filled to a fraction from 0 to 1, in the colour you pick. The fastest way to see stamina, a cooldown, or an AI's confidence without building any UI.
- **Mark Point** (`at: Vector2, mark_label: String, seconds: float`) - Drops a labelled cross at a world position for a moment, so you can SEE where something happened. The mark stays glued to the world while the camera moves, then fades out on its own.
- **Draw Ray** (`origin: Vector2, direction: Vector2, length: float, ray_color: Color, seconds: float`) - Draws a line from a world position along a direction for a given length, which is what you want on screen while tuning a detection cone, an aim vector, or a raycast that keeps missing.
- **Draw Rect** (`area: Rect2, rect_color: Color, seconds: float`) - Outlines an area of the world for a given time, the way Draw Ray shows a direction - a hitbox you are tuning, a spawn zone, the box a camera is limited to, the region a query just searched.
- **Draw Ray (3D)** (`origin: Vector3, direction: Vector3, length: float, ray_color: Color, seconds: float`) - Draws a line in a 3D world from a position along a direction for a given length, seen through the active camera - a raycast that keeps missing, an aim direction, the way a character thinks it is facing. A ray that reaches behind the camera is not drawn.
- **Label Above** (`node: Node, label_text: String, seconds: float`) - Floats a line of text above a node for a moment - the fastest way to debug a dozen enemies at once, because each one carries its own state on screen. Works for a Node2D, a Control, or a Node3D seen through the active camera.
- **Show Overlay** - Makes the overlay visible again after it was hidden. Fires On Overlay Toggled when it was actually hidden.
- **Hide Overlay** - Hides the overlay without clearing anything. Rows keep recording, so showing it again brings the values straight back.
- **Toggle Overlay** - Flips the overlay between shown and hidden, the same thing the toggle key does - put it on a button so a playtester can turn it on for a screenshot.
- **Clear Overlay** - Wipes every watch, bar, mark, ray, rect and label at once. Useful between levels, or at the head of a run so last run's evidence does not confuse this one.

### DecalPainter (`res://eventsheet_addons/decal_painter/decal_painter_behavior.gd`)
@ace_tags(3d, drawing, visual) @ace_category("Decal Painter") @ace_version(1.0.0)

#### Actions
- **Spawn Decal** (`texture: Texture2D, x: float, y: float, z: float, size: float, rotation_deg: float, lifetime: float`) - Stamps a decal onto the world at a position - splats, scorch marks, target rings. Lifetime 0 keeps it forever (until the max-decals cap recycles it).
- **Spawn Blob Shadow** (`follow: Node, radius: float, opacity: float, collision_mask_3d: int`) - Keeps a soft shadow blob ground-snapped under a node - the classic character shadow, no asset needed. The floor is found by raycast against the collision mask.
- **Stop Blob Shadow** (`follow: Node`) - Removes the blob shadow following a node.
- **Spawn Canvas Decal** (`canvas: Node, x: float, y: float, z: float, size: float, rotation_deg: float`) - Projects a 2D Drawing Canvas's LIVE texture onto the world as a decal - draw a line-of-sight fan or telegraph in 2D and paint it on the 3D floor. Pass the DrawingCanvas behavior node; the decal updates as the canvas draws.
- **Clear Decals** - Frees every spawned decal and blob shadow.
- **Set Max Decals** (`count: int`) - Changes the FIFO cap - the oldest decals free immediately if over it.

#### Expressions
- **Decal Count**

### DemoHealthAddon (`res://eventsheet_addons/demo_health_addon.gd`)
Demo EventSheet ACE addon. Drop scripts like this into res://eventsheet_addons/ and their annotated members become project-wide ACEs automatically - no manifest, no JSON, no per-sheet setup. Provider name comes from class_name, this comment is the addon description, and @ace_* annotations customize each ACE.

#### Triggers
- **On Healed** (`amount: int`) - Fires after health is restored.

#### Conditions
- **Is Hurt** (`threshold: int`) - True while health is below the given threshold.

#### Actions
- **Heal** (`amount: int`) - Restores health by an amount.
- **Announce Heal** (`amount: int`) - Prints a heal announcement. No @ace_codegen_template on purpose: the generated script owns a DemoHealthAddon instance and calls this directly (instance-backed ACE - the zero-config default for template-less addon methods).

### DialogueKitBehavior (`res://eventsheet_addons/dialogue_kit/dialogue_kit_behavior.gd`)
@ace_category("UI") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Dialogue Started**
- **On Dialogue Finished**
- **On Line Started**
- **On Line Finished**

#### Conditions
- **Is Dialogue Active**
- **Is Typing**
- **Speaker Is** (`speaker: String`)

#### Actions
- **Queue Line** (`speaker: String, text: String`) - Appends a line (speaker + text) to the conversation queue.
- **Start Dialogue** - Shows the panel and plays the queued lines from the top.
- **Advance** - Mid-line: completes the line instantly. Otherwise: next line, or ends the conversation.
- **End Dialogue** - Hides the panel, clears any remaining lines, and fires On Dialogue Finished.

#### Expressions
- **Current Speaker**
- **Current Text**
- **Lines Remaining**

### DissolveBehavior (`res://eventsheet_addons/dissolve/dissolve_behavior.gd`)
@ace_tags(effects, shader, juice, visual) @ace_category("Dissolve") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Dissolved**

#### Conditions
- **Is Gone** - True once the host has burned all the way away.

#### Actions
- **Dissolve** (`seconds: float = 0.8`) - Burns the host away over the given time and fires On Dissolved when there is nothing left. No time at all burns it away on the spot, which is the row for a thing that pops out of existence rather than fading.
- **Appear** (`seconds: float = 0.8`) - Burns the host back in from nothing over the given time. The host is shown again first, so the row works whether or not the last dissolve hid it.

#### Expressions
- **Burnt Away** - How much of the host has burned away, 0 to 1 - for a health bar that empties with the burn, or a sound that follows it.

### DragDropBehavior (`res://eventsheet_addons/drag_drop/drag_drop_behavior.gd`)
@ace_category("Drag & Drop") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Drag Started**
- **On Dropped**
- **On Drag Cancelled**
- **On Snapped**

#### Conditions
- **Is Dragging**
- **Is Enabled**
- **Is Snapping**

#### Actions
- **Start Drag** (`drag_point_x: float, drag_point_y: float, grab_mode: int`) - Begins a drag at a point. grab_mode 0 = keep offset from the host; 1 = centre on the point.
- **Start Drag At Object** (`target: Node2D, grab_mode: int`) - Begins a drag that follows the given object each tick.
- **Drop** (`how: int`) - Ends the drag. how 0 = apply throw/snap; 1 = cancel silently.
- **Set Drag Point** (`x: float, y: float`) - Updates the drag point (call each tick from your input source).
- **Set Drag Point To Object** (`target: Node2D`) - Sets the drag point to an object's current position (one-shot).
- **Set Follow Speed** (`speed: float`) - Max catch-up speed (px/s); 0 = instant snap each tick.
- **Set Directions** (`dirs: int`) - Direction lock: 0 free, 1 up/down, 2 left/right, 3 four-dir, 4 eight-dir.
- **Set Break Distance** (`distance: float, action: int`) - Auto-end the drag past this gap; action 0 = drop, 1 = cancel. 0 distance disables.
- **Set Throw Velocity** (`velocity_x: float, velocity_y: float`) - Overrides the auto-measured throw velocity for the next drop.
- **Set Enabled** (`is_enabled: bool`) - Enables/disables; disabling mid-drag cancels silently.
- **Add Snap Position** (`x: float, y: float`) - Registers a fixed snap/magnet position.
- **Add Snap Object** (`target: Node2D`) - Registers an object whose position is a live snap/magnet target.
- **Clear Snap Targets** - Removes every snap position and object.
- **Set Snap Radius** (`radius: float`) - Distance within which snapping/magnetism engages.
- **Set Snap Mode** (`mode: int`) - 0 = host-position proximity; 1 = drag-point overlap (v1 radius approximation).
- **Set Magnet Strength** (`strength: float`) - How strongly the drag is pulled toward a nearby snap target (0..1).

#### Expressions
- **Drag Point X**
- **Drag Point Y**
- **Drag Point Object UID**
- **Distance From Point**
- **Throw Velocity X**
- **Throw Velocity Y**
- **Throw Speed**
- **Drop Reason**
- **Snap Target X**
- **Snap Target Y**
- **Snapped Object UID**

### DrawingCanvas (`res://eventsheet_addons/drawing_canvas/drawing_canvas_behavior.gd`)
@ace_tags(drawing, visual) @ace_category("Drawing Canvas") @ace_requires(CanvasSurface, DrawingPrefabResource) @ace_version(1.0.0)

#### Conditions
- **Is Auto Clear**

#### Actions
- **Clear Canvas** - Wipes the canvas. In persistent mode the wipe happens on the next frame and the canvas keeps strokes again afterwards.
- **Set Auto Clear** (`enabled: bool`) - On: the canvas wipes itself every frame (re-issue draws each tick - vision cones, telegraphs). Off: strokes stay until Clear Canvas (paint, splats, skid marks).
- **Set Canvas Visible** (`visible_now: bool`) - Shows or hides the canvas display on the host.
- **Draw Line** (`from_x: float, from_y: float, to_x: float, to_y: float, width: float, color: Color`) - Draws a line segment - attack direction indicators, lasers, aim guides.
- **Draw Circle** (`x: float, y: float, radius: float, color: Color`) - Draws a filled circle - the classic soft blob shadow under a character.
- **Draw Ring** (`x: float, y: float, radius: float, width: float, color: Color`) - Draws a circle outline - selection rings, blast-radius previews.
- **Draw Rect** (`x: float, y: float, width: float, height: float, color: Color`) - Draws a filled rectangle (x/y = top-left corner).
- **Draw Dashed Line** (`from_x: float, from_y: float, to_x: float, to_y: float, dash_length: float, gap_length: float, width: float, color: Color`) - Draws a DASHED line segment - aim guides, tethers, boundary previews. dash_length and gap_length set the on/off rhythm.
- **Draw Dashed Ring** (`x: float, y: float, radius: float, dash_length: float, gap_length: float, width: float, color: Color`) - Draws a DASHED circle outline - range rings, dashed selection markers. The same dash primitive as Draw Dashed Line, wrapped around the circle.
- **Draw Dashed Rect** (`x: float, y: float, width: float, height: float, dash_length: float, gap_length: float, line_width: float, color: Color`) - Draws a DASHED rectangle outline - selection boxes, build-placement previews, zone markers. The dash rhythm carries continuously around all four sides.
- **Draw Cone** (`x: float, y: float, facing_deg: float, fov_deg: float, radius: float, color: Color`) - Draws a filled wedge - the attack-telegraph cone (pair with Auto Clear so it follows the attacker every frame).
- **Draw Stamp** (`texture: Texture2D, x: float, y: float, scale_factor: float, rotation_deg: float`) - Stamps a texture onto the canvas - bullet holes, footprints, splats. In persistent mode stamps pile up like decals.
- **Draw Line Of Sight** (`origin_x: float, origin_y: float, facing_deg: float, fov_deg: float, max_range: float, collision_mask: int, color: Color`) - Draws a character's LINE OF SIGHT as a filled fan: rays cast against the collision mask stop at walls, so the shape hugs the level exactly. Re-issue each tick with Auto Clear on for a live vision cone. Origin and range are WORLD coordinates.
- **Draw Prefab** (`prefab: Resource, x: float, y: float, scale_factor: float, rotation_deg: float`) - Replays a DrawingPrefabResource's steps IN ORDER at a position, scaled and rotated - author a target marker or scorch formation once as a .tres, stamp it everywhere.
- **Start Ribbon** (`follow: Node, point_count: int, width: float, color: Color`) - Starts a textured ribbon trailing a node - sword swooshes, skid marks, comet tails. The ribbon follows for Point Count frames of history; Set Ribbon Texture skins it.
- **Set Ribbon Texture** (`follow: Node, texture: Texture2D`) - Skins a running ribbon with a texture, stretched along its length.
- **Stop Ribbon** (`follow: Node`) - Ends the ribbon trailing a node.
- **Paste Node** (`node: Node`) - Bakes a node's CURRENT visual onto the canvas at its own world position - stamp a sprite, decal or icon permanently (persistent mode) or once per frame (auto clear). Non-destructive: the node stays, so pair it with Destroy to bake decor into one texture. Sprites, animated sprites and texture rects paste with their rotation, scale, flip, frame and tint; a node with no texture is skipped.
- **Paste Node At** (`node: Node, x: float, y: float, scale_factor: float, rotation_deg: float`) - Bakes a node's visual at an EXPLICIT spot (read like the other draw coordinates), scaled and rotated - stamp an off-screen template sprite anywhere, any number of times.
- **Paste Layer On Screen** (`layer: Node`) - Bakes every visible texture-bearing node under {layer} that is currently ON SCREEN onto the canvas - flatten a whole layer of decor into one texture (pair with Destroy for a performance bake). {layer} is any parent: a CanvasLayer, a container node, or the scene root.
- **Paste Layer In Box** (`layer: Node, x: float, y: float, width: float, height: float`) - Bakes every visible texture-bearing node under {layer} whose world rect falls inside the box at ({x}, {y}) sized {width} by {height} (world coordinates) onto the canvas - flatten a region regardless of the camera.
- **Set Draw Style** (`style: Resource`) - Hands the canvas a draw STYLE: every styled row after this one draws with that file's thickness, caps, colour and dashes until the style is replaced, popped or reset. An empty slot is the canvas's own defaults. The rows that carry their own width and colour are untouched by it - a style is for the rows below, which carry neither.
- **Push Draw Style** (`style: Resource`) - Sets a style with the one in force kept underneath it - draw, then Pop Draw Style, and the rows carry on in the style they were in before.
- **Pop Draw Style** - Goes back to the style that was in force before the last Push Draw Style.
- **Reset Draw Style** - Drops the whole stack: the canvas draws in its own defaults again.
- **Draw Arc** (`x: float, y: float, radius: float, from_degrees: float, to_degrees: float`) - Draws an arc of a circle in the current draw style - the cooldown sweep, the turn radius, the range band. Angles are degrees, measured the way the engine measures them.
- **Draw Pie** (`x: float, y: float, radius: float, from_degrees: float, to_degrees: float`) - Draws a filled wedge of a circle in the current draw style - the same two angles as an arc, filled in: the attack telegraph, the pie slice, the vision wedge.
- **Draw Rounded Rect** (`x: float, y: float, width: float, height: float, corner_radius: float, filled: bool`) - Draws a rectangle with rounded corners from its CENTRE, filled or as an outline - the panel, the selection box, the button plate.
- **Draw Regular Polygon** (`x: float, y: float, radius: float, sides: int, angle_degrees: float, filled: bool`) - Draws a shape of N equal sides at a radius, from its centre - the hex cell, the warning triangle, the stop sign.
- **Draw Polygon** (`points: Array, filled: bool`) - Draws a closed outline through a list of positions, filled or hollow. Concave outlines are allowed: the engine triangulates a filled one.
- **Draw Polyline** (`points: Array, closed: bool`) - Draws a path through a list of positions, open or closed - the route preview, the drawn trail, the border of a claimed region.
- **Draw Text** (`message: String, x: float, y: float, size: float`) - Draws a line of text at a spot in the style's colour - the state name over an enemy, the number over a tile, the label on a debug overlay.
- **Draw Texture** (`texture: Texture2D, x: float, y: float, width: float, height: float`) - Draws a texture stretched into a box, from its centre, tinted by the style's colour.
- **Draw Grid** (`x: float, y: float, width: float, height: float, cell_size: float`) - Draws a grid of rulings filling a box, from its centre - the level editor's floor, the debug overlay's ruler, the graph paper behind a plan.
- **Draw Cross** (`x: float, y: float, arm_length: float, angle_degrees: float`) - Draws a cross - the marker on a spot, the "no" over a placement that will not do.
- **Draw Arrow** (`from_x: float, from_y: float, to_x: float, to_y: float, head_size: float`) - Draws an arrow from one point to another, its head sized in pixels - a force, a facing, a route, a debug vector.

#### Expressions
- **Canvas Texture** - The canvas's LIVE texture - assign it to a TextureRect, a material, a particle, or a 3D Decal (the Decal Painter pack accepts it directly). Updates as the canvas draws.

### DrunkenWalkersAddon (`res://eventsheet_addons/drunken_walkers/drunken_walkers_addon.gd`)
@ace_tags(procedural, generation, random, grid) @ace_category("Drunken Walkers") @ace_version(1.0.0)

#### Triggers
- **On Cell Carved** (`x: int, y: int, value: int, walker_id: String`) - Fires once for every cell whose value actually CHANGES - during walker runs, Dilate Cells and Outline Cells. Carved X, Carved Y and Carved Value describe the cell; Walker ID names the walker responsible, and reads empty for the two post-processing passes. A walker re-crossing ground it already carved does not fire it again, because nothing changed.
- **On Walker Stepped** (`walker_id: String`) - Fires after each step of Step Walker, and ONLY from Step Walker - batch runs skip it on purpose so bulk generation stays fast. Walker X, Walker Y, Walker Angle and Walker Steps Left are all live inside it. Compare the walker id yourself to filter; an empty comparison matches them all.
- **On Walker Finished** (`walker_id: String`) - Fires when a walker exhausts its step budget or runs out of legal moves. Walker X and Walker Y are its final cell, which is how one walker starts where another stopped.
- **On Mark Placed** (`tag: String`) - Fires once per mark placed by Drop Marks Along Walk and Scatter Marks. Mark X, Mark Y and Mark Tag describe it.
- **On Walkers By Tag Complete** (`tag: String`) - Fires after a Run Walkers By Tag batch has finished every walker carrying that tag. Walker Tag holds the batch tag inside it.
- **On Generation Complete** - Fires after Run All Walkers has run every registered walker. The idiomatic place to scatter marks, outline the walls and paint the tilemap.

#### Conditions
- **Is Cell Value** (`x: int, y: int, value: int`) - True when the cell holds exactly that value. Stricter than the Cell Value expression: an out-of-bounds cell matches nothing, not even the Empty Value, which is what lets you test the border honestly.
- **Is Inside Grid** (`x: int, y: int`) - True when the X and Y fall inside the current grid. Guard anything built from Layout To X / Layout To Y with it, because a point on screen may simply not be over the grid.
- **Has Mark At** (`x: int, y: int, tag: String`) - True when a mark with the tag sits on that cell. An empty tag matches any mark, which is the quick way to ask whether anything is already here.
- **Has Walker** (`id: String`) - True when a walker with that id is currently registered.

#### Actions
- **Create Grid** (`width: int, height: int`) - Allocates a fresh grid filled with the Empty Value, clamped to Max Grid Size. Only needed for a size other than the Grid Width / Grid Height properties, because that grid already exists from the start. A width or height of 0 or less falls back to its property. Destroys the previous grid, every registered walker and every mark - it is "start a new level". The seed is not touched.
- **Clear Grid** (`value: int`) - Refills every cell with a value you choose. Walkers, marks and the random stream are left alone, and it does not fire On Cell Carved. Use it to re-run the same walkers over a blank slate without re-registering them.
- **Set Cell** (`x: int, y: int, value: int`) - Writes one cell directly. Deliberately silent: it does not fire On Cell Carved, which makes it the right tool for pre-placing anchors like a guaranteed entrance or a boss room before the walkers run.
- **Set Origin** (`x: float, y: float, new_cell_size: int`) - Moves the grid in world space and optionally changes the cell size, for the four coordinate expressions. Pass 0 for the cell size to keep the current one.
- **Draw Cells To Tilemap** (`layer: TileMapLayer, value: int, source_id: int, atlas_x: int, atlas_y: int`) - Paints one tile into a TileMapLayer for every cell holding a value, replacing the whole paint loop. Cell coordinates map straight onto tile coordinates. Call it once per value; a source id of -1 erases those tiles instead.
- **Set Seed** (`seed_text: String`) - Resets the generator from a seed string. Call it BEFORE generating: the same seed with the same action order reproduces identical output, and calling it afterwards changes nothing about the map you just built. It does not clear the grid.
- **Set Random Source** (`source: String`) - Switches where every decision draws from: this pack's own seeded generator, the shared Advanced Random autoload, or the injected queue Inject Random fills. You may switch mid-run, so one pass can audit through a single stream while the rest does not. The words for source are the constants SOURCE_INTERNAL, SOURCE_SHARED, SOURCE_INJECTED.
- **Inject Random** (`value: float`) - Queues one value between 0 and 1 for the injected source, generation consuming them in order. Budget roughly two per walker step plus one per mark candidate. A queue that runs dry falls back to the internal generator rather than failing, and says so in Debug Mode.
- **Add Walker** (`id: String, start_x: int, start_y: int, steps: int, directions: int, max_turn: float, tag: String, carve_value: int`) - Registers a walker with the eight settings you change most: where it starts, how many steps it has, how many headings it may face (1 to 8), how far it may turn in one step, its tag and the value it carves. Everything else takes its default. Re-using an id replaces that walker without moving it in the run order.
- **Add Walker From Preset** (`preset: String, id: String, start_x: int, start_y: int, tag: String, carve_value: int`) - Registers a walker from a named shape recipe - Cave, Corridors, River, Ore Vein, Lightning or Blob - so you only need a position, a tag and a carve value. Tune it afterwards with the Set Walker actions. The words for preset are the constants PRESET_CAVE, PRESET_CORRIDORS, PRESET_RIVER, PRESET_ORE_VEIN, PRESET_LIGHTNING, PRESET_BLOB.
- **Define Walker** (`definition: String`) - Registers a walker from a whole JSON definition in one string, which suits definitions that live in a data file or a level editor. Anything you leave out takes its default. Both spellings of every field are accepted, so startX and start_x both work.
- **Set Walker Carve Value** (`id: String, value: int`) - Changes the integer an existing walker writes into the cells it visits. It applies from that walker's next step, so anything already carved keeps its old value - which is how one walker lays down two materials along one path.
- **Set Walker Steps** (`id: String, steps: int`) - Sets a walker's REMAINING step budget, and un-finishes a finished walker, so topping one up and running it again extends the path it already drew.
- **Set Walker Turn Chance** (`id: String, chance: float`) - Sets the 0 to 1 probability that a walker even considers turning on a given step. At 1 the heading performs its own random walk and the path curls; around 0.15 to 0.3 is what actually reads as a road or a river.
- **Set Walker Brush Size** (`id: String, size: int`) - Sets the square block a walker stamps each step. 1 is a single cell, 3 is a centred 3x3. It never rotates, so it is right for blobby caves and wrong for corridors - use the dig size for those. Ignored while a dig size is set.
- **Set Walker Start Angle** (`id: String, degrees: float`) - Rotates the walker's whole direction set to a new anchor angle, in degrees, 0 being right and 90 down. The direction weights rotate with it, because weight entry 0 always weighs the start angle.
- **Set Walker Dig Size** (`id: String, width: int, depth: int`) - Swaps the square brush for a rectangle that TURNS WITH THE WALKER. Width is measured across the heading and is always centred, so a corridor keeps its width around every corner. Depth is measured along the heading and is signed: positive digs ahead of the walker, negative digs behind it. 0 on an axis falls back to the brush size, and 0 on both restores the square brush.
- **Set Walker Direction Weights** (`id: String, weights: String`) - Biases which heading a walker turns toward, as a comma separated list of relative weights in direction order starting at the start angle. A 0 rules that heading out, a missing entry counts as 1, extra entries are ignored, and an empty string restores equal weights.
- **Remove Walker** (`id: String`) - Unregisters a walker. Everything it already carved stays exactly as it is, because carving writes into the grid as it happens rather than being replayed at the end.
- **Run All Walkers** - Runs every registered walker to the end of its budget, in registration order, then fires On Generation Complete. This is the whole generation in one row.
- **Run Walkers By Tag** (`tag: String`) - Runs only the walkers carrying a tag, in registration order, then fires On Walkers By Tag Complete. Staging generation in tagged passes is how a later pass reacts to what an earlier one carved. An empty tag is not a wildcard here: it runs the walkers that genuinely have no tag.
- **Run Walker** (`id: String`) - Runs one walker by id to the end of its budget. It fires On Cell Carved and On Walker Finished but deliberately NOT On Generation Complete, because it is one pass of a bigger generation rather than the end of it.
- **Step Walker** (`id: String, steps: int`) - Advances one walker by up to this many steps instead of running it out, firing On Walker Stepped per step - the row that makes the map draw itself in front of the player. The walk is identical to an instant run, just spread over time. The first call carves the start cell, so nothing has to place the walker first.
- **Drop Marks Along Walk** (`walker_id: String, tag: String, every_steps: int, chance: float, min_spacing: float`) - Replays a walker's recorded path and considers a candidate every N steps, keeping each with the given chance and rejecting it if it lands too close to an existing mark of the same tag. The walker must have run already, because the path is recorded as it walks. Candidates start at step N, not at the start cell.
- **Scatter Marks** (`count: int, tag: String, value: int, placement: String, min_spacing: float`) - Places up to this many tagged marks on cells holding a value, filtered by the placement rule and thinned by minimum spacing. The count is a maximum, not a promise: tight spacing or a rule that matches almost nothing places fewer, and Debug Mode says how many it managed. The words for placement are the constants PLACEMENT_ANY, PLACEMENT_INTERIOR, PLACEMENT_EDGE.
- **Clear Marks** (`tag: String`) - Removes every mark carrying a tag, an empty tag removing all of them. The grid is untouched, so clearing marks and re-scattering only re-rolls the placement.
- **Dilate Cells** (`value: int, iterations: int`) - Grows every region of a value outward by one ring per iteration, which is how one-cell corridors become chambers. It converts ANY neighbouring cell, including ones holding other values, so dilate before you carve terrain you want to keep. Each iteration works from a snapshot, so one pass grows exactly one ring.
- **Outline Cells** (`value: int, outline_value: int`) - Writes an outline value into every Empty Value cell touching a cell of the target value - the classic walls-around-the-floor pass. Unlike dilation it only ever overwrites the Empty Value, so water and ore survive it, which makes it safe to run last.
- **Load State From Text** (`state: String`) - Restores a whole generator from the text Save State As Text produced: the grid, the origin and cell size, the seed, the random stream's own position, every walker with its progress and recorded path, and every mark. Restoring is SILENT - no On Cell Carved and no On Mark Placed - so repaint from Count Cells and the index expressions afterwards.

#### Expressions
- **Cell Value** (`x: int, y: int`) - The value at a cell. Asking outside the grid reads the Empty Value rather than erroring, so it is always safe to call.
- **Current Grid Width** - The current grid width in cells, which is what Create Grid last built rather than the property.
- **Current Grid Height** - The current grid height in cells, which is what Create Grid last built rather than the property.
- **As Text** (`characters: String`) - The whole grid as text, one character per cell and one line per row. Character N of what you pass stands for value N, and an unmapped value shows as a question mark. Put it in a Label to see the map instantly, before you have a tilemap at all.
- **Neighbour Count** (`x: int, y: int, value: int`) - How many of the eight surrounding cells hold a value. Off-grid neighbours never match, which is what makes border detection and autotiling work without special-casing the edge.
- **Cell To World X** (`x: int`) - The world X of that cell's CENTRE, from Origin X and Cell Size - so a sprite placed on it lands centred in its tile whatever the origin is.
- **Cell To World Y** (`y: int`) - The world Y of that cell's centre, from Origin Y and Cell Size.
- **World To Cell X** (`world_x: float`) - The cell X containing that world X. It may fall outside the grid, so guard it with Is Inside Grid.
- **World To Cell Y** (`world_y: float`) - The cell Y containing that world Y. It may fall outside the grid, so guard it with Is Inside Grid.
- **Count Cells** (`value: int`) - How many cells currently hold the value. Pairs with the two index expressions to walk the whole set, which is the fast way to paint a generated map.
- **Cell X By Index** (`value: int, index: int`) - The X of the index-th cell holding the value, counted from 0 in a stable left-to-right, top-to-bottom order. Out of range reads -1 rather than erroring.
- **Cell Y By Index** (`value: int, index: int`) - The Y of the index-th cell holding the value, in the same stable order. Out of range reads -1.
- **Count Marks** (`tag: String`) - How many marks carry the tag. An empty tag counts every mark, whatever its tag.
- **Mark X By Index** (`tag: String, index: int`) - The X of the index-th mark with the tag, counted from 0 in placement order. Out of range reads -1.
- **Mark Y By Index** (`tag: String, index: int`) - The Y of the index-th mark with the tag, in placement order. Out of range reads -1.
- **Current Seed** - The seed the generator was last set with, including one derived from the clock - so a player can always be shown the code that reproduces the run they are in.
- **Injected Remaining** - How many injected values are still queued. Read it after a generation to see how much headroom the queue actually had.
- **Save State As Text** - The whole generator as one JSON string: the grid, the origin and cell size, the seed, the random stream's own position, every walker with its progress and recorded path, and every mark. Because the stream position round-trips, a half-finished Step Walker animation resumes and produces the identical remaining path. Save it with any save pack, hand it back to Load State From Text.
- **Walker X** - The current X of the triggering walker. Reads 0 outside the walker triggers, never a stale cell.
- **Walker Y** - The current Y of the triggering walker. Reads 0 outside the walker triggers.
- **Walker Angle** - The current heading of the triggering walker in degrees, 0 being right and 90 down - point a digger sprite at it and it faces where it is going.
- **Walker Steps Left** - The remaining step budget of the triggering walker, which is the natural driver for a generation progress bar.
- **Walker ID** - The id of the triggering walker. It is empty inside the post-processing passes and outside the triggers, which is how On Cell Carved tells a dilated cell from a carved one.
- **Walker Tag** - The tag of the triggering walker, or the batch tag inside On Walkers By Tag Complete.
- **Carved X** - The X of the cell just written, inside On Cell Carved.
- **Carved Y** - The Y of the cell just written, inside On Cell Carved.
- **Carved Value** - The value just written into the cell, inside On Cell Carved.
- **Mark X** - The X of the mark just placed, inside On Mark Placed.
- **Mark Y** - The Y of the mark just placed, inside On Mark Placed.
- **Mark Tag** - The tag of the mark just placed, inside On Mark Placed.

### EightDirectionMovement (`res://eventsheet_addons/eight_direction/eight_direction_movement_behavior.gd`)
@ace_category("Eight Direction") @ace_expose_all(node) @ace_version(1.0.0)

#### Actions
- **Set Move Speed** (`speed: float`) - Changes the movement speed.

### EncounterTimelineBehavior (`res://eventsheet_addons/encounter_timeline/encounter_timeline_behavior.gd`)
@ace_tags(spawning, waves, pacing, encounter) @ace_category("Encounter Timeline") @ace_version(1.0.0)

#### Triggers
- **On Entry Spawned** (`node: Node, group_name: String`)
- **On Encounter Finished**

#### Conditions
- **Encounter Is Running** - True between Start Encounter and the last beat (or Stop Encounter) - the guard that stops a second wave being started on top of the first.
- **Encounter Is Finished** - True once the last beat has played and the encounter has stopped itself - the "wave cleared, open the door" branch. False while it runs, false after Stop Encounter cut it short, and false again the moment Start Encounter rewinds it.
- **Encounter Is Empty** - True when no plan is loaded at all - the check for "did the designer forget the .tres".

#### Actions
- **Load Encounter** (`resource: Resource`) - Loads a whole plan from an EncounterResource (.tres) - every beat with its time, scene, count, group and note - REPLACING whatever was loaded before and rewinding the clock. Rows may be written in any order; they are sorted by time as they load.
- **Add Encounter Entry** (`at_seconds: float, scene_path: String, count: int, group_name: String, note: String`) - Adds one beat from a sheet, for an encounter built at runtime - a wave scaled to the player's level, a boss phase queued by the fight itself. It lands in time order wherever it belongs, even mid-encounter (a beat added before the clock has passed it still plays).
- **Clear Encounter** - Empties the plan and rewinds everything - no beats, clock at 0, nothing running. Load Encounter does this for you; call it yourself before building a plan out of Add Encounter Entry rows.
- **Start Encounter** - Runs the plan from the top: the clock restarts at 0, the spawn tally resets, and each beat fires as its time arrives. An encounter with no beats finishes on its very next frame, so On Encounter Finished still tells you the wave is over.
- **Stop Encounter** - Freezes the encounter where it stands - the clock stops and no further beat spawns. Already-spawned nodes are left alone (they are yours). Elapsed Seconds keeps its value, so a paused wave can be inspected; Start Encounter restarts from the top.
- **Use Object Pool Node** (`node: Node`) - Spawns through THIS pool node instead of searching for the ObjectPool autoload - for a per-arena pool, or a pool you wrote yourself. The contract is three functions: has_pool(name), create_pool(name, scene_path, prewarm) and spawn(name); a node missing any of them is ignored and the timeline instantiates scenes as usual. Pass nothing to go back to the autoload.
- **Skip To** (`seconds: float`) - Jumps the clock to a time WITHOUT spawning anything it passes - the debug action for checking a late beat, or for a director that fast-forwards a tutorial the player already knows. Beats before that time are marked as played.
- **Write Encounter Report** (`path: String`) - Saves the Encounter Report to a text file - user://encounter_report.txt is the usual path, and lands in the app's user folder (the editor opens it from Project > Open User Data Folder). Everything in it is derived from the loaded beats, so it always matches the plan; it writes with plain file access and no editor at all, so a build server can produce it too. Warns in the output if the path cannot be written.

#### Expressions
- **Elapsed Seconds** - How far into the encounter the clock has run - the number behind a wave timer.
- **Encounter Duration** - When the LAST beat happens, in seconds (0 for an empty plan) - the length of the whole encounter.
- **Next Entry Seconds** - When the next beat is due, in seconds from the start of the encounter (-1 when none is left) - subtract Elapsed Seconds for a countdown to the next wave.
- **Entry Count** - How many beats the loaded plan holds.
- **Planned Spawn Count** - How many nodes the whole plan intends to spawn - every beat's count added up.
- **Spawned Count** - How many nodes this run has actually spawned so far - compare it with Planned Spawn Count to see how much of the wave is out.
- **Spawns Between** (`from_seconds: float, to_seconds: float`) - How many spawns the plan schedules in a window of time - from `from_seconds` (included) up to `to_seconds` (excluded). This is the pacing primitive: the density block of the Encounter Report is built out of it, so a graph you draw yourself agrees with the report exactly.
- **Entry Note At** (`index: int`) - The designer's note on the beat at a position, in time order ("" out of range) - the plain-language reminder written beside the row.
- **Entry Seconds At** (`index: int`) - When the beat at a position happens, in time order (-1 out of range).
- **Encounter Name** - The readable name written on the loaded encounter resource ("Wave 3") - the banner over an arena.
- **Last Spawned Node** - The node spawned most recently, or nothing before the first one - place it, aim it, or hand it to another pack right inside On Entry Spawned.
- **Last Spawned Group** - The group the most recent spawn was added to ("" when its beat named none).
- **Encounter Report** - The whole plan as plain text: the beat table (time, count, scene, group, note), the totals, everything the data does not say clearly, and the spawn density per 30 seconds. Every line is DERIVED from the loaded beats - nothing is written down twice - so it can never fall out of step with the encounter. Print it, show it in a debug overlay, or save it with Write Encounter Report.

### EventBusPackAddon (`res://eventsheet_addons/event_bus/event_bus_addon.gd`)
@ace_tags(events, messaging, decoupling) @ace_category("Events") @ace_version(1.0.0)

#### Triggers
- **On Event** (`channel: String, payload: Dictionary`)

#### Conditions
- **Wait For Event Succeeded** (`channel: String = "door_opened"`) - Whether the most recent Wait For Event on this channel ended because the message arrived. Put it on the rows under the wait - it is a state check on the wait that just finished, not a trigger. A wait still in flight is neither succeeded nor timed out.
- **Wait For Event Timed Out** (`channel: String = "door_opened"`) - Whether the most recent Wait For Event on this channel gave up without the message arriving. The recovery branch: say something else, open a different door, skip the beat. It stays false while a wait is still running, so it can only mean give-up.
- **Event Was Broadcast This Frame** (`channel: String = "boss_defeated"`) - Whether this channel was broadcast during the frame being processed right now. The polled read for a per-frame event; where you can, answer with the On Event trigger instead - it costs nothing and cannot miss.
- **Event Was Ever Broadcast** (`channel: String = "boss_defeated"`) - Whether this channel has been broadcast at least once since the game started. Useful for a gate that must stay open once something has happened, e.g. "the boss has been defeated at some point".

#### Actions
- **Broadcast Event** (`channel: String = "boss_defeated", payload: Dictionary = {}`) - Sends a named message to everyone listening, with a record of details. Anyone anywhere can answer it with On Event - the listener needs no reference to you, and you need none to it. The details arrive on the listener's row as the payload record, read by key.
- **Listen Once For Event** (`channel: String = "tutorial_done", on_node: Node = null, method_name: String = "_on_bus_event"`) - Asks for ONE delivery of a channel and then unsubscribes itself, so a tutorial gate or a one-time hint can never fire twice and can never leak. When the message arrives the named method is called on the node you picked, with the channel and the payload as its two arguments.
- **Broadcast To Group** (`group: String = "listeners", method_name: String = "on_bus_event", payload: Dictionary = {}`) - Calls a named method on every member of a group that actually has it, handing over the payload record. The fan-out half of the bus: use it when the answer belongs to a family of nodes rather than to a sheet, and nothing breaks when a member does not implement the method.
- **Clear Event Log** - Empties the record of what has been broadcast this session. The counters that Event Broadcast Count reads are kept, so only the report text is affected.
- **Print Event Bus Report** - Prints every broadcast recorded this session to the output, newest last, one channel and payload per line. A diagnostic: reach for it while you are hunting a missing listener, not in shipping rows.
- **Wait For Event** (`channel: String = "door_opened", seconds: float = 8.0`) - Suspends this event until the named message is broadcast, or until the give-up time passes. The rows below it run when it resolves, so read what happened with the Wait For Event Succeeded / Wait For Event Timed Out conditions. A give-up time of 0 waits forever.

#### Expressions
- **Event Broadcast Count** (`channel: String = "boss_defeated"`) - How many times this channel has been broadcast since the game started. 0 for a channel nobody has used.
- **Event Bus Report** - Everything broadcast this session as text, one "channel  payload" line each, newest last. Drop it into a debug label while you are hunting a listener that never fired.

### FadeBehavior (`res://eventsheet_addons/fade/fade_behavior.gd`)
@ace_tags(fade, juice) @ace_category("Fade") @ace_version(1.0.0)

#### Triggers
- **On Faded In**
- **On Fade Out Started**
- **On Faded Out**

#### Conditions
- **Is Fading**

#### Actions
- **Fade In** (`duration: float`) - Fades the node from its current transparency up to fully visible over a duration, then fires On Faded In.
- **Fade Out** (`duration: float`) - Fades the node down to invisible over a duration (fires On Fade Out Started now, On Faded Out at the end). Frees the node afterwards if Free On Faded Out is on.
- **Start Fade** - Runs the whole sequence from the Inspector times: fade in, hold, then fade out (firing On Faded In, On Fade Out Started, and On Faded Out along the way). Freeing the node at the end if set.
- **Stop Fade** - Cancels any running fade, leaving the node at its current transparency.
- **Set Opacity** (`alpha: float`) - Sets the node's transparency directly (0 = invisible, 1 = fully visible), cancelling any running fade.

#### Expressions
- **Opacity**

### FlashBehavior (`res://eventsheet_addons/flash/flash_behavior.gd`)
@ace_category("Flash") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Flash Finished**

#### Conditions
- **Is Blinking** - Whether a blink pattern is playing on this host right now.

#### Actions
- **Flash** (`seconds: float`) - Blinks the host for the given number of seconds.
- **Stop Flash** - Stops flashing and restores visibility.
- **Blink** (`pattern: Resource, seconds: float`) - Plays a blink pattern on the host: a BlinkPatternResource file of phases, each one "on for this long, off for that long, this many times". A player who has asked for no flashing gets the same pattern held to a floor and faded instead of hidden, so a pattern can never strobe.
- **Stop Blink** - Ends the blink now and hands the host back fully visible, wherever in the pattern it had got to.

#### Expressions
- **Blink Phase** - Which phase of the pattern is playing, counting from 1. 0 when nothing is blinking - so a row can tell the fast winks from the slow ones that follow them.

### FlockBehavior (`res://eventsheet_addons/flock/flock_behavior.gd`)
@ace_tags(movement, steering, group) @ace_category("Flock") @ace_version(1.0.0)

#### Actions
- **Set Flock Weights** (`separation: float, alignment: float, cohesion: float`) - Sets how strongly the three rules pull: separation keeps members apart, alignment turns them the way their neighbours fly, cohesion draws them toward their neighbours' middle. Zero switches a rule off; a weight is relative to the other two.
- **Set Flock Speeds** (`minimum: float, maximum: float`) - Sets the slowest and the fastest a member flies, in pixels per second. A maximum below the minimum is raised to it, so the two can never cross.
- **Set Max Force** (`force: float`) - Sets how quickly a member may change its velocity, in pixels per second per second, for each rule. Low turns in wide arcs; high turns on the spot.
- **Set Flock Radii** (`neighbours: float, too_close: float`) - Sets how far a member looks for neighbours, and how close a neighbour may come before separation pushes it away. Make the second a little wider than the sprite and members never overlap.
- **Set Avoid Group** (`group: StringName, radius: float, weight: float`) - Sets the group the flock flees - a predator, the player, a hazard - how close it must come before the flock reacts, and how strongly it flees. An empty group avoids nothing.
- **Set Flock Group** (`group: StringName`) - Moves the host from its flock to another one in a single row: it leaves the old group and joins the new, so it is never counted by both.
- **Set Flocking Enabled** (`enabled: bool`) - Turns the steering on or off at runtime. Off, the host keeps still and costs nothing per frame; on again, it flies off at the velocity it had.

### Flock3DBehavior (`res://eventsheet_addons/flock_3d/flock_3d_behavior.gd`)
@ace_tags(movement, steering, group) @ace_category("Flock 3D") @ace_version(1.0.0)

#### Actions
- **Set Flock Weights** (`separation: float, alignment: float, cohesion: float`) - Sets how strongly the three rules pull: separation keeps members apart, alignment turns them the way their neighbours fly, cohesion draws them toward their neighbours' middle. Zero switches a rule off; a weight is relative to the other two.
- **Set Flock Speeds** (`minimum: float, maximum: float`) - Sets the slowest and the fastest a member flies, in metres per second. A maximum below the minimum is raised to it, so the two can never cross.
- **Set Max Force** (`force: float`) - Sets how quickly a member may change its velocity, in metres per second per second, for each rule. Low turns in wide arcs; high turns on the spot.
- **Set Flock Radii** (`neighbours: float, too_close: float`) - Sets how far a member looks for neighbours, and how close a neighbour may come before separation pushes it away. Make the second a little wider than the model and members never overlap.
- **Set Avoid Group** (`group: StringName, radius: float, weight: float`) - Sets the group the flock flees - a predator, the player, a hazard - how close it must come before the flock reacts, and how strongly it flees. An empty group avoids nothing.
- **Set Flock Group** (`group: StringName`) - Moves the host from its flock to another one in a single row: it leaves the old group and joins the new, so it is never counted by both.
- **Set Flocking Enabled** (`enabled: bool`) - Turns the steering on or off at runtime. Off, the host keeps still and costs nothing per frame; on again, it flies off at the velocity it had.

### FolderWatcher (`res://eventsheet_addons/folder_watcher/folder_watcher_behavior.gd`)
@ace_tags(files, tools) @ace_category("Folder Watcher") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On A File Appeared** (`path: String`) - Raised on the first look that finds a file the look before did not.
- **On A File Changed** (`path: String`) - Raised when a file that was already there has a DIFFERENT modified time from the one it had at the last look. Usually that means newer; a file restored from a backup or copied back over is older and is still a change. A program that writes a file in several goes can raise this more than once per save, and two writes inside the same second read as one. THE READING IS THE MODIFIED TIME AND NOTHING ELSE, so a replacement that carries the time the old file had is invisible here: a copy made with its timestamps preserved, or a file put back by a restore tool, is different content under an unchanged stamp. Asking the size as well would mean opening every watched file on every look, which is a cost this row does not pay behind your back - so what it can and cannot see is said instead.
- **On A File Removed** (`path: String`) - Raised on the first look that no longer finds a file the look before did. The path names what went; there is nothing left at it to read.

#### Conditions
- **Is Watching** - True while a watch is running - that is, between Watch Folder and Stop Watching.

#### Actions
- **Watch Folder** (`folder: String, every_seconds: float`) - Starts watching a folder, looking every so many seconds. This is a POLL: the folder is read on that interval and compared with the reading before it, because Godot raises no file-change notification of its own at run time. The first look is the baseline and raises nothing - a folder that already holds files is not a folder where things just happened. A tenth of a second is the shortest gap honoured, so a zero or a negative number is a look every tenth of a second rather than a look every frame.
- **Stop Watching** - Stops looking. The per-frame tick is parked, so a stopped watcher is a node the engine no longer visits at all, and nothing is read from disk until it is started again.
- **Look Now** - Takes one look immediately, without waiting for the interval, and raises whatever the difference means. Use it after your own game has written into the folder, when waiting a second or two for the next look would just be a pause nobody asked for.

#### Expressions
- **Watched File Count** - How many files the last look found, after the name filter. Zero before the first look.
- **Watched File Names** - The file names the last look found, after the name filter, in sorted order. Names, not whole paths - join one onto the folder to read it.

### FollowBehavior (`res://eventsheet_addons/follow/follow_behavior.gd`)
@ace_category("Follow") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Reached Target**
- **On Path Blocked**

#### Actions
- **Start Following** (`path: String`) - Follows the node at the given path.
- **Follow Group** (`group: String`) - Follows the first node in a group - no tree path, so it survives the target being moved or renamed.
- **Stop Following** - Stops trailing the target.

### PathFollowBehavior (`res://eventsheet_addons/follow_path/path_follow_behavior.gd`)
@ace_tags(movement, path, curve) @ace_category("Path") @ace_version(1.0.0)

#### Triggers
- **On Path Finished**

#### Conditions
- **Is Following Path** - True while the host is actually travelling - the gate for a walk animation, a conveyor's hum, or a Stop row that should only fire once.
- **Is At Path End** - True while the host is parked at the far end of its route right now. This is the STATE question, asked whenever a row is reached; for the moment of arrival use the On Path Finished trigger instead - it fires once, for free, with no per-frame checking.

#### Actions
- **Follow Path** (`path: Path2D, speed: float = 120.0, mode: String = "once"`) - Sends the host travelling along a drawn Path2D at a real speed - patrol routes, conveyor lanes, camera dollies, tower-defence lanes. Ping-pong walks it back and forth forever; Once fires On Path Finished at the end.
- **Stop Following Path** - Halts the run where it stands, WITHOUT firing On Path Finished - a stunned patroller, a conveyor switched off, a dolly interrupted by the player. Follow Path starts it again from the top.

#### Expressions
- **Progress Along Path** - How far along its route the host has come, from 0 at the start to 1 at the end - a racer's lap bar, a delivery tracker, a boss phase keyed to how far the sweep has gone.
- **Point On Path At** (`path: Path2D, progress: float = 0.5`) - The world point a fraction of the way along a path (0 is the start, 1 is the end) - drive a camera dolly, a progress marker, or a preview ghost without moving anything.
- **Direction Along Path At** (`path: Path2D, progress: float = 0.5`) - Which way the path is heading a fraction of the way along it, as a direction one unit long - point a camera down the track, aim a spawned thing along the lane, or rotate a marker to match the curve.
- **Path Length** (`path: Path2D`) - How long a route is in pixels, measured along the curve rather than corner to corner - divide by a speed to know how many seconds the trip takes, or space things evenly along it.
- **Nearest Point On Path** (`path: Path2D, point: Vector2`) - The point on a route closest to a world position - snap a dragged tower onto the lane, work out where a stray unit rejoins its patrol, or find the spot on the track a racer left.

### FPSController (`res://eventsheet_addons/fps_controller/fps_controller_behavior.gd`)
@ace_category("FPS Controller") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Jumped**
- **On Air Jumped**
- **On Landed**
- **On Camera Mode Changed**
- **On Crouched**
- **On Stood Up**
- **On Slide Started**
- **On Slide Ended**
- **On Wall Ride Started**
- **On Wall Ride Ended**
- **On Wall Jumped**

#### Conditions
- **Is Sprinting** - True while the sprint key (Shift) is held.
- **Is First Person** - True in first-person camera mode.
- **Can Jump** - True while some jump is available right now: standing on the floor, within Coyote Time after leaving it, touching a wall with Wall Jump enabled, or holding a mid-air jump. Use it to show a jump prompt or gate a jump sound.
- **Is Firing** - True while the firing window opened by Set Move Speed While Firing is still open - the cue for a weapon-ready pose, a tighter camera, or a lowered aim sway.
- **Is Bunny Hopping** - True on the frame a landing became the next hop instead - jump was still held as the feet touched down. The cue for a chained-hop sound, a speed streak, or the counter a speedrun HUD shows.
- **Is Crouching** - True while crouched (including during a crouch slide).
- **Is Sliding** - True during a crouch slide.
- **Is Wall Riding** - True while riding a wall (airborne, glued to it, gravity softened).
- **Can Stand Up** - True when there is headroom to stand from the current crouch (no ceiling in the way).

#### Actions
- **Jump** - Launches the host upward with Jump Velocity and fires On Jumped. The tick calls this from the floor or within Coyote Time; call it yourself for a scripted jump. Spends the coyote window, so it never grants a second ground jump.
- **Air Jump** - Performs a mid-air (double) jump with Jump Velocity and fires On Air Jumped, regardless of the remaining jump budget. The tick calls this automatically when Max Jumps allows; call it yourself for a power-up jump.
- **Add Look** (`x: float, y: float`) - Turns the view by a mouse delta (pixels): yaw rotates the host, pitch tilts the Head child, clamped to Pitch Min/Max.
- **Set Third Person** (`enabled: bool`) - Switches between first person (off) and third person (on) and fires On Camera Mode Changed.
- **Toggle Camera Mode** - Flips between first and third person.
- **Apply Camera Mode** - Re-applies the current camera mode to the Head's SpringArm3D (named Arm): ~0 length in first person, Camera Distance in third.
- **Capture Mouse** - Locks the mouse to the window for looking around (Esc releases it).
- **Release Mouse** - Frees the mouse cursor.
- **Set Move Speed** (`value: float`) - Changes the base walking speed.
- **Set Mouse Sensitivity** (`value: float`) - Changes look sensitivity (degrees per mouse pixel).
- **Crouch** - Crouches: the capsule shrinks to Crouch Height (feet stay planted), the Head drops, and movement slows to the crouch multiplier. Crouching at sprint speed starts a crouch slide (see Slide knobs). Fires On Crouched. Held Ctrl does this automatically.
- **Stand Up** - Stands back up from a crouch - unless a ceiling is in the way, in which case the crouch holds (re-check by calling again, or use the Can Stand Up condition). Ends any slide. Fires On Stood Up.
- **Set Crouching** (`enabled: bool`) - Crouches (on) or stands (off) - the scripted version of holding/releasing Ctrl.
- **Stop Sliding** - Ends a crouch slide early (you stay crouched). Fires On Slide Ended.
- **Wall Jump** - Kicks off the wall the host is touching: Jump Velocity upward plus Wall Jump Push away from the wall (the push fades over about half a second). Ends any wall ride. Fires On Wall Jumped. Pressing jump mid-air against a wall does this automatically.
- **Set Coyote Time** (`seconds: float`) - Changes the coyote grace window at runtime (0 turns it off) - a floaty-feel power-up, a hard-mode toggle, or a per-level tweak.
- **Set Move Speed While Firing** (`speed: float, seconds: float`) - Holds the host to a shooter's walking speed for a moment after a shot: sets Firing Move Speed and opens the firing window for the given seconds. Drop it on your weapon's fired trigger and the player plants their feet while shooting, then eases straight back to normal walking speed when the window closes. Sprint and crouch still multiply the firing speed, and Move Speed itself is untouched.
- **Bob With Movement** (`weapon: Node3D`) - Bobs a weapon (or a hand, or a torch) up and down as the host runs, on a sine wave the size of Bob Amount and Bob Period long. The bob scales with how fast the host is actually moving, so it fades to nothing when you stop and never has to be turned off. Run it every frame on the node you want bobbing - the weapon's own start height is captured the first time, so wherever you placed it is where it bobs around.
- **Sway With Mouse** (`weapon: Node3D`) - Lets a weapon lag behind the view as you turn, by Sway Amount, catching back up at Sway Speed. It is the weight of the thing in your hands - a pistol at speed 14 flicks, a launcher at speed 5 wallows. Run it every frame on the node you want swaying.
- **Set Air Control** (`share: float`) - Changes how much of the run the host keeps in mid-air, as a share (1 = full ground control, 0 = pure momentum). An ice level, a slow-fall power-up and a hard mode are all this one knob.
- **Reset Jumps** - Refills the mid-air jump budget right now (e.g. after grabbing a double-jump power-up), so the player gets their extra jumps back without landing.
- **Stop Wall Ride** - Detaches from the wall immediately (full gravity resumes). Fires On Wall Ride Ended.
- **Set Gravity Direction** (`x: float, y: float, z: float`) - Points gravity along a new 3D direction (normalized for you). (0, -1, 0) is normal down; (0, 1, 0) walks on ceilings - floor detection and jumps follow. A tilted direction still pulls correctly but the run plane stays world-horizontal.
- **Claim As Mine** (`node: Node`) - Marks something as belonging to this character - the round it just fired, the grenade it threw, the turret it dropped. Every ownership row afterwards traces back to this body, so friendly fire is refused, the kill is credited, and a turret this character placed still scores as its own.

#### Expressions
- **Current Speed** - The host's horizontal speed right now (metres per second).
- **Look Yaw** - The current horizontal look angle in degrees (-180..180).
- **Look Pitch** - The current vertical look angle in degrees (clamped to Pitch Min/Max).
- **Wall Normal X** - The touched wall's outward normal, X component (zero when not on a wall) - with Z, the direction a wall jump pushes; feed it to camera lean.
- **Wall Normal Z** - The touched wall's outward normal, Z component (zero when not on a wall).

### GameSettingsAddon (`res://eventsheet_addons/game_settings/game_settings_addon.gd`)
@ace_tags(settings, options, accessibility, audio) @ace_category("Settings") @ace_version(1.0.0)

#### Triggers
- **On Setting Changed** (`setting_name: String, value: Variant`)
- **On Settings Kept**
- **On Settings Reverted**
- **On Binding Changed** (`action: String`)
- **On Binding Conflict** (`action: String, taken_by: String`)
- **On Binding Cancelled** (`action: String`)
- **On Difficulty Changed** (`difficulty: String`)
- **On Assist Changed** (`assist_name: String, on: bool`)

#### Conditions
- **Changed Setting Is** (`setting_name: String`) - Whether the setting being announced right now is this one - the branch under On Setting Changed. Put one sub-event per setting under the trigger and each reaction stays a plain row. Once the announcement is over it keeps answering about the setting announced most recently, which is what makes it survive a reaction that waits; where several settings are applied in one go (Apply All Settings) and the reaction waits, branch on the trigger row's own setting_name value instead.
- **Setting Is** (`setting_name: String, value: Variant`) - Whether a setting currently holds this value - the plain state check, usable anywhere and at any time. difficulty is hard gates a rule; screen_shake is true guards an effect. An undeclared name reads as not matching.
- **Setting Is Declared** (`setting_name: String`) - Whether a setting has been declared at all. Useful when one sheet declares the settings and another might run first.
- **Quality Is** (`word: String`) - Whether the quality in force right now goes by this word. "Custom" answers true whenever the values match no preset file.
- **Control Has No Binding** (`action: String`) - Whether one control has no binding left on any device. The condition behind the amber mark on a Controls page row.
- **Waiting For A Key** - Whether a row is listening for a key or button right now - what the "press a key..." label on a Controls page is showing.
- **Difficulty Is** (`word: String`) - Whether the difficulty in force goes by this word, letter case ignored. Nothing matches while no difficulty has been chosen, so a rule guarded by it simply does not run rather than running as though the hardest were on.
- **Assist Is On** (`assist_name: String`) - Whether one declared assist is switched on right now. A name nobody declared as an assist reads as off, so a row guarding on one a build dropped stops firing rather than erroring - which is the safe direction for an assist to fail in.

#### Actions
- **Declare Setting** (`setting_name: String, default_value: Variant, kind: String = "percent", choices: String = "", page: String = "", label: String = ""`) - Names a setting once: what it is called, what it defaults to, what kind of value it is, (for a Choice) its options, and which options page it belongs on. Everything else in this pack reads that declaration, so the default is written in one place instead of at five call sites - and this is the single entry point for an option of ANY kind. Difficulty, motion blur and invert Y are one Declare row each plus one On Setting Changed reaction whose rows do what the setting means; the menu control, the saved value, Reset To Defaults and the boot re-apply all follow from the declaration, with nothing to register anywhere else. Declaring the same name again replaces the declaration and keeps any value already set. The words for kind are the constants KIND_PERCENT, KIND_TOGGLE, KIND_CHOICE, KIND_NUMBER, KIND_TEXT.
- **Set Setting** (`setting_name: String, value: Variant`) - Changes a declared setting and fires On Setting Changed with its name and new value. Setting it to the value it already holds does nothing at all, so a slider dragged back to where it started fires no reaction. A name that was never declared is refused with a warning rather than quietly stored.
- **Apply All Settings** - Re-fires On Setting Changed for EVERY declared setting, with the value in force now. This is the one row that makes boot and the options screen take the same path: the volume, the shake and the difficulty are applied by the same events either way, so they can never drift apart. Call it once after Load All Settings.
- **Reset Settings To Defaults** - Forgets every value that was set or loaded, so each setting falls back to its declared default, then re-applies them all (On Setting Changed fires for each). The options screen's Reset button, for free. Save All Settings afterwards to make it stick.
- **Load All Settings** - Reads saved values out of the settings file (settings_file, user://settings.cfg unless you changed it; the settings section) for every declared setting. The built-in Save Setting action writes the same file but takes its section as a parameter, so values saved that way are picked up when that row names the settings section. A setting with nothing saved keeps its default. Nothing is applied yet: follow it with Apply All Settings.
- **Save All Settings** - Writes every declared setting's current value into the settings file (settings_file; the settings section), keeping anything else already in the file. Call it when the player closes the options screen. Settings live outside your save slots on purpose, so starting a new run never resets the volume.
- **Apply Quality** (`preset: Variant`) - Writes every value one quality preset stands for, as ordinary Set Setting changes - so each On Setting Changed row does the actual work, exactly as it would if the player had nudged those settings one at a time. Takes a preset file or a path to one. The preset is a shorthand; the settings are the truth, which is why nudging one afterwards simply changes that setting and the quality word reads Custom on its own.
- **Apply Quality One Step** (`step: int`) - Moves to the preset one step lighter (-1) or heavier (+1) than the one in force, and applies it. Stops at the ends rather than wrapping, so a game turning itself down on a struggling machine cannot loop back round to the heaviest preset. The order is each preset file's own Rank. From Custom it starts at the lightest.
- **Bind To Setting** (`control: Node, setting_name: String`) - Ties one control to one setting, both ways and at once: the control shows the value in force the moment it is bound, moving it changes the setting, and anything else that changes the setting - a quality preset, Reset To Defaults, a second menu - moves the control back. This is the glue every options screen writes twice per option, as one row. A dropdown with no items yet takes the setting's declared choices.
- **Menu Rows From Declarations** (`container: Node, page: String`) - Fills a container with one labelled row per setting declared for this page, each control bound both ways, and the focus neighbours wired so a keyboard and a pad walk the page from the first frame. The rows are plain Godot controls in a plain container - restyle them, theme them, put them anywhere. A control already in the container NAMED after a setting is used instead of a generated one, so a hand-made slider simply replaces its row and nothing is generated twice. Adding an option later is one Declare Setting row and no scene edit.
- **Wire The Focus Order** (`controls: Array`) - Points every control in a list at the next and previous one, so a pad's up and down and the Tab key walk the page in the order it is drawn, and the last wraps round to the first. Menu Rows From Declarations does this to what it builds; call it yourself after adding controls to a hand-made page. Nothing here grabs focus - a page built off screen should not steal it.
- **Apply With A Way Back** (`seconds: float`) - Remembers every setting as it stands right now and starts a countdown. Keep These Settings stops it; letting it run out puts every value back and fires On Settings Reverted. This is the answer to the wall every game builds for itself once: a screen mode the monitor cannot show, and the menu you need to undo it is the thing you cannot see. Apply first, then ask, and take silence for a no.
- **Keep These Settings** - The player said yes: the countdown stops, the way back is forgotten and On Settings Kept fires. Nothing is changed - what is on screen is already what they chose.
- **Go Back To The Working Settings** - Puts every setting back the way it was before Apply With A Way Back, through ordinary Set Setting changes so the same reactions run and the menu follows, then fires On Settings Reverted. The countdown calls this itself when nobody answers.
- **Listen For A New Binding** (`action: String, device: String`) - Waits for the player to press a key, a mouse button or a pad button, and gives it to this control. A free key is bound straight away and On Binding Changed fires; a key something else already answers to fires On Binding Conflict instead and waits for one of the three answers. Only presses on the device you name are taken, so listening for a pad button is not ended by someone resting on the keyboard. Escape stops the listening and fires On Binding Cancelled, and a plain left click is left to the page so Swap, Reset and the other binding buttons still work. The words for device are the constants DEVICE_KEYBOARD, DEVICE_PAD.
- **Take The Binding Anyway** - The first answer to a conflict: this control takes the key, and the one that had it is left without it. Honest rather than tidy - the other control really has lost its key, which is why it turns up in Unbound Actions and its row goes amber until somebody gives it another.
- **Swap The Binding** - The second answer to a conflict: the two controls trade. This one takes the key the player pressed, and the control that had it takes this one's old key on the same device. Nobody is left without a binding, which is why it is the answer to offer first.
- **Pick Another Key** - The third answer to a conflict: forget the key that was taken and go on listening, so the player simply presses a different one. Nothing has changed yet at this point, which is what makes this the safe answer.
- **Stop Listening For A Binding** - Stops waiting for a key and leaves every binding as it was, then fires On Binding Cancelled with the control that was waiting. The Escape key does this by itself while a row is listening (Escape cannot be bound, for that reason), and a row can call it for a Cancel button of its own.
- **Reset One Binding** (`action: String`) - Puts one control back to the bindings your project ships with, on every device, and fires On Binding Changed. The originals come from the Input Map in Project Settings, so this is a reset to what you designed rather than to what was last saved.
- **Reset Every Binding** - Puts every control back to the bindings your project ships with - the page-level Reset All. Save Bindings afterwards to make it stick.
- **Save Bindings** - Writes every control's current bindings into the same file the settings live in (settings_file, user://settings.cfg unless you changed it), under a section of their own. Call it when the player closes the options screen, beside Save All Settings. The Keyboard row of the same name writes user://bindings.cfg instead.
- **Load Bindings** - Reads saved bindings back out of the settings file (settings_file) and puts them into the Input Map. Call it at boot beside Load All Settings. A control with nothing saved keeps the binding your project ships with, so an action added since the player last saved is bound the way you designed it.
- **Controls Page From The Input Map** (`container: Node`) - Fills a container with one row per control your project declares: its name, its keyboard binding, its pad binding, and a reset. Pressing a binding starts listening for a new one. The rows come from the Input Map, so an action added to the project appears on its own; the buttons keep themselves current through On Binding Changed; and the focus neighbours are wired, so the page works on a pad from the first frame.
- **Use Difficulty** (`difficulty: Variant`) - Puts one difficulty in force: a difficulty file, a path to one, or the word it goes by ("hard" finds hard.tres in the difficulty folder). Its factors become the ones Difficulty Factor answers from, and On Difficulty Changed fires with the word. Naming nothing at all clears the difficulty, so every factor reads 1.0 again. Nothing changes on its own - a factor changes something because some row multiplied by it.
- **Use The Difficulty A Setting Names** (`setting_name: String`) - Puts in force whichever difficulty a declared setting names - its value being a path to a difficulty file or the word one goes by. This is the row that makes the difficulty an ordinary setting: it is saved with the rest, it shows on an options page like the rest, and Apply All Settings replays it at boot with everything else. Put it under On Setting Changed for that setting and the menu is wired.
- **Declare Assist** (`assist_name: String, default_on: bool`) - Declares one accessibility assist: a yes-or-no setting with a default, put on the Accessibility page the options screen already draws - so the toggle appears there with no scene edit and no control to wire. It is an ordinary setting underneath, saved and reset and re-applied with the rest; this row only also says that it IS an assist, which is what lets Assist Is On and On Assist Changed speak about it. What the assist DOES is your rows' business: the pack enforces nothing.

#### Expressions
- **Setting Value** (`setting_name: String`) - The value a setting holds right now: the one that was set or loaded, or its declared default when nothing was ever saved. That fallback is the whole point of declaring - the game is correct on a fresh install, before the player has opened the options screen once. An undeclared name gives nothing.
- **Setting Kind** (`setting_name: String`) - What kind of value a setting is - percent, toggle, choice, number or text. This is what an options menu reads to know whether to build a slider, a checkbox or a dropdown. Blank when the name was never declared.
- **Setting Choices** (`setting_name: String`) - The options of a Choice setting as a list, in the order they were declared - drop it straight into a dropdown. Empty for every other kind.
- **Declared Setting Names** - Every declared setting's name, in the order they were declared - For Each over it and an options menu builds itself from the declaration instead of a hand-wired control per setting.
- **Settings Report** - Every declared setting as one readable line - name, kind, the value in force and the default it came from. What your game actually offers, in a form you can print, show in a debug overlay, or paste into a bug report. Blank when nothing has been declared.
- **Quality Preset Paths** - Every quality preset in res://eventsheet_settings/quality/, lightest first by each file's Rank. This is the list an options dropdown offers and the list "one step lower" walks - the folder, read live, so a preset added while the game was closed is simply there.
- **Quality Preset Names** - The words those presets go by, in the same order - drop it straight into a dropdown. A preset that did not name itself goes by its file name.
- **Quality Preset Path** - The preset file whose values are ALL in force right now, or nothing when no file matches. Worked out by comparing values, never remembered - so it cannot fall out of step with what the game is doing.
- **Quality Name** - The quality word to show a player: the preset whose every value is in force, or "Custom" when none of them is. Derived by comparison and never stored, so nudging one graphics setting flips the label on its own and no save file has to carry a word that could go stale.
- **Binding Mismatch** (`control: Node, setting_name: String`) - Why a control and a setting do not belong together, in one sentence, or nothing at all when they do: "music_volume is a percent and wants a slider - this is a checkbox." Bind To Setting says the same thing in the output log as it binds. A control this pack does not recognise is never complained about - a custom one may show anything.
- **Setting Page** (`setting_name: String`) - Which options page a setting was declared for, or nothing when it was declared for none. Blank for a name that was never declared.
- **Setting Label** (`setting_name: String`) - The words a menu shows beside a setting: the label it was declared with, or its own name opened out (screen_shake reads Screen shake) when nobody wrote one.
- **Settings On Page** (`page: String`) - Every setting declared for one page, in the order they were declared - which is the order the menu shows them in. For Each over it to build a page by hand, or let Menu Rows From Declarations do it.
- **Unreachable Controls** (`container: Node`) - The names of the controls on a page that a keyboard or a pad cannot get to: ones whose focus is switched off, and ones the wired focus chain walks past. Empty is the answer you want. Show it in a debug overlay or print it while building a menu - a page that needs a mouse is a bug found at certification rather than in the studio.
- **Seconds Left To Keep** - How long the player has left to answer, counting down, or 0 when nothing is waiting. Put it in the label of the ask-me dialog so the countdown is visible rather than a surprise.
- **Project Actions** - Every control your project declares in its Input Map, leaving out the engine's own ui_ actions. This is the list a Controls page is built from, read live - an action added to the project last week is simply there, with no page to edit.
- **Keyboard Binding Of** (`action: String`) - The key or mouse button one control answers to, in the words a player reads on the key. Blank when it has none, which is what the amber "no key" row on a Controls page is showing.
- **Pad Binding Of** (`action: String`) - The gamepad button one control answers to, in the engine's own words for it. Blank when it has none. Keyboard and pad are separate columns of the same row because a player rebinding one must not lose the other.
- **Unbound Actions** - Every control with no binding left on any device - the ones a player cannot use at all. A Take It Anyway rebinding leaves the action it took the key from in this list, which is exactly what the amber mark on its row is for.
- **Conflicting Control** - The control that already answers to the key a player just gave, or nothing when it was free. Read it in the On Binding Conflict reaction to say which control the player would be taking the key from.
- **Pending Binding Words** - The key or button the player just gave, in words, while a conflict is waiting to be answered. Blank when nothing is waiting.
- **Difficulty Factor** (`key: String`) - One named factor of the difficulty in force - 1.0 while none has been chosen, and 1.0 when the one in force has no such key. That fallback is the whole point: a row can multiply by a factor before any difficulty file mentions it and go on behaving exactly as it did, so adding a difficulty is never a rewrite of the rows it affects.
- **Difficulty Name** - The word the difficulty in force goes by - its own if the file named itself, otherwise the file name capitalised. Blank while none has been chosen, which is what a menu shows as no selection.
- **Difficulty Names** (`folder: String = DIFFICULTY_FOLDER`) - The words the difficulty files in a folder go by, in file-name order - drop it straight into a dropdown and hand whichever the player picked back to Use Difficulty. The folder is read live, so a difficulty added while the game was closed is simply there, and one deleted is simply gone.

### GrayscaleBehavior (`res://eventsheet_addons/grayscale/grayscale_behavior.gd`)
@ace_tags(effects, shader, ui, visual) @ace_category("Grayscale") @ace_expose_all(node) @ace_version(1.0.0)

#### Conditions
- **Is Gray** - True once more than half the colour has gone - the question a sheet asks about a unit that has been taken out of play.

#### Actions
- **Grayscale** (`amount: float = 1.0, seconds: float = 0.25`) - Drains the host's colour to the given amount over the given time. 1 is fully grey; a half reads as faded rather than as dead, which is what a disabled-but-still-there control wants.
- **Recolour** (`seconds: float = 0.25`) - Brings the colour back over the given time.

#### Expressions
- **Grayness** - How much colour has been drained, 0 to 1.

### SimpleHealthBehavior (`res://eventsheet_addons/health/health_behavior.gd`)
@ace_category("Health") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Damaged**
- **On Death**
- **On Healed**
- **On Health Changed**
- **On Revived**
- **On Health Pool Added**
- **On Health Pool Absorbed**
- **On Health Pool Depleted**

#### Conditions
- **Is Invincible** - True while an invincibility window granted by Grant Invincibility is still open.
- **Killed By Me** (`who: Node`) - True when this node is dead and the kill traces back to the node asking - the your-kill pop, the personal score, the achievement that only counts your own. The asker is walked up the ownership chain too, so a kill by your turret still counts as yours.
- **Last Hit Was A Crit** - Whether the last typed hit rolled a critical. Under On Damaged this is the row that makes the number bigger, the shake harder and the sound sharper.
- **Damage Type Is** (`type: String`) - Whether the last hit was of one particular kind - burning after fire, freezing after ice, nothing after physical. Under On Damaged it is how one trigger branches into as many reactions as the game has kinds.
- **Is Dead**
- **Is Invulnerable**
- **Has Any Health Pool**
- **Has Health Pool** (`type: String`)
- **Health Pool Is Type** (`type: String`)

#### Actions
- **Take Damage** (`amount: float`) - Applies damage; health pools absorb in ascending-priority order before real HP. Ignored entirely while invincible (no HP lost, no On Damaged).
- **Heal** (`amount: float`) - Restores health up to max_health.
- **Set Health** (`amount: float`) - Sets current health directly, firing damage/heal/death as appropriate.
- **Set Max Health** (`amount: float`) - Sets max health (clamps current down if needed).
- **Set Invulnerable** (`state: bool`) - Toggles invulnerability (takeDamage no-op while true).
- **Grant Invincibility** (`seconds: float`) - Opens an invincibility window for the given seconds: Take Damage is ignored (no HP lost, no On Damaged) until it closes. Pair it with the Flash pack for the classic i-frame flicker.
- **Set Health Absorption Rate** (`rate: float`) - Damage multiplier for real HP (resistance); 0 = invulnerable.
- **Add Health Pool** (`type: String, amount: float`) - Adds to a named health pool (shield/armour).
- **Set Health Pool** (`type: String, amount: float`) - Sets a health pool amount (fires Added only when it increases).
- **Clear Health Pool** (`type: String`) - Zeroes one named health pool.
- **Clear All Health Pools** - Zeroes every health pool.
- **Set Health Pool Decay Rate** (`type: String, rate: float`) - Sets a pool's per-second decay rate.
- **Set Health Pool Absorption Rate** (`type: String, rate: float`) - Sets a pool's absorption multiplier (how hard it spends to soak damage).
- **Set Health Pool Rates** (`type: String, decay_rate: float, absorption_rate: float`) - Sets a pool's decay and absorption rates at once.
- **Set Health Pool Priority** (`type: String, priority: float`) - Sets a pool's absorption priority (lower absorbs first).
- **Setup Health Pool** (`type: String, amount: float, decay_rate: float, absorption_rate: float, priority: float`) - Creates/configures a health pool in one call.
- **Revive** (`amount: float`) - Clears death and restores health (amount<=0 → full).
- **Take Damage From** (`amount: float, from: Node`) - Damage that remembers who dealt it. Records the source first - walked up the ownership chain, so a bullet credits whoever fired it rather than the bullet - and then applies exactly the damage Take Damage would. Killer Of, Assists Of and Killed By Me read what this writes.
- **Take Damage Of Type** (`amount: float, type: String, from: Node, scaled_by: String = ""`) - Damage that knows what kind it is and who dealt it. Resistance comes off as a percentage, then armour as flat points (never below Minimum Damage), then a critical multiplies what got through, and the pools and health of Take Damage finish the job. The report - Last Damage Type, Last Damage Dealt, Last Damage Before Mitigation, Last Hit Was A Crit - is written before On Damaged fires, so a row under that trigger reads it with no expression. Naming a difficulty factor in Scaled By scales the hit by it first, so the difficulty is a field on the row rather than a multiplication in front of it; leaving it blank changes nothing at all.
- **Resist** (`type: String, percent: float`) - Takes a percentage off every hit of one kind - 50 for half damage, 100 for none at all. Set it once on the enemy and every fireball in the game already respects it. A negative percentage is a weakness, which is what Weak To says more plainly. One opinion per kind: Resist, Immune To and Weak To all write the same slot, so the last of them to run is the one that counts.
- **Immune To** (`type: String`) - Makes one kind of damage do nothing at all - no health lost, no pool spent and no On Damaged. The same as resisting it by 100, said the way a designer says it. One opinion per kind: a Weak To of the same kind afterwards replaces this, rather than arguing with it.
- **Weak To** (`type: String, percent: float`) - Takes extra damage from one kind - 50 for half again, 100 for double. The ice enemy the fire spell was made for, in one row on the enemy rather than a branch on every spell. One opinion per kind: a Resist or an Immune To of the same kind afterwards replaces this, rather than arguing with it.
- **Set Armour** (`amount: float`) - Sets the flat points taken off every typed hit after resistance. A hit that got past resistance still lands for at least Minimum Damage, so armour is a blunting rather than a wall.
- **Set Crit** (`chance: float, multiplier: float`) - Sets how often a typed hit on this node lands as a critical and what it multiplies by. Chance runs 0 to 1; a multiplier below 1 is raised to 1, because a critical that hurt less would read as a bug in every game ever made.

#### Expressions
- **Last Hit From** - Who last damaged this node, as the person rather than the projectile - the boss's next target, the health bar's attacker name, the direction a hit came from. Reads as nothing until something has damaged it through Take Damage From.
- **Killer Of** - Who killed this node, or nothing while it is still alive. It is already written when On Death fires, so a row under that trigger can score the kill, name the killer on the death screen, or hand the bounty over without an extra step.
- **Assists Of** - Everyone else who damaged this node recently, as a list, with the killer left out and each helper listed once however many times they hit. Recently means the Assist Seconds property in the Inspector. The assist column of a results screen, in one row.
- **Last Damage Type** - What kind the last hit was - the word the row dealt it with. Empty until something has damaged this node through Take Damage Of Type.
- **Last Damage Dealt** - What the last typed hit came to after resistance, armour and the critical - the number a floating damage label should show.
- **Last Damage Before Mitigation** - What the last typed hit was worth before this node's resistance, armour and critical touched it. Paired with Last Damage Dealt it is how a sheet shows an absorbed or a resisted label without doing the arithmetic twice.
- **Current Health**
- **Max Health**
- **Health Percent**
- **Health Absorption Rate**
- **Last Damage**
- **Last Heal**
- **Health Pool** (`type: String`)
- **Health Pool Decay Rate** (`type: String`)
- **Health Pool Absorption Rate** (`type: String`)
- **Health Pool Priority** (`type: String`)
- **Last Pool Damage Absorbed**
- **Last Health Pool Type**

### HitFlashBehavior (`res://eventsheet_addons/hit_flash/hit_flash_behavior.gd`)
@ace_tags(effects, shader, juice, visual) @ace_category("Hit Flash") @ace_expose_all(node) @ace_version(1.0.0)

#### Conditions
- **Is Flashing** - True while any of the wash is still showing.

#### Actions
- **Flash** (`colour: Color = Color.WHITE, seconds: float = 0.15`) - Washes the host towards a colour and lets it drain back over the given time. A second flash while one is running restarts it rather than stacking, so a fast string of hits reads as one bright thing rather than as a stuck white square.
- **Stop Flashing** - Ends the wash now, whatever was left of it. The row for an interruption: the hit was cancelled, the enemy died mid-flash, the scene is moving on.

### HomeLeashBehavior (`res://eventsheet_addons/home_leash/home_leash_behavior.gd`)
@ace_category("Home & Leash") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Arrived Home**

#### Conditions
- **Is Beyond Home** (`distance: float, metric: int`) - True while the host has wandered further than this from home, in the distance metric you pick.

#### Actions
- **Set Home Here** - Plants home on the spot the host is standing on right now.
- **Set Home At** (`point: Vector2`) - Plants home on any point in the world, without moving the host.
- **Return Home** (`speed: float, delta: float`) - Walks the host one step back toward home - run it under a per-frame trigger and pass that trigger's delta. Fires On Arrived Home once, on the step that lands (within a pixel of home), not on every frame the host sits there.

#### Expressions
- **Distance From Home** (`metric: int`) - How far the host is from its home point, measured the way you pick: straight line, one axis only, grid steps (across plus down), or king moves (the larger of the two).

### HTNAgent (`res://eventsheet_addons/htn_agent/htn_agent_behavior.gd`)
@ace_tags(ai, planning) @ace_category("HTN") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Task Started** (`task_name: String`)
- **On Plan Complete**
- **On Plan Failed**

#### Conditions
- **Has Plan**
- **Current Task Is** (`task_name: String`)

#### Actions
- **Set World State** (`key: String, value: Variant`) - Writes a fact the planner reads in method preconditions.
- **Clear World State** (`key: String`) - Removes a world-state key.
- **Add Primitive Task** (`task_name: String`) - Registers a leaf task your sheet executes directly.
- **Add Compound Task** (`task_name: String`) - Registers a task that decomposes via methods.
- **Add Method** (`task_name: String, method_id: String, utility: float`) - Adds (or re-scores) a way to accomplish a compound task; highest utility wins.
- **Add Method Condition** (`task_name: String, method_id: String, key: String, op: String, value: Variant`) - A precondition (world-state key, operator, value) the method needs to be chosen.
- **Add Method Subtask** (`task_name: String, method_id: String, subtask: String`) - Appends a subtask (primitive or compound) to a method, in order.
- **Set Method Utility** (`task_name: String, method_id: String, utility: float`) - Updates a method's utility at runtime (utility-driven re-prioritising).
- **Clear Task Network** - Wipes all tasks/methods (keeps world state).
- **Request Plan** - Decomposes the root task into a plan and starts the first task.
- **Mark Task Complete** - Advances to the next task, or fires On Plan Complete at the end.
- **Mark Task Failed** - Re-plans from the root (or fires On Plan Failed if auto-replan is off).
- **Invalidate Plan** - Drops the current plan so the next Request Plan rebuilds it.

#### Expressions
- **Current Task**
- **Plan Length**
- **World Value** (`key: String`)

### HudKitBehavior (`res://eventsheet_addons/hud_kit/hud_kit_behavior.gd`)
@ace_category("UI") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Button Pressed**

#### Conditions
- **Button Is** (`button_name: String`)
- **Is Panel Visible** (`panel_name: String`)
- **Is Bar Lagging** (`bar_name: String`)

#### Actions
- **Connect Buttons** - Wires every descendant Button's pressed signal into On Button Pressed (idempotent; re-run after spawning UI).
- **Set Text** (`control_name: String, text: String`) - Sets the text of a named Label, RichTextLabel, Button or LineEdit.
- **Set Bar** (`bar_name: String, value: float, max_value: float`) - Sets a named ProgressBar/TextureProgressBar's value (max_value too when > 0).
- **Set Bar Lag** (`bar_name: String, seconds: float, lag_colour: Color`) - Gives a named bar an underlay that follows it DOWN after a delay, so a hit shows how much was just lost. The underlay waits the seconds you name and then slides to the new value, taking those same seconds to cross the whole bar; a bar going UP has nothing to trail, so the underlay lands with it. It watches the bar rather than being told, so any way the value is set - Set Bar, a sheet writing the Range, an animation - trails the same. Seconds of 0 takes the underlay away again. Nothing is added to the scene but one rectangle inside the bar, built the first time and hidden whenever the two values agree.
- **Show Panel** (`panel_name: String`) - Makes a named panel (any CanvasItem) visible.
- **Hide Panel** (`panel_name: String`) - Hides a named panel (any CanvasItem).
- **Toggle Panel** (`panel_name: String`) - Flips a named panel's visibility.
- **Switch Screen** (`panel_name: String`) - Shows the named panel and hides its sibling panels - one call flips a whole menu screen.
- **Show Toast** (`text: String`) - Pops a bottom-centre message that fades out after toast_seconds.
- **Pop Floating Text** (`text: String, at: Vector2, color: Color`) - Pops a damage number or score popup at a position: it drifts up, fades out and frees itself. No label to place, no tween to write, no cleanup to remember.
- **Pop Floating Text As** (`text: String, style: String, at: Vector2`) - Pops a damage number in the colour its kind is drawn in - fire orange, ice blue - taken from the DamageTypeSet in this behaviour's Inspector rather than typed into the row. The style "crit" draws the number bigger, which is the whole language of a critical hit. Point Text Styles at a FloatingTextStyles file and the style also says how big, how far it rises, how hard it shakes and how long it stays. A style nothing names is drawn white and plain, so a game with neither file still gets its numbers.
- **Set Needle** (`needle_name: String, value: float, warn_at: float`) - Shows a value from -1 to 1 as a needle in a named Control, with a mark at dead centre. The needle is built inside that Control the first time this runs, so the only thing the scene needs is an empty box of the right size. Past the warning mark the needle turns the warning colour, which is the whole of a balance meter's language.
- **Keep Above** (`ui: Control, object: Node, offset: Vector2`) - Keeps a control above an object on screen until Stop Keeping Above: the bottom middle of the control sits at the object's place plus the offset, in screen pixels. Good for a health bar over an enemy. The object may be a 2D or 3D node. The control is not drawn while the object is hidden or behind the camera, and is hidden when the object is freed. Keeping the same control again changes its object and offset. On a CanvasLayer that follows the view, leave Follow Viewport Scale at 1.
- **Stop Keeping Above** (`ui: Control`) - Lets go of a control Keep Above is moving: it stays where it is, shown or hidden as the game left it.

#### Expressions
- **Last Button Name**
- **Bar Value** (`bar_name: String`)
- **Bar Lag Value** (`bar_name: String`)

### IdleGeneratorBehavior (`res://eventsheet_addons/idle_generator/idle_generator_behavior.gd`)
@ace_tags(incremental, idle, economy) @ace_category("Idle Generator") @ace_version(1.0.0)

#### Triggers
- **On Purchased**
- **On Cycle Complete**

#### Conditions
- **Can Afford Next** (`budget: float`) - Whether `budget` covers the next single unit's price.
- **Is Owned** - Whether at least one unit is owned.

#### Actions
- **Buy One** - Adds one unit and records its price as Last Cost (Spend that from your wallet). Guard with Can Afford Next first.
- **Buy Amount** (`count: int`) - Adds `count` units at once and records the total price as Last Cost.
- **Buy Max** (`budget: float`) - Buys as many as `budget` affords, recording the exact total as Last Cost and the count as Last Bought. Buys nothing if not even one is affordable.
- **Set Owned** (`count: int`) - Forces the owned count to a value (clamped to 0). Does not record a cost.
- **Grant** (`count: int`) - Adds free units - a reward or a starting bonus (no cost recorded).
- **Set Output Multiplier** (`multiplier: float`) - Sets the overall output multiplier - feed it your composed prestige x upgrade x boost value.
- **Collect** - Cycle mode: hands you the banked output as Last Collected and clears the pending pile. Call it on On Cycle Complete (or from a manager) and credit Last Collected to your wallet.
- **Reset** - Clears owned, pending output, and cycle progress - for a prestige wipe.

#### Expressions
- **Owned** - How many units are owned.
- **Next Cost** - The price of the next single unit.
- **Cost For** (`count: int`) - The total price to buy `count` more units right now.
- **Max Affordable** (`budget: float`) - How many units `budget` can buy.
- **Cost To Buy Max** (`budget: float`) - The exact total spent if you Buy Max with `budget`.
- **Output Per Second** - Current production per second (owned * base_output * multiplier; in cycle mode, the lump divided by cycle time).
- **Production Over** (`seconds: float`) - How much is produced over `seconds` at the current rate - pass delta to credit each frame.
- **Pending** - Cycle mode: output banked and waiting for Collect.
- **Cycle Progress** - Cycle mode: how full the current cycle is, 0 to 1 (0 in continuous mode).
- **Last Cost** - What the last Buy cost - Spend this from your wallet.
- **Last Bought** - How many units the last Buy added (0 if Buy Max could not afford any).
- **Last Collected** - How much the last Collect handed you.

### InteractionBehavior (`res://eventsheet_addons/interaction/interaction_behavior.gd`)
@ace_tags(interaction, focus, prompt) @ace_category("Interaction") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Focus Changed** (`node: Node`)
- **On Interacted** (`node: Node`)

#### Conditions
- **Has Focus** - True while something interactable is in focus - the condition that shows and hides your "Press E" prompt.

#### Actions
- **Focus Nearest Interactable** (`group_name: String, within: float`) - Focuses the nearest node in the given group that is within reach (in pixels), or nothing at all when none are. Run this under a per-frame trigger (On Process) - it re-picks every frame, but On Focus Changed only fires when the focused node actually changes, including when it becomes nothing.
- **Interact With Focus** - Interacts with the focused node: if it has a function named interact(), that function is called. On Interacted fires either way, so a thing with no interact() of its own can still be handled entirely from a sheet.
- **Clear Focus** - Drops the current focus (firing On Focus Changed with nothing) - for cutscenes, menus, and death, where the prompt should disappear even though the player has not moved.

#### Expressions
- **Focused Node** - The node currently in focus, or nothing when none is. Feed it to the Juice pack's Start Blinking to highlight it, or read a name off it for the prompt text.

### JuiceBehavior (`res://eventsheet_addons/juice/juice_behavior.gd`)
@ace_tags(camera, juice) @ace_category("Juice") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Shake Stopped**
- **On Zoom Finished**
- **On Squash Finished**
- **On Slowmo Finished**
- **On Hitstop Finished**
- **On Tilt Finished**
- **On Flash Finished**
- **On Punch Finished**
- **On Ticker Finished** (`ticker_name: String`)
- **On Moment Started** (`moment_name: String`)
- **On Moment Step** (`moment_name: String, step_label: String`)
- **On Moment Skipped** (`moment_name: String`)
- **On Moment Finished** (`moment_name: String, cut_short: bool`)

#### Conditions
- **Moment Is Playing** (`moment_name: String`) - True while a moment is still in the air on this node - between its first step and the end of its longest one. Leave the name empty to ask about any moment at all.
- **Moment Is Reverting** (`moment_name: String`) - True while a moment is walking back to where it started, rather than playing forwards - so a hover-in row can refuse to fire again while the hover-out is still on its way home.
- **Moment Was Cut Short** (`moment_name: String`) - True when the LAST play of this moment did not run its course - it was skipped to the end, or reverted - and false when it played all the way through. Ask it inside On Moment Finished to tell the beat that landed from the beat somebody walked out of.
- **Is Shaking**
- **Is Hitstopped**
- **Is Chromatic Shaking** - Whether a chromatic shake is running right now - true from the row that fires it until the duration is up or Stop Chromatic Shake takes it off.

#### Actions
- **Shake** (`strength: float`) - Adds screenshake to the active camera (0 = none, 1 = max). Stacks and decays automatically - fire it on every hit.
- **Stop Shake** - Cancels any shake immediately (the camera returns to rest unless another effect - recoil, bob, jitter, tilt - is still holding it).
- **Shake For** (`amount: float, seconds: float, fade_in: bool, fade_out: bool`) - Shakes the active camera for exactly this long. Fade in rises from nothing to the amount, Fade out goes down from the amount to nothing, both swell and die away, and neither holds the full amount and then stops. The amount adds to a Shake already running, up to the same top of 1, and Stop Shake ends it.
- **Shake With Curve** (`amount: float, seconds: float, curve: Curve`) - Shakes the active camera for exactly this long, following a Curve you drew: left to right is the time of the shake, and how high the line is says how much of the amount is felt. The amount adds to a Shake already running, up to the same top of 1, and Stop Shake ends it.
- **Use Camera** (`camera_path: NodePath`) - Pin the effects to a specific Camera2D (by path). Leave it unused to auto-target whichever camera is active.
- **Recoil** (`angle_degrees: float, strength: float`) - Kicks the camera a distance (pixels) in a direction (degrees: -90 = up, 0 = right) and springs it back at the Recoil Recovery rate. Fire on every shot - kicks stack, so rapid fire climbs. Composes with Shake/Bob/Jitter.
- **Start Head Bob** (`amplitude: float, frequency: float`) - Starts a walking head-bob on the camera: a figure-8 sway (side at half rate, one vertical dip per step). Amplitude is pixels, frequency is steps per second. Call while your character moves; Stop Head Bob when they halt.
- **Stop Head Bob** - Stops the head bob (the camera returns to rest once every other effect settles too).
- **Start Jitter** (`amount: float`) - Starts a continuous nervous wobble on the camera (pixels) that runs until Stop Jitter - unlike Shake it never decays. Great for engines idling, drunk vision, earthquakes building, low-health unease.
- **Stop Jitter** - Stops the jitter wobble.
- **Tilt To** (`degrees: float, duration: float`) - Eases the camera roll to an angle (degrees) and HOLDS it - lean into a drift, a hill, or a dramatic dutch angle. Tilt back to 0 to level out. Emits On Tilt Finished.
- **Zoom By Percent** (`percent: float, duration: float`) - Smoothly zooms the camera (100 = no change, 150 = zoom in 1.5x, 50 = zoom out). Clamped to the min/max zoom knobs.
- **Zoom To Position** (`world_position: Vector2, percent: float, duration: float`) - Zooms in while gliding the camera so a world position becomes the screen CENTRE - frame a spot in one action.
- **Zoom Toward Point** (`world_position: Vector2, percent: float, duration: float`) - Zooms while keeping a world position pinned under the same screen spot (mouse-wheel-to-cursor style) - great for strategy/map zoom.
- **Squash & Stretch** (`stretch: float, duration: float`) - Pops the host (Node2D or Control) with a volume-preserving stretch that springs back elastically. Positive = stretch tall (a jump), negative = squash wide (a landing).
- **Spring Squash** (`stretch: float`) - Pops the host (Node2D or Control) with a volume-preserving stretch that springs back via a real spring (the stiffness/damping knobs) - bouncier + more organic than the tween Squash & Stretch. Positive = stretch tall (a jump), negative = squash wide (a landing).
- **Slowmo** (`target_scale: float, hold_duration: float, duration_clock: String`) - Briefly slows Engine.time_scale to the target, HOLDS for a duration, then eases back to normal. Fade curves are Inspector knobs; pick whether the hold counts in realtime or scaled game time. Emits On Slowmo Finished. The words for duration_clock are the constants DURATION_CLOCK_REALTIME, DURATION_CLOCK_GAMETIME.
- **Clear Slowmo** - Cancels any slowmo and snaps Engine.time_scale back to 1.0 immediately (call on scene exit if a slowmo might still be running).
- **Hitstop** (`freeze_duration: float, freeze_scale: float`) - The punchy hit-pause you feel on a connecting blow: freezes Engine.time_scale (0 = full stop) for a few frames, then snaps back to what it was. Uses a realtime timer so it un-freezes even at a full stop, ignores repeat hits already mid-freeze, pauses any active Slowmo for the duration, and emits On Hitstop Finished. Fire it the instant a hit lands.
- **Flash** (`color: Color, seconds: float`) - Pops the host to a solid color, then fades back to how it looked (tints included) - THE damage-hit read. Fire with Hitstop + Shake for a complete hit-confirm. Emits On Flash Finished.
- **Start Blinking** (`times_per_second: float, min_alpha: float`) - Strobes the host's opacity (full / faint) - the invulnerability-frames look, a low-health warning, an interactable highlight. Runs until Stop Blinking.
- **Stop Blinking** - Stops the blink and restores the host's opacity.
- **Punch Scale** (`strength: float, duration: float`) - Kicks the host's scale up (or down, negative) and springs it back elastically - button pops, pickups, flinches, beat pulses. Composes with Flash + Hitstop for melee hits. Emits On Punch Finished.
- **Punch Rotation** (`degrees: float, duration: float`) - Kicks the host's rotation by an angle (degrees) and springs it back elastically - wobbling signs, chest-opening jolts, portrait reactions. Emits On Punch Finished.
- **Punch Position** (`offset: Vector2, duration: float`) - Kicks the host's position by an offset (pixels) and springs it back elastically - knockback reads, UI nudges, impact shoves away from an attacker. Emits On Punch Finished.
- **Kick Camera Away From Point** (`world_position: Vector2, strength: float`) - Kicks the camera AWAY from a world position (an explosion, a hit source) and springs back - Recoil's directional sibling when you know the cause's location, so the kick always reads as pushback. Composes with Shake.
- **Start Ghost Trail** (`stamps_per_second: float, fade_seconds: float, tint: Color`) - Starts stamping fading afterimages of the host's sprite behind it - dashes, teleports, speed power-ups, bullet-time evades. Works on a Sprite2D/AnimatedSprite2D host or the host's first Sprite2D child. Runs until Stop Ghost Trail.
- **Stop Ghost Trail** - Stops stamping afterimages (the ones already out finish fading on their own).
- **Pulse Vignette** (`strength: float, color: Color, seconds: float`) - Darkens the screen edges to a color at a strength (0..1), then fades back out - taking damage, a near miss, holding your breath. Composes with Slowmo + Fade Screen Tint for last-stand moments.
- **Chromatic Kick** (`strength: float, seconds: float`) - Splits the screen's color channels for an instant and settles back - the AAA impact frame. Fire with Shake + Hitstop on explosions and heavy hits.
- **Chromatic Shake** (`magnitude: float, duration: float, mode: String, angle_degrees: float`) - Shakes the screen's color channels apart along a direction that moves - the Shake you feel, on the screen instead of the camera. Magnitude is how far they split in pixels, and a reducing shake falls to nothing over the duration while a constant one holds and then stops dead. Leave the angle below zero and the split wanders with the same noise the camera shake uses (so the two read as one hit); give it an angle and the split stays on that line and only breathes. Firing again restarts it. Slow motion glides it, a hitstop freezes it. The words for mode are the constants MODE_REDUCING, MODE_CONSTANT.
- **Stop Chromatic Shake** - Takes the chromatic shake off the screen at once - the way out of a constant one, and the way to end a reducing one early (a hit interrupted by a cutscene). The overlay hides itself unless a vignette, a kick or speed lines are still on it.
- **Set Speed Lines** (`intensity: float`) - Radial anime-style speed streaks at an intensity (0..1) that HOLD until you set 0 - sprints, dashes, adrenaline modes. Pair with Zoom By Percent or FOV punches for full sprint feel.
- **Play Sound Varied** (`path: String, pitch_jitter: float, volume_jitter_db: float`) - Plays a sound with a random pitch and volume wobble around the base - the #1 trick against repetitive footsteps, hits, coins, and clicks. Fire-and-forget (the player frees itself).
- **Play Sound With Intensity** (`path: String, intensity: float`) - Plays a sound scaled by an intensity (0..1): quiet + lower-pitched when light, full + brighter when heavy - drive it, Shake, and Punch Scale from ONE hit-power value so light and heavy hits differ by one number.
- **Count To** (`ticker_name: String, target: float, duration: float`) - Eases a named display value toward a target over a duration - scores and gold ROLL instead of snapping. Read it with the Ticker Value expression; emits On Ticker Finished (with the name) when it lands.
- **Set Ticker** (`ticker_name: String, value: float`) - Sets a named display value INSTANTLY (cancelling any roll) - initialise a score at 0, or snap on a reset.
- **Moment** (`moment_name: String, strength: float`) - Plays a moment - a whole beat of feedback written down as a file: a hit's shake and freeze and flash, a win's swell, danger draining the colour out. The strength scales every amount in it, so a light hit and a heavy one are one moment at two numbers. Six starters ship beside the pack (impact, kill, triumph, danger, calm, cut); edit them, or name your own with Define Moment.
- **Define Moment** (`moment_name: String, moment: Resource`) - Points a name at a moment file, for the whole game: every Juice node's Moment row finds it afterwards. Use it to play a moment you keep somewhere else in the project, or to swap which file a name means (a boss fight that hits harder). An empty slot takes the name away again.
- **Play Moment At** (`moment_name: String, strength: float, from: Node, within: float, falloff: String`) - Plays a moment WHERE it happened, so a far explosion is felt less than a near one. The strength falls off between that place and the edge of the range, and a moment that happened outside the range does not play at all. Leave the range at 0 and it plays everywhere at full strength, exactly as Moment does. Whatever is left is scaled by Set Moment Strength before anything is felt. The words for falloff are the constants FALLOFF_LINEAR, FALLOFF_SMOOTH, FALLOFF_NONE.
- **Set Moment Strength** (`value: float`) - Turns down what Play Moment At feels, by one number - a quiet scene at 0.4, a boss fight at 1.5, an accessibility setting at whatever the player chose. It is the strength THAT row hands on, and only that row: a plain Moment row plays a beat at the strength written on it, and the moments themselves are untouched either way.
- **Moment Step** (`verb: String, amount: float, effect: String, seconds: float, strength: float`) - Plays ONE step of a moment - a shake, a hitstop, a flash - with no file behind it. It is the same step a moment file holds, played by the same code, so a beat written as rows and a beat kept as a file do exactly the same thing. Use it to write a beat straight into a sheet, or as the step of a Moment block. The strength scales the amounts a player sees, exactly as it does inside a moment. The words for verb are the constants VERB_SHAKE, VERB_HITSTOP, VERB_SLOWMO, VERB_FLASH, VERB_PUNCH, VERB_ZOOM, VERB_SHOCKWAVE, VERB_CHROMATIC, VERB_PULSE, VERB_HOLD.
- **Play Moment Backwards** (`moment_name: String, strength: float`) - Plays a moment from its LAST step to its first. A hover-out is the hover-in read the other way, a door closing is the door opening backwards, and neither needs a second moment kept in step with the first by hand. Every step is played either way - a beat in reverse is still the whole beat - and the amounts are scaled and held to the no-flashing ceiling exactly as they are forwards.
- **Revert Moment** (`moment_name: String`) - Turns a moment that is still playing around from WHERE IT IS: every value its steps wrote walks home to what it was when the beat began, over the beat's own length, and the steps that cannot be undone - a shake already felt, a hitstop already let go - are stepped over rather than fired again. This is the hover-out that does not have to know how far the hover-in got.
- **Skip Moment To End** (`moment_name: String`) - Ends a moment NOW, on the values it would have finished on: a held effect lands at its full strength, a freeze lets time go, a shake settles. The way out of an intro somebody has seen twenty times, and the way a cutscene skip leaves nothing half-played. It fires On Moment Skipped, then On Moment Finished with Moment Was Cut Short true.
- **Restore Moment Values** (`moment_name: String`) - Puts back every value a moment moved, to what it was the first time that moment touched it - the tint, the scale, the zoom, the time scale, the effects held on the screen. Leave the name empty and every moment this node has played is put back, which is what a scene wants on the way out. It plays nothing and undoes nothing that was not a moment's doing.
- **Shake Channel** (`channel: String, magnitude: float, seconds: float`) - Says one shake to a whole CHANNEL: everything listening on it shakes, and nothing else in the game hears a thing. A channel is a GROUP - the same groups the Node dock shows - so a passing truck reaches the props, a hit reaches the HUD panels, and neither side needs a reference to the other. Each listener decides what it shakes: the camera, itself, or the screen.
- **Listen On Channel** (`channel: String, shakes: String`) - Makes this node a LISTENER: whenever that channel is shaken, this node shakes too. The channel is a group, so this row is the group the Node dock shows, joined from the sheet. The second field is what this node shakes, and it is its answer on every channel it listens on - a listener has one way of shaking, and a second row on another channel does not give it a second one.
- **Stop Listening On Channel** (`channel: String`) - Takes this node off a channel: it stops hearing that channel's shakes and settles back to the pose it was found in. Every other channel it listens on is left alone.
- **Set Host Tint** (`color: Color, strength: float`) - Tints the HOST object: blends its color toward the tint by Strength (0 = its own colors untouched, 1 = fully the tint color) - the classic object tint, with the strength as your opacity dial. Children inherit (modulate).
- **Clear Host Tint** - Removes the host tint (back to its own colors).
- **Set Screen Tint** (`color: Color, strength: float`) - Washes the WHOLE SCREEN with a color at Strength opacity (0..1) - damage red, poison green, night blue, flashback sepia. Call again to retune; strength 0 clears.
- **Fade Screen Tint** (`seconds: float`) - Fades the screen tint's strength to zero over the given seconds - the damage-flash pattern: Set Screen Tint red 0.4, then Fade Screen Tint 0.3.
- **Clear Screen Tint** - Removes the screen tint instantly.
- **Shake Position** (`amount: float = 8.0, seconds: float = 0.4, fade_in: bool = false, fade_out: bool = true, curve: Curve = null, x_weight: float = 1.0, y_weight: float = 1.0, jumps_per_second: float = 30.0`) - Shakes ONLY the position of the object this node is on - not the camera, not its rotation or its size - for exactly this long, then puts it back where it was. Jitter, tremble, rumble or wobble a sprite, a door, a button or a crate. Fade in rises from nothing, Fade out dies away, and a Curve you drew can be the shape. Weights let it shake sideways only (Y weight 0). The amount is in pixels. It adds to a Position Shake already running, and Stop Position Shake ends it.
- **Stop Position Shake** - Ends every Position Shake on this node at once and puts the shaken objects back where they were.

#### Expressions
- **Moment Strength** - The number Play Moment At scales a moment by before the distance is paid for - what Set Moment Strength last wrote, and 1 until it has been written. A plain Moment row does not read it: that row plays a beat at the strength written on the row itself.
- **Moment Progress** (`moment_name: String`) - How far through a moment this node is, from 0 at its first frame to 1 at its last. A moment that is not playing answers 0, and a beat of instant steps is over the moment it begins.
- **Moment Elapsed** (`moment_name: String`) - How many seconds a moment has been playing. A moment that is not playing answers 0. Use it to draw a bar over a long beat, or to hold a row back until a beat is a certain way in.
- **Moment Step Name** (`moment_name: String`) - What the LAST step of a moment was called - its own label when it was given one, else the word it is made of. It is the same name On Moment Step carries, so a debug line and a trigger say the same thing about the same step.
- **Trauma**
- **Ticker Value** (`ticker_name: String`) - What a ticker currently SHOWS - the eased value Count To is rolling toward its target. Print or draw this instead of the real variable and scores roll instead of snapping.
- **Chromatic Shake Magnitude** - How wide the split is right now, in pixels: the magnitude after the falloff, the wander, the no-flashing halving and the player's effect-strength dial - the width the screen is showing, not the width the row asked for. Zero when nothing is shaking. Drive a rumble or a HUD wobble from it and the whole hit reads as one thing.

### JuicePlayer (`res://eventsheet_addons/juice/juice_player.gd`)
@ace_tags(juice, juice player, feedback, game feel) @ace_category("Juice Player") @ace_provider_id(FeedbackPlayer) @ace_version(1.0.0)

#### Triggers
- **On Juice Started** (`at_strength: float`)
- **On Juice Finished**
- **On Juice Signal** (`word: String`)
- **On Juice Card Started** (`label: String`)
- **On Juice Card Finished** (`label: String`)
- **On Juice Card Skipped** (`label: String, why: String`)
- **On Hold Reached**
- **On Loop** (`loops_left: int`)

#### Conditions
- **Is Playing** - True while a play is running - between the started and the finished trigger.
- **Has Played** - True once this player has played at least once, and stays true. The "they have seen this already" question, with nothing to store.
- **Juice Card Is Playing** (`label: String`) - True while the head is on that card - the moment the hit is being felt rather than the whole beat around it.
- **Has Juice Card** (`label: String`) - True when this player's list holds a card by that name. The question a row asks before it retunes one, and the one a Doctor finding is about.
- **Juice Card Is Enabled** (`label: String`) - True when that card's box is ticked - so a settings screen can show the switch the way the list actually has it.
- **For Each Juice Card** - Runs the actions under it once per juice card in this player's list, top to bottom, with the label of each one in hand.

#### Actions
- **Play Juice** (`at_strength: float`) - Plays this node's list of juice cards and carries straight on with the rows under this one. The strength scales every amount in the list, so a light hit and a heavy one are one list at two numbers.
- **Play Juice And Wait** (`at_strength: float`) - Plays the list and WAITS for the last card to finish - the rows under this one are what happens afterwards. Use it when the hit has to land before the death animation starts.
- **Play Juice Backwards** (`at_strength: float`) - Plays the list from the far end, so the last juice card is felt first. The other half of a beat that has to undo itself - a door that opened, closing.
- **Play Juice On Channel** (`channel: String, at_strength: float`) - Plays every Juice Player in a group at once, at one strength - the whole squad flinching, every button in a menu bouncing. Put the players in the group and name it here.
- **Stop Juice** - Stops the play where it is and ends what its cards started, even when the list has already been walked: a shake, a slowmo, a hold on the clock, a tween part of the way, a sound, a force, a shape switched off, a light, an effect on a bus. Whatever a card held for a time is given back now; a value it was moving stays where it had got to, and Restore Initial Values puts it back. A loop stops too.
- **Skip To End** - Stops waiting and does everything that is left at once - the cutscene skip of a juice list. Every card from the head down is felt, without the pauses between them.
- **Restore Initial Values** - Puts every value this player's cards changed back to what it was before the FIRST card touched it, and ends the shake, the slowmo and the other effects the Juice node was holding for them. The undo of a list that moved the object rather than flashing it, or turned a light, a layer or a node's order.
- **Revert** - Stops the play and puts back what it changed, the LAST change first - so a stack of tweens unwinds in the order it was built rather than all at once.
- **Stop All Juice Players** (`and_restore: bool`) - Stops every Juice Player in the scene and ends what they started: sounds, shakes, a slowmo, a fade on a bus, a force. With 'and restore' every object goes back to how it was before its player first touched it. It acts on every player whichever object the row is on.
- **Set All Juice Players Enabled** (`enabled: bool`) - The one switch for the whole game, for a cutscene or an options menu: while it is off a Play does nothing, whichever player it is asked of. It does not stop a play that is already running; Stop All Juice Players does that.
- **Toggle Juice Paused** - Pauses the play if it is running and resumes it if it is paused: one row for a button, or an alarm that holds while a door is open.
- **Set Looping** (`on: bool`) - Turns the Loop tick on or off from a row. Turned off, the pass that is running finishes and the list stops there; use Stop Juice to end it at once. Turning it on does not start a play: play the list as usual.
- **Pause Juice** - Holds the play where it is without losing its place. Resume Juice carries on from the same card.
- **Resume Juice** - Carries on from where Pause Juice left off.
- **Add Juice Card** (`step: Dictionary, after_label: String`) - Adds one juice card to this player's list while the game runs - the same card the Inspector adds, with the same fields. Leave the after box empty to put it at the end, or name a card to put it straight after that one.
- **Insert Juice Card Before** (`step: Dictionary, before_label: String`) - Puts a juice card into the list immediately ABOVE the card you name - the other half of Add Juice Card, for a step that has to be felt before something already in the beat.
- **Replace Juice Card** (`label: String, step: Dictionary`) - Swaps one card in the list for another, in place. THE weapon-change row: the beat the designer tuned stays the beat, and only the kick inside it changes. The new card keeps the old one's label unless it brings its own, so every other row that names it goes on working.
- **Remove Juice Card** (`label: String`) - Takes one card out of the list. What an upgrade that drops a part of a beat does, and the undo of Add Juice Card.
- **Move Juice Card To** (`label: String, position: int`) - Moves one card to a place in the list - the drag handle, as a row. The first card is 1; a number past the end puts it last.
- **Enable Juice Card** (`label: String`) - Ticks one card's box, so it is felt again from the next play on. The enable box in the Inspector, as a row.
- **Disable Juice Card** (`label: String`) - Unticks one card's box, so the play steps over it. What an accessibility option that drops the screen shake and keeps the sound does with one row.
- **Set Juice Card Field** (`label: String, field: String, value: Variant`) - Retunes ONE value on one card: how much, how long, which extra word. The number box in the Inspector, as a row, so a weapon or a difficulty can move an amount without a second list. The words for field are the constants FIELD_AMOUNT, FIELD_EFFECT, FIELD_SECONDS, FIELD_DELAY, FIELD_INTERVAL, FIELD_REPEAT, FIELD_CHANCE, FIELD_LOOPS, FIELD_CLOCK, FIELD_MIN_STRENGTH, FIELD_MAX_STRENGTH.
- **Set Juice Card Timing** (`label: String, delay: float, repeat: int, interval: float, clock: String`) - Moves one card in time: how long it waits first, how many times it repeats and how far apart, and which clock it counts on. The card's Timing foldout, as a row. The words for clock are the constants CLOCK_GAME, CLOCK_REAL.
- **Set Juice Card Chance** (`label: String, percent: float`) - How often one card is felt at all, as a percentage. 100 is every time, 25 is a quarter of the hits - the cheapest variety there is.
- **Rename Juice Card** (`label: String, new_label: String`) - Renames one card. Every other row addresses cards by this name, so renaming one is renaming what the rest of the sheet has to say.
- **Duplicate Juice Card** (`label: String, new_label: String`) - Copies one card and puts the copy straight under it, under a name of its own. Two shakes a frame apart out of one tuned card.
- **Clear Juice Cards** - Empties the list. What a player that is about to be handed a whole beat by Copy Juice Cards From or Load Moment File wants first.
- **Copy Juice Cards From** (`other: Node`) - Takes another player's whole list and makes it this one's - a copy, so retuning either afterwards leaves the other alone. One tuned enemy hit, given to every enemy that spawns.
- **Load Moment File** (`path: String`) - Brings a moment file's beat INTO this player's list, as a copy - so it can be retuned by rows afterwards without ever writing to the file two other objects may be playing.
- **Save Moment File** (`path: String`) - Writes this list out as a moment file, so a beat tuned while the game ran can be shared, shipped or loaded back. Only the four keys a file holds are written, and only for the ten moment words a file can be played by: a card that is switched off, the timing words a list adds, and this node's own three (a property tween, a signal, a nested player) are named in a warning and left out.
- **Set Juice Player Strength** (`value: float`) - Turns this whole player up or down without retuning a single card - the object's own volume knob, on top of the strength the play row asks for.
- **Set Juice Player Cooldown** (`seconds: float`) - The shortest gap between two plays, in seconds. A play asked for sooner is refused, which is how a rapid-fire hit stops stacking its own juice.
- **Set Can Play While Playing** (`answer: String`) - What a second play does while the first is still running: start again from the top, be ignored, or run alongside it.
- **Mute Juice Family** (`category: String, muted: bool`) - Silences a whole family of cards at once - every screen effect, every camera move, every sound - and lets them back with the same row. THE accessibility option: one row per switch on the settings screen, and no card has to be found and unticked. The words for category are the constants CATEGORY_AUDIO, CATEGORY_TRANSFORM, CATEGORY_CAMERA, CATEGORY_SCREEN, CATEGORY_PAUSE, CATEGORY_LOOP, CATEGORY_SIGNAL.
- **Mute Juice Family On Channel** (`channel: String, category: String, muted: bool`) - The same switch, thrown for every Juice Player in a group at once - which is what a settings screen wants, because the option is about the game rather than about one object. The words for category are the constants CATEGORY_AUDIO, CATEGORY_TRANSFORM, CATEGORY_CAMERA, CATEGORY_SCREEN, CATEGORY_PAUSE, CATEGORY_LOOP, CATEGORY_SIGNAL.
- **Scale Juice Amounts** (`category: String, factor: float`) - Multiplies how much every card in a family does - the effect-strength slider on a settings screen, where half is still the same beat and not a shorter one. Leave the family empty to move the whole list.
- **Scale Juice Timing** (`factor: float`) - Stretches or squeezes the whole beat in time: every length, every wait and every gap multiplied by the same number. Half makes a snappier version of a beat nobody has to retune card by card.
- **Shuffle Juice Cards Between** (`first_label: String, last_label: String`) - Reorders the stretch of the list between two cards, both included, at random. The cheapest variety a repeated hit can have: the same juice cards, in a different order every time.
- **Pick One Juice Card Starting With** (`prefix: String`) - Ticks exactly one of the cards whose label starts with what you type and unticks the rest, so shake_a, shake_b and shake_c become one shake chosen fresh each time. Variety out of the list itself, with no branch in the sheet.
- **Jump To Juice Card** (`label: String`) - Moves the head of a RUNNING play to the card you name, so the rest of the beat starts there. What a hit that interrupts its own wind-up wants.
- **Skip Juice Card Once** (`label: String`) - Steps over one card the NEXT time the play reaches it, and then forgets about it. The one-off exception a disable would have to be undone after.
- **Set Loop Count** (`label: String, loops: int`) - How many times a Loop Back card sends the head round. A charge that gets longer the further it is held, without a second list.
- **Hold Here** - Stops the head where it is and leaves it there - a charge held, a beat waiting on the player. Release Hold carries on from the same card, and nothing ticks while it waits.
- **Release Hold** - Lets a held play carry on from the card it stopped on.

#### Expressions
- **Juice Progress** - How far down the list the play has got, 0 at the first card and 1 when the last one is done.
- **Juice Duration** - The longest path through the list in seconds - the same number the head of the Inspector shows, so a row can wait exactly as long as the beat lasts.
- **Juice Card Count** - How many cards this player's list holds, ticked or not - the number the head of the Inspector shows.
- **Juice Card Label At** (`position: int`) - The name of the card at a place in the list, so a settings screen can list a beat without knowing what is in it. The first card is 1; a number past the end answers with nothing.
- **Juice Card Field** (`label: String, field: String`) - What one card says at one of its fields - the amount it does, how long it lasts, the extra word it carries. The read half of Set Juice Card Field, so a slider can be shown at the value the list actually holds. The words for field are the constants FIELD_AMOUNT, FIELD_EFFECT, FIELD_SECONDS, FIELD_DELAY, FIELD_INTERVAL, FIELD_REPEAT, FIELD_CHANCE, FIELD_LOOPS, FIELD_CLOCK, FIELD_MIN_STRENGTH, FIELD_MAX_STRENGTH.
- **Juice Card Progress** (`label: String`) - How far through one card the play is, 0 before it starts and 1 once it is done. Read off the plan rather than off a tick, so asking it costs nothing.
- **Juice Card Duration** (`label: String`) - How long ONE card lasts, its own wait included - beside Juice Duration, which is how long the whole beat lasts.
- **Current Juice Card** - The label of the card the head is on right now, or nothing when no play is running.
- **Loops Left** (`label: String`) - How many times round a Loop Back card still has to go in the play that is running.

### Juice3DBehavior (`res://eventsheet_addons/juice_3d/juice_3d_behavior.gd`)
@ace_tags(camera, juice, 3d) @ace_category("Juice 3D") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Punch Finished**
- **On Ticker Finished** (`ticker_name: String`)
- **On Shake Stopped**
- **On Lean Finished**
- **On Zoom Finished**

#### Conditions
- **Is Shaking**
- **Is Chromatic Shaking** - Whether a chromatic shake is running right now - true from the row that fires it until the duration is up or Stop Chromatic Shake takes it off.

#### Actions
- **Shake** (`strength: float`) - Adds screenshake to the active 3D camera (0 = none, 1 = max). Stacks and decays automatically - fire it on every hit or explosion.
- **Stop Shake** - Cancels any shake immediately (other effects keep running).
- **Recoil** (`vertical_kick: float, horizontal_spread: float`) - Weapon recoil: kicks the view UP by a pitch (degrees) plus a random side spread, then re-centres at the Recoil Recovery rate. Fire on every shot - kicks stack, so sustained fire climbs. Cosmetic (rides on top of mouse look; aim is untouched).
- **Start Head Bob** (`amplitude: float, frequency: float`) - Starts a walking head-bob on the camera: a figure-8 (side sway at half rate, one downward dip per step). Amplitude is metres, frequency is steps per second. Call while your character moves; Stop Head Bob when they halt.
- **Stop Head Bob** - Stops the head bob.
- **Start Jitter** (`position_amount: float, roll_degrees: float`) - Starts a continuous nervous wobble (position in metres + a touch of roll) that runs until Stop Jitter - unlike Shake it never decays. Engines idling, helicopters, low health, fear.
- **Stop Jitter** - Stops the jitter wobble.
- **Lean** (`degrees: float, duration: float`) - Eases the camera roll to an angle (degrees) and HOLDS it - lean into a wall ride, peek a corner, bank with a turn. Lean back to 0 to level out. Emits On Lean Finished.
- **FOV Punch** (`amount: float`) - Kicks the field of view wider (positive, a speed boost / dash) or tighter (negative, an impact) by an amount in degrees, then eases back at the FOV Recovery rate. Fire-and-forget.
- **Zoom FOV To** (`fov: float, duration: float`) - Smoothly changes the camera's base field of view to a value in degrees and keeps it there (an aim-down-sights zoom is FOV 40, back to 75 to unzoom). Emits On Zoom Finished.
- **Use Camera** (`camera_path: NodePath`) - Pin the effects to a specific Camera3D (by path). Leave it unused to auto-target whichever camera is active.
- **Kick Camera Away From Point** (`world_position: Vector3, strength: float`) - Shoves the camera AWAY from a world position (an explosion, a hit source) and re-centres at the Kick Recovery rate - Recoil's directional sibling when you know the cause's location. Cosmetic (additive; aim untouched). Composes with Shake.
- **Start Blinking** (`times_per_second: float`) - Strobes the host's visibility - invulnerability frames, respawn grace, a targeted highlight. Runs until Stop Blinking.
- **Stop Blinking** - Stops the blink and makes the host visible again.
- **Punch Scale** (`strength: float, duration: float`) - Kicks the host's scale up (or down, negative) and springs it back elastically - pickups, flinches, beat pulses. Emits On Punch Finished.
- **Punch Position** (`offset: Vector3, duration: float`) - Kicks the host's position by an offset (metres) and springs it back elastically - knockback reads, impact shoves away from an attacker. Emits On Punch Finished.
- **Pulse Vignette** (`strength: float, color: Color, seconds: float`) - Darkens the screen edges to a color at a strength (0..1), then fades back out - taking damage, a near miss, holding your breath. Composes with Fade Screen Tint for last-stand moments.
- **Chromatic Kick** (`strength: float, seconds: float`) - Splits the screen's color channels for an instant and settles back - the AAA impact frame. Fire with Shake on explosions and heavy hits.
- **Chromatic Shake** (`magnitude: float, duration: float, mode: String, angle_degrees: float`) - Shakes the screen's color channels apart along a direction that moves - the Shake you feel, on the screen instead of the camera. Magnitude is how far they split in pixels, and a reducing shake falls to nothing over the duration while a constant one holds and then stops dead. Leave the angle below zero and the split wanders with the same noise the camera shake uses (so the two read as one hit); give it an angle and the split stays on that line and only breathes. Firing again restarts it. It runs on the game's own time, so any change to Engine.time_scale glides it and a freeze holds it. The words for mode are the constants MODE_REDUCING, MODE_CONSTANT.
- **Stop Chromatic Shake** - Takes the chromatic shake off the screen at once - the way out of a constant one, and the way to end a reducing one early (a hit interrupted by a cutscene). The overlay hides itself unless a vignette, a kick or speed lines are still on it.
- **Set Speed Lines** (`intensity: float`) - Radial anime-style speed streaks at an intensity (0..1) that HOLD until you set 0 - sprints, dashes, adrenaline modes. Pair with FOV Punch for full sprint feel.
- **Play Sound Varied** (`path: String, pitch_jitter: float, volume_jitter_db: float`) - Plays a sound with a random pitch and volume wobble around the base - the #1 trick against repetitive footsteps, hits, and shots. Fire-and-forget (the player frees itself).
- **Play Sound With Intensity** (`path: String, intensity: float`) - Plays a sound scaled by an intensity (0..1): quiet + lower-pitched when light, full + brighter when heavy - drive it, Shake, and Punch Scale from ONE hit-power value so light and heavy hits differ by one number.
- **Count To** (`ticker_name: String, target: float, duration: float`) - Eases a named display value toward a target over a duration - scores and gold ROLL instead of snapping. Read it with the Ticker Value expression; emits On Ticker Finished (with the name) when it lands.
- **Set Ticker** (`ticker_name: String, value: float`) - Sets a named display value INSTANTLY (cancelling any roll) - initialise a score at 0, or snap on a reset.
- **Shake Channel** (`channel: String, magnitude: float, seconds: float`) - Says one shake to a whole CHANNEL: everything listening on it shakes, and nothing else in the game hears a thing. A channel is a GROUP - the same groups the Node dock shows - so a distant collapse reaches the hanging lamps, a hit reaches the HUD, and neither side needs a reference to the other. Each listener decides what it shakes: the camera, itself, or the screen. A 2D listener and a 3D one answer the same broadcast, so one row can shake a level and its interface together.
- **Listen On Channel** (`channel: String, shakes: String`) - Makes this node a LISTENER: whenever that channel is shaken, this node shakes too. The channel is a group, so this row is the group the Node dock shows, joined from the sheet. The second field is what this node shakes, and it is its answer on every channel it listens on - a listener has one way of shaking, and a second row on another channel does not give it a second one.
- **Stop Listening On Channel** (`channel: String`) - Takes this node off a channel: it stops hearing that channel's shakes and settles back to the pose it was found in. Every other channel it listens on is left alone.
- **Shake Position** (`amount: float = 0.1, seconds: float = 0.4, fade_in: bool = false, fade_out: bool = true, curve: Curve = null, x_weight: float = 1.0, y_weight: float = 1.0, z_weight: float = 1.0, jumps_per_second: float = 30.0`) - Shakes ONLY the position of the 3D object this node is on - not the camera, not its rotation or its size - for exactly this long, then puts it back where it was. Jitter, tremble, rumble or wobble a sprite, a door, a button or a crate. Fade in rises from nothing, Fade out dies away, and a Curve you drew can be the shape. Weights let it shake sideways only (Y weight 0, Z weight 0). The amount is in metres. It adds to a Position Shake already running, and Stop Position Shake ends it.
- **Stop Position Shake** - Ends every Position Shake on this node at once and puts the shaken objects back where they were.
- **Set Screen Tint** (`color: Color, strength: float`) - Washes the WHOLE SCREEN with a color at Strength opacity (0..1) over the 3D view - damage red, poison green, night blue. Call again to retune; strength 0 clears.
- **Fade Screen Tint** (`seconds: float`) - Fades the screen tint's strength to zero over the given seconds - the damage-flash pattern: Set Screen Tint red 0.4, then Fade Screen Tint 0.3.
- **Clear Screen Tint** - Removes the screen tint instantly.

#### Expressions
- **Ticker Value** (`ticker_name: String`) - What a ticker currently SHOWS - the eased value Count To is rolling toward its target. Print or draw this instead of the real variable and scores roll instead of snapping.
- **Trauma**
- **Chromatic Shake Magnitude** - How wide the split is right now, in pixels: the magnitude after the falloff, the wander, the no-flashing halving and the player's effect-strength dial - the width the screen is showing, not the width the row asked for. Zero when nothing is shaking. Drive a rumble or a HUD wobble from it and the whole hit reads as one thing.

### LightFlickerBehavior (`res://eventsheet_addons/light_flicker/light_flicker_behavior.gd`)
@ace_tags(lighting, juice, visual) @ace_category("Light Flicker") @ace_expose_all(node) @ace_version(1.0.0)

#### Conditions
- **Is Flickering** - True while the light is actually flickering - false while it waits out a delay, and false once it has been stopped.

#### Actions
- **Start Flickering** (`after_seconds: float = 0.0`) - Starts the flicker, either now or after a delay. The delay is what a row uses when a torch should catch a moment after the thing that lit it.
- **Stop Flickering** (`settle_at: float = 1.0`) - Stops the flicker and leaves the light at one steady brightness - the number the row names, so a torch that goes out settles dark and one that is merely calmed settles lit. A flame that was flickering its reach puts that back to whatever the scene was authored with, rather than leaving the radius of the frame it stopped on.

### LightPulseBehavior (`res://eventsheet_addons/light_pulse/light_pulse_behavior.gd`)
@ace_tags(lighting, juice, visual) @ace_category("Light Pulse") @ace_expose_all(node) @ace_version(1.0.0)

#### Conditions
- **Is Pulsing** - True while the light is actually pulsing - false while it waits out a delay, and false once it has been stopped.

#### Actions
- **Start Pulsing** (`after_seconds: float = 0.0`) - Starts the pulse, either now or after a delay - the delay is what a row uses when a beacon should come up a moment after the thing that switched it on.
- **Stop Pulsing** (`settle_at: float = 1.0`) - Stops the pulse and leaves the light at one steady brightness - the number the row names.

### LOSBehavior (`res://eventsheet_addons/line_of_sight/line_of_sight_behavior.gd`)
@ace_category("Line Of Sight") @ace_expose_all(node) @ace_version(1.0.0)

#### Conditions
- **Has Line Of Sight To** (`point: Vector2`)
- **Has LOS Between** (`from_point: Vector2, to_point: Vector2`)

#### Expressions
- **Nearest Visible In Group** (`group: String`) - The closest group member this node can actually SEE (range + cone + raycast) - scans every candidate and skips occluded ones, so a nearer-but-blocked enemy can't shadow a visible farther one. Returns null if none are visible. The targeting primitive for auto-attack AI.

### LOS3DBehavior (`res://eventsheet_addons/line_of_sight_3d/line_of_sight_3d_behavior.gd`)
@ace_category("Line Of Sight 3D") @ace_expose_all(node) @ace_version(1.0.0)

#### Conditions
- **Has Line Of Sight To** (`point: Vector3`)
- **Has LOS Between** (`from_point: Vector3, to_point: Vector3`)

#### Expressions
- **Nearest Visible In Group** (`group: String`) - The closest group member this node can actually SEE (range + cone + raycast) - scans every candidate and skips occluded ones, so a nearer-but-blocked enemy can't shadow a visible farther one. Returns null if none are visible. The targeting primitive for auto-attack AI.

### LootBoxAddon (`res://eventsheet_addons/loot_table/loot_table_addon.gd`)
@ace_tags(loot, random) @ace_category("Loot") @ace_version(1.0.0)

#### Triggers
- **On Roll Result**
- **On Roll Complete**
- **On Pity Triggered**

#### Conditions
- **Has Table** (`table_id: String`) - Whether a table with this id is registered.
- **Entry Has Tag** (`table_id: String, tag: String`) - Whether any entry in a table carries the given tag.

#### Actions
- **Create Table** (`table_id: String`) - Starts a fresh, empty loot table with this id (replaces any existing one).
- **Add Entry** (`table_id: String, item_id: String, weight: float`) - Adds an item to a table with a relative weight (higher = likelier). Quantity 1, no tags.
- **Add Rare Entry** (`table_id: String, item_id: String, weight: float, quantity: float, tags: String`) - Adds an item with a weight, a quantity, and comma-separated tags (tags drive guarantees + pity).
- **Add Table Reference** (`table_id: String, sub_table_id: String, weight: float`) - Adds an entry that rolls ANOTHER table inline when picked (shared common-loot pools). Depth-limited.
- **Set Guarantee** (`table_id: String, tag: String, minimum: int`) - Guarantees at least `minimum` drops carrying this tag in every multi-roll batch.
- **Set Pity** (`table_id: String, tag: String, threshold: int`) - Hard pity: after `threshold` rolls in a row WITHOUT a tagged drop, the next roll GUARANTEES one (and fires On Pity Triggered).
- **Reset Pity** (`table_id: String, tag: String`) - Zeroes a tag's pity counter for a table.
- **Set Seed** (`seed_value: int`) - Makes rolls repeatable from a fixed seed (same seed = same sequence). Pass 0 to go back to random.
- **Use Advanced Random** (`enabled: bool`) - When on, rolls draw from the shared AdvancedRandom autoload instead of this pack's own generator, so one seed drives your whole game's randomness. When off (the default) it uses its own seed. Needs the Advanced Random pack installed (it safely falls back to the local generator if not).
- **Load From Resource** (`loot_table: Resource`) - Loads a whole table from a Loot Table resource (a .tres you filled in the Inspector) - its name, drops (and any rows an older file kept in entries), and pity - in one step. The data-driven alternative to Create Table plus a string of Add Entry actions.
- **Roll** (`table_id: String`) - Rolls the table once, firing On Roll Result then On Roll Complete.
- **Roll Times** (`table_id: String, count: int`) - Rolls the table `count` times in one batch (guarantees + pity apply across the batch), then shuffles.

#### Expressions
- **Table Count** - How many tables are registered.
- **Entry Count** (`table_id: String`) - How many entries a table has.
- **Pity Count** (`table_id: String, tag: String`) - The current miss streak for a table's tag.
- **Roll Table** - The table that was rolled (inside On Roll Result / Complete).
- **Roll Item** - The item id that dropped (inside On Roll Result).
- **Roll Quantity** - The quantity of the dropped item (inside On Roll Result).
- **Roll Tags** - Comma-separated tags of the dropped item (inside On Roll Result).
- **Roll Index** - The 0-based position of this drop in the batch (inside On Roll Result).
- **Total Rolls** - How many items dropped in the last batch (inside On Roll Complete).
- **Last Seed** - The seed used for the last roll (store it to replay the exact drop).
- **Pity Table** - The table whose pity fired (inside On Pity Triggered).
- **Pity Tag** - The tag whose pity fired (inside On Pity Triggered).
- **Pity Count At Trigger** - The miss streak when pity fired (inside On Pity Triggered).

### MilestonesAddon (`res://eventsheet_addons/milestones/milestones_addon.gd`)
@ace_tags(incremental, idle, achievement) @ace_category("Milestones") @ace_version(1.0.0)

#### Triggers
- **On Milestone Reached**

#### Conditions
- **Is Reached** (`id: String`) - Whether a milestone has been reached.

#### Actions
- **Define Milestone** (`id: String, threshold: float, reward: float`) - Creates (or resets) a milestone: the threshold to cross and the reward it grants once reached.
- **Set Threshold** (`id: String, threshold: float`) - Changes a milestone's threshold (does not un-reach it if already reached).
- **Update Progress** (`id: String, value: float`) - Reports the current value of the tracked number. The first time it reaches the threshold the milestone latches and On Milestone Reached fires (read Last Reached / Reward there).
- **Force Reach** (`id: String`) - Marks a milestone reached immediately (for a load) - fires On Milestone Reached if it was not already reached.
- **Reset** - Un-reaches every milestone and zeroes progress (keeps the definitions).

#### Expressions
- **Progress** (`id: String`) - How close a milestone is, 0 to 1 (for a progress bar).
- **Threshold** (`id: String`) - A milestone's threshold value.
- **Reward** (`id: String`) - A milestone's reward value.
- **Reached Count** - How many milestones have been reached.
- **Milestone Count** - How many milestones are defined.
- **Total Reward** - The sum of the rewards of every reached milestone - fold this into your production multiplier.
- **Last Reached** - The id of the milestone that just latched (read inside On Milestone Reached).
- **Nearest Unreached** - The id of the unreached milestone closest to its threshold (for a "next goal" display); "" if all reached.

### ModsAddon (`res://eventsheet_addons/mods/mods_addon.gd`)
@ace_tags(mods, files, content, modding) @ace_category("Mods") @ace_version(1.0.0)

#### Triggers
- **On Mod Loaded** (`loaded_name: String, loaded_version: String`) - Fires once per mod that loaded, in load order. Mod Name and Mod Version answer about it.
- **On Mod Refused** (`refused_name: String, reason: String`) - Fires once per mod that did NOT load, with the reason in plain words. Mod Name and Mod Reason answer about it.
- **On Mods Changed** - Fires once after anything changes what is loaded or switched on - the moment a mod list should be redrawn.

#### Conditions
- **Mod Is Loaded** (`wanted: String`) - Whether a mod of that name is loaded right now - the check in front of using what it brought.
- **For Each Mod** - Runs this event's actions once per LOADED mod, in load order - the mod list on the options screen, as one row. Read the current one as `mod`, then take `mod.name`, `mod.version`, `mod.author`, `mod.kind` ("folder" or "pack") and `mod.folder` straight off it.

#### Actions
- **Load Mods From** (`folder: String, data_only: bool`) - Loads every mod in a folder, in load order: a subfolder with a manifest in it, or a .pck / .zip pack file. With Data Only on, a mod carrying code is refused and says so through On Mod Refused instead of loading. A mod switched off is skipped in silence, and On Mods Changed fires once at the end.
- **Load Mod** (`path: String, data_only: bool`) - Loads one mod by path - a mod folder or a pack file - with the same two tiers Load Mods From uses. A path with no mod at it is refused with that reason rather than passed over.
- **Unload Mod** (`unloading_name: String`) - Takes a FOLDER mod back out of the loaded list, so the rows that read mod folders stop seeing it. A pack file cannot be unloaded: once Godot has loaded one, its files stay in the running game, so this row refuses with that reason and the way to do it is to switch the mod off and start again.
- **Set Load Order** (`names: String`) - Says which mods load first, as a comma-separated list of names. Everything not named follows in name order, and later mods replace the files earlier ones brought - which is what a load order is for. It also re-lists what is already loaded, so the list an options screen shows and the order the next load uses are the same order.
- **Enable Mod** (`enabling_name: String`) - Switches a mod back on. A mod is on unless it has been switched off, so this is the way back from Disable Mod rather than something every mod needs. The choice is remembered through the Settings autoload when the project has one.
- **Disable Mod** (`disabling_name: String`) - Switches a mod off: it is skipped the next time mods are loaded, and a folder mod drops out of the loaded list at once. A pack file's files are already in the running game and stay until it starts again. The choice is remembered through the Settings autoload when the project has one.

#### Expressions
- **Mod Count** - How many mods are loaded - the number on the options screen's mods line.
- **Mod Name** - The name of the mod the last Mods event was about - the one that just loaded, or the one that was just refused.
- **Mod Version** - The version of the mod the last Mods event was about, as its manifest spells it.
- **Mod Author** - The author of the mod the last Mods event was about - the credit line beside its name.
- **Mod Reason** - Why the last refused mod was refused, in plain words a player can read, and nothing at all when none has been.
- **Mod Folder** (`wanted: String`) - Where a loaded mod's files live, so Resources In Folder, a Skin Vault catalog, a loot table or Data Folder Problems can be pointed straight at it. A pack file has no folder of its own - its files replace the game's by path - so this is empty for one.
- **Mod Folders** (`subfolder: String`) - The same folder inside every loaded folder mod, in load order, skipping the mods that do not have one - hand it "items" and it is every mod's items folder, ready for a loop that loads each one's data assets.
- **Mod Content Problems** (`subfolder: String`) - Every structural problem in the loaded mods' content, one per line, and nothing at all when it is clean: a data asset that will not load, and a file two mods both bring, where the one loaded last wins. It is the Data Folder Problems check over the mod folders, so a broken mod is named rather than crashed on.

### MoveToBehavior (`res://eventsheet_addons/move_to/move_to_behavior.gd`)
@ace_category("Move To") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Arrived**
- **On Path Blocked**

#### Actions
- **Move To Position** (`x: float, y: float`) - Replaces the queue and glides toward the point.
- **Add Waypoint** (`x: float, y: float`) - Appends a stop to the queue (waypoints).
- **Stop Moving** - Clears the queue without firing On Arrived.

### MoveTo3DBehavior (`res://eventsheet_addons/move_to_3d/move_to_3d_behavior.gd`)
@ace_category("Move To 3D") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Arrived (3D)**
- **On Path Blocked (3D)**

#### Actions
- **Move To Position (3D)** (`x: float, y: float, z: float`) - Replaces the queue and glides toward the point.
- **Add Waypoint (3D)** (`x: float, y: float, z: float`) - Appends a stop to the queue.
- **Stop Moving (3D)** - Clears the queue without firing On Arrived.

### MusicAddon (`res://eventsheet_addons/music/music_addon.gd`)
@ace_tags(audio, music, rhythm, beat) @ace_category("Music") @ace_version(1.0.0)

#### Triggers
- **On Beat** (`number: int`) - Fires on every whole beat of the track that is playing, carrying the beat's own number counted from the track's offset. The beat is read from where the stream has actually got to, less the audio device's output latency, so it lands where the player HEARS it rather than where the engine wrote it.
- **On Bar** (`number: int`) - Fires on the first beat of every bar, carrying the bar's number. How many beats a bar holds is the track's own Beats Per Bar, so a waltz bars in three without anything here changing.
- **On Beat Number** (`number: int`) - Fires on every nth beat, where n is the Beat Number Every setting - the phrase rather than the beat, for a change that should land on the eighth or the sixteenth rather than on each one.

#### Conditions
- **Is Playing** - True while a track is playing and not paused.

#### Actions
- **Play** (`track: String, fade: float`) - Plays a track, crossfading down whatever was playing over the fade seconds. A fade of 0 is a cut. The name is looked up as a file in the Music Folder, or given as a full res:// path. A song is played from its beginning the first time it is asked for and from its loop point every time after, so a track with an intro is heard whole once and comes straight back in at the loop.
- **Crossfade To** (`track: String, seconds: float`) - Crossfades to another track over the seconds given - the same machinery as Play, spelled the way a music change reads. It always takes time; Play with a fade of 0 is the cut.
- **Stop** (`fade: float`) - Fades the music out over the seconds given and frees the players. A fade of 0 stops it dead.
- **Pause** - Pauses the music where it is. The director runs while the tree is paused, so a pause menu does NOT silence the song by itself - this is the row that does, and Resume carries on from the same place.
- **Resume** - Carries on from where Pause left off, rather than starting the track again.
- **Stinger** (`path: String, duck_db: float`) - Plays a one-shot over the music - the sting on a discovery, the flourish on a win - and ducks the music underneath it for exactly as long as the sound lasts, then brings it back up.
- **Duck** (`db: float, seconds: float`) - Drops the music by that many decibels over the seconds given, and leaves it there - under a line of dialogue, a radio call, a cutscene. Unduck brings it back.
- **Unduck** (`seconds: float`) - Brings the music back up to full over the seconds given.
- **Set Music Volume** (`level: float`) - Sets the music bus's volume from a 0-to-1 level - the number an options-menu slider gives, with the decibel conversion done for you. It writes the same bus the Options rows do.
- **Fade Layer** (`layer: String, to: float, seconds: float`) - Fades one of the track's layers to a 0-to-1 volume over the seconds given - the drums coming in as the danger rises, the strings dropping out as it passes. The layers are one synchronized stream, so they cannot drift out of time with the song.
- **Set Layers** (`layers: String, seconds: float`) - Says which layers are on, all at once, as a comma-separated list: every layer named fades up, every other layer of the track fades down. It states the whole mix rather than changing one thing, so it is safe to fire on every state change.
- **Switch To Clip** (`clip: String`) - Switches an interactive track to another of its clips by name. The stream's own transition rules decide when the change lands - on the bar, at the end of the clip, through a filler. Needs the track's stream to be an AudioStreamInteractive, which Godot 4.3 and later provide. An interactive stream does not report a playback position, so the beat readings and the beat moments are silent on a track driven this way: a song answers either the clips or the beat, not both.
- **Set Tempo** (`bpm: float, offset: float`) - Sets the tempo the beat is counted at, and how many seconds into the file the first beat lands. A track file carries both already - this is for a song whose file does not, or for a tempo that changes mid-piece.

#### Expressions
- **Current Track** - The name of the track playing now, or nothing when the music is stopped.
- **Position In Bars** - How far into the song the player is, counted in bars - the number a music-driven level reads to know where it is.
- **Beat Number** - Which beat of the song is playing right now, counted from the track's first beat.
- **Seconds To Next Beat** - How long until the next beat lands, in seconds - the wait before a move that should fire on the beat.
- **Beat Phase** - How far through its beat the song is, from 0 on the beat to just under 1 before the next - the number a pulse, a bob or a breathing light rides on.
- **Next Beat At** - The moment the next beat lands, on the same engine clock the Timed Input rows measure a press with - put it in Beat Grade's Beat At slot and a press is graded against the song. It answers 0 while nothing is playing, which is a rhythm lane's cue to place its note by its own lead instead.
- **Layer Volume** (`layer: String`) - How loud one of the track's layers is right now, from 0 to 1.

### NamedScenesPackAddon (`res://eventsheet_addons/named_scenes/named_scenes_addon.gd`)
@ace_tags(scenes, navigation, levels) @ace_category("Scenes") @ace_version(1.0.0)

#### Triggers
- **On Scene Ready** (`scene_name: String`)

#### Conditions
- **Current Scene Is** (`scene_name: String = "hub"`) - Whether the named scene is the one running right now. It answers on the name last announced ready, so it keeps working for a scene you loaded by hand as long as Announce Scene Ready was called.
- **Scene Is Registered** (`scene_name: String = "arena"`) - Whether a name has a scene behind it. Ask before Go To Named Scene when the name comes from data (a level list, a save file) rather than from a row you typed.
- **Named Scene Is Preloaded** (`scene_name: String = "arena"`) - Whether Preload Named Scene has already warmed this scene. Show the Continue button when it has, a spinner while it has not.
- **Has Scene Argument** (`key: String = "door"`) - Whether the scene you are in was handed a value under this key. Lets a level tell "came in by a door" apart from "started here from the menu" without a magic default.

#### Actions
- **Register Scene** (`scene_name: String = "arena", scene_path: String = ""`) - Gives a scene file a short name every row can use instead of its path. Registering the same name again replaces the path, so a boot sheet can safely re-run. Do this once at startup, in a sheet every scene reaches.
- **Register Scenes In Folder** (`folder: String = "res://levels"`) - Registers every .tscn directly inside a folder under its own file name, so res://levels/arena.tscn becomes "arena". The folder IS the level list: add a scene to it and the game knows about it with no row to edit. Sub-folders are left alone.
- **Forget Named Scene** (`scene_name: String = "arena"`) - Removes one name from the registry and drops anything Preload Named Scene had warmed for it. Use it when a level is unlocked or retired at runtime; rows that still name it will warn instead of changing scene.
- **Go To Named Scene** (`scene_name: String = "arena"`) - Changes to the scene registered under this name. Nothing happens (with a warning) if the name was never registered, or if the file behind it can no longer be opened, so neither a typo nor a moved .tscn can leave the game on a black screen. On Scene Ready fires with the name only once the new scene is really the one running.
- **Preload Named Scene** (`scene_name: String = "arena"`) - Loads a registered scene into memory now, without changing to it, so the change is instant when it comes. Warm the next level while the player is reading a hint or watching a door open. Loading it twice does no extra work.
- **Carry Into Next Scene** (`payload: Dictionary = {}`) - Hands a record to the scene you are about to open: a spawn door, a difficulty, who sent you. It belongs to the NEXT scene, so the one you are leaving still reads its own arguments until the change lands.
- **Announce Scene Ready** (`scene_name: String = "arena"`) - Marks a named scene as the one now running: the carried record becomes readable through Scene Argument, Current Scene Is starts answering this name, and On Scene Ready fires with it. Go To Named Scene calls this for you once the new scene exists - call it yourself only when you changed scene some other way.

#### Expressions
- **Scene Argument** (`key: String = "door", fallback: String = ""`) - A value the previous scene carried over, as text - the door you came in by, who sent you. Answers the fallback when nothing was carried under that key.
- **Scene Argument Number** (`key: String = "attempt", fallback: float = 0.0`) - A carried value as a number - an attempt count, a difficulty, a starting score. Answers the fallback when nothing was carried under that key.
- **Path Of Named Scene** (`scene_name: String = "arena"`) - The res:// path registered under a name, or "" when the name is unknown. The escape hatch for an action that still wants a path, e.g. the Scene Flow pack's Fade To Scene.
- **Current Scene Name** - The name of the scene running right now, or "" before the first one was announced. Stabler than a path: save it, show it in a debug corner, key a music track off it.
- **Registered Scene Names** - Every registered name, sorted. A level-select screen builds itself from this instead of from a list somebody has to keep in step.

### NavAgent3D (`res://eventsheet_addons/nav_agent_3d/nav_agent_3d_behavior.gd`)
@ace_tags(movement, 3d, ai, pathfinding) @ace_category("Nav Agent 3D") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Path Found**
- **On Path Failed**
- **On Path Complete**
- **On Waypoint Reached**

#### Conditions
- **Has Path**
- **Target Is Reachable**

#### Actions
- **Find Path To** (`x: float, y: float, z: float, mode: String`) - Routes to a world position across the baked navmesh and starts moving. Mode "reach" fails (On Path Failed) when the spot is off the mesh; "nearest" never fails - the agent goes to the closest point on the mesh instead. Fires On Path Found / On Path Failed. The words for mode are the constants MODE_NEAREST, MODE_REACH.
- **Find Path To Node** (`target: Node, mode: String`) - Routes to another node's position (the player, a beacon) - Find Path To with the position read for you. Re-call on a timer to chase. The words for mode are the constants MODE_NEAREST, MODE_REACH.
- **Stop Pathfinding** - Clears the path and hands the driver sibling back to the player (ai_controlled off).
- **Set Auto Control** (`enabled: bool`) - On (default): drive the sibling controller or the body. Off: paths still compute - read Path Move X/Z and Current Waypoint X/Y/Z and drive anything you like.
- **Set Avoidance** (`enabled: bool`) - Agents steer around each other (RVO avoidance). Applies to the built-in driver; a driver sibling owns its own velocity.
- **Set Move Speed** (`value: float`) - Changes the built-in driver's speed (m/s).
- **Bake Navigation Region** (`region: Node`) - Rebakes a NavigationRegion3D's navmesh from its current child geometry, at runtime - call it on ready (or after the level changes) and every agent sees the walkable world. Slopes come free: the bake's max-angle setting decides what is walkable.

#### Expressions
- **Current Waypoint X**
- **Current Waypoint Y**
- **Current Waypoint Z**
- **Distance To Target**
- **Path Move X**
- **Path Move Z**

### ObjectPoolAddon (`res://eventsheet_addons/object_pool/object_pool_addon.gd`)
@ace_tags(performance, spawning, slow, lag, stutter, hitch, optimize, optimise) @ace_category("Object Pool") @ace_version(1.0.0)

#### Triggers
- **On Spawned**
- **On Despawned**

#### Conditions
- **Has Pool** (`pool_name: String`) - Whether a pool with this name exists.

#### Actions
- **Create Pool** (`pool_name: String, scene_path: String, prewarm: int`) - The easy way: makes a pool that spawns copies of a scene (a .tscn path), optionally pre-making some now so the first spawns never hitch.
- **Create Empty Pool** (`pool_name: String`) - The custom way: makes a pool with no scene of its own. Fill it with Add To Pool (your own nodes), and Spawn hands those back out.
- **Add To Pool** (`pool_name: String, node: Node`) - Puts one of your own existing nodes into a pool as a ready-to-reuse instance (for custom pools). The node is hidden and parked until spawned.
- **Prewarm** (`pool_name: String, count: int`) - Pre-makes more copies for a scene pool (so a burst of spawns stays smooth).
- **Despawn** (`node: Node`) - Hands a spawned node back to its pool to be reused (hides it and stops its processing) instead of freeing it. Fires On Despawned. The handing back lands at the next idle moment rather than on this line, exactly as a destroy does, so the node is still in the world for the rest of the event and the row is safe inside a collision or area callback. Safe to run twice - a node already booked, or already back in its pool, is left alone.
- **Despawn All** (`pool_name: String`) - Hands every active node of a pool back at once (for a level reset). Like Despawn, each handing back lands at the next idle moment.
- **Clear Pool** (`pool_name: String`) - Frees (deletes) every node in a pool and removes the pool. Use it when the pool is truly done.

#### Expressions
- **Spawn** (`pool_name: String`) - Hands out a ready node from a pool (reusing a free one, or making a new copy from the pool's scene) - added to the current scene, shown, and returned so you can position it. Fires On Spawned. Returns nothing if the pool is empty and has no scene.
- **Spawn Safely** (`pool_name: String, at: Variant`) - The same spawn, with the copy joining the world on the next idle moment instead of on this line. Use it inside a collision or area callback: A 2D physics body reparented while the physics server is flushing its queries makes Godot print an error (the move still happens), and this row waits for that to finish so nothing is printed. You get the node back straight away, reset, shown and put where you say, so the rows after it can configure it - it is still parked under the pool for the rest of the event, and under the running scene from the next frame. On Spawned fires at that later moment, with the copy already in the world, so a row under it can read the copy's parent. Outside a callback prefer plain Spawn, whose copy is in the world on the line. Returns nothing if the pool is empty and has no scene.
- **Last Spawned** - The node most recently spawned (handy inside On Spawned).
- **Last Despawned** - The node most recently despawned (handy inside On Despawned).
- **Free Count** (`pool_name: String`) - How many ready (unused) nodes a pool holds.
- **Active Count** (`pool_name: String`) - How many of a pool's nodes are currently spawned and in use.
- **Pool Size** (`pool_name: String`) - A pool's total nodes (free plus active).

### OrbitBehavior (`res://eventsheet_addons/orbit/orbit_behavior.gd`)
@ace_category("Orbit") @ace_expose_all(node) @ace_version(1.0.0)

#### Actions
- **Set Orbit Center** (`x: float, y: float`) - Orbits around the given point from now on.
- **Set Orbit Speed** (`degrees_per_second: float`) - Degrees per second (negative reverses).
- **Set Orbit Radii** (`primary: float, secondary: float`) - Primary/secondary radii (secondary 0 = circle).

### Orbit3DBehavior (`res://eventsheet_addons/orbit_3d/orbit_3d_behavior.gd`)
@ace_category("Orbit 3D") @ace_expose_all(node) @ace_version(1.0.0)

#### Actions
- **Set Orbit 3D Center** (`x: float, y: float, z: float`) - Orbits around the given point from now on.

### OutlineBehavior (`res://eventsheet_addons/outline/outline_behavior.gd`)
@ace_tags(effects, shader, ui, visual) @ace_category("Outline") @ace_expose_all(node) @ace_version(1.0.0)

#### Conditions
- **Is Outlined** - True while a border is being drawn.

#### Actions
- **Outline** (`colour: Color = Color.WHITE, pixels: float = 2.0`) - Draws a border of the given colour and thickness. Thickness is in pixels of the host's own image, so a sprite scaled up in the scene gets a border scaled up with it.
- **No Outline** - Clears the border. The colour is left where it was, so the next Outline with no colour given comes back the same as the last one.
- **Fade Outline** (`pixels: float = 0.0, seconds: float = 0.25`) - Fades the border in or out over a time rather than switching it, for a highlight that breathes instead of blinking.

### PhaseCycleAddon (`res://eventsheet_addons/phase_cycle/phase_cycle_addon.gd`)
@ace_tags(time, day-night, cycle) @ace_category("Phase Cycle") @ace_version(1.0.0)

#### Triggers
- **On Phase Changed** (`previous: String, next: String`)

#### Conditions
- **Phase Is** (`phase_name: String`) - True while the cycle is on the named phase - the branch for "only spawn ghosts at night". Names are matched exactly, so keep the spelling identical to the list you passed Cycle Phases.

#### Actions
- **Cycle Phases** (`phases: String, seconds_each: float`) - Starts (or restarts) the cycle from a comma-separated list of phase names - "day,night" or "spring,summer,autumn,winter" - with each phase lasting seconds_each. Begins on the first name and fires On Phase Changed for it right away, so the systems listening set themselves up correctly on the first frame.
- **Stop Cycle** - Freezes the cycle where it stands. The current phase and its progress keep their values (Phase Is and Phase Progress still read them) - only the clock stops. Call Cycle Phases again to start over.

#### Expressions
- **Current Phase** - The name of the phase the cycle is on right now (nothing at all before Cycle Phases runs) - print it straight into a HUD label.
- **Phase Progress** - How far through the current phase the cycle is, from 0 at its start to 1 at its end. Feed it to a sun dial's rotation, a light's colour blend, or a Progress Of style bar.
- **Phases Count** - How many phases the cycle holds - useful for a "day 3 of 4" readout or for stepping a dial in even slices.

### PhysicsCar (`res://eventsheet_addons/physics_car/physics_car_behavior.gd`)
@ace_tags(vehicle, physics) @ace_category("Physics Car") @ace_version(1.0.0)

#### Triggers
- **On Collided**
- **On Drift Started**
- **On Drift Ended**
- **On Drive Target Reached**

#### Conditions
- **Is Moving** - Whether the car is above a small movement speed.
- **Is Reversing** - Whether the car is moving backwards.
- **Is Drifting** - Whether the slip angle is past the drift threshold.
- **Is Handbrake Active** - Whether the handbrake was requested this physics frame.
- **Is At Max Speed** - Whether the car has hit its forward speed cap.
- **Has Reached Drive Target** - Whether the last Drive Toward Position target has been reached.
- **Has Surface Override** - Whether a terrain grip or resistance multiplier is currently in effect.
- **Is Driving Toward Angle** - Whether the car is in Drive Toward Angle mode.
- **Is Driving Toward Position** - Whether the car is in Drive Toward Position mode.

#### Actions
- **Set Throttle** (`amount: float`) - Sets the throttle from -1 (full reverse) to 1 (full forward). Persists until you change it or call Stop.
- **Set Brake** (`amount: float`) - Sets the brake from 0 (off) to 1 (full). Braking slows the car without reversing it.
- **Set Steer** (`amount: float`) - Sets the steering from -1 (full left) to 1 (full right). Persists until you change it or call Stop.
- **Simulate Control** (`direction: String`) - The keyboard-style control: pass "up" / "down" / "left" / "right" while the key is held, or "stop" to release. Call it every frame the key is down (pair with Stop when no key is down). The words for direction are the constants DIRECTION_UP, DIRECTION_DOWN, DIRECTION_LEFT, DIRECTION_RIGHT, DIRECTION_STOP.
- **Stop** - Clears throttle, brake, and steer, and exits any Drive Toward mode. The car coasts to rest.
- **Enable Handbrake** - Cuts the grip for this one physics frame, so the back end slides. Call it every frame you want the handbrake held.
- **Drive Toward Angle** (`target_angle: float, throttle_amount: float, max_steer: float, tolerance: float`) - Auto-steers toward a heading (degrees) and applies throttle. Call it each frame; the car turns until it faces within the tolerance. Sets the Is Driving Toward Angle mode.
- **Drive Toward Position** (`x: float, y: float, throttle_amount: float, max_steer: float, tolerance: float`) - Auto-steers toward a world position and applies throttle. Call it each frame (for example toward a waypoint). Fires On Drive Target Reached inside the reach distance. Sets the Is Driving Toward Position mode.
- **Teleport** (`x: float, y: float`) - Moves the car to a position and clears its velocity and spin (for respawns and resets).
- **Set Max Speed** (`value: float`) - Changes the top forward speed at runtime (for boosts or speed caps).
- **Set Grip** (`value: float`) - Changes the base sideways grip at runtime (1 = glued, 0 = ice).
- **Set Surface Grip** (`multiplier: float`) - Sets a terrain grip multiplier on top of the base grip (for example 0.2 on ice, 0.45 in mud). 1 = no change.
- **Set Surface Resistance** (`multiplier: float`) - Sets a terrain drag multiplier (above 1 = sticky mud that slows you, below 1 = slick). 1 = no change.
- **Reset Surface** - Restores both terrain multipliers to 1 (call it when the car leaves a terrain zone).
- **Set Reach Distance** (`distance: float`) - Sets how close (pixels) a Drive Toward target must be to fire On Drive Target Reached.

#### Expressions
- **Speed** - Current speed, in pixels per second.
- **Forward Speed** - Speed along the way the car faces (negative when reversing).
- **Lateral Speed** - Sideways slide speed (the part grip fights).
- **Angle Of Motion** - The direction the car is actually moving, in degrees.
- **Slip Angle** - Degrees between where the car points and where it moves.
- **Drift Duration** - Seconds the current drift has lasted (or the final length inside On Drift Ended).
- **Throttle Input** - The current throttle value (-1 to 1).
- **Brake Input** - The current brake value (0 to 1).
- **Steer Input** - The current steer value (-1 to 1).
- **Heading Error** - Signed degrees a Drive Toward action still needs to turn.
- **Drive Target Distance** - Distance to the current Drive Toward Position target (0 if none).
- **Effective Grip** - The final grip after handbrake and terrain multipliers.
- **Surface Grip Multiplier** - The active terrain grip multiplier.
- **Surface Resistance Multiplier** - The active terrain drag multiplier.
- **Collision Force** - Approximate impact speed of the latest collision (inside On Collided).
- **Collision Angle** - Approximate impact direction in degrees (inside On Collided).

### PinBehavior (`res://eventsheet_addons/pin/pin_behavior.gd`)
@ace_tags(movement, attachment) @ace_category("Pin") @ace_version(1.0.0)

#### Conditions
- **Is Pinned** - True while the host is riding another object.
- **Is Taut** - True while a rope or bar pin is stretched out to its full length - the frame a swing starts pulling. Always false in the other modes, which have no length to be stretched to.

#### Actions
- **Pin To** (`target: Node2D`) - Sticks the host to an object, remembering how far apart the two are right now. From this frame on the host rides it. A pin follows at runtime and can let go; a child is structure and is destroyed with its parent - this is the first of those two.
- **Pin To At Offset** (`target: Node2D, offset_x: float, offset_y: float`) - Sticks the host to an object at a chosen distance from it, in pixels, instead of wherever it happens to be standing.
- **Set Pin Offset** (`offset_x: float, offset_y: float`) - Moves the host to a new distance from the object it is riding, in pixels.
- **Pin To Rope** (`target: Node2D, max_length: float`) - Hangs the host off an object on a rope of the given length. Inside that length it moves freely; past it the rope goes taut and pulls it back - a lantern on a stick, a leash, a wrecking ball.
- **Pin To Bar** (`target: Node2D, length: float`) - Holds the host at exactly the given distance from an object, every frame, in whatever direction it already lies - a linked cart, a rigid arm, a carriage coupling.
- **Pin To Softly** (`target: Node2D, speed: float`) - Follows an object with a lag instead of snapping onto it. The speed is how much of the gap is closed each second - low numbers trail a long way behind, which is what makes a camera target or a pet feel alive.
- **Pin To With Spring** (`target: Node2D, stiffness: float, damping: float`) - Follows an object on a spring: it overshoots, wobbles and settles instead of arriving flat. Stiffness is the pull, damping is how fast the wobble dies (0 never settles, 1 never overshoots) - the same pair of numbers the Spring pack's own integrator takes.
- **Pin X Position To** (`target: Node2D`) - Follows an object's column and nothing else: the host keeps its own height. A shadow under a jumper, a rail-mounted turret.
- **Pin Y Position To** (`target: Node2D`) - Follows an object's height and nothing else: the host keeps its own column. A side bar that rides a lift, a depth marker.
- **Pin Size To** (`target: Node2D`) - Copies an object's scale and nothing else, so the host grows and shrinks with it - a shadow that swells as its owner lands, a selection ring around a resizing token.
- **Pin To Point** (`target: Node2D, point_name: String`) - Rides a NAMED child of an object rather than the object itself - a Bone2D, a Marker2D, the hand a weapon hangs off. The gap the two are standing at right now is remembered, exactly as Pin To does.
- **Pin To Path** (`path_node: Node2D`) - Rides a point that travels a curve. Pass a PathFollow2D and the host rides that one; pass a Path2D and the pack makes the follower once and rides it. Set Path Progress then drives the host along the curve.
- **Set Path Progress** (`ratio: float`) - Moves a path pin along its curve, 0 at the start and 1 at the end. Does nothing when the pin is not riding a path.
- **Unpin** - Lets go. The host stays exactly where it was and moves on its own again.
- **Set Pin Mode** (`mode: String`) - Chooses what the host copies from its anchor, and how it travels there. Option labels carry no commas on purpose - the picker splits the list on them, so a comma inside a label would offer half a sentence as a ninth mode nothing answers to.
- **Set Pin Axes** (`axes: String`) - Chooses which axes of the place follow: both of them, the column only, or the height only.

#### Expressions
- **PinOffsetX** - How far the host sits from its anchor along X, in pixels.
- **PinOffsetY** - How far the host sits from its anchor along Y, in pixels.
- **PinDistance** - How far the host currently is from the object it rides, in pixels.
- **PinPathProgress** - How far along its path a path pin has travelled, 0 to 1. Zero when the pin is not riding a path.

### Pin3DBehavior (`res://eventsheet_addons/pin_3d/pin_3d_behavior.gd`)
@ace_tags(movement, attachment, 3d) @ace_category("Pin 3D") @ace_version(1.0.0)

#### Conditions
- **Is Pinned** - True while the host is riding another object.
- **Is Taut** - True while a rope or bar pin is stretched out to its full length - the frame a swing starts pulling. Always false in the other modes, which have no length to be stretched to.

#### Actions
- **Pin To** (`target: Node3D`) - Sticks the host to an object, remembering how far apart the two are right now. From this frame on the host rides it. A pin follows at runtime and can let go; a child is structure and is destroyed with its parent - this is the first of those two.
- **Pin To At Offset** (`target: Node3D, offset_x: float, offset_y: float, offset_z: float`) - Sticks the host to an object at a chosen distance from it, in world units, instead of wherever it happens to be standing.
- **Set Pin Offset** (`offset_x: float, offset_y: float, offset_z: float`) - Moves the host to a new distance from the object it is riding, in world units.
- **Pin To Rope** (`target: Node3D, max_length: float`) - Hangs the host off an object on a rope of the given length. Inside that length it moves freely; past it the rope goes taut and pulls it back - a lantern on a pole, a leash, a wrecking ball.
- **Pin To Bar** (`target: Node3D, length: float`) - Holds the host at exactly the given distance from an object, every frame, in whatever direction it already lies - a linked cart, a rigid arm, a carriage coupling.
- **Pin To Softly** (`target: Node3D, speed: float`) - Follows an object with a lag instead of snapping onto it. The speed is how much of the gap is closed each second - low numbers trail a long way behind, which is what makes a chase camera feel alive.
- **Pin To With Spring** (`target: Node3D, stiffness: float, damping: float`) - Follows an object on a spring: it overshoots, wobbles and settles instead of arriving flat. Stiffness is the pull, damping is how fast the wobble dies (0 never settles, 1 never overshoots) - the same pair of numbers the Spring pack's own integrator takes.
- **Pin X Position To** (`target: Node3D`) - Follows an object along X and nothing else: the host keeps its own height and depth.
- **Pin Y Position To** (`target: Node3D`) - Follows an object's height and nothing else: the host keeps its own place on the floor. A marker that rides a lift, a water line.
- **Pin Z Position To** (`target: Node3D`) - Follows an object along Z and nothing else: the host keeps its own X and height.
- **Pin Size To** (`target: Node3D`) - Copies an object's scale and nothing else, so the host grows and shrinks with it - a shadow decal that swells as its owner lands, a selection ring around a resizing prop.
- **Pin To Point** (`target: Node3D, point_name: String`) - Rides a NAMED child of an object rather than the object itself - usually the BoneAttachment3D a skeleton keeps on a bone, so "pin the sword to the hand" is one name. The gap the two are standing at right now is remembered, exactly as Pin To does.
- **Pin To Path** (`path_node: Node3D`) - Rides a point that travels a curve. Pass a PathFollow3D and the host rides that one; pass a Path3D and the pack makes the follower once and rides it. Set Path Progress then drives the host along the curve.
- **Set Path Progress** (`ratio: float`) - Moves a path pin along its curve, 0 at the start and 1 at the end. Does nothing when the pin is not riding a path.
- **Unpin** - Lets go. The host stays exactly where it was and moves on its own again.
- **Set Pin Mode** (`mode: String`) - Chooses what the host copies from its anchor, and how it travels there. Option labels carry no commas on purpose - the picker splits the list on them, so a comma inside a label would offer half a sentence as a ninth mode nothing answers to.
- **Set Pin Axes** (`axes: String`) - Chooses which axes of the place follow: all of them, or one line of the world only.

#### Expressions
- **PinOffsetX** - How far the host sits from its anchor along X, in world units.
- **PinOffsetY** - How far the host sits from its anchor along Y, in world units.
- **PinOffsetZ** - How far the host sits from its anchor along Z, in world units.
- **PinDistance** - How far the host currently is from the object it rides, in world units.
- **PinPathProgress** - How far along its path a path pin has travelled, 0 to 1. Zero when the pin is not riding a path.

### PlatformInfoAddon (`res://eventsheet_addons/platform_info/platform_info_addon.gd`)
@ace_tags(platform, device, screen, system) @ace_category("Platform Info") @ace_version(1.0.0)

#### Conditions
- **Is On Mobile** - True on Android and iOS builds - the switch-to-touch-controls condition.
- **Is On Desktop** - True on Windows, macOS, and Linux builds.
- **Is On Web** - True in browser (HTML5) exports - hide quit buttons, mind autoplay rules.
- **Has Touchscreen** - True when a touchscreen is available (mobile, or a touch laptop).
- **Is Portrait** - True while the window is taller than it is wide - branch layouts on rotation.
- **Is Debug Build** - True in editor runs and debug exports - gate cheats and dev overlays.
- **Has Feature Tag** (`feature: String`) - True when the build has a feature tag - engine ones ("mobile", "web", "editor") or your own custom export tags ("demo", "steam").

#### Expressions
- **OS Name** - The operating system: "Windows", "macOS", "Linux", "Android", "iOS", "Web".
- **OS Version** - The operating system's version string.
- **Device Model** - The device model name (phones report their model; desktops report "GenericDevice").
- **Locale** - The player's full locale, like "en_US" - default your language picker to it.
- **Locale Language** - Just the language part of the locale, like "en" or "ja".
- **Engine Version** - The Godot version string, like "4.7.stable".
- **Screen Width** - The current screen's width in pixels (the whole display, not the window).
- **Screen Height** - The current screen's height in pixels.
- **Screen DPI** - The screen's pixel density - scale touch buttons by it so they stay finger-sized.
- **Screen Refresh Rate** - The screen's refresh rate in Hz (-1 when unknown) - cap or uncap smoothing with it.
- **Screen Count** - How many displays are connected.
- **Screen Scale** - The display's scale factor (2.0 on hiDPI/Retina screens; 1.0 elsewhere).
- **Safe Area Top** - Pixels shaved off the screen's TOP by notches/status bars - pad your HUD down by it.
- **Safe Area Left** - Pixels shaved off the screen's LEFT edge by cutouts.
- **Safe Area Bottom Inset** - Pixels shaved off the BOTTOM (home indicators): screen height minus the safe area's end.
- **Safe Area Right Inset** - Pixels shaved off the RIGHT edge: screen width minus the safe area's end.
- **GPU Name** - The graphics adapter's name - match against known slow chips to pick a quality preset.
- **GPU Vendor** - The graphics adapter's vendor ("NVIDIA", "AMD", "Intel", "Apple"...).
- **Rendering Method** - Which renderer is live: "forward_plus", "mobile", or "gl_compatibility".
- **CPU Thread Count** - How many CPU threads the machine has - budget background work with it.
- **CPU Name** - The CPU's name string.
- **Physical Memory (MB)** - The machine's physical RAM in megabytes (0 where the OS hides it) - drop texture quality under a threshold.

### PlatformerMovement (`res://eventsheet_addons/platformer_movement/platformer_movement_behavior.gd`)
@ace_tags(movement, platformer) @ace_category("Platformer") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Jumped**
- **On Landed**
- **On Double Jumped**
- **On Wall Jumped**

#### Conditions
- **Is Moving**
- **Is Jumping**
- **Is Falling**
- **Is Wall Sliding**
- **Can Jump**

#### Actions
- **Jump** - Jumps: from the floor or within coyote time, off a wall (if enabled), or a mid-air (double) jump if any remain. If none are available right now, the press is buffered.
- **Jump Released** - Call when the jump button is released - cuts the rise short for variable jump height (hold = higher).
- **Drop Through Platform** - Falls through the jump-through platform the body stands on. Does nothing on solid ground or in the air.
- **Set Gravity Angle** (`angle: float`) - Points gravity in a new direction, in degrees (90 = down, 270 = up, 0 = right) - the whole movement frame rotates with it: floor detection, running, and jumps follow. Flip a level upside down or run on walls with one action.
- **Set Move Speed** (`speed: float`) - Changes the horizontal move speed.
- **Reset Jumps** - Refills the air-jump count (e.g. after grabbing a power-up).

#### Expressions
- **Gravity Angle**
- **Jumps Remaining**
- **Air Time**
- **Facing Direction**

### PlatformerPathfinding (`res://eventsheet_addons/platformer_pathfinding/platformer_pathfinding_behavior.gd`)
@ace_tags(movement, platformer, ai, pathfinding, patrol between objects, hazard from object, portal from objects, regenerate region, elevator stop, moving platform) @ace_category("Platformer Pathfinding") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Portal Taken**
- **On Waypoint Stuck**
- **On Repath**
- **On Hazard Entered**
- **On Path Found**
- **On Path Failed**
- **On Path Complete**
- **On Waypoint Reached**
- **On Nav Graph Built**
- **On Portal Entered** - Fires when the agent reaches a portal's entrance, BEFORE the portal moves it. Call Pause At Portal here to play a door animation first; Current Portal Id names the portal.
- **On Jump Toward Launched** - Fires when Jump Toward actually leaves the ground. Jump Toward Target is the aimed point.
- **On Patrol End Reached** - Fires each time a patrolling agent reaches one end of its platform, before it turns.
- **On Patrol Dwell Started** - Fires when a patrolling agent starts waiting at an end (not fired for a dwell of 0).
- **On Patrol Dwell Finished** - Fires when the wait at a patrol end is over and the agent turns; Patrol Direction already reads the new direction inside it.
- **On Node Side Reached** - Fires when a Find Path To Node Side route arrives beside the node; Reached Side says which.
- **On Nav Graph Cleared** - Fires when Clear Nav Graph drops the graph and the obstacle map.

#### Conditions
- **Is Enabled** - True while the behavior is enabled (Set Enabled, or the Nav Enabled property).
- **Is Patrolling** - True while a Start Patrol patrol is running (walking or dwelling).
- **Is At Ledge** - True while the agent stands on the edge node of its platform.
- **Is At Island** - True while the agent stands on a one-node platform.
- **Is On Same Platform** (`target: Node`) - True when the agent could WALK to the node - no jump or fall needed (slopes and stairs count).
- **Is Position On Same Platform** (`x: float, y: float`) - True when the agent could WALK to a world position - no jump or fall needed.
- **Tile Has State** (`gx: int, gy: int, state: String`) - True when a cell has the given state. slope is any of the four slopes. The words for state are the constants STATE_SOLID, STATE_CLEAR, STATE_JUMP_THRU, STATE_SLOPE_LEFT, STATE_SLOPE_RIGHT, STATE_JUMP_THRU_SLOPE_LEFT, STATE_JUMP_THRU_SLOPE_RIGHT, STATE_SLOPE.
- **Tile Has State At** (`x: float, y: float, state: String`) - True when the cell under a world position has the given state. slope is any of the four slopes. The words for state are the constants STATE_SOLID, STATE_CLEAR, STATE_JUMP_THRU, STATE_SLOPE_LEFT, STATE_SLOPE_RIGHT, STATE_JUMP_THRU_SLOPE_LEFT, STATE_JUMP_THRU_SLOPE_RIGHT, STATE_SLOPE.
- **Graph Node Exists** (`gx: int, gy: int`) - True when a cell is a standable node of the graph.
- **Graph Node Exists At** (`x: float, y: float`) - True when the cell under a world position is a standable node.
- **Is Ledge Node** (`gx: int, gy: int`) - True when a node is the edge of its platform (left, right or both).
- **Is Position Hazardous** (`x: float, y: float`) - True when a world position is inside any hazard.
- **Is At Portal** - True while the agent is held at a portal entrance by Pause At Portal.
- **Is Traversing Portal** - True while a gradual portal is moving the agent.
- **Is Waiting For Crusher** - True while the agent holds still at a safe spot for a crusher to get out of its way.
- **Is Path Pending**
- **Is Building Nav Graph** - True while the nav graph is still being built a few milliseconds per frame (see Build Budget Ms). A route asked for meanwhile waits, and On Nav Graph Built fires when the graph is done.
- **Is In Hazard**
- **Has Path**
- **Path Wants Jump**

#### Actions
- **Build Nav Graph From Tilemap** (`tilemap: Node`) - Scans a TileMapLayer's physics tiles into the navigation graph: standable cells become nodes, adjacent cells (one step up or down - stairs and tile slopes) become WALK links, and jump arcs / fall drops connect the rest, sized to the sibling PlatformerMovement's real jump. One-way tiles become jump-through platforms an agent can drop through. Call once on ready; Regenerate after level edits. Fires On Nav Graph Built.
- **Add Tile Layer To Nav Graph** (`layer: Node`) - Reads one more TileMapLayer into the same nav graph, such as a layer that holds only the platforms, and rebuilds that area. Auto Build already takes every layer the body collides with. The layer needs the first one's tile size and scale, a whole number of tiles away. Adding one twice does nothing; with no graph yet it builds from this layer.
- **Regenerate Nav Graph** - Rebuilds the graph from the same map (after runtime tile edits, Set Tile State or Scan Collision Bodies). A build that is still running starts over, so the graph always matches the map as it stands now.
- **Set Build Budget** (`milliseconds: float`) - How many milliseconds of each physics frame a nav graph build may use. A level too big to build in that time builds a few milliseconds per frame (Is Building Nav Graph is true meanwhile, Build Progress says how far it is, and On Nav Graph Built fires once at the end); a small one is done inside the Build Nav Graph call. 0 builds everything in one call.
- **Set Run Up Jumps** (`enabled: bool`) - On (default): a jump that only lands with a running start is planned, and the agent backs up along the runway behind the takeoff, runs at it and leaps. Off: every jump leaves from a standstill, so only gaps a standing jump clears are crossed. Regenerate Nav Graph afterwards.
- **Find Path To** (`x: float, y: float, mode: String`) - Routes to a world position and starts moving. Mode "reach" fails (On Path Failed) when the spot itself is unreachable; "nearest" never fails on a cut-off spot - it goes as close as it can get. Fires On Path Found / On Path Failed. The words for mode are the constants MODE_NEAREST, MODE_REACH.
- **Find Path To Node** (`target: Node, mode: String`) - Routes to another node's position AND keeps following it: the route auto-refreshes every Repath Interval once the node has moved Repath Threshold pixels (firing On Repath) - one call chases forever. Stop Pathfinding ends the follow. The words for mode are the constants MODE_NEAREST, MODE_REACH.
- **Stop Pathfinding** - Clears the path (and any patrol, Jump Toward or portal in progress) and releases the movement pack back to the keyboard (ai_controlled off).
- **Set Auto Control** (`enabled: bool`) - On (default): the behavior drives the sibling PlatformerMovement. Off: paths still compute - read Path Move Axis / Path Wants Jump / Current Waypoint X/Y and drive anything you like.
- **Set Ledge Restriction** (`enabled: bool`) - Patrol discipline: on, routes may only WALK - no jumps, no portals, and no drops beyond Ledge Leniency, so the agent stays on its platform. Applies from the next Find Path To.
- **Set Ledge Leniency** (`pixels: float`) - With Ledge Restriction on, drops up to this many pixels are still allowed (a patroller may hop down one step but never off the tower).
- **Set Jump Positioning** (`mode: String`) - relaxed (default): leap the moment a jump leg starts. strict: walk onto the exact takeoff spot first - slower but precise on tight arcs. The words for mode are the constants MODE_RELAXED, MODE_STRICT.
- **Set Coyote Time** (`seconds: float`) - Grace window (s) for AI jumps just after running off the takeoff ledge.
- **Set Repath Interval** (`seconds: float`) - While following a node, how often the route may refresh (chase freshness vs cost).
- **Set Repath Threshold** (`pixels: float`) - The route only refreshes when the followed node has moved at least this many pixels.
- **Set Max Paths Per Tick** (`count: int`) - The SHARED budget across every agent: at most this many route computations per physics tick - extras defer a tick (Is Path Pending) instead of spiking the frame. 0 or less means no limit. The difference between 20 chasers working and not.
- **Add Portal** (`from_x: float, from_y: float, to_x: float, to_y: float, bidirectional: bool`) - Links two world positions as an instant PORTAL: an agent whose route uses it walks to the entrance and blinks to the exit (fires On Portal Entered, then On Portal Taken). Bidirectional works both ways. Portals join the graph immediately and survive Regenerate; adding one with the same two ends again keeps one. Add Instant Portal adds a cost and a tag; Add Gradual Portal moves the agent instead of blinking it.
- **Clear Portals** - Removes every registered portal and elevator stop (takes effect on the next Regenerate Nav Graph).
- **Add Hazard** (`x: float, y: float, width: float, height: float, deadly: bool`) - Marks a world-space rectangle as hazardous. Deadly: routes NEVER pass through it (spikes, lava). Not deadly: routes pay Danger Cost Multiplier to cross, so it is taken only when no clean way exists (fire patches, slow mud). Applies to routing instantly - no rebuild - and On Hazard Entered fires if the agent ends up inside one anyway. Last Hazard Id names it for Remove Hazard.
- **Clear Hazards** - Removes every hazard of every kind and forgets the hazard groups (routing sees the change immediately).
- **Add Hazard Group** (`group: String, deadly: bool`) - Treats every node of a group as a hazard shaped like its collision shapes (one tile when it has none), looked at about four times a second: nodes that join are added, nodes that leave the group or are freed are removed, and agents whose way goes through a new one plan again. A node with a hazard added by hand keeps that one. Run it again to change Deadly.
- **Remove Hazard Group** (`group: String`) - Stops treating a group as hazards and removes the hazards it added.
- **Clear Hazards Of Kind** (`kind: String`) - Removes the hazards of one kind: areas (rectangles and circles), marked tiles, hazards from nodes (hazard groups included) or crushers. The words for kind are the constants KIND_AREAS, KIND_TILES, KIND_FROM_NODES, KIND_CRUSHERS.
- **Add Moving Platform** (`platform: Node, from_x: float, from_y: float, to_x: float, to_y: float`) - Registers a moving platform (an AnimatableBody2D you animate) by its two travel endpoints: the graph gains a PLATFORM link between the ledges beside the deck at each end, and an agent routed across it WAITS on the ledge, boards, rides, and walks off at the far side. The deck is measured from the node's collision shapes. A ledge must be level with the deck top (within half a tile) and at most half a tile from its edge, and each stop should last about a second. Survives Regenerate. The pack never moves the platform - your sheet animates it between exactly these endpoints.
- **Remove Moving Platform** (`platform: Node`) - Unregisters one moving platform: its links go at once and agents routed over it plan again. A platform that is not registered does nothing.
- **Clear Moving Platforms** - Unregisters every moving platform (takes effect on the next Regenerate Nav Graph).
- **Set Nav Debug Draw** (`enabled: bool`) - Draws the active path as a line in the world (great while tuning a level).
- **Set Enabled** (`state: bool`) - Off freezes the agent where it stands with its route, graph and settings kept, and ignores route requests; on resumes exactly where it left off.
- **Set Path Strategy** (`strategy: String`) - How routes are picked from now on: balanced, shortest (fewest pixels, long jumps welcome), safest (short hops over long leaps and deep drops), ground_hugging (walks whenever it can), no_falling (never descends by air) or walk_only (never leaves its platform except by portal or moving platform). The route under way is planned again at once (after the jump or ride under way); a patrol keeps its own rules. The words for strategy are the constants STRATEGY_BALANCED, STRATEGY_SHORTEST, STRATEGY_SAFEST, STRATEGY_GROUND_HUGGING, STRATEGY_NO_FALLING, STRATEGY_WALK_ONLY.
- **Set Max Traversal Drop** (`pixels: float`) - Jumps and falls landing more than this many pixels lower are left out of this agent's routes, so it goes down by slopes, portals and short hops instead (fall damage, heavy units). -1 = no limit. The route under way is planned again.
- **Set Drift Repath Distance** (`pixels: float`) - Knocked more than this many pixels off the leg it is walking, the agent re-plans from where it is (fires On Repath), at most once per Repath Interval. 0 = off.
- **Set Movement Limit** (`limit: String, value: float`) - Overrides a movement limit the graph is built from instead of deriving it from the movement sibling: jump height or jump distance (pixels, 0 = derive again) or max fall (pixels, negative = no limit), each with a Regenerate Nav Graph afterwards. Headroom is the open height a body needs, in tiles (1 to 8), and rebuilds the graph by itself. The words for limit are the constants LIMIT_JUMP_HEIGHT, LIMIT_JUMP_DISTANCE, LIMIT_MAX_FALL, LIMIT_HEADROOM.
- **Jump Toward** (`x: float, y: float`) - A full-strength jump straight at a point with no route at all - a lunge, a pounce, a boss leap. Works from the ground (or mid-air when the movement sibling has a jump left). Ends any route or patrol. Fires On Jump Toward Launched as it leaves the ground.
- **Teleport To** (`x: float, y: float`) - Moves the agent to a world position instantly without throwing its route away (the drift re-route skips that tick).
- **Start Patrol** (`dwell: float, edge_distance: float`) - Patrols the platform the agent stands on: walks to one end, waits Dwell seconds, turns, and repeats. The ends are found from the graph (ledges and walls, slopes and stairs included); Edge Distance keeps it that many pixels back from each end. Any route request ends the patrol.
- **Stop Patrol** - Ends the patrol; the agent stands where it is.
- **Find Path To Nearest Ledge** (`direction: String, distance: float`) - Routes to the nearest edge of the agent's platform in a direction, stopping Distance pixels back from it; any takes the nearer ledge on either side. Fails (On Path Failed, reason no_ledge) when the platform has no ledge that way. The words for direction are the constants DIRECTION_LEFT, DIRECTION_RIGHT, DIRECTION_ANY.
- **Find Path To Node Side** (`target: Node, side: String, distance: float`) - Routes to a spot BESIDE a node instead of onto it, Distance pixels between the edges of the two bodies: left, right, or any (the nearer side, falling back to the other when it has no ground). Fires On Node Side Reached on arrival there; Reached Side says which side. The words for side are the constants SIDE_ANY, SIDE_LEFT, SIDE_RIGHT.
- **Set Crowd Arrivals** (`enabled: bool`) - On: agents routing to the same spot each claim a landing node, so later arrivals stand beside it instead of stacking on one pixel.
- **Set Multi Agent Avoidance** (`enabled: bool`) - On: routes pay extra for cells other agents stand on or are about to walk, so a pack fans out over different ways.
- **Set Separation Setting** (`setting: String, value: float`) - Changes an idle separation setting: distance (personal space in pixels, 0 = off), cooldown (seconds of rest after giving up) or give_up_time (seconds of trying before resting). The words for setting are the constants SETTING_DISTANCE, SETTING_COOLDOWN, SETTING_GIVE_UP_TIME.
- **Create Obstacle Map** (`width: int, height: int, cell_size: float`) - Starts an empty map with no TileMapLayer: Width x Height cells of Cell Size pixels from the world origin, every cell clear. Fill it with Set Tile State or Scan Collision Bodies, then Regenerate Nav Graph.
- **Set Tile State** (`gx: int, gy: int, state: String`) - Overrides one cell of the map: solid, clear, jump_thru (a one-way platform), slope_left (rises to the right), slope_right (rises to the left), or jump_thru_slope_left / jump_thru_slope_right (the same slopes, one-way: walked from above, passed from below, dropped through). Overrides survive Regenerate. A graph that is already built follows by itself over the next physics ticks. The words for state are the constants STATE_SOLID, STATE_CLEAR, STATE_JUMP_THRU, STATE_SLOPE_LEFT, STATE_SLOPE_RIGHT, STATE_JUMP_THRU_SLOPE_LEFT, STATE_JUMP_THRU_SLOPE_RIGHT.
- **Set Tile State At** (`x: float, y: float, state: String`) - Set Tile State for the cell under a world position. The words for state are the constants STATE_SOLID, STATE_CLEAR, STATE_JUMP_THRU, STATE_SLOPE_LEFT, STATE_SLOPE_RIGHT, STATE_JUMP_THRU_SLOPE_LEFT, STATE_JUMP_THRU_SLOPE_RIGHT.
- **Scan Collision Bodies** (`root: Node`) - Marks every cell covered by the StaticBody2D shapes under a node as solid (one-way shapes as jump-through) - for levels built from bodies instead of tiles. Needs a grid first (Build Nav Graph From Tilemap or Create Obstacle Map); Regenerate Nav Graph afterwards.
- **Clear Nav Graph** - Drops the graph, the obstacle map and every tile override (portals and hazards stay registered), stops the agent and fires On Nav Graph Cleared.
- **Load Obstacle Map JSON** (`json: String`) - Rebuilds the map and graph from a string Obstacle Map JSON produced - a saved or pre-baked level, no TileMapLayer needed.
- **Log Graph Stats** - Prints the graph's size to the Output panel: nodes, links by kind, portals, hazards, platforms and the jump reach.
- **Set Debug Draw Graph** (`enabled: bool`) - Draws every node and link of the graph in the world, links coloured by kind.
- **Add Circle Hazard** (`x: float, y: float, radius: float, deadly: bool`) - Marks a circle as hazardous - an explosion, a fire burst. Deadly blocks routes; not deadly makes them costly. Last Hazard Id names it.
- **Add Tracked Hazard** (`target: Node, radius: float, deadly: bool`) - A circular hazard that FOLLOWS a node (a patrolling saw, a burning enemy) with no per-frame events, and removes itself when the node is freed. Last Hazard Id names it.
- **Remove Hazard** (`hazard_id: int`) - Removes one hazard by the id Last Hazard Id gave you.
- **Set Hazard Margin** (`pixels: float`) - Surrounds every hazard with a danger buffer this many pixels wide, so routes keep their distance.
- **Add Instant Portal** (`from_x: float, from_y: float, to_x: float, to_y: float, bidirectional: bool, cost: float, tag: String`) - A portal that BLINKS the agent from entrance to exit (a door, a teleporter). Cost 1 is the normal price; raise it to make routes avoid the portal. Tags (comma-separated) group portals for the by-tag actions and expressions. Last Portal Id names it.
- **Add Gradual Portal** (`from_x: float, from_y: float, to_x: float, to_y: float, bidirectional: bool, speed: float, cost: float, tag: String`) - A portal that MOVES the agent from entrance to exit in a straight line at Speed (a ladder, a lift, a zipline), with the movement sibling paused on the way. Cost 1 prices it by its travel time. Last Portal Id names it.
- **Add Elevator Stop** (`group: String, x: float, y: float, speed: float, tag: String`) - Adds a stop to an elevator group: two-way gradual portals to every other stop of the group are created for you. One group name per elevator.
- **Pause At Portal** - Inside On Portal Entered: holds the agent at the entrance so your events can play a door or lift animation first. Then Resume Portal (the portal moves it) or Complete Portal (your events moved it).
- **Resume Portal** - Runs a paused portal's own move: the blink, or the gradual travel.
- **Complete Portal** - Finishes a paused portal WITHOUT its own move (your events already moved the agent), or cuts a gradual portal short where the agent is.
- **Remove Portal** (`portal_id: int`) - Removes one portal by id; its links leave the graph immediately.
- **Remove Portal Near** (`x: float, y: float`) - Removes the portal whose entrance or exit is nearest a world position.
- **Remove Portals By Tag** (`tag: String`) - Removes every portal carrying a tag (an empty tag removes them all).
- **Set Portal Cost** (`portal_id: int, cost: float`) - Changes a portal's price multiplier (higher = routes avoid it).
- **Set Portal Speed** (`portal_id: int, speed: float`) - Changes a gradual portal's travel speed in px/s.
- **Set Portal Tag** (`portal_id: int, tag: String`) - Replaces a portal's tags.
- **Set Portal Ignore Hazards** (`portal_id: int, ignore: bool`) - On: routes use the portal even when a hazard covers it.
- **Set Portal Position** (`portal_id: int, from_x: float, from_y: float, to_x: float, to_y: float`) - Moves a portal's entrance and exit, keeping its id, type, cost, speed and tags - call it on a timer to follow a moving door.
- **Add Hazard From Node** (`target: Node, deadly: bool`) - Turns a node into a hazard shaped like its collision shapes (a rotated shape is covered by its bounding box). It follows the node as it moves and removes itself when the node is freed. Deadly blocks routes; not deadly makes them costly. Last Hazard Id names it.
- **Set Hazards Cover Travel** (`enabled: bool`) - On: a hazard added from a node afterwards covers every place the node moves through - a saw on a rail is dangerous along the whole rail, learned as it moves. Off (default): it covers where the node is now. Set Hazard Travel gives the range by hand instead.
- **Set Hazard Travel** (`target: Node, from_x: float, from_y: float, to_x: float, to_y: float`) - Tells the hazard of a node the range it moves through: the node's position at one end and at the other. The hazard then covers the whole range from the start, with no waiting to learn it. Add Hazard From Node first.
- **Add Crusher From Node** (`target: Node`) - Turns a moving obstacle that cannot be ridden (a press, a thwomp, a sliding wall) into a crusher: everything it sweeps is danger, learned as it moves (Set Hazard Travel gives it by hand), and an agent whose way leads through that area stops at a safe spot and waits until the way is clear. Is Waiting For Crusher says when it waits. Last Hazard Id names it for Remove Hazard.
- **Remove Hazard From Node** (`target: Node`) - Switches a node's hazard off without freeing the node.
- **Set Tile Hazard** (`gx: int, gy: int, level: String`) - Marks one grid cell as hazardous: deadly (routes never cross it), danger (routes pay extra) or clear (removes the mark). Last Hazard Id names it.
- **Start Patrol Between Markers** (`group: String, order: String, dwell: float`) - Patrols a route: visits the marker nodes of a group in scene order and waits at each, pathing between them with walks, jumps, falls, portals and moving platforms. Starts at the nearest marker. Ping pong goes 1, 2, 3, 2, 1; loop goes 1, 2, 3, 1, 2, 3. Any Find Path To call ends the patrol (Set Patrol Setting resume_after brings it back). Patrol Point Index says which marker it heads for.
- **Set Patrol Setting** (`setting: String, value: float`) - Tunes patrolling (both patrol actions): dwell_time (seconds at each end or marker), edge_distance (pixels to turn short of each platform edge), dwell_variation (random seconds added to or taken from each wait), speed (percent of the run speed while a patrol walks; chases and jumps use full speed) or resume_after (seconds a patrol cancelled by Find Path To waits after the route ends before starting again, 0 = never).
- **Set Patrol Option** (`option: String, enabled: bool`) - Turns one of the automatic patrol turns on or off (both start on): turn_at_agents (turn round when another agent stands in the way, so two patrollers meeting head on both turn) or turn_before_danger (turn round before stepping somewhere more hazardous than where it stands). Applies to Start Patrol.
- **Add Portal From Nodes** (`entrance: Node, exit: Node, bidirectional: bool, kind: String, cost: float, speed: float, tag: String`) - Links two nodes as a portal: the entrance and the exit follow their nodes as they move, and the portal removes itself when either node is freed. Kind instant blinks the agent across; gradual moves it at Speed. Last Portal Id names it. The words for kind are the constants KIND_INSTANT, KIND_GRADUAL.
- **Add Elevator Stop From Node** (`group: String, stop: Node, speed: float, tag: String`) - Adds a stop to an elevator group at a node, and follows the node as it moves (a lift car with stops that ride along). Two-way gradual portals to every other stop of the group are created for you.
- **Remove Portal At Node** (`target: Node`) - Removes every portal and elevator stop that has this node at one of its ends.
- **Set Portal Position From Nodes** (`portal_id: int, entrance: Node, exit: Node`) - Points a portal's two ends at nodes (keeping its id, type, cost, speed and tags); they follow the nodes from then on.
- **Regenerate Region** (`x: float, y: float, width: float, height: float`) - Rescans only a rectangle of the map (tiles, scanned bodies, hand-set states) and rebuilds only the links that can reach it, so a door or crumbling floor costs a small update instead of a full rebuild. Agents whose route runs through the area plan it again. Does not fire On Nav Graph Built.
- **Regenerate Region By Node** (`target: Node`) - Regenerate Region over the collision shapes of a node - call it after a door, crate or platform of tiles changed.
- **Learn Moving Platform** (`platform: Node`) - Watches a node move and registers it as a moving platform by itself once it has gone out to one end and turned back - no endpoints to type. Add Moving Platform is the same with the ends given.

#### Expressions
- **Patrol Direction** - -1 walking left, 1 walking right, 0 while dwelling at an end or not patrolling. Handy for flipping the sprite.
- **Reached Side** - Which side Find Path To Node Side arrived on: -1 left, 1 right, 0 none yet.
- **Jump Toward Target** - The point the running Jump Toward is aimed at (zero when none is running).
- **Coyote Timer** - Seconds of coyote grace left after running off a ledge (0 on the ground or once it has run out).
- **Stopping Distance** - Pixels the body needs to stop from its present speed, from the movement pack's deceleration (0 when it stops at once).
- **Estimated Velocity X** - The horizontal speed (px/s) the route is asking for right now - Path Move Axis times the run speed.
- **Path Cost** - The total cost of the active route under the current strategy (0 with no route).
- **Path End** - Where the active route actually ends - in nearest mode this can differ from the asked-for spot.
- **Path Target** - The world position the last route was asked for.
- **Path Goal Cell** - The grid cell the last route ended on (the asked-for spot snapped to walkable ground).
- **Path Fail Reason** - Why the last route failed: no_graph, no_start_node, no_goal_node, no_path, max_nodes_reached, no_ledge, no_target or no_progress (Give Up After). Empty after a success.
- **Path Queue Size** - How many agents are waiting on the shared per-tick route budget right now.
- **Waypoint Position** (`index: int`) - The world position of a waypoint of the active route (zero out of range).
- **Waypoint Cell** (`index: int`) - The grid cell of a waypoint of the active route ((-1, -1) out of range).
- **Waypoint Action** (`index: int`) - How a waypoint is reached: walk, jump, double_jump, coyote_jump, fall, fall_through, portal, portal_gradual or platform (empty out of range).
- **Distance To Waypoint** - Pixels from the agent to its current waypoint (0 with no route).
- **Angle To Waypoint** - Degrees from the agent to its current waypoint (0 with no route).
- **Nearby Agent Count** (`radius: float`) - How many other agents on the same map stand within a radius of this one.
- **Nearest Ledge** (`direction: String`) - The nearest ledge of the agent's platform in a direction, or on either side with any (zero when there is none). The words for direction are the constants DIRECTION_LEFT, DIRECTION_RIGHT, DIRECTION_ANY.
- **Node On Platform** (`group: String, which: String`) - The nearest or furthest node of a group that stands on the agent's own platform (reachable by walking alone), or null - pick a target it can walk to. The words for which are the constants WHICH_NEAREST, WHICH_FURTHEST.
- **Obstacle Map JSON** - The current obstacle map (tiles, scanned bodies and overrides) as a JSON string, to save or ship with a level.
- **Obstacle Map Source** - Where the map comes from: tilemap, custom or none.
- **Tile State** (`gx: int, gy: int`) - A cell's state: solid, clear, jump_thru, slope_left, slope_right, jump_thru_slope_left or jump_thru_slope_right (empty with no map or outside a custom map).
- **World To Grid** (`x: float, y: float`) - The grid cell under a world position.
- **Grid To World** (`gx: int, gy: int`) - The world position of a cell's centre.
- **Grid Size** - The map's size in cells (a tilemap's used area, or a custom map's size).
- **Grid Tile Size** - The map's cell size in pixels (0 with no map). For tiles that are not square this is the height.
- **Ledge Side** (`gx: int, gy: int`) - Which side of a node is a ledge: -1 left, 1 right, 2 both (a one-node island), 0 neither.
- **Graph Node Count** - How many standable nodes the graph has.
- **Graph Node Cell** (`index: int`) - The grid cell of the node at an index ((-1, -1) out of range).
- **Graph Node Position** (`index: int`) - The world position of the node at an index (zero out of range).
- **Graph Node Connection Count** (`gx: int, gy: int`) - How many links leave a node.
- **Graph Node Connection Kind** (`gx: int, gy: int, index: int`) - The kind of one link leaving a node (walk, jump, fall, portal...).
- **Graph Node Connection Cost** (`gx: int, gy: int, index: int`) - The cost of one link leaving a node, under the current strategy.
- **Graph Node Connection Run Up** (`gx: int, gy: int, index: int`) - How many cells of running start one jump link leaving a node needs behind that node (0 for a jump from a standstill and for every other kind of link).
- **Graph Node Connection Target** (`gx: int, gy: int, index: int`) - The world position one link leaving a node lands on.
- **Nearest Graph Node** (`x: float, y: float`) - The world position of the node nearest a point (zero with no graph).
- **Nearest Graph Node Cell** (`x: float, y: float`) - The grid cell of the node nearest a point ((-1, -1) with no graph).
- **Calculated Jump Distance** - The jump distance in pixels the graph is built with (derived or overridden).
- **Calculated Jump Height** - The jump height in pixels the graph is built with (derived or overridden).
- **Hazard At** (`x: float, y: float`) - The hazard level at a world position: 0 clear, 1 danger (or a hazard's margin), 2 deadly.
- **Hazard Count** - How many hazards are registered (every kind).
- **Tracked Hazard Count** - How many node-following hazards are registered.
- **Last Hazard Id** - The id of the most recently added hazard, for Remove Hazard (0 before any).
- **Current Portal Id** - The portal being (or last) taken - read it inside On Portal Entered / On Portal Taken (-1 before any).
- **Last Portal Id** - The id of the most recently added portal (-1 before any).
- **Portal Count** - How many portals are registered.
- **Nearest Portal Id** (`x: float, y: float, tag: String`) - The portal whose entrance is nearest a point, optionally only those carrying a tag (-1 when none).
- **Furthest Portal Id** (`x: float, y: float, tag: String`) - The portal whose entrance is furthest from a point, optionally only those carrying a tag (-1 when none).
- **Portal Count By Tag** (`tag: String`) - How many portals carry a tag.
- **Portal Id By Tag** (`tag: String, index: int`) - The id of the index-th portal carrying a tag (-1 out of range).
- **Portal Tag** (`portal_id: int`) - A portal's tags (empty when it has none or does not exist).
- **Portal Type** (`portal_id: int`) - instant or gradual (empty when the portal does not exist).
- **Portal Exit** - Where the current portal lets the agent out.
- **Portal Progress** - 0 to 1 along a gradual portal while it moves the agent (0 otherwise).
- **Crusher Count** - How many crushers are registered.
- **Hazard Area** (`hazard_id: int`) - The area a hazard covers, the whole range it moves through included (an empty rectangle for an id that does not exist).
- **Patrol Point Index** - Which marker a Start Patrol Between Markers patrol heads for, from 0 (-1 when no marker patrol runs). Inside On Patrol Dwell Finished it already reads the NEXT marker.
- **Run Speed** - The run speed in px/s the graph is sized from (the movement sibling's, or the fallback driver's).
- **Jump Speed** - The upward launch speed in px/s the graph is sized from (the movement sibling's jump, or the fallback driver's).
- **Grid Origin** - The top-left corner of the map in world pixels.
- **Build Progress** - How much of the running graph build is done, from 0 to 1 (1 when no build is running).
- **Path Move Axis**
- **Waypoint Count**
- **Current Waypoint Index**
- **Current Waypoint X**
- **Current Waypoint Y**
- **Current Path Action**

### PostKitBehavior (`res://eventsheet_addons/post_kit/post_kit_behavior.gd`)
@ace_tags(camera, effects, shader, 3d, visual) @ace_category("Post Kit") @ace_version(1.0.0)

#### Conditions
- **Has Post Effect** (`called: String = "vignette"`) - Whether an effect by that name is on the stack at all, on or off. The gate for a row that should only add one once.
- **Is Outlined** (`node: Node3D`) - Whether a node is one of the ones being drawn through walls right now.
- **Is Hidden From View** (`node: Node3D`) - Whether something solid is standing between the camera and a node - the question an outline row is usually the answer to, asked on its own so a sheet can decide instead of always drawing. It is one ray from the camera to the node's own origin, so a body whose middle is visible past the corner of a wall reads as seen. That is a cheap question with an honest answer, not a visibility test.

#### Actions
- **Add Post Effect** (`effect: String = "vignette", called: String = "", strength: float = 0.6`) - Adds one effect to the end of the camera's post stack and turns it on. The five words are vignette, desaturate, pixelate, tint and fade - the same words the 2D post stack uses, so a row reads alike on either. Leave the name empty and the entry is called after its effect, which is what one of each wants. FORWARD+ ONLY. Mobile and Compatibility have no compositor, so this row does nothing at all there; Screen FX does the same looks on any renderer.
- **Remove Post Effect** (`called: String = "vignette"`) - Takes one effect off the stack, so it stops costing anything at all.
- **Enable Post Effect** (`called: String = "vignette"`) - Turns one effect back on without forgetting how far up it was.
- **Disable Post Effect** (`called: String = "vignette"`) - Turns one effect off and leaves it in the stack, so a later Enable Post Effect brings back the same strength rather than a fresh guess at it.
- **Set Post Strength** (`called: String = "vignette", strength: float = 1.0`) - Sets how far one effect goes, straight away.
- **Set Post Dial** (`called: String = "vignette", dial: String = "tint", value: Variant = 0.5`) - Sets ONE OF AN EFFECT'S OWN DIALS - the tint's colour, the vignette's softness, the pixelate's block size. Strength is how far the effect goes; this is what the effect is, and it is the row that sits one dropdown deeper than the quick form. The same words the screen's own stack uses, so a project that moves renderer keeps its sheet. FORWARD+ ONLY. Nothing happens on Mobile or Compatibility.
- **Fade Post Strength** (`called: String = "vignette", to: float = 1.0, seconds: float = 0.5`) - Walks one effect's strength to a value over a number of seconds - the slow drain of colour as the health goes, the vignette closing in.
- **Pulse Post Effect** (`effect: String = "vignette", strength: float = 0.6, seconds: float = 0.35`) - Flashes one effect up and lets it fall back - the whole sentence a hit, a pickup or a near miss wants, in one row and with nothing to tune. An effect that was not on the stack is borrowed for the moment and taken off again at the end. However many pulses overlap, it falls back to what was there before the first, or to what a row has set since. FORWARD+ ONLY. Nothing happens on Mobile or Compatibility; Screen FX pulses the same words on any renderer.
- **Outline Group Through Walls** (`group: String = "enemies", colour: Color = Color.YELLOW, width: float = 2.0, seconds: float = 0.0`) - Draws an outline around every node in a group, THROUGH whatever is standing in front of them - the enemies behind the wall, the objective across the level, the teammate in the smoke. The row switches the mask layer on for those nodes' meshes and a second camera that can see that layer and nothing else draws them into a mask, which is edge-detected over the finished frame. So the outline is one extra pass over the marked meshes, and nothing at all when nothing is marked. Ask for seconds and it takes itself off again; ask for 0 and Stop Outlining ends it. FORWARD+ ONLY. Nothing happens on Mobile or Compatibility.
- **Silhouette Node Through Walls** (`node: Node3D, colour: Color = Color.YELLOW, seconds: float = 0.0`) - Fills one node in a flat colour, through whatever is in front of it - where the thing is, rather than what shape it is. The same mask as the outline, drawn solid.
- **Stop Outlining** - Ends every outline and silhouette at once: the mask layer goes back off the meshes that were marked, the entry leaves the stack, and the mask rig is freed, so nothing is left running.

#### Expressions
- **Post Dial** (`called: String = "vignette", dial: String = "tint"`) - What one of an effect's own dials currently holds - the other half of Set Post Dial, for a row that nudges a value rather than naming one. Nothing at all for an entry or a dial that is not there.
- **Post Strength** (`called: String = "vignette"`) - How far one effect has been ASKED to go, 0 to 1 - the strength the rows set, before the effect-strength setting and the no-flashing ceiling are applied on the way to the CompositorEffect. That is the number a sheet's own arithmetic means: Set Post Strength to Post Strength + 0.1 walks up in tenths whatever a player's accessibility dials are doing, where reading the dialled value back would fold those dials in again on every round trip and the effect would sink towards nothing. 0 for one that is not there.

### PrestigeAddon (`res://eventsheet_addons/prestige/prestige_addon.gd`)
@ace_tags(incremental, idle, prestige) @ace_category("Prestige") @ace_version(1.0.0)

#### Triggers
- **On Prestige**

#### Conditions
- **Can Prestige** - Whether prestiging now would bank at least one point.

#### Actions
- **Configure** (`requirement: float, exponent: float, bonus_per_point: float`) - Sets the requirement (run earnings before you gain a point), the exponent (curve; 0.5 = square-root, the usual), and the bonus each banked point adds to Prestige Multiplier.
- **Track Earned** (`amount: float`) - Records earnings toward prestige - call it wherever the player earns the prestige currency. Feeds both the run total (drives the gain) and the all-time Total Earned.
- **Do Prestige** - Banks the current Prestige Gain, raises the prestige level, and clears the run total. Does nothing if the gain is 0. Reset your currencies and generators in the same event, reading Prestige Gain first.
- **Set Points** (`points: float`) - Forces banked prestige points to a value (for a load or a cheat menu).
- **Hard Reset** - Wipes EVERYTHING - points, level, run and all-time earnings. A full new-game, not a prestige.

#### Expressions
- **Prestige Gain** - How many prestige points the current run would bank right now.
- **Prestige Points** - Banked prestige currency.
- **Prestige Level** - How many times the player has prestiged.
- **Prestige Multiplier** - The permanent production multiplier from banked points: 1 + points * bonus.
- **Run Earned** - Earnings this run (resets on Do Prestige).
- **Total Earned** - All-time earnings (never resets).
- **Last Gain** - Points banked by the most recent Do Prestige (read inside On Prestige).
- **Requirement** - The run earnings needed before the first point.
- **Earned For Next Point** - The run earnings needed to reach the next prestige point.
- **Progress To Next** - How close this run is to the next point, 0 to 1 (for a progress bar).

### PricedTableBehavior (`res://eventsheet_addons/priced_table/priced_table_behavior.gd`)
@ace_tags(shop, economy, purchase, unlock) @ace_category("Priced Tables") @ace_version(1.0.0)

#### Triggers
- **On Purchased** (`entry_id: String, price: float`)
- **On Purchase Refused** (`entry_id: String, reason: String`)

#### Conditions
- **Can Afford Entry** (`entry_id: String`) - True when the wallet covers this entry's price right now - the condition that greys out a shop button before the player clicks it. Reads through the same seam the purchase uses, so it can never disagree with Buy Entry.
- **Entry In Stock** (`entry_id: String`) - True while the entry has something left to sell. An unlimited entry (-1) is always in stock; an unknown id never is.
- **Entry Is Unlocked** (`entry_id: String`) - True when the entry is open for business - the gate behind a tier, a prerequisite or a story beat.
- **Has Entry** (`entry_id: String`) - Whether the table holds an entry with this id at all - the guard that tells a typo apart from a sold-out row.
- **Table Is Sold Out** - True when nothing in the table can be bought any more: every entry is either at 0 stock or locked. An empty table counts as sold out.

#### Actions
- **Load Price Table** (`table: Resource`) - Stocks this table from a PriceTableResource (.tres) - every entry with its price, currency, stock, locked flag and requirement note - in one step instead of a wall of Add Entry actions. Entries that share an id with one already stocked are REPLACED (so loading a second table re-prices rather than duplicating); ids it has never seen are appended.
- **Add Entry** (`entry_id: String, label: String, price: float, currency: String, stock: int`) - Adds (or replaces) one entry from a sheet, for a table built at runtime - a shop whose stock is rolled per visit, a skill tree grown as the player levels. A stock of -1 is unlimited; the entry starts unlocked with no requirement note (set those with Set Entry Unlocked and the resource's requires column).
- **Clear Table** - Empties the table - every entry, price and stock count. Use it before loading a different table when you do NOT want the two merged by id.
- **Buy Entry** (`entry_id: String`) - The whole purchase in one row: refuses (firing On Purchase Refused with a reason) when the id is unknown, the entry is locked, its stock is 0, or the wallet cannot cover the price; otherwise it takes the price through whatever wallet answers, counts the stock down by one, and fires On Purchased with the id and what was paid. Hand over the goods in On Purchased - the pack never guesses what an entry means.
- **Restock Entry** (`entry_id: String, amount: int`) - Adds to one entry's remaining stock (a delivery, a daily refill). An unlimited entry (-1) is left alone, and stock never falls below 0.
- **Restock All** - Puts every entry back to the stock its table shipped with - the one row behind "the shop restocks each morning". Prices, locks and requirement notes are untouched.
- **Set Stock** (`entry_id: String, stock: int`) - Forces one entry's remaining stock to an exact number. -1 makes it unlimited, 0 sells it out.
- **Set Price** (`entry_id: String, price: float`) - Re-prices one entry while the game runs - a sale, a haggle, a reputation discount. Negative prices are clamped to 0 (a free entry still goes through the whole purchase, so its trigger still fires).
- **Set Entry Unlocked** (`entry_id: String, unlocked: bool`) - Opens (or closes) one entry. A locked entry still shows in the table - Entry Is Unlocked greys it out in your UI, and buying it is refused with the reason "locked" - which is how a tier gate, a skill-tree prerequisite or a story unlock is expressed without deleting the row.
- **Use Wallet Node** (`node: Node`) - Points this table at ONE wallet node, tried before anything else - the direct way when the purse is already in hand (the player's own wallet node, a shared bank, a per-faction till). The contract is two functions, balance(currency) and spend(currency, amount); a node missing either is ignored, so a wrong drag can never silently swallow the money. Pass nothing to go back to searching the wallet group and then the CurrencyLedger autoload.
- **Set Local Wallet** (`amount: float`) - Sets the fallback purse - the number this table spends from when no wallet node and no CurrencyLedger autoload answer. It is deliberately the ONLY money action here: as soon as your game has a real economy, install one and this number stops being consulted.

#### Expressions
- **Price Of** (`entry_id: String`) - What one entry costs (-1 when the table has no such id, so a missing price never reads as free).
- **Stock Of** (`entry_id: String`) - How many of one entry are left: -1 for unlimited, 0 for sold out (which is also what an unknown id reads).
- **Currency Of** (`entry_id: String`) - The currency id one entry is priced in - pass it to your wallet's own expressions to show the right icon.
- **Label Of** (`entry_id: String`) - The player-facing name of one entry ("Iron Sword"), for the shop row's text.
- **Requirement Of** (`entry_id: String`) - The plain-language requirement note written on one entry ("needs the guild badge"), for the tooltip on a locked row. The pack never interprets it - YOUR game decides when to call Set Entry Unlocked.
- **Entry Count** - How many entries the table holds - the row count for a shop list.
- **Entry Id At** (`index: int`) - The entry id at a position, in table order ("" out of range) - walk 0..Entry Count to build the shop UI.
- **Table Name** - The readable name written on the loaded table resource ("Blacksmith") - the shop window's title.
- **Wallet Balance** (`currency: String`) - What the buyer can spend of one currency, read through the same seam a purchase uses: the node given to Use Wallet Node, else a wallet node in the wallet group, else the CurrencyLedger autoload, else this table's Local Wallet number (which is currency-blind).
- **Last Purchased Id** - The entry bought most recently ("" before the first one) - readable long after On Purchased, for a receipt line.
- **Last Price Paid** - What the last purchase actually cost - the number to show in "-25 gold" feedback.
- **Last Currency Paid** - The currency the last purchase was paid in.
- **Refused Entry Id** - The entry of the most recent refusal ("" if none yet).
- **Refused Reason** - Why the most recent purchase was refused, as plain words you can show: "unknown entry", "locked", "out of stock" or "too expensive".

### ProcRoomAddon (`res://eventsheet_addons/proc_room/proc_room_addon.gd`)
@ace_tags(procedural, roguelite) @ace_category("ProcRoom") @ace_version(1.0.0)

#### Triggers
- **On Graph Generated**
- **On Room Entered**
- **On Traversal Blocked**

#### Conditions
- **Is Graph Ready** - Whether a map has been generated.
- **Is Room Visited** (`room_id: String`) - Whether a room has been entered.
- **Is Room Available** (`room_id: String`) - Whether a room can be entered right now (connected forward from current and unlocked).
- **Is Room Locked** (`room_id: String`) - Whether a room is locked.
- **Is Room Connected** (`from_id: String, to_id: String`) - Whether room A connects forward to room B.

#### Actions
- **Register Room Type** (`type_id: String, weight: float, min_depth: int, max_depth: int, max_per_depth: int`) - Registers a room type that Generate may place: a weight (higher = commoner), the depth range it may appear in (max_depth -1 = anywhere), and a per-depth cap (-1 = no cap).
- **Set Start Type** (`type_id: String`) - The type name given to the single depth-0 room (default "start").
- **Set Boss Type** (`type_id: String`) - The type name given to the single final-depth room (default "boss").
- **Use Advanced Random** (`enabled: bool`) - When on, ProcRoom draws its randomness from the shared AdvancedRandom autoload, so one seed can drive every procedural system at once. When off (the default) it uses its own seeded generator. Set the AdvancedRandom seed before Generate for reproducible maps. Needs the Advanced Random pack installed (it safely falls back to the local generator if not).
- **Generate** (`seed_text: String, depths: int, max_rooms_per_depth: int`) - Builds a reproducible tiered map from a seed: `depths` tiers (start at 0, boss at the last), up to `max_rooms_per_depth` rooms per interior tier. Same seed = same map. Fires On Graph Generated.
- **Regenerate** - Rebuilds the map from the SAME seed + settings as the last Generate (a fresh run of the same layout).
- **Enter Room** (`room_id: String`) - Moves to a room if it's connected forward from the current room and not locked; otherwise fires On Traversal Blocked (read Block Reason). On success marks it visited + fires On Room Entered.
- **Force Enter Room** (`room_id: String`) - Moves to any room ignoring connection + lock checks (for teleports / debug). Fires On Room Entered.
- **Lock Room** (`room_id: String`) - Locks a room so Enter Room is blocked until unlocked (a key door).
- **Unlock Room** (`room_id: String`) - Unlocks a locked room.
- **Reveal Room** (`room_id: String`) - Marks a room as revealed (for fog-of-war maps).
- **Reset Traversal** - Clears visited/revealed/locked and returns to the start room, keeping the same map (a fresh run of the same layout).

#### Expressions
- **Graph Seed** - The seed of the current map.
- **Total Rooms** - How many rooms the map has.
- **Total Depths** - How many depth tiers the map has.
- **Current Room** - The room the player is in ("" before entry).
- **Current Room Type** - The type of the current room.
- **Current Depth** - The depth tier of the current room.
- **Previous Room** - The room entered just before the current one.
- **Room Type** (`room_id: String`) - A room's type ("" if unknown).
- **Room Depth** (`room_id: String`) - A room's depth tier (-1 if unknown).
- **Rooms At Depth** (`depth: int`) - How many rooms are at a depth tier.
- **Room At Depth** (`depth: int, index: int`) - The room id at a depth + index ("" out of range).
- **Connections From** (`room_id: String`) - How many rooms a room connects forward to.
- **Connection From** (`room_id: String, index: int`) - The Nth room a room connects forward to ("" out of range).
- **Visited Count** - How many rooms have been visited.
- **Entered Id** - The room just entered (inside On Room Entered).
- **Entered Type** - The type of the room just entered (inside On Room Entered).
- **Blocked Id** - The room that couldn't be entered (inside On Traversal Blocked).
- **Block Reason** - Why entry was blocked - "locked" or "unreachable" (inside On Traversal Blocked).

### PromptsAddon (`res://eventsheet_addons/prompts/prompts_addon.gd`)
@ace_tags(input, qte, rhythm, prompt, glyph) @ace_category("Prompts") @ace_version(1.0.0)

#### Triggers
- **On Prompt Hit** (`action: String, grade: String`) - Fires when the player answers a prompt in time, carrying the control it was asking for and how well it was answered - "perfect" or "good", the same two words the Timed Input module's Window Grade and Beat Grade already speak, so one hit reaction serves a window, a beat and a prompt.
- **On Prompt Missed** (`action: String`) - Fires when a prompt runs out with nothing pressed, or when a note goes past its beat unanswered, carrying the control that was missed. The punish, the failed grab, the dropped note.
- **On Sequence Finished** (`completed: bool`) - Fires once a sequence ends, carrying whether it was completed: true when every prompt in it was answered, false on the first miss or a cancel. One trigger for both endings, because a cutscene branches on the same question either way.

#### Conditions
- **Prompt Is Open** - True while the player is being asked for something and has not answered or run out yet.
- **Grade Is** (`grade: String`) - True when the last prompt to end ended this way - "perfect", "good" or "miss". The same three words a note is graded in, so one branch serves both.

#### Actions
- **Prompt** (`action: String, seconds: float, at: Node`) - Asks the player for a control, for the seconds given, drawn over a node. The glyph is the one for the device in their hands. Answering fires On Prompt Hit with a grade; the seconds running out fires On Prompt Missed.
- **Hold Prompt** (`action: String, hold: float, seconds: float, at: Node`) - Asks the player to HOLD a control down for a while, within the seconds given - the winch, the door being forced, the finisher pressed and kept pressed. Letting go resets the hold, because a hold that survived being let go is not a hold.
- **Mash Prompt** (`action: String, presses: int, seconds: float, at: Node`) - Asks the player for a number of presses within the seconds given - breaking free of a grab, cranking a handle, shaking off a swarm. It is the shipped mash rows with a prompt over the top.
- **Sequence** (`actions: String, seconds: float, at: Node`) - Asks for several controls one after another, as a comma-separated list, each with the same seconds to answer. On Sequence Finished fires once at the end carrying whether every one of them landed; the first miss ends it.
- **Cancel Prompt** - Takes whatever is being asked off the screen with no grade and no miss - the cutscene was skipped, the enemy died first, the player walked away. A sequence cancelled this way finishes uncompleted.
- **Prompt On Beat** (`action: String, lane: Node`) - Sends a note down a lane to land on the song's next beat, where pressing the control grades it. With a Music director in the project the moment is the song's own next beat; without one it is the Lead Seconds from now, so a lane works on its own too.
- **Force Device** (`device_name: String`) - Shows every glyph for one device from now on, whatever the player last touched - the options screen showing a layout on purpose, the tutorial card printed for a console. "auto" hands it back to the last input event. The words for device_name are the constants DEVICE_NAME_AUTO, DEVICE_NAME_KEYBOARD, DEVICE_NAME_PAD, DEVICE_NAME_XBOX, DEVICE_NAME_PLAYSTATION, DEVICE_NAME_NINTENDO.

#### Expressions
- **Last Grade** - How the last prompt ended, as a word: "perfect", "good" or "miss". Empty until the first one ends.
- **Prompt Time Left** - Seconds left before the open prompt runs out, and 0 when nothing is open - the fill of a bar drawn somewhere other than on the prompt itself.
- **Sequence Progress** - How far through a sequence the player is, from 0 to 1 - the number a progress bar over a cutscene reads.
- **Glyph For** (`action: String`) - The picture that stands for a control on the device in the player's hands, straight from your glyph sheet. Put it in a texture anywhere - a HUD hint, a tutorial card, a rebinding screen - and the whole game follows the pad the player picked up.
- **Device** - Which device the glyphs are being drawn for right now: "keyboard", "pad", or one of the three console layouts. It follows the last input event unless Force Device has fixed it.

### QuestPackAddon (`res://eventsheet_addons/quest/quest_addon.gd`)
@ace_tags(quest, objective, progression) @ace_category("Quest") @ace_version(1.0.0)

#### Triggers
- **On Quest Started** (`quest_id: String`)
- **On Objective Completed** (`quest_id: String, objective: String`)
- **On Quest Completed** (`quest_id: String`)

#### Conditions
- **Quest Is Active** (`quest_id: String`) - Whether this quest is being tracked right now (started, not yet completed or abandoned).
- **Quest Is Completed** (`quest_id: String`) - Whether this quest has been finished (every objective filled).
- **Objective Is Done** (`quest_id: String, objective: String`) - Whether one objective of an active quest has reached its needed count.

#### Actions
- **Start Quest** (`quest: Resource`) - Begins a quest from a Quest resource (a .tres you filled in the Inspector): every objective starts at 0 and On Quest Started fires. Starting a quest again resets its progress.
- **Register Quest** (`quest: Resource`) - Teaches the tracker a quest WITHOUT starting it, so another quest can chain into it through its Next Quest field (and so Quest Title / Quest Reward Note can read it). Register the later quests of a questline once at startup.
- **Advance Objective** (`quest_id: String, objective: String, amount: int`) - Counts progress on one objective of an active quest. Progress stops at the needed count, so an extra call can never double-fire: On Objective Completed fires the moment it fills, and once every objective is full the quest completes (On Quest Completed) and its Next Quest starts automatically.
- **Abandon Quest** (`quest_id: String`) - Drops an active quest and forgets its progress. It does NOT count as completed, and no trigger fires - start it again to try over.
- **Reset All Quests** - Clears every active quest and the completed list (e.g. on New Game). Registered quest definitions are kept, so a chain still works.
- **Save Quests** - Writes the active quests and the completed list into user://remembered.cfg (the same file a variable's Save choice uses) under a "Quests" section. Call it when the player saves or the level ends.
- **Load Quests** - Reads the active quests and the completed list back out of user://remembered.cfg (the store a variable's Save choice uses), replacing whatever is tracked now. Nothing happens if there is no save yet. Register your quest resources first if you want chains to keep working.

#### Expressions
- **Objective Text** (`quest_id: String, objective: String`) - An objective's progress as readable text, e.g. "3/5" - drop it straight into a quest-log label. "" if the quest is not active or has no such objective.
- **Objective Progress** (`quest_id: String, objective: String`) - An objective's progress as 0-1 - feed it straight to a progress bar's Progress Of. 0 if the quest is not active or has no such objective.
- **Active Quest Count** - How many quests are being tracked right now.
- **Completed Quest Count** - How many quests have been finished.
- **Quest Title** (`quest_id: String`) - The player-facing title of a started or registered quest ("" if the tracker has never seen it).
- **Quest Reward Note** (`quest_id: String`) - The reward note written on the quest resource - show it in your log and hand the reward out yourself in On Quest Completed.

### Retro3DBehavior (`res://eventsheet_addons/retro_3d/retro_3d_behavior.gd`)
@ace_tags(3d, effects, shader, visual) @ace_category("Retro 3D") @ace_expose_all(node) @ace_requires(ScreenLookResource) @ace_version(1.0.0)

#### Actions
- **Pulse Wobble** (`amount: float = 6.0, seconds: float = 0.4`) - Shakes the corners of the model off their places for a moment and lets them settle: a hit, a landing, an explosion near by. The amount is added to Wobble, so it shows on a model whose Wobble is 0 too.

### RotateBehavior (`res://eventsheet_addons/rotate/rotate_behavior.gd`)
@ace_tags(movement, visual) @ace_category("Rotate") @ace_version(1.0.0)

#### Conditions
- **Is Rotating**

#### Actions
- **Set Rotation Enabled** (`enabled: bool`) - Turns the spin on or off - the pause/resume toggle.
- **Set Rotation Speed** (`degrees_per_second: float`) - Sets the live rotation speed in degrees per second (negative = the other way).
- **Set Rotation Acceleration** (`degrees_per_second_squared: float`) - Sets the acceleration in degrees per second, per second (0 = constant).
- **Set Rotation Type** (`type: String`) - Switches what spins: a Node2D's rotation, or a Node3D's X / Y / Z axis.
- **Reverse Rotation** - Flips the spin direction (negates the live speed).

#### Expressions
- **Rotation Speed**

### SaveSystemAddon (`res://eventsheet_addons/save_system/save_system_addon.gd`)
@ace_tags(persistence) @ace_version(1.0.0)

#### Triggers
- **On Save Written** (`slot_index: int`)
- **On Before Save** (`slot_index: int`)
- **On After Load** (`slot_index: int`)
- **On Autosave Due** (`slot_index: int`) - Fires when the autosave clock comes round, INSTEAD of saving - so the conditions on this event decide whether now is a good moment (mid boss phase, mid scene change, mid death animation). With nothing connected the pack saves itself on the interval, exactly as it always did, so an existing project does not change behaviour.
- **On Save Needs Upgrade** (`save_data: Dictionary, from_version: int`) - Fires inside Load Game when the file on disk was written by an older Save Version, BEFORE anything reads it - so migration rows (Data Is Older Than Version, Rename Field, Stamp Data Version) rewrite the record in the gap. Hand it back with Use Upgraded Save. Nothing connected? Load Game behaves exactly as it does today.
- **On Save Is From A Newer Version** (`slot_index: int, game_version: String, from_version: int`) - Fires inside Load Game when a newer version of the game wrote the file: its game version is above this game's (Project Settings > Application > Config > Version), or its Save Version is above this one's. Nothing has been applied yet. Stop This Load leaves the save alone; without it the load goes on, and On Save Needs Upgrade follows if the file still needs it.
- **On Load Failed** (`slot_index: int, reason: String`) - Fires when Load Game meets a file it cannot read - a wrong encryption key, a truncated write from an older build, a hand-edited JSON. The reason is a plain sentence, ready to drop straight into a label.
- **On Save Failed** (`slot_index: int, reason: String`) - Fires when a write is refused or fails - the moment a player needs to hear "your progress was NOT saved" instead of nothing at all.
- **On New Run Started** (`slot_index: int, run_number: int`) - Fires when Start New Run has written the fresh slot - where the NG+ banner, the difficulty curve and the seeded map generation hang, instead of on whichever button happened to be pressed.
- **On Key Saved** (`key: String, slot_index: int`) - Fires when one key's value has landed on disk - Save Value, Save Number and Save Text all raise it, with the key that was written as the row's own captured value. A key held back by Never Save This Key never raises it, because it never reached the file.
- **On Key Loaded** (`key: String, slot_index: int`) - Fires when Check Save Key finds the key in the slot - the found half of that question, answered as a row instead of a value somebody has to remember to test.
- **On Key Removed** (`key: String, slot_index: int`) - Fires when Remove Save Key has taken the key out of the file, and once per key that Clear Slot Keys emptied out of it.
- **On Save Key Missing** (`key: String, slot_index: int`) - Fires when a key was asked for and the slot does not hold it - Check Save Key, or a Remove Save Key with nothing to remove. This is where a first run seeds its default once, instead of quietly defaulting forever.

#### Conditions
- **Has Save Key** (`key: String`) - Whether the key exists in the active slot.
- **Save File Is Format** (`path: String, expected_format: String`) - Whether the save file at the path is the given format (config/json/binary/csv/ini/xml).
- **Save Format Is** (`expected_format: String`) - Whether the active save format (the Inspector format property) equals the given one.
- **Slot Exists** (`slot_index: int`) - Whether the slot has a save file.
- **Autosave Is Paused** - Whether Pause Autosave is currently holding the clock.
- **Safe To Save Now** - Whether writing the active slot right now would lose nothing: the slot either has no file yet, or its file reads back cleanly and is not a newer save that Stop This Load left alone. Guard Save Game with it (and read it inside On Autosave Due before you commit to a write).
- **Slot Is From A Newer Version** (`slot_index: int`) - Whether that slot belongs to a newer version of the game than this one: its game version or its Save Version is above this game's. Once this game has gone on with the slot and saved it, the answer is no, until a newer version saves it again. Versions compare number by number (1.10.0 is newer than 1.9.0), and a slot that records neither is not newer. Nothing is loaded - grey out the tile with it.
- **Slot Is Readable** (`slot_index: int`) - Whether that slot's file opens and parses. A slot with NO file reads as false, so pair it with Slot Exists to tell a slot with no save yet apart from a damaged one.
- **Addon Saves Itself** (`addon_name: String`) - Whether that autoload takes part in Save All Addons (it exposes save_state, itself or through a behavior child). Invert it to catch the pack somebody forgot to give a save seam.
- **Is Saving** - Whether a write is in flight right now - inside On Before Save, a Save All Addons sweep, or an autosave. Guard a second write with it, or hold a quit until it clears.
- **Is Loading** - Whether a load is in flight right now - the read, the migration gap and the On After Load broadcast are all inside it. Rows that must not fight the restore can stand aside while it is true.
- **Save Key Is** (`key: String, value: Variant`) - Whether the stored key equals this value, without loading it into a variable first. A key the slot does not hold never equals anything, so a missing key reads as false.
- **Can Open Save Folder** - Whether this platform has a save folder to show: true on Windows, macOS and Linux, false on the web and on phones. Hide the button that opens the folder where it cannot work.
- **For Each Saved Slot** - Runs this event's actions once per slot that has a save file - the load menu, as one row. Read the current one as `slot_index`, then fill the tile with Slot Detail and Slot Playtime (both read straight off disk, nothing is loaded).
- **For Each Saveable Addon** - Runs this event's actions once per autoload that saves itself, so a debug panel can list exactly what the save covers - and, by its absence, what quietly does not. Read the current one as `addon_name`.
- **For Each Backup Of Slot** (`slot_index: int`) - Runs this event's actions once per kept backup of the slot, newest first. Read the current one as `backup_path` - a real file path, so File Size (bytes) and Read Save File work on it, and its position in the loop is the "how many back" number.

#### Actions
- **Save Value** (`key: String, value: Variant`) - Writes ANY value (number, text, Vector2, Color, Dictionary…) under the key.
- **Save Number** (`key: String, value: float`) - Writes a number under the key (active slot).
- **Save Text** (`key: String, value: String`) - Writes a string under the key (active slot).
- **Delete Slot** - Removes the active slot's save file (and its slot picture, which lives beside it).
- **Save Game** - Broadcasts On Before Save (every sheet writes its state), snapshots every node in the persist group, stamps the slot card, then fires On Save Written (or On Save Failed).
- **Load Game** - Reads the slot, asks On Save Is From A Newer Version when a newer version of the game wrote it, gives migration rows their moment (On Save Needs Upgrade) when an older build did, restores every persist-group snapshot, then broadcasts On After Load. A file it cannot read fires On Load Failed instead.
- **Save Node State** (`node: Node, key: String`) - Snapshots a node and its behaviors (any child with save_state) under the key.
- **Load Node State** (`node: Node, key: String`) - Restores a node and its behaviors from the key's snapshot.
- **Save Group State** (`group: String, key: String`) - Snapshots every node in the scene-tree group (and their behaviors) under the key.
- **Load Group State** (`key: String`) - Restores the group snapshot saved under the key (nodes matched by scene path).
- **Save Singleton State** (`singleton_name: String, key: String`) - Snapshots an autoload addon (Currency Ledger, Upgrades, Prestige...) by its autoload name.
- **Load Singleton State** (`singleton_name: String, key: String`) - Restores an autoload addon's snapshot from the key.
- **Set Slot Detail** (`detail_name: String, value: Variant`) - Writes one line of the active slot's card - the header a load menu reads without ever calling Load Game (chapter, hero name, percent, difficulty...). Playtime rides along automatically.
- **Capture Slot Thumbnail** (`width: int, height: int`) - Photographs the viewport, shrinks it to tile size and writes it beside the active slot's file, so the picture travels with the save - Copy Slot brings it along, Delete Slot takes it away, and an encryption key covers the picture exactly as it covers the save. Hide your pause menu first.
- **Copy Slot** (`from_slot: int, to_slot: int`) - Duplicates one slot's save file (and its picture) onto another slot - branching a save as one row. The destination is overwritten.
- **Delay Autosave By** (`seconds: float`) - Pushes the next autosave out by this many seconds. The beat is deferred, never dropped - use it in the not-now branch of On Autosave Due.
- **Pause Autosave** - Stops the autosave clock without losing the interval - for a boss fight, a cutscene, or a scene transition. Resume Autosave starts it again.
- **Resume Autosave** - Starts the autosave clock again after Pause Autosave, from a fresh interval.
- **Use Upgraded Save** (`save_data: Dictionary`) - Writes the record the migration rows just fixed back to the slot, stamped with the current Save Version, and lets Load Game carry on with it. Run it once at the end of On Save Needs Upgrade - the stamp makes the trigger stop firing for that file.
- **Stop This Load** - Stops the load that On Save Is From A Newer Version is asking about: nothing is applied and On After Load does not fire. No save writes over that slot until the game goes on with it - a load that is not stopped, Start New Run, Delete Slot, Restore Slot From Backup or a copy onto it - and another slot saves as usual. Run it inside that trigger, before any wait.
- **Save All Addons** - Snapshots every autoload that exposes the save_state seam - Currency Ledger, Upgrades, Prestige, Skin Vault, StatForge and anything you wrote - each under its own autoload name. There is no list to maintain: install a pack, register it, and it is in the save.
- **Load All Addons** - Restores every autoload snapshot Save All Addons wrote, matched by autoload name. An addon the save knows but this build does not have is reported, never dropped in silence.
- **Never Save This Key** (`key: String`) - Keeps this key out of every save from now on - cached node lists, throwaway buffers, totals you recompute. It is dropped on the way to the file whichever row wrote it, and an already-saved copy disappears on the next write.
- **Restore Slot From Backup** (`slot_index: int, how_many_back: int`) - Puts an earlier version of the slot back (1 = the save before this one, 2 = the one before that). The CURRENT file is backed up first, so a restore is never a one-way door. Needs Backup Count above 0.
- **Carry Value Into Next Run** (`key: String`) - Marks one key to survive Start New Run - unlocked skins, a best time, the settings. Everything not marked is wiped. Marks last for the session, so declare them right before the reset.
- **Start New Run** (`slot_index: int`) - Wipes the slot and writes back ONLY the carried keys, its slot card, and a run counter one higher than before, then fires On New Run Started. New Game Plus, a chapter reset, a seasonal wipe, or the Reset Progress button that must keep the settings.
- **Remove Save Key** (`key: String`) - Takes one key out of the active slot and rewrites the file, then fires On Key Removed. A key the slot does not hold fires On Save Key Missing instead. Never Save This Key blocks a key forever; this removes the one copy that is already there.
- **Clear Slot Keys** - Empties the active slot of everything the game saved, and fires On Key Removed once per key. The file itself stays, and so do its slot card, its version stamp, its run number and its backups - the reset-profile button that does not cost the player their save file.
- **Check Save Key** (`key: String`) - Asks the slot whether it holds the key and answers with a row: On Key Loaded when it does, On Save Key Missing when it does not. The row that turns a silent default into a first-run seed.
- **Open Save Folder** - Shows the folder that holds the saves (the Save Directory) in the player's own file manager - Explorer, Finder or Files - so they can back up, share or delete a save. On the web and on phones there is no folder to show, and it does nothing.

#### Expressions
- **Load Value** (`key: String, default_value: Variant`) - Reads any value (your default when missing).
- **Load Number** (`key: String`) - Reads a number (0 when missing).
- **Load Text** (`key: String`) - Reads a string ("" when missing).
- **Read All** - Reads the whole active slot as one Dictionary (every saved key and value).
- **List Save Keys** - The keys stored in the active slot (loop them to read a whole save).
- **Read Save File** (`path: String, file_format: String`) - Reads ANY save file at a path in the given format (config/json/binary/csv/ini/xml; blank = the active format) and returns its Dictionary.
- **Save File Format** (`path: String`) - Detects the format of the save file at the path (config/json/binary/csv/ini/xml), or "" when it is missing or unrecognised. Feed it to Read Save File.
- **List Slots** - Slot numbers that have save files (for menus).
- **Slot Modified Time** (`slot_index: int`) - Unix mtime of the slot's file (0 when missing).
- **Slot Detail** (`slot_index: int, detail_name: String, fallback: Variant`) - Reads one card field of any slot straight off disk (your fallback when that slot has no such detail). Nothing is loaded and nothing is applied - safe to call for every tile of a load menu.
- **Slot Playtime** (`slot_index: int`) - Seconds played on that slot, accumulated by this pack and stamped on every save (0 when the slot has none). Feed it to Format Time for a 4h12m tile.
- **Slot Thumbnail** (`slot_index: int`) - The picture saved beside that slot, ready to drop into a TextureRect (null when the slot has none). Read off disk, so a load menu never loads a game to draw its tiles.
- **Slot Path** (`slot_index: int`) - Where that slot's file lives (built from the Save Directory and File Pattern properties). Feed it to Read Save File, File Size or Copy File - the paths the pack uses are no longer private.
- **Seconds Until Autosave** - How long until the next autosave beat - for a countdown pip in the corner. 0 when autosave is off or paused.
- **Slot Save Version** (`slot_index: int`) - Which Save Version wrote that slot's file. A file with no stamp counts as 1, so saves written before you ever bumped the number still answer.
- **Slot Game Version** (`slot_index: int`) - Which version of the game last wrote that slot's file, as text: what Project Settings > Application > Config > Version said at the time ("" when the file has no record, or the project has no version). Every save records it by itself. Nothing is loaded, so a load menu can show it on every tile.
- **Slot Saved Time** (`slot_index: int`) - When that slot was last saved, as a Unix time like Slot Modified Time (0 when the file has no record). It is stored in the save, so a copied or synced file keeps it. Feed it to Date Parts to write it out.
- **Last Save Problem** - The last save or load failure as one readable sentence ("" when both worked). Show it in a label, or log it.
- **Slot Problem** (`slot_index: int`) - What is wrong with that slot's file, as one readable sentence ("" when it reads fine or does not exist) - the tooltip for a greyed-out Continue button.
- **Save Size** - How many bytes the active slot's file takes on disk (0 when there is none) - the number nobody sees until a player reports a 40MB save.
- **Save Report** - A plain-text breakdown of the active save: total bytes, key count, then the heaviest keys in order. Log it, or show it in a debug overlay when a player reports a save that will not stop growing. The total is the real size of the file on disk; the per-key numbers are relative WEIGHTS (each value written out as text, measured in characters), so they rank the keys against one another rather than adding up to the total.
- **Slot Backup Count** (`slot_index: int`) - How many earlier versions of that slot are kept right now (0 when backups are off or nothing has been overwritten yet).
- **Run Number** - 1 on a fresh save, 2 after the first New Game Plus, and so on - the number every NG+ banner, difficulty curve and you-have-beaten-this-N-times line is really asking for.
- **Save Key Count** - How many keys the active slot holds - the number a save inspector puts in its header. Counts exactly what List Save Keys lists, the pack's own reserved keys included.
- **Save Key At** (`index: int`) - The key at this position in the active slot, for a numbered or paged list ("" when the position is past the end). Loop List Save Keys instead when you just want them all.

### SceneFlowBehavior (`res://eventsheet_addons/scene_flow/scene_flow_behavior.gd`)
@ace_category("Scenes") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Transition Finished** (`shape: String`) - Fires when a transition started by Go To Scene With or Reload Scene With has finished: the new scene is up and the cover is off. It arrives on the Scene Flow node in the NEW scene, carrying the shape the transition was, so one handler can tell a wipe from an iris.
- **On Loading Progress** - Fires every time the loading reading MOVES, on the Scene Flow node standing in the loading screen - which is exactly where a row that sets a bar wants to be. It carries nothing: Scene Load Progress answers with the number, so the row reads as a sentence.
- **On Loading Finished** - Fires once when the wait is over: the scene is off the disk AND the minimum seconds have been served. With Wait For Key off the swap follows immediately; with it on, this is the moment to show "press any key", and Enter Loaded Scene is what the key does.

#### Conditions
- **Is Transitioning**
- **Scene Is Loading** - Whether a background load started by Go To Scene With Loading is still in flight. It stays true while the screen is up - including the beat where it is waiting for a key, and the covered change into the new scene - so a row can gate anything on "still loading".

#### Actions
- **Fade To Scene** (`path: String`) - Fades the screen out, changes to the scene, and fades back in (ignored while a transition runs).
- **Fade Reload Scene** - Fades out, reloads the current scene, and fades back in - the polished retry button.
- **Go To Scene** (`path: String`) - Changes to the scene immediately (no fade).
- **Reload Scene** - Reloads the current scene immediately (no fade).
- **Quit Game** - Quits the game (a no-op on platforms that forbid it, like web).
- **Go To Scene With** (`path: String, transition: String, seconds: float, ease: String`) - Changes to the scene with a transition drawn over it: the shape walks on over the first half, the scene is swapped under the cover, and it walks off again over the second. The shapes are fade, wipe (following the Wipe Image knob), dissolve, iris, blinds, pixelate and page curl. The cover colour is the node's Fade Color. Ignored while a transition is already running; emits On Transition Finished when the new scene is up and the cover is off. The words for transition are the constants TRANSITION_FADE, TRANSITION_WIPE, TRANSITION_DISSOLVE, TRANSITION_IRIS, TRANSITION_BLINDS, TRANSITION_PIXELATE, TRANSITION_PAGE_CURL. The words for ease are the constants EASE_LINEAR, EASE_SMOOTH, EASE_IN, EASE_OUT.
- **Reload Scene With** (`transition: String, seconds: float, ease: String`) - Reloads the current scene with a transition drawn over it - the polished retry, in whichever shape the game uses everywhere else. Same shapes, same cover colour and same one-at-a-time rule as Go To Scene With; emits On Transition Finished when the fresh scene is up. The words for transition are the constants TRANSITION_FADE, TRANSITION_WIPE, TRANSITION_DISSOLVE, TRANSITION_IRIS, TRANSITION_BLINDS, TRANSITION_PIXELATE, TRANSITION_PAGE_CURL. The words for ease are the constants EASE_LINEAR, EASE_SMOOTH, EASE_IN, EASE_OUT.
- **Go To Scene With Loading** (`scene: String, min_seconds: float, wait_for_key: bool`) - Shows the node's Loading Scene while the next scene comes off the disk on a thread, then enters it. The wait is over when BOTH the load has finished and the minimum seconds have passed, so the screen cannot flash past on a fast machine; On Loading Progress moves a bar through Scene Load Progress, and Loading Tip answers with one line of the tips file. With Wait For Key on it stops there and waits for Enter Loaded Scene. The node's Loading Transition wraps both halves of the change.
- **Enter Loaded Scene** - Enters the scene a loading screen has been holding. Does nothing at all while the wait is still on, so a bare "any key pressed" row is safe to leave on the loading screen; it is what Wait For Key waits for.

#### Expressions
- **Current Scene Path**
- **Scene Load Progress** - How far the wait has got, from 0 to 1. Multiply by 100 for a percentage, or set a bar whose maximum is 1 straight from it. Zero when nothing is loading.
- **Loading Tip** - The one line picked out of the tips file when this load started. It stays put for the whole wait, because a tip that changes while somebody is reading it is worse than no tip. Empty when there is no tips file, or nothing is loading.

### ScreenFx (`res://eventsheet_addons/screen_fx/screen_fx.gd`)
@ace_tags(effects, shader, juice, camera, visual) @ace_category("Screen FX") @ace_expose_all(node) @ace_version(1.0.0)

#### Conditions
- **Screen Effect Is On** (`effect: String = "motion blur"`) - True while the effect is kept on by Set Screen Effect. A pulse that is only passing does not count.
- **Screen Effect Is Running** - True while any effect is running - a fade held on, a blur, a ring still travelling.
- **Post Effect Is On** (`called: String = "vignette"`) - True while that entry is on the stack, enabled and actually drawing something.
- **Look Is** (`look: Resource`) - True while that look is the one on the screen - compared by the look's own name, so a look reloaded from disk is still the same look.

#### Actions
- **Shockwave** (`at: Vector2 = Vector2.ZERO, strength: float = 1.0`) - Sends out a ring from a point in the WORLD - a boss that has just died, an explosion, a landing. The camera transform is applied, so the ring stays on the thing that caused it however the camera is moving.
- **Fade To** (`colour: Color = Color.BLACK, seconds: float = 1.0`) - Fades the whole screen to a colour and WAITS for it to land, so the rows under it are what happens next: change the scene, show the credits, start the level. That is the scene transition, spelled as two rows in one event.
- **Fade Back** (`colour: Color = Color.BLACK, seconds: float = 1.0`) - Fades the screen back from a colour to the game, and waits for that too - the other half of a transition, run once the new scene is up.
- **Blur** (`amount: float = 2.0, seconds: float = 0.3`) - Blurs the whole screen over a time - the world going soft behind a pause menu, a knockout, a dream. 0 is sharp again.
- **Chromatic Pulse** (`strength: float = 0.6, seconds: float = 0.35`) - Pulls the colour channels apart and lets them snap back - the one-frame lens error that reads as impact.
- **Pulse Blur** (`amount: float = 2.0, seconds: float = 0.3, real_time: bool = false`) - Makes the whole screen go soft for a moment and come back sharp: a knock to the head, a menu opening over the game. The amount is the one Blur takes, and a Blur that is being held is left as it is.
- **Pulse Directional Blur** (`amount: float = 12.0, angle: float = 30.0, seconds: float = 0.25, real_time: bool = false`) - Smears everything one way for a moment: a dash, a sideways hit, a fast lift.
- **Pulse Motion Blur** (`amount: float = 1.0, longest: float = 24.0, seconds: float = 0.6, real_time: bool = false`) - Smears the screen along the way the current camera moves, longer the faster it goes: a boost, a fall, a whip pan. A camera standing still smears nothing. It follows the 3D camera when there is one, and the 2D view otherwise.
- **Pulse Radial Blur** (`amount: float = 0.08, from: Node = null, seconds: float = 0.3, real_time: bool = false`) - Rushes out from one point for a moment: a charge, a warp, a big hit seen from where it landed. Give it a node and the point stays on that node while the effect plays, in 2D or in 3D; give it nothing for the middle of the screen.
- **Pulse Invert** (`amount: float = 1.0, seconds: float = 0.08, real_time: bool = false`) - Flips the colours of the screen for a moment: the classic heavy hit, or a world that turns wrong. A player who has asked for no flashing never gets the flip: the screen dims slowly instead, at most half way, over 0.4 s each way.
- **Set Screen Effect** (`effect: String = "motion blur", on: bool = true, strength: float = 1.0, angle: float = 30.0`) - Keeps one effect on until it is turned off, or turns it off again: the row for an options checkbox, or for a state that lasts, such as being drunk. A pulse of a kept effect rises from the kept amount and comes back to it.
- **Clear Screen Effects** - Ends every effect at once and puts the screen back the way it was, which is the row a pause menu closing or a scene change wants.
- **Add Post Effect** (`effect: String = "vignette", called: String = "", strength: float = 0.6`) - Adds one effect to the top of the post stack and turns it on. The fourteen words are vignette, film grain, scanlines, pixelate, colour grade, dither, fisheye, glitch, letterbox, bloom, saturate, desaturate, ghosting and double vision; leave the name empty and the entry is called after its effect, which is what one of each wants. Every effect costs graphics card time while it is on. Two or three is a look; all of them is a bill. Ghosting is always drawn last, wherever it sits in the stack, and only shows when something on the screen moves.
- **Remove Post Effect** (`called: String = "vignette"`) - Takes one effect off the stack and frees its rectangle, so it stops costing anything at all.
- **Enable Post Effect** (`called: String = "vignette"`) - Turns one entry back on at the strength it already holds - the other half of Disable, for an effect a look should keep but a moment should hide.
- **Disable Post Effect** (`called: String = "vignette"`) - Turns one entry off without forgetting it: its rectangle stops drawing, its strength is kept, and Enable brings it back exactly as it was.
- **Set Post Strength** (`called: String = "vignette", strength: float = 1.0`) - Sets how far one entry goes, at once. The effect-strength dial scales it and the no-flashing ceiling holds it down, so the number a row asks for is a request rather than a command.
- **Set Post Dial** (`called: String = "vignette", dial: String = "softness", value: Variant = 0.5`) - Sets ONE OF AN EFFECT'S OWN DIALS - the vignette's colour, the letterbox's depth, the glitch's band height, the colour grade's lookup image. Strength is how far the effect goes; this is what the effect is, and it is the row that sits one dropdown deeper than the quick form. A colour grade in particular DOES NOTHING until it has been given one: with no image its table is empty and the shader hands the screen straight back, because mapping every pixel through a blank image would paint the screen white. Set its `grade_table` to your lookup image and its `lut_size` to the number of levels that image holds, and the grade starts grading. The dial names are the uniforms the shader declares, which the pack guide lists per effect. A name the shader does not have is kept rather than refused: a look saved by a newer version of the pack must not lose what this one cannot draw.
- **Fade Post Strength** (`called: String = "vignette", to: float = 1.0, seconds: float = 0.5, then_back_seconds: float = 0.0`) - Walks one entry's strength to a value over a time, and back again afterwards if a second time is given - which is the shape of a held breath: in, hold, out, all in one row.
- **Pulse Post Effect** (`effect: String = "vignette", strength: float = 0.6, seconds: float = 0.35`) - THE ONE-SHOT: turns an effect all the way up and lets it fall back, in one row. If the stack does not hold that effect yet the pulse borrows one and takes it away again afterwards, so a hit, a boom or a win is one row and leaves nothing behind. A pulse with no time at all is a set that stays, because that is the only thing "pulse for zero seconds" can honestly mean.
- **Move Post Effect Before** (`called: String = "vignette", before: String = ""`) - Moves one entry so it is drawn BEFORE another - which is what decides whose look wins. A grade under a vignette grades the game; a grade over one grades the vignette too. Ghosting is drawn last wherever it is moved to.
- **Draw Post Effects Below** (`other: CanvasLayer`) - Draws the whole post stack UNDER this layer, so the interface on it stays sharp and unfiltered while the game behind it is graded, blurred or dimmed. This is the row a health-bar layer wants.
- **Draw Post Effects Above** (`other: CanvasLayer`) - Draws the whole post stack OVER this layer, so the interface is graded and dimmed along with the game. That is what a cutscene letterbox or a full-screen colour change usually wants.
- **Keep Sharp** (`box: Control, on: bool = true`) - Leaves one part of the interface out of Ghosting: no old picture is drawn inside its box, so a score or a health bar stays easy to read. The box is followed as it moves, and up to 8 that are showing can be kept sharp at once. Say it once, before or after Ghosting is added. Double vision still doubles it: put the interface over the effects with Draw Post Effects Below for that.
- **See As** (`vision: String = "deuteranopia"`) - SHOWS YOU what a player with one of the three common kinds of colour blindness sees. This is the designer's row: turn it on, walk the level, and the health bar that vanishes into the background is the bug you came to find. Normal takes it off again.
- **Correct Colours For** (`vision: String = "deuteranopia"`) - CORRECTS the screen so a player with one of the three common kinds of colour blindness can tell apart the colours that would otherwise land on top of each other. This is the player's row, and it belongs behind a settings choice rather than on by default. Normal takes it off again.
- **Save Look** (`path: String = "res://looks/my_look.tres", called: String = "My look"`) - Writes the LIVE stack out as a look file: every entry, in order, with its strength and its own dials. That is how a look is authored - build it with rows until the screen is right, save it once, and every later row picks it by file. An effect that is fading is saved at the strength it is going to, and a pulse is left out.
- **Use Look** (`look: Resource`) - Wears a look at once: the stack becomes exactly what the look says, in the look's own order.
- **Blend To Look** (`look: Resource, seconds: float = 1.0`) - Walks from the look on the screen to another one over a time: the effects both looks hold fade from one strength to the other, the ones only the old look had fade out and go, and the ones only the new look has fade in from nothing. Nothing cuts.
- **Clear Look** - Takes every effect off the stack at once and puts the screen back the way the game drew it. The empty stack IS the Clean look, which is why the starter look file the pack ships holds no rows.
- **Grayscale** (`amount: float = 1.0, seconds: float = 1.0, fade_in: float = 0.2, fade_out: float = 0.4, stay: bool = false`) - Puts the colour out of the whole screen: it drains over `fade_in` seconds, stays grey, and comes back over `fade_out` seconds so that all of it lasts `seconds`. `amount` is how grey, 0 to 1. With `stay` on the screen stays grey until Clear Grayscale, a Grayscale of amount 0, or a Juice Player's Stop puts the colour back. It is the Desaturate effect of the post stack, so the effect-strength dial scales it and while no flashing is on it is held under the ceiling and its times over the floor. Use the Grayscale behaviour to grey ONE object instead of the screen.
- **Grayscale From Point** (`point: Vector2 = Vector2.ZERO, reach: float = 800.0, seconds: float = 1.0, amount: float = 1.0, softness: float = 0.2, colour_inside: bool = false, fade_out: float = 0.4, stay: bool = false, in_screen: bool = false`) - Puts the colour out of the screen in a circle that grows from a point: grey inside the circle and colour outside, the circle widening from nothing to `reach` pixels over `seconds`. `point` is a place in the world (a screen place, 0 to 1 across and down, when `in_screen` is on). `softness` is how soft the edge is, 0 to 1 of the radius. `colour_inside` turns it round: colour inside the circle and grey outside, so a bright patch opens in a grey world. When the circle has grown the grey fades out over `fade_out` seconds, unless `stay` is on, which holds it until Clear Grayscale. The same ceiling, floor and effect-strength dial as Grayscale apply.
- **Clear Grayscale** (`seconds: float = 0.4`) - Brings the colour back after Grayscale or Grayscale From Point, over `seconds`, and takes the entry away. Nothing happens when the screen is not grey.

#### Expressions
- **Post Dial** (`called: String = "vignette", dial: String = "softness"`) - What one of an effect's own dials currently holds - the other half of Set Post Dial, for a row that nudges a value rather than naming one. Nothing at all for an entry or a dial the stack has never been given.
- **Post Strength** (`called: String = "vignette"`) - How far one entry has been ASKED to go, 0 to 1 - the strength the rows set, before the effect-strength setting and the no-flashing ceiling are applied on the way to the shader. That is the number a sheet's own arithmetic means: Set Post Strength to Post Strength + 0.1 walks up in tenths whatever a player's accessibility dials are doing, where reading the dialled value back would fold those dials in again on every round trip and the effect would sink towards nothing. Post Effect Is On is the row that asks whether it is actually drawing. 0 for one that is not there.
- **Post Effect Count** - How many effects the stack is drawing right now - the number a reader wants when the frame rate has gone, because every one of them is work for the whole screen.
- **Current Look** - The name of the look on the screen, or "" when the stack was built row by row rather than worn from a file.
- **Post Effect Words** - Every effect word the stack knows, in the order the picker offers them - what a warning prints, and what a settings screen can list without keeping a second copy of the list.

### SecondViewPackAddon (`res://eventsheet_addons/second_view/second_view_addon.gd`)
@ace_tags(camera, viewport, minimap, ui) @ace_category("Second View") @ace_version(1.0.0)

#### Actions
- **Make A View** (`view_name: String, followed: Node, zoom: float`) - Builds a second view of the world you are already in, under a name every other row addresses it by. The view is a SubViewport sharing the running world with a camera of its own that follows the node you name - a Camera2D when that node is 2D, a Camera3D looking straight down at it when it is 3D. Zoom is how much of the world is in frame: below 1 shows more of it (a minimap), above 1 shows less of it (a magnifier). Making a view under a name that already exists replaces it, so a row that runs twice leaves one view rather than two cameras drawing the same picture.
- **Show View In** (`view_name: String, frame: Node`) - Hands a view's live picture to the frame you want to see it in - a TextureRect on your HUD, or anything else that takes a texture (a Sprite2D, a Sprite3D on a screen standing in the world). One view can be shown in as many frames as you like, and a Control frame also sizes the render: a minimap in a 200 by 120 panel renders 200 by 120 pixels instead of being stretched out of a square, and follows that panel when the window resizes.
- **Set View Zoom** (`view_name: String = "minimap", zoom: float = 0.25`) - Changes how much of the world one view has in frame, without rebuilding it. Below 1 pulls back and shows more (a minimap that zooms out as the level opens up), above 1 pushes in and shows less (a magnifier over the cursor, a portrait tightening on a face). Naming a view that does not exist warns and changes nothing.
- **Stop View** (`view_name: String = "minimap"`) - Frees a view and everything it built - its SubViewport and the camera inside it - and takes its picture back off every frame it was shown in first, so a frame is left blank rather than holding the texture of a viewport that no longer exists. A view whose followed node was destroyed parks itself and costs nothing per frame, but it is still plumbing: this is the row that removes it. Stopping a view that is not there does nothing.

#### Expressions
- **View Texture Of** (`view_name: String = "minimap"`) - A view's live picture as a texture, for the places Show View In cannot reach: a material's albedo, a shader parameter, a theme icon. It is a live handle rather than a copy - whatever the view is looking at now is what it shows - and it answers with nothing for a name no view answers to.

### SineBehavior (`res://eventsheet_addons/sine/sine_behavior.gd`)
@ace_category("Sine") @ace_expose_all(node) @ace_version(1.0.0)

#### Actions
- **Set Sine Active** (`is_active: bool`) - Pauses or resumes the oscillation.
- **Update Initial State** - Re-captures the host's current position/scale/angle/opacity as the wave's base (updateInitialState).
- **Set Phase** (`degrees: float`) - Phase offset in degrees.
- **Reset Sine** - Restarts the wave from the current state.

### Sine3DBehavior (`res://eventsheet_addons/sine_3d/sine_3d_behavior.gd`)
@ace_category("Sine 3D") @ace_expose_all(node) @ace_version(1.0.0)

#### Actions
- **Set Sine 3D Active** (`is_active: bool`) - Pauses or resumes the oscillation.
- **Set Phase** (`degrees: float`) - Phase offset in degrees.
- **Reset Sine 3D** - Restarts the wave from the current state.

### SkateboardMovement (`res://eventsheet_addons/skateboard/skateboard_behavior.gd`)
@ace_tags(movement, skateboard, momentum, grind) @ace_category("Skateboard") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Ollie**
- **On Landed Clean**
- **On Bailed**
- **On Trick Done** (`trick: String, points: float`)

#### Conditions
- **Is Near Rail** (`rail: Node2D, distance: float`) - True when the board is within the given distance of the nearest point on the rail's curve. This is the whole of what "near a rail" means - the closest offset on the curve, and how far off it you are.
- **Is Rolling** - True while the board is on the ground and actually moving.
- **Is Airborne** - True while the board is off the ground and not on a rail - the window every trick lives in.
- **Is In A Manual** - True while the board is riding on its back wheels.
- **Is Losing Balance** - True while balance has drifted past the warning mark and has not been steered back. This is the row a HUD needle flashes on.
- **Is Grinding** - True while the board is locked to a rail and riding it.
- **Has Reached The End** - True when the ride has run off either end of the rail's curve. Pair it with Hop Off so the board leaves under its own momentum.

#### Actions
- **Push** (`amount: float`) - One kick: nudges the board toward its top speed in the direction it is already going, and the board keeps it. Unlike a platformer's acceleration this is a one-shot gain, so pushing twice is faster than pushing once and holding nothing is still fast.
- **Roll With The Slope** - Projects gravity along the floor the board is standing on, so a downhill gains speed and an uphill loses it. This one row is what makes ramps, bowls and halfpipes work - call it every physics tick while on the floor.
- **Ollie** (`strength: float`) - Pops the board off the ground at the given speed and starts a fresh spin count, then fires On Ollie. Whatever horizontal speed the board had, it keeps.
- **Manual** - Tips the board onto its back wheels and starts the balance meter drifting. Hold it with Steer The Balance; let it reach an edge and the board bails.
- **Stop The Manual** - Sets the board back down on all four wheels and stops the balance meter. Nothing is scored and nothing is lost - use Bank The Chain first if the manual was worth points.
- **Brake** (`amount: float`) - Drags speed off the board toward a standstill, by the given amount this call. Foot down.
- **Reverse** - Turns the board around and rolls the way it came, keeping the speed it had. A fakie out of a bowl is this row.
- **Spin Trick** (`turns: float`) - Turns the board through the air at the given turns per second and counts the turns as it goes. Nothing happens on the ground - a spin is an air row.
- **Flip Trick** (`turns: float`) - The same turn the other way, so a sheet can tell a spin and a flip apart on the canvas and in the chain. Nothing happens on the ground.
- **Land The Trick** - Judges the landing now instead of waiting for the board to touch down: square enough with the floor and it snaps flat and fires On Landed Clean, crookeder than the tolerance and it bails. The tick calls this for you on every touchdown, so you only need it to end a grind or a scripted landing.
- **Bail** - Wipes out: the manual, the grind and the balance meter all stop, the trick chain is dropped, and On Bailed fires. This is where a ragdoll, a stumble animation, or a checkpoint respawn hangs.
- **Add To Chain** (`trick: String, points: float`) - Scores a trick into the chain running right now: the points are multiplied by the current multiplier, then the multiplier climbs by one. Fires On Trick Done with the name and what it actually scored. Nothing is safe until the chain is banked.
- **Bank Chain** - Cashes the chain in: everything it is worth moves into the banked total and the multiplier goes back to one. This is the clean landing's reward.
- **Drop Chain** - Throws the running chain away and puts the multiplier back to one. The banked total is untouched - this is what a bail costs you.
- **Start Balancing** (`drift: float`) - Puts the balance meter at dead centre and starts it drifting at the given speed per second. Steer it back with Steer The Balance; let it reach either edge and the board bails.
- **Steer The Balance** (`amount: float`) - Pushes balance back toward the middle by the steer strength times this amount. Feed it the left/right axis: -1 leans one way, 1 the other, 0 lets the drift have it.
- **Start Grinding** (`rail: Node2D`) - Locks the board onto the rail at the nearest point on its curve and starts riding, in whichever direction the board was already travelling. The balance meter starts with it, so a long rail is a held breath.
- **Grind Along Rail** (`speed: float, keep_momentum: bool`) - Rides one tick further along the rail and puts the board on the curve, facing the way the rail runs. Keep Momentum rides at whatever speed the board arrived with instead of the given speed - a fast approach is a fast grind.
- **Hop Off** (`hop: float`) - Lets the rail go and gives the board an upward kick, keeping whatever speed the grind had built along the line. The balance meter stops with it.
- **Ride Zipline** (`rail: Node2D`) - The same lock-on as a grind, but the line's slope drives the speed instead of a knob: a steep zipline accelerates, a level one coasts. Hop Off ends it exactly the same way.

#### Expressions
- **Balance** - Where balance sits, from -1 (fallen one way) through 0 (dead centre) to 1 (fallen the other). A needle reads this straight.
- **Chain Score** - What the chain running right now is worth. Banking it moves this into the total and resets it.
- **Multiplier** - What the next trick in the chain will be multiplied by. Starts at 1 and climbs by one per trick.
- **Banked Score** - Everything banked so far this run. A dropped chain never reaches it.
- **Spin Turns** - How many whole turns the board has spun since it left the ground - what a 540 is counted with.

### Skateboard3DMovement (`res://eventsheet_addons/skateboard_3d/skateboard_3d_behavior.gd`)
@ace_tags(movement, skateboard, momentum, grind, 3d) @ace_category("Skateboard 3D") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Ollie**
- **On Launched Off The Lip**
- **On Landed Clean**
- **On Bailed**
- **On Trick Done** (`trick: String, points: float`)

#### Conditions
- **Is Near Rail** (`rail: Node3D, distance: float`) - True when the board is within the given distance of the nearest point on the rail's curve. This is the whole of what "near a rail" means - the closest offset on the curve, and how far off it you are.
- **Is Rolling** - True while the board is on the ground and actually moving.
- **Is Airborne** - True while the board is off the ground and not on a rail - the window every trick lives in.
- **Is In A Manual** - True while the board is riding on its back wheels.
- **Is Losing Balance** - True while balance has drifted past the warning mark and has not been steered back. This is the row a HUD needle flashes on.
- **Is Grinding** - True while the board is locked to a rail and riding it.
- **Has Reached The End** - True when the ride has run off either end of the rail's curve. Pair it with Hop Off so the board leaves under its own momentum.

#### Actions
- **Push** (`amount: float`) - One kick: nudges the board toward its top speed along the way it is facing, and the board keeps it. Unlike a character controller's acceleration this is a one-shot gain, so pushing twice is faster than pushing once.
- **Roll With The Slope** - Projects gravity onto the surface the board is standing on, so a downhill gains speed and an uphill loses it. This one row is what makes ramps, bowls and quarterpipes work - call it every physics tick while on the floor.
- **Align The Board To The Surface** - Swings the board flat onto whatever it is standing on, at the align speed, keeping the way it was facing. Off the ground it settles back level, so a drop lands on its wheels rather than on the shape of the last ramp.
- **Ollie** (`strength: float`) - Pops the board off the ground at the given speed and starts a fresh spin count, then fires On Ollie. Whatever ground speed the board had, it keeps.
- **Manual** - Tips the board onto its back wheels and starts the balance meter drifting. Hold it with Steer The Balance; let it reach an edge and the board bails.
- **Stop The Manual** - Sets the board back down on all four wheels and stops the balance meter. Nothing is scored and nothing is lost - use Bank Chain first if the manual was worth points.
- **Brake** (`amount: float`) - Drags speed off the board toward a standstill, by the given amount this call. Foot down.
- **Reverse** - Turns the board around and rolls the way it came, keeping the speed it had. A fakie out of a bowl is this row.
- **Spin Trick** (`turns: float`) - Turns the board about its own up through the air at the given turns per second and counts the turns as it goes - the shove-it half of a trick. Nothing happens on the ground.
- **Flip Trick** (`turns: float`) - Rolls the board about its own length through the air at the given turns per second - the kickflip half of a trick. Nothing happens on the ground.
- **Land The Trick** - Judges the landing now instead of waiting for the board to touch down: the board's up within the tolerance of the surface normal snaps it flat and fires On Landed Clean, crookeder than that bails. The tick calls this for you on every touchdown, so you only need it to end a grind or a scripted landing.
- **Bail** - Wipes out: the manual, the grind and the balance meter all stop, the trick chain is dropped, and On Bailed fires. Hang the ragdoll, the stumble animation, or the checkpoint respawn on that trigger - this pack deliberately does not own the wipeout.
- **Add To Chain** (`trick: String, points: float`) - Scores a trick into the chain running right now: the points are multiplied by the current multiplier, then the multiplier climbs by one. Fires On Trick Done with the name and what it actually scored. Nothing is safe until the chain is banked.
- **Bank Chain** - Cashes the chain in: everything it is worth moves into the banked total and the multiplier goes back to one. This is the clean landing's reward.
- **Drop Chain** - Throws the running chain away and puts the multiplier back to one. The banked total is untouched - this is what a bail costs you.
- **Start Balancing** (`drift: float`) - Puts the balance meter at dead centre and starts it drifting at the given speed per second. Steer it back with Steer The Balance; let it reach either edge and the board bails.
- **Steer The Balance** (`amount: float`) - Pushes balance back toward the middle by the steer strength times this amount. Feed it the left/right axis: -1 leans one way, 1 the other, 0 lets the drift have it.
- **Start Grinding** (`rail: Node3D`) - Locks the board onto the rail at the nearest point on its curve and starts riding, in whichever direction the board was already travelling. The balance meter starts with it, so a long rail is a held breath.
- **Grind Along Rail** (`speed: float, keep_momentum: bool`) - Rides one tick further along the rail and puts the board on the curve, facing the way the rail runs. Keep Momentum rides at whatever speed the board arrived with instead of the given speed - a fast approach is a fast grind.
- **Hop Off** (`hop: float`) - Lets the rail go and gives the board an upward kick, keeping whatever speed the grind had built along the line. The balance meter stops with it.
- **Ride Zipline** (`rail: Node3D`) - The same lock-on as a grind, but the line's slope drives the speed instead of a knob: a steep zipline accelerates, a level one coasts. Hop Off ends it exactly the same way.

#### Expressions
- **Balance** - Where balance sits, from -1 (fallen one way) through 0 (dead centre) to 1 (fallen the other). A needle reads this straight.
- **Chain Score** - What the chain running right now is worth. Banking it moves this into the total and resets it.
- **Multiplier** - What the next trick in the chain will be multiplied by. Starts at 1 and climbs by one per trick.
- **Banked Score** - Everything banked so far this run. A dropped chain never reaches it.
- **Spin Turns** - How many whole turns the board has spun since it left the ground - what a 540 is counted with.
- **Surface Normal** - The way the surface under the board faces, or the way the last one faced while the board is in the air. This is what the landing is judged against.

### SkinVaultAddon (`res://eventsheet_addons/skin_vault/skin_vault_addon.gd`)
@ace_tags(cosmetics, gacha) @ace_category("SkinVault") @ace_version(1.0.0)

#### Triggers
- **On Skin Rolled**
- **On Skin Unlocked**
- **On Purchase Requested**
- **On Purchase Cancelled**
- **On Skin Revoked**
- **On Pool Empty**

#### Conditions
- **Is Owned** (`skin_id: String`) - Whether the player owns a skin.
- **Is Registered** (`skin_id: String`) - Whether a skin exists in the catalog.
- **Is Unlockable** (`skin_id: String`) - Whether a skin is registered but not yet owned (drives lock icons).
- **Is Pool Empty** (`tag: String`) - Whether there are no unowned skins left to roll (optional tag filter).

#### Actions
- **Register Rarity** (`name: String, weight: float, tier: int`) - Registers a rarity: a roll weight (higher = commoner) and a tier rank (higher = rarer; pity guarantees a tier at or above the pity rarity).
- **Use Advanced Random** (`enabled: bool`) - When on, rolls draw from the shared AdvancedRandom autoload instead of this pack's own generator, so one seed drives your whole game's randomness. When off (the default) it uses its own generator. Needs the Advanced Random pack installed (it safely falls back to the local generator if not).
- **Register Skin** (`id: String, display_name: String, rarity: String, cost: float, tags: String`) - Registers a skin: a unique id, a display name, its rarity (must be registered), a cost (0 = not purchasable), and comma-separated tags.
- **Load Catalog** (`catalog: Resource`) - Registers a whole catalog (rarities + skins) from a Skin Catalog resource (a .tres you filled in the Inspector) in one step. The data-driven alternative to a string of Register Rarity + Register Skin actions.
- **Roll** (`tag: String`) - Rolls a weighted-random UNOWNED skin (optional tag filter; "" = any) and grants it. Applies pity, then fires On Skin Rolled and On Skin Unlocked. Fires On Pool Empty if nothing is left.
- **Grant** (`skin_id: String`) - Unlocks a skin for free (fires On Skin Unlocked). Does nothing if already owned.
- **Revoke** (`skin_id: String`) - Removes a skin from the owned set (fires On Skin Revoked).
- **Purchase** (`skin_id: String`) - Starts a purchase: fires On Purchase Requested carrying the skin id + cost. Check your wallet there, then call Confirm or Cancel Purchase. (SkinVault never touches currency itself.)
- **Confirm Purchase** (`skin_id: String`) - Completes a purchase and grants the skin (fires On Skin Unlocked with method "purchase").
- **Cancel Purchase** (`skin_id: String`) - Cancels a pending purchase (fires On Purchase Cancelled).
- **Reset Pity** - Sets the pity counter back to 0.
- **Load Owned** (`owned_csv: String`) - Restores the owned set from a comma-separated id list (pair with the Owned Ids expression to save).
- **Set Pity Count** (`count: int`) - Restores the pity counter (for save/load).

#### Expressions
- **Total Skins** - How many skins are registered.
- **Owned Count** - How many skins the player owns.
- **Pool Count** (`tag: String`) - How many unowned skins remain (optional tag filter).
- **Skin Name** (`skin_id: String`) - A skin's display name.
- **Skin Rarity** (`skin_id: String`) - A skin's rarity name.
- **Skin Cost** (`skin_id: String`) - A skin's cost (0 if not purchasable / unknown).
- **Pity Counter** - The current miss streak toward pity.
- **Pity Progress** - Progress toward pity as 0.0 - 1.0 (for a bar).
- **Owned Ids** - The owned skin ids as a comma-separated string (pair with Load Owned to save).
- **Rolled Id** - The skin just rolled (inside On Skin Rolled).
- **Unlocked Id** - The skin just unlocked (inside On Skin Unlocked).
- **Unlock Method** - How it was unlocked - "roll", "grant", or "purchase" (inside On Skin Unlocked).
- **Requested Id** - The skin being purchased (inside On Purchase Requested / Cancelled).
- **Requested Cost** - The cost of the requested purchase (inside On Purchase Requested).
- **Revoked Id** - The skin just revoked (inside On Skin Revoked).

### SlideMove (`res://eventsheet_addons/slide_move/slide_move_behavior.gd`)
@ace_tags(grid, movement) @ace_category("Slide Movement") @ace_version(1.0.0)

#### Triggers
- **On Slide Started**
- **On Slide Stopped**
- **On Hit Wall**

#### Conditions
- **Is Sliding** - Whether the character is mid-slide.
- **Can Slide** (`direction: String`) - Whether the tile next to the character in a direction is open (not a wall). The words for direction are the constants DIRECTION_LEFT, DIRECTION_RIGHT, DIRECTION_UP, DIRECTION_DOWN.

#### Actions
- **Slide** (`direction: String`) - Starts a slide in a direction (left / right / up / down): the character glides until the tile ahead is a wall, then stops snapped to the grid. Ignored while already sliding; fires On Hit Wall immediately if the very next tile is a wall. The words for direction are the constants DIRECTION_LEFT, DIRECTION_RIGHT, DIRECTION_UP, DIRECTION_DOWN.
- **Stop Slide** - Stops a slide immediately and snaps the character to the nearest tile.
- **Snap To Grid** - Snaps the character to the nearest grid intersection right now.
- **Teleport To Tile** (`tile_x: int, tile_y: int`) - Jumps instantly to a tile coordinate (multiplied by the grid size), cancelling any slide.
- **Set Grid Size** (`pixels: float`) - Changes the tile size in pixels at runtime.

#### Expressions
- **Slide Direction** - The direction of the current or last slide ("left" / "right" / "up" / "down").
- **Tile X** - The character's current column on the grid.
- **Tile Y** - The character's current row on the grid.

### SpringBehavior (`res://eventsheet_addons/spring/spring_behavior.gd`)
@ace_tags(motion, juice) @ace_category("Spring") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Spring Reached** (`spring_name: String`)
- **On Spring Started** (`spring_name: String`)

#### Conditions
- **Spring Is Settled** (`property_path: String`) - True while nothing is springing that property - it has arrived, or it was never sprung at all.
- **Is Springing** (`spring_name: String`)

#### Actions
- **Spring To** (`spring_name: String, target: float`) - Springs the named value toward a target.
- **Spring Between** (`spring_name: String, from_value: float, to_value: float`) - Snaps to a start value, then springs to the end value.
- **Set Spring Value** (`spring_name: String, value: float`) - Snaps the named spring (no motion).
- **Add Impulse** (`spring_name: String, amount: float`) - Kicks the named spring's velocity (instant juice).
- **Stop Spring** (`spring_name: String`) - Freezes the named spring where it is.
- **Configure Spring** (`spring_name: String, stiffness: float, damping: float, precision: float`) - Per-spring stiffness/damping/precision overrides.
- **Spring Host X** (`target: float`) - Springs the host's X position.
- **Spring Host Y** (`target: float`) - Springs the host's Y position.
- **Spring Host Angle** (`degrees: float`) - Springs the host's rotation (degrees).
- **Spring Host Scale** (`target: float`) - Springs the host's uniform scale (squash & stretch!).
- **Set Color Value** (`spring_name: String, color: Color`) - Snaps a named colour spring (no motion) - seed it before springing.
- **Spring Color** (`spring_name: String, target_color: Color`) - Springs a named colour toward a target (read it back with Color Value - great for hit flashes).
- **Pause Spring** (`spring_name: String`) - Freezes a spring in place (resume continues it).
- **Resume Spring** (`spring_name: String`) - Resumes a paused spring toward its target.
- **Remove Spring** (`spring_name: String`) - Deletes a named spring (numeric and/or colour).
- **Reset All Springs** - Clears every spring on this behavior.
- **Spring Property To** (`property_path: String, target_value: Variant`) - Springs any property of the host toward a value: a number, a Vector2, a Vector3 or a Color, addressed by the same path the Inspector shows. The property's own type is read once, on the first row that springs it, and the spring writes it back every frame until it settles.
- **Bump Property** (`property_path: String, amount: Variant`) - Kicks a property's spring by an amount and lets it settle back on its own - the fastest juice there is: one row, no duration, nothing to clean up. Bump a field of view on a shot, a light's energy on a hit, a panel's scale on a press.
- **Set Spring Damping And Frequency** (`property_path: String, damping: float, frequency: float`) - The two numbers a spring really has: how fast the bounce dies out (0 loose, 1 dead) and how many swings a second it wants. Set them per property, before the motion or during it.
- **Clamp Spring Between** (`property_path: String, min_value: float, max_value: float`) - Holds a property's spring between two numbers: it stops dead at the wall instead of pushing through it. A lid that must not pass its hinge, a bar that must not go under zero. The same number on both sides takes the clamp off again.

#### Expressions
- **Spring Value Of** (`property_path: String`) - What the property's spring reads right now, as a number: the value itself for a number, x for a vector, red for a colour. 0 if nothing has sprung it.
- **Spring Velocity Of** (`property_path: String`) - How fast the property's spring is moving right now, as a number - drive a lean, a blur or a stretch off it so the motion shows its own speed. 0 if nothing has sprung it.
- **Color Value** (`spring_name: String`)
- **Spring Value** (`spring_name: String`)
- **Spring Velocity** (`spring_name: String`)
- **Spring Progress** (`spring_name: String`)

### StatForge (`res://eventsheet_addons/stat_forge/stat_forge_behavior.gd`)
@ace_tags(stats, rpg, data) @ace_category("StatForge") @ace_requires(StatSheetResource) @ace_version(1.0.0)

#### Triggers
- **On Buff Added** (`buff_id: String, stat: String`)
- **On Buff Removed** (`buff_id: String, stat: String`)
- **On Buff Expired** (`buff_id: String, stat: String`)
- **On Threshold Crossed** (`rule_id: String, stat: String, total: float`)

#### Conditions
- **For Each Buff** - Loops the event's actions once per applied buff id (a LOOPING condition: adding it creates the loop) - read details per pass with Buff Value / Buff Time Left.
- **Has Buff** (`buff_id: String`)
- **Buff Is Active** (`buff_id: String`)
- **Has Buffs With Tag** (`tag: String`)
- **Has Buffs From Source** (`source: String`)
- **Stat Is At Least** (`stat: String, value: float`) - The beginner-friendly stat compare (Stat Total works in any expression too).

#### Actions
- **Add Buff** (`buff_id: String, stat: String, value: float, mode: String = "add", tags: String = "", source: String = "", duration: float = 0.0`) - The one action that runs the whole system: a named buff targeting a stat with a value and a mode (add / multiply / override - highest override wins). Tags are comma-separated labels for bulk ops, source names who applied it, duration in seconds expires it (0 = permanent). Re-adding an id REPLACES that buff.
- **Remove Buff** (`buff_id: String`) - Removes one buff by id (a no-op when absent).
- **Remove Buffs By Tag** (`tag: String`) - Removes every buff carrying the tag - unequip all "equipment" in one action.
- **Remove Buffs By Source** (`source: String`) - Removes every buff a source applied - clear one enemy's curses when it dies.
- **Clear Buffs** - Empties the whole stack (bases stay).
- **Set Stat Base** (`stat: String, value: float`) - Sets a stat's base value - the number the buff math starts from.
- **Set Buff Active** (`buff_id: String, active: bool`) - Turns one buff on or off WITHOUT removing it - inactive buffs stay in the stack but contribute nothing (a stance toggle, a disabled rune).
- **Set Buffs Active By Tag** (`tag: String, active: bool`) - Bulk activation by tag - silence every "aura" buff in an antimagic zone.
- **Set Buff Value** (`buff_id: String, value: float`) - Changes a live buff's value in place (a stacking poison that deepens).
- **Refresh Buff** (`buff_id: String, duration: float`) - Restarts a timed buff's countdown (re-drinking the potion refreshes, not stacks).
- **Set Buff Timer Paused** (`buff_id: String, paused: bool`) - Freezes/unfreezes one buff's countdown (cutscenes, pause-adjacent states).
- **Advance Timers** (`seconds: float`) - Advances every unpaused timer by the given seconds - the manual clock for turn-based games (turn ends: Advance Timers 1).
- **Add Threshold Rule** (`rule_id: String, stat: String, value: float, direction: String = "rising", repeating: bool = true`) - Watches a stat and fires On Threshold Crossed when its total crosses the value. Direction rising / falling / both; a repeating rule re-arms once the stat is back across, a one-shot stays spent until Re-Arm Threshold Rule.
- **Remove Threshold Rule** (`rule_id: String`)
- **Re-Arm Threshold Rule** (`rule_id: String`) - Re-arms a spent one-shot rule so it can fire again.
- **Load Stat Sheet** (`stat_sheet: Resource`) - Applies a StatSheetResource (.tres): its bases set stat bases, its buff rows Add Buff one by one IN ORDER - whole loadouts, classes, and difficulty presets as data.

#### Expressions
- **Stat Total** (`stat: String`) - The stat computation: (base + active adds) * active multipliers - unless active OVERRIDE buffs exist, where the HIGHEST override wins outright. Overflow applies last (clamp / wrap / none).
- **Stat Base** (`stat: String`)
- **Buff Value** (`buff_id: String`)
- **Buff Time Left** (`buff_id: String`) - Seconds left on a timed buff (-1 = permanent or unknown).
- **Buff Count**
- **Buff Count With Tag** (`tag: String`)
- **Last Expired Buff** - The buff that expired most recently - read it inside On Buff Expired.
- **Last Threshold Rule** - The rule that fired most recently - read it inside On Threshold Crossed.

### StateMachineBehavior (`res://eventsheet_addons/state_machine/state_machine_behavior.gd`)
@ace_category("State Machine") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On any state change** (`previous: String, next: String`)

#### Conditions
- **Current state is** (`state_name: String`) - True while the machine is in the given state.

#### Actions
- **Go to state** (`next: String`) - Switches to the given state and fires On any state change.

#### Expressions
- **Time in state** - How many seconds the machine has been in its current state.

### StatusEffectsBehavior (`res://eventsheet_addons/status_effects/status_effects_behavior.gd`)
@ace_tags(combat, status, buff, debuff) @ace_category("Status Effects") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Status Applied** (`status: String, stacks: int`) - Fires when a status lands, including the second and later times it is applied.
- **On Status Ticked** (`status: String, stacks: int`) - Fires on every tick of an active status, after its damage and healing have been dealt.
- **On Status Expired** (`status: String`) - Fires when a status ends, however it ended - the clock ran out, it was removed, it was cleansed, or an immunity pushed it off.
- **On Stacks Changed** (`status: String, stacks: int`) - Fires when an active status changes how many stacks it is on, and not when it lands at the count it was already on.

#### Conditions
- **Has Status** (`status: String`) - True while that status is on. This is the row a movement pack or a state machine asks before it moves anything, which is why stun and freeze need no code of their own.

#### Actions
- **Apply Status** (`status: String, seconds: float, stacks: int`) - Puts a status on this node for a time, stacking by the rule in its own file. The name is a StatusEffectResource in the effects folder, so "burn" is burn.tres; a name no file answers to still applies as a name and a clock, which is all a pure flag like "stunned" needs.
- **Extend Status** (`status: String, seconds: float`) - Adds seconds to a status that is already on, leaving its stacks alone. Nothing happens if it is not on - extending is for a fire being fed, not for lighting one.
- **Remove Status** (`status: String`) - Takes one status off now, whatever its file says about being cleansable - the boss shrugs it off, the scene moved on, the shield was spent. On Status Expired still fires, so the row that cleans up after a status is the same row either way.
- **Cleanse** (`status: String`) - Takes a status off, or - given no name at all - every status whose file says it may be cleansed. That is what makes an antidote one row, and what makes a curse survive it.
- **Immune To Status** (`status: String, seconds: float`) - Stops a status from landing here for a while, and takes it off if it is already on. The i-frames of the status world: the potion that makes you proof against poison for ten seconds.

#### Expressions
- **Status Stacks** (`status: String`) - How many stacks of a status are on, and 0 when it is not. Ticks and healing are multiplied by it, so it is also how hard the effect is hitting.
- **Status Time Left** (`status: String`) - Seconds left before a status ends, and 0 when it is not on - the fill of the little bar under its icon.
- **Status Icon** (`status: String`) - The picture the effect's own file names for it, straight into a HUD texture. A status with no icon, or one that is not on, answers with nothing.
- **Active Statuses** - Every status on this node right now, in name order - the list a status bar walks to draw one icon per effect.
- **Speed Factor** - The product of every active effect's speed factor: 1 when nothing is on, 0.5 under one slow, 0.25 under two. Multiply your movement speed by it and every slow, root and haste in the game already works.

### StoryletsAddon (`res://eventsheet_addons/storylet_weaver/storylet_weaver_addon.gd`)
@ace_tags(narrative, storylet) @ace_category("Storylets") @ace_version(1.3.0)

#### Triggers
- **On Storylet Drawn**
- **On Choice Made**
- **On None Available**

#### Conditions
- **Has Active Storylet** - Whether a storylet is currently active (drawn, not yet resolved).
- **Is Available** (`id: String`) - Whether a storylet is in the current available list (call Evaluate first).
- **Has Quality** (`key: String`) - Whether a quality key has been set.
- **Has Been Played** (`id: String`) - Whether a storylet has played at least once.
- **Is On Cooldown** (`id: String`) - Whether a storylet is still cooling down.
- **Is Library Empty** - Whether no storylets are registered.
- **Book Resource Is Valid** (`resource: Resource`) - Whether a StoryletResource is free of structural problems - every requirement / choice / effect / meta row names a defined storylet, every choice-rule row names a real choice, and no storylet id is blank or duplicated. Read the specific problems with Validate Book Resource.
- **JSON Book Is Valid** (`json: String`) - Whether a JSON storybook parses and is free of structural problems - the JSON equivalent of Book Resource Is Valid. Read the specific problems (including a parse failure) with Validate Book JSON.

#### Actions
- **Define Storylet** (`id: String, title: String, body: String`) - Registers (or replaces) a storylet: an id plus the title + body text your game shows.
- **Set Storylet Weight** (`id: String, weight: float`) - How strongly this storylet is preferred when several are eligible (higher = picked first / likelier).
- **Set Storylet Cooldown** (`id: String, seconds: float`) - Seconds this storylet is ineligible after it plays (0 = no cooldown).
- **Set Max Plays** (`id: String, max_plays: float`) - How many times it may ever play (-1 = unlimited, 1 = a one-shot).
- **Add Requirement** (`id: String, quality_key: String, op: String, value: Variant`) - A rule this storylet needs to be eligible, e.g. quality "courage" >= 3. A missing quality counts as 0 (or ""). The words for op are the constants OP, OP, OP, OP, OP, OP.
- **Add Choice** (`id: String, choice_id: String, text: String`) - Adds a labelled choice the player can pick on this storylet (resolve it with Choose).
- **Add Choice Requirement** (`id: String, choice_id: String, quality_key: String, op: String, value: Variant`) - A rule that must pass for this choice to be OFFERED, e.g. quality "gold" >= 10. Choices whose rules fail are hidden. Add the choice first with Add Choice. The words for op are the constants OP, OP, OP, OP, OP, OP.
- **Add Choice Effect** (`id: String, choice_id: String, op: String, key: String, value: Variant`) - A quality change applied automatically when this choice is picked - so a choice carries its own consequence instead of a per-choice branch. Add the choice first with Add Choice. The words for op are the constants OP_SET, OP_INC, OP_DEC, OP_TOGGLE, OP_DELETE.
- **Add Effect** (`id: String, op: String, key: String, value: Variant`) - A quality change applied automatically when this storylet is DRAWN - so a beat carries its own consequence. Define the storylet first. The words for op are the constants OP_SET, OP_INC, OP_DEC, OP_TOGGLE, OP_DELETE.
- **Add Meta** (`id: String, key: String, value: Variant`) - Attaches an arbitrary key-value to a storylet (a speaker, a portrait, a sound). Read it back with Active Meta / Storylet Meta - the engine never interprets it.
- **Add Requirement (Key vs Key)** (`id: String, quality_key: String, op: String, other_key: String`) - A rule comparing one quality against ANOTHER quality's value, e.g. gold >= price - so a storylet reacts to a relationship between stats without hard-coding the number. The words for op are the constants OP, OP, OP, OP, OP, OP.
- **Add Chance Requirement** (`id: String, percent: float`) - A probability gate: the storylet is eligible only percent% of the time, re-rolled on every Evaluate/Draw. Use it to make a beat show only sometimes.
- **Add Recency Requirement** (`id: String, mode: String, within: int`) - An anti-repeat (or must-be-recent) gate by DRAW history: eligible only when this storylet was / was not among the last N drawn storylets. The words for mode are the constants MODE_NOT_RECENT, MODE_RECENT.
- **Set Quality** (`key: String, value: Variant`) - Stores a quality value (a number like courage=3, or text like location="tavern"). Requirements read these.
- **Increment Quality** (`key: String, amount: float`) - Adds to a numeric quality (creating it at 0 if new).
- **Clear Quality** (`key: String`) - Removes a quality key.
- **Evaluate** - Rebuilds the available list: every eligible storylet, ordered by weight (highest first). Use the Available expressions to show a menu.
- **Draw** - Evaluates, then activates the highest-weight eligible storylet and fires On Storylet Drawn (or On None Available if nothing qualifies).
- **Draw Weighted** - Like Draw, but picks randomly among the eligible storylets in proportion to their weight (for variety).
- **Choose** (`choice_id: String`) - Resolves the active storylet's choice by id: applies that choice's effects, fires On Choice Made, then clears the active storylet. Only an ELIGIBLE choice resolves. React inside On Choice Made.
- **Use Advanced Random** (`enabled: bool`) - When on, Draw Weighted picks using the shared AdvancedRandom autoload instead of Godot's own randf(), so one seed drives your whole game's randomness. When off (the default) it uses randf(). Needs the Advanced Random pack installed (it safely falls back if not).
- **Load From Resource** (`resource: Resource`) - Registers a whole storybook from a StoryletResource asset (a .tres you fill in the Inspector) in one step, instead of a wall of Define Storylet actions. Additive: it defines each storylet and adds its requirements, choices, effects and meta, so you can still tweak the library with the discrete actions afterwards.
- **Load From JSON** (`json: String`) - Registers a whole storybook from a JSON string in one step - the same grid shape as a StoryletResource (an object with storylets / requirements / choices / choice_requirements / effects / choice_effects / meta arrays), so you can hot-reload narrative content or load user-made / downloaded books at runtime. Additive and forgiving like Load From Resource; ops may be symbols (>=) or word tokens (gte). Invalid or non-object JSON is ignored - check it first with Validate Book JSON.
- **Dismiss** - Clears the active storylet without making a choice (the play still counted).
- **Reset Play Count** (`id: String`) - Lets a one-shot or limited storylet play again.
- **Reset All History** - Clears every play count, cooldown, and the recency draw-history (e.g. on New Game).

#### Expressions
- **Quality Number** (`key: String`) - A quality as a number (0 if unset).
- **Quality Text** (`key: String`) - A quality as text ("" if unset).
- **Available Count** - How many storylets are eligible (after Evaluate/Draw).
- **Available Id** (`index: int`) - The eligible storylet id at a position ("" out of range).
- **Available Title** (`index: int`) - The title of the eligible storylet at a position.
- **Active Id** - The active storylet id ("" if none).
- **Active Title** - The active storylet's title.
- **Active Body** - The active storylet's body text.
- **Choice Count** - How many ELIGIBLE choices the active storylet offers (choices whose requirements fail are not counted).
- **Choice Id At** (`index: int`) - The id of the eligible choice at a position on the active storylet.
- **Choice Text At** (`index: int`) - The label of the eligible choice at a position on the active storylet.
- **Chosen Id** - The choice just picked (inside On Choice Made).
- **Forecast Storylet Effects** (`id: String`) - A readable preview of the quality changes a storylet applies when drawn, e.g. "gold -10, gate_open = 1". Never changes anything - put it on a button.
- **Forecast Choice Effects** (`id: String, choice_id: String`) - A readable preview of the quality changes a choice applies when picked. Pass Active Id() for the current storylet. Never changes anything.
- **Active Meta** (`key: String`) - A meta value on the active storylet ("" if unset).
- **Storylet Meta** (`id: String, key: String`) - A meta value on any registered storylet by id, without drawing it ("" if unset).
- **Available Meta** (`index: int, key: String`) - A meta value on the eligible storylet at a position in the available list.
- **Play Count** (`id: String`) - How many times a storylet has played.
- **Cooldown Remaining** (`id: String`) - Seconds left on a storylet's cooldown (0 if ready).
- **Storylet Count** - How many storylets are registered.
- **Validate Book Resource** (`resource: Resource`) - Checks a StoryletResource's grids and returns each structural problem - a requirement / choice / effect / meta row naming a storylet (or choice) that does not exist, a blank storylet id, or a duplicate id that silently overrides an earlier storylet - one per line, "" when the book is clean. Print it while authoring to catch typos in the tables.
- **Validate Book JSON** (`json: String`) - Checks a JSON storybook and returns each structural problem one per line, "" when clean - the JSON twin of Validate Book Resource. Also reports "not valid JSON" for a parse failure and a non-object root, so it doubles as a JSON syntax check before Load From JSON.

### StreamerBehavior (`res://eventsheet_addons/streamer/streamer_behavior.gd`)
@ace_tags(world, loading, performance) @ace_category("Streamer") @ace_version(1.0.0)

#### Triggers
- **On Chunk Loaded** (`chunk: Node, cell: Vector2i`)
- **On Chunk Unloading** (`chunk: Node, cell: Vector2i`)
- **On Streaming Idle**

#### Conditions
- **Chunk Is Loaded At** (`point: Vector2`) - Whether the chunk covering this world point is in the world right now. The guard for waking a boss, spawning a patrol or aiming a camera at ground that may not be there yet.
- **Is Loading Chunks** - Whether anything is still on its way in: a request in flight, or a cell waiting for one. False is the moment the world around the player is complete.

#### Actions
- **Stream Chunks Around** (`around: Node2D, radius_cells: int, folder: String`) - Follows a node and keeps the chunk scenes within this many cells of it loaded, freeing the ones behind. The folder holds one scene per cell, named chunk_X_Y.tscn.
- **Stop Streaming** - Stops following. Loaded chunks stay exactly where they are - use Release Chunk, or a new Stream Chunks Around, to move them.
- **Keep Chunk** (`cell: Vector2i`) - Pins one cell's chunk: it is loaded if it is not already, and distance never releases it. The hub, the shop, the room the quest is in.
- **Release Chunk** (`cell: Vector2i`) - Unpins one cell's chunk and takes it out of the world now, firing On Chunk Unloading first.
- **Preload Chunks Around** (`point: Vector2, radius_cells: int`) - Asks for the chunks within this many cells of a point before anything goes there - the row a teleport, a fast travel or a cutscene runs while the screen is still covered.

#### Expressions
- **Loaded Chunk Count** - How many chunk scenes are in the world right now - the number a debug overlay shows and a memory budget is measured against.
- **Chunk Of** (`point: Vector2`) - The cell a world point falls in, as a Vector2i. Feed it to Keep Chunk or Release Chunk, or compare two of them to notice a border being crossed.

### Streamer3DBehavior (`res://eventsheet_addons/streamer_3d/streamer_3d_behavior.gd`)
@ace_tags(world, loading, performance, 3d) @ace_category("Streamer 3D") @ace_version(1.0.0)

#### Triggers
- **On Chunk Loaded** (`chunk: Node, cell: Vector3i`)
- **On Chunk Unloading** (`chunk: Node, cell: Vector3i`)
- **On Streaming Idle**

#### Conditions
- **Chunk Is Loaded At** (`point: Vector3`) - Whether the chunk covering this world point is in the world right now. The guard for waking a boss, spawning a patrol or aiming a camera at ground that may not be there yet.
- **Is Loading Chunks** - Whether anything is still on its way in: a request in flight, or a cell waiting for one. False is the moment the world around the player is complete.

#### Actions
- **Stream Chunks Around** (`around: Node3D, radius_cells: int, folder: String`) - Follows a node and keeps the chunk scenes within this many cells of it loaded, freeing the ones behind. The folder holds one scene per cell, named chunk_X_Y_Z.tscn.
- **Stop Streaming** - Stops following. Loaded chunks stay exactly where they are - use Release Chunk, or a new Stream Chunks Around, to move them.
- **Keep Chunk** (`cell: Vector3i`) - Pins one cell's chunk: it is loaded if it is not already, and distance never releases it. The hub, the hangar, the room the quest is in.
- **Release Chunk** (`cell: Vector3i`) - Unpins one cell's chunk and takes it out of the world now, firing On Chunk Unloading first.
- **Preload Chunks Around** (`point: Vector3, radius_cells: int`) - Asks for the chunks within this many cells of a point before anything goes there - the row a teleport, a fast travel or a cutscene runs while the screen is still covered.

#### Expressions
- **Loaded Chunk Count** - How many chunk scenes are in the world right now - the number a debug overlay shows and a memory budget is measured against.
- **Chunk Of** (`point: Vector3`) - The cell a world point falls in, as a Vector3i. Feed it to Keep Chunk or Release Chunk, or compare two of them to notice a border being crossed.

### TargetingBehavior (`res://eventsheet_addons/targeting/targeting_behavior.gd`)
@ace_tags(combat, aim, targeting) @ace_category("Targeting") @ace_version(1.0.0)

#### Triggers
- **On Target Locked** (`target: Node2D`)
- **On Target Lost** (`why: StringName`)

#### Conditions
- **Is Locked On** - True while this behaviour is holding a target that is still alive - the gate for a reticle, a homing shot or a strafe camera.

#### Actions
- **Lock On To Nearest** (`group: StringName, cone_degrees: float, max_range: float`) - Searches a cone around the host's facing for the closest member of a group inside a range, and holds it. On Target Locked fires when the held target changes; a search that finds nothing leaves the current lock alone, so a row polled every frame does not drop the target on the first frame it goes behind cover. Leave the group empty for the behaviour's own Target Group, and write 0 for the cone or the range to use its own defaults.
- **Lock On To** (`node: Node2D`) - Holds one node you name, whatever the cone and the range say - the boss the cutscene points at, the enemy the player clicked. It becomes the only entry in the ring, so a Cycle Target after it stays on it until the next search.
- **Cycle Target** - Steps to the next candidate the last Lock On To Nearest found, left to right by angle, and wraps round to the leftmost after the rightmost. Candidates that died since the search are dropped first, so cycling never lands on a corpse. With nothing held it takes the leftmost.
- **Release Lock** - Lets the held target go on purpose. On Target Lost fires with the reason 'released', so one trigger row cleans the reticle up whether the target died, walked away, ducked behind a wall or was let go.

#### Expressions
- **Locked Target** - The node being held, or null when nothing is. Hand it to any row that takes a node: a homing bullet, a Look At, a damage number's parent.
- **Locked Target On Screen** - Where the held target sits on screen right now, camera zoom and scroll included - the position for a reticle living on a CanvasLayer. Vector2.ZERO when nothing is held.
- **Distance To Target** - How far the held target is, in pixels. INF when nothing is held, so a row asking whether the target is closer than something is simply false rather than accidentally true.
- **Assisted Aim** (`direction: Vector2, strength: float`) - The aim direction you hand it, bent toward the nearest target the ray is nearly pointing at, by a strength from 0 (no help) to 1 (dead on). 'Nearly' is the accessibility Aim Assist Radius, measured across the ray, so a zero radius hands the direction straight back and the options screen turns the help off. The length you passed in is kept.
- **Magnetism** (`turn_rate: float`) - The turn rate you hand it, slowed by the behaviour's Magnetism Slowdown while the aim is crossing a target - the drag that makes a stick settle on an enemy instead of sliding past. Unchanged when nothing is under the aim, and unchanged when the Aim Assist Radius is zero.

### Targeting3DBehavior (`res://eventsheet_addons/targeting_3d/targeting_3d_behavior.gd`)
@ace_tags(combat, aim, targeting) @ace_category("Targeting 3D") @ace_version(1.0.0)

#### Triggers
- **On Target Locked** (`target: Node3D`)
- **On Target Lost** (`why: StringName`)

#### Conditions
- **Is Locked On** - True while this behaviour is holding a target that is still alive - the gate for a reticle, a homing shot or a strafe camera.

#### Actions
- **Lock On To Nearest** (`group: StringName, cone_degrees: float, max_range: float`) - Searches a cone around the camera's forward for the closest member of a group inside a range, and holds it. On Target Locked fires when the held target changes; a search that finds nothing leaves the current lock alone, so a row polled every frame does not drop the target on the first frame it goes behind cover. Leave the group empty for the behaviour's own Target Group, and write 0 for the cone or the range to use its own defaults. With no camera in the scene the cone falls back to the host's own forward axis, which is what a turret has.
- **Lock On To** (`node: Node3D`) - Holds one node you name, whatever the cone and the range say - the boss the cutscene points at, the enemy the player clicked. It becomes the only entry in the ring, so a Cycle Target after it stays on it until the next search.
- **Cycle Target** - Steps to the next candidate the last Lock On To Nearest found, left to right by angle around the world's up axis, and wraps round to the leftmost after the rightmost. Candidates that died since the search are dropped first, so cycling never lands on a corpse. With nothing held it takes the leftmost.
- **Release Lock** - Lets the held target go on purpose. On Target Lost fires with the reason 'released', so one trigger row cleans the reticle up whether the target died, walked away, ducked behind a wall or was let go.
- **Snap On Aim Down Sights** (`max_degrees: float`) - Turns the host to face the nearest target the aim is already nearly on - the settle a controller player gets the instant the sights come up. It refuses a turn wider than the degrees you allow, so it never yanks the view somewhere the player was not looking, and it does nothing at all while the Aim Assist Radius is zero.

#### Expressions
- **Locked Target** - The node being held, or null when nothing is. Hand it to any row that takes a node: a homing rocket, a Look At, a nameplate's anchor.
- **Locked Target On Screen** - Where the held target lands on screen right now, through the camera's own projection - the position for a reticle living on a CanvasLayer. Vector2.ZERO when nothing is held or there is no camera to ask.
- **Distance To Target** - How far the held target is, in metres. INF when nothing is held, so a row asking whether the target is closer than something is simply false rather than accidentally true.
- **Assisted Aim** (`direction: Vector3, strength: float`) - The aim direction you hand it, bent toward the nearest target the ray is nearly pointing at, by a strength from 0 (no help) to 1 (dead on). 'Nearly' is the accessibility Aim Assist Radius, measured across the ray, so a zero radius hands the direction straight back and the options screen turns the help off. The length you passed in is kept.
- **Magnetism** (`turn_rate: float`) - The turn rate you hand it, slowed by the behaviour's Magnetism Slowdown while the aim is crossing a target - the drag that makes a stick settle on an enemy instead of sliding past. Unchanged when nothing is under the aim, and unchanged when the Aim Assist Radius is zero.

### TileMovementBehavior (`res://eventsheet_addons/tile_movement/tile_movement_behavior.gd`)
@ace_category("Tile Movement") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Step Finished**

#### Actions
- **Simulate Step** (`direction: String`) - Steps one tile in a direction: left, right, up or down (simulate control). The words for direction are the constants DIRECTION_LEFT, DIRECTION_RIGHT, DIRECTION_UP, DIRECTION_DOWN.
- **Teleport To Tile** (`tile_x: float, tile_y: float`) - Snaps to a tile coordinate instantly.

### TimeSlicerBehavior (`res://eventsheet_addons/time_slicer/time_slicer_behavior.gd`)
@ace_tags(performance, scheduling, slow, lag, stutter, hitch, optimize, optimise) @ace_category("Time Slicer") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Process Item** (`item: Variant`)
- **On Drained**

#### Conditions
- **Is Busy**

#### Actions
- **Enqueue Item** (`item: Variant`) - Adds one item to the work queue (processed later within the per-frame budget).
- **Enqueue Items** (`items: Array`) - Adds every element of an array to the work queue.
- **Enqueue Group** (`group: String`) - Adds every node in a group to the work queue (e.g. process all enemies, spread over frames).
- **Clear Queue** - Drops all pending items without processing them.
- **Set Frame Budget** (`ms: float`) - Sets the per-frame millisecond budget at runtime (dial it down during heavy scenes).
- **Pause** - Stops draining (items stay queued).
- **Resume** - Resumes draining the queue.

#### Expressions
- **Items Remaining**
- **Last Frame Item Count**

### TimerBehavior (`res://eventsheet_addons/timer/timer_behavior.gd`)
@ace_category("Timer") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Timer**

#### Actions
- **Start Timer** (`seconds: float`) - Starts (or restarts) the countdown with the given duration.
- **Stop Timer** - Stops the countdown without firing On Timer.

### TouchGesturesBehavior (`res://eventsheet_addons/touch_gestures/touch_gestures.gd`)
@ace_tags(input, touch, gestures) @ace_category("Touch Gestures") @ace_version(1.0.0)

#### Triggers
- **On Swipe**
- **On Shape Drawn**
- **On Stroke Started**

#### Conditions
- **Swipe Was** (`direction: String`) - Whether the swipe that just fired went this way ("left", "right", "up", "down", and with eight-way on "up left", "up right", "down left", "down right").
- **Shape Was** (`shape_name: String`) - Whether the shape that was just drawn is this one.
- **Knows Shape** (`shape_name: String`) - Whether a shape has been taught under this name.

#### Actions
- **Set Swipe Thresholds** (`minimum_distance: float, maximum_seconds: float`) - Sets how far (pixels) and how fast (seconds) a drag has to be before it counts as a swipe. The defaults suit a phone held in one hand.
- **Set Eight Way** (`on: bool`) - Turns the four diagonals on or off. Off, a diagonal swipe reports as whichever of left / right / up / down it leaned towards.
- **Teach Shape From Stroke** (`shape_name: String`) - Records the stroke that was just drawn as a template under a name. Draw the shape in the running game, then call this - there is no coordinate list to type. The attached shape library is updated straight away and marked changed, so the editor's own Save writes it out; Save Shapes To Library is the explicit write for a running game.
- **Forget Shape** (`shape_name: String`) - Removes a taught shape, so it stops being matched. The attached library is updated and marked changed the same way teaching updates it.
- **Load Shapes From Library** - Reads every taught shape out of the attached shape library, replacing what is loaded. Called for you when the behaviour starts.
- **Save Shapes To Library** - Writes the attached shape library out to its own file, so the shapes taught this run survive it. Teaching already put them in the library - this is the step that puts the library on disk. Says so when no library is attached, or when the one attached has never been saved as a file and so has nowhere to write.
- **Clear Stroke** - Throws away the stroke gathered so far, so a gesture interrupted by a menu cannot finish afterwards.

#### Expressions
- **Swipe Direction** - Which way the swipe went, as a word (inside On Swipe).
- **Swipe Angle** - The swipe's angle in degrees, 0 pointing right and counting clockwise the way screen coordinates do (inside On Swipe).
- **Swipe Distance** - How far the finger travelled, in pixels (inside On Swipe).
- **Swipe Seconds** - How long the swipe took, in seconds (inside On Swipe).
- **Swipe Speed** - How fast the swipe was, in pixels per second - the number a flick's momentum should scale with (inside On Swipe).
- **Shape Name** - The name of the shape that was just drawn (inside On Shape Drawn).
- **Shape Closeness** - How close the stroke was to the taught shape, 0 to 1, where 1 is an exact match (inside On Shape Drawn).
- **Stroke Length** - How far the finger travelled along the whole stroke, in pixels - the drawn line's length, not the distance between its ends.
- **Stroke Points** - How many points the stroke gathered so far.

### TraversalKit (`res://eventsheet_addons/traversal_kit/traversal_kit_behavior.gd`)
@ace_tags(movement, traversal, platformer) @ace_category("Traversal") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Ledge Grabbed**
- **On Climbed**
- **On Vaulted**
- **On Entered Water**
- **On Left Water**

#### Conditions
- **Is At A Ledge** - True when the forward probe finds a wall at chest height and the higher probe finds nothing - a lip you could hang from. False while already hanging, and for a moment after a Drop so you do not re-grab the lip you just let go of.
- **Is Hanging** - True while the host is hanging from a ledge it grabbed. The kit holds it exactly where it grabbed - gravity cannot pull it off.
- **Is Wall Sliding** - True on the frames a Slide Down Wall actually slowed a fall.
- **Is Wall Running** - True on the frames a Wall Run is carrying the host along a wall (it stops on its own after Wall Run Max Time).
- **Is On Ladder** - True while the host is standing inside an Area2D marked with the ladder group.
- **Is At A Vaultable Obstacle** - True when the forward probe finds something at knee height and nothing at chest height - a low obstacle you could throw yourself over.
- **Is Crouching** - True while the host is crouched (its collider is the short one).
- **Is In Water** - True while the host is inside an Area2D marked with the water group.
- **Is Above The Surface** - True when the host's own point is above the water line of the area it is in - the test that lets a swimmer breathe, jump out, or hold a boat at the top. Always true out of water.

#### Actions
- **Grab Ledge** - Grabs the ledge in front: the host stops dead, holds the lip (a little below it, by Hang Offset) and fires On Ledge Grabbed. Ignored if it is already hanging.
- **Climb Up** (`duration: float`) - Leaves the ledge upward. With no duration it lets go and jumps (Climb Jump Velocity) - the quick platformer exit. With a duration it is a mantle: the host is carried up and over the lip in that many seconds, with nothing else able to move it, and On Climbed fires when it lands on top.
- **Drop** - Lets go of the ledge and falls. The kit ignores the same lip for Regrab Delay seconds afterwards.
- **Slide Down Wall** (`speed: float`) - Caps the fall while the host is pressed against a wall, so it slides instead of dropping. Does nothing when it is not on a wall or is still moving upward.
- **Wall Jump** (`push: float, rise: float`) - Jumps AWAY from the wall: the push goes along the wall's own normal, so the host always leaves the wall it was on, whichever side that was.
- **Wall Run** (`gravity_percent: float, min_speed: float`) - Runs along the wall: gravity is replaced by the percentage you give, so the host barely sinks while it keeps up speed. It needs to be on a wall, off the floor, and moving at least Min Speed - and it gives out after Wall Run Max Time.
- **Climb Ladder** (`speed: float`) - Drives the host up or down the ladder at this speed, from the up/down controls (or the AI axis). It writes the vertical speed outright, so gravity is off for as long as you keep calling it.
- **Vault Over** (`duration: float`) - Carries the host forward over the obstacle in this many seconds. Nothing else moves it while the vault runs, and On Vaulted fires on the far side.
- **Crouch** - Crouches: the host's first collision shape is swapped for a copy scaled to Crouch Scale, kept standing on the same feet. The original is put back by Stand, so the shape in your scene is never edited.
- **Stand** - Stands back up and puts the original collision shape back exactly as it was.
- **Swim** (`gravity_percent: float, drag: float`) - Swimming instead of falling: only this percentage of the kit's gravity still pulls, and the host sheds this percentage of its speed every physics frame (10 is the classic 0.9 damping). Call it every frame while in water.

#### Expressions
- **Water Depth** - How far below the water line the host is, in pixels (0 out of water or at the surface).

### TraversalKit3D (`res://eventsheet_addons/traversal_kit_3d/traversal_kit_3d_behavior.gd`)
@ace_tags(movement, traversal, 3d) @ace_category("Traversal 3D") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Ledge Grabbed**
- **On Climbed**
- **On Vaulted**
- **On Entered Water**
- **On Left Water**

#### Conditions
- **Is At A Ledge** - True when the forward probe finds a wall at chest height and the higher probe finds nothing - a lip you could hang from. False while already hanging, and for a moment after a Drop so you do not re-grab the lip you just let go of.
- **Is Hanging** - True while the host is hanging from a ledge it grabbed. The kit holds it exactly where it grabbed - gravity cannot pull it off.
- **Is Wall Sliding** - True on the frames a Slide Down Wall actually slowed a fall.
- **Is Wall Running** - True on the frames a Wall Run is carrying the host along a wall (it stops on its own after Wall Run Max Time).
- **Is On Ladder** - True while the host is standing inside an Area3D marked with the ladder group.
- **Is At A Vaultable Obstacle** - True when the forward probe finds something at knee height and nothing at chest height - a low obstacle you could throw yourself over.
- **Is Crouching** - True while the host is crouched (its collider is the short one).
- **Is In Water** - True while the host is inside an Area3D marked with the water group.
- **Is Above The Surface** - True when the host's own point is above the water line of the area it is in - the test that lets a swimmer breathe, climb out, or hold at the top. Always true out of water.

#### Actions
- **Grab Ledge** - Grabs the ledge in front: the host stops dead, holds the lip (a little below it, by Hang Offset) and fires On Ledge Grabbed. Ignored if it is already hanging.
- **Climb Up** (`duration: float`) - Leaves the ledge upward. With no duration it lets go and jumps (Climb Jump Velocity) - the quick exit. With a duration it is a mantle: the host is carried up and over the lip in that many seconds, with nothing else able to move it, and On Climbed fires when it lands on top.
- **Drop** - Lets go of the ledge and falls. The kit ignores the same lip for Regrab Delay seconds afterwards.
- **Slide Down Wall** (`speed: float`) - Caps the fall while the host is pressed against a wall, so it slides instead of dropping. Does nothing when it is not on a wall or is still moving upward.
- **Wall Jump** (`push: float, rise: float`) - Jumps AWAY from the wall: the push goes along the wall's own normal, flattened to the floor plane, so the host always leaves the wall it was on, whichever side that was.
- **Wall Run** (`gravity_percent: float, min_speed: float`) - Runs along the wall: gravity is replaced by the percentage you give, so the host barely sinks while it keeps up speed. It needs to be on a wall, off the floor, and moving at least Min Speed - and it gives out after Wall Run Max Time.
- **Climb Ladder** (`speed: float`) - Drives the host up or down the ladder at this speed, from the up/down controls (or the AI axis). It writes the vertical speed outright, so gravity is off for as long as you keep calling it.
- **Vault Over** (`duration: float`) - Carries the host forward over the obstacle in this many seconds. Nothing else moves it while the vault runs, and On Vaulted fires on the far side.
- **Crouch** - Crouches: the host's first collision shape is swapped for a copy scaled to Crouch Scale, kept standing on the same feet. The original is put back by Stand, so the shape in your scene is never edited.
- **Stand** - Stands back up and puts the original collision shape back exactly as it was.
- **Swim** (`gravity_percent: float, drag: float`) - Swimming instead of falling: only this percentage of the kit's gravity still pulls, and the host sheds this percentage of its speed every physics frame (10 is the classic 0.9 damping). Call it every frame while in water.
- **Float** (`buoyancy: float`) - Buoyancy: pushes the host upward in proportion to how deep under the surface it is, so it bobs up and settles at the water line instead of sinking. Call it every frame together with Swim.

#### Expressions
- **Water Depth** - How far below the water line the host is, in metres (0 out of water or at the surface).

### TweenBehavior (`res://eventsheet_addons/tween/tween_behavior.gd`)
@ace_tags(motion, juice) @ace_category("Tween") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Tween Finished**

#### Conditions
- **Is Tweening**

#### Actions
- **Tween Property** (`property_path: String, final_value: float, duration: float`) - Tweens any host property (e.g. position:x) to a value.
- **Tween Position** (`x: float, y: float, duration: float`) - Moves the host to (x, y).
- **Tween Scale** (`amount: float, duration: float`) - Scales the host uniformly.
- **Tween Rotation** (`degrees: float, duration: float`) - Rotates the host to the given degrees.
- **Tween Alpha** (`alpha: float, duration: float`) - Fades the host's modulate alpha.
- **Stop Tweens** - Kills the running tween (host stays where it is).
- **Tween Property Along Curve** (`property_path: String, final_value: float, seconds: float, curve: Curve, mode: String, from_value: float, to_value: float`) - Tweens a number property along a Curve file you own, in one of four readings: the curve as the value, added to where the property was, from there to a destination, or the curve's 0 to 1 remapped between two numbers. The value the property had before the first of these touched it is remembered, so Tween Property Back can return to it. The words for mode are the constants MODE_ABSOLUTE, MODE_RELATIVE, MODE_TO_DESTINATION, MODE_REMAP.
- **Tween Property And Wait** (`property_path: String, final_value: float, seconds: float, curve: Curve, mode: String, from_value: float, to_value: float`) - The same curve tween, waited on: the rows under it run when the property has arrived. Use it to write a beat as one column of rows instead of a timer guessed to match. The words for mode are the constants MODE_ABSOLUTE, MODE_RELATIVE, MODE_TO_DESTINATION, MODE_REMAP.
- **Tween Property Back** (`property_path: String, seconds: float`) - Returns a property to the value it held before the first curve tween touched it, over the behavior's own transition and easing. A lid that opened closes with the same number nobody had to type twice.

### UHTNPlanner (`res://eventsheet_addons/uhtn_planning/uhtn_planning_behavior.gd`)
@ace_tags(ai, planning, utility) @ace_category("UHTN Planning") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Task Started** (`task_name: String`)
- **On Plan Complete**
- **On Plan Failed**
- **On Plan Loaded** (`plan_name: String`)

#### Conditions
- **Plan Resource Is Valid** (`resource: Resource`) - Whether a UHTNPlanResource has nothing Validate Plan Resource would report.
- **Has Plan**
- **Current Task Is** (`task_name: String`)

#### Actions
- **Set World State** (`key: String, value: Variant`) - Writes a fact - preconditions and scorer inputs read it.
- **Clear World State** (`key: String`) - Removes a world-state key.
- **Add Primitive Task** (`task_name: String`) - Registers a leaf task your sheet executes directly.
- **Add Compound Task** (`task_name: String`) - Registers a task that decomposes via methods.
- **Add Method** (`task_name: String, method_id: String, utility: float`) - Adds (or re-scores) a way to accomplish a compound task; the best-ranked applicable method wins.
- **Add Method Condition** (`task_name: String, method_id: String, key: String, op: String, value: Variant`) - A precondition (world-state key, operator, value) the method needs to be chosen.
- **Add Method Subtask** (`task_name: String, method_id: String, subtask: String`) - Appends a subtask (primitive or compound) to a method, in order.
- **Add Scorer Input** (`scorer_id: String, input_key: String, curve: String, weight: float, center: float, slope: float`) - Feeds a world-state key through a response curve (linear / inverse / quadratic / inverse_quadratic / logistic / threshold / bell) into a named scorer. A scorer is the weighted average of its inputs.
- **Set Method Scorer** (`task_name: String, method_id: String, scorer_id: String`) - Binds a utility scorer to a method - the method is then ranked by the scorer's LIVE value at plan time instead of its fixed utility.
- **Clear Task Network** - Wipes all tasks, methods, and scorers (keeps world state).
- **Load Plan Resource** (`resource: Resource`) - Loads a UHTNPlanResource (.tres): its tasks, methods, preconditions, and scorer inputs replace the current network, and its root task becomes the goal. Fires On Plan Loaded.
- **Request Plan** - Decomposes the root task into a plan (best-ranked methods win) and starts the first task.
- **Mark Task Complete** - Advances to the next task, or fires On Plan Complete at the end.
- **Mark Task Failed** - Re-plans from the root (or fires On Plan Failed if auto-replan is off).
- **Force Task** (`task_name: String`) - Pushes a task to the front of the plan and starts it - the scripted-override escape hatch (cutscene beats, staggers).
- **Invalidate Plan** - Drops the current plan so the next Request Plan rebuilds it.

#### Expressions
- **Validate Plan Resource** (`resource: Resource`) - Checks a UHTNPlanResource and returns each problem, one per line, or nothing when it is clean: a condition naming a way that does not exist, a step that is no task, a scorer with no inputs, a root task that is not in the plan. Load Plan Resource warns with the same words.
- **Current Task**
- **Plan Length**
- **Plan Task At** (`index: int`)
- **World Value** (`key: String`)
- **Scorer Value** (`scorer_id: String`)

### UpgradesAddon (`res://eventsheet_addons/upgrades/upgrades_addon.gd`)
@ace_tags(incremental, idle, upgrade) @ace_category("Upgrades") @ace_requires(SkillTreeResource) @ace_version(1.0.0)

#### Triggers
- **On Upgrade Bought**
- **On Purchase Failed**
- **On Skill Unlocked**
- **On Unlock Refused**

#### Conditions
- **Is Maxed** (`id: String`) - Whether an upgrade is at its max level.
- **Owns** (`id: String`) - Whether an upgrade has at least one level.
- **Purchase Succeeded** - Whether the last Try Purchase went through (read it right after, or in On Upgrade Bought).
- **Is Unlocked** (`id: String`) - Whether a skill has been taken at least once - the perk test a game asks wherever the perk matters.
- **Can Unlock** (`id: String`) - Whether every skill this one requires is unlocked, it is not already capped, and the points are there.
- **Can Afford** (`id: String`) - Whether the unspent points cover this skill's cost, ignoring its prerequisites.
- **Requires** (`id: String, required_id: String`) - Whether the tree says this skill needs that one unlocked first.

#### Actions
- **Define Upgrade** (`id: String, base_cost: float, cost_growth: float, max_level: int, per_level: float, mode: String, tag: String`) - Creates (or resets) an upgrade: base cost, cost growth per level, max level (-1 = unlimited), effect per level, mode ("add" or "mult"), and a tag to group it for Total Multiplier / Total Bonus.
- **Set Effect** (`id: String, per_level: float, mode: String`) - Retunes an existing upgrade's per-level effect and mode without touching its level (for live balancing).
- **Try Purchase** (`id: String, budget: float`) - Buys the next level if `budget` covers Cost Of and it is not maxed. On success records Last Cost and fires On Upgrade Bought (Spend Last Cost from your wallet); otherwise fires On Purchase Failed. Never touches the wallet itself.
- **Grant Level** (`id: String`) - Adds one free level (a reward), up to the max. No cost, no budget check.
- **Set Level** (`id: String, level: int`) - Forces an upgrade's level (for a load or cheat), clamped to 0 and the max.
- **Reset** - Sets every upgrade back to level 0 (keeps the definitions) - for a prestige wipe.
- **Load Skill Tree** (`tree: Resource`) - Points the tree words at a SkillTreeResource (.tres). Clears whatever was unlocked and hands the asset's Starting Points to the points counter, so one row opens a fresh tree.
- **Set Skill Points** (`points: int`) - Forces the unspent skill points to a value (for a load or a cheat). Clamped at 0.
- **Earn Skill Points** (`points: int`) - Adds skill points - the level-up reward. Goes into the Currency Ledger account when one was named.
- **Use Points Account** (`account_id: String`) - Keeps skill points in a Currency Ledger account of this id instead of here, so the HUD, the save file and the shop all read one balance. Blank goes back to the built-in counter.
- **Apply Grants To** (`stats: Node`) - Names the node whose StatForge stack an unlocked skill's grants are applied to, and re-applies everything already unlocked. Without it a tree still unlocks - it just grants nothing.
- **Unlock** (`id: String`) - Takes one level of a skill: spends its cost, records the level, applies its grants and fires On Skill Unlocked. Refuses (On Unlock Refused) when a required skill is still locked, the skill is capped, or the points are short.
- **Respec** - Refunds every point spent on the tree, clears every unlock and takes back every grant it applied - one action, so a respec button is one row.

#### Expressions
- **Cost Of** (`id: String`) - The next level's price (-1 if maxed or undefined).
- **Level Of** (`id: String`) - An upgrade's current level.
- **Max Level Of** (`id: String`) - An upgrade's max level (-1 = unlimited).
- **Effect Of** (`id: String`) - An upgrade's current stacked effect (level*per_level for add mode, per_level^level for mult mode).
- **Total Multiplier** (`tag: String`) - The product of every mult-mode upgrade sharing this tag (1.0 if none) - multiply production by it.
- **Total Bonus** (`tag: String`) - The sum of every add-mode upgrade sharing this tag (0.0 if none) - add it to a base value.
- **Last Cost** - What the last Try Purchase cost - Spend this from your wallet.
- **Last Upgrade** - The id of the last upgrade bought or failed (read in the trigger).
- **Upgrade Count** - How many upgrades are defined.
- **Skill Points** - The unspent skill points - the number a tree screen's "points left" label shows.
- **Skill Cost** (`id: String`) - What one level of a skill costs in points (0 when the id is not in the tree).
- **Skill Level** (`id: String`) - How many levels of a skill are unlocked (0 = locked).
- **Skill Max Level** (`id: String`) - How many levels a skill can take (1 for a one-off perk).
- **Skill Name** (`id: String`) - A skill's readable name from the asset ("" when the id is not in the tree).
- **Skill Requires** (`id: String`) - The ids a skill needs first, comma-separated as the asset wrote them ("" for a root skill).
- **Skill Grants** (`id: String`) - What a skill grants, as the asset's own words - the line a tree screen shows on hover.
- **Skill Column** (`id: String`) - A skill's column on a tree screen, or -1 when the asset leaves the layout to the screen.
- **Skill Row** (`id: String`) - A skill's row on a tree screen, or -1 when the asset leaves the layout to the screen.
- **Skill Depth** (`id: String`) - How many prerequisites deep a skill sits - 0 for a root, 1 for its children, and so on. A screen with no column/row in its asset lays the tree out by this.
- **Skill Id At** (`index: int`) - The skill id at a position in the asset's own order ("" out of range) - what a screen walks to build its nodes.
- **Skill Count** - How many skills the loaded tree holds (0 when none is loaded).
- **Unlocked Count** - How many skills have at least one level - the "12 of 30" a tree screen prints.
- **Last Skill** - The skill Unlock last touched - read it inside On Skill Unlocked or On Unlock Refused.
- **Tree Name** - The loaded tree's readable name ("" when none is loaded) - a tree screen's title.

### UtilityBrain (`res://eventsheet_addons/utility_ai/utility_ai_addon.gd`)
@ace_tags(ai, decision) @ace_category("Utility AI") @ace_version(1.0.0)

#### Triggers
- **On Decision Made**
- **On Action Started**
- **On Action Changed**
- **On Action Completed**
- **On Action Interrupted**
- **On Cooldown Started**
- **On Cooldown Ended**
- **On No Valid Action**

#### Conditions
- **Is Running** (`action_name: String`) - Whether the brain's current action is this one.
- **Has Action** (`action_name: String`) - Whether an action is registered on this brain.
- **Is Action Enabled** (`action_name: String`) - Whether an action is registered and enabled.
- **Is On Cooldown** (`action_name: String`) - Whether an action is currently cooling down.
- **Was Last Action** (`action_name: String`) - Whether the previous action (before the current one) was this one - for anti-repeat / transition logic.
- **Is Idle** - Whether the brain has no current action (nothing chosen yet, or the last evaluation found none valid).

#### Actions
- **Add Action** (`action_name: String, cooldown: float, interruptible: bool, priority: float`) - Registers a candidate action the brain can choose. cooldown = seconds it rests after Mark Action Complete (0 = none); interruptible = whether Interrupt can cancel it; priority = an overall weight multiplier (1 = normal).
- **Add Consideration** (`action_name: String, input_key: String, curve: String, weight: float, curve_center: float, curve_slope: float`) - Adds a scoring factor to an action: it reads a world-state input (0-1) and maps it through a response curve to a 0-1 score. An action's considerations all multiply together, so any near-zero factor vetoes it. weight sharpens (>1) or softens (<1) this factor; center + slope tune the logistic / threshold / bell curves. The words for curve are the constants CURVE_LINEAR, CURVE_INVERSE, CURVE_QUADRATIC, CURVE_INVERSE_QUADRATIC, CURVE_LOGISTIC, CURVE_THRESHOLD, CURVE_BELL.
- **Remove Action** (`action_name: String`) - Removes an action (and any cooldown on it). Clears the current action if it was the one running.
- **Set Action Enabled** (`action_name: String, enabled: bool`) - Enables or disables an action without removing it (a disabled action is never chosen).
- **Set Input** (`key: String, value: float`) - Writes a world-state value considerations read by key (usually normalized 0-1, e.g. hp_ratio). Push these right before Evaluate; an unset key reads as 0.
- **Clear Inputs** - Clears all world-state inputs on this brain.
- **Evaluate** - Scores every enabled, off-cooldown action from the current world state and picks a winner. Fires On Decision Made (plus On Action Changed + On Action Started when the choice changes), or On No Valid Action if nothing clears the minimum score. Call it on a timer or after a stimulus.
- **Force Action** (`action_name: String`) - Overrides the decision and starts an action directly (fires On Decision Made + On Action Started). Use it for cutscenes, scripted beats, or an emergency fallback, then return to Evaluate.
- **Mark Action Complete** - Marks the running action finished: fires On Action Completed, starts its cooldown if it has one, then re-evaluates. Call it when your gameplay finishes performing the action (it already re-evaluates, so do not also call Evaluate).
- **Interrupt Action** - Stops the running action if it is interruptible (fires On Action Interrupted) and re-evaluates. A non-interruptible action is left alone.
- **Set Action Cooldown** (`action_name: String, seconds: float`) - Starts (or, with seconds <= 0, clears) a cooldown on an action - so it cannot be chosen until the timer expires. Fires On Cooldown Started.
- **Clear Cooldowns** - Clears every active cooldown on this brain (e.g. a refresh powerup).

#### Expressions
- **Current Action** - The id of the action running now ("" if none).
- **Previous Action** - The id of the action that ran before the current one.
- **Decision Score** - The winning action's score from the most recent Evaluate.
- **Action Score** (`action_name: String`) - An action's score from the most recent Evaluate (0 if it was not scored).
- **Action History** (`index: int`) - A past action by index, most-recent first (0 = current). "" past the end.
- **Action Count** - How many actions are registered on this brain.
- **Cooldown Remaining** (`action_name: String`) - Seconds left on an action's cooldown (0 if not cooling down).
- **Cooldown Action** - The action whose cooldown just started or ended (inside On Cooldown Started / On Cooldown Ended).
- **Get Input** (`key: String`) - The current value of a world-state input (0 if unset).

### VectorShape2D (`res://eventsheet_addons/vector_shapes/vector_shape_2d.gd`)

#### Conditions
- **Shape Is Tethered** - True while the shape is running between two nodes that both still exist.
- **Ring Is Full** - True while a Disc's arc goes the whole way round - the cooldown that has finished, the wheel that is charged.
- **Shape Is Visible** - True while the shape is drawn at all: visible in the tree, and not fully transparent.
- **Shape Style Is** (`style_file: ShapeStyle`) - True while the shape is wearing that exact Shape Style file - the test a row makes before re-skinning, and the one an exception is written against.
- **Point Is Inside Shape** (`point: Vector2`) - True when a point (in world coordinates) lands inside the shape - inside the outline for a filled one, within half a thickness of the line otherwise. The pick test for a shape you can click, with no collision body under it.

#### Actions
- **Set Thickness** (`value: float, unit: String`) - Sets how wide the shape's stroke is. The unit is the one you typed the number in: pixels and world units are the same in Godot's 2D, and a screen unit is a whole viewport width, so a line set in screen units keeps its weight on every phone. The field itself always stores pixels.
- **Set Shape Colour** (`colour: Color`) - Sets the shape's main colour - the whole of it in single mode, and the first end of the blend in every other mode.
- **Set Shape Colour From Palette** (`palette: Resource, colour_set: String, role: String`) - Sets the shape's main colour to one role of a colour palette - Danger, Safe - from the colour set you name, so one row draws the right colour for every kind of colour vision. An empty set name uses the first set. Anything the palette does not have leaves the colour as it is and says so once in the Output panel.
- **Set Colours** (`from_colour: Color, to_colour: Color`) - Sets both ends of a two-colour shape at once, and switches a single-colour one to that mode: a line that goes red to transparent, an arc that goes danger to healthy along its sweep.
- **Set Gradient** (`gradient_resource: Gradient`) - Hands the shape a Gradient resource and switches it to the gradient mode - the whole ramp, shaped in Godot's own gradient editor and re-used by every shape that points at it.
- **Set Fill** (`filled: bool`) - Fills the shape, or leaves it as an outline. A filled shape draws its border rather than its stroke, so the two can never sit a pixel apart.
- **Set Dashes** (`count: int, spacing: float, style: String`) - Sets the dash pattern in one row: how many dashes fit the shape however long it is, how much of each period is gap, and which of the three ends the dashes wear.
- **Set Dash Offset** (`offset: float`) - Moves the dash pattern along the shape without changing it. Whole numbers land where they started, so an offset that has been scrolling for an hour is still in step.
- **Scroll Dashes** (`patterns_per_second: float`) - Marches the dashes at so many patterns per second - the ants around a selection, the footprint that says "placing". A speed of 0 stops them and parks the tick with them, so a stopped shape costs nothing per frame.
- **Fade Shape Over** (`to_alpha: float, seconds: float`) - Fades the shape's colour to an alpha over a number of seconds - the one animation worth a verb, since every other field is an ordinary property a Tween Property row already drives.
- **Set Shape Points** (`new_points: Array`) - Replaces a Polygon's or a Polyline's points with a list of positions in the shape's own coordinates - a drawn route, a hull worked out at run time, an outline read from data.
- **Set Shape Radius** (`new_radius: float`) - Sets the radius of a Disc or a Regular Polygon - the one number a ring, a pie and a hexagon are all sized by.
- **Set Shape Sides** (`count: int`) - Sets how many sides a Regular Polygon has: three is a triangle, six a hexagon, and a high number is a circle drawn the expensive way (a Disc is the cheap one).
- **Set Arc** (`from_degrees: float, to_degrees: float`) - Sets a Disc's sweep, in degrees: 0 to 360 is the whole disc, and anything less is the pie or the arc a cooldown, a vision cone or a health ring is drawn as.
- **Apply Shape Style** (`style_file: ShapeStyle`) - Puts a Shape Style file into the shape's Style slot: its thickness, caps, colours, dashes and blend are read from that file from now on. An empty slot hands the shape its own fields back.
- **Apply Shape Style To Group** (`group_name: String, style_file: ShapeStyle`) - Puts one Shape Style file into every shape in a group at once - the whole HUD re-skinned from one file, which is what a style is for.
- **Tether Between** (`first: Node2D, second: Node2D`) - Runs the shape between two nodes and keeps it there: its start follows the first, its end follows the second, and it redraws only on the frames one of them actually moved. The leash, the grapple rope, the wire between a machine and its switch.
- **Untether** - Lets go of both nodes. The shape stays exactly where the last frame left it, and its tick parks.
- **Fill Ring To** (`fraction: float`) - Sweeps a Disc's arc to a fraction of the way round - 0 is empty, 1 is the whole ring. The cooldown, the stamina wheel, the loading circle, in one row per frame.
- **Follow Cursor** (`snap_to: float`) - Puts the shape under the pointer every frame, snapped to a grid of that many pixels (0 for no snap) - the placement footprint, the brush outline, the target marker. Stop Following ends it and parks the tick.
- **Stop Following** - Stops the shape following the pointer. It stays where it was left.
- **Fit Around** (`node: Node2D, margin: float`) - Sizes the shape to what a node covers, plus a margin, and centres it on it - the selection box round a picked unit, the highlight round a card, the ring round a building.
- **Show For** (`seconds: float`) - Shows the shape and hides it again after so many seconds - the hit marker, the ping, the flash of a footprint that says "placed".

#### Expressions
- **Point Along Shape At** (`fraction: float`) - The point a fraction of the way along the shape's outline, in the shape's own coordinates - 0 is the start, 0.5 the middle, 1 the end. Where to put a marker on a route, a spark on a wire, a label on a border.
- **Shape Length** - How long the shape's outline is, in pixels - the length a dash pattern is fitted into, and the number a "walk along it" row divides by.
- **Shape Area** - How much area the shape covers, in square pixels. A shape that is only a line covers none.

### VectorShape3D (`res://eventsheet_addons/vector_shapes/vector_shape_3d.gd`)

#### Conditions
- **Shape Is Visible** - True while the shape is drawn at all: visible in the tree, and not fully transparent.
- **Point Is Inside Shape** (`point: Vector3`) - True when a point (in world coordinates) lands inside the shape, read on the shape's own plane - inside the outline for a filled one, within half a thickness of the line otherwise. The pick test for a shape you can click, with no collision body under it.

#### Actions
- **Set Thickness** (`value: float, unit: String`) - Sets how wide the shape's stroke is, and what the number means. In world units it is the node's own units, so a rope five centimetres thick is 0.05; in screen units it is pixels, and the shape keeps that weight however far away the camera gets - which is what a range ring or a gizmo line wants. The words for unit are the constants UNIT_WORLD, UNIT_SCREEN.
- **Set Geometry** (`mode: String`) - Sets which of the three forms the shape takes: flat on its own plane, always turned to face the camera, or real geometry a light and a depth buffer treat like anything else in the scene.
- **Set Shape Colour** (`colour: Color`) - Sets the shape's main colour - the whole of it in single mode, and the first end of the blend in every other mode.
- **Set Shape Colour From Palette** (`palette: Resource, colour_set: String, role: String`) - Sets the shape's main colour to one role of a colour palette - Danger, Safe - from the colour set you name, so one row draws the right colour for every kind of colour vision. An empty set name uses the first set. Anything the palette does not have leaves the colour as it is and says so once in the Output panel.
- **Set Colours** (`from_colour: Color, to_colour: Color`) - Sets both ends of a two-colour shape at once, and switches a single-colour one to that mode: a rope that goes bright at the hand and dark at the anchor, an arc that goes danger to healthy along its sweep.
- **Set Gradient** (`gradient_resource: Gradient`) - Hands the shape a Gradient resource and switches it to the gradient mode - the whole ramp, shaped in Godot's own gradient editor and re-used by every shape that points at it.
- **Set Fill** (`filled: bool`) - Fills the shape, or leaves it as an outline. A filled shape draws its border rather than its stroke, so the two can never sit a unit apart.
- **Set Dashes** (`count: int, spacing: float, style: String`) - Sets the dash pattern in one row: how many dashes fit the shape however long it is, how much of each period is gap, and which of the three ends the dashes wear. The words for style are the constants STYLE_PLAIN, STYLE_ANGLED, STYLE_ROUNDED.
- **Set Dash Offset** (`offset: float`) - Moves the dash pattern along the shape without changing it. Whole numbers land where they started, so an offset that has been scrolling for an hour is still in step.
- **Scroll Dashes** (`patterns_per_second: float`) - Marches the dashes at so many patterns per second - the ants around a placement ring, the rope that says "pulling". A speed of 0 stops them and parks the tick with them, so a stopped shape costs nothing per frame.
- **Fade Shape Over** (`to_alpha: float, seconds: float`) - Fades the shape's colour to an alpha over a number of seconds - the one animation worth a verb, since every other field is an ordinary property a Tween Property row already drives.
- **Set Shape Points** (`new_points: Array`) - Replaces a Polygon 3D's or a Polyline 3D's points with a list of positions in the shape's own coordinates - a route worked out at run time, a hull, an outline read from data.
- **Set Shape Radius** (`new_radius: float`) - Sets the radius of a Disc 3D, a Regular Polygon 3D, a Sphere, a Cone or a Torus - the one number a ring, a hexagon and a ball are all sized by.
- **Set Shape Sides** (`count: int`) - Sets how many sides a Regular Polygon 3D has: three is a triangle, six a hexagon, and a high number is a circle drawn the expensive way (a Disc 3D is the cheap one).
- **Set Arc** (`from_degrees: float, to_degrees: float`) - Sets a Disc 3D's sweep, in degrees: 0 to 360 is the whole disc, and anything less is the pie or the arc a cooldown, a scanning cone or a range wedge is drawn as.

#### Expressions
- **Shape Length** - How long the shape's outline is, in the node's own units - the length a dash pattern is fitted into, and the number a "walk along it" row divides by.
- **Shape Area** - How much area the shape covers on its own plane, in square units. A shape that is only a line covers none.

### VirtualCursor (`res://eventsheet_addons/virtual_cursor/virtual_cursor_behavior.gd`)
@ace_category("Virtual Cursor") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Interact Pressed** (`id: String`)
- **On Interact Released** (`id: String`)
- **On Layout Edge Hit**
- **On Cursor Arrived**
- **On Homing Target Entered**
- **On Homing Target Exited**
- **On Homing Snapped**
- **On Solid Hit**
- **On Bounce**

#### Conditions
- **Is Interact Held** (`id: String`)
- **Is Moving**
- **Is In Homing Range**
- **Is Blocked**
- **Is Enabled**
- **Is Ignoring Input**
- **Is Hovering** (`target: Node2D`)

#### Actions
- **Press Interact** (`id: String`) - Marks a named interact button held and fires On Interact Pressed.
- **Release Interact** (`id: String`) - Marks a named interact button released and fires On Interact Released.
- **Simulate Interact** (`id: String`) - Fires a press+release of a named button in one tick.
- **Set Max Speed** (`speed: float`) - Sets the max cursor speed (px/s).
- **Set Acceleration** (`rate: float`) - Sets the speed-up rate while an axis is held.
- **Set Deceleration** (`rate: float`) - Sets the slow-down rate when the axis is released.
- **Set Velocity** (`vel_x: float, vel_y: float`) - Sets the cursor velocity directly.
- **Simulate Direct Mouse Position** (`target_x: float, target_y: float`) - Teleports the cursor to a position, reporting the implied velocity.
- **Simulate Mouse** (`target_x: float, target_y: float, smoothing: float`) - Drives the cursor toward a target with smoothing (mouse-follow).
- **Simulate Axis** (`x: float, y: float`) - Feeds an analog axis for this tick (accel/decel applies).
- **Simulate Control** (`direction: int`) - Feeds a cardinal direction (0 up, 1 down, 2 left, 3 right) for this tick.
- **Set Homing Enabled** (`is_enabled: bool`) - Turns the homing magnet on/off.
- **Set Homing Mode** (`mode: int`) - 0 steer, 1 snap-radius, 2 snap-overlap.
- **Set Homing Radius** (`radius: float`) - Sets the homing engagement radius.
- **Set Homing Strength** (`strength: float`) - How strongly the cursor is pulled toward a homing target (0..1).
- **Add Homing Target** (`target: Node2D`) - Registers a node as a homing target.
- **Remove Homing Target** (`target: Node2D`) - Unregisters a homing target.
- **Clear Homing Targets** - Removes every homing target.
- **Add Solid** (`target: Node2D`) - Registers a node as a tracked solid (for SolidUID reporting).
- **Remove Solid** (`target: Node2D`) - Unregisters a tracked solid.
- **Clear Solids** - Clears the tracked-solids list.
- **Set Solid Collision** (`is_enabled: bool`) - Toggles solid push-out via move_and_slide.
- **Set Allow Sliding** (`state: bool`) - Slide along solids (true) or hard-stop (false).
- **Set Bounce** (`mode: int`) - 0 none, 1 solids, 2 constraints, 3 both.
- **Set Direction Mode** (`mode: int`) - 0 up/down, 1 left/right, 2 four-way, 3 eight-way.
- **Set Default Controls** (`state: bool`) - Read ui_left/right/up/down each tick.
- **Set Enabled** (`is_enabled: bool`) - Master on/off.
- **Set Ignoring Input** (`state: bool`) - Ignore all input while true (movement decays to zero).
- **Set Constrain To Layout** (`is_enabled: bool`) - Clamp the cursor inside the bounds.
- **Set Constraint Bounds** (`left: float, top: float, right: float, bottom: float`) - Sets explicit clamp bounds (all-zero clears them, falling back to the viewport).
- **Set Hover Mode** (`mode: int`) - 0 point (origin inside shape), 1 overlap (shapes overlap).

#### Expressions
- **Cursor X**
- **Cursor Y**
- **Speed**
- **Velocity X**
- **Velocity Y**
- **Moving Angle**
- **Axis X**
- **Axis Y**
- **Max Speed**
- **Hovered UID**
- **Homing Target UID**
- **Homing Target Dist**
- **Count Homing Targets**
- **Bounce Mode**

### WaveBehavior (`res://eventsheet_addons/wave/wave_behavior.gd`)
@ace_tags(effects, shader, juice, visual) @ace_category("Wave") @ace_expose_all(node) @ace_version(1.0.0)

#### Conditions
- **Is Waving** - True while the picture is still moving.

#### Actions
- **Wave** (`strength: float = 0.03, seconds: float = 0.4`) - Eases the ripple in to the given strength. Strength is a share of the picture's width: 0.01 is a shimmer, 0.05 is water, 0.15 is a hallucination.
- **Settle** (`seconds: float = 0.4`) - Eases the ripple back out to still. A ripple stopped instantly snaps the picture sideways, which is why this takes a time rather than a switch.

#### Expressions
- **Wave Strength** - How hard the ripple is pushing right now, as a share of the picture's width.

### WeaponKit (`res://eventsheet_addons/weapon_kit/weapon_kit_behavior.gd`)
@ace_tags(combat, shooter) @ace_category("Weapon") @ace_expose_all(node) @ace_version(1.0.0)

#### Triggers
- **On Fire**
- **On Empty**
- **Reload Started**
- **On Reload Complete**

#### Conditions
- **Is Full**
- **Is Reloading**

#### Actions
- **Fire** - Fires if ready (not reloading, off cooldown, has ammo). In burst mode it kicks off a burst; if the magazine is empty it triggers On Empty (and auto-reloads when enabled).
- **Reload** - Starts a timed reload (if not full and reserve has rounds).
- **Cancel Reload** - Aborts an in-progress reload (no ammo gained).
- **Instant Reload** - Refills the magazine immediately (no reload time).
- **Add Ammo** (`amount: int`) - Adds rounds straight to the magazine (capped at the magazine size).
- **Add Reserve Ammo** (`amount: int`) - Adds spare rounds to the reserve pool (e.g. an ammo pickup).
- **Set Fire Rate** (`rate: float`) - Changes the shots-per-second.
- **Set Fire Mode** (`mode: int`) - 0 = single, 1 = auto, 2 = burst.
- **Set Magazine Size** (`size: int`) - Changes the magazine size.
- **Claim Shot** (`shot: Node`) - Marks a round this weapon just sent out as belonging to the weapon. Drop it beside the spawn inside On Fire: friendly fire is then refused by Hit Is Not My Owner, and Take Damage From credits the kill to whoever the weapon itself belongs to rather than to the bullet.

### WrapBehavior (`res://eventsheet_addons/wrap/wrap_behavior.gd`)
@ace_tags(movement, screen) @ace_category("Wrap") @ace_version(1.0.0)

#### Triggers
- **On Wrapped** (`side: String`)

#### Actions
- **Set Wrap Enabled** (`enabled: bool`) - Turns wrapping on or off at runtime.
- **Set Custom Wrap Bounds** (`x: float, y: float, width: float, height: float`) - Sets the custom rectangle (world-space pixels) and switches wrapping to it - your arena's edges.
- **Set Wrap Axes** (`horizontal: bool, vertical: bool`) - Chooses which axes wrap (horizontal: left/right edges, vertical: top/bottom).
- **Set Wrap Extents** (`new_half_width: float, new_half_height: float`) - Sets the host's half-size (half the sprite's width and height) used by the fully-outside test.
- **Set Wrap Space** (`space: String`) - Switches what the host wraps around: the on-screen camera view, or the custom rectangle.
- **Set Circle Wrap Bounds** (`center_x: float, center_y: float, radius: float`) - Sets a CIRCULAR wrap constraint (world-space center + radius) and switches to it: fully outside the circle teleports to the antipode - a round arena in one action.

## Built-in vocabulary

Every action, condition and expression the picker offers with no pack enabled,
grouped by the module that authors it. Deprecated ones are marked - they still
compile, but the picker hides them.

### Ajax (`res://addons/eventforge/registration/modules/ajax_aces.gd`)
the AJAX object (asking a server for something, and sending it something).

#### Conditions
- **Request Succeeded** (`result: String`) - True when the request reached the server and came back. Invert it for the early return every handler starts with.
- **Status Is OK** (`code: String`) - True when the server answered 200. A request can succeed and still be answered with a 404.

#### Actions
- **Request** (`node: String, url: String`) - Asks a server for something. The answer arrives on the request node's completed signal, not on this row.
- **Post** (`node: String, data: String, url: String`) - Sends something to a server. The answer arrives the same way a Request's does.
- **Cancel Request** (`node: String`) - Stops a request that is still in flight. Safe to call when nothing is in flight.

#### Expressions
- **Last Data** (`body: String`) - The answer that just arrived, as text. Feed it to JSON Parse when the server speaks JSON.

### Animation Player (`res://addons/eventforge/registration/modules/animation_player_aces.gd`)
Animation control vocabulary (drive an AnimationPlayer from events).

#### Triggers
- **On Animation Frame** (`animation: String, frame: String`) - Runs the moment a sprite animation reaches one frame of one clip - the hit frame, the footstep, the frame a shell drops on. Applying it adds the clip-and-frame question as a condition you can see and edit.
- **On Animation Event** (`event_name: String`) - Runs when an animation's method track reaches its key. The track calls a function by name and this event IS that function, so the animation and the sheet meet without a signal in between - name the event here and call the same name from the track.
- **On State Entered** - Runs the moment the state machine enters a state, with the state's name handed to the event. The state machine's own answer to "the swing has started" - no polling, no per-frame question. This is the tree's ROOT state machine: a machine nested inside another one is not reached.
- **On State Left** - Runs the moment the state the machine was in finishes, with its name handed to the event - the recovery that begins when the swing ends. This is the tree's ROOT state machine: a machine nested inside another one is not reached.
- **On Animation Reached Marker** (`animation: String, marker: String`) - Runs on the one frame a clip's play head crosses a named moment on its timeline - the frame the hit lands on. Applying it adds the crossing as a condition you can see and edit, so the moment is a row rather than a number nobody can find.

#### Conditions
- **Has Animation** (`animation: String, target: String`) - True when this player owns a clip by that name - guard a Play so a missing animation never errors.
- **Is Playing** (`target: String`) - True while this animation player is running an animation.
- **Current State Is** (`state: String, target: String`) - True while a blend tree's state machine is in the named state - what a landing recovery or an attack window branches on. This is the tree's ROOT state machine: a machine nested inside another one is not reached.
- **Is Between** (`animation: String, from_time: String, to_time: String, target: String`) - True while the play head is inside a slice of one clip - the cancel window a follow-up move is allowed in, the active frames a hit counts on.
- **Is Animation Frame** (`animation: String, frame: String, target: String`) - True when a sprite is showing one particular frame of one particular clip - the question under On Animation Frame, on its own for a per-tick check.
- **Reached Marker** (`animation: String, marker: String, target: String`) - True once a clip's play head has passed a named moment on its timeline - the frame the hit lands on, in the only form a keyframed animation has. Retiming the moment in the Animation panel moves it; the row does not change.
- **Is In Any State** (`states: String, target: String`) - True while the state machine is in ANY of the states listed - the attack that may start from a stand or a run, the interrupt that only some states allow. The single-state question already ships beside it. This is the tree's ROOT state machine: a machine nested inside another one is not reached.
- **Just Reached Marker** (`animation: String, marker: String, target: String`) - True on the ONE frame the play head crosses a named moment, and false on every frame after it - the difference between "the hit has landed" and "the hit landed a while ago". Reached Marker beside it stays true for the rest of the clip, which is the right question for a window rather than for a moment.

#### Actions
- **Set Animation Speed** (`scale: float, target: String`) - Scales how fast every animation on this player runs - slow-mo a death, speed up a fast-forward. 0 freezes it in place.
- **Seek Animation** (`time: float, target: String`) - Jumps the play head to a time in seconds (and updates the pose immediately) - scrub, restart from a beat, or sync to another clock.
- **Queue Animation** (`animation: String, target: String`) - Lines up an animation to play automatically when the current one ends - combo chains, or dropping back to idle after an attack, without a timer.
- **Pause Animation** (`target: String`) - Freezes the animation at its current position (Play resumes from here) - a hit-pause on a specific frame, or a photo mode.
- **Set Current Animation** (`animation: String, target: String`) - Switches which clip is current (assigning it starts it) - a direct set when you don't need Play's blend arguments.
- **Set Flipped** (`flipped: String, target: String`) - Turns this sprite upside down, or back the right way up.
- **Set Image** (`path: String, target: String`) - Shows a different image on this sprite.
- **Play One-Shot Animation** (`name: String, target: String`) - Fires a one-shot animation on a blend tree - a shot, a hit reaction, a wave - over whatever the character is already doing.
- **Pause For** (`seconds: String, target: String`) - Holds THIS animation still for a moment and then lets it run on - the per-object hit-stop, for when only the two characters trading blows should feel it. The wait ignores the game's time scale, so it un-pauses even during a slow-motion.
- **Play Then** (`animation: String, next: String, target: String`) - Plays one animation and lines the next one up behind it - attack then idle, jump then fall. The waiting is the engine's own: the second starts the moment the first finishes, with no timer to keep in step. An animation that LOOPS never finishes, so a chain behind one never comes.
- **Jump To** (`state: String, target: String`) - Puts the state machine into a state at once, ignoring every transition between here and there - a respawn, a cutscene cut, a hard reset. Travel To State is the everyday one; this is the cut. This is the tree's ROOT state machine: a machine nested inside another one is not reached.
- **Set Blend Position** (`space: String, value: Vector2, target: String`) - Moves where a blend space is sampled - the stick's direction into a walk-run-turn space, the aim height into a lean. A one-dimensional space takes a number and a two-dimensional one takes a Vector2; the field lists the spaces the tree really has.
- **Blend Toward** (`space: String, value: Vector2, seconds: String, target: Node`) - The same move, taken over time instead of at once - the stick snaps, the blend should not. A tween on the tree's own parameter, so nothing has to be stepped by hand. Asked again while the last one is still walking, it takes the last one off first: an every-tick row leaves one tween moving the blend, not one per frame all pulling at the same number.
- **Blend Layer** (`layer: String, amount: String, seconds: String, target: Node`) - Mixes a layer in or out over time - the aim pose that fades on when a target is locked, the hurt overlay that fades off. The layer is a Blend2 or an Add2 in the tree, and the amount is 0 for none of it and 1 for all of it. Asked again while the last one is still walking, it takes the last one off first, so a row in a tick event leaves one tween moving the layer rather than one per frame.
- **Set Condition** (`condition: String, value: String, target: String`) - Writes one of the booleans a state machine's transitions advance on - the tree decides WHEN to move, the sheet only says what is true. Set it from a condition row and the transitions the tree was drawn with do the rest.
- **Set Tree Time Scale** (`node: String, scale: String, target: String`) - Slows down or speeds up everything under one TimeScale node in the tree - a slow-motion finish, a hasted character - without touching the game's own clock.
- **Apply Root Motion** (`tree: String, scale: String, target: String`) - Moves and turns this body by whatever the animation's root moved this frame, so an animator's step really steps. Put it in a physics tick, before Move And Slide. The scale is there for the day the animation was authored at the wrong size.
- **Apply Root Motion** (`tree: String, scale: String, target: String`) - Moves and turns this body by whatever the animation's root moved this frame, turned by the way the body is already facing, so an animator's step really steps. Put it in a physics tick, before Move And Slide. The scale is there for the day the animation was authored at the wrong size.

#### Expressions
- **Animation Position** (`target: String`) - How many seconds into the current animation the play head is - sync an effect to a frame or drive a progress bar.
- **Animation Length** (`target: String`) - The current animation's total length in seconds - pair with Animation Position for a normalized 0-to-1 progress.
- **Animation Speed** (`target: String`) - The player's current speed scale (1 = normal).
- **Time In State** (`target: String`) - How many seconds the state machine has been playing its current state - the number a recovery window, a charge-up or a progress bar is measured against. This is the tree's ROOT state machine: a machine nested inside another one is not reached.

### Around Objects (`res://addons/eventforge/registration/modules/around_objects_aces.gd`)
the things AROUND an object: picking, layers and Z order, text, the browser.

#### Conditions
- **Is Platform** (`platform: String`) - True on one named system. For a question about a whole family - every phone, every browser - Is On Mobile and Is On Web are the sturdier ones, because they cover systems added later.
- **Is On Web** - True in a browser build. Hide the quit button, mind that sound and fullscreen need a real click first.
- **Is On Mobile** - True on Android and iOS builds - the switch-to-touch-controls question.
- **Is On Desktop** - True on Windows, macOS and Linux builds.

#### Actions
- **Pick Nearest** (`name: String, list: String, from: String`) - Walks the instances and keeps the one closest to a position - the shape a turret, a homing shot and a "talk to whoever is in front of me" row are all built from. Fills the name you give it, so the rows below can act on the one it found. Nothing is picked when the list is empty, so check the name exists before using it.
- **Pick Farthest** (`name: String, list: String, from: String`) - The other end of Pick Nearest: keeps the instance furthest from a position. Useful for spawning away from the player, retreating, and picking the loneliest of a crowd.
- **Pick A Random One** (`name: String, list: String`) - One instance at random out of the list, named so the rows below can act on it. An empty list has nothing to pick, so check the name exists first.
- **Pick Where** (`name: String, list: String, item: String, test: String`) - Keeps every instance the test holds for - the "pick by comparison" of an event sheet. The result is a list, so the rows below run over what it holds rather than over one instance.
- **Pick First Where** (`name: String, list: String, item: String, test: String`) - Keeps the FIRST instance the test holds for, in the list's own order - the first free slot, the first enemy in range, the oldest bullet still flying. Nothing is picked when none passes, so check the name exists before using it.
- **Pick Last Where** (`name: String, list: String, item: String, test: String`) - Keeps the LAST instance the test holds for, in the list's own order - the newest enemy that is still hurt, the last checkpoint touched, the top card that can be played. Nothing is picked when none passes, so check the name exists before using it.
- **Pick Top** (`name: String, list: String`) - The LAST instance in the list - the newest one when the list is in the order things were made, and the one drawn over the others in a scene's own order.
- **Pick Bottom** (`name: String, list: String`) - The FIRST instance in the list - the oldest one when the list is in the order things were made.
- **Pick By UID** (`name: String, uid_value: String`) - Finds one instance again from the unique id it was remembered by - the way to store "which one" in a variable, a save file or a table. Nothing is found when that instance is gone, so check the name exists before using it.
- **Set Z Order** (`order: String, target: String`) - Where this object draws among the others on its layer: a higher number draws in front. Layers come first - a HUD layer above the world draws over everything in it no matter what the Z orders say.
- **Set Z Order Absolute** (`target: String`) - Makes the Z order count from the layer rather than from this object's parent, so a child no longer inherits where its parent sits.
- **Set Z Order Relative** (`target: String`) - Makes the Z order count from this object's parent - Godot's default, and what you want for a sprite that should move up and down the order with whatever holds it.
- **Move To Top Of Layer** (`target: String`) - Draws this object over every sibling on its layer, without touching any Z order. The card you just picked up, the window you just clicked.
- **Move To Bottom Of Layer** (`target: String`) - Draws this object behind every sibling on its layer - the card you just put down.
- **Move To Layer** (`layer: String, target: String`) - Moves this object onto another layer, keeping where it is on screen. A CanvasLayer is the layer proper (it has its own order and its own visibility); a plain node used to group things works the same way for drawing order.
- **Set Layer Order** (`order: String, target: String`) - Where this whole layer sits among the others: a HUD on a higher layer draws over the world however the world's objects are ordered among themselves.
- **Set Font Size** (`size: String, target: String`) - Sets the size this control draws its text at, over whatever its theme says. Applies to this control only, so a heading and its body can differ without a theme of their own.
- **Set Font Colour** (`colour: String, target: String`) - Sets the colour this control draws its text in, over whatever its theme says - the red of a damage number, the grey of a disabled option.
- **Set Outline Colour** (`colour: String, target: String`) - Sets the colour of the outline around the text. An outline only shows once its SIZE is set too, in the control's theme or its label settings.
- **Set Font** (`font: String, target: String`) - Gives this one control its own font, over whatever its theme says. Drag a .ttf or .otf from the FileSystem to fill it in.
- **Set Word Wrap On** (`target: String`) - Wraps long text onto the next line at word boundaries instead of running off the edge. The box has to have a width for wrapping to have anything to wrap to.
- **Set Word Wrap Off** (`target: String`) - Keeps the text on one line, however long it gets.
- **Go To URL** (`url: String`) - Opens a web address outside the game: a store page, a wiki, a bug form. It leaves the game running, so say where the player is going before you send them there.
- **Request Fullscreen** - Takes the game fullscreen. In a web build a browser only grants this from a real click, which is why it belongs under a button's own event rather than under a timer. In a desktop game use Go Fullscreen, which stays in step with Godot 4.8's Alt+Enter.
- **Leave Fullscreen** - Puts the game back in a window. In a desktop game use Go Windowed, which stays in step with Godot 4.8's Alt+Enter.
- **Alert** (`message: String`) - Shows a plain system message box and waits for the player to dismiss it. It stops everything while it is up, so it is for the one thing that must be read - not for anything the game itself can say.
- **Vibrate** (`milliseconds: String`) - Buzzes a phone or tablet. Does nothing on a desktop, so it is safe to leave in a build that runs on both.

#### Expressions
- **Translated** (`key: String`) - The text a translation key stands for in the game's current language, falling back to the key itself when nothing translates it.

### Array Functional (`res://addons/eventforge/registration/modules/array_functional_aces.gd`)
higher-order + typed-array operations for the "Variables: Array" vocabulary.

#### Conditions
- **Any Match** (`var_name: String, predicate: String, element: String`) - True when AT LEAST ONE element satisfies the test; FALSE for an empty array. The current element is named by the Element field - `x` unless you rename it. Godot's Array.any().
- **All Match** (`var_name: String, predicate: String, element: String`) - True when EVERY element satisfies the test; also TRUE for an empty array (there is nothing that fails). The current element is named by the Element field - `x` unless you rename it. Godot's Array.all().
- **Is Typed** (`var_name: String`) - True when the array is a typed container (e.g. Array[int]) rather than a plain untyped Array. Godot's Array.is_typed().

#### Actions
- **Remove Where** (`var_name: String, predicate: String, element: String`) - Takes every element the test is true for OUT of the array, in place - the dead from a list of enemies, the spent from a list of bullets, the finished from a list of jobs. The current element is named by the Element field - `x` unless you rename it.
- **Assign (Type-Converting)** (`var_name: String, source: String`) - Replaces this array's contents with a COPY of the source array, converting each element to this array's element type - the type-safe way to fill a typed array (Array[int], ...) from another array. Converting values that fit is silent (a float 2.7 into an Array[int] truncates to 2); a value that cannot convert at all leaves the destination EMPTY and pushes an error. Godot's Array.assign().

#### Expressions
- **Filter** (`var_name: String, predicate: String, element: String`) - Returns a NEW array with only the elements where the test is true (the original is unchanged). The current element is named by the Element field - `x` unless you rename it. Godot's Array.filter().
- **Map** (`var_name: String, expression: String, element: String`) - Returns a NEW array with every element transformed by the expression (the original is unchanged). The current element is named by the Element field - `x` unless you rename it. Godot's Array.map().
- **Reduce** (`var_name: String, expression: String, seed: String, element: String, accumulator: String`) - Folds the whole array down to a SINGLE value: the accumulator holds the running result (starting at the seed) and is combined with each element in turn - e.g. acc + x from 0 sums the array. Godot's Array.reduce().
- **Element Type** (`var_name: String`) - The element type a typed array holds, as a Variant.Type value (TYPE_INT, TYPE_STRING, ...); TYPE_NIL (0) when the array is untyped. Godot's Array.get_typed_builtin().
- **Element Class** (`var_name: String`) - For an array typed to a class (e.g. Array[Node]), the element class name as a StringName; "" for a builtin-typed or untyped array. Godot's Array.get_typed_class_name().

### Audio (`res://addons/eventforge/registration/modules/audio_aces.gd`)
Audio (the Audio vocabulary, the Godot way).

#### Conditions
- **Is Playing** (`target: String`) - True when this audio player is currently making sound.

#### Actions
- **Play Sound** (`path: String, bus: String, volume_db: String`) - Plays a sound file once on a chosen bus and volume, then cleans itself up. It plays on this node, so a Queue Free in the same event cuts it off: Wait first. Remembers the shot as the LAST SOUND, so Set Last Sound Playback Rate right after can retune it. From Godot 4.8, a sound asked for during a pause waits for the game to resume unless this node keeps running while paused.
- **Play Sound At (2D)** (`path: String, position: String`) - Plays a sound at a world position so it gets louder or quieter with distance. It plays on this node, so a Queue Free in the same event cuts it off: Wait first. Remembers the shot as the LAST SOUND for the last-sound actions.
- **Set Last Sound Playback Rate** (`rate: String`) - Changes the speed and pitch of the sound the last Play Sound started (1 = normal). Put it right after Play Sound - the default randf_range(0.9, 1.1) gives every shot a slightly different pitch.
- **Set Last Sound Volume** (`db: String`) - Changes the volume of the sound the last Play Sound started, in decibels.
- **Stop Last Sound** - Silences and frees the sound the last Play Sound started (one-shots are throwaway players, so stopping IS freeing).
- **Play** (`from: String, target: String`) - Starts this audio player, optionally from a given time in seconds.
- **Play Sound File** (`path: String, target: String`) - Loads an audio file into this player and starts playing it.
- **Stop** (`target: String`) - Stops this audio player from playing right now.
- **Seek** (`seconds: String, target: String`) - Jumps this audio player's playback to a specific time in seconds.
- **Set Volume** (`db: String, target: String`) - Sets how loud this audio player is, in decibels (0 = full, -80 = silent).
- **Set Pitch** (`pitch: String, target: String`) - Changes this player's speed and pitch (1 = normal, higher = faster).
- **Set Bus Volume** (`bus: String, db: String`) - Sets the volume of a named audio bus, like Music or SFX.
- **Mute Bus** (`bus: String, muted: String`) - Mutes or unmutes a named audio bus all at once.
- **Set Sound** (`path: String, target: String`) - Puts a sound file into this player, ready to play.
- **Set Bus** (`bus: String, target: String`) - Sends this player's sound out on a named bus, like SFX or Music.
- **Set Volume (0 to 1)** (`level: String, target: String`) - Sets how loud this player is from a 0-to-1 level, with the decibel conversion done for you.
- **Set Hearing Distance** (`value: float, target: String`) - Sets how far a positional sound carries. Past this distance it is silent.
- **Set Falloff** (`value: float, target: String`) - Sets how quickly a positional sound fades as the listener moves away.
- **Set Hearing Distance (3D)** (`value: float, target: String`) - Sets how far a 3D positional sound carries. Past this distance it is silent.
- **Set Loudness Falloff** (`value: float, target: String`) - Sets how quickly a 3D positional sound fades as the listener moves away.
- **Crossfade** (`from: String, to: String, amount: String`) - Fades one music player down while the other comes up, from one 0-to-1 number. Both players must already be playing.

#### Expressions
- **Playback Position** (`target: String`) - Gives the current playback time of this audio player, in seconds.
- **Bus Volume** (`bus: String`) - Gives the current volume of a named audio bus, in decibels.

### Audio Server (`res://addons/eventforge/registration/modules/audio_server_aces.gd`)
Audio Server vocabulary (the mixing desk from events).

#### Conditions
- **Bus Is Sweeping** (`bus: String`) - True while a Muffle, Dive, Wash or Restore on this bus is still walking. The question a second beat asks before starting a sweep over the top of the first one.
- **Bus Snapshot Exists** (`snapshot_name: String`) - True once a Snapshot Buses As row has filed a mix under this name in this run - the guard before a recall in a scene that may have been reached without passing the place the snapshot was taken.
- **Bus Exists** (`bus: String`) - True when a bus with this name is in the current bus layout - guard optional buses.
- **Is Bus Effect Enabled** (`bus: String, effect_index: int`) - True while a bus effect slot is switched on - toggle states without a tracking variable.

#### Actions
- **Set Bus Muted** (`bus: String, muted: bool`) - Mutes or unmutes a whole bus - the options-menu music/SFX toggle in one action.
- **Set Bus Solo** (`bus: String, solo: bool`) - Solos a bus so only it (and other soloed buses) is heard - focus dialogue in a cutscene, audition a layer.
- **Set Bus Effects Bypassed** (`bus: String, bypassed: bool`) - Skips or restores ALL effects on a bus at once - dry vs processed in one flip.
- **Set Bus Effect Enabled** (`bus: String, effect_index: int, enabled: bool`) - Flips ONE prepared effect on a bus - add a lowpass to Master in the Audio panel, then toggle it for the underwater/muffled state; same trick for cave reverb or a flashbang highpass.
- **Set Audio Playback Speed** (`scale: float`) - Scales EVERY sound's playback speed and pitch - set it alongside Slowmo so the world's audio drops with time, then back to 1.
- **Muffle Bus** (`bus: String, cutoff_hz: float, seconds: float`) - Walks a bus underwater: a low-pass filter's cutoff slides down to the number you name over the seconds you name, so everything brighter than it goes quiet. A tenth of a second of this under a hitstop is what makes the hit feel heavy. The filter is added to the bus the FIRST time this runs, opened so wide it does nothing, and reused every time after - so the bus layout in the Audio panel gains one slot and never gains another. Restore Bus opens it again.
- **Dive Bus Volume** (`bus: String, volume_db: float, seconds: float`) - Walks a bus's level down (or up) over time, so the sound effects duck under a line of dialogue or the whole world drops away under a slowmo. It moves an amplify effect on the bus, NOT the bus volume the player chose in the options screen - that one is theirs, and a beat that moved it would leave their setting wherever the beat happened to end. Restore Bus brings the level back.
- **Wash Bus** (`bus: String, wetness: float, seconds: float`) - Grows a room behind the sound: a reverb's wet amount walks up over the seconds you name, with its dry left alone, so the sound is still there and now it is somewhere. A kill, a cave mouth, a dream. The reverb is added to the bus the first time this runs, silent until the walk starts, and it is the costliest of the three sweeps on a phone.
- **Restore Bus** (`bus: String, seconds: float`) - Walks every sweep this bus has been under back to where it was resting BEFORE the first one touched it - the cutoff open, the level as it was, the room gone. Home is where the mix was to start with, not where the last beat left it, so a moment can muffle and dive without ever saying how to come back and one row at the end of it puts the room right.
- **Snapshot Buses As** (`snapshot_name: String`) - Writes down what every bus is doing right now - its level, whether it is muted, whether it is soloed - under a name you choose. Nothing ships with this: there is no house "underwater" and no house "paused", because a game's mix is the game's. Take the first one at startup, call it normal, and every later recall has somewhere honest to come back to.
- **Recall Bus Snapshot** (`snapshot_name: String, seconds: float`) - Puts a mix you snapshotted back. The levels are WALKED over the seconds you name; the mutes and the solos are cut at once, because there is nothing between silent and not silent to walk through. A name nobody has taken says so and changes nothing, rather than inventing a mix.

#### Expressions
- **Bus Peak Volume (dB)** (`bus: String`) - The bus's current peak level in dB (very negative = silence) - drive a VU meter, ducking, or audio-reactive visuals.
- **Audio Playback Speed** - The current global playback speed scale.
- **Bus Count** - How many buses the current layout has.
- **Audio Output Latency** - The output latency in seconds - rhythm games subtract it when judging hits.

### Behavior Shape (`res://addons/eventforge/registration/modules/behavior_shape_aces.gd`)
the behavior SHAPES as free actions.

#### Actions
- **Set Angle Of Motion** (`angle: String, speed: String`) - Sends the object flying along an angle at a speed - the one line a projectile's movement is.
- **Move** (`delta_t: String`) - Takes this frame's step along the current velocity, the step a projectile makes every tick. It goes straight through walls: for a body that should stop at them, use Move And Slide.
- **Bounce Off Solids** (`normal: String`) - Reflects the current velocity off a surface, so the projectile ricochets instead of stopping.
- **Move Toward Position** (`destination: String, speed: String, delta_t: String`) - Deprecated. Glides this frame's share of the way toward a point, never overshooting it. It moves the place inside the parent, so it lands wrong for a node under a moved parent; Move Toward Position (the world twin, GlideTowardWorld) moves the place in the level.
- **Rotate Clockwise** (`degrees_per_second: String, delta_t: String`) - Spins the object at a steady rate - a coin, a fan, a saw blade.
- **Wrap Around Scene Horizontally** (`low: String, high: String`) - Deprecated. Sends the object off one side of the scene and back in the other - the arcade wrap. It wraps the place inside the parent against the scene's edges, which are places in the level; use WrapAroundLayoutXWorld, the world twin.
- **Wrap Around Scene Vertically** (`low: String, high: String`) - Deprecated. Sends the object off the top of the scene and back in at the bottom, or the other way round. It wraps the place inside the parent against the scene's edges, which are places in the level; use WrapAroundLayoutYWorld, the world twin.
- **Bound To Scene** (`low: String, high: String`) - Deprecated. Holds the object inside the scene's edges instead of letting it leave - the arcade fence. It holds the place inside the parent against the scene's edges, which are places in the level; use BoundToLayoutWorld, the world twin.
- **Pin To** (`anchor: String, offset: String`) - Puts the object at another object's place, offset by however far apart you want them.  Pin or child? A pin follows at runtime and can let go; a child is structure and is destroyed with its parent. Reach for Add Child when the two are one thing that lives and dies together, and for a pin when one thing rides another for a while.
- **Pin Angle To** (`anchor: String`) - Turns the object to match another object's angle, so the two stay aligned.
- **Pin To (Rope)** (`anchor: String, length: String`) - Hangs the object off another on a rope: free to move inside the length, pulled back the moment the line goes taut. A lantern on a stick, a leash, a wrecking ball.  A pin follows at runtime and can let go; a child is structure and is destroyed with its parent.
- **Pin To (Bar)** (`anchor: String, length: String`) - Holds the object at exactly one distance from another, in whatever direction it already lies - a linked cart, a rigid arm, a carriage coupling.  A pin follows at runtime and can let go; a child is structure and is destroyed with its parent.

### Boomer Weapons (`res://addons/eventforge/registration/modules/boomer_weapons_aces.gd`)
Weapons in 3D: hitscan, explosions, an arsenal and the secrets counter.

#### Triggers
- **On Alerted** - Runs when an Alert Enemies Within action reaches this one, with who to go for. Put this object in the alerted group first (Add To Group, on created).

#### Conditions
- **Secret Already Found** (`name: String, found: String`) - True when this secret has already been counted - the guard on the chime and the pop-up.

#### Actions
- **Fire Hitscan** (`spread: String, damage: String, reach: String, mask: String`) - Shoots a ray from the middle of the screen and damages the first thing it hits. Instant, no projectile - the shotgun, the rifle and the zap all start here.
- **Explode At** (`point: String, radius: String, damage: String, push: String, mask: String`) - Damages and throws everything near a point, fading with distance. The push is real physics, so standing in your own blast throws you - which is how rocket jumping works.
- **Switch To Next Weapon** (`index: String, weapons: String`) - Moves to the next weapon in the list, wrapping round to the first after the last - the mouse wheel up.
- **Switch To Previous Weapon** (`index: String, weapons: String`) - Moves to the weapon before this one, wrapping round to the last after the first - the mouse wheel down.
- **Mark Secret Found** (`name: String, found: String`) - Records a secret the first time it is found and never again, so walking back through the room does not count twice. To get this row offered when you drop an area on the canvas, select the node, open the Node dock, Groups, and add it to the group secret.
- **Alert Enemies Within** (`at: String, radius: String, target: String, group: String`) - Tells every enemy close enough who to come for. The one that saw you shouts, and the room answers - the difference between fighting one guard and fighting a room.
- **Retaliate Against Attacker** (`attacker: String, group: String, target: String`) - Makes this one turn on whoever hurt it, but only when the attacker is one of its own kind - so a rocket that splashes two of them starts a fight, and a rocket from you does not make them attack you twice.
- **Respawn After** (`seconds: String`) - Takes the pickup away, waits, and puts it back - the health and ammo that keep a level playable on the way out. It stops being collectable while it is gone, so nothing picks up an invisible one.

#### Expressions
- **Current Weapon** (`weapons: String, index: String`) - The weapon that is out right now - the name to look ammo up by and to show on the HUD.
- **Secrets Found** (`found: String`) - How many secrets the player has found - the left-hand number of the end-of-level screen.

### Building (`res://addons/eventforge/registration/modules/building_aces.gd`)
Building (making nodes while the game runs, and keeping what was made)

#### Actions
- **Add New Node** (`type: String, label: String, parent: String, name: String`) - Makes a node of any type, adds it under a parent and keeps it in a variable, so the next rows in this event can set it up. Leave Under as the running scene to add it to the level, or name any node. A script class with its own _init arguments is not made by this row.
- **Add Behaviour** (`behaviour: String, target: String, once: String, name: String`) - Gives a node a behaviour: a script node added as its child, named after its class so the Inspector and get_node find it. With Only one, a node that already has the behaviour keeps it and the row uses that one; with Allow another, it always adds a new one. The behaviour's own script decides what it does and what it needs from its parent.
- **Remove Behaviour** (`behaviour: String, target: String`) - Takes a behaviour off a node, and does nothing when it is not there. It is detached first and freed after, so a check made in the same frame already says it is gone.
- **Add Sprite** (`texture: String, target: String`) - Adds a Sprite2D showing a picture to a node.
- **Add Sprite (3D)** (`texture: String, target: String`) - Adds a Sprite3D showing a picture to a node.
- **Add Circle Shape** (`radius: String, target: String`) - Adds a CollisionShape2D holding a circle to a node. The node should be a physics body or an area, which is what a shape belongs to.
- **Add Rectangle Shape** (`size: String, target: String`) - Adds a CollisionShape2D holding a rectangle to a node. The node should be a physics body or an area, which is what a shape belongs to.
- **Add Capsule Shape** (`radius: String, height: String, target: String`) - Adds a CollisionShape2D holding a capsule to a node, the usual shape for a character. The node should be a physics body or an area, which is what a shape belongs to.
- **Add Sphere Shape (3D)** (`radius: String, target: String`) - Adds a CollisionShape3D holding a sphere to a node. The node should be a physics body or an area, which is what a shape belongs to.
- **Add Box Shape (3D)** (`size: String, target: String`) - Adds a CollisionShape3D holding a box to a node. The node should be a physics body or an area, which is what a shape belongs to.
- **Add Capsule Shape (3D)** (`radius: String, height: String, target: String`) - Adds a CollisionShape3D holding a capsule to a node, the usual shape for a character. The node should be a physics body or an area, which is what a shape belongs to.
- **Add Timer** (`seconds: String, callable: String, target: String`) - Adds a Timer that starts as soon as it is in the scene and calls a function every time it runs out, again and again. Type the name of one of this sheet's functions to call it; the starting value does nothing.
- **Add To Group (Saved With Scene)** (`target: String, group: String`) - Puts a node in a group in a way that is kept when the node is packed into a scene or a prefab. A plain Add To Group is forgotten by a packed copy.
- **Keep As Prefab** (`node: Node, prefab: String`) - Packs a node and everything under it into a PackedScene held in a variable, so it can be instantiated again later or saved with Save Data Asset. Nodes that belong to another scene stay instances. Groups the branch is in are kept only when they were added saved with the scene.
- **Remove What This Sheet Built** (`parent: String`) - Frees the nodes this sheet built earlier under a node, the ones it marked when it added them (another sheet's are left alone), so a rebuild starts from nothing instead of adding a second copy. Each is taken out of the tree at once, so the name it had is free again. Only direct children are looked at, and in the editor this is not a step Ctrl+Z takes back.

### Camera 2d (`res://addons/eventforge/registration/modules/camera_2d_aces.gd`)
the rest of the Camera2D shelf (drift, snap, turns, the view, the limits).

#### Conditions
- **Is Inside Camera View** (`node: String, camera: String, margin: float`) - True when a node's own position sits inside what a camera is showing, with an optional margin so something can count as visible slightly before or after it really is. Reads false when there is no camera, so a scene change cannot fault it. This is the rectangle test - the shipped Is On Screen asks the engine's visibility notifier about the node's whole drawn shape instead, which is the better question for a large sprite.

#### Actions
- **Let The Target Drift** (`across: float, down: float, target: String`) - Gives the camera a dead zone: the thing it follows may wander this far from the middle before the camera moves at all. The numbers are fractions of the view, so 0.2 is a fifth of the screen, and the same slack is used on both sides. This is what stops a platformer camera twitching under every small jump.
- **Follow Tightly** (`target: String`) - Turns the dead zone off, so the camera keeps its target exactly in the middle. The other half of Let The Target Drift - reach for it when a boss arrives, when a cutscene starts, or any time the shot has to be exact.
- **Snap To Target Now** (`target: String`) - Puts the camera where it is heading, this frame, instead of easing there. The fix for the long pan across the level on the first frame after a respawn or a scene change: smoothing stays on, it just stops owing you a journey.
- **Smooth Turns** (`enabled: String, speed: float, target: String`) - Eases the camera's ROTATION the way Set Smoothing eases its position, so a camera that follows a tilting ship or a rotating gravity field turns instead of snapping. Higher speeds catch up sooner.
- **Fit Limits To** (`area: String, target: String`) - Sets the four scroll limits from a rectangle, so the camera stops at the edges of the level instead of showing the void beyond them. Fill it with Tiled Area to fit the tiles somebody painted, or with a rectangle you chose. The limits are whole pixels, which is what Godot stores them as.

#### Expressions
- **View Rectangle** - What this camera is showing right now, as a rectangle in world units - zoom included. The frame to measure an off-screen cull, a minimap box or a spawn-just-outside-the-view against, and a value you can print while you work out why something is not where you expected.
- **Tiled Area** (`layer: String`) - The rectangle the painted tiles cover, in world units - the level's own edges, measured rather than typed in. Feed it to Fit Limits To and the camera stops where the level does, however much the level grows. An unpainted layer measures nothing, so the answer is an empty rectangle rather than a wrong one.
- **Current Camera** - The Camera2D the player is looking through right now, or nothing when there is none. Feed it to Is Inside Camera View, read its zoom, or shake whichever camera happens to be live without naming it by tree path.

### Camera 3d (`res://addons/eventforge/registration/modules/camera_3d_aces.gd`)
the rest of the Camera3D shelf (aim, projection, clip range, the cursor ray).

#### Conditions
- **Something Is Under The Cursor** (`reach: float, layers: String`) - True when the cursor is pointing at something solid, asked by THIS camera of its own viewport - which is the question a split-screen game or a picture-in-picture view has to ask, because the active camera is not the camera the pointer is in. Name the collision layers to keep scenery, triggers or the player's own body out of the answer. For the object itself use Mouse Ray Collider, and for several facts about one hit use Cast Ray From Mouse Into.

#### Actions
- **Look At Over Seconds** (`at: String, seconds: float`) - Turns the camera to face a node over time instead of snapping to it - the difference between a cut and a shot. It walks the shortest rotation between where the camera is looking and where it should look, so it never rolls sideways on the way, and it swaps the up vector at the last moment when the target is straight overhead or underfoot - the top-down shot that would otherwise hand back an arbitrary roll. The row owns the camera's orientation for the whole of those seconds: a second turn started before this one lands, or a camera the player is also steering, will fight it. A target sitting exactly where the camera is has no direction to face, so the row does nothing at all rather than erroring.
- **Switch To Perspective** (`degrees: float, target: String`) - Puts the camera into the ordinary shot, where things further away look smaller, and sets how wide it sees. This is the projection a first- or third-person game uses.
- **Switch To Orthogonal** (`size: float, target: String`) - Puts the camera into the flat shot, where distance does not shrink anything - the projection an isometric strategy game, a builder's blueprint view or a 2.5D platformer wants. The size is how many world units tall the view is, so a smaller number zooms in.
- **Set Clip Range** (`near: float, far: float, target: String`) - Sets how close and how far the camera can see. Nothing nearer than the near value or further than the far value is drawn at all. Push the far value out for a long view, and keep the near value as large as the game allows - a very small near value is the usual cause of surfaces flickering against each other in the distance.

#### Expressions
- **Current Camera (3D)** - The Camera3D the player is looking through right now, or nothing when there is none. The twin of Current Camera, for the dimension where the active camera changes on every cutscene and every vehicle you climb into.
- **Point Under The Cursor** (`reach: float, layers: String`) - Where in the world the cursor is pointing: the surface it lands on, or the far end of the ray when it lands on nothing. It answers with somewhere the player is actually pointing rather than with the origin of the world, which is what a build ghost, a move-order marker or a camera pan needs - a marker that teleports to zero looks like a physics bug and is not one.

### Camera Fov (`res://addons/eventforge/registration/modules/camera_fov_aces.gd`)
Camera FOV vocabulary (field of view from events).

#### Actions
- **Tween Camera FOV** (`degrees: float, duration: float`) - Smoothly eases the active 3D camera's field of view to a target over time - the aim-down-sights zoom, a speed-boost widen. Clamped to the legal 1-179 range; safe when there is no camera.
- **Adjust Camera FOV** (`delta: float`) - Nudges a 3D camera's field of view by a relative amount, clamped so a repeated zoom can never flip the camera inside-out.

#### Expressions
- **Camera FOV** (`target: String`) - A 3D camera's current field of view in degrees - read it for a HUD zoom indicator or a dynamic-FOV rig.

### Canvas Clip (`res://addons/eventforge/registration/modules/canvas_clip_aces.gd`)
drawing a node's children INSIDE its own shape, and the two rows that say so.

#### Actions
- **Clip My Children** (`mode: String, target: String`) - Makes whatever this node draws the SHAPE its children are allowed to draw inside - a portrait cut to a frame, a bar that fills a shape, water that stops at the edge of the pool. Choose whether this node is drawn as well as being the shape, or is only the shape.
- **Stop Clipping** (`target: String`) - Puts this node back to drawing normally: its children draw wherever they like again, and the node itself is drawn as it always was.

### Canvas Item Draw (`res://addons/eventforge/registration/modules/canvas_item_draw_aces.gd`)
Godot's own drawing calls, as actions under On Draw.

#### Actions
- **Draw Line** (`from: Vector2, to: Vector2, color: Color, width: float, antialiased: bool`) - Godot's draw_line: a straight line between two points, drawn by this node. Only works under On Draw.
- **Draw Rectangle** (`rect: Rect2, color: Color, filled: bool, width: float, antialiased: bool`) - Godot's draw_rect, filled in: a solid rectangle drawn by this node. Only works under On Draw.
- **Draw Rectangle Outline** (`rect: Rect2, color: Color, width: float, antialiased: bool`) - Godot's draw_rect with filled false: only the rectangle's edge, drawn by this node. Only works under On Draw.
- **Draw Circle** (`position: Vector2, radius: float, color: Color, filled: bool, width: float, antialiased: bool`) - Godot's draw_circle, filled in: a solid disc drawn by this node. Only works under On Draw.
- **Draw Circle Outline** (`position: Vector2, radius: float, color: Color, width: float, antialiased: bool`) - Godot's draw_circle with filled false: only the circle's edge, drawn by this node. Only works under On Draw.
- **Draw Arc** (`center: Vector2, radius: float, start_angle: float, end_angle: float, point_count: int, color: Color, width: float, antialiased: bool`) - Godot's draw_arc: part of a circle's edge, drawn by this node. Angles are in radians, so TAU is a full turn. Only works under On Draw.
- **Draw Polyline** (`points: PackedVector2Array, color: Color, width: float, antialiased: bool`) - Godot's draw_polyline: one connected line through a list of points, drawn by this node. Only works under On Draw.
- **Draw Polygon** (`points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, texture: Texture2D`) - Godot's draw_polygon: a filled shape through a list of points, one colour per corner or one colour for all. Only works under On Draw.
- **Draw Text** (`font: Font, pos: Vector2, text: String, alignment: int, width: float, font_size: int, modulate: Color`) - Godot's draw_string: a line of text, drawn by this node. The position is the left end of the text's baseline. Only works under On Draw.
- **Draw Texture** (`texture: Texture2D, position: Vector2, modulate: Color`) - Godot's draw_texture: a picture at its own size, its top-left corner at a point, drawn by this node. Only works under On Draw.
- **Draw Texture Rect** (`texture: Texture2D, rect: Rect2, tile: bool, modulate: Color, transpose: bool`) - Godot's draw_texture_rect: a picture stretched, or tiled, to fill a rectangle, drawn by this node. Only works under On Draw.
- **Draw Texture Region** (`texture: Texture2D, rect: Rect2, src_rect: Rect2, modulate: Color, transpose: bool, clip_uv: bool`) - Godot's draw_texture_rect_region: one piece of a picture, stretched to fill a rectangle, drawn by this node - a frame of a sprite sheet. Only works under On Draw.
- **Set Draw Transform** (`position: Vector2, rotation: float, scale: Vector2`) - Godot's draw_set_transform: moves, turns and scales everything this node draws after it, until the next one. Call it with just a position to put the origin there. Only works under On Draw.
- **Redraw** (`target: String`) - Godot's queue_redraw: asks the node to paint itself again, which runs its On Draw event. A node paints once and keeps the picture, so call this whenever what it should show has changed. Works anywhere.

### Clipboard (`res://addons/eventforge/registration/modules/clipboard_aces.gd`)
Copying: share codes, the OS clipboard both ways, cloning a node, and

#### Conditions
- **Share Code Is Valid** (`code: String`) - True when the text really is a share code that decodes cleanly, so a paste box can refuse garbage before it reaches the game. Ask it when the pasted text CHANGES (a Paste button, On Text Changed) rather than every frame: a code mangled in transit can still reach the decoder, and the engine logs a line each time it is refused. A code that was made from nothing at all also reads as invalid.
- **Clipboard Has Text** - True when the operating system clipboard currently holds any text - gate a paste box on it.
- **Clipboard Has Image** - True when the operating system clipboard currently holds an image, such as a screenshot the player just copied.
- **Clipboard Text Is** (`op: String, value: String`) - Compares whatever text is on the clipboard against a value, with your choice of operator.
- **Has Remembered** (`name: String`) - True when something was remembered under that name this run - the gate on a Cancel button that should only undo a preview it actually took.

#### Actions
- **Copy Share Code To Clipboard** (`value: String`) - Encodes any value as a share code and puts it straight on the operating system clipboard, ready to paste.
- **Clone Into** (`source: String, parent: String, at: String, group: String`) - Copies a live node, adds the copy to a parent, places it and optionally puts it in a group - the one-row form of Duplicate Node plus Add Child plus Set Position. Use Spawn Scene when you are starting from a .tscn file instead.
- **Remember Value As** (`name: String, value: String`) - Copies any value aside under a name, in memory, for this run - the before-value for a preview, a buff or a cutscene. For memory that survives closing the game give the variable a Save choice, or use the Save System pack.
- **Restore Value Into** (`name: String, var_name: String`) - Pours a remembered value back into a variable. When nothing was remembered under that name the variable keeps what it already had.
- **Forget Remembered** (`name: String`) - Drops a remembered value, so Has Remembered reads false again. Forgetting a name that was never remembered is harmless.

#### Expressions
- **Share Code For** (`value: String`) - Turns any value into one compact line of text a player can paste anywhere - a seed, a loadout, a whole save. Read it back with Value From Share Code.
- **Value From Share Code** (`code: String`) - Reads the value back out of a share code, giving nothing when the text is not a valid code.
- **Clipboard Image** - The image currently on the operating system clipboard - feed it to ImageTexture.create_from_image to show it.
- **Remembered Value** (`name: String, fallback: String`) - The value remembered under a name this run, or your fallback when there is none - read it without pouring it back.

### Collection (`res://addons/eventforge/registration/modules/collection_aces.gd`)
Collections (rich variables)

#### Conditions
- **Has Key** (`var_name: String, key: String`) - True when the dictionary contains the given key.
- **Has All Keys** (`var_name: String, keys: String`) - True when the dictionary contains every key in the given list.
- **Dictionary Is Empty** (`var_name: String`) - True when the dictionary has no keys at all.
- **Contains** (`var_name: String, value: String`) - True when the array holds the given value somewhere.
- **Array Is Empty** (`var_name: String`) - True when the array has no items at all.
- **Wait Succeeded** (`wait_name: String`) - True when the named wait ended because what it was waiting for happened. A wait that has never run is neither succeeded nor timed out, so nothing fires before the wait does.
- **Wait Timed Out** (`wait_name: String`) - True when the named wait gave up instead of finishing - the recovery branch for a load that never reported in. The same timeout also reports on verb_failed, so another event can handle it as On Failure Of.
- **Retry Up To N Times** (`retry_name: String, times: String`) - Runs this event's actions over and over, up to a number of attempts, so a nested Stop Retrying can end it the moment the thing works. With no waiting inside it stays instant, which makes it the procedural-placement loop as much as the disk retry. Read the try number with Retry Attempt Number.
- **Retries Exhausted** (`retry_name: String`) - True when the retry loop above ran out of tries without a Stop Retrying - the give-up branch. Put it in a sibling row directly beneath the retry loop, using the same name; a retry that has never run is not exhausted, so nothing fires before the loop does. Reading it clears the record, so the next run starts clean. When the retry WAITS between tries (Wait Before Next Try) the loop is still running while the rows beneath it are reached, so report that give-up with Report Failure on the last attempt and handle it in an On Failure Of event instead.
- **Is Game Paused** - True when the game is currently paused.
- **Pause Requested By** (`reason: String`) - True while this reason has asked the game to pause and not yet stopped asking - whatever any other reason is doing. To ask whether the game is paused at all, use Is Game Paused.
- **Scene Is On Top** (`layout_name: String`) - True while a scene added by Add Scene On Top is still there. Use it to stop a menu opening twice, or to answer the same key differently while one is open.
- **Is Playing** (`target: String`) - True while the audio player is currently playing a sound.
- **Is Animation Playing** (`target: String`) - True while the animated sprite is currently playing an animation.
- **Has Arrived** (`target: String`) - True once the navigation agent has reached its target destination.
- **File Has Finished Loading** (`path: String`) - True once a file started with Load File In The Background is loaded. It stays false for a file that does not exist, and Output says so.
- **Is Visible** (`target: String`) - True when the node is currently visible on screen.
- **Is Equal (approx)** (`a: String, b: String`) - True when two numbers are nearly equal, avoiding tiny floating-point errors.
- **Is Zero (approx)** (`value: String`) - True when a value is essentially zero, ignoring tiny rounding differences.
- **For Each Popped From The Front** (`var_name: String, name: String`) - Runs this event's actions once per item, taking each item off the FRONT of the array as it is used - the way a queue is worked through. The array is empty when the loop ends, and items pushed onto it while the loop runs are handled too. Read the current one by the name you give it.
- **For Each Popped From The Back** (`var_name: String, name: String`) - Runs this event's actions once per item, taking each item off the BACK of the array as it is used - the way a stack is unwound. The array is empty when the loop ends, and items pushed onto it while the loop runs are handled too. Read the current one by the name you give it.
- **Has Value** (`var_name: String, value: String`) - True when the dictionary contains the given value anywhere.
- **Text Contains** (`text: String, needle: String`) - True when the text contains the given substring somewhere inside it.
- **Text Begins With** (`text: String, prefix: String`) - True when the text starts with the given prefix.
- **Text Ends With** (`text: String, suffix: String`) - True when the text ends with the given suffix.
- **Is Tree Active** (`target: String`) - True when this AnimationTree is currently active and playing.
- **Is In State** (`state: String, target: String`) - True when the state machine is currently in the named animation state.

#### Actions
- **Set Key** (`var_name: String, key: String, value: String`) - Stores a value under a key in a dictionary variable, adding or overwriting it.
- **Delete Key** (`var_name: String, key: String`) - Removes a key and its value from a dictionary variable.
- **Clear Dictionary** (`var_name: String`) - Empties a dictionary variable, removing every key and value.
- **Merge Dictionary** (`var_name: String, other: String`) - Copies another dictionary's keys into this one, overwriting any clashes.
- **Push Back** (`var_name: String, value: String`) - Adds a value to the end of an array variable.
- **Insert At** (`var_name: String, index: String, value: String`) - Inserts a value into an array at a specific position.
- **Delete At** (`var_name: String, index: String`) - Removes the item at a specific position in an array.
- **Delete Value** (`var_name: String, value: String`) - Removes the first item in the array that matches a given value.
- **Clear Array** (`var_name: String`) - Empties an array, removing every item.
- **Sort Array** (`var_name: String`) - Sorts an array's items into ascending order.
- **Shuffle Array** (`var_name: String`) - Randomly reorders the items in an array.
- **Wait** (`seconds: String`) - Pauses this event for a number of seconds before continuing.
- **Wait For Signal** (`signal_expression: String`) - Pauses this event until a chosen signal fires, like a timer finishing.
- **Await Next Frame** - Pauses this event until the next game frame, to spread work out.
- **Begin Frame Budget** (`ms: String`) - Starts a per-frame time budget for the loop that follows, to avoid stutter.
- **Await If Over Budget** (`ms: String`) - Yields to the next frame only if this frame's time budget is used up.
- **Call After Delay** (`seconds: String, callable: String`) - Schedules a method to run later without pausing this event.
- **Repeat With Delay** (`times: String, delay: String, do: String`) - Runs one statement several times with a pause between each - burst fire, drip-spawns, a ticking countdown. It suspends this event the same way Wait does, so pair it with Once At A Time (Single Flight) when the trigger can fire again mid-burst.
- **Wait Until** (`wait_name: String, check: String, seconds: String`) - Pauses this event until a check comes true, or until the give-up time passes. Read which happened on the next row with Wait Succeeded / Wait Timed Out, naming this wait. It polls once a frame, so prefer Wait For Signal when a real signal exists for what you are waiting on.
- **Wait For All Of** (`wait_name: String, signals: String, seconds: String`) - Pauses this event until every signal in the list has fired at least once, or until the give-up time passes. It connects them ALL up front, one-shot, so nothing can fire into the gap between two waits - the bug a hand-written chain of awaits always has. An empty list succeeds at once.
- **Wait For Any Of** (`wait_name: String, signals: String, seconds: String`) - Pauses this event until the first of several signals fires, then carries on - a race, or a sudden-death timer. Read which one won with First To Finish, naming this wait: it answers "Node.signal", so racing $Player.died against $Boss.died still tells you which one it was. Every signal is connected one-shot up front, so the winner is whichever really fired first, and the losers are disconnected when the race ends.
- **Stop Retrying** (`retry_name: String`) - Ends the retry loop right now because the attempt worked, and records that it worked so Retries Exhausted below stays false. Put it under the condition that means success.
- **Wait Before Next Try** (`delay: String, growth: String, attempt: String`) - Pauses before the next attempt, waiting longer each time when you set a growth above 1 - the polite way to retry a disk or a slow source. It suspends this event like Wait does, so pair the retry with Once At A Time when the trigger can fire again mid-retry.
- **Read Input Axis Into** (`name: String, negative: String, positive: String`) - Reads a left/right input axis into a local variable for this event.
- **Tween Property** (`target: String, property: String, value: String, duration: String, transition: String, ease: String`) - Smoothly animates a node's property to a target value over time with an easing curve.
- **Tween Callback** (`callable: String, delay: String`) - Waits a delay, then calls a method or function once (handy for timed events).
- **Change Scene** (`path: String`) - Switches the game to a different scene (a scene file), replacing the current one.
- **Reload Scene** - Restarts the current scene from the beginning, useful for retrying a level.
- **Quit Game** - Closes the game and exits to desktop.
- **Pause The Game** - Freezes the whole game. Nodes set to Always (or a pause menu's Process Mode) keep running, which is how the menu on top stays alive.
- **Unpause** - Lets the game run again after Pause The Game.
- **Handle Quit Myself** (`mode: String`) - Stops the window's close button from quitting instantly, so On Close Requested can run first (save progress, pop a confirm dialog) and you quit explicitly with Quit Game. Choose "Allow" to restore Godot's default immediate quit.
- **Set Game Paused** (`paused: String`) - Pauses or resumes the whole game by toggling the scene tree's pause state.
- **Instantiate Scene File** (`path: String`) - Loads a scene file and adds an instance of it as a child (spawning objects).
- **Ask To Pause** (`reason: String`) - Pauses the game on behalf of one reason - the inventory, the dialogue box, a cutscene - and keeps it paused until every reason that asked has stopped asking. Closing the inventory no longer unpauses a game the dialogue box still has paused.
- **Stop Asking To Pause** (`reason: String`) - Takes back one reason's request to pause. The game runs again only when no other reason is still asking, so the last one to stop asking is the one that unpauses it.
- **Add Scene On Top** (`path: String, layout_name: String`) - Puts a scene over the running game instead of replacing it - a pause menu, an inventory, a dialogue box. The copy is added under the tree root, so it outlives a change of scene underneath it, and it takes the name you give so the two rows below can find it again. A name that is already on top is left alone and nothing is loaded, because two scenes under one name would mean one of them could never be found or removed again.
- **Remove Scene On Top** (`layout_name: String`) - Takes a scene added by Add Scene On Top back off again. It comes off the tree straight away and is freed the deferred way, so Scene Is On Top answers false in the same frame and an add right after it puts the new one up under the same name. A name nothing is under quietly does nothing, so a close row is safe to run twice.
- **Play Sound** (`from_position: String, target: String`) - Plays the sound on an audio player, optionally starting from a given second.
- **Stop Sound** (`target: String`) - Stops the sound currently playing on an audio player.
- **Set Volume (dB)** (`db: String, target: String`) - Sets an audio player's loudness in decibels (0 is full, -80 is silent).
- **Play Sprite Animation** (`anim: String, target: String`) - Plays a named animation on an animated sprite (e.g. run or jump).
- **Stop Sprite Animation** (`target: String`) - Stops the animated sprite's current animation on the spot.
- **Set Animation Frame** (`frame: String, target: String`) - Jumps the animated sprite to a specific frame number.
- **Set Mirrored** (`flipped: String, target: String`) - Mirrors the sprite horizontally, great for facing left or right.
- **Make Current** (`target: String`) - Makes this camera the active one the player views the game through.
- **Set Zoom** (`zoom: String, target: String`) - Sets how zoomed in or out the camera is.
- **Set Offset** (`offset: String, target: String`) - Shifts the camera view away from the position it follows.
- **Set Scroll Limits** (`left: String, top: String, right: String, bottom: String, target: String`) - Sets the boundaries the camera won't scroll past, keeping it inside the level.
- **Set Smoothing** (`enabled: String, target: String`) - Turns the camera's smooth catch-up on or off, so it eases toward what it follows instead of snapping.
- **Scroll Toward** (`toward: String, rate: String`) - Eases the camera toward another node, closing the gap at the given rate every second.
- **Set Text** (`value: String, target: String`) - Sets the text shown on a label, like a score or message.
- **Append Text** (`value: String, target: String`) - Adds more text onto the end of a label's existing text.
- **Find Path To** (`position: String, target: String`) - Tells a navigation agent to pathfind toward a world position, for AI movement.
- **Move Along Path** (`next: String, speed: String, target: String`) - Steers the body toward the next point on the path its navigation agent worked out. Follow it with Move so the body actually travels.
- **Load File In The Background** (`path: String`) - Starts loading a scene, a Juice list, a moment, a sound or any other file while the game keeps running, and keeps it loaded. Do it behind a loading screen, and the first spawn or the first play makes no stutter. A web game exported without threads stops here until the file is loaded.
- **Go To Loaded Scene** (`path: String`) - Switches to a scene that finished loading in the background, with no second load and no pause.
- **Show** (`target: String`) - Makes a node visible on screen.
- **Hide** (`target: String`) - Hides a node so it no longer shows on screen.
- **Set Color Tint** (`color: String, target: String`) - Tints a node and its children with a color, also useful for fading via alpha.
- **Set Self Tint** (`color: String, target: String`) - Tints just this node with a color without affecting its children.
- **Seed Random** (`value: String`) - Sets the random seed so the same number gives a repeatable random sequence.
- **Randomize Seed** - Reseeds randomness from the clock so each playthrough differs.
- **Move Toward (smooth)** (`var_name: String, target: String, speed: String`) - Eases a variable smoothly toward a target instead of snapping to it. Works on numbers, Vector2/Vector3 and Colors alike (lerp is generic). It is frame-rate independent - the exponential form behaves the same at 30 and 144 fps.
- **Toggle boolean** (`var_name: String`) - Flips a true/false variable to its opposite - on becomes off, off becomes on.
- **Charge Toward** (`var_name: String, maximum: String, seconds: String`) - Fills a variable while the event runs, reaching the maximum after the given seconds - a hold-to-charge meter. Put it under a while-held input condition; it clamps itself at the top, and the release event just reads the value.
- **Reverse Array** (`var_name: String`) - Flips the array so its items run in the opposite order.
- **Push Front** (`var_name: String, value: String`) - Inserts a value at the start of the array, shifting the rest along.
- **Append Array** (`var_name: String, other: String`) - Adds every item from another array onto the end of this one.
- **Resize Array** (`var_name: String, size: String`) - Changes the array's length, adding empty slots or trimming items.
- **Fill Array** (`var_name: String, value: String`) - Sets every slot in the array to the same value.
- **Pop Back Into** (`var_name: String, name: String, fallback: String`) - Takes the LAST item off the array and keeps it in a name you choose, for the rows below to use. This is the pop of a stack (last in, first out). Popping an empty array prints an error in Godot and hands back nothing: fill If Empty to make this row safe on its own, or leave it blank and guard the row with Array Is Empty, inverted.
- **Pop Front Into** (`var_name: String, name: String, fallback: String`) - Takes the FIRST item off the array and keeps it in a name you choose, for the rows below to use. This is the pop of a queue (first in, first out). Popping an empty array prints an error in Godot and hands back nothing: fill If Empty to make this row safe on its own, or leave it blank and guard the row with Array Is Empty, inverted.
- **Move Back To** (`var_name: String, to: String`) - Takes the last item of one array and pushes it on the back of another: an undo stack feeding a redo stack, a card from the draw pile to the hand. The first array must have an item - guard it with Array Is Empty, inverted.
- **Move Front To** (`var_name: String, to: String`) - Takes the first item of one array and pushes it on the back of another: the next waiting job moving to the active list. The first array must have an item - guard it with Array Is Empty, inverted.
- **Move All To** (`var_name: String, other: String`) - Moves every item of one array onto the back of another, in order, and empties the first. The discard pile going back to the deck, a redo stack cleared into an undo stack.
- **Swap Arrays** (`var_name: String, other: String`) - Trades two arrays: each name holds what the other held. Two typed arrays must hold the same type of item; the window says so when they do not.
- **Push Back, Keeping The Last** (`var_name: String, value: String, keep: String`) - Adds a value to the end of an array, then drops items from the front until only the newest few remain. A trail of positions, a replay buffer, the last few chat lines.
- **Push Back, Once** (`var_name: String, value: String`) - Adds a value to the end of an array only when it is not in it already, so an instance can never be listed twice by accident. Push Back is the row for a list that may repeat (a deck can hold two of a card).
- **Set To The Nodes In A Group** (`var_name: String, group: String, test: String`) - Fills an array variable with the members of a group that pass a test, naming each one 'one' inside the test. When the set has no order that matters, the group itself is Godot's way: it drops a destroyed instance by itself, so there is no list to keep clean.
- **Drop Freed Nodes** (`var_name: String`) - Removes the entries of an array whose instance has been destroyed. An ordered list keeps a dead entry until something removes it, and the next use of it is an error. A group needs no such clean-up: it drops a destroyed instance by itself.
- **Set Part Of** (`var_name: String, part: String, value: String`) - Changes one named part and leaves the rest alone: zero the vertical speed on landing and keep the horizontal, flatten a 3D direction to the ground plane, fade only the see-through part of a tint. Writing a part a record does not have yet ADDS it.
- **Set AnimationTree Active** (`active: String, target: String`) - Turns this AnimationTree's playback on or off.
- **Travel To State** (`state: String, target: String`) - Tells the state machine to transition to the named animation state. This is the tree's ROOT state machine: a machine nested inside another one is not reached.
- **Set Blend** (`path: String, value: String, target: String`) - Sets an AnimationTree parameter like a blend amount, condition or timescale.
- **Start Ramp Clock** - Marks minute zero for this node's Ramped values - call it when the run actually starts, not in menus.

#### Expressions
- **Get Key (with default)** (`var_name: String, key: String, default: String`) - Reads a key's value, returning your fallback when the key is missing.
- **Dictionary Size** (`var_name: String`) - Gives how many keys the dictionary currently holds.
- **Dictionary Keys** (`var_name: String`) - Gives a list of all the dictionary's keys.
- **Dictionary Values** (`var_name: String`) - Gives a list of all the dictionary's values.
- **Value At** (`var_name: String, index: String`) - Gives the item stored at a specific position in the array.
- **Array Size** (`var_name: String`) - Gives how many items the array currently holds.
- **Pick Random** (`var_name: String`) - Gives one random item picked from the array.
- **First To Finish** (`wait_name: String`) - Which signal a Wait For Any Of was watching finished first, written as "Node.signal" (the node's name, a dot, the signal's name), or empty text when it timed out. The node is part of the answer on purpose: a race between $Player.died and $Boss.died is two signals with the same name, and only the owner tells them apart. Compare it in a condition cell to branch on the winner.
- **Retry Attempt Number** (`loop_var: String`) - Which try this is, counting from 1 - the number you put in the log line or the HUD. Only readable inside a Retry Up To N Times loop, and it reads that loop's own variable, so change the cell if you renamed it.
- **Action Strength** (`action: String`) - Gives how hard an input action is pressed, from 0 to 1.
- **Input Axis** (`negative: String, positive: String`) - Gives a -1 to 1 value from two opposing input actions, like left and right.
- **Playback Position** (`target: String`) - Returns how many seconds into the sound the audio player currently is.
- **Current Animation** (`target: String`) - Returns the name of the animation the sprite is currently using.
- **Get Text** (`target: String`) - Returns the text currently displayed on the label.
- **Next Path Position** (`target: String`) - Returns the next point along the path the agent should move toward.
- **Distance To Target** (`target: String`) - Returns how far the agent still is from its navigation target.
- **Loading Progress** (`path: String`) - How far a background load has got, from 0 to 1 - multiply by 100 for a percentage bar.
- **Random** (`from: String, to: String`) - Returns a random decimal number between the two bounds you give.
- **Random Integer** (`from: String, to: String`) - Returns a random whole number between the two bounds, both included.
- **Choose** (`values: String`) - Randomly picks one value from a comma-separated list you provide.
- **Clamp** (`value: String, min: String, max: String`) - Keeps a value within a min and max, clipping anything outside the range.
- **Lerp** (`from: String, to: String, weight: String`) - Blends between two values by a 0-to-1 weight, for smooth interpolation.
- **Distance To** (`to: String, target: String`) - Returns the distance in pixels from this node to a target position.
- **Angle Toward** (`to: String, target: String`) - Returns the angle from this node toward a target position, handy for aiming.
- **Snap To Step** (`value: String, step: String`) - Rounds a value to the nearest step, useful for snapping to a grid.
- **Inverse Lerp** (`from: String, to: String, value: String`) - Returns where a value sits within a range as a 0-to-1 fraction.
- **Smoothstep** (`from: String, to: String, value: String`) - Eases a value between two edges with a smooth S-curve instead of a straight line.
- **Smooth Lerp** (`from: String, to: String, weight: String`) - Blends between two values like Lerp, but eases the 0-to-1 weight with a smooth S-curve first, so the motion starts and ends gently instead of at a constant speed.
- **Angle Of (atan2)** (`y: String, x: String`) - Returns the angle (radians) of the direction (x, y), correct in all four quadrants - the standard way to turn a velocity or offset into a heading.
- **Ping-Pong** (`value: String, length: String`) - Bounces a value back and forth between 0 and a length, great for looping motion.
- **Angle Difference** (`from: String, to: String`) - Returns the shortest signed turn from one angle to another, in radians.
- **Rotate Toward (angle)** (`from: String, to: String, delta: String`) - Steps an angle toward a target by a limited amount, for smooth turning.
- **Lerp Angle** (`from: String, to: String, weight: String`) - Blends between two angles by a 0..1 weight, taking the shortest path.
- **Degrees To Radians** (`degrees: String`) - Converts an angle from degrees into radians, which Godot uses internally.
- **Radians To Degrees** (`radians: String`) - Converts an angle from radians back into easy-to-read degrees.
- **Positive Modulo** (`a: String, b: String`) - Returns a modulo result that stays positive, handy for wrapping indexes.
- **Lighten Color** (`color: String, amount: String`) - Returns the colour shifted toward white by the given amount.
- **Darken Color** (`color: String, amount: String`) - Returns the colour shifted toward black by the given amount.
- **Lerp Color** (`from: String, to: String, weight: String`) - Blends two colours by a 0..1 weight for smooth colour fades.
- **Color With Alpha** (`color: String, alpha: String`) - Returns the colour with a new transparency, for fade-in or fade-out effects.
- **Color From HSV** (`h: String, s: String, v: String, a: String`) - Builds a colour from hue, saturation, value and alpha components.
- **Color From Hex** (`hex: String`) - Builds a colour from an HTML hex string like #ff8800.
- **Invert Color** (`color: String`) - Returns the opposite colour, useful for highlight or negative effects.
- **As Clock Time** (`seconds: String`) - Deprecated. Turns a number of seconds into minutes:seconds text - 90 seconds reads "01:30". For countdown timers, lap times and speedrun clocks.
- **As Clock Time** (`seconds: String`) - Turns a number of seconds into minutes:seconds text - 90 seconds reads "01:30". For countdown timers, lap times and speedrun clocks.
- **Progress Of** (`value: String, from: String, to: String`) - Gives how far a value has come through a range, as 0 to 1 - feed it straight into a bar's scale, an alpha, or a colour lerp. This is the inverse_lerp nobody finds, with the clamp already applied.
- **Percent Of** (`value: String, from: String, to: String`) - The same reading as Progress Of, but as 0 to 100 - the number you show in text, like "73%" health.
- **Number Or** (`value: String, fallback: String`) - The value when it really is a number, or your own default when it is missing, null, text, or anything else. A zero counts as a real number and is kept. Use it to put a loaded value straight into a whole-number or decimal variable without a guard row first. The value is read twice in the emitted line, so keep it a plain read and not something that changes the game.
- **Text Or** (`value: String, fallback: String`) - The value when it really is text with something in it, or your own default when it is missing, null, blank, or another kind of value. The classic use is a saved player name that falls back to "Player". The value is read twice in the emitted line, so keep it a plain read and not something that changes the game.
- **List Or** (`value: String, fallback: String`) - The value when it really is a list with items in it, or your own default when it is missing, null, empty, or another kind of value. A Split Text result counts as a list. Safe to feed straight into a For Each. The value is read twice in the emitted line, so keep it a plain read and not something that changes the game.
- **Record Or** (`value: String, fallback: String`) - The value when it really is a record (a dictionary) with keys in it, or your own default when it is missing, null, empty, or another kind of value. Pair it with Get Key so a whole missing settings block reads as defaults. The value is read twice in the emitted line, so keep it a plain read and not something that changes the game.
- **Value Or** (`value: String, fallback: String`) - The value unless it is null, in which case your own default. This one guards nothing else: a zero, a blank text and an empty list all count as real values here. Use it for a method that can hand back null. The value is read twice in the emitted line, so keep it a plain read and not something that changes the game.
- **Get Variable** (`var_name: String`) - Returns the current value stored in the named variable.
- **Get Delta** - Returns the seconds since last frame, used to make motion frame-rate independent.
- **Get Position** (`target: String`) - Returns the node's 2D position as a Vector2.
- **Get Velocity** (`target: String`) - Returns the character body's current movement velocity.
- **Get Linear Velocity** (`target: String`) - Returns the rigid body's current linear velocity from physics.
- **Distance Travelled** - How far this body has really moved since it entered the game, added up every physics frame from its actual velocity - a body pushing against a wall travels nothing. For an odometer, a footstep sound every metre, or a goal to walk a hundred metres. Works on a CharacterBody or a RigidBody, in 2D or 3D.
- **Get Monitoring** (`target: String`) - Returns whether the area is currently watching for overlaps.
- **Get Time Left** (`target: String`) - Returns the seconds remaining before the timer fires.
- **Get Current Animation** (`target: String`) - Returns the name of the animation currently playing.
- **First Item** (`var_name: String`) - Returns the first item in the array (the front of a queue), without removing it. On an empty array Godot prints an error and gives nothing: guard the row with Array Is Empty, inverted, or use First Item (or a fallback).
- **First Item (or a fallback)** (`var_name: String, fallback: String`) - The first item in the array without removing it, or your own fallback when the array is empty, so it never prints Godot's error on an empty list.
- **Last Item** (`var_name: String`) - Returns the last item in the array (the top of a stack), without removing it. On an empty array Godot prints an error and gives nothing: guard the row with Array Is Empty, inverted, or use Last Item (or a fallback).
- **Last Item (or a fallback)** (`var_name: String, fallback: String`) - The last item in the array without removing it, or your own fallback when the array is empty, so it never prints Godot's error on an empty list.
- **Index Of** (`var_name: String, value: String`) - Returns the position of a value in the array, or -1 if it's missing.
- **Count Of** (`var_name: String, value: String`) - Returns how many times a value appears in the array.
- **Pop Back** (`var_name: String`) - Removes and returns the last item of the array.
- **Pop Front** (`var_name: String`) - Removes and returns the first item of the array.
- **Slice** (`var_name: String, from: String, to: String`) - Returns a sub-section of the array between the start and end indexes.
- **Join To Text** (`var_name: String, separator: String`) - Joins an array of strings into one text using a separator.
- **Array Max** (`var_name: String`) - Returns the largest value found in the array.
- **Array Min** (`var_name: String`) - Returns the smallest value found in the array.
- **Copy Array** (`var_name: String`) - Returns an independent copy of the array so edits don't affect the original.
- **Copy Dictionary** (`var_name: String`) - Returns an independent copy of the dictionary.
- **Make Vector2** (`x: String, y: String`) - Builds a Vector2 from separate x and y numbers, for positions or directions.
- **Make Vector3** (`x: String, y: String, z: String`) - Builds a 3D point or direction from X, Y and Z numbers.
- **Vector Length** (`vector: String`) - Returns how long a vector is, e.g. a velocity's speed.
- **Normalized** (`vector: String`) - Returns the vector shrunk to length 1, keeping only its direction.
- **Distance Between** (`a: String, b: String`) - Returns the straight-line distance between two points.
- **Direction To** (`a: String, b: String`) - Returns a unit vector pointing from one point toward another, handy for aiming.
- **Vector Angle** (`vector: String`) - Returns a 2D vector's angle in radians, useful for facing direction.
- **Dot Product** (`a: String, b: String`) - Returns the dot product of two vectors, telling how aligned they are.
- **Rotated** (`vector: String, radians: String`) - Returns the vector turned by the given angle in radians.
- **Vector Lerp** (`a: String, b: String, weight: String`) - Returns a point blended between two vectors, great for smooth movement.
- **Clamp Length** (`vector: String, max_length: String`) - Returns the vector capped to a maximum length, e.g. a speed limit.
- **Part Of** (`value: String, part: String`) - One named piece of a pair, a triple, a colour or a record: the up/down part of a velocity (the jump-or-fall test), the see-through part of a tint, the forward/back part of a 3D direction. Reads as a sentence instead of a typed-in .y. Pick a part the value actually has - a record that might be missing the field is the shipped Get Key (with default)'s job, because that one takes a fallback and this one does not.
- **Split Text** (`text: String, separator: String`) - Returns the text chopped into a list wherever the separator appears.
- **Text To Int** (`text: String`) - Returns the text parsed into a whole number.
- **Text To Float** (`text: String`) - Returns the text parsed into a decimal number.
- **Pad Number** (`number: String, digits: String`) - Returns the number padded with leading zeros, e.g. for scores like 007.
- **Repeat Text** (`text: String, count: String`) - Returns the text repeated the given number of times.
- **Current State** (`target: String`) - Returns the name of the state machine's current animation state.
- **Tree Parameter** (`path: String, target: String`) - Returns the current value of an AnimationTree parameter.
- **Ramped** (`start: String, per_minute: String, limit: String`) - A value that drifts over time and stops at a limit - 'Every Ramped(2, -0.3, 0.5) seconds' is a spawner that speeds up as the run goes on. Call Start Ramp Clock when the run begins.
- **Tiles** (`count: String`) - A distance in tiles: Tiles(3) is three tiles in pixels, sized by the eventforge/tile_size project setting (default 16). Set it once and every distance can speak in tiles.

### Collision (`res://addons/eventforge/registration/modules/collision_aces.gd`)
Collision vocabulary (the "Helper ACEs for collisions").

#### Triggers
- **On Landed** - Runs on the step this character's feet arrive on the floor - the landing itself, not the standing that follows it. Landing is where the dust, the thud and the squash go. It is a moment of the physics step rather than a signal, so the question underneath says which step.
- **On Left The Ground** - Runs on the step this character's feet leave the floor, whichever way they left it: a jump and a walked-off ledge are the same moment to this row. The half that starts coyote time, and the half a fall animation begins on.
- **On Landed (3D)** - Runs on the step this character's feet arrive on the floor - the landing itself, not the standing that follows it. Landing is where the dust, the thud and the squash go. It is a moment of the physics step rather than a signal, so the question underneath says which step.
- **On Left The Ground (3D)** - Runs on the step this character's feet leave the floor, whichever way they left it: a jump and a walked-off ledge are the same moment to this row. The half that starts coyote time, and the half a fall animation begins on.
- **On First Overlap** (`body: Node`) - Runs when something moves into this area and the area was empty until then - the pressure plate going down, the room waking up. Later arrivals do not run it again; the question underneath is what says so, and it is an ordinary condition you can read and edit.
- **On Last Overlap Ended** (`body: Node`) - Runs when something leaves this area and nothing is left inside - the plate coming back up, the room going quiet. The other half of the first arrival, and the pair a door or a lift is written from.
- **On First Overlap (3D)** (`body: Node`) - Runs when something moves into this area and the area was empty until then - the pressure plate going down, the room waking up. Later arrivals do not run it again; the question underneath is what says so, and it is an ordinary condition you can read and edit.
- **On Last Overlap Ended (3D)** (`body: Node`) - Runs when something leaves this area and nothing is left inside - the plate coming back up, the room going quiet. The other half of the first arrival, and the pair a door or a lift is written from.
- **On Body Entered, In Group** (`group: String, body: Node`) - Runs when something from one group hits this body. The group is the filter: the handler's first line leaves at once for anything else, and what did hit rides into the rows underneath. This body BLOCKS what it hits - it needs Contact Monitor switched on and its Max Contacts Reported above zero before Godot will report the hit at all.
- **On Body Exited, In Group** (`group: String, body: Node`) - Runs when something from one group stops touching this body - the other half of the collision, for ending a push, a grind or a stand-on. Needs the same Contact Monitor setting the starting half does.
- **On Body Entered, In Group (3D)** (`group: String, body: Node`) - Runs when something from one group hits this body. The group is the filter: the handler's first line leaves at once for anything else, and what did hit rides into the rows underneath. This body BLOCKS what it hits - it needs Contact Monitor switched on and its Max Contacts Reported above zero before Godot will report the hit at all.
- **On Body Exited, In Group (3D)** (`group: String, body: Node`) - Runs when something from one group stops touching this body - the other half of the collision, for ending a push, a grind or a stand-on. Needs the same Contact Monitor setting the starting half does.
- **On Body Entered, In Group** (`group: String, body: Node`) - Runs when something from one group moves into this area. An area DETECTS and does not block, so the thing keeps going - this is the trigger a checkpoint, a pickup zone or a damage field is written from. What arrived rides into the rows underneath.
- **On Body Exited, In Group** (`group: String, body: Node`) - Runs when something from one group leaves this area - the moment a player walks out of a safe zone, or the last enemy clears a trap.
- **On Body Entered, In Group (3D)** (`group: String, body: Node`) - Runs when something from one group moves into this area. An area DETECTS and does not block, so the thing keeps going - this is the trigger a checkpoint, a pickup zone or a damage field is written from. What arrived rides into the rows underneath.
- **On Body Exited, In Group (3D)** (`group: String, body: Node`) - Runs when something from one group leaves this area - the moment a player walks out of a safe zone, or the last enemy clears a trap.

#### Conditions
- **Is By Wall** - True when this 2D character is pressing against a wall.
- **Is Touching Ceiling** - True when this 2D character is touching a ceiling above.
- **Is Jumping** - True while this 2D character is moving upward - the rising half of a jump. In 2D, Y grows downward, so going up is a NEGATIVE vertical speed.
- **Is Falling** - True while this 2D character is moving downward - the falling half of a jump, or walking off a ledge.
- **Is Moving** - True while this 2D character has any sideways speed - the walk-or-idle question an animation state usually asks.
- **Overlaps Body** (`body: String, target: String`) - True when this Area2D is overlapping the given physics body.
- **Overlaps Area** (`area: String, target: String`) - True when this Area2D is overlapping the given other area.
- **Overlaps At Offset** (`offset: String, target: String`) - True if moving by the offset would hit something solid. The ground check every platformer needs: nothing actually moves.
- **Has Overlapping Bodies** (`target: String`) - True when this Area2D currently overlaps any physics body.
- **Has Overlapping Areas** (`target: String`) - True when this Area2D currently overlaps any other area.
- **Is On Collision Layer** (`layer: String, target: String`) - True when this object occupies the given collision layer.
- **Is Set To Collide With Layer** (`layer: String, target: String`) - True when this object is currently watching one named collision layer. It asks about the SETTING, not about a touch happening now.
- **Is Set To Collide With Layer (3D)** (`layer: String, target: String`) - True when this object is currently watching one named collision layer. It asks about the SETTING, not about a touch happening now.
- **Is By Wall (3D)** - True when this 3D character is pressing against a wall.
- **Is Touching Ceiling (3D)** - True when this 3D character is touching a ceiling above.
- **Is Jumping (3D)** - True while this 3D character is moving upward. In 3D, Y grows upward, so going up is a POSITIVE vertical speed - the opposite sign from the 2D question.
- **Is Falling (3D)** - True while this 3D character is moving downward.
- **Is Moving (3D)** - True while this 3D character has any speed along X - the walk-or-idle question for a side-on 3D mover.
- **Has Overlapping Bodies (3D)** (`target: String`) - True when this 3D Area is currently overlapping at least one physics body.
- **Just Landed** - True on the one step the feet arrive on the floor: on the floor now, and not on it last step. It keeps last step's footing in a variable of its own and updates it AFTER asking - a memory updated before the question is asked would always agree with the present, and the row could never be true.
- **Just Left The Ground** - True on the one step the feet leave the floor: not on it now, and on it last step. The same memory the landing question keeps, read the other way round.
- **Just Landed (3D)** - True on the one step the feet arrive on the floor: on the floor now, and not on it last step. It keeps last step's footing in a variable of its own and updates it AFTER asking - a memory updated before the question is asked would always agree with the present, and the row could never be true.
- **Just Left The Ground (3D)** - True on the one step the feet leave the floor: not on it now, and on it last step. The same memory the landing question keeps, read the other way round.
- **Is The First One In** (`target: String`) - True when exactly one body is inside this area. Asked in an arrival, that is the arrival which filled an empty area: what just came in is already listed by then, so a list of one held nothing a moment ago.
- **Was The Last One Out** (`target: String`) - True when nothing is inside this area. Asked in a departure, that is the departure which emptied it: what just left is already off the list by then, so an empty list means it was the last one.
- **Is The First One In (3D)** (`target: String`) - True when exactly one body is inside this area. Asked in an arrival, that is the arrival which filled an empty area: what just came in is already listed by then, so a list of one held nothing a moment ago.
- **Was The Last One Out (3D)** (`target: String`) - True when nothing is inside this area. Asked in a departure, that is the departure which emptied it: what just left is already off the list by then, so an empty list means it was the last one.
- **Overlaps Group** (`group: String, target: String`) - True while at least one body from this group is inside this area. The standing question beside the two arrival triggers - ask it when what matters is the state now, not the moment it changed.
- **Overlaps Group (3D)** (`group: String, target: String`) - True while at least one body from this group is inside this area. The standing question beside the two arrival triggers - ask it when what matters is the state now, not the moment it changed.

#### Actions
- **Set Collision Layer Bit** (`layer: String, enabled: String, target: String`) - Turns a collision layer on or off, controlling what this object sits on.
- **Set Collision Mask Bit** (`mask: String, enabled: String, target: String`) - Turns a collision mask bit on or off, controlling what this object detects.
- **Collide With Layer** (`layer: String, target: String`) - Starts noticing one named collision layer, so this object bumps into (and detects) whatever sits on it. The layers this object is ON are a separate question - use Be On Layer for that.
- **Stop Colliding With Layer** (`layer: String, target: String`) - Stops noticing one named collision layer, so this object passes straight through whatever sits on it - the drop-through-a-platform move, and the moment a dash turns intangible.
- **Be On Layer** (`layer: String, target: String`) - Puts this object on one named collision layer, so everything watching that layer starts noticing it.
- **Leave Layer** (`layer: String, target: String`) - Takes this object off one named collision layer, so everything watching that layer stops noticing it - the invulnerable frames after a hit, said as the layer it leaves.
- **Collide With Layer (3D)** (`layer: String, target: String`) - Starts noticing one named collision layer, so this object bumps into (and detects) whatever sits on it. The layers this object is ON are a separate question - use Be On Layer for that.
- **Stop Colliding With Layer (3D)** (`layer: String, target: String`) - Stops noticing one named collision layer, so this object passes straight through whatever sits on it - the drop-through-a-platform move, and the moment a dash turns intangible.
- **Be On Layer (3D)** (`layer: String, target: String`) - Puts this object on one named collision layer, so everything watching that layer starts noticing it.
- **Leave Layer (3D)** (`layer: String, target: String`) - Takes this object off one named collision layer, so everything watching that layer stops noticing it - the invulnerable frames after a hit, said as the layer it leaves.
- **Enable Collision Shape** (`target: String`) - Switches this collision shape back on so it can collide again.
- **Disable Collision Shape** (`target: String`) - Switches this collision shape off, safely, so it stops colliding.

#### Expressions
- **Wall Normal** - Returns the direction the touched wall is facing, for wall-jumps or sliding.
- **Floor Normal** - Returns the direction the floor is facing, useful on slopes.
- **Slide Collision Count** (`target: String`) - Returns how many things the character hit during its last move.
- **Last Slide Collider** - Returns the node the character bumped into last, or nothing if none.
- **Last Slide Normal** - Returns the surface direction from the character's last collision.
- **Overlapping Bodies** (`target: String`) - Returns the list of physics bodies currently inside this Area2D.
- **Overlapping Areas** (`target: String`) - Returns the list of areas currently overlapping this Area2D.
- **Wall Normal (3D)** - Fires with the direction a 3D body just bumped into a wall, useful for wall-jumps or ricochets.
- **Floor Normal (3D)** - Fires with the slope direction of the floor a 3D body is standing on, handy for slope-aware movement.
- **Overlapping Bodies (3D)** (`target: String`) - Fires with the list of physics bodies currently inside this 3D Area.

### Common Object (`res://addons/eventforge/registration/modules/common_object_aces.gd`)
the everyday object rows, under the names people look for them by.

#### Conditions
- **Is Outside The Level Bounds** (`bounds: String`) - True when the node has left a rectangle you name once for the level - a bullet that flew off, a player that fell out of the world. Godot has no fixed scene size, so the rectangle is yours.
- **Is Outside The Camera Limits** - True when the node is beyond the limits set on the current Camera2D - the edges of the level the camera will not show past.
- **Once Ever** - True the first time the event's other conditions hold, and never again for this object. Trigger Once, by comparison, fires again each time the condition goes false and then true. It keeps one true-or-false variable on the script.

#### Actions
- **Set Opacity** (`opacity: float, target: String`) - Sets how see-through the node is. Godot has no opacity property: it is the alpha of the node's tint, so this writes modulate.a, where 0 is invisible and 1 is solid.
- **Set Sprite Size** (`size: String, target: String`) - Deprecated. Makes a sprite a size in pixels. A sprite has no size property: its size is its picture's size times its scale, so this writes the scale that gives the size you name.
- **Set Size** (`size: String, target: String`) - Makes a sprite a size in pixels. A sprite has no size property: its size is the frame it draws times its scale, so this writes the scale that gives the size you name. The frame is the whole picture, one cell of a sprite sheet, or the region. A sprite with no picture is left as it is.
- **Set Width** (`width: String, target: String`) - Makes a sprite a width in pixels and leaves its height alone. It writes scale.x: the width you name divided by the width of the frame it draws. A sprite with no picture is left as it is.
- **Set Height** (`height: String, target: String`) - Makes a sprite a height in pixels and leaves its width alone. It writes scale.y: the height you name divided by the height of the frame it draws. A sprite with no picture is left as it is.

#### Expressions
- **Opacity** (`target: String`) - How solid the node is, from 0 (invisible) to 1 (solid). It is the alpha of the node's tint, modulate.a.
- **Width** - How wide a sprite is on screen, in pixels: its picture's width times its scale. A sprite has no width property.
- **Height** - How tall a sprite is on screen, in pixels: its picture's height times its scale. A sprite has no height property.
- **Left** - The x of the sprite's left edge in the level. A turned sprite is measured as if it were not.
- **Right** - The x of the sprite's right edge in the level. A turned sprite is measured as if it were not.
- **Top** - The y of the sprite's top edge in the level (y grows downward). A turned sprite is measured as if it were not.
- **Bottom** - The y of the sprite's bottom edge in the level (y grows downward). A turned sprite is measured as if it were not.
- **Instance Id** (`target: String`) - A number that names this object while the game runs. Keep it in a variable and pick the object again later with Pick By UID. It is not saved between runs.
- **Marker Position** (`marker: String`) - Where a Marker2D child sits in the level - the muzzle of a gun, a hand, a spawn point. Place the Marker2D under the object in the scene and name it here.

### Comparison (`res://addons/eventforge/registration/modules/comparison_aces.gd`)
comparing values of every kind

#### Conditions
- **Text Equals (ignore case)** (`a: String, b: String`) - True when two pieces of text are the same, treating capitals and lowercase as identical - what you want for a typed-in name or a cheat code.
- **Text Begins With** (`text: String, prefix: String`) - True when text starts with something - filtering commands, ids with a prefix, or file paths.
- **Text Is Empty** (`text: String`) - True when text has no characters at all. Note that a single space is NOT empty.
- **Text Is Blank** (`text: String`) - True when text is empty OR only spaces - the check a name-entry box actually wants, since "   " should not count as a name.
- **Text Matches Pattern** (`text: String, pattern: String`) - True when text fits a wildcard pattern, where * stands for any run of characters and ? for one - simpler than a regular expression for things like "level_*".
- **Text Is One Of** (`text: String, options: String`) - True when text is one of a list of accepted values - one row instead of a chain of "or equals" conditions.
- **Text Sorts Before** (`a: String, b: String`) - True when the first text comes before the second alphabetically, ignoring case - for ordering names or building a sorted list.
- **Text Is A Number** (`text: String`) - True when this text would convert to a number cleanly. Ask it BEFORE converting, so a typo can never arrive as a silent 0 and the sheet bet nothing. Spaces around the number are ignored; empty text is not a number.
- **Text Is A Whole Number** (`text: String`) - True when this text would convert to a WHOLE number cleanly - a count, a level, a slot index. "12" passes and "12.5" does not, which is the only difference from Text Is A Number.
- **Contains Any Of** (`text: String, options: String`) - True when the text contains at least ONE of the listed pieces - a chat filter, a keyword-triggered line, a tag-gated card. Unlike Text Is One Of, which needs the WHOLE text to equal an entry, this looks INSIDE the text. Matching is case-sensitive, and an empty list is never a match.
- **Contains All Of** (`text: String, options: String`) - True only when the text contains EVERY listed piece - a combo whose rule text names two keywords, a search box where all the words must match. An empty list counts as true, because nothing is missing.
- **Contains None Of** (`text: String, options: String`) - True when the text contains none of the listed pieces - the accept-this-name branch, written as the thing you want to act on instead of an Else. An empty list always passes.
- **Values Are Near** (`a: String, b: String, tolerance: String`) - True when two numbers are close enough to count as the same. Decimal numbers almost never land exactly equal after any arithmetic, so this is the comparison you usually want instead of ==.
- **Is Outside Range** (`value: String, min: String, max: String`) - True when a value falls below the low bound or above the high one - the mirror of Is Between Values, for culling things that wandered off.
- **Is Positive** (`value: String`) - True when a number is greater than zero. Zero itself is neither positive nor negative.
- **Is Negative** (`value: String`) - True when a number is less than zero - a spent balance, a reversed direction, a debt.
- **Is Even** (`value: String`) - True for even whole numbers - alternating rows, checkerboards, every-other-turn rules.
- **Is Odd** (`value: String`) - True for odd whole numbers - the other half of an alternating pattern.
- **Is Multiple Of** (`value: String, divisor: String`) - True every Nth number - a milestone at every 10 kills, a wave every 5 rounds. Guards against a divisor of zero, which would otherwise crash.
- **Is A Whole Number** (`value: String`) - True when a decimal number has nothing after the point - useful for snapping checks and grid alignment.
- **Vectors Are Equal** (`a: String, b: String`) - True when two vectors are the same allowing for rounding. Comparing positions with == almost never works, because any arithmetic leaves a tiny remainder.
- **Is Within Distance** (`a: String, b: String, distance: String`) - True when two points are no further apart than a distance - proximity, aggro range, "close enough to interact".
- **Is Farther Than** (`a: String, b: String, distance: String`) - True when two points are further apart than a distance - despawning strays, dropping a chase, culling what nobody can see.
- **Points The Same Way** (`a: String, b: String, threshold: String`) - True when two directions broadly agree - is the enemy facing me, am I moving the way I am aiming, is this surface a floor. The Agreement number is how forgiving to be.
- **Is Longer Than** (`vector: String, length: String`) - True when a vector's length beats a number - "am I actually moving", "is this push hard enough".
- **Colors Are Equal** (`a: String, b: String`) - True when two colors match allowing for rounding - the same reason vectors need it, since colors are four decimal numbers.
- **Value Is Of Type** (`value: String, type: String`) - True when a value is of a particular kind - guarding code that is about to treat something as a number, a list, or text.
- **Values Are The Same Type** (`a: String, b: String`) - True when two values are of the same kind, so comparing them means anything. Text and a number are never equal, however similar they look.
- **Object Is Class** (`object: String, class_name: String`) - True when an object is of an engine class, or something derived from it - so a CharacterBody2D also counts as a Node2D. Checks for nothing-there first, so it is safe on an empty reference.
- **Is A Kind Of** (`value: String, kind: String`) - True when a value is the named class or a kind of it - a Slime that extends Enemy passes for Enemy. The class field completes from your own classes first, then Godot's.
- **Is Nothing** (`value: String`) - True when there is nothing there: no value at all, empty text, an empty list (including an empty Split Text result), or an empty record - one row whatever the value turns out to be. A 0 is NOT nothing, because a score of zero is a real value, and neither is text made only of spaces (that is Text Is Blank).
- **Has Something** (`value: String`) - True when there IS something there - a name was typed, the inventory has items, the save slot was written, the item slot is filled. The exact opposite of Is Nothing, for the times the filled case is the one you want to act on.
- **Is The Same Object** (`a: String, b: String`) - True when two references point at the very same object, not merely one that looks alike - "did I just hit MYSELF", "is this the node I already picked".
- **Object Still Exists** (`object: String`) - True when an object has not been freed. A variable holding a deleted node is NOT null - it is a dangling reference, and touching it crashes. This is the check that catches it.
- **Object Has Method** (`object: String, method: String`) - True when an object can do something - the duck-typing check that lets one hit apply to anything with take_damage, without caring what class it is.
- **Object Has Property** (`object: String, property: String`) - True when an object carries a named property, so a sheet can read it without risking an error on something that has no such field.

#### Expressions
- **Text Natural Order** (`a: String, b: String`) - Compares two pieces of text the way a person would read numbers in them, so "item2" comes before "item10". Negative if the first sorts earlier, 0 if equal, positive if later.
- **Number From Text** (`text: String, fallback: String`) - Reads a number out of text, or hands back the fallback YOU chose - never a surprise zero. Pair it with Text Is A Number when the two cases need different rows. The text is read twice in the emitted line, so keep it a plain read and not something that changes the game.
- **Whole Number From Text** (`text: String, fallback: String`) - Reads a whole number out of text, or hands back your fallback. "12.5" is not a whole number, so it lands on the fallback rather than quietly becoming 12 - when you want that rounding, use Number From Text and round the result yourself.
- **Compare Result** (`a: String, b: String`) - Gives -1, 0 or 1 for "less than, equal to, greater than" in one value - the shape a sort comparison wants, instead of branching twice.
- **Value Type Name** (`value: String`) - The name of a value's type as readable text ("int", "Vector2", "Dictionary") - handy in a debug print when something is not what you expected.

### Composition (`res://addons/eventforge/registration/modules/composition_aces.gd`)
Systems vocabulary (composition / ECS-lite queries over groups).

#### Conditions
- **Any Member Of Group** (`group: String`) - True when at least one node is in the group (any entity of that type exists).
- **Is In Both Groups** (`node: Node, group_a: String, group_b: String`) - True when an entity belongs to both groups (has both tags/components).

#### Actions
- **Run On Tagged Nodes** (`group: String, tag: String, method: String`) - Calls a method on every entity in a group that also has a tag - a whole system in one action.

#### Expressions
- **Members Of Group** (`group: String`) - Every node in a group, as an array - loop it with For Each to run a system over that entity type.
- **Members Of Both Groups** (`group_a: String, group_b: String`) - Every node that is in BOTH groups at once, as an array (an archetype like alive AND poisoned).
- **Count In Both Groups** (`group_a: String, group_b: String`) - How many nodes are in both groups at once.
- **First In Both Groups** (`group_a: String, group_b: String`) - The first node in both groups, or nothing if there is none.

### Console (`res://addons/eventforge/registration/modules/console_aces.gd`)
Console vocabulary (browser/console-style logging).

#### Actions
- **Log** (`message: String, level: String`) - Writes a message to the console as a Message, Warning, Error, or Rich text - one action for all four.
- **Log If** (`condition: String, message: String, level: String`) - Writes a message to the console only when a condition is true - as a Message, Warning, or Error.
- **Log (Debug Builds Only)** (`message: String, level: String`) - Writes to the console only in debug builds - the line is skipped entirely in an exported release game.
- **Log Value** (`label: String, value: String, level: String`) - Prints a value tagged with a name, e.g. "health = 80", so debug lines are easy to tell apart.

#### Expressions
- **To Text** (`value: String`) - Turns any value (numbers, vectors, arrays…) into readable text for a log message.

### Controls (`res://addons/eventforge/registration/modules/controls_aces.gd`)
Controls: analog, gamepads by number, touch and gestures,

#### Conditions
- **Compare Axis** (`axis: String, device: String, comparison: String, value: String`) - How far a stick or trigger is pushed, on the -100 to 100 scale the Gamepad object shows.
- **Compare Axis (either way)** (`axis: String, device: String, comparison: String, value: String`) - The same check ignoring which way the stick went - pushed this far in either direction.
- **Is Button Down** (`action: String`) - True while the control is held, counting only a binding that matches exactly - the way a menu tells one stick direction from another.
- **On Gamepad Button Pressed** (`device: String, button: String`) - True the moment a named gamepad's button goes down, used inside an input event - the local-multiplayer check.
- **On Gamepad Button Released** (`device: String, button: String`) - True the moment a named gamepad's button is let go, used inside an input event.
- **Has Gamepads** - True while at least one gamepad is plugged in - switch the control hints, offer the join screen.
- **On Drag** - True while a finger is moving across the screen, used inside an input event.
- **On Pinch** - True on a two-finger pinch or spread, used inside an input event - zoom the map.
- **On Pan** - True on a two-finger pan (or a trackpad scroll), used inside an input event.
- **On Double-Click** - True on the second click of a double-click, used inside an input event - open the item, rename the file.
- **Has Action** (`action: String`) - True when the Input Map knows this control - guard a row that names one the project might not have.
- **Key Is A Held-Down Repeat** - True when this key event is the operating system repeating a held key rather than a fresh press.
- **Compare Acceleration** (`sensor_axis: String, comparison: String, value: String`) - Tilt as a condition - X above zero is tilted to the right, Y is tilted forward. Reports 0 on desktop.

#### Actions
- **Vibrate Gamepad For** (`device: String, weak: String, strong: String, seconds: String`) - Rumbles one numbered gamepad for a moment - the sheet's phrasing for the thing every hit and every pickup wants.
- **Wait For The Next Key Or Button** (`name: String`) - Deprecated. Pauses this event until the player presses anything, and remembers what it was - the first step of every rebind screen.
- **Wait For The Next Press** (`name: String`) - Pauses this event until the player presses a key, a mouse button or a pad button, and remembers which. Mouse movement and letting go do not wake it, and the press is marked handled so the button that was clicked does not also fire - the first step of every rebind screen.
- **Clear The Bindings Of** (`action: String`) - Takes every key and button off a control, so the next Bind is the only one left.
- **Bind Control To** (`action: String, event: String`) - Binds a key or a button to a control - the second step of a rebind screen.
- **Reset All Bindings** - Throws away every rebind and puts the project's own Input Map back - the Reset button.
- **Set Deadzone Of** (`action: String, deadzone: String`) - How far a stick must move before the control counts - the drift slider a controller options screen needs.
- **Save Bindings** (`path: String`) - Writes every control's bindings to user://bindings.cfg (or the file you name), so a rebind survives a restart. The Settings row of the same name keeps them in user://settings.cfg.
- **Load Bindings** (`path: String`) - Puts the bindings saved in user://bindings.cfg (or the file you give) back on start-up. Does nothing when there is no saved file, so a first run keeps the project's own.
- **Simulate Control Pressed** (`action: String`) - Presses a control as though the player had - how an AI, a replay or a tutorial drives the same code the player does.
- **Simulate Control Released** (`action: String`) - Lets go of a control that Simulate Control Pressed is holding.
- **Simulate Input** (`event: String`) - Feeds a whole key, button or touch into the game as if it had just happened.
- **Stop This Input Here** (`target: String`) - Nothing after this event sees the key or the click - the click was for this and nothing else.
- **Request Pointer Lock** - Hides the cursor and locks it to the window, so mouse motion drives looking around.
- **Set Cursor Visible** - Gives the cursor back - pause menus, dialogs, quitting to the map.
- **Set Cursor Invisible** - Hides the cursor while leaving it free to move - a game that draws its own crosshair.
- **Keep Cursor Inside The Window** - The cursor stays visible but cannot leave the window - strategy games on two monitors.
- **Move Cursor To** (`position: String`) - Teleports the pointer - snap it to a menu item, re-centre it after a cutscene. The position is in window pixels, not a place in the level.
- **Set Neutral Tilt** (`neutral: String`) - Remembers how the device is being held right now as "flat", so every tilt after this is measured from there. Offer it as a Calibrate button - it is the difference between a tilt game that works and one that does not.
- **Steer By Tilt** (`tilt: String, sensor_axis: String, strength: String, motion_axis: String, target: String`) - Feeds one direction of the tilt into movement, so leaning the device steers. Measure the tilt from a neutral point first, or the game only plays flat on a table.
- **Aim By Gyro** (`rate: String, camera: String`) - Turns the body and pitches the camera by how fast the device is being turned - mouse look with the phone itself. Reports 0 on desktop, so keep a mouse or stick path beside it.

#### Expressions
- **Axis Of Gamepad** (`device: String, axis: String`) - How far a stick is pushed, -100 to 100 (Godot counts the same travel from -1 to 1).
- **Button Of Gamepad** (`action: String`) - How hard a trigger or a control is held, 0 to 100 (Godot counts the same pull from 0 to 1).
- **Touch Index** - Which finger this touch event is about, counting from 0 - multi-touch controls tell them apart by it.
- **Pinch Factor** - How much the pinch grew or shrank this event - multiply the zoom by it.
- **Pan Delta** - How far the two-finger pan moved this event, as a Vector2.
- **Key Name** (`event: String`) - The readable name of a key or button ("Space", "A button") - show it next to each row of a rebind screen.
- **Acceleration** - How the device is being moved right now, gravity included, as x, y, z. Reports 0 on desktop.
- **Gravity Direction** - Which way is down for the device, as x, y, z - how it is being held. Reports 0 on desktop.
- **Rotation Rate** - How fast the device is being turned, as x, y, z (the gyroscope). Reports 0 on desktop.
- **Magnetic Field** - The magnetic field around the device, as x, y, z (the compass). Reports 0 on desktop.

### Cooldown (`res://addons/eventforge/registration/modules/cooldown_aces.gd`)
NAMED CLOCKS: cooldowns, countdowns and stopwatches as words.

#### Triggers
- **On Cooldown Ready** (`cooldown_name: String`) - Runs the moment a named cooldown finishes, so a HUD icon lights up or a ready sound plays without asking every frame. The name arrives on the row as cooldown_name, so one event can answer for every cooldown. Needs a Signal row for cooldown_ready(cooldown_name: String) - without one the sheet still compiles, but nothing connects this event, so it never runs.
- **On Countdown Finished** (`countdown_name: String`) - Runs the moment a named countdown reaches zero. The name arrives on the row as countdown_name, so one event can answer for every countdown and a condition under it can pick out one. Needs a Signal row for countdown_finished(countdown_name: String) - without one the sheet still compiles, but nothing connects this event, so it never runs.

#### Conditions
- **Is Off Cooldown** (`name: String`) - True when the named cooldown has finished, so the action it guards may run. A cooldown nobody has started counts as finished, which is why the first press always works.
- **Countdown Is Running** (`name: String`) - True while a named countdown is counting down. A countdown that has finished, that is paused, or that was never started is not running.

#### Actions
- **Put On Cooldown** (`name: String, seconds: String, clock: String`) - Starts (or restarts) a named cooldown. Ask it with Is Off Cooldown before the thing it guards, and the same name works from any event on this node. On game time the cooldown is held while the game is paused and runs slow while the game does, which is what a dash or a spell wants; pick realtime for a clock that must keep going through a pause menu. If the sheet declares a cooldown_ready(cooldown_name) signal, the On Cooldown Ready trigger fires the moment it finishes.
- **Reduce Cooldown By** (`name: String, seconds: String`) - Takes seconds off a running cooldown, which is what a cooldown-reduction stat, a pickup or a hit that refunds part of an ability does. Reducing it past zero simply finishes it.
- **Clear Cooldown** (`name: String`) - Finishes a named cooldown at once, so the thing it guards is available again. The reset a new round, a respawn or a debug key wants. On Cooldown Ready fires for it like any other finish.
- **Start Countdown** (`name: String, seconds: String, clock: String`) - Starts a named countdown that a label can show and an event can react to. On game time it is held by the pause menu and slowed by slow motion, which is what a round timer wants; pick realtime for a menu clock that must keep going while the game is paused. Reaching zero fires On Countdown Finished when the sheet declares the signal.
- **Schedule At** (`name: String, at_second: String`) - Starts a named countdown that finishes at a moment on the game's own clock rather than after a length of time. The moment is a number of seconds since the game started, which the Game Time expression gives, so a scripted event at the two minute mark is one row. A moment already past finishes immediately. It arrives as On Countdown Finished, like any other countdown.
- **Pause Countdown** (`name: String`) - Holds a named countdown where it is. The seconds left stay readable while it is held, so a label keeps showing the frozen number. Resume Countdown starts it again from there. This is the row for a countdown that must stop for a cutscene or a shop, rather than for the pause menu, which a game-time countdown already holds by itself.
- **Resume Countdown** (`name: String`) - Starts a paused countdown again from the seconds it was holding, on the same clock it was started with. A countdown that is already running, or that has finished, is left alone.
- **Start Stopwatch** (`name: String, clock: String`) - Starts (or restarts) a named stopwatch counting up from zero, and clears its laps. On game time it stops while the game is paused, which is what a speedrun clock wants; pick realtime to time the real seconds a player sat there. It runs for up to a day.
- **Record Lap** (`name: String`) - Marks a split on a named stopwatch: the time since the previous lap becomes the last lap, and the stopwatch keeps running. Stopwatch Text shows either the total or that last lap.

#### Expressions
- **Cooldown Seconds Left** (`name: String`) - The seconds still to wait on a named cooldown, or zero when it is finished. The number a HUD label shows.
- **Cooldown Fraction** (`name: String`) - How far a named cooldown has recharged, from 0 the instant it starts to 1 when it is ready. The value a radial bar or a fading icon is set to, with no maths on the row.
- **Countdown Seconds Left** (`name: String`) - The seconds still to run on a named countdown, zero when it has finished or was never started, and the paused number while it is paused. The value a bar is set to.
- **Countdown Text** (`name: String`) - A named countdown as minutes and seconds, so 83 seconds left reads "01:23" - and with tenths under ten seconds, where "00:09.4" is the difference between a clock a player can feel running out and one that looks stopped. The text a clock label is set to, with no formatting on the row. A countdown longer than an hour keeps counting in minutes rather than rolling over.
- **Stopwatch Seconds** (`name: String`) - How long a named stopwatch has been running, in seconds, or zero when it was never started. The number a best-time comparison uses.
- **Stopwatch Text** (`name: String`) - A named stopwatch as minutes and seconds, so 83 seconds reads "01:23". The text a run-timer label is set to, with no formatting on the row.
- **Lap Seconds** (`name: String`) - How long the last lap took, in seconds - the split the most recent Record Lap row marked. Zero until the first lap is recorded.
- **Lap Text** (`name: String`) - The last lap on a named stopwatch as minutes and seconds. The text a split label is set to.

### Core (`res://addons/eventforge/registration/modules/core_aces.gd`)
Core vocabulary (the Phase-1 surface, fully migrated).

#### Triggers
- **On Ready** - Runs once when this node is ready (the _ready callback): it and all its children are in the scene, ideal for setup and initial values.
- **On Process** - Runs every rendered frame (the _process callback), perfect for continuous movement, timers, or polling input.
- **On Physics Process** - Runs every fixed physics step (the _physics_process callback), the right place for physics-based movement and forces.
- **After Every Frame (post-tick)** - Runs once AFTER every node has processed this frame - for logic that must come last, like a camera that follows after movement, or end-of-frame cleanup.
- **After Every Physics Tick** - Runs once AFTER every node has finished its physics step this tick - the physics sibling of post-tick.
- **On Enter Tree** - Runs the moment this node is added to the scene tree (the _enter_tree callback) - before its children exist, which is what makes it earlier than On Ready.
- **On Exit Tree** - Runs when this node leaves the scene tree (the _exit_tree callback) - the place to let go of what it was holding, save its state, or tell others it is gone.
- **On Draw** - Runs when this object is asked to paint itself - the only place the drawing actions may be used. Ask for a repaint with Queue Redraw.
- **On Input On This Element** - Runs when input lands on this UI element - a click, a drag or a key while it has focus. Ends with Consume Input when nothing behind it should also react.
- **On Close Requested** - Runs when the player clicks the window's close button (X) or asks to quit - the place to save progress or pop a confirm dialog before exiting.
- **On Something Went Wrong** (`report: String`) - Runs when a script error happens while the game is running - in a build a player is holding, not only in the editor. The report says what failed and where. Save it to a file, show a "please send this" dialog, or just skip the broken thing and keep playing.
- **On Body Entered** (`body: Node`) - Runs when a physics body enters this 2D Area, e.g. detecting the player walking into a trigger.
- **On Area Entered** (`area: Area2D`) - Runs when another 2D Area overlaps this one, e.g. a hitbox touching a hurtbox.
- **On Body Exited** (`body: Node`) - Runs when a physics body leaves this 2D Area, e.g. the player stepping out of a zone.
- **On Area Exited** (`area: Area2D`) - Runs when another 2D Area stops overlapping this one.
- **On Signal** (`signal_name: String, args: String`) - Runs whenever the named signal fires, letting you react to any custom or built-in event.
- **On Editor Run** - Runs inside the editor while building, useful for tool scripts and live previews.
- **On Input** - Runs on every input event the node receives, for catching keys, mouse, or touch.
- **On Unhandled Input** - Runs on input no UI element consumed, ideal for gameplay controls that ignore menu clicks.
- **On Unhandled Key Input** - Runs on keyboard input no UI element consumed - the keys-only sibling of On Unhandled Input, so mouse and gamepad traffic never wakes it.
- **On Input On This Object** - Runs when input lands on this object's own collision shape - a click, a drag or a touch that hit it rather than the world behind it.
- **On Timeout** - Runs when this Timer counts down to zero, e.g. ending a cooldown or spawn delay.
- **On Animation Finished** (`anim_name: String`) - Runs when an animation finishes playing, e.g. chaining the next animation or action.
- **On Tree Entered** - Runs when this node is added into the scene tree.
- **On Tree Exiting** - Runs just before this node leaves the scene tree, a good spot for cleanup.
- **On Tree Exited** - Runs after this node has been removed from the scene tree.
- **On Renamed** - Runs when this node's name changes in the scene tree.
- **On Child Added** (`node: Node`) - Runs when a child node is added beneath this one, e.g. reacting to spawned items.
- **On Child Leaving** (`node: Node`) - Runs just before a child node leaves this one - while it is still there to be read, so a count, a total or a panel can be brought up to date with it.

#### Conditions
- **Is Action Pressed** (`action: String`) - True while the named input action is held down, for continuous controls like running.
- **On Action Just Pressed** (`action: String`) - True only on the frame the named input action was first pressed, for jumps or single taps.
- **On Action Just Released** (`action: String`) - True only on the frame the named input action was let go, for charge-and-release moves.
- **Always** - Always true, so its actions run every time the event is checked.
- **Is On Floor** - True when this 2D character body is standing on the ground, used to gate jumping.
- **Has Group Member** (`group: String`) - True when this node belongs to the named group, for tagging and identifying objects.
- **Compare variable** (`var_name: String, op: String, value: String`) - True when a variable compares against a value as you specify, for branching on game state.
- **Is boolean set** (`var_name: String`) - True while a boolean variable is true, the plain way to ask whether a flag is set.
- **Is Timer Stopped** (`target: String`) - True when the Timer is not currently running.
- **Is Animation Playing** (`target: String`) - True while the AnimationPlayer is playing an animation.
- **RayCast Is Colliding (2D)** (`target: String`) - True when the RayCast2D is currently hitting something in its path.
- **World Raycast Hits? (2D)** (`from: String, to: String`) - True when a ray drawn between two points hits any physics object.

#### Actions
- **Set value** (`var_name: String, value: String`) - Sets a variable to a value you give, the basic way to store game state.
- **Set boolean** (`var_name: String, value: String`) - Sets a boolean variable to true or false, picked from the list instead of typed.
- **Reset Variable** (`var_name: String`) - Puts a variable back to the value its declaration starts it on - health back to full, the score back to nothing. The value is read off the declaration when the sheet compiles, so changing the starting value changes what this writes.
- **Reset Variables** - Puts every variable this sheet declares back to the value its declaration starts it on, in one row - a new round without reloading the scene. Exported variables are left alone: their starting value is the one the Inspector set.
- **Add to** (`var_name: String, amount: String`) - Adds an amount to a variable, e.g. increasing score or health.
- **Subtract from** (`var_name: String, amount: String`) - Subtracts an amount from a variable, e.g. spending money or taking damage.
- **Multiply Variable** (`var_name: String, amount: String`) - Multiplies a variable by a factor, e.g. scaling speed or applying a bonus.
- **Divide Variable** (`var_name: String, amount: String`) - Divides a variable by a value, e.g. halving a stat.
- **Modulo Variable** (`var_name: String, amount: String`) - Replaces a variable with its remainder over a value, e.g. cycling an index that must stay in range.
- **Print Log** (`message: String`) - Prints a message to the output console, useful for debugging and checking values.
- **Queue Free** - Removes this node safely at the end of the frame, e.g. destroying a defeated enemy.
- **Return Value** (`value: String`) - Returns a value from the current function back to whatever called it.
- **Return (stop here)** - Exits the current function immediately, skipping any remaining actions.
- **Call Function** (`function_name: String, args: String`) - Calls one of your sheet functions with arguments, for reusing logic across events.
- **Also Run Parent Function** (`args: String`) - Runs the version of this function that the class this one is a kind of has, with the arguments given. A function that replaces its parent's keeps the parent's part by running it first; delete the action to skip it.
- **Emit Signal** (`signal_name: String, args: String`) - Fires a signal so other events or nodes can react, the way to broadcast custom events.
- **Set Position** (`pos: String, target: String`) - Places a 2D node at an exact position relative to its parent, e.g. snapping a sword to a spot on the player. Set World Position places it in the level instead.
- **Move By** (`offset: String, target: String`) - Shifts a 2D node by an offset from where it is, for simple step-based movement.
- **Set Rotation (Degrees)** (`degrees: String, target: String`) - Sets a 2D node's rotation in degrees, e.g. aiming or facing a direction.
- **Move And Slide** - Moves the character body using its velocity and slides along walls; call each physics frame.
- **Set Velocity** (`vel: String`) - Sets the character's full movement velocity to the Vector2 you provide.
- **Set Velocity X** (`x: String`) - Sets only the horizontal speed of the character, leaving vertical motion untouched.
- **Set Velocity Y** (`y: String`) - Sets only the vertical speed of the character (negative values move upward).
- **Add To Velocity** (`delta_v: String`) - Adds a Vector2 to the current velocity, handy for nudges, knockback or boosts.
- **Apply Gravity (with terminal velocity)** (`gravity: String, max_fall: String, delta_t: String`) - Pulls the character downward each frame but caps the maximum falling speed.
- **Apply Gravity** (`gravity: String, delta_t: String`) - Adds constant downward acceleration to the character each frame, making it fall.
- **Accelerate Velocity X Toward** (`target_speed: String, rate: String, delta_t: String`) - Smoothly eases horizontal speed toward a target, giving gradual acceleration and braking.
- **Accelerate Velocity Y Toward** (`target_speed: String, rate: String, delta_t: String`) - Smoothly eases vertical speed toward a target value over time.
- **Limit Speed** (`max_speed: String`) - Caps how fast the body can travel in any direction, keeping diagonal movement no faster than straight movement.
- **Ignore Collisions With** (`other: String`) - Lets this body pass through one other body from now on - a moving platform it rides, or the object that just fired it.
- **Rotate Toward** (`angle: String, rate: String, delta_t: String`) - Turns the object toward an angle a little each frame instead of snapping to it, taking the shorter way round.
- **Apply Central Impulse** (`impulse: String, target: String`) - Gives a rigid body an instant push in a direction, like a kick or explosion.
- **Apply Central Force** (`force: String, target: String`) - Applies a continuous push to a rigid body each physics frame, like steady thrust.
- **Apply Torque Impulse** (`torque: String, target: String`) - Gives a rigid body an instant spin, making it start rotating.
- **Start Timer** (`time: String, target: String`) - Starts a Timer node counting down, optionally with a custom duration.
- **Stop Timer** (`target: String`) - Stops a running Timer so it no longer counts down or fires.
- **Play Animation** (`anim_name: String, target: String`) - Plays a named animation on an AnimationPlayer, e.g. for walking or attacking.
- **Stop Animation** (`target: String`) - Stops the currently playing animation on the AnimationPlayer.
- **Force RayCast Update (2D)** (`target: String`) - Immediately re-checks the raycast this frame instead of waiting for physics.
- **Query Bodies At Point (2D)** (`into: String, point: String, max_results: String`) - Collects every physics object at a world point into a variable - like tapping the world with a finger.
- **Query Bodies In Circle (2D)** (`into: String, center: String, radius: String, max_results: String`) - Collects every physics object inside a circle into a variable - explosion radii, pickup magnets, proximity checks.
- **Query Bodies In Rectangle (2D)** (`into: String, center: String, size: String, max_results: String`) - Collects every physics object inside a rectangle into a variable - selection boxes, damage zones, room checks.
- **Save Setting** (`path: String, section: String, key: String, value: String`) - Writes a value into a config file on disk so it persists between play sessions.
- **Load Setting Into Variable** (`var_name: String, path: String, section: String, key: String, default: String`) - Reads a saved value from a config file into a variable, with a fallback default.
- **Set Window Title** (`title: String`) - Changes the text shown in the game window's title bar.
- **Copy To Clipboard** (`text: String`) - Copies text to the operating system clipboard for pasting elsewhere.
- **Reparent To** (`new_parent: String`) - Moves this node under a new parent while keeping its on-screen position.
- **Reparent To (choosing)** (`new_parent: String, keep: String`) - Moves this node under a new parent, saying which of the two things should happen to where it is: keeping its place leaves it exactly where it looks, snapping to it puts it at the new parent's own spot. Plain Reparent To keeps its place without saying so.

#### Expressions
- **Velocity X** - Returns the character's current horizontal speed in pixels per second.
- **Velocity Y** - Returns the character's current vertical speed in pixels per second.
- **RayCast Collider (2D)** (`target: String`) - Returns the node the raycast is currently hitting, or nothing if clear.
- **RayCast Hit Point (2D)** (`target: String`) - Returns the world point where the raycast hit something.
- **RayCast Hit Normal (2D)** (`target: String`) - Returns the surface direction (normal) at the raycast's hit point.
- **World Raycast Point (2D)** (`from: String, to: String, target: String`) - Returns where a one-shot ray between two points strikes a surface.
- **World Raycast Collider (2D)** (`from: String, to: String, target: String`) - Returns the object a one-shot ray between two points hits, or nothing.
- **Window Size** - Returns the game window's current size in pixels.
- **Screen Size** - Returns the size of the player's monitor in pixels.
- **Clipboard Text** - Returns whatever text is currently on the system clipboard.
- **Performance Monitor** (`monitor: String`) - Returns a live engine performance reading, like FPS or memory, for debugging.
- **Static Memory (bytes)** - Returns how much memory the game is currently using, in bytes.
- **Format Time (mm:ss)** (`seconds: String`) - Deprecated. Turns a number of seconds into a tidy mm:ss string for timers and clocks.
- **Format Time (mm:ss)** (`seconds: String`) - Turns a number of seconds into a tidy mm:ss string for timers and clocks.
- **Date: Time Text** - Returns the player's current clock time as a text string.
- **Date: Today** - Returns the player's current calendar date as a text string.

### Crowd (`res://addons/eventforge/registration/modules/crowd_aces.gd`)
Crowd (the copies a sheet spawned, counted, capped, and missed when they go)

#### Triggers
- **On The Last One Destroyed** (`crowd: String`) - Runs the moment the last member of a crowd is destroyed, once per emptying - the wave being cleared, the last crate broken. It listens to the scene tree's own node-removed signal and adds the question below as a condition you can see and edit, so nothing about it happens off the row. That question also asks whether the member is really going, because moving a node to another parent leaves the tree too and is not the crowd emptying. A member taken out some other way - its whole branch freed at once - is not seen here; the On Group Emptied condition asks the same thing a different way, on a per-frame trigger, by remembering last tick's count.

#### Conditions
- **Crowd Is Down To This One** (`crowd: String, node: String`) - The gate under On The Last One Destroyed: true when the node that is leaving belongs to the crowd, is really being destroyed rather than moved to another parent, and is the only member left in it. A leaving node is still listed in its groups at that moment, so a crowd of just that one is a crowd that is about to be empty.

#### Actions
- **Instantiate Into The Crowd** (`scene: String, name: String, crowd: String, at: String, parent: String`) - Spawns a copy the way Instantiate does, and puts it in a group named after the scene, so the rows below can count them, cap them and hear when the last one goes. The group is joined with Godot's persistent flag, which is what keeps it there if the branch is ever packed back into a scene file.
- **Instantiate, The First Makes Room** (`scene: String, name: String, crowd: String, cap: String, at: String, parent: String`) - Spawns a copy into the crowd, and when the crowd is already full destroys members to make room, so the count never climbs past the cap - not even when the same event spawns several times in one frame. The ones destroyed are taken from the front of the crowd, which is the order Godot lists a group in: under a parent that spawns by adding children that is the earliest one still alive, and after a move_child or a second parent it is the tree's order rather than the spawn's. Members already on their way out are skipped, so no member is ever freed twice and the new copy always appears - which is what a bullet or a footstep wants.
- **Instantiate Unless The Crowd Is Full** (`scene: String, name: String, crowd: String, cap: String, at: String, parent: String`) - Spawns a copy into the crowd only while there is room, and does nothing at all when the crowd is full - the answer an enemy wave wants, where a spawn that arrives by pushing another one out is worse than no spawn. A member already on its way out has stopped counting against the cap, so a spawn in the same frame something died in still happens. The name is still there for the rows below, holding nothing when the spawn was skipped, so an Is Still Here row can tell the two apart.

#### Expressions
- **How Many Alive** (`crowd: String`) - How many of a crowd are alive right now - the size of its group. Nothing counts them for you: a member that is freed leaves the group as it leaves the tree, so the number can never drift out of step with the world. A member destroyed this frame is still counted until the end of it, which is what queue_free means everywhere else too.

### Cursor Canvas (`res://addons/eventforge/registration/modules/cursor_canvas_aces.gd`)
what the cursor is aiming at, and how far things are ON THE CANVAS.

#### Conditions
- **Cursor Is Over Object (3D)** (`object: String, layer: String, reach: String`) - True while the mouse is pointing at this object in the 3D world - hover highlights, tooltips and "what am I about to click" all start here. Needs an active Camera3D.
- **On Object Clicked (3D)** (`object: String, button: String, layer: String, reach: String`) - Fires when a mouse button goes down over this object in the 3D world - click-to-select, click-to-attack, click-to-open. Lives in an input event, beside the other On ... pressed rows.
- **Slope Steeper Than** (`normal: String, degrees: String`) - True when the ground faces further than this from straight up - the buildable test a placement preview tints itself with.

#### Actions
- **Pick Nearest To Canvas Point** (`name: String, list: String, from: String, radius: String`) - Walks the instances and keeps whichever is closest to a point ON THE CANVAS - aim assist, snap-to-target crosshairs and "whichever one I am nearly pointing at". Measured in pixels, so camera zoom is honoured; anything behind the camera is skipped.

#### Expressions
- **Mouse Floor Point** (`layer: String, reach: String`) - The world point on the floor the cursor is aiming at - where to drop a build ghost, a move-order marker or a decal.
- **Aimed Floor Point** (`target: String, layer: String, reach: String`) - The world point on the floor the cursor is aiming at - where to drop a build ghost, a move-order marker or a decal. Aimed through a crosshair object rather than the OS pointer.
- **Mouse Floor Object** (`layer: String, reach: String`) - The floor object the cursor is aiming at, or nothing when the cursor is off the floor.
- **Aimed Floor Object** (`target: String, layer: String, reach: String`) - The floor object the cursor is aiming at, or nothing when the cursor is off the floor. Aimed through a crosshair object rather than the OS pointer.
- **Mouse Floor Slope** (`layer: String, reach: String`) - Which way the floor faces under the cursor - hand it to Align To The Ground's Slope, or ask Slope Steeper Than whether it is buildable.
- **Aimed Floor Slope** (`target: String, layer: String, reach: String`) - Which way the floor faces under the cursor - hand it to Align To The Ground's Slope, or ask Slope Steeper Than whether it is buildable. Aimed through a crosshair object rather than the OS pointer.
- **Object Under Cursor (2D)** (`layer: String`) - Which 2D body or area the mouse is over, or nothing when it is over empty space - click-to-select, hover highlights and "what am I about to pick up". Asked as a point query, so overlapping shapes answer with the one on top.
- **Tile Under Cursor** (`tilemap: String`) - Which cell of a tilemap layer the mouse is over, as map coordinates - the number Set Tile At, Erase Tile At and Cell Is Empty all take. Tile painting, build grids and "which square did I click" start here.
- **Canvas X (2D)** (`target: String`) - Where this object is ON THE CANVAS, in pixels. Camera zoom and canvas layers are already in the answer, which is exactly what plain position arithmetic gets wrong.
- **Canvas X (3D)** (`target: String`) - Where this 3D object lands ON THE CANVAS, in pixels - the number a health bar over its head, an off-screen arrow or an aim assist is positioned by.
- **Canvas Y (2D)** (`target: String`) - Where this object is ON THE CANVAS, in pixels. Camera zoom and canvas layers are already in the answer, which is exactly what plain position arithmetic gets wrong.
- **Canvas Y (3D)** (`target: String`) - Where this 3D object lands ON THE CANVAS, in pixels - the number a health bar over its head, an off-screen arrow or an aim assist is positioned by.
- **Canvas Centre** - The middle of what the player can see, in pixels - where a crosshair sits.

### Dev (`res://addons/eventforge/registration/modules/dev_aces.gd`)
Developer helper vocabulary (the everyday dev tools).

#### Conditions
- **Frame Took Longer Than** (`ms: String`) - True on a frame that took longer than your budget, which is the hitch caught as it happens. Needs a per-frame trigger.
- **FPS Below For** (`fps: String, seconds: String`) - True once the framerate has stayed under your floor for the whole stretch you name, which tells a real performance drop apart from one stuttery frame. Needs a per-frame trigger.
- **Has Been True For** (`test: String, seconds: String`) - True once a test has held without a break for the whole stretch you name - standing still for two seconds, a button held for one, out of sight for five. The moment the test fails the count starts again from nothing. Needs a per-frame trigger, so every moment of it is seen.
- **On The Frame Running Long** (`ms: String, frames: String`) - True on the ONE frame where the game has been over budget for the whole run you name, and quiet after that until a frame comes in under budget again. This is where a game turns its own effects down. Needs a per-frame trigger.
- **On The Frame Recovered** (`ms: String, frames: String`) - True on the ONE frame where the game has run comfortably for the whole run you name, after having been over budget. This is where the effects go back on. It never fires before a long stretch has happened, so a game that started well hears nothing. Needs a per-frame trigger.
- **Is In Monitors** (`name: String`) - True while a graph by this name is in the Debugger panel's Monitors tab (the performance graphs), because Show In Monitors added it and nothing has removed it.
- **Is In Group** (`target: String, group: String`) - True when the given node currently belongs to the named group.
- **Has Metadata** (`target: String, name: String`) - True when the object has metadata stored under the given key.
- **Has Node** (`target: String, path: String`) - True when a node exists at the given path under this one.
- **Is Ancestor Of** (`target: String, node: String`) - True when this node is somewhere above the other node in the tree.

#### Actions
- **Print** (`value: String`) - Prints a value to the Output console, useful for debugging what's happening.
- **Print Labeled** (`label: String, value: String`) - Prints a value preceded by a label so you can tell debug messages apart.
- **Print Rich (BBCode)** (`value: String`) - Prints colored or bold text to the Output console using BBCode formatting.
- **Push Warning** (`message: String`) - Logs a warning message that appears in Godot's debugger panel.
- **Push Error** (`message: String`) - Logs an error message that appears in Godot's debugger panel.
- **Assert** (`condition: String, message: String`) - Crashes during testing if a condition isn't true, catching bugs early; removed from release.
- **Print Scene Tree** - Prints the whole scene's node hierarchy to the output log for debugging.
- **Breakpoint (pause debugger)** - Pauses the game in the debugger right here so you can inspect things.
- **Remember In Trail** (`value: String, trail: String, keep: String`) - Records a value into a named rolling history you can dump, chart, or check when something goes wrong.
- **Log Trail** (`trail: String`) - Prints the whole trail to the Output console, so the seconds before a bug arrive with the bug.
- **Save Trail To CSV** (`trail: String, path: String`) - Writes a trail to a two-column CSV file you can open in a spreadsheet and plot.
- **Clear Trail** (`trail: String`) - Forgets everything a trail recorded, so the next run starts from nothing.
- **Start Measuring** (`named: String`) - Starts a named stopwatch. Pair it with Stop Measuring around the work you suspect.
- **Stop Measuring** (`named: String`) - Stops a named stopwatch and files the result, keeping the last, the average and the worst reading for that name.
- **Log Measurements** - Prints every named measurement taken so far with its last, average and peak cost - the report you paste into a bug or a devlog.
- **Clear Measurements** - Throws away every measurement recorded so far, so a fresh run starts from a clean slate.
- **Show In Monitors** (`name: String, value: String`) - Puts your own number on a graph - the way to see what is making a game slow or lag - in Godot's Debugger panel, Monitors tab, beside the engine's own performance graphs, under the name you give. Write it once, in On ready: the number is read fresh each time the graph updates, so it keeps moving with no row running every frame. It only shows while the game runs from the editor. A name with a slash files the graph under a heading - Game/Enemies is the Enemies graph under Game. The graph is taken away when this node leaves the game. Use a variable of this object rather than a temporary one, which would be frozen at the moment this row ran.
- **Remove From Monitors** (`name: String`) - Takes a graph you added with Show In Monitors out of the Debugger panel's Monitors tab, where Godot draws its performance graphs. Does nothing if there is no graph by that name.
- **Add To Group** (`target: String, group: String`) - Tags a node into a named group so you can find or affect it later.
- **Remove From Group** (`target: String, group: String`) - Untags a node from a named group when it should no longer belong.
- **Call Method On Group** (`group: String, method: String`) - Calls the named method on every node in a group at once.
- **Call Method On Group (with value)** (`group: String, method: String, args: String`) - Calls a method with a value on every member of a group at once - a decoupled broadcast that carries data.
- **Tell Children** (`method: String, args: String, target: String`) - Calls a method on a node and on every node beneath it, in one line - a door opening with its handle, light and sound, a level telling everything in it to reset. Nodes that do not have the method are passed over. Leave On node blank for this node and everything under it.
- **Set Metadata** (`target: String, name: String, value: String`) - Stores a custom named value on an object as hidden metadata.
- **Remove Metadata** (`target: String, name: String`) - Deletes a stored metadata value from an object by its key.
- **Set Scene Owner** (`target: String, root: String`) - Says which scene a node belongs to, which is what decides whether it is written out when that scene is packed and saved. A node built while the game runs has no owner at all, so a branch of them packs to an empty scene until this is set.

#### Expressions
- **Trail Values** (`trail: String`) - Returns the whole trail as an array, oldest first - feed it to a chart, a table, or an array action.
- **Lowest In Trail** (`trail: String`) - The smallest value recorded in a trail, which is the spike a per-frame watch blinked past. An empty trail reads as INF.
- **Highest In Trail** (`trail: String`) - The largest value recorded in a trail. An empty trail reads as -INF.
- **Average In Trail** (`trail: String`) - The mean of every number recorded in a trail - a rolling average that is as useful in gameplay as in debugging. An empty trail reads as 0.
- **Newest In Trail** (`trail: String`) - The most recently recorded value in a trail, or 0 when nothing has been recorded yet.
- **Trail Length** (`trail: String`) - How many values a trail is currently holding, which tops out at the Keep you gave it.
- **Last Measured (ms)** (`named: String`) - How many milliseconds the most recent run of a named measurement took.
- **Average Measured (ms)** (`named: String`) - The mean cost in milliseconds across every run of a named measurement, which is the number to quote when you claim an optimization worked.
- **Peak Measured (ms)** (`named: String`) - The worst run of a named measurement in milliseconds, which is usually the one the player felt.
- **Custom Monitor Value** (`name: String`) - The number a Show In Monitors graph in the Debugger panel's Monitors tab (the performance graphs) is showing right now. Check Is In Monitors first: asking for a name that is not there prints an error.
- **Get First Node In Group** (`group: String`) - Returns the first node found in a named group, or nothing if empty.
- **Count Nodes In Group** (`group: String`) - Returns how many nodes are currently in the named group.
- **Sum In Group** (`group: String, property: String`) - Returns the total of a numeric property added up across every group member.
- **Average In Group** (`group: String, property: String`) - Returns the average of a numeric property across all members of a group.
- **Lowest In Group** (`group: String, property: String`) - Returns the smallest value of a property among all group members.
- **Highest In Group** (`group: String, property: String`) - Returns the largest value of a property among all group members.
- **Get Metadata** (`target: String, name: String`) - Returns a custom metadata value previously stored on an object.
- **Get Parent** (`target: String`) - Returns the node directly above this one in the scene tree.
- **Get Child Count** (`target: String`) - Returns how many direct children a node currently has.
- **Get Child (by index)** (`target: String, index: String`) - Returns a node's child at the given position number, starting from zero.
- **Find Child (by name)** (`target: String, pattern: String`) - Returns a child node matching a name pattern, useful when paths vary.
- **Get Node Or Null** (`target: String, path: String`) - Returns the node at a path, or nothing instead of erroring if missing.
- **Get Scene Owner** (`target: String`) - Returns the scene that this node was saved as part of.

### Device (`res://addons/eventforge/registration/modules/device_aces.gd`)
Device input (Keyboard/Mouse/Gamepad/Touch)

#### Conditions
- **Key Is Down** (`key: String`) - True while the given keyboard key is being held down.
- **On Key Pressed (event)** (`key: String`) - True the moment a key is pressed, used inside an input event.
- **Event Is Any Press** - True the moment any key, mouse button or gamepad button goes down, used inside an input event - press-anything screens, skipping a cutscene, waking an idle game. A held key's repeats and a moving mouse do not count. For "is anything held right now", outside an input event, use Anything Is Pressed.
- **On Key Released (event)** (`key: String`) - True the moment a key is released, used inside an input event.
- **Mouse Button Is Down** (`button: String`) - True while the given mouse button is being held down.
- **Gamepad Button Is Down** (`device: String, button: String`) - True while the given gamepad button is being held down.
- **Gamepad Is Connected** (`device: String`) - True when a gamepad at the given device slot is plugged in.
- **Mouse Is Captured** - True while the cursor is locked to the window (the FPS look mode) - gate pause menus and hints on it.
- **On Mouse Button Pressed (event)** (`button: String`) - True the moment a mouse button goes down, used inside an On Input event (the click-y partner of Mouse Button Is Down).
- **On Mouse Button Released (event)** (`button: String`) - True the moment a mouse button is let go, used inside an On Input event.
- **On Mouse Wheel Up (event)** - True on a wheel-up tick, used inside an On Input event - zoom in, next weapon, scroll a list.
- **On Mouse Wheel Down (event)** - True on a wheel-down tick, used inside an On Input event.
- **Anything Is Pressed** - True while ANY key, mouse button, or gamepad input is held - press-any-key screens and idle detection. For the moment a key goes down, inside an input event, use Event Is Any Press.
- **Gamepad Is Recognized** (`device: String`) - True when the gamepad matches a known mapping (its buttons mean what you expect).
- **On Gamepad Button Pressed (event)** (`button: String`) - True the moment a gamepad button goes down, used inside an On Input event.
- **Touchscreen Available** - True when the device running the game has a touchscreen.
- **On Touch (event)** - True the moment a finger touches the screen, used inside an input event.
- **On Touch Released (event)** - True the moment a finger lifts off the screen, used inside an input event.
- **Action Is Bound** (`action: String`) - True when the named input action has at least one key or button bound.
- **Event Matches Action** (`event: String, action: String`) - True when an input event matches the named action, like checking for jump.

#### Actions
- **Set Mouse Mode** (`mode: String`) - Changes whether the cursor is visible, hidden, or locked to the window.
- **Vibrate Gamepad** (`device: String, weak: String, strong: String, duration: String`) - Rumbles a connected gamepad at chosen strength for a set duration.
- **Capture Mouse** - Focuses the mouse into the window: the pointer locks and hides, and motion feeds your look/aim (FPS style). Release Mouse undoes it.
- **Release Mouse** - Unfocuses the mouse: the pointer is visible and free again - pause menus, dialogs, quitting to the map.
- **Move Mouse Pointer** (`position: String`) - Teleports the mouse pointer to a window position - snap it to a menu item or re-centre after a cutscene.
- **Set Custom Cursor** (`image_path: String`) - Swaps the mouse pointer for your own image - a crosshair, a sword, a hand.
- **Clear Custom Cursor** - Restores the system's normal mouse pointer.
- **Bind Event To Action** (`action: String, event: String`) - Binds a new key, button, or input to a named action at runtime, for remapping.
- **Clear Action Bindings** (`action: String`) - Removes all key and button bindings from a named input action.

#### Expressions
- **Mouse Position (world)** (`target: String`) - Returns the mouse position in world coordinates, matching where things sit in the level.
- **Mouse Position (screen)** - Returns the mouse position in screen pixels relative to the window.
- **Gamepad Axis** (`device: String, axis: String`) - Returns how far a gamepad stick or trigger is pushed, from -1 to 1.
- **Mouse Move Delta (event)** - How far the mouse moved THIS event (a Vector2 in pixels), used inside an On Input event - the raw aim delta while the mouse is captured.
- **Mouse Position (local)** (`target: String`) - The mouse position relative to THIS node (its own coordinate space) - is the cursor inside me, and where?
- **Mouse Ray Origin (3D)** (`target: String`) - Where the cursor's picking ray starts in 3D world space (needs an active Camera3D) - pair with Mouse Ray Direction for click-to-select and click-to-move.
- **Mouse Ray Direction (3D)** (`target: String`) - The direction the cursor's picking ray travels in 3D world space (needs an active Camera3D) - cast it with a raycast to find what the mouse is over.
- **Mouse Velocity** - How fast the mouse is moving (a Vector2 in pixels per second) - flick gestures, aim sway, spin-the-wheel minigames.
- **Key Name** (`key: String`) - The readable name of a key ("Space", "Escape") - show current bindings on a rebind screen.
- **Keycode From Name** (`name: String`) - The keycode for a key name - turn saved binding text back into a key.
- **Gamepad Count** - How many gamepads are plugged in - local-multiplayer joins and control-hint switching.
- **Gamepad Name** (`device: String`) - The connected gamepad's product name ("Xbox Series Controller") - show the right button glyphs.
- **Touch Position (event)** - Returns the screen position of a touch from the current input event.
- **Action Binding Count** (`action: String`) - Returns how many keys or buttons are bound to a named action.
- **Event As Text** (`event: String`) - Returns a readable label for an input event, like Space or Left Mouse.

### Drawing (`res://addons/eventforge/registration/modules/drawing_aces.gd`)
Drawing (2D immediate-mode canvas, on any node).

#### Conditions
- **Is Auto Clear** (`node: Node`) - True when a node's canvas wipes itself every frame.

#### Actions
- **Configure Canvas** (`node: Node, width: int, height: int, auto_clear: String, coordinates: String, display_on_host: String`) - Sets up (or retunes) the drawing surface on a node - size, auto-clear mode, coordinate mode, and whether it shows on the node.
- **Clear Canvas** (`node: Node`) - Wipes the node's canvas. In persistent mode the wipe happens next frame, then strokes keep again.
- **Set Auto Clear** (`node: Node, enabled: String`) - Switches a node's canvas between per-frame wipe (telegraphs, vision cones) and persistent strokes (paint, splats).
- **Draw Line On Node** (`node: Node, from_x: float, from_y: float, to_x: float, to_y: float, width: float, color: Color`) - Draws a line segment onto a node's canvas - attack direction indicators, lasers, aim guides.
- **Draw Circle On Node** (`node: Node, x: float, y: float, radius: float, color: Color`) - Draws a filled circle onto a node's canvas - the classic soft blob shadow under a character.
- **Draw Ring** (`node: Node, x: float, y: float, radius: float, width: float, color: Color`) - Draws a circle outline onto a node's canvas - selection rings, blast-radius previews.
- **Draw Rect On Node** (`node: Node, x: float, y: float, width: float, height: float, color: Color`) - Draws a filled rectangle onto a node's canvas (x/y = top-left corner).
- **Draw Dashed Line** (`node: Node, from_x: float, from_y: float, to_x: float, to_y: float, dash_length: float, gap_length: float, width: float, color: Color`) - Draws a dashed line segment onto a node's canvas - aim guides, tethers, boundary previews. Dash and gap set the on/off rhythm.
- **Draw Dashed Ring** (`node: Node, x: float, y: float, radius: float, dash_length: float, gap_length: float, width: float, color: Color`) - Draws a dashed circle outline onto a node's canvas - range rings, dashed selection markers. Same dash primitive as Draw Dashed Line, wrapped around the circle.
- **Draw Dashed Rect** (`node: Node, x: float, y: float, width: float, height: float, dash_length: float, gap_length: float, line_width: float, color: Color`) - Draws a dashed rectangle outline onto a node's canvas - selection boxes, build-placement previews, zone markers. The dash rhythm carries continuously around all four sides.
- **Draw Cone** (`node: Node, x: float, y: float, facing_deg: float, fov_deg: float, radius: float, color: Color`) - Draws a filled wedge onto a node's canvas - the attack-telegraph cone (pair with Auto Clear so it follows each frame).
- **Draw Stamp** (`node: Node, texture: Texture2D, x: float, y: float, scale_factor: float, rotation_deg: float`) - Stamps a texture onto a node's canvas - bullet holes, footprints, splats. In persistent mode they pile up like decals.
- **Draw Line Of Sight** (`node: Node, origin_x: float, origin_y: float, facing_deg: float, fov_deg: float, max_range: float, collision_mask: int, color: Color`) - Draws a character's LINE OF SIGHT as a filled fan onto a node's canvas: rays stop at walls so the shape hugs the level. Re-issue each tick with Auto Clear for a live vision cone.
- **Draw Prefab** (`node: Node, prefab: Resource, x: float, y: float, scale_factor: float, rotation_deg: float`) - Replays a DrawingPrefabResource's steps onto a node's canvas at a position, scale, and rotation - a target marker or scorch stamped anywhere.
- **Start Ribbon** (`node: Node, follow: Node, point_count: int, width: float, color: Color`) - Starts a textured ribbon on a node's canvas trailing another node - sword swooshes, skid marks, comet tails. Its update runs automatically.
- **Set Ribbon Texture** (`node: Node, follow: Node, texture: Texture2D`) - Skins a running ribbon with a texture, stretched along its length.
- **Stop Ribbon** (`node: Node, follow: Node`) - Ends the ribbon trailing a node.
- **Set Draw Style** (`node: Node, style: Resource`) - Hands a node's canvas a draw style: every styled row after this one draws with that file's thickness, caps, colour and dashes until it is replaced, popped or reset. The rows that carry their own width and colour are untouched by it.
- **Push Draw Style** (`node: Node, style: Resource`) - Sets a style with the one in force kept underneath it - draw, then Pop Draw Style, and the rows carry on in the style they were in before.
- **Pop Draw Style** (`node: Node`) - Goes back to the style that was in force before the last Push Draw Style.
- **Reset Draw Style** (`node: Node`) - Drops the whole style stack: the canvas draws in its own defaults again.
- **Draw Arc On Node** (`node: Node, x: float, y: float, radius: float, from_degrees: float, to_degrees: float`) - Draws an arc of a circle in the canvas's current draw style - the cooldown sweep, the turn radius, the range band.
- **Draw Pie** (`node: Node, x: float, y: float, radius: float, from_degrees: float, to_degrees: float`) - Draws a filled wedge of a circle in the current draw style - the same two angles as an arc, filled in.
- **Draw Rounded Rect** (`node: Node, x: float, y: float, width: float, height: float, corner_radius: float, filled: String`) - Draws a rectangle with rounded corners from its CENTRE, filled or as an outline - the panel, the selection box, the button plate.
- **Draw Regular Polygon** (`node: Node, x: float, y: float, radius: float, sides: int, angle_degrees: float, filled: String`) - Draws a shape of N equal sides at a radius, from its centre - the hex cell, the warning triangle, the stop sign.
- **Draw Polygon On Node** (`node: Node, points: Array, filled: String`) - Draws a closed outline through a list of positions, filled or hollow. Concave outlines are allowed: the engine triangulates a filled one.
- **Draw Polyline On Node** (`node: Node, points: Array, closed: String`) - Draws a path through a list of positions, open or closed - the route preview, the drawn trail, the border of a claimed region.
- **Draw Text On Node** (`message: String, node: Node, x: float, y: float, size: float`) - Draws a line of text at a spot in the style's colour - the state name over an enemy, the number over a tile, the label on a debug overlay.
- **Draw Texture On Node** (`node: Node, texture: Texture2D, x: float, y: float, width: float, height: float`) - Draws a texture stretched into a box, from its centre, tinted by the style's colour.
- **Draw Grid** (`node: Node, x: float, y: float, width: float, height: float, cell_size: float`) - Draws a grid of rulings filling a box, from its centre - the level editor's floor, the debug overlay's ruler, the graph paper behind a plan.
- **Draw Cross** (`node: Node, x: float, y: float, arm_length: float, angle_degrees: float`) - Draws a cross - the marker on a spot, the refusal over a placement that will not do.
- **Draw Arrow** (`node: Node, from_x: float, from_y: float, to_x: float, to_y: float, head_size: float`) - Draws an arrow from one point to another, its head sized in pixels - a force, a facing, a route, a debug vector.

#### Expressions
- **Canvas Texture** (`node: Node`) - A node's LIVE canvas texture - assign it to a TextureRect, a material, a particle, or a 3D Decal. Updates as the canvas draws.

### Editor Object (`res://addons/eventforge/registration/modules/editor_object_aces.gd`)
the Editor object (plugin lifecycle, docks, menu items, object types).

#### Triggers
- **On Project Files Changed** - Runs whenever the project's files change on disk - something was imported, moved, deleted or added. The place to rescan whatever a tool keeps a list of.
- **On Preferences Changed** - Runs when the user changes anything in Editor Settings. Re-read the preferences a tool draws with, so it follows the theme instead of keeping the old one.
- **On Plugin Enabled** - Runs when the plugin is switched on - at editor start, or the moment you tick it in Project Settings. This is where a plugin hangs its dock, adds its Tools menu item and teaches the editor its object types.
- **On Plugin Disabled** - Runs when the plugin is switched off or the editor closes. Undo here everything On plugin enabled did, or the editor keeps a dock nobody owns.
- **On Object Handed To Plugin** - Runs when the editor hands this plugin an object to edit - the user selected something this plugin said yes to. The object arrives as `object`.
- **On Draw Over 2D Viewport** - The editor's 2D overlay pass. Draw handles, guides or labels on top of the scene with the Drawing actions - the surface arrives as `overlay`.
- **On 2D Viewport Input** - Input that lands in the editor's 2D viewport, before the viewport itself sees it. End the event with Stop This Input Here to keep the viewport from also acting on it.
- **On Draw Gizmo** - A gizmo's own paint pass - what an EditorNode3DGizmo redraws when its node moves or changes.
- **On Item Chosen** (`menu: PopupMenu, item: int`) - Runs when the user picks the item with this id out of the menu. Every item of one menu shares a single handler, so all of them stay together in the emitted file.

#### Actions
- **Set Setting** (`path: String, value: Variant`) - Writes one project setting. It lives in memory until Save settings runs, so a tool that changes several settings writes them all and saves once.
- **Save Settings** - Writes the project settings back to project.godot. Without this, everything Set setting changed is lost when the editor closes.
- **Switch To Workspace** (`workspace: String`) - Brings one of the editor's top tabs to the front - the same click as pressing 2D or Script yourself.
- **Show In FileSystem Dock** (`path: String`) - Reveals a folder or file in Godot's FileSystem dock and selects it - what a tool does after it writes something, so the reader can see what just landed.
- **Open Script At Line** (`line: int`) - Jumps the script editor to a line of the script it already has open - how a tool points at the thing it is complaining about.
- **Add Window** (`window: Node`) - Puts a window or dialog under the editor's own root, which is what makes it show up with the editor's theme and stay on top of it. Free it again when the plugin is disabled.
- **Add Command** (`title: String, key_name: String, handler: Callable`) - Adds one entry to the editor's command palette (Ctrl+Shift+P), so a tool is reachable without a menu of its own.
- **Add Bottom Panel** (`control: Control, title: String`) - Deprecated. Adds a tab to the row Output and Debugger share, at the bottom of the editor. Remove it on plugin disabled or the row keeps a tab nobody owns.
- **Remove Bottom Panel** (`control: Control`) - Deprecated. Takes the plugin's tab back out of the bottom row.
- **Add Tools Menu Item** (`title: String, handler: Callable`) - Adds an item to the editor's Project > Tools menu. Remove it again on plugin disabled or the menu keeps a dead entry.
- **Remove Tools Menu Item** (`title: String`) - Takes the plugin's item back out of Project > Tools.
- **Add Dock** (`control: Control, slot: int`) - Deprecated. Hangs a Control in one of the editor's dock slots. Remove it on plugin disabled - a dock left behind survives the plugin.
- **Remove Dock** (`control: Control`) - Deprecated. Takes a dock back out of the editor.
- **Add Object Type** (`type_name: String, base: String, script: Script, icon: Texture2D`) - Teaches the editor a new object type, so it shows up in Create Node like a built-in one.
- **Remove Object Type** (`type_name: String`) - Takes a custom object type back out of the Create Node dialog.
- **Add Inspector Add-on** (`plugin: EditorInspectorPlugin`) - Registers an Inspector add-on, so your own buttons and fields appear in the Inspector beside the object's own.
- **Remove Inspector Add-on** (`plugin: EditorInspectorPlugin`) - Takes an Inspector add-on back out.
- **Redraw Viewport Overlays** - Asks the editor to run the overlay pass again, so On draw over 2D viewport repaints.
- **Add Item** (`menu: PopupMenu, label: String, id: int`) - Puts one item in a menu. The id is how the menu says which item was picked, so On Item Chosen answers the same number this row was given.
- **Make Panel** (`dock: EditorDock, title: String, slot: int`) - Makes the dock a panel of your own lives in: its name on the tab and the place it opens in. Nothing shows until Add Panel hangs it, and Remove Panel takes it down again.
- **Add Panel** (`dock: EditorDock`) - Hangs the panel in the editor. Put this in On plugin enabled, after Make Panel and Add Scene.
- **Remove Panel** (`dock: EditorDock`) - Takes the panel out of the editor and frees it. Put this in On plugin disabled, or the editor keeps a panel nobody owns.
- **Add Scene** (`dock: EditorDock, scene: String`) - Puts a scene you drew in Godot's scene editor inside the panel. The usual way to give a panel its look: draw the controls, then hang the scene.
- **Add Label** (`name: String, parent: Control, text: String`) - Adds a line of text to a panel.
- **Add Button** (`name: String, parent: Control, text: String`) - Adds a button to a panel. On pressed answers it.
- **Add Text Box** (`name: String, parent: Control, text: String`) - Adds a one-line box the person types in. The hint shows while it is empty.
- **Add Tick** (`name: String, parent: Control, text: String`) - Adds a box the person ticks.
- **Add Slider** (`name: String, parent: Control, low: String, high: String`) - Adds a slider the person drags between two numbers.
- **Add Context Menu** (`plugin: EditorContextMenuPlugin`) - Registers a right-click menu add-on with the Scene dock, so its entries show when a node is right-clicked. Remove it in On plugin disabled.
- **Remove Context Menu** (`plugin: EditorContextMenuPlugin`) - Takes a right-click menu add-on back out.
- **Add Debugger Panel** (`plugin: EditorDebuggerPlugin`) - Registers a Debugger add-on, so its tab shows while the game runs. Remove it in On plugin disabled.
- **Remove Debugger Panel** (`plugin: EditorDebuggerPlugin`) - Takes a Debugger add-on back out.
- **Add Importer Add-on** (`plugin: EditorImportPlugin`) - Registers an importer, so the editor calls it when a file of its type is added. Remove it in On plugin disabled.
- **Remove Importer Add-on** (`plugin: EditorImportPlugin`) - Takes an importer back out.
- **Add Export Hook** (`plugin: EditorExportPlugin`) - Registers an export hook, so the editor calls it as an export begins. Remove it in On plugin disabled.
- **Remove Export Hook** (`plugin: EditorExportPlugin`) - Takes an export hook back out.
- **Add Thumbnail Maker** (`plugin: EditorResourcePreviewGenerator`) - Registers a thumbnail maker, so the FileSystem dock draws its pictures for a file type. Remove it in On plugin disabled.
- **Remove Thumbnail Maker** (`plugin: EditorResourcePreviewGenerator`) - Takes a thumbnail maker back out.

#### Expressions
- **Editor Icon** (`icon_name: String`) - One of the editor's own icons, so a tool's buttons and docks look like the editor around them instead of shipping their own art. The field draws the icon it names as you pick it.
- **Editor Preference** (`path: String`) - One value out of the user's own Editor Settings - their theme colour, grid step, font size. Read it so a tool matches the editor the person in front of it actually set up.
- **Project Setting** (`path: String`) - One value out of this project's own settings. Unlike a preference, it is saved with the project, so every person opening it sees the same answer.
- **Workspace Area** - The big area the 2D, 3D and Script tabs share. A workspace plugin adds its own screen as a child of this in On plugin enabled. On Godot 4.8 and later, something added after that is not shown.
- **Editor Settings** - The editor's own settings object - read a user's grid step, theme or font size from it.
- **Undo History** - The editor's undo / redo history. Put it in a local object variable and add do / undo steps to it, so Ctrl+Z reverses what your tool changed.

### Effect Dial (`res://addons/eventforge/registration/modules/effect_dial_aces.gd`)
the DIAL is the thing the row names, and the shader says what it is called.

#### Conditions
- **Effect Dial Is** (`dial: String, op: String, value: String, target: String`) - True while one dial of this node's effect compares as the row says. Reads `ShaderMaterial.get_shader_parameter`.

#### Actions
- **Set Effect Dial** (`dial: String, value: String, target: String`) - Turns one dial of the effect this node wears. Writes `ShaderMaterial.set_shader_parameter`, with the name taken from the shader rather than typed - a mistyped name is a call Godot accepts and never acts on.
- **Fade Effect Dial** (`target: String, dial: String, from: String, to: String, seconds: String`) - Walks one dial of this node's effect to a new value over time instead of jumping to it - a dissolve, a freeze setting in, a glow coming up. One tween, no state to keep.
- **Make The Effect This Node's Own** (`target: String`) - Gives this node its own copy of the material before anything turns a dial on it. Without it, every dial row written at run time turns the dial for every other node wearing the same `.tres`.

#### Expressions
- **Effect Dial** (`dial: String, target: String`) - Reads one dial of this node's effect back. Use it in any value field - the name is picked from the shader, so a read can no longer quietly return nothing.

### Environment (`res://addons/eventforge/registration/modules/environment_aces.gd`)
the ENVIRONMENT vocabulary: what the whole world looks like, said in words.

#### Conditions
- **Is Volumetric Fog On** (`target: String`) - True while Volumetric fog is on. Reads `Environment.volumetric_fog_enabled`, and answers false on a node holding no environment at all.
- **Are Reflections On** (`target: String`) - True while reflections are on. Reads `Environment.ssr_enabled`, and answers false on a node holding no environment at all.
- **Is Indirect Light On** (`target: String`) - True while indirect light is on. Reads `Environment.ssil_enabled`, and answers false on a node holding no environment at all.
- **Is Global Illumination On** (`target: String`) - True while global illumination is on. Reads `Environment.sdfgi_enabled`, and answers false on a node holding no environment at all.
- **Is Occlusion On** (`target: String`) - True while the corners and creases of the scene are being darkened. Reads `Environment.ssao_enabled`, and answers false on a node holding no environment at all.

#### Actions
- **Set Saturation** (`value: String`) - How colourful the whole picture is: 1 is untouched, 0 is grey, above 1 is louder. The one row that turns a flashback grey and a power-up garish. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.adjustment_saturation`.
- **Fade Saturation** (`value: String, seconds: String`) - Walks the world's saturation to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.adjustment_saturation` on this scene's own copy of the environment.
- **Set Contrast** (`value: String`) - How far the darks and the lights are pushed apart: 1 is untouched, below 1 is flat and hazy, above 1 is hard. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.adjustment_contrast`.
- **Fade Contrast** (`value: String, seconds: String`) - Walks the world's contrast to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.adjustment_contrast` on this scene's own copy of the environment.
- **Set Picture Brightness** (`value: String`) - How bright the finished picture is, after every light in the scene has had its say: 1 is untouched. Different from a light's brightness, which changes what one lamp does. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.adjustment_brightness`.
- **Fade Picture Brightness** (`value: String, seconds: String`) - Walks the world's picture brightness to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.adjustment_brightness` on this scene's own copy of the environment.
- **Set Exposure** (`value: String`) - How much light the camera lets in before the picture is made: 1 is untouched, higher blows the highlights out, lower sinks everything into the dark. What a flashbang and a slow walk out of a cave both need. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.tonemap_exposure`.
- **Fade Exposure** (`value: String, seconds: String`) - Walks the world's exposure to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.tonemap_exposure` on this scene's own copy of the environment.
- **Set Glow Bloom** (`value: String`) - How much of the picture bleeds into the glow, not just the bright parts: 0 is only what is over the threshold, 1 is everything. Switches the glow on as well, because it does nothing without it. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.glow_bloom`.
- **Fade Glow Bloom** (`value: String, seconds: String`) - Walks the world's glow bloom to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.glow_bloom` on this scene's own copy of the environment.
- **Set Glow Threshold** (`value: String`) - How bright a thing has to be before it glows at all: 1 is the usual line, lower makes more of the scene bleed, higher keeps the glow for the neon and the fire only. Switches the glow on as well. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.glow_hdr_threshold`.
- **Set Fog Floor** (`value: String`) - The height the fog lies at, in metres, so it pools in a valley and thins out over a hill. Switches the fog on as well, because it does nothing without it. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.fog_height`.
- **Set Fog Floor Thickness** (`value: String`) - How fast the fog thins out above its floor. 0 leaves the fog the same all the way up; a small number keeps it lying on the ground the way a morning mist does. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.fog_height_density`.
- **Fade Fog Floor Thickness** (`value: String, seconds: String`) - Walks the world's fog floor thickness to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.fog_height_density` on this scene's own copy of the environment.
- **Set Aerial Perspective** (`value: String`) - How much of the sky's own colour the far distance picks up, as a fraction: 0 is none, 1 is the far hills the same colour as the sky behind them. The thing that makes a view read as miles rather than metres. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.fog_aerial_perspective`.
- **Fade Aerial Perspective** (`value: String, seconds: String`) - Walks the world's aerial perspective to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.fog_aerial_perspective` on this scene's own copy of the environment.
- **Set Fog Sun Glow** (`value: String`) - How much the fog lights up around the sun, as a fraction: 0 is flat fog, 1 is the glare you look away from when you face into a low sun. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.fog_sun_scatter`.
- **Fade Fog Sun Glow** (`value: String, seconds: String`) - Walks the world's fog sun glow to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.fog_sun_scatter` on this scene's own copy of the environment.
- **Set Volumetric Thickness** (`value: String`) - How thick the air itself is, for the fog that lights up and casts shadows rather than the flat kind. Small numbers: 0.05 is a room with dust in the light, 0.5 is a swamp. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.volumetric_fog_density`.
- **Fade Volumetric Thickness** (`value: String, seconds: String`) - Walks the world's volumetric thickness to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.volumetric_fog_density` on this scene's own copy of the environment.
- **Set Volumetric Colour** (`value: Color`) - The colour the thick air is, before any light falls through it - green for a swamp, brown for a dust storm, white for steam. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.volumetric_fog_albedo`.
- **Fade Volumetric Colour** (`value: Color, seconds: String`) - Walks the world's volumetric colour to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.volumetric_fog_albedo` on this scene's own copy of the environment.
- **Set Volumetric Reach** (`value: String`) - How far from the camera the thick air is worked out at all, in metres. Shorter is cheaper and ends in a visible edge; longer costs frames. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.volumetric_fog_length`.
- **Fade Volumetric Reach** (`value: String, seconds: String`) - Walks the world's volumetric reach to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Environment.volumetric_fog_length` on this scene's own copy of the environment.
- **Turn Volumetric Fog On** - The fog that fills the air rather than sitting flat over the picture - it lights up where a lamp shines through it and goes dark where something blocks it. Costs frames. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.volumetric_fog_enabled`.
- **Turn Volumetric Fog Off** - The fog that fills the air rather than sitting flat over the picture - it lights up where a lamp shines through it and goes dark where something blocks it. Costs frames. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.volumetric_fog_enabled`.
- **Turn Reflections On** - Whether shiny surfaces reflect what is already on the screen - the wet floor that shows the room above it. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.ssr_enabled`.
- **Turn Reflections Off** - Whether shiny surfaces reflect what is already on the screen - the wet floor that shows the room above it. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.ssr_enabled`.
- **Turn Indirect Light On** - Whether a lit surface throws its own colour onto what is beside it - the red wall that makes the white floor beside it pink. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.ssil_enabled`.
- **Turn Indirect Light Off** - Whether a lit surface throws its own colour onto what is beside it - the red wall that makes the white floor beside it pink. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.ssil_enabled`.
- **Turn Global Illumination On** - Whether light bounces around the whole scene by itself, so a room with one window is lit rather than black in the corners. The most expensive switch here. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.sdfgi_enabled`.
- **Turn Global Illumination Off** - Whether light bounces around the whole scene by itself, so a room with one window is lit rather than black in the corners. The most expensive switch here. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.sdfgi_enabled`.
- **Set Backdrop** (`value: String, colour: Color`) - What is drawn behind everything else. A sky is what an outdoor scene wants; a colour is what a menu and a stylised level want, painted from the Colour field beside this one; the clear colour is the same idea taken from Project Settings instead, so every scene set to it changes together. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.background_mode`.
- **Set Tone Map** (`value: String, white: String, agx_contrast: String`) - How the brightness the scene really has is squeezed into the range a screen can show. Linear is no squeezing at all and blows out; filmic and ACES roll the highlights off the way a camera does; AgX keeps the colour in a very bright highlight instead of letting it go white. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.tonemap_mode`.
- **Set Glow Blend** (`value: String`) - How the glow is mixed back over the picture. Additive is the brightest and blows out fastest; screen keeps the bright parts under control; soft light is the gentlest; replace shows the glow alone, which is what a dream sequence wants. Switches the glow on as well. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.glow_blend_mode`.
- **Set Colour Grade** (`value: String`) - A picture that says what every colour in the scene turns into - the one file that makes a level read as a memory, a poison haze or a night-vision goggle. Blank it with null to go back to the colours as they are. Switches the picture adjustments on as well. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.adjustment_color_correction`.
- **Set Glow Levels** (`spread: String`) - Lays down all seven of the glow's blur levels at once, as seven numbers you write. Level 1 is the sharpest and finest, level 7 the widest and softest, so numbers leaning on the low levels keep the glow around what is glowing and numbers leaning on the high ones wash it across the screen. The field suggests three shapes to start from and accepts any seven numbers instead. Switches the glow on as well; Set Glow Level sets any single level by hand.
- **Set Glow Level** (`level: String, amount: String`) - Sets ONE of the glow's seven blur levels, for a project changing a single one rather than writing all seven at once. Level 1 is the sharpest and finest blur, level 7 the widest and softest. Switches the glow on as well.
- **Turn Occlusion On At Quality** (`quality: String`) - Darkens the corners and creases of a 3D scene, which is what makes it look solid, and says how carefully at the same time. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.ssao_enabled` and `RenderingServer.environment_set_ssao_quality`.
- **Turn Occlusion Off** - Switches the darkened corners off again, and gives the frames back. Forward+ only - on Mobile and Compatibility the row does nothing. Writes `Environment.ssao_enabled`.
- **Turn Indirect Light On At Quality** (`quality: String`) - Lets a lit surface throw its own colour onto what is beside it, and says how carefully at the same time. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.ssil_enabled` and `RenderingServer.environment_set_ssil_quality`.
- **Turn Global Illumination On At Quality** (`quality: String`) - Lets light bounce around the whole scene by itself, and says how many rays are traced to work it out. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.sdfgi_enabled` and `RenderingServer.environment_set_sdfgi_ray_count`.
- **Turn Reflections On At Quality** (`quality: String`) - Lets shiny surfaces reflect what is already on the screen, and says how carefully a rough surface blurs its reflection. Forward+ only - on Mobile and Compatibility the row does nothing. Gives this scene its own copy of the environment first, so an environment file shared with other scenes never changes under them. Writes `Environment.ssr_enabled` and `RenderingServer.environment_set_ssr_roughness_quality`.
- **Set Sky Top** (`value: Color`) - The colour of the sky straight overhead. Deep blue at noon, indigo at dusk, black with a hint of blue at night. Gives this scene its own copy of the sky material first, so a sky file shared with other scenes never changes under them. A scene whose backdrop is not a procedural sky is left completely alone - the row does nothing rather than erroring, and the Doctor says so. Writes `ProceduralSkyMaterial.sky_top_color`.
- **Fade Sky Top** (`value: Color, seconds: String`) - Walks the sky's sky top to a new value over time instead of jumping to it - one tween, no state to keep, and the whole of a sunset. Gives this scene its own copy of the sky material first. Does nothing on a scene whose backdrop is not a procedural sky.
- **Set Sky Horizon** (`value: Color`) - The colour the sky fades to where it meets the ground. The whole of a sunset is this one colour going orange while the top goes dark. Gives this scene its own copy of the sky material first, so a sky file shared with other scenes never changes under them. A scene whose backdrop is not a procedural sky is left completely alone - the row does nothing rather than erroring, and the Doctor says so. Writes `ProceduralSkyMaterial.sky_horizon_color`.
- **Fade Sky Horizon** (`value: Color, seconds: String`) - Walks the sky's sky horizon to a new value over time instead of jumping to it - one tween, no state to keep, and the whole of a sunset. Gives this scene its own copy of the sky material first. Does nothing on a scene whose backdrop is not a procedural sky.
- **Set Sky Ground** (`value: Color`) - The colour drawn below the horizon, under everything the level itself puts there. Brown for earth, grey-green for a moor, near-black for a night scene. Gives this scene its own copy of the sky material first, so a sky file shared with other scenes never changes under them. A scene whose backdrop is not a procedural sky is left completely alone - the row does nothing rather than erroring, and the Doctor says so. Writes `ProceduralSkyMaterial.ground_bottom_color`.
- **Fade Sky Ground** (`value: Color, seconds: String`) - Walks the sky's sky ground to a new value over time instead of jumping to it - one tween, no state to keep, and the whole of a sunset. Gives this scene its own copy of the sky material first. Does nothing on a scene whose backdrop is not a procedural sky.
- **Set Sun Size** (`value: String`) - How wide the sun's disc is drawn, in degrees. Our own sun is about half a degree; a fat, low, hazy sun is several. Needs a DirectionalLight3D in the scene for there to be a sun at all. Gives this scene its own copy of the sky material first, so a sky file shared with other scenes never changes under them. A scene whose backdrop is not a procedural sky is left completely alone - the row does nothing rather than erroring, and the Doctor says so. Writes `ProceduralSkyMaterial.sun_angle_max`.
- **Fade Sun Size** (`value: String, seconds: String`) - Walks the sky's sun size to a new value over time instead of jumping to it - one tween, no state to keep, and the whole of a sunset. Gives this scene its own copy of the sky material first. Does nothing on a scene whose backdrop is not a procedural sky.
- **Set Sky Energy** (`value: String`) - How bright the whole sky is, as a fraction: 1 is untouched. It lights the scene as well as filling the picture, so turning it down darkens everything the sky was lighting. Gives this scene its own copy of the sky material first, so a sky file shared with other scenes never changes under them. A scene whose backdrop is not a procedural sky is left completely alone - the row does nothing rather than erroring, and the Doctor says so. Writes `ProceduralSkyMaterial.energy_multiplier`.
- **Fade Sky Energy** (`value: String, seconds: String`) - Walks the sky's sky energy to a new value over time instead of jumping to it - one tween, no state to keep, and the whole of a sunset. Gives this scene its own copy of the sky material first. Does nothing on a scene whose backdrop is not a procedural sky.
- **Use Procedural Sky** - Puts Godot's own drawn sky behind everything - a gradient from the top colour down through the horizon to the ground, with the sun of any DirectionalLight3D in the scene painted on it - and sets the backdrop to sky so it is actually drawn. This is the sky the five sky words move; a scene without it is what makes them quietly do nothing.
- **Use Panorama Sky** (`image: String`) - Wraps one picture around the whole world as the sky - a photographed or painted panorama, which is what a stylised or a photoreal scene wants instead of a drawn gradient. Sets the backdrop to sky so it is actually drawn. The five sky words do not reach a panorama: those are the drawn sky's own colours.

#### Expressions
- **Saturation** (`target: String`) - Reads the world's saturation back: `Environment.adjustment_saturation`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Contrast** (`target: String`) - Reads the world's contrast back: `Environment.adjustment_contrast`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Picture Brightness** (`target: String`) - Reads the world's picture brightness back: `Environment.adjustment_brightness`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Exposure** (`target: String`) - Reads the world's exposure back: `Environment.tonemap_exposure`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Glow Bloom** (`target: String`) - Reads the world's glow bloom back: `Environment.glow_bloom`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Glow Threshold** (`target: String`) - Reads the world's glow threshold back: `Environment.glow_hdr_threshold`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Fog Floor** (`target: String`) - Reads the world's fog floor back: `Environment.fog_height`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Fog Floor Thickness** (`target: String`) - Reads the world's fog floor thickness back: `Environment.fog_height_density`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Aerial Perspective** (`target: String`) - Reads the world's aerial perspective back: `Environment.fog_aerial_perspective`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Fog Sun Glow** (`target: String`) - Reads the world's fog sun glow back: `Environment.fog_sun_scatter`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Volumetric Thickness** (`target: String`) - Reads the world's volumetric thickness back: `Environment.volumetric_fog_density`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Volumetric Colour** (`target: String`) - Reads the world's volumetric colour back: `Environment.volumetric_fog_albedo`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Volumetric Reach** (`target: String`) - Reads the world's volumetric reach back: `Environment.volumetric_fog_length`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Backdrop** (`target: String`) - Reads the world's backdrop back: `Environment.background_mode`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Tone Map** (`target: String`) - Reads the world's tone map back: `Environment.tonemap_mode`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Glow Blend** (`target: String`) - Reads the world's glow blend back: `Environment.glow_blend_mode`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Colour Grade** (`target: String`) - Reads the world's colour grade back: `Environment.adjustment_color_correction`. A node holding no environment at all answers with the value a new one starts on. Use it in any value field.
- **Sky Top** - Reads the sky's sky top back: `ProceduralSkyMaterial.sky_top_color`. A scene with no sky, or one wearing a panorama or a sky shader, answers with the value a new sky starts on. Use it in any value field.
- **Sky Horizon** - Reads the sky's sky horizon back: `ProceduralSkyMaterial.sky_horizon_color`. A scene with no sky, or one wearing a panorama or a sky shader, answers with the value a new sky starts on. Use it in any value field.
- **Sky Ground** - Reads the sky's sky ground back: `ProceduralSkyMaterial.ground_bottom_color`. A scene with no sky, or one wearing a panorama or a sky shader, answers with the value a new sky starts on. Use it in any value field.
- **Sun Size** - Reads the sky's sun size back: `ProceduralSkyMaterial.sun_angle_max`. A scene with no sky, or one wearing a panorama or a sky shader, answers with the value a new sky starts on. Use it in any value field.
- **Sky Energy** - Reads the sky's sky energy back: `ProceduralSkyMaterial.energy_multiplier`. A scene with no sky, or one wearing a panorama or a sky shader, answers with the value a new sky starts on. Use it in any value field.

### Facing (`res://addons/eventforge/registration/modules/facing_aces.gd`)
Facing: mirror and flip, on every host that can do it

#### Conditions
- **Is Mirrored** (`target: String`) - True while this node's picture is mirrored - which way the character is facing.
- **Is Flipped** (`target: String`) - True while this node's picture is upside down.
- **Is Mirrored** (`target: String`) - True while this node's picture is mirrored - which way the character is facing.
- **Is Flipped** (`target: String`) - True while this node's picture is upside down.
- **Is Mirrored** (`target: String`) - True while this node's picture is mirrored - which way the character is facing.
- **Is Flipped** (`target: String`) - True while this node's picture is upside down.
- **Is Mirrored** (`target: String`) - True while this node's picture is mirrored - which way the character is facing.
- **Is Flipped** (`target: String`) - True while this node's picture is upside down.
- **Is Mirrored** (`target: String`) - True while this object is mirrored, read off its own X scale.
- **Is Mirrored** (`target: String`) - True while this 3D object is mirrored along X.
- **Is Mirrored** (`target: String`) - True while this UI element is mirrored.

#### Actions
- **Set Mirrored** (`mirrored: String, target: String`) - Mirrors this node's picture left-to-right - the way a 2D character faces.
- **Set Mirrored** (`mirrored: String, target: String`) - Mirrors this node's picture left-to-right - the way a 2D character faces.
- **Set Mirrored** (`mirrored: String, target: String`) - Mirrors this node's picture left-to-right - the way a 2D character faces.
- **Set Flipped** (`flipped: String, target: String`) - Turns this node's picture upside down, or puts it back the right way up.
- **Set Flipped** (`flipped: String, target: String`) - Turns this node's picture upside down, or puts it back the right way up.
- **Set Flipped** (`flipped: String, target: String`) - Turns this node's picture upside down, or puts it back the right way up.
- **Set Mirrored (whole object)** (`mirrored: String, target: String`) - Mirrors this object AND everything under it - the picture, the hitbox, the muzzle point and the ray all face the same way.
- **Set Mirrored** (`mirrored: String`) - Mirrors a 3D object along X. Worth knowing: a negative scale flips the mesh's winding, so lighting and backface culling see it inside out - Turn Around is usually what you want instead.
- **Set Mirrored** (`mirrored: String`) - Mirrors a 3D label along X - readable backwards, which is the point when it is a decal or a sign seen from behind.
- **Turn Around** (`target: String`) - Turns a 3D object to face the other way - half a turn about its up axis. The honest 3D answer to mirroring: nothing is inside out afterwards.
- **Face Direction Of Movement** (`velocity: String, target: String`) - Faces the way this object is moving, and leaves it facing that way when it stops - the one line every platformer writes by hand.
- **Face Object** (`object: String, target: String`) - Turns this object to face another one - an enemy looking at the player, a shopkeeper looking at whoever walked in.
- **Keep Upright** (`target: String`) - Re-negates a child's X scale so it does NOT come along when this object mirrors - what keeps a name plate readable instead of writing it backwards.
- **Set Mirrored** (`mirrored: String, target: String`) - Mirrors a UI element in place. The pivot is moved to its middle first, which is the half everyone forgets - without it the panel mirrors AND jumps sideways.
- **Mirror The View** (`mirrored: String`) - Mirrors everything this camera sees - a mirror world, a reflection, a level played backwards.
- **Mirror The View** (`mirrored: String, target: String`) - Mirrors what a sub-viewport shows - the rear-view mirror, the security monitor, the reflection in the water.
- **Set Tile Flipped** (`coords: String, mirrored: String, target: String`) - Mirrors the tile already sitting at a cell, keeping its tileset and its tile - how one wall art asset covers both sides of a corridor.
- **Mirror Path** - Mirrors every point of this path about x = 0 - the second half of a symmetric level, or a patrol route reused facing the other way.

### File (`res://addons/eventforge/registration/modules/file_aces.gd`)
File management (read / write / JSON, plus directory + file operations).

#### Triggers
- **On Files Dropped** (`files: PackedStringArray`) - Runs when the player drags files from their desktop onto the game window and lets go. DESKTOP ONLY: Windows, macOS and Linux raise it, and a web or mobile build never does, so keep another way in beside it.
- **On A File Chosen** (`path: String`) - Runs when the player answered an Ask row by picking a file. Both Ask rows end here, so a sheet that asks two different questions remembers which one it asked.
- **On The Ask Cancelled** - Runs when the player closed an Ask row's chooser without picking anything. Put whatever was waiting on the answer back the way it was here.
- **On Unpack Progress** (`entries: int, bytes: int, total: int`) - Runs once per entry an unpack writes, with what has landed so far and how many entries the archive holds - the two numbers a progress bar is made of. THE WHOLE UNPACK HAPPENS INSIDE THE ONE ROW: there is no waiting in the loop, so these arrive in a burst and the window repaints once the row is done. What a bar reads off them is how far the run got, not the run happening.
- **On Unpack Refused** (`entry: String, reason: String`) - Runs when the guard stopped an unpack: an entry resolved to a path outside the folder it was being written into. Nothing more is written after this. Say so on screen - a refused archive is a broken or a hostile one, and the player is the only one who can decide which.
- **On Unpack Finished** (`entries: int, bytes: int, skipped: int`) - Runs when an unpack reached the last entry with nothing refused. The files are on disk by now, so this is where whatever was waiting for them starts - and the third number says whether they are all there.

#### Conditions
- **File Exists** (`path: String`) - True when a file exists at that path, so you can check before reading or writing it.
- **Directory Exists** (`path: String`) - True when a folder exists at that path, useful before creating or listing it.
- **Scene File Is Data-Only** (`path: String`) - True when a scene file brings nothing in from outside the game: no script written inside it, nothing built by a value in a node's body, and every file it points at under res://, which is the game's own. It reads the file's own resource table as TEXT, tag by tag the way the engine's own parser reads it, and instantiates nothing. Ask it above a row that builds a scene which did not come with the game - a level the player built, a pack somebody sent them - because a scene file can name a script, and building one runs that script with everything this game can reach. Anything it cannot read as a scene table answers false, because an unfamiliar file is not a file that has been cleared. A true answer means the file brings no code of its OWN: a cleared scene may still hold a connection, an animation track or a placeholder that reaches your game's own methods, so it is still somebody else's data.

#### Actions
- **Write Text File** (`path: String, text: String`) - Saves text to a file, overwriting anything already there (great for save data). If the file cannot be opened - the folder is not there, or the place is read-only, like res:// in an exported game - nothing is written and no error is shown.
- **Append To File** (`path: String, text: String`) - Adds text to the end of an existing file without erasing it (handy for logs).
- **Delete File** (`path: String`) - Permanently deletes a file (or an empty folder) from disk.
- **Copy File** (`from: String, to: String`) - Copies a file from one path to another, leaving the original in place.
- **Move / Rename File** (`from: String, to: String`) - Moves or renames a file (or folder) to a new path.
- **Make Directory** (`path: String`) - Creates a folder, building any missing parent folders along the way.
- **Remove Directory** (`path: String`) - Deletes an empty folder (clear out its files first).
- **Write Text File (in a folder)** (`path: String, text: String, folder: String`) - Saves text to a file inside a folder, optionally creating the folders on the way. The folder line is emitted above the write and shown in the row, never behind your back.
- **Open The Player's Data Folder** (`path: String`) - Opens the player's own data folder in their desktop file browser - the real folder user:// stands for on that machine.
- **Ask For A File To Open** (`filters: PackedStringArray`) - Opens the player's own file chooser so they can pick a file to read. The answer arrives as On a file chosen, or as On the ask cancelled - both of which the sheet needs an event for, because the emitted line calls them by name. A platform with no chooser of its own, and one that has one but could not open it, both fall through to the engine's own window, so the row always ends at one of those two events.
- **Ask Where To Save** (`filters: PackedStringArray`) - Opens the player's own save chooser so they can name a file and a folder to write into. Nothing is written by this row: the path arrives as On a file chosen, and a write row does the writing. A platform with no chooser of its own, and one that has one but could not open it, both fall through to the engine's own window.
- **Pack Folder Into Zip** (`folder: String, archive: String`) - Writes the files in one folder into a .zip archive, using the engine's own packer. The loop is emitted into your script, so you can see exactly which files it walks - the ones directly in that folder, not the ones inside its subfolders.
- **Unpack Zip Into Folder** (`archive: String, folder: String`) - Reads a .zip archive and writes its entries into a folder. Every entry's path is checked against that folder BEFORE anything is written, and an entry that points outside it stops the unpack and raises On Unpack Refused - a zip is content somebody else made, and its entries name their own paths. The run reports itself through On Unpack Progress, and ends at On Unpack Finished, both of which the emitted loop calls by name. An entry the reader answers with no bytes for - a truncated or corrupted archive, and an entry that really is empty, which reads exactly the same way - is SKIPPED rather than written as a 0-byte file, and so is one the machine refuses to write; On Unpack Finished counts them, so a run that reached the end without unpacking all of it says so.
- **Show In The File Manager** (`path: String`) - Opens the player's own file browser with that file selected, so they can see what the game just wrote. DESKTOP ONLY: Windows, macOS and Linux open a window, and a web or mobile build does nothing at all - so say on screen where the file went as well.
- **Save Branch As Scene File** (`branch: Node, path: String`) - Writes a branch of the running game out as a scene file, so a level, a room or a ship the player assembled can be loaded again later. It walks the branch first and lends every ownerless node under it the branch root as its owner, because Godot writes out only what the root owns - that walk is the whole reason this is a row and not one line - and gives that ownership back once the file is packed, so the running game is left as it was and a branch inside a branch you already saved still writes a whole file. Editor Tools ▸ Save Node As Scene is the same job on the editor's side of the line, packing the node you are editing from a Tool sheet; this is the game's side, writing what the player made. Both the pack and the write report a failure through the debugger rather than doing nothing quietly.

#### Expressions
- **Read Text File** (`path: String`) - Returns the whole file's contents as text (empty if it's missing or unreadable).
- **File Size (bytes)** (`path: String`) - Returns a file's size in bytes, or zero if the file doesn't exist.
- **List Files** (`path: String`) - Returns the list of file names inside a folder (empty if the folder is missing).
- **List Subdirectories** (`path: String`) - Returns the list of subfolder names inside a folder.
- **Read Text File (or a fallback)** (`path: String, fallback: String`) - Reads a whole file as text, using the fallback you name when the file is not there. The guard is written into the line and shown on the row, so nothing happens that the code does not say.
- **Image From File** (`path: String, fallback: String`) - Reads a picture from outside the project and answers with a texture, ready to hand to a Sprite or a TextureRect. No import step is involved: what you get back is a texture in a variable, and it lives only as long as something holds it.
- **Sound From File** (`path: String, fallback: String`) - Reads a sound from outside the project and answers with an audio stream, ready to hand to a player node. The line names one reader per format the engine decodes at runtime, so a file it cannot decode reads as the fallback rather than as silence nobody explained.
- **Safe File Name** (`name: String, fallback: String`) - Answers with a file name that a file system will actually accept, using the engine's own validate_filename: the characters it refuses become underscores. A name that comes out empty answers with the fallback you name, so a player who typed nothing still gets a file rather than an error.
- **Free File Path** (`path: String, at_most: int`) - Answers with the nearest path that has no file at it yet. A path that is free is answered back unchanged; one that is taken gets a number before its extension - shot.png, then shot_1.png, then shot_2.png - and the first free one is the answer. This asks about FILES: a folder sitting at that path is not seen.

### Focus And Exposure (`res://addons/eventforge/registration/modules/focus_and_exposure_aces.gd`)
the LENS vocabulary: what the camera lets in, and what it keeps sharp.

#### Conditions
- **Is Auto Exposure On** (`target: String`) - True while the lens is adjusting itself to how bright the picture is. Reads `attributes.auto_exposure_enabled`.
- **Is Auto Exposure On** (`target: String`) - True while the lens is adjusting itself to how bright the picture is. Reads `camera_attributes.auto_exposure_enabled`.

#### Actions
- **Set Camera Exposure** (`value: String`) - How much light the lens lets in: 1 is untouched, 2 is twice as bright, 0.5 is half. Different from the world's exposure, which is applied to the finished picture - this one belongs to the camera, so two cameras in one scene can see the same room differently. Applies to this camera. Gives this node its own copy of the camera attributes first, so an attributes file shared with other cameras never changes under them - a slot holding nothing is given a practical lens, and one somebody filled with a physical lens keeps it. Writes `attributes.exposure_multiplier`.
- **Fade Camera Exposure** (`value: String, seconds: String`) - Walks the camera exposure to a new value over time instead of jumping to it - one tween, no state to keep, and the whole of a fade to white. Gives this node its own copy of the camera attributes first. Writes `attributes.exposure_multiplier`.
- **Turn Auto Exposure On** (`speed: String, least: String, most: String`) - Lets the lens open and close by itself with how bright the picture is - the eye adjusting when the player walks out of a cave. Forward+ only: on Mobile and Compatibility the row does nothing rather than erroring. Applies to this camera. Gives this node its own copy of the camera attributes first, so an attributes file shared with other cameras never changes under them - a slot holding nothing is given a practical lens, and one somebody filled with a physical lens keeps it. Writes `attributes.auto_exposure_enabled`.
- **Turn Auto Exposure Off** - Puts the lens back under the sheet's control, at whatever exposure it had drifted to. Forward+ only: on Mobile and Compatibility the row does nothing rather than erroring. Writes `attributes.auto_exposure_enabled`.
- **Set Camera Exposure** (`value: String`) - How much light the lens lets in: 1 is untouched, 2 is twice as bright, 0.5 is half. Different from the world's exposure, which is applied to the finished picture - this one belongs to the camera, so two cameras in one scene can see the same room differently. Applies to every camera that has none of its own. Gives this node its own copy of the camera attributes first, so an attributes file shared with other cameras never changes under them - a slot holding nothing is given a practical lens, and one somebody filled with a physical lens keeps it. Writes `camera_attributes.exposure_multiplier`.
- **Fade Camera Exposure** (`value: String, seconds: String`) - Walks the camera exposure to a new value over time instead of jumping to it - one tween, no state to keep, and the whole of a fade to white. Gives this node its own copy of the camera attributes first. Writes `camera_attributes.exposure_multiplier`.
- **Turn Auto Exposure On** (`speed: String, least: String, most: String`) - Lets the lens open and close by itself with how bright the picture is - the eye adjusting when the player walks out of a cave. Forward+ only: on Mobile and Compatibility the row does nothing rather than erroring. Applies to every camera that has none of its own. Gives this node its own copy of the camera attributes first, so an attributes file shared with other cameras never changes under them - a slot holding nothing is given a practical lens, and one somebody filled with a physical lens keeps it. Writes `camera_attributes.auto_exposure_enabled`.
- **Turn Auto Exposure Off** - Puts the lens back under the sheet's control, at whatever exposure it had drifted to. Forward+ only: on Mobile and Compatibility the row does nothing rather than erroring. Writes `camera_attributes.auto_exposure_enabled`.
- **Focus On** (`subject: String, beyond: String, seconds: String`) - Puts the sharp part of the picture on something and lets everything behind it go soft - the shot that says look here. Takes a node to measure the distance to, or the distance itself in metres, so a cutscene can focus on the speaker and a menu can focus on a fixed plane. Gives this camera its own copy of the camera attributes first, and does nothing at all on a camera somebody fitted with a physical lens. Writes `attributes.dof_blur_far_enabled` and `attributes.dof_blur_far_distance`, and walks `attributes.dof_blur_far_transition`.
- **Focus Everywhere** (`seconds: String`) - Takes the blur off and makes the whole picture sharp again, easing it out rather than cutting - the shot coming back from a close-up. The blur amount is put back where it was once the far blur is off, so the next Focus On starts from the same lens it did the first time. Gives this camera its own copy of the camera attributes first, and does nothing at all on a camera somebody fitted with a physical lens.

#### Expressions
- **Camera Exposure** (`target: String`) - Reads the camera exposure back: `attributes.exposure_multiplier`. Answers for this camera, and answers with the value a new lens starts on when the node is carrying none. Use it in any value field.
- **Camera Exposure** (`target: String`) - Reads the camera exposure back: `camera_attributes.exposure_multiplier`. Answers for every camera that has none of its own, and answers with the value a new lens starts on when the node is carrying none. Use it in any value field.
- **Focus Distance** (`target: String`) - How many metres away the picture stops being sharp, as Focus On last left it. Reads `attributes.dof_blur_far_distance`. Use it in any value field.

### Game Accessibility (`res://addons/eventforge/registration/modules/game_accessibility_aces.gd`)
Accessibility for the GAME: the options every project should be one row

#### Conditions
- **Any Input Received** (`listening: String`) - True on the next key, button or click after Start Listening For, used inside an input event - whatever the player pressed is what they want bound.
- **No Flashing** - True while the player has asked for no flashing - guard a strobe with it and fade in the other branch.

#### Actions
- **Start Listening For** (`listening: String, action: String`) - Marks a control as the one being rebound, so the next input the player gives belongs to it. The first row of a remap screen.
- **Rebind Control To** (`action: String, event: String`) - Takes the old bindings off a control and puts the new one on, in one row - the middle of a remap screen. Save Bindings afterwards to keep it.
- **Stop Listening** (`listening: String`) - Ends the rebind, so ordinary controls work again. Put it right after the Rebind row and on the Cancel button.
- **Treat Control As A Toggle** (`action: String, held: String, as_toggle: String`) - One row that makes a held control work either way: held down while the setting is off, pressed once on and once off while it is on. Every other row asks the yes-no variable, so nothing else changes.
- **Play Sound With Caption** (`path: String, caption: String, bus: String, volume_db: String`) - Plays a sound and shows its caption on the HUD caption strip. It plays on this node, so a Queue Free in the same event cuts it off: Wait first. Blank caption means the sound carries no information and needs none.
- **Show Caption** (`caption: String`) - Puts one line on the caption strip, for a sound played some other way or for something that makes no sound at all.
- **Set Effect Strength** (`percent: String`) - One dial every shake, kick and flash multiplies itself by. A player who gets motion sick turns it to 0 and keeps the game.
- **Set No Flashing** (`on: String`) - Turns every flash into a fade for players with photosensitive epilepsy. Ask it before a flash row and fade instead.
- **Set Text Size Scale** (`scale: String`) - One number every text size multiplies by, so a whole game's text grows together instead of one label at a time.
- **Use Palette** (`palette: String, path: String`) - Swaps the colour set the game draws with, so a colour-blind player can pick one they can tell apart. Keep each palette as a data asset and show the swatches beside the name.
- **Set Aim Assist Radius** (`radius: String`) - How generous the aim is, as a player setting rather than a designer's guess - the pick radius a shot searches within.
- **Speak** (`text: String`) - Reads a line out loud in the player's own language, using the voices their system already has. Does nothing where there is no voice, so it is safe to leave in.
- **Stop Speaking** - Cuts off whatever is being spoken - put it before the next Speak so two lines never talk over each other.

#### Expressions
- **Effect Strength** - The effect dial as 0 to 1, 1 when nobody has set it - multiply a shake or a kick by it.
- **Text Size Scale** - The text dial, 1 when nobody has set it - multiply a Set Font Size by it.
- **Aim Assist Radius** - The aim-help dial, 0 when nobody has set it - hand it to the row that picks the nearest target.

### Game Feel (`res://addons/eventforge/registration/modules/game_feel_aces.gd`)
Game Feel: the five snippets every game copies, as rows.

#### Actions
- **Shake** (`amount: String, target: String`) - Jolts this camera by a random offset for one tick. Run it every tick while a hit lands.
- **Hitstop** (`seconds: String, scale: String`) - Slows the whole game to a crawl for a moment and then restores it - the punch a hit lands with.
- **Bob** (`base: String, time: String, frequency: String, magnitude: String, target: String`) - Floats this object up and down on a sine wave. Run it every tick.
- **Flash** (`colour: String, seconds: String`) - Tints this object for a moment and then puts it back - the damage flash.
- **Ease Size Back** (`rate: String`) - Eases this object's size back to normal, which is how a squash recovers. Run it every tick.

### Game Mechanics (`res://addons/eventforge/registration/modules/game_mechanics_aces.gd`)
the game shapes every project writes by hand

#### Triggers
- **On Noise Heard** - Runs when a Make Noise action happens close enough for this object to hear it, with the place it came from. Put this object in the listening group first (Add To Group, on created).

#### Conditions
- **Phase Starts** (`phase: String, share: String, hp: String, max_hp: String, phase_var: String`) - True the one time health first falls past a share of its maximum while the fight is in an earlier phase. The phase guard is what makes it happen once: set the phase variable in the actions under this condition.

#### Actions
- **Fill Meter** (`var_name: String, rate: String, cap: String`) - Raises a number at a steady rate per second and stops it at a limit - a suspicion meter filling while a guard sees you, a bar charging, stamina coming back.
- **Drain Meter** (`var_name: String, rate: String, floor: String`) - Lowers a number at a steady rate per second and stops it at a floor - suspicion cooling off, a shield decaying, a charge bleeding away.
- **Make Noise** (`at: String, radius: String, group: String`) - Tells everything in the listening group that a noise happened at a place, but only the ones close enough to hear it. Footsteps, a door, a thrown bottle.
- **Set Invulnerable For** (`flag: String, seconds: String`) - Turns a flag on, waits, and turns it back off - the invulnerability window after a hit, written once instead of as a flag and a timer that can drift apart.
- **Start Mission Timer** (`var_name: String, seconds: String`) - Puts a number of seconds on the mission clock. Type the time the way a player reads it - 3:00 - and the row stores the seconds.
- **Add Mission Time** (`var_name: String, seconds: String`) - Puts time back on the mission clock - the pickup that buys you another half minute.

#### Expressions
- **Mission Time Left** (`var_name: String`) - Deprecated. Gives the time left as text a player can read - "2:41" - ready to drop into a HUD label.
- **Mission Time Left** (`var_name: String`) - Gives the time left as text a player can read - "2:41" - ready to drop into a HUD label.

### Game State (`res://addons/eventforge/registration/modules/game_state_aces.gd`)
the game's own mode: going to one, asking about one, and coming back. The same machine one level down, for ONE object rather than the whole game, is Object State (that object's own State enum, Is in X, Go to X).

#### Triggers
- **On Entering Mode** (`mode: String`) - Runs the moment the game enters this mode. On leaving fires FIRST, always in that order, so the room is emptied before the next one is filled.
- **On Leaving Mode** (`mode: String`) - Runs the moment the game leaves this mode, before anything answering the mode it is entering. Fade the music down here and bring it back in the other one.

#### Conditions
- **In Mode** (`mode: String`) - True while the game is in this mode. For a whole group of rows, say it once on the group instead - the group's own "runs in" word does this for every row inside it.

#### Actions
- **Go To Mode** (`mode: String`) - Moves the whole game into another mode and says so. Groups that run in a mode start and stop running by themselves; On entering and On leaving rows do the work of the moment itself.
- **Push Mode** (`mode: String`) - Goes to a mode REMEMBERING the one underneath - a menu opened over a pause that sits over playing. Go back returns to whatever was under this one, which is the escape-key bug solved in the vocabulary.
- **Go Back** - Returns to the mode under this one - the menu closes onto the pause it opened over. With nothing pushed it does nothing at all, which is what makes it safe to bind to a key.

### Gradient Curve (`res://addons/eventforge/registration/modules/gradient_curve_aces.gd`)
Gradient & Curve vocabulary (smooth colour ramps and shaped 0-1 curves).

#### Actions
- **Make Gradient** (`var_name: String, from: Color, to: Color`) - Builds a smooth two-colour ramp into a variable at runtime - the quick way to make a fire or sky gradient without opening the editor. For many stops, give a variable the Gradient type and edit it in the Inspector.

#### Expressions
- **Sample Gradient** (`gradient: String, position: float`) - Reads the smooth colour at a 0-to-1 position along a gradient - drive a health-bar tint, a day/night sky, a heat map from one line.
- **Sample Curve** (`curve: String, position: float`) - Reads a curve's value at a 0-to-1 position - turn a designer-drawn easing / falloff / difficulty curve into a number, no math.

### Grid Path (`res://addons/eventforge/registration/modules/grid_path_aces.gd`)
Grid Pathfinding (Godot's own AStarGrid2D).

#### Conditions
- **Cell Is Free** (`grid: String, cell: String`) - True when a route can cross the cell. A blocked cell and a cell outside the grid are not free.
- **There Is A Route** (`grid: String, from: String, to: String`) - True when a route leads from one cell to the other. False when either cell is blocked or outside the grid. A route cannot start on a blocked cell, so free the cell a unit stands on first.

#### Actions
- **Make Grid From Tilemap** (`grid: String, layer: String, empty_blocked: String, physics_layer: String`) - Makes the grid that routes are found on, as large as the part of the layer that holds tiles. A solid tile (one with a collision shape) is blocked. It is a new grid each time: cells blocked, freed or given a cost before are forgotten. For square tiles, and for isometric tiles set to Diamond Right or Diamond Down. Hexagons and the other isometric tiles do not work.
- **Block Cell** (`grid: String, cell: String`) - Routes go around this cell from now on: a tower, a closed door, another unit. The cell must be inside the grid.
- **Free Cell** (`grid: String, cell: String`) - Routes may cross this cell again: a tower sold, a door opened, a unit that left. The cell must be inside the grid.
- **Set Cell Cost** (`grid: String, cell: String, cost: String`) - Makes a cell slower to cross, such as mud or water, so a route goes around it when that is shorter. The cell must be inside the grid.
- **Set Diagonal Movement** (`grid: String, mode: String`) - Whether a route may go from a cell to one that touches only its corner. A new grid always allows it.

#### Expressions
- **Route Between Cells** (`grid: String, from: String, to: String, nearest: String`) - The cells of the shortest route, the first and the last included, as a list for a For Each. An empty list when there is no route. A route cannot start on a blocked cell, so free the cell a unit stands on first.

### Gridmap (`res://addons/eventforge/registration/modules/gridmap_aces.gd`)
GridMaps (the 3D twin of the tilemap words).

#### Conditions
- **Cell Is Filled** (`cell: String, target: String`) - True when the grid cell holds an item - the 3D twin of Cell Has Tile, and what a builder asks before it puts something there.

#### Actions
- **Set Cell Item** (`cell: String, item: String, orientation: String, target: String`) - Puts one item of the mesh library into a grid cell, turned the way you say. This is the 3D twin of Set Tile. Note what has no 3D twin: a GridMap has no tileset, so there are no custom data layers and no terrains here - a 3D game keeps "which cells are lava" in a collection or a group instead.
- **Fill Box** (`target: String, from: String, to: String, item: String`) - Puts one item into every cell of a box of grid cells - a floor, a wall, a solid block of the level, in one row instead of three loops. The two corners may be given in any order.
- **Erase Box** (`target: String, from: String, to: String`) - Empties every cell of a box of grid cells - the 3D crater, the room carved out of solid rock. The two corners may be given in any order.

#### Expressions
- **Item At** (`cell: String, target: String`) - Which item of the mesh library sits in a cell, by its index, or -1 when the cell is empty. The 3D twin of Tile At.
- **Used Cells** (`target: String`) - Every cell of the grid that holds an item, as a list of Vector3i. Feed it to a For Each to walk the level that was actually built.

### Group Arrival (`res://addons/eventforge/registration/modules/group_arrival_aces.gd`)
Group arrivals (the moment a node joins or leaves a group)

#### Triggers
- **On Node Joins Group** (`group: String`) - Runs the moment a node that belongs to a group enters the world - a spawned enemy that should get a minimap marker, a pickup that should be counted, a door that should be wired up. It listens to the scene tree's own node-added signal and adds the group question below as a condition you can see and edit, so nothing about it happens off the row. The guard runs for every node entering the world: measured, one handler asking one group question costs about 0.34 microseconds per node added, which is a third of a millisecond on a 1000-node scene load and still most of the cost of adding a node - so it is the wrong tool inside a particle storm. A group set in the scene file is already there when the node arrives, but a group joined in _ready is joined too late: node-added is emitted first, so that node is never matched by this trigger at all. Join the group before the node enters the tree, or on the row that spawns it.
- **On Node Leaves Group** (`group: String`) - Runs the moment a node that belongs to a group leaves the world - the marker to take off the minimap, the entry to remove from a list, the connection to drop. A leaving node is still listed in its groups at that moment, which is what lets the question be asked at all. It fires for every departure, a move to another parent included: when what you mean is the crowd being emptied by a destroy, On The Last One Destroyed asks those further questions and this one deliberately does not. TEARDOWN IS A DEPARTURE TOO: every member of the group leaves when the branch holding it is freed and when the game quits, so this body runs once per member against a tree that is being taken apart - write it so that is harmless, or ask whether the tree is quitting first.

### Helper (`res://addons/eventforge/registration/modules/helper_aces.gd`)
Helper vocabulary (the "structured escape hatch").

#### Conditions
- **Evaluate GDScript** (`code: String`) - True when your own GDScript boolean expression evaluates to true.
- **Is Valid** (`target: String`) - True when the object still exists and hasn't been freed.
- **Is Null** (`target: String`) - True when the value is null, meaning nothing or missing.
- **Signal Is Connected** (`source: String, signal: String, callable: String`) - True when a method is currently hooked up to listen for that signal.

#### Actions
- **Set Property** (`target: String, property: String, value: String`) - Sets any property on any node, like visible, position, or modulate.
- **Add To Property** (`target: String, property: String, value: String`) - Adds an amount to a node's property, like nudging position or raising an alpha.
- **Subtract From Property** (`target: String, property: String, value: String`) - Subtracts an amount from a node's property, like fading an alpha down.
- **Multiply Property** (`target: String, property: String, value: String`) - Scales a node's property by a factor, like growing a sprite's scale.
- **Divide Property** (`target: String, property: String, value: String`) - Divides a node's property by a value, like shrinking a sprite's scale.
- **Keep Only Bits** (`target: String, value: String`) - Keeps only the bits of a value that are also set in another, like turning a flag off with ~FLAG.
- **Turn Bits On** (`target: String, value: String`) - Switches on the bits of a value that are set in another, like turning a flag on.
- **Flip Bits** (`target: String, value: String`) - Flips the bits of a value that are set in another.
- **Shift Bits Left** (`target: String, value: String`) - Moves the bits of a value left by some places, which doubles it for each place.
- **Shift Bits Right** (`target: String, value: String`) - Moves the bits of a value right by some places, which halves it for each place.
- **Keep Remainder** (`target: String, value: String`) - Replaces a value with its remainder after dividing by another, which wraps it around.
- **Raise To Power** (`target: String, value: String`) - Raises a value to a power in place.
- **Call Method** (`target: String, method: String, args: String`) - Calls a method on a node when you need something not in the menus.
- **Run GDScript** (`code: String`) - Drops in one line of raw GDScript for things the menus can't do.
- **Toggle Boolean** (`var_name: String`) - Flips a true/false variable to its opposite value.
- **Set Local Variable** (`name: String, value: String`) - Creates a temporary variable used only within this event.
- **Set Local Variable (typed)** (`name: String, var_type: String, value: String`) - Creates a temporary variable of a fixed type within this event.
- **Declare Local Variable** (`name: String, var_type: String`) - Creates a temporary variable of a type with no first value, to be given one further down.
- **Do Nothing** - A step that does nothing yet, to hold the place of the steps that will go here.
- **Set Local Variable (inferred)** (`name: String, value: String`) - Creates a temporary variable whose type is inferred from its value, within this event.
- **Set Local Constant** (`name: String, value: String`) - Creates a named constant used only within this event.
- **Set Local Constant (typed)** (`name: String, const_type: String, value: String`) - Creates a typed named constant used only within this event.
- **Set Local Constant (inferred)** (`name: String, value: String`) - Creates a named constant whose type is inferred from its value, within this event.
- **Connect Signal** (`source: String, signal: String, callable: String`) - Wires a node's signal to run a method whenever it fires.
- **Disconnect Signal** (`source: String, signal: String, callable: String`) - Stops a signal from calling a method, so that response no longer fires.
- **Connect Signal (if not already)** (`source: String, signal: String, callable: String`) - Wires a signal only when it is not already wired, so re-running never stacks duplicate handlers.
- **Connect Signal (one-shot)** (`source: String, signal: String, callable: String`) - Wires a signal to run ONCE - the connection drops itself after it fires.
- **Emit Signal On** (`target: String, signal: String, args: String`) - Fires a signal on an object to notify everything listening for it.
- **Connect Group Signal** (`group: String, signal: String, callable: String`) - Listens to a signal on every current member of a group at once, with no reference to any of them.
- **Disconnect Group Signal** (`group: String, signal: String, callable: String`) - Stops listening to a signal on every current member of a group.
- **Set Text (formatted)** (`target: String, template: String, args: String`) - Sets a label or button's text using a format string filled with your values.

#### Expressions
- **Get Property** (`target: String, property: String`) - Reads the current value of any property on any node.
- **Call Method (value)** (`target: String, method: String, args: String`) - Calls a method on a node and uses the value it returns.
- **Get Node** (`path: String`) - Looks up another node by its scene path so you can use it.
- **Evaluate Expression** (`code: String`) - Returns the result of any GDScript expression you type in.
- **Value If (one of two values)** (`true_value: String, condition: String, false_value: String`) - Picks one of two values depending on a condition, all in one line.
- **Lambda (returns a value)** (`params: String, value: String`) - A small inline function that computes and returns a value - hand it to sort(), map(), or filter().
- **Lambda (runs a statement)** (`params: String, statement: String`) - A small inline function that runs one statement - connect it to a signal or a timer.
- **Callable of Method** (`target: String, method: String`) - A reference to a named method you can pass around, connect, or call later.
- **Bind Arguments** (`callable: String, args: String`) - Pre-fills arguments of a callable, so the receiver can call it with fewer of its own.
- **Type Of** (`value: String`) - Returns a number identifying what kind of value something is.
- **Absolute Value** (`value: String`) - Returns a number's size without its sign, so -5 becomes 5.
- **Min** (`a: String, b: String`) - Returns whichever of two numbers is smaller.
- **Max** (`a: String, b: String`) - Returns whichever of two numbers is larger.
- **Round** (`value: String`) - Rounds a number to the nearest whole number.
- **Sign** (`value: String`) - Returns -1, 0, or 1 to tell whether a number is negative, zero, or positive.
- **Move Toward** (`from: String, to: String, amount: String`) - Nudges a value toward a target by a set step, great for smooth changes.
- **Wrap** (`value: String, min: String, max: String`) - Wraps a value to stay within a range, looping past the edges back around.
- **Remap Range** (`value: String, in_min: String, in_max: String, out_min: String, out_max: String`) - Rescales a number from one range into another, like mapping 0-100 onto 0-1.
- **Square Root** (`value: String`) - Returns the square root of a number.
- **Power** (`base: String, exp: String`) - Raises a base number to an exponent power, like 2 to the 8th.
- **Floor** (`value: String`) - Rounds a number down to the nearest whole number.
- **Ceil** (`value: String`) - Rounds a number up to the nearest whole number.
- **Ceil (whole)** (`value: String`) - Rounds a number up to the nearest whole number and gives it back as a whole number (an int) - how many pages, how many rows, how many trips. ceili(25 / 12.0) is 3.
- **Float Modulo** (`a: String, b: String`) - Returns the remainder after dividing one number by another.
- **Ease** (`value: String, curve: String`) - Bends a 0-to-1 value along an easing curve for smoother eased motion.
- **Snapped** (`value: String, step: String`) - Snaps a value to the nearest multiple of a step, like a grid.
- **Load Resource** (`path: String`) - Loads a scene or resource from a res:// path so you can use it.
- **Sine** (`value: String`) - Returns the sine of an angle in radians, handy for waves and circular motion.
- **Cosine** (`value: String`) - Returns the cosine of an angle in radians, handy for waves and circular motion.
- **Tangent** (`value: String`) - Returns the tangent of an angle given in radians.
- **Arc Tangent (y, x)** (`y: String, x: String`) - Returns the angle (in radians) pointing toward a given y and x direction.
- **Clamp (float)** (`value: String, min: String, max: String`) - Keeps a number from going below a minimum or above a maximum.
- **Clamp (int)** (`value: String, min: String, max: String`) - Keeps a whole number within a min and max - use this (not the float clamp) for scores, health, and ammo.
- **Wrap (int)** (`value: String, min: String, max: String`) - Wraps a whole number around a range - perfect for cycling a menu or inventory index past the ends back to the start.
- **Degrees To Radians** (`degrees: String`) - Converts an angle from degrees into radians for math functions.
- **Radians To Degrees** (`radians: String`) - Converts an angle from radians back into easier-to-read degrees.
- **Format String** (`template: String, args: String`) - Builds a text string by filling placeholders with your values, like scores.

### Host (`res://addons/eventforge/registration/modules/host_aces.gd`)
Host (behaviour-only): the parent node a behaviour is attached to.

#### Conditions
- **Host Is Valid** - True when this behavior has a live host - the parent it acts on still exists. Guard host access with it before the host is bound or after it is freed.

#### Expressions
- **Host** - The parent node this behavior is attached to (its host) - the object your behavior reads and acts on.

### Input (`res://addons/eventforge/registration/modules/input_aces.gd`)
Input management vocabulary (define + rebind + read controls).

#### Conditions
- **Has Input Action** (`action: String`) - True when an input action is registered.

#### Actions
- **Add Input Action** (`action: String`) - Creates a named input action at runtime if it does not already exist.
- **Rebind Action To Key** (`action: String, physical_keycode: int`) - Clears an action's keys and binds it to a single key - the whole key-rebinding step in one action.
- **Remove Input Action** (`action: String`) - Removes a runtime input action entirely (the partner of Add Input Action).
- **Rebind Action To Mouse Button** (`action: String, button: String`) - Clears an action's bindings and binds it to a mouse button - the whole rebind step in one action.
- **Rebind Action To Gamepad Button** (`action: String, button: String`) - Clears an action's bindings and binds it to a gamepad button - keyboard, mouse, and gamepad rebinding all have a one-step action.
- **Set Action Deadzone** (`action: String, deadzone: String`) - How far a stick must move before the action counts - the drift-vs-responsiveness slider every controller options menu needs.
- **Restore Default Bindings** - Throws away every runtime rebind and reloads the Input Map exactly as set in Project Settings - the Reset to Defaults button.

#### Expressions
- **Move Vector** (`left: String, right: String, up: String, down: String`) - A ready-made movement direction (a Vector2) from four actions, with analog sticks handled.
- **Move Axis** (`negative: String, positive: String`) - A single -1 to 1 axis from two actions (for left/right or up/down).
- **Action Strength** (`action: String`) - How hard an action is held, 0 to 1 (a trigger or stick reads in between).
- **Action Binding As Text** (`action: String`) - The action's first binding as readable text ("Space", "Left Mouse Button") or "unbound" - print it next to each row of a rebind screen.
- **All Input Actions** - Every registered action name (an Array) - loop it to build a rebind screen instead of hand-listing rows.

### Input Event (`res://addons/eventforge/registration/modules/input_event_aces.gd`)
THE INPUT EVENT ITSELF: the questions a handler asks the event it was handed.

#### Conditions
- **Event Is Action Pressed** (`action: String`) - True when the event this handler was handed is the named action going down. The press half of the event the handler is holding - not a question about how things stand now, which is what Is Action Pressed answers.
- **Event Is Action Pressed Or Repeating** (`action: String`) - The same press, widened to include the auto-repeats a held key sends - what a menu that scrolls while you hold the stick wants, and what a jump does not.
- **Event Is Action Released** (`action: String`) - True when the event this handler was handed is the named action coming back up, for charge-and-release moves and for letting go of a held control.
- **Event Is The Action** (`action: String`) - True when the event belongs to the named action at all, whichever way it is going. The row to ask before reading how hard it is held, since a strength is only meaningful once you know which control it came from.

#### Expressions
- **Event Action Strength** (`action: String`) - How far the control behind this event is pushed, from 0 to 1 - a stick or a trigger reads the whole range, a key reads 0 or 1.

### Input Gesture (`res://addons/eventforge/registration/modules/input_gesture_aces.gd`)
Input Gestures: holds, double presses and two controls at once.

#### Conditions
- **On Double Press** (`action: String, seconds: String`) - True on the frame a control is pressed a second time within the time given: the dash on a double tap of move right. The first press still does what it does, so the control never feels late, and a fast third press starts a new double press instead of firing twice. Needs a per-frame trigger.
- **On Tap** (`action: String, seconds: String`) - True on the frame a control comes up before the time given - a tap, as against a hold. A tap can only be told apart when the control is released, so nothing waits for it before then. With On Held For on the same control, a tap does one thing and a hold another. Needs a per-frame trigger.
- **On Held For** (`action: String, seconds: String`) - True on the ONE frame a control has been down for the time given - a charged shot, a hold-to-confirm. It fires once and not on every tick after, so it needs no flag of its own. Is Held For is the form that stays true. Needs a per-frame trigger.
- **Is Held For** (`action: String, seconds: String`) - True on every frame after a control has been down for the time given, for as long as it stays down - keep charging, keep running. On Held For is the form that is true on the one frame it is reached. Needs a per-frame trigger.
- **On Pressed Together** (`first: String, second: String, seconds: String`) - True on the frame the second of two controls goes down, when the first went down within the time given - in either order, because nobody presses two buttons on the same frame. A guard break on block and attack. 0.08 s is about five frames at 60 fps. Needs a per-frame trigger.
- **On Pressed In Order** (`controls: String, seconds: String`) - True on the frame the last control of a short run goes down, each one within the time given of the one before - down, down and right, attack. A wrong control starts the run again. Long move lists with priorities and scores stay the Combo Box behaviour's job. Needs a per-frame trigger.

#### Actions
- **Count Hold Time** (`action: String, variable: String`) - Adds the frame's seconds to a number variable of yours while the control is down, and puts it back to 0 when the control comes up - what a charge bar reads. The variable is yours: set it as a number, and read it anywhere. Put it under Every tick.

### Inspector Look (`res://addons/eventforge/registration/modules/inspector_look_aces.gd`)
the Inspector look (what a script that draws one property in Godot's Inspector does).

#### Triggers
- **On Look Built** - Runs once, when Godot's Inspector first needs this look and builds it for a property. Make the controls here: add them as children, connect their signals. The questions you asked in the Variable window are already answered by now.
- **On Value Shown** - Runs every time the Inspector refreshes the property: when it is first drawn, after the person edits it, after undo. The value to show arrives as `value`. Put it into the controls here, and never write a value back from here.
- **On Value Changed From Outside** - Runs when the value moved without this look moving it: undo, a script, another editor. It runs just before On Value Shown, with the new value as `value`.

#### Actions
- **Set Field Value** (`value: String`) - Writes a new value to the property this look draws. The Inspector keeps undo, so this is one undo step. Use it when the person changes something in your controls.
- **Make Control Take Focus** (`control: String`) - Tells the Inspector that this control is where the keyboard focus goes when the person tabs to the property, or clicks its name.
- **Add Under The Field** (`first_row: String, under: String`) - Puts a wide part (a dial, a picture, a table) on a line of its own under the first row, in the value column, with the name staying level with the first row. This adds both controls, so do not add them yourself.

#### Expressions
- **The Field's Value** - The value of the property this look draws, right now.
- **A Themed Panel** - A panel wearing the Inspector's own field colour, for a block that sits under the row. Add the things it holds as its children.
- **A Message Line** (`text: String`) - A line of words in the Inspector's own font that wraps to the room it has. Put it under the field to say what the field means or what is wrong.
- **A Number Field** (`label: String`) - Godot's own number field with its label inside it. Connect its value_changed signal, and set its value with set_value_no_signal when the Inspector shows a value.
- **A Joined Strip** (`buttons: String`) - Joins toggle buttons into one strip with no gaps, the pressed one filled with the accent. Give it an array of buttons you have made.

### Json (`res://addons/eventforge/registration/modules/json_aces.gd`)
JSON (serialize, parse, validate, and save / load JSON files).

#### Conditions
- **JSON Is Valid** (`text: String`) - True when the given text is valid JSON, so you can check before parsing it.

#### Actions
- **Parse JSON Into Variable** (`var_name: String, text: String`) - Parses JSON text and stores the result in a variable (null if the text is bad).
- **Save JSON File** (`path: String, value: String`) - Serializes a value to pretty JSON and writes it to a file in one step.
- **Load JSON File** (`var_name: String, path: String`) - Reads a JSON file and parses it straight into a variable.

#### Expressions
- **To JSON Text** (`value: String`) - Turns a value like a dictionary or array into compact JSON text for saving or sending.
- **To JSON Text (pretty)** (`value: String`) - Turns a value into neatly indented JSON text that's easy for humans to read.
- **From JSON Text** (`text: String`) - Reads JSON text back into a usable value, returning nothing if the text is invalid.

### Keys Doors (`res://addons/eventforge/registration/modules/keys_doors_aces.gd`)
Keys and doors: the coloured keycard, said as the sheet's list words.

#### Triggers
- **On Locked Door Tried** - Runs on a door that was tried without its key, with the key it wanted. The thud, the red flash, the "you need the red keycard" line - all of them go here.

#### Conditions
- **Has Key** (`key: String, keys: String`) - True while this key is in the list. The prompt on the door, the lit-up icon on the HUD, the shortcut only a keyholder may take.
- **Needs Key** (`key: String, keys: String`) - True while this key is still missing - the other half of Has Key, so a locked-door hint reads as the sentence it is rather than as a negated test.

#### Actions
- **Pick Up Key** (`key: String, keys: String`) - Adds a key to the list the player carries. Drop it on the keycard's walked-into trigger, beside the row that takes the card off the floor.
- **Try Door** (`door: String, keys: String`) - Opens the door when its key is in the list, and tells the door it was refused when it is not. The door decides what refusing looks like - that is its On Locked Door Tried event. A door is any node whose script has an exported needs_key variable, and dropping one on the canvas offers this row.
- **Open Door** (`door: String, opened: String, slide: String, seconds: String`) - Slides the door out of the way, stops it blocking, and leaves it open. The flag is what makes it happen once - walking back through an open door does not re-run the slide.

#### Expressions
- **Keys Held** (`keys: String`) - How many keys the player is carrying - the number a row of HUD key icons counts up to.

### Layer (`res://addons/eventforge/registration/modules/layer_aces.gd`)
layers: what a layer does with the camera, and how far behind it scrolls.

#### Actions
- **Stay Fixed On Screen** (`target: String`) - Pins this whole layer to the screen, so the camera moving through the world leaves it exactly where it is. What a HUD, a pause menu or a letterbox border wants, and what a CanvasLayer does out of the box.
- **Move With The World** (`target: String`) - Lets the camera move this layer, so everything on it sits in the world rather than on the screen. The other half of the switch above: a layer of scenery drawn behind the level, a layer of effects drawn over it, both moving with the view.
- **Draw Above** (`other: String, target: String`) - Puts this layer one step in front of another one, whatever number that other layer happens to be on. Relative on purpose: insert a layer between them later and the pair keeps its order, where two hand-typed numbers quietly stop meaning what they meant.
- **Draw Below** (`other: String, target: String`) - The other end: puts this layer one step behind another one, whatever number that other layer is on. The backdrop that must stay behind the world however the world's own layer is numbered.
- **Offset Layer** (`by: Vector2, target: String`) - Nudges the whole layer, without touching a single thing on it. A HUD sliding in from the edge, a background pushed a little to one side, a shake that leaves the world alone.
- **Scroll At** (`factor: Vector2, target: String`) - How much of the camera's movement this layer takes. Below 1 is behind the action and moves slower, which is what reads as distance; 1 moves exactly with the world; above 1 is in front of it. Each axis on its own, so a sky can drift sideways without sliding up and down.
- **Repeat Every** (`size: Vector2, target: String`) - Tiles this layer forever, one copy every so many pixels, so a scrolling level never runs off the end of the artwork. Set the distance to the artwork's own width to make the seam invisible; a zero on an axis means no repeating along it.
- **Drift** (`speed: Vector2, target: String`) - Moves this layer on its own, whether the camera moves or not - clouds crossing the sky, mist over water, a starfield behind a menu that has no camera at all. Pixels per second, per axis; negative goes the other way.
- **Scroll At (Background Layer)** (`factor: Vector2, target: String`) - The same fraction on the older parallax node: how much of the camera's movement this layer takes, below 1 for distance and above 1 for the foreground. This is the row for a ParallaxLayer inside a ParallaxBackground, which is how a project built before Parallax2D arrived is put together.
- **Repeat Every (Background Layer)** (`size: Vector2, target: String`) - The same tiling on the older parallax node: one copy of this layer every so many pixels, so the level never runs off the end of the artwork. Set it to the artwork's own width; a zero on an axis means no repeating along it.

#### Expressions
- **Scroll Offset** (`target: String`) - How far this layer has scrolled, in pixels. The number to read when something on the layer has to line up with it - a marker on a distant hill, a sound that fades with the drift.

### Lighting (`res://addons/eventforge/registration/modules/lighting_aces.gd`)
the Lighting vocabulary: lights, the world's look, and the light as an object.

#### Conditions
- **Is On** (`target: String`) - True while is on. Reads `Light2D.enabled`.
- **Is On** (`target: String`) - True while is on. Reads `Light3D.visible`.
- **Is Casting Shadows** (`target: String`) - True while is casting shadows. Reads `Light2D.shadow_enabled`.
- **Is Casting Shadows** (`target: String`) - True while is casting shadows. Reads `Light3D.shadow_enabled`.

#### Actions
- **Set Brightness** (`value: String, target: String`) - How bright the light is, as a fraction: 0.5 is half, 2.0 is double. Writes `Light2D.energy`.
- **Fade Brightness** (`target: String, value: String, seconds: String`) - Walks brightness to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Light2D.energy`.
- **Set Brightness** (`value: String, target: String`) - How bright the light is, as a fraction: 0.5 is half, 2.0 is double. Writes `Light3D.light_energy`.
- **Fade Brightness** (`target: String, value: String, seconds: String`) - Walks brightness to a new value over time instead of jumping to it - one tween, no state to keep. Writes `Light3D.light_energy`.
- **Set Colour** (`value: Color, target: String`) - The colour the light casts. Writes `Light2D.color`.
- **Set Colour** (`value: Color, target: String`) - The colour the light casts. Writes `Light3D.light_color`.
- **Set Reach** (`value: String, target: String`) - How far the light gets: a scale for a 2D light's texture, metres for a 3D one. Writes `PointLight2D.texture_scale`.
- **Set Reach** (`value: String, target: String`) - How far the light gets: a scale for a 2D light's texture, metres for a 3D one. Writes `OmniLight3D.omni_range`.
- **Set Reach** (`value: String, target: String`) - How far the light gets: a scale for a 2D light's texture, metres for a 3D one. Writes `SpotLight3D.spot_range`.
- **Set Cone Angle** (`value: String, target: String`) - How wide the spot's cone opens, in degrees from its centre line. Writes `SpotLight3D.spot_angle`.
- **Turn On** (`target: String`) - Whether the light is lit. A 2D light switches with `enabled`; a 3D light has no such property, so it switches with `visible`. Writes `Light2D.enabled`.
- **Turn Off** (`target: String`) - Whether the light is lit. A 2D light switches with `enabled`; a 3D light has no such property, so it switches with `visible`. Writes `Light2D.enabled`.
- **Turn On** (`target: String`) - Whether the light is lit. A 2D light switches with `enabled`; a 3D light has no such property, so it switches with `visible`. Writes `Light3D.visible`.
- **Turn Off** (`target: String`) - Whether the light is lit. A 2D light switches with `enabled`; a 3D light has no such property, so it switches with `visible`. Writes `Light3D.visible`.
- **Turn Shadows On** (`target: String`) - Whether the light casts shadows - the cheapest lighting switch there is. Writes `Light2D.shadow_enabled`.
- **Turn Shadows Off** (`target: String`) - Whether the light casts shadows - the cheapest lighting switch there is. Writes `Light2D.shadow_enabled`.
- **Turn Shadows On** (`target: String`) - Whether the light casts shadows - the cheapest lighting switch there is. Writes `Light3D.shadow_enabled`.
- **Turn Shadows Off** (`target: String`) - Whether the light casts shadows - the cheapest lighting switch there is. Writes `Light3D.shadow_enabled`.
- **Blend Light As** (`value: String, target: String`) - How the light is mixed with what is already drawn under it. Add is light and is what a torch, a fire and a lamp want; subtract takes light away, which is how a shadow caster or a darkness field is made; mix replaces what is under it entirely, which is what a coloured stained-glass wash wants. Writes `Light2D.blend_mode`.
- **Set Light Energy (2D)** (`node: String, value: float`) - Sets how bright a 2D light is. The row shows the fraction as a percentage.
- **Set Light Colour (2D)** (`node: String, colour: Color`) - Sets the colour a 2D light casts.
- **Set Light On/Off** (`node: String, on: bool`) - Switches a 2D light on or off. Different from hiding the node, which also hides its children.
- **Set Shadows On/Off** (`node: String, on: bool`) - Turns a light's shadows on or off - the cheapest lighting switch there is.
- **Set Light Energy (3D)** (`node: String, value: float`) - Sets how bright a 3D light is. The row shows the fraction as a percentage.
- **Set Light Colour (3D)** (`node: String, colour: Color`) - Sets the colour a 3D light casts - the one knob that turns midday into sunset.
- **Set Layer Tint** (`node: String, colour: Color`) - Tints a whole 2D layer at once - the one row that makes a level read as night.
- **Set Ambient Light** (`node: String, value: float`) - Sets how much light a 3D scene has with no light shining on it.
- **Set Fog On/Off** (`env: String, on: bool`) - Switches the world's fog on or off - the one row that turns a clear day into a misty one.
- **Set Fog Density** (`env: String, value: String`) - Sets how thick the world's fog is. Ramp it up over time for a storm rolling in.
- **Set Fog Colour** (`env: String, colour: Color`) - Sets the colour of the world's fog - dusk purple, underwater green, dust orange.
- **Set Glow On/Off** (`env: String, on: bool`) - Switches the world's glow on or off - what makes neon, fire and magic read as bright.
- **Set Glow Strength** (`env: String, value: String`) - Sets how strongly bright things glow. Push it up for a boss room, back down when the fight ends.
- **Set Ambient Occlusion On/Off** (`env: String, on: bool`) - Darkens the corners and creases of a 3D scene, which is what makes it look solid. Costs frames - turn it off on weak machines.
- **Set Sky Rotation** (`value: String, env: String`) - Turns the sky. Advance it slowly every tick and the clouds drift.

#### Expressions
- **Brightness** (`target: String`) - Reads brightness back: `Light2D.energy`. Use it in any value field.
- **Brightness** (`target: String`) - Reads brightness back: `Light3D.light_energy`. Use it in any value field.
- **Colour** (`target: String`) - Reads the light's colour back: `Light2D.color`. Use it in any value field.
- **Colour** (`target: String`) - Reads the light's colour back: `Light3D.light_color`. Use it in any value field.
- **Reach** (`target: String`) - Reads reach back: `PointLight2D.texture_scale`. Use it in any value field.
- **Reach** (`target: String`) - Reads reach back: `OmniLight3D.omni_range`. Use it in any value field.
- **Reach** (`target: String`) - Reads reach back: `SpotLight3D.spot_range`. Use it in any value field.
- **Cone Angle** (`target: String`) - Reads cone angle back: `SpotLight3D.spot_angle`. Use it in any value field.
- **Blend Light As** (`target: String`) - Reads the light's light blend back: `Light2D.blend_mode`. Use it in any value field.

### Locale Asset (`res://addons/eventforge/registration/modules/locale_asset_aces.gd`)
the parts of a localised game that are NOT strings: files, voice, data cells.

#### Conditions
- **Has Voice For Language** (`key: String, folder: String, extension: String`) - True when the player's language actually ships a clip for this key - the gate under "dub it if we have it, subtitle it if we do not", so a partly dubbed build degrades on purpose instead of going silent. A player on de_AT counts the de folder as theirs.

#### Actions
- **Say Line** (`key: String, folder: String, extension: String, caption: String, target: String`) - Plays this key's clip in the player's language and holds the translated line on a label for exactly as long as the clip runs, so a longer translation is never cut off and a shorter one never lingers. A language with no clip holds the caption for its own reading time instead (about 14 characters a second, never under 1.2s), which is also the whole accessibility-subtitle path. The caption goes up with the line and comes down with it, so the two can never drift apart.

#### Expressions
- **Localized File** (`path: String`) - The path that exists for the player's language. A language variant sits beside the base file as <name>.<locale>.<ext> - sign.ja.png, sign.pt_BR.png - and a player on pt_BR falls back to sign.pt.png and then to the base file, so no variant on disk simply means the base file rather than a missing-file error. Use it when you want the PATH; Load For Language when you want the asset.
- **Load For Language** (`path: String`) - Loads the variant of an asset that matches the player's language - a translated sign, a dubbed line, a font with the glyphs that language needs, a re-lettered scene. Name the variant <name>.<locale>.<ext> beside the base file and nothing else has to change. Run it under On Language Changed: a preload freezes its choice when the script loads and never follows a live switch. A project that uses Project Settings > Localization > Remaps instead still gets its remap here, because the no-variant answer is the plain base path.
- **Voice Line Length** (`key: String, folder: String, extension: String`) - How many seconds this key's clip runs in the player's language, for pacing a cutscene off the audio rather than off a guess. A language that ships no clip answers 0.0, so a Wait built on it does not stall a subtitle-only build.
- **Reading Time Of** (`text: String, chars_per_second: String, minimum_seconds: String`) - How long a caption should stay up for text this long, with a floor so a short line is still readable. Feed it the TRANSLATED text and every language gets the time it needs - the honest answer for a toast, a tutorial hint, a bark, or a subtitle in a language you never dubbed.
- **Translated Field Of** (`record: String, field: String`) - Reads a field as a translation KEY and hands back the player's language, so one .tres serves every language and the grid never needs a column per locale. It is safe to put on a pack that still stores plain English in that cell: an entry no catalog contains comes back exactly as it was written. A key with no entry comes back as the key itself, which is how a missing translation should show up - a visible "quest.bridge.title" rather than blank text.
- **Translated Column Of Table** (`table: String, column: String`) - A whole column read as translated text, in row order - a dropdown's items, a quest log, a shop list. Column Of Table gives you the cells; this gives you the words. A row missing that field contributes empty text rather than dropping out, so the list stays the same length as the table.

### Loop (`res://addons/eventforge/registration/modules/loop_aces.gd`)
Loop control vocabulary

#### Actions
- **Break Loop** - Stops the current loop early and skips any remaining items.
- **Continue Loop** - Skips to the next item in the loop, ignoring the rest of this pass.

#### Expressions
- **Current Loop Item** - Gives you the item the loop is currently working on inside a For Each.
- **Loop Index** - Counts 0, 1, 2… for the current loop pass. Name the loop's index "loop_index" (the Loop index field on For Each / Repeat / While) and read it here.
- **Loop Index Of** (`name: String`) - Reads a NAMED loop's counter, for nested loops: give the outer loop a distinct index name and read it from inside the inner one.

### Material (`res://addons/eventforge/registration/modules/material_aces.gd`)
the MATERIAL vocabulary: what a surface looks like, said in words.

#### Actions
- **Set Colour** (`value: Color`) - The colour the surface is painted, before any light falls on it. Gives this mesh its own copy of the material first, so a material shared with other meshes never changes under them. Writes `material_override.albedo_color`, the override every GeometryInstance3D wears.
- **Fade Colour** (`value: Color, seconds: String`) - Walks the surface's colour to a new value over time instead of jumping to it - one tween, no state to keep. Writes `material_override.albedo_color` on this mesh's own copy of the material.
- **Set Glow** (`value: String`) - How hard the surface gives off light of its own: 0 is dark, 1 is lit, higher bleeds into the world's glow. Gives this mesh its own copy of the material first, so a material shared with other meshes never changes under them. Writes `material_override.emission_energy_multiplier`, the override every GeometryInstance3D wears.
- **Fade Glow** (`value: String, seconds: String`) - Walks the surface's glow to a new value over time instead of jumping to it - one tween, no state to keep. Writes `material_override.emission_energy_multiplier` on this mesh's own copy of the material.
- **Set Roughness** (`value: String`) - How scattered the reflections are, as a fraction: 0 is a mirror, 1 is chalk. Gives this mesh its own copy of the material first, so a material shared with other meshes never changes under them. Writes `material_override.roughness`, the override every GeometryInstance3D wears.
- **Fade Roughness** (`value: String, seconds: String`) - Walks the surface's roughness to a new value over time instead of jumping to it - one tween, no state to keep. Writes `material_override.roughness` on this mesh's own copy of the material.
- **Set Metal** (`value: String`) - How metal the surface reads, as a fraction: 0 is paint or plastic, 1 is bare metal. Gives this mesh its own copy of the material first, so a material shared with other meshes never changes under them. Writes `material_override.metallic`, the override every GeometryInstance3D wears.
- **Fade Metal** (`value: String, seconds: String`) - Walks the surface's metal to a new value over time instead of jumping to it - one tween, no state to keep. Writes `material_override.metallic` on this mesh's own copy of the material.
- **Set Surface Opacity** (`value: String`) - How solid the SURFACE is: 1 is solid, 0 is invisible. Godot keeps it as the colour's alpha channel, which does nothing until the material is in alpha transparency - so the row switches that on as well. The Native 3D shelf's Set See-Through fades the whole object without touching its material, and counts the other way round. Gives this mesh its own copy of the material first, so a material shared with other meshes never changes under them. Writes `material_override.albedo_color.a`, the override every GeometryInstance3D wears.
- **Fade Surface Opacity** (`value: String, seconds: String`) - Walks the surface's surface opacity to a new value over time instead of jumping to it - one tween, no state to keep. Writes `material_override.albedo_color.a` on this mesh's own copy of the material.
- **Set Texture** (`value: String`) - The picture painted over the surface. Blank it with null to go back to a flat colour. Gives this mesh its own copy of the material first, so a material shared with other meshes never changes under them. Writes `material_override.albedo_texture`, the override every GeometryInstance3D wears.
- **Set Blend** (`value: String`) - How the surface is mixed with whatever is already drawn behind it. Gives this mesh its own copy of the material first, so a material shared with other meshes never changes under them. Writes `material_override.blend_mode`, the override every GeometryInstance3D wears.
- **Set Transparency** (`value: String, threshold: String`) - How the surface handles being see-through at all. Scissor keeps every pixel either fully there or fully gone, which is what leaves and fences want and what costs the least. Gives this mesh its own copy of the material first, so a material shared with other meshes never changes under them. Writes `material_override.transparency`, the override every GeometryInstance3D wears.
- **Set Sides** (`value: String`) - Which faces of the surface are drawn. Both is what a flat leaf, a curtain or a single-sided wall wants; it costs twice the drawing. Gives this mesh its own copy of the material first, so a material shared with other meshes never changes under them. Writes `material_override.cull_mode`, the override every GeometryInstance3D wears.
- **Set Material Of Surface** (`surface: String, material: String, target: String`) - Gives ONE surface of the mesh its own material, leaving the others alone - which is what a model with a body, a visor and a pack needs, and what Set Mesh Material cannot do because it paints all of them at once. Writes `MeshInstance3D.set_surface_override_material`.
- **Layer Over Surface** (`surface: String, material: String`) - Draws a second material OVER one surface without replacing what is under it - an outline, a frost, a shield shimmer over the skin the model came with. Gives that surface its own copy first, so the layer never appears on every other mesh wearing the same material file. Writes `Material.next_pass`.
- **Remove Layer** (`surface: String`) - Takes the second material back off a surface this mesh owns. A surface still drawing with a shared material file is left alone on purpose: the layer on it belongs to every mesh wearing that file, and taking it off here would take it off all of them.
- **Set Blending** (`value: String`) - How the sprite is mixed with whatever is already drawn behind it. Add is what fire, sparks and light shafts want; multiply is what a shadow or a stain wants. Gives this item its own CanvasItemMaterial first when it is drawing with nothing or with a shared material file, so a material worn by other items never changes under them. An item wearing a shader is left alone: blend and light live inside the shader there. Writes `CanvasItemMaterial.blend_mode`.
- **Set Light Response** (`value: String`) - How the 2D lights reach the sprite. Unshaded keeps it at full brightness whatever the lights do, which is what a HUD piece and a lit window want; light only draws it where a light falls and nowhere else. Gives this item its own CanvasItemMaterial first when it is drawing with nothing or with a shared material file, so a material worn by other items never changes under them. An item wearing a shader is left alone: blend and light live inside the shader there. Writes `CanvasItemMaterial.light_mode`.

#### Expressions
- **Colour** - Reads the surface's colour back: `material_override.albedo_color`. A mesh drawing with nothing, or wearing somebody's shader, answers with the value a new material starts on rather than reaching through what is not there. Use it in any value field.
- **Glow** - Reads the surface's glow back: `material_override.emission_energy_multiplier`. A mesh drawing with nothing, or wearing somebody's shader, answers with the value a new material starts on rather than reaching through what is not there. Use it in any value field.
- **Roughness** - Reads the surface's roughness back: `material_override.roughness`. A mesh drawing with nothing, or wearing somebody's shader, answers with the value a new material starts on rather than reaching through what is not there. Use it in any value field.
- **Metal** - Reads the surface's metal back: `material_override.metallic`. A mesh drawing with nothing, or wearing somebody's shader, answers with the value a new material starts on rather than reaching through what is not there. Use it in any value field.
- **Surface Opacity** - Reads the surface's surface opacity back: `material_override.albedo_color.a`. A mesh drawing with nothing, or wearing somebody's shader, answers with the value a new material starts on rather than reaching through what is not there. Use it in any value field.
- **Texture** - Reads the surface's texture back: `material_override.albedo_texture`. A mesh drawing with nothing, or wearing somebody's shader, answers with the value a new material starts on rather than reaching through what is not there. Use it in any value field.
- **Blend** - Reads the surface's blend back: `material_override.blend_mode`. A mesh drawing with nothing, or wearing somebody's shader, answers with the value a new material starts on rather than reaching through what is not there. Use it in any value field.
- **Transparency** - Reads the surface's transparency back: `material_override.transparency`. A mesh drawing with nothing, or wearing somebody's shader, answers with the value a new material starts on rather than reaching through what is not there. Use it in any value field.
- **Sides** - Reads the surface's sides back: `material_override.cull_mode`. A mesh drawing with nothing, or wearing somebody's shader, answers with the value a new material starts on rather than reaching through what is not there. Use it in any value field.
- **Material Of Surface** (`surface: String, target: String`) - The material one surface is drawing with right now - its own override when it has one, and the mesh's otherwise. Use it in any value field. Writes `MeshInstance3D.get_active_material`.
- **Blending** - Reads the sprite's blending back: `CanvasItemMaterial.blend_mode`. A sprite wearing a shader, or wearing no material at all, answers with the value a new material starts on. Use it in any value field.
- **Light Response** - Reads the sprite's light response back: `CanvasItemMaterial.light_mode`. A sprite wearing a shader, or wearing no material at all, answers with the value a new material starts on. Use it in any value field.

### Math Words (`res://addons/eventforge/registration/modules/math_words_aces.gd`)
the four value-shaping words, with the call in the echo.

#### Actions
- **Keep Between** (`var_name: String, low: String, high: String`) - Holds a value inside a range whatever else does to it - health that cannot pass its maximum, a volume that cannot go negative, a camera zoom with a floor and a ceiling. Written once here instead of two comparisons everywhere the value changes.
- **Move Toward (each tick)** (`var_name: String, target: String, weight: String`) - Eases a value toward another one - a camera zoom settling, a bar catching up, a colour fading. It closes a share of the gap every tick, so it slows as it arrives and never quite lands. That also means it moves further on a fast machine than a slow one: when the speed has to be the same everywhere, use Move Toward (smooth), which says the same thing per second.
- **Rescale** (`into: String, amount: String, in_low: String, in_high: String, out_low: String, out_high: String`) - Turns a number measured on one scale into the same number measured on another - health in points into a bar's 0 to 1, a temperature into a colour's position, a slider's percent into a volume. The maths nobody remembers, said as what it is for.
- **Rescale (kept inside)** (`into: String, amount: String, in_low: String, in_high: String, out_low: String, out_high: String`) - Rescale, with the answer kept inside the range it was rescaled into: an amount past either end of its own range gives the nearest end, never a number beyond it. A speed of 500 on a 0 to 400 scale fills the bar, it does not overfill it.
- **Rescale Into Property** (`node: String, property: String, amount: String, in_low: String, in_high: String, out_low: String, out_high: String`) - Drives a node's property from a number - the exhaust's amount from the speed, the music's volume from the danger, a light's energy from the time of day. The answer is kept inside the range it was rescaled into, so the property never goes past either end.
- **Wrap Around** (`var_name: String, low: String, high: String`) - Sends a value round a loop instead of letting it run off the end - a heading that passes 360 and comes back at 0, an index that walks past the last item and back to the first, a clock. The low end is included and the high end is not, which is what makes 360 and 0 the same heading rather than two.

### Mesh (`res://addons/eventforge/registration/modules/mesh_aces.gd`)
Mesh vocabulary (build and swap 3D meshes from events).

#### Conditions
- **Has Mesh** (`target: String`) - True when this MeshInstance3D currently shows a mesh.

#### Actions
- **Make Box Mesh** (`size: Vector3`) - Builds a box mesh of the given size and shows it on this MeshInstance3D - the simplest way to make a block at runtime.
- **Make Sphere Mesh** (`radius: float`) - Builds a sphere of the given radius and shows it on this MeshInstance3D.
- **Make Cylinder Mesh** (`radius: float, height: float`) - Builds a cylinder of the given radius and height and shows it on this MeshInstance3D.
- **Make Plane Mesh** (`size: Vector2`) - Builds a flat plane of the given size and shows it on this MeshInstance3D - a quick floor or wall.
- **Make Capsule Mesh** (`radius: float, height: float`) - Builds a capsule (a pill shape) and shows it on this MeshInstance3D - a stand-in character body.
- **Make Prism Mesh** (`size: Vector3`) - Builds a triangular prism (a wedge / ramp) and shows it on this MeshInstance3D.
- **Make Torus Mesh** (`inner_radius: float, outer_radius: float`) - Builds a torus (a ring / donut) and shows it on this MeshInstance3D.
- **Set Mesh Material** (`material: String, target: String`) - Overrides the whole mesh's material - one line to recolour or reskin the shape.
- **Clear Mesh** (`target: String`) - Removes the mesh so nothing draws on this MeshInstance3D.

#### Expressions
- **Mesh Surface Count** - How many surfaces (material slots) this mesh has - 0 when there is no mesh.
- **Mesh Size** (`target: String`) - The mesh's bounding-box size (width, height, depth) in local space - handy for fitting or spacing.

### Multiplayer (`res://addons/eventforge/registration/modules/multiplayer_aces.gd`)

#### Triggers
- **On Player Joined** (`id: int`) - Runs when another peer connects - on the host, and on every peer already in the game. The host is the one that hands out what a new player needs.
- **On Player Left** (`id: int`) - Runs when a peer disconnects, however it went - quit, crash or lost connection. Clean up whatever belonged to that player here.
- **On Joined The Host** - Runs on the joining peer once the host has accepted it. This is where a lobby screen gives way to the game.
- **On Join Failed** - Runs on the joining peer when the host never answered or refused it - the wrong address, the wrong port, or a game that is not accepting players.
- **On The Host Left** - Runs on every remaining peer when the host goes away. The game is over for them: send them back to the menu here.
- **On Player Authenticating** (`id: int`) - Runs on the host while a peer is still proving who it is - before On player joined. Answer it with Accept player or Reject player; the bytes the peer sent arrive through the auth callback.
- **On Authentication Failed** (`id: int`) - Runs when a peer never proved who it was - the wrong answer, or nobody answered in time. The peer is dropped; this is where the reason is shown.
- **On Spawned** (`node: Node`) - Runs on every peer the moment this spawner makes a copy, the host included. It is where a copy is joined up to the rest of the game: a name added to a scoreboard, a camera pointed at it.
- **On Despawned** (`node: Node`) - Runs on every peer as this spawner takes a copy away, whether its owner despawned it or the player it belonged to left the game. Clean up whatever was pointing at that copy here.
- **On Synchronized** - Runs on a peer that has just been sent new values for the properties this synchronizer keeps in step. Right for anything that has to answer a value that ARRIVED rather than one this peer changed itself.

#### Conditions
- **Is Host** - True on the peer that is hosting the game. Put everything that decides what is true behind this.
- **Owns This Object** - True when this peer is the one allowed to move and change this object - the player's own character rather than everybody else's copy of it.
- **Is Connected** - True once this peer is really in a game - hosting one, or accepted by a host. It stays false while a join is still being answered, which is the moment a lobby screen has to keep waiting.
- **Started As** (`tag: String`) - True when this build carries the named export tag, so one project can host itself, join itself, or run headless as a server. A real server build gets its tag from the Dedicated Server export preset and is run with --headless.

#### Actions
- **Send Message To Everyone** (`message: String, args: String`) - Runs a message on every peer in the game, including this one when the message says so. The function must be marked as a message first.
- **Send Message To The Host** (`message: String, args: String`) - Runs a message on the host only - the peer that decides what is true, so cheats cannot be sent straight to everybody.
- **Send Message To One Peer** (`message: String, peer: String, args: String`) - Runs a message on one named peer only - a private reply, or a correction sent back to the player it is about.
- **Host A Game** (`port: String, max_players: String, peer_kind: String`) - Opens this game to other players and makes this peer the host - the one whose answers everybody else takes as true. Nobody is connected yet; On player joined tells you when somebody is.
- **Join A Game** (`address: String, port: String, peer_kind: String`) - Asks a host to let this peer in. The answer arrives later as On joined the host or On join failed - nothing is connected the moment this row runs.
- **Leave The Game** - Drops this peer's connection and puts the game back to single player. On the host this ends the game for everybody, because there is nobody left to answer them.
- **Spawn** (`target: String, data: String`) - Makes one copy of a scene on the host and on every peer at once. Only the host may call it; everybody else receives the copy.
- **Host A Game (Advanced)** (`port: String, max_players: String, channels: String, in_bandwidth: String, out_bandwidth: String`) - Hosts with the network dials said out loud: how many channels messages travel down, and caps on what this peer receives and sends. ENet only - and the plain Host a game row is the one to reach for until a game needs these.
- **Join A Game (Advanced)** (`address: String, port: String, channels: String, in_bandwidth: String, out_bandwidth: String`) - Joins with the same dials the host set - the channel count has to match what the host opened. ENet only, and the plain Join a game row is the one to reach for until a game needs these.
- **Compress Network Traffic** (`peer: String, mode: String`) - Squeezes every packet this connection sends and unpacks what arrives. Both sides must pick the same codec, it only works on an ENet connection, and it is said after hosting or joining.
- **Send Raw Bytes** (`bytes: String`) - Sends bytes straight through the connection - no message name, no arguments, nothing decoded for you. Messages are the right tool until a game is counting every byte; a game that sends these also has to read them itself.
- **Kick Player** (`id: String`) - Drops one player's connection from the host. Only the host may do it - a client that wants somebody kicked sends the host a message and lets it decide.
- **Stop Accepting Players** - Closes the lobby without ending the game: everybody already in stays, and nobody else gets in. Run it when the match starts, or when the last seat is taken.
- **Relay Messages Between Players** (`on: String`) - Whether the host forwards messages between clients. Off is the safer setting for a game where the host decides what is true, because then no client can talk to another behind its back.
- **Accept Player** (`id: String`) - Finishes the handshake for one peer: it counts as joined, and On player joined runs. A peer that is never accepted or rejected simply waits, so every handshake needs one of the two.
- **Reject Player** (`id: String`) - Turns away a peer that did not prove who it is. That peer sees On join failed; nobody else in the game hears about it.
- **Send Auth** (`id: String, data: String`) - Sends the bytes one side of the handshake wants the other to check - a password, a token, a version number. They travel before the peer counts as joined, which is why this is not an ordinary message.
- **Give To Player** (`target: String, id: String`) - Hands one object to one player: from then on that peer is the one allowed to move it, and Owns this object is true only there. Run it on every peer - a host that decides alone leaves the others disagreeing about who owns what.
- **Spawn A Scene** (`target: String, scene: String, name: String, at: String`) - Makes one copy of a scene on the host and on every peer at once. Only the host may run it, and everybody else receives the copy from the spawner - which is why the scene has to be in that spawner's list.
- **Despawn** - Takes this copy out of the game everywhere. Run it on the peer that owns the object: the spawner that made it sees it go and removes it on every other peer, so nothing has to be sent by hand.
- **Show To Player** (`id: String, target: String`) - Lets one player see what this synchronizer keeps in step. Visibility is decided per peer, so a game can keep a hand of cards, a scouted unit or a room nobody else is in away from everybody but the player it belongs to.
- **Hide From Player** (`id: String, target: String`) - Stops sending one player anything this synchronizer keeps in step. The node is not deleted on that peer, it simply stops arriving - so a value they were never meant to see cannot be read out of the packets either.
- **Show To Everyone** (`target: String`) - Puts this synchronizer back to being seen by every player, whatever was shown or hidden per peer before. That is the setting it starts on, so this row is how hiding is undone rather than something a game has to say first.
- **Ask A Function Who May See It** (`filter: String, target: String`) - Hands the who-may-see-it question to a function instead of answering it player by player. It is asked again as players come and go, so a rule like same room or same team keeps itself true with no row saying so.

#### Expressions
- **My ID** - This peer's own id. The host is always 1; everyone else gets a number when they join.
- **Next Raw Packet** - The next raw packet waiting on the connection, as bytes. Only a game that sends raw bytes itself has any business reading it - ordinary messages never arrive this way.
- **Players** - The ids of every OTHER peer in the game, as a list. This peer is not in it - My ID is that one.
- **Player Count** - How many other peers are in the game. Add one for this peer when the number a player reads should include them.
- **Sender** - Inside a message, the id of the peer that sent it - the one thing a message cannot lie about, so check it before trusting what it asked for. It is 0 anywhere else.
- **Owner Of** (`target: String`) - The id of the peer that owns an object - the one allowed to move it. It is 1 until somebody gives it away, because the host owns everything to begin with.

### Native 3d (`res://addons/eventforge/registration/modules/native_3d_aces.gd`)
3D vocabulary

#### Conditions
- **Is On Floor (3D)** (`target: String`) - True when a 3D character body is standing on the ground (check before jumping).
- **RayCast Is Colliding (3D)** (`target: String`) - True when a RayCast3D is currently hitting something in front of it.
- **World Raycast Hits? (3D)** (`from: String, to: String`) - True when a ray cast between two points hits anything in the 3D world.

#### Actions
- **Set Position (3D)** (`pos: String, target: String`) - Teleports a 3D node to an exact position relative to its parent.
- **Move By (3D)** (`offset: String, target: String`) - Nudges a 3D node by an offset relative to its own facing (local space).
- **Rotate (3D)** (`axis: String, radians: String, target: String`) - Spins a 3D node around an axis by an angle, often using speed times delta.
- **Set Rotation (3D, Degrees)** (`degrees: String, target: String`) - Sets a 3D node's rotation directly using degree angles.
- **Look At** (`target: String`) - Turns a 3D node to face a world position (e.g. an enemy facing the player).
- **Set Scale (3D)** (`scale: String, target: String`) - Sets how big a 3D node is by changing its scale.
- **Move And Slide (3D)** (`target: String`) - Moves a 3D character body by its velocity, sliding smoothly along walls and slopes.
- **Set Velocity (3D)** (`vel: String, target: String`) - Sets a 3D character body's velocity, which Move And Slide then uses to move it.
- **Apply Central Impulse (3D)** (`impulse: String, target: String`) - Gives a 3D physics body a sudden push (e.g. a knockback or launch).
- **Make Camera Current (3D)** (`target: String`) - Switches the view to this 3D camera, making it the active one.
- **Set Camera FOV** (`degrees: String, target: String`) - Sets a 3D camera's field of view in degrees (lower zooms in, higher widens).
- **Force RayCast Update (3D)** (`target: String`) - Forces a RayCast3D to recheck immediately instead of waiting for the next frame.
- **Mouse Look** (`relative: String, sensitivity: String, camera: String, limit: String`) - Turns the body left and right and the camera up and down from one pointer movement, keeping the camera from looking through the floor. Put it under a pointer-movement event.
- **Orbit At Radius** (`centre: String, radius: String, angle: String`) - Places an object on a circle around another one, on the ground plane. Advance the angle every tick and it orbits.
- **Set Camera Distance** (`value: String, target: String`) - Sets how far back a third-person camera sits. The arm pulls the camera in by itself when a wall is in the way.
- **Move Relative To Camera** (`camera: String, input: String, speed: String`) - Steers a body the way the camera is facing: pushing forward walks away from the camera, whichever way it has been turned. Flattened to the ground, so looking down does not drive the body into the floor. Follow it with Move And Slide.
- **Set Visible Range** (`near: String, far: String, target: String`) - Draws something only while the camera is inside a distance band - the cheapest way to stop drawing detail nobody can see.
- **Set See-Through** (`value: String, target: String`) - Fades a 3D object out without hiding it - what a wall between the camera and the player does.
- **Set Shadows Off (3D)** (`target: String`) - Stops a 3D object casting a shadow. The object is still drawn - only its shadow goes.
- **Set Shadows On (3D)** (`target: String`) - Makes a 3D object cast a shadow again after Set Shadows Off.
- **Set Always Face The Camera** (`node: String`) - Turns a label or a sprite to face the camera wherever the camera goes - what a name tag over a head needs.
- **Set Always Face The Camera (Upright)** (`node: String`) - Turns a label or a sprite to face the camera sideways only, so it stays upright when the camera looks down at it.
- **Set Show Through Walls** (`node: String, on: bool`) - Draws a world-space label or icon over whatever is in front of it - what an objective marker needs.
- **Set World Size** (`node: String, value: String`) - Sets how big a world-space label or sprite is, measured in world units per pixel.
- **Set Bar Width** (`node: String, width: String`) - Cuts a sprite off at a width - how a health bar over a head is driven from a number.
- **Send Input To Surface** (`event: String, target: String`) - Hands a click or a key to the UI a SubViewport is painting onto a surface, so an in-world screen can be used.
- **Set Surface Redraw** (`mode: String, target: String`) - Decides how often an in-world screen is redrawn. Only when seen is the cheap setting and the right default; once now draws a single frame and stops, which is what a thumbnail or a still wants; never parks the view without freeing it.

#### Expressions
- **Get Position (3D)** (`target: String`) - Returns a 3D node's current position relative to its parent as a Vector3.
- **Get Velocity (3D)** (`target: String`) - Returns a 3D character body's current velocity vector.
- **Input Vector** (`left: String, right: String, up: String, down: String`) - Returns a movement direction from four input actions, ideal for player movement.
- **RayCast Collider (3D)** (`target: String`) - Returns the object a RayCast3D is currently hitting.
- **RayCast Hit Point (3D)** (`target: String`) - Returns the exact world point where a RayCast3D hits something.
- **RayCast Hit Normal (3D)** (`target: String`) - Returns the surface direction at the point a RayCast3D hits.
- **World Raycast Point (3D)** (`from: String, to: String, target: String`) - Returns the world point where a ray between two points first hits something.
- **Forward Direction** (`node: String`) - The direction an object is facing, as a unit vector. Multiply it by a speed to move that way.
- **Right Direction** (`node: String`) - The direction to an object's right, as a unit vector - what strafing moves along.
- **Up Direction** (`node: String`) - The direction out of an object's own top, as a unit vector.

### Node (`res://addons/eventforge/registration/modules/node_aces.gd`)
Node manipulation + picking (build, rearrange, and select scene-tree nodes).

#### Conditions
- **For Each Child** (`target: String`) - Runs this event's actions once per direct child of a node - healing a squad, totting up an inventory, checking every socket. Read the current one as `child`. Children added while it runs are not visited by this pass.
- **Is Inside Tree** (`target: String`) - True when the node is currently part of the active scene tree.
- **Has Child Of Type** (`target: String, type: String`) - True when at least one descendant node of the given class exists beneath this node.
- **Is Animating (in object)** (`target: String`) - True when any AnimationPlayer beneath the object is currently playing.
- **Is Within Distance (of a node)** (`other: String, distance: String, target: String`) - True when another node is closer than the given number of pixels. The proximity test behind prompts, pickups and aggro ranges - pick the node, type the pixels, no parentheses-math to write.
- **Is Within Distance (choose metric)** (`other: String, distance: String, metric: String`) - Is Within Distance with a geometry dropdown: straight line, horizontal or vertical only, grid steps (Manhattan), or king moves (Chebyshev) - one condition that fits platformers, roguelikes and strategy games alike.
- **Has Service** (`service_name: String`) - True when a node is registered under this name and is still alive. Guard an optional system with it - a missing audio director then costs you a skipped row instead of a crash.
- **For Each Node That Can** (`method_name: String`) - Runs this event's actions once per node ANYWHERE in the tree that answers to a method name - the save sweep, the pause sweep, the shutdown sweep, with no list to keep in step. It walks the whole tree, so run it on an event, not every frame. Read the current one as `node`.
- **Only Once This Frame** (`key_id: String`) - True the FIRST time it is reached in a frame under this name, and false for every other time that frame - counting a physics tick as its own frame, so a row under On Physics Process is not folded in with the drawn frame around it. Fifty inventory changes then rebuild the panel once instead of fifty times. Give two rows the same name and they share one run per frame.

#### Actions
- **Add Child** (`node: String`) - Attaches another node as a child of this one at runtime, e.g. spawning a bullet.
- **Remove Child** (`node: String`) - Detaches a child node from this one without deleting it, so you can reattach it later.
- **Add Child (existing node)** (`child: String, parent: String, keep: String`) - Moves a node that is already in the scene under a new parent - picking an item up into a hand, mounting a rider on a saddle, holstering a weapon on a back. Keeping its place leaves it exactly where it looks; snapping to it puts it at the parent's own spot.
- **Remove From Parent** (`child: String`) - Takes a node off whatever it is under and puts it back at the top of the scene, keeping the place it has in the world - dropping a carried item, dismounting a rider. The node is not freed and nothing else about it changes.
- **Set Ignore Parent's Movement** (`target: String, ignore: String`) - Stops a child moving, turning and scaling with its parent while leaving it a child in every other way - it is still freed with the parent and still picked as one of its children. The answer for a muzzle flash that should not swing with the gun, or a health bar that should not tilt with the enemy.
- **Copy Place To** (`follower: String, path: String`) - Points a RemoteTransform at the node it should drive, so that node follows this one without being its child at all. Which parts follow - position, angle, size - are the RemoteTransform's own switches.
- **Stop Copying Place** (`follower: String`) - Clears a RemoteTransform's target, so whatever it was driving stops following immediately. The node it drove keeps the place it had.
- **Move Child To Index** (`node: String, index: String`) - Reorders a child to a new sibling index, changing its draw and process order.
- **Free Node** (`target: String`) - Safely deletes a node at the end of the frame, e.g. removing a dead enemy.
- **Set Node Name** (`target: String, name: String`) - Renames a node at runtime, handy for tracking or finding it later.
- **Play Animation (in object)** (`target: String, anim: String`) - Plays a named animation by auto-finding the object's AnimationPlayer for you.
- **Stop Animation (in object)** (`target: String`) - Stops the object's animation by auto-finding its AnimationPlayer.
- **Play Sprite Animation (in object)** (`target: String, anim: String`) - Plays a named sprite animation via the object's AnimatedSprite2D, found automatically.
- **Flip Sprite (in object)** (`target: String, mirrored: String`) - Mirrors the object's sprite horizontally, e.g. flipping to face left or right.
- **Set Sprite Frame (in object)** (`target: String, frame: String`) - Shows a specific frame on the object's AnimatedSprite2D, found automatically.
- **Restart Animation (in object)** (`target: String, anim: String`) - Replays a named animation from the very start, e.g. retriggering an attack.
- **Emit Particles (in object)** (`target: String, emitting: String`) - Turns the object's particle emitter on or off, found automatically.
- **Turn Toward** (`target: String, degrees_per_second: String`) - Aims this node at another one, turning at a real speed instead of snapping - the turret and the chasing enemy. Frame-rate independent; for an instant snap, give it a huge turn speed.
- **Wrap Inside The Screen** - Deprecated. The Asteroids rule: leave the right edge and come back on the left, off the top and back at the bottom. Nothing ever escapes the screen. It wraps the place inside the parent against the screen's size, so a node under a moved parent wraps at the wrong edges; use WrapInsideScreenWorld, the world twin.
- **Bob Up And Down** (`height: String, period: String`) - Floats the node gently up and down around wherever it was resting - pickups, idle hover, a breathing menu icon. No sin() to write; run it under a per-frame trigger.
- **Push Away From** (`source: String, strength: String, target: String`) - Sets the impulse; pair with Apply Pushes under a per-frame trigger, which moves and decays it.
- **Apply Pushes** (`friction: String`) - Deprecated. Knockback that decays honestly (the exp form, frame-rate independent) - one row under On Process. The push is worked out in the level's directions but added to the place inside the parent, which is wrong under a rotated or scaled parent; use ApplyPushesWorld, the world twin.
- **Pull Group Toward** (`group: String, radius: String, speed: String`) - The vacuum-pickup loop - coins fly to the player, one row.
- **Orbit Around** (`center: String, radius: String, degrees_per_second: String`) - Circles this node around another one - a shield satellite, a moon, a spinning hazard. Run it under a per-frame trigger.
- **Vanish, Respawn In** (`seconds: String`) - Hides this pickup (and pauses its Area sensing when it has any), waits, then brings it back - calling its reset() if it defines one. The health-pack-respawns-in-10s pattern as one row; it awaits, so it suspends like Wait.
- **Register As Service** (`service_name: String`) - Publishes this node under a short name anything can ask for, so no other row needs a path to it. Run it under On Ready. Registering the same name again replaces it, and a freed node answers as nothing at all, so a scene reload leaves no dangling reference behind.
- **Do After This Frame** (`do: String`) - Runs one action once the frame's physics and signal storm has finished, which is the only safe moment to add, free or reparent nodes. The number one crash a beginner hits is doing that from inside a collision callback; this is the fix, and the rows below it still run immediately.
- **Call Later** (`seconds: String, do: String`) - Runs one action after a delay, with no Timer node and WITHOUT suspending - the rows below it keep running. The connection is one-shot, so a delayed beat can neither leak nor fire twice. The readable form of the small follow-up: eject the shell, close the door, play the second thud.
- **Set Property (after this frame)** (`target: String, property: String, value: String`) - Sets a property at the end of the frame instead of right now. The one Godot insists on for collision shapes and monitoring: flipping those mid-physics is the error every beginner meets, and deferring is the documented answer.

#### Expressions
- **Duplicate Node** (`target: String`) - Clones a node so you can add the copy elsewhere, e.g. mass-spawning identical objects.
- **Duplicate Node (choosing)** (`target: String, signals: bool, groups: bool, scripts: bool`) - Clones a node, choosing which of the three things a copy usually inherits come with it: its signal connections, its groups and its scripts. All three on is exactly what plain Duplicate Node does, so reach for this one only when the answer to one of them is no.
- **Node Name** (`target: String`) - Returns the node's name as text, useful for labels or matching.
- **Node Path** (`target: String`) - Returns the node's full path in the scene tree as a reference.
- **Index In Parent** (`target: String`) - Returns the node's position among its siblings as a number.
- **Next Sibling** (`target: String`) - Returns the node just after this one under the same parent - the next inventory slot, the next waypoint. After the last one it wraps round to the first.
- **Previous Sibling** (`target: String`) - Returns the node just before this one under the same parent - the previous inventory slot, the previous waypoint. Before the first one it wraps round to the last.
- **Current Scene Root** - Returns the root node of the currently running scene.
- **Get Children** (`target: String`) - Returns the list of a node's direct children to loop over or pick from.
- **Find Children (by name)** (`target: String, pattern: String`) - Returns all descendant nodes whose name matches a pattern, wildcards allowed.
- **Find Children Of Type** (`target: String, type: String`) - Returns all descendant nodes of a given class, e.g. every Area2D beneath this one.
- **First Child Of Type** (`target: String, type: String`) - Returns the first descendant node of a given class, or nothing if none exist.
- **First Parent Of Type** (`target: String, type: String`) - Returns the closest node above this one that is of a given type - the Room a chest stands in, the Vehicle a seat belongs to, the Level a pickup was placed in - or nothing when there is none.
- **Nodes In Group** (`group: String`) - Returns every node belonging to a named group to loop over or count.
- **Random Node In Group** (`group: String`) - Returns a randomly chosen member of a named group, e.g. a random spawn point.
- **Nearest Node In Group** (`group: String, target: String`) - Returns the closest member of a group to this node, e.g. the nearest enemy.
- **Furthest Node In Group** (`group: String, target: String`) - Returns the farthest member of a group from this node by distance.
- **Random Node In Group (empty-safe)** (`group: String`) - Returns a random member of a group, or nothing at all when the group is empty.
- **Group Member With Smallest Property** (`group: String, property: String`) - Returns the group member whose named property is lowest, e.g. the weakest enemy.
- **Group Member With Largest Property** (`group: String, property: String`) - Returns the group member whose named property is highest, e.g. the toughest enemy.
- **Service Named** (`service_name: String`) - The node published under a name, or nothing at all when nobody registered it or it has been freed. Drop it wherever a node is asked for - it never crashes and never needs a path.

### Node Activation (`res://addons/eventforge/registration/modules/node_activation_aces.gd`)
turning nodes on and off, and pausing them

#### Conditions
- **Node Is Running** (`target: String`) - True when this node is actually running right now - it answers the whole question, taking its process mode AND whether the game is paused into account.
- **Node Is Frozen By The Game Pause** - True when the game is paused AND this node is one of the things it froze - so a check can tell "paused" apart from "paused but I am exempt".
- **Node Is Processing Per Frame** (`target: String`) - True when a node's every-frame work is switched on.
- **Node Is Physics Processing** (`target: String`) - True when a node's physics-step work is switched on.
- **Node Is Handling Input** (`target: String`) - True when a node is still receiving input events.
- **Node Is Ready** (`target: String`) - True once a node has finished entering the tree and its _ready has run. Guards code that reaches a freshly spawned node before it has set itself up.

#### Actions
- **Deactivate Node (2D)** (`target: String`) - Hides a node and stops it running, along with everything under it - the usual "switch this off" for a 2D object you want back later. Reversed by Activate Node.
- **Activate Node (2D)** (`target: String`) - Shows a node and starts it running again, along with everything under it. The exact undo of Deactivate Node.
- **Deactivate Node (3D)** (`target: String`) - Hides a 3D node and stops it running, along with everything under it. Reversed by Activate Node.
- **Activate Node (3D)** (`target: String`) - Shows a 3D node and starts it running again, along with everything under it.
- **Pause Node** (`target: String`) - Freezes one node and everything under it, whatever the rest of the game is doing - a cutscene actor, a disabled turret, an off-screen room. Everything the node does each frame stops - its code, physics, input, timers, animations and tweens - but a sound it is playing keeps playing, and signals sent to it still arrive.
- **Unpause Node** (`target: String`) - Lets a node follow its parent again, undoing Pause Node: its code, physics, input, timers, animations and tweens run once more.
- **Keep Node Running While Paused** (`target: String`) - Exempts a node from the game pause, so it keeps running while everything else is frozen. This is how a pause menu, its music, and its animations stay alive.
- **Pause Node With The Game** (`target: String`) - Makes a node stop when the game pauses, regardless of what its parent does. The normal behaviour, stated explicitly.
- **Run Node Only While Paused** (`target: String`) - Runs a node ONLY while the game is paused and never otherwise - a pause overlay that should not tick during play.
- **Set Node Process Mode** (`mode: String, target: String`) - Sets how a node reacts to the game pause, picking any of the five modes directly. The Pause / Unpause / Keep Running actions are shorthands for the common three.
- **Set Node Per-Frame Processing** (`on: String, target: String`) - Turns just the every-frame work on or off, leaving physics and input alone. Cheaper than deactivating when only the per-frame cost is the problem.
- **Set Node Physics Processing** (`on: String, target: String`) - Turns just the physics-step work on or off. Movement usually lives here, so this stops a body moving without hiding it.
- **Set Node Input Handling** (`on: String, target: String`) - Turns a node's input handling on or off, so it stops responding to the player while still running everything else.
- **Set Node Unhandled Input Handling** (`on: String, target: String`) - Turns handling of UNHANDLED input on or off - the events the UI did not consume, which is where gameplay controls usually listen.
- **Set Node Process Order** (`priority: String, target: String`) - Decides where a node sits in the per-frame order among its siblings. Lower runs first, so a camera that must move after its target gets a higher number.
- **Set Node Physics Order** (`priority: String, target: String`) - The same ordering knob for the physics step, for when one body must resolve before another.

#### Expressions
- **Node Process Mode** (`target: String`) - Returns a node's current process mode, as one of the Node.PROCESS_MODE_* values.

### Notification (`res://addons/eventforge/registration/modules/notification_aces.gd`)
THE FOUR NOTIFICATIONS A GAME ACTUALLY REACTS TO.

#### Triggers
- **On paused** - Runs when the game is paused - `get_tree().paused` turned on - on every node that is not exempt from pausing. The moment to dim the music and put the menu up, and the one place a paused game can still act.
- **On unpaused** - Runs when the game comes back off pause, on the same nodes. The other half of On paused, and where the music and the menu go back the way they were.
- **On object freed** - Runs as the very last thing that happens to this object, just before its memory goes. Different from On destroyed, which is the node leaving the tree and can happen more than once - this happens exactly once and nothing follows it, so it is where a handle held somewhere else gets given back.
- **On close** - Runs when the player closes the window - the X, or the system asking the game to quit. The game does NOT quit by itself when this arrives if the project is set to handle it, which is what makes room for a "save first?" prompt.

### Object State (`res://addons/eventforge/registration/modules/object_state_aces.gd`)
one object's own state: asking about it, going to it, and answering a change. The same machine one level up is Game State (the game's own Mode enum, In mode X, Go to mode X); the older answer to the same question is the State Machine behaviour pack, which puts a String state in a child node and is frozen.

#### Triggers
- **On Entering State** (`state: String`) - Runs the moment this object enters the given state, after every On leaving row of the state it came from, so what is being left has finished tidying up before the new one starts. A Go to written inside one of these rows is a second change announced straight away: its own rows run to the end first, and the rows left in this one then run for a state the object has already left.
- **On Leaving State** (`state: String`) - Runs the moment this object leaves the given state, before anything answering the state it is entering. Put back here whatever the state switched on - the alarm it raised, the shader it turned red.

#### Conditions
- **Is In State** (`state: String`) - True while this object is in the given state. The states are declared once, in the state row of this sheet, and this row picks one of them.
- **Is In State For Over** (`state: String, seconds: float`) - True while this object has been in the given state for longer than that many seconds - the timed half of Is in. The clock restarts every time the state changes, so a stagger that ends after a second is this row and nothing else.
- **Was In State** (`state: String`) - True while the state this object was in BEFORE the current one is the given state. Answers "what did we come from" - the chase that began from patrolling is a different chase from the one that began from being staggered.

#### Actions
- **Go To State** (`state: String`) - Moves this object into another state and says so: On leaving the old one and On entering the new one both run, in that order. Going to the state it is already in changes nothing and announces nothing.

### Options (`res://addons/eventforge/registration/modules/options_aces.gd`)
Game Options vocabulary (the knobs an options menu changes).

#### Conditions
- **Is Bus Muted** (`bus: String`) - True when an audio bus is currently muted.
- **Has Saved Settings** - True when a settings file has been saved before (so you can load it on startup).

#### Actions
- **Set Master Volume (percent)** (`percent: float`) - Sets the overall game volume from a 0-100 slider value.
- **Set Bus Volume (percent)** (`bus: String, percent: float`) - Sets one audio bus's volume from a 0-100 slider value (for separate music / sfx sliders).
- **Save Setting** (`section: String, key: String, value: String`) - Writes one setting to user://settings.cfg, keeping the other saved settings intact.

#### Expressions
- **Bus Volume (percent)** (`bus: String`) - Reads a bus's volume back as a 0-100 percent (to set a slider's start value).

### Ownership (`res://addons/eventforge/registration/modules/ownership_aces.gd`)
Ownership: who made this, said once for the whole project.

#### Conditions
- **Is Owned By** (`node: Node, owner: Node`) - True while a node traces back to the owner you name. Both sides are walked to the root, so a bullet fired by a turret the player built counts as the player's - and as the turret's, because the turret traces back to the same person.
- **Is Mine** (`node: Node`) - True while a node traces back to the same owner this row does - my bullet, my turret, my summon, or me. The friendly half of the pair: Hit Is Not My Owner is the same question asked the other way.
- **Hit Is Not My Owner** (`hit: String`) - The friendly-fire guard, for any hit trigger: true while the thing that was hit does not trace back to whoever fired this. Put the trigger's own collider in the field - the bullet stops shooting the player who fired it, and the turret that player built, without a single flag.

#### Actions
- **Claim** (`node: Node, owner: Node`) - Marks a node as belonging to somebody - the bullet you just fired, the trap you armed, the minion you summoned. Every ownership row in the project reads what this writes, so kill credit, assists and friendly fire all come from this one line. Claiming again simply replaces the owner.
- **Disown** (`node: Node`) - Takes the owner off a node, so it belongs to nobody again. A recycled node carries no credit from its last life, which is why a pool disowns on the way back to the shelf; a dropped weapon that anyone may pick up is the same idea.

#### Expressions
- **Claimed By** (`node: Node`) - The node that claimed this one, one step up - the turret that fired the bullet, not the player behind the turret. Reads as nothing when it was never claimed, and when the owner itself has gone. For the far end of the chain, use Root Owner Of.
- **Root Owner Of** (`node: Node`) - The far end of the owner chain: bullet to turret to player answers with the player. This is the one a kill feed, a score row and an assist list all want, because it is the person rather than the thing they were holding. A node nobody claimed answers with itself, and a chain whose far end has been freed answers with nothing.

### Particle (`res://addons/eventforge/registration/modules/particle_aces.gd`)
Particles (GPUParticles2D / GPUParticles3D / CPUParticles2D)

#### Triggers
- **On Particles Finished** - Fires once when this particle emitter's one-shot burst finishes playing.

#### Conditions
- **Is Emitting** (`target: String`) - True when the particle emitter is currently emitting particles.

#### Actions
- **Set Emitting** (`emitting: String, target: String`) - Starts or stops the particle emitter, e.g. switching an effect on.
- **Restart / Burst** (`target: String`) - Restarts the particle system from the beginning, e.g. firing a fresh burst.
- **Set One-Shot** (`one_shot: String, target: String`) - Sets the emitter to fire a single burst then stop, rather than looping.
- **Set Amount** (`amount: String, target: String`) - Sets how many particles the emitter spawns, controlling effect density.
- **Set Speed Scale** (`scale: String, target: String`) - Speeds up or slows down the particle effect, e.g. 0 freezes it, 2 doubles it.
- **Set Emitting (CPU)** (`emitting: String, target: String`) - Starts or stops a CPU particle emitter, e.g. switching an effect on.
- **Restart / Burst (CPU)** (`target: String`) - Restarts a CPU particle system from the beginning, e.g. firing a fresh burst.
- **Set Speed Scale (CPU)** (`scale: String, target: String`) - Speeds up or slows down a CPU particle effect, e.g. 0 freezes it, 2 doubles it.
- **Set Particle Gravity** (`value: String`) - Which way the particles fall and how hard, as a direction with a length. Point it up for smoke and bubbles, leave it at nothing for sparks in space, turn it sideways for rain in a gale. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.gravity`.
- **Fade Particle Gravity** (`value: String, seconds: String`) - Walks the effect's gravity to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.gravity`.
- **Set Particle Spread** (`value: String`) - How wide the particles fan out from the way the emitter is pointing, in degrees. 0 is a straight jet, 45 is a cone, 180 is every direction at once. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.spread`.
- **Fade Particle Spread** (`value: String, seconds: String`) - Walks the effect's spread to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.spread`.
- **Set Particle Speed** (`value: String, most: String`) - How fast a new particle sets off. Both ends of the range are on this one row, because a range with only one end set is how every particle in an effect ends up at exactly one speed. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.initial_velocity_min`.
- **Fade Particle Speed** (`value: String, most: String, seconds: String`) - Walks the effect's speed to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.initial_velocity_min`.
- **Set Particle Size** (`value: String, most: String`) - How big a new particle is, as a multiple of the picture it is drawn with. Both ends of the range are on this one row, for the same reason speed's are. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.scale_min`.
- **Fade Particle Size** (`value: String, most: String, seconds: String`) - Walks the effect's size to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.scale_min`.
- **Set Particle Colour** (`value: Color`) - The colour every particle is tinted. Multiplied with whatever picture the emitter draws with, so white leaves the picture as it is. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.color`.
- **Fade Particle Colour** (`value: Color, seconds: String`) - Walks the effect's colour to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.color`.
- **Set Particle Lifetime** (`value: String, target: String`) - How many seconds one particle lasts before it goes out. Longer lifetimes with the same amount means a thinner, longer trail; shorter ones mean a denser puff. Writes `GPUParticles2D.lifetime`, which is the emitter's own.
- **Fade Particle Lifetime** (`target: String, value: String, seconds: String`) - Walks the effect's lifetime to a new value over time instead of jumping to it - one tween, no state to keep. Writes `GPUParticles2D.lifetime`, which is the emitter's own.
- **Set Particle Amount** (`value: String, target: String`) - How many particles the emitter keeps in the air at once. Writing it makes the engine throw the whole particle buffer away and build a new one, so it is a row to use at a moment rather than every frame - which is also why there is no fade for it. Writes `GPUParticles2D.amount`, which is the emitter's own.
- **Set Particle Gravity** (`value: String`) - Which way the particles fall and how hard, as a direction with a length. Point it up for smoke and bubbles, leave it at nothing for sparks in space, turn it sideways for rain in a gale. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.gravity`.
- **Fade Particle Gravity** (`value: String, seconds: String`) - Walks the effect's gravity to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.gravity`.
- **Set Particle Spread** (`value: String`) - How wide the particles fan out from the way the emitter is pointing, in degrees. 0 is a straight jet, 45 is a cone, 180 is every direction at once. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.spread`.
- **Fade Particle Spread** (`value: String, seconds: String`) - Walks the effect's spread to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.spread`.
- **Set Particle Speed** (`value: String, most: String`) - How fast a new particle sets off. Both ends of the range are on this one row, because a range with only one end set is how every particle in an effect ends up at exactly one speed. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.initial_velocity_min`.
- **Fade Particle Speed** (`value: String, most: String, seconds: String`) - Walks the effect's speed to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.initial_velocity_min`.
- **Set Particle Size** (`value: String, most: String`) - How big a new particle is, as a multiple of the picture it is drawn with. Both ends of the range are on this one row, for the same reason speed's are. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.scale_min`.
- **Fade Particle Size** (`value: String, most: String, seconds: String`) - Walks the effect's size to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.scale_min`.
- **Set Particle Colour** (`value: Color`) - The colour every particle is tinted. Multiplied with whatever picture the emitter draws with, so white leaves the picture as it is. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.color`.
- **Fade Particle Colour** (`value: Color, seconds: String`) - Walks the effect's colour to a new value over time instead of jumping to it - one tween, no state to keep. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.color`.
- **Set Particle Lifetime** (`value: String, target: String`) - How many seconds one particle lasts before it goes out. Longer lifetimes with the same amount means a thinner, longer trail; shorter ones mean a denser puff. Writes `GPUParticles3D.lifetime`, which is the emitter's own.
- **Fade Particle Lifetime** (`target: String, value: String, seconds: String`) - Walks the effect's lifetime to a new value over time instead of jumping to it - one tween, no state to keep. Writes `GPUParticles3D.lifetime`, which is the emitter's own.
- **Set Particle Amount** (`value: String, target: String`) - How many particles the emitter keeps in the air at once. Writing it makes the engine throw the whole particle buffer away and build a new one, so it is a row to use at a moment rather than every frame - which is also why there is no fade for it. Writes `GPUParticles3D.amount`, which is the emitter's own.

#### Expressions
- **Amount** (`target: String`) - Returns how many particles the emitter is set to spawn.
- **Particle Gravity** - Reads the effect's gravity back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.gravity`. Use it in any value field.
- **Particle Spread** - Reads the effect's spread back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.spread`. Use it in any value field.
- **Slowest Particle Speed** - Reads the effect's speed back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.initial_velocity_min`. Use it in any value field.
- **Fastest Particle Speed** - Reads the other end of the effect's speed back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.initial_velocity_max`. Use it in any value field.
- **Smallest Particle Size** - Reads the effect's size back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.scale_min`. Use it in any value field.
- **Biggest Particle Size** - Reads the other end of the effect's size back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.scale_max`. Use it in any value field.
- **Particle Colour** - Reads the effect's colour back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.color`. Use it in any value field.
- **Particle Lifetime** (`target: String`) - Reads the effect's lifetime back. Writes `GPUParticles2D.lifetime`, which is the emitter's own. Use it in any value field.
- **Particle Amount** (`target: String`) - Reads the effect's amount back. Writes `GPUParticles2D.amount`, which is the emitter's own. Use it in any value field.
- **Particle Gravity** - Reads the effect's gravity back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.gravity`. Use it in any value field.
- **Particle Spread** - Reads the effect's spread back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.spread`. Use it in any value field.
- **Slowest Particle Speed** - Reads the effect's speed back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.initial_velocity_min`. Use it in any value field.
- **Fastest Particle Speed** - Reads the other end of the effect's speed back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.initial_velocity_max`. Use it in any value field.
- **Smallest Particle Size** - Reads the effect's size back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.scale_min`. Use it in any value field.
- **Biggest Particle Size** - Reads the other end of the effect's size back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.scale_max`. Use it in any value field.
- **Particle Colour** - Reads the effect's colour back. Gives this emitter its own copy of its process material first, so an effect file shared with other emitters never changes under them. An emitter driven by a particle shader is left alone - these settings live inside the shader there. Writes `ParticleProcessMaterial.color`. Use it in any value field.
- **Particle Lifetime** (`target: String`) - Reads the effect's lifetime back. Writes `GPUParticles3D.lifetime`, which is the emitter's own. Use it in any value field.
- **Particle Amount** (`target: String`) - Reads the effect's amount back. Writes `GPUParticles3D.amount`, which is the emitter's own. Use it in any value field.

### Path Follow (`res://addons/eventforge/registration/modules/path_follow_aces.gd`)
Follow a Path (PathFollow2D / PathFollow3D)

#### Conditions
- **Has Reached The End** (`target: String`) - True once this follower has travelled the whole route.

#### Actions
- **Move Along Path** (`speed: String, target: String`) - Walks this follower along its route at a steady speed, whatever the frame rate.
- **Go To Start** (`target: String`) - Sends this follower back to the beginning of its route.
- **Set Looping** (`looping: String, target: String`) - Decides whether a follower that reaches the end starts again at the beginning.
- **Set Rotate With Path** (`rotating: String, target: String`) - Decides whether a follower turns to face the way its route is heading.

### Physics (`res://addons/eventforge/registration/modules/physics_aces.gd`)
Physics joints (Joint2D / Joint3D)

#### Conditions
- **Is Sleeping** (`target: String`) - True while a physics body has settled and stopped being simulated.

#### Actions
- **Set Joint Body A** (`target: String`) - Sets the first physics body a joint connects to.
- **Set Joint Body B** (`target: String`) - Sets the second physics body a joint connects to.
- **Break Joint** (`target: String`) - Breaks a joint by clearing its second body, e.g. snapping a rope or chain.
- **Set Disable Collision** (`disabled: String, target: String`) - Toggles whether the two bodies linked by the joint can collide with each other.
- **Set Pin Softness** (`softness: String, target: String`) - Sets how springy a pin joint is, higher values make the link looser.
- **Set Spring Rest Length** (`length: String, target: String`) - Sets a spring joint's resting length, the distance it tries to hold.
- **Set Spring Stiffness** (`stiffness: String, target: String`) - Sets how rigid a damped spring joint feels, so it snaps back harder or softer.
- **Set Spring Damping** (`damping: String, target: String`) - Sets how quickly a damped spring stops bouncing, controlling its wobble.
- **Set Joint Body A (3D)** (`target: String`) - Picks the first 3D body a joint connects, wiring up what it links to.
- **Set Joint Body B (3D)** (`target: String`) - Picks the second 3D body a joint connects, completing the link.
- **Break Joint (3D)** (`target: String`) - Snaps a 3D joint apart by clearing its second body, releasing the connection.
- **Set Mass** (`mass: String, target: String`) - Sets how heavy a physics body is, so the same push moves it more or less.
- **Set Gravity Scale** (`scale: String, target: String`) - Sets how much of the world's gravity this body feels, from floating to extra heavy.
- **Set Friction** (`friction: String, target: String`) - Sets how much this body's surface grips, from ice to rubber. Needs a physics material on the body.
- **Set Elasticity** (`elasticity: String, target: String`) - Sets how bouncy this body is, from a sandbag to a superball. Needs a physics material on the body.
- **Set Linear Damping** (`damping: String, target: String`) - Sets how quickly a body loses speed on its own, like moving through water.
- **Set Angular Damping** (`damping: String, target: String`) - Sets how quickly a body stops spinning on its own.
- **Set Immovable** (`immovable: String, target: String`) - Holds a physics body still where it is, or lets it move again.
- **Apply Torque** (`torque: String, target: String`) - Applies a steady twist to a body each physics frame, spinning it up.
- **Apply Impulse At Offset** (`impulse: String, offset: String, target: String`) - Pushes a body at a point away from its centre, so it spins as well as moves.
- **Set World Gravity** (`gravity: String, target: String`) - Sets how strongly an area pulls the bodies inside it, for low-gravity rooms and updrafts.
- **Create Revolute Joint** - Adds a pin the two bodies turn around, like a hinge or an axle.
- **Create Distance Joint** - Adds a spring that holds two bodies a set distance apart, like a rope or a suspension arm.
- **Create Prismatic Joint** - Adds a groove one body slides along, like a piston or a lift.

### Physics Result (`res://addons/eventforge/registration/modules/physics_result_aces.gd`)
ray, point and shape checks that fill a result you keep (Godot 4.8 and newer)

#### Conditions
- **Intersect Ray Into (2D)** (`query: String, result: String, target: String`) - Needs Godot 4.8. Casts the ray and is true when it hits, filling the result you keep. Read the result only under this condition: after a miss it still holds the previous hit.
- **Intersect Point Into (2D)** (`query: String, result: String, target: String`) - Needs Godot 4.8. Asks what is at a point and is true when something is, filling the result you keep. Read the result only under this condition: after a miss it may still hold the previous hits.
- **Intersect Shape Into (2D)** (`query: String, result: String, target: String`) - Needs Godot 4.8. Asks what a shape overlaps and is true when it overlaps something, filling the result you keep. Read the result only under this condition: after a miss it may still hold the previous hits.
- **Intersect Ray Into (3D)** (`query: String, result: String, target: String`) - Needs Godot 4.8. Casts the ray and is true when it hits, filling the result you keep. Read the result only under this condition: after a miss it still holds the previous hit.
- **Intersect Point Into (3D)** (`query: String, result: String, target: String`) - Needs Godot 4.8. Asks what is at a point and is true when something is, filling the result you keep. Read the result only under this condition: after a miss it may still hold the previous hits.
- **Intersect Shape Into (3D)** (`query: String, result: String, target: String`) - Needs Godot 4.8. Asks what a shape overlaps and is true when it overlaps something, filling the result you keep. Read the result only under this condition: after a miss it may still hold the previous hits.

#### Expressions
- **Ray Into Collider (2D)** (`result: String`) - Needs Godot 4.8. The object the ray hit.
- **Ray Into Position (2D)** (`result: String`) - Needs Godot 4.8. Where the ray hit, in the world.
- **Ray Into Normal (2D)** (`result: String`) - Needs Godot 4.8. Which way the surface faces where the ray hit.
- **Intersection Count (2D)** (`result: String`) - Needs Godot 4.8. How many objects the point or shape check found.
- **Intersection Collider (2D)** (`result: String, index: String`) - Needs Godot 4.8. One of the objects the point or shape check found, counted from 0.
- **Ray Into Collider (3D)** (`result: String`) - Needs Godot 4.8. The object the ray hit.
- **Ray Into Position (3D)** (`result: String`) - Needs Godot 4.8. Where the ray hit, in the world.
- **Ray Into Normal (3D)** (`result: String`) - Needs Godot 4.8. Which way the surface faces where the ray hit.
- **Intersection Count (3D)** (`result: String`) - Needs Godot 4.8. How many objects the point or shape check found.
- **Intersection Collider (3D)** (`result: String, index: String`) - Needs Godot 4.8. One of the objects the point or shape check found, counted from 0.

### Physics Server (`res://addons/eventforge/registration/modules/physics_server_aces.gd`)
Physics Server vocabulary (world-level physics from events).

#### Actions
- **Set World Gravity (2D)** (`gravity: float`) - Changes the whole 2D world's gravity strength at runtime - low-gravity power-ups, water levels, moon stages. Every RigidBody2D reacts; CharacterBody2D movement packs keep their own gravity knobs.
- **Set World Gravity Direction (2D)** (`direction: String`) - Points the whole 2D world's gravity in a new direction - gravity-flip mechanics and rotating stages for every rigid body at once.
- **Set Physics Active (2D)** (`active: bool`) - Pauses or resumes the whole 2D physics space - a photo mode or cutscene freeze that leaves rendering and scripts running (unlike pausing the tree).
- **Set World Gravity (3D)** (`gravity: float`) - Changes the whole 3D world's gravity strength at runtime - space stations, underwater sections, jump-boost arenas. Every RigidBody3D reacts; CharacterBody3D movement packs keep their own gravity knobs.
- **Set World Gravity Direction (3D)** (`direction: String`) - Points the whole 3D world's gravity in a new direction - walk-on-walls arenas and gravity puzzles for every rigid body at once.
- **Set Physics Active (3D)** (`active: bool`) - Pauses or resumes the whole 3D physics space - freeze the simulation without pausing the tree.

#### Expressions
- **Active Bodies (2D)** - How many 2D bodies are awake and simulating - the first number to watch when physics gets slow.
- **Collision Pairs (2D)** - How many 2D collision pairs are being processed this step.
- **Physics Islands (2D)** - How many independent groups of touching 2D bodies the solver is working on.
- **Active Bodies (3D)** - How many 3D bodies are awake and simulating.
- **Collision Pairs (3D)** - How many 3D collision pairs are being processed this step.
- **Physics Islands (3D)** - How many independent groups of touching 3D bodies the solver is working on.
- **Physics Interpolation Fraction** - How far between physics ticks the current frame is (0..1) - hand-smooth visuals that follow physics bodies.

### Procedural (`res://addons/eventforge/registration/modules/procedural_aces.gd`)
Procedural vocabulary (stateless, seeded generation for tools + resources).

#### Conditions
- **Seeded Chance** (`seed: String, index: int, percent: float`) - True for a stable share of seed+index pairs (0-100) - a deterministic Chance you can use in tools and resource generation.

#### Expressions
- **Seeded Value** (`seed: String, index: int`) - A stable pseudo-random float in [0, 1) for a seed and an index - the same inputs always give the same value. No autoload, so it works in Editor Tool sheets and while generating Custom Resource data, as well as at runtime.
- **Seeded Int** (`seed: String, index: int, minimum: int, maximum: int`) - A stable pseudo-random integer between min and max (inclusive) for a seed and an index - deterministic, no autoload.
- **Seeded Pick** (`seed: String, index: int, options: Array`) - A stable pseudo-random element of an array for a seed and an index (null if empty) - deterministic, no autoload.
- **Seeded Sign** (`seed: String, index: int`) - A stable -1 or +1 for a seed and an index - deterministic, no autoload.

### Raycast (`res://addons/eventforge/registration/modules/raycast_aces.gd`)
raycasting vocabulary (2D and 3D)

#### Conditions
- **RayCast Hits Group (2D)** (`group: String`) - True when the ray is hitting something that belongs to a group - "did I shoot an enemy?" in one cell.
- **RayCast Hits Group (3D)** (`group: String`) - True when the ray is hitting something that belongs to a group - "did I shoot an enemy?" in one cell.
- **ShapeCast Is Colliding (2D)** (`target: String`) - True when the swept shape is touching anything along its path.
- **ShapeCast Is Colliding (3D)** (`target: String`) - True when the swept shape is touching anything along its path.
- **Ray Result Hit Something (2D)** (`result: String`) - True when the stored cast found something. An empty result means the ray reached its end without touching anything.
- **Ray Result Is In Group (2D)** (`result: String, group: String`) - True when the stored cast hit something belonging to a group, checking for nothing-hit first so it is safe on a clear ray.
- **Ray Result Hit Something (3D)** (`result: String`) - True when the stored cast found something. An empty result means the ray reached its end without touching anything.
- **Ray Result Is In Group (3D)** (`result: String, group: String`) - True when the stored cast hit something belonging to a group, checking for nothing-hit first so it is safe on a clear ray.
- **Mouse Ray Hits Something (3D)** (`distance: String`) - True when the cursor is over something solid. Casts on the spot - for more than a yes/no answer, use Cast Ray From Mouse Into and read the result.

#### Actions
- **Point RayCast At (2D)** (`reach: String, target: String`) - Aims the ray and sets how far it reaches. The target is measured from the raycast itself, so Vector2(0, 100) points 100 pixels down.
- **Enable RayCast (2D)** (`on: String, target: String`) - Turns the ray on or off. A disabled raycast costs nothing and always reports no hit.
- **Set RayCast Mask (2D)** (`mask: String, target: String`) - Chooses which collision layers the ray can see, all at once.
- **Set RayCast Mask Layer (2D)** (`layer: String, on: String, target: String`) - Switches ONE collision layer on or off for the ray, leaving the others alone - easier than working out the mask number.
- **Ignore Node In RayCast (2D)** (`node: Node, target: String`) - Makes the ray pass straight through one specific object - the usual way to stop a gun's ray hitting the shooter.
- **Stop Ignoring Node In RayCast (2D)** (`node: Node, target: String`) - Undoes Ignore Node In RayCast for one object, so the ray can hit it again.
- **Clear RayCast Exceptions (2D)** (`target: String`) - Forgets every ignored object, so the ray hits everything on its mask again.
- **RayCast Detects Areas (2D)** (`on: String, target: String`) - Lets the ray notice Area2D nodes. Godot IGNORES areas by default, which is the usual reason a ray seems to miss a trigger zone.
- **RayCast Detects Bodies (2D)** (`on: String, target: String`) - Lets the ray notice solid physics bodies (on by default). Turn it off for a ray that should only see trigger areas.
- **RayCast Hits From Inside (2D)** (`on: String, target: String`) - Reports a hit even when the ray begins inside the shape. Off by default, which is why a ray starting inside a wall reads as clear.
- **RayCast Ignores Its Parent (2D)** (`on: String, target: String`) - Passes through the body the raycast is parented to (on by default), so a character's own ray never hits the character.
- **Point RayCast At (3D)** (`reach: String, target: String`) - Aims the ray and sets how far it reaches. The target is measured from the raycast itself, so Vector3(0, 0, -10) points 10 metres forward.
- **Enable RayCast (3D)** (`on: String, target: String`) - Turns the ray on or off. A disabled raycast costs nothing and always reports no hit.
- **Set RayCast Mask (3D)** (`mask: String, target: String`) - Chooses which collision layers the ray can see, all at once.
- **Set RayCast Mask Layer (3D)** (`layer: String, on: String, target: String`) - Switches ONE collision layer on or off for the ray, leaving the others alone - easier than working out the mask number.
- **Ignore Node In RayCast (3D)** (`node: Node, target: String`) - Makes the ray pass straight through one specific object - the usual way to stop a gun's ray hitting the shooter.
- **Stop Ignoring Node In RayCast (3D)** (`node: Node, target: String`) - Undoes Ignore Node In RayCast for one object, so the ray can hit it again.
- **Clear RayCast Exceptions (3D)** (`target: String`) - Forgets every ignored object, so the ray hits everything on its mask again.
- **RayCast Detects Areas (3D)** (`on: String, target: String`) - Lets the ray notice Area3D nodes. Godot IGNORES areas by default, which is the usual reason a ray seems to miss a trigger zone.
- **RayCast Detects Bodies (3D)** (`on: String, target: String`) - Lets the ray notice solid physics bodies (on by default). Turn it off for a ray that should only see trigger areas.
- **RayCast Hits From Inside (3D)** (`on: String, target: String`) - Reports a hit even when the ray begins inside the shape. Off by default, which is why a ray starting inside geometry reads as clear.
- **RayCast Hits Back Faces (3D)** (`on: String, target: String`) - Decides whether the ray hits a surface from behind - matters for concave level geometry, where the inside of a wall faces you.
- **RayCast Ignores Its Parent (3D)** (`on: String, target: String`) - Passes through the body the raycast is parented to (on by default), so a character's own ray never hits the character.
- **Force ShapeCast Update (2D)** (`target: String`) - Re-runs the sweep immediately instead of waiting for the next physics frame - do this after moving or re-aiming it in the same frame you read it.
- **Point ShapeCast At (2D)** (`reach: String, target: String`) - Aims the sweep and sets its length, measured from the shapecast itself.
- **Enable ShapeCast (2D)** (`on: String, target: String`) - Turns the sweep on or off.
- **Set ShapeCast Mask (2D)** (`mask: String, target: String`) - Chooses which collision layers the sweep can see.
- **Set ShapeCast Margin (2D)** (`margin: String, target: String`) - Pads the swept shape slightly. A small margin makes contact detection steadier when the shape slides along a surface.
- **Set ShapeCast Max Results (2D)** (`max_results: String, target: String`) - Caps how many objects one sweep will report, which bounds its cost in a crowd.
- **Ignore Node In ShapeCast (2D)** (`node: Node, target: String`) - Makes the sweep pass straight through one specific object.
- **Clear ShapeCast Exceptions (2D)** (`target: String`) - Forgets every ignored object, so the sweep hits everything on its mask again.
- **Force ShapeCast Update (3D)** (`target: String`) - Re-runs the sweep immediately instead of waiting for the next physics frame - do this after moving or re-aiming it in the same frame you read it.
- **Point ShapeCast At (3D)** (`reach: String, target: String`) - Aims the sweep and sets its length, measured from the shapecast itself.
- **Enable ShapeCast (3D)** (`on: String, target: String`) - Turns the sweep on or off.
- **Set ShapeCast Mask (3D)** (`mask: String, target: String`) - Chooses which collision layers the sweep can see.
- **Set ShapeCast Margin (3D)** (`margin: String, target: String`) - Pads the swept shape slightly. A small margin makes contact detection steadier when the shape slides along a surface.
- **Set ShapeCast Max Results (3D)** (`max_results: String, target: String`) - Caps how many objects one sweep will report, which bounds its cost in a crowd.
- **Ignore Node In ShapeCast (3D)** (`node: Node, target: String`) - Makes the sweep pass straight through one specific object.
- **Clear ShapeCast Exceptions (3D)** (`target: String`) - Forgets every ignored object, so the sweep hits everything on its mask again.
- **Cast Ray Into (2D)** (`into: String, from: String, to: String, mask: String, exclude: String, hit_areas: String`) - Fires one ray through the world and stores everything it learned in a variable. Use this instead of the single-shot expressions when you want more than one fact about the hit - they each re-cast the ray.
- **Query Bodies Under Mouse (2D)** (`into: String, hit_areas: String, max_results: String`) - Collects everything the mouse cursor is over into a variable - click-to-select for 2D games, without any coordinate maths.
- **Cast Circle Motion Into (2D)** (`into: String, from: String, motion: String, radius: String, mask: String`) - Asks how far a circle could travel before something stops it, as a fraction of the move (1 means the whole path is clear). Multiply the motion by it to move right up to the obstacle.
- **Cast Ray Into (3D)** (`into: String, from: String, to: String, mask: String, exclude: String, hit_areas: String`) - Fires one ray through the world and stores everything it learned in a variable. Use this instead of the single-shot expressions when you want more than one fact about the hit - they each re-cast the ray.
- **Query Bodies At Point (3D)** (`into: String, point: String, hit_areas: String, max_results: String`) - Collects every physics object at a world point into a variable - like tapping the world with a finger.
- **Query Bodies In Sphere (3D)** (`into: String, center: String, radius: String, mask: String, max_results: String`) - Collects every physics object inside a sphere into a variable - explosion radii, pickup magnets, proximity checks.
- **Query Bodies In Box (3D)** (`into: String, center: String, size: String, mask: String, max_results: String`) - Collects every physics object inside a box into a variable - room triggers, rectangular blast zones, selection volumes.
- **Cast Sphere Motion Into (3D)** (`into: String, from: String, motion: String, radius: String, mask: String`) - Asks how far a sphere could travel before something stops it, as a fraction of the move (1 means the whole path is clear) - the reliable way to move a fast object without tunnelling through walls.
- **Cast Ray From Mouse Into (3D)** (`into: String, distance: String, mask: String, exclude: String, hit_areas: String`) - Shoots a ray from the camera through the mouse cursor and stores what it finds - the whole of click-to-select in 3D, in one row. Needs an active Camera3D.

#### Expressions
- **RayCast Hit Shape Index (2D)** (`target: String`) - Which of the hit object's collision shapes was struck, as an index - for bodies built from several shapes (a head shape versus a body shape).
- **RayCast Target (2D)** (`target: String`) - Returns where the ray currently reaches, relative to the raycast node.
- **RayCast Hit Shape Index (3D)** (`target: String`) - Which of the hit object's collision shapes was struck, as an index - for bodies built from several shapes (a head shape versus a body shape).
- **RayCast Hit Face Index (3D)** (`target: String`) - Which triangle of a concave mesh the ray hit, as an index (-1 for other shape types) - useful for reading per-face surface data.
- **RayCast Target (3D)** (`target: String`) - Returns where the ray currently reaches, relative to the raycast node.
- **ShapeCast Hit Count (2D)** (`target: String`) - How many objects the sweep is touching. Unlike a plain ray, a shapecast can report several at once.
- **ShapeCast Collider At (2D)** (`index: String, target: String`) - Returns one of the objects the sweep is touching, by position in the hit list.
- **ShapeCast Hit Point At (2D)** (`index: String, target: String`) - The world point where one of the sweep's hits touches.
- **ShapeCast Hit Normal At (2D)** (`index: String, target: String`) - The surface direction at one of the sweep's hits - bounce and slide maths start here.
- **ShapeCast Safe Fraction (2D)** (`target: String`) - How far along the sweep the shape can travel WITHOUT touching anything, from 0 (blocked immediately) to 1 (path is clear). Multiply the target by it to stop just short of the wall.
- **ShapeCast Unsafe Fraction (2D)** (`target: String`) - How far along the sweep the shape is first touching something, from 0 to 1 - the contact point to the safe fraction's stopping point.
- **ShapeCast Hit Count (3D)** (`target: String`) - How many objects the sweep is touching. Unlike a plain ray, a shapecast can report several at once.
- **ShapeCast Collider At (3D)** (`index: String, target: String`) - Returns one of the objects the sweep is touching, by position in the hit list.
- **ShapeCast Hit Point At (3D)** (`index: String, target: String`) - The world point where one of the sweep's hits touches.
- **ShapeCast Hit Normal At (3D)** (`index: String, target: String`) - The surface direction at one of the sweep's hits - bounce and slide maths start here.
- **ShapeCast Safe Fraction (3D)** (`target: String`) - How far along the sweep the shape can travel WITHOUT touching anything, from 0 (blocked immediately) to 1 (path is clear). Multiply the target by it to stop just short of the wall.
- **ShapeCast Unsafe Fraction (3D)** (`target: String`) - How far along the sweep the shape is first touching something, from 0 to 1 - the contact point to the safe fraction's stopping point.
- **World Raycast Normal (2D)** (`from: String, to: String, target: String`) - The surface direction where a one-off ray hits, or a zero vector when it hits nothing.
- **World Raycast Collider (3D)** (`from: String, to: String, target: String`) - The object a one-off ray hits, or nothing when the path is clear.
- **World Raycast Normal (3D)** (`from: String, to: String, target: String`) - The surface direction where a one-off ray hits, or a zero vector when it hits nothing - what you reflect a bounce around.
- **Ray Result Collider (2D)** (`result: String`) - The object the stored cast hit, or nothing when it hit thin air.
- **Ray Result Point (2D)** (`result: String`) - Where in the world the stored cast struck - spawn the impact spark here.
- **Ray Result Normal (2D)** (`result: String`) - Which way the surface faces at the hit - reflect the velocity around it to bounce, or align a decal to it.
- **Ray Result Shape Index (2D)** (`result: String`) - Which of the hit object's collision shapes was struck, as an index - tell a headshot from a body shot.
- **Ray Result Collider (3D)** (`result: String`) - The object the stored cast hit, or nothing when it hit thin air.
- **Ray Result Point (3D)** (`result: String`) - Where in the world the stored cast struck - spawn the impact effect or bullet hole here.
- **Ray Result Normal (3D)** (`result: String`) - Which way the surface faces at the hit - reflect the velocity around it to bounce, or lay a decal flat against it.
- **Ray Result Shape Index (3D)** (`result: String`) - Which of the hit object's collision shapes was struck, as an index - tell a headshot from a body shot.
- **Ray Result Face Index (3D)** (`result: String`) - Which triangle of a concave mesh was hit, as an index (-1 for other shape types) - for reading per-face surface data like footstep materials.
- **Mouse Ray Collider (3D)** (`distance: String, target: String`) - The object under the mouse cursor, or nothing when the cursor is over empty space.
- **Mouse Ray Point (3D)** (`distance: String, target: String`) - The world point the cursor is pointing at - where to place a build ghost, a move order marker, or a decal.

### Regex (`res://addons/eventforge/registration/modules/regex_aces.gd`)
RegEx text matching (the Regex* verbs event-sheet authors expect, Godot-native).

#### Conditions
- **Text Matches Regex** (`pattern: String, text: String`) - True when the text matches the regular expression anywhere (e.g. "^[0-9]+$" tests for digits only).

#### Actions
- **Set Pattern** (`holder: String, pattern: String`) - Gives a kept pattern variable the regular expression it should match from now on.

#### Expressions
- **Regex Replace** (`pattern: String, text: String, replacement: String`) - Returns the text with EVERY match of the pattern replaced. Use $1/$2 in the replacement to reuse capture groups.
- **Regex First Match** (`pattern: String, text: String`) - Returns the first substring that matches the pattern, or an empty string when there's no match (never errors).
- **Regex Match Count** (`pattern: String, text: String`) - Returns how many times the pattern matches in the text (0 if none).
- **Regex All Matches** (`pattern: String, text: String`) - Returns an array of every substring that matches the pattern (an empty array if none).
- **Regex Capture Group** (`pattern: String, text: String, group: String`) - Returns capture group N from the first match - the text inside the Nth pair of parentheses - or empty if none.
- **Format Decimals** (`value: String, decimals: String`) - Returns a number as text with a fixed number of decimal places, e.g. 3.14159 → "3.14".
- **Match Pattern** (`holder: String, text: String`) - Returns the first match a kept pattern finds in the text, or nothing when it finds none.
- **All Matches** (`holder: String, text: String`) - Returns every match a kept pattern finds in the text, as a list.
- **Replace Matches** (`holder: String, text: String, replacement: String`) - Returns the text with every match of a kept pattern replaced.

### Removal (`res://addons/eventforge/registration/modules/removal_aces.gd`)
Destroy (taking a thing out of the world, without leaving a ghost behind)

#### Triggers
- **On Retired** - Runs the moment this object is retired - handed back to its pool, or destroyed. Both go the same way out: a pool takes a node back by removing it from the tree, so this one signal is raised exactly once whichever of the two happened. The object is still valid here, which is what makes it the place to let go of what it was holding, drop it from a list, or tell somebody else it is gone.

#### Conditions
- **Is Still Here** (`object: String`) - True while the object has not been destroyed. Ask it before touching anything a sheet held on to across frames: a node stored in a variable, or a copy a spawn row made in an earlier event. A node that wants to hear about its OWN destruction uses the On Exit Tree trigger instead, which fires as it leaves.

#### Actions
- **Queue Free Now** (`object: String`) - Destroys the object, taking it out of the game. Godot deletes it at the END of this frame, not on this line, so the rows after this one in the same event still run and the object is still there while they do. Use it for anything the game is finished with: a collected pickup, a defeated enemy, a spent effect.
- **Queue Free After Seconds** (`object: String, seconds: String`) - Destroys the object a number of seconds from now, and gets on with the event in the meantime. The wait is a scene-tree timer, so nothing about this line blocks. It is safe if something else destroys the object first: Godot drops the timer's connection along with the object, and the wait ends up firing at nothing at all.
- **Fade Out Then Queue Free** (`object: String, seconds: String`) - Fades the object's transparency to nothing over a number of seconds and then destroys it. The event WAITS here, so the rows after this one run once the fade has finished. Because that wait is a real gap in game time, the row asks whether the object is still there before destroying it, and the line that asks is written into the sheet rather than added quietly.
- **Retire** (`object: String`) - Retires the object: hands it back to the pool that made it when it came from one, and destroys it when it did not. Which of the two happens is read off the object itself, so a sheet never has to remember where a copy came from - and a game with no pools in it behaves exactly as Queue Free Now does. Like Queue Free Now, the object is still there for the rest of this event: a destroy lands at the end of the frame and a handing back lands on the next idle moment, which is what makes this row safe inside a collision handler. Safe to run twice - something already on its way out, or already back in its pool, is left alone.
- **Retire After Seconds** (`object: String, seconds: String`) - Retires the object a number of seconds from now, and gets on with the event in the meantime. The wait is a scene-tree timer, so nothing about this line blocks. Whether the object goes back to a pool or is destroyed is decided when the wait ends, which is the moment that knows. One thing to watch on a POOLED object: it is never destroyed, so a copy that goes back to its pool before the wait ends and is spawned again inside it will be retired by this timer in the middle of that second life. Use Retire on its own where a copy can be retired early.
- **Fade Out Then Retire** (`object: String, seconds: String`) - Fades the object's transparency to nothing over a number of seconds and then retires it - back to its pool, or destroyed. The event WAITS here, so the rows after this one run once the fade has finished, and because that wait is a real gap the row asks whether the object is still there before touching it. The line above the retire puts the transparency back: a pool hands a copy out again exactly as it was parked, so a copy that went back invisible would come out invisible.
- **Fade Out Then Retire (3D)** (`object: String, seconds: String`) - The same fade and retire on a 3D object. A Node3D has no modulate to walk down, so this walks its transparency up instead - 0 is solid and 1 is gone. That property belongs to what is DRAWN rather than to what moves: point Object at the MeshInstance3D (or another GeometryInstance3D), not at the body it hangs under, or the fade has nothing to walk. The line above the retire puts the transparency back, because a pool hands a copy out again exactly as it was parked.

### Rendering (`res://addons/eventforge/registration/modules/rendering_aces.gd`)
Rendering vocabulary (the RenderingServer from events).

#### Conditions
- **Is On Screen** (`node: String`) - True while the node is inside what a camera is showing. It works through the engine's own VisibleOnScreenNotifier2D, and adds one to the node the first time the row is asked if the node has none - a plain child you can see in the scene, move, resize and keep.
- **Uses Modern Renderer** - True on the Forward+ / Mobile renderers, false on Compatibility (old GPUs, web) - gate fancy effects on it.
- **Renderer Is** (`method: String`) - True when the game is running on the renderer named - Godot's own three. Forward+ is the only one that draws screen-space reflections, indirect light, global illumination and volumetric fog, so this is the question a graphics menu asks before it offers them.

#### Actions
- **Set Clear Color** (`color: Color`) - Sets the default background color of the whole game - the color you see where nothing is drawn.
- **Set Global Shader Parameter** (`name: String, value: String`) - Drives a global shader uniform (Project Settings > Shader Globals) - every material reading it updates at once, the code-free way to animate weather, day-night tint, or a world-wide effect.
- **Set MSAA (2D)** (`level: String`) - Sets multisample antialiasing for 2D rendering on the current viewport - a standard graphics-options switch.
- **Set MSAA (3D)** (`level: String`) - Sets multisample antialiasing for 3D rendering on the current viewport - a standard graphics-options switch.
- **Set Screen-Space AA** (`mode: String`) - Turns FXAA on or off for the current viewport - cheaper than MSAA, softer result.
- **Upscale With** (`method: String`) - How a 3D scene rendered smaller than the window is stretched back up. Plain is the cheapest and the softest; the sharpening upscalers cost a little more and give most of the detail back, which is why a resolution slider is worth having at all.
- **Set Temporal AA** (`enabled: bool`) - Turns temporal antialiasing on or off for the current viewport - it borrows detail from the frames before this one, which is sharper than FXAA on a still image and can shimmer while the camera moves.
- **Set 3D Resolution Scale** (`scale: float`) - Renders the 3D scene at a fraction of the window resolution and upscales - the classic performance slider.
- **Set Debug Draw Mode** (`mode: String`) - Switches the viewport to a diagnostic view - wireframe, overdraw heat, or unshaded - and back. Great on a debug hotkey.
- **Set Occlusion Culling** (`enabled: bool`) - Toggles occlusion culling on the current viewport - big scenes skip drawing what walls already hide.
- **Set Debanding** (`enabled: bool`) - Toggles debanding - removes the visible stripes in smooth dark gradients for a tiny cost.
- **Render 3D At** (`percent: float, method: String`) - Renders the 3D scene at a percentage of the window and upscales it back, choosing HOW it is upscaled. The performance slider a 3D game ships with: 70% with a sharpening upscaler often looks better than 70% plain and costs the same. 2D drawing and the interface are untouched - they stay at full resolution.
- **Smooth Edges With** (`how: String`) - The one antialiasing switch a graphics menu needs: pick a technique and every other one is turned off, so a player cannot end up paying for two at once. FXAA is cheap and slightly soft, temporal is sharper and can shimmer while the camera moves, and the sample counts are the expensive, cleanest option on a 3D scene.
- **Scale The Game** (`mode: String`) - What happens to a game drawn for one size when the window is another. Fitting the scene keeps text and interface crisp and stretches the placement; stretching the picture blows the whole rendered frame up, which is what a pixel-art game wants; free leaves everything where it was drawn and simply shows more or less of the world.
- **Fit The Shape** (`aspect: String`) - What happens when the window is a different SHAPE from the game - a widescreen monitor for a game drawn square, a phone held the other way up. Keeping the shape puts bars at the edges and never distorts anything; filling the window stretches the picture out of shape; the three showing-more answers give the extra space to the world instead.
- **Keep Pixels Sharp** (`stretch: String`) - Whether the game may only be scaled by a whole number. A pixel-art game scaled by 2.5 draws some source pixels twice and some three times, which is the shimmering, uneven look nobody can name and everybody sees; whole numbers only means bars at the edges instead. Anything that is not pixel art wants the fraction.
- **Pixel Size** (`factor: float`) - How big one drawn pixel is on the screen, on top of everything else. 2 draws the game twice the size, which is the accessibility answer for a small interface and the zoom answer for a pixel-art game on a big monitor. Whole numbers only when pixels are being kept sharp.
- **Draw In Front Of** (`other: String, target: String`) - Puts this node one step in front of another in the drawing order, whatever that other node's order happens to be. Relative on purpose: move the pair around and they keep their order, where two hand-set numbers drift apart.
- **Show Only To** (`layers: String, target: String`) - Limits which cameras draw this node: a camera only draws what its cull mask and the node's visibility layer share. The layer names are the project's own (Project Settings > Layer Names > 2D Render), which is how a minimap marker gets seen by the minimap and by nothing else.

#### Expressions
- **Draw Calls (frame)** - How many draw calls the last frame issued - the first number to watch when rendering gets slow.
- **Objects Drawn (frame)** - How many objects the last frame rendered after culling.
- **Primitives Drawn (frame)** - How many triangles/points/lines the last frame rendered.
- **Video Memory Used** - Video memory in use, in bytes (textures + buffers).
- **Global Shader Parameter** (`name: String`) - Reads a global shader uniform's current value.
- **Clear Color** - The current default background color.

### Resource (`res://addons/eventforge/registration/modules/resource_aces.gd`)
Data assets: a folder of .tres as vocabulary, independent copies, pouring

#### Triggers
- **On Data File Changed** (`path: String`) - Runs when a Watch Data File row notices that a watched file has been written. The path arrives on the row as path, so the reaction reloads exactly the file that changed even when two land in the same check. Needs a Signal row for data_file_changed(path: String) - without one the sheet still compiles, but nothing connects this event, so it never runs. The Project Doctor flags that.

#### Conditions
- **Matches Properties Of** (`target: String, names: String, other: String`) - True while the listed properties hold the same values on both objects - the cheap 'is this ghost still in sync' or 'has anything changed' check. A name neither object has reads as NOT matching, so a typo shows up instead of quietly passing, and either side being gone reads as not matching too.
- **Data Is Older Than Version** (`record: String, field: String, version: String`) - True when a loaded record was written by an older build than this one - the gate a migration sits under. A record with NO version field counts as 0, so the very first format upgrades too, and so does one whose version field is empty or is not a number at all.
- **Data Folder Is Valid** (`folder: String`) - True when every data asset in a folder loads, has an id, and has an id no sibling shares - the check to put in front of loading a mod folder or user content. Read the reasons with Data Folder Problems.

#### Actions
- **Save Data Asset** (`resource: String, path: String`) - Writes a data asset back to a file. An editor tool uses this to generate or bulk-edit content; a running game should write under user://.
- **Copy Values From** (`target: String, source: String, names: String`) - Pours a list of values off another object onto this one, in one row instead of one row per property. Names the target does not have are skipped, so a single preset can serve several kinds of node.
- **Fill Blanks From** (`target: String, base: String`) - Writes a base's values ONLY into fields this object left empty, leaving everything you did fill in alone. That is the override chain: a base item plus a rarity variant, or a shipped table plus a mod file. Empty means nothing there: no value at all, blank text, an empty list or an empty record - a 0 and a false are real values and are kept, exactly as Is Nothing and Missing Fields read them.
- **Apply Preset To Node** (`preset: String, target: String`) - Pours a data asset's fields onto the same-named properties of a node, so difficulty tiers, weapon tunings and boss phases become a data edit instead of a wall of rows.
- **Rename Field** (`record: String, from_field: String, to_field: String`) - Moves a value to its new field name, and does nothing at all when the old name is not there - so a migration is safe to run twice.
- **Stamp Data Version** (`record: String, field: String, version: String`) - Writes the current format number onto a record, so the next load knows it has already been migrated. Data Is Older Than Version reads it back, and reads it as 0 when it is missing or is not a number.
- **Watch Data File** (`path: String`) - Checks whether a data file has been written since the last check, and fires the sheet's data_file_changed(path) signal when it has - so you edit an enemy's numbers in the Inspector and the running game picks them up. Put it under Every X Seconds; the first check only takes a reading, so nothing fires just because the row started. This is a debug-build tool: it reads the file's timestamp each time it runs.
- **Reload Data Asset** (`path: String`) - Re-reads a data asset from disk into the copy every node is already holding, so the new numbers apply without restarting or re-assigning anything. It reloads DATA, not code: a changed script still needs a restart. Nothing happens when the path is not there.
- **Validate Data Folder** (`folder: String`) - Checks a folder of data assets and writes every problem it finds to the Output as one warning, saying which file and what is wrong. A clean folder says nothing at all, so it is safe to leave in a startup event.

#### Expressions
- **Resources In Folder** (`folder: String`) - Loads every data asset (.tres) in a folder as a list, so a folder of files becomes your content - items, enemies, levels, or a mod folder. A missing folder gives an empty list, and a file that fails to load is left out rather than arriving as nothing.
- **Resource In Folder** (`folder: String, name: String`) - Fetches one data asset out of a folder by its file name, or nothing at all when there is no such file - no red error.
- **Load Resource Or Default** (`path: String, fallback: String`) - Loads a file and hands back your fallback when it is missing, so a deleted or mod-supplied file never crashes the game.
- **Data Asset** (`path: String`) - Fetches one data asset by its path - the values a designer filled in the Inspector, ready to read fields off.
- **Count Of Resources In** (`folder: String`) - How many data assets a folder holds, counted without loading any of them - zero if the folder is missing.
- **Copy Resource (Independent)** (`resource: String`) - Makes a private copy of a resource, right down to the resources inside it, so writing to the copy never changes the .tres on disk or any other node holding it. Use this before a node edits its own stats.
- **Copy Resource (Share Sub-Resources)** (`resource: String`) - Makes a cheap copy whose own fields are separate but whose inner resources and lists are still SHARED with the original. Pick this only when you want that sharing - otherwise use Copy Resource (Independent).
- **Deep Copy** (`var_name: String`) - Copies the array AND every list or dictionary nested inside it, so editing the copy cannot reach back into the original. Copy Array only copies the outer level.
- **Deep Copy** (`var_name: String`) - Copies the dictionary AND every list or dictionary nested inside it, so editing the copy cannot reach back into the original. Copy Dictionary only copies the outer level.
- **Data Folder Problems** (`folder: String`) - Every structural problem in a folder of data assets, one per line, and "" when it is clean: a file that cannot be loaded, one with no usable id, and two files claiming the same id (where the second quietly wins every lookup). Show it, log it, or fail a build with it.

### Scene Lighting (`res://addons/eventforge/registration/modules/scene_lighting_aces.gd`)
the two lighting objects that are not lights.

#### Actions
- **Set Darkness** (`value: Color, target: String`) - Darkens a whole 2D layer at once - the one row that makes a level read as night. Writes `CanvasModulate.color`; the row reads the colour back as how dark it makes the layer.
- **Fade Darkness** (`target: String, value: Color, seconds: String`) - Walks the layer's darkness to a new value over time instead of jumping to it - one tween, no state to keep. Dusk, a cave mouth closing, a light going out.
- **Turn Fog On** (`target: String`) - Switches the world's fog on - the one row that turns a clear day into a misty one. Writes `Environment.fog_enabled`.
- **Turn Fog Off** (`target: String`) - Switches the world's fog off again. Writes `Environment.fog_enabled`.
- **Turn Glow On** (`target: String`) - Switches the world's glow on - what makes neon, fire and magic read as bright. Writes `Environment.glow_enabled`.
- **Turn Glow Off** (`target: String`) - Switches the world's glow off again - and gives the frames back. Writes `Environment.glow_enabled`.
- **Set Fog Thickness** (`value: String, target: String`) - Sets how thick the world's fog is. Ramp it up over time for a storm rolling in. Writes `Environment.fog_density`.
- **Set Ambient Light** (`value: String, target: String`) - Sets how much light the scene has with no light shining on it - the floor under every other light. Writes `Environment.ambient_light_energy`.
- **Fade The Glow** (`target: String, value: String, seconds: String`) - Walks the world's glow to a new strength over time - a boss room brightening, a spell fading out. One tween, no state to keep.
- **Make The Environment This Scene's Own** (`target: String`) - Gives this scene its own copy of the environment before anything changes it. Without it, every fog or glow row written at run time changes the shared `.tres` file, so the change follows the player into every other scene that loads it.

### Sequencer (`res://addons/eventforge/registration/modules/sequencer_aces.gd`)
the SEQUENCER: a grid of moments on a beat.

#### Triggers
- **On Sequence Step** - Runs every time the head crosses a cell that has something in it, and hands over the track it is on, which step it is, and the name written in the cell. The signal is one this sheet declares for itself - add a signal block saying sequence_stepped(track, step, name) and both halves are ordinary Godot - so a rhythm becomes something the game answers row by row rather than with a counter and a modulo.

#### Conditions
- **Sequence Is Playing** (`target: String`) - True while a grid is being stepped on this object - the guard before starting a second one over the top of the first.

#### Actions
- **Play Sequence** (`sequence: String, bpm: float, target: String`) - Starts stepping a grid of cells on this object: a track per thing that can fire, a step per beat subdivision, and a name in the cells that should. Every cell the head crosses is said twice - as this node's sequence_stepped signal, which On Sequence Step answers, and to the group the TRACK is named after, so a lights track reaches every light listening on it without a reference being held anywhere. With a Music autoload in the tree the grid runs on the SONG's beat and cannot drift from what the player hears; without one it counts its own from the tempo here. A tempo of 0 means the one the file was saved with.
- **Stop Sequence** (`target: String`) - Stops the grid on this object and PARKS the head: it processes nothing at all until it is played again, which is the whole of its cost at rest. Where it stopped is kept, so Jump To Sequence Step still means something afterwards.
- **Set Sequence Tempo** (`bpm: float, target: String`) - Changes the tempo the head counts at without restarting the grid - the row a difficulty ramp or a boss phase uses. Ignored while a song is playing, because the song is the clock then.
- **Jump To Sequence Step** (`step: int, target: String`) - Moves the head to a step. The step named is the NEXT one to be said out loud, so jumping to 0 starts the pattern again from its beginning - the fill, the drop, the second half of the bar.

#### Expressions
- **Current Sequence Step** (`target: String`) - Which step the head last said out loud, counted from 0, and -1 before it has said any. What a grid drawn on the HUD reads to know which column to light.

### Skeleton (`res://addons/eventforge/registration/modules/skeleton_aces.gd`)
bones: pointing one at something, asking where one is, and holding one in a

#### Actions
- **Point Bone At** (`bone: String, node: Node, seconds: String, weight: String, target: String`) - Aims one bone at a node and keeps aiming - the head that follows the target you locked, the turret that tracks the player. It sets up the engine's own look-at modifier, which then does the aiming every frame, easing in over the time you give it. The modifier node has to be under the skeleton already; this row is the sheet's hand on its dials.
- **Point Bone At** (`node: Node, seconds: String, weight: String, target: String`) - Turns this bone toward a node, a frame's worth at a time - the head that follows the player, the arm that tracks the cursor. Asked every tick it eases over the seconds you give it; the weight is how much of the way it is allowed to get.
- **Set Bone Pose Override** (`bone: String, pose: Transform3D, amount: String, target: String`) - Holds one bone in a pose of your own over whatever the animation is playing - the spine that twists on a hit, the head that stays level on a slope. The amount is how much of your pose wins: 1 for all of it, 0 to give the bone back to the animation.
- **Set Bone Pose Override** (`bone: String, pose: Transform2D, amount: String, target: String`) - Holds one bone in a pose of your own over whatever the animation is playing - the arm that stays out while the walk keeps walking. The amount is how much of your pose wins: 1 for all of it, 0 to give the bone back to the animation.

#### Expressions
- **Bone Position** (`bone: String, target: String`) - Where one bone is in the world right now - the hand a weapon hangs off, the head a name tag floats over. The skeleton answers in its own space, so this reads it back out into the world's; a raw bone pose put straight onto a node lands in the wrong place.
- **Bone Position** (`target: String`) - Where this bone is in the world right now - the hand a shell drops from, the head a name tag floats over.

### Space Words (`res://addons/eventforge/registration/modules/space_words_aces.gd`)
every move says WHOSE SPACE it means, and the three turns.

#### Actions
- **Move Forward** (`speed: String, delta_t: String, target: String`) - Moves a 2D node the way it is FACING, whatever way that happens to be - a ship under thrust, a bullet down its own barrel, a car along its bonnet. Turning the node turns the direction with it, which is what tells this apart from moving the world's way.
- **Move (the world's way)** (`direction: String, speed: String, delta_t: String, target: String`) - Moves a 2D node the way the SCREEN means, however the node is turned - drifting clouds, falling snow, a platform on rails. Rotating the node changes nothing about where it goes, which is what tells this apart from moving along its own facing.
- **Turn Around** (`centre: String, degrees_per_second: String, delta_t: String`) - Carries a 2D node round a point at a steady rate, keeping its distance - a moon round a planet, a door on its hinge, a satellite dish sweeping. The orbit everybody writes with sine and cosine, said as what it is. The node's own angle is not touched: turn it as well if it should face the way it travels.
- **Face** (`target: String, degrees_per_second: String, delta_t: String`) - Turns a 2D node toward a place at a top speed instead of snapping to it - the turret leading its target, the enemy that has to swing round before it can charge. It never overshoots, and it stops when it is looking the right way.
- **Swing** (`degrees: String, seconds: String, target: String`) - Swings a 2D node round by an amount over a time and leaves it there - a door opening, a lever thrown, a drawbridge. It turns about the node's OWN origin, so where that origin sits is the hinge: move it to the door's edge in the editor and the door swings on its edge.

### Spatial (`res://addons/eventforge/registration/modules/spatial_aces.gd`)
Spatial vocabulary (screen/world, random geometry, surfaces, grids, falloff).

#### Conditions
- **Is Point On Screen** (`world_point: Vector2, margin: float`) - True while a world point is inside the visible view - the honest gate for spawning, culling, showing an off-screen arrow, or holding a tutorial callout until its subject is actually visible.
- **Is Behind Camera (3D)** (`world_point: Vector3`) - True when a 3D point sits behind the camera plane, where its projected screen position is a mirrored lie. The guard every 3D waypoint marker needs before it draws. With no camera in the scene it reads true, so nothing is drawn into a view that does not exist.
- **Is Cell In Bounds** (`cell: Vector2i, size: Vector2i`) - True while a cell is on the board - the guard before every placement, every move and every array lookup keyed by cell. Counting starts at 0,0 in the top-left, so a 20 by 12 board's last cell is 19,11.
- **For Each Cell In Radius** (`center: Vector2i, radius: int, shape: String`) - Runs this event's actions once per cell within a step radius of a centre cell - range previews, blast footprints, fog reveal, area-of-effect highlights. Read the current one as `cell`.
- **For Each Cell In Rectangle** (`top_left: Vector2i, size: Vector2i`) - Runs this event's actions once per cell of a rectangular block, row by row - filling a room, clearing a board, drawing an inventory grid, checking every tile a building would cover. Read the current one as `cell`. An empty or negative size runs nothing.
- **Is Within Cone Of** (`origin: Vector2, facing_degrees: float, point: Vector2, fov_degrees: float, range_px: float`) - True while a point sits inside a facing wedge - guard vision, spotlight checks, melee arcs, directional blasts. The cheap test to put in front of an expensive raycast: if it is not in the cone, there is nothing to trace.
- **Is Within Angle Of Facing** (`forward: String, direction: String, angle: String`) - Asks whether something is inside the cone this object is looking down - a vision cone, a backstab check, an aim assist.
- **Is Behind** (`point: String, target: String`) - Asks whether a place is behind this object - the backstab half of a facing test.
- **Is In Front Of** (`point: String, target: String`) - Asks whether a place is in front of this object, whichever way it happens to be turned.
- **Is To The Right Of** (`point: String, target: String`) - Asks whether a place is off this object's right side - which way to lean, dodge or steer.
- **Is To The Left Of** (`point: String, target: String`) - Asks whether a place is off this object's left side - the twin of Is To The Right Of.

#### Actions
- **Wrap Inside The View (3D)** - The Asteroids rule in 3D: leave the right of the view and come back on the left, off the top and back at the bottom, at the same distance from the camera. The missing twin of the 2D Wrap Inside The Screen, for a wrap-around arena or an endless shoal. Does nothing while there is no 3D camera.
- **Face Along Velocity** (`velocity: Vector2`) - Turns this node to point the way it is travelling, and leaves it alone while it is standing still so a stopped thing never snaps back to facing right. Arrows, fish, cars, thrown knives, a camera that leads the motion.
- **Look At (safe up)** (`target: Vector3`) - Turns a 3D node to face a point WITHOUT the crash the plain Look At has: when the target is directly overhead or underfoot, the usual up vector points the same way as the look direction and Godot cannot build a rotation from that. This one swaps the up vector at the last moment, and does nothing at all when the target is where the node already is.
- **Look At (flat)** (`target: Vector3`) - Turns a 3D node to face a point but only around the up axis, so a character looks at the player without tipping over to stare at their feet. The rotation every humanoid, turret base and standing NPC actually wants.
- **Apply Radial Impulse** (`center: Vector2, strength: float, radius: float`) - Throws this physics body away from a blast, weaker the further it was - barrels, crates, ragdolls and debris flung by an explosion. One row on the body; the blast only has to say where it happened.
- **Push Group Away From** (`group: String, center: Vector2, radius: float, strength: float`) - Shoves every member of a group away from a point, hardest at the centre and not at all past the radius - the mirror of Pull Group Toward. A shockwave clearing a crowd, a repulsor field, a dash that parts the enemies it passes through.
- **Move In Direction** (`direction: String, speed: String, delta_t: String, target: String`) - Moves a 3D node along one of its own directions - forward, back, right, left, up or down - at a speed a second. The step is added to its place in the level, so it moves in world space.
- **Rotate Clockwise** (`degrees_per_second: String, delta_t: String, target: String`) - Turns a 3D node about its up axis - the yaw a character or a turret turns with.
- **Rotate Up Or Down** (`degrees_per_second: String, delta_t: String, target: String`) - Tilts a 3D node's nose up or down - the pitch a plane or a camera arm moves with.
- **Roll** (`degrees_per_second: String, delta_t: String, target: String`) - Rolls a 3D node about the way it faces - the bank a plane or a ship leans with.
- **Rotate Toward Facing** (`facing: String, rate: String, delta_t: String`) - Turns a 3D node smoothly toward a facing instead of snapping to it - the way a turret leads its target.
- **Set Position To Another Object** (`other: String`) - Puts a 3D node exactly where another one is in the level - how a spawn point, a socket or a respawn marker is used.
- **Place On The Ground** (`reach: String`) - Drops a 3D node straight down onto whatever is under it - the snap-to-floor every spawn, item drop and building placement ends with. Leaves it where it is when nothing is within reach.
- **Align To The Ground's Slope** (`normal: String`) - Tilts a 3D node so its up points the way the ground does - the line that makes a dropped crate sit flat on a hill.
- **Create Evenly Around A Circle** (`count: String, scene: String, centre: String, radius: String`) - Places a number of copies evenly around a circle - the bullet-hell ring, the radial menu, the circle of pillars.
- **Store As Angle And Distance** (`from: String, to: String, angle_name: String, distance_name: String`) - Reads a place back the other way - as the angle from one point to another and how far apart they are, both named in one drop.

#### Expressions
- **World Point To Screen** (`world_point: Vector2`) - Where a world point sits on screen right now, camera zoom and scroll included - pin a nameplate, a health bar or a damage number to something that moves. The answer is in screen pixels: a control on a CanvasLayer that is moved, scaled or follows the view wants World Point For UI, and Keep Above (HUD Kit) keeps one above an object for you.
- **Screen Point To World** (`screen_point: Vector2`) - The world position under a screen pixel - click-to-place, a gamepad cursor, a HUD marker dragged onto the map. The exact opposite of World Point To Screen, so the two round-trip.
- **Project To Screen (3D)** (`world_point: Vector3`) - Where a 3D world point lands on screen - nameplates over 3D characters, damage numbers, objective pins drawn on a CanvasLayer. Reads as 0,0 while there is no active 3D camera, so it never faults during a scene change. The answer is in screen pixels: a control on a moved or scaled CanvasLayer wants World Point For UI (3D). Check Is Behind Camera (3D) first: a point behind you still projects to a number.
- **Screen Point To World (3D)** (`screen_point: Vector2, distance: float`) - The place in the 3D world under a screen pixel, a chosen distance in front of the camera - drag something in mid air, or start an effect under a HUD icon. No collision is needed. Reads as 0,0,0 while there is no active 3D camera.
- **World Point For UI** (`world_point: Vector2, target: String`) - Where to put a control so it sits over a world point on screen, even when its CanvasLayer is moved, scaled, rotated or follows the view. Give the answer to Set Control World Position or tween global_position to it - a health bar flying to an enemy, coins flying out of a chest. On a CanvasLayer that follows the view, leave Follow Viewport Scale at 1.
- **World Point For UI (3D)** (`world_point: Vector3, target: String`) - Where to put a control so it sits over a 3D point on screen, even when its CanvasLayer is moved or scaled. Give the answer to Set Control World Position. Reads as 0,0 while there is no active 3D camera. Check Is Behind Camera (3D) first: a point behind you still projects to a number. On a CanvasLayer that follows the view, leave Follow Viewport Scale at 1.
- **World Point Under UI** (`target: String`) - The 2D world position under the middle of a control on screen - drop an item where its icon was dragged, or spawn coins that leave from a HUD button. The way back from World Point For UI. On a CanvasLayer that follows the view, leave Follow Viewport Scale at 1.
- **Screen Edge Position For** (`world_point: Vector2, margin: float`) - A screen position that follows a target while it is visible and sticks to the edge of the view once it is not - the off-screen objective arrow, the radar blip, the "your teammate is over there" chevron. Pair it with Marker Angle Toward for the rotation.
- **Marker Angle Toward** (`world_point: Vector2`) - The rotation in degrees an on-screen arrow needs so it points from the middle of the view at a world thing - the other half of the off-screen marker, and it stays right while the camera zooms or rotates.
- **Visible World Rect** - The rectangle of the world the camera can currently see, in world coordinates - spawn just outside it, cull outside it, clamp a node inside it, or size a minimap to it. Follows the camera's zoom and position with nothing to keep in sync.
- **Random Point In Circle** (`center: Vector2, radius: float`) - An evenly spread random point inside a circle - the sqrt weighting is done for you, so scatter does not bunch up in the middle the way the obvious version does.
- **Random Point On Circle** (`center: Vector2, radius: float`) - A random point exactly ON the rim of a circle, never inside it - a spawn ring around the player, orbiting decor, a radial menu slot, the starting point of a homing shot.
- **Random Point In Ring** (`center: Vector2, inner_radius: float, outer_radius: float`) - A random point in the doughnut between two radii - the off-screen spawner that never drops an enemy in the player's lap, and never so far away it never arrives. Evenly spread across the whole band, not crowded against the inner edge.
- **Random Point In Rectangle** (`top_left: Vector2, size: Vector2`) - A random point inside an axis-aligned rectangle - loot scatter across a room, prop placement, confetti over a banner, a patrol target inside a zone. Feed it Visible World Rect's position and size to scatter across whatever the camera can see.
- **Random Point In Cone** (`center: Vector2, facing_degrees: float, spread_degrees: float, radius: float`) - A random point inside a wedge - shotgun spread, cone attacks, directional scatter, a spray of sparks away from a wall. Facing and spread are in degrees, so the row reads the way you think about it.
- **Random Point Around** (`node: String, min_radius: float, max_radius: float`) - Random scatter around a node that is already in the scene - blood splats around a hit, footprints around a stomp, sparkles around a pickup, a wander target around home. Pick the node instead of typing its position, and the scatter follows it as it moves.
- **Random Direction (2D)** - A random unit direction in 2D - multiply it by a speed for a random shove, by a distance for a random offset. Always exactly one unit long, so the strength stays where you set it.
- **Random Direction (3D)** - A random unit direction in 3D, evenly spread over the whole sphere. The naive three-random-numbers version crowds the corners of a cube; this one does not, so debris and shrapnel fly out honestly.
- **Random Point In Sphere** (`center: Vector3, radius: float`) - An evenly spread random point inside a 3D sphere - spawn clouds, debris fields, flocking targets. The cube-root weighting keeps the middle from filling up first.
- **Random Point In Box** (`center: Vector3, size: Vector3`) - A random point inside an axis-aligned 3D box - scatter trees over a chunk, spawn enemies in a room volume, place ambient audio emitters. Size is the FULL box, measured around the centre.
- **Random Point On Screen Edge** - A random WORLD position on the border of what the camera can see - the wave spawner that comes in from a random side, ambient wildlife entering the frame, a meteor starting its run. Grow it with Visible World Rect if you want them to appear from just outside.
- **Jitter** (`value: String, amount: String`) - Nudges a value by a random amount up to the size you give - pitch variation on a sound, a pixel or two of scatter on a decal, a shade of variation on a tint. Works on numbers, vectors and colors as long as the amount is the same kind of value.
- **Bounce Off Surface** (`velocity: Vector2, normal: Vector2, bounciness: float`) - The velocity a moving thing has AFTER hitting a surface - feed it the normal any hit trigger or raycast hands you. Ricochets, pinball, breakout, deflect shields.
- **Slide Along Surface** (`velocity: Vector2, normal: Vector2`) - The velocity left over once the part pushing INTO a surface is removed - a wall slide that keeps you moving along the wall instead of sticking to it, slope movement, a dash that grazes a corner rather than stopping dead.
- **Angle Reflected** (`degrees: float, normal: Vector2`) - The heading in degrees a thing travels on after bouncing off a surface - the answer to feed straight back into Set Angle Of Motion when a bullet should ricochet instead of dying.
- **Push Out Of Surface** (`point: Vector2, normal: Vector2, distance: float`) - A position just clear of a surface instead of exactly on it - park a ricocheting bullet, a decal or a spawned effect here. Landing exactly on a surface is how a thing ends up stuck inside it on the next frame, because a ray that starts inside a shape does not report it.
- **Aim At Moving Target** (`shooter_position: Vector2, target_position: Vector2, target_velocity: Vector2, projectile_speed: float`) - Where to aim so a shot MEETS a moving target instead of trailing it - the interception point every turret and archer needs. When the target is faster than the shot no lead exists, and it falls back to the target's current spot rather than pointing somewhere absurd.
- **Launch Angle For Arc** (`distance: float, height: float, speed: float, gravity: float`) - The angle in degrees to fire something so it ARCS onto a target - grenades, mortars, catapults, a coin tossed into a counter. Picks the flatter of the two possible arcs, and reads as 45 degrees when the shot cannot reach at all, so a row never produces a number that is not a number.
- **Time To Reach** (`from_position: Vector2, to_position: Vector2, speed: float`) - How many seconds something moving at a steady speed needs to cover a distance - time a warning before the missile lands, size a tween to match a walk, decide whether the interceptor can get there first.
- **Cell Of Point** (`point: Vector2, cell_size: float`) - Which grid cell a world position falls in - no TileMapLayer needed, so build grids, inventory slots and chunk keys all speak the same language. Negative positions land in negative cells, which is what a grid that extends left and up actually wants.
- **Center Of Cell** (`cell: Vector2i, cell_size: float`) - The world position at the middle of a grid cell - where the placement ghost sits, where the tower is built, where the piece lands. The exact partner of Cell Of Point, so the pair round-trips.
- **Snap Point To Grid** (`point: Vector2, cell_size: float`) - The nearest grid intersection to a loose position - a dragged card falling into its slot, a level editor brush, a UI element clicking onto a column. Rounds to the nearest, so a thing dropped just past halfway moves forward rather than back.
- **Snap Point To Grid (3D)** (`point: Vector3, cell_size: float`) - The nearest point on a 3D grid - voxel placement, modular level pieces clicking together, a build cursor that lines up with the floor tiles.
- **Cell Distance** (`from_cell: Vector2i, to_cell: Vector2i, metric: String`) - How far apart two grid cells are, with the same geometry dropdown the rest of the plugin uses: straight line, horizontal or vertical only, grid steps (Manhattan) or king moves (Chebyshev). One expression that fits a roguelike, a strategy game and a puzzle board alike.
- **Neighbours Of Cell** (`cell: Vector2i, shape: String`) - The cells touching a cell, as a list - flood fill, path search, "is anything next to me", spreading fire, match-three clearing. Choose four sides, eight including diagonals, or the six neighbours of an axial hex board.
- **Cells In Line** (`from_cell: Vector2i, to_cell: Vector2i`) - Every cell a straight line passes through, in order from one cell to the other - a laser beam's path, tile-based line of sight, a corridor carved between two rooms, a ruler for a ranged attack. Both ends are included.
- **Cells In Radius** (`center: Vector2i, radius: int, shape: String`) - Every cell within a step radius of a centre cell, as a list - a blast footprint, a range preview, a fog reveal, the tiles a tower covers. Choose the diamond (counting grid steps) or the square (counting king moves).
- **Cells In Rectangle** (`top_left: Vector2i, size: Vector2i`) - Every cell in a rectangular block, row by row - stamping a room, laying out an inventory grid, placing a multi-cell building, clearing a region of fog. An empty or negative size walks nothing rather than looping backwards.
- **Falloff At Distance** (`center: Vector2, point: Vector2, radius: float, shape: String`) - How strong an effect is at a distance, from 1 at the centre to 0 at the edge - the one number that makes an explosion, a sound, a magnet or a screen shake care how close it was. Anything past the radius reads as 0, so it is safe to multiply straight into damage. For a hand-drawn profile, feed this number into Sample Curve.
- **Strength Toward** (`node: String, radius: float`) - Falloff between THIS node and another one, without spelling out either position - guard suspicion that builds faster the closer you are, a magnet that pulls harder up close, a sound that ducks as you approach. Reads 0 once the other node is out of range.
- **Facing Along** (`direction: String`) - The facing that looks along a direction - what Rotate Toward Facing turns toward.
- **Point At Angle** (`angle: String, distance: String`) - The point an angle and a distance name. Add it to a centre for a place on a circle; grow the distance every tick and it draws a spiral.

### Spawn (`res://addons/eventforge/registration/modules/spawn_aces.gd`)
Spawn (the spawn sentence, the name it leaves behind, and where it lands)

#### Triggers
- **On Spawn Skipped** - Runs when an Instantiate In A Free Spot row found nowhere to put the copy, and hands over the scene it could not place. The signal is one this sheet declares for itself - add a signal block saying spawn_skipped(scene) and both halves are ordinary Godot - so a full arena becomes something the game can answer: stop the wave, say the room is packed, or make more room.

#### Actions
- **Instantiate** (`scene: String, name: String, at: String, parent: String`) - Makes one copy of a scene, adds it under a parent and puts it where you say. The copy gets the name you choose, and every following row in this event can say that name - it is a real variable in the emitted code, not a lookup. Leave At as global_position to spawn where this node is. Under starts as the running scene; set it to self to keep the copy under this node.
- **Instantiate Safely** (`scene: String, name: String, at: String, parent: String`) - Deprecated. The same spawn, added on the next idle moment instead of right now. Use it inside a collision or body handler: a 2D physics body or area added there makes Godot print an error while the physics server is busy (the node is still added and works), and this row waits for it to finish so nothing is printed. The place is set before the copy is added, so it is a place relative to the parent rather than a place in the level; use SpawnNewCopyDeferredWorld, which lands the copy where the At field says.
- **Make A Copy** (`scene: String, name: String`) - Makes one copy of a scene and gives it a name, without adding it to the scene tree yet. Following rows in this event can say the name to set the copy up, and an Add Child row puts it in the world when it is ready.
- **Instantiate (3D)** (`scene: String, name: String, at: String, parent: String`) - Makes one copy of a scene, adds it under a parent and puts it where you say, in three dimensions. The copy gets the name you choose, and every following row in this event can say that name - it is a real variable in the emitted code, not a lookup. Leave At as global_position to spawn where this node is. Under starts as the running scene; set it to self to keep the copy under this node.
- **Instantiate Safely (3D)** (`scene: String, name: String, at: String, parent: String`) - Deprecated. The same 3D spawn, added on the next idle moment instead of right now. Use it inside a collision or body handler: a 2D physics body or area added there makes Godot print an error while the physics server is busy (the node is still added and works), and this row waits for it to finish so nothing is printed. The place is set before the copy is added, so it is a place relative to the parent rather than a place in the level; use SpawnNewCopyDeferredWorld3D, which lands the copy where the At field says.
- **Instantiate In A Formation** (`scene: String, name: String, formation: String, count: String, around: String, inside: String, size: String, to: String, start: String, sweep: String, across: String, crowd: String, parent: String, when: String`) - Spawns several copies at once and puts each one somewhere in a shape you pick - a ring, an arc, a line, a grid, or scattered inside a collision shape. Every copy joins the crowd you name, so the row underneath can address the whole formation with For Each In Group. The fields a shape does not use are left out of the code it writes: a ring reads Around and Size, an arc adds Start Angle and Sweep, a line reads Around and To, a grid reads Around, Size and Across, and scattering reads Inside.
- **Instantiate, Facing And Moving** (`scene: String, name: String, at: String, facing: String, toward: String, angle: String, speed: String, carry: bool, moves: String, parent: String`) - Spawns one copy the way Instantiate does, then turns it to face something and gives it a speed along that facing - a bullet leaving a barrel, a spark thrown off a wheel, an enemy charging in. Where the speed is written depends on what the scene is: velocity for a character body, linear_velocity for a rigid body, or the Bullet behaviour's own speed for a scene wearing it. The dialog reads the scene file and says which one it found.
- **Instantiate In A Formation (3D)** (`scene: String, name: String, formation: String, count: String, around: String, inside: String, size: String, to: String, start: String, sweep: String, across: String, crowd: String, parent: String, when: String`) - Spawns several copies at once and puts each one somewhere in a shape you pick, in three dimensions - a ring, an arc, a line, a grid on the ground, or scattered inside a box. Every copy joins the crowd you name, so the row underneath can address the whole formation with For Each In Group. The ring, the arc and the grid all lie on the ground plane, level with the point you spawn around, and scattering reads Inside rather than Around.
- **Instantiate, Facing And Moving (3D)** (`scene: String, name: String, at: String, facing: String, toward: String, angle: String, speed: String, carry: bool, moves: String, parent: String`) - Spawns one copy the way Instantiate (3D) does, then turns it to face something and gives it a speed along that facing. Forward in three dimensions is the copy's own -Z, which is what Godot means by forward everywhere else, so Toward A Node is a plain look_at. Where the speed is written depends on what the scene is: velocity for a character body, linear_velocity for a rigid body, or the Bullet behaviour's own speed for a scene wearing it.
- **Instantiate Myself** (`name: String, at: String, parent: String`) - Makes one more copy of the scene THIS node came from, and puts it where you say. Nothing has to name the scene: the node knows which file it was built from, so a scene renamed or moved keeps working. The copy is added on the next idle moment, which is what makes the row safe inside the collision handler a splitting boss usually lives in, and its place is written straight after it joins the tree - so At is a place in the world whatever the copy ends up under. A node that was built in code rather than from a scene file has no file to copy, and the Doctor says so on the row.
- **Instantiate Myself (3D)** (`name: String, at: String, parent: String`) - The same row on a 3D node: one more copy of the scene this node came from, added on the next idle moment, and put where you say once it is in the tree. The lines it writes are the lines its 2D twin writes, because scene_file_path and global_position are the node's own words in both dimensions - the twin exists so the picker offers the row on a 3D host at all.
- **Instantiate In A Free Spot** (`scene: String, name: String, inside: String, clear_of: String, gap: String, tries: String, parent: String`) - Spawns one copy somewhere inside a shape you drew that nothing is already standing in - and spawns NOTHING when there is nowhere left, rather than stacking copies on top of each other. The spot is a place in the world and the copy is put there once it has joined the tree, so it lands inside the shape whatever it was added under. When it finds no room it raises this node's spawn_skipped signal with the scene it could not place, which On Spawn Skipped listens to: add a signal block saying spawn_skipped(scene) and the row underneath can end the wave, play a full-up sound, or make more room. The copy is added on the next idle moment, so the row is safe inside a collision handler.
- **Instantiate In A Free Spot (3D)** (`scene: String, name: String, inside: String, clear_of: String, gap: String, tries: String, parent: String`) - The same row in three dimensions, with the gap measured in metres: one copy somewhere inside a box or a sphere you drew that nothing is already standing in, and nothing at all when there is nowhere left. A skipped spawn raises this node's spawn_skipped signal with the scene it could not place.

#### Expressions
- **Place Of** (`node: String`) - Gives a node's own place in the world. Drop a Marker2D where things should appear and this reads it, so moving the marker moves the spawn without touching the sheet.
- **Random Place Along Path** (`path: String`) - Gives a random point somewhere along a Path2D's curve. The point is picked by distance travelled rather than by curve segment, so a long straight stretch is exactly as likely as a tight corner. A curve is drawn in the path's own space, so the point is handed back through to_global and comes out where the curve really is, even under a rotated or scaled parent.
- **Random Place Inside Shape** (`shape: String`) - Gives a random point inside a collision shape - the Area2D you drew around a spawn zone. Rectangles and circles are measured directly and scattered evenly in one step, with no rejection sampling and no retries; every other shape gives its own centre instead of a guess. The measurement is in the shape's own space and is handed back through to_global, so a rotated or scaled shape scatters inside the box you drew rather than inside an upright one of the same size.
- **Random Place Off Screen Edge** (`margin: String`) - Gives a random point just outside one of the four screen edges, in world coordinates - where a wave arrives from. The edge is picked fresh each time the line runs, and the margin keeps the copy out of sight until it moves in.
- **Place Of (3D)** (`node: String`) - Gives a node's own place in the world, as a Vector3. Drop a Marker3D where things should appear and this reads it, so moving the marker moves the spawn without touching the sheet. It writes the same line its 2D twin writes, because global_position is the node's own word in both dimensions - this row exists so the 3D page offers it, and the reading of that line stays the 2D row's.
- **Random Place Inside Box** (`box: String`) - Gives a random point inside a box - the Area3D you drew around a spawn zone, or a CSG box you blocked the space out with. The box is measured directly and scattered through evenly in one step, with no rejection sampling and no retries. The measurement is in the box's own space and is handed back through to_global, so a rotated or scaled box scatters inside the box you drew rather than inside an upright one of the same size.
- **Random Place Inside Sphere** (`ball: String`) - Gives a random point inside a sphere, spread evenly through it rather than bunched in the middle: the radius is pulled back by the cube root of the roll, which is what an even scatter through a volume needs - the same correction the 2D disc makes with a square root, one dimension up. The point is measured in the sphere's own space and handed back through to_global.
- **Random Place Around (3D)** (`node: String, radius: String`) - Gives a random point on a ring around a node, at the height that node is standing at - an enemy arriving from any direction, a pickup dropped nearby. The ring lies on the ground plane, so the point is level with the node rather than above or below it; add to its Y yourself when you want it dropped in from above.
- **Free Spot In** (`inside: String, scene: String, clear_of: String, gap: String, tries: String`) - Gives a point inside a shape you drew that nothing in the named groups is standing in and no other copy of the same scene is within the gap of - where to put the next crate, the next mine, the next enemy in a room that is filling up. Clear is asked as a real physics test, with the spawned scene's OWN collision shape put at the point, so a wall is a wall whatever drew it; a group whose members carry no shape at all is answered by distance instead. A full arena answers NOTHING, and Instantiate In A Free Spot is the row that knows what to do about that.
- **Free Spot In (3D)** (`inside: String, scene: String, clear_of: String, gap: String, tries: String`) - The same question in three dimensions, with the gap measured in metres: a point inside a box or a sphere you drew that nothing in the named groups is standing in and no other copy of the same scene is within the gap of. A full space answers nothing.

### System (`res://addons/eventforge/registration/modules/system_aces.gd`)
System (event-sheet System parity)

#### Triggers
- **On Scene Spawned** (`spawn_name: String, node: Node`) - Runs when an Instantiate Scene As row spawns something. The name and the new node arrive on the row as spawn_name and node, so a reaction can configure or announce the node without asking what was spawned last - correct even when one loop spawns six things in a frame. Needs a Signal row for scene_spawned(spawn_name: String, node: Node) - without one the sheet still compiles, but nothing connects this event, so it never runs. The Project Doctor flags that.
- **On Failure Of** (`verb_id: String, reason: String`) - Runs when an action reports that it refused. The action's name and the reason arrive on the row as verb_id and reason, so recovery lives in its own event - add a condition under it to handle one action only. Needs a Declare Signal row for verb_failed(verb_id: String, reason: String) - without one the sheet still compiles, but nothing connects this event, so it never runs. The Project Doctor flags that.
- **On Success Of** (`verb_id: String`) - Runs when an action reports that it finished. The action's name arrives on the row as verb_id. Needs a Declare Signal row for verb_succeeded(verb_id: String) - without one the sheet still compiles, but nothing connects this event, so it never runs. The Project Doctor flags that.

#### Conditions
- **Is Within Angle** (`angle: String, within: String, target: String`) - True when two angles are close, taking wrap-around into account (350 is within 20 of 10).
- **Is Clockwise From** (`angle: String, from: String`) - True when the shortest turn from the reference angle to this one is clockwise (in 2D screen space, where +Y points down).
- **Value Is A Number** (`value: String`) - True when the value holds a number - guard untyped variables and loaded JSON before math.
- **Value Is Text** (`value: String`) - True when the value holds text - guard untyped variables and loaded JSON before string work.
- **Is NaN** (`value: String`) - True when a calculation broke and produced not-a-number (like dividing zero by zero).
- **Is Fullscreen** - True while the game window is in fullscreen mode - pair with Set Fullscreen Mode for a toggle.
- **Platform Has Feature** (`feature: String`) - True when the current platform supports the given feature tag - mobile, web, editor, debug/release, a specific OS, or any custom tag your export preset defines.
- **Every X Seconds** (`seconds: String`) - True once each time the chosen number of seconds passes, for repeating timers.
- **Every X To Y Seconds** (`min_seconds: String, max_seconds: String`) - True once each time a random wait between the two lengths passes - spawner and idle-chatter cadence that never looks metronomic. Needs a per-frame trigger, like Every X Seconds; each firing re-rolls the next wait.
- **Trigger Once** - True only on the first tick each time the event's other conditions become true, and again after they have gone false. Works in any condition slot.
- **Has Changed** (`value: String`) - True on any tick where the watched value differs from the tick before (needs a per-frame trigger).
- **Cooldown Is Ready** (`name: String`) - True when the named cooldown has finished. A cooldown that was never started counts as ready, so the first use is always allowed.
- **Press Is Buffered** (`name: String`) - True while a recently buffered press is still valid - the player pressed jump just before landing, and it should still fire.
- **Was Recently True** (`value: String, window: String`) - True while the watched condition is true, and for a moment after it stops. This is coyote time: "is_on_floor() was true within 0.1s" lets a player jump just after walking off a ledge. Needs a per-frame trigger so the moment gets stamped.
- **On Group Emptied** (`group: String`) - True on the single tick a watched group's last member leaves or dies - the wave director's trigger, without counting nodes by hand. A group that is already empty at startup never fires it. Needs a per-frame trigger.
- **On Group Gains First Member** (`group: String`) - True on the single tick a watched group goes from empty to holding something - the wave STARTED, the first pickup spawned, combat just began. Needs a per-frame trigger.
- **Once At A Time** - Skips the event while a previous run is still going. A run that awaits (Wait, Wait For Signal) counts as still going until it finishes - so a per-frame event with a Wait runs one copy at a time instead of stacking a new one every frame.
- **Compare Values** (`a: String, op: String, b: String`) - True when two values match your chosen comparison, like equal, greater or less than.
- **Is Between Values** (`value: String, min: String, max: String`) - True when a value falls within a low and high range, bounds included.
- **Is Between Angles** (`angle: String, low: String, high: String`) - True when an angle falls inside a window of directions - a firing arc, a sight cone, a slope band. The angle is wrapped into one turn first, so 370 counts as 10.
- **Is About** (`a: String, b: String`) - True when two decimal numbers are near enough to count as the same. Any arithmetic leaves a tiny remainder, so this is the comparison you want wherever == would be a coin flip.
- **Seconds Have Passed Since** (`seconds: String, since: String`) - True once a stretch of time has gone by since a moment you stamped with Now - the cooldown every shooting, dashing or spawning row needs, without a timer node.
- **Chance** (`percent: String`) - True for the given share of the times it is asked - a 30% chance is true roughly three times in ten. The roll is fresh every time the row runs.
- **Is Outside Screen** (`point: String`) - Deprecated. True when a point has left the visible scene on any side - the bullet-culling and stray-enemy question, in one row instead of four edge comparisons.
- **Is On-Screen** (`point: String, target: String`) - Deprecated. True while a point is inside the visible scene - the guard that keeps off-screen things from doing expensive work.
- **Is Inside Area** (`area: String, point: String`) - True when a point falls inside a rectangle - a zone, a safe area, a spawn band - without needing an Area2D node in the scene.
- **Expression Is True** (`expr: String`) - True when your custom GDScript expression evaluates to true; an escape hatch for advanced checks.
- **Is Group Active** (`group: String`) - True when the named runtime group is currently switched on.
- **Only Once Ever** (`key: String`) - True exactly once, ever - even across closing the game. Show a tutorial hint the first time and never again; Forget First Time resets it for testing (takes effect next run). This one is per COMPUTER, in a file beside the game; First Time In This Save asks the same question of the SAVE SLOT, so a second save sees it again.
- **First Time In This Save** (`key: String`) - True the FIRST time this save slot reaches this name, and never again for that save - the first kill of a kind, the first visit to a room, a tutorial a new game should show again. The memory lives in the SAVE SLOT when the Save System pack is in the tree, so each save answers for itself and Start New Run clears it; without that pack it falls back to the same user://remembered.cfg the per-machine rows use, which means one answer for the whole computer. Has Seen asks the same question without using it up.
- **Has Seen** (`key: String`) - Whether this save has already met that name - the question First Time In This Save answers by USING it up, asked without using it up. Show the codex page, grey out the entry, skip the intro. The memory lives in the SAVE SLOT when the Save System pack is in the tree, so each save answers for itself and Start New Run clears it; without that pack it falls back to the same user://remembered.cfg the per-machine rows use, which means one answer for the whole computer.
- **Instantiated Node Is Alive** (`spawn_name: String`) - True while the node spawned under this name still exists - the guard to put in front of any row that talks to a named spawn, and the honest way to ask 'is the boss still up?'.
- **At Most Every** (`seconds: String`) - Lets this event run at most once every so many seconds, however often it is reached. The rate limit for a search box, an expensive readout, or forty hit sounds landing in one frame.
- **Has Been Quiet For** (`poke_name: String, seconds: String`) - True once a poked name has stopped being poked for this long - the settle-down check. Autosave after the player stops editing, search after they stop typing. Needs a per-frame trigger, and stays true until you Clear Poke.
- **Only Once Per Node** (`node: String, label: String`) - True the first time this row is reached for each node, and never again for that node. The initialiser you want when the row sits inside a For Each over spawned things; the memory lives on the node, so Forget Once For clears it.
- **Only Once Per Name** (`key: String`) - True the first time this row is reached for each name, and never again for that name. One discovery line per item type, one loot roll per chest id - with no flag variable each. Kept on this node, so Forget Once For clears it.
- **Only Once This Scene Load** (`key: String`) - True the first time this row is reached for each name in this scene load, and again after the scene is reloaded or changed. The welcome line, the per-level check - forgotten on Restart Scene rather than remembered forever.

#### Actions
- **Set Time Scale** (`scale: String`) - Speeds up or slows the whole game; use for slow-motion or pausing.
- **Set Fullscreen Mode** (`mode: String`) - Switches the game window between windowed, fullscreen and other display modes. For plain fullscreen or windowed, Go Fullscreen and Go Windowed stay in step with Godot 4.8's Alt+Enter.
- **Set Window Size** (`size: String`) - Resizes the game window to a chosen pixel width and height.
- **Take Screenshot** (`path: String`) - Saves what's on screen right now as a PNG file.
- **Set Max FPS** (`fps: String`) - Caps how many frames per second the game renders - save battery or steady the pace.
- **Set Physics Rate** (`fps: String`) - Changes how often physics steps per second (default 60).
- **Set Random Seed** (`seed: String`) - Pins the global randomness so a run replays identically - daily challenges, replays, tests.
- **Set Effect Parameter** (`param: String, value: String, target: String`) - Feeds a value into one of an effect's parameters to drive it at runtime.
- **Start Cooldown** (`name: String, seconds: String`) - Starts (or restarts) a named cooldown that lasts the given number of seconds.
- **Buffer Press** (`name: String, seconds: String`) - Remembers a press for a fraction of a second, so an input made slightly too early still counts. Record it when the button goes down, check Press Is Buffered where the act happens, then Clear Buffer.
- **Clear Buffer** (`name: String`) - Forgets a buffered press. Consume the buffer right after acting on it so one press never fires twice.
- **Instantiate Scene At** (`path: String, position: String`) - Loads a scene and adds a copy as a child of this node. The position is measured from this node, so the copy moves with it; Instantiate Scene In The World places it in the level instead.
- **Instantiate Scene (Full)** (`path: String, position: String, rotation: String, group: String`) - Spawns a scene copy as a child of this node with position, rotation and an optional group in one step. The position is measured from this node, so the copy moves with it.
- **Set Group Active** (`group: String, active: String`) - Turns a runtime-toggleable group on or off to enable or disable its behaviour.
- **Set Effect** (`material: String, target: String`) - Puts an effect on this object, changing how it draws.
- **Remove Effect** (`target: String`) - Takes the effect off this object, returning it to how it normally draws.
- **Tween Effect Parameter** (`param: String, from: String, to: String, seconds: String, target: String`) - Drives one of an effect's parameters from one value to another over time.
- **Forget First Time** (`key: String`) - Resets an Only Once Ever memory so it fires again - for testing, or for New Game+. Rows already running this session keep their cached answer until the next run.
- **Mark Seen** (`key: String`) - Marks a name as met in this save without any row having asked first - unlocking a page from a cheat menu, carrying a story flag over, skipping a tutorial the player has turned off. The memory lives in the SAVE SLOT when the Save System pack is in the tree, so each save answers for itself and Start New Run clears it; without that pack it falls back to the same user://remembered.cfg the per-machine rows use, which means one answer for the whole computer.
- **Forget Seen** (`key: String`) - Clears a name in this save so First Time In This Save fires for it again - testing, or a chapter that resets its own flags. It takes effect at once, including for a row that has already answered for that name. The memory lives in the SAVE SLOT when the Save System pack is in the tree, so each save answers for itself and Start New Run clears it; without that pack it falls back to the same user://remembered.cfg the per-machine rows use, which means one answer for the whole computer.
- **Instantiate Scene As** (`path: String, spawn_name: String, values: String, parent: String, position: String`) - Spawns a scene under a name, sets a record of values on it before it enters the tree, and remembers it under that name so every later row can say The Instantiated Node. If the sheet declares a scene_spawned(spawn_name, node) signal, this fires it with both, so another event can react to the new node without ever asking what was spawned last.
- **Report Failure** (`verb: String, reason: String`) - Announces that an action refused, so every On Failure Of event for that action runs. Use it inside an action you publish yourself, or after a check that found a null resource or an empty result.
- **Report Success** (`verb: String`) - Announces that an action finished, so every On Success Of event for that action runs. The confirmation twin of Report Failure.
- **Poke** (`poke_name: String`) - Marks that something just happened, by name. Poke on every keystroke or every change, then let Has Been Quiet For notice when it stops.
- **Clear Poke** (`poke_name: String`) - Forgets a poke so Has Been Quiet For stops firing. Clear it right after acting on the quiet, the same way you consume a buffered press.
- **Forget Once For** (`node: String, label: String`) - Clears an Only Once Per Node / Per Name memory so the row fires again for that node. Drop it in an Object Pool's reset seam and a recycled instance initialises like a fresh one.

#### Expressions
- **Time Scale** - Gives the current game speed (1 = normal, below 1 = slow motion).
- **Game Time** - Gives seconds elapsed since the game started, handy for timers.
- **FPS** - Gives the current frames per second, useful for performance checks.
- **Frame Count** - Gives how many frames have run since startup.
- **Window Width** - Gives the current window width in pixels.
- **Window Height** - Gives the current window height in pixels.
- **Text From Pattern** (`pattern: String, values: String`) - Builds text by filling {name} slots in a pattern - "{player} scored {score}!" becomes "Ada scored 300!". The friendly way to mix words and values, no format codes.
- **Token At** (`text: String, separator: String, index: String`) - Splits text by a separator and gives the chosen piece, like a CSV column.
- **Token Count** (`text: String, separator: String`) - Gives how many pieces text breaks into when split by a separator.
- **Find In Text** (`text: String, needle: String`) - Gives where a substring first appears in text, or -1 if it's missing.
- **Left** (`text: String, count: String`) - Gives the first few characters from the start of some text.
- **Right** (`text: String, count: String`) - Gives the last few characters from the end of some text.
- **Mid** (`text: String, from: String, count: String`) - Gives a chunk of text starting at a position for a set length.
- **Uppercase** (`text: String`) - Gives the text converted to all uppercase letters.
- **Lowercase** (`text: String`) - Gives the text converted to all lowercase letters.
- **Text Length** (`text: String`) - Gives how many characters are in some text.
- **Replace In Text** (`text: String, what: String, with: String`) - Gives the text with every match of one substring swapped for another.
- **Trim** (`text: String`) - Gives the text with leading and trailing whitespace removed.
- **Zero Pad** (`digits: String, value: String`) - Gives a number padded with leading zeros to a fixed width, like 007.
- **To Text** (`value: String`) - Gives any value as text, for joining into messages and labels.
- **Absolute Value** (`value: String`) - Gives the number without its sign: abs(-5) is 5.
- **Square Root** (`value: String`) - Gives the square root of a number.
- **Power** (`base: String, exponent: String`) - Gives a number raised to a power: 2 ^ 8 is 256.
- **Exponential** (`value: String`) - Gives e raised to a power, the natural growth curve.
- **Pi** - Gives the circle constant 3.14159…
- **Sin (degrees)** (`degrees: String`) - Gives the sine of an angle given in degrees - waves, bobbing, circular motion.
- **Cos (degrees)** (`degrees: String`) - Gives the cosine of an angle given in degrees.
- **Tan (degrees)** (`degrees: String`) - Gives the tangent of an angle given in degrees.
- **To Integer** (`value: String`) - Gives the value as a whole number: int("42") is 42, int(3.9) is 3.
- **To Decimal** (`value: String`) - Gives the value as a decimal number: float("3.5") is 3.5.
- **Date & Time Text** - Gives the system's current date and time as readable text.
- **Date: Now** - Gives the current Unix timestamp in seconds, useful for saving real-world time.
- **Date: Hour** - The hour on the system clock right now, 0 to 23.
- **Date: Minute** - The minute on the system clock right now, 0 to 59.
- **Date: Second** - The second on the system clock right now, 0 to 59.
- **Date: Year** - The year on the system calendar right now.
- **Date: Month** - The month on the system calendar right now, 1 to 12.
- **Date: Day** - The day of the month on the system calendar right now, 1 to 31.
- **Date: Weekday** - Which day of the week it is right now, 0 for Sunday through 6 for Saturday - what a daily-reward or weekend-bonus row asks.
- **OS Name** - Gives the name of the operating system the game is running on.
- **Cooldown Time Left** (`name: String`) - Gives the seconds left on a named cooldown, or 0 when it is ready - handy for a HUD readout.
- **Now** - The moment right now, as the game's own running clock. Store it in a variable and ask Seconds Have Passed Since about it later. It restarts with the game.
- **Date: Now (Clock Time)** - The moment right now by the system clock, in seconds. Unlike Now, this keeps counting while the game is closed - which is what a daily reward or an idle-earnings sum needs.
- **Viewport Width** (`target: String`) - How wide the visible scene is, in pixels - the right edge to spawn at, wrap around, or clamp to.
- **Viewport Height** (`target: String`) - How tall the visible scene is, in pixels - the bottom edge to spawn at, wrap around, or clamp to.
- **Effect Parameter** (`param: String, target: String`) - Gives the current value of one of this object's effect parameters.
- **The Instantiated Node** (`spawn_name: String`) - The node an Instantiate Scene As row made under this name, or nothing at all when it was never spawned or has since been freed - so a row that reaches for a dead boss gets nothing instead of a crash.

### Table (`res://addons/eventforge/registration/modules/table_aces.gd`)
Tables (a spreadsheet read as rows of records) plus the text/folder loops.

#### Conditions
- **For Each Line In Text** (`text: String`) - Runs this event's actions once per LINE of the text, skipping blank ones. Windows (CRLF) and old-Mac (CR) endings are handled, so no line arrives with a stray carriage return. Read the current one as `line`.
- **For Each Part In Text** (`text: String, separator: String`) - Runs this event's actions once per PIECE of the text. Each piece arrives with its surrounding spaces trimmed, and empty pieces are skipped, so "sword; shield;; bow" is three parts. Read the current one as `part`.
- **For Each Line In File** (`path: String`) - Runs this event's actions once per LINE of a text file, skipping blank ones. The file is read once and the loop then walks text already in memory, so nothing stays open behind the loop. Windows (CRLF) and old-Mac (CR) endings are handled, and a file that is not there walks nothing. Read the current one as `line`.
- **For Each Resource In Folder** (`folder: String`) - Runs this event's actions once per data asset (.tres / .res) in a folder, already loaded - the "a folder of items IS my item list" setup, with no list to maintain. A folder that is not there walks nothing (quietly - it is checked first, so a loop that runs every frame cannot spam errors), and anything that fails to load is skipped rather than arriving as null. Read the current one as `entry`.

#### Actions
- **Write Table To File** (`path: String, table: String, separator: String, headers: String`) - Writes rows back out as a .csv with Godot's own CSV writer, so a cell holding the separator or a quote is quoted the way the engine quotes it - and a file written here reads back through Table Of File unchanged.

#### Expressions
- **Table From File** (`path: String, separator: String`) - Reads a .csv whose FIRST line is the column names and gives you one record per row, each field reachable by column name - row["price"]. Quoted cells may contain the separator, Windows line endings are fine, and a missing file simply gives no rows. Store it in an Array variable, then walk it with a For Each pick filter.
- **Table From Text** (`text: String, separator: String`) - The same column-names-first parse as Table From File, but over text you already hold instead of a file on disk.
- **Column Of Table** (`table: String, column: String`) - Gives one whole column as a list, in row order - handy for a dropdown's items, a weights list, or a quick sum. A row missing that column contributes empty text.
- **Row Where** (`table: String, column: String, value: String`) - Finds the FIRST record whose column holds this value - the single-item lookup, e.g. the row for item "sword". Gives an empty record when nothing matches, so check it with Dictionary Is Empty before reading fields.
- **Table Of File** (`path: String, separator: String, headers: String`) - Reads a .csv with Godot's own CSV reader, one line at a time, and gives you the rows. Quoting is exactly the engine's: a cell in "double quotes" may hold the separator, and a doubled "" inside one is a single quote character. Store it with a Set action - the read is several lines long, so it belongs in an action rather than squeezed into a condition.

### Testing (`res://addons/eventforge/registration/modules/testing_aces.gd`)
Testing vocabulary (a sheet that makes claims and reports pass/fail).

#### Triggers
- **On Test Start** - Runs when a test runner starts this test sheet. A Test sheet declares signal test_started(test_name: String) and the runner emits it, so the test's name arrives as a parameter you can use in messages.

#### Conditions
- **Watch For Signal Succeeded** (`signal_name: String`) - True when the matching Watch For Signal row saw its signal fire before the time ran out.
- **Watch For Signal Timed Out** (`signal_name: String`) - True when the matching Watch For Signal row ran out of time without the signal firing - the outcome a test has to be able to name.

#### Actions
- **Assert That** (`named: String, claim: String`) - Records a pass when the check is true and a failure when it is not, under the name you give it. The failure message says what the check was, so the report can be read without opening the sheet.
- **Assert Equal** (`named: String, actual: String, expected: String`) - Records a pass when the two values are equal. The failure message carries BOTH values ("expected 3, got 2") - the one fact a failing equality check always needs.
- **Expect Signal** (`named: String, signal_name: String, target: String, seconds: String`) - Waits for a signal and records the verdict itself: a pass when it fires in time, a failure saying "expected within 2.00s, never fired" when it does not. Use Watch For Signal instead when the test should decide what each outcome means.
- **Pass Test** (`named: String`) - Records a pass under this name and marks the test finished, so a runner stops waiting on it and moves to the next one.
- **Fail Test** (`named: String, reason: String`) - Records a failure with its reason and marks the test finished. The reason is what the report prints beside the name.
- **Watch For Signal** (`signal_name: String, target: String, seconds: String`) - Waits until the signal fires or the time runs out, then records which happened. It states no verdict of its own: the next rows read it with Watch For Signal Succeeded / Watch For Signal Timed Out and decide what each outcome means.
- **Load Scene Under Test** (`scene_path: String, as_name: String`) - Instantiates a scene, adds it under the test node so it really runs, and remembers it under a short name. A missing scene is recorded as a failure rather than crashing the test.
- **Wait Until Frame** (`frame: String`) - Holds the test until the given frame of the run, so the rows after it happen at a time a recording can reproduce exactly.
- **Simulate Control Pressed At Frame** (`action: String, frame: String`) - Presses a control at a named frame of the run - one row of a recorded play.
- **Simulate Control Released At Frame** (`action: String, frame: String`) - Lets a control go at a named frame of the run - one row of a recorded play.
- **Expect At Frame** (`named: String, actual: String, expected: String, frame: String`) - A checkpoint in a recorded play: waits for the frame, then records a pass or a failure that names the frame it drifted on.

#### Expressions
- **Scene Under Test** (`as_name: String`) - The node a Load Scene Under Test row loaded under this name, so later rows can read its position, call its methods, or watch its signals.

### Text Effect (`res://addons/eventforge/registration/modules/text_effect_aces.gd`)
text that MOVES: the six effects a rich text label already knows, and the

#### Triggers
- **On Reveal Finished** - Runs when a reveal reaches its last character, and when Skip Reveal ends one early - the same moment either way, which is what lets the Continue prompt be written once. It runs ONCE per line: a skip after the line has already landed finds nothing left to end. Nothing is handed to it, so a sheet typing out more than one line keeps the line it is on in a variable of its own.

#### Conditions
- **Effect Is Active** (`effect: String, target: String`) - True while the label's text carries that effect's tag. Ask it before writing another one, or to tell a shaking warning from a calm one without a variable beside it. Type the name of your own effect here to ask about that instead.
- **Is Revealing** (`target: String`) - True while a line is still typing itself out. Ask it to make one button do both jobs: skip while it is revealing, go on to the next line when it is not.

#### Actions
- **Set Text With Effect** (`text: String, effect: String, strength: String, custom: String, target: String`) - Puts words on a rich text label already wearing an effect: a title that waves, a warning that shakes, a legendary drop in a rainbow. It writes the engine's own tag around the text, so the label needs nothing installed and the emitted line is the line you would have typed. The strength is the one knob - bigger waves higher, shakes harder, fades longer - and it answers the player's text-size and no-flashing settings without a row of its own.
- **Wrap Selection In Effect** (`from: String, to: String, effect: String, strength: String, custom: String, target: String`) - Puts an effect around a STRETCH of the text already on the label, counted in characters, leaving the rest of the line alone. This is the row for one shaking word inside a calm sentence, or a name that glows where the sentence does not. It counts characters of the string the label holds, so wrap before you add more tags, not after.
- **Clear Effects** (`target: String`) - Takes every effect back off and leaves the words. It asks the label for its own parsed text - the string with the tags stripped - so it clears effects nobody here wrote as well, and there is no list of tag names to keep up to date.
- **Install Text Effect** (`effect: Resource, target: String`) - Teaches this label ONE effect you wrote yourself: a RichTextEffect resource out of a folder you own, whose bbcode name then works in a tag like any of the engine's six. Point Set Text With Effect at "custom" and type that same name to use it.
- **Reveal Text** (`text: String, chars_per_second: String, sound: Node, target: String`) - Types a line out one character at a time, at the speed you name. Any pause set by Pause Reveal At is held on the way, a sound plays on each character when you name one, and On Reveal Finished runs when the last character lands. Starting a second reveal on the same label ends the first, so a player who skips ahead never gets two lines typing over each other.
- **Skip Reveal** (`target: String`) - Ends the reveal now and shows the whole line, then runs On Reveal Finished exactly as a reveal that finished on its own would. This is the second press of the button that started the line, and it is why the answer belongs in the trigger rather than after the Reveal Text row.
- **Pause Reveal At** (`at: String, seconds: String, target: String`) - Holds the reveal for a beat when it reaches one character - the comma pause that makes a typed line sound like speech rather than a printer. Drop it BEFORE the Reveal Text row: it writes the pause down on the label, and the reveal that follows reads it. Several pauses on one line are several rows.

#### Expressions
- **Revealed Fraction** (`target: String`) - How much of the line is showing, from 0 to 1. The number to drive a progress bar, a portrait's mouth flap or a sound that gets quieter as the line ends.

### Text Extract (`res://addons/eventforge/registration/modules/text_extract_aces.gd`)
reading a part out of a line, and saying what went wrong.

#### Expressions
- **Text Before** (`text: String, marker: String`) - The part of the text before the first marker: Text Before("Ada [angry]: hi", " [") is "Ada". When the marker is not there you get the whole text back, so nothing is silently lost.
- **Text After** (`text: String, marker: String`) - Everything after the first marker: Text After("Ada [angry]: hi", "]: ") is "hi". Empty when the marker is not there, because then there is no "after".
- **Text Between** (`text: String, open: String, close: String`) - The part between two markers: Text Between("Ada [angry]: hi", "[", "]") is "angry". Empty when the opening marker is missing, and the rest of the text when the closing one is.
- **Number In Text** (`text: String`) - The first number found anywhere in the text, whole or decimal: "Chapter 3" gives 3, "v1.25-beta" gives 1.25. You get 0 when there is no number at all, and you never write a pattern.
- **Split Keeping Quotes** (`text: String, separator: String`) - Splits text on a separator but keeps anything inside "double quotes" together as one piece, and drops the quotes: give "iron sword" 2 is three pieces, not four. Empty pieces are skipped, so runs of separators never produce blanks.
- **Explain JSON Problem** (`text: String`) - Why this JSON failed to parse, with the line: "line 4: Expected ':'". Empty when it parses fine, so an empty result IS the all-clear. Log it and the bug report writes itself. Branch on this expression's own emptiness (Text Is Blank, inverted) rather than on JSON Is Valid: that condition reads a file holding just the word null as invalid, and this one has nothing to say about it, so pairing them logs an error with a blank reason.
- **Explain Table Problem** (`records: String, columns: String`) - The first cell of a table that should be a number and is not, said out loud: "row 12, column "price": "abc" is not a number". Rows are counted from 1 over the rows you hold - Table From File has already used up the header line, so row 12 is line 13 of the file. A row that is not a record at all is reported too. Empty when every listed column checks out.
- **Missing Fields** (`record: String, fields: String`) - The listed fields that are missing or left blank, comma-separated, and empty when the record is complete. Blank means nothing there: null, empty text, an empty list or an empty record - a 0 is a real value and is never reported.

### Text Fit (`res://addons/eventforge/registration/modules/text_fit_aces.gd`)
the drawn side of text: direction, glyph coverage, and fit in PIXELS.

#### Conditions
- **Language Reads Right To Left** - True while the game is running in a right-to-left language: Arabic, Hebrew, Persian, Urdu. The engine answers, so a language you add later is covered without editing a list of codes.
- **Layout Is Mirrored** (`target: String`) - True when this control is currently laid out right to left. Ask it before a hand-placed offset or a slide-in tween, so the panel still enters from the side the player reads towards. Godot mirrors containers and anchors for you; this is for the positions you set yourself.
- **Font Can Show** (`font: Font, text: String`) - True when the font has a glyph for every character in the text, empty text included. It follows the fallback chain, so a font that has been given a CJK fallback answers true for Japanese. Invert it (right-click the row) and log the failure, and "we found out from a store review" becomes something you see while authoring.
- **Text Overflows** (`target: String`) - True when the text is wider than the control showing it - the clipped-button bug, answered in pixels with the control's real font instead of a character count. It measures what the control DRAWS, so a label still holding its English source string is measured in the language on screen. This is about controls that cannot grow: a Label or Button free to widen is grown by the engine to fit its text and honestly answers false, so turn on Clip Text (or a Text Overrun Behavior, or put it in a fixed-size container) for the answer to mean anything. It measures ONE line, so for a label that wraps, compare Wrapped Text Height against the box height instead.
- **Text Fits In Width** (`text: String, width: String, font: Font, font_size: String`) - True when the text would draw no wider than that many pixels - the check for a control you are about to fill or size, before it exists on screen. Invert it and widen the button, or pick a shorter key. The width is in pixels, so it survives the proportional font and the long language that a character count does not.

#### Actions
- **Mirror Layout For Language** (`target: String`) - Makes this control - and everything under it - lay itself out from the game's language: containers, anchors and margins mirror for a right-to-left language, and flip back the moment the language changes again. One row on your UI root usually covers the whole game.
- **Add Font Fallback** (`font: Font, fallback: Font`) - Any character the main font cannot draw is drawn by this one instead, so a Japanese, Russian or emoji-carrying build stops rendering empty boxes while your Latin text keeps the face you chose. Adding the same fallback twice does nothing, so this is safe to run on every load and after every language change.
- **Use Font** (`font: Font, slot: String, target: String`) - Gives ONE control its own font, without a theme resource: a per-language display face, a monospace font so the column actions line up, a bigger face for a heading. Run it again with another font and the new one wins.
- **Fit Text To Label** (`suffix: String, target: String`) - Backs this control's text up until it MEASURES inside the control, and marks the cut. Whole words first (the Shorten To Whole Words rule), falling back to cutting mid-word when one long word is all there is, and cutting with no marker at all when the control is too narrow to hold even the ending - so the result is never just the ending and never wider than the control. It cuts the TRANSLATED line, and remembers the string it was given in the node's "fit_source_text" meta, so running it again after a language switch re-fits the whole sentence instead of trimming its own leftovers - and a line that now fits is put back in full, still translating itself. Needs a control that cannot grow (Clip Text, a Text Overrun Behavior, or a fixed-size container); one free to widen never overflows in the first place.

#### Expressions
- **Font Of This Control** (`target: String`) - The font this control is actually drawing with right now, whether that came from a theme, a Use Font row or the engine default. Feed it to Font Can Show or Add Font Fallback so those rows are about the real font on screen instead of one you named twice.
- **Wrapped Text Height** (`text: String, width: String, font: Font, font_size: String`) - How TALL the text becomes once it wraps into a box that wide, in pixels. The answer for a dialogue box or a quest log: compare it with the box height and grow the panel, shrink the font or split the line before the last sentence disappears off the bottom in the one language nobody on the team reads.

### Text Format (`res://addons/eventforge/registration/modules/text_format_aces.gd`)
DISPLAY text: making a value readable before it reaches a Label.

#### Actions
- **Set Text (translated pattern)** (`pattern: String, values: String, target: String`) - Sets this Label's text from a pattern that is translated FIRST and filled second. The pattern - slots and all - is the translation key. Re-run it under On Language Changed so the label follows a live language switch.

#### Expressions
- **Shorten To Fit** (`text: String, max_chars: String, suffix: String`) - Trims text to a maximum number of characters and marks the cut with the ending you choose, so a clipped name never reads as the whole name. Text that already fits comes back untouched, and the result never runs past the width you gave - a width too narrow to hold the ending simply cuts without one. Cuts mid-word: use Shorten To Whole Words when the cut should land on a word boundary.
- **Shorten To Whole Words** (`text: String, max_chars: String, suffix: String`) - Like Shorten To Fit, but backs up to the last complete word before cutting, so "Ancient Sword of Thorns" reads "Ancient Sword..." instead of "Ancient Sword of Th". When the budget holds no whole word (one very long word) it falls back to cutting by characters, and when it is too narrow to hold the ending at all it cuts without one - so the result is never just the ending, and never wider than you asked for.
- **With Thousands Separators** (`value: String`) - Turns a number into grouped digits a player can take in at a glance: 1234567 reads "1,234,567". Whole numbers only (the fraction is dropped); a negative keeps its minus sign. For idle-game scale (1.23e15, "1.23 Qa") reach for the Big Numbers pack instead.
- **As Percent Text** (`value: String, decimals: String`) - Turns a fraction into percent TEXT with the sign on it: 0.73 reads "73%". Feed it a 0-to-1 value (Percent Of already returns 0-to-100, so divide that by 100 or use the raw fraction).
- **As Duration** (`seconds: String`) - Seconds as a duration that survives passing an hour: 3725 reads "1h 02m" and 90 reads "1m 30s". A negative duration reads as zero. Use As Clock Time when you want strict mm:ss (it rolls an hour into "60:00").
- **Align Left** (`text: String, width: String, fill: String`) - Pads text out on the RIGHT to a fixed width, so every row starts on the same edge and reads as a column. Text longer than the width is left alone (it is never cut - shorten it first). Give the Label a MONOSPACE theme font or the column will still drift.
- **Align Right** (`text: String, width: String, fill: String`) - Pads text out on the LEFT to a fixed width, so numbers END on the same edge and read as a column of figures. Text longer than the width is left alone. Give the Label a MONOSPACE theme font or the column will still drift.
- **Center In Width** (`text: String, width: String, fill: String`) - Pads text on BOTH sides to a fixed width, so a heading sits in the middle of a column. An odd leftover space goes on the right. Text longer than the width is left alone. Give the Label a MONOSPACE theme font or the centering will still drift.
- **As Title Text** (`text: String`) - Turns a machine id into a readable name: "fire_sword" reads "Fire Sword", "maxHealth" reads "Max Health". Use it wherever a key has to be shown to a player, so ids and labels never drift apart in two places.
- **As Sentence Text** (`text: String`) - Raises the FIRST letter only and leaves the rest of the text exactly as it is, so "NPC" and "HP" keep their capitals. Empty text stays empty.
- **Translated Text From Pattern** (`pattern: String, values: String`) - Looks the whole sentence up in the current language FIRST, then fills its {slots}. The pattern you type here - slots and all - is the translation key, so it is what goes in the catalog. Filling the slots first (Translate around Text From Pattern) produces a string no catalog can contain, and the text then never translates.

### Tilemap (`res://addons/eventforge/registration/modules/tilemap_aces.gd`)
Tilemaps (TileMapLayer, Godot 4.3+)

#### Conditions
- **Tile Has Custom Data** (`target: String, coords: String, name: String`) - True when the tile at a cell carries the named custom data - how a tileset marks walls, water or ladders.
- **Cell Is Empty** (`coords: String, target: String`) - True when the chosen tilemap cell has no tile in it.
- **Cell Has Tile** (`coords: String, target: String`) - True when the chosen tilemap cell actually has a tile placed.
- **Tile Data At Is** (`target: String, where: String, key: String, value: String`) - True when the tile at a place carries this value under the named custom data layer. "Is the player standing on ice" as one row, rather than a cell lookup, a null guard and a data read written out by hand.
- **Cell Is Solid** (`target: String, cell: String, layer: String`) - True when the tile at a cell carries a collision shape on the tileset physics layer you name - what a path search, a dig tool and a "can I stand here" test are all really asking.

#### Actions
- **Set Tile** (`coords: String, source_id: String, atlas_coords: String, target: String`) - Paints a tile at a grid cell, choosing which tileset and which tile of it to use.
- **Erase Tile** (`coords: String, target: String`) - Clears the tile at a single grid cell, leaving it empty.
- **Clear Tilemap** (`target: String`) - Wipes every tile from the tilemap layer, leaving it blank.
- **Paint Terrain** (`cells: String, terrain_set: String, terrain: String, target: String`) - Paints a list of cells with one terrain and lets the tileset choose each tile, so edges, corners and joins draw themselves. This is what makes a placed wall or a filled hole look like it was always there.
- **Repaint Terrain Around** (`target: String, where: String, radius: String, terrain_set: String, terrain: String`) - Runs the terrain join again over the cells around a place, so tiles left with broken edges by an explosion or a placed block heal themselves. Leave the terrain at -1 to say those cells hold no terrain, which is what the inside of a hole is.
- **Fill Rect With Tile** (`target: String, rect: String, source_id: String, atlas_coords: String`) - Paints every cell of a rectangle with one tile - a floor, a platform, a room's worth of wall, in one row instead of two loops.
- **Erase Tiles In Circle** (`target: String, where: String, radius: String`) - Clears every cell within so many cells of a place - the crater a bomb leaves, the hole a drill makes. Give it a cell or a global position. Follow it with Repaint Terrain Around so the rim joins up again.
- **Flood Fill** (`target: String, cell: String, source_id: String, atlas_coords: String, limit: String`) - The paint bucket: spreads one tile out from a cell across every touching cell holding whatever the starting cell held. It stops at the cell limit you set, so a fill let loose on open ground cannot run away with the frame.
- **Set Navigation On Layer** (`on: bool, target: String`) - Turns the layer's navigation regions on or off - what a door opening or a bridge dropping has to do before agents will route through it.
- **Set Collision On Layer** (`on: bool, target: String`) - Turns the layer's collision on or off - a ghost phase, a drop-through floor, a background layer that should never stop anything.
- **Save Layer To File** (`target: String, path: String`) - Writes the layer's tiles to a file, exactly as the engine stores them. This is a level the player built, kept - Load Layer From File reads it straight back.
- **Load Layer From File** (`target: String, path: String`) - Puts the tiles from a file back onto the layer, replacing whatever it held. A file that is not there leaves the layer alone rather than clearing it. The file holds tile NUMBERS, not pictures: one written from a layer with a different tileset fills cells with ids this tileset has nothing to draw, and nothing errors - save the tileset with the level, or write your own version number beside it.
- **Copy Layer** (`target: String, from: String`) - Copies every tile of one layer onto another in one go, as the bytes the engine keeps them in. A level editor's undo is two of these: one onto a spare layer before the edit, and one back afterwards.

#### Expressions
- **Tile At** (`coords: String, target: String`) - Returns which tileset the tile at a cell came from, or -1 when the cell is empty.
- **Cell Atlas Coords** (`coords: String, target: String`) - Returns which tile in the atlas sits at the given cell.
- **Used Cells Count** (`target: String`) - Returns how many cells in the tilemap currently hold a tile.
- **Position To Tile** (`pos: String, target: String`) - Converts a pixel position into the cell coordinates that contain it.
- **Tile To Position** (`coords: String, target: String`) - Converts cell coordinates into the pixel position at that cell's center.
- **Tile Data At** (`target: String, where: String, key: String`) - What the tile at a place carries under one of its tileset's custom data layers - the "surface" that says ice, the "cost" a path search adds up. Give it a cell, or a global position and it finds the cell holding it. Answers null where there is no tile.
- **First Solid Cell Along** (`target: String, from: String, to: String, layer: String`) - Walks the cells along a line and answers the first one whose tile is solid - line of sight, a laser stopping at a wall, a jump arc meeting the ground, with no physics query at all. Answers Vector2i.MAX when the line reaches its end having met nothing.
- **Surrounding Cells Of** (`cell: String, target: String`) - The cells that touch a cell, as a list. It asks the LAYER rather than doing the arithmetic, so a hex or isometric map answers with its own neighbours instead of a square's four. Feed it to a For Each.
- **Cells With Data** (`target: String, key: String, value: String`) - Every cell of the layer whose tile carries this value under the named custom data layer, as a list - every spawn point, every water tile, every door the level was drawn with. Feed it to a For Each.
- **Used Rect** (`target: String`) - The rectangle of cells the layer actually holds tiles in, as a Rect2i. This is the number a camera's limits are set from, and how a level knows how big it is without anybody typing its size a second time.
- **Cell Count Of** (`source_id: String, atlas_coords: String, target: String`) - How many cells hold one particular tile - coins left on the level, walls still standing, how much of the board one colour covers.
- **Tile Under** (`target: String, node: String`) - Which cell of the layer a node stands on, as map coordinates - the number every other tile row takes. It goes through the layer's own transform, so a scrolled, rotated or scaled map still answers correctly.

### Timed Input (`res://addons/eventforge/registration/modules/timed_input_aces.gd`)
Timed inputs: input windows, mashes, prompts and graded timing.

#### Conditions
- **Pressed In The Window** (`open_flag: String, action: String, deadline: String`) - True when the control goes down while the window is still open, used inside an input event. Pair it with the grade to tell a perfect answer from a good one.
- **Input Window Missed** (`open_flag: String, deadline: String`) - True the moment an open window runs out with nothing pressed - the punish, the failed lockpick, the dropped finisher.
- **Is Input Buffered** (`input: String`) - True while a remembered press is still fresh. Ask it the moment the move becomes legal, and consume it in the same breath so one press cannot come out twice.
- **Is Input Buffered (Frames)** (`input: String`) - True while a frame-counted press is still fresh. Pair it with Buffer Input (Frames).
- **Mashed In Time** (`counter: String, count: String, started: String, seconds: String`) - True once the presses arrive quickly enough - breaking free, cranking a winch, shaking off a grab.

#### Actions
- **Open Input Window** (`open_flag: String, deadline: String, seconds: String, prompt: String`) - Opens a window the player has a moment to answer. Measured on the engine clock, which keeps running while the game is paused.
- **Close Input Window** (`open_flag: String, prompt: String`) - Shuts the window whether or not the player answered - put it after the graded branches so one press cannot count twice.
- **Buffer Input** (`input: String, seconds: String`) - Remembers a press for a moment so an input made slightly too early still comes out - the jump pressed just before landing, the punch pressed during the last move. Put it under the control's own pressed event.
- **Consume Buffered Input** (`input: String`) - Forgets the remembered press, so the move it let through cannot come out a second time. Put it directly under the move it started.
- **Buffer Input (Frames)** (`input: String, frames: String`) - The frame-counted buffer, for a game tuned against a frame-data table. Everything the seconds row does, measured in physics frames instead. Use the frame-counted condition and consume rows with it - do not mix the two clocks on one variable.
- **Consume Buffered Input (Frames)** (`input: String`) - Forgets a frame-counted press. Pair it with Buffer Input (Frames).
- **Start Mash Count** (`counter: String, started: String`) - Resets the press count and stamps the moment the mash began, so the question below can be asked about this attempt only.
- **Count Mash Press** (`counter: String`) - Adds one press to the mash. Put it under the control's own pressed event.
- **Show Prompt** (`label: String, action: String`) - Puts the control's real key or button on a label, so the prompt is right on every keyboard and after every rebind.

#### Expressions
- **Window Grade** (`deadline: String, perfect: String`) - "perfect" for an answer inside the cutoff at the end of the window, "good" for any other answer in time - the word to hand a hit reaction or a score.
- **Window Time Left** (`deadline: String`) - Seconds left before the window closes, never below zero - the fill of the shrinking ring a QTE draws.
- **Prompt For Control** (`action: String`) - The readable name of the key or button a control is bound to right now ("Space", "A button"). Follows a rebind, because it asks the Input Map every time.
- **Beat Grade** (`pressed_at: String, beat_at: String, perfect: String`) - Grades a press against the beat rather than against a window - the same two words, so one hit reaction serves both.
- **Off The Beat By** (`pressed_at: String, beat_at: String`) - How far off the beat the press was, in seconds - the number a timing bar draws and a tuning screen shows.

### Tooling (`res://addons/eventforge/registration/modules/tooling_aces.gd`)
Editor Tools vocabulary (build @tool / EditorScript sheets by events).

#### Triggers
- **On Project Export** - Runs while a project export is starting, before the files are written - the place to stamp a build number, bake a data file, or strip debug content.
- **On File Imported** - Runs just after Godot finishes importing assets - the paths that landed arrive as `paths`. The place to rename what a designer dropped in, check an atlas for the wrong settings, or write a manifest.
- **On Run** - Where a command tool starts. The Godot binary runs the script as its whole main loop, so this is not a node's ready - nothing is in a scene tree and nothing is on screen. Finish with an exit code when the work is done.

#### Conditions
- **Resource Exists** (`path: String`) - True when a resource file already exists at the given path.
- **Is In Editor** - True when the script is running inside the editor (a @tool script), not the running game.
- **Export Is Debug** - True when the export that triggered this bake step is a debug build. Use it inside On Project Export to keep test content out of release builds.
- **Export Has Feature** (`feature: String`) - True when the export preset that triggered this bake step carries the given feature tag - the way to bake different data for mobile, web or desktop.

#### Actions
- **Open Scene In Editor** (`path: String`) - Opens a scene file in the editor as the current edited scene.
- **Save Current Scene** - Saves the scene currently open in the editor.
- **Save Scene As** (`path: String`) - Saves the current scene to a new path.
- **Play Current Scene** - Runs the scene open in the editor, as if you pressed Play Scene.
- **Stop Playing** - Stops the running game started from the editor.
- **Rescan Project Files** - Re-imports the FileSystem dock so files written by a tool show up right away.
- **Select Node In Editor** (`node: Node`) - Clears the current selection and selects a node in the Scene dock.
- **Inspect In Editor** (`object: Object`) - Shows a node or resource in the Inspector dock.
- **Save Resource To File** (`resource: Resource, path: String`) - Writes a resource out to a file on disk.
- **Make Sure Folder Exists** (`path: String`) - Creates a folder (and any missing parents) so a tool can write into it.
- **Add Node To Edited Scene** (`node: Node, parent: Node`) - Adds a new node to the edited scene AND sets its owner, so it is saved with the scene.
- **Save Node As Scene** (`node: Node, path: String`) - Packs a node and its children into a PackedScene and saves it as a .tscn file.
- **Set Property (Undoable)** (`target: Node, property: String, value: String`) - Changes one property of a node in the open scene as an undo step, so Ctrl+Z puts the old value back. The old value is read when the step is built, which is why this row has to be reached before anything else changes that property.
- **Add Node (Undoable)** (`node: Node, parent: Node`) - Adds a new node to the open scene as an undo step, with its owner set so it is saved with the scene - the undoable twin of Add Node To Edited Scene. Ctrl+Z takes the node back out, and the step keeps a reference to it so redo can put the same node back.
- **Remove Node (Undoable)** (`node: Node`) - Takes a node out of the open scene as an undo step, so Ctrl+Z puts it back where it was with its owner restored. The node is detached rather than freed, which is what lets the step hold on to it until the history forgets the step.
- **Render Scene To Image** (`scene_path: String, width: int, height: int, save_path: String`) - Instantiates a scene into an off-screen viewport, lets it settle for a frame, and saves what it shows as a PNG - thumbnails, store shots, doc figures, baked sprites. Needs a windowed editor: a headless run has no renderer, so it warns and writes nothing.
- **Preview Table Rolls** (`table: String, rolls: int, seed: int, save_path: String`) - Deprecated. Rolls a weighted table many times and reports what actually came out: per entry the rolled percent, the percent its weight implies, and the gap between them. Pure maths - it runs anywhere, and the same seed always gives the same numbers.
- **Preview Table Rolls** (`table: String, rolls: int, seed: int, save_path: String`) - Rolls a weighted table many times and reports what actually came out: per entry the rolled percent, the percent its weight implies, and the gap between them. Pure maths - it runs anywhere, and the same seed always gives the same numbers.
- **Write Version Stamp** (`path: String, version: String`) - Writes a small build stamp file: the version string plus the date and time the stamp was written. The timestamp is read when the tool runs, so the generated code stays identical every save.
- **Finish** - Ends the tool, reporting success. Whatever called it - a shell script, a build step, a test runner - reads that as "this worked".
- **Finish With Code** (`code: int`) - Ends the tool with an exit code. Use it for the failure paths - a missing argument, a file that would not load - so a script calling this tool can tell that it did not work.

#### Expressions
- **Edited Scene Root** - Returns the root node of the scene currently open in the editor.
- **Selected Nodes** - Returns the array of nodes currently selected in the Scene dock.
- **Editor Scale** - Returns the editor's display scale (1.0 at 100%), for sizing tool UI.
- **Arguments** - The words typed after the `--` on the command line, as a list of text. Everything before the `--` belongs to Godot itself, so this is only what the caller meant for this tool.

### Translation (`res://addons/eventforge/registration/modules/translation_aces.gd`)
Translation vocabulary (localisation the Godot way).

#### Triggers
- **On Language Changed** - Runs when the game's language switches. Compiles to the _notification virtual with the Language Just Changed gate added for you.

#### Conditions
- **Language Just Changed** - The gate under On Language Changed: true only for the engine's translation-changed notification.
- **For Each Language** - Runs this event's actions once per language your project actually ships - the catalogs Godot loaded from Project Settings > Localization. Read the current one as `language`. A language you add later joins the menu with no sheet edit, and a demo build that ships fewer catalogs shows fewer entries. Only languages WITH a catalog are listed, so English usually appears only when it has one of its own.
- **Language Is Available** (`locale: String`) - True when a catalog for that language is registered in this build. Gate a flag button on it and a demo build hides the languages it did not ship. Matched the way Godot matches, not letter for letter, so a build that ships pt_BR answers true for "pt" as well - ask Language Has Text For when you need one exact catalog.
- **Language Matches** (`locale: String`) - True when the game is running in that language, region or not - "en" matches a player on en_US and on en_GB, which is what a content branch almost always wants. Comparing Current Language to a string by hand is right for "en" exactly and wrong for every regional player.
- **Region Is** (`country: String`) - True when the active locale names that country - pt_BR is region BR, plain pt is no region at all and answers false. It looks at every subtag after the language rather than only the last one, so sr_Latn_RS reads RS and a locale carrying a variant (ca_ES_valencia) still reads ES; and a country code is capitals, so a script subtag like the Hans in zh_Hans can never be mistaken for one. For a region-gated screen (an imprint page, an age gate, a storefront link) rather than a translation.
- **Text Is Translated** (`key: String`) - True when the active language has text for this key. A key with no entry comes back unchanged from tr(), which is exactly what a player then sees on screen - this is the row that catches it first. Note that a translation IDENTICAL to the source reads as untranslated; use Language Has Text For when that matters.
- **Language Has Text For** (`locale: String, key: String`) - Asks one language's catalog directly, without switching to it - the exact check, so a translation identical to its source still counts. Exact in the OTHER sense too: it answers about the catalog for that very locale, so a build shipping pt_BR answers false for "pt_PT" rather than handing back Brazilian text. A language with no catalog of its own answers false. Use it to offer a language only when the screen the player is about to see is actually translated.
- **Translation Is Complete** (`locale: String, path: String, separator: String`) - True only when every source string in the spreadsheet has a filled cell for that language. An empty, missing or unreadable catalog is never "complete", so a mistyped path fails a build gate loudly instead of passing it. Put it under On Project Export beside Export Has Feature "release", inverted, and a release build can refuse to ship half-translated.

#### Actions
- **Set Language** (`locale: String`) - Switches the game's language live. Auto-translated Controls and every later tr() lookup follow immediately.
- **Use Saved Language** (`fallback: String`) - Applies the language the player picked last time, reading the same user://settings.cfg the Save Setting action writes - section "game", key "language". A first run has no file yet and falls back to whatever you pass, so pair it with a Save Setting on the button that switches.
- **Set Text (follows language)** (`key: String, target: String`) - Sets the text AND remembers which key it came from, so one Refresh row re-applies it when the language switches. Godot only re-renders text a Control still HOLDS as its source string; the moment a sheet looks a key up and assigns the result, that node stops following - this is the fix. The key is kept in the node's "follows_language_key" meta and the node joins the "follows_language" group. Plain keys only: for a sentence with values in it use Set Text (translated pattern) and re-run it from a function.
- **Refresh Text That Follows Language** - Re-applies every remembered key in the current language. One row under On Language Changed and every label written by Set Text (follows language) switches in place - no scene reload, no per-label wiring. Nodes are found through the "follows_language" group, so a node you tagged yourself is refreshed too.
- **Keep This Text Untranslated** (`target: String`) - Stops Godot auto-translating this Control and everything under it - for text that is DATA, not writing: a player's name, chat, a save-slot label, a mod's item name, a debug overlay. Without it a save named "Play" turns into "Jouer" the moment a catalog happens to contain that word.
- **Set Text (counted)** (`singular: String, plural: String, count: String, target: String`) - Sets this Label to the counted sentence in one row: the language picks the form and the number is filled in. The same action as Counted Text without an expression to nest, down to keeping both forms' %d - a form that lost its %d comes back unfilled rather than erroring. Re-run it under On Language Changed so the line follows a live switch.
- **Test With Fake Translation** (`on: bool`) - Turns Godot's pseudolocalization on: every translatable string comes back accented and bracketed ("Ready" reads "[Ready]" with accents on every letter), so text that stays PLAIN is text you never marked. Length expansion is a separate Project Settings knob under Internationalization > Pseudolocalization - turn it up and a layout that overflows here will overflow in German. Gate it on a debug build.

#### Expressions
- **Current Language** - The active locale code, e.g. "en" or "es".
- **Translate** (`text: String`) - Looks the text up in the current language (tr). For a fixed label, the field's globe toggle does this without an expression.
- **Translate With Context** (`text: String, context: String`) - tr() with a translation context, for strings that read the same but translate differently.
- **Translate Plural** (`singular: String, plural: String, count: String`) - Picks the singular or plural form for the count in the current language (tr_n); languages with more plural forms use their catalog's rules. It returns the chosen form as it stands, so a "%d apples" form still carries its %d - Counted Text is the one that fills the number in.
- **Language Name In Its Own Language** (`locale: String`) - The language's name as its own speakers write it: put a LANGUAGE_NAME row in each catalog (LANGUAGE_NAME,Deutsch,Espanol) and a German player reads "Deutsch". It reads THAT language's own catalog and no other, so a build shipping only pt_BR does not label a pt_PT entry with the Brazilian name. Falls back to Godot's English name when the row is missing, and to the bare code when the language has no catalog of its own, so a menu entry is never blank.
- **Value For Language** (`choices: Dictionary, fallback: Variant`) - Picks the entry whose language BEST matches the player's, not the one that matches exactly - so a pt_BR player gets the "pt" entry and a zh_Hans player gets "zh". One row for a splash image, a voice folder, a name order, a currency shape or a regional variant. An entry that scores nothing leaves the fallback standing, so an unlisted language is never a wrong pick.
- **Current Language Name** - The language the game is running in, written out in ENGLISH - "Russian", or "Portuguese, Brazil" when the locale carries a region. For the name its own speakers would recognise, use Language Name In Its Own Language.
- **Country Name** (`country: String`) - Turns a country code into its readable name in English - "DE" reads "Germany". Pair it with Region Is when a screen has to name the region it is showing.
- **Counted Text** (`singular: String, plural: String, count: String`) - Picks the form the player's language uses for this count AND fills the number into it, so "%d apple" / "%d apples" reads "3 apples". Translate Plural stops one step short: it returns the chosen form with the %d still in it, which is why a label built from it reads "%d apples". A gettext (.po) catalog carrying three Russian forms uses all three; a CSV catalog holds the two forms as two ordinary rows and the count picks between them, which is as far as that file format can go. Both forms must keep their %d - a translation that drops it comes back unfilled, and nothing errors.
- **Counted Text From Pattern** (`singular: String, plural: String, count: String, values: String`) - The plural twin of Translated Text From Pattern: the language picks the form FIRST, then the slots fill. Use it when the sentence carries more than the count, so a translator can move {n} and {total} where their grammar wants them.
- **Translated Text Or Fallback** (`key: String, fallback: String`) - Looks the key up and falls back when the active language has no entry, so a half-finished catalog never shows a raw key to a player. Chain them by putting another Translated Text Or Fallback in the Otherwise field.
- **Translated Text From Pattern In Context** (`pattern: String, context: String, values: String`) - The two shipped halves in one row: the whole sentence is looked up in the current language WITH a context, then its {slots} fill. One key can hold a masculine, feminine and neutral translation, and the context can be read from a variable at runtime. A context with no entry falls back to the source sentence, so an unwritten variant still reads.
- **Translated Text With Words** (`pattern: String, words: String, values: String`) - Fills a translated sentence from a standing word set plus this line's values, so a player-named, player-gendered character reads correctly everywhere without an if-chain per line. Keep the word set in one variable and every line follows a change to it. The translator receives one key with {name} and {they} slots and decides where they land in their own grammar.
- **Number In Local Digits** (`value: String, locale: String`) - Writes a number in the digits the language uses, so an Arabic player reads Arabic-Indic numerals and an English one reads 1234. Digits ONLY - it does not group thousands (that is With Thousands Separators, which is comma-only). A language Godot has no digit set for comes back unchanged, which is most of them, so this is safe to leave on everywhere.
- **Number From Local Digits** (`text: String, locale: String`) - Turns digits the player typed in their own numeral system back into plain ASCII ones you can put through Whole Number From Text - the return trip for Number In Local Digits, so a quantity field works for every player.
- **Percent Sign** (`locale: String`) - The percent sign the language writes - Arabic and Persian use their own. Pair it with Number In Local Digits instead of typing "%" into a label.
- **Date Parts** (`unix: String`) - A date broken into {year}, {month}, {day}, {hour}, {minute}, {second} and {weekday}, ready to fill a translated pattern - so DATE_FORMAT reads "{month}/{day}/{year}" in English and "{day}.{month}.{year}" in German, and a translator fixes the order without a build. Drop it into the Values field of Set Text (translated pattern). The parts are UTC, the same clock Unix Time reads.
- **Translation Coverage** (`locale: String, path: String, separator: String`) - How much of the translator's spreadsheet that language actually fills, as a number from 0 to 100. A cell holding only spaces counts as unfilled, and a file that is missing or unreadable reads as 0 rather than as finished. Reads the .csv exactly the way Table From File reads it, so the number in a build gate is the number the game sees.
- **Missing Translation Keys** (`locale: String, path: String, separator: String`) - The list of source strings that language has NOT filled in, in file order - so the Output panel, a debug overlay or an export gate can NAME them instead of only counting them. Empty when the language is finished. Each entry is the first column of its row, which is the string the catalog is keyed by.

### Ui (`res://addons/eventforge/registration/modules/ui_aces.gd`)
UI / menu vocabulary (Control / BaseButton / Range / LineEdit)

#### Triggers
- **On Pressed** - Runs when the player clicks or activates this button.
- **On Toggled** (`toggled_on: bool`) - Runs when a toggle button is switched on or off.

#### Conditions
- **Has Focus** (`target: String`) - True when this control currently holds keyboard focus.
- **Is Button Pressed** (`target: String`) - True while this button is currently pressed or toggled on.
- **Is Button Disabled** (`target: String`) - True when this button is disabled and can't be clicked.
- **Is Checked** (`target: String`) - True while a check box is ticked.

#### Actions
- **Set Focus** (`target: String`) - Gives this control keyboard focus, so input goes to it next.
- **Release Focus** (`target: String`) - Removes keyboard focus from this control.
- **Focus Next** - Moves keyboard focus to the next control in tab order.
- **Focus Previous** - Moves keyboard focus to the previous control in tab order.
- **Set Focus Neighbor** (`side: String, target: String`) - Sets which control gets focus when arrowing in a given direction.
- **Set Anchors Preset** (`preset: String, target: String`) - Snaps a control's anchors to a layout preset like full-rect or center.
- **Override Theme Color** (`name: String, color: String, target: String`) - Overrides one theme color on this control, like its font color.
- **Set Button Disabled** (`disabled: String, target: String`) - Enables or disables a button so it can or can't be clicked.
- **Set Button Pressed** (`pressed: String, target: String`) - Sets a toggle button's pressed state without firing its toggled event.
- **Set Slider Value** (`value: String, target: String`) - Sets a slider, progress bar, or spinbox to a specific value.
- **Set Max Value** (`max: String, target: String`) - Sets the maximum value of a slider, progress bar, or spinbox.
- **Set Field Text** (`value: String, target: String`) - Sets the text shown in a single-line text field.
- **Clear Field** (`target: String`) - Empties a single-line text field of all its text.
- **Set Progress** (`value: String, max: String, target: String`) - Fills a progress bar to a value out of a maximum, both in one row.
- **Show Dialog** (`target: String`) - Opens this dialog in the middle of the screen.
- **Set Master Volume** (`level: String`) - Sets the overall game volume from a 0-to-1 slider value.
- **Set Placeholder** (`value: String, target: String`) - Sets the grey hint text shown in an empty text field.
- **Add Item** (`value: String, target: String`) - Adds one entry to the end of a list.
- **Remove Item** (`index: String, target: String`) - Removes one entry from a list by its position.
- **Select Item** (`index: String, target: String`) - Highlights one entry of a list as the chosen one.
- **Clear List** (`target: String`) - Empties a list of every entry.
- **Set Checked** (`checked: String, target: String`) - Ticks or unticks a check box.
- **Open File Chooser** (`target: String`) - Opens a file chooser in the middle of the screen.
- **Switch To Tab** (`index: String, target: String`) - Shows one tab of a tabbed panel.
- **Append Formatted Text** (`value: String, target: String`) - Adds text to the end of a rich text label without clearing it.
- **Set Tooltip** (`value: String, target: String`) - Sets the little label the pointer shows when it rests on this control.

#### Expressions
- **Button Text** (`target: String`) - Returns the label text currently shown on the button.
- **Value** (`target: String`) - Returns the current value of a slider, progress bar, or spinbox.
- **Value Ratio** (`target: String`) - Returns the value as a 0-to-1 ratio, handy for filling bars.
- **Field Text** (`target: String`) - Returns whatever text the player has typed into the field.
- **Item Text** (`index: String, target: String`) - Returns the text of one entry of a list.

### Vibration (`res://addons/eventforge/registration/modules/vibration_aces.gd`)
Vibration vocabulary (rumble a gamepad, buzz a phone).

#### Conditions
- **Haptic Is Playing** - True while a pattern's pulses are still arriving, or a continuous rumble is running - the guard that stops a second shape being laid over the first.
- **Haptics Can Be Felt** - True when this machine can rumble at all: a pad plugged in, or a phone in a hand. The rows above do nothing quietly where it is false, so this is for the options screen that wants to grey the slider out rather than for guarding every hit.

#### Actions
- **Stop Gamepad Vibration** (`device: int`) - Stops a gamepad rumble that is still running.
- **Vibrate Phone** (`duration_ms: int`) - Buzzes a handheld device (phone / tablet) for a moment. Does nothing on desktop.
- **Haptic** (`pattern: String`) - Plays one haptic shape - a file you own saying how hard, how long, how many times, and the air between the pulses. A pad gets its motors, a phone with no pad gets a buzz as long as the shape, and a machine with neither does nothing at all, quietly. Every amplitude is scaled by the player's own haptic strength first, so a player who cannot bear the rumble turns it off once and keeps the game. Nothing ships: a new haptic pattern opens on a single short tap, and every other shape is made from there.
- **Haptic Emphasis** (`strength: float`) - One short strong knock, with no file behind it - the punctuation mark of the vocabulary: a menu item landing, a lock clicking home, a step of a countdown. The player's haptic strength scales it like everything else.
- **Haptic Continuous Start** (`amplitude: float`) - Starts a rumble that runs until it is stopped - the car on gravel, the drill in the wall, the engine under the seat. Run it again with a different amplitude to change it while it runs; it is ONE call each time, never a call a frame.
- **Haptic Continuous Stop** - Stops a continuous rumble. Safe to run when nothing is running, which is what lets it sit on the row that ends a state without a condition in front of it.
- **Set Haptic Strength** (`percent: String`) - One dial every haptic row multiplies itself by, as a player setting rather than a designer's guess. 0 is off and the rows go quiet without a branch anywhere in the sheet. No Flashing does not touch it - a rumble is not light.

#### Expressions
- **Gamepad Vibration Strength** (`device: int`) - The current rumble strength of a gamepad as a Vector2 (weak, strong motor).
- **Haptic Strength** - The haptic dial as 0 to 1, 1 when nobody has set it - what the options screen's slider reads to know where to start.

### Video (`res://addons/eventforge/registration/modules/video_aces.gd`)
the Video object (playing a film in the layout).

#### Conditions
- **Video Is Playing** (`node: String`) - True while the film is running - false when it is paused, stopped or finished.

#### Actions
- **Set Video** (`node: String, file: String`) - Loads a film into the player. The row names the file, not the folders in front of it.
- **Play Video** (`node: String`) - Starts the film from where it stands.
- **Pause Video** (`node: String, paused: bool`) - Holds the film on its current frame, or lets it run on again.
- **Stop Video** (`node: String`) - Stops the film and rewinds it to the beginning.

### Viewport (`res://addons/eventforge/registration/modules/viewport_aces.gd`)
the knobs of a view (a SubViewport, and the window's own viewport).

#### Actions
- **Set View Size** (`size: Vector2i, target: String`) - How many pixels a view renders. This is the cost of the view: a minimap drawn into a 200 by 120 panel should render 200 by 120, not the whole window and then a squeeze. Whole pixels only, which is what a view is measured in.
- **Share The World (2D)** (`other: String, target: String`) - Points a view at the same 2D world another viewport is already drawing, so it shows the running game rather than an empty stage. This is the line a minimap needs: without it the second view has a world of its own and renders nothing.
- **Share The World (3D)** (`other: String, target: String`) - The 3D twin: points a view at the same 3D world another viewport is drawing, so a rear-view mirror or a security monitor shows the level everybody is standing in rather than an empty one.
- **Save A Still Of A View** (`view: String, path: String`) - Writes what a view is drawing to a PNG file, after waiting for the frame to finish. A photo mode, a level thumbnail, a save-slot picture, the postcard a player shares. The event pauses for the rest of that frame, so keep it off a per-frame trigger.

#### Expressions
- **Mouse Position In View** (`view: String`) - Where the pointer is inside one view, in that view's own pixels. A view has its own coordinate space, so this is the answer an in-world screen or a magnifier needs - the window's own answer is somewhere else entirely.

### Window (`res://addons/eventforge/registration/modules/window_aces.gd`)
Game Window vocabulary (control the OS window from events).

#### Conditions
- **Is Fullscreen** - True while the game is in either fullscreen mode.

#### Actions
- **Go Fullscreen** - Switches the game to borderless fullscreen.
- **Go Windowed** - Switches the game back to a normal window.
- **Go Exclusive Fullscreen** - Switches to exclusive fullscreen (the mode that takes over the whole display).
- **Toggle Fullscreen** - Flips between fullscreen and windowed, for a button or a key such as F11. Godot 4.8 already does this on Alt+Enter.
- **Set Window Size** (`width: int, height: int`) - Resizes the game window to an exact pixel size.
- **Set Window Position** (`x: int, y: int`) - Moves the game window to a position on the screen.
- **Center Window** - Centers the game window on the screen.
- **Set VSync Enabled** (`enabled: bool`) - Turns vertical sync on or off - a common options-menu toggle.
- **Set Max FPS** (`fps: int`) - Caps the frame rate (0 means uncapped).
- **Set Always On Top** (`enabled: bool`) - Keeps the game window above every other window.
- **Minimize Window** - Minimizes the game window to the taskbar.
- **Maximize Window** - Maximizes the game window.
- **Set Anti-aliasing** (`level: String`) - Smooths jagged edges in what this viewport draws. Higher costs more to render, so an options screen usually offers it as a choice.
- **Save Image As** (`image: String, path: String`) - Writes a picture to a PNG file. Pair it with Screenshot to save what the player is looking at.

#### Expressions
- **Screenshot** - A picture of what is on screen right now. Put it in a variable, then Save Image As.
- **Rendered As An Image** (`viewport: String`) - What a viewport is currently drawing, as a picture you can show on a sprite or save.
- **Max FPS** - The current frame-rate cap (0 means uncapped).

### World Look (`res://addons/eventforge/registration/modules/world_look_aces.gd`)
LOOKS: a whole world's appearance, saved as a file and put on in one row.

#### Triggers
- **On World Look Blended** - Runs when a Blend To World Look row finished crossing over, and hands over the look it landed on. The signal is one this sheet declares for itself - add a signal block saying world_look_blended(look) and both halves are ordinary Godot - so the moment the world finished changing becomes something the game can answer: start the scene, let the player move, play the next line.

#### Actions
- **Use World Look** (`node: String, look: String`) - Puts a whole saved world on at once - the fog, the glow, the sky, the colour grading and everything else that lives on an Environment - from a file in the project. The file is deep-copied first, so the look on disk is left exactly as it was saved and the world this scene is wearing is this scene's own: turning the fog up afterwards changes nothing anywhere else. Make a look the ordinary Godot way, by setting a WorldEnvironment up the way you want it and saving its Environment out; nothing is shipped for you.
- **Blend To World Look** (`node: String, look: String, seconds: String`) - Crosses over to a saved world instead of cutting to it. Every number, vector and colour an Environment holds - fog thickness, saturation, exposure, the sky's colours - is walked from where it is now to where the look has it over the seconds asked for. Everything that is a switch or a mode - glow on or off, which tone map, which sky - has nothing in between to walk through, so it is cut all at once at the HALFWAY point, where a cut is least visible. When the walk lands, this node's world_look_blended signal is raised with the look it landed on, which On World Look Blended listens to.

#### Expressions
- **Current World Look** (`node: String`) - The path of the look file this node's world came from, or blank when it is wearing a world nobody named - one built in the scene rather than loaded. Reads what the last Use World Look or Blend To World Look wrote down, which is the only place the answer can come from: the copy a row put on is a copy, and a copy has no file of its own.

### World Place (`res://addons/eventforge/registration/modules/world_place_aces.gd`)
the world-space twins of the verbs that wrote the wrong place.

#### Actions
- **Set World Position** (`pos: String, target: String`) - Places a 2D node at an exact place in the level, whoever its parent is. Set Position measures from the parent instead.
- **Set World Position (3D)** (`pos: String, target: String`) - Teleports a 3D node to an exact place in the level, whoever its parent is. Set Position (3D) measures from the parent instead.
- **Set Position To Another Object** (`other: String`) - Puts a 2D node exactly where another one is in the level - how a spawn point, a socket or a respawn marker is used.
- **Move Toward Position** (`destination: String, speed: String, delta_t: String`) - Glides this frame's share of the way toward a place in the level, never overshooting it. The place is measured in the level, so a node under a moved parent still arrives at it.
- **Apply Pushes** (`friction: String`) - Knockback that decays honestly (the exp form, frame-rate independent) - one row under On Process. The push is worked out in the level's directions and added to the node's place in the level, so it is right under a rotated or scaled parent.
- **Wrap Inside The Screen** - The Asteroids rule: leave the right edge and come back on the left, off the top and back at the bottom. Nothing ever escapes the screen. The node's place in the level is what wraps, so a node under a moved parent wraps at the screen's edges.
- **Wrap Around Scene Horizontally** (`low: String, high: String`) - Sends the object off one side of the scene and back in the other - the arcade wrap. The scene's edges are places in the level, so the node's place in the level is what wraps.
- **Wrap Around Scene Vertically** (`low: String, high: String`) - Sends the object off the top of the scene and back in at the bottom, or the other way round. The scene's edges are places in the level, so the node's place in the level is what wraps.
- **Bound To Scene** (`low: String, high: String`) - Holds the object inside the scene's edges instead of letting it leave - the arcade fence. The scene's edges are places in the level, so the node's place in the level is what is held.
- **Instantiate Safely** (`scene: String, name: String, at: String, parent: String`) - The same spawn as Instantiate, added on the next idle moment instead of right now. Use it inside a collision or body handler: a 2D physics body or area added there makes Godot print an error while the physics server is busy (the node is still added and works), and this row waits for it to finish so nothing is printed. The place is a place in the level, set right after the copy is added, so it lands there whoever the parent is.
- **Instantiate Safely (3D)** (`scene: String, name: String, at: String, parent: String`) - The same 3D spawn as Instantiate (3D), added on the next idle moment instead of right now. Use it inside a collision or body handler: a 2D physics body or area added there makes Godot print an error while the physics server is busy (the node is still added and works), and this row waits for it to finish so nothing is printed. The place is a place in the level, set right after the copy is added, so it lands there whoever the parent is.
- **Instantiate Scene In The World** (`path: String, position: String`) - Loads a scene and drops a copy into the current scene at a place in the level. Instantiate Scene At adds the copy under this node and measures its place from this node instead.
- **Set Control Position** (`pos: String, target: String`) - Places a control inside its parent box, measured from the box's top-left corner. A container or an anchors preset can move it again afterwards.
- **Set Control World Position** (`pos: String, target: String`) - Places a control at an exact place on its canvas, whatever box it sits in. On a CanvasLayer that is moved or scaled that is not the screen's own pixels: World Point For UI gives the number that fits.
- **Set Control Size** (`size: String, target: String`) - Sets how big a control is, in pixels. A container, or anchors that stretch it, can override the size afterwards.

#### Expressions
- **Get X** (`target: String`) - Returns the X of the node's place inside its parent, in pixels.
- **Get World X** (`target: String`) - Returns the X of the node's place in the level, whoever its parent is.
- **Get Y** (`target: String`) - Returns the Y of the node's place inside its parent, in pixels.
- **Get World Y** (`target: String`) - Returns the Y of the node's place in the level, whoever its parent is.
- **Get World Position** (`target: String`) - Returns the node's place in the level as a Vector2, whoever its parent is.
- **Get X (3D)** (`target: String`) - Returns the X of the node's place inside its parent.
- **Get World X (3D)** (`target: String`) - Returns the X of the node's place in the level, whoever its parent is.
- **Get Y (3D)** (`target: String`) - Returns the Y of the node's place inside its parent.
- **Get World Y (3D)** (`target: String`) - Returns the Y of the node's place in the level, whoever its parent is.
- **Get Z (3D)** (`target: String`) - Returns the Z of the node's place inside its parent.
- **Get World Z (3D)** (`target: String`) - Returns the Z of the node's place in the level, whoever its parent is.
- **Get World Position (3D)** (`target: String`) - Returns the node's place in the level as a Vector3, whoever its parent is.
