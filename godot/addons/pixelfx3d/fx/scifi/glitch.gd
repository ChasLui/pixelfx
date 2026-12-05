extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/glitch",
	"category": "scifi",
	"theme": "astral_signal_tear",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.05,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#141022", "#FF2E63", "#2EF2FF", "#FFFFFF"],
		"layers": [
			# Cyan RGB-split ghost body shell jittering to the left
			S.shell({
				"t0": 0.08, "t1": 0.46, "count": 1, "seed_off": 11,
				"pos0": [-0.28, 1.0, 0.05], "pos1": [-0.08, 1.02, -0.05],
				"scale0": [0.58, 1.15, 0.58], "scale1": [0.68, 1.05, 0.68],
				"color": "#2EF2FF", "c1": 3, "hdr": 4.4, "turbulence": 0.9,
				"alpha_in": 0.06, "alpha_out": 0.25, "ease": S.EASE_PULSE,
			}),
			# Crimson-magenta RGB-split ghost body shell tearing to the right
			S.shell({
				"t0": 0.52, "t1": 0.88, "count": 1, "seed_off": 29,
				"pos0": [0.28, 0.98, -0.06], "pos1": [0.1, 1.05, 0.06],
				"scale0": [0.62, 1.12, 0.62], "scale1": [0.72, 1.02, 0.72],
				"color": "#FF2E63", "c1": 3, "hdr": 4.4, "turbulence": 0.92,
				"alpha_in": 0.06, "alpha_out": 0.25, "ease": S.EASE_PULSE,
			}),
			# Horizontal torn signal-slice ribbons whipping around torso
			S.ribbon({
				"t0": 0.05, "t1": 0.95, "count": 3, "seed_off": 47,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [1.05, 0.14, 1.05], "scale1": [1.35, 0.09, 1.35],
				"rot0": [0.0, 0.0, 0.05], "rot1": [0.0, 8.5, -0.05],
				"c0": 2, "c1": 1, "hdr": 5.2, "stretch": 0.45, "turbulence": 0.85,
				"alpha_in": 0.05, "alpha_out": 0.15, "ease": S.EASE_PULSE,
			}),
			# Corrupted obsidian data-block shards snapping outward around body
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 12, "seed_off": 71,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.18, 0.09, 0.18], "scale1": [0.06, 0.04, 0.06],
				"c0": 1, "c1": 2, "hdr": 4.0, "style": S.SOLID_SHARD,
				"dark_core": 1.0, "emit_mode": S.EMIT_CYLINDER, "spread": 0.75,
				"speed": 2.4, "gravity": 0.0, "drag": 2.2, "turbulence": 0.9,
				"life_min": 0.15, "life_max": 0.45,
			}),
			# Erratic vertical static arcs snapping down the corrupted silhouette
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 97,
				"pos0": [0.0, 1.95, 0.0], "pos1": [0.0, 0.1, 0.0],
				"scale0": [0.06, 1.0, 0.06], "scale1": [0.02, 1.0, 0.02],
				"c0": 3, "c1": 2, "hdr": 5.4, "spread": 0.55, "speed": 24.0,
				"turbulence": 0.95, "alpha_in": 0.04, "alpha_out": 0.04,
				"ease": S.EASE_PULSE,
			}),
			# Dead-pixel digital rune specks scattering horizontally
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 131,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 1, "hdr": 4.8, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.8, "speed": 2.8,
				"gravity": 0.0, "drag": 2.5, "turbulence": 0.85,
				"life_min": 0.15, "life_max": 0.45,
			}),
			# Strobing glitch interference light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 163,
				"pos0": [0.0, 1.1, 0.0], "pos1": [0.0, 1.1, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.8, "light_range": 5.8,
				"turbulence": 0.85, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
