extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/fish-school",
	"category": "critters",
	"theme": "Siofra Ancestral Spirit Shoal",
	"duration": 4.8,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			# Tight 3D orbital school of streamlined spectral Siofra fish
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 11,
				"pos0": [0.0, 1.14, 0.0], "pos1": [0.0, 1.28, 0.0],
				"scale0": [0.38, 0.12, 0.14], "scale1": [0.35, 0.12, 0.14],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.283, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.6, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.70, "speed": 3.0, "swirl": 2.7, "turbulence": 0.55,
				"ease": S.EASE_LINEAR,
			}),
			# Subtle rising astral water-current column anchoring the shoal vortex
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.82, 1.0, 0.82], "scale1": [1.35, 1.0, 1.35],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.283, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 1.6, "style": S.BEAM_WATER, "speed": 2.4,
				"swirl": 2.8, "turbulence": 0.35, "ease": S.EASE_LINEAR,
			}),
			# Flowing luminous aquatic slipstream ribbons weaving through the shoal
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 37,
				"pos0": [0.0, 1.18, 0.0], "pos1": [0.0, 1.22, 0.0],
				"scale0": [1.85, 0.34, 1.85], "scale1": [1.96, 0.38, 1.96],
				"rot0": [0.12, 0.0, 0.08], "rot1": [0.12, 6.283, 0.08],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.2, "stretch": 0.64, "turbulence": 0.44, "ease": S.EASE_LINEAR,
			}),
			# Rising iridescent spectral bubbles drifting up from the swimming shoal
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 53,
				"pos0": [0.0, 0.82, 0.0], "pos1": [0.0, 2.55, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 3.8, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 1.78, "speed": 1.3, "gravity": 1.50, "drag": 0.65,
				"swirl": 1.5, "turbulence": 0.58, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.92,
			}),
			# Shimmering fin & scale glint streaks darting along the orbital current
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 67,
				"pos0": [0.0, 1.18, 0.0], "pos1": [0.0, 1.22, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.5, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.72, "speed": 3.0, "gravity": 0.0, "drag": 0.52,
				"swirl": 2.9, "stretch": 2.6, "life_min": 0.35, "life_max": 0.80,
			}),
			# Starlight scale-glint flares sparkling across the shoal
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 83,
				"pos0": [0.0, 1.18, 0.0], "pos1": [0.0, 1.36, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.46,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.65, "speed": 2.2, "gravity": 0.20, "drag": 0.65,
				"swirl": 2.6, "turbulence": 0.45, "stretch": 1.0,
				"life_min": 0.36, "life_max": 0.80,
			}),
			# Ethereal underwater mist drifting softly around the shoal
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.50, 0.50, 0.50], "scale1": [1.18, 1.18, 1.18],
				"color": "#102840", "alpha_in": 0.16, "alpha_out": 0.54,
				"hdr": 0.48, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 1.55, "speed": 0.85, "gravity": 0.40, "drag": 0.85,
				"swirl": 1.6, "turbulence": 0.50, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.95,
			}),
			# Concentric caustic water ripples shimmering on the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 113,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.70, 1.0, 2.70], "scale1": [3.40, 1.0, 3.40],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.7, "style": S.DECAL_RIPPLE, "ease": S.EASE_PULSE,
			}),
			# Ethereal Siofra underwater Glintstone light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 131,
				"pos0": [0.0, 1.24, 0.0], "pos1": [0.0, 1.24, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.6, "light_range": 8.4, "turbulence": 0.16,
				"ease": S.EASE_PULSE,
			}),
		],
	}
