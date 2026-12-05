extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/achievement",
	"category": "ui",
	"theme": "Tarnished Relic Unlocked",
	"duration": 2.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.08,
	"shake": 0.25,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.decal({
				"t0": 0.06, "t1": 0.96, "seed_off": 11,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [2.8, 1.0, 2.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.8, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 3.4, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.14, "t1": 0.9, "seed_off": 29,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [1.85, 1.0, 1.85],
				"rot0": [0.0, 0.8, 0.0], "rot1": [0.0, -2.0, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.02, "t1": 0.88, "seed_off": 47,
				"pos0": [-2.6, 1.65, 0.0], "pos1": [2.6, 1.65, 0.0],
				"scale0": [0.06, 1.0, 0.06], "scale1": [0.22, 1.0, 0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 5.4, "style": S.BEAM_LASER, "speed": 3.2,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.16, "t1": 0.92, "seed_off": 67,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.72, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.38, 0.48, 0.22],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 4.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_POP,
			}),
			S.shell({
				"t0": 0.18, "t1": 0.54, "seed_off": 89,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [1.85, 1.85, 1.85],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.58,
				"hdr": 5.6, "turbulence": 0.18, "ease": S.EASE_POP,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.16, "t1": 0.62, "count": 4, "seed_off": 101,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.7, 0.0],
				"scale0": [2.8, 0.78, 1.0], "scale1": [4.0, 0.22, 1.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 7.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08,
				"speed": 0.1, "life_min": 0.65, "life_max": 1.0,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.18, "t1": 1.0, "count": 28, "seed_off": 113,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.9, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_RING, "spread": 1.35,
				"speed": 2.2, "gravity": 1.35, "drag": 1.1,
				"swirl": 1.4, "life_min": 0.35, "life_max": 0.85,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.20, "t1": 0.98, "count": 20, "seed_off": 131,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 3.0, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.48,
				"hdr": 4.7, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 1.1,
				"speed": 1.6, "gravity": 1.3, "drag": 0.85,
				"swirl": 2.0, "life_min": 0.4, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.08, "t1": 0.96, "seed_off": 149,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.8, "light_range": 8.2,
				"turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
		],
	}
