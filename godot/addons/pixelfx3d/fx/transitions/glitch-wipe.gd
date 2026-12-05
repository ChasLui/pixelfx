extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/glitch-wipe",
	"category": "transitions",
	"theme": "Fractured Astral Glitch-Rift Tear",
	"duration": 1.8,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.88,
	"shake": 0.36,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0A0614", "#8A1C7C", "#42E8FF", "#FFF5FF"],
		"layers": [
			# Phase 1: Shearing horizontal astral-magenta tear ribbons sweeping left-to-right
			S.ribbon({
				"t0": 0.0, "t1": 0.62, "count": 3, "seed_off": 11,
				"pos0": [-2.6, 1.45, 0.0], "pos1": [2.6, 1.45, 0.0],
				"scale0": [2.4, 0.48, 2.4], "scale1": [3.8, 0.24, 3.8],
				"rot0": [0.0, -0.4, 0.08], "rot1": [0.0, 0.9, -0.08],
				"c0": 1, "c1": 2, "hdr": 5.6, "spread": 1.15, "stretch": 0.68,
				"turbulence": 0.88, "dark_core": 0.95,
				"alpha_in": 0.05, "alpha_out": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			# Screen-spanning jagged astral-rift lightning snapping across the cut
			S.bolts({
				"t0": 0.14, "t1": 0.82, "count": 12, "seed_off": 29,
				"pos0": [-3.2, 1.65, 0.0], "pos1": [3.2, 1.25, 0.0],
				"scale0": [0.085, 1.0, 0.085], "scale1": [0.025, 1.0, 0.025],
				"c0": 3, "c1": 2, "hdr": 6.2, "spread": 0.85, "speed": 28.0,
				"turbulence": 0.92, "alpha_in": 0.06, "alpha_out": 0.45,
				"ease": S.EASE_PULSE,
			}),
			# Mid-wipe turbulent hex-fragmented distortion dome
			S.shell({
				"t0": 0.32, "t1": 0.72, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [1.4, 1.2, 1.4], "scale1": [3.8, 2.8, 3.8],
				"c0": 2, "c1": 1, "hdr": 4.6, "style": 1, "turbulence": 0.95,
				"dark_core": 0.85, "alpha_in": 0.05, "alpha_out": 0.56,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Hero mid-wipe anamorphic cyan-white signal tear flare
			S.burst({
				"t0": 0.36, "t1": 0.66, "count": 4, "seed_off": 61,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.6, 0.36, 1.0], "scale1": [4.4, 0.10, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.14, "speed": 0.2,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.56,
				"life_min": 0.6, "life_max": 1.0,
			}),
			# Shattered astral data-shards flying sideways across the tear
			S.solid({
				"t0": 0.24, "t1": 0.94, "count": 16, "seed_off": 79,
				"pos0": [-1.8, 1.45, 0.0], "pos1": [1.8, 1.45, 0.0],
				"scale0": [0.26, 0.10, 0.14], "scale1": [0.08, 0.04, 0.06],
				"c0": 2, "c1": 1, "hdr": 4.4, "style": S.SOLID_SHARD,
				"dark_core": 0.85, "emit_mode": S.EMIT_LINE, "spread": 1.1,
				"speed": 6.4, "drag": 1.2, "turbulence": 0.85,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Phase 2: Counter-shearing cyan glitch ribbons snapping scene back together
			S.ribbon({
				"t0": 0.44, "t1": 1.0, "count": 3, "seed_off": 103,
				"pos0": [2.4, 1.45, 0.0], "pos1": [-2.4, 1.45, 0.0],
				"scale0": [3.5, 0.36, 3.5], "scale1": [2.2, 0.14, 2.2],
				"rot0": [0.0, 0.6, -0.06], "rot1": [0.0, -0.8, 0.06],
				"c0": 2, "c1": 3, "hdr": 5.4, "spread": 1.05, "stretch": 0.65,
				"turbulence": 0.82, "dark_core": 0.9,
				"alpha_in": 0.06, "alpha_out": 0.48, "ease": S.EASE_OUT_CUBIC,
			}),
			# Corrupted astral runes & high-speed static streaks bursting across viewport
			S.burst({
				"t0": 0.36, "t1": 0.92, "count": 32, "seed_off": 131,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.4, "speed": 6.8,
				"drag": 1.6, "turbulence": 0.85, "stretch": 3.4,
				"life_min": 0.32, "life_max": 0.85,
			}),
			S.stream({
				"t0": 0.12, "t1": 0.96, "count": 20, "seed_off": 163,
				"pos0": [-2.0, 0.75, 0.0], "pos1": [2.0, 2.15, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 1, "hdr": 4.8, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_LINE, "spread": 1.1, "speed": 2.4,
				"turbulence": 0.9, "stretch": 1.0,
				"life_min": 0.3, "life_max": 0.75,
			}),
			# Flickering cyan-violet rift light
			S.light({
				"t0": 0.0, "t1": 0.96, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 1, "hdr": 6.0, "light_range": 11.0,
				"turbulence": 0.75, "ease": S.EASE_PULSE,
			}),
		],
	}
