extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/summon-rise",
	"category": "spawn",
	"theme": "spirit_bell_summon",
	"duration": 3.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.68,
	"shake": 0.45,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Phase 1: Ancient golden summoning rune circle burns into the arena floor
			S.decal({
				"t0": 0.0, "t1": 0.96, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.8, 1.0, 0.8], "scale1": [4.0, 1.0, 4.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.6, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "style": S.DECAL_RUNE,
				"alpha_in": 0.14, "alpha_out": 0.45, "ease": S.EASE_OUT_CUBIC,
			}),
			# Ground fractures erupting as the summoned entity heaves upward
			S.decal({
				"t0": 0.24, "t1": 0.94, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.7, 1.0, 0.7], "scale1": [3.4, 1.0, 3.4],
				"c0": 1, "c1": 2, "hdr": 3.2, "style": S.DECAL_CRACKS,
				"alpha_in": 0.08, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 2: Radiant golden Site-of-Grace summon pillar rising from the rune
			S.beam({
				"t0": 0.22, "t1": 0.84, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 5.2, 0.0],
				"scale0": [1.35, 1.0, 1.35], "scale1": [0.42, 1.0, 0.42],
				"c0": 2, "c1": 3, "hdr": 4.6, "style": S.BEAM_PILLAR,
				"speed": 4.2, "swirl": 2.2, "turbulence": 0.2,
				"alpha_in": 0.1, "alpha_out": 0.5, "ease": S.EASE_OUT_CUBIC,
			}),
			# Coalescing spirit-ash core rising out of the fractured floor
			S.shell({
				"t0": 0.25, "t1": 0.82, "count": 1, "seed_off": 71,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.55, 0.45, 0.55], "scale1": [0.85, 1.45, 0.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"color": "#98CED4", "c1": 3, "hdr": 3.6, "turbulence": 0.5,
				"alpha_in": 0.16, "alpha_out": 0.45, "ease": S.EASE_OUT_QUAD,
			}),
			# Broken dark-basalt rubble chunks heaved outward from the summon ring
			S.solid({
				"t0": 0.24, "t1": 0.88, "count": 12, "seed_off": 97,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 1.6, 0.0],
				"scale0": [0.22, 0.26, 0.22], "scale1": [0.10, 0.14, 0.10],
				"c0": 0, "c1": 1, "hdr": 1.6, "style": S.SOLID_ROCK,
				"dark_core": 1.0, "emit_mode": S.EMIT_RING, "spread": 1.05,
				"speed": 5.2, "gravity": -9.2, "drag": 0.8,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Dense swirling glowing Spirit-Calling Bell ash flakes ascending in a helix
			S.stream({
				"t0": 0.18, "t1": 0.98, "count": 40, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 3.2, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.06, 0.06, 0.06],
				"color": "#98CED4", "c1": 0, "hdr": 2.7,
				"style": S.PARTICLE_ASH, "emit_mode": S.EMIT_HELIX,
				"spread": 1.1, "speed": 2.0, "gravity": 1.6, "drag": 0.7,
				"swirl": 2.8, "turbulence": 0.45, "life_min": 0.45, "life_max": 0.95,
			}),
			# Ascending golden Great Rune motes rising with the summoned spirit
			S.stream({
				"t0": 0.20, "t1": 0.98, "count": 28, "seed_off": 163,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 3.6, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 5.0, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 1.0, "speed": 2.6,
				"gravity": 2.0, "drag": 0.45, "swirl": 3.0,
				"life_min": 0.4, "life_max": 0.9,
			}),
			# Phase 3: Crowning eye-flare / spirit awakening glint at head height
			S.burst({
				"t0": 0.72, "t1": 0.98, "count": 5, "seed_off": 197,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 1.72, 0.0],
				"scale0": [0.72, 0.72, 0.72], "scale1": [0.08, 0.08, 0.08],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_RING, "spread": 0.25, "speed": 0.6,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Resonant golden summon illumination
			S.light({
				"t0": 0.10, "t1": 0.94, "seed_off": 229,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.0, 1.5, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.2, "light_range": 10.8,
				"alpha_in": 0.14, "alpha_out": 0.55, "ease": S.EASE_PULSE,
			}),
		],
	}
