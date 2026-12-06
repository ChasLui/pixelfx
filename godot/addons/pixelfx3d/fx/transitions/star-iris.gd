extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/star-iris",
	"category": "transitions",
	"theme": "Carian Star-Iris Astral Portal",
	"duration": 2.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.10,
	"shake": 0.22,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["carian"],
		"layers": [
			# Phase 1: Closing Carian star-petal calligraphic iris rings
			S.ribbon({
				"t0": 0.0, "t1": 0.58, "count": 2, "seed_off": 11,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.8, 0.55, 3.8], "scale1": [0.36, 0.24, 0.36],
				"rot0": [1.5708, 0.0, 0.7854], "rot1": [1.5708, 4.7124, 0.7854],
				"c0": 2, "c1": 3, "hdr": 5.4, "spread": 0.32, "stretch": 0.65,
				"dark_core": 0.9, "alpha_in": 0.06, "alpha_out": 0.28,
				"ease": S.EASE_IN_QUAD,
			}),
			# Orbiting faceted Carian star-points contracting then blooming out
			S.solid({
				"t0": 0.06, "t1": 0.96, "count": 8, "seed_off": 29,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.16, 0.42, 0.14], "scale1": [0.10, 0.26, 0.08],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.65, "speed": 2.4,
				"swirl": 3.2, "life_min": 0.65, "life_max": 1.0,
			}),
			# Mid-wipe Carian star-hex Fresnel portal shell
			S.shell({
				"t0": 0.36, "t1": 0.84, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [4.0, 3.1, 4.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.4, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.2, "style": 1, "turbulence": 0.36,
				"dark_core": 0.85, "alpha_in": 0.05, "alpha_out": 0.56,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Hero mid-wipe blinding Carian starlight anamorphic flare
			S.burst({
				"t0": 0.40, "t1": 0.70, "count": 4, "seed_off": 61,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.9, 0.56, 1.0], "scale1": [4.1, 0.14, 1.0],
				"color": "#FFF0C2", "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.16,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Phase 2: Re-opening counter-spinning starlight aperture ribbons
			S.ribbon({
				"t0": 0.46, "t1": 1.0, "count": 2, "seed_off": 83,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.38, 0.24, 0.38], "scale1": [4.1, 0.52, 4.1],
				"rot0": [1.5708, 0.0, -0.7854], "rot1": [1.5708, -4.7124, -0.7854],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.34, "stretch": 0.66,
				"dark_core": 0.85, "alpha_in": 0.06, "alpha_out": 0.48,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Radiant burst of starlight streaks erupting from the focal star
			S.burst({
				"t0": 0.44, "t1": 0.94, "count": 32, "seed_off": 113,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.65, "speed": 6.6,
				"drag": 1.6, "stretch": 3.2, "life_min": 0.35, "life_max": 0.88,
			}),
			# Helical Carian celestial runes swirling across the star-gate
			S.stream({
				"t0": 0.08, "t1": 0.98, "count": 24, "seed_off": 149,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.75, "speed": 2.2,
				"swirl": 2.8, "turbulence": 0.22, "stretch": 1.0,
				"life_min": 0.4, "life_max": 0.9,
			}),
			# Luminous Carian starlight portal light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 6.0, "light_range": 11.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
