# Import Rules for Godot 4

**Stop adding collision to imported models by hand.**
Set up rules once, and every 3D model you import (glTF, .blend, FBX) gets the right collision automatically.

![Import Rules in the Godot editor: the rules list and a rule in the Inspector](screenshots/editor.png)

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
- Rules are saved automatically to `res://import_rules.tres`, so they go into version control with your project
- **Apply rules to all models** re-imports your models in one click
- Works with any model source: your own Blender files, purchased packs, or files from your artist

## Install
**From the Asset Library:** in Godot, open the **AssetLib** tab, search for *Import Rules*, and install it.

**By hand:** copy the `addons/import_rules` folder into your project.

Then open **Project → Project Settings → Plugins** and enable **Import Rules**.
The **Import Rules** dock appears at the bottom right, under the Inspector.

## Use
1. Click **Add example rules**, or **Edit rules in Inspector**.
2. Edit the rules in the Inspector. Double-click a rule in the dock to edit it.
3. Click **Apply rules to all models**.

New models are processed automatically when they are imported.

## Try the demo
This repository is a Godot project. Open it in Godot, run it (F5), and turn on
**Debug → Visible Collision Shapes** to see the collision the rules generated.

![The demo: balls fall on imported models with generated collision](screenshots/demo_collision_shapes.png)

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

## Import Rules Pro
Want more? **Import Rules Pro** is a paid add-on that plugs into this plugin:
- **Preview before apply:** see which models will change, and how, before re-importing
- **Material swap** per rule
- **Advanced size rules:** min/max size per axis
- Support from the developer

**[Get Import Rules Pro on itch.io](https://slipway-tools.itch.io/import-rules-pro)**. The free plugin stays free and complete on its own.

## Requirements
Godot 4.5 or newer. Tested on 4.5.1, 4.6.2 and 4.7.2.

## Tests
```
tests/run_tests.sh /path/to/godot
```

## License
MIT. See [LICENSE](LICENSE).
