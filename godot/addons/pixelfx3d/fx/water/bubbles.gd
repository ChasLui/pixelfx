extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/bubbles",
	"category": "water",
	"theme": "Liurnia Submerged Vent Bubbles",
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
			# Submerged basalt pebble vent ring at the floor
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 19,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.0, 0.0],
				"scale0": [0.26, 0.14, 0.26], "scale1": [0.26, 0.14, 0.26],
				"rot0": [0.2, 0.0, 0.1], "rot1": [0.2, 0.0, 0.1],
				"c0": 0, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 0.65, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_RING, "spread": 0.34, "speed": 0.0,
				"ease": S.EASE_LINEAR,
			}),
			# Soft moonlit underwater caustics shaft slanting from above
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.45, 3.2, 0.15],
				"scale0": [0.55, 1.0, 0.55], "scale1": [1.05, 1.0, 1.05],
				"c0": 1, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.15,
				"hdr": 1.4, "style": S.BEAM_PILLAR, "speed": 0.8,
				"swirl": 0.5, "turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
			# Primary stream of luminous wobbling rising bubbles swelling upward
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 30, "seed_off": 43,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.85, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.22, 0.22, 0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.18,
				"hdr": 2.9, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.42, "speed": 1.35,
				"gravity": 0.55, "drag": 0.4, "swirl": 1.1, "turbulence": 0.65,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# Hero translucent spherical bubble rising and doming to the surface
			S.shell({
				"t0": 0.0, "t1": 0.88,
				"pos0": [0.04, 0.2, 0.0], "pos1": [0.1, 2.7, -0.05],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.34, 0.3, 0.34],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.2,
				"hdr": 2.8, "turbulence": 0.28, "ease": S.EASE_OUT_QUAD,
			}),
			# Surface break ripple where rising bubbles pop overhead
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 2.85, 0.0], "pos1": [0.0, 2.85, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [1.85, 1.0, 1.85],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 2.4, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Subtle floor vent shimmer decal
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [1.1, 1.0, 1.1], "scale1": [1.35, 1.0, 1.35],
				"c0": 1, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 1.5, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Cool aquamarine vent light
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 1.2, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.4, "turbulence": 0.2, "light_range": 6.0,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
