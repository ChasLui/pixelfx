extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/poisoned",
	"category": "status",
	"theme": "Swamp of Aeonia Deadly Poison Miasma",
	"duration": 1.6,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["poison"],
		"layers": [
			# Festering dark venom pool seeping across the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.022, 0.0], "pos1": [0.0, 0.022, 0.0],
				"scale0": [2.8, 1.0, 2.8], "scale1": [3.1, 1.0, 3.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.7854, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.2, "style": S.DECAL_ABYSS,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Bubbling acid-mire ripple expanding through the venom puddle
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [0.9, 1.0, 0.9], "scale1": [2.9, 1.0, 2.9],
				"c0": 2, "c1": 3, "hdr": 3.4, "style": S.DECAL_RIPPLE,
				"alpha_in": 0.06, "alpha_out": 0.52, "ease": S.EASE_OUT_QUAD,
			}),
			# Cursed blight rune festering at center of the swamp mire
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.034, 0.0], "pos1": [0.0, 0.034, 0.0],
				"scale0": [1.85, 1.0, 1.85], "scale1": [1.95, 1.0, 1.95],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -1.5708, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.6, "style": S.DECAL_RUNE,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Coiling calligraphic noxious fume ribbons climbing the victim
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 43,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 1.95, 0.0],
				"scale0": [0.88, 0.22, 0.88], "scale1": [1.18, 0.16, 1.18],
				"rot0": [0.18, 0.0, 0.0], "rot1": [0.18, 6.2832, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.8, "spread": 0.42, "stretch": 0.58,
				"turbulence": 0.38, "dark_core": 0.65,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			# Swirling organic rising toxic fume column wrapping the victim (no glass-egg dome)
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 59,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 2.35, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.8, 0.0],
				"scale0": [0.92, 1.0, 0.92], "scale1": [0.54, 1.0, 0.54],
				"c0": 1, "c1": 2, "hdr": 1.35, "style": S.BEAM_TORNADO,
				"speed": 2.4, "swirl": 2.2, "turbulence": 0.55,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_PULSE,
			}),
			# Thick self-shadowed dark-green poison miasma smoke billowing up
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 73,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 2.30, 0.0],
				"scale0": [0.40, 0.40, 0.40], "scale1": [1.28, 1.28, 1.28],
				"color": "#214015", "alpha_in": 0.14, "alpha_out": 0.56,
				"hdr": 0.58, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.98, "speed": 1.20, "gravity": 1.05, "drag": 1.2,
				"swirl": 1.5, "turbulence": 0.54, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Rising popping chartreuse venom bubbles
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 101,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.88, "speed": 1.35,
				"gravity": 1.25, "drag": 0.9, "swirl": 1.2, "turbulence": 0.45,
				"stretch": 1.0, "life_min": 0.35, "life_max": 0.82,
			}),
			# Drifting toxic blight spores & scarlet-rot flecks suspended in the fumes
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.17, 0.17, 0.17], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 1, "hdr": 2.4, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_HELIX, "spread": 1.05, "speed": 1.05,
				"gravity": 0.95, "drag": 0.9, "swirl": 1.8, "turbulence": 0.58,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			# Affliction poison runes drifting out of the venomous haze
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 157,
				"pos0": [0.0, 0.5, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.98, "speed": 0.95,
				"gravity": 0.85, "drag": 0.8, "swirl": -1.6, "turbulence": 0.32,
				"stretch": 1.0, "life_min": 0.42, "life_max": 0.88,
			}),
			# Sickly venomous bog-green dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.05, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.2, "light_range": 7.8,
				"turbulence": 0.24, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
