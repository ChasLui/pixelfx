extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/heart-pickup",
	"category": "pickups",
	"theme": "Crimson Vitality Relic Heart",
	"duration": 1.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			# Pulsing crimson-gold vitality heart crystal
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 13,
				"pos0": [0.0, 0.94, 0.0], "pos1": [0.0, 1.04, 0.0],
				"scale0": [0.44, 0.50, 0.36], "scale1": [0.56, 0.62, 0.44],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.8, "style": S.SOLID_CRYSTAL, "ease": S.EASE_PULSE,
			}),
			# Double-beat (lub-dub) expanding vitality pulse shells
			S.shell({
				"t0": 0.0, "t1": 0.56, "seed_off": 29,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.36, 0.40, 0.36], "scale1": [1.02, 1.06, 1.02],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 4.2, "turbulence": 0.24, "ease": S.EASE_OUT_CUBIC,
			}),
			S.shell({
				"t0": 0.28, "t1": 0.90, "seed_off": 43,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.32, 0.36, 0.32], "scale1": [0.84, 0.88, 0.84],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 3.4, "turbulence": 0.26, "ease": S.EASE_OUT_QUAD,
			}),
			# Swirling blood-gold vitality halo ribbon cradling the heart
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.76, 0.22, 0.76], "scale1": [0.86, 0.24, 0.86],
				"rot0": [0.28, 0.0, -0.22], "rot1": [0.28, 6.283, -0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.0, "stretch": 0.52, "turbulence": 0.22, "ease": S.EASE_LINEAR,
			}),
			# Rising warm vitality orbs & engraved restorative micro-runes
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 67,
				"pos0": [0.0, 0.78, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 4.5, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.52, "speed": 1.1, "gravity": 1.40, "drag": 0.60,
				"swirl": 1.2, "turbulence": 0.45, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 79,
				"pos0": [0.0, 0.75, 0.0], "pos1": [0.0, 1.80, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.58, "speed": 0.90, "gravity": 0.95, "drag": 0.60,
				"swirl": 2.0, "stretch": 1.0, "life_min": 0.45, "life_max": 0.90,
			}),
			# Crisp white-gold heartbeat star glints
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 97,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 1.16, 0.0],
				"scale0": [0.26, 0.26, 0.26], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.58, "speed": 0.70, "gravity": 0.42, "drag": 1.4,
				"stretch": 1.0, "life_min": 0.35, "life_max": 0.78,
			}),
			# Floor crimson pulse ring syncing to the heartbeat
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.48, 1.0, 0.48], "scale1": [1.72, 1.0, 1.72],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.50,
				"hdr": 3.2, "style": S.DECAL_RING, "ease": S.EASE_OUT_QUAD,
			}),
			# Pulsing crimson-gold life light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "light_range": 7.0, "turbulence": 0.16,
				"ease": S.EASE_PULSE,
			}),
		],
	}
