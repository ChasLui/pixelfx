extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/geyser",
	"category": "water",
	"theme": "Boiling Subterranean Geyser Eruption",
	"duration": 5.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 2.50,
	"shake": 0.36,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Phase 1: heaving pool capillary ripples & burbling warning bubbles
			S.decal({
				"t0": 0.0, "t1": 0.96,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [1.0, 1.0, 1.0], "scale1": [4.6, 1.0, 4.6],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.3,
				"hdr": 3.2, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.22, "t1": 0.98, "seed_off": 11,
				"pos0": [0.0, 0.036, 0.0], "pos1": [0.0, 0.036, 0.0],
				"scale0": [0.75, 1.0, 0.75], "scale1": [3.8, 1.0, 3.8],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 2.6, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_CUBIC,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.25, "count": 18, "seed_off": 19,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.4,
				"hdr": 3.0, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.55, "speed": 2.2,
				"gravity": -6.0, "drag": 0.6, "life_min": 0.3, "life_max": 0.7,
			}),
			# Phase 2: violent pressurized white-cyan water column + deep teal sheath
			S.beam({
				"t0": 0.2, "t1": 0.78,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 5.2, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [0.82, 1.0, 0.82],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 4.5, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.35,
				"hdr": 3.8, "style": S.BEAM_WATER, "speed": 8.5,
				"swirl": 2.2, "turbulence": 0.35, "ease": S.EASE_POP,
			}),
			S.beam({
				"t0": 0.21, "t1": 0.76, "seed_off": 41,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 4.85, 0.0],
				"scale0": [0.64, 1.0, 0.64], "scale1": [1.18, 1.0, 1.18],
				"rot0": [0.0, 1.2, 0.0], "rot1": [0.0, -3.6, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.4,
				"hdr": 2.4, "style": S.BEAM_WATER, "speed": 6.8,
				"swirl": -1.8, "turbulence": 0.42, "ease": S.EASE_OUT_QUAD,
			}),
			# Churning foam head crowning the towering geyser
			S.shell({
				"t0": 0.22, "t1": 0.76,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 5.1, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [1.18, 0.88, 1.18],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.4,
				"hdr": 2.2, "turbulence": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# High-arcing torrent of falling water droplets raining down all around
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.22, "t1": 0.88, "count": 44, "seed_off": 67,
				"pos0": [0.0, 4.4, 0.0], "pos1": [0.0, 5.4, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 3.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.65, "speed": 5.4,
				"gravity": -12.0, "drag": 0.55, "stretch": 2.8,
				"life_min": 0.24, "life_max": 0.42,
			}),
			# Billowing hot white geothermal steam rising off the eruption
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.2, "t1": 0.98, "count": 32, "seed_off": 109,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.0, 4.2, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.85, 1.85, 1.85],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.55,
				"hdr": 0.78, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.85, "speed": 2.4,
				"gravity": 1.15, "drag": 1.0, "turbulence": 0.55,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Phase 3: sputtering low foam beads as the geyser subsides
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.74, "t1": 0.98, "count": 20, "seed_off": 151,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 1.2, 0.0],
				"scale0": [0.1, 0.1, 0.1], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.5,
				"hdr": 3.0, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CONE, "spread": 0.6, "speed": 3.2,
				"gravity": -10.0, "drag": 0.9, "life_min": 0.4, "life_max": 0.9,
			}),
			# Bright eruptive waterlight pulsing over the arena floor
			S.light({
				"t0": 0.18, "t1": 0.86,
				"pos0": [0.0, 1.8, 0.0], "pos1": [0.0, 2.4, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 4.6, "turbulence": 0.22, "light_range": 9.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
