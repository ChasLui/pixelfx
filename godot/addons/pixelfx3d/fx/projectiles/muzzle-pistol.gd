extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/muzzle-pistol",
	"category": "projectiles",
	"theme": "Flintlock Hand-Cannon Flash",
	"duration": 1.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.09,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Instantaneous blinding white-gold muzzle flash core
			S.shell({
				"t0": 0.0, "t1": 0.15, "count": 1, "seed_off": 11,
				"pos0": [0.18, 1.15, 0.0], "pos1": [0.42, 1.15, 0.0],
				"scale0": [0.40, 0.24, 0.24], "scale1": [0.72, 0.38, 0.38],
				"c0": 3, "c1": 2, "hdr": 7.0, "turbulence": 0.42,
				"alpha_in": 0.04, "alpha_out": 0.64, "ease": S.EASE_OUT_CUBIC,
			}),
			# Directional spiky muzzle flame cone shooting forward +X
			S.beam({
				"t0": 0.0, "t1": 0.18, "count": 1, "seed_off": 29,
				"pos0": [0.02, 1.15, 0.0], "pos1": [1.48, 1.15, 0.0],
				"scale0": [0.30, 1.0, 0.30], "scale1": [0.06, 1.0, 0.06],
				"c0": 3, "c1": 1, "hdr": 6.0, "style": S.BEAM_FLAME,
				"speed": 9.5, "swirl": 2.0, "turbulence": 0.38,
				"alpha_in": 0.05, "alpha_out": 0.68, "ease": S.EASE_OUT_QUAD,
			}),
			# Anamorphic cross-star muzzle glint flare & shock collar ribbon
			S.burst({
				"t0": 0.0, "t1": 0.18, "count": 4, "seed_off": 47,
				"pos0": [0.18, 1.15, 0.0], "pos1": [0.32, 1.15, 0.0],
				"scale0": [1.15, 0.48, 1.0], "scale1": [0.14, 0.08, 0.14],
				"c0": 3, "c1": 2, "hdr": 7.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.6,
				"stretch": 1.0, "ease": S.EASE_POP, "life_min": 0.55, "life_max": 1.0,
			}),
			S.ribbon({
				"t0": 0.01, "t1": 0.22, "count": 1, "seed_off": 59,
				"pos0": [0.28, 1.15, 0.0], "pos1": [0.82, 1.15, 0.0],
				"scale0": [0.28, 0.22, 0.28], "scale1": [0.85, 0.18, 0.85],
				"rot0": [0.0, -0.4, 1.5708], "rot1": [0.0, 0.4, 1.5708],
				"c0": 3, "c1": 2, "hdr": 4.4, "stretch": 0.44,
				"alpha_in": 0.06, "alpha_out": 0.64, "ease": S.EASE_OUT_CUBIC,
			}),
			# Sharp forward spray of hot blackpowder sparks
			S.burst({
				"t0": 0.0, "t1": 0.46, "count": 26, "seed_off": 71,
				"pos0": [0.14, 1.15, 0.0], "pos1": [1.55, 1.18, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 1, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.44, "speed": 7.2,
				"gravity": -6.0, "drag": 2.3, "stretch": 3.4,
				"life_min": 0.35, "life_max": 0.90,
			}),
			# Curling wisp of dark gunpowder smoke hooking upward from the barrel
			S.stream({
				"t0": 0.03, "t1": 0.98, "count": 20, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.24, 1.18, 0.0], "pos1": [0.70, 1.52, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.78, 0.78, 0.78],
				"color": "#443D4C", "c1": 0, "hdr": 0.40,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.36, "speed": 1.5, "gravity": 0.88, "drag": 2.2,
				"swirl": 1.1, "turbulence": 0.45, "stretch": 1.0,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Spinning ejected brass casing arcing out to +Z and falling to floor
			S.solid({
				"t0": 0.04, "t1": 0.78, "count": 1, "seed_off": 131,
				"pos0": [-0.08, 1.20, 0.10], "pos1": [-0.32, 0.06, 0.85],
				"scale0": [0.055, 0.13, 0.055], "scale1": [0.055, 0.13, 0.055],
				"rot0": [0.0, 0.0, 0.4], "rot1": [12.0, 6.0, 9.0],
				"color": "#E8BC52", "c1": 3, "hdr": 2.6, "style": S.SOLID_SHARD,
				"alpha_in": 0.04, "alpha_out": 0.25, "ease": S.EASE_IN_QUAD,
			}),
			# Subtle floor reflection pulse beneath the shot
			S.decal({
				"t0": 0.0, "t1": 0.24, "count": 1, "seed_off": 149,
				"pos0": [0.45, 0.025, 0.0], "pos1": [0.45, 0.025, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [1.85, 1.0, 1.85],
				"c0": 2, "c1": 1, "hdr": 2.4, "style": S.DECAL_GLOW,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Snappy muzzle light flash
			S.light({
				"t0": 0.0, "t1": 0.26, "seed_off": 163,
				"pos0": [0.35, 1.18, 0.0], "pos1": [0.58, 1.18, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.8, "light_range": 7.8,
				"alpha_in": 0.04, "alpha_out": 0.72, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
