# Import Rules for Godot 4

**Stop adding collision to imported models by hand.**
Set up rules once, and every 3D model you import (glTF, .blend, FBX) gets the right collision automatically.

```
models/walls/*        → Box collision
rock_*                → Convex collision
models/props/ ≥ 20cm  → Box collision on layer 2
*decal*               → nothing
```

Change a model in Blender and save. Godot re-imports it, and the rules apply again. No `-col` suffixes to type, and nothing to redo by hand.

## Features
- Match meshes by **folder** (wildcards supported), **node name** (`rock_*`, `*wall*`) and **minimum size**
- Collision shapes: **Box, Sphere, Convex, Trimesh**
- Body type: **StaticBody3D** or **Area3D**, with collision layer and mask
- Rules run top to bottom, and the first match wins. Set a rule to *None* to exclude meshes from the rules below it
- Meshes that already have collision (for example from Godot's `-col` suffix) are left untouched
- **Apply rules to all models** button re-imports your whole project in one click
- Works with any model source: your own Blender files, purchased packs, or files from your artist

## Install
1. Copy the `addons/import_rules` folder into your project.
2. Open **Project → Project Settings → Plugins** and enable **Import Rules**.
3. The **Import Rules** dock appears on the right.

## Use
1. Click **Add example rules**, or **Edit rules in Inspector**.
2. Edit the rules in the Inspector. Changes are saved automatically to `res://import_rules.tres` (commit it to version control).
3. Click **Apply rules to all models**.

New models are processed automatically when they are imported.

## Tips
- **Thin floors and fast objects:** a small, fast RigidBody3D can pass through
  thin collision between two physics steps. Enable `continuous_cd` on it, or use
  thicker collision.
- Trimesh collision is exact but only for static level geometry. For props, Box
  or Convex is faster.

## Extending
Rules have two hook points for add-ons: **conditions** (extra checks before a rule
matches) and **actions** (extra changes to matching meshes). Extend
`ImportRulesCondition` or `ImportRulesAction`, add a `class_name`, and your class
appears in every rule's *Extra Conditions* / *Extra Actions* list. These lists stay
hidden until an add-on provides something for them.

## Requirements
Godot 4.5 or newer. Tested on 4.5.1, 4.6.2 and 4.7.2.

## License
MIT
