extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/heart-lost",
	"category": "ui",
	"theme": "Shattering Crimson Vessel Heart-Lost",
	"duration": 1.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.44,
	"shake": 0.34,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["destined_death"],
		"layers": [
			# Phase 1: Fracturing obsidian-crimson heart-crystal trembling before shatter
			S.solid({
				"t0": 0.0, "t1": 0.32, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.62, 0.0], "pos1": [0.0, 1.66, 0.0],
				"scale0": [0.44, 0.50, 0.36], "scale1": [0.54, 0.58, 0.44],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.2, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.8, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.06, "alpha_out": 0.08, "ease": S.EASE_IN_QUAD,
			}),
			# Jagged crimson fracture bolts splitting the vessel open
			S.bolts({
				"t0": 0.08, "t1": 0.42, "count": 8, "seed_off": 23,
				"pos0": [0.0, 1.22, 0.0], "pos1": [0.0, 2.08, 0.0],
				"scale0": [0.055, 1.0, 0.055], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 6.2, "spread": 0.38, "speed": 22.0,
				"turbulence": 0.72, "alpha_in": 0.06, "alpha_out": 0.45,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Phase 2 Hero Shatter: Violent crimson shockwave dome & anamorphic flare
			S.shell({
				"t0": 0.26, "t1": 0.58, "count": 1, "seed_off": 37,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [2.25, 2.15, 2.25],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.45,
				"alpha_in": 0.04, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.26, "t1": 0.56, "count": 4, "seed_off": 53,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [2.4, 0.50, 1.0], "scale1": [3.3, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.14,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Severing dark-core calligraphic shock ribbon ripping across the heart
			S.ribbon({
				"t0": 0.26, "t1": 0.72, "count": 2, "seed_off": 67,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.55, 0.24, 0.55], "scale1": [2.35, 0.16, 2.35],
				"rot0": [0.42, 0.0, 0.32], "rot1": [0.42, 4.2, 0.32],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.32, "stretch": 0.64,
				"dark_core": 1.0, "alpha_in": 0.04, "alpha_out": 0.56,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# 18 tumbling obsidian-crimson shattered heart-crystal fragments
			S.solid({
				"t0": 0.26, "t1": 0.98, "count": 18, "seed_off": 83,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.18, 0.26, 0.12], "scale1": [0.07, 0.11, 0.05],
				"c0": 2, "c1": 3, "hdr": 4.0, "style": S.SOLID_SHARD,
				"dark_core": 0.85, "emit_mode": S.EMIT_SPHERE, "spread": 0.38,
				"speed": 6.2, "gravity": -9.8, "drag": 0.75,
				"life_min": 0.6, "life_max": 1.0,
			}),
			# Explosive crimson spark streaks & arterial blood droplets
			S.burst({
				"t0": 0.26, "t1": 0.86, "count": 28, "seed_off": 113,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.35, "speed": 6.6,
				"gravity": -3.8, "drag": 1.6, "stretch": 3.2,
				"life_min": 0.32, "life_max": 0.85,
			}),
			S.burst({
				"t0": 0.28, "t1": 0.96, "count": 16, "seed_off": 149,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 1, "hdr": 1.2, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.38, "speed": 3.8,
				"gravity": -8.5, "drag": 0.9, "stretch": 1.0,
				"life_min": 0.4, "life_max": 0.92,
			}),
			# Dark Destined Death ash smoke curling from the lost vessel
			S.burst({
				"t0": 0.28, "t1": 1.0, "count": 16, "seed_off": 173,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.62, 0.0], "pos1": [0.0, 2.05, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [1.18, 1.18, 1.18],
				"color": "#14040A", "alpha_in": 0.08, "alpha_out": 0.58,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.45, "speed": 2.4, "gravity": 0.9, "drag": 1.8,
				"stretch": 1.0, "life_min": 0.5, "life_max": 1.0,
			}),
			# Dramatic crimson vessel-shatter light
			S.light({
				"t0": 0.10, "t1": 0.88, "seed_off": 197,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.65, 0.0],
				"c0": 2, "c1": 3, "hdr": 6.2, "light_range": 9.8,
				"alpha_in": 0.10, "alpha_out": 0.62, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
