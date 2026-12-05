extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/crt-off",
	"category": "transitions",
	"theme": "Arcane Glintstone Void Collapse",
	"duration": 2.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.68,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["glintstone"],
		"layers": [
			# Phase 1: Vertical screen-veil collapsing rapidly into the horizon line
			S.shell({
				"t0": 0.0, "t1": 0.38, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.4, 2.3, 1.8], "scale1": [3.5, 0.08, 0.25],
				"c0": 2, "c1": 3, "hdr": 4.4, "style": 1, "turbulence": 0.35,
				"dark_core": 0.85, "alpha_in": 0.05, "alpha_out": 0.15,
				"ease": S.EASE_IN_QUAD,
			}),
			# Imploding scanline sparks pulled violently into the collapse center
			S.burst({
				"t0": 0.02, "t1": 0.38, "count": 28, "seed_off": 23,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 3, "hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_IMPLODE, "spread": 3.1, "speed": 6.4,
				"swirl": 1.2, "stretch": 3.2, "life_min": 0.55, "life_max": 0.95,
			}),
			# Razor-bright horizontal scan-collapse beam flashing across mid-screen
			S.beam({
				"t0": 0.24, "t1": 0.62, "count": 1, "seed_off": 37,
				"pos0": [-3.6, 1.45, 0.0], "pos1": [3.6, 1.45, 0.0],
				"scale0": [0.14, 1.0, 0.14], "scale1": [0.015, 1.0, 0.015],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.BEAM_LASER,
				"speed": 14.0, "turbulence": 0.08,
				"alpha_in": 0.05, "alpha_out": 0.45, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 2 Hero Pinch: Blinding anamorphic horizontal-to-star collapse glare
			S.burst({
				"t0": 0.28, "t1": 0.64, "count": 4, "seed_off": 53,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.8, 0.34, 1.0], "scale1": [0.24, 0.24, 1.0],
				"c0": 3, "c1": 2, "hdr": 7.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.06, "speed": 0.1,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Snapping horizontal static discharge lightning across the dying scanline
			S.bolts({
				"t0": 0.26, "t1": 0.58, "count": 10, "seed_off": 67,
				"pos0": [-2.8, 1.45, 0.0], "pos1": [2.8, 1.45, 0.0],
				"scale0": [0.065, 1.0, 0.065], "scale1": [0.015, 1.0, 0.015],
				"c0": 3, "c1": 2, "hdr": 6.0, "spread": 0.32, "speed": 26.0,
				"turbulence": 0.72, "alpha_in": 0.05, "alpha_out": 0.55,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Center phosphor-dot afterglow slowly shrinking to void silence
			S.shell({
				"t0": 0.34, "t1": 0.96, "count": 1, "seed_off": 83,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.58, 0.58, 0.58], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 6.4, "turbulence": 0.2,
				"alpha_in": 0.04, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Radial static spark burst snapping off the central dot
			S.burst({
				"t0": 0.32, "t1": 0.84, "count": 26, "seed_off": 101,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.35, "speed": 5.4,
				"drag": 2.2, "stretch": 3.0, "life_min": 0.32, "life_max": 0.85,
			}),
			# Subtle void-blue dark smoke curtain settling after tube shutoff
			S.burst({
				"t0": 0.34, "t1": 1.0, "count": 18, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [1.65, 1.65, 1.65],
				"color": "#0A1428", "alpha_in": 0.08, "alpha_out": 0.60,
				"hdr": 0.40, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.85, "speed": 2.4, "drag": 2.0, "stretch": 1.0,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Sharp cold collapse light flash
			S.light({
				"t0": 0.04, "t1": 0.90, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "light_range": 10.8,
				"alpha_in": 0.12, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
