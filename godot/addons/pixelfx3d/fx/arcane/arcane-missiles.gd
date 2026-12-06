extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/arcane-missiles",
	"category": "arcane",
	"theme": "Carian Stars of Ruin",
	"duration": 1.75,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.12,
	"shake": 0.24,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["carian"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.58, "seed_off": 13,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [2.1, 1.0, 2.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 3.4, "style": S.DECAL_RUNE,
			}),
			S.shell({
				"t0": 0.0, "t1": 0.28, "seed_off": 29,
				"pos0": [0.45, 1.35, 0.0], "pos1": [0.45, 1.35, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.68, 0.68, 0.68],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.5,
				"hdr": 4.8, "turbulence": 0.25, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.12, "t1": 0.72, "count": 3, "seed_off": 41,
				"pos0": [0.5, 1.35, 0.0], "pos1": [4.1, 1.15, 0.0],
				"scale0": [0.7, 0.34, 0.7], "scale1": [1.65, 0.48, 1.65],
				"rot0": [0.4, -0.8, 0.3], "rot1": [-0.3, 1.8, -0.3],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 4.2, "stretch": 0.55, "turbulence": 0.3,
			}),
			S.solid({
				"t0": 0.14, "t1": 0.72, "count": 7, "seed_off": 59,
				"pos0": [0.45, 1.35, 0.0], "pos1": [4.2, 1.15, 0.0],
				"scale0": [0.18, 0.52, 0.18], "scale1": [0.12, 0.38, 0.12],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.22,
				"hdr": 4.4, "style": S.SOLID_CRYSTAL, "emit_mode": S.EMIT_CONE,
				"spread": 0.55, "speed": 4.6, "gravity": -0.4, "drag": 0.25,
				"swirl": 2.6, "life_min": 0.55, "life_max": 0.95,
			}),
			S.stream({
				"t0": 0.14, "t1": 0.76, "count": 24, "seed_off": 73,
				"pos0": [0.5, 1.35, 0.0], "pos1": [4.2, 1.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.4,
				"hdr": 4.0, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_LINE,
				"spread": 0.55, "speed": 5.8, "swirl": 3.4, "stretch": 2.8,
				"life_min": 0.35, "life_max": 0.75,
			}),
			S.stream({
				"t0": 0.12, "t1": 0.82, "count": 10, "seed_off": 83,
				"pos0": [0.55, 1.35, 0.0], "pos1": [4.1, 1.25, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_LINE,
				"spread": 0.65, "speed": 1.8, "swirl": 2.2, "stretch": 0.0,
				"life_min": 0.4, "life_max": 0.88,
			}),
			S.shell({
				"t0": 0.56, "t1": 0.88, "seed_off": 89,
				"pos0": [4.2, 1.15, 0.0], "pos1": [4.2, 1.15, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.85, 1.85, 1.85],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 5.4, "style": 1, "turbulence": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.58, "t1": 0.96, "seed_off": 103,
				"pos0": [4.2, 0.03, 0.0], "pos1": [4.2, 0.03, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [2.8, 1.0, 2.8],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 4.4, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.58, "t1": 1.0, "count": 16, "seed_off": 127,
				"pos0": [4.2, 1.15, 0.0], "pos1": [4.2, 1.4, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.35, "speed": 4.4, "gravity": -3.0, "drag": 1.8,
				"stretch": 0.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.05, "t1": 0.95, "seed_off": 149,
				"pos0": [0.6, 1.35, 0.0], "pos1": [4.2, 1.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 5.2, "light_range": 9.0, "ease": S.EASE_PULSE,
			}),
		],
	}
