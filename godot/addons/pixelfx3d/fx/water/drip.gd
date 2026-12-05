extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/drip",
	"category": "water",
	"theme": "Cavern Stalactite Water Drip",
	"duration": 1.6,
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
			# Phase 1: water bead swelling and catching moonlit glint at stalactite tip
			S.shell({
				"t0": 0.0, "t1": 0.25,
				"pos0": [0.0, 2.65, 0.0], "pos1": [0.0, 2.52, 0.0],
				"scale0": [0.05, 0.06, 0.05], "scale1": [0.13, 0.2, 0.13],
				"c0": 3, "c1": 2, "alpha_in": 0.25, "alpha_out": 0.05,
				"hdr": 3.4, "turbulence": 0.08, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: pinched drop plunging downward stretched by gravity
			S.solid({
				"t0": 0.24, "t1": 0.43, "count": 1, "seed_off": 23,
				"pos0": [0.0, 2.5, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.07, 0.22, 0.07], "scale1": [0.06, 0.34, 0.06],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.2, "style": S.SOLID_CRYSTAL, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 3: delicate vertical rebound water jet shooting up on plink
			S.beam({
				"t0": 0.42, "t1": 0.62,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.58, 0.0],
				"scale0": [0.06, 1.0, 0.06], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 3.8, "style": S.BEAM_WATER, "speed": 4.0,
				"ease": S.EASE_PULSE,
			}),
			# Tiny crown droplets hopping outward around the impact
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.42, "t1": 0.78, "count": 12, "seed_off": 53,
				"pos0": [0.0, 0.06, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.07, 0.07, 0.07], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 3.6, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CONE, "spread": 0.55, "speed": 2.4,
				"gravity": -9.5, "drag": 0.8, "life_min": 0.45, "life_max": 0.9,
			}),
			# Expanding concentric puddle ripples spreading across the dark floor
			S.decal({
				"t0": 0.42, "t1": 0.98,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [2.2, 1.0, 2.2],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 2.8, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Soft moonlit puddle shimmer pulse on plink
			S.light({
				"t0": 0.4, "t1": 0.88,
				"pos0": [0.0, 0.3, 0.0], "pos1": [0.0, 0.3, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.65,
				"hdr": 2.6, "turbulence": 0.08, "light_range": 4.5,
				"ease": S.EASE_OUT_QUAD,
			}),
		],
	}
