extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/confetti",
	"category": "ui",
	"theme": "Erdtree Golden Petal & Laurel Cascade",
	"duration": 3.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.62,
	"shake": 0.12,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#4A2218", "#D47E3A", "#F7D06B", "#FFF8DE"],
		"layers": [
			# Phase 1: Warm celebratory golden burst shell popping overhead
			S.shell({
				"t0": 0.0, "t1": 0.34, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 2.05, 0.0],
				"scale0": [0.25, 0.25, 0.25], "scale1": [2.1, 1.9, 2.1],
				"c0": 3, "c1": 2, "hdr": 4.8, "turbulence": 0.3,
				"alpha_in": 0.04, "alpha_out": 0.64, "ease": S.EASE_OUT_CUBIC,
			}),
			# Anamorphic triumph flare star at launch apex
			S.burst({
				"t0": 0.02, "t1": 0.36, "count": 4, "seed_off": 23,
				"pos0": [0.0, 1.95, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [2.2, 0.48, 1.0], "scale1": [3.0, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.10, "speed": 0.16,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Spiraling golden celebration ribbons unfurling upward
			S.ribbon({
				"t0": 0.03, "t1": 0.58, "count": 2, "seed_off": 37,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [0.65, 0.20, 0.65], "scale1": [2.25, 0.14, 2.25],
				"rot0": [0.18, 0.0, 0.12], "rot1": [0.18, 5.4, 0.12],
				"c0": 3, "c1": 2, "hdr": 4.6, "spread": 0.38, "stretch": 0.60,
				"alpha_in": 0.06, "alpha_out": 0.54, "ease": S.EASE_OUT_CUBIC,
			}),
			# Tumbling 3D gilded laurel-foil shards spinning outward in the fountain
			S.solid({
				"t0": 0.02, "t1": 0.94, "count": 14, "seed_off": 53,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 2.85, 0.0],
				"scale0": [0.15, 0.22, 0.04], "scale1": [0.12, 0.18, 0.035],
				"c0": 2, "c1": 3, "hdr": 3.8, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_CONE, "spread": 1.15, "speed": 5.8,
				"gravity": -6.2, "drag": 1.2, "swirl": 1.8,
				"life_min": 0.6, "life_max": 1.0,
			}),
			# Primary cascade of fluttering golden Erdtree petals drifting slowly down
			S.burst({
				"t0": 0.02, "t1": 1.0, "count": 42, "seed_off": 71,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 2.95, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.14, 0.14, 0.14],
				"c0": 2, "c1": 1, "hdr": 2.4, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CONE, "spread": 1.35, "speed": 5.4,
				"gravity": -2.4, "drag": 1.8, "swirl": 2.2, "turbulence": 1.15,
				"stretch": 1.0, "life_min": 0.55, "life_max": 1.0,
			}),
			# Sparkling golden champagne streaks shooting skyward at burst start
			S.burst({
				"t0": 0.02, "t1": 0.54, "count": 26, "seed_off": 103,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 1.05, "speed": 6.4,
				"gravity": -4.2, "drag": 1.5, "stretch": 3.0,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# Lingering luminous Erdtree pollen motes hanging in the celebratory air
			S.stream({
				"t0": 0.10, "t1": 1.0, "count": 24, "seed_off": 139,
				"pos0": [0.0, 2.6, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.85, "speed": 1.1,
				"gravity": -0.55, "drag": 1.4, "swirl": 1.2, "turbulence": 0.75,
				"stretch": 1.0, "life_min": 0.48, "life_max": 0.95,
			}),
			# Warm golden celebration glow pool on the stone floor
			S.decal({
				"t0": 0.04, "t1": 0.94, "count": 1, "seed_off": 163,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.4, 1.0, 1.4], "scale1": [3.8, 1.0, 3.8],
				"c0": 2, "c1": 1, "hdr": 2.4, "style": S.DECAL_GLOW,
				"alpha_in": 0.08, "alpha_out": 0.56, "ease": S.EASE_OUT_CUBIC,
			}),
			# Warm celebratory golden light
			S.light({
				"t0": 0.0, "t1": 0.92, "seed_off": 197,
				"pos0": [0.0, 2.05, 0.0], "pos1": [0.0, 1.55, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.2, "light_range": 10.5,
				"alpha_in": 0.05, "alpha_out": 0.62, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
