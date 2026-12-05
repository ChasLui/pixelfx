extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/muzzle-smg",
	"category": "projectiles",
	"theme": "rapid_fire_flash",
	"duration": 1.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": 0.08,
	"shake": 0.12,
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
				"pos0": [0.05, 1.15, 0.0], "pos1": [1.45, 1.15, 0.0],
				"scale0": [0.28, 1.0, 0.28], "scale1": [0.14, 1.0, 0.14],
				"c0": 3, "c1": 1, "hdr": 5.8, "style": S.BEAM_FLAME,
				"speed": 18.0, "swirl": 5.0, "turbulence": 0.52,
				"alpha_in": 0.03, "alpha_out": 0.03, "ease": S.EASE_PULSE,
			}),
			# Hot white-gold flash core pulsing with each round
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.24, 1.15, 0.0], "pos1": [0.34, 1.15, 0.0],
				"scale0": [0.38, 0.20, 0.20], "scale1": [0.54, 0.28, 0.28],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.45,
				"alpha_in": 0.03, "alpha_out": 0.03, "ease": S.EASE_PULSE,
			}),
			# Pulsing 4-point cross-flares flickering at the muzzle crown
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 47,
				"pos0": [0.18, 1.15, 0.0], "pos1": [0.42, 1.15, 0.0],
				"scale0": [0.62, 0.62, 0.62], "scale1": [0.10, 0.10, 0.10],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_CONE, "spread": 0.18, "speed": 1.4,
				"life_min": 0.12, "life_max": 0.25,
			}),
			# Continuous torrent of supersonic sparks pouring out +X
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 71,
				"pos0": [0.16, 1.15, 0.0], "pos1": [1.8, 1.15, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 1, "hdr": 5.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.36, "speed": 8.4,
				"gravity": -4.2, "drag": 1.8, "stretch": 3.8,
				"life_min": 0.18, "life_max": 0.55,
			}),
			# Piling wisps of drifting cordite smoke rising above the muzzle
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.25, 1.18, 0.0], "pos1": [1.0, 1.55, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.85, 0.85, 0.85],
				"color": "#423C4B", "c1": 0, "hdr": 0.36,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.42, "speed": 1.8, "gravity": 1.0, "drag": 2.0,
				"swirl": 1.0, "turbulence": 0.45, "life_min": 0.4, "life_max": 0.9,
			}),
			# Stream of ejected brass casings arcing sideways to +Z
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 131,
				"pos0": [-0.08, 1.18, 0.1], "pos1": [-0.28, 1.32, 0.9],
				"scale0": [0.045, 0.11, 0.045], "scale1": [0.045, 0.11, 0.045],
				"color": "#E6B84C", "c1": 3, "hdr": 2.2, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_CONE, "spread": 0.3, "speed": 2.8,
				"gravity": -8.5, "drag": 0.5, "life_min": 0.45, "life_max": 0.85,
			}),
			# Flickering rapid-fire dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.45, 1.18, 0.0], "pos1": [0.45, 1.18, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.8, "light_range": 7.2,
				"turbulence": 0.65, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
