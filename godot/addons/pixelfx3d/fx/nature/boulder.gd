extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/boulder",
	"category": "nature",
	"theme": "Stone of Gurranq Hurled Boulder",
	"duration": 2.3,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.82,
	"shake": 0.42,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["earth"],
		"layers": [
			# Phase 1: spinning sculpted basalt boulder with glowing fissures arcing forward (+X)
			S.solid({
				"t0": 0.0, "t1": 0.32, "count": 1, "seed_off": 19,
				"pos0": [-1.2, 2.35, 0.0], "pos1": [2.2, 0.25, 0.0],
				"scale0": [0.78, 0.74, 0.78], "scale1": [0.85, 0.80, 0.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.6, 1.2, -5.2],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.03,
				"hdr": 1.85, "style": S.SOLID_ROCK, "ease": S.EASE_IN_QUAD,
			}),
			# Trailing grit & dust shedding off the flying rock
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 0.32, "count": 16, "seed_off": 37,
				"pos0": [-1.0, 2.2, 0.0], "pos1": [1.8, 0.65, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [0.85, 0.85, 0.85],
				"c0": 2, "c1": 0, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_LINE, "spread": 0.3, "speed": 1.2,
				"gravity": -1.5, "drag": 1.5, "turbulence": 0.35,
				"life_min": 0.4, "life_max": 0.85,
			}),
			# Phase 2: violent white-amber impact flash on smash
			S.shell({
				"t0": 0.3, "t1": 0.44,
				"pos0": [2.2, 0.35, 0.0], "pos1": [2.35, 0.35, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [2.35, 1.65, 2.35],
				"c0": 3, "c1": 2, "color": "#FFD27A",
				"alpha_in": 0.04, "alpha_out": 0.72,
				"hdr": 5.0, "turbulence": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			# Shattered radial molten basalt impact crater cracks + impact flare
			S.decal({
				"t0": 0.31, "t1": 0.96,
				"pos0": [2.2, 0.03, 0.0], "pos1": [2.2, 0.03, 0.0],
				"scale0": [0.65, 1.0, 0.65], "scale1": [4.2, 1.0, 4.2],
				"c0": 2, "c1": 1, "color": "#FF8828",
				"alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.30, "t1": 0.46, "count": 4, "seed_off": 59,
				"pos0": [2.2, 0.45, 0.0], "pos1": [2.4, 0.65, 0.0],
				"scale0": [1.85, 0.65, 1.0], "scale1": [0.22, 0.10, 0.22],
				"c0": 3, "c1": 2, "color": "#FFC864",
				"alpha_in": 0.04, "alpha_out": 0.65,
				"hdr": 6.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.28, "speed": 0.7,
				"ease": S.EASE_POP, "life_min": 0.55, "life_max": 1.0,
			}),
			# Phase 3: heavy tumbling basalt boulder chunks blasting forward & outward
			S.solid({
				"t0": 0.31, "t1": 0.96, "count": 22, "seed_off": 73,
				"pos0": [2.2, 0.35, 0.0], "pos1": [4.4, 0.85, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.1, 0.1, 0.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [5.6, 4.4, 6.2],
				"c0": 1, "c1": 2, "alpha_in": 0.03, "alpha_out": 0.3,
				"hdr": 1.65, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_CONE, "spread": 0.72, "speed": 6.8,
				"gravity": -13.5, "drag": 0.9, "life_min": 0.6, "life_max": 1.0,
			}),
			# Flint-like amber sparks flying off the crushed rock
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.31, "t1": 0.68, "count": 28, "seed_off": 103,
				"pos0": [2.2, 0.3, 0.0], "pos1": [3.8, 1.2, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "color": "#FFB84A",
				"alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 4.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.78, "speed": 7.5,
				"gravity": -10.0, "drag": 1.4, "stretch": 2.8,
				"life_min": 0.4, "life_max": 0.9,
			}),
			# Billowing earthy dust cloud rolling outward from the smash
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.31, "t1": 1.0, "count": 32, "seed_off": 139,
				"pos0": [2.2, 0.32, 0.0], "pos1": [3.8, 0.85, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.8, 1.8, 1.8],
				"c0": 2, "c1": 0, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 0.65, "speed": 3.8,
				"gravity": -0.3, "drag": 1.9, "turbulence": 0.48,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Impact flint flash light
			S.light({
				"t0": 0.3, "t1": 0.64,
				"pos0": [2.2, 0.65, 0.0], "pos1": [2.4, 0.65, 0.0],
				"c0": 3, "c1": 2, "color": "#FFB44C",
				"alpha_in": 0.04, "alpha_out": 0.68,
				"hdr": 5.0, "turbulence": 0.15, "light_range": 8.5,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
