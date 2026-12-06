extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/ice-shatter",
	"category": "ice",
	"theme": "Frostbite Monolith Shatter",
	"duration": 2.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.84,
	"shake": 0.34,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Phase 1: intact ice monolith taking impact from -X and jolting
			S.solid({
				"t0": 0.0, "t1": 0.25, "count": 1, "seed_off": 17,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.14, 0.0, 0.0],
				"scale0": [0.75, 1.55, 0.75], "scale1": [0.82, 1.62, 0.82],
				"rot0": [0.0, 0.25, 0.0], "rot1": [0.0, 0.25, -0.1],
				"c0": 1, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_IN_QUAD,
			}),
			# Impact strike flare on the left face before fracture
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.08, "t1": 0.28, "count": 10, "seed_off": 29,
				"pos0": [-0.45, 0.78, 0.0], "pos1": [-0.25, 0.78, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.5,
				"hdr": 5.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.25, "speed": 1.8,
				"drag": 2.5, "life_min": 0.35, "life_max": 0.8,
			}),
			# Phase 2: blinding white shatter flash dome
			S.shell({
				"t0": 0.21, "t1": 0.36,
				"pos0": [0.1, 0.8, 0.0], "pos1": [0.25, 0.8, 0.0],
				"scale0": [0.45, 0.55, 0.45], "scale1": [2.4, 2.0, 2.4],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.72,
				"hdr": 5.8, "turbulence": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 3: heavy tumbling ice chunks blasting forward (+X) & bouncing
			S.solid({
				"t0": 0.24, "t1": 0.96, "count": 20, "seed_off": 59,
				"pos0": [0.12, 0.82, 0.0], "pos1": [2.8, 0.2, 0.0],
				"scale0": [0.24, 0.46, 0.24], "scale1": [0.1, 0.2, 0.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [5.8, 4.4, 6.2],
				"c0": 1, "c1": 3, "alpha_in": 0.03, "alpha_out": 0.28,
				"hdr": 2.5, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_CONE, "spread": 0.65, "speed": 6.4,
				"gravity": -12.5, "drag": 1.1, "life_min": 0.65, "life_max": 1.0,
			}),
			# Razor-fine crystal splinters spraying radially
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.24, "t1": 0.78, "count": 36, "seed_off": 89,
				"pos0": [0.15, 0.82, 0.0], "pos1": [2.6, 0.6, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.72, "speed": 7.6,
				"gravity": -8.5, "drag": 1.5, "stretch": 2.8,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Rolling ice-dust & sparkling glacial vapour billowing along the floor
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.24, "t1": 1.0, "count": 26, "seed_off": 113,
				"pos0": [0.2, 0.55, 0.0], "pos1": [2.5, 0.45, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [1.35, 1.35, 1.35],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 1.15, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_CONE, "spread": 0.68, "speed": 3.8,
				"gravity": -0.9, "drag": 2.0, "turbulence": 0.48,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# 6-fold dendritic snowflakes bursting out of the fractured monolith
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.24, "t1": 0.96, "count": 22, "seed_off": 137,
				"pos0": [0.2, 0.85, 0.0], "pos1": [2.4, 0.85, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_CONE, "spread": 0.72, "speed": 4.8,
				"gravity": -1.4, "drag": 2.2, "swirl": 1.4, "turbulence": 0.45,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Ground frost mandala scar beneath the blast
			S.decal({
				"t0": 0.22, "t1": 0.92,
				"pos0": [0.65, 0.03, 0.0], "pos1": [0.85, 0.03, 0.0],
				"scale0": [1.0, 1.0, 1.0], "scale1": [3.5, 1.0, 2.8],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 3.2, "style": S.DECAL_FROST, "ease": S.EASE_OUT_CUBIC,
			}),
			# Shatter impulse light
			S.light({
				"t0": 0.2, "t1": 0.65,
				"pos0": [0.25, 0.9, 0.0], "pos1": [0.8, 0.8, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.65,
				"hdr": 5.4, "turbulence": 0.18, "light_range": 8.5,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
