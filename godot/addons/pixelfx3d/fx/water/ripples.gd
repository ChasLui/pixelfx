extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/ripples",
	"category": "water",
	"theme": "Tranquil Moonlit Pond Ripples",
	"duration": 2.0,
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
			# Calm dark-teal liquid mirror glow
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [2.35, 1.0, 2.35], "scale1": [2.80, 1.0, 2.80],
				"c0": 1, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.12,
				"hdr": 1.8, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Three harmonic expanding concentric water ripple waves
			S.decal({
				"t0": 0.0, "t1": 0.90, "seed_off": 23,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [0.30, 1.0, 0.30], "scale1": [3.75, 1.0, 3.75],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 3.4, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.24, "t1": 0.98, "seed_off": 37,
				"pos0": [0.0, 0.034, 0.0], "pos1": [0.0, 0.034, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [3.10, 1.0, 3.10],
				"c0": 2, "c1": 1, "alpha_in": 0.10, "alpha_out": 0.52,
				"hdr": 2.8, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.52, "t1": 1.0, "seed_off": 47,
				"pos0": [0.0, 0.038, 0.0], "pos1": [0.0, 0.038, 0.0],
				"scale0": [0.18, 1.0, 0.18], "scale1": [2.25, 1.0, 2.25],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.52,
				"hdr": 2.5, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Gentle center dimple bead rebound & delicate moonlit crest ribbon
			S.shell({
				"t0": 0.0, "t1": 0.30, "seed_off": 59,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.22, 0.0],
				"scale0": [0.09, 0.07, 0.09], "scale1": [0.16, 0.26, 0.16],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.54,
				"hdr": 3.8, "turbulence": 0.10, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.04, "t1": 0.78, "seed_off": 67,
				"pos0": [0.0, 0.07, 0.0], "pos1": [0.0, 0.07, 0.0],
				"scale0": [0.42, 0.10, 0.42], "scale1": [2.45, 0.08, 2.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 3.0, "stretch": 0.60, "ease": S.EASE_OUT_QUAD,
			}),
			# Delicate crest glints sparkling along the spreading rings
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 83,
				"pos0": [0.0, 0.06, 0.0], "pos1": [0.0, 0.10, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "alpha_in": 0.16, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_RING, "spread": 1.2, "speed": 0.9,
				"gravity": 0.0, "drag": 1.4, "stretch": 1.0,
				"life_min": 0.25, "life_max": 0.62,
			}),
			# Floating nocturnal dew motes rising gently off the mirror pond
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 97,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 0.65, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.48,
				"hdr": 3.4, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_RING, "spread": 1.15, "speed": 0.6,
				"gravity": 0.35, "drag": 0.9, "stretch": 1.0,
				"life_min": 0.40, "life_max": 0.85,
			}),
			# Soft moonlit pond mist skimming low over the water
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 113,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 0.38, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.25, 1.25, 1.25],
				"color": "#183244", "alpha_in": 0.22, "alpha_out": 0.52,
				"hdr": 0.48, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 1.35, "speed": 0.5,
				"gravity": 0.15, "drag": 1.2, "stretch": 1.0,
				"life_min": 0.50, "life_max": 0.95,
			}),
			# Soft lunar reflection light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.0, 0.38, 0.0], "pos1": [0.0, 0.38, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.10, "alpha_out": 0.10,
				"hdr": 2.6, "turbulence": 0.10, "light_range": 6.2,
				"ease": S.EASE_PULSE,
			}),
		],
	}
