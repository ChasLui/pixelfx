extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/blizzard-vortex",
	"category": "ice",
	"theme": "Zamor Blizzard Funnel",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Frozen 6-fold rime mandala rotating beneath the cyclone foot
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [2.3, 1.0, 2.3], "scale1": [2.6, 1.0, 2.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.15, "alpha_out": 0.15,
				"hdr": 3.0, "style": S.DECAL_FROST, "ease": S.EASE_LINEAR,
			}),
			# Leaning central icy tornado throat
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.35, 3.8, 0.15],
				"scale0": [0.42, 1.0, 0.42], "scale1": [1.15, 1.0, 1.15],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.9, "style": S.BEAM_TORNADO, "speed": 4.2,
				"swirl": 5.0, "turbulence": 0.42, "ease": S.EASE_LINEAR,
			}),
			# Twin sweeping wind-band ribbons climbing the funnel
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 19,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.28, 3.2, 0.1],
				"scale0": [0.85, 0.55, 0.85], "scale1": [1.75, 0.75, 1.75],
				"rot0": [0.14, 0.0, -0.12], "rot1": [0.14, 6.2832, -0.12],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.12,
				"hdr": 3.4, "spread": 0.35, "turbulence": 0.3,
				"arc_span": 0.95, "stretch": 0.55, "ease": S.EASE_LINEAR,
			}),
			# Boiling snow-mist collar hugging the base
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 41,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.15, 1.1, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.05, 1.05, 1.05],
				"c0": 2, "c1": 1, "alpha_in": 0.22, "alpha_out": 0.45,
				"hdr": 1.12, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_RING, "spread": 0.95, "speed": 1.4,
				"gravity": 0.65, "drag": 0.7, "swirl": 4.2, "turbulence": 0.55,
				"life_min": 0.45, "life_max": 0.9,
			}),
			# Helical 6-fold dendritic snowflakes whipping around the column
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 30, "seed_off": 73,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.3, 3.6, 0.12],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 3.8, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_HELIX, "spread": 1.15, "speed": 2.4,
				"gravity": 1.2, "drag": 0.35, "swirl": 5.6, "turbulence": 0.4,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Orbiting 3-crystal ice clusters caught in the updraft
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 103,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.25, 3.0, 0.1],
				"scale0": [0.16, 0.36, 0.16], "scale1": [0.11, 0.26, 0.11],
				"rot0": [0.3, 0.0, 0.2], "rot1": [1.8, 6.2832, 1.2],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.8, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.05, "speed": 1.8,
				"swirl": 4.8, "gravity": 0.4, "drag": 0.2,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Cold glacial glow inside the funnel throat
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.1, 1.5, 0.0], "pos1": [0.1, 1.5, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 3.0, "turbulence": 0.22, "light_range": 7.5,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
