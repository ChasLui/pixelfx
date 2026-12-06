extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/disintegrate",
	"category": "spawn",
	"theme": "spirit_ash_disintegrate",
	"duration": 3.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.12,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["spirit_ash"],
		"layers": [
			# Phase 1: Spectral static crackles over the body before peeling apart
			S.bolts({
				"t0": 0.0, "t1": 0.34, "count": 9, "seed_off": 11,
				"pos0": [0.0, 1.9, 0.0], "pos1": [0.0, 0.12, 0.0],
				"scale0": [0.06, 1.0, 0.06], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 5.4, "spread": 0.52, "speed": 18.0,
				"turbulence": 0.72, "alpha_in": 0.1, "alpha_out": 0.5,
				"ease": S.EASE_PULSE,
			}),
			# White-hot spectral body flash then smooth dissolution fade
			S.shell({
				"t0": 0.06, "t1": 0.58, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.15, 1.12, 0.0],
				"scale0": [0.62, 1.18, 0.62], "scale1": [0.78, 1.08, 0.78],
				"c0": 3, "c1": 2, "hdr": 4.8, "turbulence": 0.78,
				"alpha_in": 0.14, "alpha_out": 0.6, "ease": S.EASE_OUT_QUAD,
			}),
			# Descending spectral peel ring sweeping from crown down to boots
			S.ribbon({
				"t0": 0.18, "t1": 0.76, "count": 2, "seed_off": 47,
				"pos0": [0.0, 1.95, 0.0], "pos1": [0.0, 0.08, 0.0],
				"scale0": [0.85, 0.16, 0.85], "scale1": [1.05, 0.12, 1.05],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 5.2, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.6, "stretch": 0.5, "turbulence": 0.4,
				"alpha_in": 0.1, "alpha_out": 0.45, "ease": S.EASE_IN_OUT,
			}),
			# Phase 2: Iconic Soulsborne glowing-edge spirit-ash flakes peeling & drifting on the wind
			S.stream({
				"t0": 0.16, "t1": 0.94, "count": 48, "seed_off": 71,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.25, 0.0], "pos1": [1.8, 1.95, 0.2],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "hdr": 2.9, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.62, "speed": 2.4,
				"gravity": 1.35, "drag": 1.0, "swirl": 1.8, "turbulence": 0.65,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Luminous cooling spirit-motes streaming away on the same breeze
			S.stream({
				"t0": 0.18, "t1": 0.98, "count": 38, "seed_off": 97,
				"pos0": [0.0, 0.3, 0.0], "pos1": [2.2, 2.1, 0.25],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 4.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.58, "speed": 2.9,
				"gravity": 1.6, "drag": 0.85, "swirl": 2.1, "turbulence": 0.55,
				"life_min": 0.4, "life_max": 0.95,
			}),
			# Pale rune ring fading quietly on the ground where the warrior stood
			S.decal({
				"t0": 0.08, "t1": 0.92, "count": 1, "seed_off": 131,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [1.4, 1.0, 1.4], "scale1": [2.6, 1.0, 2.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.4, 0.0],
				"c0": 2, "c1": 1, "hdr": 2.4, "style": S.DECAL_RUNE,
				"alpha_in": 0.15, "alpha_out": 0.6, "ease": S.EASE_OUT_QUAD,
			}),
			# Soft fading spectral teal light
			S.light({
				"t0": 0.04, "t1": 0.86, "seed_off": 163,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.8, 1.6, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.4, "light_range": 7.5,
				"alpha_in": 0.1, "alpha_out": 0.65, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
