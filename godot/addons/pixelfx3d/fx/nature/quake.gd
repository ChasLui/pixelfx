extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/quake",
	"category": "nature",
	"theme": "Bestial Seismic Rift Quake",
	"duration": 3.1,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.62,
	"shake": 0.55,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["earth"],
		"layers": [
			# Glowing volcanic Voronoi fault fissure tearing wide across the arena stone
			S.decal({
				"t0": 0.04, "t1": 0.96,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.8, 1.0, 0.5], "scale1": [6.4, 1.0, 4.6],
				"c0": 2, "c1": 3, "color": "#FF7620",
				"alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 4.6, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_CUBIC,
			}),
			# Triple-jolt seismic shockwave ring pulsing outward
			S.decal({
				"t0": 0.16, "t1": 0.5,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.7, 1.0, 0.7], "scale1": [6.4, 1.0, 6.4],
				"c0": 3, "c1": 2, "color": "#FFD27A",
				"alpha_in": 0.05, "alpha_out": 0.62,
				"hdr": 3.8, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			# Heaving slabs of magma-fissured basalt thrusting up askew along the rift line
			S.solid({
				"t0": 0.14, "t1": 0.88, "count": 12, "seed_off": 37,
				"pos0": [-2.4, -0.25, 0.0], "pos1": [2.4, 0.05, 0.0],
				"scale0": [0.42, 0.18, 0.45], "scale1": [0.58, 0.98, 0.52],
				"rot0": [0.25, 0.0, -0.35], "rot1": [0.45, 0.3, -0.52],
				"c0": 0, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.25,
				"hdr": 1.85, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_LINE, "spread": 0.75, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Outer tilted tectonic basalt slabs ringing the upheaval
			S.solid({
				"t0": 0.22, "t1": 0.86, "count": 10, "seed_off": 67,
				"pos0": [0.0, -0.2, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [0.35, 0.15, 0.35], "scale1": [0.46, 0.82, 0.46],
				"rot0": [0.38, 0.0, 0.12], "rot1": [0.52, 0.0, 0.18],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.28,
				"hdr": 1.65, "style": S.SOLID_ROCK,
				"emit_mode": S.EMIT_RING, "spread": 2.0, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Hopping pebbles & shattered rock chunks bouncing out of the split
			S.solid({
				"t0": 0.16, "t1": 0.85, "count": 26, "seed_off": 103,
				"pos0": [-2.2, 0.15, 0.0], "pos1": [2.2, 0.25, 0.0],
				"scale0": [0.16, 0.18, 0.16], "scale1": [0.06, 0.08, 0.06],
				"rot0": [0.0, 0.0, 0.0], "rot1": [5.5, 4.2, 5.1],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 0.9, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_LINE, "spread": 0.95, "speed": 5.8,
				"gravity": -14.0, "drag": 0.75, "life_min": 0.5, "life_max": 1.0,
			}),
			# Glowing volcanic embers & magma sparks venting from the deep crack
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.15, "t1": 0.75, "count": 32, "seed_off": 137,
				"pos0": [-2.2, 0.1, 0.0], "pos1": [2.2, 0.3, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "color": "#FF9834",
				"alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.8, "speed": 5.2,
				"gravity": -5.0, "drag": 1.3, "stretch": 2.6,
				"life_min": 0.4, "life_max": 0.95,
			}),
			# Heavy choking dust plumes erupting along the entire seismic tear
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.14, "t1": 1.0, "count": 36, "seed_off": 173,
				"pos0": [-2.3, 0.25, 0.0], "pos1": [2.3, 0.6, 0.0],
				"scale0": [0.6, 0.6, 0.6], "scale1": [1.95, 1.95, 1.95],
				"c0": 2, "c1": 0, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_LINE, "spread": 1.1, "speed": 3.0,
				"gravity": 0.25, "drag": 1.65, "turbulence": 0.52,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Deep subterranean magma glare surging up from the fissure
			S.light({
				"t0": 0.1, "t1": 0.82,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 0.85, 0.0],
				"c0": 3, "c1": 2, "color": "#FF8C2A",
				"alpha_in": 0.06, "alpha_out": 0.52,
				"hdr": 5.5, "turbulence": 0.28, "light_range": 10.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
