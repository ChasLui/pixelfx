extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/burn-away",
	"category": "transitions",
	"theme": "Godskin Blackflame Ash-Veil Burn",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.50,
	"shake": 0.36,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["blackflame"],
		"layers": [
			# Phase 1: Scorching blackflame shell igniting across the lower frame
			S.shell({
				"t0": 0.0, "t1": 0.56, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.75, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [1.4, 0.85, 1.4], "scale1": [3.6, 2.6, 3.6],
				"c0": 2, "c1": 3, "hdr": 4.8, "turbulence": 0.62, "dark_core": 1.0,
				"alpha_in": 0.08, "alpha_out": 0.35, "ease": S.EASE_OUT_QUAD,
			}),
			# Blistering black-ink flame-front ribbons licking upward across screen
			S.ribbon({
				"t0": 0.04, "t1": 0.82, "count": 3, "seed_off": 29,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 2.85, 0.0],
				"scale0": [2.2, 0.72, 2.2], "scale1": [3.6, 0.88, 3.6],
				"rot0": [0.0, -0.5, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "spread": 0.55, "stretch": 0.62,
				"turbulence": 0.55, "dark_core": 1.0,
				"alpha_in": 0.08, "alpha_out": 0.45, "ease": S.EASE_OUT_QUAD,
			}),
			# Roaring curtain of blackflame pillars consuming the scene
			S.beam({
				"t0": 0.12, "t1": 0.74, "count": 3, "seed_off": 47,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 3.45, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [0.78, 1.0, 0.78],
				"c0": 1, "c1": 2, "hdr": 2.2, "style": S.BEAM_FLAME,
				"spread": 1.45, "speed": 5.2, "swirl": 2.6, "turbulence": 0.52,
				"alpha_in": 0.12, "alpha_out": 0.46, "ease": S.EASE_PULSE,
			}),
			# Phase 2 Hero Consumption: Blinding pale blackflame flash at hit_time
			S.burst({
				"t0": 0.40, "t1": 0.68, "count": 4, "seed_off": 61,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [2.4, 0.52, 1.0], "scale1": [3.4, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 3.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.12, "speed": 0.16,
				"stretch": 1.0, "alpha_in": 0.05, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Expanding burn-through ash-veil shell parting the charred canvas
			S.shell({
				"t0": 0.46, "t1": 1.0, "count": 1, "seed_off": 79,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [4.1, 3.0, 4.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -2.4, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.6, "turbulence": 0.58, "dark_core": 1.0,
				"alpha_in": 0.06, "alpha_out": 0.52, "ease": S.EASE_OUT_CUBIC,
			}),
			# Dense billowing self-shadowed blackflame soot & smoke curtain
			S.stream({
				"t0": 0.06, "t1": 0.96, "count": 34, "seed_off": 101,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.30, 0.0], "pos1": [0.0, 2.85, 0.0],
				"scale0": [0.44, 0.44, 0.44], "scale1": [1.35, 1.35, 1.35],
				"color": "#110E14", "alpha_in": 0.12, "alpha_out": 0.56,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.95, "speed": 1.9, "gravity": 1.75, "drag": 1.1,
				"swirl": 1.3, "turbulence": 0.62, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.90,
			}),
			# Swirling burnt-parchment ash flakes tearing away in the updraft
			S.stream({
				"t0": 0.18, "t1": 1.0, "count": 28, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 3.1, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.07, 0.07, 0.07],
				"c0": 2, "c1": 1, "hdr": 2.2, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.85, "speed": 2.4,
				"gravity": 1.65, "drag": 1.1, "swirl": 2.0, "turbulence": 0.65,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			# White-hot & orange scorch sparks streaming off the burned edges
			S.stream({
				"t0": 0.12, "t1": 0.98, "count": 36, "seed_off": 163,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"color": "#FF9A44", "c1": 3, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.9, "speed": 3.8,
				"gravity": 2.0, "drag": 0.95, "swirl": 1.8, "turbulence": 0.52,
				"stretch": 2.8, "life_min": 0.35, "life_max": 0.85,
			}),
			# Stark pale-ivory Blackflame dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.5, 0.0], "pos1": [0.0, 1.5, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.8, "light_range": 11.5,
				"turbulence": 0.42, "ease": S.EASE_PULSE,
			}),
		],
	}
