extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/slime",
	"category": "critters",
	"theme": "acid-ooze-slime",
	"duration": 1.8,
	"loop": true,
	"scale": 1.0,
	"hit_time": 0.9,
	"shake": 0.04,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["poison"],
		"layers": [
			# Pulsing gelatinous outer ooze dome squashing and hopping
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.34, 0.0], "pos1": [0.0, 0.82, 0.0],
				"scale0": [0.76, 0.42, 0.76], "scale1": [0.50, 0.80, 0.50],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.9, "turbulence": 0.48, "ease": S.EASE_PULSE,
			}),
			# Dense viscous inner slime nucleus shifting with the bounce
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [0.0, 0.28, 0.0], "pos1": [0.0, 0.68, 0.0],
				"scale0": [0.46, 0.28, 0.46], "scale1": [0.32, 0.48, 0.32],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.1, "style": S.SOLID_ROCK, "ease": S.EASE_PULSE,
			}),
			# Bubbling toxic acid puddle pooling across the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.65, 1.0, 1.65], "scale1": [2.0, 1.0, 2.0],
				"c0": 1, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "style": S.DECAL_ABYSS, "ease": S.EASE_PULSE,
			}),
			# Wet gooey surface ripple expanding after each splat
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.58, 1.0, 0.58], "scale1": [1.85, 1.0, 1.85],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 2.2, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Splatting glowing acid droplets flinging outward from the hop
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 71,
				"pos0": [0.0, 0.34, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 3.7, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CONE,
				"spread": 0.75, "speed": 2.7, "gravity": -6.8, "drag": 0.65,
				"turbulence": 0.45, "life_min": 0.35, "life_max": 0.82,
			}),
			# Rising toxic green swamp vapour curling off the puddle
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 89,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.26, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.85, 0.85, 0.85],
				"c0": 1, "c1": 0, "alpha_in": 0.16, "alpha_out": 0.5,
				"hdr": 0.6, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.68, "speed": 0.75, "gravity": 0.75, "drag": 0.7,
				"swirl": 0.9, "turbulence": 0.6, "life_min": 0.45, "life_max": 0.92,
			}),
			# Acid-green bioluminescent slime light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 0.48, 0.0], "pos1": [0.0, 0.62, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.7, "light_range": 6.5, "turbulence": 0.16,
				"ease": S.EASE_PULSE,
			}),
		],
	}
