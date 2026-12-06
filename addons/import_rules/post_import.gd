@tool
extends EditorScenePostImportPlugin
## Runs after every 3D scene import (glTF, .blend, FBX, ...) and adds collision
## to meshes according to the project's Import Rules.

# Godot does not pass the file path to _post_process(), but it asks for the
# importer options of that same file right before importing it.
var _current_path: String = ""


func _get_import_options(path: String) -> void:
	_current_path = path


func _post_process(scene: Node) -> void:
	# Read from disk (not the editor's cached copy), as the rules were saved.
	var rule_set := ImportRulesSet.load_rules(ImportRulesSet.DEFAULT_PATH, ResourceLoader.CACHE_MODE_IGNORE)
	if rule_set == null or rule_set.rules.is_empty():
		return

	var path := _current_path
	var applied := 0
	for ctx in ImportRulesScanner.collect_meshes(scene, path):
		var mesh_instance := ctx.mesh_instance
		var rule := rule_set.find_rule(ctx)
		if rule == null:
			continue
		ctx.rule = rule
		mesh_instance.set_meta(ImportRulesScanner.RULE_META, rule.rule_name)

		# Meshes that already have collision keep it; actions still run on them.
		if rule.collision != ImportRulesRule.CollisionType.NONE and not ctx.had_collision:
			ctx.body = _add_collision(scene, mesh_instance, rule)
			if ctx.body:
				applied += 1

		for action in rule.extra_actions:
			if action and action.enabled:
				action.apply(ctx)

	if applied > 0:
		print_verbose("Import Rules: added collision to %d mesh(es) in %s" % [applied, path])


## Adds a StaticBody3D or Area3D with a collision shape. Returns it, or null.
func _add_collision(scene: Node, mesh_instance: MeshInstance3D, rule: ImportRulesRule) -> CollisionObject3D:
	var mesh: Mesh = mesh_instance.mesh
	var aabb := mesh.get_aabb()
	var shape: Shape3D = null
	var offset := Vector3.ZERO

	match rule.collision:
		ImportRulesRule.CollisionType.BOX:
			var box := BoxShape3D.new()
			box.size = aabb.size.max(Vector3.ONE * 0.001)
			shape = box
			offset = aabb.get_center()
		ImportRulesRule.CollisionType.SPHERE:
			var sphere := SphereShape3D.new()
			sphere.radius = maxf(aabb.size[aabb.get_longest_axis_index()] * 0.5, 0.001)
			shape = sphere
			offset = aabb.get_center()
		ImportRulesRule.CollisionType.CONVEX:
			shape = mesh.create_convex_shape(true, true)
		ImportRulesRule.CollisionType.TRIMESH:
			shape = mesh.create_trimesh_shape()

	if shape == null:
		push_warning("Import Rules: could not create a collision shape for '%s'." % mesh_instance.name)
		return null

	var body: CollisionObject3D
	if rule.body == ImportRulesRule.BodyType.AREA:
		body = Area3D.new()
		body.name = String(mesh_instance.name) + "_area"
	else:
		body = StaticBody3D.new()
		body.name = String(mesh_instance.name) + "_body"
	body.set_meta(ImportRulesScanner.GENERATED_META, true)
	body.collision_layer = rule.collision_layer
	body.collision_mask = rule.collision_mask

	var collision_shape := CollisionShape3D.new()
	collision_shape.name = "CollisionShape3D"
	collision_shape.shape = shape
	collision_shape.position = offset

	mesh_instance.add_child(body)
	body.owner = scene
	body.add_child(collision_shape)
	collision_shape.owner = scene
	return body
