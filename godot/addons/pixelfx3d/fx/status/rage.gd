extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/rage",
	"category": "status",
	"theme": "Frenzied Bloodboil Fury",
	"duration": 1.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": 0.12,
	"shake": 0.25,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#260506", "#B81C0E", "#FF7E1A", "#FFF7B8"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [1.18, 1.0, 1.18], "scale1": [1.82, 1.0, 1.82],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.35,
				"hdr": 3.9, "style": S.DECAL_CRACKS, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 29,
				"pos0": [0.0, 0.06, 0.0], "pos1": [0.0, 2.28, 0.0],
				"scale0": [0.68, 1.0, 0.68], "scale1": [0.96, 1.0, 0.96],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.8, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.32,
				"hdr": 4.9, "style": S.BEAM_FLAME, "spread": 0.16,
				"speed": 5.6, "swirl": 3.5, "turbulence": 0.55,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 47,
				"pos0": [0.0, 1.04, 0.0], "pos1": [0.0, 1.12, 0.0],
				"scale0": [0.52, 0.85, 0.52], "scale1": [1.14, 1.34, 1.14],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.0, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.4, "turbulence": 0.65, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 67,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 1.88, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 5.3, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.84,
				"speed": 3.9, "gravity": 1.6, "drag": 0.6,
				"swirl": 5.2, "turbulence": 0.35, "stretch": 2.8,
				"life_min": 0.3, "life_max": 0.78,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.08, "t1": 0.78, "count": 22, "seed_off": 89,
				"pos0": [0.0, 1.75, 0.0], "pos1": [0.0, 2.58, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.5,
				"hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.72,
				"speed": 4.6, "gravity": 0.8, "drag": 1.4,
				"stretch": 3.2, "life_min": 0.35, "life_max": 0.85,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 113,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.68, 0.68, 0.68],
				"c0": 1, "c1": 0, "alpha_in": 0.18, "alpha_out": 0.55,
				"hdr": 0.52, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.68,
				"speed": 1.8, "gravity": 2.4, "drag": 0.9,
				"swirl": 1.8, "turbulence": 0.55,
				"life_min": 0.35, "life_max": 0.82,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.6, "light_range": 7.0,
				"turbulence": 0.5, "ease": S.EASE_PULSE,
			}),
		],
	}
