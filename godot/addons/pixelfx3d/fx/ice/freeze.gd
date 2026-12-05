extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/freeze",
	"category": "ice",
	"theme": "Frostbite Encasement Prison",
	"duration": 4.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.15,
	"shake": 0.24,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Phase 1: creeping 6-fold frost mandala racing across the floor beneath the target
			S.decal({
				"t0": 0.0, "t1": 0.88,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [2.6, 1.0, 2.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.35, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.22,
				"hdr": 3.2, "style": S.DECAL_FROST, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 1-2: sparkling glacial vapour spiralling upward around the body as it freezes
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.02, "t1": 0.45, "count": 20, "seed_off": 29,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [0.75, 0.75, 0.75],
				"c0": 2, "c1": 1, "alpha_in": 0.18, "alpha_out": 0.42,
				"hdr": 1.15, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_HELIX, "spread": 0.7, "speed": 1.6,
				"gravity": 0.5, "drag": 0.8, "swirl": 3.5, "turbulence": 0.35,
				"life_min": 0.4, "life_max": 0.85,
			}),
			# Phase 2: central faceted ice prism crystallising round the 1.8m figure
			S.solid({
				"t0": 0.14, "t1": 0.74, "count": 1, "seed_off": 43,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.15, 0.12, 0.15], "scale1": [0.85, 2.15, 0.85],
				"rot0": [0.0, 0.2, 0.0], "rot1": [0.0, 0.32, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.18, "alpha_out": 0.06,
				"hdr": 2.2, "style": S.SOLID_CRYSTAL, "ease": S.EASE_OUT_CUBIC,
			}),
			# Flanking jagged crystal panes locking the encasement
			S.solid({
				"t0": 0.2, "t1": 0.74, "count": 6, "seed_off": 61,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.1, 0.0],
				"scale0": [0.22, 0.85, 0.22], "scale1": [0.32, 1.35, 0.32],
				"rot0": [0.22, 0.0, 0.12], "rot1": [0.26, 0.15, 0.15],
				"c0": 1, "c1": 3, "alpha_in": 0.16, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_RING, "spread": 0.58, "speed": 0.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Facet specular glint & internal cold aura during lock
			S.shell({
				"t0": 0.25, "t1": 0.76,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.0, 0.0],
				"scale0": [0.75, 1.15, 0.75], "scale1": [1.05, 1.35, 1.05],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.18,
				"hdr": 3.4, "turbulence": 0.18, "ease": S.EASE_PULSE,
			}),
			# Phase 3: white-hot shatter flash as the target breaks free
			S.shell({
				"t0": 0.72, "t1": 0.84,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.0, 0.0],
				"scale0": [0.65, 0.9, 0.65], "scale1": [2.2, 2.2, 2.2],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.7,
				"hdr": 5.2, "turbulence": 0.3, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 3: violent burst of tumbling ice shards flying outward
			S.solid({
				"t0": 0.73, "t1": 1.0, "count": 20, "seed_off": 97,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [0.18, 0.38, 0.18], "scale1": [0.07, 0.16, 0.07],
				"rot0": [0.0, 0.0, 0.0], "rot1": [4.5, 5.2, 3.8],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.35,
				"hdr": 2.5, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.55, "speed": 5.2,
				"gravity": -11.5, "drag": 1.2, "life_min": 0.55, "life_max": 1.0,
			}),
			# Lingering sparkling frost dust cloud settling after thaw
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.73, "t1": 1.0, "count": 24, "seed_off": 127,
				"pos0": [0.0, 0.9, 0.0], "pos1": [0.0, 1.3, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [1.05, 1.05, 1.05],
				"c0": 3, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 1.15, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.65, "speed": 2.4,
				"gravity": -0.7, "drag": 2.2, "turbulence": 0.45,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# 6-fold dendritic frost stars twinkling around the frozen prism & shatter
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.12, "t1": 0.96, "count": 24, "seed_off": 151,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 1.95, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.42,
				"hdr": 4.0, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.92, "speed": 1.6,
				"gravity": 0.2, "drag": 1.0, "swirl": 2.6, "turbulence": 0.35,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Glacial illumination pulsing at freeze lock and shatter
			S.light({
				"t0": 0.08, "t1": 0.95,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 4.2, "turbulence": 0.15, "light_range": 7.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
