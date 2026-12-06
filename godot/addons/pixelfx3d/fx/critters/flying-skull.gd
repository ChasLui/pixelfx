extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/flying-skull",
	"category": "critters",
	"theme": "rancorcall-death-skull",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.04,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["blackflame"],
		"layers": [
			# Obsidian-shrouded spectral Rancorcall cranium hovering menacingly
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.44, 0.0], "pos1": [0.0, 1.58, 0.0],
				"scale0": [0.46, 0.54, 0.48], "scale1": [0.46, 0.54, 0.48],
				"rot0": [0.10, -0.35, 0.0], "rot1": [0.10, 0.35, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 4.2, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_IN_OUT,
			}),
			# Licking Blackflame / Ghostflame crown rising off the Rancorcall cranium
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 17,
				"pos0": [0.0, 1.52, 0.0], "pos1": [0.0, 2.75, -0.35],
				"scale0": [0.38, 1.0, 0.38], "scale1": [0.12, 1.0, 0.12],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.8, "style": S.BEAM_FLAME, "swirl": 2.4,
				"turbulence": 0.52, "ease": S.EASE_LINEAR,
			}),
			# Roaring Blackflame / Ghostflame mantle engulfing the skull
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.56, 0.0],
				"scale0": [0.64, 0.72, 0.64], "scale1": [0.78, 0.86, 0.78],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.5, "turbulence": 0.75, "ease": S.EASE_PULSE,
			}),
			# Swirling dark Blackflame coal smoke streaming behind the skull
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 37,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.45, -0.18], "pos1": [0.0, 2.35, -0.45],
				"scale0": [0.48, 0.48, 0.48], "scale1": [0.95, 0.95, 0.95],
				"c0": 1, "c1": 0, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.52, "speed": 2.3, "gravity": 1.4, "drag": 0.65,
				"swirl": 2.2, "turbulence": 0.9, "life_min": 0.42, "life_max": 0.92,
			}),
			# Blazing pale-white spectral eye-socket flares
			S.burst({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 53,
				"pos0": [0.0, 1.54, 0.28], "pos1": [0.0, 1.60, 0.28],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.16, 0.16, 0.16],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.08,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.12, "speed": 0.05, "gravity": 0.0, "drag": 2.0,
				"life_min": 0.78, "life_max": 1.0,
			}),
			# Wandering curled glowing Rancorcall ash embers rising from the flames
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 71,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.46, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [0.19, 0.19, 0.19], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.48,
				"hdr": 2.9, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.76, "speed": 2.0, "gravity": 1.2, "drag": 0.65,
				"swirl": 1.85, "turbulence": 0.75, "life_min": 0.4, "life_max": 0.9,
			}),
			# Orbiting obsidian-rimmed deathflame wake ribbon
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 1.44, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [1.18, 0.38, 1.18], "scale1": [1.24, 0.42, 1.24],
				"rot0": [0.25, 0.0, 0.2], "rot1": [0.25, 6.283, 0.2],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.5, "stretch": 0.55, "turbulence": 0.5,
				"dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			# Cold spectral deathflame skull light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 1.52, 0.0], "pos1": [0.0, 1.52, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "light_range": 7.6, "turbulence": 0.26,
				"ease": S.EASE_PULSE,
			}),
		],
	}
