extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "holy/resurrection",
	"category": "holy",
	"theme": "Grace of Gold Revival Wings",
	"duration": 4.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 2.35,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.96, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [4.0, 1.0, 4.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.2, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.32,
				"hdr": 3.8, "style": S.DECAL_RUNE,
			}),
			S.beam({
				"t0": 0.04, "t1": 0.66, "seed_off": 23,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 7.6, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [1.15, 1.0, 1.15],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.4,
				"hdr": 4.2, "style": S.BEAM_PILLAR, "swirl": 2.0, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.04, "t1": 0.78, "count": 40, "seed_off": 41,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 3.4, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.4,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 1.15, "speed": 1.6, "gravity": 2.0, "swirl": 2.8,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.ribbon({
				"t0": 0.34, "t1": 0.76, "seed_off": 59,
				"pos0": [-0.18, 1.38, -0.25], "pos1": [-0.35, 1.55, -0.25],
				"scale0": [0.35, 0.22, 0.35], "scale1": [2.25, 0.85, 1.85],
				"rot0": [0.2, 0.45, 0.9], "rot1": [-0.25, -0.35, 0.32],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.38,
				"hdr": 5.0, "stretch": 0.6, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.34, "t1": 0.76, "seed_off": 73,
				"pos0": [0.18, 1.38, -0.25], "pos1": [0.35, 1.55, -0.25],
				"scale0": [0.35, 0.22, 0.35], "scale1": [2.25, 0.85, 1.85],
				"rot0": [0.2, 2.69, -0.9], "rot1": [-0.25, 3.49, -0.32],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.38,
				"hdr": 5.0, "stretch": 0.6, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.40, "t1": 0.94, "seed_off": 97,
				"pos0": [0.0, 2.15, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.58, 0.20, 0.58], "scale1": [0.60, 0.20, 0.60],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.28, 0.0],
				"c0": 3, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 4.8, "stretch": 0.5, "ease": S.EASE_LINEAR,
			}),
			S.decal({
				"t0": 0.46, "t1": 0.82, "seed_off": 113,
				"pos0": [0.0, 0.034, 0.0], "pos1": [0.0, 0.034, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [5.4, 1.0, 5.4],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.5,
				"hdr": 4.8, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.66, "t1": 1.0, "count": 20, "seed_off": 131,
				"pos0": [0.0, 1.55, -0.2], "pos1": [0.0, 1.55, -0.2],
				"scale0": [0.15, 0.36, 0.05], "scale1": [0.08, 0.20, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 3.8, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.8, "speed": 3.4, "gravity": -0.75, "drag": 2.4,
				"swirl": 0.9, "life_min": 0.55, "life_max": 1.0,
			}),
			S.light({
				"t0": 0.04, "t1": 0.96, "seed_off": 157,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.85, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.4,
				"hdr": 6.2, "light_range": 12.5, "ease": S.EASE_PULSE,
			}),
		],
	}
