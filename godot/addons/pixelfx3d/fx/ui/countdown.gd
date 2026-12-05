extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/countdown",
	"category": "ui",
	"theme": "Arena Duel Rune Countdown",
	"duration": 3.1,
	"loop": false,
	"scale": 1.0,
	"hit_time": 2.40,
	"shake": 0.5,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0E1D45", "#2B78D4", "#8CE0FF", "#FFF6B8"],
		"layers": [
			S.ribbon({
				"t0": 0.0, "t1": 0.24, "seed_off": 11,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [1.5, 0.5, 1.5], "scale1": [0.72, 0.5, 0.72],
				"rot0": [1.57, 0.0, 0.0], "rot1": [1.57, 0.0, 2.2],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 4.4, "stretch": 0.6, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.25, "t1": 0.49, "seed_off": 29,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [1.5, 0.52, 1.5], "scale1": [0.72, 0.52, 0.72],
				"rot0": [1.57, 0.0, 2.2], "rot1": [1.57, 0.0, 4.4],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 5.0, "stretch": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.5, "t1": 0.74, "seed_off": 47,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [1.55, 0.55, 1.55], "scale1": [0.68, 0.55, 0.68],
				"rot0": [1.57, 0.0, 4.4], "rot1": [1.57, 0.0, 6.6],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.42,
				"hdr": 5.6, "stretch": 0.7, "ease": S.EASE_OUT_CUBIC,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.75, "count": 34, "seed_off": 67,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 5.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.05,
				"speed": 3.4, "swirl": 4.4, "drag": 0.8,
				"stretch": 2.6, "life_min": 0.25, "life_max": 0.6,
			}),
			S.shell({
				"t0": 0.74, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [2.85, 2.85, 2.85],
				"color": "#FFE26B", "alpha_in": 0.04, "alpha_out": 0.58,
				"hdr": 6.4, "turbulence": 0.22, "ease": S.EASE_POP,
			}),
			S.decal({
				"t0": 0.74, "t1": 1.0, "seed_off": 109,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.5, 1.0, 0.5], "scale1": [3.6, 1.0, 3.6],
				"color": "#FFE26B", "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 4.8, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.74, "t1": 1.0, "count": 46, "seed_off": 131,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"color": "#FFE26B", "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.45,
				"speed": 6.8, "drag": 1.6, "stretch": 3.4,
				"life_min": 0.35, "life_max": 0.9,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 157,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.2, "light_range": 9.0,
				"turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
		],
	}
