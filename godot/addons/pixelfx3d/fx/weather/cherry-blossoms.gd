extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/cherry-blossoms",
	"category": "weather",
	"theme": "altus-pale-rose-petals",
	"duration": 10.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#4A1C2B", "#D97B9A", "#FFC8DB", "#FFF7FA"],
		"layers": [
			# Primary sunlit curled pale-rose petals fluttering across the arena
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 64, "seed_off": 11,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 7.6, 0.0], "pos1": [0.0, 0.1, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.16, 0.16, 0.16],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 2.4, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 9.5, "speed": 1.4, "gravity": -0.68, "drag": 1.45,
				"swirl": 1.5, "turbulence": 1.25, "life_min": 0.34, "life_max": 0.64,
			}),
			# Larger soft translucent blossom petals drifting closer to earth
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 6.4, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.32, 0.22, 0.32], "scale1": [0.24, 0.16, 0.24],
				"c0": 1, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.42,
				"hdr": 0.95, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 7.5, "speed": 1.2, "gravity": -0.58, "drag": 1.6,
				"swirl": 1.85, "turbulence": 1.35, "life_min": 0.32, "life_max": 0.60,
			}),
			# Warm spring pollen glints catching sunlight in the breeze
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 30, "seed_off": 43,
				"pos0": [0.0, 5.2, 0.0], "pos1": [0.0, 0.5, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 3.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 8.5, "speed": 0.65, "gravity": -0.25, "drag": 1.2,
				"swirl": 1.0, "turbulence": 0.9, "life_min": 0.32, "life_max": 0.62,
			}),
			# Soft fragrant breeze ribbons threading through the falling petals
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 61,
				"pos0": [0.0, 2.8, 0.0], "pos1": [0.0, 3.1, 0.0],
				"scale0": [5.8, 0.65, 5.8], "scale1": [6.4, 0.75, 6.4],
				"rot0": [0.10, 0.0, 0.16], "rot1": [0.10, 6.283, 0.16],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 1.6, "stretch": 0.65, "turbulence": 0.55, "ease": S.EASE_LINEAR,
			}),
			# Soft rose-tinted sunlight pool on the stone flags
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [6.2, 1.0, 6.2], "scale1": [6.8, 1.0, 6.8],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.4, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Warm blooming twilight-rose light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 5.2, 0.0], "pos1": [0.0, 5.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.3, "light_range": 17.0, "turbulence": 0.12,
				"ease": S.EASE_PULSE,
			}),
		],
	}
