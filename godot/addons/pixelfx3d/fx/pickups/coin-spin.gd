extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/coin-spin",
	"category": "pickups",
	"theme": "Golden Rune Relic Coin",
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
		"palette": S.PAL["grace"],
		"layers": [
			# Spinning hammered Tarnished-gold coin relic
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 13,
				"pos0": [0.0, 0.94, 0.0], "pos1": [0.0, 1.06, 0.0],
				"scale0": [0.40, 0.40, 0.09], "scale1": [0.40, 0.40, 0.09],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.283, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.4, "style": S.SOLID_BLADE, "ease": S.EASE_LINEAR,
			}),
			# Warm breathing Grace aura enveloping the relic coin
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.44, 0.44, 0.44], "scale1": [0.58, 0.58, 0.58],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.6, "turbulence": 0.22, "ease": S.EASE_PULSE,
			}),
			# Delicate calligraphic golden halo ribbon circling the spinning edge
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 31,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.66, 0.16, 0.66], "scale1": [0.68, 0.16, 0.68],
				"rot0": [0.42, 0.0, 0.25], "rot1": [0.42, 6.283, 0.25],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.6, "stretch": 0.48, "turbulence": 0.14, "ease": S.EASE_LINEAR,
			}),
			# Staggered specular cross-flare glints catching the coin faces
			S.burst({
				"t0": 0.06, "t1": 0.48, "count": 4, "seed_off": 43,
				"pos0": [0.18, 1.14, 0.08], "pos1": [0.24, 1.20, 0.10],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 6.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.14, "speed": 0.6, "gravity": 0.2, "drag": 2.2,
				"stretch": 1.0, "life_min": 0.50, "life_max": 0.95,
			}),
			S.burst({
				"t0": 0.54, "t1": 0.96, "count": 4, "seed_off": 59,
				"pos0": [-0.18, 0.86, -0.08], "pos1": [-0.24, 0.92, -0.10],
				"scale0": [0.30, 0.30, 0.30], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 5.8, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.14, "speed": 0.6, "gravity": 0.2, "drag": 2.2,
				"stretch": 1.0, "life_min": 0.50, "life_max": 0.95,
			}),
			# Orbiting golden starlight sparkles & floating micro-runes
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 73,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 1.18, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.6, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.62, "speed": 1.2, "gravity": 0.38, "drag": 0.60,
				"swirl": 2.9, "turbulence": 0.35, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.90,
			}),
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 89,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.48,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.56, "speed": 0.85, "gravity": 0.72, "drag": 0.65,
				"swirl": 2.0, "stretch": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			# Sacred golden floor rune crest reflecting beneath the coin
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.05, 1.0, 1.05], "scale1": [1.30, 1.0, 1.30],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.6, "style": S.DECAL_RUNE, "ease": S.EASE_PULSE,
			}),
			# Warm tarnished-gold pickup light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.8, "light_range": 6.4, "turbulence": 0.12,
				"ease": S.EASE_PULSE,
			}),
		],
	}
