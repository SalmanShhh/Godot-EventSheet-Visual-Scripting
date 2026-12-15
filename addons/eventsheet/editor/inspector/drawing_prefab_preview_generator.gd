# Godot EventSheets - DrawingPrefabResource thumbnail generator (editor-only).
#
# Gives a DrawingPrefabResource `.tres` a real thumbnail of its composed drawing wherever the editor shows
# resource previews: the FileSystem dock, the resource picker on a Draw Prefab action, and quick-open. So
# you can pick the right prefab by its PICTURE, not its filename. Runs off the main thread, so it renders
# through the tree-free software rasterizer (a SubViewport would crash here). Cosmetic only.
@tool
class_name EventSheetDrawingPrefabPreviewGenerator
extends EditorResourcePreviewGenerator

## The prefab resource is recognised by its script path, never by its class name. The class lives in a
## pack, and a project without that pack installed has no such name to resolve: naming it here made
## this file fail to compile, which took the plugin's start-up down with it.
const PREFAB_SCRIPT_SUFFIX: String = "drawing_prefab_resource/drawing_prefab_resource.gd"
## The class a drawing's file names in its first line (`script_class="DrawingPrefabResource"`).
const PREFAB_CLASS: String = "DrawingPrefabResource"


## Godot asks a generator about the BUILT-IN class of what it is previewing, and a drawing is a Resource with a script on
## it, so that class is "Resource", never the script's own name: asking for "DrawingPrefabResource" alone meant no
## drawing was ever offered to this generator and the dock showed the plain file icon. Every Resource is offered here, the
## files are told apart by their first line (without loading them) and any other resource is answered with nothing, so the
## next generator draws it as it always did.
func _handles(type: String) -> bool:
	return offers(type)


## Whether a kind of resource, as the editor names it, is offered to this generator. Pure, so the suite can pin it.
static func offers(type: String) -> bool:
	return type == "Resource" or type == PREFAB_CLASS


## Whether the first line of a text resource names the drawing class.
static func names_drawing(first_line: String) -> bool:
	return first_line.contains("script_class=\"%s\"" % PREFAB_CLASS)


func _can_generate_small_preview() -> bool:
	return true


## A file in the dock: a text resource that does not name the drawing class is passed over without being loaded.
func _generate_from_path(path: String, size: Vector2i, metadata: Dictionary) -> Texture2D:
	if path.get_extension().to_lower() == "tres":
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null or not names_drawing(file.get_line()):
			return null
	var resource: Resource = ResourceLoader.load(path)
	return _generate(resource, size, metadata) if resource != null else null


func _generate(resource: Resource, size: Vector2i, _metadata: Dictionary) -> Texture2D:
	var script: Script = resource.get_script() as Script if resource != null else null
	if script == null or not script.resource_path.ends_with(PREFAB_SCRIPT_SUFFIX):
		return null
	# This runs on a worker thread. The drawing is asked for plain values (one Dictionary a shape) and nothing else of it is
	# touched here: the rasterizer works on those copies, never on the Resources they came from.
	var bg: Color = Color(0.11, 0.12, 0.15, 1.0)
	return EventSheetDrawingPrefabPreview.rasterize_texture(EventSheetDrawingPrefabPreview.steps_of(resource), size, bg)
