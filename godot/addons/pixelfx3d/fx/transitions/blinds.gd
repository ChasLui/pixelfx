extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/blinds",
	"category": "transitions",
	"theme": "Golden Fog-Gate Venetian Slats",
	"duration": 2.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.96,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Phase 1: Dark-gold louvered fog-gate slats sweeping shut across viewport
			S.ribbon({
				"t0": 0.0, "t1": 0.56, "count": 4, "seed_off": 11,
				"pos0": [0.0, 2.35, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [3.4, 0.36, 3.4], "scale1": [3.6, 0.58, 3.6],
				"rot0": [0.0, -0.3, 0.0], "rot1": [0.0, 0.3, 0.0],
				"c0": 1, "c1": 2, "hdr": 4.4, "spread": 1.15, "stretch": 0.62,
				"dark_core": 0.9, "alpha_in": 0.08, "alpha_out": 0.35,
				"ease": S.EASE_IN_OUT,
			}),
			# Parallel vertical Erdtree light shafts slicing between the slats
			S.beam({
				"t0": 0.14, "t1": 0.86, "count": 4, "seed_off": 29,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 3.8, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.07, 1.0, 0.07],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.BEAM_PILLAR,
				"spread": 1.85, "speed": 3.2, "swirl": 0.6, "turbulence": 0.14,
				"alpha_in": 0.10, "alpha_out": 0.45, "ease": S.EASE_PULSE,
			}),
			# Mid-wipe dark-gold fog-curtain veil sealing the scene momentarily
			S.shell({
				"t0": 0.34, "t1": 0.68, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.2, 1.6, 2.2], "scale1": [3.9, 2.6, 3.9],
				"c0": 2, "c1": 3, "hdr": 4.6, "turbulence": 0.34, "dark_core": 0.85,
				"alpha_in": 0.10, "alpha_out": 0.55, "ease": S.EASE_PULSE,
			}),
			# Hero mid-wipe anamorphic horizontal shutter-slit glare
			S.burst({
				"t0": 0.38, "t1": 0.66, "count": 4, "seed_off": 61,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.4, 0.42, 1.0], "scale1": [4.2, 0.10, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.12, "speed": 0.14,
				"stretch": 1.0, "alpha_in": 0.06, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Phase 2: Counter-sweeping slats parting upward to reveal the new scene
			S.ribbon({
				"t0": 0.46, "t1": 1.0, "count": 4, "seed_off": 79,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [3.6, 0.55, 3.6], "scale1": [3.2, 0.24, 3.2],
				"rot0": [0.0, 0.3, 0.0], "rot1": [0.0, -0.35, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.8, "spread": 1.15, "stretch": 0.62,
				"dark_core": 0.85, "alpha_in": 0.08, "alpha_out": 0.48,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Golden light-sliver spark streaks streaming horizontally across shutter gaps
			S.burst({
				"t0": 0.36, "t1": 0.88, "count": 32, "seed_off": 103,
				"pos0": [-2.2, 1.45, 0.0], "pos1": [2.2, 1.45, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.95, "speed": 4.8,
				"gravity": 0.4, "drag": 1.5, "stretch": 3.2,
				"life_min": 0.35, "life_max": 0.88,
			}),
			# Golden fog-veil motes & dust drifting in the parting light
			S.stream({
				"t0": 0.10, "t1": 0.98, "count": 26, "seed_off": 137,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 2.55, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.08, 0.08, 0.08],
				"c0": 2, "c1": 1, "hdr": 2.2, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CYLINDER, "spread": 2.2, "speed": 1.4,
				"gravity": 0.8, "drag": 1.0, "swirl": 0.8, "turbulence": 0.45,
				"stretch": 1.0, "life_min": 0.4, "life_max": 0.9,
			}),
			# Warm golden fog-gate illumination
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "light_range": 10.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
