@tool
extends VBoxContainer
## Editor dock: shows the rules, opens them in the Inspector, and re-applies
## them to every 3D model already in the project.

const RULES_PATH := ImportRulesSet.DEFAULT_PATH

var _list: ItemList
var _status: Label
var _rule_set: ImportRulesSet
## Saves the rules shortly after each change, so imports always use the
## rules you see in the Inspector (the importer reads them from disk).
var _autosave: Timer


func _init() -> void:
	name = "Import Rules"
	add_theme_constant_override("separation", 6)

	var title := Label.new()
	title.text = "Rules run on every imported 3D model, top to bottom. First match wins."
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(title)

	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.custom_minimum_size = Vector2(0, 120)
	_list.item_activated.connect(_on_item_activated)
	add_child(_list)

	var edit_btn := Button.new()
	edit_btn.text = "Edit rules in Inspector"
	edit_btn.pressed.connect(_on_edit_pressed)
	add_child(edit_btn)

	var example_btn := Button.new()
	example_btn.text = "Add example rules"
	example_btn.pressed.connect(_on_examples_pressed)
	add_child(example_btn)

	var apply_btn := Button.new()
	apply_btn.text = "Apply rules to all models"
	apply_btn.tooltip_text = "Re-imports every 3D model in the project so the current rules are applied."
	apply_btn.pressed.connect(_on_apply_pressed)
	add_child(apply_btn)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate = Color(1, 1, 1, 0.7)
	add_child(_status)

	_autosave = Timer.new()
	_autosave.one_shot = true
	_autosave.wait_time = 0.5
	_autosave.timeout.connect(_save)
	add_child(_autosave)


func _ready() -> void:
	_load_rules(false)
	_refresh()


func _exit_tree() -> void:
	# Don't lose a change made less than half a second before closing.
	if _autosave and not _autosave.is_stopped():
		_autosave.stop()
		_save()


func _load_rules(create_if_missing: bool) -> ImportRulesSet:
	if _rule_set == null and ResourceLoader.exists(RULES_PATH):
		_rule_set = ImportRulesSet.load_rules(RULES_PATH)
		if _rule_set == null:
			# The file exists but could not be loaded. Never overwrite it:
			# it may hold the user's rules (e.g. a merge conflict or a missing script).
			_status.text = "Could not load %s. Fix or delete the file, then try again." % RULES_PATH
			push_error("Import Rules: could not load %s. It was not changed." % RULES_PATH)
			return null
	if _rule_set == null and create_if_missing:
		_rule_set = ImportRulesSet.create()
		_save()
		_rule_set = ImportRulesSet.load_rules(RULES_PATH)
	if _rule_set and not _rule_set.changed.is_connected(_on_rules_changed):
		_rule_set.changed.connect(_on_rules_changed)
	return _rule_set


func _save() -> void:
	if _rule_set == null:
		return
	var err := ResourceSaver.save(_rule_set, RULES_PATH)
	if err != OK:
		_status.text = "Could not save %s (error %d)." % [RULES_PATH, err]
		return
	if _rule_set.resource_path == "":
		_rule_set.take_over_path(RULES_PATH)


func _on_rules_changed() -> void:
	_refresh()
	_autosave.start()


func _refresh() -> void:
	if _list == null:
		return
	_list.clear()
	if _rule_set == null or _rule_set.rules.is_empty():
		_list.add_item("No rules yet. Click \"Add example rules\" to start.")
		_list.set_item_selectable(0, false)
		return
	for i in _rule_set.rules.size():
		var r: ImportRulesRule = _rule_set.rules[i]
		if r == null:
			_list.add_item("%d. (empty)" % (i + 1))
		else:
			# The result first: it is what users look for, and long folder
			# paths would push it out of a narrow dock. Details in the tooltip.
			var off := "" if r.enabled else "(off) "
			var idx := _list.add_item("%d. %s%s → %s" % [i + 1, off, r.rule_name, r.describe_result()])
			_list.set_item_tooltip(idx, "%s\nMatches: %s\nResult: %s\nDouble-click to edit." % [r.rule_name, r.describe_match(), r.describe_result()])
			if not r.enabled:
				_list.set_item_custom_fg_color(idx, Color(1, 1, 1, 0.45))


func _on_edit_pressed() -> void:
	if _load_rules(true):
		EditorInterface.edit_resource(_rule_set)
		_status.text = "Edit the rules in the Inspector. Changes are saved automatically. Click \"Apply rules to all models\"."


func _on_item_activated(index: int) -> void:
	if _rule_set and index < _rule_set.rules.size() and _rule_set.rules[index]:
		EditorInterface.edit_resource(_rule_set.rules[index])


func _on_examples_pressed() -> void:
	if _load_rules(true) == null:
		return
	ImportRulesSet.add_example_rules(_rule_set)
	_save()
	_refresh()
	EditorInterface.edit_resource(_rule_set)
	_status.text = "Added 3 example rules. Adjust the folders and names to fit your project."


func _on_apply_pressed() -> void:
	if _rule_set:
		_save()
	var files := ImportRulesScanner.collect_model_files(EditorInterface.get_resource_filesystem().get_filesystem())
	if files.is_empty():
		_status.text = "No 3D models found in the project."
		return
	EditorInterface.get_resource_filesystem().reimport_files(files)
	_status.text = "Re-imported %d model file(s) with the current rules." % files.size()

