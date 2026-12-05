extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/xp-orb",
	"category": "pickups",
	"theme": "golden-rune-soul",
	"duration": 1.8,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#14291A", "#46A85C", "#C4FF8A", "#FFFFEC"],
		"layers": [
			# White-hot inner Golden Rune soul core
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.90, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.32, 0.32, 0.32],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 5.2, "turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
			# Undulating translucent outer soul mantle
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 0.96, 0.0],
				"scale0": [0.46, 0.46, 0.46], "scale1": [0.58, 0.58, 0.58],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "turbulence": 0.48, "ease": S.EASE_IN_OUT,
			}),
			# Helical grace trail coiling tightly upward around the floating soul
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 37,
				"pos0": [0.0, 0.62, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.02, 0.02, 0.02],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.0, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_HELIX,
				"spread": 0.48, "speed": 1.0, "gravity": 0.85, "drag": 0.5,
				"swirl": 4.2, "turbulence": 0.35, "life_min": 0.42, "life_max": 0.9,
			}),
			# Counter-orbiting engraved Great Rune motes + golden glint flares
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 53,
				"pos0": [0.0, 0.94, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 5.0, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.72, "speed": 1.1, "gravity": 0.25, "drag": 0.55,
				"swirl": -2.8, "turbulence": 0.3, "life_min": 0.4, "life_max": 0.88,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 61,
				"pos0": [0.0, 0.94, 0.0], "pos1": [0.0, 1.12, 0.0],
				"scale0": [0.34, 0.16, 0.22], "scale1": [0.04, 0.03, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.32, "speed": 0.5, "drag": 1.4, "life_min": 0.3, "life_max": 0.7,
			}),
			# Engraved Rune seal beneath the floating orb
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 71,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.25, 1.0, 1.25], "scale1": [1.45, 1.0, 1.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.8, "style": S.DECAL_RUNE, "ease": S.EASE_PULSE,
			}),
			# Floating rune soul light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.94, 0.0], "pos1": [0.0, 0.94, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.6, "light_range": 6.2, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
