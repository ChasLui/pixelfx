extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/jellyfish",
	"category": "critters",
	"theme": "spirit-jellyfish-aurelia",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#141D3D", "#3B70C4", "#8CE4FF", "#F5FCFF"],
		"layers": [
			# Iconic Spirit Jellyfish bioluminescent translucent pulsing bell dome
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 1.76, 0.0], "pos1": [0.0, 2.16, 0.0],
				"scale0": [0.88, 0.52, 0.88], "scale1": [0.66, 0.76, 0.66],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 1.9, "turbulence": 0.34, "ease": S.EASE_PULSE,
			}),
			# Bioluminescent subumbrella inner heart pulsing within the bell
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 1.70, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.42, 0.32, 0.42], "scale1": [0.32, 0.42, 0.32],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.6, "turbulence": 0.24, "ease": S.EASE_PULSE,
			}),
			# Scalloped luminous bell margin rim expanding & contracting
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 1.62, 0.0], "pos1": [0.0, 2.00, 0.0],
				"scale0": [0.90, 0.22, 0.90], "scale1": [0.68, 0.22, 0.68],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "stretch": 0.72, "turbulence": 0.32, "ease": S.EASE_PULSE,
			}),
			# Flowing translucent oral-arm core filaments hanging below the bell
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 53,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 1.74, 0.0],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.11, 1.0, 0.11],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.4, "style": S.BEAM_WATER, "spread": 0.28, "swirl": 2.2,
				"turbulence": 0.48, "ease": S.EASE_PULSE,
			}),
			# Long luminous trailing jellyfish tentacles cascading softly downward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 48, "seed_off": 71,
				"pos0": [0.0, 1.66, 0.0], "pos1": [0.0, 0.14, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.46,
				"hdr": 4.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.52, "speed": 0.95, "gravity": -1.35, "drag": 1.15,
				"swirl": 1.1, "turbulence": 0.85, "stretch": 4.8,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Soft bioluminescent caustic aura rippling on the floor beneath
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.35, 1.0, 1.35], "scale1": [1.85, 1.0, 1.85],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 2.2, "style": S.DECAL_RIPPLE, "ease": S.EASE_PULSE,
			}),
			# Ethereal luminescent bubbles & spirit motes drifting around the jellyfish
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 89,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 3.9, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.98, "speed": 0.7, "gravity": 0.65, "drag": 0.7,
				"swirl": 0.7, "turbulence": 0.85, "life_min": 0.45, "life_max": 0.94,
			}),
			# Soft radiant Spirit Jellyfish lantern light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 1.86, 0.0], "pos1": [0.0, 2.05, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.9, "light_range": 8.8, "turbulence": 0.15,
				"ease": S.EASE_PULSE,
			}),
		],
	}
