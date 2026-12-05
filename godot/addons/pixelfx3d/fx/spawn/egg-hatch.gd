extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/egg-hatch",
	"category": "spawn",
	"theme": "relic_egg_hatch",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.62,
	"shake": 0.24,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Phase 1: Speckled ivory relic egg rocking violently before bursting
			S.solid({
				"t0": 0.0, "t1": 0.54, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.56, 0.0], "pos1": [0.0, 0.62, 0.0],
				"scale0": [0.52, 0.68, 0.52], "scale1": [0.58, 0.74, 0.58],
				"rot0": [0.0, 0.0, -0.26], "rot1": [0.0, 0.4, 0.28],
				"color": "#DDD0BC", "c1": 2, "hdr": 1.6, "style": S.SOLID_ROCK,
				"alpha_in": 0.04, "alpha_out": 0.08, "ease": S.EASE_PULSE,
			}),
			# Warm golden inner light leaking out through widening cracks
			S.shell({
				"t0": 0.12, "t1": 0.56, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.58, 0.0], "pos1": [0.0, 0.6, 0.0],
				"scale0": [0.35, 0.45, 0.35], "scale1": [0.76, 0.88, 0.76],
				"c0": 3, "c1": 2, "hdr": 4.4, "turbulence": 0.55,
				"alpha_in": 0.25, "alpha_out": 0.15, "ease": S.EASE_IN_QUAD,
			}),
			# Hairline golden fracture light racing across the shell
			S.bolts({
				"t0": 0.24, "t1": 0.56, "count": 7, "seed_off": 47,
				"pos0": [-0.35, 0.62, 0.0], "pos1": [0.35, 0.62, 0.0],
				"scale0": [0.05, 1.0, 0.05], "scale1": [0.025, 1.0, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.28, "speed": 14.0,
				"turbulence": 0.65, "alpha_in": 0.15, "alpha_out": 0.2,
				"ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: POP! Blinding golden birth burst pouring upward out of egg
			S.shell({
				"t0": 0.52, "t1": 0.84, "count": 1, "seed_off": 71,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [2.25, 2.25, 2.25],
				"c0": 3, "c1": 2, "hdr": 6.6, "turbulence": 0.35,
				"alpha_in": 0.06, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Radiant golden shaft of birth light pouring up out of the broken shell
			S.beam({
				"t0": 0.53, "t1": 0.92, "count": 1, "seed_off": 97,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 3.8, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [1.25, 1.0, 1.25],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.BEAM_PILLAR,
				"speed": 3.5, "swirl": 1.2, "turbulence": 0.15,
				"alpha_in": 0.08, "alpha_out": 0.6, "ease": S.EASE_OUT_CUBIC,
			}),
			# Lit ivory eggshell halves & fragments tumbling away across the floor
			S.solid({
				"t0": 0.53, "t1": 0.98, "count": 12, "seed_off": 131,
				"pos0": [0.0, 0.62, 0.0], "pos1": [0.0, 1.5, 0.0],
				"scale0": [0.22, 0.24, 0.08], "scale1": [0.16, 0.18, 0.06],
				"color": "#EAE0CE", "c1": 2, "hdr": 2.0, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.45, "speed": 4.8,
				"gravity": -8.5, "drag": 0.8, "life_min": 0.6, "life_max": 1.0,
			}),
			# Sparkling golden birth motes & cross-flares expanding outward
			S.burst({
				"t0": 0.53, "t1": 1.0, "count": 32, "seed_off": 163,
				"pos0": [0.0, 0.68, 0.0], "pos1": [0.0, 1.6, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_CONE, "spread": 0.85, "speed": 4.6,
				"gravity": -1.2, "drag": 2.0, "swirl": 1.6,
				"life_min": 0.4, "life_max": 0.95,
			}),
			# Expanding warm ground ring
			S.decal({
				"t0": 0.52, "t1": 0.94, "count": 1, "seed_off": 197,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [3.2, 1.0, 3.2],
				"c0": 3, "c1": 2, "hdr": 3.4, "style": S.DECAL_RING,
				"alpha_in": 0.08, "alpha_out": 0.6, "ease": S.EASE_OUT_CUBIC,
			}),
			# Warm glowing hatch dynamic light
			S.light({
				"t0": 0.15, "t1": 0.94, "seed_off": 229,
				"pos0": [0.0, 0.75, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.8, "light_range": 9.5,
				"alpha_in": 0.35, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
