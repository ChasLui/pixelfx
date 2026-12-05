extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/icicle-fall",
	"category": "ice",
	"theme": "Plunging Glacial Icicle Trap",
	"duration": 2.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.10,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Phase 1: suspended frosted icicle trembling overhead before snapping
			S.solid({
				"t0": 0.0, "t1": 0.24, "count": 1, "seed_off": 11,
				"pos0": [0.0, 3.85, 0.0], "pos1": [0.0, 3.75, 0.0],
				"scale0": [0.28, 1.35, 0.28], "scale1": [0.28, 1.35, 0.28],
				"rot0": [3.1416, 0.0, 0.03], "rot1": [3.1416, 0.25, -0.04],
				"c0": 1, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.02,
				"hdr": 2.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Falling frost beads dripping off the tip during anticipation
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.24, "count": 10, "seed_off": 29,
				"pos0": [0.0, 2.75, 0.0], "pos1": [0.0, 0.2, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.3,
				"hdr": 3.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.1, "speed": 1.5,
				"gravity": -10.0, "drag": 0.1, "stretch": 2.4,
				"life_min": 0.4, "life_max": 0.85,
			}),
			# Phase 2: rapid downward plunge stabbing the floor
			S.solid({
				"t0": 0.24, "t1": 0.37, "count": 1, "seed_off": 43,
				"pos0": [0.0, 3.75, 0.0], "pos1": [0.0, 0.15, 0.0],
				"scale0": [0.28, 1.45, 0.28], "scale1": [0.3, 1.55, 0.3],
				"rot0": [3.1416, 0.25, 0.0], "rot1": [3.1416, 0.4, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.04,
				"hdr": 3.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_IN_QUAD,
			}),
			# High-speed downward plunge wake
			S.beam({
				"t0": 0.25, "t1": 0.42,
				"pos0": [0.0, 3.7, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.38, 1.0, 0.38],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.55,
				"hdr": 3.6, "style": S.BEAM_PILLAR, "ease": S.EASE_OUT_QUAD,
			}),
			# Phase 3: impact flash & shattering floor rime star + cracks
			S.shell({
				"t0": 0.35, "t1": 0.5,
				"pos0": [0.0, 0.3, 0.0], "pos1": [0.0, 0.3, 0.0],
				"scale0": [0.3, 0.3, 0.3], "scale1": [1.85, 1.25, 1.85],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.72,
				"hdr": 5.5, "turbulence": 0.3, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.35, "t1": 0.96,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [3.25, 1.0, 3.25],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.4,
				"hdr": 3.2, "style": S.DECAL_FROST, "ease": S.EASE_OUT_CUBIC,
			}),
			# Skidding & bouncing ice shards bursting radially from impact
			S.solid({
				"t0": 0.36, "t1": 0.98, "count": 18, "seed_off": 83,
				"pos0": [0.0, 0.32, 0.0], "pos1": [0.0, 0.32, 0.0],
				"scale0": [0.16, 0.36, 0.16], "scale1": [0.06, 0.15, 0.06],
				"rot0": [0.0, 0.0, 0.0], "rot1": [5.4, 4.6, 5.0],
				"c0": 1, "c1": 3, "alpha_in": 0.03, "alpha_out": 0.3,
				"hdr": 2.5, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_RING, "spread": 0.32, "speed": 5.2,
				"gravity": -12.0, "drag": 1.15, "life_min": 0.55, "life_max": 1.0,
			}),
			# Rolling sparkling frost vapour ring hugging the floor
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.36, "t1": 1.0, "count": 24, "seed_off": 117,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.4, 0.4, 0.4], "scale1": [1.2, 1.2, 1.2],
				"c0": 3, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 1.15, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_RING, "spread": 0.4, "speed": 3.0,
				"gravity": -0.35, "drag": 1.9, "turbulence": 0.45,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# 6-fold dendritic frost stars bursting radially on icicle impact
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.36, "t1": 0.96, "count": 22, "seed_off": 139,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.45, "speed": 4.0,
				"gravity": -1.4, "drag": 2.2, "swirl": 1.2, "turbulence": 0.4,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Impact flash light
			S.light({
				"t0": 0.34, "t1": 0.72,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.65, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.65,
				"hdr": 5.0, "turbulence": 0.14, "light_range": 8.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
