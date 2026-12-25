# EventForge - the shipped help's copies of docs/: which pages and pictures there are, and which of the
# copies differ (dev tool).
#
# tools/build_help_bundle.gd writes the bundle and calls this for everything that is a matter of bytes.
# It is a file of its own so a script can ask without loading the importer and the compiler, which the
# figure verdicts of the builder need. No class_name: this is a tool and stays out of the boot path.
@tool
extends RefCounted

const DOC_LOCALE := preload("res://addons/eventsheet/editor/docs/doc_locale.gd")
const DOC_LIBRARY := preload("res://addons/eventsheet/editor/docs/doc_library.gd")

const SOURCE_ROOT := "res://docs"
const BUNDLE_ROOT := "res://addons/eventsheet/help"

## The doc sets, as bundle sub-directories. "" is the top-level guide set. Discovered rather than
## listed: a directory that is not here is simply not part of the corpus (docs/internal/).
const DOC_SETS := ["", "Addons", "Modules"]


## The whole corpus, plus the TRANSLATED sets: every `docs/<locale>/` folder a translator has
## started. Those are walked by directory the same way Addons/ and Modules/ are - a translated page
## ships by existing - but they are deliberately kept out of the TREE grouping below: a French page
## is not a fourth section of the Manual, it is the French copy of a page that is already in it, and
## the reader is shown one or the other (see EventSheetDocLocale).
static func doc_sets() -> Array:
	var sets: Array = DOC_SETS.duplicate()
	sets.append_array(locale_sets())
	return sets


## Every locale directory under docs/, sorted. Decided by SHAPE ("fr", "zh_CN") rather than by a
## list of languages, so a translator who starts pt_BR needs no entry anywhere.
static func locale_sets() -> Array:
	var found: Array = []
	if not DirAccess.dir_exists_absolute(SOURCE_ROOT):
		return found
	var names: PackedStringArray = DirAccess.get_directories_at(SOURCE_ROOT)
	names.sort()
	for name: String in names:
		if DOC_LOCALE.is_locale_prefix(name):
			found.append(name)
	return found


## doc id -> source path, for every page in the corpus. Sorted, so the manifest and every listing
## built from it is byte-stable across runs.
static func collect_pages() -> Dictionary:
	var pages: Dictionary = {}
	var ids: PackedStringArray = PackedStringArray()
	var source_by_id: Dictionary = {}
	for doc_set: String in doc_sets():
		var directory_path: String = SOURCE_ROOT if doc_set.is_empty() else SOURCE_ROOT.path_join(doc_set)
		var directory: DirAccess = DirAccess.open(directory_path)
		if directory == null:
			continue
		for file_name: String in directory.get_files():
			if file_name.get_extension().to_lower() != "md":
				continue
			var stem: String = file_name.get_basename()
			var id: String = stem if doc_set.is_empty() else "%s/%s" % [doc_set, stem]
			ids.append(id)
			source_by_id[id] = directory_path.path_join(file_name)
	ids.sort()
	for id: String in ids:
		pages[id] = str(source_by_id[id])
	return pages


## The bundled copies that no longer equal what is under docs/: pages, pages with no source and
## pictures. Bytes only, so tools/before_push.gd can ask it on every push.
static func drifted_copies(pages: Dictionary) -> PackedStringArray:
	var drifted: PackedStringArray = PackedStringArray()
	for id: Variant in pages:
		var bundled: String = "%s/%s.md" % [BUNDLE_ROOT, str(id)]
		if read_bytes(bundled) != read_bytes(str(pages[id])):
			drifted.append(str(id))
	for id: String in bundled_ids():
		if not pages.has(id):
			drifted.append("%s (no source)" % id)
	drifted.append_array(drifted_pictures(pages))
	return drifted


## Every id currently in the bundle, so a guide deleted from docs/ is deleted here too.
static func bundled_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for doc_set: String in doc_sets():
		var directory_path: String = BUNDLE_ROOT if doc_set.is_empty() else BUNDLE_ROOT.path_join(doc_set)
		var directory: DirAccess = DirAccess.open(directory_path)
		if directory == null:
			continue
		for file_name: String in directory.get_files():
			if file_name.get_extension().to_lower() != "md":
				continue
			ids.append(file_name.get_basename() if doc_set.is_empty() else "%s/%s" % [doc_set, file_name.get_basename()])
	ids.sort()
	return ids


## The pictures the shipped pages draw, corpus-relative ("images/jump.png") and sorted: every image
## a page links to (Markdown or an <img> tag) that resolves into docs/images/ and exists there.
static func referenced_pictures(pages: Dictionary) -> PackedStringArray:
	var found: Dictionary = {}
	var matcher: RegEx = RegEx.create_from_string("(?:\\]\\(|src=\")([^)\"\\s]+\\.(?:png|jpg|jpeg|webp|svg))")
	for id: Variant in pages:
		for hit: RegExMatch in matcher.search_all(read_text(str(pages[id]))):
			var corpus: String = DOC_LIBRARY.corpus_path_for_link(hit.get_string(1), str(id))
			if corpus.begins_with(DOC_LIBRARY.IMAGES_DIR + "/") \
					and FileAccess.file_exists(SOURCE_ROOT.path_join(corpus)):
				found[corpus] = true
	var sorted: PackedStringArray = PackedStringArray(found.keys())
	sorted.sort()
	return sorted


## The pictures as they sit in the help folder now, corpus-relative and sorted.
static func bundled_pictures() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var folder: String = BUNDLE_ROOT.path_join(DOC_LIBRARY.IMAGES_DIR)
	if DirAccess.dir_exists_absolute(folder):
		for file_name: String in DirAccess.get_files_at(folder):
			if not file_name.begins_with("."):
				out.append("%s/%s" % [DOC_LIBRARY.IMAGES_DIR, file_name])
	out.sort()
	return out


## The pictures that differ from what the pages ask for: missing, stale, changed, or the folder
## without its .gdignore.
static func drifted_pictures(pages: Dictionary) -> PackedStringArray:
	var drifted: PackedStringArray = PackedStringArray()
	var wanted: PackedStringArray = referenced_pictures(pages)
	for corpus: String in wanted:
		if read_bytes(BUNDLE_ROOT.path_join(corpus)) != read_bytes(SOURCE_ROOT.path_join(corpus)):
			drifted.append(corpus)
	for corpus: String in bundled_pictures():
		if not wanted.has(corpus):
			drifted.append("%s (no page links it)" % corpus)
	if not wanted.is_empty() and not FileAccess.file_exists(
			BUNDLE_ROOT.path_join(DOC_LIBRARY.IMAGES_DIR).path_join(".gdignore")):
		drifted.append("images/.gdignore")
	return drifted


static func read_bytes(path: String) -> PackedByteArray:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	return file.get_buffer(file.get_length())


static func read_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()
