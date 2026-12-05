extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/bullet-tracer",
	"category": "projectiles",
	"theme": "Jar Cannon Incendiary Tracer",
	"duration": 0.6,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 1.1,
	"flags": S.FLAG_DIRECTIONAL,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# White-hot burning incendiary slug core at leading tip
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 13,
				"pos0": [1.08, 0.0, 0.0], "pos1": [1.08, 0.0, 0.0],
				"scale0": [0.30, 0.10, 0.10], "scale1": [0.35, 0.12, 0.12],
				"c0": 3, "c1": 2, "hdr": 6.8, "turbulence": 0.20,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Sharp supersonic nose cross-flare
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 19,
				"pos0": [1.14, 0.0, 0.0], "pos1": [1.18, 0.0, 0.0],
				"scale0": [0.76, 0.34, 1.0], "scale1": [0.16, 0.09, 0.16],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.05, "speed": 0.4,
				"stretch": 1.0, "life_min": 0.35, "life_max": 0.72,
			}),
			# Long blazing tracer core cooling from white-gold to crimson ember
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 31,
				"pos0": [-2.45, 0.0, 0.0], "pos1": [1.08, 0.0, 0.0],
				"scale0": [0.10, 1.0, 0.10], "scale1": [0.085, 1.0, 0.085],
				"c0": 3, "c1": 1, "hdr": 5.8, "style": S.BEAM_LASER,
				"speed": 10.5, "swirl": 1.4, "turbulence": 0.14,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Outer sputtering flame sheath & shock-collar ribbon
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 53,
				"pos0": [-3.05, 0.0, 0.0], "pos1": [0.22, 0.0, 0.0],
				"scale0": [0.20, 1.0, 0.20], "scale1": [0.15, 1.0, 0.15],
				"c0": 2, "c1": 0, "hdr": 3.4, "style": S.BEAM_FLAME,
				"speed": 9.5, "swirl": 2.6, "turbulence": 0.36,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 61,
				"pos0": [0.45, 0.0, 0.0], "pos1": [0.25, 0.0, 0.0],
				"scale0": [0.34, 0.20, 0.34], "scale1": [0.48, 0.18, 0.48],
				"rot0": [0.0, 0.0, 1.5708], "rot1": [6.283, 0.0, 1.5708],
				"c0": 3, "c1": 2, "hdr": 4.0, "stretch": 0.50,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			# Sputtering hot sparks & glowing cinders shedding along the wake
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 73,
				"pos0": [0.98, 0.0, 0.0], "pos1": [-2.65, 0.0, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.18, "speed": 4.8,
				"gravity": -1.8, "drag": 1.2, "turbulence": 0.45,
				"stretch": 3.8, "life_min": 0.25, "life_max": 0.70,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 89,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.25, 0.0, 0.0], "pos1": [-2.85, 0.20, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 1, "hdr": 2.8, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_LINE, "spread": 0.16, "speed": 2.4,
				"gravity": 0.65, "drag": 1.3, "stretch": 1.0,
				"life_min": 0.32, "life_max": 0.78,
			}),
			# Thin dark cordite smoke thread curling behind
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 103,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-0.30, 0.0, 0.0], "pos1": [-3.15, 0.0, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.46, 0.46, 0.46],
				"color": "#38303E", "c1": 0, "hdr": 0.38,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.14, "speed": 1.6, "gravity": 0.65, "drag": 1.5,
				"turbulence": 0.36, "stretch": 1.0, "life_min": 0.40, "life_max": 0.90,
			}),
			# Supersonic tip flash light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 137,
				"pos0": [0.90, 0.0, 0.0], "pos1": [0.90, 0.0, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.2, "light_range": 6.4,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
