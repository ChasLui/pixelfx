extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/slime",
	"category": "critters",
	"theme": "Swamp Acid Ooze Slime",
	"duration": 1.8,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.04,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["poison"],
		"layers": [
			# Pulsing gelatinous outer ooze dome squashing and springing upward
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.34, 0.0], "pos1": [0.0, 0.86, 0.0],
				"scale0": [0.80, 0.42, 0.80], "scale1": [0.52, 0.86, 0.52],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.3, "turbulence": 0.52, "ease": S.EASE_PULSE,
			}),
			# Dense viscous inner slime nucleus churning inside the gel
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [0.0, 0.28, 0.0], "pos1": [0.0, 0.72, 0.0],
				"scale0": [0.48, 0.28, 0.48], "scale1": [0.34, 0.52, 0.34],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.4, "style": S.SOLID_ROCK, "ease": S.EASE_PULSE,
			}),
			# Swirling caustic slime-collar ribbon sloshing around the base
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 31,
				"pos0": [0.0, 0.22, 0.0], "pos1": [0.0, 0.44, 0.0],
				"scale0": [0.92, 0.24, 0.92], "scale1": [1.24, 0.30, 1.24],
				"rot0": [0.08, 0.0, 0.08], "rot1": [-0.08, 6.283, -0.08],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.0, "stretch": 0.62, "turbulence": 0.42, "ease": S.EASE_PULSE,
			}),
			# Bubbling toxic acid puddle etched across the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 0.024, 0.0], "pos1": [0.0, 0.024, 0.0],
				"scale0": [1.75, 1.0, 1.75], "scale1": [2.15, 1.0, 2.15],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.8, "style": S.DECAL_ABYSS, "ease": S.EASE_PULSE,
			}),
			# Wet viscous surface ripple expanding after each splat
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 59,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.62, 1.0, 0.62], "scale1": [2.05, 1.0, 2.05],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.50,
				"hdr": 2.6, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Popping bright chartreuse acid bubbles & effervescent beads
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 73,
				"pos0": [0.0, 0.34, 0.0], "pos1": [0.0, 1.18, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.1, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CONE,
				"spread": 0.78, "speed": 2.8, "gravity": -6.8, "drag": 0.65,
				"turbulence": 0.45, "stretch": 1.0, "life_min": 0.35, "life_max": 0.82,
			}),
			# Viscous spattering ooze globs flinging outward on each bounce
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 89,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.28, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 1.5, "style": S.PARTICLE_BLOOD, "emit_mode": S.EMIT_CONE,
				"spread": 0.82, "speed": 3.4, "gravity": -9.5, "drag": 0.72,
				"stretch": 1.0, "life_min": 0.32, "life_max": 0.75,
			}),
			# Rising toxic green swamp vapour curling off the sizzling ooze
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 107,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.26, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.44, 0.44, 0.44], "scale1": [0.96, 0.96, 0.96],
				"color": "#1E3214", "alpha_in": 0.16, "alpha_out": 0.52,
				"hdr": 0.58, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.72, "speed": 0.80, "gravity": 0.80, "drag": 0.72,
				"swirl": 1.1, "turbulence": 0.62, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Acid-green bioluminescent slime light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.52, 0.0], "pos1": [0.0, 0.72, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.2, "light_range": 7.2, "turbulence": 0.20,
				"ease": S.EASE_PULSE,
			}),
		],
	}
