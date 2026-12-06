extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/energy-core",
	"category": "scifi",
	"theme": "Alabaster Primeval Gravity Reactor",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.06,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#18061F", "#7A1D8C", "#EB4CE6", "#FFE6FF"],
		"layers": [
			# Floor hex-rune containment seal beneath the levitating core
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.7, 1.0, 2.7], "scale1": [2.9, 1.0, 2.9],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.5708, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.8, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Inner counter-rotating Carian astrolabe rune sigil
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [1.75, 1.0, 1.75], "scale1": [1.75, 1.0, 1.75],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "style": S.DECAL_RUNE,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Dense dark-core singularity heart floating at chest height
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.54, 0.54, 0.54],
				"rot0": [0.2, 0.0, 0.15], "rot1": [0.2, 6.2832, 0.15],
				"c0": 2, "c1": 3, "hdr": 5.4, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Iridescent Fresnel hex containment cage surrounding the core
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 43,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.74, 0.74, 0.74], "scale1": [0.86, 0.86, 0.86],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 2.9, "style": 1, "turbulence": 0.42,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Periodic harmonic discharge ripple shell expanding outward
			S.shell({
				"t0": 0.14, "t1": 0.74, "count": 1, "seed_off": 59,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.62, 0.62, 0.62], "scale1": [2.05, 2.05, 2.05],
				"c0": 3, "c1": 1, "hdr": 3.8, "style": 1, "turbulence": 0.35,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Orbiting faceted primeval crystal stabilizer pylons
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 71,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.13, 0.56, 0.13], "scale1": [0.13, 0.56, 0.13],
				"c0": 2, "c1": 3, "hdr": 3.2, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.18, "speed": 1.6,
				"swirl": 2.4, "alpha_in": 0.04, "alpha_out": 0.04,
				"life_min": 0.9, "life_max": 1.0,
			}),
			# Counter-rotating crossed calligraphic astrolabe gimbal rings
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 97,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [1.26, 0.20, 1.26], "scale1": [1.26, 0.20, 1.26],
				"rot0": [0.68, 0.0, 0.35], "rot1": [0.68, 6.2832, 0.35],
				"c0": 3, "c1": 2, "hdr": 5.0, "spread": 0.28, "stretch": 0.62,
				"turbulence": 0.18, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Anamorphic core starlight lens flare pulsing on beat
			S.burst({
				"t0": 0.12, "t1": 0.56, "count": 4, "seed_off": 113,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [1.95, 0.42, 1.0], "scale1": [2.6, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.06, "speed": 0.1,
				"stretch": 1.0, "alpha_in": 0.06, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Crackling violet gravity arcs jumping between core and floor seal
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 9, "seed_off": 131,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 0.08, 0.0],
				"scale0": [0.075, 1.0, 0.075], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.62, "speed": 18.0,
				"turbulence": 0.72, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_PULSE,
			}),
			# Orbiting primeval astral glyphs & plasma sparks
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 163,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.48, "speed": 1.5,
				"swirl": 2.8, "turbulence": 0.28, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.9,
			}),
			# Pulsing amethyst-magenta reactor illumination
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "light_range": 9.6,
				"turbulence": 0.22, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
