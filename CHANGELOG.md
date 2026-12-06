# Changelog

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
