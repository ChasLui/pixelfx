extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/acid-splash",
	"category": "nature",
	"theme": "Corrosive Swamp Acid Splash",
	"duration": 2.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.45,
	"shake": 0.16,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["poison"],
		"layers": [
			# Phase 1: plunging gob of caustic acid dropping onto the stone
			S.shell({
				"t0": 0.0, "t1": 0.13,
				"pos0": [0.0, 2.6, 0.0], "pos1": [0.0, 0.08, 0.0],
				"scale0": [0.22, 0.34, 0.22], "scale1": [0.28, 0.42, 0.28],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.4, "turbulence": 0.35, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: violent corrosive impact crown burst
			S.shell({
				"t0": 0.11, "t1": 0.28,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 0.4, 0.0],
				"scale0": [0.3, 0.24, 0.3], "scale1": [1.55, 0.95, 1.55],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.65,
				"hdr": 4.2, "turbulence": 0.48, "ease": S.EASE_OUT_CUBIC,
			}),
			# Spattering corrosive droplets arcing out into the arena
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.11, "t1": 0.56, "count": 28, "seed_off": 37,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.07, 0.07, 0.07],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.38,
				"hdr": 1.4, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_CONE, "spread": 0.65, "speed": 5.2,
				"gravity": -12.0, "drag": 0.75, "life_min": 0.45, "life_max": 0.95,
			}),
			# Phase 3: glowing eaten pit & corrosive floor scar
			S.decal({
				"t0": 0.11, "t1": 0.98,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [2.85, 1.0, 2.85],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.32,
				"hdr": 3.0, "style": S.DECAL_ABYSS, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.14, "t1": 0.92,
				"pos0": [0.0, 0.035, 0.0], "pos1": [0.0, 0.035, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [2.2, 1.0, 2.2],
				"c0": 3, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 2.4, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_QUAD,
			}),
			# Boiling chartreuse acid beads spitting up from the sizzling pit
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.15, "t1": 0.9, "count": 24, "seed_off": 83,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 0.9, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.4,
				"hdr": 3.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.95, "speed": 2.2,
				"gravity": -6.5, "drag": 0.8, "life_min": 0.3, "life_max": 0.7,
			}),
			# Pale corrosive steam curling up off the dissolving stone
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.14, "t1": 1.0, "count": 26, "seed_off": 119,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.1, 0.0],
				"scale0": [0.4, 0.4, 0.4], "scale1": [1.35, 1.35, 1.35],
				"c0": 2, "c1": 0, "alpha_in": 0.16, "alpha_out": 0.52,
				"hdr": 0.65, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.95, "speed": 1.35,
				"gravity": 0.95, "drag": 0.85, "swirl": 1.4, "turbulence": 0.55,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Sizzling chartreuse caustic floor light
			S.light({
				"t0": 0.1, "t1": 0.92,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 0.55, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 3.6, "turbulence": 0.28, "light_range": 7.0,
				"ease": S.EASE_OUT_QUAD,
			}),
		],
	}
