# @ace_tags(movement, platformer, ai, pathfinding, patrol between objects, hazard from object, portal from objects, regenerate region, elevator stop, moving platform)
# @ace_category("Platformer Pathfinding")
# @ace_expose_all(node)
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/platformer_pathfinding/icon.svg")
class_name PlatformerPathfinding
extends Node
## Jump-aware navigation for 2D platformers: builds a jump graph from your TileMapLayer so an enemy can actually chase through the level - walking where walking works and jumping where a jump is needed. Attach as a sibling of PlatformerMovement, build the graph once, and call Find Path To; jump reach is derived from the movement pack's real physics and the agent is driven through its ai_move_axis seam.
##
## Changes on its parent: global_position, velocity, move_and_slide().

# @ace_hidden
## The node this behavior acts on. Empty: its parent.
@export var acts_on: CharacterBody2D = null

## The node this behavior acts on (Acts on, or else its parent). Required host: CharacterBody2D.
var host: CharacterBody2D = null

func _enter_tree() -> void:
	host = acts_on if acts_on != null else get_parent() as CharacterBody2D
	if host == null:
		push_warning("Platformer Pathfinding needs a CharacterBody2D: put it under one, or set Acts on. This one is at " + str(get_path()) + ".")

# @ace_trigger
# @ace_name("On Portal Taken")
signal portal_taken
# @ace_trigger
# @ace_name("On Waypoint Stuck")
signal waypoint_stuck
# @ace_trigger
# @ace_name("On Repath")
signal repathed
# @ace_trigger
# @ace_name("On Hazard Entered")
signal hazard_entered
# @ace_trigger
# @ace_name("On Path Found")
signal path_found
# @ace_trigger
# @ace_name("On Path Failed")
signal path_failed
# @ace_trigger
# @ace_name("On Path Complete")
signal path_complete
# @ace_trigger
# @ace_name("On Waypoint Reached")
signal waypoint_reached
# @ace_trigger
# @ace_name("On Nav Graph Built")
signal nav_graph_built
# @ace_trigger
# @ace_name("On Portal Entered")
## Fires when the agent reaches a portal's entrance, BEFORE the portal moves it. Call Pause At
## Portal here to play a door animation first; Current Portal Id names the portal.
signal portal_entered
# @ace_trigger
# @ace_name("On Jump Toward Launched")
## Fires when Jump Toward actually leaves the ground. Jump Toward Target is the aimed point.
signal jump_toward_launched
# @ace_trigger
# @ace_name("On Patrol End Reached")
## Fires each time a patrolling agent reaches one end of its platform, before it turns.
signal patrol_end_reached
# @ace_trigger
# @ace_name("On Patrol Dwell Started")
## Fires when a patrolling agent starts waiting at an end (not fired for a dwell of 0).
signal patrol_dwell_started
# @ace_trigger
# @ace_name("On Patrol Dwell Finished")
## Fires when the wait at a patrol end is over and the agent turns; Patrol Direction already
## reads the new direction inside it.
signal patrol_dwell_finished
# @ace_trigger
# @ace_name("On Node Side Reached")
## Fires when a Find Path To Node Side route arrives beside the node; Reached Side says which.
signal node_side_reached
# @ace_trigger
# @ace_name("On Nav Graph Cleared")
## Fires when Clear Nav Graph drops the graph and the obstacle map.
signal nav_graph_cleared

## Drive the sibling PlatformerMovement automatically. Off = paths still compute; read Path Move Axis / Path Wants Jump and steer yourself.
@export var auto_control: bool = true
## How close (px, horizontally) counts as reaching a waypoint.
@export var arrive_distance: float = 10.0
## The furthest safe drop (px) the graph will route through. Negative = no limit.
@export var max_fall_distance: float = 320.0
## Max jump height in px (0 = derive it from the sibling PlatformerMovement's jump_velocity/gravity).
@export var jump_height_override: float = 0.0
## Max jump distance in px (0 = derive it from the sibling PlatformerMovement's speed and air time).
@export var jump_distance_override: float = 0.0
## Draw the active path as a line in the world.
@export var debug_draw: bool = false
## Release jump at the height each gap needs; off makes every jump full height.
@export var variable_jump: bool = true
## Patrol discipline: routes may only WALK - no jumps, no portals, and no drops beyond Ledge Leniency. The agent stays on its platform.
@export var ledge_restriction: bool = false
## With Ledge Restriction on, drops up to this many pixels are still allowed (0 = no drops at all).
@export var ledge_leniency: float = 0.0
## relaxed: jump as soon as a jump leg starts. strict: walk onto the exact takeoff spot first - slower but precise on tight arcs.
@export_enum("relaxed", "strict") var jump_positioning: String = "relaxed"
## Seconds after leaving a ledge during which an AI jump still fires.
@export var coyote_time: float = 0.12
## While following a node (Find Path To Node), how often the route may refresh. Also the cooldown between drift re-routes.
@export var repath_interval: float = 0.5
## The route only refreshes when the followed node has moved at least this many pixels from where the current path was aimed.
@export var repath_threshold: float = 24.0
## No progress toward the current waypoint for this long fires On Waypoint Stuck and re-routes from wherever the agent actually is.
@export var stuck_timeout: float = 1.5
## No movement sibling? The built-in fallback driver moves the CharacterBody2D itself at this speed.
@export var fallback_move_speed: float = 200.0
## The fallback driver's jump velocity (negative = up). Also sizes jump arcs when nothing can be derived.
@export var fallback_jump_velocity: float = -400.0
## The fallback driver's gravity.
@export var fallback_gravity: float = 980.0
## Off = the agent freezes with its route, graph and settings kept, and route requests are ignored until it is switched back on (Set Enabled).
@export var nav_enabled: bool = true
## How routes are picked: balanced, shortest, safest, ground hugging, no falling or walk only.
@export_enum("balanced", "shortest", "safest", "ground_hugging", "no_falling", "walk_only") var path_strategy: String = "balanced"
## Drop the in-between waypoints of a straight walk so the agent walks the stretch in one leg.
@export var smooth_paths: bool = true
## The most nodes one route search may expand before it gives up (Path Fail Reason max_nodes_reached). Raise it for very large levels.
@export var max_search_nodes: int = 2000
## Jumps and falls that land more than this many pixels lower are left out of routes (fall damage, heavy units). -1 = no limit.
@export var max_traversal_drop: float = -1.0
## Knocked more than this many pixels off the leg it is walking, the agent re-plans from where it is (fires On Repath). 0 = off.
@export var drift_repath_distance: float = 0.0
## When the movement sibling has max_jumps of 2 or more, build DOUBLE JUMP links to ledges a single jump cannot reach.
@export var double_jump_links: bool = true
## Every hazard is surrounded by a danger buffer this many pixels wide: links through it cost more, so routes keep their distance.
@export var hazard_margin: float = 0.0
## How much more a link through a non-deadly hazard (or a hazard's margin) costs than a clean one.
@export var danger_cost_multiplier: float = 4.0
## A route asked for before any graph exists builds one from the first TileMapLayer with physics in the running scene.
@export var auto_build: bool = true
## Agents with the same tag share one map, which ends with its level; empty keeps this agent's own.
@export var map_tag: String = ""
## Cell size in pixels for a map with no TileMapLayer (Create Obstacle Map, Load Obstacle Map JSON). A tilemap's own tile size always wins.
@export var grid_cell_size: float = 32.0
## Agents routing to the same spot each claim a landing node; later arrivals take the nearest free node beside it instead of stacking.
@export var crowd_arrivals: bool = false
## Routes pay extra for the cells other agents stand on or are about to walk, so agents fan out over different ways.
@export var multi_agent_avoidance: bool = false
## Personal space in pixels for an agent with no route: closer than this to another agent on the same map, it steps away - never off a ledge. 0 = off.
@export var idle_separation: float = 0.0
## Seconds an agent rests after giving up on idle separation (a crowd too dense to spread).
@export var separation_cooldown: float = 5.0
## Seconds an agent keeps trying to separate before it gives up and rests.
@export var separation_give_up_time: float = 2.0
## Draw every node and link of the graph in the world, links coloured by kind (walk, jump, fall, portal...).
@export var debug_draw_graph: bool = false
## Print each route found (waypoints, cost) and each failure with its reason to the Output panel.
@export var debug_log: bool = false
## Notice tiles painted or erased at run time: about 2000 tiles are compared per tick and only the changed area is rescanned. Off = call Regenerate Region.
@export var watch_tile_edits: bool = false
## Milliseconds of each physics frame a nav graph build may use; a big level builds a little per frame, a small one at once. 0 = build it all in one call.
@export var build_budget_ms: float = 4.0
## Plan jumps that only land with a running start, and have the agent back up along the runway and run at them. Off = every jump leaves from a standstill.
@export var run_up_jumps: bool = true
## A hazard added from a node covers every place the node has moved through, not only where it is now. Off = it covers where it is.
@export var hazards_cover_travel: bool = false
## Open tiles an agent wants above the ground. A taller body always gets what it needs. 1 lets a body shorter than one tile use one tile tunnels.
@export_range(1, 8, 1) var headroom: int = 2
## Re-plans without getting a tile closer before the agent gives up. 0 never gives up.
@export var give_up_after: int = 0

# --- Choices (the words the choice parameters take; saved scenes keep them) ---
## The word nearest.
const MODE_NEAREST := "nearest"
## The word reach.
const MODE_REACH := "reach"
## The word relaxed.
const MODE_RELAXED := "relaxed"
## The word strict.
const MODE_STRICT := "strict"
## Areas.
const KIND_AREAS := "areas"
## Tiles.
const KIND_TILES := "tiles"
## From nodes.
const KIND_FROM_NODES := "from_nodes"
## Crushers.
const KIND_CRUSHERS := "crushers"
## The word balanced.
const STRATEGY_BALANCED := "balanced"
## The word shortest.
const STRATEGY_SHORTEST := "shortest"
## The word safest.
const STRATEGY_SAFEST := "safest"
## The word ground_hugging.
const STRATEGY_GROUND_HUGGING := "ground_hugging"
## The word no_falling.
const STRATEGY_NO_FALLING := "no_falling"
## The word walk_only.
const STRATEGY_WALK_ONLY := "walk_only"
## Jump height (pixels).
const LIMIT_JUMP_HEIGHT := "jump_height"
## Jump distance (pixels).
const LIMIT_JUMP_DISTANCE := "jump_distance"
## Max fall (pixels).
const LIMIT_MAX_FALL := "max_fall"
## Headroom (tiles).
const LIMIT_HEADROOM := "headroom"
## The word left.
const DIRECTION_LEFT := "left"
## The word right.
const DIRECTION_RIGHT := "right"
## The word any.
const DIRECTION_ANY := "any"
## The word any.
const SIDE_ANY := "any"
## The word left.
const SIDE_LEFT := "left"
## The word right.
const SIDE_RIGHT := "right"
## The word distance.
const SETTING_DISTANCE := "distance"
## The word cooldown.
const SETTING_COOLDOWN := "cooldown"
## The word give_up_time.
const SETTING_GIVE_UP_TIME := "give_up_time"
## The word nearest.
const WHICH_NEAREST := "nearest"
## The word furthest.
const WHICH_FURTHEST := "furthest"
## The word solid.
const STATE_SOLID := "solid"
## The word clear.
const STATE_CLEAR := "clear"
## The word jump_thru.
const STATE_JUMP_THRU := "jump_thru"
## The word slope_left.
const STATE_SLOPE_LEFT := "slope_left"
## The word slope_right.
const STATE_SLOPE_RIGHT := "slope_right"
## The word jump_thru_slope_left.
const STATE_JUMP_THRU_SLOPE_LEFT := "jump_thru_slope_left"
## The word jump_thru_slope_right.
const STATE_JUMP_THRU_SLOPE_RIGHT := "jump_thru_slope_right"
## The word slope.
const STATE_SLOPE := "slope"
## The word instant.
const KIND_INSTANT := "instant"
## The word gradual.
const KIND_GRADUAL := "gradual"

## The version written into an exported obstacle map, and the newest one this behaviour reads.
const OBSTACLE_MAP_VERSION: int = 1
## Set Tile Hazard word: no hazard on the cell.
const HAZARD_CLEAR: String = "clear"
## Set Tile Hazard word: a costly cell routes pay extra to cross.
const HAZARD_DANGER: String = "danger"
## Set Tile Hazard word: a cell routes never cross.
const HAZARD_DEADLY: String = "deadly"
## Set Patrol Setting word: seconds to wait at each end or marker.
const PATROL_DWELL_TIME: String = "dwell_time"
## Set Patrol Setting word: pixels to turn short of each platform edge.
const PATROL_EDGE_DISTANCE: String = "edge_distance"
## Set Patrol Setting word: random seconds added to or taken from each wait.
const PATROL_DWELL_VARIATION: String = "dwell_variation"
## Set Patrol Setting word: percent of the run speed while a patrol walks.
const PATROL_SPEED: String = "speed"
## Set Patrol Setting word: seconds a cancelled patrol waits before it starts again.
const PATROL_RESUME_AFTER: String = "resume_after"
## Set Patrol Option word: turn round when another agent stands in the way.
const PATROL_TURN_AT_AGENTS: String = "turn_at_agents"
## Set Patrol Option word: turn round before stepping somewhere more hazardous.
const PATROL_TURN_BEFORE_DANGER: String = "turn_before_danger"
## Start Patrol Between Markers order: 1, 2, 3, 2, 1.
const PATROL_ORDER_PING_PONG: String = "ping_pong"
## Start Patrol Between Markers order: 1, 2, 3, 1, 2, 3.
const PATROL_ORDER_LOOP: String = "loop"
## Tile state: a one-way slope that rises to the right, walkable from above and passable from below.
const TILE_JUMP_THRU_SLOPE_LEFT: String = "jump_thru_slope_left"
## Tile state: a one-way slope that rises to the left, walkable from above and passable from below.
const TILE_JUMP_THRU_SLOPE_RIGHT: String = "jump_thru_slope_right"
## Graph build step: reading the painted tiles of the map.
const BUILD_SCAN: int = 0
## Graph build step: adding the cells scanned from collision bodies.
const BUILD_BODIES: int = 1
## Graph build step: applying the hand-set tile states.
const BUILD_OVERRIDES: int = 2
## Graph build step: marking the cells that stop a body.
const BUILD_BLOCKING: int = 3
## Graph build step: finding the standable cells.
const BUILD_NODES: int = 4
## Graph build step: joining the standable cells with links.
const BUILD_LINKS: int = 5
## Graph build step: nothing left to do.
const BUILD_DONE: int = 6
## Link pass: walks to the cells beside a cell.
const LINK_PASS_WALK: int = 0
## Link pass: jumps and falls.
const LINK_PASS_JUMP: int = 1
## Link pass: double jumps.
const LINK_PASS_DOUBLE_JUMP: int = 2
## Link pass: jumps after running off a ledge.
const LINK_PASS_COYOTE: int = 3
## Link pass: drops through a one-way platform.
const LINK_PASS_FALL_THROUGH: int = 4
## Link pass: jumps of other agents on the map tag that this one cannot make.
const LINK_PASS_MATES: int = 5
## How many link passes there are; every cell gets each pass before the next one starts.
const LINK_PASS_COUNT: int = 6
## What a jump that scrapes a wall or ceiling on the way costs more than a clean one.
const LINK_SCRAPE_COST: float = 2.0
## A jump size that no flight lands: it is left out without looking at the tiles.
const LANDING_NEVER: int = 1
## A jump size that some flight lands: the tiles around the takeoff decide.
const LANDING_SOMETIMES: int = 2
## How many physics ticks a simulated jump is followed before it counts as never landing.
const FLIGHT_TICKS: int = 240
## The longest running start, in cells, a jump may ask for.
const RUN_UP_CELLS: int = 6
## Seconds a running start may take before the host gives up on it and just jumps.
const RUN_UP_TIME_LIMIT: float = 4.0

## The settings a row can change, which a save state carries.
const SAVED_SETTINGS: PackedStringArray = ["auto_control", "path_strategy", "nav_enabled", "jump_height_override", "jump_distance_override", "max_fall_distance", "headroom", "max_traversal_drop", "drift_repath_distance", "ledge_restriction", "ledge_leniency", "jump_positioning", "coyote_time", "repath_interval", "repath_threshold", "run_up_jumps", "crowd_arrivals", "multi_agent_avoidance", "idle_separation", "separation_cooldown", "separation_give_up_time", "hazard_margin", "hazards_cover_travel"]

## Which flight this is: a single jump (0), a double jump pressed again at the top (1) or a leap after running off a ledge (2).
const FLIGHT_JUMP: int = 0

## The double jump flight.
const FLIGHT_DOUBLE: int = 1

## The coyote jump flight.
const FLIGHT_COYOTE: int = 2

## The link kind of each of those flights.
const LEAP_KINDS: PackedStringArray = ["jump", "double_jump", "coyote_jump"]

## Share of the coyote window spent running past a ledge before the leap (less when the window is long).
const COYOTE_LEAP: float = 0.8
## The bottom of a body is drawn in by this many pixels when it is checked against the tiles, so standing on a floor is not hitting it.
const FLIGHT_SKIN: float = 1.0
## A body's sides and top are grown by this many pixels when a flight is checked against the tiles, so one that only just clears a corner is not clean.
const FLIGHT_MARGIN: float = 3.0
## What a flight that never lands over its cell is: shared, so a jump that cannot be made costs nothing to remember.
const FLIGHT_NEVER: Dictionary = {"lands": false, "swept": [], "enters": {}, "tops": []}
## How many sets of movement numbers keep their flights before the oldest are dropped all at once.
const FLIGHT_TABLES_KEPT: int = 8
## How far ahead, in seconds, an agent looks for a crusher on its way and holds back when the way is not clear.
const CRUSHER_LOOKAHEAD: float = 0.8
## The time between the moments checked while an agent crosses a crusher's lane, in seconds.
const CRUSHER_STEP: float = 0.05
## Seconds an agent waits for one crusher before it stops waiting and goes on.
const CRUSHER_WAIT_LIMIT: float = 30.0
## How many physics ticks of a crusher's movement are kept to learn its cycle from.
const CRUSHER_TRAIL_TICKS: int = 600
## A crusher is not taken to be at the same point of its cycle again until it has been this many ticks away from it.
const CRUSHER_MIN_CYCLE_TICKS: int = 15
## One link out of a cell in the search graph.
class NavEdge extends RefCounted:
	## The cell the link leads to.
	var to: Vector2i = Vector2i.ZERO
	## What kind of link it is: walk, jump, double_jump, coyote_jump, fall, fall_through, portal, portal_gradual or platform.
	var kind: String = "walk"
	## What the router pays to take the link, before the Path Strategy re-prices an airborne one.
	var cost: float = 1.0
	## The id of the portal that made this link; -1 when it is not a portal link.
	var portal_id: int = -1
	## The moving platform that carries this link; -1 when it is not a platform link.
	var ride_id: int = -1
	## How many cells of running start the jump needs behind its takeoff cell; 0 for a jump from a standstill and for every other kind.
	var run_up: int = 0
	## True when the jump is flown holding the button the whole way (letting go early would shorten it too much to land).
	var hold_jump: bool = false

## One stop on the active route.
class NavWaypoint extends RefCounted:
	## Where the host heads for, in pixels.
	var world: Vector2 = Vector2.ZERO
	## What the host does to get here: walk, jump, double_jump, coyote_jump, fall, fall_through, portal, portal_gradual or platform.
	var action: String = "walk"
	## The graph cell this stop stands for.
	var cell: Vector2i = Vector2i.ZERO
	## The id of the portal this stop enters; -1 when it is not a portal stop.
	var portal_id: int = -1
	## The moving platform that carries the host to this stop; -1 when it is not a platform stop.
	var ride_id: int = -1
	## How many cells of running start the jump to this stop needs (0 for none).
	var run_up: int = 0
	## True when the jump to this stop is flown holding the button the whole way.
	var hold_jump: bool = false

## One registered portal: a link between two spots that survives a regenerate.
class NavPortal extends RefCounted:
	## The instance id of the agent that registered it.
	var by: int = 0
	## The instance id of the tile layer that agent built its graph from; 0 while it has built none.
	var level: int = 0
	## The id Add Portal handed out.
	var id: int = 0
	## Where the portal is entered, in pixels.
	var from: Vector2 = Vector2.ZERO
	## Where the portal comes out, in pixels.
	var to: Vector2 = Vector2.ZERO
	## True when the portal can be taken in both directions.
	var both: bool = false
	## "instant" blinks across; "gradual" carries the host at its speed.
	var type: String = "instant"
	## Scales the cost of taking the portal in a route.
	var cost: float = 1.0
	## Pixels per second a gradual portal carries the host.
	var speed: float = 100.0
	## Comma-separated tags the portal answers to; empty for none.
	var tag: String = ""
	## True when a route may take the portal through a deadly hazard.
	var ignore_hazards: bool = false
	## The node the entrance follows; it may be freed from outside, so it is checked before use.
	var from_node: Node2D = null
	## True when the entrance follows from_node (a freed node reads as null, so the flag remembers).
	var from_follows: bool = false
	## The node the exit follows.
	var to_node: Node2D = null
	## True when the exit follows to_node.
	var to_follows: bool = false
	## Where the entrance was when the graph was last linked, so a node that creeps does not relink every tick.
	var linked_from: Vector2 = Vector2.ZERO
	## Where the exit was when the graph was last linked.
	var linked_to: Vector2 = Vector2.ZERO
	## True once an end with no ground near it has been reported.
	var warned: bool = false

## One stop of an elevator group: a fixed spot, or a node the stop follows.
class NavStop extends RefCounted:
	## The instance id of the agent that registered it.
	var by: int = 0
	## The instance id of the tile layer that agent built its graph from; 0 while it has built none.
	var level: int = 0
	## The stop's position when it was added.
	var at: Vector2 = Vector2.ZERO
	## The node the stop follows, or null for a fixed stop.
	var node: Node2D = null
	## The portals that lead to or from this stop.
	var portal_ids: Array[int] = []

## One registered hazard: a rectangle, a circle, a circle that follows a node, the collision
## shape of a node, or one painted cell.
class NavHazard extends RefCounted:
	## The instance id of the agent that registered it.
	var by: int = 0
	## The instance id of the tile layer that agent built its graph from; 0 while it has built none.
	var level: int = 0
	## The id Add Hazard handed out.
	var id: int = 0
	## "rect", "circle", "tracked", "shape" (a node's collision shapes) or "tile" (one cell).
	var kind: String = "rect"
	## The covered area of a rect, shape or tile hazard, in pixels. A shape hazard refreshes it
	## from its node every tick.
	var rect: Rect2 = Rect2()
	## The cell a tile hazard covers.
	var cell: Vector2i = Vector2i.ZERO
	## Where a shape hazard's node was when its bounds were last read.
	var seen_at: Transform2D = Transform2D()
	## The middle of a circle hazard, in pixels.
	var center: Vector2 = Vector2.ZERO
	## The reach of a circle or tracked hazard, in pixels.
	var radius: float = 0.0
	## The node a tracked hazard follows; it may be freed from outside, so it is checked before use.
	var node: Node = null
	## True when a route may never cross the hazard; false makes it a costly danger.
	var deadly: bool = false
	## True when the hazard covers everything its node has moved through, not only where the node is now.
	var sweep: bool = false
	## True when the range it covers was given (Set Hazard Travel) and is not learned from the node's movement.
	var fixed: bool = false
	## True for a crusher: a moving obstacle an agent waits out as well as keeps away from.
	var crusher: bool = false
	## The group that added it (Add Hazard Group); empty for a hazard added by hand.
	var group: String = ""
	## How long the node has stood still, in seconds.
	var rest: float = 0.0
	## The longest it has rested before moving on again, in seconds.
	var longest_rest: float = 0.0
	## The area the node's shapes cover right now (rect is the whole range when the hazard sweeps).
	var live: Rect2 = Rect2()
	## Where the node's origin was at the last read.
	var last_origin: Vector2 = Vector2.ZERO
	## The two furthest-apart origins seen: the ends of the node's travel.
	var end_a: Vector2 = Vector2.ZERO
	## The other end of the node's travel.
	var end_b: Vector2 = Vector2.ZERO
	## True once end_a and end_b have a first position.
	var ends_ready: bool = false
	## How fast the node moves right now, in pixels per second.
	var velocity: Vector2 = Vector2.ZERO
	## The fastest the node has been seen moving, in pixels per second.
	var top_speed: float = 0.0
	## Where the node's origin was on each of the last physics ticks, oldest first (kept for a crusher, to replay its cycle).
	var trail: PackedVector2Array = PackedVector2Array()
	## The physics frame the trail was last added to, so several agents sharing a map add one point a tick.
	var trail_frame: int = -1
	## How many ticks one cycle of the node's movement takes, once the trail shows a whole one; 0 until then.
	var cycle: int = 0
	## The physics frame the cycle was last worked out on.
	var cycle_frame: int = -1

## A platform being watched while it moves, until one trip there and back tells where its two ends are.
class NavLearn extends RefCounted:
	## The platform; it may be freed from outside, so it is checked before use.
	var node: Node2D = null
	## The two furthest-apart points seen so far: the ends of its travel.
	var end_a: Vector2 = Vector2.ZERO
	## The other end of its travel.
	var end_b: Vector2 = Vector2.ZERO
	## Where it was at the last look.
	var last: Vector2 = Vector2.ZERO
	## The direction of its travel, fixed once it has moved a tile; zero until then.
	var axis: Vector2 = Vector2.ZERO
	## Which way along that direction it is heading: 1, -1 or 0 before it has moved.
	var heading: int = 0
	## How far it has moved against its heading since it last moved with it.
	var against: float = 0.0
	## How many times it has turned round.
	var reversals: int = 0

## One registered moving platform: the node and the two ends of its travel.
class NavRide extends RefCounted:
	## The platform node; it may be freed from outside, so it is checked before use.
	var node: Node2D = null
	## One end of the platform's travel, in pixels.
	var a: Vector2 = Vector2.ZERO
	## The other end of the platform's travel, in pixels.
	var b: Vector2 = Vector2.ZERO
	## The number its links and the stops of a route carry.
	var id: int = 0
	## Where the deck's top left corner is, measured from the node's origin.
	var offset: Vector2 = Vector2.ZERO
	## The deck's width and height in pixels.
	var size: Vector2 = Vector2.ZERO
	## The cells a body boards and leaves from while the deck is at end a.
	var cells_a: Array[Vector2i] = []
	## The cells a body boards and leaves from while the deck is at end b.
	var cells_b: Array[Vector2i] = []
	## True once a missing boarding cell has been reported.
	var warned_ends: bool = false
	## True once a stop too short to board has been reported.
	var warned_time: bool = false
	## The physics frame the deck was last looked at, so several agents count one tick once.
	var seen_frame: int = -1
	## Where the deck was at that look.
	var seen_at: Vector2 = Vector2.ZERO
	## Seconds of watching so far.
	var watched: float = 0.0
	## How long the deck has stood where it is, in seconds.
	var still: float = 0.0
	## True once the deck has been seen moving, so the next stop is seen from its start.
	var moved: bool = false
	## How long the deck stands at end a, in seconds, from a stop watched start to end; -1 until then.
	var dwell: float = -1.0
	## The same for end b, since a deck may rest longer at one end than at the other.
	var dwell_b: float = -1.0
	## True once a stop too short to get off has been reported.
	var warned_exit: bool = false
	## Where and when each stop was seen to begin, to time one whole cycle.
	var arrivals: Array[Vector3] = []
	## Seconds from one stop to the next one at the same spot; 0 until seen.
	var cycle: float = 0.0

## A pending request to stand on one side of a node.
class NavSideRequest extends RefCounted:
	## The node to stand beside; it may be freed from outside, so it is checked before use.
	var node: Node = null
	## Which side: -1 left, 1 right.
	var side: int = 1
	## The spot the route is aimed at, in pixels.
	var spot: Vector2 = Vector2.ZERO

## The cells one scanned collision body covers, remembered so it can be read again or taken out.
class NavScan extends RefCounted:
	## The body the cells came from.
	var node: Variant = null
	## Where the body was when it was scanned.
	var at: Vector2 = Vector2.ZERO
	## Cell to "solid", "jump_thru" or a slope word.
	var cells: Dictionary = {}
	## True when any of the cells is a jump-through platform, which a solid cell read later replaces.
	var platforms: bool = false
	## True once the body has moved away: its cells are off the map until it is read again.
	var gone: bool = false

## What every agent on one map tag shares: the graph, the obstacle edits, the portals, the hazards and the platforms.
class NavSharedMap extends RefCounted:
	## The grid the shared graph was built over.
	var grid_id: int = 0
	## Standable cells.
	var nodes: Dictionary = {}
	## Links out of each cell.
	var edges: Dictionary = {}
	## Obstacle map the last build read.
	var states: Dictionary = {}
	## Cells that stop a body.
	var blocking: Dictionary = {}
	## Every cell holding anything.
	var blocking_down: Dictionary = {}
	## Hand-set tile states.
	var overrides: Dictionary = {}
	## Tile states scanned from collision bodies.
	var bodies: Dictionary = {}
	## What each scanned body covers, by the body's instance id.
	var scans: Dictionary = {}
	## Tile layers read on top of the first one.
	var layers: Array[TileMapLayer] = []
	## Registered portals.
	var portals: Array[NavPortal] = []
	## Registered hazards.
	var hazards: Array[NavHazard] = []
	## Registered moving platforms.
	var platforms: Array[NavRide] = []
	## Groups treated as hazards: group name -> deadly.
	var hazard_groups: Dictionary = {}
	## The physics frame the groups are next looked through, so several agents look once.
	var group_frame: int = 0
	## Elevator groups: group name -> stops (a position, or a node the stop follows).
	var elevators: Dictionary = {}
	## The id the next portal added on this map gets, so two agents never hand out the same one.
	var next_portal_id: int = 1
	## The id the next hazard added on this map gets.
	var next_hazard_id: int = 1
	## How many open cells above the floor the shared graph was built for: the smallest of its builders'.
	var headroom: int = 0
	## True while one agent is still building the graph over several frames.
	var building: bool = false
	## The instance id of the agent building it.
	var builder_id: int = 0
	## The instance id of the node the store belongs to (its first tile layer, or the parent of the
	## agent that made it); 0 when there is none. The store ends with that node.
	var anchor_id: int = 0
	## True once the anchor has been in the scene tree, so leaving it means the level is gone.
	var anchor_in_tree: bool = false
	## True when the map is a grid without tiles; the next fields then say which.
	var custom: bool = false
	## Width and height of that grid in cells.
	var custom_size: Vector2i = Vector2i.ZERO
	## Where it starts, in pixels.
	var origin: Vector2 = Vector2.ZERO
	## The size of its cells in pixels.
	var cell_size: float = 32.0
	## The instance id of the agent that made it.
	var creator_id: int = 0
	## The movement numbers the links were built with ("mixed" for those of several agents).
	var moves: String = ""
	## How far the agents whose jumps are in the links can jump, across and up, in pixels.
	var reaches: Array[Vector4] = []
	## The instance ids of the agents that have asked for a route here.
	var jumpers: Dictionary = {}
	## Tile layers the tag has moved on from: what was registered for one goes when it is freed.
	var left_levels: Array[int] = []
	## True once a second grid of another cell size has been reported.
	var warned_cell_size: bool = false
	var cell_width: float = 0.0
	## Blocks of cells changed by Set Tile State and not rebuilt yet: block -> the cells changed in it.
	var dirty: Dictionary = {}
	## Standing cells whose links are still to be made again, and the areas they belong to.
	var relink: Dictionary = {}
	var relink_areas: Array[Rect2i] = []

# --- Internal state (the graph lives per agent, or per map tag when one is set) ---
## The tile map the route is searched over.
var _tilemap: TileMapLayer = null
## Further tile layers read into the same map, in order.
var _extra_layers: Array[TileMapLayer] = []
## What each scanned collision body covers, by the body's instance id (NavScan).
var _scans: Dictionary = {}
## Seconds since the scanned bodies were last looked at.
var _scan_clock: float = 0.0
## The platformer movement behaviour that carries out the route.
var _movement: Node = null
## True once the warning about a tilted gravity has been printed.
var _gravity_angle_warned: bool = false
## True once the movement sibling has been checked for the members this behaviour drives.
var _movement_members_checked: bool = false
## Members this behaviour drives on the movement sibling without asking first; a sibling lacking one is reported once, not refused.
const MOVEMENT_MEMBERS: PackedStringArray = ["jump_velocity", "gravity", "ai_controlled", "ai_move_axis"]
## Standable cells (the cell the agent's feet occupy) -> true.
var _nodes: Dictionary = {}
## Links out of each cell: cell -> Array of NavEdge.
var _edges: Dictionary = {}
## Cells that stop a body (solid ground and slopes), for the arc clearance test.
var _blocking: Dictionary = {}
## Every cell holding anything, for the clearance test of a drop (it lands on a jump-through floor too).
var _blocking_down: Dictionary = {}
## The obstacle map the last build read: cell -> "solid" / "jump_thru" / "slope_left" / "slope_right" or a one-way slope word. Clear cells are simply absent.
var _states: Dictionary = {}
## Hand-set tile states (Set Tile State, Load Obstacle Map JSON) layered over the scan; they survive Regenerate. "clear" erases whatever the scan found.
var _tile_overrides: Dictionary = {}
## Tile states scanned from collision bodies (Scan Collision Bodies); they survive Regenerate.
var _body_states: Dictionary = {}
## True when the map is a tilemap-less grid made by Create Obstacle Map or Load Obstacle Map JSON.
var _custom_grid: bool = false
## Width and height in tiles of the tilemap-less grid.
var _custom_size: Vector2i = Vector2i.ZERO
## Where the tile grid starts, in pixels.
var _grid_origin: Vector2 = Vector2.ZERO
## The width of a cell of a grid without tiles when it is not square (0 = square).
var _grid_cell_width: float = 0.0
## True once a turned layer has been reported.
var _warned_turned: bool = false
## The active path, one NavWaypoint per stop.
var _path: Array[NavWaypoint] = []
## Which point of the route the host is heading for.
var _path_index: int = 0
## True once the host has jumped on the current leg.
var _jumped_this_segment: bool = false
## True once the jump button has been let go to cut the jump short.
var _jump_released: bool = false
## Upward speed at which the jump is cut short.
var _jump_release_velocity: float = 0.0
## True once the double jump has been used on the current leg.
var _second_jump_done: bool = false
## True once the host has dropped through a platform on the current leg.
var _dropped_this_segment: bool = false
## True while the host is off the floor on a jump, drop or fall leg, so the next floor contact can be judged.
var _awaiting_landing: bool = false
## The jumps, drops and falls (from tile, to tile) that came down somewhere else since they were last made.
var _missed_legs: Dictionary = {}
## Counts every route the router has built, so a handler that asks for a new route while an old step is running can tell.
var _route_serial: int = 0
## A route asked for while a gradual portal carried the host; it runs the moment the portal is done.
var _held_goal: Vector2 = Vector2.ZERO
## How the held route treats an unreachable goal.
var _held_mode: String = "nearest"
## True while a route is held for the end of a portal.
var _held: bool = false

## A loaded save state still to be carried out: its route, follow or patrol starts once the graph is there.
var _loaded: Dictionary = {}
## Horizontal input the route asks for this frame, from -1 to 1.
var _move_axis: float = 0.0
## Line drawn along the route when debug drawing is on.
var _debug_line: Line2D = null
## Node that draws the whole search graph when debug drawing is on.
var _debug_graph: Node2D = null
## Registered portals - they survive regenerate.
var _portals: Array[NavPortal] = []
## Id given to the next portal that is added.
var _next_portal_id: int = 1
## Id of the portal used most recently; -1 when none.
var _last_portal_id: int = -1
## Elevator groups: group name -> Array of NavStop.
var _elevator_stops: Dictionary = {}
## Portal execution: the portal being taken, whether the sheet paused it, and the gradual move.
var _current_portal: NavPortal = null
## Where the host comes out of the portal it is using.
var _current_portal_exit: Vector2 = Vector2.ZERO
## True while the host walks into a portal.
var _portal_entering: bool = false
## True while the host waits inside a portal.
var _portal_paused: bool = false
## True while the host is being carried through a portal.
var _portal_traversing: bool = false
## Where the current portal trip starts.
var _portal_from: Vector2 = Vector2.ZERO
## Where the current portal trip ends.
var _portal_to: Vector2 = Vector2.ZERO
## How far through the current portal trip the host is, from 0 to 1.
var _portal_progress: float = 0.0
# Hazards are applied at ROUTING time (no rebuild needed when they change):
# deadly blocks links outright, danger multiplies their cost.
## World-space hazards.
var _hazards: Array[NavHazard] = []
## Id given to the next hazard that is added.
var _next_hazard_id: int = 1
## Id of the hazard touched most recently; 0 when none.
var _last_hazard_id: int = 0
## True if the host was inside a hazard on the previous frame.
var _was_in_hazard: bool = false
## The hazard verdict of the link last judged, so a search looks at each link once.
var _link_verdict: int = 0
## Groups treated as hazards: group name -> deadly.
var _hazard_groups: Dictionary = {}
## The physics frame the groups are next looked through, for an agent with a map of its own.
var _group_frame: int = 0
## Registered moving platforms, each a link the agent waits for, boards and rides.
var _moving_platforms: Array[NavRide] = []
## The number the next registered platform gets, shared so two maps never repeat one.
static var _next_ride_id: int = 1
## The platform this agent is waiting for or riding; -1 when none.
var _wait_ride: int = -1
## Seconds spent waiting for that platform.
var _wait_clock: float = 0.0
## True once the host has stood on that platform.
var _boarded: bool = false
## True once the long wait for that platform has been reported.
var _wait_reported: bool = false
## True from the moment the host sets out from that deck for the far ledge until it lands or rides on.
var _stepping_off: bool = false
## How many times that deck has left the far ledge with the host still on it.
var _missed_exits: int = 0
## Seconds this agent has been processing, the clock a platform being avoided is timed by.
var _nav_clock: float = 0.0
## Platforms left out of route searches for a while: platform id -> the clock time it ends.
var _avoided_rides: Dictionary = {}
## True when the platform step under way needs a hop this tick.
var _ride_jump: bool = false
## The map tag whose store the containers below belong to; empty while they are the agent's own.
var _bound_tag: String = ""
## The instance id of the tile layer this agent built its graph from; 0 when it has built none.
var _level_id: int = 0
## The instance ids of the agents whose jumps go into the graph next to this agent's own, while it makes the links.
var _link_mates: Array[int] = []
## True when a store's grid was taken over without a build, until the sheet has been told.
var _adopted_graph: bool = false
## The movement numbers the last link pass was set up with.
var _link_signature: String = ""
## True while route searches check each jump link against this agent's own movement.
var _check_jumps: bool = false
## The answers to that check: from cell and to cell -> the leap, x below 0 when it cannot be made.
var _jump_checks: Dictionary = {}
## The map revision those answers were worked out on.
var _jump_checks_revision: int = -1
## Blocks of cells changed by Set Tile State and not rebuilt yet: block -> the cells changed in it.
var _dirty_blocks: Dictionary = {}
## Standing cells whose links are still to be made again after Set Tile State.
var _relink: Dictionary = {}
## The changed areas routes are checked against once those links are made.
var _relink_areas: Array[Rect2i] = []
## Width and height in cells of a block Set Tile State marks.
const DIRTY_BLOCK: int = 16
## The longest one physics tick spends making those links again, in milliseconds.
const RELINK_MS: float = 1.0
## The last physics frame a marked block was worked on, so agents sharing maps do it once a tick.
static var _dirty_frame: int = -1
## Numbers standing cells as they are made, so of two equally near ones the older is picked.
static var _node_order: int = 0
## How many rings of cells a nearest-node search looks at before it walks every node instead.
const NEAREST_RINGS: int = 24
# Follow mode (Find Path To Node): the tracked node + where the current path was aimed.
## Platforms watched by Learn Moving Platform until they have made one full trip.
var _learning: Array[NavLearn] = []
## The tiles the edit watch last saw: cell -> (source, atlas x, atlas y, alternative).
var _watch_seen: Dictionary = {}
## The cells the edit watch walks through, a slice per tick.
var _watch_cells: Array[Vector2i] = []
## Where the next slice starts in the watched cells.
var _watch_cursor: int = 0
## True once the watch has taken its first picture of the tiles.
var _watch_ready: bool = false
## True while this agent is building the graph over several frames.
var _build_active: bool = false
## True when another agent on the same map tag is building the graph this agent asked for.
var _build_waiting: bool = false
## Which step of the build is running (a BUILD_ word).
var _build_phase: int = BUILD_DONE
## The painted cells the scan step walks.
var _build_tiles: Array[Vector2i] = []
## The cells of the obstacle map in the order they were added, so later steps need no key list of their own.
var _build_keys: Array = []
## The cells the running step walks.
var _build_list: Array = []
## How far into the running step's list the build has got.
var _build_cursor: int = 0
## The standable cells, in the order they were found.
var _build_nodes: Array = []
## Which link pass is running (a LINK_PASS word).
var _build_pass: int = 0
## What to do the moment the build is done (a patrol or ledge request that came in while it ran).
var _after_build: Callable = Callable()
## The size of a cell in pixels while links are made.
var _link_tile: float = 32.0
## The width of a cell while links are being made.
var _link_wide: float = 32.0
## The jump reach in pixels while links are made (x distance, y height).
var _link_reach_px: Vector2 = Vector2.ZERO
## The jump reach in cells while links are made.
var _link_reach: Vector2i = Vector2i.ONE
## How many cells deep a fall may go while links are made.
var _link_fall: int = 1
## True while double jump links are made.
var _link_double: bool = false
## The double jump reach in cells while links are made.
var _link_double_reach: Vector2i = Vector2i.ONE
## How many cells a coyote jump may cover while links are made; 0 when there are none.
var _link_coyote_cells: int = 0

## Physics ticks a coyote jump runs on past its ledge before it leaps.
var _link_coyote_ticks: int = 0
## Half the width and height of the body in pixels, for the flight of a jump.
var _link_body_half: Vector2 = Vector2(11.0, 14.0)
## How many open cells above the floor the links being made or judged ask for.
var _link_tall: int = 2
## The headroom the graph of an agent with a map of its own was built for.
var _built_headroom: int = 2
## The headroom this agent's own body asks for, worked out at each route.
var _agent_headroom: int = 2
## The run speed a flight is simulated with, in pixels per second.
var _link_speed: float = 200.0
## How fast the body speeds up, in pixels per second squared; 0 when it reaches full speed at once.
var _link_accel: float = 0.0
## How fast the body slows down with no input, in pixels per second squared.
var _link_decel: float = 0.0
## The gravity a flight is simulated with.
var _link_gravity: float = 980.0
## The upward speed of a jump, as a positive number.
var _link_jump: float = 400.0
## The fastest the body may fall.
var _link_fall_cap: float = 1000.0
## What a released jump button leaves of the upward speed.
var _link_cut: float = 0.45
## Whether the drive lets go of the jump early to stop at the height a gap needs.
var _link_variable: bool = true
## The most cells of running start a jump may ask for; 0 when the body needs none.
var _link_run_cap: int = 0
## What is known of each jump size in reach (columns across, rows up or down): 0 not looked at yet, else a landing word.
var _link_can_land: PackedByteArray = PackedByteArray()
## How many rows one column of the table of jump sizes holds.
var _link_slot_stride: int = 1
## True when a jump is judged by flying it; false when a jump height or distance override sizes it by the old box.
var _link_fly: bool = true
## The flights worked out so far, keyed by (columns across, rows up or down, cells of running start).
var _flights: Dictionary = {}
## Which part of a running-start jump the host is in: 0 backing up along the runway, 1 running at the takeoff.
var _run_phase: int = 0
## Seconds spent on the current running-start jump.
var _run_clock: float = 0.0
## True on the tick a running-start jump should leave the ground.
var _run_jump_due: bool = false
## True while the host holds back for a crusher.
var _crusher_waiting: bool = false
## Seconds the host has been waiting for a crusher.
var _crusher_wait_clock: float = 0.0
## The node the host keeps routing toward.
var _follow_target: Node = null
## True from Find Path To Node until something else takes over, arrived or not.
var _following: bool = false
## The spot the follow last searched a route to, whether or not one was found.
var _follow_asked: Vector2 = Vector2.ZERO
## True after On Path Failed was fired for the follow, so it is not fired again until a route is found.
var _follow_failed: bool = false
## The map revision the last follow search was made on.
var _follow_revision: int = 0
## A route asked for during a moving platform ride or in the middle of a jump or fall, run when that ends.
var _ride_goal: Vector2 = Vector2.ZERO
## How the route held for the end of a ride or a jump treats an unreachable goal.
var _ride_mode: String = "nearest"
## True while a route is held for the end of a ride or a jump.
var _ride_held: bool = false
## The point the current route leads to.
var _path_goal: Vector2 = Vector2.ZERO
## The tile the current route leads to.
var _path_goal_cell: Vector2i = Vector2i.ZERO
## Total cost of the current route.
var _path_cost: float = 0.0
## Why the most recent route failed, as a word.
var _fail_reason: String = ""
## Why the most recent search found no route.
var _last_search_fail: String = ""
## The legs of the most recent route, in order.
var _last_route_edges: Array[NavEdge] = []
## How a goal that cannot be reached is handled: nearest point or fail.
var _goal_mode: String = "nearest"
## Seconds since the route was last worked out.
var _repath_clock: float = 0.0
## A route whose last waypoint must land on an exact x (patrol ends, side-of-node, ledge offsets).
var _exact_final: float = NAN
## True when the host must reach the exact point, not just near it.
var _exact_arrival: bool = false
# Coyote grace: seconds since the host last stood on the floor.
## Seconds left in which losing the floor is not counted as falling off the route.
var _floor_grace: float = 0.0
# Stuck watchdog: best distance seen toward the current waypoint + time without progress.
## Closest the host has been to the current point, used to spot it getting stuck.
var _best_waypoint_distance: float = INF
## Seconds the host has made no progress toward the current point.
var _stuck_clock: float = 0.0
## Stuck Timeouts already waited out for a body in the way of this waypoint.
var _body_waits: int = 0
## The goal Give Up After is counting against.
var _trouble_goal: Vector2 = Vector2.INF
## The nearest the agent has been to that goal at a re-plan, in pixels.
var _trouble_best: float = INF
## The re-plans since it last got a tile nearer.
var _trouble_count: int = 0
## True for a moment after the host is moved by hand, so it is not counted as stuck.
var _teleport_grace: bool = false
# Budget-deferred request (this agent is queued for a later tick).
## True while a route is waiting for its turn to be searched.
var _path_pending: bool = false
## The point the waiting route leads to.
var _pending_goal: Vector2 = Vector2.ZERO
## How the waiting route treats an unreachable goal.
var _pending_goal_mode: String = "nearest"
# Patrol: the two ends of the platform, the walking direction, and the dwell at each end.
## True while the host walks back and forth between two ends.
var _patrolling: bool = false
## The two points the host patrols between.
var _patrol_ends: Array = []
## The height the host stood at when the ends were measured.
var _patrol_level: float = 0.0
## The map revision the ends were measured at.
var _patrol_measured: int = 0
## Walking direction: 1 toward the second end, -1 toward the first, 0 when not patrolling.
var _patrol_dir: int = 0
## Seconds the host rests at each end.
var _patrol_dwell: float = 0.0
## True while the host is resting at an end.
var _patrol_dwelling: bool = false
## Seconds spent resting at the current end.
var _patrol_clock: float = 0.0
## Pixels the patrol turns short of each platform edge.
var _patrol_edge: float = 0.0
## Random seconds added to or taken from each wait, so guards do not move in step.
var _patrol_dwell_variation: float = 0.0
## Percent of the movement sibling run speed used while a patrol walks.
var _patrol_speed_percent: float = 100.0
## Seconds a patrol waits after the route that cancelled it ends, before it starts again (0 = never).
var _patrol_resume_after: float = 0.0
## True while a patrol turns around when another agent stands in its way.
var _patrol_turn_at_agents: bool = true
## True while a patrol turns around before stepping somewhere more hazardous than where it stands.
var _patrol_turn_before_danger: bool = true
## Seconds left before a patrol may turn for an agent again (stops two patrollers turning back and forth).
var _patrol_bump_clock: float = 0.0
## The markers a between-markers patrol visits (empty for a plain platform patrol).
var _patrol_markers: Array[Node2D] = []
## Which marker the patrol heads for.
var _patrol_marker_index: int = -1
## 1 or -1: which way a ping-pong patrol steps through the markers.
var _patrol_marker_step: int = 1
## True when the markers are visited in a loop instead of back and forth.
var _patrol_loop: bool = false
## Markers in a row the patrol could not reach.
var _patrol_marker_fails: int = 0
## True while the short wait before trying a marker again is running.
var _patrol_retry: bool = false
## The run speed the movement sibling had before a patrol slowed it; negative when it is untouched.
var _patrol_base_speed: float = -1.0
## What a route cancelled, for Resume After: empty for nothing, "platform" or "markers".
var _patrol_memory_kind: String = ""
## The group of markers of a cancelled between-markers patrol.
var _patrol_memory_group: String = ""
## The group of markers the running between-markers patrol visits.
var _patrol_group: String = ""
## Whether the cancelled markers patrol looped.
var _patrol_memory_loop: bool = false
## Seconds the host has stood idle since the route that cancelled its patrol ended.
var _patrol_resume_clock: float = 0.0
# Jump Toward: a pathless full-strength leap at a point.
## True while a Jump Toward is in progress.
var _jump_toward_active: bool = false
## True once the Jump Toward jump has left the ground.
var _jump_toward_launched: bool = false
## True while the Jump Toward jump is in the air.
var _jump_toward_airborne: bool = false
## The point a Jump Toward is aiming at.
var _jump_toward_target: Vector2 = Vector2.ZERO
# Find Path To Node Side: the node, the side and the spot the route was aimed at.
## The pending request to stand on a given side of a target.
var _side_request: NavSideRequest = null
## Which side of the target the host arrived on: -1 left, 1 right, 0 none.
var _reached_side: int = 0
# Idle separation: time spent trying, and the rest after giving up.
## Seconds the host has spent trying to separate from a neighbour.
var _separation_clock: float = 0.0
## Seconds still to rest after giving up on separating.
var _separation_rest: float = 0.0
## Where the host was when it began that rest.
var _rest_spot: Vector2 = Vector2.ZERO
## True while the host is stepping away from a neighbour.
var _separating: bool = false
# Crowd arrivals: the goal-claim key this agent holds.
## Key of the goal spot this agent has claimed.
var _claimed_key: String = ""
# The SHARED path budget: statics are one value across every agent of this behavior, so
# N chasers repathing at once spread their A* runs over frames instead of spiking one.
## Most routes all agents together may search in one frame.
static var _shared_max_paths_per_tick: int = 8
## The frame the shared route count belongs to.
static var _shared_tick_id: int = -1
## Routes searched so far this frame by all agents.
static var _shared_paths_this_tick: int = 0
# Every agent that has routed or ticked (instance id -> true), for crowd, avoidance and spacing.
## Instance ids of every agent that has routed or ticked, shared by all agents.
static var _agent_ids: Dictionary = {}
# Crowd arrivals: "<map key>|<cell>" -> the instance id of the agent that claimed that goal.
## Goal spots claimed by agents, so two do not pick the same one.
static var _goal_claims: Dictionary = {}
# Map tags: tag -> the shared graph, obstacle edits, portals, hazards and platforms.
## Shared graph, obstacle edits, portals, hazards and platforms for each map tag.
static var _shared_maps: Dictionary = {}
## Counts changes to any map, so a follow that found no route knows when to search again.
static var _map_revision: int = 0
# Flights already worked out: the numbers they were flown with -> (columns, rows, run, hold) -> flight.
## Flights already worked out, kept for every agent: a table for each set of movement numbers.
static var _flight_tables: Dictionary = {}

# @ace_hidden
## The cell a world position falls in. Tree-safe: outside a scene tree (tools, tests) the
## tilemap's own offset stands in for the global transform.
func _world_to_cell(world: Vector2) -> Vector2i:
	if _tilemap != null:
		var local: Vector2 = _tilemap.to_local(world) if _tilemap.is_inside_tree() else _world_transform_of(_tilemap).affine_inverse() * world
		return _tilemap.local_to_map(local)
	var size: Vector2 = _cell_size()
	return Vector2i(floori((world.x - _grid_origin.x) / size.x), floori((world.y - _grid_origin.y) / size.y))
# @ace_hidden
## The tile layers the map is read from, first one first. Freed layers are dropped.
func _read_layers() -> Array[TileMapLayer]:
	for index in range(_extra_layers.size() - 1, -1, -1):
		if not is_instance_valid(_extra_layers[index]):
			_extra_layers.remove_at(index)
	var layers: Array[TileMapLayer] = []
	if is_instance_valid(_tilemap):
		layers.append(_tilemap)
	layers.append_array(_extra_layers)
	return layers.filter(func(layer: TileMapLayer) -> bool: return _layer_upright(layer))
# @ace_hidden
## How many cells an added layer's own cell (0, 0) sits from the first layer's.
func _layer_offset(layer: TileMapLayer) -> Vector2i:
	if layer == _tilemap or not is_instance_valid(_tilemap):
		return Vector2i.ZERO
	var apart: Vector2 = _world_transform_of(layer).origin - _world_transform_of(_tilemap).origin
	var base: Transform2D = _world_transform_of(_tilemap)
	var size: Vector2 = Vector2(_tilemap.tile_set.tile_size) * Vector2(base.x.x, base.y.y)
	return Vector2i((apart / size).round())
# @ace_hidden
## Every cell any of the layers has a tile in, each once.
func _painted_cells(layers: Array[TileMapLayer]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if layers.size() == 1:
		cells.assign(layers[0].get_used_cells())
		return cells
	var seen: Dictionary = {}
	for layer: TileMapLayer in layers:
		var offset: Vector2i = _layer_offset(layer)
		for cell: Vector2i in layer.get_used_cells():
			seen[cell + offset] = true
	cells.assign(seen.keys())
	return cells
# @ace_hidden
## Reads one collision body into cells: the cells its real shapes cover, not their bounding boxes.
## A one-way shape is a jump-through platform only while it still faces up.
func _scan_body(body: StaticBody2D) -> NavScan:
	var scan: NavScan = NavScan.new()
	scan.node = body
	# Out of a scene tree (tools, tests) the body's own transform stands in for the global one.
	var body_xform: Transform2D = _world_transform_of(body)
	scan.at = body_xform.origin
	var size: Vector2 = _cell_size()
	var half: Vector2 = size * 0.5
	var probe: RectangleShape2D = RectangleShape2D.new()
	probe.size = size - Vector2(2.0, 2.0)
	for owner_node in body.get_children():
		var shape: Shape2D = null
		var local: PackedVector2Array = PackedVector2Array()
		var area: Rect2 = Rect2()
		if owner_node is CollisionShape2D and owner_node.shape != null and not owner_node.disabled:
			shape = owner_node.shape
			area = shape.get_rect()
			if shape is RectangleShape2D:
				local = PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
			elif shape is ConvexPolygonShape2D:
				local = (shape as ConvexPolygonShape2D).points
		elif owner_node is CollisionPolygon2D and not owner_node.disabled and not owner_node.polygon.is_empty():
			local = owner_node.polygon
			area = Rect2(local[0], Vector2.ZERO)
			for point in local:
				area = area.expand(point)
		else:
			continue
		var xform: Transform2D = body_xform * (owner_node as Node2D).transform
		var one_way: bool = owner_node.one_way_collision
		if one_way:
			var direction: Variant = owner_node.get("one_way_collision_direction")
			var facing: Vector2 = xform.basis_xform(direction if direction != null else Vector2.DOWN).normalized()
			if facing.dot(Vector2.DOWN) < 0.7:
				continue
		var outline: PackedVector2Array = xform * local
		var box: Rect2 = xform * area
		# An upright rectangle covers exactly the cells of its box, so none of them needs the polygon test.
		var upright: bool = shape is RectangleShape2D and is_zero_approx(xform.get_rotation()) and is_zero_approx(xform.get_skew())
		var first: Vector2i = _world_to_cell(box.position + Vector2(1.0, 1.0))
		var last: Vector2i = _world_to_cell(box.end - Vector2(1.0, 1.0))
		# Solid beats whatever was read before, so a solid upright box is just filled: most of a level.
		if upright and not one_way:
			for gy in range(first.y, last.y + 1):
				for gx in range(first.x, last.x + 1):
					scan.cells[Vector2i(gx, gy)] = "solid"
			continue
		for gy in range(first.y, last.y + 1):
			for gx in range(first.x, last.x + 1):
				var cell: Vector2i = Vector2i(gx, gy)
				var state: String = "jump_thru" if one_way else "solid"
				if not upright:
					var middle: Vector2 = _cell_world(cell)
					var covered: PackedVector2Array = PackedVector2Array()
					if outline.is_empty():
						if not shape.collide(xform, probe, Transform2D(0.0, middle)):
							continue
					else:
						var square: PackedVector2Array = Transform2D(0.0, middle) * PackedVector2Array([Vector2(-half.x + 1.0, -half.y + 1.0), Vector2(half.x - 1.0, -half.y + 1.0), Vector2(half.x - 1.0, half.y - 1.0), Vector2(-half.x + 1.0, half.y - 1.0)])
						var pieces: Array[PackedVector2Array] = Geometry2D.intersect_polygons(outline, square)
						if pieces.is_empty():
							continue
						for piece: PackedVector2Array in pieces:
							for point: Vector2 in piece:
								covered.append(point - middle)
					state = _shape_state(covered, half - Vector2.ONE, one_way) if not covered.is_empty() else ("jump_thru" if one_way else "solid")
				if not (_is_jump_thru_state(state) and str(scan.cells.get(cell, "")) != "" and not _is_jump_thru_state(str(scan.cells[cell]))):
					scan.cells[cell] = state
					scan.platforms = scan.platforms or _is_jump_thru_state(state)
	return scan
# @ace_hidden
## The cell box around a scan's cells.
func _scan_area(scan: NavScan) -> Rect2i:
	var area: Rect2i = Rect2i()
	for cell: Vector2i in scan.cells:
		var one: Rect2i = Rect2i(cell, Vector2i.ONE)
		area = one if area.size == Vector2i.ZERO else area.merge(one)
	return area
# @ace_hidden
## Puts this agent on its map tag's store, so that whatever a row registers lands there, whether or
## not anything has been built yet. A store whose level is gone is started afresh. Returns null with
## no tag, leaving the agent its own containers.
func _use_shared_map() -> NavSharedMap:
	if map_tag == "":
		if _bound_tag != "":
			_leave_shared_map()
		return null
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap
	if shared != null and _store_is_stale(shared):
		_shared_maps.erase(map_tag)
		shared = null
	if shared == null:
		shared = NavSharedMap.new()
		_anchor_store(shared, host.get_parent() if host != null else null)
		_shared_maps[map_tag] = shared
	if not is_same(_portals, shared.portals):
		# What was registered before there was a tag goes along when the store has nothing of its own.
		if _bound_tag == "" and shared.portals.is_empty() and shared.hazards.is_empty() and shared.platforms.is_empty() and shared.elevators.is_empty() and shared.overrides.is_empty() and shared.hazard_groups.is_empty():
			shared.portals.append_array(_portals)
			shared.hazards.append_array(_hazards)
			shared.platforms.append_array(_moving_platforms)
			shared.elevators.merge(_elevator_stops)
			shared.overrides.merge(_tile_overrides)
			shared.hazard_groups.merge(_hazard_groups)
			shared.next_portal_id = maxi(shared.next_portal_id, _next_portal_id)
			shared.next_hazard_id = maxi(shared.next_hazard_id, _next_hazard_id)
		if _bound_tag != "":
			_finish_path()
		_register_agent()
		_bound_tag = map_tag
		_nodes = shared.nodes
		_edges = shared.edges
		_states = shared.states
		_blocking = shared.blocking
		_blocking_down = shared.blocking_down
		_tile_overrides = shared.overrides
		_body_states = shared.bodies
		_scans = shared.scans
		_extra_layers = shared.layers
		_portals = shared.portals
		_hazards = shared.hazards
		_moving_platforms = shared.platforms
		_elevator_stops = shared.elevators
		_hazard_groups = shared.hazard_groups
		_dirty_blocks = shared.dirty
		_relink = shared.relink
		_relink_areas = shared.relink_areas
	if not shared.left_levels.is_empty():
		_drop_left_levels(shared)
	if not is_instance_valid(_tilemap):
		_tilemap = null
	# A map that is already there is used as it is: its grid comes with it.
	if not _has_grid() and (shared.building or not shared.nodes.is_empty()):
		if shared.custom:
			_custom_grid = true
			_custom_size = shared.custom_size
			_grid_origin = shared.origin
			grid_cell_size = shared.cell_size
			_grid_cell_width = shared.cell_width
			_adopted_graph = true
		elif is_instance_id_valid(shared.grid_id):
			_tilemap = instance_from_id(shared.grid_id) as TileMapLayer
			_adopted_graph = _tilemap != null
	return shared
# @ace_hidden
## How far this agent's jumps go, across and up, double jump included.
func _jumper_reach() -> Vector4:
	var reach: Vector2 = _jump_reach_px()
	var in_all: Vector2 = Vector2(reach.x * 1.7, reach.y * 2.0) if _double_jump_ready() else reach
	return Vector4(reach.x, reach.y, in_all.x, in_all.y)
# @ace_hidden
## How this agent leaps from one cell to another, in the order the graph prefers: a jump, a double jump
## out of a jump's reach, a coyote jump past it. (run-up cells, 1 to hold the button, 1 when it scrapes
## something, which of LEAP_KINDS it is), or x below 0.
func _plan_leap(from_cell: Vector2i, to_cell: Vector2i) -> Vector4i:
	var dx: int = to_cell.x - from_cell.x
	var dy: int = to_cell.y - from_cell.y
	var plan: Vector3i = Vector3i(-1, 0, 0)
	if dy > _link_fall:
		return Vector4i(-1, 0, 0, 0)
	if absi(dx) <= _link_reach.x and dy >= -_link_reach.y:
		if _link_fly:
			plan = _jump_plan(from_cell, dx, dy)
		elif _arc_clear(from_cell, to_cell, _blocking_down if dy > 0 else _blocking):
			plan = Vector3i.ZERO
		return Vector4i(plan.x, plan.y, plan.z, FLIGHT_JUMP)
	if _link_double and absi(dx) <= _link_double_reach.x and dy >= -_link_double_reach.y:
		if _link_fly:
			plan = _air_plan(from_cell, dx, dy, FLIGHT_DOUBLE)
		elif _arc_clear(from_cell, to_cell, _blocking_down if dy > 0 else _blocking):
			plan = Vector3i.ZERO
		if plan.x >= 0:
			return Vector4i(plan.x, plan.y, plan.z, FLIGHT_DOUBLE)
	if absi(dx) > _link_reach.x and absi(dx) <= _link_coyote_cells and dy >= -(_link_reach.y if _link_fly else _link_reach.y - 1) and _is_ledge_toward(from_cell, signi(dx)):
		if _link_fly:
			plan = _air_plan(from_cell, dx, dy, FLIGHT_COYOTE)
		elif _arc_clear(from_cell, to_cell, _blocking_down if dy > 0 else _blocking):
			plan = Vector3i.ZERO
	return Vector4i(plan.x, plan.y, plan.z, FLIGHT_COYOTE)
# @ace_hidden
## The same, remembered: how this agent makes a leap whose link was built for another.
func _own_leap(from_cell: Vector2i, to_cell: Vector2i) -> Vector4i:
	var key: Vector4i = Vector4i(from_cell.x, from_cell.y, to_cell.x, to_cell.y)
	var known: Variant = _jump_checks.get(key)
	if known == null:
		known = _plan_leap(from_cell, to_cell)
		_jump_checks[key] = known
	return known

# @ace_hidden
## Where a crusher's shapes will be a short time from now. Once its trail shows a whole cycle the
## cycle is replayed, dwells and slow stretches included. Before that it is guessed from how it has
## been moving: it keeps its heading at the fastest speed it has been seen at (a standing one sets
## off for the end it is further from) and turns round at the two ends of its travel, never
## optimistic about a crusher that is slowing down, so an agent waits rather than takes a chance.
func _crusher_bounds_at(hazard: NavHazard, ahead: float) -> Rect2:
	var replayed: Vector2 = _crusher_replay(hazard, ahead)
	if replayed.is_finite():
		return Rect2(hazard.live.position + (replayed - hazard.trail[hazard.trail.size() - 1]), hazard.live.size)
	var span: float = hazard.end_a.distance_to(hazard.end_b)
	if span < 1.0 or hazard.top_speed < 1.0:
		return hazard.live
	var axis: Vector2 = (hazard.end_b - hazard.end_a) / span
	var along: float = clampf((hazard.last_origin - hazard.end_a).dot(axis), 0.0, span)
	var pace: float = hazard.velocity.dot(axis)
	var heading: float = signf(pace)
	if absf(pace) < 1.0:
		heading = 1.0 if along < span * 0.5 else -1.0
	# The position along the travel after `ahead` seconds, folded back at the ends.
	var folded: float = fposmod(along + heading * hazard.top_speed * ahead, span * 2.0)
	if folded > span:
		folded = span * 2.0 - folded
	return Rect2(hazard.live.position + axis * (folded - along), hazard.live.size)
# @ace_hidden
## A node's transform in the world. Tree-safe: outside a scene tree (tools, tests) the transforms of its
## 2D parents are multiplied by hand, the way a tilemap stands in for its global transform.
func _world_transform_of(node: Node2D) -> Transform2D:
	if node.is_inside_tree():
		return node.global_transform
	var world: Transform2D = node.transform
	var up: Node = node.get_parent()
	while up is Node2D:
		world = (up as Node2D).transform * world
		up = up.get_parent()
	return world
# @ace_hidden
## The world-space box around every enabled collision shape and collision polygon at or under
## a node (a rotated shape is covered by its bounding box). A node with no shape is a box one
## tile wide around its origin, so a hazard from it still means something.
func _node_shape_bounds(root: Node2D) -> Rect2:
	var corners: PackedVector2Array = PackedVector2Array()
	var shape_nodes: Array = root.find_children("*", "CollisionShape2D", true, false)
	if root is CollisionShape2D:
		shape_nodes.append(root)
	for shape_node: Node in shape_nodes:
		var collider: CollisionShape2D = shape_node as CollisionShape2D
		if collider == null or collider.shape == null or collider.disabled:
			continue
		var local: Rect2 = collider.shape.get_rect()
		var shape_world: Transform2D = _world_transform_of(collider)
		for corner: Vector2 in [local.position, local.position + Vector2(local.size.x, 0.0), local.end, local.position + Vector2(0.0, local.size.y)]:
			corners.append(shape_world * corner)
	var polygon_nodes: Array = root.find_children("*", "CollisionPolygon2D", true, false)
	if root is CollisionPolygon2D:
		polygon_nodes.append(root)
	for polygon_node: Node in polygon_nodes:
		var polygon: CollisionPolygon2D = polygon_node as CollisionPolygon2D
		if polygon == null or polygon.disabled:
			continue
		var polygon_world: Transform2D = _world_transform_of(polygon)
		for point: Vector2 in polygon.polygon:
			corners.append(polygon_world * point)
	if corners.is_empty():
		var half: float = _tile_px() * 0.5
		return Rect2(_world_transform_of(root).origin - Vector2(half, half), Vector2(half, half) * 2.0)
	var bounds: Rect2 = Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		bounds = bounds.expand(corner)
	return bounds
# @ace_hidden
## The world box around the enabled collision shapes right under some nodes; an empty box when they
## have none.
func _direct_box(holders: Array[Node]) -> Rect2:
	var box: Rect2 = Rect2()
	for holder: Node in holders:
		for child in holder.get_children():
			var shaped: bool = child is CollisionShape2D and child.shape != null and not child.disabled
			if shaped or (child is CollisionPolygon2D and not child.disabled and not child.polygon.is_empty()):
				var one: Rect2 = _node_shape_bounds(child)
				box = one if box.size == Vector2.ZERO else box.merge(one)
	return box
# @ace_hidden
## The world box of a node's own body: the shapes right under it, or those of the bodies it carries.
## An area further down (a sight or attack zone) counts only when there is nothing else.
func _own_box(root: Node2D) -> Rect2:
	if root is CollisionShape2D or root is CollisionPolygon2D:
		return _node_shape_bounds(root)
	var holders: Array[Node] = [root]
	var box: Rect2 = _direct_box(holders)
	if box.size == Vector2.ZERO:
		holders.assign(root.get_children().filter(func(child: Node) -> bool: return child is PhysicsBody2D))
		box = _direct_box(holders)
	return box if box.size != Vector2.ZERO else _node_shape_bounds(root)
# @ace_hidden
## What the tile layers hold in one cell, to tell an edit by. The layers and their offsets are passed in,
## so they are worked out once a tick and not once a cell.
func _tile_signature(cell: Vector2i, layers: Array[TileMapLayer], offsets: Array[Vector2i]) -> Vector4i:
	var signature: int = 0
	for index in range(layers.size()):
		var layer: TileMapLayer = layers[index]
		var own: Vector2i = cell - offsets[index]
		var atlas: Vector2i = layer.get_cell_atlas_coords(own)
		var read: Vector4i = Vector4i(layer.get_cell_source_id(own), atlas.x, atlas.y, layer.get_cell_alternative_tile(own))
		if layers.size() == 1:
			return read
		signature = signature * 31 + hash(read)
	return Vector4i(hash(signature), 0, 0, 0)
# @ace_hidden
## The sibling movement pack, duck-typed: any child of the host with a move_speed and a
## jump() (PlatformerMovement, or your own driver with the same surface).
func _find_movement() -> Node:
	if _movement != null and is_instance_valid(_movement):
		return _movement
	if host == null:
		return null
	for child in host.get_children():
		if child != self and child.has_method("jump") and child.get("move_speed") != null:
			_movement = child
			_check_movement_members(child)
			# The planner's frame is straight-down gravity: the graph, jump arcs, and
			# steering all reason in screen x/y. A rotated movement frame would make
			# every planned path wrong, so say so LOUDLY once instead of failing quietly.
			var movement_angle: Variant = _movement.get("gravity_angle")
			if movement_angle != null and not is_equal_approx(float(movement_angle), 90.0) and not _gravity_angle_warned:
				_gravity_angle_warned = true
				push_warning("[PlatformerPathfinding] The movement pack's gravity_angle is %.0f - pathfinding plans with straight-down gravity (90) and its paths will be wrong under rotated gravity." % float(movement_angle))
			return _movement
	return null
# @ace_hidden
## Jump reach in CELLS, rounded up (the graph's standing jump box).
func _jump_reach_cells() -> Vector2i:
	var size: Vector2 = _cell_size()
	var reach: Vector2 = _jump_reach_px()
	return Vector2i(maxi(int(ceil(reach.x / size.x)), 1), maxi(int(ceil(reach.y / size.y)), 1))
# @ace_hidden
## The registered portal with this id, or null.
func _portal_by_id(portal_id: int) -> NavPortal:
	for portal in _portals:
		if portal.id == portal_id:
			return portal
	return null
# @ace_hidden
## The box around a platform's enabled collision shapes while its origin is at `at`; a 96 by 16 box
## around the origin when it has none.
func _deck_at(ride: NavRide, at: Vector2) -> Rect2:
	return Rect2(at + ride.offset, ride.size)
# @ace_hidden
## Where the deck is now.
func _deck_now(ride: NavRide) -> Rect2:
	return _deck_at(ride, _world_transform_of(ride.node).origin)
# @ace_hidden
## The standable cells a body boards a deck from: the nearest one on each side of it, level with its
## top within half a tile and no further than half a tile from its edge. A deck with neither (a lift
## resting in the middle of a floor) is boarded from the cells under it.
func _boarding_cells(deck: Rect2) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var tile: float = _tile_px()
	var half: float = tile * 0.5
	var low: Vector2i = _world_to_cell(deck.position - Vector2(tile * 2.0, tile * 2.0))
	var high: Vector2i = _world_to_cell(Vector2(deck.end.x + tile * 2.0, deck.position.y + tile * 2.0))
	var best_left: Vector2i = Vector2i.MAX
	var best_right: Vector2i = Vector2i.MAX
	var under: Vector2i = Vector2i.MAX
	var left_score: float = INF
	var right_score: float = INF
	var under_score: float = INF
	for column in range(mini(low.x, high.x), maxi(low.x, high.x) + 1):
		for row in range(mini(low.y, high.y), maxi(low.y, high.y) + 1):
			var cell: Vector2i = Vector2i(column, row)
			if not _nodes.has(cell):
				continue
			var centre: Vector2 = _cell_world(cell)
			var level: float = absf(centre.y + half - deck.position.y)
			if level > half + 0.5:
				continue
			if centre.x < deck.position.x:
				var gap: float = deck.position.x - (centre.x + half)
				if gap <= half + 0.5 and gap + level * 0.001 < left_score:
					left_score = gap + level * 0.001
					best_left = cell
			elif centre.x > deck.end.x:
				var gap: float = (centre.x - half) - deck.end.x
				if gap <= half + 0.5 and gap + level * 0.001 < right_score:
					right_score = gap + level * 0.001
					best_right = cell
			else:
				var away: float = absf(centre.x - deck.get_center().x) + level * 0.001
				if away < under_score:
					under_score = away
					under = cell
	if best_left != Vector2i.MAX:
		found.append(best_left)
	if best_right != Vector2i.MAX:
		found.append(best_right)
	if found.is_empty() and under != Vector2i.MAX:
		found.append(under)
	return found
# @ace_hidden
## The registered platform with this number, or null when it is gone.
func _ride_by_id(ride_id: int) -> NavRide:
	for ride in _moving_platforms:
		if ride.id == ride_id and is_instance_valid(ride.node) and not ride.node.is_queued_for_deletion():
			return ride
	return null
# @ace_hidden
## Where to wait for a deck: the boarding cell, or the nearest cell along the same floor that the deck
## never passes through.
func _wait_cell(ride: NavRide, cell: Vector2i) -> Vector2i:
	if not _in_sweep(ride, cell):
		return cell
	var away: int = 1 if _cell_world(cell).x >= host.global_position.x else -1
	for direction: int in [-away, away]:
		var at: Vector2i = cell
		for step in range(8):
			at += Vector2i(direction, 0)
			if not _nodes.has(at):
				break
			if not _in_sweep(ride, at):
				return at
	return cell
# @ace_hidden
## The platform whose deck the host stands on while it rests at one of its ends, or null.
func _parked_under_host() -> NavRide:
	for ride in _moving_platforms:
		if is_instance_valid(ride.node) and _on_deck(_deck_now(ride)):
			return ride
	return null
# @ace_hidden
## The world box around the host's enabled collision shapes; an empty box when it has none.
func _body_box() -> Rect2:
	var holders: Array[Node] = [host]
	return _direct_box(holders)
# @ace_hidden
## Three points just under a body box: the middle first, then 1 px in from each side.
func _feet_points(box: Rect2) -> Array[Vector2]:
	var y: float = box.end.y + 2.0
	return [Vector2(box.get_center().x, y), Vector2(box.position.x + 1.0, y), Vector2(box.end.x - 1.0, y)]
# @ace_hidden
## The node the host is standing on, read under its feet: the origin of a body hanging over an edge,
## or resting on a platform, can be nearer a node it is not on. In the air, the nearest node.
func _standing_node() -> Vector2i:
	# The second test covers a body that has not moved yet, which is never on the floor.
	if host.is_on_floor() or (host.is_inside_tree() and host.test_move(host.global_transform, Vector2(0.0, 2.0))):
		var box: Rect2 = _body_box()
		if box.size != Vector2.ZERO:
			for point: Vector2 in _feet_points(box):
				var under: Vector2i = _world_to_cell(point)
				var node: Vector2i = under + Vector2i(0, -1)
				if _states.has(under) and _nodes.has(node) and not _point_in_hazard(_cell_world(node), true):
					return node
	return _nearest_node(host.global_position, 3)
# @ace_hidden
## The tiles the current leg runs from and to, as one value.
func _current_leg() -> Vector4i:
	var from: Vector2i = _path[maxi(_path_index - 1, 0)].cell
	var to: Vector2i = _path[_path_index].cell
	return Vector4i(from.x, from.y, to.x, to.y)
# @ace_hidden
## Turns physics processing back on for a parked agent (the coyote window starts closed).
## The scene node saved paths are read from: the running scene, or without one the top of this agent's own tree.
func _scene_top() -> Node:
	if is_inside_tree() and get_tree().current_scene != null:
		return get_tree().current_scene
	var top: Node = self
	while top.get_parent() != null:
		top = top.get_parent()
	return top
# @ace_hidden
func _saved_node(path: String) -> Node:
	return _scene_top().get_node_or_null(NodePath(path)) if path != "" else null
# @ace_hidden
func _add_edge(from_cell: Vector2i, to_cell: Vector2i, kind: String, cost: float) -> NavEdge:
	if not _edges.has(from_cell):
		var fresh: Array[NavEdge] = []
		_edges[from_cell] = fresh
	var edge: NavEdge = NavEdge.new()
	edge.to = to_cell
	edge.kind = kind
	edge.cost = cost
	(_edges[from_cell] as Array).append(edge)
	return edge
# @ace_hidden
## The standable node nearest a world position (within max_cells), or Vector2i.MAX. Rings of cells
## are searched outward from the position's own cell; only a position with nothing near it walks
## every node.
func _nearest_node(world: Vector2, max_cells: int, tall: int = 0) -> Vector2i:
	if not _has_grid():
		return Vector2i.MAX
	var around: Vector2i = _world_to_cell(world)
	var limit: float = float(max_cells) + 0.51
	var rings: int = mini(max_cells + 1, NEAREST_RINGS)
	var best: Vector2i = Vector2i.MAX
	var best_distance: float = limit
	var best_order: int = 0
	for ring in range(rings + 1):
		if float(ring) > best_distance:
			break
		for column in range(-ring, ring + 1):
			# The two sides of the ring take every row, the columns between only its top and bottom.
			var rows: int = 1 if absi(column) == ring else maxi(ring * 2, 1)
			for row in range(-ring, ring + 1, rows):
				var cell: Vector2i = around + Vector2i(column, row)
				var order: int = _nodes.get(cell, 0)
				if order == 0:
					continue
				var distance: float = Vector2(float(column), float(row)).length()
				if distance > best_distance or (distance == best_distance and (best == Vector2i.MAX or order > best_order)):
					continue
				# A node inside a deadly hazard is never a start or goal.
				if _point_in_hazard(_cell_world(cell), true) or (tall > 0 and not _fits(cell, tall)):
					continue
				best = cell
				best_distance = distance
				best_order = order
	# Nothing beyond the rings can be nearer than what was found inside them, and a limit they cover
	# has been searched whole.
	if (best != Vector2i.MAX and best_distance <= float(rings)) or max_cells < rings:
		return best
	best = Vector2i.MAX
	best_distance = limit
	for cell in _nodes:
		if _point_in_hazard(_cell_world(cell), true) or (tall > 0 and not _fits(cell, tall)):
			continue
		var cell_distance: float = Vector2(cell - around).length()
		if cell_distance < best_distance:
			best_distance = cell_distance
			best = cell
	return best
# @ace_hidden
## The nearest ledge on this agent's platform in a direction (-1 left, 1 right), or MAX.
func _nearest_ledge_cell(direction: int) -> Vector2i:
	if host == null:
		return Vector2i.MAX
	var here: Vector2i = _nearest_node(host.global_position, 3)
	if here == Vector2i.MAX:
		return Vector2i.MAX
	var best: Vector2i = Vector2i.MAX
	var best_gap: int = 1000000
	for cell in _walk_component(here):
		var gap: int = (cell.x - here.x) * direction
		if gap >= 0 and gap < best_gap and _is_ledge_toward(cell, direction):
			best_gap = gap
			best = cell
	return best
# @ace_hidden
## The other live agents on the same map (same grid, same map tag), freed ones pruned.
func _other_agents() -> Array[PlatformerPathfinding]:
	var others: Array[PlatformerPathfinding] = []
	for agent_id in _agent_ids.keys():
		if agent_id == get_instance_id():
			continue
		if not is_instance_id_valid(agent_id):
			_agent_ids.erase(agent_id)
			continue
		var agent: PlatformerPathfinding = instance_from_id(agent_id) as PlatformerPathfinding
		if agent == null or not agent.is_inside_tree():
			continue
		if agent._tilemap != _tilemap or agent.map_tag != map_tag:
			continue
		if agent.host == null:
			continue
		others.append(agent)
	return others
# @ace_hidden
## Crowd arrivals: claims the goal node, or the nearest unclaimed node walkable from it when
## another agent already holds it, so a crowd spreads out instead of stacking on one spot.
func _claim_goal(goal: Vector2i) -> Vector2i:
	_release_claim()
	var chosen: Vector2i = goal
	if _claimed_by_other(goal):
		var seen: Dictionary = {goal: true}
		var frontier: Array = [goal]
		var found: bool = false
		while not frontier.is_empty() and not found:
			var next_frontier: Array = []
			for cell in frontier:
				for edge: NavEdge in (_edges.get(cell, []) as Array):
					if edge.kind != "walk" or seen.has(edge.to):
						continue
					seen[edge.to] = true
					if not _claimed_by_other(edge.to):
						chosen = edge.to
						found = true
						break
					next_frontier.append(edge.to)
				if found:
					break
			frontier = next_frontier
	_claimed_key = "%s|%s" % [_map_key(), str(chosen)]
	_goal_claims[_claimed_key] = get_instance_id()
	return chosen
# @ace_hidden
## How a jump from this cell is made, as (cells of running start, 1 when the button is held the
## whole way else 0, 1 when the flight scrapes a wall or ceiling else 0), or (-1, 0, 0) when it
## cannot be made. The runway is the row of walkable cells behind the takeoff, away from the
## landing. A jump can be made when the body, flown through empty air with the movement's own
## numbers, comes down over the landing cell, and either its flight passes through free cells or
## the coarse chord between the two cells does (a body pressed against a wall still slides up it,
## which a flight through empty air cannot show, so the chord gets the last word on obstacles; such
## a link costs more, so a clean way up is taken when there is one). From a standstill comes first,
## then with more run; at each, the jump the drive makes (letting go early at the height the gap
## needs) comes before holding it all the way.
func _jump_plan(cell: Vector2i, dx: int, dy: int) -> Vector3i:
	# Most jumps in reach of the box land for no run and no hold at all: each size is looked at once.
	var slot: int = (dx + _link_reach.x) * _link_slot_stride + (dy + _link_reach.y)
	var landing: int = _link_can_land[slot]
	if landing == 0:
		landing = _work_out_landing(dx, dy)
		_link_can_land[slot] = landing
	if landing == LANDING_NEVER:
		return Vector3i(-1, 0, 0)
	var runway: int = -1
	var chord_clear: int = -1
	var run: int = 0
	while true:
		var hold: int = 0
		while hold < 2:
			if hold == 1 and not _link_variable:
				break
			var flight: Variant = _flights.get(Vector3i(dx, dy, run * 2 + hold))
			if flight == null:
				flight = _flight(dx, dy, run, hold == 1)
			if (flight as Dictionary)["lands"]:
				if _flight_clear(cell, flight as Dictionary):
					return Vector3i(run, hold, 0)
				if chord_clear < 0:
					chord_clear = 1 if _arc_clear(cell, cell + Vector2i(dx, dy), _blocking_down if dy > 0 else _blocking) else 0
				if chord_clear == 1:
					return Vector3i(run, hold, 1)
			hold += 1
		# More run is only looked at when the runway behind the takeoff has room for it.
		run += 1
		if runway < 0:
			runway = _runway_cells(cell, dx)
		if run > runway:
			break
	return Vector3i(-1, 0, 0)
# @ace_hidden
## How a double or coyote jump from this cell is made, in the shape of Jump Plan: (cells of running
## start, 1, 1 when it meets the face of the ledge it climbs else 0), or (-1, 0, 0) when it cannot be
## made. The button is held all the way. A double jump asks for the least running start that gets it
## there; a coyote jump is running already. It can be made when the flight comes down over the
## landing cell and passes through free cells, or meets only the wall under the landing (a body
## pressed against that wall slides up it).
func _air_plan(cell: Vector2i, dx: int, dy: int, style: int) -> Vector3i:
	var runway: int = -1
	var run: int = 0
	while true:
		var flight: Variant = _flights.get(Vector3i(dx, dy, run * 2 + 1 + style * 1000))
		if flight == null:
			flight = _flight(dx, dy, run, true, style)
		if (flight as Dictionary)["lands"]:
			if _flight_clear(cell, flight as Dictionary):
				return Vector3i(run, 1, 0)
			if _only_meets_the_wall(cell, dx, dy, flight as Dictionary):
				return Vector3i(run, 1, 1)
			# More run would fly much the same way into the same thing.
			break
		if style == FLIGHT_COYOTE:
			break
		run += 1
		if runway < 0:
			runway = _runway_cells(cell, dx)
		if run > runway:
			break
	return Vector3i(-1, 0, 0)

func _physics_process(delta: float) -> void:
	_step_graph_build()
	_step_dirty_blocks()
	if host == null:
		return
	_register_agent()
	# Coyote bookkeeping: seconds since the host last stood on the floor (the jump gate
	# below accepts a frame-late takeoff within Coyote Time).
	if host.is_on_floor():
		_floor_grace = 0.0
	else:
		_floor_grace += delta
	# Hazard presence (any kind) fires On Hazard Entered on the way in - the damage hook. What the
	# map has none of is not looked at: a crowd pays for these every tick.
	if not _hazard_groups.is_empty():
		_step_hazard_groups()
	var near_hazards: bool = not _hazards.is_empty()
	if near_hazards:
		_prune_tracked_hazards()
	_nav_clock += delta
	if not _moving_platforms.is_empty():
		_prune_rides()
	if not _portals.is_empty():
		_follow_portal_nodes()
	if not _learning.is_empty():
		_learn_platforms()
	if watch_tile_edits:
		_watch_tiles()
	var in_hazard_now: bool = near_hazards and _point_in_hazard(host.global_position, false)
	if in_hazard_now and not _was_in_hazard:
		hazard_entered.emit()
	_was_in_hazard = in_hazard_now
	# Disabled: frozen in place with every bit of state kept for the resume.
	if not nav_enabled:
		return
	# A portal mid-execution, a held portal, and a Jump Toward own the body this tick.
	if _portal_traversing:
		_step_gradual_portal(delta)
		return
	if _portal_paused:
		_hold_still(delta)
		return
	if _jump_toward_active:
		_step_jump_toward(delta)
		return
	# Budget-deferred retries and follow-mode refreshes run even without an active path.
	_repath_clock += delta
	# A route asked for during a ride or a jump runs once it is over, however it ended.
	if _ride_held and not _riding_moving_platform() and not _in_leap():
		_route(_ride_goal.x, _ride_goal.y, _ride_mode)
	if not _loaded.is_empty():
		if _loaded.has("leap"):
			_resume_leap(_loaded["leap"] as Dictionary)
			_loaded.erase("leap")
		if not _graph_building():
			_resume_loaded()
		# Down again before there is a graph: stand and wait for it.
		if not _loaded.is_empty() and not _path.is_empty() and not _in_leap():
			_finish_step_for_replan()
	if _path_pending:
		_route(_pending_goal.x, _pending_goal.y, _pending_goal_mode)
	else:
		_step_follow()
	# Patrol dwell: wait at the end, then turn and walk to the other one.
	if _patrolling and _patrol_dwelling:
		_hold_still(delta)
		_patrol_clock -= delta
		if _patrol_clock <= 0.0:
			_finish_patrol_dwell()
	if _patrol_memory_kind != "":
		_resume_patrol_tick(delta)
	if _patrolling:
		_refit_patrol()
	_apply_patrol_speed()
	if (_patrolling or _patrol_bump_clock > 0.0) and _check_patrol_way(delta):
		return
	if _path.is_empty():
		_crusher_waiting = false
		if idle_separation > 0.0 and _separate(delta):
			return
		# No route, no deferred request, nobody being followed, no patrol, no spacing to keep
		# and no hazard to watch means there is nothing this tick could do - a parked agent
		# costs nothing per frame until a path verb or Add Hazard turns processing back on.
		if not _path_pending and not _ride_held and not _following and _hazards.is_empty() and _hazard_groups.is_empty() and not _patrolling and idle_separation <= 0.0 and not _has_followed_portals() and _patrol_memory_kind == "" and _learning.is_empty() and not watch_tile_edits and not _build_active and not _build_waiting and _dirty_blocks.is_empty() and _relink.is_empty() and _loaded.is_empty():
			set_physics_process(false)
		return
	_scan_clock += delta
	if _scan_clock >= 0.25:
		var serial: int = _route_serial
		_check_scans()
		if _path.is_empty() or serial != _route_serial:
			return
	var waypoint: NavWaypoint = _path[_path_index]
	var target: Vector2 = waypoint.world
	# Portal traversal: On Portal Entered, then the blink or the gradual move.
	if waypoint.action == "portal" or waypoint.action == "portal_gradual":
		_enter_portal(waypoint)
		return
	var dx: float = target.x - host.global_position.x
	_move_axis = clampf(dx / 24.0, -1.0, 1.0) if absf(dx) > 2.0 else 0.0
	var movement: Node = _find_movement()
	var cell_size: Vector2 = _cell_size()
	var tile: float = cell_size.y
	var action: String = waypoint.action
	# Jump on jump arcs, and STEP-ASSIST on raised walk waypoints: a full-block stair stops
	# a walking body, so a close-and-higher waypoint gets a hop (slope tiles just walk).
	# A coyote jump runs off the ledge first and leaps half way through the coyote window.
	var wants_jump: bool = action == "jump" or action == "double_jump"
	if action == "coyote_jump":
		wants_jump = not host.is_on_floor() and _floor_grace >= _coyote_leap_after()
	if not wants_jump and action == "walk":
		wants_jump = target.y < host.global_position.y - 8.0 and absf(dx) < cell_size.x * 1.5 and not _slope_ahead(waypoint.cell, signi(int(dx)))
		# The middle of a small body is far below the waypoint on level ground: only a floor above its feet is a step.
		wants_jump = wants_jump and target.y + tile * 0.5 < host.global_position.y + _foot_drop() - 4.0
	# A jump that needs a running start: back up along the runway, run at the takeoff, and leap as the
	# body crosses it, so it leaves the ground with the speed the graph counted on.
	var runs_up: bool = (action == "jump" or action == "double_jump") and waypoint.run_up > 0 and not _jumped_this_segment and _path_index > 0 and not _portal_traversing
	if runs_up:
		wants_jump = _steer_run_up(waypoint, delta)
	# Strict jump positioning: walk onto the exact takeoff spot before leaping (relaxed
	# leaps the moment the jump leg starts - faster, but looser on tight arcs).
	if (action == "jump" or action == "double_jump") and jump_positioning == "strict" and not _jumped_this_segment and _path_index > 0 and not runs_up:
		var takeoff_dx: float = _path[_path_index - 1].world.x - host.global_position.x
		if absf(takeoff_dx) > 4.0:
			_move_axis = clampf(takeoff_dx / 24.0, -1.0, 1.0)
			wants_jump = false
	# A crusher on the way: stand at a safe spot until the way through its area is clear.
	_crusher_waiting = near_hazards and action != "platform" and action != "portal" and action != "portal_gradual" and _crusher_wait_clock < CRUSHER_WAIT_LIMIT and _crusher_must_wait(target)
	if _crusher_waiting:
		_crusher_wait_clock += delta
		_move_axis = 0.0
		wants_jump = false
		_stuck_clock = 0.0
		_best_waypoint_distance = INF
	# Fall-through: stand over the drop, then slip below the one-way platform's surface - it
	# stops colliding once the body is past its margin, and gravity does the rest.
	if action == "fall_through" and host.is_on_floor() and absf(dx) <= arrive_distance and not _dropped_this_segment:
		_dropped_this_segment = true
		# The body has to end up past the platform's one-way margin, or it is pushed back on top.
		host.global_position.y += maxf(6.0, _one_way_margin_below() + 2.0)
		host.velocity.y = maxf(host.velocity.y, 60.0)
	# Moving-platform leg: wait on the ledge, board, ride, walk off - the platform carries.
	if action == "platform":
		if _step_ride(waypoint, delta):
			return
		wants_jump = _ride_jump
		if not wants_jump and host.is_on_floor():
			_jumped_this_segment = false
	# A platform leg coming up within the next few waypoints: a boarding cell the deck passes through
	# is waited for from outside, not stood in while the deck comes down.
	elif not _moving_platforms.is_empty():
		for ahead in range(_path_index + 1, mini(_path_index + 4, _path.size())):
			if _path[ahead].action == "platform":
				var serial: int = _route_serial
				_move_axis = _platform_approach_axis(ahead, _move_axis, delta)
				if _path.is_empty() or serial != _route_serial:
					return
				break
	# The final waypoint is the chase goal, and a chased body physically OCCUPIES its node -
	# arrival there accepts standing beside it (a body-width radius) instead of pressing
	# into the target forever (two CharacterBody2Ds grind, and the loser gets bulldozed).
	# An exact-spot route (patrol end, beside a node) arrives within Arrive Distance.
	var arrive_radius: float = arrive_distance if _path_index < _path.size() - 1 or _exact_arrival else maxf(arrive_distance, cell_size.x)
	# Arrival is checked BEFORE the drive: the arrival tick must not also steer, or every
	# instant-complete refind leaks one frame of drive and a parked agent creeps off ledges.
	# A body much taller than its cells stands with its middle more than a cell above the waypoint.
	if absf(dx) <= arrive_radius and absf(target.y - host.global_position.y) <= maxf(tile, _foot_drop()) and _may_arrive(action):
		_advance_waypoint()
		if debug_draw:
			_refresh_debug()
		return
	# Drift re-route: knocked well off the leg it is walking (and on the ground again), the
	# agent re-plans from where it actually is - once per Repath Interval at most.
	if drift_repath_distance > 0.0 and action != "platform" and not _teleport_grace and host.is_on_floor() and _repath_clock >= repath_interval and _path_index > 0:
		var leg_start: Vector2 = _path[_path_index - 1].world
		if _distance_to_segment(host.global_position, leg_start, target) > drift_repath_distance:
			_repath_clock = 0.0
			if _gives_up():
				return
			_route(_path_goal.x, _path_goal.y, _goal_mode)
			repathed.emit()
			return
	# A jump, drop or fall that came down somewhere else is re-planned from where it landed. It is not a
	# stuck event: nothing was blocked. Missing the same one again is left to the stuck watchdog, so a
	# jump the body cannot make fires On Waypoint Stuck instead of being retried for ever.
	if auto_control and not host.is_on_floor():
		var leaping: bool = _jumped_this_segment or _dropped_this_segment or action == "fall" or action == "coyote_jump"
		if leaping and action != "walk" and action != "platform":
			_awaiting_landing = true
	elif auto_control and _awaiting_landing:
		_awaiting_landing = false
		if not _teleport_grace and not _riding_moving_platform() and host.global_position.distance_to(target) > _tile_wide() * 1.5:
			if _replan_missed_leg():
				return
	_teleport_grace = false
	# Stuck watchdog: no progress toward the waypoint for Stuck Timeout -> On Waypoint Stuck
	# and a fresh route from wherever the agent actually is.
	var waypoint_gap: float = host.global_position.distance_to(target)
	if waypoint_gap < _best_waypoint_distance - 1.0:
		_best_waypoint_distance = waypoint_gap
		_stuck_clock = 0.0
		_body_waits = 0
	else:
		_stuck_clock += delta
		if _stuck_clock >= maxf(stuck_timeout, 0.1):
			_stuck_clock = 0.0
			# Someone standing in the way may move on: two more timeouts before it counts as stuck.
			if _body_waits < 2 and _body_in_the_way(target):
				_body_waits += 1
			else:
				_body_waits = 0
				_best_waypoint_distance = INF
				waypoint_stuck.emit()
				if _gives_up():
					return
				_route(_path_goal.x, _path_goal.y, _goal_mode)
				repathed.emit()
	if auto_control:
		var takeoff_window: float = coyote_time if action != "coyote_jump" else _coyote_window()
		var start_jump: bool = wants_jump and not _jumped_this_segment and (host.is_on_floor() or _floor_grace <= takeoff_window)
		if start_jump:
			_jumped_this_segment = true
			_jump_released = false
			_jump_release_velocity = _release_velocity_for(target)
			# An arc that needs (nearly) the whole jump must never be cut - releasing a
			# near-max jump on its first frames kills the climb. Variable jump only arms
			# when there is clear headroom, and never on a double or coyote jump (both need
			# every bit of air time the jump has).
			var full_rise: float = absf(float(movement.get("jump_velocity"))) if movement != null else absf(fallback_jump_velocity)
			if _jump_release_velocity >= full_rise * 0.85 or action == "double_jump" or action == "coyote_jump" or action == "platform" or waypoint.hold_jump:
				_jump_release_velocity = 0.0
		# Double jump: the second leap fires at the top of the first, the moment the flight that judged
		# the link presses it. A jump box set by hand has no flight and keeps its slightly early press.
		var top_speed: float = 0.0 if _jumps_are_flown() else -40.0
		var second_jump: bool = action == "double_jump" and _jumped_this_segment and not _second_jump_done and not host.is_on_floor() and host.velocity.y >= top_speed
		if second_jump:
			_second_jump_done = true
		# Variable jump: once remaining upward speed is just enough for THIS arc's rise,
		# release - flat gap hops stay low, tall ledges get the full jump.
		var release_now: bool = variable_jump and _jumped_this_segment and not _jump_released and host.velocity.y < 0.0 and absf(host.velocity.y) <= _jump_release_velocity
		if movement != null:
			# The standard drive seam on the movement sibling - its accel, coyote time, and
			# jump feel all still apply under AI control.
			movement.set("ai_controlled", true)
			movement.set("ai_move_axis", _move_axis)
			if start_jump or second_jump:
				movement.jump()
			if release_now and movement.has_method("jump_released"):
				_jump_released = true
				movement.jump_released()
		else:
			# No movement sibling: the built-in fallback drives the CharacterBody2D itself,
			# so ANY body pathfinds out of the box (attach one behavior, done).
			host.velocity.y = minf(host.velocity.y + fallback_gravity * delta, 1000.0)
			host.velocity.x = _move_axis * fallback_move_speed
			if start_jump or second_jump:
				host.velocity.y = fallback_jump_velocity
			if release_now:
				_jump_released = true
				host.velocity.y *= 0.45
			host.move_and_slide()
	if debug_draw:
		_refresh_debug()

# @ace_action
# @ace_featured
# @ace_name("Build Nav Graph From Tilemap")
# @ace_description("Scans a TileMapLayer's physics tiles into the navigation graph: standable cells become nodes, adjacent cells (one step up or down - stairs and tile slopes) become WALK links, and jump arcs / fall drops connect the rest, sized to the sibling PlatformerMovement's real jump. One-way tiles become jump-through platforms an agent can drop through. Call once on ready; Regenerate after level edits. Fires On Nav Graph Built.")
# @ace_display_template("Build nav graph from [i]{tilemap}[/i]")
# @ace_codegen_template("$PlatformerPathfinding.build_nav_graph({tilemap})")
func build_nav_graph(tilemap: Node) -> void:
	var none: Array[TileMapLayer] = []
	_build_layers(tilemap as TileMapLayer, none)

# @ace_action
# @ace_name("Add Tile Layer To Nav Graph")
# @ace_description("Reads one more TileMapLayer into the same nav graph, such as a layer that holds only the platforms, and rebuilds that area. Auto Build already takes every layer the body collides with. The layer needs the first one's tile size and scale, a whole number of tiles away. Adding one twice does nothing; with no graph yet it builds from this layer.")
# @ace_display_template("Add tile layer [i]{layer}[/i] to the nav graph")
# @ace_param(layer, desc: "The TileMapLayer to add.")
# @ace_codegen_template("$PlatformerPathfinding.add_tile_layer_to_nav_graph({layer})")
func add_tile_layer_to_nav_graph(layer: Node) -> void:
	_use_shared_map()
	var added: TileMapLayer = layer as TileMapLayer
	if added == null or added.tile_set == null:
		return
	if _tilemap == null or _custom_grid:
		build_nav_graph(added)
		return
	if _read_layers().has(added) or not _layer_fits(added):
		return
	_extra_layers.append(added)
	if _nodes.is_empty() or _graph_building():
		regenerate_nav_graph()
		return
	var area: Rect2i = added.get_used_rect()
	if area.size != Vector2i.ZERO:
		area.position += _layer_offset(added)
		_regenerate_cells(area)

# @ace_action
# @ace_name("Regenerate Nav Graph")
# @ace_description("Rebuilds the graph from the same map (after runtime tile edits, Set Tile State or Scan Collision Bodies). A build that is still running starts over, so the graph always matches the map as it stands now.")
# @ace_codegen_template("$PlatformerPathfinding.regenerate_nav_graph()")
func regenerate_nav_graph() -> void:
	if not _has_grid():
		_abandon_build()
		_nodes.clear()
		_edges.clear()
		_states.clear()
		_blocking.clear()
		_blocking_down.clear()
		return
	_apply_scans_if_any()
	_start_build()

# @ace_action
# @ace_name("Set Build Budget")
# @ace_description("How many milliseconds of each physics frame a nav graph build may use. A level too big to build in that time builds a few milliseconds per frame (Is Building Nav Graph is true meanwhile, Build Progress says how far it is, and On Nav Graph Built fires once at the end); a small one is done inside the Build Nav Graph call. 0 builds everything in one call.")
# @ace_param(milliseconds, desc: "Milliseconds of each frame the build may use (0 = no limit).")
# @ace_codegen_template("$PlatformerPathfinding.set_build_budget({milliseconds})")
func set_build_budget(milliseconds: float) -> void:
	build_budget_ms = milliseconds

# @ace_action
# @ace_name("Set Run Up Jumps")
# @ace_description("On (default): a jump that only lands with a running start is planned, and the agent backs up along the runway behind the takeoff, runs at it and leaps. Off: every jump leaves from a standstill, so only gaps a standing jump clears are crossed. Regenerate Nav Graph afterwards.")
# @ace_param(enabled, desc: "On to plan jumps with a running start.")
# @ace_codegen_template("$PlatformerPathfinding.set_run_up_jumps({enabled})")
func set_run_up_jumps(enabled: bool) -> void:
	run_up_jumps = enabled

# @ace_action
# @ace_featured
# @ace_name("Find Path To")
# @ace_description("Routes to a world position and starts moving. Mode "reach" fails (On Path Failed) when the spot itself is unreachable; "nearest" never fails on a cut-off spot - it goes as close as it can get. Fires On Path Found / On Path Failed. The words for mode are the constants MODE_NEAREST, MODE_REACH.")
# @ace_display_template("Find path to ([b]{x}[/b], [b]{y}[/b]) mode [b]{mode}[/b]")
# @ace_param_options(mode nearest, reach)
# @ace_codegen_template("$PlatformerPathfinding.find_path_to({x}, {y}, "{mode}")")
func find_path_to(x: float, y: float, mode: String) -> void:
	_cancel_patrol_for_route()
	_stop_following()
	_side_request = null
	_exact_final = NAN
	_route(x, y, mode)

# @ace_action
# @ace_name("Find Path To Node")
# @ace_description("Routes to another node's position AND keeps following it: the route auto-refreshes every Repath Interval once the node has moved Repath Threshold pixels (firing On Repath) - one call chases forever. Stop Pathfinding ends the follow. The words for mode are the constants MODE_NEAREST, MODE_REACH.")
# @ace_param_options(mode nearest, reach)
# @ace_codegen_template("$PlatformerPathfinding.find_path_to_node({target}, "{mode}")")
func find_path_to_node(target: Node, mode: String) -> void:
	if target is Node2D:
		_cancel_patrol_for_route()
		_side_request = null
		_exact_final = NAN
		# The follow is set before the route, so an On Path Failed handler can still end it.
		_stop_following()
		_following = true
		_follow_target = target
		_goal_mode = mode
		_repath_clock = 0.0
		_follow_asked = (target as Node2D).global_position
		_wake()
		_route(_follow_asked.x, _follow_asked.y, mode)
	else:
		path_failed.emit()

# @ace_action
# @ace_name("Stop Pathfinding")
# @ace_description("Clears the path (and any patrol, Jump Toward or portal in progress) and releases the movement pack back to the keyboard (ai_controlled off).")
# @ace_codegen_template("$PlatformerPathfinding.stop_pathfinding()")
func stop_pathfinding() -> void:
	_loaded = {}
	_held = false
	_ride_held = false
	_stop_following()
	_forget_trouble()
	_patrol_memory_kind = ""
	_after_build = Callable()
	_end_patrol()
	_side_request = null
	_jump_toward_active = false
	_release_claim()
	if _portal_traversing or _portal_paused:
		_portal_traversing = false
		_portal_paused = false
		_set_movement_processing(true)
	_finish_path()

# @ace_action
# @ace_name("Set Auto Control")
# @ace_description("On (default): the behavior drives the sibling PlatformerMovement. Off: paths still compute - read Path Move Axis / Path Wants Jump / Current Waypoint X/Y and drive anything you like.")
# @ace_codegen_template("$PlatformerPathfinding.set_auto_control({enabled})")
func set_auto_control(enabled: bool) -> void:
	auto_control = enabled
	if not enabled:
		var movement: Node = _find_movement()
		if movement != null:
			movement.set("ai_controlled", false)

# @ace_action
# @ace_name("Set Ledge Restriction")
# @ace_description("Patrol discipline: on, routes may only WALK - no jumps, no portals, and no drops beyond Ledge Leniency, so the agent stays on its platform. Applies from the next Find Path To.")
# @ace_codegen_template("$PlatformerPathfinding.set_ledge_restriction({enabled})")
func set_ledge_restriction(enabled: bool) -> void:
	ledge_restriction = enabled

# @ace_action
# @ace_name("Set Ledge Leniency")
# @ace_description("With Ledge Restriction on, drops up to this many pixels are still allowed (a patroller may hop down one step but never off the tower).")
# @ace_codegen_template("$PlatformerPathfinding.set_ledge_leniency({pixels})")
func set_ledge_leniency(pixels: float) -> void:
	ledge_leniency = pixels

# @ace_action
# @ace_name("Set Jump Positioning")
# @ace_description("relaxed (default): leap the moment a jump leg starts. strict: walk onto the exact takeoff spot first - slower but precise on tight arcs. The words for mode are the constants MODE_RELAXED, MODE_STRICT.")
# @ace_param_options(mode relaxed, strict)
# @ace_codegen_template("$PlatformerPathfinding.set_jump_positioning("{mode}")")
func set_jump_positioning(mode: String) -> void:
	jump_positioning = mode

# @ace_action
# @ace_name("Set Coyote Time")
# @ace_description("Grace window (s) for AI jumps just after running off the takeoff ledge.")
# @ace_codegen_template("$PlatformerPathfinding.set_coyote_time({seconds})")
func set_coyote_time(seconds: float) -> void:
	coyote_time = seconds

# @ace_action
# @ace_name("Set Repath Interval")
# @ace_description("While following a node, how often the route may refresh (chase freshness vs cost).")
# @ace_codegen_template("$PlatformerPathfinding.set_repath_interval({seconds})")
func set_repath_interval(seconds: float) -> void:
	repath_interval = seconds

# @ace_action
# @ace_name("Set Repath Threshold")
# @ace_description("The route only refreshes when the followed node has moved at least this many pixels.")
# @ace_codegen_template("$PlatformerPathfinding.set_repath_threshold({pixels})")
func set_repath_threshold(pixels: float) -> void:
	repath_threshold = pixels

# @ace_action
# @ace_name("Set Max Paths Per Tick")
# @ace_description("The SHARED budget across every agent: at most this many route computations per physics tick - extras defer a tick (Is Path Pending) instead of spiking the frame. 0 or less means no limit. The difference between 20 chasers working and not.")
# @ace_codegen_template("$PlatformerPathfinding.set_max_paths_per_tick({count})")
func set_max_paths_per_tick(count: int) -> void:
	_shared_max_paths_per_tick = count

# @ace_action
# @ace_name("Add Portal")
# @ace_description("Links two world positions as an instant PORTAL: an agent whose route uses it walks to the entrance and blinks to the exit (fires On Portal Entered, then On Portal Taken). Bidirectional works both ways. Portals join the graph immediately and survive Regenerate; adding one with the same two ends again keeps one. Add Instant Portal adds a cost and a tag; Add Gradual Portal moves the agent instead of blinking it.")
# @ace_codegen_template("$PlatformerPathfinding.add_portal({from_x}, {from_y}, {to_x}, {to_y}, {bidirectional})")
func add_portal(from_x: float, from_y: float, to_x: float, to_y: float, bidirectional: bool) -> void:
	_add_portal_once(Vector2(from_x, from_y), Vector2(to_x, to_y), bidirectional, "instant", 1.0, 0.0, "")

# @ace_action
# @ace_name("Clear Portals")
# @ace_description("Removes every registered portal and elevator stop (takes effect on the next Regenerate Nav Graph).")
# @ace_codegen_template("$PlatformerPathfinding.clear_portals()")
func clear_portals() -> void:
	_use_shared_map()
	_portals.clear()
	_elevator_stops.clear()
	regenerate_nav_graph()

# @ace_action
# @ace_name("Add Hazard")
# @ace_description("Marks a world-space rectangle as hazardous. Deadly: routes NEVER pass through it (spikes, lava). Not deadly: routes pay Danger Cost Multiplier to cross, so it is taken only when no clean way exists (fire patches, slow mud). Applies to routing instantly - no rebuild - and On Hazard Entered fires if the agent ends up inside one anyway. Last Hazard Id names it for Remove Hazard.")
# @ace_param(x, desc: "World X of the top-left corner.")
# @ace_param(y, desc: "World Y of the top-left corner.")
# @ace_codegen_template("$PlatformerPathfinding.add_hazard({x}, {y}, {width}, {height}, {deadly})")
func add_hazard(x: float, y: float, width: float, height: float, deadly: bool) -> void:
	_use_shared_map()
	var hazard: NavHazard = NavHazard.new()
	hazard.id = _take_hazard_id()
	hazard.kind = "rect"
	hazard.rect = Rect2(x, y, width, height)
	hazard.deadly = deadly
	_claim_entry(hazard)
	_hazards.append(hazard)
	_last_hazard_id = hazard.id
	# A hazard is watched per frame (On Hazard Entered fires on the way in), so a parked
	# agent starts paying for its tick again the moment one exists.
	set_physics_process(true)

# @ace_action
# @ace_name("Clear Hazards")
# @ace_description("Removes every hazard of every kind and forgets the hazard groups (routing sees the change immediately).")
# @ace_codegen_template("$PlatformerPathfinding.clear_hazards()")
func clear_hazards() -> void:
	_use_shared_map()
	_map_revision += 1
	_hazards.clear()
	_hazard_groups.clear()

# @ace_action
# @ace_name("Add Hazard Group")
# @ace_description("Treats every node of a group as a hazard shaped like its collision shapes (one tile when it has none), looked at about four times a second: nodes that join are added, nodes that leave the group or are freed are removed, and agents whose way goes through a new one plan again. A node with a hazard added by hand keeps that one. Run it again to change Deadly.")
# @ace_display_template("Treat group [b]{group}[/b] as hazards, deadly [b]{deadly}[/b]")
# @ace_param(group, hint: group_reference, default_code: "", desc: "The group of hazard nodes, in quotes.")
# @ace_param(deadly, desc: "Deadly blocks routes; off only makes them costly.")
# @ace_codegen_template("$PlatformerPathfinding.add_hazard_group({group}, {deadly})")
func add_hazard_group(group: String, deadly: bool) -> void:
	_use_shared_map()
	if group == "":
		return
	_hazard_groups[group] = deadly
	_scan_hazard_groups()
	set_physics_process(true)

# @ace_action
# @ace_name("Remove Hazard Group")
# @ace_description("Stops treating a group as hazards and removes the hazards it added.")
# @ace_param(group, hint: group_reference, default_code: "", desc: "The group, in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.remove_hazard_group({group})")
func remove_hazard_group(group: String) -> void:
	_use_shared_map()
	if not _hazard_groups.erase(group):
		return
	_map_revision += 1
	for index in range(_hazards.size() - 1, -1, -1):
		if _hazards[index].group == group:
			_hazards.remove_at(index)
	_scan_hazard_groups()

# @ace_action
# @ace_name("Clear Hazards Of Kind")
# @ace_description("Removes the hazards of one kind: areas (rectangles and circles), marked tiles, hazards from nodes (hazard groups included) or crushers. The words for kind are the constants KIND_AREAS, KIND_TILES, KIND_FROM_NODES, KIND_CRUSHERS.")
# @ace_param(kind, options: areas=Areas|tiles=Tiles|from_nodes=From nodes|crushers=Crushers, default_word: areas, desc: "Which hazards to remove.")
# @ace_codegen_template("$PlatformerPathfinding.clear_hazards_of_kind("{kind}")")
func clear_hazards_of_kind(kind: String) -> void:
	_use_shared_map()
	if not ["areas", "tiles", "from_nodes", "crushers"].has(kind):
		push_warning("[PlatformerPathfinding] Clear Hazards Of Kind: unknown kind '%s' (areas, tiles, from_nodes, crushers)." % kind)
		return
	_map_revision += 1
	# Groups would put their nodes straight back.
	if kind == "from_nodes":
		_hazard_groups.clear()
	for index in range(_hazards.size() - 1, -1, -1):
		var hazard: NavHazard = _hazards[index]
		var its_kind: String = "areas"
		if hazard.crusher:
			its_kind = "crushers"
		elif hazard.kind == "tile":
			its_kind = "tiles"
		elif hazard.kind == "shape" or hazard.kind == "tracked":
			its_kind = "from_nodes"
		if its_kind == kind:
			_hazards.remove_at(index)

# @ace_action
# @ace_name("Add Moving Platform")
# @ace_description("Registers a moving platform (an AnimatableBody2D you animate) by its two travel endpoints: the graph gains a PLATFORM link between the ledges beside the deck at each end, and an agent routed across it WAITS on the ledge, boards, rides, and walks off at the far side. The deck is measured from the node's collision shapes. A ledge must be level with the deck top (within half a tile) and at most half a tile from its edge, and each stop should last about a second. Survives Regenerate. The pack never moves the platform - your sheet animates it between exactly these endpoints.")
# @ace_codegen_template("$PlatformerPathfinding.add_moving_platform({platform}, {from_x}, {from_y}, {to_x}, {to_y})")
func add_moving_platform(platform: Node, from_x: float, from_y: float, to_x: float, to_y: float) -> void:
	_use_shared_map()
	if not (platform is Node2D):
		return
	var from: Vector2 = Vector2(from_x, from_y)
	var to: Vector2 = Vector2(to_x, to_y)
	# Every agent of a shared map may register the same platform; one copy is kept.
	for existing in _moving_platforms:
		if is_instance_valid(existing.node) and existing.node == platform and ((existing.a.distance_to(from) < 1.0 and existing.b.distance_to(to) < 1.0) or (existing.a.distance_to(to) < 1.0 and existing.b.distance_to(from) < 1.0)):
			return
	var ride: NavRide = NavRide.new()
	ride.node = platform as Node2D
	ride.a = from
	ride.b = to
	ride.id = _next_ride_id
	_next_ride_id += 1
	_measure_deck(ride)
	_moving_platforms.append(ride)
	if not _nodes.is_empty():
		_apply_moving_platform(ride)

# @ace_action
# @ace_name("Remove Moving Platform")
# @ace_description("Unregisters one moving platform: its links go at once and agents routed over it plan again. A platform that is not registered does nothing.")
# @ace_param(platform, desc: "The platform node given to Add or Learn Moving Platform.")
# @ace_codegen_template("$PlatformerPathfinding.remove_moving_platform({platform})")
func remove_moving_platform(platform: Node) -> void:
	_use_shared_map()
	for index in range(_learning.size() - 1, -1, -1):
		if _learning[index].node == platform:
			_learning.remove_at(index)
	for index in range(_moving_platforms.size() - 1, -1, -1):
		if is_instance_valid(_moving_platforms[index].node) and _moving_platforms[index].node == platform:
			_drop_ride(index)

# @ace_action
# @ace_name("Clear Moving Platforms")
# @ace_description("Unregisters every moving platform (takes effect on the next Regenerate Nav Graph).")
# @ace_codegen_template("$PlatformerPathfinding.clear_moving_platforms()")
func clear_moving_platforms() -> void:
	_use_shared_map()
	_learning.clear()
	_moving_platforms.clear()
	regenerate_nav_graph()

# @ace_action
# @ace_name("Set Nav Debug Draw")
# @ace_description("Draws the active path as a line in the world (great while tuning a level).")
# @ace_codegen_template("$PlatformerPathfinding.set_nav_debug_draw({enabled})")
func set_nav_debug_draw(enabled: bool) -> void:
	debug_draw = enabled
	_refresh_debug()

# @ace_action
# @ace_name("Set Enabled")
# @ace_description("Off freezes the agent where it stands with its route, graph and settings kept, and ignores route requests; on resumes exactly where it left off.")
# @ace_param(state, desc: "On to navigate, off to freeze.")
# @ace_codegen_template("$PlatformerPathfinding.set_enabled({state})")
func set_enabled(state: bool) -> void:
	nav_enabled = state
	if not state:
		_move_axis = 0.0
		var movement: Node = _find_movement()
		if movement != null:
			movement.set("ai_move_axis", 0.0)
	else:
		_wake()

# @ace_condition
# @ace_name("Is Enabled")
# @ace_description("True while the behavior is enabled (Set Enabled, or the Nav Enabled property).")
# @ace_codegen_template("$PlatformerPathfinding.is_enabled()")
func is_enabled() -> bool:
	return nav_enabled

# @ace_action
# @ace_name("Set Path Strategy")
# @ace_description("How routes are picked from now on: balanced, shortest (fewest pixels, long jumps welcome), safest (short hops over long leaps and deep drops), ground_hugging (walks whenever it can), no_falling (never descends by air) or walk_only (never leaves its platform except by portal or moving platform). The route under way is planned again at once (after the jump or ride under way); a patrol keeps its own rules. The words for strategy are the constants STRATEGY_BALANCED, STRATEGY_SHORTEST, STRATEGY_SAFEST, STRATEGY_GROUND_HUGGING, STRATEGY_NO_FALLING, STRATEGY_WALK_ONLY.")
# @ace_display_template("Pick routes by [b]{strategy}[/b]")
# @ace_param(strategy, options: balanced|shortest|safest|ground_hugging|no_falling|walk_only, default_word: balanced, desc: "The strategy routes are priced by.")
# @ace_codegen_template("$PlatformerPathfinding.set_path_strategy("{strategy}")")
func set_path_strategy(strategy: String) -> void:
	if path_strategy == strategy:
		return
	path_strategy = strategy
	_replan_for_new_rules()

# @ace_action
# @ace_name("Set Max Traversal Drop")
# @ace_description("Jumps and falls landing more than this many pixels lower are left out of this agent's routes, so it goes down by slopes, portals and short hops instead (fall damage, heavy units). -1 = no limit. The route under way is planned again.")
# @ace_param(pixels, desc: "The deepest drop allowed, in pixels (-1 = no limit).")
# @ace_codegen_template("$PlatformerPathfinding.set_max_traversal_drop({pixels})")
func set_max_traversal_drop(pixels: float) -> void:
	if max_traversal_drop == pixels:
		return
	max_traversal_drop = pixels
	_replan_for_new_rules()

# @ace_action
# @ace_name("Set Drift Repath Distance")
# @ace_description("Knocked more than this many pixels off the leg it is walking, the agent re-plans from where it is (fires On Repath), at most once per Repath Interval. 0 = off.")
# @ace_param(pixels, desc: "How far off its leg the agent may be pushed before it re-plans (0 = off).")
# @ace_codegen_template("$PlatformerPathfinding.set_drift_repath_distance({pixels})")
func set_drift_repath_distance(pixels: float) -> void:
	drift_repath_distance = pixels

# @ace_action
# @ace_name("Set Movement Limit")
# @ace_description("Overrides a movement limit the graph is built from instead of deriving it from the movement sibling: jump height or jump distance (pixels, 0 = derive again) or max fall (pixels, negative = no limit), each with a Regenerate Nav Graph afterwards. Headroom is the open height a body needs, in tiles (1 to 8), and rebuilds the graph by itself. The words for limit are the constants LIMIT_JUMP_HEIGHT, LIMIT_JUMP_DISTANCE, LIMIT_MAX_FALL, LIMIT_HEADROOM.")
# @ace_param(limit, options: jump_height=Jump height (pixels)|jump_distance=Jump distance (pixels)|max_fall=Max fall (pixels)|headroom=Headroom (tiles), default_word: jump_height, desc: "Which limit to override.")
# @ace_param(value, desc: "The new limit: pixels, or tiles for headroom.")
# @ace_codegen_template("$PlatformerPathfinding.set_movement_limit("{limit}", {value})")
func set_movement_limit(limit: String, value: float) -> void:
	if limit == "jump_height":
		jump_height_override = value
	elif limit == "jump_distance":
		jump_distance_override = value
	elif limit == "max_fall":
		max_fall_distance = value
	elif limit == "headroom":
		headroom = clampi(roundi(value), 1, 8)
		# The standing cells themselves change, so a built graph is built again.
		if not _nodes.is_empty():
			var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
			if shared != null:
				shared.headroom = 0
			regenerate_nav_graph()
	else:
		push_warning("[PlatformerPathfinding] Set Movement Limit: unknown limit '%s' (jump_height, jump_distance, max_fall, headroom)." % limit)

# @ace_action
# @ace_name("Jump Toward")
# @ace_description("A full-strength jump straight at a point with no route at all - a lunge, a pounce, a boss leap. Works from the ground (or mid-air when the movement sibling has a jump left). Ends any route or patrol. Fires On Jump Toward Launched as it leaves the ground.")
# @ace_display_template("Jump toward ([b]{x}[/b], [b]{y}[/b])")
# @ace_param(x, desc: "World X to leap toward.")
# @ace_param(y, desc: "World Y to leap toward.")
# @ace_codegen_template("$PlatformerPathfinding.jump_toward({x}, {y})")
func jump_toward(x: float, y: float) -> void:
	if not nav_enabled or host == null:
		return
	stop_pathfinding()
	_jump_toward_target = Vector2(x, y)
	_jump_toward_active = true
	_jump_toward_launched = false
	_jump_toward_airborne = false
	_wake()

# @ace_action
# @ace_name("Teleport To")
# @ace_description("Moves the agent to a world position instantly without throwing its route away (the drift re-route skips that tick).")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_codegen_template("$PlatformerPathfinding.teleport_to({x}, {y})")
func teleport_to(x: float, y: float) -> void:
	if host == null:
		return
	host.global_position = Vector2(x, y)
	host.velocity = Vector2.ZERO
	_teleport_grace = true
	_best_waypoint_distance = INF
	_stuck_clock = 0.0

# @ace_action
# @ace_name("Start Patrol")
# @ace_description("Patrols the platform the agent stands on: walks to one end, waits Dwell seconds, turns, and repeats. The ends are found from the graph (ledges and walls, slopes and stairs included); Edge Distance keeps it that many pixels back from each end. Any route request ends the patrol.")
# @ace_display_template("Patrol the platform, waiting [b]{dwell}[/b] s at each end, [b]{edge_distance}[/b] px back from it")
# @ace_param(dwell, desc: "Seconds to wait at each end (0 = turn straight around).")
# @ace_param(edge_distance, desc: "Pixels to stay back from each end.")
# @ace_codegen_template("$PlatformerPathfinding.start_patrol({dwell}, {edge_distance})")
func start_patrol(dwell: float, edge_distance: float) -> void:
	if not nav_enabled or host == null:
		return
	stop_pathfinding()
	if _nodes.is_empty():
		_auto_build()
	if _graph_building():
		_after_build = start_patrol.bind(dwell, edge_distance)
		return
	_patrol_dwell = maxf(dwell, 0.0)
	_patrol_edge = maxf(edge_distance, 0.0)
	if not _measure_patrol_ends():
		_fail("no_start_node")
		return
	_patrolling = true
	_patrol_dwelling = false
	_patrol_dir = 1 if (_patrol_ends[1] as Vector2).x - host.global_position.x >= host.global_position.x - (_patrol_ends[0] as Vector2).x else -1
	_patrol_walk()

# @ace_action
# @ace_name("Stop Patrol")
# @ace_description("Ends the patrol; the agent stands where it is.")
# @ace_codegen_template("$PlatformerPathfinding.stop_patrol()")
func stop_patrol() -> void:
	stop_pathfinding()

# @ace_condition
# @ace_name("Is Patrolling")
# @ace_description("True while a Start Patrol patrol is running (walking or dwelling).")
# @ace_codegen_template("$PlatformerPathfinding.is_patrolling()")
func is_patrolling() -> bool:
	return _patrolling

# @ace_expression
# @ace_name("Patrol Direction")
# @ace_description("-1 walking left, 1 walking right, 0 while dwelling at an end or not patrolling. Handy for flipping the sprite.")
# @ace_codegen_template("$PlatformerPathfinding.patrol_direction()")
func patrol_direction() -> int:
	if not _patrolling or _patrol_dwelling:
		return 0
	if _patrol_markers.is_empty():
		return _patrol_dir
	var marker: Node2D = _patrol_markers[_patrol_marker_index] if _patrol_marker_index >= 0 and _patrol_marker_index < _patrol_markers.size() else null
	if host == null or not is_instance_valid(marker):
		return 0
	return int(signf(marker.global_position.x - host.global_position.x))

# @ace_action
# @ace_name("Find Path To Nearest Ledge")
# @ace_description("Routes to the nearest edge of the agent's platform in a direction, stopping Distance pixels back from it; any takes the nearer ledge on either side. Fails (On Path Failed, reason no_ledge) when the platform has no ledge that way. The words for direction are the constants DIRECTION_LEFT, DIRECTION_RIGHT, DIRECTION_ANY.")
# @ace_param(direction, options: left|right|any, default_word: left, desc: "Which way to look for the ledge.")
# @ace_param(distance, desc: "Pixels to stop short of the edge.")
# @ace_codegen_template("$PlatformerPathfinding.find_path_to_nearest_ledge("{direction}", {distance})")
func find_path_to_nearest_ledge(direction: String, distance: float) -> void:
	_cancel_patrol_for_route()
	_stop_following()
	_side_request = null
	if _nodes.is_empty():
		_auto_build()
	if _graph_building():
		_after_build = find_path_to_nearest_ledge.bind(direction, distance)
		return
	var facing: int = _ledge_facing(direction)
	var ledge: Vector2i = _nearest_ledge_cell(facing)
	if ledge == Vector2i.MAX:
		_fail("no_ledge")
		return
	var spot: Vector2 = _cell_world(ledge) - Vector2(float(facing) * distance, 0.0)
	_exact_final = spot.x
	_route(spot.x, spot.y, "nearest")

# @ace_action
# @ace_name("Find Path To Node Side")
# @ace_description("Routes to a spot BESIDE a node instead of onto it, Distance pixels between the edges of the two bodies: left, right, or any (the nearer side, falling back to the other when it has no ground). Fires On Node Side Reached on arrival there; Reached Side says which side. The words for side are the constants SIDE_ANY, SIDE_LEFT, SIDE_RIGHT.")
# @ace_param(target, desc: "The node to stand beside.")
# @ace_param(side, options: any|left|right, default_word: any, desc: "Which side of it to stand on.")
# @ace_param(distance, desc: "Gap in pixels between the edges of the two bodies (their middles stay at least one tile apart).")
# @ace_codegen_template("$PlatformerPathfinding.find_path_to_node_side({target}, "{side}", {distance})")
func find_path_to_node_side(target: Node, side: String, distance: float) -> void:
	_cancel_patrol_for_route()
	_stop_following()
	_reached_side = 0
	if not (target is Node2D) or host == null:
		_fail("no_target")
		return
	if _graph_building():
		_after_build = find_path_to_node_side.bind(target, side, distance)
		return
	var at: Vector2 = (target as Node2D).global_position
	# The distance is between the two bodies' edges; their middles are never closer than one tile.
	var target_half: float = 0.0
	if not (target as Node).find_children("*", "CollisionShape2D", true, false).is_empty() or not (target as Node).find_children("*", "CollisionPolygon2D", true, false).is_empty() or target is CollisionShape2D or target is CollisionPolygon2D:
		target_half = _own_box(target as Node2D).size.x * 0.5
	var gap: float = maxf(_tile_wide(), target_half + _body_half_extents().x + maxf(distance, 0.0))
	var facing: int = 1
	if side == "left":
		facing = -1
	elif side == "any" and host.global_position.x < at.x:
		facing = -1
	var spot: Vector2 = at + Vector2(gap * float(facing), 0.0)
	if side == "any" and _nearest_node(spot, 1) == Vector2i.MAX:
		facing = -facing
		spot = at + Vector2(gap * float(facing), 0.0)
	_side_request = NavSideRequest.new()
	_side_request.node = target
	_side_request.side = facing
	_side_request.spot = spot
	_exact_final = spot.x
	_route(spot.x, spot.y, "nearest")

# @ace_expression
# @ace_name("Reached Side")
# @ace_description("Which side Find Path To Node Side arrived on: -1 left, 1 right, 0 none yet.")
# @ace_codegen_template("$PlatformerPathfinding.reached_side()")
func reached_side() -> int:
	return _reached_side

# @ace_expression
# @ace_name("Jump Toward Target")
# @ace_description("The point the running Jump Toward is aimed at (zero when none is running).")
# @ace_codegen_template("$PlatformerPathfinding.jump_toward_target()")
func jump_toward_target() -> Vector2:
	return _jump_toward_target if _jump_toward_active else Vector2.ZERO

# @ace_expression
# @ace_name("Coyote Timer")
# @ace_description("Seconds of coyote grace left after running off a ledge (0 on the ground or once it has run out).")
# @ace_codegen_template("$PlatformerPathfinding.coyote_timer()")
func coyote_timer() -> float:
	if host == null or host.is_on_floor():
		return 0.0
	return maxf(_coyote_window() - _floor_grace, 0.0)

# @ace_expression
# @ace_name("Stopping Distance")
# @ace_description("Pixels the body needs to stop from its present speed, from the movement pack's deceleration (0 when it stops at once).")
# @ace_codegen_template("$PlatformerPathfinding.stopping_distance()")
func stopping_distance() -> float:
	if host == null:
		return 0.0
	var movement: Node = _find_movement()
	var slowing: Variant = movement.get("deceleration") if movement != null else null
	if slowing == null or float(slowing) <= 0.0:
		return 0.0
	return host.velocity.x * host.velocity.x / (2.0 * float(slowing))

# @ace_expression
# @ace_name("Estimated Velocity X")
# @ace_description("The horizontal speed (px/s) the route is asking for right now - Path Move Axis times the run speed.")
# @ace_codegen_template("$PlatformerPathfinding.estimated_velocity_x()")
func estimated_velocity_x() -> float:
	return _move_axis * _run_speed() if not _path.is_empty() else 0.0

# @ace_expression
# @ace_name("Path Cost")
# @ace_description("The total cost of the active route under the current strategy (0 with no route).")
# @ace_codegen_template("$PlatformerPathfinding.path_cost()")
func path_cost() -> float:
	return _path_cost if not _path.is_empty() else 0.0

# @ace_expression
# @ace_name("Path End")
# @ace_description("Where the active route actually ends - in nearest mode this can differ from the asked-for spot.")
# @ace_codegen_template("$PlatformerPathfinding.path_end()")
func path_end() -> Vector2:
	return _path.back().world if not _path.is_empty() else Vector2.ZERO

# @ace_expression
# @ace_name("Path Target")
# @ace_description("The world position the last route was asked for.")
# @ace_codegen_template("$PlatformerPathfinding.path_target()")
func path_target() -> Vector2:
	return _path_goal

# @ace_expression
# @ace_name("Path Goal Cell")
# @ace_description("The grid cell the last route ended on (the asked-for spot snapped to walkable ground).")
# @ace_codegen_template("$PlatformerPathfinding.path_goal_cell()")
func path_goal_cell() -> Vector2i:
	return _path_goal_cell

# @ace_expression
# @ace_name("Path Fail Reason")
# @ace_description("Why the last route failed: no_graph, no_start_node, no_goal_node, no_path, max_nodes_reached, no_ledge, no_target or no_progress (Give Up After). Empty after a success.")
# @ace_codegen_template("$PlatformerPathfinding.path_fail_reason()")
func path_fail_reason() -> String:
	return _fail_reason

# @ace_expression
# @ace_name("Path Queue Size")
# @ace_description("How many agents are waiting on the shared per-tick route budget right now.")
# @ace_codegen_template("$PlatformerPathfinding.path_queue_size()")
func path_queue_size() -> int:
	var waiting: int = 0
	for agent_id in _agent_ids.keys():
		var queued: PlatformerPathfinding = instance_from_id(agent_id) as PlatformerPathfinding if is_instance_id_valid(agent_id) else null
		if queued != null and queued._path_pending:
			waiting += 1
	return waiting

# @ace_expression
# @ace_name("Waypoint Position")
# @ace_description("The world position of a waypoint of the active route (zero out of range).")
# @ace_param(index, desc: "Waypoint index, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.waypoint_position({index})")
func waypoint_position(index: int) -> Vector2:
	return _path[index].world if index >= 0 and index < _path.size() else Vector2.ZERO

# @ace_expression
# @ace_name("Waypoint Cell")
# @ace_description("The grid cell of a waypoint of the active route ((-1, -1) out of range).")
# @ace_param(index, desc: "Waypoint index, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.waypoint_cell({index})")
func waypoint_cell(index: int) -> Vector2i:
	return _path[index].cell if index >= 0 and index < _path.size() else Vector2i(-1, -1)

# @ace_expression
# @ace_name("Waypoint Action")
# @ace_description("How a waypoint is reached: walk, jump, double_jump, coyote_jump, fall, fall_through, portal, portal_gradual or platform (empty out of range).")
# @ace_param(index, desc: "Waypoint index, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.waypoint_action({index})")
func waypoint_action(index: int) -> String:
	return _path[index].action if index >= 0 and index < _path.size() else ""

# @ace_expression
# @ace_name("Distance To Waypoint")
# @ace_description("Pixels from the agent to its current waypoint (0 with no route).")
# @ace_codegen_template("$PlatformerPathfinding.distance_to_waypoint()")
func distance_to_waypoint() -> float:
	if _path.is_empty() or host == null:
		return 0.0
	return host.global_position.distance_to(_path[_path_index].world)

# @ace_expression
# @ace_name("Angle To Waypoint")
# @ace_description("Degrees from the agent to its current waypoint (0 with no route).")
# @ace_codegen_template("$PlatformerPathfinding.angle_to_waypoint()")
func angle_to_waypoint() -> float:
	if _path.is_empty() or host == null:
		return 0.0
	return rad_to_deg(host.global_position.angle_to_point(_path[_path_index].world))

# @ace_action
# @ace_name("Set Crowd Arrivals")
# @ace_description("On: agents routing to the same spot each claim a landing node, so later arrivals stand beside it instead of stacking on one pixel.")
# @ace_param(enabled, desc: "On to spread arrivals.")
# @ace_codegen_template("$PlatformerPathfinding.set_crowd_arrivals({enabled})")
func set_crowd_arrivals(enabled: bool) -> void:
	crowd_arrivals = enabled
	if not enabled:
		_release_claim()

# @ace_action
# @ace_name("Set Multi Agent Avoidance")
# @ace_description("On: routes pay extra for cells other agents stand on or are about to walk, so a pack fans out over different ways.")
# @ace_param(enabled, desc: "On to avoid other agents' routes.")
# @ace_codegen_template("$PlatformerPathfinding.set_multi_agent_avoidance({enabled})")
func set_multi_agent_avoidance(enabled: bool) -> void:
	multi_agent_avoidance = enabled

# @ace_action
# @ace_name("Set Separation Setting")
# @ace_description("Changes an idle separation setting: distance (personal space in pixels, 0 = off), cooldown (seconds of rest after giving up) or give_up_time (seconds of trying before resting). The words for setting are the constants SETTING_DISTANCE, SETTING_COOLDOWN, SETTING_GIVE_UP_TIME.")
# @ace_param(setting, options: distance|cooldown|give_up_time, default_word: distance, desc: "Which setting to change.")
# @ace_param(value, desc: "Its new value.")
# @ace_codegen_template("$PlatformerPathfinding.set_separation_setting("{setting}", {value})")
func set_separation_setting(setting: String, value: float) -> void:
	if setting == "distance":
		idle_separation = maxf(value, 0.0)
		if idle_separation > 0.0:
			_register_agent()
			_wake()
	elif setting == "cooldown":
		separation_cooldown = maxf(value, 0.0)
	elif setting == "give_up_time":
		separation_give_up_time = maxf(value, 0.0)
	else:
		push_warning("[PlatformerPathfinding] Set Separation Setting: unknown setting '%s' (distance, cooldown, give_up_time)." % setting)

# @ace_expression
# @ace_name("Nearby Agent Count")
# @ace_description("How many other agents on the same map stand within a radius of this one.")
# @ace_param(radius, desc: "Radius in pixels.")
# @ace_codegen_template("$PlatformerPathfinding.nearby_agent_count({radius})")
func nearby_agent_count(radius: float) -> int:
	if host == null:
		return 0
	var count: int = 0
	for agent in _other_agents():
		if agent.host.global_position.distance_to(host.global_position) <= radius:
			count += 1
	return count

# @ace_condition
# @ace_name("Is At Ledge")
# @ace_description("True while the agent stands on the edge node of its platform.")
# @ace_codegen_template("$PlatformerPathfinding.is_at_ledge()")
func is_at_ledge() -> bool:
	if host == null:
		return false
	var here: Vector2i = _nearest_node(host.global_position, 1)
	return here != Vector2i.MAX and _ledge_side(here) != 0

# @ace_condition
# @ace_name("Is At Island")
# @ace_description("True while the agent stands on a one-node platform.")
# @ace_codegen_template("$PlatformerPathfinding.is_at_island()")
func is_at_island() -> bool:
	if host == null:
		return false
	var here: Vector2i = _nearest_node(host.global_position, 1)
	if here == Vector2i.MAX:
		return false
	for dx in [-1, 1]:
		for dy in [-1, 0, 1]:
			if _nodes.has(here + Vector2i(dx, dy)):
				return false
	return true

# @ace_condition
# @ace_name("Is On Same Platform")
# @ace_description("True when the agent could WALK to the node - no jump or fall needed (slopes and stairs count).")
# @ace_param(target, desc: "The node to test.")
# @ace_codegen_template("$PlatformerPathfinding.is_on_same_platform({target})")
func is_on_same_platform(target: Node) -> bool:
	if not (target is Node2D):
		return false
	return is_position_on_same_platform((target as Node2D).global_position.x, (target as Node2D).global_position.y)

# @ace_condition
# @ace_name("Is Position On Same Platform")
# @ace_description("True when the agent could WALK to a world position - no jump or fall needed.")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_codegen_template("$PlatformerPathfinding.is_position_on_same_platform({x}, {y})")
func is_position_on_same_platform(x: float, y: float) -> bool:
	if host == null:
		return false
	var here: Vector2i = _nearest_node(host.global_position, 3)
	var there: Vector2i = _nearest_node(Vector2(x, y), 3)
	if here == Vector2i.MAX or there == Vector2i.MAX:
		return false
	return _walk_component(here).has(there)

# @ace_expression
# @ace_name("Nearest Ledge")
# @ace_description("The nearest ledge of the agent's platform in a direction, or on either side with any (zero when there is none). The words for direction are the constants DIRECTION_LEFT, DIRECTION_RIGHT, DIRECTION_ANY.")
# @ace_param(direction, options: left|right|any, default_word: left, desc: "Which way to look.")
# @ace_codegen_template("$PlatformerPathfinding.nearest_ledge("{direction}")")
func nearest_ledge(direction: String) -> Vector2:
	var ledge: Vector2i = _nearest_ledge_cell(_ledge_facing(direction))
	return _cell_world(ledge) if ledge != Vector2i.MAX else Vector2.ZERO

# @ace_expression
# @ace_name("Node On Platform")
# @ace_description("The nearest or furthest node of a group that stands on the agent's own platform (reachable by walking alone), or null - pick a target it can walk to. The words for which are the constants WHICH_NEAREST, WHICH_FURTHEST.")
# @ace_param(group, default_code: "", desc: "The group to search, in quotes.")
# @ace_param(which, options: nearest|furthest, default_word: nearest, desc: "Nearest or furthest.")
# @ace_codegen_template("$PlatformerPathfinding.node_on_platform({group}, "{which}")")
func node_on_platform(group: String, which: String) -> Node:
	if host == null or not is_inside_tree():
		return null
	var here: Vector2i = _nearest_node(host.global_position, 3)
	if here == Vector2i.MAX:
		return null
	var platform: Dictionary = _walk_component(here)
	var picked: Node = null
	var picked_gap: float = INF if which != "furthest" else -1.0
	for candidate in get_tree().get_nodes_in_group(group):
		if candidate == host or not (candidate is Node2D):
			continue
		var at: Vector2i = _nearest_node((candidate as Node2D).global_position, 3)
		if at == Vector2i.MAX or not platform.has(at):
			continue
		var gap: float = host.global_position.distance_to((candidate as Node2D).global_position)
		if (which == "furthest" and gap > picked_gap) or (which != "furthest" and gap < picked_gap):
			picked_gap = gap
			picked = candidate
	return picked

# @ace_action
# @ace_name("Create Obstacle Map")
# @ace_description("Starts an empty map with no TileMapLayer: Width x Height cells of Cell Size pixels from the world origin, every cell clear. Fill it with Set Tile State or Scan Collision Bodies, then Regenerate Nav Graph.")
# @ace_param(width, desc: "Width in cells.")
# @ace_param(height, desc: "Height in cells.")
# @ace_param(cell_size, desc: "Cell size in pixels (0 keeps Grid Cell Size).")
# @ace_codegen_template("$PlatformerPathfinding.create_obstacle_map({width}, {height}, {cell_size})")
func create_obstacle_map(width: int, height: int, cell_size: float) -> void:
	var store: NavSharedMap = _use_shared_map()
	var wanted: Vector2i = Vector2i(maxi(width, 1), maxi(height, 1))
	var wanted_cell: float = cell_size if cell_size > 0.0 else grid_cell_size
	if store != null and store.custom and store.creator_id != get_instance_id():
		if store.custom_size == wanted and is_equal_approx(store.cell_size, wanted_cell) and store.cell_width <= 0.0:
			# Another agent on this map tag made this grid: share it, with what has been filled in.
			_tilemap = null
			_custom_grid = true
			_custom_size = wanted
			_grid_origin = store.origin
			grid_cell_size = wanted_cell
			_grid_cell_width = 0.0
			_adopted_graph = false
			if store.nodes.is_empty() and not store.building:
				regenerate_nav_graph()
			else:
				nav_graph_built.emit()
			return
		if not store.warned_cell_size:
			store.warned_cell_size = true
			push_warning("[PlatformerPathfinding] Create Obstacle Map: map tag '%s' already holds a grid of another size, which starts over." % map_tag)
	_tilemap = null
	_custom_grid = true
	_custom_size = Vector2i(maxi(width, 1), maxi(height, 1))
	_grid_origin = Vector2.ZERO
	_grid_cell_width = 0.0
	if cell_size > 0.0:
		grid_cell_size = cell_size
	_bind_shared_map(-1)
	_record_custom_grid()
	_extra_layers.clear()
	_tile_overrides.clear()
	_body_states.clear()
	_scans.clear()
	regenerate_nav_graph()

# @ace_action
# @ace_name("Set Tile State")
# @ace_description("Overrides one cell of the map: solid, clear, jump_thru (a one-way platform), slope_left (rises to the right), slope_right (rises to the left), or jump_thru_slope_left / jump_thru_slope_right (the same slopes, one-way: walked from above, passed from below, dropped through). Overrides survive Regenerate. A graph that is already built follows by itself over the next physics ticks. The words for state are the constants STATE_SOLID, STATE_CLEAR, STATE_JUMP_THRU, STATE_SLOPE_LEFT, STATE_SLOPE_RIGHT, STATE_JUMP_THRU_SLOPE_LEFT, STATE_JUMP_THRU_SLOPE_RIGHT.")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_param(state, options: solid|clear|jump_thru|slope_left|slope_right|jump_thru_slope_left|jump_thru_slope_right, default_word: solid, desc: "The cell's new state.")
# @ace_codegen_template("$PlatformerPathfinding.set_tile_state({gx}, {gy}, "{state}")")
func set_tile_state(gx: int, gy: int, state: String) -> void:
	_use_shared_map()
	if not ["solid", "clear", "jump_thru", "slope_left", "slope_right", TILE_JUMP_THRU_SLOPE_LEFT, TILE_JUMP_THRU_SLOPE_RIGHT].has(state):
		push_warning("[PlatformerPathfinding] Set Tile State: unknown state '%s'." % state)
		return
	_tile_overrides[Vector2i(gx, gy)] = state
	# A graph that is already there follows by itself, a block of cells a tick.
	if is_inside_tree() and _has_grid() and not _nodes.is_empty():
		_mark_dirty(Vector2i(gx, gy))

# @ace_action
# @ace_name("Set Tile State At")
# @ace_description("Set Tile State for the cell under a world position. The words for state are the constants STATE_SOLID, STATE_CLEAR, STATE_JUMP_THRU, STATE_SLOPE_LEFT, STATE_SLOPE_RIGHT, STATE_JUMP_THRU_SLOPE_LEFT, STATE_JUMP_THRU_SLOPE_RIGHT.")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_param(state, options: solid|clear|jump_thru|slope_left|slope_right|jump_thru_slope_left|jump_thru_slope_right, default_word: solid, desc: "The cell's new state.")
# @ace_codegen_template("$PlatformerPathfinding.set_tile_state_at({x}, {y}, "{state}")")
func set_tile_state_at(x: float, y: float, state: String) -> void:
	var cell: Vector2i = _world_to_cell(Vector2(x, y))
	set_tile_state(cell.x, cell.y, state)

# @ace_action
# @ace_name("Scan Collision Bodies")
# @ace_description("Marks every cell covered by the StaticBody2D shapes under a node as solid (one-way shapes as jump-through) - for levels built from bodies instead of tiles. Needs a grid first (Build Nav Graph From Tilemap or Create Obstacle Map); Regenerate Nav Graph afterwards.")
# @ace_param(root, desc: "The node whose StaticBody2D descendants are scanned.")
# @ace_codegen_template("$PlatformerPathfinding.scan_collision_bodies({root})")
func scan_collision_bodies(root: Node) -> void:
	_use_shared_map()
	if not _has_grid():
		push_warning("[PlatformerPathfinding] Scan Collision Bodies needs a grid first - Build Nav Graph From Tilemap or Create Obstacle Map.")
		return
	if root == null:
		return
	for body in root.find_children("*", "StaticBody2D", true, false):
		# A registered moving platform or crusher is not part of the level.
		if body is AnimatableBody2D and (_moving_platforms.any(func(ride: NavRide) -> bool: return is_instance_valid(ride.node) and ride.node == body) or _hazards.any(func(hazard: NavHazard) -> bool: return is_instance_valid(hazard.node) and hazard.node == body)):
			continue
		_scans[body.get_instance_id()] = _scan_body(body as StaticBody2D)
	_apply_scans()

# @ace_action
# @ace_name("Clear Nav Graph")
# @ace_description("Drops the graph, the obstacle map and every tile override (portals and hazards stay registered), stops the agent and fires On Nav Graph Cleared.")
# @ace_codegen_template("$PlatformerPathfinding.clear_nav_graph()")
func clear_nav_graph() -> void:
	_use_shared_map()
	stop_pathfinding()
	_abandon_build()
	_nodes.clear()
	_edges.clear()
	_states.clear()
	_blocking.clear()
	_blocking_down.clear()
	_tile_overrides.clear()
	_body_states.clear()
	_scans.clear()
	_extra_layers.clear()
	_tilemap = null
	_custom_grid = false
	_custom_size = Vector2i.ZERO
	_refresh_graph_overlay()
	nav_graph_cleared.emit()

# @ace_action
# @ace_name("Load Obstacle Map JSON")
# @ace_description("Rebuilds the map and graph from a string Obstacle Map JSON produced - a saved or pre-baked level, no TileMapLayer needed.")
# @ace_param(json, default_code: "", desc: "The JSON text, in quotes or from a variable.")
# @ace_codegen_template("$PlatformerPathfinding.load_obstacle_map_json({json})")
func load_obstacle_map_json(json: String) -> void:
	var parsed: Variant = JSON.parse_string(json)
	if not (parsed is Dictionary) or not (parsed as Dictionary).has("cells"):
		push_warning("[PlatformerPathfinding] Load Obstacle Map JSON: not an obstacle map.")
		return
	var data: Dictionary = parsed
	var map_version: int = int(data.get("version", OBSTACLE_MAP_VERSION))
	if map_version > OBSTACLE_MAP_VERSION:
		push_warning("[PlatformerPathfinding] Load Obstacle Map JSON: this map is version %d and this behaviour reads version %d, so parts of it may be left out." % [map_version, OBSTACLE_MAP_VERSION])
	_tilemap = null
	_custom_grid = true
	grid_cell_size = maxf(float(data.get("cell_size", grid_cell_size)), 1.0)
	_grid_cell_width = maxf(float(data.get("cell_width", 0.0)), 0.0)
	var size: Array = data.get("size", [0, 0])
	_custom_size = Vector2i(int(size[0]), int(size[1]))
	var origin: Array = data.get("origin", [0.0, 0.0])
	_grid_origin = Vector2(float(origin[0]), float(origin[1]))
	_bind_shared_map(-1)
	_record_custom_grid()
	_extra_layers.clear()
	_tile_overrides.clear()
	_body_states.clear()
	_scans.clear()
	for entry in (data["cells"] as Array):
		_tile_overrides[Vector2i(int(entry[0]), int(entry[1]))] = str(entry[2])
	regenerate_nav_graph()

# @ace_expression
# @ace_name("Obstacle Map JSON")
# @ace_description("The current obstacle map (tiles, scanned bodies and overrides) as a JSON string, to save or ship with a level.")
# @ace_codegen_template("$PlatformerPathfinding.obstacle_map_json()")
func obstacle_map_json() -> String:
	if not _has_grid():
		return ""
	# While a build is running the map it is filling is left alone: the answer is read off a copy.
	var merged: Dictionary = _merged_states()
	if not _graph_building():
		_states.clear()
		_states.merge(merged)
	var cells: Array = []
	var keys: Array = merged.keys()
	keys.sort()
	for cell in keys:
		cells.append([cell.x, cell.y, merged[cell]])
	var origin: Vector2 = _cell_world(Vector2i.ZERO) - _cell_size() * 0.5
	var size: Vector2i = grid_size()
	var saved: Dictionary = {"version": OBSTACLE_MAP_VERSION, "cell_size": _tile_px(), "origin": [origin.x, origin.y], "size": [size.x, size.y], "cells": cells}
	if not is_equal_approx(_tile_wide(), _tile_px()):
		saved["cell_width"] = _tile_wide()
	return JSON.stringify(saved)

# @ace_expression
# @ace_name("Obstacle Map Source")
# @ace_description("Where the map comes from: tilemap, custom or none.")
# @ace_codegen_template("$PlatformerPathfinding.obstacle_map_source()")
func obstacle_map_source() -> String:
	if _custom_grid:
		return "custom"
	if _tilemap != null:
		return "tilemap"
	return "none"

# @ace_expression
# @ace_name("Tile State")
# @ace_description("A cell's state: solid, clear, jump_thru, slope_left, slope_right, jump_thru_slope_left or jump_thru_slope_right (empty with no map or outside a custom map).")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_codegen_template("$PlatformerPathfinding.tile_state({gx}, {gy})")
func tile_state(gx: int, gy: int) -> String:
	_use_shared_map()
	if not _has_grid():
		return ""
	var cell: Vector2i = Vector2i(gx, gy)
	if _custom_grid and (gx < 0 or gy < 0 or gx >= _custom_size.x or gy >= _custom_size.y):
		return ""
	return _live_state(cell)

# @ace_condition
# @ace_name("Tile Has State")
# @ace_description("True when a cell has the given state. slope is any of the four slopes. The words for state are the constants STATE_SOLID, STATE_CLEAR, STATE_JUMP_THRU, STATE_SLOPE_LEFT, STATE_SLOPE_RIGHT, STATE_JUMP_THRU_SLOPE_LEFT, STATE_JUMP_THRU_SLOPE_RIGHT, STATE_SLOPE.")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_param(state, options: solid|clear|jump_thru|slope_left|slope_right|jump_thru_slope_left|jump_thru_slope_right|slope, default_word: solid, desc: "The state to test for.")
# @ace_codegen_template("$PlatformerPathfinding.tile_has_state({gx}, {gy}, "{state}")")
func tile_has_state(gx: int, gy: int, state: String) -> bool:
	var found: String = tile_state(gx, gy)
	return found.contains("slope") if state == "slope" else found == state

# @ace_condition
# @ace_name("Tile Has State At")
# @ace_description("True when the cell under a world position has the given state. slope is any of the four slopes. The words for state are the constants STATE_SOLID, STATE_CLEAR, STATE_JUMP_THRU, STATE_SLOPE_LEFT, STATE_SLOPE_RIGHT, STATE_JUMP_THRU_SLOPE_LEFT, STATE_JUMP_THRU_SLOPE_RIGHT, STATE_SLOPE.")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_param(state, options: solid|clear|jump_thru|slope_left|slope_right|jump_thru_slope_left|jump_thru_slope_right|slope, default_word: solid, desc: "The state to test for.")
# @ace_codegen_template("$PlatformerPathfinding.tile_has_state_at({x}, {y}, "{state}")")
func tile_has_state_at(x: float, y: float, state: String) -> bool:
	var cell: Vector2i = _world_to_cell(Vector2(x, y))
	return tile_has_state(cell.x, cell.y, state)

# @ace_expression
# @ace_name("World To Grid")
# @ace_description("The grid cell under a world position.")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_codegen_template("$PlatformerPathfinding.world_to_grid({x}, {y})")
func world_to_grid(x: float, y: float) -> Vector2i:
	return _world_to_cell(Vector2(x, y)) if _has_grid() else Vector2i.ZERO

# @ace_expression
# @ace_name("Grid To World")
# @ace_description("The world position of a cell's centre.")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_codegen_template("$PlatformerPathfinding.grid_to_world({gx}, {gy})")
func grid_to_world(gx: int, gy: int) -> Vector2:
	return _cell_world(Vector2i(gx, gy)) if _has_grid() else Vector2.ZERO

# @ace_expression
# @ace_name("Grid Size")
# @ace_description("The map's size in cells (a tilemap's used area, or a custom map's size).")
# @ace_codegen_template("$PlatformerPathfinding.grid_size()")
func grid_size() -> Vector2i:
	if _custom_grid:
		return _custom_size
	var used: Rect2i = Rect2i()
	for layer: TileMapLayer in _read_layers():
		var one: Rect2i = layer.get_used_rect()
		one.position += _layer_offset(layer)
		used = one if used.size == Vector2i.ZERO else used.merge(one)
	return used.size

# @ace_expression
# @ace_name("Grid Tile Size")
# @ace_description("The map's cell size in pixels (0 with no map). For tiles that are not square this is the height.")
# @ace_codegen_template("$PlatformerPathfinding.grid_tile_size()")
func grid_tile_size() -> float:
	return _tile_px() if _has_grid() else 0.0

# @ace_action
# @ace_name("Log Graph Stats")
# @ace_description("Prints the graph's size to the Output panel: nodes, links by kind, portals, hazards, platforms and the jump reach.")
# @ace_codegen_template("$PlatformerPathfinding.log_graph_stats()")
func log_graph_stats() -> void:
	var counts: Dictionary = {}
	var total: int = 0
	for cell in _edges:
		for edge: NavEdge in (_edges[cell] as Array):
			counts[edge.kind] = int(counts.get(edge.kind, 0)) + 1
			total += 1
	print("[PlatformerPathfinding] nodes=%d links=%d %s portals=%d hazards=%d platforms=%d jump_reach=%s cells" % [_nodes.size(), total, str(counts), _portals.size(), _hazards.size(), _moving_platforms.size(), str(_jump_reach_cells())])
	var layer_names: PackedStringArray = PackedStringArray()
	for layer: TileMapLayer in _read_layers():
		layer_names.append(layer.name)
	if not layer_names.is_empty():
		print("[PlatformerPathfinding] tile layers: %s" % ", ".join(layer_names))
	var regions: Array = _separate_regions()
	if regions.size() > 1:
		var sizes: PackedStringArray = PackedStringArray()
		for region: Array in regions:
			sizes.append("%d at %s" % [region.size(), str(_cell_world(region[0]).round())])
		print("[PlatformerPathfinding] %d separate regions (nodes that cannot reach each other, by any link): %s" % [regions.size(), ", ".join(sizes)])

# @ace_action
# @ace_name("Set Debug Draw Graph")
# @ace_description("Draws every node and link of the graph in the world, links coloured by kind.")
# @ace_param(enabled, desc: "On to draw the graph.")
# @ace_codegen_template("$PlatformerPathfinding.set_debug_draw_graph({enabled})")
func set_debug_draw_graph(enabled: bool) -> void:
	debug_draw_graph = enabled
	_refresh_graph_overlay()

# @ace_condition
# @ace_name("Graph Node Exists")
# @ace_description("True when a cell is a standable node of the graph.")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_exists({gx}, {gy})")
func graph_node_exists(gx: int, gy: int) -> bool:
	return _nodes.has(Vector2i(gx, gy))

# @ace_condition
# @ace_name("Graph Node Exists At")
# @ace_description("True when the cell under a world position is a standable node.")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_exists_at({x}, {y})")
func graph_node_exists_at(x: float, y: float) -> bool:
	return _has_grid() and _nodes.has(_world_to_cell(Vector2(x, y)))

# @ace_condition
# @ace_name("Is Ledge Node")
# @ace_description("True when a node is the edge of its platform (left, right or both).")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_codegen_template("$PlatformerPathfinding.is_ledge_node({gx}, {gy})")
func is_ledge_node(gx: int, gy: int) -> bool:
	return _ledge_side(Vector2i(gx, gy)) != 0

# @ace_expression
# @ace_name("Ledge Side")
# @ace_description("Which side of a node is a ledge: -1 left, 1 right, 2 both (a one-node island), 0 neither.")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_codegen_template("$PlatformerPathfinding.ledge_side({gx}, {gy})")
func ledge_side(gx: int, gy: int) -> int:
	return _ledge_side(Vector2i(gx, gy))

# @ace_expression
# @ace_name("Graph Node Count")
# @ace_description("How many standable nodes the graph has.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_count()")
func graph_node_count() -> int:
	return _nodes.size()

# @ace_expression
# @ace_name("Graph Node Cell")
# @ace_description("The grid cell of the node at an index ((-1, -1) out of range).")
# @ace_param(index, desc: "Node index, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_cell({index})")
func graph_node_cell(index: int) -> Vector2i:
	if index < 0 or index >= _nodes.size():
		return Vector2i(-1, -1)
	return _nodes.keys()[index]

# @ace_expression
# @ace_name("Graph Node Position")
# @ace_description("The world position of the node at an index (zero out of range).")
# @ace_param(index, desc: "Node index, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_position({index})")
func graph_node_position(index: int) -> Vector2:
	if index < 0 or index >= _nodes.size():
		return Vector2.ZERO
	return _cell_world(_nodes.keys()[index])

# @ace_expression
# @ace_name("Graph Node Connection Count")
# @ace_description("How many links leave a node.")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_connection_count({gx}, {gy})")
func graph_node_connection_count(gx: int, gy: int) -> int:
	return (_edges.get(Vector2i(gx, gy), []) as Array).size()

# @ace_expression
# @ace_name("Graph Node Connection Kind")
# @ace_description("The kind of one link leaving a node (walk, jump, fall, portal...).")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_param(index, desc: "Link index, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_connection_kind({gx}, {gy}, {index})")
func graph_node_connection_kind(gx: int, gy: int, index: int) -> String:
	var links: Array = _edges.get(Vector2i(gx, gy), [])
	return (links[index] as NavEdge).kind if index >= 0 and index < links.size() else ""

# @ace_expression
# @ace_name("Graph Node Connection Cost")
# @ace_description("The cost of one link leaving a node, under the current strategy.")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_param(index, desc: "Link index, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_connection_cost({gx}, {gy}, {index})")
func graph_node_connection_cost(gx: int, gy: int, index: int) -> float:
	var links: Array = _edges.get(Vector2i(gx, gy), [])
	return _edge_cost(Vector2i(gx, gy), links[index] as NavEdge) if index >= 0 and index < links.size() else 0.0

# @ace_expression
# @ace_name("Graph Node Connection Run Up")
# @ace_description("How many cells of running start one jump link leaving a node needs behind that node (0 for a jump from a standstill and for every other kind of link).")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_param(index, desc: "Link index, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_connection_run_up({gx}, {gy}, {index})")
func graph_node_connection_run_up(gx: int, gy: int, index: int) -> int:
	var links: Array = _edges.get(Vector2i(gx, gy), [])
	return (links[index] as NavEdge).run_up if index >= 0 and index < links.size() else 0

# @ace_expression
# @ace_name("Graph Node Connection Target")
# @ace_description("The world position one link leaving a node lands on.")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_param(index, desc: "Link index, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.graph_node_connection_target({gx}, {gy}, {index})")
func graph_node_connection_target(gx: int, gy: int, index: int) -> Vector2:
	var links: Array = _edges.get(Vector2i(gx, gy), [])
	return _cell_world((links[index] as NavEdge).to) if index >= 0 and index < links.size() else Vector2.ZERO

# @ace_expression
# @ace_name("Nearest Graph Node")
# @ace_description("The world position of the node nearest a point (zero with no graph).")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_codegen_template("$PlatformerPathfinding.nearest_graph_node({x}, {y})")
func nearest_graph_node(x: float, y: float) -> Vector2:
	var cell: Vector2i = _nearest_node(Vector2(x, y), 1000000)
	return _cell_world(cell) if cell != Vector2i.MAX else Vector2.ZERO

# @ace_expression
# @ace_name("Nearest Graph Node Cell")
# @ace_description("The grid cell of the node nearest a point ((-1, -1) with no graph).")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_codegen_template("$PlatformerPathfinding.nearest_graph_node_cell({x}, {y})")
func nearest_graph_node_cell(x: float, y: float) -> Vector2i:
	var cell: Vector2i = _nearest_node(Vector2(x, y), 1000000)
	return cell if cell != Vector2i.MAX else Vector2i(-1, -1)

# @ace_expression
# @ace_name("Calculated Jump Distance")
# @ace_description("The jump distance in pixels the graph is built with (derived or overridden).")
# @ace_codegen_template("$PlatformerPathfinding.calculated_jump_distance()")
func calculated_jump_distance() -> float:
	return _jump_reach_px().x

# @ace_expression
# @ace_name("Calculated Jump Height")
# @ace_description("The jump height in pixels the graph is built with (derived or overridden).")
# @ace_codegen_template("$PlatformerPathfinding.calculated_jump_height()")
func calculated_jump_height() -> float:
	return _jump_reach_px().y

# @ace_action
# @ace_name("Add Circle Hazard")
# @ace_description("Marks a circle as hazardous - an explosion, a fire burst. Deadly blocks routes; not deadly makes them costly. Last Hazard Id names it.")
# @ace_param(x, desc: "Centre X.")
# @ace_param(y, desc: "Centre Y.")
# @ace_param(radius, desc: "Radius in pixels.")
# @ace_param(deadly, desc: "Deadly blocks routes; off only makes them costly.")
# @ace_codegen_template("$PlatformerPathfinding.add_circle_hazard({x}, {y}, {radius}, {deadly})")
func add_circle_hazard(x: float, y: float, radius: float, deadly: bool) -> void:
	_use_shared_map()
	var hazard: NavHazard = NavHazard.new()
	hazard.id = _take_hazard_id()
	hazard.kind = "circle"
	hazard.center = Vector2(x, y)
	hazard.radius = radius
	hazard.deadly = deadly
	_claim_entry(hazard)
	_hazards.append(hazard)
	_last_hazard_id = hazard.id
	set_physics_process(true)

# @ace_action
# @ace_name("Add Tracked Hazard")
# @ace_description("A circular hazard that FOLLOWS a node (a patrolling saw, a burning enemy) with no per-frame events, and removes itself when the node is freed. Last Hazard Id names it.")
# @ace_param(target, desc: "The node the hazard follows.")
# @ace_param(radius, desc: "Radius in pixels.")
# @ace_param(deadly, desc: "Deadly blocks routes; off only makes them costly.")
# @ace_codegen_template("$PlatformerPathfinding.add_tracked_hazard({target}, {radius}, {deadly})")
func add_tracked_hazard(target: Node, radius: float, deadly: bool) -> void:
	_use_shared_map()
	if not (target is Node2D):
		return
	var hazard: NavHazard = NavHazard.new()
	hazard.id = _take_hazard_id()
	hazard.kind = "tracked"
	hazard.node = target
	hazard.radius = radius
	hazard.deadly = deadly
	hazard.sweep = hazards_cover_travel
	if hazard.sweep:
		_sweep_tracked_hazard(hazard)
	_claim_entry(hazard)
	_hazards.append(hazard)
	_last_hazard_id = hazard.id
	set_physics_process(true)

# @ace_action
# @ace_name("Remove Hazard")
# @ace_description("Removes one hazard by the id Last Hazard Id gave you.")
# @ace_param(hazard_id, desc: "The hazard's id.")
# @ace_codegen_template("$PlatformerPathfinding.remove_hazard({hazard_id})")
func remove_hazard(hazard_id: int) -> void:
	_use_shared_map()
	_map_revision += 1
	for index in range(_hazards.size() - 1, -1, -1):
		if _hazards[index].id == hazard_id:
			_hazards.remove_at(index)

# @ace_action
# @ace_name("Set Hazard Margin")
# @ace_description("Surrounds every hazard with a danger buffer this many pixels wide, so routes keep their distance.")
# @ace_param(pixels, desc: "Buffer width in pixels (0 = none).")
# @ace_codegen_template("$PlatformerPathfinding.set_hazard_margin({pixels})")
func set_hazard_margin(pixels: float) -> void:
	hazard_margin = maxf(pixels, 0.0)

# @ace_condition
# @ace_name("Is Position Hazardous")
# @ace_description("True when a world position is inside any hazard.")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_codegen_template("$PlatformerPathfinding.is_position_hazardous({x}, {y})")
func is_position_hazardous(x: float, y: float) -> bool:
	return _point_in_hazard(Vector2(x, y), false)

# @ace_expression
# @ace_name("Hazard At")
# @ace_description("The hazard level at a world position: 0 clear, 1 danger (or a hazard's margin), 2 deadly.")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_codegen_template("$PlatformerPathfinding.hazard_at({x}, {y})")
func hazard_at(x: float, y: float) -> int:
	var point: Vector2 = Vector2(x, y)
	var verdict: int = 0
	for hazard in _hazards:
		if _hazard_hit(hazard, point, 0.0):
			if hazard.deadly:
				return 2
			verdict = 1
		elif hazard_margin > 0.0 and _hazard_hit(hazard, point, hazard_margin):
			verdict = 1
	return verdict

# @ace_expression
# @ace_name("Hazard Count")
# @ace_description("How many hazards are registered (every kind).")
# @ace_codegen_template("$PlatformerPathfinding.hazard_count()")
func hazard_count() -> int:
	_use_shared_map()
	return _hazards.size()

# @ace_expression
# @ace_name("Tracked Hazard Count")
# @ace_description("How many node-following hazards are registered.")
# @ace_codegen_template("$PlatformerPathfinding.tracked_hazard_count()")
func tracked_hazard_count() -> int:
	_use_shared_map()
	var count: int = 0
	for hazard in _hazards:
		if hazard.kind == "tracked" or hazard.kind == "shape":
			count += 1
	return count

# @ace_expression
# @ace_name("Last Hazard Id")
# @ace_description("The id of the most recently added hazard, for Remove Hazard (0 before any).")
# @ace_codegen_template("$PlatformerPathfinding.last_hazard_id()")
func last_hazard_id() -> int:
	return _last_hazard_id

# @ace_action
# @ace_name("Add Instant Portal")
# @ace_description("A portal that BLINKS the agent from entrance to exit (a door, a teleporter). Cost 1 is the normal price; raise it to make routes avoid the portal. Tags (comma-separated) group portals for the by-tag actions and expressions. Last Portal Id names it.")
# @ace_param(from_x, desc: "Entrance X.")
# @ace_param(from_y, desc: "Entrance Y.")
# @ace_param(to_x, desc: "Exit X.")
# @ace_param(to_y, desc: "Exit Y.")
# @ace_param(bidirectional, desc: "Usable both ways.")
# @ace_param(cost, desc: "Price multiplier (1 = normal).")
# @ace_param(tag, default_code: "", desc: "Optional tags, comma-separated, in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.add_instant_portal({from_x}, {from_y}, {to_x}, {to_y}, {bidirectional}, {cost}, {tag})")
func add_instant_portal(from_x: float, from_y: float, to_x: float, to_y: float, bidirectional: bool, cost: float, tag: String) -> void:
	_add_portal_once(Vector2(from_x, from_y), Vector2(to_x, to_y), bidirectional, "instant", cost, 0.0, tag)

# @ace_action
# @ace_name("Add Gradual Portal")
# @ace_description("A portal that MOVES the agent from entrance to exit in a straight line at Speed (a ladder, a lift, a zipline), with the movement sibling paused on the way. Cost 1 prices it by its travel time. Last Portal Id names it.")
# @ace_display_template("Add gradual portal ([b]{from_x}[/b], [b]{from_y}[/b]) to ([b]{to_x}[/b], [b]{to_y}[/b]) at [b]{speed}[/b] px/s")
# @ace_param(from_x, desc: "Entrance X.")
# @ace_param(from_y, desc: "Entrance Y.")
# @ace_param(to_x, desc: "Exit X.")
# @ace_param(to_y, desc: "Exit Y.")
# @ace_param(bidirectional, desc: "Usable both ways.")
# @ace_param(speed, desc: "Travel speed in px/s.")
# @ace_param(cost, desc: "Price multiplier (1 = priced by travel time).")
# @ace_param(tag, default_code: "", desc: "Optional tags, comma-separated, in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.add_gradual_portal({from_x}, {from_y}, {to_x}, {to_y}, {bidirectional}, {speed}, {cost}, {tag})")
func add_gradual_portal(from_x: float, from_y: float, to_x: float, to_y: float, bidirectional: bool, speed: float, cost: float, tag: String) -> void:
	_add_portal_once(Vector2(from_x, from_y), Vector2(to_x, to_y), bidirectional, "gradual", cost, speed, tag)

# @ace_action
# @ace_name("Add Elevator Stop")
# @ace_description("Adds a stop to an elevator group: two-way gradual portals to every other stop of the group are created for you. One group name per elevator.")
# @ace_param(group, default_code: "", desc: "The elevator's name, in quotes.")
# @ace_param(x, desc: "Stop X.")
# @ace_param(y, desc: "Stop Y.")
# @ace_param(speed, desc: "Travel speed in px/s.")
# @ace_param(tag, default_code: "", desc: "Optional tags, comma-separated, in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.add_elevator_stop({group}, {x}, {y}, {speed}, {tag})")
func add_elevator_stop(group: String, x: float, y: float, speed: float, tag: String) -> void:
	_add_elevator_stop(group, Vector2(x, y), null, speed, tag)

# @ace_action
# @ace_name("Pause At Portal")
# @ace_description("Inside On Portal Entered: holds the agent at the entrance so your events can play a door or lift animation first. Then Resume Portal (the portal moves it) or Complete Portal (your events moved it).")
# @ace_codegen_template("$PlatformerPathfinding.pause_at_portal()")
func pause_at_portal() -> void:
	if _portal_entering:
		_portal_paused = true

# @ace_action
# @ace_name("Resume Portal")
# @ace_description("Runs a paused portal's own move: the blink, or the gradual travel.")
# @ace_codegen_template("$PlatformerPathfinding.resume_portal()")
func resume_portal() -> void:
	if not _portal_paused:
		return
	_portal_paused = false
	if not _path.is_empty():
		_run_portal(_path[_path_index])

# @ace_action
# @ace_name("Complete Portal")
# @ace_description("Finishes a paused portal WITHOUT its own move (your events already moved the agent), or cuts a gradual portal short where the agent is.")
# @ace_codegen_template("$PlatformerPathfinding.complete_portal()")
func complete_portal() -> void:
	if not _portal_paused and not _portal_traversing:
		return
	_finish_portal()

# @ace_action
# @ace_name("Remove Portal")
# @ace_description("Removes one portal by id; its links leave the graph immediately.")
# @ace_param(portal_id, desc: "The portal's id.")
# @ace_codegen_template("$PlatformerPathfinding.remove_portal({portal_id})")
func remove_portal(portal_id: int) -> void:
	_use_shared_map()
	for index in range(_portals.size() - 1, -1, -1):
		if _portals[index].id == portal_id:
			_portals.remove_at(index)
	# A stop whose last portal goes is forgotten with it, so adding the lift again starts clean.
	for group in _elevator_stops.keys():
		var kept: Array = []
		for stop: NavStop in (_elevator_stops[group] as Array):
			if stop.portal_ids.has(portal_id):
				stop.portal_ids.erase(portal_id)
				if stop.portal_ids.is_empty():
					continue
			kept.append(stop)
		_elevator_stops[group] = kept
	_unlink_portal(portal_id)
	_refresh_graph_overlay()

# @ace_action
# @ace_name("Remove Portal Near")
# @ace_description("Removes the portal whose entrance or exit is nearest a world position.")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_codegen_template("$PlatformerPathfinding.remove_portal_near({x}, {y})")
func remove_portal_near(x: float, y: float) -> void:
	_use_shared_map()
	var best_id: int = -1
	var best_gap: float = INF
	for portal in _portals:
		var gap: float = minf(portal.from.distance_to(Vector2(x, y)), portal.to.distance_to(Vector2(x, y)))
		if gap < best_gap:
			best_gap = gap
			best_id = portal.id
	if best_id >= 0:
		remove_portal(best_id)

# @ace_action
# @ace_name("Remove Portals By Tag")
# @ace_description("Removes every portal carrying a tag (an empty tag removes them all).")
# @ace_param(tag, default_code: "", desc: "The tag, in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.remove_portals_by_tag({tag})")
func remove_portals_by_tag(tag: String) -> void:
	_use_shared_map()
	var doomed: Array = []
	for portal in _portals:
		if _portal_has_tag(portal, tag):
			doomed.append(portal.id)
	for portal_id in doomed:
		remove_portal(portal_id)

# @ace_action
# @ace_name("Set Portal Cost")
# @ace_description("Changes a portal's price multiplier (higher = routes avoid it).")
# @ace_param(portal_id, desc: "The portal's id.")
# @ace_param(cost, desc: "Price multiplier (1 = normal).")
# @ace_codegen_template("$PlatformerPathfinding.set_portal_cost({portal_id}, {cost})")
func set_portal_cost(portal_id: int, cost: float) -> void:
	_use_shared_map()
	var portal: NavPortal = _portal_by_id(portal_id)
	if portal != null:
		portal.cost = cost
		_relink_portal(portal)

# @ace_action
# @ace_name("Set Portal Speed")
# @ace_description("Changes a gradual portal's travel speed in px/s.")
# @ace_param(portal_id, desc: "The portal's id.")
# @ace_param(speed, desc: "Travel speed in px/s.")
# @ace_codegen_template("$PlatformerPathfinding.set_portal_speed({portal_id}, {speed})")
func set_portal_speed(portal_id: int, speed: float) -> void:
	_use_shared_map()
	var portal: NavPortal = _portal_by_id(portal_id)
	if portal != null:
		portal.speed = speed
		_relink_portal(portal)

# @ace_action
# @ace_name("Set Portal Tag")
# @ace_description("Replaces a portal's tags.")
# @ace_param(portal_id, desc: "The portal's id.")
# @ace_param(tag, default_code: "", desc: "The new tags, comma-separated, in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.set_portal_tag({portal_id}, {tag})")
func set_portal_tag(portal_id: int, tag: String) -> void:
	_use_shared_map()
	var portal: NavPortal = _portal_by_id(portal_id)
	if portal != null:
		portal.tag = tag

# @ace_action
# @ace_name("Set Portal Ignore Hazards")
# @ace_description("On: routes use the portal even when a hazard covers it.")
# @ace_param(portal_id, desc: "The portal's id.")
# @ace_param(ignore, desc: "On to ignore hazards.")
# @ace_codegen_template("$PlatformerPathfinding.set_portal_ignore_hazards({portal_id}, {ignore})")
func set_portal_ignore_hazards(portal_id: int, ignore: bool) -> void:
	_use_shared_map()
	var portal: NavPortal = _portal_by_id(portal_id)
	if portal != null:
		portal.ignore_hazards = ignore

# @ace_action
# @ace_name("Set Portal Position")
# @ace_description("Moves a portal's entrance and exit, keeping its id, type, cost, speed and tags - call it on a timer to follow a moving door.")
# @ace_param(portal_id, desc: "The portal's id.")
# @ace_param(from_x, desc: "Entrance X.")
# @ace_param(from_y, desc: "Entrance Y.")
# @ace_param(to_x, desc: "Exit X.")
# @ace_param(to_y, desc: "Exit Y.")
# @ace_codegen_template("$PlatformerPathfinding.set_portal_position({portal_id}, {from_x}, {from_y}, {to_x}, {to_y})")
func set_portal_position(portal_id: int, from_x: float, from_y: float, to_x: float, to_y: float) -> void:
	_use_shared_map()
	var portal: NavPortal = _portal_by_id(portal_id)
	if portal != null:
		# A place given by hand holds: ends that followed nodes let go of them.
		portal.from_node = null
		portal.from_follows = false
		portal.to_node = null
		portal.to_follows = false
		portal.from = Vector2(from_x, from_y)
		portal.to = Vector2(to_x, to_y)
		_relink_portal(portal)

# @ace_condition
# @ace_name("Is At Portal")
# @ace_description("True while the agent is held at a portal entrance by Pause At Portal.")
# @ace_codegen_template("$PlatformerPathfinding.is_at_portal()")
func is_at_portal() -> bool:
	return _portal_paused

# @ace_condition
# @ace_name("Is Traversing Portal")
# @ace_description("True while a gradual portal is moving the agent.")
# @ace_codegen_template("$PlatformerPathfinding.is_traversing_portal()")
func is_traversing_portal() -> bool:
	return _portal_traversing

# @ace_expression
# @ace_name("Current Portal Id")
# @ace_description("The portal being (or last) taken - read it inside On Portal Entered / On Portal Taken (-1 before any).")
# @ace_codegen_template("$PlatformerPathfinding.current_portal_id()")
func current_portal_id() -> int:
	return _current_portal.id if _current_portal != null else -1

# @ace_expression
# @ace_name("Last Portal Id")
# @ace_description("The id of the most recently added portal (-1 before any).")
# @ace_codegen_template("$PlatformerPathfinding.last_portal_id()")
func last_portal_id() -> int:
	return _last_portal_id

# @ace_expression
# @ace_name("Portal Count")
# @ace_description("How many portals are registered.")
# @ace_codegen_template("$PlatformerPathfinding.portal_count()")
func portal_count() -> int:
	_use_shared_map()
	return _portals.size()

# @ace_expression
# @ace_name("Nearest Portal Id")
# @ace_description("The portal whose entrance is nearest a point, optionally only those carrying a tag (-1 when none).")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_param(tag, default_code: "", desc: "Only portals with this tag (empty = any), in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.nearest_portal_id({x}, {y}, {tag})")
func nearest_portal_id(x: float, y: float, tag: String) -> int:
	_use_shared_map()
	var best_id: int = -1
	var best_gap: float = INF
	for portal in _portals:
		var gap: float = portal.from.distance_to(Vector2(x, y))
		if _portal_has_tag(portal, tag) and gap < best_gap:
			best_gap = gap
			best_id = portal.id
	return best_id

# @ace_expression
# @ace_name("Furthest Portal Id")
# @ace_description("The portal whose entrance is furthest from a point, optionally only those carrying a tag (-1 when none).")
# @ace_param(x, desc: "World X.")
# @ace_param(y, desc: "World Y.")
# @ace_param(tag, default_code: "", desc: "Only portals with this tag (empty = any), in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.furthest_portal_id({x}, {y}, {tag})")
func furthest_portal_id(x: float, y: float, tag: String) -> int:
	_use_shared_map()
	var best_id: int = -1
	var best_gap: float = -1.0
	for portal in _portals:
		var gap: float = portal.from.distance_to(Vector2(x, y))
		if _portal_has_tag(portal, tag) and gap > best_gap:
			best_gap = gap
			best_id = portal.id
	return best_id

# @ace_expression
# @ace_name("Portal Count By Tag")
# @ace_description("How many portals carry a tag.")
# @ace_param(tag, default_code: "", desc: "The tag, in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.portal_count_by_tag({tag})")
func portal_count_by_tag(tag: String) -> int:
	_use_shared_map()
	var count: int = 0
	for portal in _portals:
		if _portal_has_tag(portal, tag):
			count += 1
	return count

# @ace_expression
# @ace_name("Portal Id By Tag")
# @ace_description("The id of the index-th portal carrying a tag (-1 out of range).")
# @ace_param(tag, default_code: "", desc: "The tag, in quotes.")
# @ace_param(index, desc: "Index among those portals, from 0.")
# @ace_codegen_template("$PlatformerPathfinding.portal_id_by_tag({tag}, {index})")
func portal_id_by_tag(tag: String, index: int) -> int:
	_use_shared_map()
	var seen: int = 0
	for portal in _portals:
		if _portal_has_tag(portal, tag):
			if seen == index:
				return portal.id
			seen += 1
	return -1

# @ace_expression
# @ace_name("Portal Tag")
# @ace_description("A portal's tags (empty when it has none or does not exist).")
# @ace_param(portal_id, desc: "The portal's id.")
# @ace_codegen_template("$PlatformerPathfinding.portal_tag({portal_id})")
func portal_tag(portal_id: int) -> String:
	var portal: NavPortal = _portal_by_id(portal_id)
	return portal.tag if portal != null else ""

# @ace_expression
# @ace_name("Portal Type")
# @ace_description("instant or gradual (empty when the portal does not exist).")
# @ace_param(portal_id, desc: "The portal's id.")
# @ace_codegen_template("$PlatformerPathfinding.portal_type({portal_id})")
func portal_type(portal_id: int) -> String:
	var portal: NavPortal = _portal_by_id(portal_id)
	return portal.type if portal != null else ""

# @ace_expression
# @ace_name("Portal Exit")
# @ace_description("Where the current portal lets the agent out.")
# @ace_codegen_template("$PlatformerPathfinding.portal_exit()")
func portal_exit() -> Vector2:
	return _current_portal_exit if _current_portal != null else Vector2.ZERO

# @ace_expression
# @ace_name("Portal Progress")
# @ace_description("0 to 1 along a gradual portal while it moves the agent (0 otherwise).")
# @ace_codegen_template("$PlatformerPathfinding.portal_progress()")
func portal_progress() -> float:
	return _portal_progress if _portal_traversing else 0.0

# @ace_action
# @ace_name("Add Hazard From Node")
# @ace_description("Turns a node into a hazard shaped like its collision shapes (a rotated shape is covered by its bounding box). It follows the node as it moves and removes itself when the node is freed. Deadly blocks routes; not deadly makes them costly. Last Hazard Id names it.")
# @ace_param(target, desc: "The node that becomes a hazard (a body or area with collision shapes).")
# @ace_param(deadly, desc: "Deadly blocks routes; off only makes them costly.")
# @ace_codegen_template("$PlatformerPathfinding.add_hazard_from_node({target}, {deadly})")
func add_hazard_from_node(target: Node, deadly: bool) -> void:
	_use_shared_map()
	if not (target is Node2D):
		return
	# One hazard per node: asking again changes its deadly flag instead of stacking a copy.
	for existing in _hazards:
		if existing.kind == "shape" and existing.node == target:
			existing.group = ""
			existing.deadly = deadly
			_last_hazard_id = existing.id
			return
	var hazard: NavHazard = NavHazard.new()
	hazard.id = _take_hazard_id()
	hazard.kind = "shape"
	hazard.node = target
	hazard.deadly = deadly
	hazard.sweep = hazards_cover_travel
	_refresh_shape_hazard(hazard)
	_claim_entry(hazard)
	_hazards.append(hazard)
	_last_hazard_id = hazard.id
	set_physics_process(true)

# @ace_action
# @ace_name("Set Hazards Cover Travel")
# @ace_description("On: a hazard added from a node afterwards covers every place the node moves through - a saw on a rail is dangerous along the whole rail, learned as it moves. Off (default): it covers where the node is now. Set Hazard Travel gives the range by hand instead.")
# @ace_param(enabled, desc: "On to cover the whole range a node moves through.")
# @ace_codegen_template("$PlatformerPathfinding.set_hazards_cover_travel({enabled})")
func set_hazards_cover_travel(enabled: bool) -> void:
	hazards_cover_travel = enabled

# @ace_action
# @ace_name("Set Hazard Travel")
# @ace_description("Tells the hazard of a node the range it moves through: the node's position at one end and at the other. The hazard then covers the whole range from the start, with no waiting to learn it. Add Hazard From Node first.")
# @ace_param(target, desc: "The node whose hazard is given a range.")
# @ace_param(from_x, desc: "Node X at one end of its travel.")
# @ace_param(from_y, desc: "Node Y at one end of its travel.")
# @ace_param(to_x, desc: "Node X at the other end.")
# @ace_param(to_y, desc: "Node Y at the other end.")
# @ace_codegen_template("$PlatformerPathfinding.set_hazard_travel({target}, {from_x}, {from_y}, {to_x}, {to_y})")
func set_hazard_travel(target: Node, from_x: float, from_y: float, to_x: float, to_y: float) -> void:
	_use_shared_map()
	if not (target is Node2D):
		return
	for hazard in _hazards:
		if (hazard.kind == "shape" or hazard.kind == "tracked") and hazard.node == target:
			var origin: Vector2 = _world_transform_of(target as Node2D).origin
			var live: Rect2 = hazard.live
			if hazard.kind == "tracked" or live.size == Vector2.ZERO:
				live = Rect2(origin - Vector2(hazard.radius, hazard.radius), Vector2(hazard.radius, hazard.radius) * 2.0)
				hazard.live = live
			var at_from: Rect2 = Rect2(live.position + Vector2(from_x, from_y) - origin, live.size)
			var at_to: Rect2 = Rect2(live.position + Vector2(to_x, to_y) - origin, live.size)
			hazard.rect = at_from.merge(at_to)
			hazard.sweep = true
			hazard.fixed = true
			hazard.end_a = Vector2(from_x, from_y)
			hazard.end_b = Vector2(to_x, to_y)
			hazard.ends_ready = true
			hazard.last_origin = origin
			return
	push_warning("[PlatformerPathfinding] Set Hazard Travel: the node has no hazard yet - add one with Add Hazard From Node first.")

# @ace_action
# @ace_name("Add Crusher From Node")
# @ace_description("Turns a moving obstacle that cannot be ridden (a press, a thwomp, a sliding wall) into a crusher: everything it sweeps is danger, learned as it moves (Set Hazard Travel gives it by hand), and an agent whose way leads through that area stops at a safe spot and waits until the way is clear. Is Waiting For Crusher says when it waits. Last Hazard Id names it for Remove Hazard.")
# @ace_param(target, desc: "The moving node (a body or area with collision shapes).")
# @ace_codegen_template("$PlatformerPathfinding.add_crusher_from_node({target})")
func add_crusher_from_node(target: Node) -> void:
	_use_shared_map()
	if not (target is Node2D):
		return
	# A node that is already a hazard becomes a crusher and keeps its deadly flag.
	for existing in _hazards:
		if existing.kind == "shape" and existing.node == target:
			existing.group = ""
			existing.crusher = true
			existing.sweep = true
			_last_hazard_id = existing.id
			set_physics_process(true)
			return
	var hazard: NavHazard = NavHazard.new()
	hazard.id = _take_hazard_id()
	hazard.kind = "shape"
	hazard.node = target
	hazard.sweep = true
	hazard.crusher = true
	_refresh_shape_hazard(hazard)
	_claim_entry(hazard)
	_hazards.append(hazard)
	_last_hazard_id = hazard.id
	set_physics_process(true)

# @ace_condition
# @ace_name("Is Waiting For Crusher")
# @ace_description("True while the agent holds still at a safe spot for a crusher to get out of its way.")
# @ace_codegen_template("$PlatformerPathfinding.is_waiting_for_crusher()")
func is_waiting_for_crusher() -> bool:
	return _crusher_waiting

# @ace_expression
# @ace_name("Crusher Count")
# @ace_description("How many crushers are registered.")
# @ace_codegen_template("$PlatformerPathfinding.crusher_count()")
func crusher_count() -> int:
	var count: int = 0
	for hazard in _hazards:
		if hazard.crusher:
			count += 1
	return count

# @ace_expression
# @ace_name("Hazard Area")
# @ace_description("The area a hazard covers, the whole range it moves through included (an empty rectangle for an id that does not exist).")
# @ace_param(hazard_id, desc: "The hazard's id.")
# @ace_codegen_template("$PlatformerPathfinding.hazard_area({hazard_id})")
func hazard_area(hazard_id: int) -> Rect2:
	for hazard in _hazards:
		if hazard.id == hazard_id:
			return hazard.rect
	return Rect2()

# @ace_action
# @ace_name("Remove Hazard From Node")
# @ace_description("Switches a node's hazard off without freeing the node.")
# @ace_param(target, desc: "The node whose hazard goes away.")
# @ace_codegen_template("$PlatformerPathfinding.remove_hazard_from_node({target})")
func remove_hazard_from_node(target: Node) -> void:
	_use_shared_map()
	for index in range(_hazards.size() - 1, -1, -1):
		var hazard: NavHazard = _hazards[index]
		if (hazard.kind == "shape" or hazard.kind == "tracked") and hazard.node == target:
			_hazards.remove_at(index)

# @ace_action
# @ace_name("Set Tile Hazard")
# @ace_description("Marks one grid cell as hazardous: deadly (routes never cross it), danger (routes pay extra) or clear (removes the mark). Last Hazard Id names it.")
# @ace_param(gx, desc: "Grid X.")
# @ace_param(gy, desc: "Grid Y.")
# @ace_param(level, options: deadly|danger|clear, default_word: deadly, desc: "How hazardous the cell is.")
# @ace_codegen_template("$PlatformerPathfinding.set_tile_hazard({gx}, {gy}, "{level}")")
func set_tile_hazard(gx: int, gy: int, level: String) -> void:
	_use_shared_map()
	var cell: Vector2i = Vector2i(gx, gy)
	for index in range(_hazards.size() - 1, -1, -1):
		if _hazards[index].kind == "tile" and _hazards[index].cell == cell:
			_hazards.remove_at(index)
	if level != HAZARD_DANGER and level != HAZARD_DEADLY:
		return
	var hazard: NavHazard = NavHazard.new()
	hazard.id = _take_hazard_id()
	hazard.kind = "tile"
	hazard.cell = cell
	var half: Vector2 = _cell_size() * 0.5
	hazard.rect = Rect2(_cell_world(cell) - half, half * 2.0)
	hazard.deadly = level == HAZARD_DEADLY
	_claim_entry(hazard)
	_hazards.append(hazard)
	_last_hazard_id = hazard.id
	set_physics_process(true)

# @ace_action
# @ace_name("Start Patrol Between Markers")
# @ace_description("Patrols a route: visits the marker nodes of a group in scene order and waits at each, pathing between them with walks, jumps, falls, portals and moving platforms. Starts at the nearest marker. Ping pong goes 1, 2, 3, 2, 1; loop goes 1, 2, 3, 1, 2, 3. Any Find Path To call ends the patrol (Set Patrol Setting resume_after brings it back). Patrol Point Index says which marker it heads for.")
# @ace_param(group, default_code: "", desc: "The group holding the marker nodes, in quotes.")
# @ace_param(order, options: ping_pong|loop, default_word: ping_pong, desc: "How the markers are visited.")
# @ace_param(dwell, desc: "Seconds to wait at each marker (0 moves on at once).")
# @ace_codegen_template("$PlatformerPathfinding.start_patrol_between_markers({group}, "{order}", {dwell})")
func start_patrol_between_markers(group: String, order: String, dwell: float) -> void:
	if not nav_enabled or host == null or not is_inside_tree():
		return
	var found: Array[Node2D] = []
	for candidate in get_tree().get_nodes_in_group(group):
		if candidate is Node2D and candidate != host:
			found.append(candidate as Node2D)
	if found.is_empty():
		push_warning("[PlatformerPathfinding] Start Patrol Between Markers: the group '%s' has no markers." % group)
		return
	stop_pathfinding()
	if _nodes.is_empty():
		_auto_build()
	_patrol_group = group
	_begin_marker_patrol(found, order == PATROL_ORDER_LOOP, dwell)

# @ace_action
# @ace_name("Set Patrol Setting")
# @ace_description("Tunes patrolling (both patrol actions): dwell_time (seconds at each end or marker), edge_distance (pixels to turn short of each platform edge), dwell_variation (random seconds added to or taken from each wait), speed (percent of the run speed while a patrol walks; chases and jumps use full speed) or resume_after (seconds a patrol cancelled by Find Path To waits after the route ends before starting again, 0 = never).")
# @ace_param(setting, options: dwell_time|edge_distance|dwell_variation|speed|resume_after, default_word: dwell_time, desc: "Which setting to change.")
# @ace_param(value, desc: "Its new value.")
# @ace_codegen_template("$PlatformerPathfinding.set_patrol_setting("{setting}", {value})")
func set_patrol_setting(setting: String, value: float) -> void:
	if setting == PATROL_DWELL_TIME:
		_patrol_dwell = maxf(value, 0.0)
	elif setting == PATROL_EDGE_DISTANCE:
		_patrol_edge = maxf(value, 0.0)
		if _platform_patrolling():
			_measure_patrol_ends()
	elif setting == PATROL_DWELL_VARIATION:
		_patrol_dwell_variation = maxf(value, 0.0)
	elif setting == PATROL_SPEED:
		_patrol_speed_percent = maxf(value, 1.0)
	elif setting == PATROL_RESUME_AFTER:
		_patrol_resume_after = maxf(value, 0.0)
		if _patrol_resume_after <= 0.0:
			_patrol_memory_kind = ""

# @ace_action
# @ace_name("Set Patrol Option")
# @ace_description("Turns one of the automatic patrol turns on or off (both start on): turn_at_agents (turn round when another agent stands in the way, so two patrollers meeting head on both turn) or turn_before_danger (turn round before stepping somewhere more hazardous than where it stands). Applies to Start Patrol.")
# @ace_param(option, options: turn_at_agents|turn_before_danger, default_word: turn_at_agents, desc: "Which option to change.")
# @ace_param(enabled, desc: "On to turn, off to walk on.")
# @ace_codegen_template("$PlatformerPathfinding.set_patrol_option("{option}", {enabled})")
func set_patrol_option(option: String, enabled: bool) -> void:
	if option == PATROL_TURN_AT_AGENTS:
		_patrol_turn_at_agents = enabled
	elif option == PATROL_TURN_BEFORE_DANGER:
		_patrol_turn_before_danger = enabled

# @ace_expression
# @ace_name("Patrol Point Index")
# @ace_description("Which marker a Start Patrol Between Markers patrol heads for, from 0 (-1 when no marker patrol runs). Inside On Patrol Dwell Finished it already reads the NEXT marker.")
# @ace_codegen_template("$PlatformerPathfinding.patrol_point_index()")
func patrol_point_index() -> int:
	return _patrol_marker_index if _patrolling else -1

# @ace_action
# @ace_name("Add Portal From Nodes")
# @ace_description("Links two nodes as a portal: the entrance and the exit follow their nodes as they move, and the portal removes itself when either node is freed. Kind instant blinks the agent across; gradual moves it at Speed. Last Portal Id names it. The words for kind are the constants KIND_INSTANT, KIND_GRADUAL.")
# @ace_param(entrance, desc: "The node the portal is entered at.")
# @ace_param(exit, desc: "The node the portal lets out at.")
# @ace_param(bidirectional, desc: "Usable both ways.")
# @ace_param(kind, options: instant|gradual, default_word: instant, desc: "Blink across, or move at a speed.")
# @ace_param(cost, desc: "Price multiplier (1 = normal).")
# @ace_param(speed, desc: "Travel speed in px/s (gradual only).")
# @ace_param(tag, default_code: "", desc: "Optional tags, comma-separated, in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.add_portal_from_nodes({entrance}, {exit}, {bidirectional}, "{kind}", {cost}, {speed}, {tag})")
func add_portal_from_nodes(entrance: Node, exit: Node, bidirectional: bool, kind: String, cost: float, speed: float, tag: String) -> void:
	if not (entrance is Node2D) or not (exit is Node2D):
		return
	_use_shared_map()
	var existing: int = _same_portal(Vector2.ZERO, Vector2.ZERO, bidirectional, kind, cost, speed, tag, [entrance, exit])
	if existing >= 0:
		_last_portal_id = existing
		_claim_entry(_portal_by_id(existing))
		return
	var portal_id: int = _add_portal_record(_world_transform_of(entrance as Node2D).origin, _world_transform_of(exit as Node2D).origin, bidirectional, kind, cost, speed, tag)
	var portal: NavPortal = _portal_by_id(portal_id)
	portal.from_node = entrance as Node2D
	portal.from_follows = true
	portal.to_node = exit as Node2D
	portal.to_follows = true
	set_physics_process(true)

# @ace_action
# @ace_name("Add Elevator Stop From Node")
# @ace_description("Adds a stop to an elevator group at a node, and follows the node as it moves (a lift car with stops that ride along). Two-way gradual portals to every other stop of the group are created for you.")
# @ace_param(group, default_code: "", desc: "The elevator's name, in quotes.")
# @ace_param(stop, desc: "The node standing where the stop is.")
# @ace_param(speed, desc: "Travel speed in px/s.")
# @ace_param(tag, default_code: "", desc: "Optional tags, comma-separated, in quotes.")
# @ace_codegen_template("$PlatformerPathfinding.add_elevator_stop_from_node({group}, {stop}, {speed}, {tag})")
func add_elevator_stop_from_node(group: String, stop: Node, speed: float, tag: String) -> void:
	if stop is Node2D:
		_add_elevator_stop(group, _world_transform_of(stop as Node2D).origin, stop as Node2D, speed, tag)

# @ace_action
# @ace_name("Remove Portal At Node")
# @ace_description("Removes every portal and elevator stop that has this node at one of its ends.")
# @ace_param(target, desc: "The node whose portals go away.")
# @ace_codegen_template("$PlatformerPathfinding.remove_portal_at_node({target})")
func remove_portal_at_node(target: Node) -> void:
	_use_shared_map()
	var doomed: Array = []
	for portal in _portals:
		if portal.from_node == target or portal.to_node == target:
			doomed.append(portal.id)
	for portal_id in doomed:
		remove_portal(portal_id)
	for group in _elevator_stops:
		var kept: Array = []
		for stop: NavStop in (_elevator_stops[group] as Array):
			if stop.node != target:
				kept.append(stop)
		_elevator_stops[group] = kept

# @ace_action
# @ace_name("Set Portal Position From Nodes")
# @ace_description("Points a portal's two ends at nodes (keeping its id, type, cost, speed and tags); they follow the nodes from then on.")
# @ace_param(portal_id, desc: "The portal's id.")
# @ace_param(entrance, desc: "The node the portal is entered at.")
# @ace_param(exit, desc: "The node the portal lets out at.")
# @ace_codegen_template("$PlatformerPathfinding.set_portal_position_from_nodes({portal_id}, {entrance}, {exit})")
func set_portal_position_from_nodes(portal_id: int, entrance: Node, exit: Node) -> void:
	_use_shared_map()
	var portal: NavPortal = _portal_by_id(portal_id)
	if portal == null or not (entrance is Node2D) or not (exit is Node2D):
		return
	portal.from_node = entrance as Node2D
	portal.from_follows = true
	portal.to_node = exit as Node2D
	portal.to_follows = true
	portal.from = _world_transform_of(portal.from_node).origin
	portal.to = _world_transform_of(portal.to_node).origin
	_relink_portal(portal)
	set_physics_process(true)

# @ace_action
# @ace_name("Regenerate Region")
# @ace_description("Rescans only a rectangle of the map (tiles, scanned bodies, hand-set states) and rebuilds only the links that can reach it, so a door or crumbling floor costs a small update instead of a full rebuild. Agents whose route runs through the area plan it again. Does not fire On Nav Graph Built.")
# @ace_param(x, desc: "World X of the top-left corner.")
# @ace_param(y, desc: "World Y of the top-left corner.")
# @ace_param(width, desc: "Width in pixels.")
# @ace_param(height, desc: "Height in pixels.")
# @ace_codegen_template("$PlatformerPathfinding.regenerate_region({x}, {y}, {width}, {height})")
func regenerate_region(x: float, y: float, width: float, height: float) -> void:
	if not _has_grid():
		return
	if _nodes.is_empty() or _graph_building():
		regenerate_nav_graph()
		return
	var first: Vector2i = _world_to_cell(Vector2(x, y))
	var last: Vector2i = _world_to_cell(Vector2(x + width, y + height))
	var low: Vector2i = Vector2i(mini(first.x, last.x), mini(first.y, last.y))
	var high: Vector2i = Vector2i(maxi(first.x, last.x), maxi(first.y, last.y))
	_regenerate_cells(Rect2i(low, high - low + Vector2i.ONE))

# @ace_action
# @ace_name("Regenerate Region By Node")
# @ace_description("Regenerate Region over the collision shapes of a node - call it after a door, crate or platform of tiles changed.")
# @ace_param(target, desc: "The node whose area is rescanned.")
# @ace_codegen_template("$PlatformerPathfinding.regenerate_region_by_node({target})")
func regenerate_region_by_node(target: Node) -> void:
	if not (target is Node2D):
		return
	if _scans.has(target.get_instance_id()) and target is StaticBody2D:
		var before: Rect2i = _scan_area(_scans[target.get_instance_id()])
		_scans[target.get_instance_id()] = _scan_body(target as StaticBody2D)
		_apply_scans()
		if before.size != Vector2i.ZERO and not _nodes.is_empty() and not _graph_building():
			_regenerate_cells(before)
	var box: Rect2 = _node_shape_bounds(target as Node2D)
	regenerate_region(box.position.x, box.position.y, box.size.x, box.size.y)

# @ace_action
# @ace_name("Learn Moving Platform")
# @ace_description("Watches a node move and registers it as a moving platform by itself once it has gone out to one end and turned back - no endpoints to type. Add Moving Platform is the same with the ends given.")
# @ace_param(platform, desc: "The moving platform to learn.")
# @ace_codegen_template("$PlatformerPathfinding.learn_moving_platform({platform})")
func learn_moving_platform(platform: Node) -> void:
	_use_shared_map()
	if not (platform is Node2D):
		return
	for ride in _moving_platforms:
		if ride.node == platform:
			return
	for learner in _learning:
		if learner.node == platform:
			return
	var learn: NavLearn = NavLearn.new()
	learn.node = platform as Node2D
	learn.end_a = _world_transform_of(learn.node).origin
	learn.end_b = learn.end_a
	learn.last = learn.end_a
	_learning.append(learn)
	set_physics_process(true)

# @ace_expression
# @ace_name("Run Speed")
# @ace_description("The run speed in px/s the graph is sized from (the movement sibling's, or the fallback driver's).")
# @ace_codegen_template("$PlatformerPathfinding.run_speed()")
func run_speed() -> float:
	return _run_speed()

# @ace_expression
# @ace_name("Jump Speed")
# @ace_description("The upward launch speed in px/s the graph is sized from (the movement sibling's jump, or the fallback driver's).")
# @ace_codegen_template("$PlatformerPathfinding.jump_speed()")
func jump_speed() -> float:
	var movement: Node = _find_movement()
	if movement != null and movement.get("jump_velocity") != null:
		return absf(float(movement.get("jump_velocity")))
	return absf(fallback_jump_velocity)

# @ace_expression
# @ace_name("Grid Origin")
# @ace_description("The top-left corner of the map in world pixels.")
# @ace_codegen_template("$PlatformerPathfinding.grid_origin()")
func grid_origin() -> Vector2:
	if _tilemap != null:
		return _cell_world(Vector2i.ZERO) - _cell_size() * 0.5
	return _grid_origin

# @ace_condition
# @ace_name("Is Path Pending")
# @ace_codegen_template("$PlatformerPathfinding.is_path_pending()")
func is_path_pending() -> bool:
	return _path_pending or _ride_held

# @ace_condition
# @ace_name("Is Building Nav Graph")
# @ace_codegen_template("$PlatformerPathfinding.is_building_nav_graph()")
## True while the nav graph is still being built a few milliseconds per frame (see Build Budget Ms). A
## route asked for meanwhile waits, and On Nav Graph Built fires when the graph is done.
func is_building_nav_graph() -> bool:
	return _graph_building()

# @ace_expression
# @ace_name("Build Progress")
# @ace_codegen_template("$PlatformerPathfinding.build_progress()")
## How much of the running graph build is done, from 0 to 1 (1 when no build is running).
func build_progress() -> float:
	if _build_active:
		return _build_fraction()
	if _graph_building():
		var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap
		var builder: PlatformerPathfinding = instance_from_id(shared.builder_id) as PlatformerPathfinding
		return builder._build_fraction() if builder != null else 0.0
	return 1.0

# @ace_condition
# @ace_name("Is In Hazard")
# @ace_codegen_template("$PlatformerPathfinding.is_in_hazard()")
func is_in_hazard() -> bool:
	return host != null and _point_in_hazard(host.global_position, false)

# @ace_condition
# @ace_name("Has Path")
# @ace_codegen_template("$PlatformerPathfinding.has_path()")
func has_path() -> bool:
	return not _path.is_empty()

# @ace_condition
# @ace_name("Path Wants Jump")
# @ace_codegen_template("$PlatformerPathfinding.path_wants_jump()")
func path_wants_jump() -> bool:
	if _path.is_empty() or _jumped_this_segment or host == null:
		return false
	var waypoint: NavWaypoint = _path[_path_index]
	if (waypoint.action == "jump" or waypoint.action == "double_jump") and waypoint.run_up > 0 and _path_index > 0:
		# A jump that needs a running start is due only once the run has reached the takeoff.
		return _run_jump_due
	if waypoint.action == "jump" or waypoint.action == "double_jump":
		return true
	if waypoint.action == "coyote_jump":
		return not host.is_on_floor() and _floor_grace >= _coyote_leap_after()
	# Step assist: a close-and-higher walk waypoint needs a hop on full-block stairs.
	var target: Vector2 = waypoint.world
	return waypoint.action == "walk" and target.y < host.global_position.y - 8.0 and absf(target.x - host.global_position.x) < _tile_wide() * 1.5 and not _slope_ahead(waypoint.cell, signi(int(target.x - host.global_position.x)))

# @ace_expression
# @ace_name("Path Move Axis")
# @ace_codegen_template("$PlatformerPathfinding.path_move_axis()")
func path_move_axis() -> float:
	return _move_axis

# @ace_expression
# @ace_name("Waypoint Count")
# @ace_codegen_template("$PlatformerPathfinding.waypoint_count()")
func waypoint_count() -> int:
	return _path.size()

# @ace_expression
# @ace_name("Current Waypoint Index")
# @ace_codegen_template("$PlatformerPathfinding.current_waypoint_index()")
func current_waypoint_index() -> int:
	return _path_index

# @ace_expression
# @ace_name("Current Waypoint X")
# @ace_codegen_template("$PlatformerPathfinding.current_waypoint_x()")
func current_waypoint_x() -> float:
	return _path[_path_index].world.x if not _path.is_empty() else 0.0

# @ace_expression
# @ace_name("Current Waypoint Y")
# @ace_codegen_template("$PlatformerPathfinding.current_waypoint_y()")
func current_waypoint_y() -> float:
	return _path[_path_index].world.y if not _path.is_empty() else 0.0

# @ace_expression
# @ace_name("Current Path Action")
# @ace_codegen_template("$PlatformerPathfinding.current_path_action()")
func current_path_action() -> String:
	return _path[_path_index].action if not _path.is_empty() else ""

# @ace_hidden
## The grid's cell size in pixels: the TileMapLayer's tile height, or Grid Cell Size for a
## tilemap-less map.
func _tile_px() -> float:
	return _cell_size().y

# @ace_hidden
## The width of a cell in pixels.
func _tile_wide() -> float:
	return _cell_size().x

# @ace_hidden
## A cell's width and height in the world: the tile size as the layer draws it, its scale and its
## parents' included, or the size of a grid made without tiles.
func _cell_size() -> Vector2:
	if _tilemap != null and _tilemap.tile_set != null:
		var xform: Transform2D = _world_transform_of(_tilemap)
		return Vector2(_tilemap.tile_set.tile_size) * Vector2(absf(xform.x.x), absf(xform.y.y))
	var side: float = maxf(grid_cell_size, 1.0)
	return Vector2(_grid_cell_width if _grid_cell_width > 0.0 else side, side)

# @ace_hidden
## Whether a layer stands upright: only scaled, moved or mirrored left to right. A turned or slanted
## layer's cells are not boxes side by side, so it cannot be read.
func _layer_upright(layer: TileMapLayer) -> bool:
	var xform: Transform2D = _world_transform_of(layer)
	if absf(xform.x.y) < 0.001 and absf(xform.y.x) < 0.001 and xform.y.y > 0.0:
		return true
	if not _warned_turned:
		_warned_turned = true
		push_warning("[PlatformerPathfinding] Tile layer '%s' is rotated, slanted or upside down, so it is not read." % layer.name)
	return false

# @ace_hidden
func _cell_world(cell: Vector2i) -> Vector2:
	if _tilemap != null:
		var local: Vector2 = _tilemap.map_to_local(cell)
		return _tilemap.to_global(local) if _tilemap.is_inside_tree() else _world_transform_of(_tilemap) * local
	return _grid_origin + (Vector2(cell) + Vector2(0.5, 0.5)) * _cell_size()

# @ace_hidden
## True when a grid exists to build on (a TileMapLayer or a custom map).
func _has_grid() -> bool:
	return _tilemap != null or _custom_grid

# @ace_hidden
## What one painted tile is to the navigator, read off its collision polygons: no polygon is
## clear; a top edge that rises by more than a quarter tile across the cell is a slope
## ("slope_left" rises to the right, "/"; "slope_right" rises to the left, "\"); polygons that
## are all one-way make the tile jump-through - "jump_thru" when flat, or the slope word with
## "jump_thru_" in front when it is a one-way slope, which an agent walks along from above and
## passes through from below; anything else is solid. The physics layer read is the first one the
## host collides with; layer 0 when it collides with none of them, or there is no host. A tile
## painted flipped or transposed is read the way it was painted.
func _tile_state_of(tile_data: TileData, layer: TileMapLayer, cell: Vector2i) -> String:
	var tile_set: TileSet = layer.tile_set
	var read: int = -1
	var mask: int = host.collision_mask if host != null else 0
	var meets: bool = false
	for index in range(tile_set.get_physics_layers_count()):
		if (tile_set.get_physics_layer_collision_layer(index) & mask) != 0:
			meets = true
			if tile_data.get_collision_polygons_count(index) > 0:
				read = index
				break
	if read < 0:
		if meets or tile_set.get_physics_layers_count() == 0 or tile_data.get_collision_polygons_count(0) == 0:
			return ""
		read = 0
	var one_way: bool = true
	for polygon_index in range(tile_data.get_collision_polygons_count(read)):
		if not tile_data.is_collision_polygon_one_way(read, polygon_index):
			one_way = false
	var points: PackedVector2Array = tile_data.get_collision_polygon_points(read, 0)
	var transposed: bool = layer.is_cell_transposed(cell)
	var flip_h: bool = layer.is_cell_flipped_h(cell)
	var flip_v: bool = layer.is_cell_flipped_v(cell)
	if transposed or flip_h or flip_v:
		for index in range(points.size()):
			var point: Vector2 = Vector2(points[index].y, points[index].x) if transposed else points[index]
			points[index] = Vector2(-point.x if flip_h else point.x, -point.y if flip_v else point.y)
	return _shape_state(points, Vector2(tile_set.tile_size) * 0.5, one_way)

# @ace_hidden
## The state a polygon gives a cell, its points measured from the cell's middle.
func _shape_state(points: PackedVector2Array, half: Vector2, one_way: bool) -> String:
	var left_top: float = INF
	var right_top: float = INF
	for point: Vector2 in points:
		if point.x <= -half.x * 0.5:
			left_top = minf(left_top, point.y)
		if point.x >= half.x * 0.5:
			right_top = minf(right_top, point.y)
	var slope: String = ""
	if left_top != INF and right_top != INF:
		if right_top < left_top - half.y * 0.5:
			slope = "slope_left"
		elif left_top < right_top - half.y * 0.5:
			slope = "slope_right"
	if one_way:
		if slope == "slope_left":
			return TILE_JUMP_THRU_SLOPE_LEFT
		if slope == "slope_right":
			return TILE_JUMP_THRU_SLOPE_RIGHT
		return "jump_thru"
	return slope if slope != "" else "solid"

# @ace_hidden
## What the painted layers say about one cell: the first layer with something there, except that
## solid on any layer beats a jump-through platform.
func _painted_state(cell: Vector2i, layers: Array[TileMapLayer]) -> String:
	var found: String = ""
	for layer: TileMapLayer in layers:
		var own: Vector2i = cell - _layer_offset(layer)
		var tile_data: TileData = layer.get_cell_tile_data(own)
		if tile_data == null:
			continue
		var state: String = _tile_state_of(tile_data, layer, own)
		if found == "" or (state == "solid" and _is_jump_thru_state(found)):
			found = state
	return found

# @ace_hidden
## Whether Auto Build reads a layer at all: switched on, colliding, and on a layer the host meets.
func _layer_usable(layer: TileMapLayer) -> bool:
	if layer.tile_set == null or not layer.enabled or not layer.collision_enabled:
		return false
	var mask: int = host.collision_mask if host != null else 0xFFFFFFFF
	for index in range(layer.tile_set.get_physics_layers_count()):
		if (layer.tile_set.get_physics_layer_collision_layer(index) & mask) != 0:
			return true
	return false

# @ace_hidden
## Whether a layer's cells line up with the first layer's: same tile size and scale, a whole number
## of tiles away. Says why when they do not.
func _layer_fits(layer: TileMapLayer) -> bool:
	if layer.tile_set != null and _tilemap.tile_set != null:
		var base: Transform2D = _world_transform_of(_tilemap)
		var other: Transform2D = _world_transform_of(layer)
		var size: Vector2 = Vector2(_tilemap.tile_set.tile_size) * base.get_scale()
		var apart: Vector2 = (other.origin - base.origin) / size
		if layer.tile_set.tile_size == _tilemap.tile_set.tile_size and other.get_scale().is_equal_approx(base.get_scale()) and is_equal_approx(other.get_rotation(), base.get_rotation()) and apart.distance_to(apart.round()) < 0.01:
			return true
	push_warning("[PlatformerPathfinding] Tile layer '%s' is left out of the nav graph: its tile size, scale or position does not line up with '%s'." % [layer.name, _tilemap.name])
	return false

# @ace_hidden
## Lays every scanned body's cells onto the map again (solid beats jump-through), leaving out bodies
## that have moved away and forgetting freed ones.
func _apply_scans() -> void:
	_body_states.clear()
	var platforms: bool = false
	for id in _scans.keys():
		var scan: NavScan = _scans[id]
		if not is_instance_valid(scan.node):
			_scans.erase(id)
			continue
		if scan.gone:
			continue
		platforms = platforms or scan.platforms
		# Until a platform has been laid there is nothing to replace, so the cells are only added.
		if not platforms:
			_body_states.merge(scan.cells)
			continue
		for cell in scan.cells:
			if not _body_states.has(cell) or _is_jump_thru_state(str(_body_states[cell])):
				_body_states[cell] = scan.cells[cell]

# @ace_hidden
## Takes a scanned body's cells off the map once it has moved a quarter tile from where it was
## read, so a door that opens stops being a wall and a still one stays one.
func _check_scans() -> void:
	_scan_clock = 0.0
	if _scans.is_empty() or _graph_building():
		return
	for id in _scans.keys():
		var scan: NavScan = _scans[id]
		if scan.gone or not is_instance_valid(scan.node):
			continue
		if _world_transform_of(scan.node).origin.distance_to(scan.at) <= _tile_px() * 0.25:
			continue
		scan.gone = true
		_apply_scans()
		if not _nodes.is_empty() and not scan.cells.is_empty():
			_regenerate_cells(_scan_area(scan))

# @ace_hidden
## Auto Build for a level made of bodies: a Grid Cell Size grid around every StaticBody2D shape,
## with four cells of air on every side.
func _build_from_bodies(scene_root: Node) -> bool:
	var box: Rect2 = Rect2()
	for body in scene_root.find_children("*", "StaticBody2D", true, false):
		var one: Rect2 = _node_shape_bounds(body as Node2D)
		box = one if box.size == Vector2.ZERO else box.merge(one)
	if box.size == Vector2.ZERO:
		return false
	var cell: float = maxf(grid_cell_size, 1.0)
	var low: Vector2 = (box.position / cell).floor() - Vector2(4.0, 4.0)
	var high: Vector2 = (box.end / cell).ceil() + Vector2(4.0, 4.0)
	_tilemap = null
	_custom_grid = true
	_custom_size = Vector2i(high - low)
	_grid_origin = low * cell
	_bind_shared_map(-1)
	_extra_layers.clear()
	scan_collision_bodies(scene_root)
	regenerate_nav_graph()
	return true

# @ace_hidden
## Whether a state is a jump-through platform: flat, or a one-way slope.
func _is_jump_thru_state(state: String) -> bool:
	return state == "jump_thru" or state == TILE_JUMP_THRU_SLOPE_LEFT or state == TILE_JUMP_THRU_SLOPE_RIGHT

# @ace_hidden
## The live state of one cell: a hand-set override, else a scanned body, else the painted tile.
func _live_state(cell: Vector2i) -> String:
	if _tile_overrides.has(cell):
		return str(_tile_overrides[cell])
	if _body_states.has(cell):
		return str(_body_states[cell])
	var painted: String = _painted_state(cell, _read_layers())
	return painted if painted != "" else "clear"

# @ace_hidden
## Whether a state stops a body (solid ground and slopes do; a jump-through platform does not).
func _blocks_state(state: String) -> bool:
	return state == "solid" or state == "slope_left" or state == "slope_right"

# @ace_hidden
## Lays the scanned bodies out again when any were scanned.
func _apply_scans_if_any() -> void:
	if not _scans.is_empty():
		_apply_scans()

# @ace_hidden
## The merged obstacle map as a fresh dictionary: painted tiles, then scanned bodies, then the hand-set overrides.
func _merged_states() -> Dictionary:
	var merged: Dictionary = {}
	var layers: Array[TileMapLayer] = _read_layers()
	for cell in _painted_cells(layers):
		var painted: String = _painted_state(cell, layers)
		if painted != "":
			merged[cell] = painted
	for cell in _body_states:
		merged[cell] = _body_states[cell]
	for cell in _tile_overrides:
		if str(_tile_overrides[cell]) == "clear":
			merged.erase(cell)
		else:
			merged[cell] = _tile_overrides[cell]
	return merged

# @ace_hidden
## Gives the agent containers of its own again, after its tag was cleared.
func _leave_shared_map() -> void:
	_finish_path()
	_bound_tag = ""
	_nodes = {}
	_edges = {}
	_states = {}
	_blocking = {}
	_blocking_down = {}
	_tile_overrides = {}
	_body_states = {}
	_scans = {}
	_dirty_blocks = {}
	_relink = {}
	_relink_areas = []
	var no_layers: Array[TileMapLayer] = []
	var no_portals: Array[NavPortal] = []
	var no_hazards: Array[NavHazard] = []
	var no_platforms: Array[NavRide] = []
	_extra_layers = no_layers
	_portals = no_portals
	_hazards = no_hazards
	_moving_platforms = no_platforms
	_elevator_stops = {}
	_hazard_groups = {}

# @ace_hidden
## Records which node a store belongs to.
func _anchor_store(shared: NavSharedMap, anchor: Node) -> void:
	shared.anchor_id = anchor.get_instance_id() if anchor != null else 0
	shared.anchor_in_tree = anchor != null and anchor.is_inside_tree()

# @ace_hidden
## Whether the level a store belongs to is gone: its anchor freed, about to be, or out of the tree.
## A store with no tile layer goes on for the agents still using it, and then belongs to one of them.
func _store_is_stale(shared: NavSharedMap) -> bool:
	if shared.anchor_id == 0:
		return false
	if not _node_gone(shared.anchor_id, shared.anchor_in_tree):
		shared.anchor_in_tree = (instance_from_id(shared.anchor_id) as Node).is_inside_tree()
		return false
	if shared.anchor_id == shared.grid_id:
		return true
	for agent_id: int in _agent_ids:
		if _node_gone(agent_id, shared.anchor_in_tree):
			continue
		var agent: PlatformerPathfinding = instance_from_id(agent_id) as PlatformerPathfinding
		if agent != null and agent.host != null and is_same(agent._portals, shared.portals):
			_anchor_store(shared, agent.host.get_parent() if agent.host.get_parent() != null else agent.host)
			return false
	return true

# @ace_hidden
## Whether a node is freed, about to be, or (when it was in the scene tree before) out of the tree.
func _node_gone(node_id: int, was_in_tree: bool) -> bool:
	var node: Node = instance_from_id(node_id) as Node if is_instance_id_valid(node_id) else null
	if node == null or (was_in_tree and not node.is_inside_tree()):
		return true
	while node != null:
		if node.is_queued_for_deletion():
			return true
		node = node.get_parent()
	return false

# @ace_hidden
## Marks what this agent has just registered as its own, for the level it is in.
func _claim_entry(claimed: RefCounted) -> void:
	claimed.by = get_instance_id()
	claimed.level = _level_id

# @ace_hidden
## Takes away the portals, elevator stops and hazards registered for a tile layer the tag has moved
## on from, once that layer is freed.
func _drop_left_levels(shared: NavSharedMap) -> void:
	for level: int in shared.left_levels.duplicate():
		if not _node_gone(level, true):
			continue
		shared.left_levels.erase(level)
		_map_revision += 1
		# A stop takes the portals to every other stop with it.
		var stale: Dictionary = {}
		for group: String in shared.elevators.keys():
			for stop: NavStop in (shared.elevators[group] as Array):
				if stop.level == level:
					for portal_id: int in stop.portal_ids:
						stale[portal_id] = true
			shared.elevators[group] = (shared.elevators[group] as Array).filter(func(stop: NavStop) -> bool: return stop.level != level)
		for index in range(shared.portals.size() - 1, -1, -1):
			if shared.portals[index].level == level or stale.has(shared.portals[index].id):
				_unlink_portal(shared.portals[index].id)
				shared.portals.remove_at(index)
		for index in range(shared.hazards.size() - 1, -1, -1):
			if shared.hazards[index].level == level:
				shared.hazards.remove_at(index)

# @ace_hidden
## Joins a map tag's shared map (or leaves the agent its own when the tag is empty): every
## container is the SAME object for every agent on the tag, so one build serves them all.
## Returns true when the shared map is already built over this grid.
func _bind_shared_map(grid_id: int) -> bool:
	var shared: NavSharedMap = _use_shared_map()
	if shared == null:
		return false
	var built: bool = shared.grid_id == grid_id and not shared.nodes.is_empty() and not shared.building
	if shared.grid_id != grid_id and is_instance_id_valid(shared.grid_id) and not shared.left_levels.has(shared.grid_id):
		shared.left_levels.append(shared.grid_id)
	shared.left_levels.erase(grid_id)
	shared.grid_id = grid_id
	if _tilemap != null:
		shared.custom = false
		_anchor_store(shared, _tilemap)
	return built

# @ace_hidden
## Whether a jumper with the first reach gets everywhere one with the second does.
func _outjumps(reach: Vector4, other: Vector4) -> bool:
	return reach.x >= other.x - 0.5 and reach.y >= other.y - 0.5 and reach.z >= other.z - 0.5 and reach.w >= other.w - 0.5

# @ace_hidden
## Before a route on a shared map: its links hold the jumps of every agent no other one outjumps, so
## the first route of a new such jumper builds them again, once. An agent they were not made for
## alone checks each jump link for itself.
func _fit_shared_links() -> void:
	_check_jumps = false
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
	if shared == null or _nodes.is_empty() or _graph_building() or not _has_grid():
		return
	shared.jumpers[get_instance_id()] = true
	var reach: Vector4 = _jumper_reach()
	var stronger: bool = not shared.reaches.any(func(one: Vector4) -> bool: return _outjumps(one, reach))
	# The graph holds every cell the smallest body on the tag can stand in.
	var smaller: bool = _headroom_cells() < shared.headroom
	if shared.moves != "" and (stronger or smaller):
		regenerate_nav_graph()
		if _graph_building():
			return
	_begin_links(_headroom_cells())
	_check_jumps = shared.moves != "" and shared.moves != _link_signature
	if _jump_checks_revision != _map_revision:
		_jump_checks_revision = _map_revision
		_jump_checks.clear()

# @ace_hidden
## Gets the link passes ready: this agent's own numbers, and the agents on its map tag whose jumps go
## in as well, because no other agent outjumps them.
func _begin_link_passes() -> void:
	_begin_links()
	_link_mates = []
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
	if shared == null:
		return
	var others: Array[PlatformerPathfinding] = []
	for agent_id: int in shared.jumpers.keys():
		if _node_gone(agent_id, false):
			shared.jumpers.erase(agent_id)
			continue
		var agent: PlatformerPathfinding = instance_from_id(agent_id) as PlatformerPathfinding
		if agent != self and agent.host != null and is_same(agent._edges, _edges) and agent._has_grid():
			others.append(agent)
	# The furthest jumper first, so one it outjumps is left out.
	others.sort_custom(func(one: PlatformerPathfinding, other: PlatformerPathfinding) -> bool: return one._jumper_reach().length_squared() > other._jumper_reach().length_squared())
	var reaches: Array[Vector4] = [_jumper_reach()]
	for agent in others:
		var reach: Vector4 = agent._jumper_reach()
		if not reaches.any(func(one: Vector4) -> bool: return _outjumps(one, reach)):
			reaches.append(reach)
			agent._begin_links()
			_link_mates.append(agent.get_instance_id())
	shared.reaches = reaches

# @ace_hidden
## Records whose jumps the links just made hold.
func _note_link_makers(whole: bool) -> void:
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
	if shared != null:
		var alone: bool = _link_mates.is_empty() and (whole or shared.moves == _link_signature)
		shared.moves = _link_signature if alone else "mixed"
	_link_mates = []

# @ace_hidden
## Adds the jumps this agent can make out of a cell to the graph another agent is building, where no
## jump or drop joins the two cells yet.
func _link_own_leaps(cell: Vector2i) -> void:
	var across: int = maxi(_link_reach.x, _link_coyote_cells)
	var up: int = _link_reach.y
	if _link_double:
		across = maxi(across, _link_double_reach.x)
		up = maxi(up, _link_double_reach.y)
	var joined: Dictionary = {}
	for edge: NavEdge in (_edges.get(cell, []) as Array):
		if edge.portal_id < 0 and edge.ride_id < 0:
			joined[edge.to] = true
	for dx in range(-across, across + 1):
		for dy in range(-up, _link_fall + 1):
			var to: Vector2i = cell + Vector2i(dx, dy)
			if (absi(dx) <= 1 and absi(dy) <= 1) or (dy > 0 and absi(dx) <= 2) or not _nodes.has(to) or joined.has(to):
				continue
			var plan: Vector4i = _plan_leap(cell, to)
			if plan.x < 0:
				continue
			var price: float = [1.5, 1.8, 1.6][plan.w]
			var link: NavEdge = _add_edge(cell, to, LEAP_KINDS[plan.w], Vector2(float(dx), float(dy)).length() * price + float(plan.x) * 0.25 + float(plan.z) * LINK_SCRAPE_COST)
			link.run_up = plan.x
			link.hold_jump = plan.y == 1

# @ace_hidden
## Puts this agent's grid without tiles on its map tag's store, for the agents that join.
func _record_custom_grid() -> void:
	var shared: NavSharedMap = _use_shared_map()
	if shared == null:
		return
	shared.custom = true
	shared.custom_size = _custom_size
	shared.origin = _grid_origin
	shared.cell_size = grid_cell_size
	shared.cell_width = _grid_cell_width
	shared.creator_id = get_instance_id()
	_anchor_store(shared, host.get_parent() if host != null else null)

# @ace_hidden
## True when another live agent on this map tag is still building the graph over this grid, so a
## second build would only repeat it.
func _joined_running_build(grid_id: int) -> bool:
	if map_tag == "":
		return false
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap
	return shared != null and shared.building and shared.grid_id == grid_id and shared.builder_id != get_instance_id() and is_instance_id_valid(shared.builder_id)

# @ace_hidden
## Builds the graph from the running scene when a route is asked for before any graph exists (Auto
## Build on): every tile layer the host collides with that lines up with the first one, or, with no
## such layer, a grid around the scene's collision bodies.
func _auto_build() -> void:
	if not auto_build or _has_grid() or not is_inside_tree():
		return
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_tree().root
	var usable: Array[TileMapLayer] = []
	var fallback: TileMapLayer = null
	for candidate in scene_root.find_children("*", "TileMapLayer", true, false):
		var layer: TileMapLayer = candidate as TileMapLayer
		if _layer_usable(layer):
			usable.append(layer)
		elif fallback == null and layer.tile_set != null and layer.tile_set.get_physics_layers_count() > 0:
			fallback = layer
	if usable.is_empty():
		if not _build_from_bodies(scene_root) and fallback != null:
			build_nav_graph(fallback)
		return
	_tilemap = usable[0]
	var extras: Array[TileMapLayer] = []
	for index in range(1, usable.size()):
		if _layer_fits(usable[index]):
			extras.append(usable[index])
	_build_layers(usable[0], extras)

# @ace_hidden
## Builds the graph over a first tile layer and any further ones, or joins the map tag's graph.
func _build_layers(tilemap: TileMapLayer, extras: Array[TileMapLayer]) -> void:
	_tilemap = tilemap
	_custom_grid = false
	_adopted_graph = false
	# What this agent registered before it built the graph is for this level.
	_level_id = _tilemap.get_instance_id() if _tilemap != null else 0
	var mine: Array = _portals + _hazards
	for group in _elevator_stops:
		mine.append_array(_elevator_stops[group])
	for entry: RefCounted in mine:
		if entry.by == get_instance_id():
			_claim_entry(entry)
	if _tilemap != null and _bind_shared_map(_tilemap.get_instance_id()):
		# Another agent on this map tag already built this exact map: share it.
		nav_graph_built.emit()
		_refresh_graph_overlay()
		return
	if _tilemap != null and _joined_running_build(_tilemap.get_instance_id()):
		# Another agent on this map tag is still building it: wait for that build instead of making a second.
		_build_waiting = true
		_wake()
		return
	_extra_layers.clear()
	_extra_layers.append_array(extras)
	regenerate_nav_graph()

# @ace_hidden
## Whether a world point sits in any hazard (deadly_only narrows to deadly ones).
func _point_in_hazard(world: Vector2, deadly_only: bool) -> bool:
	for hazard in _hazards:
		if (not deadly_only or hazard.deadly) and (hazard.group == "" or not is_same(hazard.node, host)) and _hazard_hit(hazard, world, 0.0):
			return true
	return false

# @ace_hidden
## Whether one hazard covers a point, grown by `margin` pixels.
func _hazard_hit(hazard: NavHazard, world: Vector2, margin: float) -> bool:
	if hazard.kind == "circle":
		return world.distance_to(hazard.center) <= hazard.radius + margin
	if hazard.kind == "tracked" and hazard.sweep and hazard.rect.size != Vector2.ZERO and hazard.rect.grow(margin).has_point(world):
		return true
	if hazard.kind == "tracked":
		var followed: Variant = hazard.node
		if not is_instance_valid(followed) or not (followed is Node2D):
			return false
		return world.distance_to((followed as Node2D).global_position) <= hazard.radius + margin
	return hazard.rect.grow(margin).has_point(world)

# @ace_hidden
## Drops hazards whose node has been freed, and re-reads the bounds of node-shape hazards whose
## node has moved since the last read. A hazard that sweeps also widens to everything its node has
## moved through.
func _prune_tracked_hazards() -> void:
	for index in range(_hazards.size() - 1, -1, -1):
		var hazard: NavHazard = _hazards[index]
		if hazard.kind != "tracked" and hazard.kind != "shape":
			continue
		if not is_instance_valid(hazard.node):
			_hazards.remove_at(index)
		elif hazard.kind == "shape":
			_refresh_shape_hazard(hazard)
			if hazard.crusher:
				_record_crusher_tick(hazard)
		elif hazard.sweep and not hazard.fixed:
			_sweep_tracked_hazard(hazard)

# @ace_hidden
## Looks through the hazard groups about four times a second.
func _step_hazard_groups() -> void:
	if _hazard_groups.is_empty():
		return
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
	var frame: int = Engine.get_physics_frames()
	if frame < (shared.group_frame if shared != null else _group_frame):
		return
	var due: int = frame + maxi(int(Engine.physics_ticks_per_second / 4.0), 1)
	if shared != null:
		shared.group_frame = due
	else:
		_group_frame = due
	_scan_hazard_groups()

# @ace_hidden
## Reads who is in the hazard groups now and matches the hazards to them.
func _scan_hazard_groups() -> void:
	if not is_inside_tree():
		return
	var wanted: Dictionary = {}
	for group: String in _hazard_groups:
		for member: Node in get_tree().get_nodes_in_group(group):
			if member is Node2D and not member.is_queued_for_deletion() and (not wanted.has(member) or bool(_hazard_groups[group])):
				wanted[member] = group
	_match_group_hazards(wanted)

# @ace_hidden
## Makes the group hazards match the members given (node -> group): a node that joined becomes a
## moving hazard shaped like its collision shapes, one that left or was freed stops being one, and a
## node with a hazard added by hand is left to that one. Agents whose way goes through a new one plan again.
func _match_group_hazards(wanted: Dictionary) -> void:
	var by_hand: Dictionary = {}
	for hazard: NavHazard in _hazards:
		if hazard.group == "" and (hazard.kind == "shape" or hazard.kind == "tracked") and is_instance_valid(hazard.node):
			by_hand[hazard.node] = true
	var changed: Array[NavHazard] = []
	var removed: bool = false
	for index in range(_hazards.size() - 1, -1, -1):
		var hazard: NavHazard = _hazards[index]
		if hazard.group == "":
			continue
		if not is_instance_valid(hazard.node) or not wanted.has(hazard.node) or by_hand.has(hazard.node):
			_hazards.remove_at(index)
			removed = true
			continue
		hazard.group = wanted[hazard.node]
		if hazard.deadly != bool(_hazard_groups[hazard.group]):
			hazard.deadly = bool(_hazard_groups[hazard.group])
			changed.append(hazard)
		by_hand[hazard.node] = true
	for member: Variant in wanted:
		if by_hand.has(member):
			continue
		var fresh: NavHazard = NavHazard.new()
		fresh.id = _take_hazard_id()
		fresh.kind = "shape"
		fresh.node = member
		fresh.group = wanted[member]
		fresh.deadly = bool(_hazard_groups[fresh.group])
		fresh.sweep = hazards_cover_travel
		_refresh_shape_hazard(fresh)
		_hazards.append(fresh)
		changed.append(fresh)
	if changed.is_empty() and not removed:
		return
	_map_revision += 1
	var agents: Array[PlatformerPathfinding] = _other_agents()
	agents.append(self)
	for agent in agents:
		for hazard: NavHazard in changed:
			var serial: int = agent._route_serial
			var low: Vector2i = _world_to_cell(hazard.rect.position + Vector2.ONE)
			var high: Vector2i = _world_to_cell(hazard.rect.end - Vector2.ONE)
			agent._replan_through(Rect2i(low, (high - low).max(Vector2i.ZERO) + Vector2i.ONE))
			if serial != agent._route_serial:
				break

# @ace_hidden
## A hazard that covers its node's travel goes back to where the node is once it has stood still far
## longer than it ever rests: it has stopped, not paused. A crusher and a travel that was given stay.
func _watch_hazard_rest(hazard: NavHazard, moved: bool) -> void:
	if not hazard.sweep or hazard.fixed or hazard.crusher:
		return
	if moved:
		hazard.longest_rest = maxf(hazard.longest_rest, hazard.rest)
		hazard.rest = 0.0
		return
	hazard.rest += get_physics_process_delta_time()
	if hazard.rest > 5.0 and hazard.rest > hazard.longest_rest * 2.0 and hazard.rect != hazard.live:
		hazard.rect = hazard.live
		hazard.end_a = hazard.last_origin
		hazard.end_b = hazard.last_origin
		hazard.top_speed = 0.0
		_map_revision += 1

# @ace_hidden
## Adds where a crusher's node is to the trail of its last few seconds, once per physics tick.
func _record_crusher_tick(hazard: NavHazard) -> void:
	var frame: int = Engine.get_physics_frames()
	if hazard.trail_frame == frame:
		return
	hazard.trail_frame = frame
	var followed: Node2D = hazard.node as Node2D
	if followed == null:
		return
	hazard.trail.append(_world_transform_of(followed).origin)
	if hazard.trail.size() > CRUSHER_TRAIL_TICKS:
		hazard.trail = hazard.trail.slice(hazard.trail.size() - CRUSHER_TRAIL_TICKS)

# @ace_hidden
## How many ticks one whole cycle of a crusher's movement takes, read off its trail: the trail is
## searched back for the last time the node was at this same point going the same way, with a
## stretch of real travel in between. 0 when no whole cycle has been seen yet. Worked out once a tick.
func _crusher_cycle(hazard: NavHazard) -> int:
	var frame: int = Engine.get_physics_frames()
	if hazard.cycle_frame == frame:
		return hazard.cycle
	hazard.cycle_frame = frame
	hazard.cycle = 0
	var trail: PackedVector2Array = hazard.trail
	var last: int = trail.size() - 1
	if last < CRUSHER_MIN_CYCLE_TICKS * 2:
		return 0
	var here: Vector2 = trail[last]
	var span: float = hazard.end_a.distance_to(hazard.end_b)
	var step_now: Vector2 = trail[last] - trail[last - 1]
	var excursion: float = 0.0
	for back in range(1, last):
		var point: Vector2 = trail[last - back]
		var gap: float = point.distance_to(here)
		excursion = maxf(excursion, gap)
		if back < CRUSHER_MIN_CYCLE_TICKS or gap > 1.5 or excursion < span * 0.4:
			continue
		# Back at this point of the cycle, going the same way (or both stopped at an end).
		var step_then: Vector2 = point - trail[last - back - 1]
		if step_now.dot(step_then) < -0.01:
			continue
		hazard.cycle = back
		break
	return hazard.cycle

# @ace_hidden
## Where a crusher's node will be `ahead` seconds from now if its trail has a whole cycle to
## replay: where it was one cycle (or a whole number of cycles) ago. (INF, INF) when it has not.
func _crusher_replay(hazard: NavHazard, ahead: float) -> Vector2:
	var cycle: int = _crusher_cycle(hazard)
	if cycle <= 0:
		return Vector2.INF
	var ticks: int = int(round(ahead * float(Engine.physics_ticks_per_second)))
	return hazard.trail[hazard.trail.size() - 1 - cycle + (ticks % cycle)]

# @ace_hidden
## Widens a sweeping circle hazard to the box around the circle where its node is now.
func _sweep_tracked_hazard(hazard: NavHazard) -> void:
	var followed: Node2D = hazard.node as Node2D
	if followed == null:
		return
	var here: Vector2 = _world_transform_of(followed).origin
	var box: Rect2 = Rect2(here - Vector2(hazard.radius, hazard.radius), Vector2(hazard.radius, hazard.radius) * 2.0)
	var moved: bool = hazard.ends_ready and here.distance_to(hazard.last_origin) > 0.05
	hazard.live = box
	hazard.rect = box if hazard.rect.size == Vector2.ZERO else hazard.rect.merge(box)
	_follow_hazard_travel(hazard, here)
	_watch_hazard_rest(hazard, moved)

# @ace_hidden
## Keeps what a node's movement says about it: its speed, and the two ends it has travelled between.
func _follow_hazard_travel(hazard: NavHazard, origin: Vector2) -> void:
	var step: float = get_physics_process_delta_time() if is_inside_tree() else 0.0
	if hazard.ends_ready and step > 0.0:
		hazard.velocity = (origin - hazard.last_origin) / step
		hazard.top_speed = maxf(hazard.top_speed, hazard.velocity.length())
	hazard.last_origin = origin
	if not hazard.ends_ready:
		hazard.ends_ready = true
		hazard.end_a = origin
		hazard.end_b = origin
	elif origin.distance_to(hazard.end_a) > hazard.end_a.distance_to(hazard.end_b):
		hazard.end_b = origin
	elif origin.distance_to(hazard.end_b) > hazard.end_a.distance_to(hazard.end_b):
		hazard.end_a = origin

# @ace_hidden
## Re-reads a node-shape hazard's world bounds when its node has moved, turned or scaled; a hazard
## that sweeps keeps the whole range it has seen, and one given a travel keeps that.
func _refresh_shape_hazard(hazard: NavHazard) -> void:
	var followed: Node2D = hazard.node as Node2D
	if followed == null:
		return
	var now: Transform2D = _world_transform_of(followed)
	if hazard.seen_at == now and hazard.rect.size != Vector2.ZERO:
		hazard.velocity = Vector2.ZERO
		_watch_hazard_rest(hazard, false)
		return
	_watch_hazard_rest(hazard, true)
	hazard.seen_at = now
	var bounds: Rect2 = _node_shape_bounds(followed)
	hazard.live = bounds
	if hazard.sweep:
		_follow_hazard_travel(hazard, now.origin)
	if hazard.fixed:
		return
	hazard.rect = bounds.merge(hazard.rect) if hazard.sweep and hazard.rect.size != Vector2.ZERO else bounds

# @ace_hidden
## Whether the host should hold still for a crusher on its way to `target`: the way ahead goes into
## the area the crusher sweeps, soon, and the crusher would be in the host's path while it crosses.
## The host is never stopped in mid-air, nor once it is inside the area (it goes on through).
func _crusher_must_wait(target: Vector2) -> bool:
	if host == null or not host.is_on_floor():
		return false
	var half: Vector2 = _link_body_half + Vector2(2.0, 2.0)
	var from: Vector2 = host.global_position
	var leg: Vector2 = target - from
	var distance: float = leg.length()
	if distance < 1.0:
		return false
	var heading: Vector2 = leg / distance
	var speed: float = maxf(_run_speed(), 1.0)
	for hazard: NavHazard in _hazards:
		if not hazard.crusher or not is_instance_valid(hazard.node):
			continue
		var lane: Rect2 = hazard.rect.grow_individual(half.x, half.y, half.x, half.y)
		if lane.has_point(from):
			continue
		var enters: float = INF
		var leaves: float = 0.0
		var moment: float = 0.0
		while moment * speed <= distance + CRUSHER_STEP * speed:
			if lane.has_point(from + heading * minf(speed * moment, distance)):
				enters = minf(enters, moment)
				leaves = moment
			moment += CRUSHER_STEP
		if enters == INF or enters > CRUSHER_LOOKAHEAD:
			continue
		moment = maxf(enters - 0.1, 0.0)
		while moment <= leaves + 0.1:
			var body: Rect2 = Rect2(from + heading * minf(speed * moment, distance) - half, half * 2.0)
			if _crusher_bounds_at(hazard, moment).intersects(body):
				return true
			moment += CRUSHER_STEP
	return false

# @ace_hidden
## Watches every platform being learned: once it has turned round twice (a trip there and back),
## its two furthest points are registered like Add Moving Platform would.
func _learn_platforms() -> void:
	for index in range(_learning.size() - 1, -1, -1):
		var learner: NavLearn = _learning[index]
		if not is_instance_valid(learner.node):
			_learning.remove_at(index)
			continue
		var here: Vector2 = _world_transform_of(learner.node).origin
		if here.distance_to(learner.end_a) > learner.end_a.distance_to(learner.end_b):
			learner.end_b = here
		elif here.distance_to(learner.end_b) > learner.end_a.distance_to(learner.end_b):
			learner.end_a = here
		var step: Vector2 = here - learner.last
		learner.last = here
		if learner.axis == Vector2.ZERO:
			if learner.end_a.distance_to(learner.end_b) >= _tile_px():
				learner.axis = (learner.end_b - learner.end_a).normalized()
				learner.heading = 1 if step.dot(learner.axis) >= 0.0 else -1
			continue
		var along: float = step.dot(learner.axis) * float(learner.heading)
		if along >= 0.0:
			learner.against = 0.0
			continue
		learner.against -= along
		if learner.against >= 3.0:
			learner.against = 0.0
			learner.heading = -learner.heading
			learner.reversals += 1
		if learner.reversals >= 2:
			_learning.remove_at(index)
			add_moving_platform(learner.node, learner.end_a.x, learner.end_a.y, learner.end_b.x, learner.end_b.y)

# @ace_hidden
## Watch Tile Edits: compares a slice of the painted tiles with the picture it took (about two
## thousand a tick), and when a pass over every tile ends, looks for tiles painted or erased since.
## Whatever changed is rescanned together as one region.
func _watch_tiles() -> void:
	if not watch_tile_edits or _tilemap == null or _nodes.is_empty() or _graph_building():
		return
	var layers: Array[TileMapLayer] = _read_layers()
	var offsets: Array[Vector2i] = []
	for layer: TileMapLayer in layers:
		offsets.append(_layer_offset(layer))
	if not _watch_ready:
		_watch_ready = true
		_watch_seen.clear()
		_watch_cells = _painted_cells(layers)
		_watch_cursor = 0
		for cell in _watch_cells:
			_watch_seen[cell] = _tile_signature(cell, layers, offsets)
		return
	var changed: Rect2i = Rect2i()
	var any_change: bool = false
	var budget: int = 2000
	while budget > 0:
		if _watch_cursor >= _watch_cells.size():
			# The pass is over: tiles painted since are new cells, erased ones leave the picture.
			var now: Array[Vector2i] = _painted_cells(layers)
			var present: Dictionary = {}
			for cell in now:
				present[cell] = true
				if not _watch_seen.has(cell):
					_watch_seen[cell] = _tile_signature(cell, layers, offsets)
					changed = Rect2i(cell, Vector2i.ONE) if not any_change else changed.expand(cell)
					any_change = true
			for cell in _watch_seen.keys():
				if not present.has(cell):
					_watch_seen.erase(cell)
					changed = Rect2i(cell, Vector2i.ONE) if not any_change else changed.expand(cell)
					any_change = true
			_watch_cells = now
			_watch_cursor = 0
			break
		var cell: Vector2i = _watch_cells[_watch_cursor]
		_watch_cursor += 1
		budget -= 1
		var signature: Vector4i = _tile_signature(cell, layers, offsets)
		if not _watch_seen.has(cell) or _watch_seen[cell] != signature:
			_watch_seen[cell] = signature
			changed = Rect2i(cell, Vector2i.ONE) if not any_change else changed.expand(cell)
			any_change = true
	if any_change:
		# expand() leaves the far corner out of the box, so the box grows by one cell.
		changed.size += Vector2i.ONE
		_regenerate_cells(changed)

# @ace_hidden
## Whether a box (a tile-sized patch of ground) touches a hazard, grown by `margin` pixels. A
## hazard narrower than a tile is still found, which a test at the tile's centre alone would miss.
func _hazard_touches(hazard: NavHazard, box: Rect2, margin: float) -> bool:
	if hazard.kind == "tracked" and hazard.sweep and hazard.rect.size != Vector2.ZERO and hazard.rect.grow(margin).intersects(box):
		return true
	if hazard.kind == "circle" or hazard.kind == "tracked":
		var center: Vector2 = hazard.center
		if hazard.kind == "tracked":
			var followed: Variant = hazard.node
			if not is_instance_valid(followed) or not (followed is Node2D):
				return false
			center = (followed as Node2D).global_position
		var nearest: Vector2 = Vector2(clampf(center.x, box.position.x, box.end.x), clampf(center.y, box.position.y, box.end.y))
		return nearest.distance_to(center) < hazard.radius + margin
	return hazard.rect.grow(margin).intersects(box)

# @ace_hidden
## Hazard verdict for one link: 0 = clear, 1 = danger, 2 = deadly. Each end is judged as the whole
## tile-sized patch of ground it stands on (so a hazard narrower than a tile is never missed). A
## flown jump is judged by the body along its flight; any other leap by the middle of the straight
## line. Hazard Margin grows every hazard into a danger buffer.
func _segment_hazard(from_cell: Vector2i, to_cell: Vector2i, link: NavEdge = null) -> int:
	if _hazards.is_empty():
		return 0
	var verdict: int = 0
	var reach: Vector2 = _cell_size() * 0.5
	var from_world: Vector2 = _cell_world(from_cell)
	var to_world: Vector2 = _cell_world(to_cell)
	for sample in [from_world, to_world]:
		var box: Rect2 = Rect2(sample - reach, reach * 2.0)
		for hazard in _hazards:
			if hazard.group != "" and is_same(hazard.node, host):
				continue
			if _hazard_touches(hazard, box, 0.0):
				if hazard.deadly:
					return 2
				verdict = 1
			elif hazard_margin > 0.0 and _hazard_touches(hazard, box, hazard_margin):
				verdict = 1
	var step: Vector2i = to_cell - from_cell
	if absi(step.x) <= 1 and absi(step.y) <= 1:
		return verdict
	if link != null and (link.kind == "jump" or link.kind == "double_jump" or link.kind == "coyote_jump"):
		var arc: int = _arc_hazard(from_cell, step, link)
		if arc >= 0:
			return maxi(arc, verdict)
	var middle: Vector2 = (from_world + to_world) * 0.5
	for hazard in _hazards:
		if hazard.group != "" and is_same(hazard.node, host):
			continue
		if _hazard_hit(hazard, middle, 0.0):
			if hazard.deadly:
				return 2
			verdict = 1
		elif hazard_margin > 0.0 and _hazard_hit(hazard, middle, hazard_margin):
			verdict = 1
	return verdict

# @ace_hidden
## The hazard verdict of the body along a flown jump, or -1 when there is no flight to judge it by
## (a jump box set by hand).
func _arc_hazard(from_cell: Vector2i, step: Vector2i, link: NavEdge) -> int:
	if not _link_fly:
		return -1
	var style: int = maxi(LEAP_KINDS.find(link.kind), FLIGHT_JUMP)
	var run_up: int = link.run_up
	var hold: bool = link.hold_jump
	if _check_jumps:
		var own: Vector4i = _own_leap(from_cell, link.to)
		style = own.w
		run_up = own.x
		hold = own.y == 1
	var flight: Dictionary = _flight(step.x, step.y, run_up, hold or style != FLIGHT_JUMP, style)
	if not flight.has("trace"):
		return -1
	var trace: PackedVector2Array = flight["trace"]
	var half: Vector2 = flight["half"]
	var takeoff: Vector2 = _cell_world(from_cell)
	var bounds: Rect2 = flight["bounds"]
	bounds.position += takeoff
	var verdict: int = 0
	var ceiling_checked: bool = false
	for hazard in _hazards:
		if (hazard.group != "" and is_same(hazard.node, host)) or not _hazard_touches(hazard, bounds, hazard_margin):
			continue
		if not ceiling_checked:
			ceiling_checked = true
			# A ceiling cuts the jump short, somewhere between the arc and the straight line.
			if not _flight_clear(from_cell, flight) and not _only_meets_the_wall(from_cell, step.x, step.y, flight):
				trace = trace.duplicate()
				for part in range(1, 16):
					trace.append(trace[0].lerp((flight["trace"] as PackedVector2Array)[-1], part / 16.0))
		for point: Vector2 in trace:
			var body: Rect2 = Rect2(takeoff + point - half, half * 2.0)
			if _hazard_touches(hazard, body, 0.0):
				if hazard.deadly:
					return 2
				verdict = 1
			elif hazard_margin > 0.0 and _hazard_touches(hazard, body, hazard_margin):
				verdict = 1
	return verdict

# @ace_hidden
## Says, once, which of the members this behaviour drives are missing from the movement sibling it
## found. It probed only a jump() and a move_speed to accept it, so a driver of your own that lacks
## the rest would otherwise be ignored without a word.
func _check_movement_members(movement: Node) -> void:
	if _movement_members_checked:
		return
	_movement_members_checked = true
	var missing: PackedStringArray = PackedStringArray()
	for member: String in MOVEMENT_MEMBERS:
		if not (member in movement):
			missing.append(member)
	if not missing.is_empty():
		push_warning("[PlatformerPathfinding] The movement sibling %s has no %s - the paths and the driving that need %s will not work." % [
			movement.name, ", ".join(missing), "it" if missing.size() == 1 else "them"])

# @ace_hidden
## Jump reach in PIXELS (x = distance, y = height), derived from the movement pack's physics
## (the overrides win when set): height = v^2/2g, distance = speed * full air time, both with a
## 0.9 safety margin.
func _jump_reach_px() -> Vector2:
	var height_px: float = jump_height_override
	var distance_px: float = jump_distance_override
	var movement: Node = _find_movement()
	if movement != null:
		var rise: float = absf(float(movement.get("jump_velocity")))
		var fall_pull: float = maxf(float(movement.get("gravity")), 1.0)
		if height_px <= 0.0:
			height_px = rise * rise / (2.0 * fall_pull) * 0.9
		if distance_px <= 0.0:
			distance_px = _sibling_move_speed(movement) * (2.0 * rise / fall_pull) * 0.9
	# No sibling to derive from: size arcs from the fallback driver's own physics.
	var fallback_rise: float = absf(fallback_jump_velocity)
	if height_px <= 0.0:
		height_px = fallback_rise * fallback_rise / (2.0 * maxf(fallback_gravity, 1.0)) * 0.9
	if distance_px <= 0.0:
		distance_px = fallback_move_speed * (2.0 * fallback_rise / maxf(fallback_gravity, 1.0)) * 0.9
	return Vector2(distance_px, height_px)

# @ace_hidden
## The sibling's own run speed, not the slower one a patrol may have set for the walk.
func _sibling_move_speed(movement: Node) -> float:
	if _patrol_base_speed >= 0.0:
		return _patrol_base_speed
	return float(movement.get("move_speed"))

# @ace_hidden
## The run speed the drive moves at (the sibling's when present).
func _run_speed() -> float:
	var movement: Node = _find_movement()
	if movement != null and movement.get("move_speed") != null:
		return _sibling_move_speed(movement)
	return fallback_move_speed

# @ace_hidden
## The coyote window an AI jump can really use: this behavior's Coyote Time, capped by the
## sibling's own (its jump() refuses a late takeoff past that).
func _coyote_window() -> float:
	var movement: Node = _find_movement()
	if movement != null and movement.get("coyote_time") != null:
		return minf(coyote_time, float(movement.get("coyote_time")))
	return coyote_time

# @ace_hidden
## Whether jump links are judged by flying them: always, unless the jump box was set by hand.
func _jumps_are_flown() -> bool:
	return jump_height_override <= 0.0 and jump_distance_override <= 0.0

# @ace_hidden
## Seconds off a ledge at which a coyote jump leaps. A flown one takes most of the window, but with
## a long window not so late that it has fallen more than half the height a jump climbs.
func _coyote_leap_after() -> float:
	if not _jumps_are_flown():
		return _coyote_window() * 0.5
	var movement: Node = _find_movement()
	var jump: float = absf(fallback_jump_velocity)
	if movement != null and movement.get("jump_velocity") != null:
		jump = absf(float(movement.get("jump_velocity")))
	return minf(_coyote_window() * COYOTE_LEAP, jump / (maxf(_drive_gravity(), 1.0) * sqrt(2.0)))

# @ace_hidden
## True when the sibling can double jump and Double Jump Links is on.
func _double_jump_ready() -> bool:
	if not double_jump_links:
		return false
	var movement: Node = _find_movement()
	return movement != null and movement.get("max_jumps") != null and int(movement.get("max_jumps")) >= 2

# @ace_hidden
## The gravity the drive should reason with (the sibling's when present).
func _drive_gravity() -> float:
	var movement: Node = _find_movement()
	if movement != null and movement.get("gravity") != null:
		return maxf(float(movement.get("gravity")), 1.0)
	return maxf(fallback_gravity, 1.0)

# @ace_hidden
## The upward speed still needed to climb to `target` from here (plus a half-tile margin) -
## variable jump releases the button once remaining velocity drops to this, so each hop
## rises just as far as its arc requires.
func _release_velocity_for(target: Vector2) -> float:
	var rise: float = maxf(host.global_position.y - target.y, 0.0) + 20.0
	return sqrt(2.0 * _drive_gravity() * rise)

# @ace_hidden
## The next portal id: one counter per shared map, so two agents on a map tag never hand out the same id.
func _take_portal_id() -> int:
	var shared: NavSharedMap = _use_shared_map()
	if shared != null:
		shared.next_portal_id += 1
		return shared.next_portal_id - 1
	_next_portal_id += 1
	return _next_portal_id - 1

# @ace_hidden
## The next hazard id, counted the same way.
func _take_hazard_id() -> int:
	var shared: NavSharedMap = _use_shared_map()
	if shared != null:
		shared.next_hazard_id += 1
		return shared.next_hazard_id - 1
	_next_hazard_id += 1
	return _next_hazard_id - 1

# @ace_hidden
## Whether two spots are the same end of a portal or stop: the same cell, or within a pixel while
## there is no grid.
func _same_spot(one: Vector2, other: Vector2) -> bool:
	if _has_grid():
		return _world_to_cell(one) == _world_to_cell(other)
	return one.distance_to(other) < 1.0

# @ace_hidden
## The id of a registered portal that already does exactly this, or -1. Every agent of a level may
## run the same Add row; one portal is kept. Ends that follow nodes are compared by the nodes.
func _same_portal(from: Vector2, to: Vector2, both: bool, portal_kind: String, cost: float, speed: float, tag: String, nodes: Array) -> int:
	for portal in _portals:
		if portal.both != both or portal.type != portal_kind or portal.tag != tag or not is_equal_approx(portal.cost, cost):
			continue
		if portal_kind == "gradual" and not is_equal_approx(portal.speed, speed):
			continue
		if not nodes.is_empty():
			if portal.from_follows and portal.to_follows and portal.from_node == nodes[0] and portal.to_node == nodes[1]:
				return portal.id
		elif not portal.from_follows and not portal.to_follows:
			if (_same_spot(portal.from, from) and _same_spot(portal.to, to)) or (both and _same_spot(portal.from, to) and _same_spot(portal.to, from)):
				return portal.id
	return -1

# @ace_hidden
## Registers a portal unless one like it is there; either way Last Portal Id names it.
func _add_portal_once(from: Vector2, to: Vector2, both: bool, portal_kind: String, cost: float, speed: float, tag: String) -> void:
	_use_shared_map()
	var existing: int = _same_portal(from, to, both, portal_kind, cost, speed, tag, [])
	if existing >= 0:
		_last_portal_id = existing
		_claim_entry(_portal_by_id(existing))
		return
	_add_portal_record(from, to, both, portal_kind, cost, speed, tag)

# @ace_hidden
## Registers a portal and links it into the built graph; returns its id.
func _add_portal_record(from: Vector2, to: Vector2, both: bool, portal_kind: String, cost: float, speed: float, tag: String) -> int:
	var portal: NavPortal = NavPortal.new()
	portal.id = _take_portal_id()
	portal.from = from
	portal.to = to
	portal.both = both
	portal.type = portal_kind
	portal.cost = cost
	portal.speed = speed
	portal.tag = tag
	_claim_entry(portal)
	_portals.append(portal)
	_last_portal_id = portal.id
	if not _nodes.is_empty():
		_apply_portal(portal)
		_refresh_graph_overlay()
	return _last_portal_id

# @ace_hidden
## Injects one portal into the built graph as a link between the standable nodes nearest its
## endpoints: "portal" (instant, base cost 2) or "portal_gradual" (cost from its travel time
## measured in walking cells). The portal's Cost scales either.
func _apply_portal(portal: NavPortal) -> void:
	_map_revision += 1
	# A graph still being built gets its portals when it is done (Finish Build applies every one).
	if _graph_building():
		return
	portal.linked_from = portal.from
	portal.linked_to = portal.to
	var from_node: Vector2i = _nearest_node(portal.from, 2)
	var to_node: Vector2i = _nearest_node(portal.to, 2)
	if from_node == Vector2i.MAX or to_node == Vector2i.MAX:
		if not portal.warned:
			portal.warned = true
			var entrance: bool = from_node == Vector2i.MAX
			push_warning("[PlatformerPathfinding] Portal %d does not link: there is no standing cell within 2 cells of its %s at %s. It links once there is ground." % [portal.id, "entrance" if entrance else "exit", str(portal.from if entrance else portal.to)])
		return
	var scale: float = maxf(portal.cost, 0.01)
	var kind: String = "portal"
	var cost: float = 2.0 * scale
	if portal.type == "gradual":
		kind = "portal_gradual"
		var seconds: float = portal.from.distance_to(portal.to) / maxf(portal.speed, 1.0)
		cost = maxf(seconds * _run_speed() / _tile_wide(), 0.5) * scale
	_add_edge(from_node, to_node, kind, cost).portal_id = portal.id
	if portal.both:
		_add_edge(to_node, from_node, kind, cost).portal_id = portal.id

# @ace_hidden
## Removes every link a portal put into the graph.
func _unlink_portal(portal_id: int) -> void:
	_map_revision += 1
	for cell in _edges:
		var kept: Array[NavEdge] = []
		for edge: NavEdge in (_edges[cell] as Array):
			if edge.portal_id != portal_id:
				kept.append(edge)
		_edges[cell] = kept

# @ace_hidden
## Re-links one portal after its position, cost or speed changed.
func _relink_portal(portal: NavPortal) -> void:
	_unlink_portal(portal.id)
	if not _nodes.is_empty():
		_apply_portal(portal)
	_refresh_graph_overlay()

# @ace_hidden
## Whether a tag matches a portal's comma-separated tags (an empty tag matches every portal).
func _portal_has_tag(portal: NavPortal, tag: String) -> bool:
	if tag == "":
		return true
	for token in portal.tag.split(","):
		if token.strip_edges() == tag:
			return true
	return false

# @ace_hidden
## Adds a stop to an elevator group: a two-way gradual portal to every stop already in it.
func _add_elevator_stop(group: String, at: Vector2, node: Node2D, speed: float, tag: String) -> void:
	_use_shared_map()
	var stops: Array = _elevator_stops.get(group, [])
	for other: NavStop in stops:
		if other.node == node and (node != null or _same_spot(other.at, at)):
			_claim_entry(other)
			for portal_id: int in other.portal_ids:
				var kept: NavPortal = _portal_by_id(portal_id)
				if kept != null:
					_claim_entry(kept)
			return
	var stop: NavStop = NavStop.new()
	_claim_entry(stop)
	stop.at = at
	stop.node = node
	for other: NavStop in stops:
		var portal_id: int = _add_portal_record(other.at, at, true, "gradual", 1.0, speed, tag)
		var portal: NavPortal = _portal_by_id(portal_id)
		portal.from_node = other.node
		portal.from_follows = other.node != null
		portal.to_node = node
		portal.to_follows = node != null
		other.portal_ids.append(portal_id)
		stop.portal_ids.append(portal_id)
	stops.append(stop)
	_elevator_stops[group] = stops
	if node != null:
		set_physics_process(true)

# @ace_hidden
## True when any portal has an end that follows a node (the agent keeps ticking to follow it).
func _has_followed_portals() -> bool:
	for portal in _portals:
		if portal.from_follows or portal.to_follows:
			return true
	return false

# @ace_hidden
## Moves the ends of portals whose nodes moved, re-links the ones that crossed into another
## node's reach, and removes the portals whose node was freed.
func _follow_portal_nodes() -> void:
	var relink_gap: float = _tile_px() * 0.5
	for index in range(_portals.size() - 1, -1, -1):
		var portal: NavPortal = _portals[index]
		if not portal.from_follows and not portal.to_follows:
			continue
		if (portal.from_follows and not is_instance_valid(portal.from_node)) or (portal.to_follows and not is_instance_valid(portal.to_node)):
			remove_portal(portal.id)
			continue
		if portal.from_follows:
			portal.from = _world_transform_of(portal.from_node).origin
		if portal.to_follows:
			portal.to = _world_transform_of(portal.to_node).origin
		if portal.from.distance_to(portal.linked_from) > relink_gap or portal.to.distance_to(portal.linked_to) > relink_gap:
			_relink_portal(portal)

# @ace_hidden
## Links a moving platform into the graph: every cell a body can board from while the deck is at one
## end gets a "platform" link to every such cell at the other end.
func _apply_moving_platform(ride: NavRide) -> void:
	_map_revision += 1
	if _graph_building() or not is_instance_valid(ride.node):
		return
	_unlink_ride(ride.id)
	ride.cells_a = _boarding_cells(_deck_at(ride, ride.a))
	ride.cells_b = _boarding_cells(_deck_at(ride, ride.b))
	if ride.cells_a.is_empty() or ride.cells_b.is_empty():
		if not ride.warned_ends:
			ride.warned_ends = true
			push_warning("[PlatformerPathfinding] Moving platform '%s' has no ledge to board from at %s of its travel, so no route crosses it. A ledge has to be level with the deck (within half a tile) and at most half a tile from its edge." % [str(ride.node.name), "one end" if not ride.cells_a.is_empty() or not ride.cells_b.is_empty() else "either end"])
		return
	var span: float = ride.a.distance_to(ride.b) / _tile_wide()
	for from_cell: Vector2i in ride.cells_a:
		for to_cell: Vector2i in ride.cells_b:
			if from_cell != to_cell:
				_add_edge(from_cell, to_cell, "platform", span * 1.3).ride_id = ride.id
				_add_edge(to_cell, from_cell, "platform", span * 1.3).ride_id = ride.id

# @ace_hidden
## Removes every link a moving platform put into the graph.
func _unlink_ride(ride_id: int) -> void:
	for cell in _edges:
		var links: Array = _edges[cell]
		for index in range(links.size() - 1, -1, -1):
			if (links[index] as NavEdge).ride_id == ride_id:
				links.remove_at(index)

# @ace_hidden
## Reads the deck's box off the platform node.
func _measure_deck(ride: NavRide) -> void:
	# The node's own shapes; or, when it only carries a body, that body's.
	var holders: Array[Node] = [ride.node]
	if not ride.node.get_children().any(func(child: Node) -> bool: return child is CollisionShape2D or child is CollisionPolygon2D):
		holders.assign(ride.node.get_children().filter(func(child: Node) -> bool: return child is PhysicsBody2D))
	var box: Rect2 = _direct_box(holders)
	if box.size == Vector2.ZERO:
		ride.offset = Vector2(-48.0, -8.0)
		ride.size = Vector2(96.0, 16.0)
		return
	ride.offset = box.position - _world_transform_of(ride.node).origin
	ride.size = box.size

# @ace_hidden
## Forgets platforms whose node has been freed: their links go, and whoever was routed over one plans again.
func _prune_rides() -> void:
	for index in range(_moving_platforms.size() - 1, -1, -1):
		var ride: NavRide = _moving_platforms[index]
		if not is_instance_valid(ride.node) or ride.node.is_queued_for_deletion():
			_drop_ride(index)

# @ace_hidden
## Takes one registered platform out of the map and re-plans the routes that used it.
func _drop_ride(index: int) -> void:
	var ride_id: int = _moving_platforms[index].id
	_moving_platforms.remove_at(index)
	_unlink_ride(ride_id)
	_map_revision += 1
	_refresh_graph_overlay()
	var agents: Array[PlatformerPathfinding] = _other_agents()
	agents.append(self)
	for agent in agents:
		for step in range(agent._path_index, agent._path.size()):
			if agent._path[step].ride_id == ride_id:
				agent._pending_goal = agent._path_goal
				agent._pending_goal_mode = agent._goal_mode
				agent._path_pending = true
				agent._finish_step_for_replan()
				break

# @ace_hidden
## Lets go of a route that lost its platform; the pending request plans the next one.
func _finish_step_for_replan() -> void:
	_path = []
	_path_index = 0
	_move_axis = 0.0
	_ride_jump = false
	var movement: Node = _find_movement()
	if movement != null:
		movement.set("ai_move_axis", 0.0)

# @ace_hidden
## One physics tick of watching a deck: how long it has stood, how long a stop lasts and how long a
## whole cycle takes.
func _watch_deck(ride: NavRide, delta: float) -> void:
	var frame: int = Engine.get_physics_frames()
	if ride.seen_frame == frame:
		return
	var at: Vector2 = _world_transform_of(ride.node).origin
	var first: bool = ride.seen_frame < 0
	# A gap in the watching leaves nothing to be said about the stop under way.
	if first or frame - ride.seen_frame > 1:
		ride.seen_frame = frame
		ride.seen_at = at
		ride.still = 0.0
		ride.moved = false
		ride.arrivals.clear()
		return
	ride.seen_frame = frame
	ride.watched += delta
	if at.distance_to(ride.seen_at) < 0.25:
		ride.still += delta
		if ride.moved and ride.still >= delta * 1.5 and (ride.arrivals.is_empty() or ride.watched - ride.arrivals.back().z > ride.still + delta):
			var began: float = ride.watched - ride.still
			for index in range(ride.arrivals.size() - 1, -1, -1):
				if Vector2(ride.arrivals[index].x, ride.arrivals[index].y).distance_to(at) < 8.0:
					ride.cycle = began - ride.arrivals[index].z
					break
			ride.arrivals.append(Vector3(at.x, at.y, began))
			if ride.arrivals.size() > 4:
				ride.arrivals.remove_at(0)
	else:
		if ride.moved and ride.still >= delta * 1.5:
			if ride.seen_at.distance_to(ride.a) <= ride.seen_at.distance_to(ride.b):
				ride.dwell = ride.still
			else:
				ride.dwell_b = ride.still
		ride.still = 0.0
		ride.moved = true
	ride.seen_at = at

# @ace_hidden
## Whether the host stands on a deck.
func _on_deck(deck: Rect2) -> bool:
	if host == null or not host.is_on_floor():
		return false
	var feet: float = host.global_position.y + _foot_drop()
	return host.global_position.x >= deck.position.x and host.global_position.x <= deck.end.x and absf(feet - deck.position.y) <= 6.0

# @ace_hidden
## How far below the host's origin its feet are.
func _foot_drop() -> float:
	var box: Rect2 = _body_box()
	return box.end.y - host.global_position.y if box.size != Vector2.ZERO else _tile_px() * 0.45

# @ace_hidden
## Whether a deck is where a body can step between it and a ledge cell: at that end's height within a
## quarter tile, and its near edge within half a tile of the ledge.
func _deck_meets(deck: Rect2, parked: Rect2, cell: Vector2i) -> bool:
	var half: float = _tile_wide() * 0.5
	if absf(deck.position.y - parked.position.y) > _tile_px() * 0.25:
		return false
	var centre: float = _cell_world(cell).x
	if centre < parked.position.x:
		return deck.position.x - (centre + half) <= half + 0.5 and deck.end.x > centre + half
	if centre > parked.end.x:
		return (centre - half) - deck.end.x <= half + 0.5 and deck.position.x < centre - half
	return centre >= deck.position.x and centre <= deck.end.x

# @ace_hidden
## Whether a body standing in a cell is anywhere a deck passes on its way.
func _in_sweep(ride: NavRide, cell: Vector2i) -> bool:
	var half: Vector2 = _body_half_extents()
	var floor_y: float = _cell_world(cell).y + _tile_px() * 0.5
	var body: Rect2 = Rect2(_cell_world(cell).x - half.x, floor_y - half.y * 2.0, half.x * 2.0, half.y * 2.0).grow(-1.0)
	var from: Vector2 = _deck_at(ride, ride.a).position
	var to: Vector2 = _deck_at(ride, ride.b).position
	var steps: int = maxi(int(ceil(from.distance_to(to) / 8.0)), 1)
	for step in range(steps + 1):
		if body.intersects(Rect2(from.lerp(to, float(step) / float(steps)), ride.size)):
			return true
	return false

# @ace_hidden
## Steering toward a spot, easing off over the last 24 px.
func _axis_to(x: float) -> float:
	var gap: float = x - host.global_position.x
	return clampf(gap / 24.0, -1.0, 1.0) if absf(gap) > 3.0 else 0.0

# @ace_hidden
## Where a rider stands on a deck: the middle, or the nearest spot to it that no other rider has.
func _ride_spot(deck: Rect2) -> float:
	var width: float = _body_half_extents().x * 2.0 + 2.0
	var middle: float = deck.get_center().x
	var taken: Array[float] = []
	for agent in _other_agents():
		if agent._wait_ride == _wait_ride and agent._boarded and agent.get_instance_id() < get_instance_id():
			taken.append(agent.host.global_position.x)
	for step: float in [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0]:
		var spot: float = middle + step * width
		if spot - width * 0.5 < deck.position.x or spot + width * 0.5 > deck.end.x:
			continue
		if not taken.any(func(x: float) -> bool: return absf(x - spot) < width):
			return spot
	return middle

# @ace_hidden
## Starts or keeps the books for the platform of the step ahead.
func _watch_ride(ride: NavRide, delta: float) -> void:
	if _wait_ride != ride.id:
		_wait_ride = ride.id
		_wait_clock = 0.0
		_boarded = false
		_wait_reported = false
		_stepping_off = false
		_missed_exits = 0
	_watch_deck(ride, delta)
	# The wait and the ride are not being stuck.
	_stuck_clock = 0.0
	_best_waypoint_distance = INF

# @ace_hidden
## Gives up on a platform after a long wait: says so once, and takes another way when there is one.
## Returns true when the route was planned again.
func _count_wait(ride: NavRide, delta: float) -> bool:
	_wait_clock += delta
	var limit: float = maxf(15.0, ride.cycle * 3.0)
	if _wait_clock < limit:
		return false
	_wait_clock = 0.0
	return _report_ride(ride, limit)

# @ace_hidden
## Says On Waypoint Stuck for a platform that does not get the host across (once for a long wait) and
## takes another way when there is one, leaving this platform out for `limit` seconds. Returns true
## when the route was planned again.
func _report_ride(ride: NavRide, limit: float) -> bool:
	var first: bool = not _wait_reported
	_wait_reported = true
	_avoided_rides[ride.id] = _nav_clock + limit
	var serial: int = _route_serial
	if first:
		waypoint_stuck.emit()
		# The handler may have asked for something else.
		if serial != _route_serial or _path.is_empty():
			return true
	if not _riding_moving_platform() and not _astar(_standing_node(), _path_goal_cell, false).is_empty():
		_route(_path_goal.x, _path_goal.y, _goal_mode)
		repathed.emit()
		return true
	# No other way: keep waiting for this one.
	_avoided_rides.erase(ride.id)
	return false

# @ace_hidden
## Counts a stop at the far ledge that ended with the host still on the deck. The second one in a row
## is trouble: the stop is too short to get off in. Returns true when the route was planned again.
func _count_missed_exit(ride: NavRide, dwell: float) -> bool:
	_missed_exits += 1
	if _missed_exits < 2:
		return false
	_missed_exits = 0
	if not ride.warned_exit:
		ride.warned_exit = true
		push_warning("[PlatformerPathfinding] Moving platform '%s' leaves the far ledge before an agent is off it (it stops for %.1f s there), so the agent rides on. Let it pause longer at that end." % [str(ride.node.name), maxf(dwell, 0.0)])
	_wait_reported = false
	if _gives_up():
		return true
	return _report_ride(ride, maxf(15.0, ride.cycle * 3.0))

# @ace_hidden
## Steering for a platform step: wait on the ledge, walk on when the deck is there and will stay long
## enough, stand in its middle while it travels, and walk off at the far ledge. Returns true when the
## route was planned again and this step is over.
func _step_ride(waypoint: NavWaypoint, delta: float) -> bool:
	_ride_jump = false
	var ride: NavRide = _ride_by_id(waypoint.ride_id)
	if ride == null or _path_index <= 0:
		_prune_rides()
		_route(_path_goal.x, _path_goal.y, _goal_mode)
		return true
	_watch_ride(ride, delta)
	var source: Vector2i = _path[_path_index - 1].cell
	var deck: Rect2 = _deck_now(ride)
	var parked_a: Rect2 = _deck_at(ride, ride.a)
	var parked_b: Rect2 = _deck_at(ride, ride.b)
	var to_b: bool = ride.cells_b.has(waypoint.cell)
	var from_parked: Rect2 = parked_a if to_b else parked_b
	var to_parked: Rect2 = parked_b if to_b else parked_a
	var tile: float = _tile_px()
	var feet: float = host.global_position.y + _foot_drop()
	var on_floor: bool = host.is_on_floor()
	var arrived: bool = _deck_meets(deck, to_parked, waypoint.cell)
	var on_deck: bool = _on_deck(deck)
	if on_deck and not _boarded:
		_boarded = true
		_wait_clock = 0.0
	var moving: bool = ride.still <= 0.0
	if not (on_deck and moving) and _count_wait(ride, delta):
		return true
	var target_floor: float = _cell_world(waypoint.cell).y + tile * 0.5
	if on_deck:
		if arrived:
			_stepping_off = true
			_move_axis = _axis_to(waypoint.world.x)
			_hop_up(deck, target_floor, feet, waypoint.world.x)
			return false
		if _stepping_off:
			_stepping_off = false
			if _count_missed_exit(ride, ride.dwell_b if to_b else ride.dwell):
				return true
		_move_axis = _axis_to(_ride_spot(deck))
		return false
	# Already off on the far ledge: the ordinary walk finishes the step.
	if _boarded and on_floor and absf(feet - target_floor) <= 6.0 and absf(host.global_position.x - waypoint.world.x) <= _tile_wide():
		_move_axis = _axis_to(waypoint.world.x)
		return false
	if not on_floor:
		# In the air between the deck and the far ledge the ledge stays the aim, also when the deck has left.
		_move_axis = _axis_to(waypoint.world.x if _stepping_off or (_boarded and arrived) else deck.get_center().x)
		# It left from under the host just short of the ledge: a jump in the coyote window still gets there.
		_ride_jump = _stepping_off and not arrived and absf(waypoint.world.x - host.global_position.x) > _tile_wide() * 0.5
		return false
	# Still on the deck's edge with its middle past it: on it goes, though the deck is leaving.
	if _stepping_off and absf(feet - deck.position.y) <= 6.0 and absf(host.global_position.x - deck.get_center().x) <= deck.size.x * 0.5 + _body_half_extents().x:
		_move_axis = _axis_to(waypoint.world.x)
		return false
	_stepping_off = false
	if _boarded and arrived:
		_move_axis = _axis_to(waypoint.world.x)
		return false
	if _can_board(ride, deck, from_parked, source):
		_move_axis = _axis_to(deck.get_center().x)
		_hop_up(deck, deck.position.y, feet, deck.get_center().x)
		return false
	_move_axis = _axis_to(_cell_world(_wait_cell(ride, source)).x)
	return false

# @ace_hidden
## A hop for a step up between a deck and a ledge, pressed just short of the edge.
func _hop_up(deck: Rect2, top: float, feet: float, toward: float) -> void:
	if top > feet - 4.0 or not host.is_on_floor():
		return
	var reach: float = _body_half_extents().x + 12.0
	var x: float = host.global_position.x
	var edge: float = deck.position.x if toward > x else deck.end.x
	if absf(x - edge) <= reach or (x > deck.position.x and x < deck.end.x):
		_ride_jump = true

# @ace_hidden
## Whether to walk on now: the deck is beside the ledge and standing, and by what has been seen of its
## stops there is time to reach its middle before it leaves.
func _can_board(ride: NavRide, deck: Rect2, parked: Rect2, source: Vector2i) -> bool:
	if not _deck_meets(deck, parked, source):
		return false
	# Aboard once the host's middle is over the deck; it walks on to the deck's middle while riding.
	var aboard: float = clampf(host.global_position.x, deck.position.x + minf(6.0, deck.size.x * 0.5), deck.end.x - minf(6.0, deck.size.x * 0.5))
	var need: float = absf(aboard - host.global_position.x) / maxf(_run_speed(), 1.0) + 0.15
	var standing: bool = ride.still > 0.0
	var dwell: float = ride.dwell if parked.position.distance_to(_deck_at(ride, ride.a).position) < 1.0 else ride.dwell_b
	var short_stop: float = -1.0
	if dwell >= 0.0 and dwell < need:
		short_stop = dwell
	elif not standing and ride.moved and dwell < 0.0 and ride.watched > 8.0 and ride.arrivals.is_empty():
		short_stop = 0.0
	if short_stop >= 0.0 and not ride.warned_time:
		ride.warned_time = true
		push_warning("[PlatformerPathfinding] Moving platform '%s' stops for %.1f s and boarding it takes %.1f s, so agents keep waiting. Let it pause longer at each end." % [str(ride.node.name), short_stop, need])
	if not standing:
		return false
	# A stop seen from its start says how much of it is left.
	if dwell >= 0.0 and ride.moved:
		return need <= dwell - ride.still + 0.05
	return true

# @ace_hidden
## Steering while a platform step is still ahead: a boarding cell the deck passes through is not walked
## into until the deck is there.
func _platform_approach_axis(index: int, default_axis: float, delta: float) -> float:
	var ride: NavRide = _ride_by_id(_path[index].ride_id)
	if ride == null or index <= 0:
		return default_axis
	_watch_deck(ride, delta)
	var source: Vector2i = _path[index - 1].cell
	var wait: Vector2i = _wait_cell(ride, source)
	if wait == source:
		return default_axis
	var parked: Rect2 = _deck_at(ride, ride.a) if ride.cells_a.has(source) else _deck_at(ride, ride.b)
	if _on_deck(_deck_now(ride)) or _can_board(ride, _deck_now(ride), parked, source):
		return default_axis
	# Only the last stretch, into the deck's way, is held back.
	var hold: float = _cell_world(wait).x
	var into: float = signf(_cell_world(source).x - hold)
	if (host.global_position.x - hold) * into < -3.0:
		return default_axis
	_watch_ride(ride, delta)
	_count_wait(ride, delta)
	return _axis_to(hold)

# @ace_hidden
## True while standing on a registered platform that is BETWEEN its endpoints - the
## window where a fresh route would mis-start from a ground node and steer the rider
## off the shaft in mid-air.
func _riding_moving_platform() -> bool:
	if host == null or not host.is_on_floor():
		return false
	for ride in _moving_platforms:
		if not is_instance_valid(ride.node):
			continue
		var deck: Rect2 = _deck_now(ride)
		if not _on_deck(deck):
			continue
		if deck.position.distance_to(_deck_at(ride, ride.a).position) > 12.0 and deck.position.distance_to(_deck_at(ride, ride.b).position) > 12.0:
			return true
	return false

# @ace_hidden
## Whether the host is in the air on a jump, drop or fall of the route it is walking.
func _in_leap() -> bool:
	if host == null or _path.is_empty() or _teleport_grace:
		return false
	if not (_awaiting_landing or _jumped_this_segment or _dropped_this_segment):
		return false
	# The tick a jump is pressed the floor flag still says "on the floor"; the rising speed does not.
	return not host.is_on_floor() or (_jumped_this_segment and host.velocity.y < 0.0)

# @ace_hidden
## Steers a jump that needs a running start and says whether the jump is due this tick. The host
## backs up along the runway behind the takeoff until it has the room the graph counted on, then
## runs at the takeoff at full push and leaps as it crosses it. A wall or a ledge behind it, or a
## run that takes too long, ends the backing up (or the run) and the jump goes ahead from there.
func _steer_run_up(waypoint: NavWaypoint, delta: float) -> bool:
	_run_jump_due = false
	var takeoff: Vector2 = _path[_path_index - 1].world
	var heading: float = signf(waypoint.world.x - takeoff.x)
	if heading == 0.0:
		return true
	# The run is held to the stuck watchdog's patience like a platform wait.
	_stuck_clock = 0.0
	_best_waypoint_distance = INF
	_run_clock += delta
	var room: float = float(waypoint.run_up) * _tile_wide()
	var behind: float = (takeoff.x - host.global_position.x) * heading
	if behind > room + _tile_wide() * 2.0 or behind < -_tile_wide() * 2.0:
		# Nowhere near the runway: get to the takeoff first, the plain way.
		_move_axis = clampf(behind * heading / 24.0, -1.0, 1.0)
		_run_phase = 0
		_run_clock = 0.0
		return false
	if _run_phase == 0:
		if behind >= room - 4.0 or _run_clock >= RUN_UP_TIME_LIMIT * 0.5 or (host.is_on_wall() and behind > 0.0):
			_run_phase = 1
		else:
			_move_axis = -heading
			return false
	# Running at the takeoff.
	_move_axis = heading
	if behind <= 2.0 or _run_clock >= RUN_UP_TIME_LIMIT:
		_run_jump_due = true
		return true
	return false

# @ace_hidden
func _may_arrive(action: String) -> bool:
	# Whether being close to the waypoint counts yet. A body still in the air over a landing has not
	# made it: it would turn for the next leg and miss the floor.
	if not auto_control or host.motion_mode == CharacterBody2D.MOTION_MODE_FLOATING:
		return true
	# The floor flag still says "on the floor" in the tick of the drop itself, so the drop has to have
	# been seen in the air.
	if action == "fall_through" and not (_dropped_this_segment and _awaiting_landing):
		return false
	if host.is_on_floor():
		return action != "platform" or _off_the_deck(_path[_path_index])
	if _path_index >= _path.size() - 1:
		return false
	if action == "platform" or action == "jump" or action == "double_jump" or action == "coyote_jump" or action == "fall_through":
		return false
	# Passing over a walk, platform or portal point in the air is fine: nothing there needs a landing.
	var next_action: String = _path[_path_index + 1].action
	return next_action == "walk" or next_action == "platform" or next_action.begins_with("portal")

# @ace_hidden
## Whether the host has left the deck for the ledge a platform step ends on (a ledge under the deck
## itself counts once the deck is no longer travelling).
func _off_the_deck(waypoint: NavWaypoint) -> bool:
	var ride: NavRide = _ride_by_id(waypoint.ride_id)
	if ride == null:
		return true
	if _riding_moving_platform():
		return false
	var deck: Rect2 = _deck_now(ride)
	return not _on_deck(deck) or (waypoint.world.x >= deck.position.x and waypoint.world.x <= deck.end.x)

# @ace_hidden
## True when the ground under a cell is a slope climbing the way the body is heading (-1 left, 1 right):
## a slope is walked up, never hopped.
func _slope_ahead(cell: Vector2i, heading: int) -> bool:
	var ground: String = str(_states.get(cell + Vector2i(0, 1), ""))
	if heading > 0:
		return ground == "slope_left" or ground == TILE_JUMP_THRU_SLOPE_LEFT
	if heading < 0:
		return ground == "slope_right" or ground == TILE_JUMP_THRU_SLOPE_RIGHT
	return false

# @ace_hidden
## The largest one-way margin of whatever is under the host's feet (0 when nothing can be read).
func _one_way_margin_below() -> float:
	var box: Rect2 = _body_box()
	if box.size == Vector2.ZERO or not host.is_inside_tree():
		return 0.0
	var query: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	query.collision_mask = host.collision_mask
	query.exclude = [host.get_rid()]
	var space: PhysicsDirectSpaceState2D = host.get_world_2d().direct_space_state
	var margin: float = 0.0
	for point: Vector2 in _feet_points(box):
		query.position = point
		for hit: Dictionary in space.intersect_point(query):
			var under: Object = hit.get("collider")
			if under is TileMapLayer:
				var layer: TileMapLayer = under
				var data: TileData = layer.get_cell_tile_data(layer.local_to_map(layer.to_local(point)))
				if data != null:
					for physics_layer in range(layer.tile_set.get_physics_layers_count()):
						for index in range(data.get_collision_polygons_count(physics_layer)):
							margin = maxf(margin, data.get_collision_polygon_one_way_margin(physics_layer, index))
			elif under is CollisionObject2D:
				var body: CollisionObject2D = under
				margin = maxf(margin, body.get_shape_owner_one_way_collision_margin(body.shape_find_owner(int(hit.get("shape", 0)))))
	return margin

# @ace_hidden
## Where the host is put by a portal: the exit as given, except when that is within half a body height
## of the top of a jump-through floor, which would leave it half way through and falling. Then its feet
## go on that top.
func _portal_landing(exit_point: Vector2) -> Vector2:
	var box: Rect2 = _body_box()
	if box.size == Vector2.ZERO:
		return exit_point
	var half_body: float = box.size.y * 0.5
	for offset: float in [0.0, half_body, -half_body]:
		var cell: Vector2i = _world_to_cell(exit_point + Vector2(0.0, offset))
		if str(_states.get(cell, "")) != "jump_thru" or not _nodes.has(cell + Vector2i(0, -1)):
			continue
		var top: float = _cell_world(cell).y - _tile_px() * 0.5
		if absf(exit_point.y - top) <= half_body:
			return Vector2(exit_point.x, top - (box.end.y - host.global_position.y))
	return exit_point

# @ace_hidden
## The one quiet re-plan a missed jump, drop or fall gets. False when this leg has been missed before and
## not made since: it is then the stuck watchdog's to report.
func _replan_missed_leg() -> bool:
	var leg: Vector4i = _current_leg()
	if _missed_legs.has(leg):
		return false
	_missed_legs[leg] = true
	if _gives_up():
		return true
	_route(_path_goal.x, _path_goal.y, _goal_mode)
	repathed.emit()
	return true

# @ace_hidden
func _advance_waypoint() -> void:
	_missed_legs.erase(_current_leg())
	_jumped_this_segment = false
	_jump_released = false
	_second_jump_done = false
	_dropped_this_segment = false
	_awaiting_landing = false
	_run_phase = 0
	_run_clock = 0.0
	_run_jump_due = false
	_crusher_wait_clock = 0.0
	_best_waypoint_distance = INF
	_stuck_clock = 0.0
	_path_index += 1
	waypoint_reached.emit()
	if _path_index >= _path.size():
		var side: NavSideRequest = _side_request
		_finish_path()
		path_complete.emit()
		if side != null:
			_side_request = null
			_check_side_reached(side)
		if _patrolling and not _patrol_dwelling and _path.is_empty():
			_on_patrol_end()

# @ace_hidden
## Clears the active route and hands the movement sibling back (ai_controlled off) - what Stop
## Pathfinding and an arrival both do.
func _finish_path() -> void:
	_path = []
	_path_index = 0
	_move_axis = 0.0
	_jumped_this_segment = false
	_second_jump_done = false
	_dropped_this_segment = false
	_run_phase = 0
	_run_clock = 0.0
	_run_jump_due = false
	_crusher_wait_clock = 0.0
	_path_pending = false
	_stuck_clock = 0.0
	_best_waypoint_distance = INF
	_missed_legs.clear()
	var movement: Node = _find_movement()
	if movement != null:
		movement.set("ai_move_axis", 0.0)
		movement.set("ai_controlled", false)
	if _debug_line != null and is_instance_valid(_debug_line):
		_debug_line.clear_points()

# @ace_hidden
## Ends a follow: Stop Pathfinding, another kind of route, or the followed node being freed.
func _stop_following() -> void:
	_following = false
	_follow_target = null
	_follow_failed = false

# @ace_hidden
## The follow's share of a physics tick: the node freed ends the follow, and the route under way runs on
## to its last spot (dropping it could leave a body in the middle of a jump with nothing steering it);
## otherwise, once per Repath Interval, a new route when the node has moved from the spot last searched, or when the last search found
## nothing and the map has changed since.
func _step_follow() -> void:
	if not _following:
		return
	if not is_instance_valid(_follow_target):
		_stop_following()
		_ride_held = false
		return
	if _repath_clock < repath_interval:
		return
	_repath_clock = 0.0
	var followed: Vector2 = (_follow_target as Node2D).global_position
	if followed.distance_to(_follow_asked) > repath_threshold or (_follow_failed and _follow_revision != _map_revision):
		_route(followed.x, followed.y, _goal_mode)
		if not _follow_failed and not _ride_held:
			repathed.emit()

# @ace_hidden
## A node as a path from the scene root (a full path for one outside the scene, "" for none).
func _saved_path(node: Variant) -> String:
	if not is_instance_valid(node):
		return ""
	var top: Node = _scene_top()
	if node == top or top.is_ancestor_of(node as Node):
		return str(top.get_path_to(node as Node))
	return str((node as Node).get_path()) if (node as Node).is_inside_tree() else ""

# @ace_hidden
func _saved_point(value: Variant, otherwise: Vector2) -> Vector2:
	if value is Array and (value as Array).size() == 2:
		return Vector2(float((value as Array)[0]), float((value as Array)[1]))
	return otherwise

# @ace_hidden
## What the agent is doing, as a kind and what that kind needs to start again. Plain data only.
func _saved_activity() -> Dictionary:
	if not _loaded.is_empty():
		return _loaded.duplicate(true)
	if _patrolling:
		var wait: float = maxf(_patrol_clock, 0.0) if _patrol_dwelling else 0.0
		if not _patrol_markers.is_empty():
			return {"kind": "markers", "group": _patrol_group, "loop": _patrol_loop, "index": _patrol_marker_index, "step": _patrol_marker_step, "wait": wait}
		var ends: Array = []
		for end: Vector2 in _patrol_ends:
			ends.append([end.x, end.y])
		return {"kind": "patrol", "ends": ends, "level": _patrol_level, "direction": _patrol_dir, "wait": wait}
	if _after_build.is_valid() and _after_build.get_method() == &"start_patrol":
		return {"kind": "patrol", "ends": [], "wait": 0.0}
	if _following and is_instance_valid(_follow_target):
		return {"kind": "follow", "node": _saved_path(_follow_target), "mode": _goal_mode}
	var goal: Vector2 = Vector2.ZERO
	var mode: String = _goal_mode
	if _ride_held:
		goal = _ride_goal
		mode = _ride_mode
	elif _path_pending:
		goal = _pending_goal
		mode = _pending_goal_mode
	elif _held:
		goal = _held_goal
		mode = _held_mode
	elif not _path.is_empty():
		goal = _path_goal
	else:
		return {"kind": "idle"}
	var route: Dictionary = {"kind": "route", "goal": [goal.x, goal.y], "mode": mode}
	if not is_nan(_exact_final):
		route["exact"] = _exact_final
	if _side_request != null and is_instance_valid(_side_request.node):
		route["side"] = {"node": _saved_path(_side_request.node), "side": _side_request.side, "spot": [_side_request.spot.x, _side_request.spot.y]}
	return route

# @ace_hidden
## The agent's own part of a save: the settings rows can change, its patrol settings, and the route,
## follow or patrol under way. The graph, portals, hazards and platforms are the level's, and the
## game registers them again.
func save_state() -> Dictionary:
	var settings: Dictionary = {}
	for setting: String in SAVED_SETTINGS:
		settings[setting] = get(setting)
	var saved: Dictionary = _saved_activity()
	saved["settings"] = settings
	saved["patrol_settings"] = {"dwell": _patrol_dwell, "edge": _patrol_edge, "variation": _patrol_dwell_variation, "speed": _patrol_speed_percent, "resume_after": _patrol_resume_after, "turn_at_agents": _patrol_turn_at_agents, "turn_before_danger": _patrol_turn_before_danger}
	if _in_leap() and _path_index > 0:
		var step: NavWaypoint = _path[_path_index]
		var takeoff: Vector2i = _path[_path_index - 1].cell
		saved["leap"] = {"action": step.action, "from": [takeoff.x, takeoff.y], "to": [step.cell.x, step.cell.y], "aim": [step.world.x, step.world.y], "hold": step.hold_jump, "jumped": _jumped_this_segment, "again": _second_jump_done, "dropped": _dropped_this_segment, "released": _jump_released, "release_at": _jump_release_velocity, "off_floor": minf(_floor_grace, 1000.0), "at": [host.global_position.x, host.global_position.y], "velocity": [host.velocity.x, host.velocity.y]}
	if _patrol_memory_kind != "":
		saved["memory"] = {"kind": _patrol_memory_kind, "group": _patrol_memory_group, "loop": _patrol_memory_loop, "clock": _patrol_resume_clock}
	return saved

# @ace_hidden
## Puts a saved state back. Anything the state does not hold keeps its present value; the route,
## follow or patrol is planned again on the next physics tick that has a graph.
func load_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	var settings: Dictionary = state.get("settings", {}) as Dictionary
	var graph_before: Array = [headroom, jump_height_override, jump_distance_override, max_fall_distance]
	for setting: String in SAVED_SETTINGS:
		set(setting, type_convert(settings.get(setting, get(setting)), typeof(get(setting))))
	# Switching off has to let go of the movement as well.
	if not nav_enabled:
		set_enabled(false)
	var patrol: Dictionary = state.get("patrol_settings", {}) as Dictionary
	_patrol_dwell = float(patrol.get("dwell", _patrol_dwell))
	_patrol_edge = float(patrol.get("edge", _patrol_edge))
	_patrol_dwell_variation = float(patrol.get("variation", _patrol_dwell_variation))
	_patrol_speed_percent = float(patrol.get("speed", _patrol_speed_percent))
	_patrol_resume_after = float(patrol.get("resume_after", _patrol_resume_after))
	_patrol_turn_at_agents = bool(patrol.get("turn_at_agents", _patrol_turn_at_agents))
	_patrol_turn_before_danger = bool(patrol.get("turn_before_danger", _patrol_turn_before_danger))
	if idle_separation > 0.0:
		_register_agent()
		_wake()
	# A graph made with other limits or headroom is made again.
	if graph_before != [headroom, jump_height_override, jump_distance_override, max_fall_distance] and not _nodes.is_empty():
		regenerate_nav_graph()
	if str(state.get("kind", "")) == "":
		return
	stop_pathfinding()
	var memory: Dictionary = state.get("memory", {}) as Dictionary
	_patrol_memory_kind = str(memory.get("kind", ""))
	_patrol_memory_group = str(memory.get("group", ""))
	_patrol_memory_loop = bool(memory.get("loop", false))
	_patrol_resume_clock = float(memory.get("clock", 0.0))
	if str(state["kind"]) != "idle":
		_loaded = state.duplicate(true)
		for key: String in ["settings", "patrol_settings", "memory"]:
			_loaded.erase(key)
		_wake()
	elif _patrol_memory_kind != "":
		_wake()

# @ace_hidden
## Carries on a leap that was under way when the state was saved: the host keeps steering at its
## landing until it is down, and whatever else the state asks for starts from there. A host that was
## not put back where it was then has no leap to carry on; one put back without its speed gets it back.
func _resume_leap(leap: Dictionary) -> void:
	if host.global_position.distance_to(_saved_point(leap.get("at"), Vector2.INF)) > _tile_wide():
		return
	# The movement sibling may have added a tick of gravity already.
	if host.velocity.x == 0.0 and absf(host.velocity.y) <= _drive_gravity() / 30.0:
		host.velocity = _saved_point(leap.get("velocity"), Vector2.ZERO)
	var takeoff: NavWaypoint = NavWaypoint.new()
	takeoff.cell = Vector2i(_saved_point(leap.get("from"), Vector2.ZERO))
	takeoff.world = host.global_position
	var landing: NavWaypoint = NavWaypoint.new()
	landing.action = str(leap.get("action", "jump"))
	landing.cell = Vector2i(_saved_point(leap.get("to"), Vector2.ZERO))
	landing.world = _saved_point(leap.get("aim"), host.global_position)
	landing.hold_jump = bool(leap.get("hold", false))
	_path = [takeoff, landing]
	_path_index = 1
	_path_goal = landing.world
	_path_goal_cell = landing.cell
	_jumped_this_segment = bool(leap.get("jumped", false))
	_second_jump_done = bool(leap.get("again", false))
	_dropped_this_segment = bool(leap.get("dropped", false))
	_jump_released = bool(leap.get("released", false))
	_jump_release_velocity = float(leap.get("release_at", 0.0))
	_floor_grace = float(leap.get("off_floor", 0.0))
	_awaiting_landing = true

# @ace_hidden
## Starts the route, follow or patrol of a loaded state, once there is a graph to plan it on.
func _resume_loaded() -> void:
	if _nodes.is_empty():
		_auto_build()
		if _graph_building() or _nodes.is_empty() and not auto_build:
			return
	var plan: Dictionary = _loaded
	_loaded = {}
	match str(plan.get("kind", "")):
		"route":
			_exact_final = float(plan.get("exact", NAN))
			var side: Dictionary = plan.get("side", {}) as Dictionary
			var beside: Node = _saved_node(str(side.get("node", "")))
			if beside != null:
				_side_request = NavSideRequest.new()
				_side_request.node = beside
				_side_request.side = int(side.get("side", 1))
				_side_request.spot = _saved_point(side.get("spot"), Vector2.ZERO)
			var goal: Vector2 = _saved_point(plan.get("goal"), host.global_position)
			_route(goal.x, goal.y, str(plan.get("mode", "nearest")))
		"follow":
			var followed: Node = _saved_node(str(plan.get("node", "")))
			if followed is Node2D:
				find_path_to_node(followed, str(plan.get("mode", "nearest")))
		"patrol":
			var ends: Array = plan.get("ends", []) as Array
			if ends.size() != 2:
				start_patrol(_patrol_dwell, _patrol_edge)
				return
			_patrol_ends = [_saved_point(ends[0], host.global_position), _saved_point(ends[1], host.global_position)]
			_patrol_level = float(plan.get("level", host.global_position.y))
			_patrol_measured = _map_revision
			_patrol_dir = int(plan.get("direction", 1))
			_resume_patrol_walk(float(plan.get("wait", 0.0)))
		"markers":
			var group: String = str(plan.get("group", ""))
			var found: Array[Node2D] = []
			if is_inside_tree():
				for candidate in get_tree().get_nodes_in_group(group):
					if candidate is Node2D and candidate != host:
						found.append(candidate as Node2D)
			if found.is_empty():
				push_warning("[PlatformerPathfinding] A loaded marker patrol found no markers in the group '%s'." % group)
				return
			_patrol_group = group
			_patrol_markers = found
			_patrol_loop = bool(plan.get("loop", false))
			_patrol_marker_index = clampi(int(plan.get("index", 0)), 0, found.size() - 1)
			_patrol_marker_step = int(plan.get("step", 1))
			_patrol_marker_fails = 0
			_patrol_dir = 0
			_resume_patrol_walk(float(plan.get("wait", 0.0)))

# @ace_hidden
## A restored patrol sits out what was left of its wait, or walks on.
func _resume_patrol_walk(wait: float) -> void:
	_patrolling = true
	_patrol_dwelling = wait > 0.0
	_patrol_clock = wait
	_wake()
	if not _patrol_dwelling:
		_patrol_walk()

# @ace_hidden
func _wake() -> void:
	if not is_physics_processing():
		_floor_grace = INF
		set_physics_process(true)

# @ace_hidden
## Whether a body that can move stands right ahead, on a cell the map itself has clear.
func _body_in_the_way(target: Vector2) -> bool:
	var heading: float = signf(target.x - host.global_position.x)
	if heading == 0.0 or not host.is_inside_tree():
		return false
	var hit: KinematicCollision2D = KinematicCollision2D.new()
	if not host.test_move(host.global_transform, Vector2(heading * 4.0, 0.0), hit):
		return false
	var other: Object = hit.get_collider()
	if not (other is CharacterBody2D or other is RigidBody2D or other is AnimatableBody2D):
		return false
	return not _blocking.has(_world_to_cell(Vector2(hit.get_position().x + heading * 2.0, host.global_position.y)))

# @ace_hidden
## Counts a re-plan against Give Up After. True when this trouble is one too many: the agent has then
## stopped and said why.
func _gives_up() -> bool:
	if give_up_after <= 0:
		return false
	if _trouble_goal.distance_to(_path_goal) > _tile_wide():
		_trouble_goal = _path_goal
		_trouble_best = INF
	var gap: float = host.global_position.distance_to(_path_goal)
	if gap < _trouble_best - _tile_wide():
		_trouble_best = gap
		_trouble_count = 0
	if _trouble_count < give_up_after:
		_trouble_count += 1
		return false
	_forget_trouble()
	_end_patrol()
	_patrol_memory_kind = ""
	_side_request = null
	_release_claim()
	_finish_path()
	_fail("no_progress")
	return true

# @ace_hidden
func _forget_trouble() -> void:
	_trouble_goal = Vector2.INF
	_trouble_best = INF
	_trouble_count = 0

# @ace_hidden
## Records why a route failed and fires On Path Failed.
func _fail(reason: String) -> void:
	_fail_reason = reason
	# A follow says it once: its retries stay quiet until one of them finds a route.
	if _following:
		if _follow_failed:
			return
		_follow_failed = true
	if debug_log:
		print("[PlatformerPathfinding] %s: no route (%s)" % [str(host.name) if host != null else "?", reason])
	path_failed.emit()

# @ace_hidden
## The route core every request funnels through: budget, auto build, nearest nodes, crowd
## claims, A*, the waypoint list and smoothing. Public verbs add their own intent around it.
func _route(x: float, y: float, mode: String) -> void:
	if not nav_enabled:
		return
	_register_agent()
	_use_shared_map()
	# A route to walk is work every frame again. Coming back from parked the floor
	# bookkeeping was not being kept, so the coyote window starts closed rather than
	# handing out a takeoff the agent did not earn while it stood still.
	_wake()
	# A repath while riding a mid-travel moving platform is DEFERRED (the current path
	# keeps driving): a fresh route would start from a ground node and steer the rider
	# off the shaft in mid-air.
	# The same goes for the middle of a jump, drop or fall: a route planned from a body in the air starts
	# at whatever node is nearest it, so a sheet asking often could keep one hopping on the spot.
	if _riding_moving_platform() or _in_leap():
		_ride_goal = Vector2(x, y)
		_ride_mode = mode
		_ride_held = true
		return
	_ride_held = false
	# A route asked for while a gradual portal carries the host waits for the portal to finish.
	if _portal_traversing:
		_held_goal = Vector2(x, y)
		_held_mode = mode
		_held = true
		return
	# A new route replaces the wait of a portal held with Pause At Portal.
	_portal_paused = false
	# A graph still being built has no routes to search yet: the request waits (Is Path Pending)
	# and runs on the first tick after On Nav Graph Built.
	if _graph_building():
		_pending_goal = Vector2(x, y)
		_pending_goal_mode = mode
		_path_pending = true
		return
	# The shared budget: at most Max Paths Per Tick A* runs per physics tick ACROSS all
	# agents - extra requests defer to the next tick (Is Path Pending) instead of spiking.
	var frame: int = Engine.get_physics_frames()
	if frame != _shared_tick_id:
		_shared_tick_id = frame
		_shared_paths_this_tick = 0
	if _shared_max_paths_per_tick > 0 and _shared_paths_this_tick >= _shared_max_paths_per_tick:
		_pending_goal = Vector2(x, y)
		_pending_goal_mode = mode
		_path_pending = true
		return
	_shared_paths_this_tick += 1
	_path_pending = false
	if _nodes.is_empty() or not _has_grid():
		_auto_build()
	# A graph taken over from the map tag is announced as one this agent built would be.
	if _adopted_graph and not _graph_building():
		_adopted_graph = false
		nav_graph_built.emit()
	_fit_shared_links()
	if _graph_building():
		_pending_goal = Vector2(x, y)
		_pending_goal_mode = mode
		_path_pending = true
		return
	if _nodes.is_empty() or not _has_grid():
		push_warning("[PlatformerPathfinding] Find Path To called before the nav graph exists - call Build Nav Graph From Tilemap (usually On Ready) first.")
		_fail("no_graph")
		return
	if host == null:
		_fail("no_host")
		return
	_check_scans()
	if _following:
		_follow_asked = Vector2(x, y)
		_follow_revision = _map_revision
	_prune_rides()
	_agent_headroom = _headroom_cells()
	var start: Vector2i = _standing_node()
	# Standing on a deck at one of its ends: the route starts from a ledge of that end.
	var deck_ride: NavRide = _parked_under_host()
	if deck_ride != null:
		var here: Rect2 = _deck_now(deck_ride)
		var at_a: bool = here.position.distance_to(_deck_at(deck_ride, deck_ride.a).position) < here.position.distance_to(_deck_at(deck_ride, deck_ride.b).position)
		var nearest: float = INF
		for cell: Vector2i in (deck_ride.cells_a if at_a else deck_ride.cells_b):
			var away: float = _cell_world(cell).distance_to(Vector2(x, y))
			if _nodes.has(cell) and away < nearest:
				nearest = away
				start = cell
	var goal: Vector2i = _nearest_node(Vector2(x, y), 2 if mode == "reach" else 1000000, _agent_headroom if _agent_headroom > _graph_headroom() else 0)
	if start == Vector2i.MAX or goal == Vector2i.MAX:
		_finish_path()
		_fail("no_start_node" if start == Vector2i.MAX else "no_goal_node")
		return
	if crowd_arrivals and not _patrolling:
		goal = _claim_goal(goal)
	# A spot out of reach can have its nearest node under a crusher: unless that very cell was asked
	# for, the search then aims at the spot itself and ends short of the crusher's area.
	var asked: Vector2i = _world_to_cell(Vector2(x, y))
	if mode != "reach" and asked != goal and _in_crusher_way(goal) and not _in_crusher_way(start):
		goal = asked
	# "nearest" never fails on a cut-off goal: it routes to the closest node it can reach.
	var cells: Array = _astar(start, goal, mode != "reach")
	if cells.is_empty():
		_finish_path()
		_fail(_last_search_fail)
		return
	_route_serial += 1
	_follow_failed = false
	_path_goal = Vector2(x, y)
	_path_goal_cell = cells.back()
	_goal_mode = mode
	_fail_reason = ""
	_path = []
	_path_cost = 0.0
	for index in range(cells.size()):
		var edge: NavEdge = _last_route_edges[index]
		var waypoint: NavWaypoint = NavWaypoint.new()
		waypoint.world = _cell_world(cells[index])
		waypoint.action = "walk" if index == 0 else edge.kind
		waypoint.cell = cells[index]
		if index > 0:
			waypoint.portal_id = edge.portal_id
			waypoint.ride_id = edge.ride_id
			waypoint.run_up = edge.run_up
			waypoint.hold_jump = edge.hold_jump
			if _check_jumps and LEAP_KINDS.has(edge.kind):
				var own: Vector4i = _own_leap(cells[index - 1], edge.to)
				waypoint.action = LEAP_KINDS[own.w]
				waypoint.run_up = own.x
				waypoint.hold_jump = own.y == 1
		if index > 0:
			_path_cost += _edge_cost(cells[index - 1], edge)
		_path.append(waypoint)
	if smooth_paths:
		_smooth_path()
	# A route aimed at an exact spot (patrol ends, beside a node, back from a ledge) lands its
	# last waypoint on that x while the spot is still over the goal node's own ground.
	_exact_arrival = false
	if not is_nan(_exact_final) and absf(_exact_final - _path.back().world.x) <= _tile_wide() * 1.5:
		_path.back().world = Vector2(_exact_final, _path.back().world.y)
		_exact_arrival = true
	_path_index = 0
	# A fresh route starts at OUR nearest node - when we already stand on it, aim at the
	# next waypoint instead (a repath mid-stride must never walk the agent backward, or a
	# chaser re-finding on a timer thrashes in place at node boundaries).
	if _path.size() > 1 and host.global_position.distance_to(_path[0].world) <= _tile_wide():
		_path_index = 1
	# Already on the deck the first step rides: that step is under way.
	if deck_ride != null and _path.size() > 1 and _path[1].ride_id == deck_ride.id:
		_path_index = 1
	_jumped_this_segment = false
	_second_jump_done = false
	_dropped_this_segment = false
	_awaiting_landing = false
	_run_phase = 0
	_run_clock = 0.0
	_run_jump_due = false
	_crusher_wait_clock = 0.0
	_best_waypoint_distance = INF
	_stuck_clock = 0.0
	if debug_log:
		print("[PlatformerPathfinding] %s: route of %d waypoints, cost %.1f" % [str(host.name), _path.size(), _path_cost])
	path_found.emit()

# @ace_hidden
## Drops the walk waypoints in the middle of a straight same-row walk: the agent then walks
## the whole stretch in one leg instead of stopping at every cell.
func _smooth_path() -> void:
	var index: int = 1
	while index < _path.size() - 1:
		var before: NavWaypoint = _path[index - 1]
		var here: NavWaypoint = _path[index]
		var after: NavWaypoint = _path[index + 1]
		var flat: bool = before.cell.y == here.cell.y and here.cell.y == after.cell.y
		if flat and here.action == "walk" and after.action == "walk" and (index > 1 or before.action == "walk"):
			_path.remove_at(index)
		else:
			index += 1

# @ace_hidden
## Coarse clearance for a jump/fall arc: the cells along the chord, lifted one cell for
## the rise, must be free. Coarse on purpose - it favours routing in open layouts. A tall body
## needs the rows above as well; a drop that needs one cell only is judged along the chord itself.
func _arc_clear(from_cell: Vector2i, to_cell: Vector2i, solid: Dictionary, drop: bool = false, tall: int = 0) -> bool:
	var rows: int = tall if tall > 0 else _link_tall
	for above in range(1, rows):
		if solid.has(from_cell + Vector2i(0, -above)) or solid.has(to_cell + Vector2i(0, -above)):
			return false
	var lifts: Array = range(1, maxi(rows, 2))
	if drop and rows == 1:
		lifts = [0]
	for step in [0.25, 0.5, 0.75]:
		for lift: int in lifts:
			var sample: Vector2 = Vector2(from_cell).lerp(Vector2(to_cell), step) + Vector2(0.0, -lift)
			if solid.has(Vector2i(roundi(sample.x), roundi(sample.y))):
				return false
	return true

# @ace_hidden
## How many open cells above the floor this agent needs: the Headroom setting, or more when its
## collision shapes are taller than that many cells.
func _headroom_cells() -> int:
	var wanted: int = maxi(headroom, 1)
	if host == null:
		return wanted
	var box: Rect2 = _body_box()
	if box.size == Vector2.ZERO:
		return wanted
	return maxi(wanted, int(ceil(box.size.y / _tile_px() - 0.05)))

# @ace_hidden
## The headroom the graph in use was built for.
func _graph_headroom() -> int:
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
	if shared != null and shared.headroom > 0:
		return shared.headroom
	return _built_headroom

# @ace_hidden
## Whether the cells above a standing cell are free for a body that many cells tall.
func _fits(cell: Vector2i, tall: int) -> bool:
	for above in range(1, tall):
		if _blocking.has(cell + Vector2i(0, -above)):
			return false
	return true

# @ace_hidden
## Whether a step up or down has room for the body to rise past the corner. Two cells tall, the
## usual size, is not asked about it.
func _step_fits(from_cell: Vector2i, to_cell: Vector2i, tall: int) -> bool:
	if tall == 2 or from_cell.y == to_cell.y:
		return true
	var lower: Vector2i = from_cell if from_cell.y > to_cell.y else to_cell
	return not _blocking.has(lower + Vector2i(0, -tall))

# @ace_hidden
## True when a link already joins these two cells.
func _has_edge(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	for edge: NavEdge in (_edges.get(from_cell, []) as Array):
		if edge.to == to_cell:
			return true
	return false

# @ace_hidden
## Makes a cell a standing cell, remembering when it became one.
func _add_node(cell: Vector2i) -> void:
	if not _nodes.has(cell):
		_node_order += 1
		_nodes[cell] = _node_order

# @ace_hidden
## Which side of a node is a LEDGE (no walk link that way and open air beside it): -1 left,
## 1 right, 2 both (an island), 0 neither.
func _ledge_side(cell: Vector2i) -> int:
	var left: bool = _is_ledge_toward(cell, -1)
	var right: bool = _is_ledge_toward(cell, 1)
	if left and right:
		return 2
	if left:
		return -1
	if right:
		return 1
	return 0

# @ace_hidden
func _is_ledge_toward(cell: Vector2i, direction: int) -> bool:
	if not _nodes.has(cell):
		return false
	for dy in [-1, 0, 1]:
		if _nodes.has(cell + Vector2i(direction, dy)):
			return false
	return not _blocks_state(str(_states.get(cell + Vector2i(direction, 0), "")))

# @ace_hidden
## The graph split into groups of nodes that can reach one another by any link, biggest first.
func _separate_regions() -> Array:
	var reverse: Dictionary = {}
	for cell in _edges:
		for edge: NavEdge in (_edges[cell] as Array):
			if not reverse.has(edge.to):
				reverse[edge.to] = []
			(reverse[edge.to] as Array).append(cell)
	var seen: Dictionary = {}
	var regions: Array = []
	for start in _nodes:
		if seen.has(start):
			continue
		var group: Array = []
		var frontier: Array = [start]
		seen[start] = true
		while not frontier.is_empty():
			var cell: Vector2i = frontier.pop_back()
			group.append(cell)
			var neighbours: Array = []
			for edge: NavEdge in (_edges.get(cell, []) as Array):
				neighbours.append(edge.to)
			neighbours.append_array(reverse.get(cell, []))
			for next_cell: Vector2i in neighbours:
				if _nodes.has(next_cell) and not seen.has(next_cell):
					seen[next_cell] = true
					frontier.append(next_cell)
		regions.append(group)
	regions.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	return regions

# @ace_hidden
## Every node reachable from `start` by WALK links only - the platform it stands on, slopes
## and stairs included.
func _walk_component(start: Vector2i) -> Dictionary:
	var seen: Dictionary = {start: true}
	var frontier: Array = [start]
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_back()
		for edge: NavEdge in (_edges.get(cell, []) as Array):
			if edge.kind == "walk" and not seen.has(edge.to):
				seen[edge.to] = true
				frontier.append(edge.to)
	return seen

# @ace_hidden
## Which way a ledge word looks: -1 left, 1 right, and for "any" the side whose ledge is nearer
## (left when they are as near as each other).
func _ledge_facing(direction: String) -> int:
	if direction == "left":
		return -1
	if direction != "any":
		return 1
	var left: Vector2i = _nearest_ledge_cell(-1)
	var right: Vector2i = _nearest_ledge_cell(1)
	if left == Vector2i.MAX:
		return 1
	if right == Vector2i.MAX:
		return -1
	var x: float = host.global_position.x
	return 1 if absf(_cell_world(right).x - x) < absf(_cell_world(left).x - x) else -1

# @ace_hidden
## Builds the waypoint list behind A*'s cell path, from the links it came through.
func _reconstruct(goal: Vector2i, came_from: Dictionary, came_edge: Dictionary) -> Array:
	var current: Vector2i = goal
	var cells: Array = [current]
	var edges: Array[NavEdge] = [came_edge.get(current, null)]
	while came_from.has(current):
		current = came_from[current]
		cells.push_front(current)
		edges.push_front(came_edge.get(current, null))
	edges[0] = null
	_last_route_edges = edges
	return cells

# @ace_hidden
## A* over the graph's links under the active strategy, filters and hazards. Returns the cell
## path or []. With allow_partial a cut-off goal yields the route to the closest node reached.
func _astar(start: Vector2i, goal: Vector2i, allow_partial: bool = false) -> Array:
	_last_route_edges = []
	_last_search_fail = ""
	var avoid: Dictionary = _agent_avoidance_costs() if multi_agent_avoidance else {}
	# The open set is a binary heap of [estimate, order, cell], so taking the best node costs a few
	# comparisons instead of a walk over every open node. `order` is when the cell JOINED the open set,
	# which settles a tie the way a front-to-back scan did (the cell that has waited longest goes
	# first), so the routes are the ones a scan would have chosen. A cell whose cost improves while it
	# waits is pushed again with its better estimate and the same order; the older entry is skipped
	# when it surfaces, because it no longer matches what the cell costs.
	var open_heap: Array = [[Vector2(goal - start).length(), 0, start]]
	var open_order: Dictionary = {start: 0}
	var next_order: int = 1
	var came_from: Dictionary = {}
	var came_edge: Dictionary = {}
	var cost_so_far: Dictionary = {start: 0.0}
	var closest: Vector2i = start
	var closest_gap: float = Vector2(goal - start).length()
	# A route that only gets near its goal does not end where a crusher comes down.
	var under_crusher: bool = _in_crusher_way(start)
	var expanded: int = 0
	while not open_order.is_empty():
		if expanded >= maxi(max_search_nodes, 1):
			_last_search_fail = "max_nodes_reached"
			break
		var current: Vector2i = start
		while true:
			var top: Array = _heap_pop(open_heap)
			var top_cell: Vector2i = top[2]
			if int(open_order.get(top_cell, -1)) != int(top[1]):
				continue
			if float(top[0]) != float(cost_so_far[top_cell]) + Vector2(goal - top_cell).length():
				continue
			current = top_cell
			open_order.erase(top_cell)
			break
		expanded += 1
		var gap: float = Vector2(goal - current).length()
		if gap < closest_gap and (under_crusher or not _in_crusher_way(current)):
			closest_gap = gap
			closest = current
		if current == goal:
			return _reconstruct(current, came_from, came_edge)
		for edge: NavEdge in (_edges.get(current, []) as Array):
			if not _edge_allowed(current, edge):
				continue
			var next_cell: Vector2i = edge.to
			# Danger (non-deadly) hazards stay traversable but cost Danger Cost Multiplier -
			# taken only when no clean route exists.
			var danger: bool = _link_verdict == 1
			var next_cost: float = cost_so_far[current] + _edge_cost(current, edge) * (danger_cost_multiplier if danger else 1.0) + float(avoid.get(next_cell, 0.0))
			if not cost_so_far.has(next_cell) or next_cost < float(cost_so_far[next_cell]):
				cost_so_far[next_cell] = next_cost
				came_from[next_cell] = current
				came_edge[next_cell] = edge
				if not open_order.has(next_cell):
					open_order[next_cell] = next_order
					next_order += 1
				_heap_push(open_heap, [float(next_cost) + Vector2(goal - next_cell).length(), int(open_order[next_cell]), next_cell])
	if _last_search_fail == "":
		_last_search_fail = "no_path"
	if allow_partial:
		return _reconstruct(closest, came_from, came_edge)
	return []

# @ace_hidden
## Whether a body standing in a cell is inside the area a crusher moves through.
func _in_crusher_way(cell: Vector2i) -> bool:
	for hazard in _hazards:
		if hazard.crusher and is_instance_valid(hazard.node):
			var size: Vector2 = _cell_size()
			if hazard.rect.intersects(Rect2(_cell_world(cell) - size * 0.5, size)):
				return true
	return false

# @ace_hidden
## Puts an entry on a binary min-heap kept in an Array: [estimate, order, cell], smallest estimate
## first and the lower order first among equal estimates.
func _heap_push(heap: Array, entry: Array) -> void:
	heap.append(entry)
	var child: int = heap.size() - 1
	while child > 0:
		var parent: int = (child - 1) >> 1
		if not _heap_before(heap[child], heap[parent]):
			break
		var held: Array = heap[parent]
		heap[parent] = heap[child]
		heap[child] = held
		child = parent

# @ace_hidden
## Takes the first entry off the heap and puts the heap back in order.
func _heap_pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var parent: int = 0
		var size: int = heap.size()
		while true:
			var left: int = parent * 2 + 1
			if left >= size:
				break
			var pick: int = left
			if left + 1 < size and _heap_before(heap[left + 1], heap[left]):
				pick = left + 1
			if not _heap_before(heap[pick], heap[parent]):
				break
			var held: Array = heap[parent]
			heap[parent] = heap[pick]
			heap[pick] = held
			parent = pick
	return top

# @ace_hidden
## Whether heap entry `a` comes out before `b`.
func _heap_before(a: Array, b: Array) -> bool:
	if float(a[0]) != float(b[0]):
		return float(a[0]) < float(b[0])
	return int(a[1]) < int(b[1])

# @ace_hidden
## Whether a link is a portal set to ignore hazards.
func _ignores_hazards(edge: NavEdge) -> bool:
	if edge.portal_id < 0:
		return false
	var portal: NavPortal = _portal_by_id(edge.portal_id)
	return portal != null and portal.ignore_hazards

# @ace_hidden
## A link's cost under the active Path Strategy. Walking, portals and platforms keep their own
## cost; airborne links are re-priced: shortest = raw distance plus a landing fee per jump,
## safest = long leaps and deep drops cost more the bigger they are, ground_hugging = every
## jump and fall carries a heavy fee so walking wins whenever it can.
func _edge_cost(from_cell: Vector2i, edge: NavEdge) -> float:
	var base: float = edge.cost
	var kind: String = edge.kind
	var is_jump: bool = kind == "jump" or kind == "double_jump" or kind == "coyote_jump"
	var is_fall: bool = kind == "fall" or kind == "fall_through"
	if not is_jump and not is_fall:
		return base
	var span: float = Vector2(edge.to - from_cell).length()
	var drop: float = maxf(float(edge.to.y - from_cell.y), 0.0)
	if path_strategy == "shortest":
		return span + (2.0 if is_jump else 0.0)
	if path_strategy == "safest":
		if is_jump:
			return span * 2.5 * minf(6.0, 1.0 + pow(span / 4.0, 2.0))
		return span * 1.5 * minf(5.0, 1.0 + drop / 3.0)
	if path_strategy == "ground_hugging":
		# The fixed fee keeps a walk ahead of a hop; the length risk makes a wide jump or a deep drop dearer still.
		if is_jump:
			return (span * 4.0 + 10.0) * minf(6.0, 1.0 + pow(span / 4.0, 2.0))
		return (span * 2.0 + 4.0) * minf(5.0, 1.0 + drop / 3.0)
	return base

# @ace_hidden
## The router's link filter: deadly hazards block outright; a patrol only walks; with ledge
## restriction on, walking is always fine, drops only within the leniency, jumps and portals
## never; Walk Only never leaves the ground and the drop limit (No Falling forces it to at
## least 0) removes airborne links that land too far down.
func _edge_allowed(from_cell: Vector2i, edge: NavEdge) -> bool:
	if _check_jumps and LEAP_KINDS.has(edge.kind) and _own_leap(from_cell, edge.to).x < 0:
		return false
	_link_verdict = 0 if _ignores_hazards(edge) else _segment_hazard(from_cell, edge.to, edge)
	if _link_verdict == 2:
		return false
	if edge.ride_id >= 0 and float(_avoided_rides.get(edge.ride_id, 0.0)) > _nav_clock:
		return false
	# On a map built for smaller bodies, a taller one leaves out the cells and steps it does not fit.
	if _agent_headroom > _graph_headroom():
		if not _fits(edge.to, _agent_headroom):
			return false
		if edge.kind == "walk" and not _step_fits(from_cell, edge.to, _agent_headroom):
			return false
		if edge.kind == "fall" and not _arc_clear(from_cell, edge.to, _blocking_down, true, _agent_headroom):
			return false
	var kind: String = edge.kind
	if _platform_patrolling() and kind != "walk":
		return false
	var drop: float = float(edge.to.y - from_cell.y) * _tile_px()
	if ledge_restriction:
		if kind == "walk":
			return true
		if kind == "fall" or kind == "fall_through":
			return drop <= ledge_leniency
		return false
	if kind == "walk" or kind == "portal" or kind == "portal_gradual" or kind == "platform":
		return true
	if path_strategy == "walk_only":
		return false
	var limit: float = max_traversal_drop
	if path_strategy == "no_falling":
		limit = maxf(limit, 0.0)
	return not (limit >= 0.0 and drop > limit)

# @ace_hidden
## The link kind walking cell A -> B (the first link joining them).
func _edge_kind(from_cell: Vector2i, to_cell: Vector2i) -> String:
	for edge: NavEdge in (_edges.get(from_cell, []) as Array):
		if edge.to == to_cell:
			return edge.kind
	return "walk"

# @ace_hidden
## The map identity crowd claims and agent spacing compare: the grid plus the map tag.
func _map_key() -> String:
	return "%d|%s" % [_tilemap.get_instance_id() if _tilemap != null else 0, map_tag]

# @ace_hidden
func _register_agent() -> void:
	_agent_ids[get_instance_id()] = true

# @ace_hidden
## Multi-agent avoidance: extra cost on the cells other agents stand on or are about to walk.
func _agent_avoidance_costs() -> Dictionary:
	var costs: Dictionary = {}
	for agent in _other_agents():
		var at: Vector2i = _nearest_node(agent.host.global_position, 1)
		if at != Vector2i.MAX:
			costs[at] = float(costs.get(at, 0.0)) + 3.0
		var their_path: Array = agent._path
		var their_index: int = agent._path_index
		for index in range(their_index, mini(their_index + 4, their_path.size())):
			var cell: Vector2i = their_path[index].cell
			costs[cell] = float(costs.get(cell, 0.0)) + 1.5
	return costs

# @ace_hidden
## Whether another live agent still holds the claim on this goal cell.
func _claimed_by_other(cell: Vector2i) -> bool:
	var key: String = "%s|%s" % [_map_key(), str(cell)]
	if not _goal_claims.has(key):
		return false
	var owner_id: int = int(_goal_claims[key])
	if owner_id == get_instance_id():
		return false
	var owner_agent: PlatformerPathfinding = instance_from_id(owner_id) as PlatformerPathfinding if is_instance_id_valid(owner_id) else null
	if owner_agent == null or owner_agent._claimed_key != key:
		_goal_claims.erase(key)
		return false
	return true

# @ace_hidden
func _release_claim() -> void:
	if _claimed_key != "" and int(_goal_claims.get(_claimed_key, 0)) == get_instance_id():
		_goal_claims.erase(_claimed_key)
	_claimed_key = ""

# @ace_hidden
## Whether a body standing at this world point is over walkable ground (ledge-safe nudges).
func _standable_at(world: Vector2) -> bool:
	var cell: Vector2i = _world_to_cell(world)
	return _nodes.has(cell) or _nodes.has(cell + Vector2i(0, 1)) or _nodes.has(cell + Vector2i(0, -1))

# @ace_hidden
## Drives the host with a plain axis while no route is active (an idle separation step).
func _drive_axis(axis: float, delta: float) -> void:
	var movement: Node = _find_movement()
	if movement != null:
		movement.set("ai_controlled", true)
		movement.set("ai_move_axis", axis)
		return
	host.velocity.y = minf(host.velocity.y + fallback_gravity * delta, 1000.0)
	host.velocity.x = axis * fallback_move_speed
	host.move_and_slide()

# @ace_hidden
## Ends an idle separation step: the movement sibling is handed back exactly as an arrival does.
func _stop_separating() -> void:
	if not _separating:
		return
	_separating = false
	var movement: Node = _find_movement()
	if movement != null:
		movement.set("ai_move_axis", 0.0)
		movement.set("ai_controlled", false)
	elif host != null:
		host.velocity.x = 0.0

# @ace_hidden
## Idle separation: an idle agent closer than Idle Separation to another agent on the same
## map steps away from it - never off a ledge or into a wall. It gives up after Separation
## Give Up Time and rests for Separation Cooldown. Returns true while it is pushing.
func _separate(delta: float) -> bool:
	# A rest is about one crowded place: a body that has been moved elsewhere starts afresh.
	if _separation_rest > 0.0 and host.global_position.distance_to(_rest_spot) > _tile_px() * 1.5:
		_separation_rest = 0.0
	if _separation_rest > 0.0:
		_separation_rest -= delta
		_stop_separating()
		return false
	if not host.is_on_floor():
		return false
	var push: int = 0
	var nearest_gap: float = INF
	for agent in _other_agents():
		var other: Node2D = agent.host
		if absf(other.global_position.y - host.global_position.y) > _tile_px():
			continue
		var dx: float = host.global_position.x - other.global_position.x
		if absf(dx) < idle_separation and absf(dx) < nearest_gap:
			nearest_gap = absf(dx)
			if absf(dx) > 0.5:
				push = 1 if dx > 0.0 else -1
			else:
				push = 1 if get_instance_id() > agent.get_instance_id() else -1
	if push == 0:
		_separation_clock = 0.0
		_stop_separating()
		return false
	_separation_clock += delta
	if _separation_clock >= separation_give_up_time:
		_separation_clock = 0.0
		_separation_rest = separation_cooldown
		_rest_spot = host.global_position
		_stop_separating()
		return false
	var ahead: Vector2 = host.global_position + Vector2(float(push) * _tile_wide() * 0.5, 0.0)
	_separating = true
	_drive_axis(0.6 * float(push) if _standable_at(ahead) else 0.0, delta)
	return true

# @ace_hidden
## Patrol: arrived at one end - fire the hooks, then dwell or turn straight around.
func _on_patrol_end() -> void:
	# A marker the route could only get near does not count as reached: try again shortly.
	if not _patrol_markers.is_empty() and not _at_patrol_marker():
		_patrol_marker_fails += 1
		if _patrol_marker_fails >= 2 * _patrol_markers.size():
			push_warning("[PlatformerPathfinding] Start Patrol Between Markers stopped: none of the markers can be reached.")
			_end_patrol()
			return
		if _patrol_marker_fails % 2 == 0:
			_advance_patrol_marker()
		_patrol_retry = true
		_patrol_dwelling = true
		_patrol_clock = 0.5
		_wake()
		return
	_patrol_marker_fails = 0
	patrol_end_reached.emit()
	if not _patrolling:
		return
	var wait: float = _roll_patrol_dwell()
	if wait > 0.0:
		_patrol_dwelling = true
		_patrol_clock = wait
		patrol_dwell_started.emit()
		_wake()
		return
	_patrol_turn()
	_patrol_walk()

# @ace_hidden
## The wait at an end is over: turn (or step to the next marker), tell the sheet, walk on.
func _finish_patrol_dwell() -> void:
	_patrol_dwelling = false
	if _patrol_retry:
		_patrol_retry = false
		_patrol_walk()
		return
	_patrol_turn()
	patrol_dwell_finished.emit()
	if _patrolling:
		_patrol_walk()

# @ace_hidden
## Turns the patrol around, or on to the next marker.
func _patrol_turn() -> void:
	if _patrol_markers.is_empty():
		_patrol_dir = -_patrol_dir
	else:
		_advance_patrol_marker()

# @ace_hidden
## Steps the patrol on to the next marker: round the loop, or up and down the list.
func _advance_patrol_marker() -> void:
	var count: int = _patrol_markers.size()
	if count <= 1:
		return
	if _patrol_loop:
		_patrol_marker_index = (_patrol_marker_index + 1) % count
		return
	if _patrol_marker_index + _patrol_marker_step < 0 or _patrol_marker_index + _patrol_marker_step >= count:
		_patrol_marker_step = -_patrol_marker_step
	_patrol_marker_index += _patrol_marker_step

# @ace_hidden
## True when the host stands near the marker the patrol is heading for.
func _at_patrol_marker() -> bool:
	if host == null or _patrol_marker_index < 0 or _patrol_marker_index >= _patrol_markers.size():
		return false
	var marker: Node2D = _patrol_markers[_patrol_marker_index]
	if not is_instance_valid(marker):
		return false
	var gap: Vector2 = marker.global_position - host.global_position
	return absf(gap.x) <= _tile_wide() * 1.5 and absf(gap.y) <= _tile_px() * 3.0

# @ace_hidden
## The wait at an end: the setting, plus or minus the variation.
func _roll_patrol_dwell() -> float:
	if _patrol_dwell_variation <= 0.0:
		return _patrol_dwell
	return maxf(_patrol_dwell + randf_range(-_patrol_dwell_variation, _patrol_dwell_variation), 0.0)

# @ace_hidden
## Routes to the patrol end (or marker) the agent is heading for.
func _patrol_walk() -> void:
	if not _patrol_markers.is_empty():
		_patrol_walk_to_marker()
		return
	var end: Vector2 = _patrol_ends[1] if _patrol_dir > 0 else _patrol_ends[0]
	_exact_final = end.x
	_route(end.x, end.y, "nearest")

# @ace_hidden
## Routes to the current marker; a marker with no route is skipped (after two misses in a row the patrol stops).
func _patrol_walk_to_marker() -> void:
	for attempt in range(_patrol_markers.size() * 2 + 1):
		# Freed markers drop out of the list, the index staying on the same marker.
		var target: Node2D = _patrol_markers[_patrol_marker_index] if _patrol_marker_index < _patrol_markers.size() else null
		var live: Array[Node2D] = []
		for marker in _patrol_markers:
			if is_instance_valid(marker):
				live.append(marker)
		if live.is_empty():
			_end_patrol()
			return
		_patrol_marker_index = maxi(live.find(target), mini(_patrol_marker_index, live.size() - 1))
		_patrol_markers = live
		var at: Vector2 = live[_patrol_marker_index].global_position
		_exact_final = NAN
		_route(at.x, at.y, "nearest")
		if _path_pending or not _path.is_empty():
			return
		_patrol_marker_fails += 1
		if _patrol_marker_fails >= 2 * live.size():
			push_warning("[PlatformerPathfinding] Start Patrol Between Markers stopped: none of the markers can be reached.")
			_end_patrol()
			return
		_advance_patrol_marker()

# @ace_hidden
func _end_patrol() -> void:
	_patrolling = false
	_patrol_dwelling = false
	_patrol_retry = false
	_patrol_dir = 0
	_patrol_markers.clear()
	_patrol_marker_index = -1
	_patrol_marker_fails = 0
	_restore_patrol_speed()

# @ace_hidden
## Finds the two ends of the platform the host stands on (ledges and walls, slopes and stairs
## included), pulled in by the patrol's edge distance; false when the host stands on no node.
func _measure_patrol_ends() -> bool:
	var here: Vector2i = _nearest_node(host.global_position, 3)
	if here == Vector2i.MAX:
		return false
	var left: Vector2i = here
	var right: Vector2i = here
	for cell in _walk_component(here):
		if cell.x < left.x or (cell.x == left.x and absi(cell.y - here.y) < absi(left.y - here.y)):
			left = cell
		if cell.x > right.x or (cell.x == right.x and absi(cell.y - here.y) < absi(right.y - here.y)):
			right = cell
	var inset: float = minf(maxf(_patrol_edge, 0.0), absf(_cell_world(right).x - _cell_world(left).x) * 0.5)
	_patrol_ends = [_cell_world(left) + Vector2(inset, 0.0), _cell_world(right) - Vector2(inset, 0.0)]
	_patrol_level = host.global_position.y
	_patrol_measured = _map_revision
	return true

# @ace_hidden
## Measures the ends again when the guard stands on another height (knocked off its platform) or the
## map has changed, and turns a walk under way to the new ends.
func _refit_patrol() -> void:
	if not _platform_patrolling() or not host.is_on_floor():
		return
	if absf(host.global_position.y - _patrol_level) <= _tile_px() * 1.5 and _patrol_measured == _map_revision:
		return
	var before: Array = _patrol_ends
	if not _measure_patrol_ends() or before == _patrol_ends:
		return
	if not _patrol_dwelling:
		_patrol_walk()

# @ace_hidden
## Starts a patrol over a list of markers, beginning at the one nearest the host.
func _begin_marker_patrol(markers: Array[Node2D], loop: bool, dwell: float) -> void:
	_patrol_markers = markers
	_patrol_loop = loop
	_patrol_dwell = maxf(dwell, 0.0)
	_patrol_marker_fails = 0
	_patrol_marker_index = 0
	var best: float = INF
	for index in range(markers.size()):
		var gap: float = host.global_position.distance_to(markers[index].global_position)
		if gap < best:
			best = gap
			_patrol_marker_index = index
	# A ping-pong patrol heads for the end of the list that has more markers left.
	var last: int = markers.size() - 1
	_patrol_marker_step = -1 if (not loop and _patrol_marker_index > 0 and _patrol_marker_index >= last - _patrol_marker_index) else 1
	_patrolling = true
	_patrol_dwelling = false
	_patrol_dir = 0
	_patrol_walk()

# @ace_hidden
## Starts a route (Find Path To and friends): a running patrol is remembered, so Resume After can bring it back.
func _cancel_patrol_for_route() -> void:
	_loaded = {}
	if _patrolling and _patrol_resume_after > 0.0:
		if _patrol_markers.is_empty():
			_patrol_memory_kind = "platform"
		else:
			_patrol_memory_kind = "markers"
			_patrol_memory_group = _patrol_group
			_patrol_memory_loop = _patrol_loop
		_patrol_resume_clock = 0.0
	_end_patrol()

# @ace_hidden
## Resume After: once the route that cancelled a patrol is over and the host has stood idle for the set
## time, the patrol starts again (a platform patrol on the platform it is on now, a marker one from the
## nearest marker).
func _resume_patrol_tick(delta: float) -> void:
	if _patrol_memory_kind == "":
		return
	if _patrol_resume_after <= 0.0:
		_patrol_memory_kind = ""
		return
	if not _path.is_empty() or _path_pending or _jump_toward_active or _portal_traversing or _portal_paused:
		_patrol_resume_clock = 0.0
		return
	_patrol_resume_clock += delta
	if _patrol_resume_clock < _patrol_resume_after:
		return
	var kind: String = _patrol_memory_kind
	var group: String = _patrol_memory_group
	var loop: bool = _patrol_memory_loop
	_patrol_memory_kind = ""
	if kind == "platform":
		start_patrol(_patrol_dwell, _patrol_edge)
	elif kind == "markers":
		start_patrol_between_markers(group, PATROL_ORDER_LOOP if loop else PATROL_ORDER_PING_PONG, _patrol_dwell)

# @ace_hidden
## True while a plain platform patrol (not a marker route) is running.
func _platform_patrolling() -> bool:
	return _patrolling and _patrol_markers.is_empty()

# @ace_hidden
## Slows the movement sibling to the patrol speed while a patrol walks, and puts the run speed back for
## everything else (chases, jumps, a parked patrol).
func _apply_patrol_speed() -> void:
	var walking: bool = _patrolling and not _patrol_dwelling and not _path.is_empty() and _path_index < _path.size() and _path[_path_index].action == "walk"
	if walking and _patrol_speed_percent != 100.0:
		var movement: Node = _find_movement()
		if movement == null:
			return
		if _patrol_base_speed < 0.0:
			_patrol_base_speed = float(movement.get("move_speed"))
		movement.set("move_speed", _patrol_base_speed * _patrol_speed_percent / 100.0)
	else:
		_restore_patrol_speed()

# @ace_hidden
## Gives the movement sibling its own run speed back.
func _restore_patrol_speed() -> void:
	if _patrol_base_speed < 0.0:
		return
	var movement: Node = _find_movement()
	if movement != null:
		movement.set("move_speed", _patrol_base_speed)
	_patrol_base_speed = -1.0

# @ace_hidden
## How hazardous the ground of one cell is: 0 clear, 1 danger, 2 deadly.
func _cell_hazard_level(cell: Vector2i) -> int:
	return _segment_hazard(cell, cell)

# @ace_hidden
## True when stepping one cell in a direction means standing somewhere more hazardous than here.
func _patrol_danger_ahead(direction: int) -> bool:
	if _hazards.is_empty():
		return false
	var here: Vector2i = _nearest_node(host.global_position, 1)
	if here == Vector2i.MAX:
		return false
	return _cell_hazard_level(here + Vector2i(direction, 0)) > _cell_hazard_level(here)

# @ace_hidden
## True when another agent stands close ahead of the host, in a direction: a quarter of a tile or
## less between the two bodies, at the same height. Bodies without shapes are judged by their middles.
func _patrol_blocked_by_agent(direction: int) -> bool:
	var tile: float = _tile_px()
	var mine: Rect2 = _body_box()
	for agent in _other_agents():
		var apart: Vector2 = agent.host.global_position - host.global_position
		var theirs: Rect2 = agent._body_box()
		if mine.size == Vector2.ZERO or theirs.size == Vector2.ZERO:
			if signi(int(apart.x)) == direction and absf(apart.x) <= _tile_wide() * 1.2 and absf(apart.y) <= tile * 1.5:
				return true
			continue
		if signf(theirs.get_center().x - mine.get_center().x) != float(direction) or theirs.position.y >= mine.end.y or mine.position.y >= theirs.end.y:
			continue
		var between: float = theirs.position.x - mine.end.x if direction > 0 else mine.position.x - theirs.end.x
		if between <= _tile_wide() * 0.25:
			return true
	return false

# @ace_hidden
## Checks the way ahead of a walking platform patrol: danger or another agent ends the leg like a ledge does.
func _check_patrol_way(delta: float) -> bool:
	_patrol_bump_clock = maxf(_patrol_bump_clock - delta, 0.0)
	if not _platform_patrolling() or _patrol_dwelling or _path.is_empty() or _path_index >= _path.size():
		return false
	var heading: int = signi(int(_path[_path_index].world.x - host.global_position.x))
	if heading == 0:
		return false
	var danger: bool = _patrol_turn_before_danger and _patrol_danger_ahead(heading)
	if danger and _patrol_danger_ahead(-heading):
		# Danger on both sides: stand still rather than step into it.
		_hold_still(delta)
		return true
	var bumped: bool = not danger and _patrol_turn_at_agents and _patrol_bump_clock <= 0.0 and _patrol_blocked_by_agent(heading)
	if not danger and not bumped:
		return false
	if bumped:
		_patrol_bump_clock = 0.75
	_finish_path()
	_on_patrol_end()
	return true

# @ace_hidden
## Side-of-node arrival: the agent stands on the requested side at the requested distance.
func _check_side_reached(side: NavSideRequest) -> void:
	if host == null or not is_instance_valid(side.node):
		return
	var spot: Vector2 = side.spot
	if absf(host.global_position.x - spot.x) <= _tile_wide() and absf(host.global_position.y - spot.y) <= _tile_px() * 2.0:
		_reached_side = side.side
		node_side_reached.emit()

# @ace_hidden
## Pauses or resumes the sibling movement's own physics (a gradual portal moves the body).
func _set_movement_processing(active: bool) -> void:
	var movement: Node = _find_movement()
	if movement != null:
		movement.set_physics_process(active)

# @ace_hidden
## A portal waypoint has been reached: fire On Portal Entered, then run the portal unless the
## sheet paused it there.
func _enter_portal(waypoint: NavWaypoint) -> void:
	_current_portal = _portal_by_id(waypoint.portal_id)
	_current_portal_exit = _portal_exit_for(waypoint)
	_portal_paused = false
	_portal_entering = true
	var serial: int = _route_serial
	portal_entered.emit()
	_portal_entering = false
	# A handler may have paused the portal, or asked for another route (which replaces this trip).
	if _portal_paused or _path.is_empty() or serial != _route_serial:
		return
	_run_portal(waypoint)

# @ace_hidden
## Where a portal puts the host: the end of the portal the waypoint's node sits beside, exactly as the
## sheet gave it (the nearest node's centre is only where the route's last step is aimed).
func _portal_exit_for(waypoint: NavWaypoint) -> Vector2:
	var portal: NavPortal = _portal_by_id(waypoint.portal_id)
	if portal == null:
		return waypoint.world
	if waypoint.world.distance_to(portal.to) <= waypoint.world.distance_to(portal.from):
		return portal.to
	return portal.from

# @ace_hidden
## Instant: blink to the exit. Gradual: start the straight-line move at the portal's speed with
## the movement sibling paused.
func _run_portal(waypoint: NavWaypoint) -> void:
	if waypoint.action == "portal_gradual":
		_portal_traversing = true
		_portal_from = host.global_position
		_portal_to = _portal_landing(_portal_exit_for(waypoint))
		_portal_progress = 0.0
		host.velocity = Vector2.ZERO
		_set_movement_processing(false)
		return
	host.global_position = _portal_landing(_portal_exit_for(waypoint))
	host.velocity = Vector2.ZERO
	_finish_portal()

# @ace_hidden
## One tick of a gradual portal move.
func _step_gradual_portal(delta: float) -> void:
	var speed: float = maxf(_current_portal.speed if _current_portal != null else 100.0, 1.0)
	var span: float = _portal_from.distance_to(_portal_to)
	_portal_progress = 1.0 if span <= 0.5 else minf(_portal_progress + speed * delta / span, 1.0)
	host.global_position = _portal_from.lerp(_portal_to, _portal_progress)
	host.velocity = Vector2.ZERO
	if _portal_progress >= 1.0:
		_finish_portal()

# @ace_hidden
## The portal is done: the movement sibling resumes, On Portal Taken fires, the route goes on.
func _finish_portal() -> void:
	var was_traversing: bool = _portal_traversing
	_portal_traversing = false
	_portal_paused = false
	if was_traversing:
		_set_movement_processing(true)
	portal_taken.emit()
	var held: bool = _held
	var held_goal: Vector2 = _held_goal
	var held_mode: String = _held_mode
	_held = false
	if not _path.is_empty():
		_advance_waypoint()
	if held:
		_route(held_goal.x, held_goal.y, held_mode)

# @ace_hidden
## Holds the host still (a paused portal).
func _hold_still(delta: float) -> void:
	_move_axis = 0.0
	var movement: Node = _find_movement()
	if movement != null:
		movement.set("ai_controlled", true)
		movement.set("ai_move_axis", 0.0)
		return
	host.velocity.x = 0.0
	host.velocity.y = minf(host.velocity.y + fallback_gravity * delta, 1000.0)
	host.move_and_slide()

# @ace_hidden
## One tick of Jump Toward: launch at full strength, steer toward the point in the air, and
## hand the body back on landing.
func _step_jump_toward(delta: float) -> void:
	var dx: float = _jump_toward_target.x - host.global_position.x
	_move_axis = clampf(dx / 24.0, -1.0, 1.0) if absf(dx) > 2.0 else 0.0
	var movement: Node = _find_movement()
	if not _jump_toward_launched:
		var can_leave: bool = host.is_on_floor() or _floor_grace <= _coyote_window()
		if movement != null and movement.has_method("can_jump"):
			can_leave = bool(movement.call("can_jump"))
		if not can_leave:
			_jump_toward_active = false
			_move_axis = 0.0
			return
		_jump_toward_launched = true
		if movement != null:
			movement.set("ai_controlled", true)
			movement.set("ai_move_axis", _move_axis)
			movement.jump()
		else:
			host.velocity.y = fallback_jump_velocity
		jump_toward_launched.emit()
	elif not host.is_on_floor():
		_jump_toward_airborne = true
	elif _jump_toward_airborne:
		_jump_toward_active = false
		_move_axis = 0.0
	if movement != null:
		movement.set("ai_move_axis", _move_axis)
		if not _jump_toward_active:
			movement.set("ai_controlled", false)
		return
	host.velocity.y = minf(host.velocity.y + fallback_gravity * delta, 1000.0)
	host.velocity.x = _move_axis * fallback_move_speed
	host.move_and_slide()

# @ace_hidden
## The distance from a point to the segment a -> b.
func _distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b))

# @ace_hidden
func _refresh_debug() -> void:
	if not debug_draw:
		if _debug_line != null and is_instance_valid(_debug_line):
			_debug_line.clear_points()
		return
	if _debug_line == null or not is_instance_valid(_debug_line):
		_debug_line = Line2D.new()
		_debug_line.width = 3.0
		_debug_line.default_color = Color(0.2, 0.9, 0.5, 0.8)
		_debug_line.top_level = true
		host.add_child(_debug_line)
	_debug_line.clear_points()
	if _path.is_empty():
		return
	_debug_line.add_point(host.global_position)
	for index in range(_path_index, _path.size()):
		_debug_line.add_point(_path[index].world)

# @ace_hidden
## Creates, redraws or hides the whole-graph overlay (Debug Draw Graph).
func _refresh_graph_overlay() -> void:
	if not debug_draw_graph:
		if _debug_graph != null and is_instance_valid(_debug_graph):
			_debug_graph.visible = false
		return
	if host == null:
		return
	if _debug_graph == null or not is_instance_valid(_debug_graph):
		_debug_graph = Node2D.new()
		_debug_graph.top_level = true
		_debug_graph.z_index = 50
		_debug_graph.draw.connect(_draw_graph_overlay)
		host.add_child(_debug_graph)
	_debug_graph.visible = true
	_debug_graph.queue_redraw()

# @ace_hidden
## The colour each link kind draws in on the graph overlay.
func _kind_color(kind: String) -> Color:
	match kind:
		"walk":
			return Color(0.55, 0.85, 1.0, 0.55)
		"jump":
			return Color(1.0, 0.85, 0.2, 0.55)
		"double_jump":
			return Color(1.0, 0.5, 0.1, 0.6)
		"coyote_jump":
			return Color(0.9, 1.0, 0.4, 0.6)
		"fall":
			return Color(1.0, 0.4, 0.75, 0.5)
		"fall_through":
			return Color(1.0, 0.2, 1.0, 0.7)
		"portal", "portal_gradual":
			return Color(0.7, 0.45, 1.0, 0.85)
		"platform":
			return Color(1.0, 0.6, 0.2, 0.85)
	return Color(1.0, 1.0, 1.0, 0.5)

# @ace_hidden
## Draws every node as a dot and every link as a line coloured by kind.
func _draw_graph_overlay() -> void:
	if _debug_graph == null:
		return
	for cell in _edges:
		var from: Vector2 = _cell_world(cell)
		for edge: NavEdge in (_edges[cell] as Array):
			_debug_graph.draw_line(from, _cell_world(edge.to), _kind_color(edge.kind), 1.5)
	for cell in _nodes:
		_debug_graph.draw_circle(_cell_world(cell), 2.5, Color(1.0, 1.0, 1.0, 0.9))

# @ace_hidden
## Rescans the cells of a rectangle from the tile map, scanned bodies and hand-set states, then
## rebuilds only the links that can reach them (a jump or fall away). The rest of the graph, the
## portals and the routes of agents elsewhere stay as they are; agents whose route runs through
## the changed area plan again. The rebuilt links equal what a full Regenerate Nav Graph makes.
func _regenerate_cells(region: Rect2i) -> void:
	var scope: Array = _update_cells(region)
	for cell: Vector2i in scope:
		_keep_portal_links(cell)
	_build_links(scope)
	var areas: Array[Rect2i] = [region.grow(1)]
	_after_cells_changed(areas)

# @ace_hidden
## Reads the cells of a region again and returns the standing cells whose links may have changed.
func _update_cells(region: Rect2i) -> Array:
	_map_revision += 1
	for column in range(region.position.x, region.end.x):
		for row in range(region.position.y, region.end.y):
			var cell: Vector2i = Vector2i(column, row)
			var state: String = _live_state(cell)
			if state == "clear":
				_states.erase(cell)
				_blocking.erase(cell)
				_blocking_down.erase(cell)
				continue
			_states[cell] = state
			_blocking_down[cell] = true
			if _blocks_state(state):
				_blocking[cell] = true
			else:
				_blocking.erase(cell)
	# A cell changes the standing nodes of its own row and the rows just above and below it.
	var nodes_area: Rect2i = region.grow_individual(1, 1, 1, maxi(_graph_headroom() - 1, 1))
	for column in range(nodes_area.position.x, nodes_area.end.x):
		for row in range(nodes_area.position.y, nodes_area.end.y):
			var stand: Vector2i = Vector2i(column, row)
			if _states.has(stand + Vector2i(0, 1)) and not _blocking.has(stand) and _fits(stand, _graph_headroom()):
				_add_node(stand)
			else:
				_nodes.erase(stand)
				_edges.erase(stand)
	# Every node close enough to jump or fall into the area gets its links made again.
	var reach: Vector2i = _jump_reach_cells()
	var tile: float = _tile_px()
	var across: int = reach.x + 1
	if _double_jump_ready():
		across = maxi(across, int(_jump_reach_px().x * 1.7 / _tile_wide()) + 1)
	if _coyote_window() > 0.0 and not ledge_restriction:
		across = maxi(across, int((_jump_reach_px().x + _run_speed() * _coyote_window() * COYOTE_LEAP) / _tile_wide()) + 2)
	var down: int = _fall_cells()
	var up: int = reach.y + 1
	if _double_jump_ready():
		up = maxi(up, int(_jump_reach_px().y * 2.0 / tile) + 1)
	var scope_area: Rect2i = Rect2i(nodes_area.position - Vector2i(across, down + 1), nodes_area.size + Vector2i(across * 2, down + up + 2))
	var scope: Array = []
	if scope_area.get_area() <= _nodes.size() * 4:
		for column in range(scope_area.position.x, scope_area.end.x):
			for row in range(scope_area.position.y, scope_area.end.y):
				if _nodes.has(Vector2i(column, row)):
					scope.append(Vector2i(column, row))
	else:
		for cell in _nodes:
			if scope_area.has_point(cell):
				scope.append(cell)
	return scope

# @ace_hidden
## Takes a node's links away ahead of making them again; portal links stay while their far end is
## still a node, and platform links are made again afterwards.
func _keep_portal_links(cell: Vector2i) -> void:
	var kept: Array[NavEdge] = []
	for edge: NavEdge in (_edges.get(cell, []) as Array):
		if edge.portal_id >= 0 and _nodes.has(edge.to):
			kept.append(edge)
	_edges[cell] = kept

# @ace_hidden
## What follows once the links of changed areas are made: portals and platforms beside them, the
## debug drawing and the routes that run through them.
func _after_cells_changed(areas: Array[Rect2i]) -> void:
	_map_revision += 1
	var size: Vector2 = _cell_size()
	for area: Rect2i in areas:
		# A portal with an end beside the area may now land on a different node.
		# Three cells round it: an end links to a standing cell up to two cells away.
		var world_low: Vector2 = _cell_world(area.position) - size * 3.0
		var world_box: Rect2 = Rect2(world_low, _cell_world(area.end) - world_low + size * 3.0)
		for portal in _portals:
			if world_box.has_point(portal.from) or world_box.has_point(portal.to):
				_relink_portal(portal)
	# The ledges a platform is boarded from may have changed with the cells.
	for ride in _moving_platforms:
		_apply_moving_platform(ride)
	_refresh_graph_overlay()
	var agents: Array[PlatformerPathfinding] = _other_agents()
	agents.append(self)
	for agent in agents:
		for area: Rect2i in areas:
			var serial: int = agent._route_serial
			agent._replan_through(area)
			if serial != agent._route_serial:
				break

# @ace_hidden
## Plans the current route again when the body, on its way along the steps still ahead, crosses an
## area of the grid.
func _replan_through(area: Rect2i) -> void:
	if _path.is_empty() or host == null:
		return
	var from: Vector2 = host.global_position
	for index in range(_path_index, _path.size()):
		var step: NavWaypoint = _path[index]
		var portal: bool = step.action == "portal" or step.action == "portal_gradual"
		if area.has_point(step.cell) or (not portal and _sweeps_area(from, step.world, area, step.action == "walk")):
			_route(_path_goal.x, _path_goal.y, _goal_mode)
			return
		from = step.world

# @ace_hidden
## Whether the body's box, moved from one point to another, covers a cell of the area; a walk counts
## the ground under it too.
func _sweeps_area(from: Vector2, to: Vector2, area: Rect2i, walking: bool) -> bool:
	var half: Vector2 = _body_half_extents()
	var stride: float = maxf(minf(_tile_wide(), _tile_px()) * 0.5, 1.0)
	var steps: int = maxi(int(ceil(from.distance_to(to) / stride)), 1)
	var under: float = 3.0 if walking else -1.0
	for step in range(steps + 1):
		var at: Vector2 = from.lerp(to, float(step) / float(steps))
		var low: Vector2i = _world_to_cell(at - half + Vector2(1.0, 1.0))
		var high: Vector2i = _world_to_cell(at + Vector2(half.x - 1.0, half.y + under))
		if area.intersects(Rect2i(low, high - low + Vector2i.ONE)):
			return true
	return false

# @ace_hidden
## A new strategy or drop limit applies to the route under way too, not only to the next one. A
## patrol keeps its own rules.
func _replan_for_new_rules() -> void:
	if not _path.is_empty() and not _patrolling:
		_route(_path_goal.x, _path_goal.y, _goal_mode)

# @ace_hidden
## Whether a step still ahead has lost its link, as after a rebuild of the whole graph.
func _route_is_broken() -> bool:
	if _path.is_empty():
		return false
	if _path_index == 0 and not _nodes.has(_path[0].cell):
		return true
	for index in range(maxi(_path_index, 1), _path.size()):
		var step: NavWaypoint = _path[index]
		var from: Vector2i = _path[index - 1].cell
		# A long walk was shortened to its two ends: every cell between them must still be joined.
		if step.action == "walk" and from.y == step.cell.y and absi(step.cell.x - from.x) > 1:
			while from.x != step.cell.x:
				var next: Vector2i = from + Vector2i(signi(step.cell.x - from.x), 0)
				if not _has_edge(from, next):
					return true
				from = next
		elif not (_edges.get(from, []) as Array).any(func(edge: NavEdge) -> bool: return edge.to == step.cell and (edge.kind == step.action or (LEAP_KINDS.has(edge.kind) and LEAP_KINDS.has(step.action))) and edge.portal_id == step.portal_id and edge.ride_id == step.ride_id):
			return true
	return false

# @ace_hidden
## Marks one cell changed by Set Tile State, for the graph to be rebuilt around it.
func _mark_dirty(cell: Vector2i) -> void:
	var block: Vector2i = Vector2i(floori(float(cell.x) / DIRTY_BLOCK), floori(float(cell.y) / DIRTY_BLOCK))
	var one: Rect2i = Rect2i(cell, Vector2i.ONE)
	_dirty_blocks[block] = (_dirty_blocks[block] as Rect2i).merge(one) if _dirty_blocks.has(block) else one
	set_physics_process(true)

# @ace_hidden
## Carries on after Set Tile State: the cells of one marked block are read, then the links around
## them are made again a standing cell at a time until this tick's share of time is used. A node's
## links are swapped whole, and routes are checked once everything marked is done.
func _step_dirty_blocks() -> void:
	if (_dirty_blocks.is_empty() and _relink.is_empty()) or _nodes.is_empty() or _graph_building() or _dirty_frame == Engine.get_physics_frames():
		return
	_dirty_frame = Engine.get_physics_frames()
	var deadline: int = Time.get_ticks_usec() + int(RELINK_MS * 1000.0) if build_budget_ms > 0.0 else 0
	if not _dirty_blocks.is_empty():
		var block: Vector2i = _dirty_blocks.keys()[0]
		var area: Rect2i = _dirty_blocks[block]
		_dirty_blocks.erase(block)
		for cell: Vector2i in _update_cells(area):
			_relink[cell] = true
		_relink_areas.append(area.grow(1))
	if not _relink.is_empty():
		_begin_link_passes()
		while not _relink.is_empty() and not _build_timeup(deadline):
			var cell: Vector2i = _relink.keys().back()
			_relink.erase(cell)
			if not _nodes.has(cell):
				continue
			_keep_portal_links(cell)
			for link_pass in range(LINK_PASS_COUNT):
				if _link_pass_runs(link_pass):
					_link_cell(link_pass, cell)
		_note_link_makers(false)
	if _dirty_blocks.is_empty() and _relink.is_empty():
		var areas: Array[Rect2i] = []
		areas.assign(_relink_areas)
		_relink_areas.clear()
		_after_cells_changed(areas)

# @ace_hidden
## How many cells deep a fall may go: the Max Fall Distance in cells, or the whole map for no limit.
func _fall_cells() -> int:
	var tile: float = _tile_px()
	var cells: int = maxi(int(ceil(max_fall_distance / tile)), 1)
	if max_fall_distance < 0.0:
		var used: Rect2i = Rect2i()
		for cell in _states:
			used = Rect2i(cell, Vector2i.ONE) if used.size == Vector2i.ZERO else used.expand(cell)
		cells = maxi(used.size.y + 2, 1)
	return cells

# @ace_hidden
## Makes the links that leave the cells of a list: walk links, jump arcs, fall drops, double
## jumps, coyote jumps and fall-throughs. A region rebuild passes the nodes whose reach touches the
## changed area; a whole build goes through the same passes a few cells at a time.
func _build_links(scope: Array) -> void:
	_begin_link_passes()
	for link_pass in range(LINK_PASS_COUNT):
		if not _link_pass_runs(link_pass):
			continue
		for cell: Vector2i in scope:
			_link_cell(link_pass, cell)
	_note_link_makers(false)

# @ace_hidden
## Works out what every link pass reads: the cell size, the jump reach, how deep a fall may go and
## which of the optional passes (double jump, coyote jump) run at all.
func _begin_links(tall: int = 0) -> void:
	_link_tall = tall if tall > 0 else _graph_headroom()
	_link_tile = _tile_px()
	_link_wide = _tile_wide()
	_link_reach_px = _jump_reach_px()
	_link_reach = _jump_reach_cells()
	_link_fall = _fall_cells()
	_link_double = _double_jump_ready()
	_link_double_reach = Vector2i(maxi(int(_link_reach_px.x * 1.7 / _link_wide), 1), maxi(int(_link_reach_px.y * 2.0 / _link_tile), 1))
	_link_coyote_cells = 0
	# Run off a ledge for half the coyote window, then leap - the extra run reaches gaps a
	# standing takeoff cannot. Never with Ledge Restriction (it never runs off).
	_link_coyote_ticks = 0
	if _coyote_window() > 0.0 and not ledge_restriction:
		var run_on: float = _run_speed() * _coyote_leap_after()
		var cells: int = int((_link_reach_px.x + run_on) / _link_wide)
		if cells > _link_reach.x:
			# A flown coyote jump decides for itself; its count only bounds how far one is looked for.
			_link_coyote_cells = cells + (1 if _jumps_are_flown() else 0)
			if _jumps_are_flown():
				_link_coyote_ticks = ceili(_coyote_leap_after() * 60.0 - 0.001)
	# The numbers a flown jump uses: the movement sibling's own, or the fallback driver's.
	var movement: Node = _find_movement()
	_link_fly = _jumps_are_flown()
	_link_slot_stride = _link_reach.y + _link_fall + 1
	_link_can_land.resize((_link_reach.x * 2 + 1) * _link_slot_stride)
	_link_can_land.fill(0)
	_link_speed = _run_speed()
	_link_gravity = _drive_gravity()
	_link_accel = 0.0
	_link_decel = 0.0
	_link_fall_cap = 1000.0
	_link_cut = 0.45
	_link_variable = variable_jump
	if movement != null:
		_link_jump = absf(float(movement.get("jump_velocity"))) if movement.get("jump_velocity") != null else absf(fallback_jump_velocity)
		if movement.get("acceleration") != null:
			_link_accel = maxf(float(movement.get("acceleration")), 0.0)
		if movement.get("deceleration") != null:
			_link_decel = maxf(float(movement.get("deceleration")), 0.0)
		if movement.get("max_fall_speed") != null:
			_link_fall_cap = float(movement.get("max_fall_speed"))
		if movement.get("jump_cut_factor") != null:
			_link_cut = float(movement.get("jump_cut_factor"))
		_link_variable = variable_jump and movement.has_method("jump_released") and movement.get("variable_jump_height") != false
	else:
		_link_jump = absf(fallback_jump_velocity)
	_link_body_half = _body_half_extents()
	# How long a runway it takes to reach full speed; a body that gets there at once needs none.
	_link_run_cap = 0
	if run_up_jumps and _link_accel > 0.0:
		_link_run_cap = clampi(int(ceil(_link_speed * _link_speed / (2.0 * _link_accel) / _link_wide)), 0, RUN_UP_CELLS)
	# Flights depend on these numbers only, so every agent and every rebuild with the same ones shares the table.
	var signature: String = "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [_link_wide, _link_tile, _link_speed, _link_accel, _link_decel, _link_gravity, _link_jump, _link_fall_cap, _link_cut, _link_variable, _link_body_half, _link_run_cap, _link_coyote_ticks]
	_link_signature = "%s|%s|%s|%s" % [signature, _link_double, _link_coyote_cells, _link_tall]
	if not _flight_tables.has(signature):
		if _flight_tables.size() >= FLIGHT_TABLES_KEPT:
			_flight_tables.clear()
		_flight_tables[signature] = {}
	_flights = _flight_tables[signature]

# @ace_hidden
## Half the width and height of the host body in pixels: its collision shapes, or a body a little
## smaller than a cell when it has none.
func _body_half_extents() -> Vector2:
	var size: Vector2 = _cell_size()
	if host != null and not host.find_children("*", "CollisionShape2D", true, false).is_empty():
		var bounds: Rect2 = _own_box(host)
		return Vector2(maxf(bounds.size.x * 0.5, 1.0), maxf(bounds.size.y * 0.5, 1.0))
	return Vector2(size.x * 0.35, size.y * 0.45)

# @ace_hidden
## Whether a link pass has anything to do with the settings read by Begin Links.
func _link_pass_runs(link_pass: int) -> bool:
	if link_pass == LINK_PASS_DOUBLE_JUMP:
		return _link_double
	if link_pass == LINK_PASS_COYOTE:
		return _link_coyote_cells > 0
	if link_pass == LINK_PASS_MATES:
		return not _link_mates.is_empty()
	return true

# @ace_hidden
## Moves a build on to the next link pass that has anything to do.
func _advance_link_pass() -> void:
	_build_cursor = 0
	_build_pass += 1
	while _build_pass < LINK_PASS_COUNT and not _link_pass_runs(_build_pass):
		_build_pass += 1

# @ace_hidden
## Makes the links one pass makes out of one cell.
func _link_cell(link_pass: int, cell: Vector2i) -> void:
	if link_pass == LINK_PASS_WALK:
		# WALK links: neighbours one cell over, up to one step up/down - stairs and slopes
		# included, at plain euclidean cost so ramps beat jumps in the router.
		for dx in [-1, 1]:
			for dy in [-1, 0, 1]:
				var to: Vector2i = cell + Vector2i(dx, dy)
				if _nodes.has(to) and _step_fits(cell, to, _link_tall):
					_add_edge(cell, to, "walk", Vector2(float(dx), float(dy)).length())
	elif link_pass == LINK_PASS_JUMP:
		# JUMP arcs + FALL drops within the derived reach, clearance-checked coarsely. A drop
		# treats a jump-through platform in its way as a floor (it would land there).
		for dx in range(-_link_reach.x, _link_reach.x + 1):
			for dy in range(-_link_reach.y, _link_fall + 1):
				if absi(dx) <= 1 and absi(dy) <= 1:
					continue
				var to: Vector2i = cell + Vector2i(dx, dy)
				if not _nodes.has(to):
					continue
				var kind: String = "fall" if dy > 0 and absi(dx) <= 2 else "jump"
				# A drop is a walk off the edge, judged by the chord. A jump is flown with the
				# movement's own numbers, from a standstill or from the running start it has room for.
				var plan: Vector3i = Vector3i.ZERO
				if kind == "jump" and _link_fly:
					plan = _jump_plan(cell, dx, dy)
					if plan.x < 0:
						continue
				elif not _arc_clear(cell, to, _blocking_down if dy > 0 else _blocking, kind == "fall"):
					continue
				var span: float = Vector2(float(dx), float(dy)).length()
				var link: NavEdge = _add_edge(cell, to, kind, span * (1.5 if kind == "jump" else 1.1) + float(plan.x) * 0.25 + float(plan.z) * LINK_SCRAPE_COST)
				link.run_up = plan.x
				link.hold_jump = plan.y == 1
	elif link_pass == LINK_PASS_DOUBLE_JUMP:
		# DOUBLE JUMP links: a sibling with two jumps reaches about twice as high and 1.7x as far;
		# only targets no single link reaches get one. Each is flown, unless the jump box was set by
		# hand, which is believed.
		for dx in range(-_link_double_reach.x, _link_double_reach.x + 1):
			for dy in range(-_link_double_reach.y, _link_fall + 1):
				if absi(dx) <= _link_reach.x and dy >= -_link_reach.y:
					continue
				var to: Vector2i = cell + Vector2i(dx, dy)
				if not _nodes.has(to) or _has_edge(cell, to):
					continue
				var plan: Vector3i = Vector3i.ZERO
				if _link_fly:
					plan = _air_plan(cell, dx, dy, FLIGHT_DOUBLE)
					if plan.x < 0:
						continue
				elif not _arc_clear(cell, to, _blocking_down if dy > 0 else _blocking):
					continue
				var link: NavEdge = _add_edge(cell, to, "double_jump", Vector2(float(dx), float(dy)).length() * 1.8 + float(plan.x) * 0.25 + float(plan.z) * LINK_SCRAPE_COST)
				link.run_up = plan.x
				link.hold_jump = plan.y == 1
	elif link_pass == LINK_PASS_COYOTE:
		# COYOTE JUMP links: only from a ledge, only in the direction of its drop.
		for direction in [-1, 1]:
			if not _is_ledge_toward(cell, direction):
				continue
			for distance in range(_link_reach.x + 1, _link_coyote_cells + 1):
				for dy in range(-_link_reach.y if _link_fly else -(_link_reach.y - 1), _link_fall + 1):
					var to: Vector2i = cell + Vector2i(direction * distance, dy)
					if not _nodes.has(to) or _has_edge(cell, to):
						continue
					var plan: Vector3i = Vector3i.ZERO
					if _link_fly:
						plan = _air_plan(cell, direction * distance, dy, FLIGHT_COYOTE)
						if plan.x < 0:
							continue
					elif not _arc_clear(cell, to, _blocking_down if dy > 0 else _blocking):
						continue
					var link: NavEdge = _add_edge(cell, to, "coyote_jump", Vector2(float(distance), float(dy)).length() * 1.6 + float(plan.z) * LINK_SCRAPE_COST)
					link.hold_jump = plan.y == 1
	elif link_pass == LINK_PASS_MATES:
		for mate_id: int in _link_mates:
			var mate: PlatformerPathfinding = instance_from_id(mate_id) as PlatformerPathfinding if is_instance_id_valid(mate_id) else null
			if mate != null and mate.host != null:
				mate._link_own_leaps(cell)
	else:
		# FALL-THROUGH drops: standing on a jump-through platform, drop straight down to the first
		# node below it.
		if not _is_jump_thru_state(str(_states.get(cell + Vector2i(0, 1), ""))):
			return
		for depth in range(1, _link_fall + 2):
			var below: Vector2i = cell + Vector2i(0, depth)
			if _blocking.has(below):
				break
			if _nodes.has(below) and depth > 1:
				_add_edge(cell, below, "fall_through", float(depth) * 1.1)
				break

# @ace_hidden
## Whether every solid cell a flight passes through belongs to the face of the ledge it climbs:
## on the landing's side, below the landing, solid all the way up to the floor it lands on, and met
## from the side. A ceiling, anything sticking out over the way up, and the underside of a thin
## ledge the body comes up beneath are none of those.
func _only_meets_the_wall(cell: Vector2i, dx: int, dy: int, flight: Dictionary) -> bool:
	if dx == 0 or dy >= 0:
		return false
	for offset: Vector2i in (flight["swept"] as Array):
		if not _blocking.has(cell + offset):
			continue
		if offset.y <= dy or signi(offset.x) != signi(dx):
			return false
		for row in range(dy + 1, offset.y):
			if not _blocking.has(cell + Vector2i(offset.x, row)):
				return false
		# Free where the body first reaches this column: it goes in under the ledge and hits its head.
		# A column it only passes close to is never met.
		var beside: Vector2i = (flight["enters"] as Dictionary).get(offset.x, Vector2i(offset.y, offset.y))
		if offset.y < beside.x and not range(beside.x, beside.y + 1).any(func(row: int) -> bool: return _blocking.has(cell + Vector2i(offset.x, row))):
			return false
	for offset: Vector2i in (flight["tops"] as Array):
		if _blocking_down.has(cell + offset):
			return false
	return true

# @ace_hidden
## Whether a jump of this size lands for any running start and either way of letting go of the
## button: LANDING_NEVER, or LANDING_SOMETIMES. (More run than the ground behind a takeoff has
## room for is counted, so this only rules out jumps that can never be made.)
func _work_out_landing(dx: int, dy: int) -> int:
	for run in range(_link_run_cap + 1):
		for hold in range(2):
			if hold == 1 and not _link_variable:
				continue
			if bool(_flight(dx, dy, run, hold == 1)["lands"]):
				return LANDING_SOMETIMES
	return LANDING_NEVER

# @ace_hidden
## How many cells of walkable ground there are behind a takeoff cell, away from the landing, up to
## the longest running start a jump may ask for.
func _runway_cells(cell: Vector2i, dx: int) -> int:
	var runway: int = 0
	if dx != 0 and _link_run_cap > 0:
		var behind: int = -signi(dx)
		while runway < _link_run_cap and _nodes.has(cell + Vector2i(behind * (runway + 1), 0)):
			runway += 1
	return runway

# @ace_hidden
## Whether the tiles around a takeoff cell leave a flown jump alone: no solid cell in the way of
## the body, and no platform to land on before the one the jump is aimed at.
func _flight_clear(cell: Vector2i, flight: Dictionary) -> bool:
	for offset: Vector2i in (flight["swept"] as Array):
		if _blocking.has(cell + offset):
			return false
	for offset: Vector2i in (flight["tops"] as Array):
		if _blocking_down.has(cell + offset):
			return false
	return true

# @ace_hidden
## Flies one jump over empty air with the numbers the movement sibling really uses (or the fallback
## driver's): the body leaves the middle of a cell with `run` cells of running start behind it and
## steers at the middle of the landing cell the way the drive does (a full push until it is within
## 24 px, then easing off), the jump letting go early when the drive would (unless `hold` keeps the
## button down all the way). Returns whether it lands over the landing cell, the cells the body
## passed through (relative to the takeoff cell) and the cells whose top it came down through on
## the way. A double jump presses again in the first tick the body no longer rises; a coyote jump
## first runs off the ledge at full speed, falling, and leaps after its share of the coyote window.
## The flight does not depend on the level, so every jump of the same size and kind shares one.
func _flight(dx: int, dy: int, run: int, hold: bool, style: int = FLIGHT_JUMP) -> Dictionary:
	var key: Vector3i = Vector3i(dx, dy, run * 2 + (1 if hold else 0) + style * 1000)
	if _flights.has(key):
		return _flights[key]
	var tile: float = _link_tile
	var wide: float = _link_wide
	# What no flight can do, whatever the numbers: climb past the top of the jump, or cross more
	# ground than top speed covers in the air time that climb leaves. Worked out in one line each,
	# so a jump that is out of reach costs nothing to rule out.
	var rises: float = 2.0 if style == FLIGHT_DOUBLE else 1.0
	var apex: float = rises * _link_jump * _link_jump / (2.0 * _link_gravity)
	var air_time: float = rises * _link_jump / _link_gravity + sqrt(maxf(2.0 * (apex + float(dy) * tile) / _link_gravity, 0.0))
	var head_start: float = 0.0
	if style == FLIGHT_COYOTE:
		head_start = wide * 0.5 + _link_body_half.x + FLIGHT_MARGIN + _link_speed * float(_link_coyote_ticks) / 60.0
	if float(-dy) * tile >= apex or absf(float(dx)) * wide - wide * 0.5 > _link_speed * air_time + head_start:
		_flights[key] = FLIGHT_NEVER
		return FLIGHT_NEVER
	var half: Vector2 = _link_body_half
	var step: float = 1.0 / 60.0
	var side: float = float(signi(dx))
	var vx: float = 0.0
	if run > 0 and side != 0.0:
		vx = side * (_link_speed if _link_accel <= 0.0 else minf(_link_speed, sqrt(2.0 * _link_accel * float(run) * wide)))
	var vy: float = -_link_jump
	var pos: Vector2 = Vector2(0.0, tile * 0.5 - half.y)
	var target: Vector2 = Vector2(float(dx) * wide, float(dy) * tile)
	var land_y: float = target.y + tile * 0.5
	# The drive lets go of the jump when the upward speed left is just what the climb still needs.
	var release: float = 0.0
	if _link_variable and not hold:
		release = sqrt(2.0 * _link_gravity * (maxf(pos.y - target.y, 0.0) + 20.0))
		if release >= _link_jump * 0.85:
			release = 0.0
	var released: bool = false
	var trace: PackedVector2Array = PackedVector2Array()
	if style == FLIGHT_COYOTE and side != 0.0:
		# Off the ledge at full speed, falling until the leap. It starts with the whole body past the edge.
		pos.x = side * (wide * 0.5 + half.x + FLIGHT_MARGIN)
		vx = side * _link_speed
		var fall: float = 0.0
		for tick in range(_link_coyote_ticks):
			fall = minf(fall + _link_gravity * step, _link_fall_cap)
			pos += Vector2(vx, fall) * step
			trace.append(pos)
	var again: bool = style == FLIGHT_DOUBLE
	var lands: bool = false
	var feet: float = pos.y + half.y
	var give_up_y: float = maxf(land_y, tile * 0.5) + tile
	for tick in range(FLIGHT_TICKS):
		if again and vy >= 0.0:
			again = false
			vy = -_link_jump
		var gap: float = target.x - pos.x
		var axis: float = clampf(gap / 24.0, -1.0, 1.0) if absf(gap) > 2.0 else 0.0
		if _link_accel <= 0.0:
			vx = axis * _link_speed
		else:
			vx = move_toward(vx, axis * _link_speed, (_link_accel if axis != 0.0 else _link_decel) * step)
		vy = minf(vy + _link_gravity * step, _link_fall_cap)
		if release > 0.0 and not released and vy < 0.0 and absf(vy) <= release:
			released = true
			vy *= _link_cut
		pos += Vector2(vx, vy) * step
		var new_feet: float = pos.y + half.y
		if vy > 0.0 and feet < land_y and new_feet >= land_y:
			# Down through the landing line: it comes to rest here, over the landing cell or not.
			pos.y = land_y - half.y
			lands = absf(pos.x - target.x) <= wide * 0.5
			trace.append(pos)
			break
		trace.append(pos)
		if vy > 0.0 and new_feet > give_up_y:
			break
		feet = new_feet
	if not lands:
		_flights[key] = FLIGHT_NEVER
		return FLIGHT_NEVER
	var swept: Dictionary = {}
	# The rows the body is level with when it first reaches each column.
	var enters: Dictionary = {}
	var tops: Dictionary = {}
	var before: float = tile * 0.5
	for index in range(trace.size()):
		var at: Vector2 = trace[index]
		_flight_cells(at, half, Vector2(wide, tile), swept, enters)
		var after: float = at.y + half.y
		if after > before and index < trace.size() - 1:
			# Any cell top the feet pass on the way down is a platform it would stop on.
			var first_column: int = floori((at.x - half.x - FLIGHT_MARGIN) / wide + 0.5)
			var last_column: int = floori((at.x + half.x + FLIGHT_MARGIN) / wide + 0.5)
			for row in range(floori(before / tile + 0.5) + 1, floori(after / tile + 0.5) + 1):
				for column in range(first_column, last_column + 1):
					tops[Vector2i(column, row)] = true
		before = after
	# A few of the body's places, for judging the flight against hazards.
	# Every fourth tick, closer together for a body so small that it would skip over something.
	var stride: int = clampi(int(minf(half.x, half.y) * 2.0 / maxf(maxf(_link_jump, _link_speed) * step, 1.0)), 1, 4)
	var places: PackedVector2Array = PackedVector2Array()
	for index in range(0, trace.size(), stride):
		places.append(trace[index])
	places.append(trace[trace.size() - 1])
	var bounds: Rect2 = Rect2(places[0] - half, half * 2.0)
	for place: Vector2 in places:
		bounds = bounds.merge(Rect2(place - half, half * 2.0))
	var result: Dictionary = {"lands": true, "swept": swept.keys(), "enters": enters, "tops": tops.keys(), "trace": places, "half": half, "bounds": bounds}
	_flights[key] = result
	return result

# @ace_hidden
## Adds the cells the body overlaps at a position to a set (drawn in by the skin, so resting against a wall is not hitting it),
## and notes the rows it is level with in every column it reaches for the first time.
func _flight_cells(pos: Vector2, half: Vector2, size: Vector2, into: Dictionary, enters: Dictionary) -> void:
	var first_column: int = floori((pos.x - half.x - FLIGHT_MARGIN) / size.x + 0.5)
	var last_column: int = floori((pos.x + half.x + FLIGHT_MARGIN) / size.x + 0.5)
	var first_row: int = floori((pos.y - half.y - FLIGHT_MARGIN) / size.y + 0.5)
	var last_row: int = floori((pos.y + half.y - FLIGHT_SKIN) / size.y + 0.5)
	for row in range(first_row, last_row + 1):
		for column in range(first_column, last_column + 1):
			into[Vector2i(column, row)] = true
	# Contact is with the body itself, and a head a few pixels short of a ledge's side slides up past it.
	for column in range(floori((pos.x - half.x) / size.x + 0.5), floori((pos.x + half.x) / size.x + 0.5) + 1):
		if not enters.has(column):
			enters[column] = Vector2i(floori((pos.y - half.y - FLIGHT_MARGIN - FLIGHT_SKIN) / size.y + 0.5), last_row)

# @ace_hidden
## True when a build step has used up its share of the frame (a zero deadline means no limit).
func _build_timeup(deadline: int) -> bool:
	return deadline > 0 and Time.get_ticks_usec() >= deadline

# @ace_hidden
## Starts reading one build step: which list it walks and from where.
func _enter_build_phase(phase: int) -> void:
	_build_phase = phase
	_build_cursor = 0
	_build_pass = 0
	if phase == BUILD_BODIES:
		_build_list = _body_states.keys()
	elif phase == BUILD_OVERRIDES:
		_build_list = _tile_overrides.keys()
	elif phase == BUILD_BLOCKING or phase == BUILD_NODES:
		_build_list = _build_keys
	elif phase == BUILD_LINKS:
		_build_list = _build_nodes
		_begin_link_passes()
		_build_pass = -1
		_advance_link_pass()
	else:
		_build_list = []

# @ace_hidden
## Runs the running build step for as long as the deadline allows (a zero deadline means no limit);
## true when the step has walked its whole list. At least one cell is handled per call, so a build
## always moves forward.
func _run_build_phase(deadline: int) -> bool:
	var handled: int = 0
	var phase: int = _build_phase
	if phase == BUILD_SCAN:
		var total: int = _build_tiles.size()
		var layers: Array[TileMapLayer] = _read_layers()
		while _build_cursor < total:
			var scanned: Vector2i = _build_tiles[_build_cursor]
			_build_cursor += 1
			var painted: String = _painted_state(scanned, layers)
			if painted != "":
				_states[scanned] = painted
				_build_keys.append(scanned)
			handled += 1
			if handled % 64 == 0 and _build_timeup(deadline):
				return _build_cursor >= total
		return true
	if phase == BUILD_LINKS:
		var count: int = _build_list.size()
		while _build_pass < LINK_PASS_COUNT:
			while _build_cursor < count:
				_link_cell(_build_pass, _build_list[_build_cursor])
				_build_cursor += 1
				if _build_timeup(deadline):
					if _build_cursor >= count:
						_advance_link_pass()
					return _build_pass >= LINK_PASS_COUNT
			_advance_link_pass()
			if _build_pass < LINK_PASS_COUNT and _build_timeup(deadline):
				return false
		return true
	var size: int = _build_list.size()
	while _build_cursor < size:
		var cell: Vector2i = _build_list[_build_cursor]
		_build_cursor += 1
		if phase == BUILD_BODIES:
			if not _states.has(cell):
				_build_keys.append(cell)
			_states[cell] = _body_states[cell]
		elif phase == BUILD_OVERRIDES:
			if str(_tile_overrides[cell]) == "clear":
				_states.erase(cell)
			else:
				if not _states.has(cell):
					_build_keys.append(cell)
				_states[cell] = _tile_overrides[cell]
		elif phase == BUILD_BLOCKING:
			if _states.has(cell):
				if _blocks_state(str(_states[cell])):
					_blocking[cell] = true
				_blocking_down[cell] = true
		elif phase == BUILD_NODES:
			if _states.has(cell):
				var stand: Vector2i = cell + Vector2i(0, -1)
				if not _blocking.has(stand) and _fits(stand, _graph_headroom()):
					_add_node(stand)
					_build_nodes.append(stand)
		handled += 1
		if handled % 64 == 0 and _build_timeup(deadline):
			return _build_cursor >= size
	return true

# @ace_hidden
## Runs the graph build for up to `budget_ms` milliseconds (0 or less = to the end); true when the
## graph is finished.
func _step_build(budget_ms: float) -> bool:
	var deadline: int = 0
	if budget_ms > 0.0:
		deadline = Time.get_ticks_usec() + maxi(int(budget_ms * 1000.0), 1)
	while _build_phase != BUILD_DONE:
		if not _run_build_phase(deadline):
			return false
		_enter_build_phase(_build_phase + 1)
		if _build_phase != BUILD_DONE and _build_timeup(deadline):
			return false
	return true

# @ace_hidden
## Debug Log's line after a build: how many parts of the map cannot reach each other, the five largest.
func _print_region_count() -> void:
	var regions: Array = _separate_regions()
	var sizes: PackedStringArray = PackedStringArray()
	for index in range(mini(regions.size(), 5)):
		sizes.append(str((regions[index] as Array).size()))
	print("[PlatformerPathfinding] graph built: %d separate region(s), largest first: %s nodes%s" % [regions.size(), ", ".join(sizes), "" if regions.size() <= 5 else ", ..."])

# @ace_hidden
## Whether the graph is still being built, by this agent or by another one on the same map tag. A
## builder that was freed half way leaves a half-made graph, which this agent then builds again.
func _graph_building() -> bool:
	if _build_active:
		return true
	if map_tag == "":
		return false
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap
	if shared == null or not shared.building:
		return false
	if is_instance_id_valid(shared.builder_id):
		return true
	shared.building = false
	if _has_grid():
		regenerate_nav_graph()
	else:
		shared.nodes.clear()
		shared.edges.clear()
	return _build_active

# @ace_hidden
## Gets a build ready over the map as it stands now, from nothing: a build that was running is
## dropped and the graph is empty. Nothing is built yet.
func _begin_build() -> void:
	_nodes.clear()
	_edges.clear()
	_states.clear()
	_blocking.clear()
	_blocking_down.clear()
	_dirty_blocks.clear()
	_relink.clear()
	_relink_areas.clear()
	_watch_ready = false
	_build_keys = []
	_build_nodes = []
	_build_tiles.clear()
	_build_tiles.assign(_painted_cells(_read_layers()))
	_build_active = true
	_build_waiting = false
	_built_headroom = _headroom_cells()
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
	if shared != null:
		shared.headroom = mini(shared.headroom, _built_headroom) if shared.headroom > 0 else _built_headroom
		shared.building = true
		shared.builder_id = get_instance_id()
	_enter_build_phase(BUILD_SCAN)

# @ace_hidden
## Builds the graph over the map as it stands now. The first part runs in this call (the whole graph
## when it fits the frame budget, or when this agent is not in a scene tree to carry on in); the rest
## continues a few milliseconds per physics frame.
func _start_build() -> void:
	_begin_build()
	var sliced: bool = build_budget_ms > 0.0 and is_inside_tree()
	if _step_build(build_budget_ms if sliced else 0.0):
		_finish_build()
	else:
		_wake()

# @ace_hidden
## Drops a build that is running, leaving the graph as it is.
func _abandon_build() -> void:
	_build_active = false
	_build_waiting = false
	_build_phase = BUILD_DONE
	_build_keys = []
	_build_nodes = []
	_build_list = []
	_build_tiles.clear()
	_after_build = Callable()
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
	if shared != null and shared.builder_id == get_instance_id():
		shared.building = false

# @ace_hidden
## The graph is made: put back the portals and moving platforms, draw it, tell the sheet, and run
## the request that was waiting for it.
func _finish_build() -> void:
	_map_revision += 1
	_build_active = false
	_build_keys = []
	_build_nodes = []
	_build_list = []
	_build_tiles.clear()
	var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
	if shared != null and shared.builder_id == get_instance_id():
		shared.building = false
	# What these links were made with, for the agents that jump differently.
	_note_link_makers(true)
	# Registered portals and moving platforms survive every rebuild.
	for portal in _portals:
		_apply_portal(portal)
	for ride in _moving_platforms:
		_apply_moving_platform(ride)
	_refresh_graph_overlay()
	if debug_log:
		_print_region_count()
	# Routes whose links are gone are planned again, within Max Paths Per Tick.
	var agents: Array[PlatformerPathfinding] = _other_agents()
	agents.append(self)
	for agent in agents:
		if not agent._path_pending and agent._route_is_broken():
			agent._pending_goal = agent._path_goal
			agent._pending_goal_mode = agent._goal_mode
			agent._path_pending = true
	nav_graph_built.emit()
	var waiting: Callable = _after_build
	_after_build = Callable()
	if waiting.is_valid():
		waiting.call()

# @ace_hidden
## How far along the running build is, from 0 to 1: each step has a share of the whole, and the link
## passes (nearly all of the work) are counted pass by pass.
func _build_fraction() -> float:
	if not _build_active:
		return 1.0
	var shares: Array[float] = [0.08, 0.01, 0.01, 0.03, 0.03, 0.84]
	var done: float = 0.0
	for phase in range(mini(_build_phase, BUILD_LINKS)):
		done += shares[phase]
	if _build_phase == BUILD_LINKS:
		var passes: int = 0
		var passed: int = 0
		for link_pass in range(LINK_PASS_COUNT):
			if _link_pass_runs(link_pass):
				passes += 1
				if link_pass < _build_pass:
					passed += 1
		var within: float = float(_build_cursor) / float(maxi(_build_list.size(), 1))
		done += shares[BUILD_LINKS] * (float(passed) + within) / float(maxi(passes, 1))
	elif _build_phase < BUILD_LINKS:
		var size: int = _build_tiles.size() if _build_phase == BUILD_SCAN else _build_list.size()
		done += shares[_build_phase] * float(_build_cursor) / float(maxi(size, 1))
	return clampf(done, 0.0, 1.0)

# @ace_hidden
## Carries a running build on by one frame's share, and tells a sheet whose agent was waiting for
## another agent's build that the graph it asked for is there.
func _step_graph_build() -> void:
	if _build_active:
		var shared: NavSharedMap = _shared_maps.get(map_tag, null) as NavSharedMap if map_tag != "" else null
		if shared != null and shared.builder_id != get_instance_id():
			# Another agent on this map tag started the build over: it is theirs now.
			var kept: Callable = _after_build
			_abandon_build()
			_after_build = kept
			_build_waiting = true
			return
		if _step_build(build_budget_ms):
			_finish_build()
		return
	if _build_waiting and not _graph_building():
		_build_waiting = false
		_refresh_graph_overlay()
		nav_graph_built.emit()
		var waiting: Callable = _after_build
		_after_build = Callable()
		if waiting.is_valid():
			waiting.call()

# Platformer pathfinding: attach as a SIBLING of PlatformerMovement under a CharacterBody2D. Build Nav Graph from your TileMapLayer once, then Find Path To - the behavior derives jump reach from the movement pack and drives it through the ai_move_axis seam. Stairs and tile slopes walk (adjacent cells one step up/down are WALK links); gaps and ledges route through jump, double jump and coyote jump arcs, fall drops, fall-through drops off one-way platforms, portals and moving platforms.
