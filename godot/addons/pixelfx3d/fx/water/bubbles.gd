extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/bubbles",
	"category": "water",
	"theme": "Liurnia Submerged Spring Bubbles",
	"duration": 4.0,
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
			# Submerged basalt pebble vent ring anchoring the spring floor
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 19,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.0, 0.0],
				"scale0": [0.28, 0.15, 0.28], "scale1": [0.28, 0.15, 0.28],
				"rot0": [0.2, 0.0, 0.1], "rot1": [0.2, 0.0, 0.1],
				"c0": 0, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 0.72, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_RING, "spread": 0.36, "speed": 0.0,
				"ease": S.EASE_LINEAR,
			}),
			# Soft moonlit underwater caustics shaft slanting from above
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.45, 3.35, 0.15],
				"scale0": [0.58, 1.0, 0.58], "scale1": [1.15, 1.0, 1.15],
				"c0": 1, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.12,
				"hdr": 1.7, "style": S.BEAM_PILLAR, "speed": 0.9,
				"swirl": 0.6, "turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
			# Delicate helical underwater current ribbon weaving up the column
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 37,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.48, 0.28, 0.48], "scale1": [0.85, 0.36, 0.85],
				"rot0": [0.16, 0.0, 0.12], "rot1": [-0.16, 6.283, -0.12],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 2.6, "stretch": 0.60, "turbulence": 0.34, "ease": S.EASE_LINEAR,
			}),
			# Primary stream of luminous wobbling rising bubbles swelling upward
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 47,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.95, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.24, 0.24, 0.24],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.18,
				"hdr": 3.4, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.46, "speed": 1.40,
				"gravity": 0.58, "drag": 0.40, "swirl": 1.2, "turbulence": 0.65,
				"stretch": 1.0, "life_min": 0.55, "life_max": 0.95,
			}),
			# Hero translucent spherical bubble rising & shimmering toward the surface
			S.shell({
				"t0": 0.0, "t1": 0.88, "seed_off": 61,
				"pos0": [0.04, 0.22, 0.0], "pos1": [0.10, 2.80, -0.05],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.38, 0.34, 0.38],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.20,
				"hdr": 3.2, "turbulence": 0.28, "ease": S.EASE_OUT_QUAD,
			}),
			# Specular bubble-pop star glints sparkling along the column
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 73,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 2.95, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.44,
				"hdr": 5.0, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.52, "speed": 1.0, "gravity": 0.55, "drag": 0.60,
				"stretch": 1.0, "life_min": 0.35, "life_max": 0.80,
			}),
			# Soft submerged spring silt mist drifting around the vent
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 89,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.95, 0.95, 0.95],
				"color": "#143044", "alpha_in": 0.18, "alpha_out": 0.54,
				"hdr": 0.46, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.55, "speed": 0.70, "gravity": 0.45, "drag": 0.90,
				"swirl": 0.85, "turbulence": 0.42, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.94,
			}),
			# Surface break ripple overhead & subtle floor vent shimmer
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 2.90, 0.0], "pos1": [0.0, 2.90, 0.0],
				"scale0": [0.38, 1.0, 0.38], "scale1": [2.05, 1.0, 2.05],
				"c0": 2, "c1": 3, "alpha_in": 0.10, "alpha_out": 0.45,
				"hdr": 2.8, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 119,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [1.25, 1.0, 1.25], "scale1": [1.55, 1.0, 1.55],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 1.9, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Cool aquamarine spring light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 137,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.0, "turbulence": 0.20, "light_range": 6.8,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
