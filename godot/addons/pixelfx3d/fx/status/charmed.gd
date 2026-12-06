extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/charmed",
	"category": "status",
	"theme": "Miquella's Bewitching Branch",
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
		"palette": ["#361428", "#C85A88", "#F7C4B8", "#FFF7EC"],
		"layers": [
			# Soft rose-gold bewitching sigil turning beneath the enthralled target
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.2, 1.0, 2.2], "scale1": [2.5, 1.0, 2.5],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.5708, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.4, "style": S.DECAL_RUNE,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Warm velvet floor glow pool cradling the charm aura
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [2.8, 1.0, 2.8], "scale1": [3.1, 1.0, 3.1],
				"c0": 1, "c1": 2, "hdr": 1.8, "style": S.DECAL_GLOW,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Hypnotic ascending calligraphic silk ribbon twining around the body
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 29,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 1.62, 0.0],
				"scale0": [0.96, 0.16, 0.96], "scale1": [1.14, 0.14, 1.14],
				"rot0": [0.22, 0.0, 0.14], "rot1": [0.22, 6.2832, 0.14],
				"c0": 2, "c1": 3, "hdr": 4.4, "spread": 0.42, "stretch": 0.60,
				"turbulence": 0.16, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Delicate counter-spinning brow crown ribbon
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 43,
				"pos0": [0.0, 1.98, 0.0], "pos1": [0.0, 2.06, 0.0],
				"scale0": [0.64, 0.12, 0.64], "scale1": [0.72, 0.12, 0.72],
				"rot0": [-0.15, 0.0, 0.1], "rot1": [-0.15, -6.2832, 0.1],
				"c0": 3, "c1": 2, "hdr": 4.8, "stretch": 0.55, "turbulence": 0.12,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Soft rose-pearl Fresnel enchantment shroud
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 59,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.92, 1.32, 0.92], "scale1": [1.02, 1.40, 1.02],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.2, 0.0],
				"c0": 1, "c1": 2, "hdr": 2.0, "turbulence": 0.24,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Gentle bewitching starlight glint pulsing near the brow
			S.burst({
				"t0": 0.18, "t1": 0.64, "count": 3, "seed_off": 73,
				"pos0": [0.0, 2.02, 0.0], "pos1": [0.0, 2.12, 0.0],
				"scale0": [1.35, 0.32, 1.0], "scale1": [1.85, 0.10, 1.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.15, "speed": 0.12,
				"stretch": 1.0, "alpha_in": 0.12, "alpha_out": 0.52,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Helical stream of Miquella's golden-rose bewitchment runes
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 97,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 2.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.95, "speed": 0.95,
				"gravity": 0.85, "drag": 0.7, "swirl": 1.8, "turbulence": 0.24,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			# Drifting bewitching rose petals swirling softly around the target
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.10, 0.10, 0.10],
				"c0": 2, "c1": 1, "hdr": 2.2, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.15, "speed": 0.85,
				"gravity": 0.45, "drag": 0.8, "swirl": 1.5, "turbulence": 0.45,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.9,
			}),
			# Luminous rose-ivory pollen motes
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 157,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 1.05, "speed": 0.65,
				"gravity": 0.55, "drag": 0.8, "swirl": 1.2, "turbulence": 0.35,
				"stretch": 1.0, "life_min": 0.4, "life_max": 0.88,
			}),
			# Enchanting warm rose-gold aura light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "light_range": 7.4,
				"turbulence": 0.14, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
