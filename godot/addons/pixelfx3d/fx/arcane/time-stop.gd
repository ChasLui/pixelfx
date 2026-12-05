extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "arcane/time-stop",
	"category": "arcane",
	"theme": "Astral Chrono-Stasis Dome",
	"duration": 3.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 2.60,
	"shake": 0.34,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0D0B1F", "#3B47A6", "#DFC06E", "#F8F6FF"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.74, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [4.5, 1.0, 4.5],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.85, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.2,
				"hdr": 3.8, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.06, "t1": 0.76, "seed_off": 23,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [3.8, 1.0, 3.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -1.2, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.22,
				"hdr": 3.2, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_CUBIC,
			}),
			S.shell({
				"t0": 0.05, "t1": 0.75, "seed_off": 41,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [3.5, 3.1, 3.5],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.18,
				"hdr": 3.6, "style": 1, "turbulence": 0.12, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.04, "t1": 0.68, "seed_off": 59,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [2.2, 0.42, 2.2], "scale1": [2.6, 0.42, 2.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 4.4, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.22,
				"hdr": 4.4, "stretch": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			S.stream({
				"t0": 0.16, "t1": 0.74, "count": 18, "seed_off": 73,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.14, 0.14, 0.14],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.2,
				"hdr": 4.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 2.4, "speed": 0.18, "gravity": 0.0, "drag": 4.0,
				"stretch": 0.0, "life_min": 0.65, "life_max": 1.0,
			}),
			S.stream({
				"t0": 0.12, "t1": 0.76, "count": 12, "seed_off": 83,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.16, 0.16, 0.16],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.22,
				"hdr": 4.0, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 2.2, "speed": 0.12, "gravity": 0.0, "swirl": 0.35,
				"stretch": 0.0, "life_min": 0.65, "life_max": 1.0,
			}),
			S.decal({
				"t0": 0.64, "t1": 0.92, "seed_off": 97,
				"pos0": [0.0, 0.038, 0.0], "pos1": [0.0, 0.038, 0.0],
				"scale0": [1.6, 1.0, 1.6], "scale1": [3.8, 1.0, 3.8],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 5.0, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_QUAD,
			}),
			S.solid({
				"t0": 0.70, "t1": 1.0, "count": 16, "seed_off": 113,
				"pos0": [0.0, 1.4, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.2, 0.48, 0.2], "scale1": [0.1, 0.22, 0.1],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.4,
				"hdr": 4.6, "style": S.SOLID_CRYSTAL, "emit_mode": S.EMIT_SPHERE,
				"spread": 2.1, "speed": 3.6, "gravity": -8.5, "drag": 1.2,
			}),
			S.burst({
				"t0": 0.70, "t1": 1.0, "count": 24, "seed_off": 131,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.2, "style": S.PARTICLE_FROST, "emit_mode": S.EMIT_SPHERE,
				"spread": 1.8, "speed": 4.8, "gravity": -3.0, "drag": 1.8,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.light({
				"t0": 0.04, "t1": 0.94, "seed_off": 157,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.4,
				"hdr": 5.2, "light_range": 11.5, "ease": S.EASE_PULSE,
			}),
		],
	}
