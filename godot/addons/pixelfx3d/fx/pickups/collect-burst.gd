extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/collect-burst",
	"category": "pickups",
	"theme": "Remembrance Grace Absorption",
	"duration": 1.35,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.22,
	"shake": 0.16,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": ["#2B0C26", "#9E2B8A", "#F57CE6", "#FFF7FF"],
		"layers": [
			# Phase 1: blinding anamorphic cross-flare & radial absorption dome
			S.burst({
				"t0": 0.0, "t1": 0.34, "count": 5, "seed_off": 11,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [1.65, 0.62, 1.0], "scale1": [0.14, 0.08, 0.14],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.50,
				"hdr": 7.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.10, "speed": 0.4, "gravity": 0.0, "drag": 3.0,
				"stretch": 1.0, "ease": S.EASE_POP, "life_min": 0.55, "life_max": 0.95,
			}),
			S.shell({
				"t0": 0.0, "t1": 0.32, "seed_off": 23,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [1.22, 1.22, 1.22],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 6.2, "turbulence": 0.20, "ease": S.EASE_OUT_CUBIC,
			}),
			# Vertical ascension light-beam carrying the absorbed essence upward
			S.beam({
				"t0": 0.02, "t1": 0.52, "seed_off": 31,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 3.25, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [0.14, 1.0, 0.14],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.8, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 4.4, "style": S.BEAM_PILLAR, "speed": 3.2,
				"swirl": 2.4, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 2: twin snapping calligraphic shockwave ribbons
			S.ribbon({
				"t0": 0.02, "t1": 0.46, "count": 2, "seed_off": 43,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.02, 0.0],
				"scale0": [0.38, 0.28, 0.38], "scale1": [1.85, 0.22, 1.85],
				"rot0": [0.22, 0.0, 0.16], "rot1": [0.22, 4.4, -0.16],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 5.2, "stretch": 0.48, "turbulence": 0.22, "ease": S.EASE_OUT_CUBIC,
			}),
			# Ground absorption ring & etched relic rune echo
			S.decal({
				"t0": 0.03, "t1": 0.68, "seed_off": 59,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [0.40, 1.0, 0.40], "scale1": [2.75, 1.0, 2.75],
				"c0": 3, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 4.4, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.04, "t1": 0.85, "seed_off": 67,
				"pos0": [0.0, 0.022, 0.0], "pos1": [0.0, 0.022, 0.0],
				"scale0": [0.95, 1.0, 0.95], "scale1": [1.95, 1.0, 1.95],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.8, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 3.0, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_QUAD,
			}),
			# Curving star-sparks & crisp light streaks snapping radially
			S.burst({
				"t0": 0.04, "t1": 0.96, "count": 26, "seed_off": 79,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.26, "speed": 4.8, "gravity": 0.65, "drag": 2.3,
				"swirl": 2.8, "turbulence": 0.42, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.98,
			}),
			S.burst({
				"t0": 0.03, "t1": 0.68, "count": 24, "seed_off": 89,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.46,
				"hdr": 5.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.24, "speed": 6.8, "gravity": 0.2, "drag": 2.2,
				"stretch": 2.8, "life_min": 0.35, "life_max": 0.80,
			}),
			# Phase 3: lingering rising remembrance runes & soft dusk mist
			S.burst({
				"t0": 0.12, "t1": 0.98, "count": 16, "seed_off": 103,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.035, 0.035, 0.035],
				"c0": 3, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.50,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.76, "speed": 1.5, "gravity": 1.75, "drag": 0.9,
				"swirl": 2.0, "turbulence": 0.35, "stretch": 1.0,
				"life_min": 0.55, "life_max": 0.98,
			}),
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.08, "t1": 0.96, "count": 12, "seed_off": 119,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.92, 0.92, 0.92],
				"color": "#2A1228", "alpha_in": 0.14, "alpha_out": 0.58,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.52, "speed": 2.0, "gravity": 0.5, "drag": 1.8,
				"stretch": 1.0, "life_min": 0.50, "life_max": 0.96,
			}),
			# Crisp absorption light flash
			S.light({
				"t0": 0.0, "t1": 0.92, "seed_off": 137,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 6.0, "light_range": 8.4, "ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
