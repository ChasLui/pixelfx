extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/water-jet",
	"category": "water",
	"theme": "Pressurized Hydro Torrent",
	"duration": 1.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.06,
	"origin_y": 1.15,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Pressurized foaming nozzle flare at the emitter origin
			S.shell({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.1, 0.0, 0.0], "pos1": [0.15, 0.0, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.3, 0.3, 0.3],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 4.2, "turbulence": 0.4, "ease": S.EASE_PULSE,
			}),
			# Tight glassy inner water rod blasting horizontally along +X
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.1, 0.0, 0.0], "pos1": [4.1, -0.35, 0.0],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.34, 1.0, 0.34],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "style": S.BEAM_WATER, "speed": 10.5,
				"swirl": 1.6, "turbulence": 0.24, "ease": S.EASE_LINEAR,
			}),
			# Outer turbulent frothy water sheath expanding along the jet
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.3, 0.0, 0.0], "pos1": [4.3, -0.45, 0.0],
				"scale0": [0.24, 1.0, 0.24], "scale1": [0.68, 1.0, 0.68],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.4, "style": S.BEAM_WATER, "speed": 7.5,
				"swirl": 2.8, "turbulence": 0.38, "ease": S.EASE_LINEAR,
			}),
			# Breaking water chunks & high-speed spray streaks arcing down under gravity
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 59,
				"pos0": [0.35, 0.0, 0.0], "pos1": [4.6, -0.4, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.3,
				"hdr": 3.5, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.2, "speed": 8.4,
				"gravity": -6.2, "drag": 0.45, "stretch": 3.2,
				"life_min": 0.35, "life_max": 0.8,
			}),
			# Fine translucent atomized mist cloud billowing around the far jet tip
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 101,
				"pos0": [1.8, -0.1, 0.0], "pos1": [4.7, -0.55, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [1.15, 1.15, 1.15],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 0.72, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CONE, "spread": 0.34, "speed": 4.6,
				"gravity": -1.4, "drag": 1.4, "turbulence": 0.48,
				"life_min": 0.4, "life_max": 0.9,
			}),
			# Wet glistening droplets scattering sideways
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 137,
				"pos0": [0.8, 0.0, 0.0], "pos1": [4.2, -0.35, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 3.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CONE, "spread": 0.32, "speed": 6.2,
				"gravity": -7.5, "drag": 0.7, "life_min": 0.35, "life_max": 0.85,
			}),
			# Travelling hydro glow along the stream
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [1.6, 0.0, 0.0], "pos1": [1.9, -0.1, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.2, "turbulence": 0.22, "light_range": 6.5,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
