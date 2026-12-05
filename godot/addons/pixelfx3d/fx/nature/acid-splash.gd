extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/acid-splash",
	"category": "nature",
	"theme": "Corrosive Swamp Acid Splash",
	"duration": 2.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.36,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["poison"],
		"layers": [
			# Phase 1: plunging gob of caustic swamp acid dropping onto the stone
			S.shell({
				"t0": 0.0, "t1": 0.12, "seed_off": 11,
				"pos0": [0.0, 2.75, 0.0], "pos1": [0.0, 0.10, 0.0],
				"scale0": [0.24, 0.38, 0.24], "scale1": [0.32, 0.46, 0.32],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.05,
				"hdr": 3.8, "turbulence": 0.38, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: hero impact cross-flare & caustic splash dome
			S.burst({
				"t0": 0.10, "t1": 0.24, "count": 4, "seed_off": 19,
				"pos0": [0.0, 0.24, 0.0], "pos1": [0.0, 0.42, 0.0],
				"scale0": [1.45, 0.58, 1.0], "scale1": [0.16, 0.10, 0.16],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.50,
				"hdr": 6.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.18, "speed": 0.4, "stretch": 1.0, "ease": S.EASE_POP,
				"life_min": 0.55, "life_max": 1.0,
			}),
			S.shell({
				"t0": 0.10, "t1": 0.30, "seed_off": 29,
				"pos0": [0.0, 0.16, 0.0], "pos1": [0.0, 0.46, 0.0],
				"scale0": [0.34, 0.26, 0.34], "scale1": [1.72, 1.05, 1.72],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.62,
				"hdr": 4.5, "turbulence": 0.52, "ease": S.EASE_OUT_CUBIC,
			}),
			# Flared acid splash crown ribbon surging outward from impact
			S.ribbon({
				"t0": 0.11, "t1": 0.42, "count": 2, "seed_off": 37,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 0.68, 0.0],
				"scale0": [0.65, 0.32, 0.65], "scale1": [2.15, 0.52, 2.15],
				"rot0": [0.14, 0.0, 0.10], "rot1": [0.24, 2.4, -0.10],
				"c0": 3, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.52,
				"hdr": 3.8, "stretch": 0.62, "turbulence": 0.42, "ease": S.EASE_OUT_CUBIC,
			}),
			# Spattering heavy corrosive droplets arcing out into the arena
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.10, "t1": 0.58, "count": 30, "seed_off": 47,
				"pos0": [0.0, 0.16, 0.0], "pos1": [0.0, 1.32, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.07, 0.07, 0.07],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.38,
				"hdr": 1.6, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_CONE, "spread": 0.68, "speed": 5.6,
				"gravity": -12.0, "drag": 0.78, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# High-velocity caustic spray jets snapping radially on impact
			S.burst({
				"t0": 0.10, "t1": 0.46, "count": 22, "seed_off": 61,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 1.10, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.46,
				"hdr": 4.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.74, "speed": 7.2,
				"gravity": -11.0, "drag": 1.15, "stretch": 2.6,
				"life_min": 0.35, "life_max": 0.80,
			}),
			# Phase 3: glowing dissolved pit & corrosive floor fissures
			S.decal({
				"t0": 0.10, "t1": 0.98, "seed_off": 73,
				"pos0": [0.0, 0.026, 0.0], "pos1": [0.0, 0.026, 0.0],
				"scale0": [0.60, 1.0, 0.60], "scale1": [3.05, 1.0, 3.05],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.34,
				"hdr": 3.3, "style": S.DECAL_ABYSS, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.12, "t1": 0.94, "seed_off": 89,
				"pos0": [0.0, 0.034, 0.0], "pos1": [0.0, 0.034, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [2.40, 1.0, 2.40],
				"c0": 3, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 2.8, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_QUAD,
			}),
			# Boiling chartreuse acid beads spitting up from the sizzling pit
			S.stream({
				"t0": 0.14, "t1": 0.92, "count": 24, "seed_off": 103,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 4.0, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.05, "speed": 2.3,
				"gravity": -6.5, "drag": 0.80, "stretch": 1.0,
				"life_min": 0.30, "life_max": 0.72,
			}),
			# Billowing corrosive steam curling up off the dissolving stone
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.12, "t1": 1.0, "count": 26, "seed_off": 127,
				"pos0": [0.0, 0.16, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [0.44, 0.44, 0.44], "scale1": [1.45, 1.45, 1.45],
				"color": "#243818", "alpha_in": 0.16, "alpha_out": 0.54,
				"hdr": 0.62, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.05, "speed": 1.4,
				"gravity": 1.05, "drag": 0.85, "swirl": 1.5, "turbulence": 0.56,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.95,
			}),
			# Sizzling chartreuse caustic floor light
			S.light({
				"t0": 0.10, "t1": 0.94, "seed_off": 149,
				"pos0": [0.0, 0.58, 0.0], "pos1": [0.0, 0.58, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.45,
				"hdr": 4.4, "turbulence": 0.30, "light_range": 8.0,
				"ease": S.EASE_OUT_QUAD,
			}),
		],
	}
