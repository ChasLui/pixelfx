extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/power-star",
	"category": "pickups",
	"theme": "elden-great-rune-star",
	"duration": 1.6,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["gold_lightning"],
		"layers": [
			# Rotating faceted golden celestial star core
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.12, 0.0],
				"scale0": [0.46, 0.46, 0.46], "scale1": [0.46, 0.46, 0.46],
				"rot0": [0.42, 0.0, 0.42], "rot1": [0.42, 6.283, 0.42],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.8, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Radiant white-gold core pulse sphere
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [0.64, 0.64, 0.64],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.8, "turbulence": 0.25, "ease": S.EASE_PULSE,
			}),
			# First gyroscopic star-ring ribbon
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.88, 0.28, 0.88], "scale1": [0.88, 0.28, 0.88],
				"rot0": [0.55, 0.0, 0.35], "rot1": [0.55, 6.283, 0.35],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.2, "stretch": 0.5, "turbulence": 0.16, "ease": S.EASE_LINEAR,
			}),
			# Counter-rotating second gyroscopic star-ring ribbon
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.82, 0.24, 0.82], "scale1": [0.82, 0.24, 0.82],
				"rot0": [-0.55, 3.14, -0.35], "rot1": [-0.55, -3.14, -0.35],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.8, "stretch": 0.5, "turbulence": 0.16, "ease": S.EASE_LINEAR,
			}),
			# Orbiting brilliant 4-point star glints
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 67,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 5.5, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.96, "speed": 1.4, "gravity": 0.15, "drag": 0.65,
				"swirl": 3.2, "turbulence": 0.3, "life_min": 0.4, "life_max": 0.88,
			}),
			# Radiating golden sun-ray streaks
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 83,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 4.6, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.2, "speed": 2.3, "gravity": 0.0, "drag": 1.6,
				"stretch": 2.8, "life_min": 0.35, "life_max": 0.78,
			}),
			# Radiant ground rune crest
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.55, 1.0, 1.55], "scale1": [1.75, 1.0, 1.75],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.0, "style": S.DECAL_RUNE, "ease": S.EASE_PULSE,
			}),
			# Blinding golden star light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.6, "light_range": 8.2, "turbulence": 0.15,
				"ease": S.EASE_PULSE,
			}),
		],
	}
