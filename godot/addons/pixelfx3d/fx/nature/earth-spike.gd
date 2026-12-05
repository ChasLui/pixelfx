extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/earth-spike",
	"category": "nature",
	"theme": "Bestial Earthshaker Stone Obelisk",
	"duration": 3.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.90,
	"shake": 0.45,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["earth"],
		"layers": [
			# Phase 1: glowing Voronoi molten fault cracks tearing open across the floor
			S.decal({
				"t0": 0.0, "t1": 0.94,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.5, 1.0, 0.5], "scale1": [4.4, 1.0, 4.4],
				"c0": 2, "c1": 3, "color": "#FF7A22",
				"alpha_in": 0.08, "alpha_out": 0.36,
				"hdr": 4.4, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_CUBIC,
			}),
			# Shockwave ring radiating at eruption
			S.decal({
				"t0": 0.12, "t1": 0.38,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.5, 1.0, 0.5], "scale1": [4.6, 1.0, 4.6],
				"c0": 3, "c1": 2, "color": "#FFD27A",
				"alpha_in": 0.05, "alpha_out": 0.6,
				"hdr": 4.0, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 2: colossal sculpted basalt obelisk with glowing magma cracks ramming skyward
			S.solid({
				"t0": 0.11, "t1": 0.82, "count": 1, "seed_off": 23,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.12, 0.0],
				"scale0": [0.64, 1.45, 0.64], "scale1": [0.88, 3.10, 0.88],
				"rot0": [0.05, 0.2, -0.06], "rot1": [0.05, 0.2, -0.06],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.12,
				"hdr": 2.1, "style": S.SOLID_ROCK, "ease": S.EASE_OUT_CUBIC,
			}),
			# Flanking angled secondary basalt spears bursting up at the base
			S.solid({
				"t0": 0.14, "t1": 0.82, "count": 5, "seed_off": 53,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.06, 0.0],
				"scale0": [0.30, 0.95, 0.30], "scale1": [0.42, 1.72, 0.42],
				"rot0": [0.35, 0.0, 0.18], "rot1": [0.42, 0.0, 0.22],
				"c0": 0, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.14,
				"hdr": 1.8, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_RING, "spread": 0.72, "speed": 0.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Hero fissure flare bursting on eruption
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.11, "t1": 0.28, "count": 4, "seed_off": 71,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [1.8, 0.65, 1.0], "scale1": [0.22, 0.10, 0.22],
				"c0": 3, "c1": 2, "color": "#FFB852",
				"alpha_in": 0.04, "alpha_out": 0.65,
				"hdr": 6.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.32, "speed": 0.8,
				"ease": S.EASE_POP, "life_min": 0.55, "life_max": 1.0,
			}),
			# Erupting stone chips & gravel rocketing skyward and raining down
			S.solid({
				"t0": 0.13, "t1": 0.72, "count": 20, "seed_off": 89,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.16, 0.22, 0.16], "scale1": [0.07, 0.1, 0.07],
				"rot0": [0.0, 0.0, 0.0], "rot1": [5.2, 4.1, 4.9],
				"c0": 1, "c1": 2, "alpha_in": 0.03, "alpha_out": 0.35,
				"hdr": 0.9, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_CONE, "spread": 0.58, "speed": 7.2,
				"gravity": -14.5, "drag": 0.7, "life_min": 0.55, "life_max": 1.0,
			}),
			# Molten earth fissure embers shooting up out of the split
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.12, "t1": 0.52, "count": 26, "seed_off": 113,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 1.8, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "color": "#FFAA3C",
				"alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.55, "speed": 7.8,
				"gravity": -9.5, "drag": 1.3, "stretch": 2.9,
				"life_min": 0.4, "life_max": 0.9,
			}),
			# Phase 3: crumbling rubble burst as the spike splits and collapses
			S.solid({
				"t0": 0.78, "t1": 1.0, "count": 18, "seed_off": 157,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 0.3, 0.0],
				"scale0": [0.22, 0.24, 0.22], "scale1": [0.08, 0.1, 0.08],
				"rot0": [0.0, 0.0, 0.0], "rot1": [4.0, 4.8, 3.6],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 0.85, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.65, "speed": 2.8,
				"gravity": -13.0, "drag": 0.8, "life_min": 0.55, "life_max": 1.0,
			}),
			# Heavy billowing basalt dust ring rolling across the stone arena
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.13, "t1": 0.96, "count": 32, "seed_off": 191,
				"pos0": [0.0, 0.3, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.85, 1.85, 1.85],
				"c0": 2, "c1": 0, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 0.75, "speed": 3.4,
				"gravity": -0.2, "drag": 1.8, "turbulence": 0.48,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Subterranean amber flash pulsing up from the fissure
			S.light({
				"t0": 0.06, "t1": 0.65,
				"pos0": [0.0, 0.8, 0.0], "pos1": [0.0, 1.1, 0.0],
				"c0": 3, "c1": 2, "color": "#FF9838",
				"alpha_in": 0.06, "alpha_out": 0.6,
				"hdr": 5.2, "turbulence": 0.2, "light_range": 9.5,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
