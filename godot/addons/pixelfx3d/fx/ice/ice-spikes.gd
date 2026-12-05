extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/ice-spikes",
	"category": "ice",
	"theme": "Hoarfrost Stomp Spike Wave",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.85,
	"shake": 0.32,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Racing floor rime mandala path stretching forward along +X
			S.decal({
				"t0": 0.0, "t1": 0.88,
				"pos0": [0.6, 0.03, 0.0], "pos1": [2.4, 0.03, 0.0],
				"scale0": [1.2, 1.0, 0.9], "scale1": [5.0, 1.0, 2.05],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 3.2, "style": S.DECAL_FROST, "ease": S.EASE_OUT_QUAD,
			}),
			# Wave 1: near cluster of jagged ice blades erupting first
			S.solid({
				"t0": 0.06, "t1": 0.7, "count": 5, "seed_off": 23,
				"pos0": [0.85, 0.0, 0.0], "pos1": [0.9, 0.05, 0.0],
				"scale0": [0.16, 0.15, 0.16], "scale1": [0.28, 1.15, 0.28],
				"rot0": [0.0, 0.0, -0.22], "rot1": [0.0, 0.0, -0.26],
				"c0": 1, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.08,
				"hdr": 2.5, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_RING, "spread": 0.35, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Wave 2: mid-range taller cluster punching upward
			S.solid({
				"t0": 0.14, "t1": 0.72, "count": 6, "seed_off": 47,
				"pos0": [2.0, 0.0, 0.0], "pos1": [2.05, 0.06, 0.0],
				"scale0": [0.18, 0.15, 0.18], "scale1": [0.34, 1.65, 0.34],
				"rot0": [0.0, 0.15, -0.2], "rot1": [0.0, 0.15, -0.24],
				"c0": 1, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.08,
				"hdr": 2.7, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_RING, "spread": 0.45, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Wave 3: culminating colossal distal spire cluster
			S.solid({
				"t0": 0.22, "t1": 0.74, "count": 7, "seed_off": 79,
				"pos0": [3.35, 0.0, 0.0], "pos1": [3.4, 0.08, 0.0],
				"scale0": [0.22, 0.2, 0.22], "scale1": [0.42, 2.2, 0.42],
				"rot0": [0.0, 0.3, -0.18], "rot1": [0.0, 0.3, -0.22],
				"c0": 1, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.08,
				"hdr": 3.0, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_RING, "spread": 0.55, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Simultaneous white flash along the frozen ridge before collapse
			S.beam({
				"t0": 0.64, "t1": 0.78,
				"pos0": [0.5, 0.9, 0.0], "pos1": [3.8, 1.45, 0.0],
				"scale0": [0.38, 1.0, 0.38], "scale1": [0.78, 1.0, 0.78],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 5.0, "style": S.BEAM_PILLAR, "ease": S.EASE_PULSE,
			}),
			# Toppling ice shards bursting from the entire ridge
			S.solid({
				"t0": 0.7, "t1": 1.0, "count": 24, "seed_off": 107,
				"pos0": [0.7, 0.7, 0.0], "pos1": [3.6, 1.4, 0.0],
				"scale0": [0.16, 0.34, 0.16], "scale1": [0.06, 0.14, 0.06],
				"rot0": [0.0, 0.0, 0.0], "rot1": [4.6, 5.1, 3.9],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 2.4, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_LINE, "spread": 0.5, "speed": 4.2,
				"gravity": -11.0, "drag": 1.2, "life_min": 0.55, "life_max": 1.0,
			}),
			# Cold glacial vapour rolling off the erupting line
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.08, "t1": 0.95, "count": 28, "seed_off": 139,
				"pos0": [0.6, 0.25, 0.0], "pos1": [3.7, 0.55, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [1.25, 1.25, 1.25],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 1.12, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_LINE, "spread": 0.65, "speed": 2.2,
				"gravity": -0.4, "drag": 1.8, "turbulence": 0.42,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# 6-fold dendritic frost stars bursting along the spike ridge
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.10, "t1": 0.94, "count": 24, "seed_off": 157,
				"pos0": [0.7, 0.45, 0.0], "pos1": [3.6, 1.55, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_LINE, "spread": 0.72, "speed": 3.0,
				"gravity": -0.8, "drag": 1.9, "swirl": 1.1, "turbulence": 0.45,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Travelling cold light sweeping forward with the spikes
			S.light({
				"t0": 0.05, "t1": 0.85,
				"pos0": [0.8, 0.8, 0.0], "pos1": [3.4, 1.3, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.4,
				"hdr": 4.4, "turbulence": 0.18, "light_range": 8.5,
				"ease": S.EASE_OUT_QUAD,
			}),
		],
	}
