extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/coin-collect",
	"category": "ui",
	"theme": "Golden Rune Harvest & Absorption",
	"duration": 2.45,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.68,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Phase 1: Floor Erdtree harvest sigil glowing beneath collected rune
			S.decal({
				"t0": 0.0, "t1": 0.92, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.8, 1.0, 1.8], "scale1": [0.55, 1.0, 0.55],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 1, "c1": 3, "hdr": 3.8, "style": S.DECAL_RUNE,
				"alpha_in": 0.08, "alpha_out": 0.45, "ease": S.EASE_IN_QUAD,
			}),
			# Spinning 3D faceted golden rune-medallion rising smoothly into harvest apex
			S.solid({
				"t0": 0.0, "t1": 0.70, "count": 1, "seed_off": 23,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 1.88, 0.0],
				"scale0": [0.34, 0.34, 0.10], "scale1": [0.16, 0.16, 0.05],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 12.5664, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "style": S.SOLID_CRYSTAL,
				"alpha_in": 0.06, "alpha_out": 0.12, "ease": S.EASE_IN_QUAD,
			}),
			# Imploding golden grace motes being absorbed into the rune core
			S.stream({
				"t0": 0.04, "t1": 0.74, "count": 24, "seed_off": 37,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.82, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 3, "hdr": 4.8, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_IMPLODE, "spread": 1.65, "speed": 3.4,
				"swirl": 2.8, "stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			# Phase 2 Hero Absorption: Crisp golden pop shock shell at hit_time
			S.shell({
				"t0": 0.62, "t1": 0.90, "count": 1, "seed_off": 53,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 1.92, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.85, 1.85, 1.85],
				"c0": 3, "c1": 2, "hdr": 6.0, "turbulence": 0.28,
				"alpha_in": 0.04, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			# Anamorphic golden harvest chime lens flare
			S.burst({
				"t0": 0.62, "t1": 0.92, "count": 4, "seed_off": 67,
				"pos0": [0.0, 1.86, 0.0], "pos1": [0.0, 1.92, 0.0],
				"scale0": [2.2, 0.46, 1.0], "scale1": [3.1, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.06, "speed": 0.12,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Calligraphic golden absorption flourish ribbon
			S.ribbon({
				"t0": 0.62, "t1": 0.96, "count": 2, "seed_off": 83,
				"pos0": [0.0, 1.78, 0.0], "pos1": [0.0, 2.02, 0.0],
				"scale0": [0.42, 0.16, 0.42], "scale1": [1.85, 0.10, 1.85],
				"rot0": [0.16, 0.0, 0.0], "rot1": [0.16, 4.8, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.2, "spread": 0.24, "stretch": 0.58,
				"alpha_in": 0.05, "alpha_out": 0.54, "ease": S.EASE_OUT_CUBIC,
			}),
			# Radial spray of golden grace sparks bursting out on absorption
			S.burst({
				"t0": 0.64, "t1": 1.0, "count": 30, "seed_off": 113,
				"pos0": [0.0, 1.86, 0.0], "pos1": [0.0, 2.05, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.42, "speed": 5.6,
				"gravity": -2.2, "drag": 1.8, "stretch": 3.0,
				"life_min": 0.35, "life_max": 0.88,
			}),
			# Warm golden absorption light
			S.light({
				"t0": 0.04, "t1": 0.96, "seed_off": 197,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.92, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.6, "light_range": 9.2,
				"alpha_in": 0.16, "alpha_out": 0.58, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
