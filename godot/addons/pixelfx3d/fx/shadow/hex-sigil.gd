extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/hex-sigil",
	"category": "shadow",
	"theme": "Forbidden Void Hex Seal",
	"duration": 4.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 2.65,
	"shake": 0.24,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["void_gravity"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.86, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [3.1, 1.0, 3.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.8, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.28,
				"hdr": 3.6, "style": S.DECAL_HEX,
			}),
			S.decal({
				"t0": 0.10, "t1": 0.84, "seed_off": 29,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.85, 1.0, 0.85], "scale1": [3.5, 1.0, 3.5],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.2, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.3,
				"hdr": 3.2, "style": S.DECAL_RUNE,
			}),
			S.decal({
				"t0": 0.14, "t1": 0.90, "seed_off": 37,
				"pos0": [0.0, 0.038, 0.0], "pos1": [0.0, 0.038, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [2.85, 1.0, 2.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.6, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 2.8, "style": S.DECAL_ABYSS,
			}),
			S.solid({
				"t0": 0.18, "t1": 0.74, "seed_off": 41,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.28, 0.42, 0.28], "scale1": [0.56, 0.64, 0.56],
				"rot0": [0.2, 0.0, 0.1], "rot1": [0.6, 4.2, 0.3],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.28,
				"hdr": 5.0, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_OUT_QUAD,
			}),
			S.ribbon({
				"t0": 0.02, "t1": 0.66, "seed_off": 43,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [1.38, 0.28, 1.38], "scale1": [1.42, 0.28, 1.42],
				"rot0": [1.57, 0.0, 0.0], "rot1": [1.57, 0.0, 6.28],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.22,
				"hdr": 4.8, "stretch": 0.55, "dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.14, "t1": 0.76, "count": 18, "seed_off": 61,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.35,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.32, "speed": 0.6, "swirl": 1.8, "stretch": 0.0,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.bolts({
				"t0": 0.44, "t1": 0.74, "count": 8, "seed_off": 79,
				"pos0": [-1.15, 1.38, 0.0], "pos1": [1.15, 1.38, 0.0],
				"scale0": [0.08, 1.0, 0.08], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.35,
				"hdr": 5.2, "spread": 0.62, "speed": 18.0, "turbulence": 0.75,
			}),
			S.shell({
				"t0": 0.58, "t1": 0.78, "seed_off": 97,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [2.25, 2.25, 2.25],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 5.8, "turbulence": 0.32, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.60, "t1": 0.98, "count": 12, "seed_off": 107,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.8, 0.0],
				"scale0": [0.46, 0.46, 0.46], "scale1": [1.18, 1.18, 1.18],
				"c0": 0, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.55,
				"hdr": 0.4, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.75, "speed": 2.4, "gravity": 0.8, "drag": 1.8,
				"stretch": 1.0,
			}),
			S.burst({
				"t0": 0.68, "t1": 1.0, "count": 24, "seed_off": 113,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 0.4, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 0, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 1.6, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_SPHERE,
				"spread": 1.3, "speed": 1.8, "gravity": -2.8, "drag": 1.2,
				"stretch": 1.0,
			}),
			S.light({
				"t0": 0.05, "t1": 0.92, "seed_off": 139,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 5.0, "light_range": 10.0, "ease": S.EASE_PULSE,
			}),
		],
	}
