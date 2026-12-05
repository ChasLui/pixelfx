extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/fish-school",
	"category": "critters",
	"theme": "glintstone-spirit-shoal",
	"duration": 4.8,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			# Tight 3D orbital school of streamlined spectral Glintstone fish
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 11,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.24, 0.0],
				"scale0": [0.36, 0.12, 0.14], "scale1": [0.34, 0.12, 0.14],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.283, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.3, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.65, "speed": 2.9, "swirl": 2.6, "turbulence": 0.55,
				"ease": S.EASE_LINEAR,
			}),
			# Flowing luminous aquatic slipstream ribbons weaving through the shoal
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 29,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.16, 0.0],
				"scale0": [1.8, 0.32, 1.8], "scale1": [1.88, 0.36, 1.88],
				"rot0": [0.10, 0.0, 0.08], "rot1": [0.10, 6.283, 0.08],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.7, "stretch": 0.65, "turbulence": 0.45, "ease": S.EASE_LINEAR,
			}),
			# Rising iridescent spectral bubbles drifting up from the swimming shoal
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 43,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 3.5, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 1.75, "speed": 1.2, "gravity": 1.45, "drag": 0.65,
				"swirl": 1.4, "turbulence": 0.6, "life_min": 0.42, "life_max": 0.92,
			}),
			# Shimmering scale & fin glint streaks darting along the vortex
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 61,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.16, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.68, "speed": 2.8, "gravity": 0.0, "drag": 0.5,
				"swirl": 2.8, "stretch": 2.5, "life_min": 0.35, "life_max": 0.8,
			}),
			# Concentric caustic water ripples shimmering on the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.6, 1.0, 2.6], "scale1": [3.25, 1.0, 3.25],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "style": S.DECAL_RIPPLE, "ease": S.EASE_PULSE,
			}),
			# Ethereal underwater Glintstone light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 1.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.1, "light_range": 7.8, "turbulence": 0.16,
				"ease": S.EASE_PULSE,
			}),
		],
	}
