extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/life-steal",
	"category": "shadow",
	"theme": "Mohgwyn Bloodflame Siphon",
	"duration": 2.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.05,
	"shake": 0.24,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.34, "seed_off": 11,
				"pos0": [3.6, 1.15, 0.0], "pos1": [3.6, 1.15, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [1.28, 1.28, 1.28],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.5,
				"hdr": 5.2, "turbulence": 0.38, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.04, "t1": 0.56, "count": 20, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [3.6, 1.15, 0.0], "pos1": [3.6, 1.15, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.48,
				"hdr": 1.4, "style": S.PARTICLE_BLOOD, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.35, "speed": 3.6, "gravity": -4.8, "drag": 1.5,
				"stretch": 1.0,
			}),
			S.ribbon({
				"t0": 0.16, "t1": 0.74, "seed_off": 37,
				"pos0": [3.6, 1.15, 0.0], "pos1": [0.2, 1.15, 0.0],
				"scale0": [0.75, 0.36, 0.75], "scale1": [1.15, 0.42, 1.15],
				"rot0": [0.4, 0.0, 0.3], "rot1": [-0.3, 4.8, -0.3],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 4.8, "stretch": 0.52, "dark_core": 1.0, "ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.18, "t1": 0.72, "seed_off": 43,
				"pos0": [3.6, 1.15, 0.0], "pos1": [0.2, 1.15, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [0.16, 1.0, 0.16],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 4.4, "style": S.BEAM_WATER, "swirl": 3.8, "ease": S.EASE_PULSE,
			}),
			S.bolts({
				"t0": 0.20, "t1": 0.68, "count": 10, "seed_off": 61,
				"pos0": [3.6, 1.15, 0.0], "pos1": [0.2, 1.15, 0.0],
				"scale0": [0.09, 1.0, 0.09], "scale1": [0.04, 1.0, 0.04],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 4.8, "spread": 0.45, "speed": 15.0, "turbulence": 0.7,
				"dark_core": 1.0,
			}),
			S.stream({
				"t0": 0.18, "t1": 0.76, "count": 22, "seed_off": 79,
				"pos0": [3.6, 1.15, 0.0], "pos1": [0.1, 1.1, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 4.6, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_LINE,
				"spread": 0.38, "speed": 5.2, "swirl": 2.4, "stretch": 3.0,
				"life_min": 0.35, "life_max": 0.75,
			}),
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.14, "t1": 0.88, "count": 12, "seed_off": 89,
				"pos0": [3.4, 1.1, 0.0], "pos1": [0.3, 1.15, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.85, 0.85, 0.85],
				"c0": 0, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.55,
				"hdr": 0.4, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.45, "speed": 1.8, "gravity": 0.5, "swirl": 2.0,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.burst({
				"t0": 0.54, "t1": 0.82, "count": 3, "seed_off": 93,
				"pos0": [0.0, 1.12, 0.0], "pos1": [0.0, 1.2, 0.0],
				"scale0": [1.15, 1.15, 1.15], "scale1": [0.1, 0.1, 0.1],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.5,
				"hdr": 6.0, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.15, "speed": 0.45, "gravity": 0.0, "drag": 2.4,
				"stretch": 0.0, "ease": S.EASE_POP,
			}),
			S.shell({
				"t0": 0.56, "t1": 0.96, "seed_off": 97,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.35, 0.45, 0.35], "scale1": [1.18, 1.38, 1.18],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.5,
				"hdr": 4.4, "turbulence": 0.4, "dark_core": 1.0, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.54, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [2.3, 1.0, 2.3],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.2, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.48,
				"hdr": 3.4, "style": S.DECAL_ABYSS,
			}),
			S.light({
				"t0": 0.02, "t1": 0.96, "seed_off": 139,
				"pos0": [3.6, 1.2, 0.0], "pos1": [0.0, 1.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.0, "light_range": 9.5, "ease": S.EASE_PULSE,
			}),
		],
	}
