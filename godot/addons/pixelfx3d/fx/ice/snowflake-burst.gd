extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/snowflake-burst",
	"category": "ice",
	"theme": "Crystalline Snowflake Pop",
	"duration": 3.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.65,
	"shake": 0.14,
	"origin_y": 0.95,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#162E4A", "#4A96CC", "#B8EEFF", "#FFFFFF"],
		"layers": [
			# Phase 1: brief inward frost gather before the cold pop
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.13, "count": 16, "seed_off": 19,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.0, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.25,
				"hdr": 4.0, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_IMPLODE, "spread": 1.4, "speed": 3.8,
				"swirl": 2.4, "life_min": 0.75, "life_max": 1.0,
			}),
			# Phase 2: crisp white-ice pop shell
			S.shell({
				"t0": 0.12, "t1": 0.28,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.0, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.65, 1.65, 1.65],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.7,
				"hdr": 5.0, "turbulence": 0.22, "ease": S.EASE_OUT_CUBIC,
			}),
			# Expanding 6-fold frost mandala projected onto the floor below
			S.decal({
				"t0": 0.13, "t1": 0.88,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [3.1, 1.0, 3.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.52, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 3.2, "style": S.DECAL_FROST, "ease": S.EASE_OUT_CUBIC,
			}),
			# 3-crystal frost clusters popping radially from the core
			S.solid({
				"t0": 0.12, "t1": 0.72, "count": 6, "seed_off": 41,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.1, 0.0],
				"scale0": [0.14, 0.32, 0.14], "scale1": [0.05, 0.12, 0.05],
				"rot0": [0.0, 0.0, 0.0], "rot1": [3.2, 4.4, 2.8],
				"c0": 1, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.38,
				"hdr": 2.8, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.25, "speed": 3.2,
				"gravity": -2.6, "drag": 1.8, "life_min": 0.55, "life_max": 1.0,
			}),
			# Phase 3: crisp six-armed snowflakes spinning out, slowing & drifting down
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.13, "t1": 1.0, "count": 28, "seed_off": 53,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.4, 0.0],
				"scale0": [0.3, 0.3, 0.3], "scale1": [0.12, 0.12, 0.12],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.42,
				"hdr": 3.8, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.35, "speed": 4.2,
				"gravity": -1.35, "drag": 2.8, "swirl": 1.4, "turbulence": 0.55,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Twinkling icy cross-flares sparkling as flakes settle
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.15, "t1": 0.92, "count": 18, "seed_off": 89,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.25, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.5, "speed": 3.4,
				"gravity": -0.8, "drag": 2.6, "turbulence": 0.4,
				"life_min": 0.4, "life_max": 0.9,
			}),
			# Delicate sparkling frosty mist puff expanding softly
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.13, "t1": 0.82, "count": 16, "seed_off": 127,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.2, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [1.05, 1.05, 1.05],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 1.15, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.3, "speed": 2.0,
				"gravity": -0.3, "drag": 2.2, "turbulence": 0.4,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Crisp cold flash light
			S.light({
				"t0": 0.11, "t1": 0.55,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 0.15, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.6,
				"hdr": 4.2, "turbulence": 0.1, "light_range": 7.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
