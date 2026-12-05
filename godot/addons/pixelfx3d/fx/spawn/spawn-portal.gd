extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/spawn-portal",
	"category": "spawn",
	"theme": "abyssal_void_rift",
	"duration": 3.6,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.32,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["void_gravity"],
		"layers": [
			# Phase 1: Dark abyssal rift tears open across the stone floor
			S.decal({
				"t0": 0.0, "t1": 0.94, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.35, 1.0, 0.35], "scale1": [3.8, 1.0, 3.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 4.8, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.8, "style": S.DECAL_ABYSS,
				"alpha_in": 0.14, "alpha_out": 0.25, "ease": S.EASE_PULSE,
			}),
			# Obsidian-rimmed swirling portal vortex ribbon hovering just above rift
			S.ribbon({
				"t0": 0.08, "t1": 0.90, "count": 2, "seed_off": 29,
				"pos0": [0.0, 0.14, 0.0], "pos1": [0.0, 0.28, 0.0],
				"scale0": [0.55, 0.22, 0.55], "scale1": [1.85, 0.28, 1.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 10.5, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.8, "stretch": 0.65,
				"dark_core": 1.0, "turbulence": 0.42,
				"alpha_in": 0.14, "alpha_out": 0.25, "ease": S.EASE_PULSE,
			}),
			# Phase 2: Swirling abyssal gravity funnel rising from the portal mouth
			S.beam({
				"t0": 0.16, "t1": 0.86, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 3.2, 0.0],
				"scale0": [1.15, 1.0, 1.15], "scale1": [0.42, 1.0, 0.42],
				"c0": 1, "c1": 2, "hdr": 3.4, "style": S.BEAM_TORNADO,
				"speed": 5.2, "swirl": 4.2, "turbulence": 0.38,
				"alpha_in": 0.16, "alpha_out": 0.32, "ease": S.EASE_PULSE,
			}),
			# Belching dark-violet rift smoke rolling up and outward
			S.stream({
				"t0": 0.14, "t1": 0.92, "count": 30, "seed_off": 71,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.12, 0.0], "pos1": [0.0, 1.8, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [1.35, 1.35, 1.35],
				"color": "#261442", "c1": 0, "hdr": 0.45,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.72, "speed": 2.4, "gravity": 0.95, "drag": 1.8,
				"swirl": 2.2, "turbulence": 0.55, "life_min": 0.45, "life_max": 0.95,
			}),
			# Fountain of luminous arcane wisps shooting up out of the open rift
			S.stream({
				"t0": 0.18, "t1": 0.88, "count": 40, "seed_off": 97,
				"pos0": [0.0, 0.1, 0.0], "pos1": [0.0, 3.5, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_HELIX, "spread": 0.85, "speed": 3.6,
				"gravity": 2.2, "drag": 0.6, "swirl": 4.0,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# Crackling violet gravity arcs licking out of the rift edge
			S.bolts({
				"t0": 0.22, "t1": 0.82, "count": 9, "seed_off": 131,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 2.4, 0.0],
				"scale0": [0.07, 1.0, 0.07], "scale1": [0.025, 1.0, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.75, "speed": 18.0,
				"turbulence": 0.78, "alpha_in": 0.12, "alpha_out": 0.3,
				"ease": S.EASE_PULSE,
			}),
			# Phase 3: Rift twists shut with a sharp luminous snap pop
			S.shell({
				"t0": 0.84, "t1": 1.0, "count": 1, "seed_off": 163,
				"pos0": [0.0, 0.35, 0.0], "pos1": [0.0, 0.45, 0.0],
				"scale0": [0.25, 0.25, 0.25], "scale1": [1.65, 1.15, 1.65],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.45,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Deep violet void portal dynamic light
			S.light({
				"t0": 0.06, "t1": 0.96, "seed_off": 197,
				"pos0": [0.0, 0.85, 0.0], "pos1": [0.0, 0.85, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "light_range": 9.5,
				"alpha_in": 0.12, "alpha_out": 0.35, "ease": S.EASE_PULSE,
			}),
		],
	}
