extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/blizzard",
	"category": "weather",
	"theme": "consecrated-snowfield-blizzard",
	"duration": 8.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.06,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Driving wind-lashed frost streaks slicing across the arena
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 72, "seed_off": 11,
				"pos0": [1.5, 7.2, 0.0], "pos1": [-2.5, 0.1, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 3.4, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 10.0, "speed": 8.2, "gravity": -3.2, "drag": 0.25,
				"swirl": 2.2, "turbulence": 1.15, "stretch": 3.4,
				"life_min": 0.18, "life_max": 0.36,
			}),
			# Swirling crystalline ice flakes whipping through mid-air
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 54, "seed_off": 29,
				"pos0": [0.8, 6.6, 0.0], "pos1": [-1.2, 0.1, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.4,
				"hdr": 3.8, "style": S.PARTICLE_FROST, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 9.0, "speed": 4.8, "gravity": -2.0, "drag": 0.50,
				"swirl": 2.8, "turbulence": 1.0, "life_min": 0.24, "life_max": 0.45,
			}),
			# Low howling whiteout snow-mist drifting across the floor
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 43,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [1.8, 1.8, 1.8], "scale1": [2.4, 2.4, 2.4],
				"c0": 2, "c1": 1, "alpha_in": 0.18, "alpha_out": 0.5,
				"hdr": 0.35, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 9.0, "speed": 4.2, "gravity": 0.05, "drag": 0.3,
				"swirl": 1.9, "turbulence": 0.75, "life_min": 0.45, "life_max": 0.88,
			}),
			# Sweeping gale wind-gust ribbons circling the snowfield
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 61,
				"pos0": [0.0, 2.2, 0.0], "pos1": [0.0, 2.5, 0.0],
				"scale0": [6.8, 0.95, 6.8], "scale1": [7.4, 1.05, 7.4],
				"rot0": [0.14, 0.0, 0.24], "rot1": [0.14, 6.283, 0.24],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 2.4, "stretch": 0.7, "turbulence": 0.85, "ease": S.EASE_LINEAR,
			}),
			# Creeping crystalline rime frost spreading across the arena floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [6.8, 1.0, 6.8], "scale1": [7.8, 1.0, 7.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.5, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.8, "style": S.DECAL_FROST, "ease": S.EASE_PULSE,
			}),
			# Glacial ambient blizzard skylight
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 4.8, 0.0], "pos1": [0.0, 4.8, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "light_range": 18.0, "turbulence": 0.22,
				"ease": S.EASE_PULSE,
			}),
		],
	}
