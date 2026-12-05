extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/respawn-beam",
	"category": "spawn",
	"theme": "site_of_grace_respawn",
	"duration": 2.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.12,
	"shake": 0.25,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Phase 1: Slender Site of Grace guide needle drops from the sky
			S.beam({
				"t0": 0.0, "t1": 0.2, "count": 1, "seed_off": 11,
				"pos0": [0.0, 7.2, 0.0], "pos1": [0.0, 0.02, 0.0],
				"scale0": [0.06, 1.0, 0.06], "scale1": [0.14, 1.0, 0.14],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.BEAM_LASER,
				"speed": 12.0, "swirl": 0.8, "turbulence": 0.05,
				"alpha_in": 0.08, "alpha_out": 0.35, "ease": S.EASE_IN_QUAD,
			}),
			# Phase 2: Majestic Erdtree golden pillar slams onto the ground
			S.beam({
				"t0": 0.14, "t1": 0.84, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.02, 0.0], "pos1": [0.0, 7.0, 0.0],
				"scale0": [1.22, 1.0, 1.22], "scale1": [0.12, 1.0, 0.12],
				"c0": 2, "c1": 3, "hdr": 4.8, "style": S.BEAM_PILLAR,
				"speed": 4.5, "swirl": 1.8, "turbulence": 0.14,
				"alpha_in": 0.08, "alpha_out": 0.5, "ease": S.EASE_OUT_CUBIC,
			}),
			# Rotating Erdtree double rune circle illuminated on the stone floor
			S.decal({
				"t0": 0.14, "t1": 0.96, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.8, 1.0, 0.8], "scale1": [3.6, 1.0, 3.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.2, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.0, "style": S.DECAL_RUNE,
				"alpha_in": 0.08, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Expanding impact grace shockwave ring
			S.decal({
				"t0": 0.15, "t1": 0.62, "count": 1, "seed_off": 71,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.5, 1.0, 0.5], "scale1": [4.4, 1.0, 4.4],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.DECAL_RING,
				"alpha_in": 0.08, "alpha_out": 0.68, "ease": S.EASE_OUT_CUBIC,
			}),
			# Climbing golden restoration ring rewriting the Tarnished feet-to-head
			S.ribbon({
				"t0": 0.20, "t1": 0.72, "count": 2, "seed_off": 97,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [1.08, 0.16, 1.08], "scale1": [0.92, 0.14, 0.92],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "stretch": 0.55, "turbulence": 0.12,
				"alpha_in": 0.08, "alpha_out": 0.35, "ease": S.EASE_OUT_QUAD,
			}),
			# Ascending luminous Great Rune motes spiraling up around the reborn warrior
			S.stream({
				"t0": 0.18, "t1": 0.98, "count": 30, "seed_off": 131,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 3.6, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "hdr": 5.0, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 0.95, "speed": 2.4,
				"gravity": 1.8, "drag": 0.45, "swirl": 2.8,
				"life_min": 0.4, "life_max": 0.95,
			}),
			# Glowing golden spirit-ash flakes drifting upward out of the grace light
			S.stream({
				"t0": 0.22, "t1": 1.0, "count": 26, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 2.9, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 1, "hdr": 2.9, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.85, "speed": 1.4,
				"gravity": 1.5, "drag": 0.7, "swirl": 1.8,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Radiant Site of Grace dynamic light
			S.light({
				"t0": 0.12, "t1": 0.92, "seed_off": 197,
				"pos0": [0.0, 1.5, 0.0], "pos1": [0.0, 1.2, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "light_range": 11.0,
				"alpha_in": 0.08, "alpha_out": 0.6, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
