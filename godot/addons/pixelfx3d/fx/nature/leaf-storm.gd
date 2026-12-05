extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/leaf-storm",
	"category": "nature",
	"theme": "Erdtree & Stormveil Swirling Leaf Aura",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["nature_gold"],
		"layers": [
			# Soft wind-swept ring rotating around the caster's boots
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [1.8, 1.0, 1.8], "scale1": [2.2, 1.0, 2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.0, "style": S.DECAL_RING, "ease": S.EASE_LINEAR,
			}),
			# Sheer translucent wind spiral column wrapping the 1.8m figure
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [0.85, 1.0, 0.85], "scale1": [1.35, 1.0, 1.35],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 1.7, "style": S.BEAM_TORNADO, "speed": 3.4,
				"swirl": 4.2, "turbulence": 0.25, "ease": S.EASE_LINEAR,
			}),
			# Bright curved gale ribbons chasing each other up the spiral
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 31,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.95, 0.32, 0.95], "scale1": [1.4, 0.38, 1.4],
				"rot0": [0.18, 0.0, 0.1], "rot1": [0.18, 6.2832, 0.1],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.16,
				"hdr": 3.0, "arc_span": 0.9, "stretch": 0.5,
				"turbulence": 0.22, "ease": S.EASE_LINEAR,
			}),
			# Rising helical stream of curled emerald & sunlit leaves tumbling around the body
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 67,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.12, 0.12, 0.12],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.32,
				"hdr": 2.2, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_HELIX, "spread": 1.15, "speed": 1.9,
				"gravity": 0.85, "drag": 0.45, "swirl": 4.6, "turbulence": 0.55,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Contrasting curled autumn-gold Erdtree leaves weaving through the canopy
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 103,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 2.5, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.11, 0.11, 0.11],
				"c0": 3, "c1": 2, "color": "#F5C452",
				"alpha_in": 0.12, "alpha_out": 0.35,
				"hdr": 2.8, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_HELIX, "spread": 1.25, "speed": 2.1,
				"gravity": 0.75, "drag": 0.4, "swirl": 5.0, "turbulence": 0.6,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Ground litter & dusty wind wisps swirling at the feet
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 139,
				"pos0": [0.0, 0.14, 0.0], "pos1": [0.0, 0.55, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.85, 0.85, 0.85],
				"c0": 1, "c1": 0, "alpha_in": 0.22, "alpha_out": 0.45,
				"hdr": 0.5, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 1.0, "speed": 1.25,
				"gravity": 0.2, "drag": 0.85, "swirl": 4.2, "turbulence": 0.45,
				"life_min": 0.45, "life_max": 0.9,
			}),
			# Dappled emerald-gold breeze light
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 1.3, 0.0], "pos1": [0.0, 1.3, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.6, "turbulence": 0.2, "light_range": 6.5,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
