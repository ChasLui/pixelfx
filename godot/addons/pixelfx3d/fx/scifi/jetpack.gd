extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/jetpack",
	"category": "scifi",
	"theme": "furnace_thruster_plume",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Left furnace thruster roaring downward flame jet
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.48, -0.26], "pos1": [0.0, 0.14, -0.28],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.08, 1.0, 0.08],
				"c0": 3, "c1": 1, "hdr": 5.8, "style": S.BEAM_FLAME,
				"speed": 14.0, "swirl": 3.2, "turbulence": 0.35,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Right furnace thruster roaring downward flame jet
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.48, 0.26], "pos1": [0.0, 0.14, 0.28],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.08, 1.0, 0.08],
				"c0": 3, "c1": 1, "hdr": 5.8, "style": S.BEAM_FLAME,
				"speed": 14.0, "swirl": -3.2, "turbulence": 0.35,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# White-hot nozzle shock-diamond cores directly under twin exhausts
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.32, 0.0], "pos1": [0.0, 1.26, 0.0],
				"scale0": [0.24, 0.34, 0.56], "scale1": [0.28, 0.42, 0.62],
				"c0": 3, "c1": 2, "hdr": 6.4, "turbulence": 0.4,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Ground heatwash scorch ring pulsing beneath thruster blast
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 71,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [1.3, 1.0, 1.3], "scale1": [2.2, 1.0, 2.2],
				"c0": 2, "c1": 1, "hdr": 3.4, "style": S.DECAL_RING,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# High-velocity downward thrust sparks spraying off the ground
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 97,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.32, "speed": 7.5,
				"gravity": -2.5, "drag": 1.4, "stretch": 3.4,
				"life_min": 0.2, "life_max": 0.55,
			}),
			# Billowing fire-lit exhaust smoke rolling outward across the floor
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 0.25, 0.0],
				"scale0": [0.30, 0.30, 0.30], "scale1": [1.18, 1.18, 1.18],
				"color": "#453A44", "c1": 0, "hdr": 0.45,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 0.45, "speed": 3.2, "gravity": 0.6, "drag": 2.2,
				"swirl": 1.4, "turbulence": 0.55, "life_min": 0.4, "life_max": 0.9,
			}),
			# Intense fiery jetpack under-glow light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.95, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.4, "light_range": 8.5,
				"turbulence": 0.45, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
