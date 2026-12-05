extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/drip",
	"category": "water",
	"theme": "Ainsel Cavern Stalactite Drip",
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
				"t0": 0.0, "t1": 0.26, "seed_off": 11,
				"pos0": [0.0, 2.70, 0.0], "pos1": [0.0, 2.55, 0.0],
				"scale0": [0.06, 0.07, 0.06], "scale1": [0.15, 0.22, 0.15],
				"c0": 3, "c1": 2, "alpha_in": 0.22, "alpha_out": 0.05,
				"hdr": 3.8, "turbulence": 0.08, "ease": S.EASE_IN_QUAD,
			}),
			S.burst({
				"t0": 0.08, "t1": 0.28, "count": 2, "seed_off": 17,
				"pos0": [0.0, 2.62, 0.0], "pos1": [0.0, 2.54, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.04, "speed": 0.1, "stretch": 1.0,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# Phase 2: pinched crystal drop plunging downward stretched by gravity
			S.solid({
				"t0": 0.24, "t1": 0.44, "count": 1, "seed_off": 23,
				"pos0": [0.0, 2.54, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.08, 0.24, 0.08], "scale1": [0.065, 0.38, 0.065],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.6, "style": S.SOLID_CRYSTAL, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 3: delicate vertical rebound jet & specular impact cross-glint
			S.beam({
				"t0": 0.42, "t1": 0.64, "seed_off": 37,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.68, 0.0],
				"scale0": [0.07, 1.0, 0.07], "scale1": [0.032, 1.0, 0.032],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 4.2, "style": S.BEAM_WATER, "speed": 4.4,
				"ease": S.EASE_PULSE,
			}),
			S.burst({
				"t0": 0.42, "t1": 0.66, "count": 3, "seed_off": 43,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 0.14, 0.0],
				"scale0": [0.58, 0.28, 1.0], "scale1": [0.06, 0.04, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.50,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.06, "speed": 0.3, "stretch": 1.0, "ease": S.EASE_POP,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# Crown droplets & fine spray needles hopping outward around the plink
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.42, "t1": 0.80, "count": 14, "seed_off": 53,
				"pos0": [0.0, 0.06, 0.0], "pos1": [0.0, 0.50, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CONE, "spread": 0.56, "speed": 2.6,
				"gravity": -9.5, "drag": 0.8, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.90,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.42, "t1": 0.72, "count": 10, "seed_off": 67,
				"pos0": [0.0, 0.06, 0.0], "pos1": [0.0, 0.42, 0.0],
				"scale0": [0.065, 0.065, 0.065], "scale1": [0.018, 0.018, 0.018],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.52, "speed": 3.4,
				"gravity": -10.5, "drag": 0.85, "stretch": 2.3,
				"life_min": 0.40, "life_max": 0.80,
			}),
			# Twin concentric cavern puddle ripples spreading across the dark stone
			S.decal({
				"t0": 0.42, "t1": 0.98, "seed_off": 83,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [2.45, 1.0, 2.45],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 3.2, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.56, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 0.034, 0.0], "pos1": [0.0, 0.034, 0.0],
				"scale0": [0.18, 1.0, 0.18], "scale1": [1.85, 1.0, 1.85],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.52,
				"hdr": 2.5, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Soft moonlit puddle shimmer pulse on plink
			S.light({
				"t0": 0.40, "t1": 0.90, "seed_off": 113,
				"pos0": [0.0, 0.34, 0.0], "pos1": [0.0, 0.34, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.62,
				"hdr": 3.2, "turbulence": 0.10, "light_range": 5.2,
				"ease": S.EASE_OUT_QUAD,
			}),
		],
	}
