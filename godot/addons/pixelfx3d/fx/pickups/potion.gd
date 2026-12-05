extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/potion",
	"category": "pickups",
	"theme": "Flask of Crimson Tears",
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
		"palette": ["#29060C", "#BC1C30", "#FF6E4C", "#FFF4D4"],
		"layers": [
			# Faceted Sacred Flask vessel turning gently above the floor
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 13,
				"pos0": [0.0, 0.74, 0.0], "pos1": [0.0, 0.84, 0.0],
				"scale0": [0.38, 0.56, 0.38], "scale1": [0.38, 0.56, 0.38],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.0, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Warm glowing Crimson Tears aura enveloping the flask
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.78, 0.0], "pos1": [0.0, 0.78, 0.0],
				"scale0": [0.48, 0.60, 0.48], "scale1": [0.60, 0.72, 0.60],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.4, "turbulence": 0.36, "ease": S.EASE_PULSE,
			}),
			# Swirling golden-crimson Grace collar ribbon encircling the flask
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 31,
				"pos0": [0.0, 0.78, 0.0], "pos1": [0.0, 0.82, 0.0],
				"scale0": [0.70, 0.22, 0.70], "scale1": [0.76, 0.24, 0.76],
				"rot0": [0.22, 0.0, 0.14], "rot1": [0.22, 6.283, -0.14],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.8, "stretch": 0.54, "turbulence": 0.20, "ease": S.EASE_LINEAR,
			}),
			# Rising effervescent restorative crimson-gold tears
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 43,
				"pos0": [0.0, 0.52, 0.0], "pos1": [0.0, 1.98, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.38, "speed": 1.25, "gravity": 1.85, "drag": 0.55,
				"swirl": 0.95, "turbulence": 0.50, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.92,
			}),
			# Helical Grace restorative star-flares & ascending sacred runes
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 59,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.46,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.58, "speed": 0.95, "gravity": 1.20, "drag": 0.45,
				"swirl": 2.5, "turbulence": 0.30, "stretch": 1.0,
				"life_min": 0.40, "life_max": 0.88,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 73,
				"pos0": [0.0, 0.62, 0.0], "pos1": [0.0, 1.82, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.0, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.50, "speed": 0.80, "gravity": 0.95, "drag": 0.55,
				"swirl": -2.0, "stretch": 1.0, "life_min": 0.45, "life_max": 0.90,
			}),
			# Delicate restorative vapour curling off the flask lip
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 89,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.04, 0.0], "pos1": [0.0, 1.92, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.74, 0.74, 0.74],
				"color": "#481C22", "alpha_in": 0.18, "alpha_out": 0.54,
				"hdr": 0.52, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.26, "speed": 0.68, "gravity": 0.88, "drag": 0.70,
				"swirl": 1.1, "turbulence": 0.52, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Sacred crimson-gold floor rune aura beneath the flask
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.35, 1.0, 1.35], "scale1": [1.58, 1.0, 1.58],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.8, "style": S.DECAL_RUNE, "ease": S.EASE_PULSE,
			}),
			# Restorative flask light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.82, 0.0], "pos1": [0.0, 0.82, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.2, "light_range": 7.2, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
