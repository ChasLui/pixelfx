extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/cursed",
	"category": "status",
	"theme": "Deathblight Prince of Death",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": 0.35,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#07050A", "#3D2B18", "#B88A32", "#F7E59C"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [1.15, 1.0, 1.15], "scale1": [1.9, 1.0, 1.9],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.25, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.15, "alpha_out": 0.35,
				"hdr": 2.6, "style": S.DECAL_ABYSS, "dark_core": 1.0,
				"ease": S.EASE_IN_OUT,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 29,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.1, 0.55, 0.1], "scale1": [0.16, 1.18, 0.16],
				"rot0": [0.25, 0.0, 0.2], "rot1": [-0.15, 1.2, -0.15],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.4,
				"hdr": 3.4, "style": S.SOLID_BLADE, "dark_core": 1.0,
				"emit_mode": S.EMIT_RING, "spread": 0.64,
				"speed": 0.45, "gravity": 0.3, "drag": 0.9,
				"life_min": 0.65, "life_max": 1.0,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 47,
				"pos0": [0.0, 0.82, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.76, 0.85, 0.76], "scale1": [0.98, 0.95, 0.98],
				"rot0": [0.22, 0.0, 0.24], "rot1": [-0.22, 5.2, -0.24],
				"c0": 2, "c1": 3, "alpha_in": 0.15, "alpha_out": 0.35,
				"hdr": 3.5, "stretch": 0.6, "turbulence": 0.42,
				"dark_core": 1.0, "ease": S.EASE_IN_OUT,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 67,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 1.82, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.76, 0.76, 0.76],
				"c0": 0, "c1": 1, "alpha_in": 0.18, "alpha_out": 0.55,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "dark_core": 1.0,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.66,
				"speed": 1.0, "gravity": 1.15, "drag": 0.8,
				"swirl": 1.85, "turbulence": 0.55,
				"life_min": 0.45, "life_max": 0.92,
			}),
			S.shell({
				"t0": 0.22, "t1": 0.86, "seed_off": 89,
				"pos0": [0.0, 1.84, 0.0], "pos1": [0.0, 1.94, 0.0],
				"scale0": [0.22, 0.28, 0.22], "scale1": [0.54, 0.6, 0.54],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 3.9, "turbulence": 0.68, "dark_core": 1.0, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 109,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 3.7, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.72,
				"speed": 1.35, "gravity": 1.35, "drag": 0.7,
				"swirl": 2.4, "turbulence": 0.45,
				"life_min": 0.4, "life_max": 0.88,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 139,
				"pos0": [0.0, 1.1, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 2, "c1": 1, "hdr": 2.9, "light_range": 5.8,
				"turbulence": 0.45, "ease": S.EASE_PULSE,
			}),
		],
	}
