extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/water-jet",
	"category": "water",
	"theme": "Pressurized Carian Hydro Torrent",
	"duration": 1.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.08,
	"origin_y": 1.15,
	"flags": S.FLAG_DIRECTIONAL,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Pressurized foaming nozzle flare & specular cross-glint at origin
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.10, 0.0, 0.0], "pos1": [0.16, 0.0, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.34, 0.34, 0.34],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.8, "turbulence": 0.42, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 19,
				"pos0": [0.14, 0.0, 0.0], "pos1": [0.24, 0.0, 0.0],
				"scale0": [0.82, 0.38, 1.0], "scale1": [0.16, 0.09, 0.16],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.44,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.10, "speed": 0.6, "stretch": 1.0,
				"life_min": 0.32, "life_max": 0.72,
			}),
			# Tight glassy inner water rod blasting horizontally along +X
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.10, 0.0, 0.0], "pos1": [4.35, -0.35, 0.0],
				"scale0": [0.18, 1.0, 0.18], "scale1": [0.38, 1.0, 0.38],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "style": S.BEAM_WATER, "speed": 11.0,
				"swirl": 1.8, "turbulence": 0.25, "ease": S.EASE_LINEAR,
			}),
			# Outer turbulent frothy water sheath & spiraling hydro-vortex ribbon
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 41,
				"pos0": [0.30, 0.0, 0.0], "pos1": [4.60, -0.45, 0.0],
				"scale0": [0.26, 1.0, 0.26], "scale1": [0.74, 1.0, 0.74],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.1416, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 2.8, "style": S.BEAM_WATER, "speed": 8.0,
				"swirl": 3.0, "turbulence": 0.40, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 53,
				"pos0": [0.85, -0.04, 0.0], "pos1": [3.20, -0.26, 0.0],
				"scale0": [0.42, 0.34, 0.42], "scale1": [0.92, 0.44, 0.92],
				"rot0": [0.0, 0.0, 1.5708], "rot1": [6.283, 0.0, 1.5708],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.6, "stretch": 0.60, "turbulence": 0.32, "ease": S.EASE_LINEAR,
			}),
			# Breaking water chunks & high-speed spray streaks arcing down under gravity
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 67,
				"pos0": [0.35, 0.0, 0.0], "pos1": [4.85, -0.42, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.30,
				"hdr": 4.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.22, "speed": 8.8,
				"gravity": -6.2, "drag": 0.45, "stretch": 3.2,
				"life_min": 0.35, "life_max": 0.80,
			}),
			# Fine translucent atomized mist cloud billowing around the far jet tip
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 101,
				"pos0": [1.80, -0.10, 0.0], "pos1": [4.95, -0.58, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [1.24, 1.24, 1.24],
				"color": "#5288A4", "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 0.68, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_CONE, "spread": 0.36, "speed": 4.8,
				"gravity": -1.4, "drag": 1.4, "turbulence": 0.48, "stretch": 1.0,
				"life_min": 0.40, "life_max": 0.90,
			}),
			# Wet glistening droplets scattering laterally along the stream
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 137,
				"pos0": [0.80, 0.0, 0.0], "pos1": [4.40, -0.35, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 3.6, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CONE, "spread": 0.34, "speed": 6.4,
				"gravity": -7.5, "drag": 0.70, "stretch": 1.0,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# Wet foaming wash ripple along the arena floor beneath the jet
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [2.85, 0.025, 0.0], "pos1": [2.85, 0.025, 0.0],
				"scale0": [2.60, 1.0, 1.65], "scale1": [3.20, 1.0, 2.05],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "style": S.DECAL_RIPPLE, "ease": S.EASE_PULSE,
			}),
			# Travelling hydro glow along the torrent
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [1.80, 0.0, 0.0], "pos1": [2.10, -0.10, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.8, "turbulence": 0.24, "light_range": 7.4,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
