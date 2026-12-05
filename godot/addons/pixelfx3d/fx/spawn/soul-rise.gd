extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/soul-rise",
	"category": "spawn",
	"theme": "spirit_soul_ascension",
	"duration": 3.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.55,
	"shake": 0.06,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["spirit_ash"],
		"layers": [
			# Phase 1: Soft pale rune sigil breathing beneath the fallen body
			S.decal({
				"t0": 0.0, "t1": 0.85, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [1.0, 1.0, 1.0], "scale1": [2.6, 1.0, 2.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.6, 0.0],
				"c0": 2, "c1": 1, "hdr": 2.8, "style": S.DECAL_RUNE,
				"alpha_in": 0.16, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
			# Body outline flares bright teal-white before the spirit detaches
			S.shell({
				"t0": 0.0, "t1": 0.34, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.58, 1.12, 0.58], "scale1": [0.76, 1.32, 0.76],
				"c0": 3, "c1": 2, "hdr": 4.8, "turbulence": 0.35,
				"alpha_in": 0.18, "alpha_out": 0.55, "ease": S.EASE_PULSE,
			}),
			# Phase 2: Luminous spectral soul vessel lifting and elongating upward
			S.shell({
				"t0": 0.22, "t1": 0.96, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 4.1, 0.0],
				"scale0": [0.56, 1.25, 0.56], "scale1": [0.18, 1.95, 0.18],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.6, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.6, "turbulence": 0.55,
				"alpha_in": 0.14, "alpha_out": 0.45, "ease": S.EASE_IN_OUT,
			}),
			# Rippling wisp tail trailing smoothly beneath the ascending soul
			S.beam({
				"t0": 0.22, "t1": 0.94, "count": 1, "seed_off": 71,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 3.85, 0.0],
				"scale0": [0.46, 1.0, 0.46], "scale1": [0.10, 1.0, 0.10],
				"c0": 2, "c1": 1, "hdr": 3.4, "style": S.BEAM_FLAME,
				"speed": 3.6, "swirl": 2.4, "turbulence": 0.35,
				"alpha_in": 0.16, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
			# Twin ascending helical spirit wisps coiling heavenward
			S.stream({
				"t0": 0.18, "t1": 0.98, "count": 34, "seed_off": 97,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 4.2, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.0, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_HELIX, "spread": 0.58, "speed": 2.4,
				"gravity": 1.6, "drag": 0.4, "swirl": 3.2,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Ethereal drifting spirit-ash flakes trailing off the departing soul
			S.stream({
				"t0": 0.24, "t1": 1.0, "count": 26, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.5, 0.0], "pos1": [0.0, 3.6, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 0, "hdr": 0.5, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.65, "speed": 1.2,
				"gravity": 1.4, "drag": 0.8, "swirl": 1.8, "turbulence": 0.45,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Soft haunting spirit light ascending with the soul
			S.light({
				"t0": 0.04, "t1": 0.94, "seed_off": 163,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 3.8, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "light_range": 7.5,
				"alpha_in": 0.12, "alpha_out": 0.55, "ease": S.EASE_PULSE,
			}),
		],
	}
