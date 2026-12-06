extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/pixel-dissolve",
	"category": "transitions",
	"theme": "Blackflame Dissolving Ember-Ash Veil",
	"duration": 2.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.10,
	"shake": 0.22,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["blackflame"],
		"layers": [
			# Phase 1: Hex-dithered dark veil fracturing into dissolving tiles
			S.shell({
				"t0": 0.0, "t1": 0.72, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.2, 1.7, 1.8], "scale1": [4.0, 2.9, 2.8],
				"c0": 2, "c1": 3, "hdr": 4.4, "style": 1, "turbulence": 0.78,
				"dark_core": 1.0, "alpha_in": 0.08, "alpha_out": 0.45,
				"ease": S.EASE_PULSE,
			}),
			# Hero mid-wipe pale-ivory dissolve flash
			S.burst({
				"t0": 0.38, "t1": 0.68, "count": 4, "seed_off": 23,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.6, 0.54, 1.0], "scale1": [3.6, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.12, "speed": 0.18,
				"stretch": 1.0, "alpha_in": 0.06, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Detaching 3D obsidian-white pixel shard tiles drifting apart across screen
			S.solid({
				"t0": 0.08, "t1": 0.96, "count": 22, "seed_off": 43,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.22, 0.22, 0.10], "scale1": [0.04, 0.04, 0.03],
				"c0": 2, "c1": 3, "hdr": 3.8, "style": S.SOLID_SHARD,
				"dark_core": 0.95, "emit_mode": S.EMIT_SPHERE, "spread": 2.15,
				"speed": 2.6, "gravity": 1.1, "drag": 1.1, "swirl": 1.2,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Swirling cascade of crisp charcoal & ivory dissolve ash squares
			S.stream({
				"t0": 0.04, "t1": 0.98, "count": 36, "seed_off": 71,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [0.24, 0.24, 0.24], "scale1": [0.06, 0.06, 0.06],
				"c0": 2, "c1": 1, "hdr": 2.4, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_SPHERE, "spread": 2.25, "speed": 2.8,
				"gravity": 1.35, "drag": 1.0, "swirl": 1.8, "turbulence": 0.65,
				"stretch": 1.0, "life_min": 0.4, "life_max": 0.9,
			}),
			# Billowing dark ash-curtain smoke carrying the dissolved fragments
			S.stream({
				"t0": 0.14, "t1": 1.0, "count": 26, "seed_off": 103,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [1.38, 1.38, 1.38],
				"color": "#141118", "alpha_in": 0.12, "alpha_out": 0.58,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 1.85, "speed": 2.0, "gravity": 1.05, "drag": 1.4,
				"swirl": 1.2, "turbulence": 0.52, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Bright silver-white ember sparks trailing the pixel evaporation
			S.burst({
				"t0": 0.36, "t1": 0.94, "count": 28, "seed_off": 137,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.65, "speed": 5.2,
				"gravity": 1.2, "drag": 1.5, "stretch": 2.8,
				"life_min": 0.35, "life_max": 0.88,
			}),
			# Stark pale-ash wipe light
			S.light({
				"t0": 0.04, "t1": 0.96, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.0, "light_range": 10.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
