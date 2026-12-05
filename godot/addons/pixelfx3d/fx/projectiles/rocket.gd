extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/rocket",
	"category": "projectiles",
	"theme": "iron_war_rocket",
	"duration": 1.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.08,
	"origin_y": 1.1,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Heavy dark-iron tapered warhead oriented along +X
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.72, 0.0, 0.0], "pos1": [0.72, 0.0, 0.0],
				"scale0": [0.24, 0.72, 0.24], "scale1": [0.24, 0.72, 0.24],
				"rot0": [0.0, 0.0, -1.5708], "rot1": [6.2832, 0.0, -1.5708],
				"c0": 2, "c1": 1, "hdr": 2.4, "style": S.SOLID_BLADE,
				"dark_core": 1.0, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# White-hot nozzle shock-diamond core right behind rocket tail
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.18, 0.0, 0.0], "pos1": [0.18, 0.0, 0.0],
				"scale0": [0.42, 0.20, 0.20], "scale1": [0.52, 0.24, 0.24],
				"c0": 3, "c1": 2, "hdr": 6.6, "turbulence": 0.35,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Roaring supersonic thruster jet firing toward -X
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [0.22, 0.0, 0.0], "pos1": [-1.85, 0.0, 0.0],
				"scale0": [0.30, 1.0, 0.30], "scale1": [0.12, 1.0, 0.12],
				"c0": 3, "c1": 1, "hdr": 5.4, "style": S.BEAM_FLAME,
				"speed": 13.0, "swirl": 3.5, "turbulence": 0.42,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Fierce shower of incandescent exhaust embers tearing backward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 71,
				"pos0": [0.15, 0.0, 0.0], "pos1": [-2.4, 0.0, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.28, "speed": 7.6,
				"gravity": -1.2, "drag": 1.2, "turbulence": 0.4,
				"stretch": 3.6, "life_min": 0.25, "life_max": 0.7,
			}),
			# Thick billowing fire-lit coal exhaust smoke trail
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-0.35, 0.0, 0.0], "pos1": [-3.4, 0.0, 0.0],
				"scale0": [0.26, 0.26, 0.26], "scale1": [1.15, 1.15, 1.15],
				"color": "#3E3848", "c1": 0, "hdr": 0.42,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.34, "speed": 4.2, "gravity": 0.6, "drag": 1.8,
				"swirl": 1.2, "turbulence": 0.55, "life_min": 0.45, "life_max": 0.95,
			}),
			# Nozzle roaring flame dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.1, 0.0, 0.0], "pos1": [0.1, 0.0, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "light_range": 8.0,
				"turbulence": 0.4, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
