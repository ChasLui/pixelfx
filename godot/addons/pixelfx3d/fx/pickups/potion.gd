extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/potion",
	"category": "pickups",
	"theme": "crimson-tears-flask",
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
		"palette": ["#2B060C", "#B81A2E", "#FF6B4A", "#FFF0CC"],
		"layers": [
			# Faceted Sacred Flask silhouette gently turning
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 13,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 0.80, 0.0],
				"scale0": [0.36, 0.54, 0.36], "scale1": [0.36, 0.54, 0.36],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.6, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Warm glowing Crimson Tears aura enveloping the flask
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 0.75, 0.0], "pos1": [0.0, 0.75, 0.0],
				"scale0": [0.46, 0.58, 0.46], "scale1": [0.56, 0.68, 0.56],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.0, "turbulence": 0.35, "ease": S.EASE_PULSE,
			}),
			# Rising effervescent restorative droplets & bubbles
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 43,
				"pos0": [0.0, 0.52, 0.0], "pos1": [0.0, 1.9, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 3.8, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.36, "speed": 1.2, "gravity": 1.85, "drag": 0.55,
				"swirl": 0.9, "turbulence": 0.5, "life_min": 0.42, "life_max": 0.92,
			}),
			# Delicate restorative vapour curling off the flask lip
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 59,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.02, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.68, 0.68, 0.68],
				"c0": 2, "c1": 1, "alpha_in": 0.18, "alpha_out": 0.52,
				"hdr": 0.6, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.24, "speed": 0.65, "gravity": 0.85, "drag": 0.7,
				"swirl": 1.1, "turbulence": 0.55, "life_min": 0.45, "life_max": 0.92,
			}),
			# Helical Grace restorative glints rising around the flask
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 73,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.6, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.54, "speed": 0.9, "gravity": 1.15, "drag": 0.45,
				"swirl": 2.4, "turbulence": 0.3, "life_min": 0.4, "life_max": 0.88,
			}),
			# Warm crimson glow pool beneath the flask
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.25, 1.0, 1.25], "scale1": [1.45, 1.0, 1.45],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.4, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Restorative flask light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 0.8, 0.0], "pos1": [0.0, 0.8, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.6, "light_range": 6.5, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
