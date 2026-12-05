extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/coin-spin",
	"category": "pickups",
	"theme": "tarnished-gold-rune",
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
			# Spinning hammered tarnished-gold coin relic
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 13,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 1.04, 0.0],
				"scale0": [0.38, 0.38, 0.09], "scale1": [0.38, 0.38, 0.09],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.283, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.0, "style": S.SOLID_BLADE, "ease": S.EASE_LINEAR,
			}),
			# Soft warm gold aura breathing around the coin
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 0.96, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [0.54, 0.54, 0.54],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.2, "turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
			# First rim glint flash when the coin face catches the light
			S.burst({
				"t0": 0.08, "t1": 0.46, "count": 4, "seed_off": 37,
				"pos0": [0.16, 1.12, 0.08], "pos1": [0.22, 1.18, 0.10],
				"scale0": [0.26, 0.26, 0.26], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.6, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.14, "speed": 0.6, "gravity": 0.2, "drag": 2.2,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Second rim glint flash on the opposite half-turn
			S.burst({
				"t0": 0.56, "t1": 0.94, "count": 4, "seed_off": 53,
				"pos0": [-0.16, 0.84, -0.08], "pos1": [-0.22, 0.90, -0.10],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.14, "speed": 0.6, "gravity": 0.2, "drag": 2.2,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Tiny golden sparkles orbiting the hovering coin
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 71,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.1, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.58, "speed": 1.1, "gravity": 0.35, "drag": 0.6,
				"swirl": 2.8, "turbulence": 0.35, "life_min": 0.45, "life_max": 0.9,
			}),
			# Floor reflection ring narrowing and brightening with the spin
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.75, 1.0, 0.75], "scale1": [1.05, 1.0, 1.05],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.2, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Warm tarnished-gold pickup light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 103,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.95, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.2, "light_range": 5.5, "turbulence": 0.12,
				"ease": S.EASE_PULSE,
			}),
		],
	}
