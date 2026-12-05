extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/snake",
	"category": "critters",
	"theme": "eiglay-spectral-viper",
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
		"palette": ["#0D1F12", "#2D6B30", "#7CD458", "#E8FFC8"],
		"layers": [
			# Sinuous coiling serpent body segments gliding in a fluid orbital wave
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 9, "seed_off": 11,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 0.28, 0.0],
				"scale0": [0.24, 0.20, 0.34], "scale1": [0.22, 0.22, 0.32],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.283, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.5, "style": S.SOLID_ROCK, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.16, "speed": 2.8, "swirl": 3.0, "turbulence": 0.45,
				"ease": S.EASE_LINEAR,
			}),
			# Undulating spectral serpent spine ribbon slithering above the floor
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.34, 0.0], "pos1": [0.0, 0.36, 0.0],
				"scale0": [1.38, 0.28, 1.38], "scale1": [1.44, 0.32, 1.44],
				"rot0": [0.12, 0.0, 0.08], "rot1": [0.12, 6.283, -0.08],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.1, "stretch": 0.65, "turbulence": 0.52, "ease": S.EASE_LINEAR,
			}),
			# Darting crimson forked-tongue flicks striking forward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 37,
				"pos0": [0.85, 0.48, 0.0], "pos1": [1.5, 0.54, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.02, 0.02, 0.02],
				"color": "#FF5C4D", "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 4.8, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_CONE,
				"spread": 0.22, "speed": 3.2, "gravity": 0.0, "drag": 1.2,
				"stretch": 2.9, "life_min": 0.2, "life_max": 0.48,
			}),
			# Low floor dust scuffed up as the viper coils across stone (strictly isotropic smoke)
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 53,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.64, 0.64, 0.64],
				"c0": 1, "c1": 0, "alpha_in": 0.14, "alpha_out": 0.5,
				"hdr": 0.5, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.18, "speed": 0.85, "gravity": 0.25, "drag": 0.75,
				"swirl": 1.8, "turbulence": 0.55, "life_min": 0.42, "life_max": 0.9,
			}),
			# Venomous emerald scale glints riding the moving coils
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 71,
				"pos0": [0.0, 0.28, 0.0], "pos1": [0.0, 0.36, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.16, "speed": 2.6, "gravity": 0.1, "drag": 0.6,
				"swirl": 3.0, "turbulence": 0.4, "life_min": 0.35, "life_max": 0.8,
			}),
			# Coiled serpent track ring on the arena floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.45, 1.0, 1.45], "scale1": [1.6, 1.0, 1.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.85, "style": S.DECAL_RING, "ease": S.EASE_LINEAR,
			}),
			# Emerald serpent light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 0.48, 0.0], "pos1": [0.0, 0.48, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "light_range": 6.4, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
