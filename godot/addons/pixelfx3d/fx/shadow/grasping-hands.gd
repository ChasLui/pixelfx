extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/grasping-hands",
	"category": "shadow",
	"theme": "Abyssal Blackflame Claws",
	"duration": 3.1,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.05,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["blackflame"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.96, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [3.1, 1.0, 3.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.2, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.32,
				"hdr": 2.8, "style": S.DECAL_ABYSS,
			}),
			S.decal({
				"t0": 0.12, "t1": 0.54, "seed_off": 29,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [3.4, 1.0, 3.4],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 3.4, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.14, "t1": 0.84, "count": 10, "seed_off": 43,
				"pos0": [0.0, -0.15, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.16, 1.25, 0.16], "scale1": [0.10, 0.95, 0.10],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.32,
				"hdr": 3.8, "style": S.SOLID_SHARD, "emit_mode": S.EMIT_RING,
				"spread": 0.95, "speed": 1.8, "gravity": -1.2, "drag": 2.2,
				"dark_core": 1.0,
			}),
			S.solid({
				"t0": 0.20, "t1": 0.80, "count": 6, "seed_off": 61,
				"pos0": [0.0, -0.1, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.14, 1.55, 0.14], "scale1": [0.08, 1.1, 0.08],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 4.4, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_RING,
				"spread": 0.48, "speed": 2.4, "gravity": -1.6, "drag": 2.4,
				"dark_core": 1.0,
			}),
			S.bolts({
				"t0": 0.16, "t1": 0.82, "count": 10, "seed_off": 79,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 1.95, 0.0],
				"scale0": [0.12, 1.0, 0.12], "scale1": [0.04, 1.0, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.38,
				"hdr": 4.0, "spread": 1.0, "speed": 9.0, "turbulence": 0.8,
				"dark_core": 1.0,
			}),
			S.ribbon({
				"t0": 0.16, "t1": 0.76, "seed_off": 89,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.75, 0.45, 0.75], "scale1": [1.95, 0.62, 1.95],
				"rot0": [0.22, -1.2, 0.15], "rot1": [0.22, 3.2, 0.15],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.6, "stretch": 0.52, "dark_core": 1.0, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.14, "t1": 0.78, "count": 18, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.95, 0.95, 0.95],
				"c0": 0, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.55,
				"hdr": 0.35, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.1, "speed": 2.6, "gravity": 0.9, "drag": 1.5,
				"stretch": 1.0,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.18, "t1": 0.96, "count": 18, "seed_off": 113,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.3, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 1.9, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_CYLINDER,
				"spread": 1.15, "speed": 1.2, "gravity": 1.4, "swirl": 1.4,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.burst({
				"t0": 0.20, "t1": 0.88, "count": 6, "seed_off": 127,
				"pos0": [0.0, 0.75, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_RING,
				"spread": 1.05, "speed": 1.2, "gravity": 0.5, "swirl": 2.0,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.10, "t1": 0.90, "seed_off": 139,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.0, "light_range": 9.0, "ease": S.EASE_PULSE,
			}),
		],
	}
