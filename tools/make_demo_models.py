"""Generates the small glTF models used by the demo project.

Run from the repo root:  python3 tools/make_demo_models.py
Each model is a self-contained .gltf file (geometry embedded as base64).
"""
import base64
import json
import math
import os
import random
import struct

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "demo", "models")


def box_tris(sx, sy, sz):
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    c = [(x, y, z) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
    # corner index = ix*4 + iy*2 + iz
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    tris = []
    for a, b, cc, d in faces:
        tris.append((c[a], c[b], c[cc]))
        tris.append((c[a], c[cc], c[d]))
    return tris


def rock_tris(radius, seed):
    """An icosahedron with random bumps: an irregular rock shape."""
    rnd = random.Random(seed)
    t = (1 + 5 ** 0.5) / 2
    v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t),
         (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4),
         (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8),
         (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    pts = []
    for x, y, z in v:
        n = math.sqrt(x * x + y * y + z * z)
        r = radius * rnd.uniform(0.7, 1.1)
        pts.append((x / n * r, y / n * r * 0.7, z / n * r))
    return [(pts[a], pts[b], pts[c]) for a, b, c in f]


def mesh_bytes(tris):
    """Flat-shaded triangles -> (positions bytes, normals bytes, count, min, max)."""
    pos, nrm = bytearray(), bytearray()
    lo, hi = [1e9] * 3, [-1e9] * 3
    for a, b, c in tris:
        u = [b[i] - a[i] for i in range(3)]
        w = [c[i] - a[i] for i in range(3)]
        n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
        ln = math.sqrt(sum(x * x for x in n)) or 1.0
        n = [x / ln for x in n]
        for p in (a, b, c):
            pos += struct.pack("<3f", *p)
            nrm += struct.pack("<3f", *n)
            for i in range(3):
                lo[i], hi[i] = min(lo[i], p[i]), max(hi[i], p[i])
    return bytes(pos), bytes(nrm), len(tris) * 3, lo, hi


# Colors (sRGB, as in a color picker) for the demo, so the models are easy to
# tell apart on screen. glTF stores linear colors: see srgb_to_linear().
COLORS = {
    "floor": (0.42, 0.50, 0.40, 1), "wall": (0.72, 0.62, 0.50, 1), "rock": (0.48, 0.47, 0.46, 1),
    "moss": (0.25, 0.55, 0.20, 1), "crate": (0.65, 0.42, 0.20, 1), "pebble": (0.60, 0.60, 0.62, 1),
    "barrel": (0.55, 0.18, 0.15, 1), "trigger": (0.25, 0.55, 1.00, 0.30),
}


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def color_for(name):
    """Linear RGBA for glTF baseColorFactor."""
    rgba = next((v for k, v in COLORS.items() if k in name), (0.8, 0.8, 0.8, 1))
    return tuple(round(srgb_to_linear(c), 4) for c in rgba[:3]) + (rgba[3],)


def write_gltf(path, objects):
    """objects: list of (node_name, tris, translation, rotation_y_degrees[, scale])."""
    data = bytearray()
    gl = {"asset": {"version": "2.0", "generator": "import_rules demo"},
          "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [],
          "accessors": [], "bufferViews": [], "buffers": []}
    for name, tris, tr, rot_y, *rest in objects:
        rgba = color_for(name)
        mat = {"name": name + "_mat", "pbrMetallicRoughness": {
            "baseColorFactor": list(rgba), "metallicFactor": 0.0, "roughnessFactor": 0.9}}
        if rgba[3] < 1:
            mat["alphaMode"] = "BLEND"
        gl["materials"].append(mat)
        pos, nrm, count, lo, hi = mesh_bytes(tris)
        acc = []
        for blob, extra in ((pos, {"min": lo, "max": hi}), (nrm, {})):
            gl["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": len(blob)})
            data += blob
            a = {"bufferView": len(gl["bufferViews"]) - 1, "componentType": 5126,
                 "count": count, "type": "VEC3"}
            a.update(extra)
            gl["accessors"].append(a)
            acc.append(len(gl["accessors"]) - 1)
        gl["meshes"].append({"name": name, "primitives": [
            {"attributes": {"POSITION": acc[0], "NORMAL": acc[1]},
             "material": len(gl["materials"]) - 1}]})
        node = {"name": name, "mesh": len(gl["meshes"]) - 1, "translation": list(tr)}
        if rot_y:
            h = math.radians(rot_y) / 2
            node["rotation"] = [0, math.sin(h), 0, math.cos(h)]
        if rest:
            node["scale"] = list(rest[0])
        gl["nodes"].append(node)
        gl["scenes"][0]["nodes"].append(len(gl["nodes"]) - 1)
    gl["buffers"].append({"byteLength": len(data), "uri": "data:application/octet-stream;base64,"
                          + base64.b64encode(bytes(data)).decode()})
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as fh:
        json.dump(gl, fh, indent=1)
    print("wrote", os.path.relpath(path, os.path.join(ROOT, "..", "..")))


TESTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tests", "models")


def write_test_models():
    """Models for tests/test_physics.gd (not part of the demo)."""
    # Like FBX files exported from Blender: nodes scaled x100, vertices in
    # hundredths. Matched by the demo rule "Rocks" (Convex).
    write_gltf(os.path.join(TESTS, "scaled_nodes.gltf"), [
        ("rock_scaled", rock_tris(0.012, 3), (0, 0.6, 0), 0, (100, 100, 100)),
        ("rock_squashed", rock_tris(1.0, 4), (3, 0.3, 0), 30, (1.5, 0.5, 1.0))])


def main():
    # Floor: matched by folder "res://demo/models/level/" -> Trimesh
    write_gltf(os.path.join(ROOT, "level", "floor.gltf"), [
        ("floor", box_tris(24, 0.2, 24), (0, -0.1, 0), 0)])
    # Walls: matched by folder "res://demo/models/walls/" -> Box. One is rotated 45 degrees.
    write_gltf(os.path.join(ROOT, "walls", "walls.gltf"), [
        ("wall_long", box_tris(6, 2, 0.3), (0, 1, -4), 0),
        ("wall_short", box_tris(3, 2, 0.3), (-4, 1, 0), 45)])
    # Rocks: matched by name "rock_*" -> Convex. The moss decal is excluded by "*decal*".
    write_gltf(os.path.join(ROOT, "nature", "rocks.gltf"), [
        ("rock_01", rock_tris(1.2, 1), (3, 0.6, 2), 0),
        ("rock_02", rock_tris(0.8, 2), (5, 0.4, -1), 30),
        ("rock_decal_moss", box_tris(1.0, 0.02, 1.0), (3, 1.3, 2), 0)])
    # Props: Box on layer 2, but only if at least 20 cm. The pebble is too small.
    # "barrel-col" uses Godot's own -col suffix, so the plugin must leave it alone.
    write_gltf(os.path.join(ROOT, "props", "props.gltf"), [
        ("crate", box_tris(0.6, 0.6, 0.6), (-2, 0.3, 3), 15),
        ("pebble", box_tris(0.1, 0.06, 0.08), (-1, 0.03, 3), 0),
        ("barrel-col", box_tris(0.5, 0.9, 0.5), (-3, 0.45, 3), 0)])
    # Trigger: matched by name "trigger_*" -> Area3D (no physical collision, only detection).
    write_gltf(os.path.join(ROOT, "props", "trigger_zone.gltf"), [
        ("trigger_zone", box_tris(2, 2, 2), (0, 1, 3), 0)])
    write_test_models()


if __name__ == "__main__":
    main()
