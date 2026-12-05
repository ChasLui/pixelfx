extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/rain-splash",
	"category": "water",
	"theme": "Moonlit Puddle Heavy Rain",
	"duration": 2.4,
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
			# Shimmering moonlit puddle reflection pool
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [3.4, 1.0, 3.4], "scale1": [3.6, 1.0, 3.6],
				"c0": 1, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 1.4, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Fast slanting silver rain streaks pelting the puddle
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 29,
				"pos0": [0.0, 3.2, 0.0], "pos1": [-0.35, 0.0, 0.0],
				"scale0": [0.06, 0.06, 0.06], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.15,
				"hdr": 3.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 2.6, "speed": 9.5,
				"gravity": -12.0, "drag": 0.05, "stretch": 4.2,
				"life_min": 0.25, "life_max": 0.55,
			}),
			# Primary interfering puddle ripples at center-left
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [-0.45, 0.03, 0.25], "pos1": [-0.45, 0.03, 0.25],
				"scale0": [0.22, 1.0, 0.22], "scale1": [2.2, 1.0, 2.2],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 2.6, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Staggered secondary overlapping ripple ring at right
			S.decal({
				"t0": 0.35, "t1": 1.0,
				"pos0": [0.55, 0.035, -0.35], "pos1": [0.55, 0.035, -0.35],
				"scale0": [0.18, 1.0, 0.18], "scale1": [1.95, 1.0, 1.95],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 2.8, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Hopping micro-crown droplets kicking off the wet stone
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 83,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 0.55, 0.0],
				"scale0": [0.07, 0.07, 0.07], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.42,
				"hdr": 3.4, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.5, "speed": 2.2,
				"gravity": -10.5, "drag": 0.6, "life_min": 0.2, "life_max": 0.5,
			}),
			# Low damp rain mist skimming across the puddle
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 117,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.25, 1.25, 1.25],
				"c0": 2, "c1": 1, "alpha_in": 0.25, "alpha_out": 0.48,
				"hdr": 0.52, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 1.2, "speed": 0.65,
				"gravity": 0.15, "drag": 1.2, "turbulence": 0.35,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Subtle moonlit lamp reflection light
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.0, 0.6, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.2, "turbulence": 0.22, "light_range": 6.0,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
