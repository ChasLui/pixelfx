extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/storm",
	"category": "weather",
	"theme": "farum-azula-tempest",
	"duration": 10.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": 1.6,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0E1324", "#2E4C85", "#94CCFF", "#FFFFFF"],
		"layers": [
			# Driving diagonal storm downpour slicing across the arena
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 112, "seed_off": 11,
				"pos0": [1.5, 8.8, 0.0], "pos1": [-1.8, 0.0, 0.0],
				"scale0": [0.065, 0.065, 0.065], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.25,
				"hdr": 3.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 10.5, "speed": 13.0, "gravity": -10.5, "drag": 0.08,
				"swirl": 0.9, "turbulence": 0.4, "stretch": 4.6,
				"life_min": 0.10, "life_max": 0.20,
			}),
			# Heavy dark churning storm clouds looming overhead
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 8.8, 0.0], "pos1": [0.0, 8.8, 0.0],
				"scale0": [2.9, 2.9, 2.9], "scale1": [3.5, 3.5, 3.5],
				"c0": 0, "c1": 1, "alpha_in": 0.22, "alpha_out": 0.50,
				"hdr": 0.35, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 11.8, "speed": 2.4, "gravity": 0.0, "drag": 0.15,
				"swirl": 0.8, "turbulence": 0.65, "life_min": 0.5, "life_max": 0.95,
			}),
			# First distant jagged sky-to-earth lightning strike
			S.bolts({
				"t0": 0.14, "t1": 0.29, "count": 12, "seed_off": 43,
				"pos0": [3.2, 9.4, -3.2], "pos1": [2.4, 0.0, -2.4],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.05, 1.0, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.5,
				"hdr": 6.6, "style": S.BEAM_LIGHTNING, "spread": 1.15,
				"speed": 24.0, "turbulence": 0.9, "ease": S.EASE_PULSE,
			}),
			# Second jagged lightning bolt flashing on the far left horizon
			S.bolts({
				"t0": 0.58, "t1": 0.74, "count": 11, "seed_off": 61,
				"pos0": [-3.8, 9.4, -2.8], "pos1": [-2.8, 0.0, -2.0],
				"scale0": [0.14, 1.0, 0.14], "scale1": [0.04, 1.0, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.5,
				"hdr": 6.2, "style": S.BEAM_LIGHTNING, "spread": 1.0,
				"speed": 22.0, "turbulence": 0.85, "ease": S.EASE_PULSE,
			}),
			# Expanding raindrop splash ripples across the flooded floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [1.95, 1.0, 1.95],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 2.5, "style": S.DECAL_RIPPLE, "spread": 6.2,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Storm ground splash spray rebounding from torrential rain
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 97,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 2.9, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_RING,
				"spread": 6.8, "speed": 2.4, "gravity": -7.5, "drag": 0.55,
				"life_min": 0.05, "life_max": 0.07,
			}),
			# Overcast moody storm skylight
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 6.2, 0.0], "pos1": [0.0, 6.2, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.0, "light_range": 19.0, "turbulence": 0.16,
				"ease": S.EASE_PULSE,
			}),
			# Blinding lightning thunderbolt strobe illuminating the arena
			S.light({
				"t0": 0.14, "t1": 0.31, "seed_off": 131,
				"pos0": [2.8, 5.2, -2.8], "pos1": [2.8, 5.2, -2.8],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 7.5, "light_range": 24.0, "turbulence": 0.45,
				"ease": S.EASE_PULSE,
			}),
		],
	}
