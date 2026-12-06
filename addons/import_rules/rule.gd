@tool
class_name ImportRulesRule
extends Resource
## One rule: which meshes it matches, and what collision they get.
## Rules are checked top to bottom. The first enabled rule that matches a mesh wins.
## Tip: a rule with Collision = None works as an exclusion (e.g. for decorations).
##
## FILE FORMAT WARNING: Godot does not write default values to .tres files.
## Never change the default value of an existing property: rules saved by
## older versions would silently change meaning. Add a migration step in
## ImportRulesSet.migrate() instead.

enum CollisionType { NONE, BOX, SPHERE, CONVEX, TRIMESH }
enum BodyType { STATIC_BODY, AREA }

@export var enabled: bool = true:
	set(v):
		enabled = v
		emit_changed()

@export var rule_name: String = "New rule":
	set(v):
		rule_name = v
		emit_changed()

@export_category("Match")
## Folder of the model file, e.g. "res://models/walls/". Empty = any folder.
## Wildcards are supported: "res://levels/*/walls/".
@export var folder: String = "":
	set(v):
		folder = v
		emit_changed()

## Mesh node name pattern, e.g. "rock_*" or "*wall*". Case-insensitive. "*" = any.
@export var name_pattern: String = "*":
	set(v):
		name_pattern = v
		emit_changed()

## Skip meshes whose largest side is smaller than this (in meters). 0 = no limit.
@export_range(0.0, 100.0, 0.01, "or_greater", "suffix:m") var min_size: float = 0.0:
	set(v):
		min_size = v
		emit_changed()

## Extra checks from add-ons (e.g. Import Rules Pro). All of them must pass.
## Hidden in the Inspector when no add-on provides conditions.
@export var extra_conditions: Array[ImportRulesCondition] = []:
	set(v):
		_relink(extra_conditions, v)
		extra_conditions = v
		emit_changed()

@export_category("Result")
## Which collision shape to generate.
## BOX/SPHERE: fastest. CONVEX: fits the shape, good for moving objects.
## TRIMESH: exact, for static level geometry only.
@export var collision: CollisionType = CollisionType.BOX:
	set(v):
		collision = v
		emit_changed()

@export var body: BodyType = BodyType.STATIC_BODY:
	set(v):
		body = v
		emit_changed()

@export_flags_3d_physics var collision_layer: int = 1:
	set(v):
		collision_layer = v
		emit_changed()

@export_flags_3d_physics var collision_mask: int = 1:
	set(v):
		collision_mask = v
		emit_changed()

## Extra things to do to matching meshes, from add-ons (e.g. Import Rules Pro).
## They run in order, after collision is added. Hidden in the Inspector when
## no add-on provides actions.
@export var extra_actions: Array[ImportRulesAction] = []:
	set(v):
		_relink(extra_actions, v)
		extra_actions = v
		emit_changed()


func matches(context: ImportRulesContext) -> bool:
	if not enabled:
		return false
	if not _folder_matches(context.source_path):
		return false
	var pattern := name_pattern.strip_edges()
	if pattern != "" and pattern != "*" and not context.mesh_name.matchn(pattern):
		return false
	if min_size > 0.0 and context.largest_side < min_size:
		return false
	for c in extra_conditions:
		if c and not c.matches(context):
			return false
	return true


func _folder_matches(source_path: String) -> bool:
	var f := folder.strip_edges()
	if f == "":
		return true
	if not f.begins_with("res://"):
		f = "res://" + f.trim_prefix("/")
	var dir := source_path.get_base_dir() + "/"
	if f.contains("*") or f.contains("?"):
		if not f.ends_with("/") and not f.ends_with("*"):
			f += "/"
		return dir.matchn(f) or dir.matchn(f + "*")
	if not f.ends_with("/"):
		f += "/"
	return dir.to_lower().begins_with(f.to_lower())


func describe() -> String:
	return "%s%s: %s → %s" % ["" if enabled else "(off) ", rule_name, describe_match(), describe_result()]


## Which meshes the rule matches, e.g. "res://models/walls/ / rock_* / ≥ 0.2 m".
func describe_match() -> String:
	var where := folder if folder.strip_edges() != "" else "any folder"
	var what := name_pattern if name_pattern.strip_edges() != "" else "*"
	var text := "%s / %s" % [where, what]
	if min_size > 0.0:
		text += " / ≥ %s m" % min_size
	for c in extra_conditions:
		if c:
			text += " + " + c.describe()
	return text


## What the rule does, e.g. "Box" or "Convex, Area, layer 3 + Material".
func describe_result() -> String:
	var result: String = CollisionType.keys()[collision].capitalize()
	if collision != CollisionType.NONE:
		if body == BodyType.AREA:
			result += ", Area"
		if collision_layer != 1:
			result += ", layer %s" % ",".join(_layer_numbers(collision_layer))
	for a in extra_actions:
		if a and a.enabled:
			result += " + " + a.describe()
	return result


static func _layer_numbers(bits: int) -> PackedStringArray:
	var out := PackedStringArray()
	for i in 32:
		if bits & (1 << i):
			out.append(str(i + 1))
	return out


# Forward "changed" from conditions and actions, so the dock refreshes and saves.
func _relink(old_items: Array, new_items: Array) -> void:
	for item in old_items:
		if item and item.changed.is_connected(emit_changed):
			item.changed.disconnect(emit_changed)
	for item in new_items:
		if item and not item.changed.is_connected(emit_changed):
			item.changed.connect(emit_changed)


# Hide the add-on lists in the Inspector when nothing can go in them,
# so the free version looks exactly as before. They are still saved.
func _validate_property(property: Dictionary) -> void:
	var base := ""
	match property.name:
		"extra_conditions":
			base = "ImportRulesCondition"
		"extra_actions":
			base = "ImportRulesAction"
		_:
			return
	if not has_implementations(base):
		property.usage = PROPERTY_USAGE_STORAGE


## True if a project script extends the given base class and is not abstract.
static func has_implementations(base_class: String) -> bool:
	var bases := {}
	var abstract := {}
	for info in ProjectSettings.get_global_class_list():
		bases[String(info["class"])] = String(info["base"])
		abstract[String(info["class"])] = info.get("is_abstract", false)
	for cname in bases:
		if cname == base_class or abstract[cname]:
			continue
		var b: String = bases[cname]
		while b in bases:
			if b == base_class:
				return true
			b = bases[b]
	return false
