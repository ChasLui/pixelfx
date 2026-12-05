extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/soul-drain",
	"category": "shadow",
	"theme": "Obsidian Vessel Soul Siphon",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["void_gravity"],
		"layers": [
			S.solid({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.35, 1.18, 0.0], "pos1": [0.35, 1.18, 0.0],
				"scale0": [0.34, 0.70, 0.34], "scale1": [0.38, 0.76, 0.38],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.28, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.6, "style": S.SOLID_CRYSTAL, "dark_core": 1.0,
				"ease": S.EASE_PULSE,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.35, 1.18, 0.0], "pos1": [0.35, 1.18, 0.0],
				"scale0": [0.40, 0.40, 0.40], "scale1": [0.70, 0.70, 0.70],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.0, "turbulence": 0.32, "ease": S.EASE_PULSE,
			}),
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [4.0, 1.25, 0.0], "pos1": [0.35, 1.18, 0.0],
				"scale0": [0.68, 1.0, 0.68], "scale1": [0.22, 1.0, 0.22],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.2, "style": S.BEAM_TORNADO, "swirl": 4.4, "ease": S.EASE_PULSE,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.35, 1.18, 0.0], "pos1": [0.35, 1.18, 0.0],
				"scale0": [0.98, 0.34, 0.98], "scale1": [0.98, 0.34, 0.98],
				"rot0": [0.38, 0.0, 0.24], "rot1": [0.38, 6.28, 0.24],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "stretch": 0.52, "dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 61,
				"pos0": [4.0, 1.25, 0.0], "pos1": [0.35, 1.18, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.05, 0.05, 0.05],
				"color": "#CFE6FF", "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 4.4, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_LINE,
				"spread": 0.52, "speed": 4.2, "swirl": 2.6, "stretch": 1.0,
				"life_min": 0.4, "life_max": 0.85,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 79,
				"pos0": [4.0, 1.25, 0.0], "pos1": [0.35, 1.18, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 4.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_LINE,
				"spread": 0.45, "speed": 5.6, "swirl": 3.0, "stretch": 3.0,
				"life_min": 0.35, "life_max": 0.78,
			}),
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 89,
				"pos0": [0.35, 1.18, 0.0], "pos1": [0.35, 1.18, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.14, 0.14, 0.14],
				"c0": 0, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 0.38, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_IMPLODE,
				"spread": 1.65, "speed": 1.8, "swirl": 2.8, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.9,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 93,
				"pos0": [0.35, 1.18, 0.0], "pos1": [0.35, 1.18, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.92, "speed": 0.5, "swirl": 2.4, "stretch": 0.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [4.0, 1.25, 0.0], "pos1": [4.0, 1.25, 0.0],
				"scale0": [0.50, 0.72, 0.50], "scale1": [0.62, 0.82, 0.62],
				"color": "#98CED4", "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "turbulence": 0.5, "ease": S.EASE_PULSE,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.35, 0.025, 0.0], "pos1": [0.35, 0.025, 0.0],
				"scale0": [2.1, 1.0, 2.1], "scale1": [2.1, 1.0, 2.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.DECAL_ABYSS, "ease": S.EASE_LINEAR,
			}),
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 139,
				"pos0": [0.35, 1.2, 0.0], "pos1": [0.35, 1.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.4, "light_range": 9.0, "turbulence": 0.25, "ease": S.EASE_PULSE,
			}),
		],
	}
