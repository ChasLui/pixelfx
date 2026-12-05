extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/bird",
	"category": "critters",
	"theme": "spirit-ash-stormhawk",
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
		"palette": S.PAL["spirit_ash"],
		"layers": [
			# Soaring Spirit-Ash Stormhawk gliding in a graceful banked orbit
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 13,
				"pos0": [0.0, 2.12, 0.0], "pos1": [0.0, 2.22, 0.0],
				"scale0": [0.54, 0.14, 0.28], "scale1": [0.50, 0.16, 0.26],
				"rot0": [0.12, 0.0, 0.22], "rot1": [0.12, 6.283, 0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.0, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.68, "speed": 3.8, "swirl": 2.8, "turbulence": 0.4,
				"ease": S.EASE_LINEAR,
			}),
			# Sweeping twin wingtip vortex wind ribbons
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 29,
				"pos0": [0.0, 2.12, 0.0], "pos1": [0.0, 2.12, 0.0],
				"scale0": [1.88, 0.34, 1.88], "scale1": [1.96, 0.38, 1.96],
				"rot0": [0.18, 0.0, 0.18], "rot1": [0.18, 6.283, 0.18],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "stretch": 0.65, "turbulence": 0.35, "ease": S.EASE_LINEAR,
			}),
			# Trailing luminous Spirit-Ash feathers drifting gently downward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 30, "seed_off": 43,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.18, 0.12, 0.18], "scale1": [0.05, 0.04, 0.05],
				"c0": 2, "c1": 1, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 2.8, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.72, "speed": 2.2, "gravity": -0.45, "drag": 0.85,
				"swirl": 2.6, "turbulence": 0.72, "life_min": 0.45, "life_max": 0.92,
			}),
			# Crisp wind-current streaks shearing off the wings
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 61,
				"pos0": [0.0, 2.12, 0.0], "pos1": [0.0, 2.12, 0.0],
				"scale0": [0.08, 0.08, 0.08], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 3.8, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.65, "speed": 3.6, "gravity": 0.0, "drag": 0.55,
				"swirl": 3.2, "stretch": 2.8, "life_min": 0.3, "life_max": 0.72,
			}),
			# Subtle circular wind-pressure ring on the stone arena floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 79,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.45, 1.0, 1.45], "scale1": [2.25, 1.0, 2.25],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.52,
				"hdr": 1.7, "style": S.DECAL_RING, "ease": S.EASE_OUT_QUAD,
			}),
			# Pale Spirit-Ash flight light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 2.1, 0.0], "pos1": [0.0, 2.1, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.7, "light_range": 7.5, "turbulence": 0.14,
				"ease": S.EASE_PULSE,
			}),
		],
	}
