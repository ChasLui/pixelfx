extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/eyeball",
	"category": "critters",
	"theme": "Frenzied Flame Watching Eye",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.06,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frenzied"],
		"layers": [
			# Floating refractive amber-veined Frenzied sclera sphere
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 1.54, 0.0], "pos1": [0.0, 1.66, 0.0],
				"scale0": [0.60, 0.60, 0.60], "scale1": [0.70, 0.70, 0.70],
				"rot0": [0.0, -0.38, 0.0], "rot1": [0.0, 0.38, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.4, "turbulence": 0.42, "ease": S.EASE_PULSE,
			}),
			# Obsidian dark pupil & scorching madness iris core scanning slowly
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [0.0, 1.56, 0.20], "pos1": [0.0, 1.64, 0.20],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.35, 0.35, 0.35],
				"rot0": [0.0, -0.60, 0.0], "rot1": [0.0, 0.60, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 5.4, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_IN_OUT,
			}),
			# Twin dark-cored Frenzied chaos orbit ribbons wreathing the eye
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 31,
				"pos0": [0.0, 1.58, 0.0], "pos1": [0.0, 1.62, 0.0],
				"scale0": [0.96, 0.26, 0.96], "scale1": [1.08, 0.32, 1.08],
				"rot0": [0.52, 0.0, 0.35], "rot1": [0.52, 6.283, -0.35],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.2, "stretch": 0.58, "turbulence": 0.44,
				"dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			# Blazing 4-point Frenzied gaze flare searing across the pupil
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 43,
				"pos0": [0.0, 1.58, 0.30], "pos1": [0.0, 1.62, 0.30],
				"scale0": [0.52, 0.52, 0.52], "scale1": [0.20, 0.20, 0.20],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 6.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.10, "speed": 0.22, "gravity": 0.0, "drag": 1.8,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.88,
			}),
			# Crackling Frenzied Flame ember streaks venting off the sclera
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 59,
				"pos0": [0.0, 1.56, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.46,
				"hdr": 5.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.68, "speed": 2.4, "gravity": 1.35, "drag": 0.72,
				"swirl": 1.6, "stretch": 2.6, "life_min": 0.35, "life_max": 0.80,
			}),
			# Swirling chaos runes rising out of the madness haze
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 73,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 2.55, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.78, "speed": 1.2, "gravity": 0.65, "drag": 0.70,
				"swirl": 2.2, "turbulence": 0.45, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.88,
			}),
			# Billowing blackened madness smoke tendrils curling behind the orb
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 89,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.48, -0.22], "pos1": [0.0, 2.38, -0.35],
				"scale0": [0.44, 0.44, 0.44], "scale1": [0.98, 0.98, 0.98],
				"color": "#1E1208", "alpha_in": 0.16, "alpha_out": 0.52,
				"hdr": 0.50, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.48, "speed": 1.35, "gravity": 0.75, "drag": 0.65,
				"swirl": 1.8, "turbulence": 0.82, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.94,
			}),
			# Pulsing abyssal gaze sigil & seared fissures on the floor beneath
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.90, 1.0, 1.90], "scale1": [2.25, 1.0, 2.25],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.9, "style": S.DECAL_ABYSS, "ease": S.EASE_PULSE,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [1.35, 1.0, 1.35], "scale1": [1.65, 1.0, 1.65],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "style": S.DECAL_CRACKS, "ease": S.EASE_PULSE,
			}),
			# Flickering Frenzied Flame gaze light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [0.0, 1.60, 0.0], "pos1": [0.0, 1.60, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.8, "light_range": 8.6, "turbulence": 0.30,
				"ease": S.EASE_PULSE,
			}),
		],
	}
