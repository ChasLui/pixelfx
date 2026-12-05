extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/fireflies",
	"category": "weather",
	"theme": "limgrave-gold-fireflies",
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
			# Primary wandering warm golden glowing firefly swarm
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 56, "seed_off": 11,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.22, 0.22, 0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.18, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 7.8, "speed": 1.15, "gravity": 0.12, "drag": 0.72,
				"swirl": 0.85, "turbulence": 1.5, "life_min": 0.42, "life_max": 0.94,
			}),
			# Peak lantern cross-flare twinkles pulsing asynchronously
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 29,
				"pos0": [0.0, 1.9, 0.0], "pos1": [0.0, 2.3, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.48,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 6.8, "speed": 0.8, "gravity": 0.08, "drag": 0.9,
				"swirl": 0.65, "turbulence": 1.35, "life_min": 0.3, "life_max": 0.78,
			}),
			# Close-in fireflies weaving lazy orbital loops at waist height
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 43,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 1, "alpha_in": 0.16, "alpha_out": 0.45,
				"hdr": 4.4, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_ORBIT,
				"spread": 3.5, "speed": 1.3, "gravity": 0.15, "drag": 0.65,
				"swirl": 1.85, "turbulence": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			# Subtle low evening dew mist clinging near the grass
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 61,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 0.55, 0.0],
				"scale0": [1.35, 1.35, 1.35], "scale1": [1.75, 1.75, 1.75],
				"c0": 0, "c1": 0, "alpha_in": 0.25, "alpha_out": 0.55,
				"hdr": 0.20, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 7.5, "speed": 0.45, "gravity": 0.02, "drag": 0.3,
				"swirl": 0.3, "turbulence": 0.4, "life_min": 0.55, "life_max": 0.98,
			}),
			# Soft warm dappled meadow glow pool
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [5.8, 1.0, 5.8], "scale1": [6.4, 1.0, 6.4],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.45, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Warm breathing firefly meadow light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.7, "light_range": 13.0, "turbulence": 0.22,
				"ease": S.EASE_PULSE,
			}),
		],
	}
