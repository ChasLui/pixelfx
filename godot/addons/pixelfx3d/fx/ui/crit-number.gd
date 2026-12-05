extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/crit-number",
	"category": "ui",
	"theme": "Critical Riposte Gold-Crimson Pop",
	"duration": 1.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.08,
	"shake": 0.65,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#2B0608", "#CC1E1E", "#FFAA24", "#FFFBE0"],
		"layers": [
			S.shell({
				"t0": 0.0, "t1": 0.28, "seed_off": 11,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.6, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [1.6, 1.6, 1.6],
				"c0": 3, "c1": 2, "alpha_in": 0.03, "alpha_out": 0.58,
				"hdr": 6.8, "turbulence": 0.25, "ease": S.EASE_POP,
			}),
			S.beam({
				"t0": 0.01, "t1": 0.42, "seed_off": 29,
				"pos0": [-2.2, 1.55, 0.0], "pos1": [2.2, 1.55, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 6.2, "style": S.BEAM_LASER, "speed": 4.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.beam({
				"t0": 0.01, "t1": 0.42, "seed_off": 43,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [0.18, 1.0, 0.18], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.8, "style": S.BEAM_LASER, "speed": 4.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.0, "t1": 0.55, "seed_off": 7,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [3.2, 1.0, 3.2],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.62,
				"hdr": 4.8, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.38, "count": 5, "seed_off": 19,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.6, 0.0],
				"scale0": [2.8, 0.85, 1.0], "scale1": [3.8, 0.22, 1.0],
				"c0": 3, "c1": 2, "alpha_in": 0.03, "alpha_out": 0.58,
				"hdr": 7.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08,
				"speed": 0.12, "life_min": 0.65, "life_max": 1.0,
			}),
			S.solid({
				"t0": 0.02, "t1": 0.65, "count": 10, "seed_off": 61,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.1, 0.55, 0.1], "scale1": [0.06, 0.28, 0.06],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.42,
				"hdr": 5.2, "style": S.SOLID_BLADE, "dark_core": 1.0,
				"emit_mode": S.EMIT_RING, "spread": 0.48,
				"speed": 2.2, "drag": 2.2, "life_min": 0.55, "life_max": 0.95,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.02, "t1": 0.78, "count": 42, "seed_off": 83,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "alpha_in": 0.03, "alpha_out": 0.48,
				"hdr": 5.9, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.35,
				"speed": 6.6, "gravity": -3.2, "drag": 1.6,
				"stretch": 3.6, "life_min": 0.35, "life_max": 0.88,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.22, "t1": 1.0, "count": 20, "seed_off": 107,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 5.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.85,
				"speed": 2.2, "gravity": -1.5, "drag": 1.5,
				"life_min": 0.35, "life_max": 0.85,
			}),
			S.light({
				"t0": 0.0, "t1": 0.85, "seed_off": 137,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.65, 0.0],
				"c0": 3, "c1": 1, "hdr": 6.0, "light_range": 8.5,
				"turbulence": 0.3, "ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
