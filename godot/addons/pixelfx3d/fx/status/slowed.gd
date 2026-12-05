extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/slowed",
	"category": "status",
	"theme": "Gravity Shackles & Frostbite Weight",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#120B24", "#4D3385", "#9B86D9", "#E8E2FF"],
		"layers": [
			# Heavy gravity sinkhole mire dragging footsteps downward
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.024, 0.0], "pos1": [0.0, 0.024, 0.0],
				"scale0": [2.9, 1.0, 2.9], "scale1": [3.2, 1.0, 3.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -0.7854, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.4, "style": S.DECAL_ABYSS,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Hex-shackle binding seal locked around the ankles
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [2.2, 1.0, 2.2], "scale1": [2.2, 1.0, 2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.5708, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Crushing dark-core gravity shackle bands sinking from waist to boots
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 29,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 0.16, 0.0],
				"scale0": [1.15, 0.16, 1.15], "scale1": [1.32, 0.18, 1.32],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.4, "spread": 0.45, "stretch": 0.58,
				"dark_core": 1.0, "alpha_in": 0.06, "alpha_out": 0.22,
				"ease": S.EASE_IN_QUAD,
			}),
			# Tight ankle-chain cuff ring binding the lower legs
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 43,
				"pos0": [0.0, 0.24, 0.0], "pos1": [0.0, 0.24, 0.0],
				"scale0": [0.95, 0.14, 0.95], "scale1": [1.02, 0.14, 1.02],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.8, "stretch": 0.55, "dark_core": 0.85,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Heavy obsidian gravitational anchor stones orbiting slowly near ankles
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 59,
				"pos0": [0.0, 0.42, 0.0], "pos1": [0.0, 0.36, 0.0],
				"scale0": [0.16, 0.24, 0.16], "scale1": [0.16, 0.24, 0.16],
				"c0": 1, "c1": 2, "hdr": 2.6, "style": S.SOLID_ROCK,
				"dark_core": 0.85, "emit_mode": S.EMIT_ORBIT, "spread": 1.05,
				"speed": 0.8, "swirl": 1.0, "alpha_in": 0.04, "alpha_out": 0.04,
				"life_min": 0.9, "life_max": 1.0,
			}),
			# Downward-pressing gravity drag lines pulling the silhouette into the ground
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 83,
				"pos0": [0.0, 2.15, 0.0], "pos1": [0.0, 0.10, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.95, "speed": 1.8,
				"gravity": -5.4, "drag": 0.8, "stretch": 2.8,
				"life_min": 0.35, "life_max": 0.78,
			}),
			# Sinking frost-gravity rune shackles drifting heavily down
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 113,
				"pos0": [0.0, 1.85, 0.0], "pos1": [0.0, 0.12, 0.0],
				"scale0": [0.17, 0.17, 0.17], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 1, "hdr": 4.0, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.05, "speed": 0.65,
				"gravity": -1.4, "drag": 1.2, "swirl": -0.8, "turbulence": 0.18,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			# Heavy low-ground indigo pressure mist hugging the stone
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 149,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 0.35, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [1.12, 1.12, 1.12],
				"color": "#1E1438", "alpha_in": 0.14, "alpha_out": 0.58,
				"hdr": 0.46, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.15, "speed": 0.85, "gravity": -0.35, "drag": 1.5,
				"swirl": -0.9, "turbulence": 0.38, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.92,
			}),
			# Somber deep-indigo gravity light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.65, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.8, "light_range": 7.4,
				"turbulence": 0.14, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
