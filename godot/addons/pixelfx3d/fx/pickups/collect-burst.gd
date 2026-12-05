extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/collect-burst",
	"category": "pickups",
	"theme": "grace-absorption",
	"duration": 1.35,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.20,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#2B0C26", "#9E2B8A", "#F57CE6", "#FFF7FF"],
		"layers": [
			# Phase 1: Crisp white-hot radial absorption flash
			S.shell({
				"t0": 0.0, "t1": 0.28, "seed_off": 11,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [1.05, 1.05, 1.05],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 5.8, "turbulence": 0.18, "ease": S.EASE_OUT_CUBIC,
			}),
			# Razor 4-point cross flash at impact center
			S.burst({
				"t0": 0.0, "t1": 0.30, "count": 5, "seed_off": 23,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [0.48, 0.48, 0.48], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.5,
				"hdr": 6.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.08, "speed": 0.4, "gravity": 0.0, "drag": 3.0,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# Fast snapping shockwave ribbon around collection point
			S.ribbon({
				"t0": 0.02, "t1": 0.42, "seed_off": 37,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [0.35, 0.26, 0.35], "scale1": [1.65, 0.18, 1.65],
				"rot0": [0.18, 0.0, 0.12], "rot1": [0.18, 4.2, -0.12],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 4.8, "stretch": 0.45, "turbulence": 0.2, "ease": S.EASE_OUT_CUBIC,
			}),
			# Ground shockwave ring echo
			S.decal({
				"t0": 0.04, "t1": 0.62, "seed_off": 51,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [2.45, 1.0, 2.45],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.55,
				"hdr": 3.8, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 2: Curving star-sparks flung outward and braked by drag
			S.burst({
				"t0": 0.05, "t1": 0.96, "count": 28, "seed_off": 67,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.48,
				"hdr": 5.0, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.25, "speed": 4.6, "gravity": 0.6, "drag": 2.4,
				"swirl": 2.8, "turbulence": 0.45, "life_min": 0.45, "life_max": 0.98,
			}),
			# Phase 3: Lingering rising engraved rune motes after absorption
			S.burst({
				"t0": 0.14, "t1": 0.98, "count": 16, "seed_off": 83,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 2.1, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.5,
				"hdr": 3.8, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.72, "speed": 1.4, "gravity": 1.65, "drag": 0.9,
				"swirl": 1.8, "turbulence": 0.35, "life_min": 0.55, "life_max": 0.98,
			}),
			# Crisp absorption light flash
			S.light({
				"t0": 0.0, "t1": 0.92, "seed_off": 97,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.1, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.55,
				"hdr": 5.4, "light_range": 7.5, "ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
