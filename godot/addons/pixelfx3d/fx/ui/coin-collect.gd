extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/coin-collect",
	"category": "ui",
	"theme": "Golden Rune Absorption",
	"duration": 2.45,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.78,
	"shake": 0.12,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.24, "seed_off": 13,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [1.05, 1.05, 1.05],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 5.6, "turbulence": 0.14, "ease": S.EASE_POP,
			}),
			S.decal({
				"t0": 0.0, "t1": 0.52, "seed_off": 29,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [1.85, 1.0, 1.85],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.52,
				"hdr": 3.4, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.04, "t1": 0.58, "count": 16, "seed_off": 47,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.14, 0.18, 0.08], "scale1": [0.11, 0.14, 0.06],
				"rot0": [0.0, 0.0, 0.0], "rot1": [2.2, 8.5, 1.8],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.35,
				"hdr": 4.4, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_CONE, "spread": 0.85,
				"speed": 3.5, "gravity": -4.2, "drag": 1.3,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.36, "t1": 0.92, "count": 38, "seed_off": 71,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 4.9, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_IMPLODE, "spread": 1.85,
				"speed": 4.2, "swirl": 3.6, "drag": 0.7,
				"stretch": 2.6, "life_min": 0.35, "life_max": 0.82,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.7, "t1": 1.0, "count": 20, "seed_off": 97,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.52, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.5,
				"hdr": 5.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.45,
				"speed": 2.6, "drag": 1.8, "life_min": 0.35, "life_max": 0.85,
			}),
			S.light({
				"t0": 0.0, "t1": 0.96, "seed_off": 127,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.2, "light_range": 6.8,
				"turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
		],
	}
