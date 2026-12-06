extends SceneTree
## Unit tests for the free Import Rules core. Run with tests/run_tests.sh,
## or: godot --headless --path . -s tests/test_core.gd
## Exits with code 1 if any test fails.

const FIXTURE_V1_0 := "res://tests/fixtures/rules_v1_0.tres"

var _failed := 0
var _passed := 0


func _initialize() -> void:
	test_v1_0_file_loads_and_migrates()
	test_v1_0_file_survives_save_and_reload()
	test_newer_format_is_not_touched()
	test_folder_matching()
	test_name_and_size_matching()
	test_first_match_wins()
	test_scanner_tells_own_collision_from_generated()
	test_scanner_measures_size()
	if "free" in OS.get_cmdline_user_args():
		test_free_only_project()
	print("\n%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL: " + what)


# --- Backward compatibility -------------------------------------------------

## The fixture was saved by the original Import Rules 1.0 code (see its git history).
func test_v1_0_file_loads_and_migrates() -> void:
	var s := ImportRulesSet.load_rules(FIXTURE_V1_0, ResourceLoader.CACHE_MODE_IGNORE)
	check(s != null, "1.0 file loads as ImportRulesSet")
	if s == null:
		return
	check(s.format_version == ImportRulesSet.FORMAT_VERSION, "1.0 file is migrated to the current format")
	_check_v1_0_contents(s, "after load")


