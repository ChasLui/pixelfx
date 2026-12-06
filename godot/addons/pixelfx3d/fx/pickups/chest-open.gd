extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/chest-open",
	"category": "pickups",
	"theme": "erdtree-treasure",
	"duration": 4.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.12,
	"shake": 0.22,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Phase 1: Floor Erdtree seal warming before the lid bursts open
			S.decal({
				"t0": 0.0, "t1": 0.88, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.95, 1.0, 0.95], "scale1": [2.45, 1.0, 2.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.25, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 2.6, "style": S.DECAL_RUNE, "ease": S.EASE_OUT_QUAD,
			}),
			# Lock-break glint anticipation at chest rim
			S.burst({
				"t0": 0.04, "t1": 0.24, "count": 8, "seed_off": 19,
				"pos0": [0.0, 0.52, 0.18], "pos1": [0.0, 0.68, 0.22],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.22, "speed": 1.4, "gravity": 0.4, "drag": 2.0,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Phase 2: Blinding white-gold hero flash + anamorphic Site-of-Grace flare
			S.shell({
				"t0": 0.17, "t1": 0.40, "seed_off": 29,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [0.22, 0.18, 0.22], "scale1": [1.55, 1.35, 1.55],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.4, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 5.6, "turbulence": 0.32, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.17, "t1": 0.38, "count": 4, "seed_off": 35,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [2.2, 0.68, 1.0], "scale1": [0.22, 0.10, 0.22],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.62,
				"hdr": 6.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.24, "speed": 0.6, "ease": S.EASE_POP,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Towering golden treasure light shaft erupting from chest interior
			S.beam({
				"t0": 0.18, "t1": 0.86, "seed_off": 41,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 4.9, 0.0],
				"scale0": [0.34, 1.0, 0.34], "scale1": [0.82, 1.0, 0.82],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.2, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.BEAM_PILLAR, "swirl": 1.6,
				"turbulence": 0.22, "ease": S.EASE_OUT_QUAD,
			}),
			# Ground shockwave ring snapping outward on chest pop
			S.decal({
				"t0": 0.18, "t1": 0.52, "seed_off": 53,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [3.2, 1.0, 3.2],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 4.4, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 3: Erupting faceted golden relics & jewels arcing outward
			S.solid({
				"t0": 0.20, "t1": 0.78, "count": 12, "seed_off": 67,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 2.1, 0.0],
				"scale0": [0.16, 0.24, 0.14], "scale1": [0.06, 0.10, 0.06],
				"rot0": [0.0, 0.0, 0.0], "rot1": [3.6, 5.2, 2.4],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.38,
				"hdr": 3.4, "style": S.SOLID_CRYSTAL, "emit_mode": S.EMIT_CONE,
				"spread": 0.55, "speed": 4.6, "gravity": -6.2, "drag": 0.65,
				"swirl": 0.9, "life_min": 0.55, "life_max": 0.96,
			}),
			# Sparkling star fountain shower
			S.burst({
				"t0": 0.20, "t1": 0.94, "count": 36, "seed_off": 83,
				"pos0": [0.0, 0.58, 0.0], "pos1": [0.0, 2.6, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 4.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_CONE,
				"spread": 0.75, "speed": 4.2, "gravity": -2.4, "drag": 1.35,
				"swirl": 1.4, "turbulence": 0.55, "life_min": 0.45, "life_max": 0.98,
			}),
			# Lingering helical Great Rune motes rising out of the open chest
			S.stream({
				"t0": 0.22, "t1": 0.98, "count": 24, "seed_off": 97,
				"pos0": [0.0, 0.52, 0.0], "pos1": [0.0, 3.3, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.52,
				"hdr": 4.4, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.68, "speed": 1.6, "gravity": 1.25, "drag": 0.55,
				"swirl": 2.2, "turbulence": 0.4, "life_min": 0.4, "life_max": 0.9,
			}),
			# Warm golden chest light impulse & linger
			S.light({
				"t0": 0.0, "t1": 0.96, "seed_off": 109,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.8, "light_range": 9.0, "turbulence": 0.18,
				"ease": S.EASE_OUT_QUAD,
			}),
		],
	}
