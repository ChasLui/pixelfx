extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/splash",
	"category": "water",
	"theme": "Moonlit Lake Plunge Splash",
	"duration": 2.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.55,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Phase 1: dark stone dropping swiftly into the still lake
			S.solid({
				"t0": 0.0, "t1": 0.16, "count": 1, "seed_off": 11,
				"pos0": [0.0, 2.8, 0.0], "pos1": [0.0, 0.0, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.22, 0.22, 0.22],
				"rot0": [0.0, 0.0, 0.0], "rot1": [2.2, 1.4, 1.8],
				"c0": 0, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 0.7, "style": S.SOLID_ROCK, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: crisp white water-impact crown flash
			S.shell({
				"t0": 0.14, "t1": 0.32,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.28, 0.22, 0.28], "scale1": [1.45, 0.95, 1.45],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.65,
				"hdr": 4.4, "turbulence": 0.42, "ease": S.EASE_OUT_CUBIC,
			}),
			# Tearing crown of arcing water droplets blasting outward & falling back
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.15, "t1": 0.78, "count": 36, "seed_off": 47,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.38,
				"hdr": 3.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.62, "speed": 5.4,
				"gravity": -12.5, "drag": 0.65, "stretch": 2.6,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Phase 3: tall central rebound water column snapping skyward
			S.beam({
				"t0": 0.22, "t1": 0.64,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.2, 1.0, 0.2], "scale1": [0.09, 1.0, 0.09],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 3.6, "style": S.BEAM_WATER, "speed": 5.5,
				"ease": S.EASE_PULSE,
			}),
			# Fine translucent sea-mist spray drifting outward
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.16, "t1": 0.9, "count": 22, "seed_off": 83,
				"pos0": [0.0, 0.3, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [1.25, 1.25, 1.25],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 0.72, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 0.55, "speed": 2.4,
				"gravity": -0.5, "drag": 1.8, "turbulence": 0.4,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Expanding primary & trailing concentric water ripples
			S.decal({
				"t0": 0.15, "t1": 0.98,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [4.4, 1.0, 4.4],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 3.0, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.34, "t1": 1.0,
				"pos0": [0.0, 0.035, 0.0], "pos1": [0.0, 0.035, 0.0],
				"scale0": [0.3, 1.0, 0.3], "scale1": [3.2, 1.0, 3.2],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 2.5, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Impact splash flash light
			S.light({
				"t0": 0.14, "t1": 0.6,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 0.55, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.65,
				"hdr": 4.2, "turbulence": 0.15, "light_range": 7.5,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
