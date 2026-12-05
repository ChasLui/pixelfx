extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/homing-missile",
	"category": "projectiles",
	"theme": "jar_warhead_dive",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.65,
	"shake": 0.55,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Phase 1: Launch ascent from back-left up to high apex
			S.solid({
				"t0": 0.0, "t1": 0.28, "count": 1, "seed_off": 11,
				"pos0": [-3.4, 0.85, -0.35], "pos1": [-1.2, 3.2, 0.15],
				"scale0": [0.16, 0.46, 0.16], "scale1": [0.18, 0.52, 0.18],
				"rot0": [0.0, 0.0, -0.78], "rot1": [0.0, 0.0, -1.35],
				"c0": 2, "c1": 3, "hdr": 2.8, "style": S.SOLID_BLADE,
				"dark_core": 1.0, "alpha_in": 0.05, "alpha_out": 0.1,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Phase 2: Roll-over and screaming dive straight onto target origin
			S.solid({
				"t0": 0.27, "t1": 0.55, "count": 1, "seed_off": 29,
				"pos0": [-1.2, 3.2, 0.15], "pos1": [0.0, 0.18, 0.0],
				"scale0": [0.18, 0.52, 0.18], "scale1": [0.22, 0.62, 0.22],
				"rot0": [0.0, 0.0, -2.15], "rot1": [0.0, 0.0, -2.75],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.SOLID_BLADE,
				"dark_core": 1.0, "alpha_in": 0.05, "alpha_out": 0.08,
				"ease": S.EASE_IN_QUAD,
			}),
			# Hanging curved coal smoke trail along ascent and dive arc
			S.stream({
				"t0": 0.02, "t1": 0.82, "count": 36, "seed_off": 47,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-3.2, 0.9, -0.3], "pos1": [-0.3, 2.7, 0.05],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.95, 0.95, 0.95],
				"color": "#383240", "c1": 0, "hdr": 0.35,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.25, "speed": 0.8, "gravity": 0.45, "drag": 1.8,
				"turbulence": 0.4, "life_min": 0.5, "life_max": 0.95,
			}),
			# Diving flame jet streak right behind the warhead
			S.beam({
				"t0": 0.27, "t1": 0.56, "count": 1, "seed_off": 71,
				"pos0": [-1.25, 3.25, 0.15], "pos1": [0.0, 0.2, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.08, 1.0, 0.08],
				"c0": 3, "c1": 1, "hdr": 4.8, "style": S.BEAM_FLAME,
				"speed": 9.0, "swirl": 3.0, "turbulence": 0.3,
				"alpha_in": 0.08, "alpha_out": 0.45, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 3: Impact fireball core expansion
			S.shell({
				"t0": 0.54, "t1": 0.84, "count": 1, "seed_off": 97,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [2.45, 2.2, 2.45],
				"c0": 3, "c1": 1, "hdr": 6.4, "turbulence": 0.65,
				"alpha_in": 0.06, "alpha_out": 0.6, "ease": S.EASE_OUT_CUBIC,
			}),
			# Ground volcanic scorch cracks + shockwave ring
			S.decal({
				"t0": 0.54, "t1": 0.98, "count": 1, "seed_off": 131,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.8, 1.0, 0.8], "scale1": [3.8, 1.0, 3.8],
				"c0": 2, "c1": 1, "hdr": 3.6, "style": S.DECAL_CRACKS,
				"alpha_in": 0.06, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Blasted basalt rocks & hot spark shrapnel erupting from crater
			S.solid({
				"t0": 0.54, "t1": 0.96, "count": 12, "seed_off": 163,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 1.4, 0.0],
				"scale0": [0.22, 0.28, 0.22], "scale1": [0.10, 0.14, 0.10],
				"c0": 1, "c1": 0, "hdr": 1.6, "style": S.SOLID_ROCK,
				"dark_core": 1.0, "emit_mode": S.EMIT_CONE, "spread": 0.85,
				"speed": 6.4, "gravity": -10.5, "drag": 0.7,
				"life_min": 0.6, "life_max": 1.0,
			}),
			S.burst({
				"t0": 0.54, "t1": 0.95, "count": 40, "seed_off": 197,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 1.5, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.55, "speed": 7.6,
				"gravity": -7.5, "drag": 1.8, "stretch": 3.4,
				"life_min": 0.4, "life_max": 0.95,
			}),
			# Impact flash dynamic light
			S.light({
				"t0": 0.53, "t1": 0.92, "seed_off": 229,
				"pos0": [0.0, 1.2, 0.0], "pos1": [0.0, 1.6, 0.0],
				"c0": 3, "c1": 1, "hdr": 6.8, "light_range": 11.0,
				"alpha_in": 0.05, "alpha_out": 0.72, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
