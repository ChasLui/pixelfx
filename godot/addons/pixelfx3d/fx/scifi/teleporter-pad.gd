extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/teleporter-pad",
	"category": "scifi",
	"theme": "waygate_astral_pad",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["void_gravity"],
		"layers": [
			# Core hexagonal teleporter pad disc glowing on the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [2.6, 1.0, 2.6], "scale1": [2.6, 1.0, 2.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Outer concentric counter-rotating ancient rune seal around pad
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [3.5, 1.0, 3.5], "scale1": [3.5, 1.0, 3.5],
				"rot0": [0.0, 3.1416, 0.0], "rot1": [0.0, 0.0, 0.0],
				"c0": 1, "c1": 2, "hdr": 2.8, "style": S.DECAL_RUNE,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Soft rising translucent teleportation light column
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 3.6, 0.0],
				"scale0": [1.05, 1.0, 1.05], "scale1": [0.85, 1.0, 0.85],
				"c0": 2, "c1": 3, "hdr": 2.8, "style": S.BEAM_PILLAR,
				"speed": 3.2, "swirl": 1.6, "turbulence": 0.16,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# First ascending ring of light lifting off the teleporter pad
			S.ribbon({
				"t0": 0.0, "t1": 0.72, "count": 2, "seed_off": 71,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.85, 0.0],
				"scale0": [1.18, 0.16, 1.18], "scale1": [0.82, 0.12, 0.82],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 4.2, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.6, "stretch": 0.55, "turbulence": 0.14,
				"alpha_in": 0.15, "alpha_out": 0.45, "ease": S.EASE_OUT_QUAD,
			}),
			# Second staggered ascending ring of light for seamless cadence
			S.ribbon({
				"t0": 0.42, "t1": 1.0, "count": 2, "seed_off": 97,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [1.18, 0.16, 1.18], "scale1": [0.86, 0.12, 0.86],
				"rot0": [0.0, 3.1416, 0.0], "rot1": [0.0, 7.3416, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "stretch": 0.55, "turbulence": 0.14,
				"alpha_in": 0.15, "alpha_out": 0.45, "ease": S.EASE_OUT_QUAD,
			}),
			# Swirling violet-white sparkles drifting upward in a double helix
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 131,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 3.4, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_HELIX, "spread": 0.92, "speed": 2.2,
				"gravity": 1.4, "drag": 0.4, "swirl": 2.8,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Pulsing astral violet waygate glow
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.4, "light_range": 8.0,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
