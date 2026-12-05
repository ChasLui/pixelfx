extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/arrow",
	"category": "projectiles",
	"theme": "greatbow_gold",
	"duration": 0.6,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 1.1,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#2E2014", "#8E6B38", "#F2CF78", "#FFFBE6"],
		"layers": [
			# Gleaming golden-steel broadhead oriented along +X
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.75, 0.0, 0.0], "pos1": [0.75, 0.0, 0.0],
				"scale0": [0.14, 0.44, 0.14], "scale1": [0.14, 0.44, 0.14],
				"rot0": [0.0, 0.0, -1.5708], "rot1": [0.0, 0.0, -1.5708],
				"c0": 2, "c1": 3, "hdr": 3.4, "style": S.SOLID_BLADE,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Greatarrow incandescent shaft & slipstream core
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [-1.25, 0.0, 0.0], "pos1": [0.68, 0.0, 0.0],
				"scale0": [0.075, 1.0, 0.075], "scale1": [0.065, 1.0, 0.065],
				"c0": 1, "c1": 3, "hdr": 4.2, "style": S.BEAM_LASER,
				"speed": 6.5, "swirl": 0.8, "turbulence": 0.08,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Aerodynamic bow-wave shock crescent peeling off the broadhead
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 47,
				"pos0": [0.35, 0.0, 0.0], "pos1": [0.22, 0.0, 0.0],
				"scale0": [0.42, 0.28, 0.42], "scale1": [0.56, 0.24, 0.56],
				"rot0": [0.0, -1.57, 1.5708], "rot1": [0.0, 1.57, 1.5708],
				"c0": 2, "c1": 3, "hdr": 3.2, "stretch": 0.55, "turbulence": 0.12,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_LINEAR,
			}),
			# Crimson-gold fletching wake cone trailing behind shaft
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 71,
				"pos0": [-2.35, 0.0, 0.0], "pos1": [-0.85, 0.0, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [0.07, 1.0, 0.07],
				"c0": 0, "c1": 2, "hdr": 2.4, "style": S.BEAM_TORNADO,
				"speed": 7.0, "swirl": 4.5, "turbulence": 0.22,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_LINEAR,
			}),
			# Air-shear wind streaks peeling backward from broadhead
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 97,
				"pos0": [0.65, 0.0, 0.0], "pos1": [-1.4, 0.0, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 3.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.22, "speed": 5.8,
				"gravity": 0.0, "drag": 0.6, "swirl": 2.2, "turbulence": 0.15,
				"stretch": 3.6, "life_min": 0.3, "life_max": 0.65,
			}),
			# Faint gilded dust swirling off the fletching
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 131,
				"pos0": [-0.95, 0.0, 0.0], "pos1": [-2.4, 0.0, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.02, 0.02, 0.02],
				"c0": 2, "c1": 1, "hdr": 3.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_HELIX, "spread": 0.18, "speed": 3.0,
				"swirl": 4.0, "turbulence": 0.25, "life_min": 0.35, "life_max": 0.8,
			}),
			# Broadhead golden glint flare & dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.45, 0.0, 0.0], "pos1": [0.45, 0.0, 0.0],
				"c0": 2, "c1": 3, "hdr": 2.8, "light_range": 4.8,
				"ease": S.EASE_LINEAR, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
