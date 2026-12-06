extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/muzzle-shotgun",
	"category": "projectiles",
	"theme": "Jar Cannon Blunderbuss Blast",
	"duration": 2.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.16,
	"shake": 0.46,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Blinding white-hot blunderbuss blast core & hero cross-flare
			S.shell({
				"t0": 0.0, "t1": 0.18, "count": 1, "seed_off": 11,
				"pos0": [0.22, 1.12, 0.0], "pos1": [0.74, 1.12, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [1.28, 0.86, 0.86],
				"c0": 3, "c1": 2, "hdr": 7.2, "turbulence": 0.56,
				"alpha_in": 0.04, "alpha_out": 0.64, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.0, "t1": 0.16, "count": 4, "seed_off": 19,
				"pos0": [0.28, 1.12, 0.0], "pos1": [0.55, 1.12, 0.0],
				"scale0": [1.85, 0.72, 1.0], "scale1": [0.20, 0.12, 0.20],
				"c0": 3, "c1": 2, "hdr": 7.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.16, "speed": 1.0,
				"stretch": 1.0, "ease": S.EASE_POP, "life_min": 0.55, "life_max": 1.0,
			}),
			# Wide ragged blast flame fan surging along +X
			S.beam({
				"t0": 0.0, "t1": 0.24, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.12, 0.0], "pos1": [2.55, 1.12, 0.0],
				"scale0": [0.62, 1.0, 0.62], "scale1": [0.18, 1.0, 0.18],
				"c0": 3, "c1": 1, "hdr": 6.0, "style": S.BEAM_FLAME,
				"speed": 8.5, "swirl": 2.6, "turbulence": 0.52,
				"alpha_in": 0.05, "alpha_out": 0.66, "ease": S.EASE_OUT_QUAD,
			}),
			# Twin expanding blast-wave crescent ribbons ahead of the muzzle
			S.ribbon({
				"t0": 0.02, "t1": 0.26, "count": 2, "seed_off": 47,
				"pos0": [0.48, 1.12, 0.0], "pos1": [1.58, 1.12, 0.0],
				"scale0": [0.48, 0.38, 0.48], "scale1": [1.48, 0.24, 1.48],
				"rot0": [0.0, -0.5, 1.5708], "rot1": [0.0, 0.5, 1.5708],
				"c0": 3, "c1": 1, "hdr": 4.6, "stretch": 0.44, "turbulence": 0.30,
				"alpha_in": 0.06, "alpha_out": 0.64, "ease": S.EASE_OUT_CUBIC,
			}),
			# Wide scatter of supersonic white-gold buckshot streaks
			S.burst({
				"t0": 0.0, "t1": 0.44, "count": 36, "seed_off": 71,
				"pos0": [0.18, 1.12, 0.0], "pos1": [2.95, 1.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.70, "speed": 9.6,
				"gravity": -4.5, "drag": 2.0, "stretch": 4.0,
				"life_min": 0.25, "life_max": 0.85,
			}),
			# Glowing blackpowder cinders tumbling through the blast cone
			S.burst({
				"t0": 0.02, "t1": 0.68, "count": 22, "seed_off": 83,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.30, 1.12, 0.0], "pos1": [2.40, 1.35, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "hdr": 3.0, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CONE, "spread": 0.68, "speed": 4.4,
				"gravity": -1.2, "drag": 1.8, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.90,
			}),
			# Heavy rolling dark gunsmoke cloud billowing forward
			S.burst({
				"t0": 0.03, "t1": 1.0, "count": 28, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.35, 1.12, 0.0], "pos1": [2.35, 1.50, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [1.38, 1.38, 1.38],
				"color": "#383140", "c1": 0, "hdr": 0.40,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.74, "speed": 3.4, "gravity": 0.72, "drag": 2.4,
				"swirl": 0.95, "turbulence": 0.55, "stretch": 1.0,
				"life_min": 0.60, "life_max": 1.0,
			}),
			# Ejected crimson-brass blunderbuss hull kicked out sideways
			S.solid({
				"t0": 0.22, "t1": 0.82, "count": 1, "seed_off": 131,
				"pos0": [-0.10, 1.18, 0.12], "pos1": [-0.45, 0.07, 1.05],
				"scale0": [0.075, 0.19, 0.075], "scale1": [0.075, 0.19, 0.075],
				"rot0": [0.0, 0.2, 0.6], "rot1": [14.0, 5.0, 10.0],
				"color": "#CC2C2C", "c1": 2, "hdr": 2.4, "style": S.SOLID_SHARD,
				"alpha_in": 0.04, "alpha_out": 0.25, "ease": S.EASE_IN_QUAD,
			}),
			# Ground muzzle shockwave ring
			S.decal({
				"t0": 0.01, "t1": 0.40, "count": 1, "seed_off": 163,
				"pos0": [0.80, 0.028, 0.0], "pos1": [0.80, 0.028, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [3.10, 1.0, 3.10],
				"c0": 3, "c1": 1, "hdr": 3.4, "style": S.DECAL_RING,
				"alpha_in": 0.06, "alpha_out": 0.68, "ease": S.EASE_OUT_CUBIC,
			}),
			# Heavy muzzle blast illumination
			S.light({
				"t0": 0.0, "t1": 0.34, "seed_off": 197,
				"pos0": [0.68, 1.15, 0.0], "pos1": [1.35, 1.15, 0.0],
				"c0": 3, "c1": 1, "hdr": 7.0, "light_range": 9.8,
				"alpha_in": 0.04, "alpha_out": 0.72, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
