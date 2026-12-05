extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/dissolve-burn",
	"category": "spawn",
	"theme": "felled_ember_ash",
	"duration": 3.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.32,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Phase 1: Scorched glowing fissure ring igniting beneath the feet
			S.decal({
				"t0": 0.0, "t1": 0.92, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.9, 1.0, 0.9], "scale1": [2.8, 1.0, 2.8],
				"c0": 2, "c1": 1, "hdr": 3.2, "style": S.DECAL_CRACKS,
				"alpha_in": 0.1, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
			# White-hot ember burn seam climbing steadily from boots to crown
			S.ribbon({
				"t0": 0.04, "t1": 0.72, "count": 2, "seed_off": 29,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 1.92, 0.0],
				"scale0": [0.85, 0.18, 0.85], "scale1": [0.62, 0.16, 0.62],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.8, "stretch": 0.55, "turbulence": 0.55,
				"alpha_in": 0.1, "alpha_out": 0.4, "ease": S.EASE_LINEAR,
			}),
			# Scorching smoldering body shell eroding into ember veins
			S.shell({
				"t0": 0.05, "t1": 0.68, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.02, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.64, 1.15, 0.64], "scale1": [0.52, 1.25, 0.52],
				"c0": 2, "c1": 1, "hdr": 4.2, "turbulence": 0.85,
				"alpha_in": 0.15, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
			# Licking flame tongues consuming the body as the seam climbs
			S.beam({
				"t0": 0.08, "t1": 0.76, "count": 1, "seed_off": 71,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 2.35, 0.0],
				"scale0": [0.68, 1.0, 0.68], "scale1": [0.22, 1.0, 0.22],
				"c0": 2, "c1": 1, "hdr": 4.4, "style": S.BEAM_FLAME,
				"speed": 6.5, "swirl": 2.4, "turbulence": 0.5,
				"alpha_in": 0.14, "alpha_out": 0.55, "ease": S.EASE_OUT_QUAD,
			}),
			# Phase 2: Dense Soulsborne rising charred ash flakes swirling upward
			S.stream({
				"t0": 0.12, "t1": 0.98, "count": 50, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.05, 0.05, 0.05],
				"color": "#2C262B", "c1": 0, "hdr": 0.35,
				"style": S.PARTICLE_ASH, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.68, "speed": 1.6, "gravity": 1.85, "drag": 0.9,
				"swirl": 2.2, "turbulence": 0.65, "life_min": 0.45, "life_max": 0.95,
			}),
			# Incandescent rising cinder embers spiraling up in the updraft
			S.stream({
				"t0": 0.10, "t1": 0.95, "count": 36, "seed_off": 131,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.5, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_HELIX, "spread": 0.62, "speed": 2.4,
				"gravity": 2.4, "drag": 0.7, "swirl": 2.8, "stretch": 2.6,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# Dark smoldering coal smoke rising off the consumed ashes
			S.stream({
				"t0": 0.18, "t1": 1.0, "count": 22, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [1.15, 1.15, 1.15],
				"color": "#261E22", "c1": 0, "hdr": 0.3,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.55, "speed": 1.1, "gravity": 1.2, "drag": 1.5,
				"swirl": 1.1, "turbulence": 0.5, "life_min": 0.5, "life_max": 0.95,
			}),
			# Dying furnace-coal dynamic illumination
			S.light({
				"t0": 0.02, "t1": 0.88, "seed_off": 197,
				"pos0": [0.0, 0.4, 0.0], "pos1": [0.0, 1.85, 0.0],
				"c0": 2, "c1": 1, "hdr": 5.2, "light_range": 8.2,
				"alpha_in": 0.1, "alpha_out": 0.6, "ease": S.EASE_PULSE,
			}),
		],
	}
