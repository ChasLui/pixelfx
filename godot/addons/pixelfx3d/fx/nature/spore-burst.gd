extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/spore-burst",
	"category": "nature",
	"theme": "Scarlet & Ancestral Fungal Spore Puff",
	"duration": 3.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.08,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["scarlet_rot"],
		"layers": [
			# Creeping Scarlet Rot mycelial tendrils blooming beneath the sprouting cap
			S.decal({
				"t0": 0.0, "t1": 0.92,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [3.6, 1.0, 3.6],
				"c0": 1, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 3.4, "style": S.DECAL_ABYSS, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 1: toadstool stalk & cap pushing up, swelling & trembling before pop
			S.solid({
				"t0": 0.0, "t1": 0.32, "count": 1, "seed_off": 19,
				"pos0": [0.0, -0.1, 0.0], "pos1": [0.0, 0.15, 0.0],
				"scale0": [0.18, 0.15, 0.18], "scale1": [0.32, 0.85, 0.32],
				"c0": 0, "c1": 1, "alpha_in": 0.15, "alpha_out": 0.12,
				"hdr": 1.2, "style": S.SOLID_ROCK, "ease": S.EASE_OUT_QUAD,
			}),
			S.shell({
				"t0": 0.04, "t1": 0.34,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 0.92, 0.0],
				"scale0": [0.22, 0.18, 0.22], "scale1": [0.95, 0.58, 0.95],
				"c0": 1, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.15,
				"hdr": 3.4, "turbulence": 0.45, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: bioluminescent gill flash as the cap squashes & bursts
			S.shell({
				"t0": 0.28, "t1": 0.46,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.55, 0.45, 0.55], "scale1": [2.25, 1.75, 2.25],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.7,
				"hdr": 4.8, "turbulence": 0.4, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 3: heavy self-shadowed billowing Scarlet Rot miasma cloud
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.29, "t1": 0.98, "count": 36, "seed_off": 67,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.54, 0.54, 0.54], "scale1": [1.85, 1.85, 1.85],
				"c0": 1, "c1": 0, "alpha_in": 0.08, "alpha_out": 0.52,
				"hdr": 0.58, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.55, "speed": 3.0,
				"gravity": 0.25, "drag": 1.85, "turbulence": 0.6,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Curled glowing Aeonia rot flakes fluttering outward
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.30, "t1": 1.0, "count": 26, "seed_off": 91,
				"pos0": [0.0, 0.9, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.07, 0.07, 0.07],
				"c0": 3, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 2.8, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.62, "speed": 3.6,
				"gravity": -1.0, "drag": 2.2, "swirl": 1.5, "turbulence": 0.62,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Dense constellation of glowing rot spores drifting down twinkling
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.29, "t1": 1.0, "count": 28, "seed_off": 107,
				"pos0": [0.0, 0.9, 0.0], "pos1": [0.0, 1.6, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 3.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.65, "speed": 3.8,
				"gravity": -1.15, "drag": 2.35, "swirl": 1.2, "turbulence": 0.65,
				"life_min": 0.6, "life_max": 1.0,
			}),
			# Sparkling crimson-ochre rot motes mixed into the spore drift
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.3, "t1": 0.96, "count": 20, "seed_off": 149,
				"pos0": [0.0, 0.9, 0.0], "pos1": [0.0, 1.3, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.03, 0.03, 0.03],
				"c0": 1, "c1": 3, "color": "#E86C7E",
				"alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 4.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.5, "speed": 2.8,
				"gravity": -0.75, "drag": 2.2, "turbulence": 0.55,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Bioluminescent fungal burst light
			S.light({
				"t0": 0.22, "t1": 0.85,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.55,
				"hdr": 4.4, "turbulence": 0.18, "light_range": 8.0,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
