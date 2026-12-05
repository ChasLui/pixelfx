extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/key-glint",
	"category": "pickups",
	"theme": "stonesword-key",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Slender ornate tarnished-gold key shaft rotating gently
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 17,
				"pos0": [0.0, 0.88, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.16, 0.82, 0.09], "scale1": [0.16, 0.82, 0.09],
				"rot0": [0.0, 0.0, 0.22], "rot1": [0.0, 6.283, 0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.8, "style": S.SOLID_BLADE, "ease": S.EASE_LINEAR,
			}),
			# Luminous ornate key bow ring crowning the shaft
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 1.24, 0.0], "pos1": [0.0, 1.32, 0.0],
				"scale0": [0.30, 0.22, 0.30], "scale1": [0.30, 0.22, 0.30],
				"rot0": [1.57, 0.0, 0.0], "rot1": [1.57, 6.283, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.0, "stretch": 0.6, "turbulence": 0.1, "ease": S.EASE_LINEAR,
			}),
			# Primary sharp 4-point tarnished-gold glint at the key crown
			S.burst({
				"t0": 0.08, "t1": 0.56, "count": 5, "seed_off": 41,
				"pos0": [0.08, 1.24, 0.06], "pos1": [0.08, 1.28, 0.06],
				"scale0": [0.46, 0.46, 0.46], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 6.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.12, "speed": 0.35, "gravity": 0.1, "drag": 2.4,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Secondary staggered star glint along the key bit
			S.burst({
				"t0": 0.54, "t1": 0.98, "count": 5, "seed_off": 59,
				"pos0": [-0.08, 0.66, -0.05], "pos1": [-0.08, 0.70, -0.05],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.14, "speed": 0.35, "gravity": 0.1, "drag": 2.4,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Delicate golden dust motes orbiting the relic key
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 73,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 1.12, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.02, 0.02, 0.02],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 3.8, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.52, "speed": 0.9, "gravity": 0.3, "drag": 0.6,
				"swirl": 2.4, "turbulence": 0.3, "life_min": 0.45, "life_max": 0.9,
			}),
			# Subtle floor rune keyhole seal
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.05, 1.0, 1.05], "scale1": [1.2, 1.0, 1.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.2, "style": S.DECAL_RUNE, "ease": S.EASE_PULSE,
			}),
			# Crisp golden key glint light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "light_range": 5.8, "turbulence": 0.16,
				"ease": S.EASE_PULSE,
			}),
		],
	}
