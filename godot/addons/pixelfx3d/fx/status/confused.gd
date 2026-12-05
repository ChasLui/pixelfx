extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/confused",
	"category": "status",
	"theme": "Frenzied Madness Arcane Haze",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.03,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#1B0E33", "#7B3FD1", "#E6A8FF", "#FFF6C8"],
		"layers": [
			# Unsteady vertigo floor abyssal spiral
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.2, 1.0, 2.2], "scale1": [2.5, 1.0, 2.5],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.2, "style": S.DECAL_ABYSS,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Primary tilted wobbling madness halo spinning around the head
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 23,
				"pos0": [0.0, 1.98, 0.0], "pos1": [0.0, 2.12, 0.0],
				"scale0": [0.68, 0.14, 0.68], "scale1": [0.84, 0.13, 0.84],
				"rot0": [0.36, 0.0, 0.24], "rot1": [-0.36, 6.2832, -0.24],
				"c0": 2, "c1": 3, "hdr": 4.8, "spread": 0.25, "stretch": 0.58,
				"turbulence": 0.48, "dark_core": 0.65,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Counter-tilted erratic confusion spiral orbiting higher above crown
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 37,
				"pos0": [0.0, 2.18, 0.0], "pos1": [0.0, 2.04, 0.0],
				"scale0": [0.52, 0.11, 0.52], "scale1": [0.62, 0.11, 0.62],
				"rot0": [-0.32, 0.0, -0.22], "rot1": [0.32, -6.2832, 0.22],
				"c0": 3, "c1": 1, "hdr": 4.4, "stretch": 0.52, "turbulence": 0.55,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Erratic psychic synapse bolts flickering between temples
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 7, "seed_off": 53,
				"pos0": [-0.42, 1.98, 0.0], "pos1": [0.42, 2.16, 0.0],
				"scale0": [0.042, 1.0, 0.042], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 5.4, "spread": 0.35, "speed": 18.0,
				"turbulence": 0.78, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_PULSE,
			}),
			# Orbiting delirium rune-glyphs swimming around the head
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 71,
				"pos0": [0.0, 2.02, 0.0], "pos1": [0.0, 2.28, 0.0],
				"scale0": [0.19, 0.19, 0.19], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.78, "speed": 1.4,
				"swirl": 3.0, "turbulence": 0.65, "stretch": 1.0,
				"life_min": 0.4, "life_max": 0.85,
			}),
			# Frenzied golden-violet sparks popping unpredictably from the haze
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 97,
				"pos0": [0.0, 1.95, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.025, 0.025, 0.025],
				"color": "#FFD266", "c1": 2, "hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.65, "speed": 2.6,
				"gravity": 0.65, "drag": 1.6, "swirl": 2.2, "turbulence": 0.85,
				"stretch": 2.6, "life_min": 0.25, "life_max": 0.65,
			}),
			# Swirling dark violet frenzy miasma fogging the mind
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.88, 0.0], "pos1": [0.0, 2.32, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.82, 0.82, 0.82],
				"color": "#261242", "alpha_in": 0.14, "alpha_out": 0.56,
				"hdr": 0.48, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.68, "speed": 0.95, "gravity": 0.4, "drag": 1.2,
				"swirl": 2.4, "turbulence": 0.65, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.88,
			}),
			# Unstable violet-amber delirium light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 2.05, 0.0], "pos1": [0.0, 2.05, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "light_range": 7.2,
				"turbulence": 0.48, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
