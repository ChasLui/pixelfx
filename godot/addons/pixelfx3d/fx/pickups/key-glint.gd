extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/key-glint",
	"category": "pickups",
	"theme": "Stonesword Relic Key",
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
			# Slender ornate tarnished-gold Stonesword Key shaft turning gently
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 17,
				"pos0": [0.0, 0.90, 0.0], "pos1": [0.0, 1.00, 0.0],
				"scale0": [0.17, 0.86, 0.09], "scale1": [0.17, 0.86, 0.09],
				"rot0": [0.0, 0.0, 0.22], "rot1": [0.0, 6.283, 0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.4, "style": S.SOLID_BLADE, "ease": S.EASE_LINEAR,
			}),
			# Subtle vertical sanctum Grace light-shaft highlighting the relic
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.06, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.34, 1.0, 0.34],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 1.8, "style": S.BEAM_PILLAR, "speed": 1.6,
				"swirl": 1.2, "ease": S.EASE_PULSE,
			}),
			# Luminous ornate key bow ring crowning the shaft
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 31,
				"pos0": [0.0, 1.28, 0.0], "pos1": [0.0, 1.36, 0.0],
				"scale0": [0.34, 0.24, 0.34], "scale1": [0.34, 0.24, 0.34],
				"rot0": [1.57, 0.0, 0.0], "rot1": [1.57, 6.283, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "stretch": 0.60, "turbulence": 0.12, "ease": S.EASE_LINEAR,
			}),
			# Staggered twin anamorphic specular glints at key bow and bit
			S.burst({
				"t0": 0.06, "t1": 0.56, "count": 5, "seed_off": 43,
				"pos0": [0.08, 1.28, 0.06], "pos1": [0.08, 1.34, 0.06],
				"scale0": [0.56, 0.56, 0.56], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 6.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.12, "speed": 0.35, "gravity": 0.10, "drag": 2.4,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			S.burst({
				"t0": 0.52, "t1": 0.98, "count": 5, "seed_off": 59,
				"pos0": [-0.08, 0.66, -0.05], "pos1": [-0.08, 0.72, -0.05],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 6.0, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.14, "speed": 0.35, "gravity": 0.10, "drag": 2.4,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			# Orbiting golden dust motes & ascending lock-seal runes
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 73,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 1.18, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.56, "speed": 0.95, "gravity": 0.32, "drag": 0.60,
				"swirl": 2.5, "turbulence": 0.30, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.90,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 89,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.52, "speed": 0.85, "gravity": 0.72, "drag": 0.60,
				"swirl": 2.0, "stretch": 1.0, "life_min": 0.45, "life_max": 0.90,
			}),
			# Etched floor rune keyhole seal
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.18, 1.0, 1.18], "scale1": [1.38, 1.0, 1.38],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.8, "style": S.DECAL_RUNE, "ease": S.EASE_PULSE,
			}),
			# Crisp golden key glint light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.0, "light_range": 6.6, "turbulence": 0.16,
				"ease": S.EASE_PULSE,
			}),
		],
	}
