extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/water-orb",
	"category": "water",
	"theme": "Liurnia Abyssal Levitating Sphere",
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
			# Caustic moonlit pool & subtle arcane ripple seal beneath the orb
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [1.55, 1.0, 1.55], "scale1": [2.15, 1.0, 2.15],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.6, "style": S.DECAL_RIPPLE, "ease": S.EASE_PULSE,
			}),
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 17,
				"pos0": [0.0, 0.022, 0.0], "pos1": [0.0, 0.022, 0.0],
				"scale0": [1.20, 1.0, 1.20], "scale1": [1.45, 1.0, 1.45],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 2.2, "style": S.DECAL_RUNE, "ease": S.EASE_PULSE,
			}),
			# Primary wobbling volumetric liquid sphere floating at chest height
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 1.44, 0.0], "pos1": [0.0, 1.56, 0.0],
				"scale0": [0.72, 0.68, 0.72], "scale1": [0.80, 0.76, 0.80],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.3, 3.1416, 0.2],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "turbulence": 0.38, "ease": S.EASE_PULSE,
			}),
			# Bright refractive inner caustic core & crisp lunar specular cross-glint
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 31,
				"pos0": [0.0, 1.46, 0.0], "pos1": [0.0, 1.58, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.42, 0.42, 0.42],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 4.8, "turbulence": 0.24, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 41,
				"pos0": [0.18, 1.62, 0.18], "pos1": [0.20, 1.70, 0.18],
				"scale0": [0.72, 0.36, 1.0], "scale1": [0.14, 0.08, 0.14],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.44,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.12, "speed": 0.2, "stretch": 1.0,
				"life_min": 0.40, "life_max": 0.82,
			}),
			# Circulating calligraphic liquid ribbons curving gracefully around the sphere
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 53,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.52, 0.0],
				"scale0": [0.84, 0.30, 0.84], "scale1": [0.90, 0.30, 0.90],
				"rot0": [0.44, 0.0, 0.30], "rot1": [0.44, 6.2832, 0.30],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 3.8, "arc_span": 0.88, "stretch": 0.48,
				"turbulence": 0.24, "ease": S.EASE_LINEAR,
			}),
			# Orbiting surface droplets & glistening liquid beads
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 71,
				"pos0": [0.0, 1.44, 0.0], "pos1": [0.0, 1.56, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.40,
				"hdr": 4.0, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.88, "speed": 0.65,
				"swirl": 2.4, "turbulence": 0.25, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.90,
			}),
			# Heavy water beads pinching off the bottom and dripping down to the floor
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 113,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.25,
				"hdr": 3.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.18, "speed": 0.85,
				"gravity": -9.5, "drag": 0.15, "stretch": 2.4,
				"life_min": 0.35, "life_max": 0.70,
			}),
			# Cool aquatic mist wreath drifting around the levitating sphere
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 131,
				"pos0": [0.0, 1.32, 0.0], "pos1": [0.0, 1.72, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.98, 0.98, 0.98],
				"color": "#18384E", "alpha_in": 0.18, "alpha_out": 0.54,
				"hdr": 0.48, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.85, "speed": 0.65,
				"gravity": 0.20, "drag": 0.95, "swirl": 1.4, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.94,
			}),
			# Caustic aquamarine light radiating from the levitating water sphere
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.48, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.6, "turbulence": 0.18, "light_range": 7.4,
				"ease": S.EASE_PULSE,
			}),
		],
	}
