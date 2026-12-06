@tool
extends EditorPlugin

const PostImport := preload("post_import.gd")
const Dock := preload("dock.gd")

var _post_import: EditorScenePostImportPlugin
var _dock: Control


func _enter_tree() -> void:
	_post_import = PostImport.new()
	add_scene_post_import_plugin(_post_import)
	_dock = Dock.new()
	# Bottom right, under the Inspector: rules list and Inspector are visible together.
	add_control_to_dock(DOCK_SLOT_RIGHT_BL, _dock)


func _exit_tree() -> void:
	if _post_import:
		remove_scene_post_import_plugin(_post_import)
		_post_import = null
	if _dock:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
