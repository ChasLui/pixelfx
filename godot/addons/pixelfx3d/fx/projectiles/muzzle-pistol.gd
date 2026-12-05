extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/muzzle-pistol",
	"category": "projectiles",
	"theme": "flintlock_flash",
	"duration": 1.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.06,
	"shake": 0.16,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Instantaneous blinding white-gold muzzle flash core
			S.shell({
				"t0": 0.0, "t1": 0.13, "count": 1, "seed_off": 11,
				"pos0": [0.18, 1.15, 0.0], "pos1": [0.38, 1.15, 0.0],
				"scale0": [0.38, 0.22, 0.22], "scale1": [0.65, 0.34, 0.34],
				"c0": 3, "c1": 2, "hdr": 6.6, "turbulence": 0.4,
				"alpha_in": 0.05, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Directional spiky muzzle flame cone shooting forward +X
			S.beam({
				"t0": 0.0, "t1": 0.16, "count": 1, "seed_off": 29,
				"pos0": [0.02, 1.15, 0.0], "pos1": [1.35, 1.15, 0.0],
				"scale0": [0.28, 1.0, 0.28], "scale1": [0.06, 1.0, 0.06],
				"c0": 3, "c1": 1, "hdr": 5.6, "style": S.BEAM_FLAME,
				"speed": 9.0, "swirl": 1.8, "turbulence": 0.38,
				"alpha_in": 0.06, "alpha_out": 0.7, "ease": S.EASE_OUT_QUAD,
			}),
			# Cross-star muzzle glint flare
			S.burst({
				"t0": 0.0, "t1": 0.15, "count": 3, "seed_off": 47,
				"pos0": [0.16, 1.15, 0.0], "pos1": [0.28, 1.15, 0.0],
				"scale0": [0.68, 0.68, 0.68], "scale1": [0.12, 0.12, 0.12],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.6,
				"life_min": 0.6, "life_max": 1.0,
			}),
			# Sharp forward spray of hot gunpowder sparks
			S.burst({
				"t0": 0.01, "t1": 0.42, "count": 22, "seed_off": 71,
				"pos0": [0.12, 1.15, 0.0], "pos1": [1.4, 1.18, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 1, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.42, "speed": 6.8,
				"gravity": -6.0, "drag": 2.4, "stretch": 3.4,
				"life_min": 0.35, "life_max": 0.9,
			}),
			# Curling wisp of gunpowder smoke hooking upward from the barrel
			S.stream({
				"t0": 0.04, "t1": 0.98, "count": 18, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.22, 1.18, 0.0], "pos1": [0.65, 1.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.72, 0.72, 0.72],
				"color": "#453F4E", "c1": 0, "hdr": 0.38,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.35, "speed": 1.4, "gravity": 0.85, "drag": 2.2,
				"swirl": 1.1, "turbulence": 0.45, "life_min": 0.55, "life_max": 1.0,
			}),
			# Spinning ejected brass casing arcing out to +Z and falling to floor
			S.solid({
				"t0": 0.04, "t1": 0.78, "count": 1, "seed_off": 131,
				"pos0": [-0.08, 1.2, 0.1], "pos1": [-0.32, 0.06, 0.85],
				"scale0": [0.05, 0.12, 0.05], "scale1": [0.05, 0.12, 0.05],
				"rot0": [0.0, 0.0, 0.4], "rot1": [12.0, 6.0, 9.0],
				"color": "#E6B84C", "c1": 3, "hdr": 2.4, "style": S.SOLID_SHARD,
				"alpha_in": 0.04, "alpha_out": 0.25, "ease": S.EASE_IN_QUAD,
			}),
			# Snappy muzzle light flash
			S.light({
				"t0": 0.0, "t1": 0.24, "seed_off": 163,
				"pos0": [0.35, 1.18, 0.0], "pos1": [0.55, 1.18, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.2, "light_range": 7.0,
				"alpha_in": 0.05, "alpha_out": 0.75, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
