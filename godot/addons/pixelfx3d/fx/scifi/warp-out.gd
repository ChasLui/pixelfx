extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/warp-out",
	"category": "scifi",
	"theme": "astral_extraction_beam",
	"duration": 2.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.22,
	"shake": 0.22,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			# Phase 1: Floor hex extraction pad ignites & pulls energy inward
			S.decal({
				"t0": 0.0, "t1": 0.72, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [2.8, 1.0, 2.8], "scale1": [0.5, 1.0, 0.5],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "style": S.DECAL_HEX,
				"alpha_in": 0.12, "alpha_out": 0.45, "ease": S.EASE_IN_QUAD,
			}),
			# Body outline flickers and flashes blinding white before dematerialization
			S.shell({
				"t0": 0.04, "t1": 0.44, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.62, 1.12, 0.62], "scale1": [0.85, 1.48, 0.85],
				"c0": 3, "c1": 2, "hdr": 5.8, "turbulence": 0.45,
				"alpha_in": 0.2, "alpha_out": 0.35, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: Extraction light pillar ignites and lifts off the floor skyward
			S.beam({
				"t0": 0.28, "t1": 0.86, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 7.6, 0.0],
				"scale0": [1.05, 1.0, 1.05], "scale1": [0.06, 1.0, 0.06],
				"c0": 2, "c1": 3, "hdr": 5.2, "style": S.BEAM_PILLAR,
				"speed": 9.0, "swirl": 3.0, "turbulence": 0.18,
				"alpha_in": 0.1, "alpha_out": 0.4, "ease": S.EASE_IN_OUT,
			}),
			# Rising pinch ring climbing upward from feet to sky
			S.ribbon({
				"t0": 0.28, "t1": 0.82, "count": 2, "seed_off": 71,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 4.6, 0.0],
				"scale0": [1.18, 0.16, 1.18], "scale1": [0.35, 0.14, 0.35],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "stretch": 0.55, "turbulence": 0.15,
				"alpha_in": 0.1, "alpha_out": 0.35, "ease": S.EASE_IN_QUAD,
			}),
			# Body dissolving into fast upward-streaming light streaks
			S.stream({
				"t0": 0.26, "t1": 0.85, "count": 40, "seed_off": 97,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 4.5, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.58, "speed": 5.4,
				"gravity": 6.5, "drag": 0.2, "swirl": 2.4, "stretch": 4.2,
				"life_min": 0.3, "life_max": 0.75,
			}),
			# Phase 3: Final skyward pinch snap & starlight cross-flare
			S.burst({
				"t0": 0.76, "t1": 1.0, "count": 6, "seed_off": 131,
				"pos0": [0.0, 3.2, 0.0], "pos1": [0.0, 4.2, 0.0],
				"scale0": [0.75, 0.75, 0.75], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_LINE, "spread": 0.12, "speed": 1.2,
				"life_min": 0.45, "life_max": 0.95,
			}),
			S.bolts({
				"t0": 0.68, "t1": 0.92, "count": 7, "seed_off": 163,
				"pos0": [0.0, 1.6, 0.0], "pos1": [0.0, 6.2, 0.0],
				"scale0": [0.07, 1.0, 0.07], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.32, "speed": 24.0,
				"turbulence": 0.65, "alpha_in": 0.08, "alpha_out": 0.55,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Rising extraction light climbing into the sky
			S.light({
				"t0": 0.15, "t1": 0.92, "seed_off": 197,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 4.0, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.8, "light_range": 9.5,
				"alpha_in": 0.12, "alpha_out": 0.55, "ease": S.EASE_PULSE,
			}),
		],
	}
