extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/iris",
	"category": "transitions",
	"theme": "Golden-Obsidian Spotlight Iris",
	"duration": 2.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.12,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Phase 1: Outer obsidian-gold aperture closing swiftly toward focus point
			S.shell({
				"t0": 0.0, "t1": 0.56, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [4.0, 3.0, 2.6], "scale1": [0.42, 0.42, 0.42],
				"c0": 1, "c1": 2, "hdr": 3.8, "turbulence": 0.24, "dark_core": 1.0,
				"alpha_in": 0.08, "alpha_out": 0.25, "ease": S.EASE_IN_QUAD,
			}),
			# Calligraphic golden iris shutter ring constricting into spotlight pinhole
			S.ribbon({
				"t0": 0.0, "t1": 0.58, "count": 2, "seed_off": 29,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.8, 0.65, 3.8], "scale1": [0.38, 0.22, 0.38],
				"rot0": [1.5708, 0.0, 0.0], "rot1": [1.5708, 3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "spread": 0.25, "stretch": 0.62,
				"dark_core": 0.95, "alpha_in": 0.06, "alpha_out": 0.28,
				"ease": S.EASE_IN_QUAD,
			}),
			# Hero mid-wipe pinhole closure flare star
			S.burst({
				"t0": 0.40, "t1": 0.68, "count": 4, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.6, 0.52, 1.0], "scale1": [3.5, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.14,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Phase 2: Re-opening golden iris shell & sweeping aperture ribbon
			S.shell({
				"t0": 0.48, "t1": 1.0, "count": 1, "seed_off": 67,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [4.1, 3.1, 2.8],
				"c0": 3, "c1": 2, "hdr": 4.8, "turbulence": 0.26, "dark_core": 0.9,
				"alpha_in": 0.06, "alpha_out": 0.54, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.48, "t1": 1.0, "count": 2, "seed_off": 83,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.38, 0.24, 0.38], "scale1": [4.0, 0.55, 4.0],
				"rot0": [1.5708, 0.0, 0.0], "rot1": [1.5708, -3.1416, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "spread": 0.28, "stretch": 0.64,
				"dark_core": 0.9, "alpha_in": 0.06, "alpha_out": 0.48,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Radial burst of crisp golden iris-edge sparks at pinch snap
			S.burst({
				"t0": 0.44, "t1": 0.92, "count": 32, "seed_off": 109,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_RING, "spread": 0.65, "speed": 6.2,
				"drag": 1.6, "stretch": 3.0, "life_min": 0.35, "life_max": 0.88,
			}),
			# Orbiting golden Erdtree runes tracing the aperture lip
			S.stream({
				"t0": 0.08, "t1": 0.96, "count": 22, "seed_off": 139,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.65, "speed": 1.8,
				"swirl": 2.4, "turbulence": 0.2, "stretch": 1.0,
				"life_min": 0.4, "life_max": 0.88,
			}),
			# Subtle dark vignette smoke rim framing the closing spotlight
			S.burst({
				"t0": 0.38, "t1": 0.96, "count": 18, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.46, 0.46, 0.46], "scale1": [1.52, 1.52, 1.52],
				"color": "#1A120A", "alpha_in": 0.10, "alpha_out": 0.58,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_RING,
				"spread": 1.35, "speed": 2.4, "drag": 1.8, "stretch": 1.0,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Warm golden spotlight dynamic light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.6, "light_range": 10.8,
				"ease": S.EASE_PULSE,
			}),
		],
	}
