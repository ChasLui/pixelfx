extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/damage-number",
	"category": "ui",
	"theme": "Bloodflame Critical Hit-Pop Telemetry",
	"duration": 1.05,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.14,
	"shake": 0.22,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			# Immediate crisp crimson impact shock dome
			S.shell({
				"t0": 0.0, "t1": 0.38, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.08, 1.48, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [1.35, 1.35, 1.35],
				"c0": 3, "c1": 2, "hdr": 6.0, "turbulence": 0.32,
				"alpha_in": 0.03, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			# Diagonal critical-hit bloodflame slash flash
			S.beam({
				"t0": 0.0, "t1": 0.36, "count": 1, "seed_off": 23,
				"pos0": [-0.85, 1.02, 0.0], "pos1": [0.95, 1.88, 0.0],
				"scale0": [0.11, 1.0, 0.11], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.BEAM_LASER,
				"speed": 14.0, "alpha_in": 0.03, "alpha_out": 0.56,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Blinding critical-hit anamorphic star flare
			S.burst({
				"t0": 0.0, "t1": 0.38, "count": 4, "seed_off": 37,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.08, 1.48, 0.0],
				"scale0": [2.2, 0.46, 1.0], "scale1": [3.0, 0.10, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.18,
				"stretch": 1.0, "alpha_in": 0.03, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Popping crimson-gold damage glints arcing upward like a hit-pop indicator
			S.burst({
				"t0": 0.0, "t1": 0.88, "count": 18, "seed_off": 53,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.32, 2.25, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 5.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_CONE, "spread": 0.52, "speed": 3.2,
				"gravity": -5.0, "drag": 1.1, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Sharp steel-crimson spark streaks bursting from impact point
			S.burst({
				"t0": 0.0, "t1": 0.64, "count": 26, "seed_off": 71,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.0, 1.38, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.025, 0.025, 0.025],
				"color": "#FFD496", "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.32, "speed": 5.4,
				"gravity": -4.4, "drag": 1.6, "stretch": 3.2,
				"life_min": 0.32, "life_max": 0.85,
			}),
			# Crisp crimson bloodflame droplets splashing outward
			S.burst({
				"t0": 0.02, "t1": 0.88, "count": 18, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.38, 0.0], "pos1": [0.25, 1.55, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 1, "hdr": 1.2, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.38, "speed": 3.4,
				"gravity": -8.2, "drag": 0.9, "stretch": 1.0,
				"life_min": 0.38, "life_max": 0.9,
			}),
			# Punchy bloodflame impact light
			S.light({
				"t0": 0.0, "t1": 0.70, "seed_off": 197,
				"pos0": [0.08, 1.45, 0.0], "pos1": [0.22, 1.62, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.8, "light_range": 7.2,
				"turbulence": 0.22, "ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
