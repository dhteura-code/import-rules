@tool
class_name ImportRulesContext
extends RefCounted
## Everything known about one mesh while a model is being imported.
## Passed to rules, conditions and actions (see ImportRulesCondition, ImportRulesAction).

## Path of the model file being imported, e.g. "res://models/rocks.glb".
var source_path: String = ""
## Root node of the imported scene. Set it as owner of any node you add.
var scene: Node
## The mesh being processed.
var mesh_instance: MeshInstance3D
## Name of the mesh node, e.g. "rock_01".
var mesh_name: String = ""
## Mesh size in meters along its own axes, including the scale of its parents.
var size: Vector3 = Vector3.ZERO
## The largest of size.x, size.y and size.z.
var largest_side: float = 0.0
## Mesh size along the scene's X, Y (up) and Z axes: the mesh as it stands in
## the scene, after the rotation of its node and parents. Use it for "height".
## (FBX files from Blender rotate nodes by -90 degrees, so size.y is not
## always the height.)
var extent: Vector3 = Vector3.ZERO
## True if the mesh already had collision before Import Rules ran
## (e.g. from Godot's "-col" name suffix). Import Rules does not add more.
var had_collision: bool = false
## The rule that matched. Set before actions run.
var rule: ImportRulesRule
## The StaticBody3D or Area3D Import Rules created, or null if none was created.
var body: CollisionObject3D
