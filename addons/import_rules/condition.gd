@tool
@abstract
class_name ImportRulesCondition
extends Resource
## Base class for extra checks a rule makes before it matches a mesh.
## Add-ons (e.g. Import Rules Pro) extend this class; Import Rules itself ships
## no conditions. Rules list them under "Extra Conditions". All must pass.
##
## To make one: extend ImportRulesCondition, give it a class_name, add @export
## properties (call emit_changed() in their setters) and implement matches().

## Return true if the mesh in the context passes this check.
## context.rule and context.body are not set yet at this point.
@abstract func matches(context: ImportRulesContext) -> bool


## Short text shown in the Import Rules dock.
func describe() -> String:
	return ImportRulesAction._short_class_name(self)
