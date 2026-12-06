extends SceneTree
## Checks that generated collision lines up with what you see: for every
## generated body in the demo and test models, rays cast down onto the mesh
## must hit the collision where they hit the visible mesh.
## Run after an import: godot --headless --path . -s tests/test_physics.gd

const MODELS := [
	"res://demo/models/level/floor.gltf",
	"res://demo/models/walls/walls.gltf",
	"res://demo/models/nature/rocks.gltf",
	"res://demo/models/props/props.gltf",
	"res://demo/models/props/trigger_zone.gltf",
	"res://tests/models/scaled_nodes.gltf",
]
const REFERENCE_LAYER := 1 << 31  # the visible mesh, as a temporary trimesh body
const TOLERANCE := 0.01  # metres
## Ray positions, as fractions of the mesh footprint around its centre
## (not exactly on the centre, which can fall on a triangle edge).
const RAYS := [Vector2(0.13, 0.07), Vector2(-0.21, 0.17), Vector2(0.19, -0.23), Vector2(-0.11, -0.13), Vector2(0.03, 0.29)]

var _failed := 0
var _passed := 0


func _initialize() -> void:
	await process_frame  # nodes added before the first frame are not in the tree yet
	for path: String in MODELS:
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		root.add_child(scene)
		var reference := _add_reference_bodies(scene)
		for _i in 3:
			await physics_frame
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_check_mesh(path, mi)
		reference.queue_free()
		scene.queue_free()
		await process_frame
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


## A static trimesh body for each visible mesh, on its own layer, in world space.
func _add_reference_bodies(scene: Node3D) -> Node3D:
	var holder := Node3D.new()
	root.add_child(holder)
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var faces := mi.mesh.get_faces()
		for i in faces.size():
			faces[i] = mi.global_transform * faces[i]
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision = true
		var body := StaticBody3D.new()
		body.collision_layer = REFERENCE_LAYER
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		body.set_meta(&"mesh", mi)
		holder.add_child(body)
	return holder


func _check_mesh(path: String, mi: MeshInstance3D) -> void:
	var body: CollisionObject3D = ImportRulesScanner.generated_body(mi)
	if body == null:
		return
	var shape: Shape3D = (body.get_child(0) as CollisionShape3D).shape
	# Box and sphere only have to cover the mesh; convex and trimesh must match it.
	var exact := shape is ConvexPolygonShape3D or shape is ConcavePolygonShape3D
	var box := mi.global_transform * mi.mesh.get_aabb()
	var space := body.get_world_3d().direct_space_state
	var name := "%s %s (%s)" % [path.get_file(), mi.name, shape.get_class()]
	for o: Vector2 in RAYS:
		var x := box.get_center().x + o.x * box.size.x
		var z := box.get_center().z + o.y * box.size.z
		var from := Vector3(x, box.end.y + 5.0, z)
		var to := Vector3(x, box.position.y - 5.0, z)
		var seen: Variant = _ray(space, from, to, REFERENCE_LAYER, false, mi)
		if seen == null:
			continue  # the ray misses the visible mesh (e.g. a rock's edge)
		var hit: Variant = _ray(space, from, to, body.collision_layer, body is Area3D, body)
		if hit == null:
			_fail("%s: ray at %s misses the collision" % [name, o])
		elif hit.y < seen.y - TOLERANCE:
			_fail("%s: collision is %.3f m below the visible surface" % [name, seen.y - hit.y])
		elif exact and hit.y > seen.y + TOLERANCE:
			_fail("%s: collision is %.3f m above the visible surface" % [name, hit.y - seen.y])
		else:
			_passed += 1


## The highest hit on `target` along the ray, or null.
func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int, areas: bool, target: Object) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.collide_with_areas = areas
	q.collide_with_bodies = not areas
	q.hit_back_faces = false
	var excluded: Array[RID] = []
	for _i in 16:
		q.exclude = excluded
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return null
		var collider: Object = hit.collider
		if collider == target or (collider.has_meta(&"mesh") and collider.get_meta(&"mesh") == target):
			return hit.position
		excluded.append(hit.rid)
	return null


func _fail(what: String) -> void:
	_failed += 1
	print("FAIL: " + what)
