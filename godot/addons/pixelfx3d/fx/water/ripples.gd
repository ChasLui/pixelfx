extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "water/ripples",
	"category": "water",
	"theme": "Tranquil Moonlit Pond Ripples",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["water"],
		"layers": [
			# Calm dark-teal liquid mirror glow
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [2.2, 1.0, 2.2], "scale1": [2.6, 1.0, 2.6],
				"c0": 1, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.15,
				"hdr": 1.5, "style": S.DECAL_GLOW, "ease": S.EASE_PULSE,
			}),
			# Wave 1: primary crisp expanding concentric water ripple
			S.decal({
				"t0": 0.0, "t1": 0.92,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.28, 1.0, 0.28], "scale1": [3.5, 1.0, 3.5],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 3.0, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Wave 2: trailing harmonic ripple ring catching moonlit sheen
			S.decal({
				"t0": 0.26, "t1": 1.0,
				"pos0": [0.0, 0.035, 0.0], "pos1": [0.0, 0.035, 0.0],
				"scale0": [0.22, 1.0, 0.22], "scale1": [2.9, 1.0, 2.9],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.52,
				"hdr": 2.4, "style": S.DECAL_RIPPLE, "ease": S.EASE_OUT_QUAD,
			}),
			# Delicate crest glints sparkling along the spreading rings
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 14, "seed_off": 47,
				"pos0": [0.0, 0.06, 0.0], "pos1": [0.0, 0.08, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.18, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_RING, "spread": 1.1, "speed": 0.8,
				"gravity": 0.0, "drag": 1.4, "life_min": 0.25, "life_max": 0.6,
			}),
			# Gentle center dimple bead rebound
			S.shell({
				"t0": 0.0, "t1": 0.28,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.18, 0.0],
				"scale0": [0.08, 0.06, 0.08], "scale1": [0.14, 0.22, 0.14],
				"c0": 3, "c1": 2, "alpha_in": 0.15, "alpha_out": 0.55,
				"hdr": 3.4, "turbulence": 0.1, "ease": S.EASE_PULSE,
			}),
			# Soft lunar reflection light
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 0.35, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.12, "alpha_out": 0.12,
				"hdr": 2.1, "turbulence": 0.1, "light_range": 5.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
