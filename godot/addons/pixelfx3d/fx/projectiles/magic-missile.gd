extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/magic-missile",
	"category": "projectiles",
	"theme": "carian_glintstone",
	"duration": 1.9,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.15,
	"shake": 0.25,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["carian"],
		"layers": [
			# Ground Carian Glintstone casting seal under caster's boots
			S.decal({
				"t0": 0.0, "t1": 0.52, "count": 1, "seed_off": 5,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [1.85, 1.0, 1.85],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.2, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.8, "style": S.DECAL_RUNE,
				"alpha_in": 0.12, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 1: Starlight motes implode into caster's hand to form Carian glintstone
			S.burst({
				"t0": 0.0, "t1": 0.26, "count": 26, "seed_off": 11,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.8, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_IMPLODE, "spread": 1.05, "speed": 3.4,
				"swirl": 3.2, "life_min": 0.55, "life_max": 0.95,
			}),
			# Carian casting sigil ring spinning perpendicular to launch vector
			S.ribbon({
				"t0": 0.02, "t1": 0.34, "count": 2, "seed_off": 29,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.15, 1.25, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.85, 0.25, 0.85],
				"rot0": [0.0, 0.0, 1.5708], "rot1": [3.1416, 0.0, 1.5708],
				"c0": 2, "c1": 3, "hdr": 4.4, "stretch": 0.5, "turbulence": 0.15,
				"alpha_in": 0.12, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Phase 2: Faceted Carian glintstone crystal shard flying along +X
			S.solid({
				"t0": 0.18, "t1": 0.62, "count": 1, "seed_off": 47,
				"pos0": [0.05, 1.25, 0.0], "pos1": [4.2, 1.15, 0.0],
				"scale0": [0.18, 0.52, 0.18], "scale1": [0.22, 0.58, 0.22],
				"rot0": [0.0, 0.0, -1.5708], "rot1": [4.5, 0.0, -1.5708],
				"c0": 2, "c1": 3, "hdr": 4.6, "style": S.SOLID_CRYSTAL,
				"alpha_in": 0.06, "alpha_out": 0.12, "ease": S.EASE_IN_OUT,
			}),
			# Twisting azure starlight ribbon beam trailing behind shard
			S.beam({
				"t0": 0.20, "t1": 0.72, "count": 1, "seed_off": 71,
				"pos0": [0.05, 1.25, 0.0], "pos1": [4.2, 1.15, 0.0],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.04, 1.0, 0.04],
				"c0": 2, "c1": 1, "hdr": 4.0, "style": S.BEAM_TORNADO,
				"speed": 6.5, "swirl": 5.0, "turbulence": 0.22,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_QUAD,
			}),
			# Helical glintstone stardust left weaving along flight trajectory
			S.stream({
				"t0": 0.19, "t1": 0.85, "count": 32, "seed_off": 97,
				"pos0": [0.15, 1.25, 0.0], "pos1": [4.1, 1.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.34, "speed": 1.6,
				"swirl": 4.2, "turbulence": 0.3, "life_min": 0.35, "life_max": 0.85,
			}),
			# Phase 3: Impact star-of-light burst at target [4.2, 1.15, 0]
			S.shell({
				"t0": 0.59, "t1": 0.92, "count": 1, "seed_off": 131,
				"pos0": [4.2, 1.15, 0.0], "pos1": [4.2, 1.15, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.55, 1.55, 1.55],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.45,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"t0": 0.58, "t1": 0.88, "count": 4, "seed_off": 149,
				"pos0": [4.2, 1.15, 0.0], "pos1": [4.2, 1.15, 0.0],
				"scale0": [2.2, 0.68, 1.0], "scale1": [3.0, 0.18, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.12,
				"alpha_in": 0.04, "alpha_out": 0.6, "life_min": 0.6, "life_max": 1.0,
			}),
			S.burst({
				"t0": 0.60, "t1": 0.98, "count": 28, "seed_off": 163,
				"pos0": [4.2, 1.15, 0.0], "pos1": [4.2, 1.15, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.4, "speed": 5.4,
				"gravity": -1.5, "drag": 2.4, "life_min": 0.35, "life_max": 0.9,
			}),
			# Traveling arcane light moving from hand to impact
			S.light({
				"t0": 0.05, "t1": 0.92, "seed_off": 197,
				"pos0": [0.1, 1.25, 0.0], "pos1": [4.2, 1.15, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "light_range": 8.0,
				"alpha_in": 0.1, "alpha_out": 0.55, "ease": S.EASE_PULSE,
			}),
		],
	}
