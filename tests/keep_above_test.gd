# Godot EventSheets - a control kept above an object, and UI positions on a moved CanvasLayer.
#
# Keep Above and the three UI position expressions only mean something in a scene tree with cameras and
# canvas layers, so keep_above_probe.gd plays them in a process of its own and this file holds what it
# said. The second half is the file side: the new expressions keep their variables, and a hand-written
# projection line opens and saves byte for byte.
extends RefCounted

const SUPPORT := preload("res://tests/support.gd")

const TEST_NAME: String = "keep_above"
const PROBE: String = "res://tests/keep_above_probe.gd"
const PREFIX: String = "keep_above_probe "

const MOMENTS: PackedStringArray = [
	"nothing kept: kept=0 connected=false",
	"2D on the spot: true kept=1 connected=true",
	"2D moved, new offset: true kept=1 connected=true",
	"inside a container: true",
	"above a control: true",
	"object out of the tree: visible=true kept=1 connected=true",
	"object back: true",
	"stopped while hidden by both: visible=false kept=0 connected=false",
	"3D on the spot: true",
	"3D behind the camera: visible=true stayed=true",
	"3D back: true",
	"a control freed: kept=1 connected=true",
	"the object freed: visible=false kept=0 connected=false",
	"the kit freed alone: visible=true drawing=true",
	"its object hidden: visible=true drawing=false",
	"the kit freed while its object is hidden: visible=true drawing=true",
	"an enemy freed with its own kit: visible=false drawing=false",
	"the bar over the next enemy: visible=true drawing=true",
	"a level freed with its kit and enemy: visible=false drawing=false",
	"the kit freed just before its object: visible=false drawing=false",
	"a bar freed with its own kit: still connected=0",
	"expressions: for_ui=true under=true for_ui_3d=true",
	"expressions: for_ui=true under=true for_ui_3d=true",
	"expressions: for_ui=true under=true for_ui_3d=true",
	"screen point in 3D: true",
	"no camera: (0.0, 0.0, 0.0) (0.0, 0.0)",
	"finished",
]

## Godot draws a layer whose Follow Viewport Scale is not 1 somewhere else than it reports, so each row
## that places a control says to leave it at 1.
const FOLLOW_LIMIT: String = "On a CanvasLayer that follows the view, leave Follow Viewport Scale at 1."

const HAND_WRITTEN: String = "extends Node3D\n\n\nfunc _process(_delta: float) -> void:\n\tvar cam: Camera3D = get_viewport().get_camera_3d()\n\tvar at: Vector2 = get_viewport().get_mouse_position()\n\tglobal_position = cam.project_position(at, 12.0)\n\t$Bar.global_position = ($Bar.get_canvas_transform().affine_inverse() * (get_viewport().get_canvas_transform() * Vector2.ZERO))\n\t$HudKitBehavior.keep_above($Bar, self, Vector2(0, -40))\n\t$HudKitBehavior.stop_keeping_above($Bar)\n"


static func run() -> bool:
	var output: Array = []
	OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--audio-driver", "Dummy", "--path",
		ProjectSettings.globalize_path("res://"), "--script", PROBE]), output, true)
	var said: PackedStringArray = PackedStringArray()
	var wrong: PackedStringArray = PackedStringArray()
	for line: String in "\n".join(output).split("\n"):
		if line.begins_with(PREFIX):
			said.append(line.trim_prefix(PREFIX).strip_edges())
		elif line.contains("SCRIPT ERROR") or line.begins_with("ERROR:"):
			wrong.append(line.strip_edges())
	var silent: PackedStringArray = PackedStringArray()
	for descriptor: ACEDescriptor in EventForgeSpatialACEs.get_descriptors():
		if descriptor.ace_id in ["WorldPointForUI", "WorldPointForUI3D", "WorldPointUnderUI"] and not descriptor.description.contains(FOLLOW_LIMIT):
			silent.append(descriptor.ace_id)
	if not FileAccess.get_file_as_string("res://eventsheet_addons/hud_kit/hud_kit_behavior.gd").contains(FOLLOW_LIMIT):
		silent.append("keep_above")
	return SUPPORT.pins(TEST_NAME, [
		["rows that place a control name the Follow Viewport Scale they need", ", ".join(silent), ""],
		["the scene raises no error", "\n".join(wrong), ""],
		["keep above and the UI positions, moment by moment", "\n".join(said), "\n".join(MOMENTS)],
		["hand-written projection lines save byte for byte", SUPPORT.reemit(HAND_WRITTEN, SUPPORT.own_path("keep_above_hand_written.gd")), HAND_WRITTEN],
	])
