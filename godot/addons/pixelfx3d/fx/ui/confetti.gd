extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/confetti",
	"category": "ui",
	"theme": "Erdtree Golden Petal Cascade",
	"duration": 3.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.62,
	"shake": 0.1,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#4A2218", "#D47E3A", "#F7D06B", "#FFF8DE"],
		"layers": [
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 0.95, "count": 50, "seed_off": 11,
				"pos0": [-0.65, 0.65, 0.0], "pos1": [-0.25, 2.55, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.12, 0.12, 0.12],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 1.35, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CONE, "spread": 0.95,
				"speed": 4.9, "gravity": -2.2, "drag": 1.85,
				"swirl": 1.4, "turbulence": 0.85,
				"life_min": 0.58, "life_max": 1.0,
			}),
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.14, "t1": 1.0, "count": 50, "seed_off": 37,
				"pos0": [0.65, 0.65, 0.0], "pos1": [0.25, 2.6, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.12, 0.12, 0.12],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 1.45, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CONE, "spread": 0.95,
				"speed": 5.1, "gravity": -2.1, "drag": 1.85,
				"swirl": -1.4, "turbulence": 0.85,
				"life_min": 0.58, "life_max": 1.0,
			}),
			S.ribbon({
				"t0": 0.02, "t1": 0.56, "count": 3, "seed_off": 59,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.4, 0.45, 0.4], "scale1": [1.65, 0.55, 1.65],
				"rot0": [0.35, 0.0, 0.2], "rot1": [-0.25, 4.8, -0.2],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 3.8, "spread": 0.45, "stretch": 0.7,
				"turbulence": 0.4, "ease": S.EASE_OUT_CUBIC,
			}),
			S.shell({
				"t0": 0.0, "t1": 0.26, "seed_off": 83,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.35, 1.35, 1.35],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 4.6, "turbulence": 0.2, "ease": S.EASE_POP,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.16, "t1": 1.0, "count": 36, "seed_off": 109,
				"pos0": [0.0, 2.8, 0.0], "pos1": [0.0, 0.25, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 2.2,
				"speed": 0.85, "gravity": -0.9, "drag": 1.4,
				"swirl": 0.9, "turbulence": 0.6,
				"life_min": 0.45, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.0, "t1": 0.85, "seed_off": 139,
				"pos0": [0.0, 1.5, 0.0], "pos1": [0.0, 1.8, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "light_range": 7.5,
				"turbulence": 0.2, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
