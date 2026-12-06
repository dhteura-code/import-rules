extends SceneTree
## Prints what Import Rules did to each mesh of the given imported models.
## Usage: godot --headless --path . -s tests/inspect_imports.gd -- res://a.gltf res://b.glb
## With no paths, prints the demo models. tests/run_tests.sh compares the output
## with the files in tests/expected/.

const DEMO_MODELS := [
	"res://demo/models/level/floor.gltf",
	"res://demo/models/walls/walls.gltf",
	"res://demo/models/nature/rocks.gltf",
	"res://demo/models/props/props.gltf",
	"res://demo/models/props/trigger_zone.gltf",
]


func _init() -> void:
	var paths := Array(OS.get_cmdline_user_args())
	if paths.is_empty():
		paths = DEMO_MODELS
	for path in paths:
		print(path)
		var scene: Node = (load(path) as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var info := "no collision"
			for c in mi.get_children():
				if c is CollisionObject3D:
					var shape: Shape3D = c.get_child(0).shape if c.get_child_count() > 0 else null
					info = "%s, shape=%s, layer=%d" % [c.get_class(), shape.get_class() if shape else "?", c.collision_layer]
			for i in mi.get_surface_override_material_count():
				var m := mi.get_surface_override_material(i)
				if m:
					info += ", material[%d]=%s" % [i, m.resource_name if m.resource_name else m.get_class()]
			var rule: String = mi.get_meta(&"import_rules_rule", "-")
			print("  %-18s rule=%-22s %s" % [mi.name, rule, info])
		scene.free()
	quit()
