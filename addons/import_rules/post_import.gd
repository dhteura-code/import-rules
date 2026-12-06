@tool
extends EditorScenePostImportPlugin
## Runs after every 3D scene import (glTF, .blend, FBX, ...) and adds collision
## to meshes according to the project's Import Rules.

# Godot does not pass the file path to _post_process(), but it asks for the
# importer options of that same file right before importing it.
var _current_path: String = ""

## Convex shapes with more points than this are simplified (slow physics otherwise).
const MAX_CONVEX_POINTS := 256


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
	# The shape is built at its real size and the body is not scaled. Godot
	# physics does not support scaled bodies well: e.g. FBX files exported from
	# Blender have nodes scaled x100 with tiny vertices, and convex/trimesh
	# shapes built that way get no collision at all.
	var s := _scale_in_scene(mesh_instance, scene)
	if is_zero_approx(s.x) or is_zero_approx(s.y) or is_zero_approx(s.z):
		s = Vector3.ONE  # a flattened node: keep the old behaviour, no division by zero
	var unscaled := s.is_equal_approx(Vector3.ONE)
	var shape: Shape3D = null
	var offset := Vector3.ZERO

	match rule.collision:
		ImportRulesRule.CollisionType.BOX:
			var box := BoxShape3D.new()
			box.size = (aabb.size * s).abs().max(Vector3.ONE * 0.001)
			shape = box
			offset = aabb.get_center() * s
		ImportRulesRule.CollisionType.SPHERE:
			var sphere := SphereShape3D.new()
			var size := (aabb.size * s).abs()
			sphere.radius = maxf(size[size.max_axis_index()] * 0.5, 0.001)
			shape = sphere
			offset = aabb.get_center() * s
		ImportRulesRule.CollisionType.CONVEX:
			# The exact hull matches the mesh and is fast to build. Godot's
			# simplified hull was up to 5 cm off on small props, so it is only
			# used when the exact one has too many points (high-poly meshes).
			var convex := mesh.create_convex_shape(true, false)
			if convex and convex.points.size() > MAX_CONVEX_POINTS:
				convex = mesh.create_convex_shape(true, true)
			if convex and not unscaled:
				var points := convex.points
				for i in points.size():
					points[i] *= s
				convex.points = points
			shape = convex
		ImportRulesRule.CollisionType.TRIMESH:
			var trimesh := mesh.create_trimesh_shape()
			if trimesh and not unscaled:
				var faces := trimesh.get_faces()
				for i in faces.size():
					faces[i] *= s
				trimesh.set_faces(faces)
			shape = trimesh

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
	if not unscaled:
		body.transform = Transform3D(Basis.from_scale(Vector3.ONE / s), Vector3.ZERO)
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


## The scale of a node in the imported scene (its own scale and its parents').
static func _scale_in_scene(node: Node, scene: Node) -> Vector3:
	var t := Transform3D.IDENTITY
	var n := node
	while n:
		if n is Node3D:
			t = (n as Node3D).transform * t
		if n == scene:
			break
		n = n.get_parent()
	return t.basis.get_scale()
