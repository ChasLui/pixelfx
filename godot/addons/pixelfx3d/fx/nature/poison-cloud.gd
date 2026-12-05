extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/poison-cloud",
	"category": "nature",
	"theme": "Shaded Castle Creeping Poison Miasma",
	"duration": 4.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#1E0F2E", "#4A5A28", "#9AC436", "#EBF79E"],
		"layers": [
			# Pulsing venomous creeping rot tendrils floor bed
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [4.0, 1.0, 4.0], "scale1": [4.6, 1.0, 4.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.5708, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.12,
				"hdr": 3.0, "style": S.DECAL_ABYSS, "ease": S.EASE_PULSE,
			}),
			# Dense self-shadowed dark-violet & bog-green billowing volumetric miasma
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 29,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 0.92, 0.0],
				"scale0": [0.80, 0.80, 0.80], "scale1": [1.95, 1.95, 1.95],
				"c0": 0, "c1": 1, "alpha_in": 0.22, "alpha_out": 0.45,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 1.45, "speed": 0.9,
				"gravity": 0.18, "drag": 0.85, "swirl": 1.0, "turbulence": 0.65,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# Inner backlit toxic gas billowing outward from the heart
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 61,
				"pos0": [0.0, 0.28, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.58, 0.58, 0.58], "scale1": [1.55, 1.55, 1.55],
				"c0": 2, "c1": 1, "alpha_in": 0.2, "alpha_out": 0.48,
				"hdr": 0.92, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.05, "speed": 0.8,
				"gravity": 0.32, "drag": 0.75, "swirl": -0.9, "turbulence": 0.58,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Twisting ribbon-like miasma plumes curling slowly skyward
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 97,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.25, 2.25, -0.15],
				"scale0": [0.55, 1.0, 0.55], "scale1": [1.05, 1.0, 1.05],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.15,
				"hdr": 1.5, "style": S.BEAM_FLAME, "speed": 1.6,
				"swirl": 2.0, "turbulence": 0.45, "ease": S.EASE_PULSE,
			}),
			# Sickly glowing chartreuse toxic spores drifting lazily in the cloud
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 131,
				"pos0": [0.0, 0.3, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.1, 0.1, 0.1], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.18, "alpha_out": 0.45,
				"hdr": 3.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.65, "speed": 0.65,
				"gravity": 0.3, "drag": 0.7, "swirl": 0.8, "turbulence": 0.65,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Eerie noxious bog glow pooling across the arena floor
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.75, 0.0], "pos1": [0.0, 0.75, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.8, "turbulence": 0.25, "light_range": 7.5,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
