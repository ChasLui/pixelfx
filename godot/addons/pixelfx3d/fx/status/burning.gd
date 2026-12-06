extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/burning",
	"category": "status",
	"theme": "Giant's Flame Engulf",
	"duration": 1.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": 0.1,
	"shake": 0.15,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 13,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [1.15, 1.0, 1.15], "scale1": [1.55, 1.0, 1.55],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.3, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.15, "alpha_out": 0.35,
				"hdr": 3.4, "style": S.DECAL_CRACKS, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 29,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 1.88, 0.0],
				"scale0": [0.62, 1.0, 0.62], "scale1": [0.78, 1.0, 0.78],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.6, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.3,
				"hdr": 4.4, "style": S.BEAM_FLAME, "spread": 0.18,
				"speed": 4.4, "swirl": 2.9, "turbulence": 0.45,
			}),
			S.shell({
				"t0": 0.0, "t1": 0.54, "seed_off": 41,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.48, 0.82, 0.48], "scale1": [0.96, 1.24, 0.96],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.2, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.52,
				"hdr": 4.3, "turbulence": 0.55, "ease": S.EASE_PULSE,
			}),
			S.shell({
				"t0": 0.5, "t1": 1.0, "seed_off": 59,
				"pos0": [0.0, 1.04, 0.0], "pos1": [0.0, 1.12, 0.0],
				"scale0": [0.46, 0.8, 0.46], "scale1": [0.92, 1.2, 0.92],
				"rot0": [0.0, 1.4, 0.0], "rot1": [0.0, 3.6, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.52,
				"hdr": 4.1, "turbulence": 0.5, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 73,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.80, 0.80, 0.80],
				"color": "#18100E", "alpha_in": 0.2, "alpha_out": 0.55,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.62,
				"speed": 1.5, "gravity": 1.9, "drag": 0.9,
				"swirl": 1.2, "turbulence": 0.6,
				"life_min": 0.4, "life_max": 0.9,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 83,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "alpha_in": 0.10, "alpha_out": 0.45,
				"hdr": 3.2, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_HELIX, "spread": 0.72,
				"speed": 2.2, "gravity": 2.2, "drag": 0.75,
				"swirl": 2.8, "turbulence": 0.5,
				"life_min": 0.4, "life_max": 0.9,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 97,
				"pos0": [0.0, 0.28, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.9, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_HELIX, "spread": 0.68,
				"speed": 2.7, "gravity": 2.5, "drag": 0.7,
				"swirl": 2.4, "turbulence": 0.45, "stretch": 2.3,
				"life_min": 0.35, "life_max": 0.85,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 1.12, 0.0], "pos1": [0.0, 1.18, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.3, "light_range": 6.8,
				"turbulence": 0.55, "ease": S.EASE_PULSE,
			}),
		],
	}
