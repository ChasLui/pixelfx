extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/shooting-stars",
	"category": "weather",
	"theme": "radahn-celestial-comets",
	"duration": 10.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#140B29", "#7C3FD4", "#FFBA6B", "#FFFBF0"],
		"layers": [
			# Streaking Radahn-style celestial comets slashing diagonally across the night sky
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 11,
				"pos0": [-7.5, 9.4, -4.5], "pos1": [7.5, 4.2, -1.5],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 6.0, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_LINE,
				"spread": 5.2, "speed": 13.8, "gravity": -1.8, "drag": 0.15,
				"turbulence": 0.25, "stretch": 5.8, "life_min": 0.22, "life_max": 0.56,
			}),
			# Glowing Radahn meteor cores tumbling diagonally along the comet arcs
			S.solid({
				"t0": 0.06, "t1": 0.52, "count": 1, "seed_off": 19,
				"pos0": [-6.8, 9.8, -4.2], "pos1": [4.4, 4.8, -1.8],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.22, 0.22, 0.22],
				"rot0": [0.0, 0.0, 0.0], "rot1": [4.2, 5.4, 3.6],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.35,
				"hdr": 3.4, "style": S.SOLID_ROCK, "ease": S.EASE_OUT_CUBIC,
			}),
			# Hero Radahn comet blaze 1 scorching across the upper sky
			S.beam({
				"t0": 0.06, "t1": 0.46, "seed_off": 29,
				"pos0": [-6.8, 9.8, -4.2], "pos1": [4.4, 4.8, -1.8],
				"scale0": [0.22, 1.0, 0.22], "scale1": [0.05, 1.0, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 6.0, "style": S.BEAM_FLAME, "swirl": 1.6,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Hero Radahn comet blaze 2 with gravity-violet plasma tail
			S.beam({
				"t0": 0.52, "t1": 0.92, "seed_off": 43,
				"pos0": [-4.4, 10.2, -5.0], "pos1": [6.8, 5.2, -2.0],
				"scale0": [0.20, 1.0, 0.20], "scale1": [0.04, 1.0, 0.04],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 5.6, "style": S.BEAM_LASER, "swirl": -1.2,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# High twinkling starfield glints across the night dome
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 61,
				"pos0": [0.0, 9.0, -3.5], "pos1": [0.0, 8.5, -3.5],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.48,
				"hdr": 4.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 11.8, "speed": 0.15, "gravity": 0.0, "drag": 1.0,
				"turbulence": 0.2, "life_min": 0.35, "life_max": 0.85,
			}),
			# Shimmering cosmic stardust trailing gently downward after the comets
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 79,
				"pos0": [0.0, 7.6, -2.5], "pos1": [0.0, 1.5, -1.5],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.02, 0.02, 0.02],
				"c0": 2, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 3.2, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 9.8, "speed": 1.4, "gravity": -0.65, "drag": 0.8,
				"swirl": 0.4, "turbulence": 0.55, "life_min": 0.45, "life_max": 0.94,
			}),
			# Cool celestial starlight wash
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 7.8, -2.5], "pos1": [0.0, 7.8, -2.5],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.9, "light_range": 20.0, "turbulence": 0.18,
				"ease": S.EASE_PULSE,
			}),
		],
	}
