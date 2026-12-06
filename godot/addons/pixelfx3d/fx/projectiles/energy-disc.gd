extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/energy-disc",
	"category": "projectiles",
	"theme": "discus_of_light",
	"duration": 0.55,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 1.1,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Blinding Golden Order luminous hub
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.35, 0.0, 0.0], "pos1": [0.35, 0.0, 0.0],
				"scale0": [0.32, 0.08, 0.32], "scale1": [0.36, 0.10, 0.36],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.25,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Golden Order anamorphic cross-flare pulsing at the discus hub
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 19,
				"pos0": [0.35, 0.0, 0.0], "pos1": [0.35, 0.0, 0.0],
				"scale0": [1.85, 0.52, 1.0], "scale1": [1.35, 0.32, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.04, "speed": 0.1,
				"alpha_in": 0.12, "alpha_out": 0.4, "life_min": 0.55, "life_max": 0.9,
			}),
			# Primary spinning horizontal golden blade-disc ribbon
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 29,
				"pos0": [0.35, 0.0, 0.0], "pos1": [0.35, 0.0, 0.0],
				"scale0": [1.05, 0.22, 1.05], "scale1": [1.05, 0.22, 1.05],
				"rot0": [0.06, 0.0, 0.0], "rot1": [0.06, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "stretch": 0.65, "turbulence": 0.18,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Counter-spinning inner golden filigree halo
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 47,
				"pos0": [0.35, 0.0, 0.0], "pos1": [0.35, 0.0, 0.0],
				"scale0": [0.68, 0.18, 0.68], "scale1": [0.68, 0.18, 0.68],
				"rot0": [-0.08, 3.1416, 0.0], "rot1": [-0.08, -3.1416, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.2, "stretch": 0.5, "turbulence": 0.22,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Horizontal trailing wake beam behind the flying discus
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 71,
				"pos0": [-1.85, 0.0, 0.0], "pos1": [0.35, 0.0, 0.0],
				"scale0": [0.32, 1.0, 0.10], "scale1": [0.16, 1.0, 0.06],
				"c0": 2, "c1": 1, "hdr": 3.4, "style": S.BEAM_LASER,
				"speed": 7.5, "swirl": 2.0, "turbulence": 0.18,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Sparks flung tangentially off the spinning golden teeth
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 97,
				"pos0": [0.35, 0.0, 0.0], "pos1": [-0.9, 0.0, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_RING, "spread": 0.88, "speed": 3.8,
				"gravity": 0.0, "drag": 1.4, "swirl": 8.5, "turbulence": 0.22,
				"stretch": 3.0, "life_min": 0.25, "life_max": 0.65,
			}),
			# Twinkling golden rune motes drifting in the slipstream
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 131,
				"pos0": [0.1, 0.0, 0.0], "pos1": [-1.8, 0.0, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_LINE, "spread": 0.35, "speed": 1.8,
				"swirl": 2.0, "turbulence": 0.3, "life_min": 0.3, "life_max": 0.75,
			}),
			# Radiant golden dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.35, 0.0, 0.0], "pos1": [0.35, 0.0, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "light_range": 6.5,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
