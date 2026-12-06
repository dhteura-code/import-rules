@tool
class_name ImportRulesSet
extends Resource
## The list of rules for the whole project. Stored in res://import_rules.tres.

const DEFAULT_PATH := "res://import_rules.tres"

## Version of the rules file format this code writes.
## 1 = Import Rules 1.0. 2 = 1.1: adds extra_conditions and extra_actions.
const FORMAT_VERSION := 2

## Format version of the loaded data. Files from 1.0 don't store it, so they
## read as 1 (the default). migrate() brings older data up to FORMAT_VERSION.
## Do not change this default: it is how 1.0 files are recognized.
@export_storage var format_version: int = 1

@export var rules: Array[ImportRulesRule] = []:
	set(v):
		for r in rules:
			if r and r.changed.is_connected(emit_changed):
				r.changed.disconnect(emit_changed)
		rules = v
		for r in rules:
			if r and not r.changed.is_connected(emit_changed):
				r.changed.connect(emit_changed)
		emit_changed()


## Creates an empty rule set in the current format.
static func create() -> ImportRulesSet:
	var s := ImportRulesSet.new()
	s.format_version = FORMAT_VERSION
	return s


## Loads a rules file and upgrades it to the current format (in memory only;
## the file on disk is rewritten the next time the rules are saved).
## Returns null if the file is missing or is not a rules file.
static func load_rules(path: String = DEFAULT_PATH,
		cache_mode: ResourceLoader.CacheMode = ResourceLoader.CACHE_MODE_REUSE) -> ImportRulesSet:
	if not ResourceLoader.exists(path):
		return null
	var s := ResourceLoader.load(path, "", cache_mode) as ImportRulesSet
	if s:
		s.migrate()
	return s


## Upgrades data saved by an older version. Returns true if anything changed.
## Each step converts version N to N+1, so a file from any old version works.
func migrate() -> bool:
	if format_version > FORMAT_VERSION:
		push_warning("Import Rules: %s was saved by a newer version of Import Rules (format %d). Update the plugin." % [resource_path, format_version])
		return false
	var start := format_version
	if format_version == 1:
		# 1.0 -> 1.1: only new properties (extra_conditions, extra_actions),
		# whose defaults (empty lists) keep the old behavior. Nothing to convert.
		format_version = 2
	# Future steps go here: if format_version == 2: ... format_version = 3
	return format_version != start


## Returns the first enabled rule that matches the mesh, or null.
func find_rule(context: ImportRulesContext) -> ImportRulesRule:
	for r in rules:
		if r and r.matches(context):
			return r
	return null


static func add_example_rules(rule_set: ImportRulesSet) -> void:
	var decals := ImportRulesRule.new()
	decals.rule_name = "Skip decals"
	decals.name_pattern = "*decal*"
	decals.collision = ImportRulesRule.CollisionType.NONE

	var walls := ImportRulesRule.new()
	walls.rule_name = "Walls"
	walls.folder = "res://models/walls/"
	walls.collision = ImportRulesRule.CollisionType.BOX

	var rocks := ImportRulesRule.new()
	rocks.rule_name = "Rocks"
	rocks.name_pattern = "rock_*"
	rocks.collision = ImportRulesRule.CollisionType.CONVEX

	var rules_copy := rule_set.rules.duplicate()
	rules_copy.append_array([decals, walls, rocks])
	rule_set.rules = rules_copy
