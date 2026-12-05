extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/necro-skulls",
	"category": "shadow",
	"theme": "Ancient Death Rancor Skulls",
	"duration": 3.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["spirit_ash"],
		"layers": [
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 1.68, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [0.46, 1.0, 0.46],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "style": S.BEAM_FLAME, "swirl": 2.8, "ease": S.EASE_PULSE,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.65, 0.0],
				"scale0": [0.28, 0.48, 0.28], "scale1": [0.30, 0.52, 0.30],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.4, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_PULSE,
			}),
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 5, "seed_off": 43,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.26, 0.30, 0.26], "scale1": [0.26, 0.30, 0.26],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.4, "style": S.SOLID_DARK_CORE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.38, "speed": 0.4, "swirl": 2.4, "dark_core": 1.0,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 61,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [1.40, 0.34, 1.40], "scale1": [1.40, 0.34, 1.40],
				"rot0": [0.35, 0.0, 0.2], "rot1": [0.35, 6.28, 0.2],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.2, "stretch": 0.55, "dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 79,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.5, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.72, 0.72, 0.72],
				"c0": 0, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.5,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.36, "speed": 0.6, "gravity": 0.45, "swirl": 2.2,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 89,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 0, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 1.5, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.38, "speed": 0.7, "gravity": 0.6, "swirl": 2.4,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.3, 1.0, 2.3], "scale1": [2.3, 1.0, 2.3],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.DECAL_ABYSS, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 113,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 2.1, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 3.8, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_HELIX,
				"spread": 0.95, "speed": 0.9, "gravity": 0.9, "swirl": 2.0,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 127,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.45, "speed": 0.5, "swirl": -2.2, "stretch": 0.0,
				"life_min": 0.48, "life_max": 0.94,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 139,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "light_range": 8.5, "turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
		],
	}
