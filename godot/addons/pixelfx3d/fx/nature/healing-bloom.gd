extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/healing-bloom",
	"category": "nature",
	"theme": "Minor Erdtree Blessing Bloom",
	"duration": 3.3,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.58,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["nature_gold"],
		"layers": [
			# Phase 1: sacred Erdtree rune circle unfurling on the ground
			S.decal({
				"t0": 0.0, "t1": 0.94,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [3.2, 1.0, 3.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.05, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.35,
				"hdr": 3.0, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_CUBIC,
			}),
			# Sprouting emerald stem & luminous crystal bud rising from the earth
			S.solid({
				"t0": 0.04, "t1": 0.72, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.35, 0.0],
				"scale0": [0.1, 0.15, 0.1], "scale1": [0.36, 1.05, 0.36],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.2, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.3,
				"hdr": 2.2, "style": S.SOLID_CRYSTAL, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 2: unfurling golden-rose blossom petal ring opening outward
			S.ribbon({
				"t0": 0.22, "t1": 0.8, "count": 3, "seed_off": 41,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.35, 0.25, 0.35], "scale1": [1.45, 0.45, 1.45],
				"rot0": [0.35, 0.0, 0.0], "rot1": [0.85, 2.1, 0.0],
				"c0": 2, "c1": 3, "color": "#F4A6C2",
				"alpha_in": 0.14, "alpha_out": 0.4,
				"hdr": 3.4, "arc_span": 0.85, "stretch": 0.4,
				"turbulence": 0.15, "ease": S.EASE_OUT_CUBIC,
			}),
			# Radiant golden Erdtree flower heart blooming with warm healing flare
			S.shell({
				"t0": 0.26, "t1": 0.62,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.55, 1.55, 1.55],
				"c0": 3, "c1": 2, "color": "#FFE47A",
				"alpha_in": 0.08, "alpha_out": 0.65,
				"hdr": 4.8, "turbulence": 0.2, "ease": S.EASE_OUT_CUBIC,
			}),
			# Ascending translucent golden grace light shaft
			S.beam({
				"t0": 0.28, "t1": 0.82,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 3.9, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [1.15, 1.0, 1.15],
				"c0": 3, "c1": 2, "color": "#FFE896",
				"alpha_in": 0.12, "alpha_out": 0.55,
				"hdr": 3.2, "style": S.BEAM_PILLAR, "speed": 1.8,
				"swirl": 1.2, "turbulence": 0.15, "ease": S.EASE_OUT_QUAD,
			}),
			# Phase 3: curled detached petals & golden Erdtree leaves lifting gently skyward
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.3, "t1": 1.0, "count": 28, "seed_off": 83,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 2.8, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.08, 0.08, 0.08],
				"c0": 3, "c1": 2, "color": "#FFD8E4",
				"alpha_in": 0.12, "alpha_out": 0.45,
				"hdr": 2.8, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_HELIX, "spread": 1.15, "speed": 1.35,
				"gravity": 0.85, "drag": 0.7, "swirl": 2.2, "turbulence": 0.45,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Twinkling restorative grace motes & 4-point cross flares
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.25, "t1": 0.96, "count": 22, "seed_off": 127,
				"pos0": [0.0, 0.5, 0.0], "pos1": [0.0, 2.6, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "color": "#FFF2A6",
				"alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.35, "speed": 1.1,
				"gravity": 0.95, "drag": 0.65, "swirl": 1.4, "turbulence": 0.3,
				"life_min": 0.45, "life_max": 0.9,
			}),
			# Warm golden-emerald restorative light
			S.light({
				"t0": 0.18, "t1": 0.92,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.55, 0.0],
				"c0": 3, "c1": 2, "color": "#FFE480",
				"alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.5, "turbulence": 0.12, "light_range": 8.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
