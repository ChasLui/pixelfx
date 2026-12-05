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
			# Iconic Spirit Jellyfish translucent pulsing luminous bell dome
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 1.76, 0.0], "pos1": [0.0, 2.16, 0.0],
				"scale0": [0.84, 0.50, 0.84], "scale1": [0.64, 0.72, 0.64],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 1.35, "turbulence": 0.34, "ease": S.EASE_PULSE,
			}),
			# Luminous subumbrella inner heart pulsing within the bell
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 1.70, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.40, 0.30, 0.40], "scale1": [0.30, 0.40, 0.30],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 1.55, "turbulence": 0.24, "ease": S.EASE_PULSE,
			}),
			# Scalloped luminous bell margin rim expanding & contracting
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 1.62, 0.0], "pos1": [0.0, 2.00, 0.0],
				"scale0": [0.88, 0.20, 0.88], "scale1": [0.66, 0.20, 0.66],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "stretch": 0.7, "turbulence": 0.32, "ease": S.EASE_PULSE,
			}),
			# Flowing translucent oral-arm core filaments hanging below the bell
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.0, 0.38, 0.0], "pos1": [0.0, 1.74, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [0.18, 1.0, 0.18],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 1.65, "style": S.BEAM_WATER, "swirl": 1.65,
				"turbulence": 0.42, "ease": S.EASE_PULSE,
			}),
			# Trailing luminous jellyfish tentacles cascading softly downward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 64, "seed_off": 71,
				"pos0": [0.0, 1.66, 0.0], "pos1": [0.0, 0.24, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.035, 0.035, 0.035],
				"c0": 2, "c1": 1, "alpha_in": 0.10, "alpha_out": 0.46,
				"hdr": 3.8, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.48, "speed": 0.95, "gravity": -1.35, "drag": 1.15,
				"swirl": 0.9, "turbulence": 0.82, "stretch": 4.2,
				"life_min": 0.42, "life_max": 0.88,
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
