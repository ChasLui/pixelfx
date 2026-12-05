extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/glitch",
	"category": "scifi",
	"theme": "Carian Astral Signal Tear",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#141022", "#FF2E63", "#2EF2FF", "#FFFFFF"],
		"layers": [
			# Flickering astral hex grid beneath the fractured silhouette
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [2.5, 1.0, 2.5], "scale1": [2.8, 1.0, 2.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.7854, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.4, "style": S.DECAL_HEX,
				"alpha_in": 0.03, "alpha_out": 0.03, "ease": S.EASE_PULSE,
			}),
			# Phase-shifted cyan glintstone ghost shell tearing left
			S.shell({
				"t0": 0.06, "t1": 0.48, "count": 1, "seed_off": 23,
				"pos0": [-0.30, 1.02, 0.06], "pos1": [-0.08, 1.05, -0.04],
				"scale0": [0.60, 1.18, 0.60], "scale1": [0.72, 1.08, 0.72],
				"color": "#2EF2FF", "c1": 3, "hdr": 4.2, "style": 1,
				"turbulence": 0.92, "alpha_in": 0.06, "alpha_out": 0.45,
				"ease": S.EASE_POP,
			}),
			# Counter-phase crimson destined-rift ghost shell tearing right
			S.shell({
				"t0": 0.50, "t1": 0.90, "count": 1, "seed_off": 37,
				"pos0": [0.30, 0.98, -0.06], "pos1": [0.10, 1.06, 0.06],
				"scale0": [0.64, 1.16, 0.64], "scale1": [0.74, 1.04, 0.74],
				"color": "#FF2E63", "c1": 3, "hdr": 4.4, "style": 1,
				"turbulence": 0.95, "alpha_in": 0.06, "alpha_out": 0.45,
				"ease": S.EASE_POP,
			}),
			# Horizontal scan-tear ribbons with dark ink-split cores
			S.ribbon({
				"t0": 0.04, "t1": 0.96, "count": 3, "seed_off": 53,
				"pos0": [0.0, 0.42, 0.0], "pos1": [0.0, 1.72, 0.0],
				"scale0": [1.12, 0.14, 1.12], "scale1": [1.45, 0.09, 1.45],
				"rot0": [0.0, 0.0, 0.06], "rot1": [0.0, 3.1416, -0.06],
				"c0": 2, "c1": 1, "hdr": 5.4, "spread": 0.65, "stretch": 0.55,
				"turbulence": 0.85, "dark_core": 0.8,
				"alpha_in": 0.04, "alpha_out": 0.04, "ease": S.EASE_PULSE,
			}),
			# Anamorphic horizontal signal-tear glare flash
			S.burst({
				"t0": 0.44, "t1": 0.68, "count": 4, "seed_off": 67,
				"pos0": [0.0, 1.12, 0.0], "pos1": [0.0, 1.12, 0.0],
				"scale0": [2.4, 0.30, 1.0], "scale1": [3.1, 0.08, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.14, "speed": 0.25,
				"stretch": 1.0, "alpha_in": 0.05, "alpha_out": 0.55,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Shattered crystalline data splinters hovering in jitter orbit
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 83,
				"pos0": [0.0, 1.02, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.18, 0.10, 0.16], "scale1": [0.07, 0.04, 0.07],
				"c0": 1, "c1": 2, "hdr": 4.2, "style": S.SOLID_SHARD,
				"dark_core": 0.7, "emit_mode": S.EMIT_ORBIT, "spread": 1.15,
				"speed": 2.4, "swirl": 3.4, "turbulence": 0.9,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# High-frequency signal arc bolts snapping through the tear
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 9, "seed_off": 101,
				"pos0": [0.0, 2.05, 0.0], "pos1": [0.0, 0.12, 0.0],
				"scale0": [0.065, 1.0, 0.065], "scale1": [0.022, 1.0, 0.022],
				"c0": 3, "c1": 2, "hdr": 5.8, "spread": 0.58, "speed": 26.0,
				"turbulence": 0.88, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_PULSE,
			}),
			# Corrupted rune glyphs shearing sideways across the distortion field
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 131,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 2, "c1": 1, "hdr": 4.8, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.95, "speed": 1.8,
				"swirl": 2.2, "turbulence": 0.95, "stretch": 1.0,
				"life_min": 0.25, "life_max": 0.65,
			}),
			# Sharp chromatic spark streaks snapping off the tear edges
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 157,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 1, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.85, "speed": 4.6,
				"drag": 2.2, "turbulence": 0.85, "stretch": 3.0,
				"life_min": 0.22, "life_max": 0.55,
			}),
			# Unstable cyan-magenta glitch light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 191,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.6, "light_range": 7.6,
				"turbulence": 0.68, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
