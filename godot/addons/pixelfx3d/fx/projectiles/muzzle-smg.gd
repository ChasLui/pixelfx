extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/muzzle-smg",
	"category": "projectiles",
	"theme": "Rapid Blackpowder Volley Flash",
	"duration": 1.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Rapidly strobing spiky muzzle flame cone along +X
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.05, 1.15, 0.0], "pos1": [1.58, 1.15, 0.0],
				"scale0": [0.30, 1.0, 0.30], "scale1": [0.15, 1.0, 0.15],
				"c0": 3, "c1": 1, "hdr": 6.2, "style": S.BEAM_FLAME,
				"speed": 18.5, "swirl": 5.2, "turbulence": 0.54,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Hot white-gold flash core pulsing with each round
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.24, 1.15, 0.0], "pos1": [0.36, 1.15, 0.0],
				"scale0": [0.40, 0.22, 0.22], "scale1": [0.58, 0.30, 0.30],
				"c0": 3, "c1": 2, "hdr": 6.6, "turbulence": 0.46,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Pulsing muzzle shockwave collar ribbon
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 37,
				"pos0": [0.32, 1.15, 0.0], "pos1": [0.75, 1.15, 0.0],
				"scale0": [0.30, 0.20, 0.30], "scale1": [0.72, 0.16, 0.72],
				"rot0": [0.0, -0.35, 1.5708], "rot1": [0.0, 0.35, 1.5708],
				"c0": 3, "c1": 2, "hdr": 4.2, "stretch": 0.45,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_PULSE,
			}),
			# Strobing 4-point cross-flares flickering at the muzzle crown
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 47,
				"pos0": [0.18, 1.15, 0.0], "pos1": [0.46, 1.15, 0.0],
				"scale0": [0.72, 0.72, 0.72], "scale1": [0.10, 0.10, 0.10],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_CONE, "spread": 0.18, "speed": 1.5,
				"stretch": 1.0, "life_min": 0.12, "life_max": 0.26,
			}),
			# Continuous torrent of supersonic sparks pouring out +X
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 71,
				"pos0": [0.16, 1.15, 0.0], "pos1": [1.95, 1.15, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 1, "hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.38, "speed": 8.8,
				"gravity": -4.2, "drag": 1.8, "stretch": 3.8,
				"life_min": 0.18, "life_max": 0.55,
			}),
			# Piling wisps of drifting cordite smoke rising above the muzzle
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.25, 1.18, 0.0], "pos1": [1.08, 1.60, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.92, 0.92, 0.92],
				"color": "#423B4A", "c1": 0, "hdr": 0.38,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.44, "speed": 1.9, "gravity": 1.0, "drag": 2.0,
				"swirl": 1.0, "turbulence": 0.46, "stretch": 1.0,
				"life_min": 0.40, "life_max": 0.90,
			}),
			# Stream of ejected spinning brass casings arcing sideways to +Z
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 131,
				"pos0": [-0.08, 1.18, 0.10], "pos1": [-0.28, 1.32, 0.90],
				"scale0": [0.048, 0.12, 0.048], "scale1": [0.048, 0.12, 0.048],
				"color": "#E8BC52", "c1": 3, "hdr": 2.4, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_CONE, "spread": 0.30, "speed": 2.8,
				"gravity": -8.5, "drag": 0.5, "life_min": 0.45, "life_max": 0.85,
			}),
			# Flickering rapid-fire dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.48, 1.18, 0.0], "pos1": [0.48, 1.18, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "light_range": 7.8,
				"turbulence": 0.68, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
