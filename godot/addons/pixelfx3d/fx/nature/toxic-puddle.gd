extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/toxic-puddle",
	"category": "nature",
	"theme": "Bubbling Poison Tar Sludge Puddle",
	"duration": 4.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0B100A", "#325214", "#9AD22C", "#EDFF8A"],
		"layers": [
			# Deep black tar bed veined by creeping rot & venom tendrils
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [3.6, 1.0, 3.6], "scale1": [4.0, 1.0, 4.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.7854, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 3.2, "style": S.DECAL_ABYSS, "ease": S.EASE_PULSE,
			}),
			# Drifting iridescent oil-sheen ripple skimming across the tar surface
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.035, 0.0], "pos1": [0.0, 0.035, 0.0],
				"scale0": [1.4, 1.0, 1.4], "scale1": [3.4, 1.0, 3.4],
				"c0": 2, "c1": 3, "color": "#5C4098",
				"alpha_in": 0.12, "alpha_out": 0.42,
				"hdr": 2.2, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Glossy toxic sludge bubble #1 swelling, doming & popping off-center
			S.shell({
				"t0": 0.05, "t1": 0.46,
				"pos0": [-0.55, 0.04, 0.3], "pos1": [-0.55, 0.22, 0.3],
				"scale0": [0.08, 0.05, 0.08], "scale1": [0.36, 0.32, 0.36],
				"c0": 2, "c1": 3, "alpha_in": 0.2, "alpha_out": 0.1,
				"hdr": 3.4, "turbulence": 0.2, "ease": S.EASE_IN_QUAD,
			}),
			# Glossy toxic sludge bubble #2 swelling & popping on the opposite side
			S.shell({
				"t0": 0.48, "t1": 0.88,
				"pos0": [0.62, 0.04, -0.35], "pos1": [0.62, 0.25, -0.35],
				"scale0": [0.09, 0.05, 0.09], "scale1": [0.42, 0.36, 0.42],
				"c0": 2, "c1": 3, "alpha_in": 0.2, "alpha_out": 0.1,
				"hdr": 3.6, "turbulence": 0.22, "ease": S.EASE_IN_QUAD,
			}),
			# Spitting chartreuse acid droplets popping out of burst sludge domes
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 67,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [0.1, 0.1, 0.1], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 3.6, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.25, "speed": 1.85,
				"gravity": -6.0, "drag": 0.85, "life_min": 0.25, "life_max": 0.65,
			}),
			# Self-shadowed billowing toxic miasma curling upward from the tar surface
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 113,
				"pos0": [0.0, 0.14, 0.0], "pos1": [0.0, 2.05, 0.0],
				"scale0": [0.46, 0.46, 0.46], "scale1": [1.45, 1.45, 1.45],
				"c0": 1, "c1": 0, "alpha_in": 0.2, "alpha_out": 0.5,
				"hdr": 0.65, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.35, "speed": 1.05,
				"gravity": 0.72, "drag": 0.75, "swirl": 1.2, "turbulence": 0.55,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Acidic chartreuse surface light pulsing over the tar pit
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.48, 0.0], "pos1": [0.0, 0.48, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.9, "turbulence": 0.25, "light_range": 6.5,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
