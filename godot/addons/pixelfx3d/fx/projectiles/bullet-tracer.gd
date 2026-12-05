extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/bullet-tracer",
	"category": "projectiles",
	"theme": "incendiary_tracer",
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
			# White-hot burning slug core at leading tip
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 13,
				"pos0": [1.05, 0.0, 0.0], "pos1": [1.05, 0.0, 0.0],
				"scale0": [0.28, 0.09, 0.09], "scale1": [0.32, 0.10, 0.10],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.18,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Long blazing tracer core cooling from white-gold to ember red
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 31,
				"pos0": [-2.3, 0.0, 0.0], "pos1": [1.05, 0.0, 0.0],
				"scale0": [0.095, 1.0, 0.095], "scale1": [0.08, 1.0, 0.08],
				"c0": 3, "c1": 1, "hdr": 5.4, "style": S.BEAM_LASER,
				"speed": 10.0, "swirl": 1.2, "turbulence": 0.14,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Outer sputtering flame sheath along the rear half of the tracer
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 53,
				"pos0": [-2.9, 0.0, 0.0], "pos1": [0.2, 0.0, 0.0],
				"scale0": [0.18, 1.0, 0.18], "scale1": [0.14, 1.0, 0.14],
				"c0": 2, "c1": 0, "hdr": 3.0, "style": S.BEAM_FLAME,
				"speed": 9.0, "swirl": 2.4, "turbulence": 0.35,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			# Sputtering hot sparks shedding along the wake
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 73,
				"pos0": [0.95, 0.0, 0.0], "pos1": [-2.5, 0.0, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 4.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.16, "speed": 4.5,
				"gravity": -1.8, "drag": 1.2, "turbulence": 0.45,
				"stretch": 3.8, "life_min": 0.25, "life_max": 0.7,
			}),
			# Thin dark cordite smoke thread trailing behind
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 101,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-0.3, 0.0, 0.0], "pos1": [-3.0, 0.0, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.42, 0.42, 0.42],
				"color": "#3A3442", "c1": 0, "hdr": 0.35,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.12, "speed": 1.6, "gravity": 0.65, "drag": 1.5,
				"turbulence": 0.35, "life_min": 0.4, "life_max": 0.9,
			}),
			# Supersonic tip flash light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 137,
				"pos0": [0.85, 0.0, 0.0], "pos1": [0.85, 0.0, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.6, "light_range": 5.5,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
