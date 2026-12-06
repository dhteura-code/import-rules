@tool
class_name ImportRulesScanner
extends RefCounted
## Finds the meshes of a model and measures them. Shared by the importer and by
## tools that predict what the importer will do (e.g. the Import Rules Pro
## preview), so both always see the same names, sizes and existing collision.

const SCENE_EXTENSIONS := ["gltf", "glb", "blend", "fbx", "dae"]
## Meta set on each mesh: the name of the rule that matched it.
const RULE_META := &"import_rules_rule"
## Meta set on each StaticBody3D / Area3D that Import Rules creates.
const GENERATED_META := &"import_rules_generated"


## One context per mesh in the scene (meshes without a Mesh resource are skipped).
## Fills everything except rule and body.
static func collect_meshes(scene: Node, source_path: String) -> Array[ImportRulesContext]:
	var out: Array[ImportRulesContext] = []
	for mesh_instance in find_meshes(scene):
		var mesh: Mesh = mesh_instance.mesh
		if mesh == null:
			continue
		var ctx := ImportRulesContext.new()
		ctx.source_path = source_path
		ctx.scene = scene
		ctx.mesh_instance = mesh_instance
		ctx.mesh_name = String(mesh_instance.name)
		ctx.size = world_size(mesh_instance, mesh.get_aabb())
		ctx.largest_side = maxf(ctx.size.x, maxf(ctx.size.y, ctx.size.z))
		ctx.extent = scene_extent(mesh_instance, mesh.get_aabb())
		ctx.had_collision = has_collision(mesh_instance)
		out.append(ctx)
	return out


static func find_meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(find_meshes(child))
	return out


## True if the mesh has collision that Import Rules did not create
## (e.g. from Godot's "-col" name suffix, or a physics body parent).
static func has_collision(mesh_instance: Node) -> bool:
	for child in mesh_instance.get_children():
		if child is CollisionObject3D and not is_generated(child, mesh_instance):
			return true
	var parent := mesh_instance.get_parent()
	while parent:
		if parent is CollisionObject3D:
			return true
		parent = parent.get_parent()
	return false


## The StaticBody3D / Area3D that Import Rules added to this mesh, or null.
static func generated_body(mesh_instance: Node) -> CollisionObject3D:
	for child in mesh_instance.get_children():
		if child is CollisionObject3D and is_generated(child, mesh_instance):
			return child
	return null


static func is_generated(body: Node, mesh_instance: Node) -> bool:
	if body.has_meta(GENERATED_META):
		return true
	# Models imported by Import Rules 1.0 / 1.1 have no marker: recognize them
	# by the rule meta on the mesh and the body name Import Rules uses.
	var base := String(mesh_instance.name)
	return mesh_instance.has_meta(RULE_META) \
			and (body.name == base + "_body" or body.name == base + "_area")


## Mesh size along its own axes, including the scale of the node and its parents.
## Rotation does not change the result: a 2 m plank is 2 m long at any angle.
static func world_size(node: Node3D, aabb: AABB) -> Vector3:
	var basis := Basis()
	var n: Node = node
	while n:
		if n is Node3D:
			basis = (n as Node3D).basis * basis
		n = n.get_parent()
	return aabb.size * Vector3(basis.x.length(), basis.y.length(), basis.z.length())


## Mesh size along the scene's axes (Y is up), after the rotation and scale of
## the node and its parents: the size of its axis-aligned bounding box.
static func scene_extent(node: Node3D, aabb: AABB) -> Vector3:
	var basis := Basis()
	var n: Node = node
	while n:
		if n is Node3D:
			basis = (n as Node3D).basis * basis
		n = n.get_parent()
	return (Transform3D(basis, Vector3.ZERO) * aabb).size


## Name of the Shape3D class a collision type creates ("" for NONE).
static func shape_class(collision: ImportRulesRule.CollisionType) -> String:
	match collision:
		ImportRulesRule.CollisionType.BOX:
			return "BoxShape3D"
		ImportRulesRule.CollisionType.SPHERE:
			return "SphereShape3D"
		ImportRulesRule.CollisionType.CONVEX:
			return "ConvexPolygonShape3D"
		ImportRulesRule.CollisionType.TRIMESH:
			return "ConcavePolygonShape3D"
	return ""


## All 3D model files in the project that imported correctly as scenes.
static func collect_model_files(dir: EditorFileSystemDirectory, out: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	if dir == null:
		return out
	for i in dir.get_file_count():
		var path := dir.get_file_path(i)
		if path.get_extension().to_lower() in SCENE_EXTENSIONS and dir.get_file_import_is_valid(i) \
				and dir.get_file_type(i) == "PackedScene":
			out.append(path)
	for i in dir.get_subdir_count():
		collect_model_files(dir.get_subdir(i), out)
	return out
