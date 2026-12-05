extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/rain-splash",
	"category": "water",
	"theme": "Liurnia Moonlit Puddle Downpour",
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
		"palette": S.PAL["water"],
		"layers": [
			# Shimmering moonlit puddle reflection pool
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [3.6, 1.0, 3.6], "scale1": [3.85, 1.0, 3.85],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 1.7, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Fast slanting silver rain streaks pelting the wet stone
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 29,
				"pos0": [0.0, 3.4, 0.0], "pos1": [-0.35, 0.0, 0.0],
				"scale0": [0.065, 0.065, 0.065], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.15,
				"hdr": 3.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 2.8, "speed": 9.8,
				"gravity": -12.0, "drag": 0.05, "stretch": 4.2,
				"life_min": 0.25, "life_max": 0.55,
			}),
			# Three staggered interfering concentric puddle ripples
			S.decal({
				"t0": 0.0, "t1": 0.94, "seed_off": 41,
				"pos0": [-0.48, 0.028, 0.28], "pos1": [-0.48, 0.028, 0.28],
				"scale0": [0.22, 1.0, 0.22], "scale1": [2.35, 1.0, 2.35],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 2.9, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.30, "t1": 1.0, "seed_off": 53,
				"pos0": [0.58, 0.034, -0.35], "pos1": [0.58, 0.034, -0.35],
				"scale0": [0.18, 1.0, 0.18], "scale1": [2.05, 1.0, 2.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 3.1, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			S.decal({
				"t0": 0.58, "t1": 1.0, "seed_off": 67,
				"pos0": [0.05, 0.038, 0.52], "pos1": [0.05, 0.038, 0.52],
				"scale0": [0.16, 1.0, 0.16], "scale1": [1.75, 1.0, 1.75],
				"c0": 3, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 2.7, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Hopping micro-crown droplets & crisp upward splash needles
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 83,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 0.58, 0.0],
				"scale0": [0.075, 0.075, 0.075], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.42,
				"hdr": 3.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.6, "speed": 2.3,
				"gravity": -10.5, "drag": 0.6, "stretch": 1.0,
				"life_min": 0.20, "life_max": 0.50,
			}),
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 97,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.06, 0.06, 0.06], "scale1": [0.018, 0.018, 0.018],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.42,
				"hdr": 4.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.5, "speed": 3.0,
				"gravity": -11.0, "drag": 0.7, "stretch": 2.2,
				"life_min": 0.18, "life_max": 0.42,
			}),
			# Moonlit specular surface glints sparkling across the puddle
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 109,
				"pos0": [0.0, 0.06, 0.0], "pos1": [0.0, 0.10, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.46,
				"hdr": 4.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.55, "speed": 0.4,
				"stretch": 1.0, "life_min": 0.20, "life_max": 0.52,
			}),
			# Low damp moonlit rain mist skimming across the wet puddle
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 127,
				"pos0": [0.0, 0.20, 0.0], "pos1": [0.0, 0.50, 0.0],
				"scale0": [0.58, 0.58, 0.58], "scale1": [1.35, 1.35, 1.35],
				"color": "#1E3648", "alpha_in": 0.22, "alpha_out": 0.48,
				"hdr": 0.54, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_RING, "spread": 1.3, "speed": 0.70,
				"gravity": 0.16, "drag": 1.2, "turbulence": 0.36, "stretch": 1.0,
				"life_min": 0.50, "life_max": 0.95,
			}),
			# Subtle moonlit puddle reflection light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.65, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.8, "turbulence": 0.22, "light_range": 6.8,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
