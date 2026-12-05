extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/waterfall",
	"category": "water",
	"theme": "Siofra Cliff Waterfall Cascade",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Dark wet basalt cliff outcrop framing the crest notch
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 13,
				"pos0": [0.0, 3.7, -0.35], "pos1": [0.0, 3.7, -0.35],
				"scale0": [0.55, 0.35, 0.45], "scale1": [0.55, 0.35, 0.45],
				"c0": 0, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 0.55, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_LINE, "spread": 0.9, "speed": 0.0,
				"ease": S.EASE_LINEAR,
			}),
			# White curling crest spilling over the ledge
			S.shell({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 3.72, 0.0], "pos1": [0.0, 3.68, 0.05],
				"scale0": [0.95, 0.32, 0.42], "scale1": [1.05, 0.38, 0.48],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 3.6, "turbulence": 0.42, "ease": S.EASE_PULSE,
			}),
			# Deep Liurnia moonlit plunging curtain + aerated white foam core
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 3.75, 0.0], "pos1": [0.0, 0.0, 0.12],
				"scale0": [1.05, 1.0, 0.46], "scale1": [1.38, 1.0, 0.62],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 2.6, "style": S.BEAM_WATER, "speed": 6.4,
				"swirl": 0.8, "turbulence": 0.34, "ease": S.EASE_LINEAR,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 3.75, 0.05], "pos1": [0.0, 0.0, 0.18],
				"scale0": [0.68, 1.0, 0.28], "scale1": [0.92, 1.0, 0.38],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.6, "style": S.BEAM_WATER, "speed": 8.0,
				"swirl": -0.5, "turbulence": 0.28, "ease": S.EASE_LINEAR,
			}),
			# Fast falling frothy strands streaking down the face of the cascade
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 59,
				"pos0": [0.0, 3.65, 0.08], "pos1": [0.0, 0.05, 0.18],
				"scale0": [0.1, 0.1, 0.1], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.2,
				"hdr": 3.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 1.05, "speed": 6.5,
				"gravity": -10.0, "drag": 0.15, "stretch": 3.6,
				"life_min": 0.4, "life_max": 0.85,
			}),
			# Churning plunge-pool spray droplets exploding off the base
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 97,
				"pos0": [0.0, 0.15, 0.12], "pos1": [0.0, 1.15, 0.45],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 3.4, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_RING, "spread": 0.85, "speed": 2.8,
				"gravity": -7.5, "drag": 0.8, "life_min": 0.35, "life_max": 0.8,
			}),
			# Heavy translucent waterfall mist billowing outward from the plunge pool
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 131,
				"pos0": [0.0, 0.3, 0.15], "pos1": [0.0, 1.35, 0.65],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.65, 1.65, 1.65],
				"c0": 3, "c1": 2, "alpha_in": 0.18, "alpha_out": 0.5,
				"hdr": 0.72, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 0.95, "speed": 1.8,
				"gravity": 0.45, "drag": 1.25, "turbulence": 0.5,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Spreading concentric plunge-pool capillary ripples & caustics
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.03, 0.12], "pos1": [0.0, 0.03, 0.12],
				"scale0": [1.1, 1.0, 1.1], "scale1": [4.4, 1.0, 4.4],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 3.3, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.35, "t1": 1.0, "seed_off": 157,
				"pos0": [0.0, 0.036, 0.18], "pos1": [0.0, 0.036, 0.18],
				"scale0": [0.85, 1.0, 0.85], "scale1": [3.5, 1.0, 3.5],
				"c0": 1, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.48,
				"hdr": 2.6, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Cool misty cascade illumination
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 1.4, 0.35], "pos1": [0.0, 1.4, 0.35],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 3.0, "turbulence": 0.2, "light_range": 8.0,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
