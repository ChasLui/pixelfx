extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/homing-missile",
	"category": "projectiles",
	"theme": "Jar Cannon Warhead Dive",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.68,
	"shake": 0.60,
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
				"pos0": [-3.40, 0.85, -0.35], "pos1": [-1.20, 3.25, 0.15],
				"scale0": [0.17, 0.48, 0.17], "scale1": [0.19, 0.54, 0.19],
				"rot0": [0.0, 0.0, -0.78], "rot1": [0.0, 0.0, -1.35],
				"c0": 2, "c1": 3, "hdr": 3.2, "style": S.SOLID_BLADE,
				"dark_core": 1.0, "alpha_in": 0.04, "alpha_out": 0.10,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Phase 2: Roll-over and screaming dive straight onto target origin
			S.solid({
				"t0": 0.27, "t1": 0.55, "count": 1, "seed_off": 29,
				"pos0": [-1.20, 3.25, 0.15], "pos1": [0.0, 0.18, 0.0],
				"scale0": [0.19, 0.54, 0.19], "scale1": [0.23, 0.64, 0.23],
				"rot0": [0.0, 0.0, -2.15], "rot1": [0.0, 0.0, -2.75],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.SOLID_BLADE,
				"dark_core": 1.0, "alpha_in": 0.04, "alpha_out": 0.08,
				"ease": S.EASE_IN_QUAD,
			}),
			S.beam({
				"t0": 0.27, "t1": 0.56, "count": 1, "seed_off": 43,
				"pos0": [-1.25, 3.30, 0.15], "pos1": [0.0, 0.20, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [0.08, 1.0, 0.08],
				"c0": 3, "c1": 1, "hdr": 5.2, "style": S.BEAM_FLAME,
				"speed": 9.5, "swirl": 3.2, "turbulence": 0.32,
				"alpha_in": 0.06, "alpha_out": 0.45, "ease": S.EASE_IN_QUAD,
			}),
			# Hanging curved coal smoke trail along ascent and dive arc
			S.stream({
				"t0": 0.02, "t1": 0.84, "count": 32, "seed_off": 59,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-3.20, 0.90, -0.30], "pos1": [-0.30, 2.75, 0.05],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.98, 0.98, 0.98],
				"color": "#38303E", "c1": 0, "hdr": 0.38,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.25, "speed": 0.85, "gravity": 0.45, "drag": 1.8,
				"turbulence": 0.40, "stretch": 1.0, "life_min": 0.50, "life_max": 0.95,
			}),
			# Phase 3: Impact hero cross-flare, roaring fireball dome & rising fire column
			S.burst({
				"t0": 0.54, "t1": 0.68, "count": 5, "seed_off": 73,
				"pos0": [0.0, 0.62, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [2.65, 0.96, 1.0], "scale1": [0.24, 0.14, 0.24],
				"c0": 3, "c1": 2, "hdr": 7.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.24, "speed": 0.8,
				"stretch": 1.0, "ease": S.EASE_POP, "life_min": 0.55, "life_max": 1.0,
			}),
			S.shell({
				"t0": 0.54, "t1": 0.86, "count": 1, "seed_off": 89,
				"pos0": [0.0, 0.46, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [2.65, 2.35, 2.65],
				"c0": 3, "c1": 1, "hdr": 6.8, "turbulence": 0.65,
				"alpha_in": 0.05, "alpha_out": 0.60, "ease": S.EASE_OUT_CUBIC,
			}),
			S.beam({
				"t0": 0.545, "t1": 0.86, "count": 1, "seed_off": 103,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 3.85, 0.0],
				"scale0": [0.58, 1.0, 0.58], "scale1": [1.18, 1.0, 1.18],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.2, 0.0],
				"c0": 3, "c1": 1, "hdr": 4.8, "style": S.BEAM_FLAME,
				"speed": 4.4, "swirl": 2.6, "turbulence": 0.52,
				"alpha_in": 0.05, "alpha_out": 0.55,
			}),
			# Ground volcanic scorch cracks & expanding shockwave ring
			S.decal({
				"t0": 0.54, "t1": 0.98, "count": 1, "seed_off": 119,
				"pos0": [0.0, 0.024, 0.0], "pos1": [0.0, 0.024, 0.0],
				"scale0": [0.85, 1.0, 0.85], "scale1": [4.05, 1.0, 4.05],
				"c0": 2, "c1": 1, "hdr": 3.8, "style": S.DECAL_CRACKS,
				"alpha_in": 0.05, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			S.decal({
				"t0": 0.54, "t1": 0.78, "count": 1, "seed_off": 131,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [4.95, 1.0, 4.95],
				"c0": 3, "c1": 2, "hdr": 5.2, "style": S.DECAL_RING,
				"alpha_in": 0.05, "alpha_out": 0.58, "ease": S.EASE_OUT_CUBIC,
			}),
			# Blasted basalt rocks, hot spark shrapnel & billowing impact soot
			S.solid({
				"t0": 0.54, "t1": 0.96, "count": 14, "seed_off": 149,
				"pos0": [0.0, 0.20, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.24, 0.30, 0.24], "scale1": [0.10, 0.14, 0.10],
				"c0": 1, "c1": 0, "hdr": 1.8, "style": S.SOLID_ROCK,
				"dark_core": 1.0, "emit_mode": S.EMIT_CONE, "spread": 0.88,
				"speed": 6.8, "gravity": -10.5, "drag": 0.7,
				"life_min": 0.60, "life_max": 1.0,
			}),
			S.burst({
				"t0": 0.54, "t1": 0.96, "count": 42, "seed_off": 167,
				"pos0": [0.0, 0.36, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.55, "speed": 8.0,
				"gravity": -7.5, "drag": 1.7, "stretch": 3.4,
				"life_min": 0.40, "life_max": 0.95,
			}),
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.56, "t1": 1.0, "count": 26, "seed_off": 181,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 3.05, 0.0],
				"scale0": [0.52, 0.52, 0.52], "scale1": [1.75, 1.75, 1.75],
				"color": "#1E1618", "hdr": 0.40, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CONE, "spread": 1.15, "speed": 3.4,
				"gravity": 1.5, "drag": 1.6, "stretch": 1.0,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Impact flash dynamic light
			S.light({
				"t0": 0.53, "t1": 0.94, "seed_off": 229,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.65, 0.0],
				"c0": 3, "c1": 1, "hdr": 7.4, "light_range": 12.5,
				"alpha_in": 0.04, "alpha_out": 0.70, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
