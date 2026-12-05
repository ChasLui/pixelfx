extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/power-star",
	"category": "pickups",
	"theme": "Elden Great Rune Star",
	"duration": 1.6,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["gold_lightning"],
		"layers": [
			# Rotating faceted golden Great Rune celestial star core
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.12, 0.0], "pos1": [0.0, 1.22, 0.0],
				"scale0": [0.48, 0.48, 0.48], "scale1": [0.48, 0.48, 0.48],
				"rot0": [0.42, 0.0, 0.42], "rot1": [0.42, 6.283, 0.42],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 4.4, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Six orbiting gilded relic star-point shards framing the Great Rune
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 19,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.20, 0.0],
				"scale0": [0.10, 0.26, 0.08], "scale1": [0.10, 0.26, 0.08],
				"rot0": [0.25, 0.0, 0.35], "rot1": [0.25, 6.283, 0.35],
				"c0": 3, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.8, "style": S.SOLID_SHARD, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.88, "speed": 1.8, "swirl": 2.4, "ease": S.EASE_LINEAR,
			}),
			# Radiant white-gold core pulse sphere & central Site-of-Grace cross-flare
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 29,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.16, 0.0],
				"scale0": [0.30, 0.30, 0.30], "scale1": [0.54, 0.54, 0.54],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "turbulence": 0.24, "ease": S.EASE_PULSE,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 37,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.20, 0.0],
				"scale0": [1.85, 0.66, 1.0], "scale1": [0.26, 0.14, 0.26],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 7.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.08, "speed": 0.25, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.88,
			}),
			# Subtle celestial golden Grace shaft descending onto the relic
			S.beam({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.0, 3.10, 0.0],
				"scale0": [0.28, 1.0, 0.28], "scale1": [0.58, 1.0, 0.58],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.1, "style": S.BEAM_PILLAR, "speed": 2.0,
				"swirl": 1.4, "ease": S.EASE_PULSE,
			}),
			# Counter-rotating gyroscopic Elden Great Rune ring ribbons
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 53,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.16, 0.0],
				"scale0": [1.02, 0.30, 1.02], "scale1": [1.04, 0.30, 1.04],
				"rot0": [0.56, 0.0, 0.36], "rot1": [0.56, 6.283, 0.36],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.8, "stretch": 0.52, "turbulence": 0.16, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 67,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.16, 0.0],
				"scale0": [0.94, 0.26, 0.94], "scale1": [0.96, 0.26, 0.96],
				"rot0": [-0.56, 3.14, -0.36], "rot1": [-0.56, -3.14, -0.36],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 4.4, "stretch": 0.52, "turbulence": 0.16, "ease": S.EASE_LINEAR,
			}),
			# Orbiting brilliant 4-point star glints & ascending sacred runes
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 79,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.24, 0.0],
				"scale0": [0.26, 0.26, 0.26], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.45,
				"hdr": 6.0, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.08, "speed": 1.5, "gravity": 0.18, "drag": 0.65,
				"swirl": 3.4, "turbulence": 0.30, "stretch": 1.0,
				"life_min": 0.40, "life_max": 0.88,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 97,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 4.8, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.96, "speed": 1.1, "gravity": 0.85, "drag": 0.60,
				"swirl": 2.4, "stretch": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			# Radiating golden sun-ray streaks bursting softly outward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 113,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.16, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.48,
				"hdr": 5.2, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.22, "speed": 2.6, "gravity": 0.0, "drag": 1.5,
				"stretch": 2.9, "life_min": 0.35, "life_max": 0.78,
			}),
			# Double-layered sacred Great Rune crest etched on the arena floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.85, 1.0, 1.85], "scale1": [2.15, 1.0, 2.15],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.6, "style": S.DECAL_RUNE, "ease": S.EASE_PULSE,
			}),
			# Blinding golden Great Rune star light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 149,
				"pos0": [0.0, 1.16, 0.0], "pos1": [0.0, 1.16, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 5.8, "light_range": 9.8, "turbulence": 0.15,
				"ease": S.EASE_PULSE,
			}),
		],
	}
