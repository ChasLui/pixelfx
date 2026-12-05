extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/rain",
	"category": "weather",
	"theme": "liurnia-downpour",
	"duration": 8.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Fast slanting foreground rain streaks slicing downward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 84, "seed_off": 11,
				"pos0": [0.9, 8.6, 0.0], "pos1": [-0.9, 0.0, 0.0],
				"scale0": [0.06, 0.06, 0.06], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.25,
				"hdr": 3.0, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 9.8, "speed": 11.5, "gravity": -9.5, "drag": 0.08,
				"swirl": 0.15, "turbulence": 0.22, "stretch": 4.4,
				"life_min": 0.12, "life_max": 0.24,
			}),
			# Mid-distance finer rainfall curtain adding 3D depth
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 62, "seed_off": 29,
				"pos0": [0.6, 9.6, -1.2], "pos1": [-0.6, 0.2, -1.2],
				"scale0": [0.05, 0.05, 0.05], "scale1": [0.03, 0.03, 0.03],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.3,
				"hdr": 2.0, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 11.8, "speed": 9.8, "gravity": -8.5, "drag": 0.1,
				"turbulence": 0.18, "stretch": 3.6,
				"life_min": 0.14, "life_max": 0.28,
			}),
			# Ground raindrop impact splash droplets rebounding off stone
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 40, "seed_off": 43,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 0.65, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 3.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_RING,
				"spread": 6.8, "speed": 2.3, "gravity": -7.5, "drag": 0.6,
				"life_min": 0.05, "life_max": 0.08,
			}),
			# Expanding splash ripples across wet arena flagstones
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 61,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [1.75, 1.0, 1.75],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.52,
				"hdr": 2.4, "style": S.DECAL_RIPPLE, "spread": 5.8,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Subtle soft low-alpha grey-blue ground mist hugging the wet stone surface
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 79,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [1.4, 1.4, 1.4], "scale1": [1.85, 1.85, 1.85],
				"color": "#4A5D70", "alpha_in": 0.28, "alpha_out": 0.58,
				"hdr": 0.16, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 8.8, "speed": 1.05, "gravity": 0.05, "drag": 0.35,
				"swirl": 0.35, "turbulence": 0.4, "life_min": 0.45, "life_max": 0.85,
			}),
			# Cool rainy twilight skylight
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 5.2, 0.0], "pos1": [0.0, 5.2, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.9, "light_range": 18.0, "turbulence": 0.12,
				"ease": S.EASE_PULSE,
			}),
		],
	}
