extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/feather-burst",
	"category": "holy",
	"theme": "Crucible Angelic Plume Burst",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.30,
	"shake": 0.10,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#4A4560", "#B8AEC8", "#FFE6A3", "#FFFDF7"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.24, "seed_off": 11,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [1.45, 1.45, 1.45],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 4.8, "turbulence": 0.2, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.02, "t1": 0.36, "count": 2, "seed_off": 23,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.32, 0.34, 0.32], "scale1": [2.05, 0.45, 2.05],
				"rot0": [0.35, 0.0, 0.2], "rot1": [0.35, 3.6, 0.2],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.5,
				"hdr": 3.8, "stretch": 0.45, "ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.03, "t1": 0.98, "count": 14, "seed_off": 43,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.14, 0.34, 0.05], "scale1": [0.10, 0.24, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.35,
				"hdr": 3.4, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.25, "speed": 4.4, "gravity": -0.9, "drag": 3.0,
				"swirl": 1.1, "life_min": 0.6, "life_max": 1.0,
			}),
			S.burst({
				"t0": 0.04, "t1": 1.0, "count": 24, "seed_off": 61,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.07, 0.07, 0.07],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 1.4, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.35, "speed": 2.8, "gravity": -0.55, "drag": 2.6,
				"turbulence": 1.25, "stretch": 1.0, "life_min": 0.55, "life_max": 1.0,
			}),
			S.burst({
				"t0": 0.02, "t1": 0.72, "count": 16, "seed_off": 83,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.3, "speed": 3.2, "gravity": -0.35, "drag": 2.4,
				"stretch": 0.0, "life_min": 0.4, "life_max": 0.9,
			}),
			S.burst({
				"t0": 0.03, "t1": 0.88, "count": 8, "seed_off": 91,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 4.0, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 1.1, "speed": 1.4, "gravity": 0.4, "drag": 1.8,
				"swirl": 2.2, "stretch": 0.0, "life_min": 0.48, "life_max": 0.95,
			}),
			S.burst({
				"t0": 0.0, "t1": 0.38, "count": 10, "seed_off": 101,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [0.78, 0.78, 0.78],
				"c0": 3, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 0.85, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.25, "speed": 1.5, "gravity": 0.2, "drag": 2.2,
				"stretch": 1.0,
			}),
			S.decal({
				"t0": 0.02, "t1": 0.82, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [2.6, 1.0, 2.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.8, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.48,
				"hdr": 3.0, "style": S.DECAL_RUNE,
			}),
			S.light({
				"t0": 0.0, "t1": 0.56, "seed_off": 127,
				"pos0": [0.0, 1.4, 0.0], "pos1": [0.0, 1.4, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 4.8, "light_range": 9.0, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
