extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/bat",
	"category": "critters",
	"theme": "cavern-spirit-bats",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0D0712", "#3A1645", "#9B4ED4", "#F2D4FF"],
		"layers": [
			# Orbiting faceted dark-violet spectral bat silhouettes
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 5, "seed_off": 11,
				"pos0": [0.0, 1.82, 0.0], "pos1": [0.0, 1.92, 0.0],
				"scale0": [0.36, 0.12, 0.24], "scale1": [0.32, 0.14, 0.22],
				"rot0": [0.15, 0.0, 0.2], "rot1": [0.15, 6.283, -0.2],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.4, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.48, "speed": 3.4, "swirl": 3.6, "turbulence": 0.72,
				"dark_core": 0.75, "ease": S.EASE_LINEAR,
			}),
			# Dark-obsidian wing-sweep arc wakes circling through the cavern air
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 23,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [1.5, 0.30, 1.5], "scale1": [1.55, 0.34, 1.55],
				"rot0": [0.32, 0.0, 0.25], "rot1": [0.32, 6.283, -0.25],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "stretch": 0.55, "turbulence": 0.42,
				"dark_core": 0.85, "ease": S.EASE_LINEAR,
			}),
			# Shadow-ash wing feathers fluttering behind the bat flock
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 37,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.82, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.20, 0.14, 0.20], "scale1": [0.06, 0.05, 0.06],
				"c0": 1, "c1": 0, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 0.55, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.52, "speed": 2.6, "gravity": -0.28, "drag": 0.75,
				"swirl": 3.4, "turbulence": 0.85, "life_min": 0.4, "life_max": 0.88,
			}),
			# Glowing nocturnal violet eye glints darting in the dark
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 53,
				"pos0": [0.0, 1.86, 0.0], "pos1": [0.0, 1.9, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.42, "speed": 3.2, "gravity": 0.0, "drag": 0.5,
				"swirl": 3.6, "turbulence": 0.65, "life_min": 0.35, "life_max": 0.8,
			}),
			# Subtle dark-violet floor shadow aura beneath the circling flock
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 71,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.85, 1.0, 1.85], "scale1": [2.1, 1.0, 2.1],
				"c0": 1, "c1": 0, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.3, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Dim amethyst cavern light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 1.85, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.3, "light_range": 6.8, "turbulence": 0.2,
				"ease": S.EASE_PULSE,
			}),
		],
	}
