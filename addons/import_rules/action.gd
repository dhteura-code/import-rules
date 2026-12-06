@tool
@abstract
class_name ImportRulesAction
extends Resource
## Base class for extra things a rule does to a matching mesh, after collision
## is added. Add-ons (e.g. Import Rules Pro) extend this class; Import Rules
## itself ships no actions. Rules list them under "Extra Actions".
##
## To make one: extend ImportRulesAction, give it a class_name, add @export
## properties (call emit_changed() in their setters) and implement apply().

## Turn the action off without removing it.
@export var enabled: bool = true:
	set(v):
		enabled = v
		emit_changed()


## Called once for every mesh the rule matches. Change context.mesh_instance
## (or add nodes under it, with owner = context.scene).
@abstract func apply(context: ImportRulesContext) -> void


## Short text shown in the Import Rules dock.
func describe() -> String:
	return _short_class_name(self)


static func _short_class_name(res: Resource) -> String:
	var script := res.get_script() as Script
	var cname := String(script.get_global_name()) if script else ""
	return cname.trim_prefix("ImportRulesPro").trim_prefix("ImportRules").capitalize() if cname else "Action"
