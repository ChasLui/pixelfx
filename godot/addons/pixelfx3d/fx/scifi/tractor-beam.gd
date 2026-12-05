extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/tractor-beam",
	"category": "scifi",
	"theme": "Alabaster Lord Gravity Abduction Well",
	"duration": 3.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.05,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#061B1F", "#147A82", "#4AE8CC", "#E2FFF8"],
		"layers": [
			# Hovering obsidian-crystal gravitational crown overhead
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 4.65, 0.0], "pos1": [0.0, 4.65, 0.0],
				"scale0": [0.76, 0.24, 0.76], "scale1": [0.84, 0.26, 0.84],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Primary anti-gravity traction column anchored cleanly to the floor
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 4.62, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"scale0": [1.38, 1.0, 1.38], "scale1": [0.64, 1.0, 0.64],
				"c0": 1, "c1": 2, "hdr": 2.4, "style": S.BEAM_PILLAR,
				"speed": 3.4, "swirl": 2.2, "turbulence": 0.22,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Inner helical gravity vortex core
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 37,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 4.62, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -4.2, 0.0],
				"scale0": [0.58, 1.0, 0.58], "scale1": [0.28, 1.0, 0.28],
				"c0": 2, "c1": 3, "hdr": 3.6, "style": S.BEAM_TORNADO,
				"speed": 4.8, "swirl": -3.2, "turbulence": 0.26,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Floor hex-rune capture field
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 53,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [3.2, 1.0, 3.2], "scale1": [3.4, 1.0, 3.4],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -1.5708, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.6, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Concentric floor gravity ripple pulling dust inward
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 67,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [3.5, 1.0, 3.5], "scale1": [1.0, 1.0, 1.0],
				"c0": 2, "c1": 3, "hdr": 3.2, "style": S.DECAL_RIPPLE,
				"alpha_in": 0.08, "alpha_out": 0.45, "ease": S.EASE_IN_QUAD,
			}),
			# Ascending levitation pulse rings climbing smoothly up the beam
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 83,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 4.35, 0.0],
				"scale0": [1.32, 0.14, 1.32], "scale1": [0.62, 0.12, 0.62],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.8, "spread": 0.95, "stretch": 0.55,
				"turbulence": 0.14, "alpha_in": 0.1, "alpha_out": 0.3,
				"ease": S.EASE_LINEAR,
			}),
			# Levitating fractured stone chunks spiraling upward in zero-G
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 101,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 4.25, 0.0],
				"scale0": [0.17, 0.17, 0.17], "scale1": [0.08, 0.08, 0.08],
				"c0": 1, "c1": 2, "hdr": 2.4, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_HELIX, "spread": 0.95, "speed": 1.25,
				"gravity": 0.95, "drag": 0.35, "swirl": 2.2,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# Spiraling teal-white gravity motes and runes drawn skyward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 131,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 4.5, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.035, 0.035, 0.035],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 1.15, "speed": 1.6,
				"gravity": 1.4, "drag": 0.4, "swirl": 2.6, "turbulence": 0.22,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			# Swirling low-ground dust lifted by the gravity well
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 157,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [1.05, 1.05, 1.05],
				"color": "#142B2D", "alpha_in": 0.16, "alpha_out": 0.56,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.35, "speed": 1.15, "gravity": 0.8, "drag": 1.2,
				"swirl": 1.8, "turbulence": 0.45, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.9,
			}),
			# Luminous teal traction beam light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 2.1, 0.0], "pos1": [0.0, 2.1, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.8, "light_range": 10.2,
				"turbulence": 0.16, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
