extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/muzzle-shotgun",
	"category": "projectiles",
	"theme": "blunderbuss_blast",
	"duration": 2.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.16,
	"shake": 0.42,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Blinding white-hot blast core at barrel mouth
			S.shell({
				"t0": 0.0, "t1": 0.16, "count": 1, "seed_off": 11,
				"pos0": [0.22, 1.12, 0.0], "pos1": [0.68, 1.12, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [1.15, 0.78, 0.78],
				"c0": 3, "c1": 2, "hdr": 6.8, "turbulence": 0.55,
				"alpha_in": 0.05, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Wide ragged blast flame fan surging along +X
			S.beam({
				"t0": 0.0, "t1": 0.22, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.12, 0.0], "pos1": [2.35, 1.12, 0.0],
				"scale0": [0.58, 1.0, 0.58], "scale1": [0.16, 1.0, 0.16],
				"c0": 3, "c1": 1, "hdr": 5.6, "style": S.BEAM_FLAME,
				"speed": 8.0, "swirl": 2.5, "turbulence": 0.5,
				"alpha_in": 0.06, "alpha_out": 0.68, "ease": S.EASE_OUT_QUAD,
			}),
			# Expanding blast wave crescent arc ahead of muzzle
			S.ribbon({
				"t0": 0.02, "t1": 0.24, "count": 2, "seed_off": 47,
				"pos0": [0.45, 1.12, 0.0], "pos1": [1.45, 1.12, 0.0],
				"scale0": [0.45, 0.35, 0.45], "scale1": [1.35, 0.22, 1.35],
				"rot0": [0.0, -0.5, 1.5708], "rot1": [0.0, 0.5, 1.5708],
				"c0": 2, "c1": 1, "hdr": 4.0, "stretch": 0.4, "turbulence": 0.3,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Wide scatter of supersonic white-gold pellet streaks
			S.burst({
				"t0": 0.0, "t1": 0.42, "count": 34, "seed_off": 71,
				"pos0": [0.18, 1.12, 0.0], "pos1": [2.8, 1.15, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.68, "speed": 9.2,
				"gravity": -4.5, "drag": 2.0, "stretch": 4.2,
				"life_min": 0.25, "life_max": 0.85,
			}),
			# Heavy rolling dark gunsmoke cloud billowing out
			S.burst({
				"t0": 0.04, "t1": 1.0, "count": 28, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.35, 1.12, 0.0], "pos1": [2.2, 1.45, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [1.28, 1.28, 1.28],
				"color": "#393342", "c1": 0, "hdr": 0.38,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.72, "speed": 3.2, "gravity": 0.7, "drag": 2.5,
				"swirl": 0.9, "turbulence": 0.55, "life_min": 0.6, "life_max": 1.0,
			}),
			# Ejected crimson-brass shotgun hull kicked out on the pump
			S.solid({
				"t0": 0.22, "t1": 0.82, "count": 1, "seed_off": 131,
				"pos0": [-0.1, 1.18, 0.12], "pos1": [-0.45, 0.07, 1.05],
				"scale0": [0.07, 0.18, 0.07], "scale1": [0.07, 0.18, 0.07],
				"rot0": [0.0, 0.2, 0.6], "rot1": [14.0, 5.0, 10.0],
				"color": "#C92A2A", "c1": 2, "hdr": 2.2, "style": S.SOLID_SHARD,
				"alpha_in": 0.04, "alpha_out": 0.25, "ease": S.EASE_IN_QUAD,
			}),
			# Ground muzzle shockwave ring
			S.decal({
				"t0": 0.01, "t1": 0.36, "count": 1, "seed_off": 163,
				"pos0": [0.75, 0.03, 0.0], "pos1": [0.75, 0.03, 0.0],
				"scale0": [0.5, 1.0, 0.5], "scale1": [2.8, 1.0, 2.8],
				"c0": 2, "c1": 1, "hdr": 3.0, "style": S.DECAL_RING,
				"alpha_in": 0.08, "alpha_out": 0.7, "ease": S.EASE_OUT_CUBIC,
			}),
			# Heavy muzzle blast illumination
			S.light({
				"t0": 0.0, "t1": 0.32, "seed_off": 197,
				"pos0": [0.65, 1.15, 0.0], "pos1": [1.3, 1.15, 0.0],
				"c0": 3, "c1": 1, "hdr": 6.4, "light_range": 9.0,
				"alpha_in": 0.05, "alpha_out": 0.75, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
