extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/wisp",
	"category": "critters",
	"theme": "blue-gold-will-o-wisp",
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
		"palette": ["#0B2133", "#1F8CA8", "#72F0D8", "#FFFFEC"],
		"layers": [
			# Blinding white-gold heart of the hovering Will-o'-the-Wisp
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 1.44, 0.0], "pos1": [0.0, 1.72, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.36, 0.36, 0.36],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 5.5, "turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
			# Flickering cold-flame cyan outer spirit mantle
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 1.44, 0.0], "pos1": [0.0, 1.72, 0.0],
				"scale0": [0.54, 0.62, 0.54], "scale1": [0.66, 0.76, 0.66],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.1, "turbulence": 0.65, "ease": S.EASE_PULSE,
			}),
			# Orbiting luminous spiral tail ribbon whipping around the wisp
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 1.52, 0.0], "pos1": [0.0, 1.60, 0.0],
				"scale0": [1.18, 0.34, 1.18], "scale1": [1.24, 0.38, 1.24],
				"rot0": [0.35, 0.0, 0.25], "rot1": [0.35, 6.283, 0.25],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "stretch": 0.65, "turbulence": 0.52, "ease": S.EASE_LINEAR,
			}),
			# Streaming cold-fire tail puffs orbiting in the wisp's wake
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 53,
				"pos0": [0.0, 1.52, 0.0], "pos1": [0.0, 2.05, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.96, "speed": 2.2, "gravity": 0.65, "drag": 0.65,
				"swirl": 3.6, "turbulence": 0.78, "life_min": 0.4, "life_max": 0.9,
			}),
			# Wandering blue-gold star embers & rotating rune motes spiralling upward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 71,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 2.55, 0.0],
				"scale0": [0.22, 0.16, 0.18], "scale1": [0.03, 0.02, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.76, "speed": 1.2, "gravity": 1.35, "drag": 0.55,
				"swirl": 2.4, "turbulence": 0.65, "life_min": 0.4, "life_max": 0.88,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 79,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.82, "speed": 1.4, "gravity": 0.45, "drag": 0.6,
				"swirl": -2.4, "turbulence": 0.35, "life_min": 0.45, "life_max": 0.9,
			}),
			# Cool spectral mist puffs trailing off the orbital path
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 89,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.56, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.76, 0.76, 0.76],
				"c0": 1, "c1": 0, "alpha_in": 0.16, "alpha_out": 0.5,
				"hdr": 0.55, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.86, "speed": 1.6, "gravity": 0.8, "drag": 0.7,
				"swirl": 3.2, "turbulence": 0.6, "life_min": 0.45, "life_max": 0.92,
			}),
			# Soft teal-gold lantern pool glowing on the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.85, 1.0, 1.85], "scale1": [2.15, 1.0, 2.15],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Luminous Will-o'-the-Wisp guiding light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 1.56, 0.0], "pos1": [0.0, 1.66, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "light_range": 8.6, "turbulence": 0.22,
				"ease": S.EASE_PULSE,
			}),
		],
	}
