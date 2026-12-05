extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/eclipse",
	"category": "shadow",
	"theme": "Castle Sol Darksign Eclipse",
	"duration": 4.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#07050A", "#7A1E14", "#FF9A3C", "#FFF6DC"],
		"layers": [
			S.solid({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.88, 0.88, 0.88], "scale1": [0.90, 0.90, 0.90],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 5.2, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_PULSE,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [1.05, 1.05, 1.05], "scale1": [1.24, 1.24, 1.24],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "turbulence": 0.38, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 43,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [1.12, 0.38, 1.12], "scale1": [1.12, 0.38, 1.12],
				"rot0": [1.57, 0.0, 0.0], "rot1": [1.57, 0.0, 6.28],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.6, "stretch": 0.6, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 61,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [1.72, 0.34, 1.72], "scale1": [1.72, 0.34, 1.72],
				"rot0": [1.57, 0.16, 1.2], "rot1": [1.57, 0.16, -1.94],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "stretch": 0.5, "dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.68, 2.42, 0.18], "pos1": [0.68, 2.42, 0.18],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.28, 0.28, 0.28],
				"c0": 3, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 6.6, "turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 89,
				"pos0": [0.68, 2.42, 0.18], "pos1": [0.68, 2.42, 0.18],
				"scale0": [0.72, 0.72, 0.72], "scale1": [0.32, 0.32, 0.32],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 6.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.06, "speed": 0.1, "stretch": 0.0,
				"life_min": 0.55, "life_max": 0.95,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 97,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.42,
				"hdr": 4.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.2, "speed": 0.7, "swirl": 1.6, "stretch": 0.0,
				"life_min": 0.45, "life_max": 0.95,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 103,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 2.1, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.95, 0.95, 0.95],
				"c0": 0, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.52,
				"hdr": 0.4, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.05, "speed": 0.45, "gravity": 0.3, "swirl": -1.4,
				"stretch": 1.0, "life_min": 0.5, "life_max": 0.95,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.9, 1.0, 2.9], "scale1": [2.9, 1.0, 2.9],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "style": S.DECAL_ABYSS, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [2.1, 1.0, 2.1], "scale1": [2.1, 1.0, 2.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 139,
				"pos0": [0.0, 1.85, 0.25], "pos1": [0.0, 1.85, 0.25],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.8, "light_range": 11.5, "turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
		],
	}
