extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "shadow/shadow-tendrils",
	"category": "shadow",
	"theme": "Abyssal Void Lash Tendrils",
	"duration": 3.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.15,
	"shake": 0.30,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["void_gravity"],
		"layers": [
			S.decal({
				"t0": 0.0, "t1": 0.96, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.25, 1.0, 0.25], "scale1": [3.3, 1.0, 3.3],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.6, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.3,
				"hdr": 3.0, "style": S.DECAL_ABYSS,
			}),
			S.decal({
				"t0": 0.12, "t1": 0.50, "seed_off": 29,
				"pos0": [0.0, 0.034, 0.0], "pos1": [0.0, 0.034, 0.0],
				"scale0": [0.5, 1.0, 0.5], "scale1": [3.7, 1.0, 3.7],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.48,
				"hdr": 3.6, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.08, "t1": 0.76, "seed_off": 37,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [0.3, 0.45, 0.3], "scale1": [0.58, 0.72, 0.58],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.4, 3.8, 0.2],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 5.0, "style": S.SOLID_DARK_CORE, "dark_core": 1.0,
				"ease": S.EASE_OUT_QUAD,
			}),
			S.bolts({
				"t0": 0.12, "t1": 0.84, "count": 12, "seed_off": 43,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [0.13, 1.0, 0.13], "scale1": [0.04, 1.0, 0.04],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 4.6, "spread": 1.35, "speed": 10.0, "turbulence": 0.85,
				"dark_core": 1.0,
			}),
			S.ribbon({
				"t0": 0.16, "t1": 0.78, "count": 3, "seed_off": 61,
				"pos0": [0.0, 1.12, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.65, 0.42, 0.65], "scale1": [2.45, 0.76, 2.45],
				"rot0": [0.42, -1.5, 0.3], "rot1": [-0.32, 3.2, -0.4],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 4.2, "stretch": 0.55, "dark_core": 1.0, "ease": S.EASE_OUT_CUBIC,
			}),
			S.solid({
				"t0": 0.16, "t1": 0.82, "count": 8, "seed_off": 79,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.12, 0.88, 0.12], "scale1": [0.06, 0.46, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 4.0, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_CONE,
				"spread": 0.9, "speed": 3.2, "gravity": -2.4, "drag": 2.0,
				"swirl": 2.8, "dark_core": 1.0,
			}),
			S.burst({
				"t0": 0.12, "t1": 0.76, "count": 18, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 1.6, 0.0],
				"scale0": [0.44, 0.44, 0.44], "scale1": [0.98, 0.98, 0.98],
				"c0": 0, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.52,
				"hdr": 0.38, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.15, "speed": 3.2, "gravity": 0.95, "drag": 1.5,
				"stretch": 1.0,
			}),
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.16, "t1": 0.94, "count": 12, "seed_off": 107,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 0, "alpha_in": 0.08, "alpha_out": 0.52,
				"hdr": 1.5, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_CONE,
				"spread": 1.25, "speed": 2.8, "gravity": 0.8, "swirl": 2.6,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.95,
			}),
			S.stream({
				"t0": 0.16, "t1": 0.88, "count": 18, "seed_off": 113,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 2.5, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.42,
				"hdr": 4.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_CONE,
				"spread": 1.2, "speed": 3.4, "gravity": -2.5, "swirl": 2.4,
				"stretch": 2.4, "life_min": 0.38, "life_max": 0.85,
			}),
			S.light({
				"t0": 0.08, "t1": 0.90, "seed_off": 139,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.4, "light_range": 9.5, "ease": S.EASE_PULSE,
			}),
		],
	}
