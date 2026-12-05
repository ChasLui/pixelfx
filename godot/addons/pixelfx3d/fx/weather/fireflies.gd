extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/fireflies",
	"category": "weather",
	"theme": "Nocturnal Erdtree Meadow Fireflies",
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
		"palette": ["#1E2E10", "#7DA832", "#FFE666", "#FFFFEC"],
		"layers": [
			# Primary wandering swarm of warm golden Erdtree fireflies
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 42, "seed_off": 11,
				"pos0": [0.0, 1.8, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.035, 0.035, 0.035],
				"c0": 2, "c1": 3, "hdr": 5.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 9.2, "speed": 0.65,
				"gravity": 0.16, "drag": 1.1, "swirl": 1.2, "turbulence": 1.15,
				"stretch": 1.0, "alpha_in": 0.18, "alpha_out": 0.38,
				"life_min": 0.35, "life_max": 0.72,
			}),
			# Bright blinking hero firefly star-flares pulsing through the twilight
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 29,
				"pos0": [0.0, 1.4, 0.0], "pos1": [0.0, 2.6, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 7.8, "speed": 0.52,
				"gravity": 0.12, "drag": 1.2, "swirl": 0.95, "turbulence": 1.05,
				"stretch": 1.0, "alpha_in": 0.22, "alpha_out": 0.42,
				"life_min": 0.28, "life_max": 0.62,
			}),
			# Distant chartreuse meadow fireflies drifting low over the stone
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 47,
				"pos0": [0.0, 0.9, 0.0], "pos1": [0.0, 1.5, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.03, 0.03, 0.03],
				"c0": 1, "c1": 2, "hdr": 4.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 10.5, "speed": 0.48,
				"gravity": 0.08, "drag": 1.2, "swirl": -0.85, "turbulence": 0.95,
				"stretch": 1.0, "alpha_in": 0.20, "alpha_out": 0.40,
				"life_min": 0.4, "life_max": 0.8,
			}),
			# Soft nocturnal evening dew mist drifting gently near ankle height
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 71,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 0.75, 0.0],
				"scale0": [1.15, 1.15, 1.15], "scale1": [2.2, 2.2, 2.2],
				"color": "#26381D", "alpha_in": 0.22, "alpha_out": 0.45,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 8.5, "speed": 0.35, "gravity": 0.04, "drag": 1.0,
				"turbulence": 0.38, "stretch": 1.0,
				"life_min": 0.5, "life_max": 0.92,
			}),
			# Gentle golden-green nocturnal meadow glow cast across the floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 103,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [6.4, 1.0, 6.4], "scale1": [7.2, 1.0, 7.2],
				"c0": 1, "c1": 2, "hdr": 1.4, "style": S.DECAL_GLOW,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_PULSE,
			}),
			# Warm nocturnal Erdtree firefly ambience light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 2.2, 0.0], "pos1": [0.0, 2.2, 0.0],
				"c0": 2, "c1": 3, "hdr": 2.6, "light_range": 17.0,
				"turbulence": 0.24, "ease": S.EASE_PULSE,
				"alpha_in": 0.05, "alpha_out": 0.05,
			}),
		],
	}
