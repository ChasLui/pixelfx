extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/quest-complete",
	"category": "ui",
	"theme": "GREAT ENEMY FELLED Banner",
	"duration": 2.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.95,
	"shake": 0.4,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#2B0C08", "#B88424", "#FFE078", "#FFFBE8"],
		"layers": [
			S.beam({
				"t0": 0.04, "t1": 0.94, "seed_off": 11,
				"pos0": [-3.5, 1.75, 0.0], "pos1": [3.5, 1.75, 0.0],
				"scale0": [0.05, 1.0, 0.05], "scale1": [0.28, 1.0, 0.28],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 5.6, "style": S.BEAM_LASER, "speed": 2.8,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 0.96, "seed_off": 29,
				"pos0": [0.0, 1.75, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.55, 0.9, 0.55], "scale1": [3.3, 0.9, 3.3],
				"rot0": [0.12, -0.5, 0.0], "rot1": [0.12, 0.5, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 4.6, "stretch": 0.72, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.08, "t1": 0.98, "seed_off": 47,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [0.85, 1.0, 0.85], "scale1": [3.5, 1.0, 3.5],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.8, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 3.5, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.34, "t1": 0.86, "seed_off": 67,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [3.9, 1.0, 3.9],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 4.8, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.shell({
				"t0": 0.34, "t1": 0.66, "seed_off": 89,
				"pos0": [0.0, 1.75, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [2.3, 2.3, 2.3],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.58,
				"hdr": 6.2, "turbulence": 0.18, "ease": S.EASE_POP,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.35, "t1": 0.88, "count": 42, "seed_off": 109,
				"pos0": [0.0, 1.75, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.5, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_RING, "spread": 0.5,
				"speed": 5.6, "drag": 1.6, "stretch": 3.2,
				"life_min": 0.35, "life_max": 0.88,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.06, "t1": 1.0, "count": 46, "seed_off": 131,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 3.3, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.48,
				"hdr": 4.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.75,
				"speed": 1.6, "gravity": 1.45, "drag": 0.9,
				"swirl": 1.25, "turbulence": 0.35,
				"life_min": 0.42, "life_max": 0.92,
			}),
			S.light({
				"t0": 0.04, "t1": 0.98, "seed_off": 163,
				"pos0": [0.0, 1.75, 0.0], "pos1": [0.0, 1.75, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "light_range": 10.0,
				"turbulence": 0.16, "ease": S.EASE_PULSE,
			}),
		],
	}
