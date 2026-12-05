extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/countdown",
	"category": "ui",
	"theme": "Colosseum Duel Rune Countdown",
	"duration": 3.1,
	"loop": false,
	"scale": 1.0,
	"hit_time": 2.38,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0E1D45", "#2B78D4", "#8CE0FF", "#FFF6B8"],
		"layers": [
			# Beat 3: Outer Carian duel ring locking inward
			S.ribbon({
				"t0": 0.0, "t1": 0.27, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [2.25, 0.20, 2.25], "scale1": [0.75, 0.14, 0.75],
				"rot0": [0.22, 0.0, 0.0], "rot1": [0.22, 3.1416, 0.0],
				"c0": 1, "c1": 2, "hdr": 4.6, "stretch": 0.58,
				"alpha_in": 0.08, "alpha_out": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			# Beat 2: Tighter high-tempo counter-ring
			S.ribbon({
				"t0": 0.26, "t1": 0.53, "count": 1, "seed_off": 23,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [2.0, 0.22, 2.0], "scale1": [0.62, 0.14, 0.62],
				"rot0": [-0.22, 0.0, 0.0], "rot1": [-0.22, -3.9, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "stretch": 0.60,
				"alpha_in": 0.08, "alpha_out": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			# Beat 1: Tense golden-edged final lock ring
			S.ribbon({
				"t0": 0.52, "t1": 0.75, "count": 2, "seed_off": 37,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [1.85, 0.24, 1.85], "scale1": [0.46, 0.16, 0.46],
				"rot0": [0.15, 0.0, 0.12], "rot1": [0.15, 5.2, 0.12],
				"c0": 3, "c1": 2, "hdr": 5.8, "spread": 0.28, "stretch": 0.64,
				"alpha_in": 0.06, "alpha_out": 0.30, "ease": S.EASE_OUT_CUBIC,
			}),
			# Orbiting colosseum countdown rune stream escalating through beats 3-2-1
			S.stream({
				"t0": 0.04, "t1": 0.94, "count": 24, "seed_off": 53,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 2.55, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 3, "hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 1.35, "speed": 1.8,
				"gravity": 1.1, "drag": 0.7, "swirl": 2.8, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.88,
			}),
			# ENGAGE Hero Burst: Colosseum floor rune seal blazing open
			S.decal({
				"t0": 0.70, "t1": 1.0, "count": 1, "seed_off": 67,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.8, 1.0, 0.8], "scale1": [4.2, 1.0, 4.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.0, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.DECAL_RUNE,
				"alpha_in": 0.06, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# ENGAGE ignition sky pillar rising from the duel ring
			S.beam({
				"t0": 0.72, "t1": 0.98, "count": 1, "seed_off": 83,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 4.8, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.6, 0.0],
				"scale0": [0.95, 1.0, 0.95], "scale1": [0.22, 1.0, 0.22],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.BEAM_PILLAR,
				"speed": 5.4, "swirl": 2.4, "turbulence": 0.18,
				"alpha_in": 0.05, "alpha_out": 0.56, "ease": S.EASE_OUT_CUBIC,
			}),
			# ENGAGE shockwave dome & blinding anamorphic duel-start flare
			S.shell({
				"t0": 0.72, "t1": 0.96, "count": 1, "seed_off": 101,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [2.85, 2.55, 2.85],
				"c0": 3, "c1": 2, "hdr": 6.4, "turbulence": 0.36,
				"alpha_in": 0.04, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.72, "t1": 0.96, "count": 4, "seed_off": 113,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [2.8, 0.56, 1.0], "scale1": [3.9, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.16,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Explosive radial duel-start golden spark eruption
			S.burst({
				"t0": 0.72, "t1": 1.0, "count": 36, "seed_off": 149,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.55, "speed": 7.2,
				"gravity": -2.6, "drag": 1.6, "stretch": 3.2,
				"life_min": 0.35, "life_max": 0.92,
			}),
			# Escalating arena duel light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.55, 0.0], "pos1": [0.0, 1.65, 0.0],
				"c0": 2, "c1": 3, "hdr": 6.2, "light_range": 11.5,
				"ease": S.EASE_IN_QUAD, "alpha_in": 0.10, "alpha_out": 0.25,
			}),
		],
	}
