extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/snow",
	"category": "weather",
	"theme": "mountaintops-snowfall",
	"duration": 12.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Soft drifting crystalline snowflakes floating across the arena
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 66, "seed_off": 11,
				"pos0": [0.0, 8.2, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.12, 0.12, 0.12],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 3.0, "style": S.PARTICLE_FROST, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 10.5, "speed": 1.1, "gravity": -0.65, "drag": 1.6,
				"swirl": 0.78, "turbulence": 0.95, "life_min": 0.32, "life_max": 0.58,
			}),
			# Fine distant powder snow drifting slowly for deep parallax
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 50, "seed_off": 29,
				"pos0": [0.0, 9.0, 0.0], "pos1": [0.0, 0.2, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.4,
				"hdr": 2.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 11.8, "speed": 0.85, "gravity": -0.45, "drag": 1.8,
				"swirl": 0.55, "turbulence": 0.85, "life_min": 0.35, "life_max": 0.62,
			}),
			# Low cold winter vapour curling softly over the stone floor
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 43,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.75, 0.0],
				"scale0": [1.7, 1.7, 1.7], "scale1": [2.2, 2.2, 2.2],
				"c0": 2, "c1": 1, "alpha_in": 0.18, "alpha_out": 0.48,
				"hdr": 0.32, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 9.2, "speed": 0.75, "gravity": 0.02, "drag": 0.3,
				"swirl": 0.35, "turbulence": 0.45, "life_min": 0.52, "life_max": 0.92,
			}),
			# Sparkling ice-diamond crystals glinting in cold moonlight
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 61,
				"pos0": [0.0, 5.2, 0.0], "pos1": [0.0, 0.4, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.0, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 8.8, "speed": 0.5, "gravity": -0.35, "drag": 1.4,
				"swirl": 0.5, "turbulence": 0.72, "life_min": 0.30, "life_max": 0.55,
			}),
			# Delicate frosted ground rime pattern
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [6.5, 1.0, 6.5], "scale1": [7.2, 1.0, 7.2],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.4, "style": S.DECAL_FROST, "ease": S.EASE_PULSE,
			}),
			# Quiet pale winter moonlight
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 5.6, 0.0], "pos1": [0.0, 5.6, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.1, "light_range": 18.0, "turbulence": 0.1,
				"ease": S.EASE_PULSE,
			}),
		],
	}
