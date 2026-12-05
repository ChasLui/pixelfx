extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/rocket",
	"category": "projectiles",
	"theme": "Iron Siege War-Rocket",
	"duration": 1.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.10,
	"origin_y": 1.1,
	"flags": S.FLAG_DIRECTIONAL,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Heavy dark-iron tapered warhead spinning along +X
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.76, 0.0, 0.0], "pos1": [0.76, 0.0, 0.0],
				"scale0": [0.25, 0.76, 0.25], "scale1": [0.25, 0.76, 0.25],
				"rot0": [0.0, 0.0, -1.5708], "rot1": [6.2832, 0.0, -1.5708],
				"c0": 2, "c1": 1, "hdr": 2.8, "style": S.SOLID_BLADE,
				"dark_core": 1.0, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# White-hot nozzle shock-diamond core & nozzle ignition cross-flare
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [0.18, 0.0, 0.0], "pos1": [0.18, 0.0, 0.0],
				"scale0": [0.46, 0.22, 0.22], "scale1": [0.58, 0.26, 0.26],
				"c0": 3, "c1": 2, "hdr": 7.0, "turbulence": 0.36,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 31,
				"pos0": [0.16, 0.0, 0.0], "pos1": [0.12, 0.0, 0.0],
				"scale0": [0.95, 0.44, 1.0], "scale1": [0.18, 0.10, 0.18],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.5,
				"stretch": 1.0, "life_min": 0.32, "life_max": 0.70,
			}),
			# Roaring supersonic thruster jet firing toward -X & shock collar ribbon
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [0.24, 0.0, 0.0], "pos1": [-2.05, 0.0, 0.0],
				"scale0": [0.34, 1.0, 0.34], "scale1": [0.12, 1.0, 0.12],
				"c0": 3, "c1": 1, "hdr": 5.8, "style": S.BEAM_FLAME,
				"speed": 13.5, "swirl": 3.8, "turbulence": 0.44,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 59,
				"pos0": [-0.08, 0.0, 0.0], "pos1": [-0.36, 0.0, 0.0],
				"scale0": [0.42, 0.24, 0.42], "scale1": [0.64, 0.22, 0.64],
				"rot0": [0.0, 0.0, 1.5708], "rot1": [6.283, 0.0, 1.5708],
				"c0": 3, "c1": 2, "hdr": 4.2, "stretch": 0.52,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			# Fierce shower of incandescent exhaust sparks tearing backward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 71,
				"pos0": [0.15, 0.0, 0.0], "pos1": [-2.55, 0.0, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.30, "speed": 8.0,
				"gravity": -1.2, "drag": 1.2, "turbulence": 0.40,
				"stretch": 3.6, "life_min": 0.25, "life_max": 0.70,
			}),
			# Glowing volcanic soot cinders & thick fire-lit coal exhaust smoke
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 83,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-0.15, 0.0, 0.0], "pos1": [-3.05, 0.35, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "hdr": 3.0, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CONE, "spread": 0.38, "speed": 4.8,
				"gravity": 0.8, "drag": 1.4, "stretch": 1.0,
				"life_min": 0.35, "life_max": 0.82,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 30, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-0.35, 0.0, 0.0], "pos1": [-3.55, 0.0, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [1.24, 1.24, 1.24],
				"color": "#3C3546", "c1": 0, "hdr": 0.44,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.36, "speed": 4.4, "gravity": 0.62, "drag": 1.8,
				"swirl": 1.2, "turbulence": 0.55, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Nozzle roaring flame dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.12, 0.0, 0.0], "pos1": [0.12, 0.0, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.8, "light_range": 8.8,
				"turbulence": 0.42, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
