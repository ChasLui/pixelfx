extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/water-orb",
	"category": "water",
	"theme": "Liurnia Levitating Water Sphere",
	"duration": 3.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Caustic moonlit pool & faint ripples beneath the hovering orb
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [1.45, 1.0, 1.45], "scale1": [1.95, 1.0, 1.95],
				"c0": 1, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.2, "style": S.DECAL_RIPPLE, "ease": S.EASE_PULSE,
			}),
			# Primary wobbling volumetric liquid sphere floating at chest height
			S.shell({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 1.42, 0.0], "pos1": [0.0, 1.52, 0.0],
				"scale0": [0.68, 0.64, 0.68], "scale1": [0.74, 0.72, 0.74],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.3, 3.1416, 0.2],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.0, "turbulence": 0.36, "ease": S.EASE_PULSE,
			}),
			# Bright refractive inner caustic core shimmering inside the globe
			S.shell({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.54, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.38, 0.38, 0.38],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 4.2, "turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
			# Circulating internal liquid ribbons curving gracefully around the sphere
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 37,
				"pos0": [0.0, 1.46, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.78, 0.28, 0.78], "scale1": [0.82, 0.28, 0.82],
				"rot0": [0.42, 0.0, 0.28], "rot1": [0.42, 6.2832, 0.28],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 3.4, "arc_span": 0.85, "stretch": 0.45,
				"turbulence": 0.22, "ease": S.EASE_LINEAR,
			}),
			# Orbiting surface droplets & specular glints
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 71,
				"pos0": [0.0, 1.42, 0.0], "pos1": [0.0, 1.54, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.4,
				"hdr": 3.6, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.82, "speed": 0.6,
				"swirl": 2.2, "turbulence": 0.25, "life_min": 0.45, "life_max": 0.9,
			}),
			# Heavy water beads pinching off the bottom and dripping down to the floor
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 113,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.25,
				"hdr": 3.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.16, "speed": 0.8,
				"gravity": -9.5, "drag": 0.15, "stretch": 2.4,
				"life_min": 0.35, "life_max": 0.7,
			}),
			# Caustic aquamarine light radiating from the water sphere
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 3.0, "turbulence": 0.16, "light_range": 6.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
