extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/vine-whip",
	"category": "nature",
	"theme": "Thorned Briar Lash Whip",
	"duration": 1.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.56,
	"shake": 0.22,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			# Phase 1: crimson-cracked earth root burst where the briar whip erupts
			S.decal({
				"t0": 0.0, "t1": 0.88,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [2.2, 1.0, 2.2],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 3.2, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_CUBIC,
			}),
			# Coiled obsidian-crimson anticipation wind-up rearing back behind the caster
			S.ribbon({
				"t0": 0.04, "t1": 0.38, "count": 1, "seed_off": 19,
				"pos0": [-0.35, 0.85, 0.0], "pos1": [-0.55, 1.35, 0.0],
				"scale0": [0.75, 0.35, 0.75], "scale1": [1.35, 0.42, 1.35],
				"rot0": [0.2, 2.2, 0.45], "rot1": [0.25, 3.3, 0.6],
				"c0": 1, "c1": 2, "dark_core": 1.0, "alpha_in": 0.14, "alpha_out": 0.25,
				"hdr": 3.4, "arc_span": 0.85, "stretch": 0.45,
				"turbulence": 0.22, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: razor-fast dark-core Briars of Sin lash sweeping +X
			S.ribbon({
				"t0": 0.32, "t1": 0.68, "count": 1, "seed_off": 43,
				"pos0": [0.2, 1.15, 0.0], "pos1": [1.75, 1.05, 0.0],
				"scale0": [1.85, 0.40, 1.45], "scale1": [2.95, 0.50, 1.95],
				"rot0": [0.18, -1.35, 0.22], "rot1": [-0.1, 1.15, -0.18],
				"c0": 2, "c1": 3, "dark_core": 1.0, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 4.6, "arc_span": 0.95, "stretch": 0.55,
				"turbulence": 0.28, "ease": S.EASE_OUT_CUBIC,
			}),
			# Hooked obsidian-crimson briar thorns ripping along the lash arc
			S.solid({
				"t0": 0.34, "t1": 0.72, "count": 8, "seed_off": 71,
				"pos0": [0.4, 1.1, 0.0], "pos1": [3.5, 1.05, 0.0],
				"scale0": [0.11, 0.28, 0.11], "scale1": [0.05, 0.15, 0.05],
				"rot0": [0.0, 0.0, -0.8], "rot1": [0.0, 0.0, -1.4],
				"c0": 1, "c1": 2, "dark_core": 1.0,
				"alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 3.4, "style": S.SOLID_BLADE,
				"emit_mode": S.EMIT_LINE, "spread": 0.22, "speed": 3.2,
				"gravity": -4.0, "drag": 1.6, "life_min": 0.45, "life_max": 0.95,
			}),
			# Sonic crimson whip-crack flare at the far lash apex
			S.shell({
				"t0": 0.38, "t1": 0.54,
				"pos0": [3.35, 1.08, 0.0], "pos1": [3.65, 1.08, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.25, 1.25, 1.25],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.7,
				"hdr": 5.2, "turbulence": 0.25, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 3: curled charred briar ash & crimson flakes scattering from the lash
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.38, "t1": 1.0, "count": 22, "seed_off": 107,
				"pos0": [1.8, 1.1, 0.0], "pos1": [3.6, 1.1, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.07, 0.07, 0.07],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 2.8, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_LINE, "spread": 0.48, "speed": 3.4,
				"gravity": -1.8, "drag": 2.2, "swirl": 1.8, "turbulence": 0.55,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Glossy arterial blood droplets whipping forward off the thorn tip
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.38, "t1": 0.78, "count": 18, "seed_off": 127,
				"pos0": [2.8, 1.08, 0.0], "pos1": [4.3, 1.0, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.07, 0.07, 0.07],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.42,
				"hdr": 1.8, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_CONE, "spread": 0.45, "speed": 6.4,
				"gravity": -8.5, "drag": 1.1, "life_min": 0.35, "life_max": 0.85,
			}),
			# Sprayed bright sap streaks exploding forward off the tip
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.38, "t1": 0.76, "count": 20, "seed_off": 139,
				"pos0": [3.1, 1.08, 0.0], "pos1": [4.4, 1.0, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.45,
				"hdr": 4.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.42, "speed": 6.8,
				"gravity": -7.5, "drag": 1.3, "stretch": 2.9,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# Whip-crack emerald-gold flash light
			S.light({
				"t0": 0.34, "t1": 0.68,
				"pos0": [2.8, 1.1, 0.0], "pos1": [3.5, 1.1, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.65,
				"hdr": 4.6, "turbulence": 0.15, "light_range": 7.5,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
