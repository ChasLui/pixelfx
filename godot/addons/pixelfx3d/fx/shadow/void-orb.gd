extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/void-orb",
	"category": "shadow",
	"theme": "Gravity Void Anomaly Sphere",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["void_gravity"],
		"layers": [
			S.solid({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.58, 0.58, 0.58], "scale1": [0.62, 0.62, 0.62],
				"rot0": [0.2, 0.0, 0.1], "rot1": [0.8, 3.14, 0.5],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 5.4, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_PULSE,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.74, 0.74, 0.74], "scale1": [0.82, 0.82, 0.82],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "turbulence": 0.56, "dark_core": 1.0, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 43,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [1.50, 0.44, 1.50], "scale1": [1.50, 0.44, 1.50],
				"rot0": [0.46, 0.0, -0.32], "rot1": [0.46, 6.28, -0.32],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.0, "stretch": 0.55, "dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 61,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [1.14, 0.28, 1.14], "scale1": [1.14, 0.28, 1.14],
				"rot0": [-0.62, 1.5, 0.48], "rot1": [-0.62, -4.78, 0.48],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "stretch": 0.45, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 79,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 4.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_IMPLODE,
				"spread": 2.25, "speed": 3.2, "swirl": 4.6, "stretch": 2.8,
				"life_min": 0.4, "life_max": 0.9,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.15, 0.15, 0.15],
				"c0": 0, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 0.38, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_IMPLODE,
				"spread": 1.85, "speed": 1.6, "swirl": 3.0, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 103,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.15, "speed": 0.45, "swirl": 2.4, "stretch": 0.0,
				"life_min": 0.48, "life_max": 0.94,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 109,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.78, "speed": 0.35, "swirl": -2.8, "stretch": 0.0,
				"life_min": 0.42, "life_max": 0.88,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.45, 1.0, 2.45], "scale1": [2.45, 1.0, 2.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.DECAL_ABYSS, "ease": S.EASE_LINEAR,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 139,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "light_range": 9.0, "turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
		],
	}
