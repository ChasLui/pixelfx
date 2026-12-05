extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/frog",
	"category": "critters",
	"theme": "Limgrave Mistwood Spirit Toad",
	"duration": 2.6,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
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
				"pos0": [0.0, 0.30, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.50, 0.30, 0.50], "scale1": [0.36, 0.52, 0.42],
				"rot0": [-0.16, 0.0, 0.0], "rot1": [0.24, 0.0, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.6, "style": S.SOLID_ROCK, "ease": S.EASE_PULSE,
			}),
			# Translucent marsh-spirit aura enveloping the leap silhouette
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.36, 0.0], "pos1": [0.0, 1.52, 0.0],
				"scale0": [0.60, 0.40, 0.62], "scale1": [0.48, 0.64, 0.50],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.1, "turbulence": 0.36, "ease": S.EASE_PULSE,
			}),
			# Calligraphic verdant leap-wake ribbon curling around the hop apex
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 31,
				"pos0": [0.0, 0.34, 0.0], "pos1": [0.0, 1.32, 0.0],
				"scale0": [0.72, 0.24, 0.72], "scale1": [1.18, 0.36, 1.18],
				"rot0": [0.12, 0.0, 0.14], "rot1": [-0.12, 6.283, -0.14],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.0, "stretch": 0.58, "turbulence": 0.32, "ease": S.EASE_PULSE,
			}),
			# Takeoff marsh water ripple expanding on launch
			S.decal({
				"t0": 0.0, "t1": 0.52, "seed_off": 43,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.48, 1.0, 0.48], "scale1": [1.95, 1.0, 1.95],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.50,
				"hdr": 2.8, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Landing splash ring snapping out when the toad touches down
			S.decal({
				"t0": 0.50, "t1": 0.98, "seed_off": 59,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.42, 1.0, 0.42], "scale1": [1.85, 1.0, 1.85],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.50,
				"hdr": 3.2, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			# Golden marsh-flies buzzing in lively loops overhead
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 73,
				"pos0": [0.0, 1.72, 0.32], "pos1": [0.0, 1.80, 0.32],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.42,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.42, "speed": 2.4, "gravity": 0.08, "drag": 0.60,
				"swirl": 5.2, "turbulence": 0.80, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.90,
			}),
			# Dew drops & crisp marsh spray kicked off the stone on each hop
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 89,
				"pos0": [0.0, 0.14, 0.0], "pos1": [0.0, 0.92, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 3.4, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_RING,
				"spread": 0.68, "speed": 2.5, "gravity": -5.6, "drag": 0.72,
				"stretch": 1.0, "life_min": 0.32, "life_max": 0.76,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 103,
				"pos0": [0.0, 0.16, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.46,
				"hdr": 4.0, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_CONE,
				"spread": 0.62, "speed": 3.6, "gravity": -7.5, "drag": 0.85,
				"stretch": 2.3, "life_min": 0.28, "life_max": 0.65,
			}),
			# Low Limgrave bog mist drifting around the reeds
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 119,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.18, 0.0], "pos1": [0.0, 0.92, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.95, 0.95, 0.95],
				"color": "#1F2E1A", "alpha_in": 0.18, "alpha_out": 0.56,
				"hdr": 0.48, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 0.92, "speed": 0.85, "gravity": 0.35, "drag": 0.95,
				"swirl": 0.9, "turbulence": 0.52, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.94,
			}),
			# Warm marsh-gold creature light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 137,
				"pos0": [0.0, 0.82, 0.0], "pos1": [0.0, 1.24, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.0, "light_range": 7.0, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
