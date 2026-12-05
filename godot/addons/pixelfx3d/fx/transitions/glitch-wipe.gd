extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/glitch-wipe",
	"category": "transitions",
	"theme": "Fractured Astral Rift Tear",
	"duration": 1.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.88,
	"shake": 0.42,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0A0614", "#8A1C7C", "#42E8FF", "#FFF5FF"],
		"layers": [
			S.ribbon({
				"t0": 0.0, "t1": 0.58, "count": 5, "seed_off": 17,
				"pos0": [-2.8, 1.45, 0.0], "pos1": [0.4, 1.45, 0.0],
				"scale0": [2.2, 0.38, 2.2], "scale1": [3.4, 0.52, 3.4],
				"rot0": [0.0, 0.0, 0.05], "rot1": [0.0, 0.35, -0.05],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.25,
				"hdr": 4.8, "spread": 1.1, "stretch": 0.75,
				"turbulence": 0.85, "dark_core": 1.0, "ease": S.EASE_POP,
			}),
			S.bolts({
				"t0": 0.08, "t1": 0.78, "count": 12, "seed_off": 37,
				"pos0": [-3.2, 1.45, 0.0], "pos1": [3.2, 1.45, 0.0],
				"scale0": [0.1, 1.0, 0.1], "scale1": [0.04, 1.0, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 6.0, "spread": 1.15, "speed": 24.0, "turbulence": 0.95,
			}),
			S.solid({
				"t0": 0.14, "t1": 0.86, "count": 22, "seed_off": 59,
				"pos0": [-2.0, 1.45, 0.0], "pos1": [2.0, 1.45, 0.0],
				"scale0": [0.42, 0.08, 0.12], "scale1": [0.14, 0.04, 0.08],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.35,
				"hdr": 4.2, "style": S.SOLID_SHARD, "dark_core": 0.9,
				"emit_mode": S.EMIT_LINE, "spread": 1.35,
				"speed": 4.2, "drag": 1.4, "life_min": 0.25, "life_max": 0.65,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.06, "t1": 0.94, "count": 54, "seed_off": 83,
				"pos0": [-2.4, 1.45, 0.0], "pos1": [2.4, 1.45, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.42,
				"hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 1.4,
				"speed": 6.8, "drag": 1.2, "stretch": 4.2,
				"turbulence": 0.85, "life_min": 0.2, "life_max": 0.55,
			}),
			S.ribbon({
				"t0": 0.54, "t1": 1.0, "count": 5, "seed_off": 107,
				"pos0": [-0.3, 1.45, 0.0], "pos1": [3.0, 1.45, 0.0],
				"scale0": [3.4, 0.5, 3.4], "scale1": [2.2, 0.28, 2.2],
				"rot0": [0.0, 0.2, -0.05], "rot1": [0.0, -0.25, 0.05],
				"c0": 3, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 5.0, "spread": 1.15, "stretch": 0.7,
				"turbulence": 0.9, "dark_core": 1.0, "ease": S.EASE_OUT_CUBIC,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 139,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.8, "light_range": 9.0,
				"turbulence": 0.85, "ease": S.EASE_PULSE,
			}),
		],
	}
