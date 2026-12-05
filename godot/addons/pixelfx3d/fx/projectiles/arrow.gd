extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/arrow",
	"category": "projectiles",
	"theme": "Radahn Golden Greatarrow",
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
		"palette": ["#2A1D12", "#9A723A", "#F6D47A", "#FFFDF0"],
		"layers": [
			# Gleaming golden-steel Greatarrow broadhead oriented along +X
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.78, 0.0, 0.0], "pos1": [0.78, 0.0, 0.0],
				"scale0": [0.15, 0.48, 0.15], "scale1": [0.15, 0.48, 0.15],
				"rot0": [0.0, 0.0, -1.5708], "rot1": [0.0, 0.0, -1.5708],
				"c0": 2, "c1": 3, "hdr": 4.0, "style": S.SOLID_BLADE,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Razor specular star-glint burning at the broadhead tip
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 19,
				"pos0": [0.92, 0.0, 0.0], "pos1": [0.95, 0.0, 0.0],
				"scale0": [0.68, 0.34, 1.0], "scale1": [0.14, 0.08, 0.14],
				"c0": 3, "c1": 2, "hdr": 6.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.05, "speed": 0.3,
				"stretch": 1.0, "life_min": 0.40, "life_max": 0.80,
			}),
			# Greatarrow incandescent golden shaft & slipstream core
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [-1.35, 0.0, 0.0], "pos1": [0.72, 0.0, 0.0],
				"scale0": [0.08, 1.0, 0.08], "scale1": [0.068, 1.0, 0.068],
				"c0": 1, "c1": 3, "hdr": 4.8, "style": S.BEAM_LASER,
				"speed": 7.0, "swirl": 1.0, "turbulence": 0.08,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Twin aerodynamic bow-wave shock ribbons peeling off the broadhead
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 47,
				"pos0": [0.38, 0.0, 0.0], "pos1": [0.22, 0.0, 0.0],
				"scale0": [0.46, 0.30, 0.46], "scale1": [0.64, 0.26, 0.64],
				"rot0": [0.0, -1.57, 1.5708], "rot1": [0.0, 1.57, 1.5708],
				"c0": 2, "c1": 3, "hdr": 3.8, "stretch": 0.56, "turbulence": 0.12,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			# Spiraling gilded fletching vortex cone trailing behind the shaft
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 71,
				"pos0": [-2.55, 0.0, 0.0], "pos1": [-0.85, 0.0, 0.0],
				"scale0": [0.28, 1.0, 0.28], "scale1": [0.08, 1.0, 0.08],
				"c0": 1, "c1": 2, "hdr": 2.8, "style": S.BEAM_TORNADO,
				"speed": 7.5, "swirl": 4.8, "turbulence": 0.22,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			# Air-shear wind streaks peeling sharply backward from the broadhead
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 97,
				"pos0": [0.68, 0.0, 0.0], "pos1": [-1.55, 0.0, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.035, 0.035, 0.035],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.24, "speed": 6.2,
				"gravity": 0.0, "drag": 0.6, "swirl": 2.4, "turbulence": 0.16,
				"stretch": 3.6, "life_min": 0.30, "life_max": 0.65,
			}),
			# Gilded Grace dust & micro-runes swirling off the fletching
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 113,
				"pos0": [-0.95, 0.0, 0.0], "pos1": [-2.55, 0.0, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 1, "hdr": 3.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_HELIX, "spread": 0.20, "speed": 3.2,
				"swirl": 4.2, "turbulence": 0.25, "stretch": 1.0,
				"life_min": 0.35, "life_max": 0.80,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 131,
				"pos0": [-0.45, 0.0, 0.0], "pos1": [-2.20, 0.0, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.035, 0.035, 0.035],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_LINE, "spread": 0.22, "speed": 2.4,
				"swirl": 2.5, "stretch": 1.0, "life_min": 0.35, "life_max": 0.78,
			}),
			# Broadhead golden dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.50, 0.0, 0.0], "pos1": [0.50, 0.0, 0.0],
				"c0": 3, "c1": 2, "hdr": 3.6, "light_range": 5.8,
				"ease": S.EASE_LINEAR, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
