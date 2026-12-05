extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/wave-crash",
	"category": "water",
	"theme": "Oceanic Breaker Wave Crash",
	"duration": 3.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.32,
	"shake": 0.32,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Phase 1: swelling dark-teal wave barrel steepening & rolling forward (+X)
			S.ribbon({
				"t0": 0.0, "t1": 0.52, "count": 1, "seed_off": 17,
				"pos0": [-1.2, 0.45, 0.0], "pos1": [0.95, 1.15, 0.0],
				"scale0": [1.1, 1.4, 1.8], "scale1": [1.85, 1.8, 2.6],
				"rot0": [0.0, 0.0, 0.9], "rot1": [0.0, 0.0, -0.45],
				"c0": 1, "c1": 2, "alpha_in": 0.18, "alpha_out": 0.32,
				"hdr": 2.2, "arc_span": 0.85, "stretch": 0.55,
				"turbulence": 0.35, "ease": S.EASE_IN_OUT,
			}),
			# Phase 2: curling overhanging white-foam wave lip pitching forward
			S.ribbon({
				"t0": 0.16, "t1": 0.58, "count": 1, "seed_off": 37,
				"pos0": [-0.6, 0.95, 0.0], "pos1": [1.55, 0.82, 0.0],
				"scale0": [1.0, 0.9, 1.6], "scale1": [2.1, 1.25, 2.5],
				"rot0": [0.0, 0.0, 0.45], "rot1": [0.0, 0.0, -1.25],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.4,
				"hdr": 3.4, "arc_span": 0.9, "stretch": 0.5,
				"turbulence": 0.42, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 3: deep ocean-blue breaker crest where the lip slams down
			S.shell({
				"t0": 0.31, "t1": 0.58,
				"pos0": [1.35, 0.35, 0.0], "pos1": [2.25, 0.52, 0.0],
				"scale0": [0.65, 0.42, 1.15], "scale1": [1.95, 1.05, 2.45],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.65,
				"hdr": 1.4, "turbulence": 0.58, "ease": S.EASE_OUT_CUBIC,
			}),
			# Aerated breaker foam roller surging across the breaking wave line
			S.beam({
				"t0": 0.28, "t1": 0.66, "seed_off": 53,
				"pos0": [1.35, 0.42, -1.85], "pos1": [1.35, 0.42, 1.85],
				"scale0": [0.35, 1.0, 0.35], "scale1": [0.62, 1.0, 0.62],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.52,
				"hdr": 3.4, "style": S.BEAM_WATER, "speed": 6.2,
				"swirl": 2.4, "turbulence": 0.38, "ease": S.EASE_OUT_CUBIC,
			}),
			# Surging white spray streaks blasting forward from the break
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.32, "t1": 0.86, "count": 44, "seed_off": 73,
				"pos0": [1.2, 0.55, 0.0], "pos1": [4.2, 0.85, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.42,
				"hdr": 3.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.55, "speed": 6.4,
				"gravity": -8.2, "drag": 1.35, "stretch": 2.6,
				"life_min": 0.25, "life_max": 0.52,
			}),
			# Rolling sea-foam & translucent surf mist surging onward
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.3, "t1": 1.0, "count": 32, "seed_off": 113,
				"pos0": [1.1, 0.4, 0.0], "pos1": [3.8, 0.65, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.7, 1.7, 1.7],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 0.78, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CONE, "spread": 0.62, "speed": 4.2,
				"gravity": -0.6, "drag": 1.65, "turbulence": 0.52,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Wide foaming surf wash & lacy capillary ripple footprint sliding forward
			S.decal({
				"t0": 0.28, "t1": 0.98,
				"pos0": [1.1, 0.03, 0.0], "pos1": [2.45, 0.03, 0.0],
				"scale0": [1.4, 1.0, 2.2], "scale1": [4.9, 1.0, 4.5],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 3.3, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.44, "t1": 1.0, "seed_off": 149,
				"pos0": [1.5, 0.036, 0.0], "pos1": [3.1, 0.036, 0.0],
				"scale0": [1.0, 1.0, 1.6], "scale1": [3.8, 1.0, 3.6],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.52,
				"hdr": 2.6, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Breaking crest flash light
			S.light({
				"t0": 0.28, "t1": 0.75,
				"pos0": [1.3, 0.9, 0.0], "pos1": [2.4, 0.7, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.6,
				"hdr": 4.4, "turbulence": 0.2, "light_range": 9.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
