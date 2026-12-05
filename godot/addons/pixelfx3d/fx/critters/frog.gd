extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/frog",
	"category": "critters",
	"theme": "limgrave-spirit-toad",
	"duration": 2.6,
	"loop": true,
	"scale": 1.0,
	"hit_time": 1.3,
	"shake": 0.05,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["nature_gold"],
		"layers": [
			# Leaping verdant spirit-toad body arcing upward and squashing on landing
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.30, 0.0], "pos1": [0.0, 1.42, 0.0],
				"scale0": [0.48, 0.30, 0.48], "scale1": [0.36, 0.50, 0.42],
				"rot0": [-0.15, 0.0, 0.0], "rot1": [0.22, 0.0, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.3, "style": S.SOLID_ROCK, "ease": S.EASE_PULSE,
			}),
			# Translucent marsh-spirit aura enveloping the leap silhouette
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.36, 0.0], "pos1": [0.0, 1.46, 0.0],
				"scale0": [0.56, 0.38, 0.58], "scale1": [0.46, 0.60, 0.48],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.7, "turbulence": 0.32, "ease": S.EASE_PULSE,
			}),
			# Takeoff marsh water ripple expanding on launch
			S.decal({
				"t0": 0.0, "t1": 0.50, "seed_off": 37,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [1.8, 1.0, 1.8],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 2.6, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Landing splash ring snapping out when the frog touches down
			S.decal({
				"t0": 0.52, "t1": 0.98, "seed_off": 53,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [1.7, 1.0, 1.7],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 2.9, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			# Golden marsh-fly buzzing in tight loops overhead
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 71,
				"pos0": [0.0, 1.68, 0.34], "pos1": [0.0, 1.72, 0.34],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.42,
				"hdr": 4.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.34, "speed": 2.2, "gravity": 0.05, "drag": 0.6,
				"swirl": 5.0, "turbulence": 0.8, "life_min": 0.45, "life_max": 0.9,
			}),
			# Dew drops & marsh spray kicked off the ground on each hop
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 89,
				"pos0": [0.0, 0.14, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 2.9, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_RING,
				"spread": 0.65, "speed": 2.4, "gravity": -5.6, "drag": 0.7,
				"life_min": 0.32, "life_max": 0.76,
			}),
			# Warm marsh-gold creature light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 0.82, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.5, "light_range": 6.2, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