func test_v1_0_file_survives_save_and_reload() -> void:
	var s := ImportRulesSet.load_rules(FIXTURE_V1_0, ResourceLoader.CACHE_MODE_IGNORE)
	var tmp := "user://roundtrip_test.tres"
	check(ResourceSaver.save(s, tmp) == OK, "migrated rules can be saved")
	var text := FileAccess.get_file_as_string(tmp)
	check(text.contains("format_version = %d" % ImportRulesSet.FORMAT_VERSION), "saved file records the format version")
	var again := ImportRulesSet.load_rules(tmp, ResourceLoader.CACHE_MODE_IGNORE)
	check(again != null and again.format_version == ImportRulesSet.FORMAT_VERSION, "saved file reloads in the current format")
	if again:
		_check_v1_0_contents(again, "after save + reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))


func _check_v1_0_contents(s: ImportRulesSet, when: String) -> void:
	check(s.rules.size() == 4, "4 rules " + when)
	if s.rules.size() != 4:
		return
	var R := ImportRulesRule
	# [enabled, name, folder, pattern, min_size, collision, body, layer, mask]
	var expected := [
		[true, "Skip decals", "", "*decal*", 0.0, R.CollisionType.NONE, R.BodyType.STATIC_BODY, 1, 1],
		[true, "Walls", "res://models/walls/", "*", 0.0, R.CollisionType.BOX, R.BodyType.STATIC_BODY, 1, 1],
		[true, "Rocks", "", "rock_*", 0.0, R.CollisionType.CONVEX, R.BodyType.STATIC_BODY, 1, 1],
		[false, "Disabled trigger rule", "res://levels/*/triggers/", "zone_*", 0.5, R.CollisionType.SPHERE, R.BodyType.AREA, 8, 3],
	]
	for i in expected.size():
		var r := s.rules[i]
		var e: Array = expected[i]
		var got := [r.enabled, r.rule_name, r.folder, r.name_pattern, r.min_size, r.collision, r.body, r.collision_layer, r.collision_mask]
		check(got == e, "rule %d %s: expected %s, got %s" % [i, when, e, got])
		check(r.extra_conditions.is_empty() and r.extra_actions.is_empty(), "rule %d has no extras %s" % [i, when])


func test_newer_format_is_not_touched() -> void:
	var s := ImportRulesSet.new()
	s.format_version = 99
	check(s.migrate() == false and s.format_version == 99, "a file from a newer version is left as is")


# --- Matching ----------------------------------------------------------------

func _ctx(path: String, mesh_name := "mesh", largest := 1.0) -> ImportRulesContext:
	var c := ImportRulesContext.new()
	c.source_path = path
	c.mesh_name = mesh_name
	c.largest_side = largest
	c.size = Vector3(largest, largest, largest)
	return c


func _rule(folder := "", pattern := "*", min_size := 0.0) -> ImportRulesRule:
	var r := ImportRulesRule.new()
	r.folder = folder
	r.name_pattern = pattern
	r.min_size = min_size
	return r


func test_folder_matching() -> void:
	var cases := [
		# [rule folder, model path, should match]
		["", "res://anything/x.glb", true],
		["res://models/walls/", "res://models/walls/a.glb", true],
		["res://models/walls/", "res://models/walls/old/a.glb", true],  # subfolders too
		["res://models/walls", "res://models/walls_old/a.glb", false],  # not a prefix of a name
		["models/walls", "res://models/walls/a.glb", true],  # res:// is optional
		["res://Models/Walls/", "res://models/walls/a.glb", true],  # case-insensitive
		["res://levels/*/walls/", "res://levels/forest/walls/a.glb", true],
		["res://levels/*/walls/", "res://levels/forest/floors/a.glb", false],
	]
	for c in cases:
		var got := _rule(c[0]).matches(_ctx(c[1]))
		check(got == c[2], "folder '%s' vs '%s': expected %s" % c)


func test_name_and_size_matching() -> void:
	check(_rule("", "rock_*").matches(_ctx("res://a.glb", "ROCK_01")), "name pattern is case-insensitive")
	check(not _rule("", "rock_*").matches(_ctx("res://a.glb", "big_rock")), "name pattern must match the whole name")
	check(_rule("", "").matches(_ctx("res://a.glb", "x")), "empty name pattern matches everything")
	check(not _rule("", "*", 0.2).matches(_ctx("res://a.glb", "x", 0.1)), "min_size skips small meshes")
	check(_rule("", "*", 0.2).matches(_ctx("res://a.glb", "x", 0.2)), "min_size keeps meshes of exactly that size")
	var off := _rule()
	off.enabled = false
	check(not off.matches(_ctx("res://a.glb")), "disabled rule never matches")


func test_first_match_wins() -> void:
	var s := ImportRulesSet.create()
	var skip := _rule("", "*decal*")
	skip.collision = ImportRulesRule.CollisionType.NONE
	var all := _rule()
	s.rules = [skip, all]
	check(s.find_rule(_ctx("res://a.glb", "rock_decal")) == skip, "earlier rule wins")
	check(s.find_rule(_ctx("res://a.glb", "rock")) == all, "later rule used when earlier does not match")
	s.rules = [null, all]
	check(s.find_rule(_ctx("res://a.glb")) == all, "empty slots in the list are skipped")


# --- Free version on its own ----------------------------------------------------

## Run with "-- free" in a project without Import Rules Pro.
func test_free_only_project() -> void:
	check(not ImportRulesRule.has_implementations("ImportRulesAction"), "free project: no actions installed")
	check(not ImportRulesRule.has_implementations("ImportRulesCondition"), "free project: no conditions installed")
	var r := ImportRulesRule.new()
	for prop in ["extra_actions", "extra_conditions"]:
		var usage := -1
		for p in r.get_property_list():
			if p.name == prop:
				usage = p.usage
		check(usage == PROPERTY_USAGE_STORAGE, "free project: %s hidden in the Inspector but still saved" % prop)


# --- Scanner -------------------------------------------------------------------

func test_scanner_tells_own_collision_from_generated() -> void:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "wall"
	root.add_child(mi)
	check(not ImportRulesScanner.has_collision(mi) and ImportRulesScanner.generated_body(mi) == null, "plain mesh: no collision")

	var ours := StaticBody3D.new()
	ours.name = "wall_body"
	ours.set_meta(ImportRulesScanner.GENERATED_META, true)
	mi.add_child(ours)
	check(not ImportRulesScanner.has_collision(mi), "body made by Import Rules is not 'own' collision")
	check(ImportRulesScanner.generated_body(mi) == ours, "body made by Import Rules is found")
	ours.free()

	# Imported by 1.0/1.1: no marker, but the rule meta and the "_body" name.
	var old := StaticBody3D.new()
	old.name = "wall_body"
	mi.add_child(old)
	check(ImportRulesScanner.has_collision(mi), "without rule meta, an unmarked body counts as own collision")
	mi.set_meta(ImportRulesScanner.RULE_META, "Walls")
	check(not ImportRulesScanner.has_collision(mi) and ImportRulesScanner.generated_body(mi) == old, "old import: body recognized by name")
	old.free()

	var own := StaticBody3D.new()
	own.name = "StaticBody3D"  # what Godot's -col suffix creates
	mi.add_child(own)
	check(ImportRulesScanner.has_collision(mi) and ImportRulesScanner.generated_body(mi) == null, "-col body is own collision")
	root.free()


func test_scanner_measures_size() -> void:
	# A 1 x 1 m plane lying flat, stored like FBX files from Blender: the
	# vertices are in the node's XY plane and the node is rotated -90 degrees on X.
	var root := Node3D.new()
	var parent := Node3D.new()
	parent.scale = Vector3(2, 2, 2)
	root.add_child(parent)
	var mi := MeshInstance3D.new()
	mi.rotation_degrees = Vector3(-90, 0, 0)
	parent.add_child(mi)
	var aabb := AABB(Vector3(-0.5, -0.5, 0), Vector3(1, 1, 0))
	var size := ImportRulesScanner.world_size(mi, aabb)
	var extent := ImportRulesScanner.scene_extent(mi, aabb)
	check(size.is_equal_approx(Vector3(2, 2, 0)), "size: own axes, with parent scale (got %s)" % size)
	check(extent.is_equal_approx(Vector3(2, 0, 2)), "extent: scene axes, Y is up (got %s)" % extent)
	# A 2 m plank turned 45 degrees: 2 m long by size, wider by extent.
	mi.rotation_degrees = Vector3(0, 45, 0)
	parent.scale = Vector3.ONE
	var plank := AABB(Vector3(-1, 0, -0.05), Vector3(2, 0.1, 0.1))
	check(is_equal_approx(ImportRulesScanner.world_size(mi, plank).x, 2.0), "rotated plank keeps its length")
	check(is_equal_approx(ImportRulesScanner.scene_extent(mi, plank).y, 0.1), "rotated plank keeps its height")
	root.free()
