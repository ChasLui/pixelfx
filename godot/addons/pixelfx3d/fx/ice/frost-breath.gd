extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/frost-breath",
	"category": "ice",
	"theme": "Borealis Freezing Fog Breath",
	"duration": 1.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.06,
	"origin_y": 1.25,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Hoarfrost floor mandala carpeting the ground under the dragon breath
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [2.2, 0.03, 0.0], "pos1": [2.6, 0.03, 0.0],
				"scale0": [2.8, 1.0, 1.6], "scale1": [3.4, 1.0, 1.9],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.8, "style": S.DECAL_FROST, "ease": S.EASE_PULSE,
			}),
			# White-hot freezing emission core at the caster's mouth
			S.shell({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.15, 0.0, 0.0], "pos1": [0.22, 0.0, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.38, 0.38, 0.38],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 4.8, "turbulence": 0.38, "ease": S.EASE_PULSE,
			}),
			# Conical icy wind stream blasting forward along +X
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.15, 0.0, 0.0], "pos1": [4.1, -0.18, 0.0],
				"scale0": [0.25, 1.0, 0.25], "scale1": [1.1, 1.0, 1.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.0, "style": S.BEAM_TORNADO, "speed": 7.5,
				"swirl": 2.4, "turbulence": 0.35, "ease": S.EASE_LINEAR,
			}),
			# Billowing sparkling volumetric frost clouds swelling and sinking forward
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 31,
				"pos0": [0.25, 0.0, 0.0], "pos1": [4.4, -0.35, 0.0],
				"scale0": [0.26, 0.26, 0.26], "scale1": [1.15, 1.15, 1.15],
				"c0": 3, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 1.15, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_CONE, "spread": 0.38, "speed": 5.4,
				"gravity": -1.2, "drag": 1.15, "turbulence": 0.55,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Razor-fast wind streaks racing through the frost cone
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 67,
				"pos0": [0.2, 0.0, 0.0], "pos1": [4.2, -0.1, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 3.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.28, "speed": 7.8,
				"gravity": -0.4, "drag": 0.6, "stretch": 3.4,
				"turbulence": 0.28, "life_min": 0.3, "life_max": 0.7,
			}),
			# Tumbling 3-crystal ice clusters carried on the gale
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 91,
				"pos0": [0.35, 0.0, 0.0], "pos1": [3.8, -0.25, 0.0],
				"scale0": [0.13, 0.28, 0.13], "scale1": [0.06, 0.14, 0.06],
				"rot0": [0.0, 0.0, 0.0], "rot1": [5.2, 4.0, 3.6],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.32,
				"hdr": 2.8, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_CONE, "spread": 0.32, "speed": 5.8,
				"gravity": -2.4, "drag": 0.9, "life_min": 0.4, "life_max": 0.9,
			}),
			# Glittering 6-fold dendritic frost stars sparkling inside the mist
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 119,
				"pos0": [0.4, 0.0, 0.0], "pos1": [4.3, -0.25, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.4,
				"hdr": 4.0, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_CONE, "spread": 0.42, "speed": 4.4,
				"gravity": -0.9, "drag": 1.2, "turbulence": 0.5,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Bright cold glow lighting the forward cone
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [1.3, 0.0, 0.0], "pos1": [1.5, 0.0, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.6, "turbulence": 0.25, "light_range": 7.0,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
