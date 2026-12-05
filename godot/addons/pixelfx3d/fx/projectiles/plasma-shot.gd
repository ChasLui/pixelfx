extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/plasma-shot",
	"category": "projectiles",
	"theme": "volatile_jade_plasma",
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
		"palette": ["#061C18", "#0E6B46", "#3FD972", "#DCFFCC"],
		"layers": [
			# Churning incandescent plasma core sphere
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.45, 0.0, 0.0], "pos1": [0.45, 0.0, 0.0],
				"scale0": [0.42, 0.30, 0.30], "scale1": [0.48, 0.35, 0.35],
				"rot0": [0.0, 0.0, 0.0], "rot1": [3.1416, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.85,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Outer unstable emerald plasma corona skin
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.35, 0.0, 0.0], "pos1": [0.35, 0.0, 0.0],
				"scale0": [0.68, 0.46, 0.46], "scale1": [0.62, 0.42, 0.42],
				"rot0": [0.0, 6.2832, 0.0], "rot1": [0.0, 0.0, 3.1416],
				"c0": 2, "c1": 1, "hdr": 3.6, "turbulence": 0.95,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Crackling arc discharge crawling over the plasma skin
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 47,
				"pos0": [0.68, 0.0, 0.0], "pos1": [-0.55, 0.0, 0.0],
				"scale0": [0.07, 1.0, 0.07], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.4, "spread": 0.36, "speed": 18.0,
				"turbulence": 0.72, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Molten plasma necking wake cone trailing behind
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 71,
				"pos0": [-1.55, 0.0, 0.0], "pos1": [0.4, 0.0, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.06, 1.0, 0.06],
				"c0": 2, "c1": 1, "hdr": 3.8, "style": S.BEAM_FLAME,
				"speed": 7.5, "swirl": 3.5, "turbulence": 0.45,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Hot plasma droplets tearing off the tail and cooling behind
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 97,
				"pos0": [0.25, 0.0, 0.0], "pos1": [-2.2, 0.0, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 4.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_LINE, "spread": 0.24, "speed": 2.4,
				"gravity": -1.4, "drag": 1.3, "swirl": 2.2, "turbulence": 0.45,
				"life_min": 0.3, "life_max": 0.75,
			}),
			# Ionized dark-jade vapour mist lingering in wake
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-0.2, 0.0, 0.0], "pos1": [-2.3, 0.0, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.68, 0.68, 0.68],
				"color": "#113B2B", "c1": 0, "hdr": 0.45,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.22, "speed": 1.2, "gravity": 0.4, "drag": 1.5,
				"turbulence": 0.35, "life_min": 0.4, "life_max": 0.85,
			}),
			# Vibrant emerald plasma glow light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.4, 0.0, 0.0], "pos1": [0.4, 0.0, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.6, "light_range": 6.8,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
