extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/splash",
	"category": "water",
	"theme": "Moonlit Lake Plunge Splash",
	"duration": 2.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.48,
	"shake": 0.22,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Phase 1: dark basalt stone plunging swiftly into the still lake
			S.solid({
				"t0": 0.0, "t1": 0.16, "count": 1, "seed_off": 11,
				"pos0": [0.0, 2.85, 0.0], "pos1": [0.0, 0.0, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.22, 0.22, 0.22],
				"rot0": [0.0, 0.0, 0.0], "rot1": [2.2, 1.4, 1.8],
				"c0": 0, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 0.78, "style": S.SOLID_ROCK, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: crisp moonlit impact cross-flare, foaming crown shell & splash collar
			S.burst({
				"t0": 0.14, "t1": 0.30, "count": 4, "seed_off": 19,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [1.55, 0.62, 1.0], "scale1": [0.16, 0.10, 0.16],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.52,
				"hdr": 6.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.18, "speed": 0.5, "stretch": 1.0, "ease": S.EASE_POP,
				"life_min": 0.55, "life_max": 1.0,
			}),
			S.shell({
				"t0": 0.14, "t1": 0.34, "seed_off": 29,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 0.48, 0.0],
				"scale0": [0.30, 0.24, 0.30], "scale1": [1.58, 1.05, 1.58],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.62,
				"hdr": 4.8, "turbulence": 0.44, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.15, "t1": 0.44, "count": 2, "seed_off": 37,
				"pos0": [0.0, 0.20, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [0.58, 0.34, 0.58], "scale1": [2.05, 0.52, 2.05],
				"rot0": [0.14, 0.0, 0.10], "rot1": [0.22, 2.4, -0.10],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.54,
				"hdr": 3.8, "stretch": 0.62, "turbulence": 0.36, "ease": S.EASE_OUT_CUBIC,
			}),
			# Tearing crown of arcing water spray streaks & sparkling droplets
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.14, "t1": 0.80, "count": 38, "seed_off": 47,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.38,
				"hdr": 4.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.64, "speed": 5.8,
				"gravity": -12.5, "drag": 0.65, "stretch": 2.8,
				"life_min": 0.50, "life_max": 0.95,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.16, "t1": 0.84, "count": 24, "seed_off": 61,
				"pos0": [0.0, 0.16, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.42,
				"hdr": 3.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CONE, "spread": 0.68, "speed": 4.6,
				"gravity": -11.5, "drag": 0.72, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Phase 3: tall central rebound water column snapping skyward
			S.beam({
				"t0": 0.20, "t1": 0.66, "seed_off": 73,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 2.55, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.095, 1.0, 0.095],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.50,
				"hdr": 4.0, "style": S.BEAM_WATER, "speed": 5.8,
				"ease": S.EASE_PULSE,
			}),
			# Fine translucent sea-mist spray billowing outward
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.15, "t1": 0.94, "count": 24, "seed_off": 89,
				"pos0": [0.0, 0.30, 0.0], "pos1": [0.0, 0.92, 0.0],
				"scale0": [0.44, 0.44, 0.44], "scale1": [1.35, 1.35, 1.35],
				"color": "#5C8EA8", "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 0.68, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 0.60, "speed": 2.6,
				"gravity": -0.45, "drag": 1.8, "turbulence": 0.42, "stretch": 1.0,
				"life_min": 0.50, "life_max": 1.0,
			}),
			# Expanding primary & trailing concentric water ripples
			S.decal({
				"t0": 0.14, "t1": 0.98, "seed_off": 103,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [0.48, 1.0, 0.48], "scale1": [4.65, 1.0, 4.65],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 3.4, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.32, "t1": 1.0, "seed_off": 119,
				"pos0": [0.0, 0.035, 0.0], "pos1": [0.0, 0.035, 0.0],
				"scale0": [0.32, 1.0, 0.32], "scale1": [3.40, 1.0, 3.40],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.50,
				"hdr": 2.8, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Impact splash flash light
			S.light({
				"t0": 0.14, "t1": 0.66, "seed_off": 137,
				"pos0": [0.0, 0.58, 0.0], "pos1": [0.0, 0.58, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.62,
				"hdr": 4.8, "turbulence": 0.15, "light_range": 8.2,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
