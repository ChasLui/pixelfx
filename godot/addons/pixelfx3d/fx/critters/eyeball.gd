extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/eyeball",
	"category": "critters",
	"theme": "frenzied-watching-eye",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.04,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frenzied"],
		"layers": [
			# Floating ominous translucent golden-veined sclera sphere
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 1.54, 0.0], "pos1": [0.0, 1.64, 0.0],
				"scale0": [0.56, 0.56, 0.56], "scale1": [0.64, 0.64, 0.64],
				"rot0": [0.0, -0.35, 0.0], "rot1": [0.0, 0.35, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.8, "turbulence": 0.38, "ease": S.EASE_PULSE,
			}),
			# Obsidian dark pupil & scorching Frenzied iris core scanning slowly
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [0.0, 1.56, 0.18], "pos1": [0.0, 1.62, 0.18],
				"scale0": [0.30, 0.30, 0.30], "scale1": [0.32, 0.32, 0.32],
				"rot0": [0.0, -0.55, 0.0], "rot1": [0.0, 0.55, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 4.8, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_IN_OUT,
			}),
			# Blazing 4-point Frenzied gaze flare burning across the pupil
			S.burst({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 37,
				"pos0": [0.0, 1.58, 0.28], "pos1": [0.0, 1.60, 0.28],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.22, 0.22, 0.22],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.08,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.06, "speed": 0.12, "gravity": 0.0, "drag": 2.0,
				"life_min": 0.75, "life_max": 1.0,
			}),
			# Swirling madness smoke tendrils trailing behind the watching orb
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 53,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.48, -0.22], "pos1": [0.0, 2.25, -0.35],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.85, 0.85, 0.85],
				"c0": 1, "c1": 0, "alpha_in": 0.16, "alpha_out": 0.5,
				"hdr": 0.6, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.45, "speed": 1.25, "gravity": 0.65, "drag": 0.6,
				"swirl": 1.7, "turbulence": 0.85, "life_min": 0.45, "life_max": 0.94,
			}),
			# Crackling Frenzied Flame ember streaks venting off the eye
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 71,
				"pos0": [0.0, 1.56, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 4.8, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.65, "speed": 1.9, "gravity": 1.15, "drag": 0.75,
				"swirl": 1.4, "stretch": 2.3, "life_min": 0.35, "life_max": 0.82,
			}),
			# Pulsing abyssal gaze sigil burned into the floor beneath
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.8, 1.0, 1.8], "scale1": [2.05, 1.0, 2.05],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.5, "style": S.DECAL_ABYSS, "ease": S.EASE_PULSE,
			}),
			# Flickering Frenzied Flame eye light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 1.58, 0.0], "pos1": [0.0, 1.58, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.1, "light_range": 7.8, "turbulence": 0.25,
				"ease": S.EASE_PULSE,
			}),
		],
	}
