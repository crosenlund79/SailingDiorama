class_name ArtStyle
extends RefCounted
## The art-direction shootout (Mission 002.1): which modelling technique the
## world is shown in. Scenes compare `mode` with what they last applied and
## swap meshes when it changes; nothing else (layout, camera, lighting,
## water, palette, gameplay) depends on it.

enum Mode { VOXEL, HYBRID, TRADITIONAL }

const NAMES := ["Voxel", "Hybrid", "Traditional 3D"]

static var mode := Mode.TRADITIONAL
## Milliseconds spent building each mode's meshes (first use), for the report.
static var build_ms := {}


static func add_build_ms(key: String, ms: float) -> void:
	build_ms[key] = build_ms.get(key, 0.0) + ms
