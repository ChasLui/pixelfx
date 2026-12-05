extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/diamond-wipe",
	"category": "transitions",
	"theme": "Obsidian-Gold Faceted Portal",
	"duration": 2.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.98,
	"shake": 0.2,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#09070F", "#382914", "#D9A83E", "#FFF8DC"],
		"layers": [
			S.solid({
				"t0": 0.0, "t1": 0.54, "count": 20, "seed_off": 13,
				"pos0": [-2.4, 1.45, 0.0], "pos1": [2.4, 1.45, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.68, 0.95, 0.68],
				"rot0": [0.0, 0.0, 0.785], "rot1": [0.0, 1.57, 0.785],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.2,
				"hdr": 3.8, "style": S.SOLID_CRYSTAL, "dark_core": 1.0,
				"emit_mode": S.EMIT_LINE, "spread": 1.25,
				"speed": 0.4, "drag": 1.2, "life_min": 0.7, "life_max": 1.0,
			}),
			S.ribbon({
				"t0": 0.04, "t1": 0.56, "count": 2, "seed_off": 31,
				"pos0": [-1.8, 1.45, 0.0], "pos1": [1.8, 1.45, 0.0],
				"scale0": [1.4, 1.3, 1.4], "scale1": [2.9, 1.5, 2.9],
				"rot0": [0.0, 0.0, 0.785], "rot1": [0.0, 0.0, 2.356],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 4.8, "stretch": 0.6, "dark_core": 0.8, "ease": S.EASE_IN_OUT,
			}),
			S.shell({
				"t0": 0.44, "t1": 0.6, "seed_off": 53,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.5, 0.5, 0.5], "scale1": [2.6, 2.0, 2.6],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 5.4, "turbulence": 0.16, "ease": S.EASE_POP,
			}),
			S.solid({
				"t0": 0.5, "t1": 0.98, "count": 20, "seed_off": 73,
				"pos0": [-2.4, 1.45, 0.0], "pos1": [2.4, 1.45, 0.0],
				"scale0": [0.68, 0.95, 0.68], "scale1": [0.06, 0.06, 0.06],
				"rot0": [0.0, 1.57, 0.785], "rot1": [0.0, 3.14, 0.785],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 4.4, "style": S.SOLID_CRYSTAL, "dark_core": 0.9,
				"emit_mode": S.EMIT_LINE, "spread": 1.25,
				"speed": 0.5, "drag": 1.0, "life_min": 0.65, "life_max": 1.0,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.08, "t1": 0.96, "count": 40, "seed_off": 97,
				"pos0": [-2.2, 1.45, 0.0], "pos1": [2.2, 1.45, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_LINE, "spread": 1.45,
				"speed": 1.6, "drag": 1.4, "turbulence": 0.25,
				"life_min": 0.3, "life_max": 0.75,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.4, "light_range": 9.0,
				"turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
		],
	}
