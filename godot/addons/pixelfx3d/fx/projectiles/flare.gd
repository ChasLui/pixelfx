extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/flare",
	"category": "projectiles",
	"theme": "bloodflame_signal",
	"duration": 4.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.85,
	"shake": 0.12,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			# Ground launch flash & ignition ring
			S.decal({
				"t0": 0.0, "t1": 0.25, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.4, 1.0, 0.4], "scale1": [1.8, 1.0, 1.8],
				"c0": 3, "c1": 1, "hdr": 3.5, "style": S.DECAL_RING,
				"alpha_in": 0.08, "alpha_out": 0.7, "ease": S.EASE_OUT_QUAD,
			}),
			# Ascending rocket streak column from ground to apex
			S.beam({
				"t0": 0.0, "t1": 0.26, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.05, 0.0], "pos1": [0.1, 4.4, 0.0],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.05, 1.0, 0.05],
				"c0": 3, "c1": 2, "hdr": 5.0, "style": S.BEAM_FLAME,
				"speed": 8.0, "swirl": 2.0, "turbulence": 0.25,
				"alpha_in": 0.06, "alpha_out": 0.65, "ease": S.EASE_OUT_QUAD,
			}),
			# Apex burst star flash when the signal flare ignites
			S.shell({
				"t0": 0.21, "t1": 0.38, "count": 1, "seed_off": 47,
				"pos0": [0.1, 4.4, 0.0], "pos1": [0.1, 4.4, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [1.35, 1.35, 1.35],
				"c0": 3, "c1": 2, "hdr": 6.4, "turbulence": 0.4,
				"alpha_in": 0.1, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Hanging pulsing crimson star slowly descending as it burns
			S.shell({
				"t0": 0.23, "t1": 0.96, "count": 1, "seed_off": 71,
				"pos0": [0.1, 4.4, 0.0], "pos1": [0.35, 2.8, 0.1],
				"scale0": [0.36, 0.36, 0.36], "scale1": [0.18, 0.18, 0.18],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.35,
				"alpha_in": 0.06, "alpha_out": 0.35, "ease": S.EASE_LINEAR,
			}),
			# Blinding 4-point cross-glint pulsing around the hanging flare
			S.stream({
				"t0": 0.23, "t1": 0.94, "count": 10, "seed_off": 97,
				"pos0": [0.1, 4.4, 0.0], "pos1": [0.35, 2.9, 0.1],
				"scale0": [0.65, 0.65, 0.65], "scale1": [0.18, 0.18, 0.18],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_LINE, "spread": 0.12, "speed": 0.4,
				"gravity": -0.3, "life_min": 0.2, "life_max": 0.45,
			}),
			# Dripping incandescent crimson sparks falling beneath the star
			S.stream({
				"t0": 0.24, "t1": 0.96, "count": 44, "seed_off": 131,
				"pos0": [0.1, 4.35, 0.0], "pos1": [0.35, 2.85, 0.1],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 4.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.25, "speed": 1.4,
				"gravity": -4.2, "drag": 1.1, "turbulence": 0.4,
				"stretch": 2.6, "life_min": 0.3, "life_max": 0.75,
			}),
			# Red-lit smoke canopy pooling above the hanging flare
			S.stream({
				"t0": 0.22, "t1": 1.0, "count": 28, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.1, 4.5, 0.0], "pos1": [0.4, 3.2, 0.1],
				"scale0": [0.32, 0.32, 0.32], "scale1": [1.25, 1.25, 1.25],
				"color": "#4A222C", "c1": 0, "hdr": 0.5,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.35, "speed": 0.9, "gravity": 0.75, "drag": 1.6,
				"swirl": 0.7, "turbulence": 0.45, "life_min": 0.45, "life_max": 0.95,
			}),
			# Bright crimson beacon light illuminating the arena below
			S.light({
				"t0": 0.20, "t1": 0.98, "seed_off": 197,
				"pos0": [0.1, 4.4, 0.0], "pos1": [0.35, 2.8, 0.1],
				"c0": 2, "c1": 1, "hdr": 5.8, "light_range": 12.0,
				"alpha_in": 0.06, "alpha_out": 0.3, "ease": S.EASE_PULSE,
			}),
		],
	}
