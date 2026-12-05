extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/plasma-shot",
	"category": "projectiles",
	"theme": "Primeval Jade Glintstone Comet",
	"duration": 0.8,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 1.1,
	"flags": S.FLAG_DIRECTIONAL,
}


static func spec() -> Dictionary:
	return {
		"palette": ["#051A16", "#0D704A", "#46E47C", "#E2FFD4"],
		"layers": [
			# Churning incandescent jade plasma core sphere
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.48, 0.0, 0.0], "pos1": [0.48, 0.0, 0.0],
				"scale0": [0.44, 0.32, 0.32], "scale1": [0.52, 0.38, 0.38],
				"rot0": [0.0, 0.0, 0.0], "rot1": [3.1416, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "turbulence": 0.85,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Outer unstable emerald plasma corona & comet nose cross-flare
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [0.36, 0.0, 0.0], "pos1": [0.36, 0.0, 0.0],
				"scale0": [0.72, 0.48, 0.48], "scale1": [0.66, 0.44, 0.44],
				"rot0": [0.0, 6.2832, 0.0], "rot1": [0.0, 0.0, 3.1416],
				"c0": 2, "c1": 1, "hdr": 4.0, "turbulence": 0.95,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 31,
				"pos0": [0.66, 0.0, 0.0], "pos1": [0.70, 0.0, 0.0],
				"scale0": [0.88, 0.42, 1.0], "scale1": [0.16, 0.10, 0.16],
				"c0": 3, "c1": 2, "hdr": 6.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.4,
				"stretch": 1.0, "life_min": 0.35, "life_max": 0.75,
			}),
			# Spiraling jade energy ribbon collar & crackling plasma arc
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 41,
				"pos0": [0.22, 0.0, 0.0], "pos1": [0.08, 0.0, 0.0],
				"scale0": [0.56, 0.28, 0.56], "scale1": [0.68, 0.26, 0.68],
				"rot0": [0.0, 0.0, 1.5708], "rot1": [6.283, 0.0, 1.5708],
				"c0": 3, "c1": 2, "hdr": 4.4, "stretch": 0.56,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_LINEAR,
			}),
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 53,
				"pos0": [0.72, 0.0, 0.0], "pos1": [-0.62, 0.0, 0.0],
				"scale0": [0.075, 1.0, 0.075], "scale1": [0.032, 1.0, 0.032],
				"c0": 3, "c1": 2, "hdr": 5.8, "spread": 0.38, "speed": 20.0,
				"turbulence": 0.74, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Molten plasma necking wake cone trailing behind
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 71,
				"pos0": [-1.70, 0.0, 0.0], "pos1": [0.42, 0.0, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [0.065, 1.0, 0.065],
				"c0": 2, "c1": 1, "hdr": 4.2, "style": S.BEAM_FLAME,
				"speed": 8.0, "swirl": 3.8, "turbulence": 0.45,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Hot plasma droplets & sharp ionized streaks tearing off the tail
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 97,
				"pos0": [0.25, 0.0, 0.0], "pos1": [-2.35, 0.0, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.0, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_LINE, "spread": 0.26, "speed": 2.5,
				"gravity": -1.4, "drag": 1.3, "swirl": 2.3, "turbulence": 0.45,
				"stretch": 1.0, "life_min": 0.30, "life_max": 0.75,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 113,
				"pos0": [0.18, 0.0, 0.0], "pos1": [-2.55, 0.0, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.22, "speed": 4.2,
				"gravity": 0.0, "drag": 1.0, "stretch": 2.8,
				"life_min": 0.25, "life_max": 0.65,
			}),
			# Ionized dark-jade vapour mist lingering in wake
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-0.20, 0.0, 0.0], "pos1": [-2.45, 0.0, 0.0],
				"scale0": [0.26, 0.26, 0.26], "scale1": [0.74, 0.74, 0.74],
				"color": "#103D2C", "c1": 0, "hdr": 0.48,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.24, "speed": 1.2, "gravity": 0.42, "drag": 1.5,
				"turbulence": 0.36, "stretch": 1.0, "life_min": 0.40, "life_max": 0.85,
			}),
			# Vibrant emerald plasma glow light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.42, 0.0, 0.0], "pos1": [0.42, 0.0, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "light_range": 7.6,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
