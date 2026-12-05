extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/whirlpool",
	"category": "water",
	"theme": "Abyssal Oceanic Maelstrom",
	"duration": 3.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.05,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#061624", "#124E73", "#5CC2E0", "#E8FBFF"],
		"layers": [
			# Deep dark abyssal vortex eye drawn down into the water
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.65, 1.0, 1.65], "scale1": [1.75, 1.0, 1.75],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -6.2832, 0.0],
				"c0": 0, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 1.6, "style": S.DECAL_ABYSS, "ease": S.EASE_LINEAR,
			}),
			# Wide rotating concentric capillary ripple funnel
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.035, 0.0], "pos1": [0.0, 0.035, 0.0],
				"scale0": [4.5, 1.0, 4.5], "scale1": [3.9, 1.0, 3.9],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -6.2832, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 3.3, "style": S.DECAL_RIPPLE, "ease": S.EASE_LINEAR,
			}),
			# Three spiraling white-foam ribbon arms curling inward toward the eye
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 29,
				"pos0": [0.0, 0.14, 0.0], "pos1": [0.0, 0.06, 0.0],
				"scale0": [2.2, 0.28, 2.2], "scale1": [0.85, 0.22, 0.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -6.2832, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.18,
				"hdr": 3.4, "arc_span": 0.9, "stretch": 0.55,
				"turbulence": 0.25, "ease": S.EASE_LINEAR,
			}),
			# Central swirling vortex funnel wall + aerated foam liner
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [1.55, 1.0, 1.55],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -6.2832, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.4, "style": S.BEAM_TORNADO, "speed": 4.5,
				"swirl": -4.8, "turbulence": 0.3, "ease": S.EASE_LINEAR,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 49,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.62, 0.0],
				"scale0": [0.32, 1.0, 0.32], "scale1": [1.18, 1.0, 1.18],
				"rot0": [0.0, 0.8, 0.0], "rot1": [0.0, -5.4832, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 3.0, "style": S.BEAM_WATER, "speed": 5.5,
				"swirl": -4.2, "turbulence": 0.32, "ease": S.EASE_LINEAR,
			}),
			# Foam flecks spiraling inward down into the maelstrom
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 30, "seed_off": 67,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.25,
				"hdr": 3.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_IMPLODE, "spread": 2.35, "speed": 1.55,
				"gravity": -0.2, "drag": 0.4, "swirl": -4.6, "turbulence": 0.25,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Swirling sea-spray mist hugging the outer whirlpool rim
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 103,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.48, 0.48, 0.48], "scale1": [1.1, 1.1, 1.1],
				"c0": 2, "c1": 1, "alpha_in": 0.2, "alpha_out": 0.48,
				"hdr": 0.65, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 1.55, "speed": 1.2,
				"gravity": 0.15, "drag": 1.0, "swirl": -3.8, "turbulence": 0.4,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Deep oceanic rim glow
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.65, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.6, "turbulence": 0.18, "light_range": 7.0,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
