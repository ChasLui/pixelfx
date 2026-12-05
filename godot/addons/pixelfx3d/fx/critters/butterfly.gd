extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/butterfly",
	"category": "critters",
	"theme": "nascent-grace-butterfly",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#2B1406", "#C86E18", "#FFE266", "#FFFFEC"],
		"layers": [
			# Fluttering Nascent & Smoldering golden butterfly silhouettes
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 11,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.26, 0.18, 0.07], "scale1": [0.22, 0.14, 0.07],
				"rot0": [0.25, 0.0, 0.35], "rot1": [-0.25, 6.283, -0.35],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.6, "style": S.SOLID_SHARD, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.98, "speed": 2.1, "swirl": 2.2, "turbulence": 1.25,
				"ease": S.EASE_LINEAR,
			}),
			# Shimmering translucent wing-beat ribbons tracing delicate loops
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 29,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.42, 0.0],
				"scale0": [0.98, 0.36, 0.98], "scale1": [1.08, 0.42, 1.08],
				"rot0": [0.42, 0.0, 0.3], "rot1": [0.42, 6.283, -0.3],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.2, "stretch": 0.55, "turbulence": 0.58, "ease": S.EASE_LINEAR,
			}),
			# Trailing luminous golden Grace pollen drifting in their wake
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 43,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.02, 0.02, 0.02],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.12, "speed": 1.4, "gravity": -0.18, "drag": 0.85,
				"swirl": 2.0, "turbulence": 1.15, "life_min": 0.42, "life_max": 0.92,
			}),
			# Twinkling starlight wing-glints flashing as they bank
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 61,
				"pos0": [0.0, 1.4, 0.0], "pos1": [0.0, 1.5, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 1.15, "speed": 0.65, "gravity": 0.1, "drag": 1.1,
				"turbulence": 1.1, "life_min": 0.35, "life_max": 0.82,
			}),
			# Warm golden floor glow dappled beneath the butterflies
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.75, 1.0, 1.75], "scale1": [2.0, 1.0, 2.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.65, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Warm golden butterfly aura light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.1, "light_range": 6.8, "turbulence": 0.18,
				"ease": S.EASE_PULSE,
			}),
		],
	}
