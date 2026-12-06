# Changelog

## Import Rules 1.1.2
- New: `ImportRulesContext.extent`, the mesh size along the scene's axes
  (Y is up), as the mesh stands after the rotation of its nodes. Add-ons
  should use it for "height": FBX files exported from Blender rotate nodes
  by -90 degrees, so `size.y` is not the height there.

## Import Rules 1.1.1
- Fix: convex and trimesh collision did nothing on models whose nodes are
  scaled, e.g. FBX files exported from Blender with default settings (nodes
  scaled x100, tiny vertices): physics objects fell through them. Collision
  shapes are now built at their real size, and generated bodies are no longer
  scaled (as Godot recommends).
- Fix: convex collision was up to a few centimetres smaller than the mesh
  (objects sank into rocks and props). It now matches the mesh exactly;
  only meshes whose hull would have more than 256 points are simplified.
- Tests: new physics test casts rays at every generated collision and checks
  that they hit where the visible mesh is. Checked with glTF, GLB, FBX and
  .blend files exported from Blender.

## Import Rules 1.1.0
- New: hook points for add-ons. Rules can hold extra conditions and extra
  actions (`ImportRulesCondition`, `ImportRulesAction`). Hidden in the
  Inspector until an add-on provides them.
- New: rules are saved automatically after each change. Before, unsaved edits
  were ignored when a new model was imported.
- New: ImportRulesScanner, the mesh scanning code shared by the importer and
  tools that predict its result. Bodies created by Import Rules are marked with
  the meta `import_rules_generated`.
- New: the rules file records its format version. Files from 1.0 load
  unchanged and are upgraded in memory.
- Fix: the dock could replace the rules file with an empty one if the file
  existed but failed to load.
- Fix: rotated meshes were measured too small (a 2 m plank at 45° counted as
  1.48 m), so "minimum size" could skip them.
- Change: the dock moved to the bottom-right slot, under the Inspector, so the
  rules list and the rule being edited are visible together.
- Change: the rules list shows what each rule does first ("Walls → Box");
  details are in the tooltip. Disabled rules are dimmed.
- Change: "Match" and "Result" are always-open sections in the Inspector
  (they were collapsed groups).
- Change: meshes that already have collision (e.g. `-col`) now show the rule
  they matched, and actions run on them. Their collision is still not changed.

## Import Rules 1.0.0
- First release.
