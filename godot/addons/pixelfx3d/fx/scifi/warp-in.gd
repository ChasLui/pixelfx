extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/warp-in",
	"category": "scifi",
	"theme": "astral_arrival_beam",
	"duration": 2.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.76,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["scifi_gold"],
		"layers": [
			# Phase 1: Hairline sky guide laser drops onto arrival spot
			S.beam({
				"t0": 0.0, "t1": 0.2, "count": 1, "seed_off": 11,
				"pos0": [0.0, 7.5, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [0.06, 1.0, 0.06], "scale1": [0.14, 1.0, 0.14],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.BEAM_LASER,
				"speed": 14.0, "swirl": 1.0, "turbulence": 0.06,
				"alpha_in": 0.1, "alpha_out": 0.3, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: Full-width warp arrival pillar slams down from sky
			S.beam({
				"t0": 0.14, "t1": 0.78, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 7.2, 0.0],
				"scale0": [1.15, 1.0, 1.15], "scale1": [0.08, 1.0, 0.08],
				"c0": 2, "c1": 3, "hdr": 4.8, "style": S.BEAM_PILLAR,
				"speed": 6.5, "swirl": 2.4, "turbulence": 0.16,
				"alpha_in": 0.08, "alpha_out": 0.45, "ease": S.EASE_OUT_CUBIC,
			}),
			# Arrival floor hex-matrix + expanding shockwave ring
			S.decal({
				"t0": 0.14, "t1": 0.88, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [3.8, 1.0, 3.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.0, "style": S.DECAL_HEX,
				"alpha_in": 0.08, "alpha_out": 0.5, "ease": S.EASE_OUT_CUBIC,
			}),
			# Descending materialization scan ring painting hero head-to-toe
			S.ribbon({
				"t0": 0.18, "t1": 0.68, "count": 2, "seed_off": 71,
				"pos0": [0.0, 2.35, 0.0], "pos1": [0.0, 0.08, 0.0],
				"scale0": [1.12, 0.16, 1.12], "scale1": [1.18, 0.14, 1.18],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "stretch": 0.55, "turbulence": 0.12,
				"alpha_in": 0.08, "alpha_out": 0.35, "ease": S.EASE_OUT_QUAD,
			}),
			# Hero materialization core shell flash cooling down
			S.shell({
				"t0": 0.22, "t1": 0.62, "count": 1, "seed_off": 97,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.78, 1.35, 0.78], "scale1": [0.55, 1.05, 0.55],
				"c0": 3, "c1": 2, "hdr": 4.4, "turbulence": 0.35,
				"alpha_in": 0.12, "alpha_out": 0.6, "ease": S.EASE_OUT_QUAD,
			}),
			# Phase 3: Beam pinches shut with electric snap & radial starlight sparks
			S.bolts({
				"t0": 0.62, "t1": 0.88, "count": 8, "seed_off": 131,
				"pos0": [0.0, 4.2, 0.0], "pos1": [0.0, 0.1, 0.0],
				"scale0": [0.08, 1.0, 0.08], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 5.8, "spread": 0.42, "speed": 22.0,
				"turbulence": 0.7, "alpha_in": 0.08, "alpha_out": 0.6,
				"ease": S.EASE_OUT_QUAD,
			}),
			S.burst({
				"t0": 0.64, "t1": 1.0, "count": 32, "seed_off": 163,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.65, "speed": 4.8,
				"gravity": -2.5, "drag": 2.0, "stretch": 3.0,
				"life_min": 0.35, "life_max": 0.9,
			}),
			# Arrival beam dynamic light
			S.light({
				"t0": 0.12, "t1": 0.88, "seed_off": 197,
				"pos0": [0.0, 1.5, 0.0], "pos1": [0.0, 1.2, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.2, "light_range": 10.5,
				"alpha_in": 0.08, "alpha_out": 0.6, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
