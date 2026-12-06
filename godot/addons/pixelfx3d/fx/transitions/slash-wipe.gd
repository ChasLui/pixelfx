extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/slash-wipe",
	"category": "transitions",
	"theme": "Maliketh Destined Death Cross-Slash Split",
	"duration": 1.7,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.88,
	"shake": 0.58,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["destined_death"],
		"layers": [
			# Phase 1: First crimson-obsidian Destined Death diagonal blade sweep
			S.ribbon({
				"t0": 0.04, "t1": 0.54, "count": 1, "seed_off": 11,
				"pos0": [-2.3, 2.25, 0.0], "pos1": [2.3, 0.68, 0.0],
				"scale0": [2.9, 1.25, 2.9], "scale1": [3.7, 1.38, 3.7],
				"rot0": [0.3, -1.2, -0.46], "rot1": [0.3, 1.45, -0.46],
				"c0": 3, "c1": 2, "hdr": 6.2, "stretch": 0.70, "turbulence": 0.25,
				"dark_core": 1.0, "alpha_in": 0.05, "alpha_out": 0.36,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Molten crimson-gold blade sparks shearing off the first cut
			S.burst({
				"t0": 0.08, "t1": 0.60, "count": 32, "seed_off": 29,
				"pos0": [-1.9, 2.05, 0.0], "pos1": [1.9, 0.82, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"color": "#FFD8A8", "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.55, "speed": 6.8,
				"gravity": -5.0, "drag": 1.2, "stretch": 3.6,
				"life_min": 0.32, "life_max": 0.85,
			}),
			# Phase 2 Hero X-Cut: Counter-diagonal Destined Death severing slash
			S.ribbon({
				"t0": 0.44, "t1": 0.88, "count": 1, "seed_off": 47,
				"pos0": [2.3, 2.20, 0.0], "pos1": [-2.3, 0.72, 0.0],
				"scale0": [3.1, 1.18, 3.1], "scale1": [4.0, 1.30, 4.0],
				"rot0": [-0.25, 1.45, 0.48], "rot1": [-0.25, -1.55, 0.48],
				"c0": 3, "c1": 2, "hdr": 6.6, "stretch": 0.74, "dark_core": 1.0,
				"alpha_in": 0.04, "alpha_out": 0.38, "ease": S.EASE_OUT_CUBIC,
			}),
			# Parting dark-crimson curtain halves ripping open along the X-scar
			S.ribbon({
				"t0": 0.50, "t1": 1.0, "count": 2, "seed_off": 67,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.7, 1.6, 2.7], "scale1": [4.2, 1.85, 4.2],
				"rot0": [0.0, -0.42, 0.46], "rot1": [0.0, 0.92, -0.46],
				"c0": 2, "c1": 1, "hdr": 4.8, "spread": 0.65, "dark_core": 1.0,
				"alpha_in": 0.05, "alpha_out": 0.52, "ease": S.EASE_OUT_QUAD,
			}),
			# Blinding cross-slash focal anamorphic flare at hit_time
			S.burst({
				"t0": 0.44, "t1": 0.76, "count": 4, "seed_off": 83,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [3.2, 0.56, 1.0], "scale1": [4.4, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 7.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.10, "speed": 0.18,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Jagged crimson Destined Death rune-lightning crackling along the scar
			S.bolts({
				"t0": 0.46, "t1": 0.84, "count": 10, "seed_off": 101,
				"pos0": [-2.2, 2.05, 0.0], "pos1": [2.2, 0.85, 0.0],
				"scale0": [0.075, 1.0, 0.075], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 6.2, "spread": 0.52, "speed": 26.0,
				"turbulence": 0.75, "alpha_in": 0.05, "alpha_out": 0.54,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Explosive crimson-white spark eruption at cross-cut intersection
			S.burst({
				"t0": 0.46, "t1": 0.96, "count": 28, "seed_off": 131,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.55, "speed": 7.4,
				"gravity": -3.2, "drag": 1.6, "stretch": 3.4,
				"life_min": 0.32, "life_max": 0.86,
			}),
			# Billowing blackened Destined Death ash smoke curling off the rift
			S.burst({
				"t0": 0.48, "t1": 1.0, "count": 20, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [1.38, 1.38, 1.38],
				"color": "#14040A", "alpha_in": 0.08, "alpha_out": 0.58,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.95, "speed": 3.0, "gravity": 0.8, "drag": 1.8,
				"stretch": 1.0, "life_min": 0.5, "life_max": 1.0,
			}),
			# Fierce Destined Death crimson flash light
			S.light({
				"t0": 0.04, "t1": 0.94, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 6.8, "light_range": 12.0,
				"turbulence": 0.32, "ease": S.EASE_PULSE,
			}),
		],
	}
