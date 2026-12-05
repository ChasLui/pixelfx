extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/falling-leaves",
	"category": "weather",
	"theme": "erdtree-golden-leaves",
	"duration": 10.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Iconic curled Erdtree golden leaves drifting & swirling softly across the arena
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 70, "seed_off": 13,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 8.4, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.20, 0.20, 0.20],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 2.6, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 10.5, "speed": 1.65, "gravity": -0.82, "drag": 1.35,
				"swirl": 1.65, "turbulence": 1.25, "life_min": 0.34, "life_max": 0.64,
			}),
			# Heavier tarnished-bronze & autumn leaves tumbling with pendulum sway
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 38, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 7.2, 0.0], "pos1": [0.0, 0.05, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.24, 0.24, 0.24],
				"c0": 1, "c1": 0, "alpha_in": 0.12, "alpha_out": 0.42,
				"hdr": 1.8, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 9.0, "speed": 1.4, "gravity": -0.92, "drag": 1.15,
				"swirl": 1.35, "turbulence": 1.15, "life_min": 0.32, "life_max": 0.60,
			}),
			# Luminous Erdtree Grace pollen suspended in the golden wind
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 34, "seed_off": 43,
				"pos0": [0.0, 5.8, 0.0], "pos1": [0.0, 0.4, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 9.5, "speed": 0.75, "gravity": -0.22, "drag": 1.1,
				"swirl": 1.0, "turbulence": 0.95, "life_min": 0.35, "life_max": 0.68,
			}),
			# Warm slanted golden Erdtree sunbeams cutting diagonally through the canopy
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 61,
				"pos0": [-0.6, 0.0, 0.4], "pos1": [3.4, 9.6, -2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.35, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [0.85, 1.0, 0.85],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.05, "style": S.BEAM_PILLAR, "spread": 2.4, "swirl": 0.35,
				"ease": S.EASE_PULSE,
			}),
			# Dappled warm golden leaf-glow cast onto the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [7.0, 1.0, 7.0], "scale1": [7.8, 1.0, 7.8],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 1.5, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Warm golden Erdtree ambient light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 5.6, 0.0], "pos1": [0.0, 5.6, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.9, "light_range": 19.0, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
