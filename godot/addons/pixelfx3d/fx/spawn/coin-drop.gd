extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/coin-drop",
	"category": "spawn",
	"theme": "Golden Rune Relic Shower",
	"duration": 2.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.42,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Phase 1: Warm Erdtree bloom shell bursting open at drop origin
			S.shell({
				"t0": 0.0, "t1": 0.34, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.65, 1.65, 1.65],
				"c0": 3, "c1": 2, "hdr": 5.4, "turbulence": 0.26,
				"alpha_in": 0.05, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			# Hero anamorphic golden treasure glint flash
			S.burst({
				"t0": 0.02, "t1": 0.36, "count": 4, "seed_off": 23,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [2.1, 0.46, 1.0], "scale1": [2.8, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.14,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.55,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Graceful upward calligraphic grace ribbon ring celebrating drop
			S.ribbon({
				"t0": 0.04, "t1": 0.48, "count": 2, "seed_off": 37,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.55, 0.18, 0.55], "scale1": [1.85, 0.12, 1.85],
				"rot0": [0.12, 0.0, 0.0], "rot1": [0.12, 4.2, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.6, "spread": 0.25, "stretch": 0.55,
				"alpha_in": 0.06, "alpha_out": 0.52, "ease": S.EASE_OUT_CUBIC,
			}),
			# Tumbling 3D faceted golden rune-coins arcing in a celebratory fountain
			S.solid({
				"t0": 0.02, "t1": 0.94, "count": 18, "seed_off": 53,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.16, 0.16, 0.05], "scale1": [0.14, 0.14, 0.045],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 9.4248, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_CONE, "spread": 0.88, "speed": 5.4,
				"gravity": -10.8, "drag": 0.42, "life_min": 0.65, "life_max": 1.0,
			}),
			# Sharp golden sparkle streaks bursting out with the coins
			S.burst({
				"t0": 0.03, "t1": 0.58, "count": 28, "seed_off": 71,
				"pos0": [0.0, 1.10, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.95, "speed": 5.8,
				"gravity": -5.2, "drag": 1.6, "stretch": 2.8,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# Floating Erdtree rune glyphs lingering over the scattered hoard
			S.stream({
				"t0": 0.08, "t1": 0.98, "count": 22, "seed_off": 97,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 2.3, 0.0],
				"scale0": [0.17, 0.17, 0.17], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_RING, "spread": 1.35, "speed": 1.2,
				"gravity": 1.1, "drag": 0.9, "swirl": 1.4, "turbulence": 0.32,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			# Warm golden shimmer dust settling around the coins
			S.stream({
				"t0": 0.06, "t1": 1.0, "count": 20, "seed_off": 131,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.9, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.25, "speed": 1.4,
				"gravity": -1.2, "drag": 1.4, "turbulence": 0.45, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Radiant golden rune circle beneath the hoard
			S.decal({
				"t0": 0.04, "t1": 0.96, "count": 1, "seed_off": 157,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.9, 1.0, 0.9], "scale1": [3.1, 1.0, 3.1],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.4, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.4, "style": S.DECAL_RUNE,
				"alpha_in": 0.08, "alpha_out": 0.52, "ease": S.EASE_OUT_CUBIC,
			}),
			# Warm golden drop illumination
			S.light({
				"t0": 0.0, "t1": 0.92, "seed_off": 197,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 0.85, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "light_range": 9.2,
				"alpha_in": 0.05, "alpha_out": 0.62, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
