extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/frost-nova",
	"category": "ice",
	"theme": "Zamor Hoarfrost Nova",
	"duration": 3.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.82,
	"shake": 0.38,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Phase 1: anticipation frost motes spiralling inward to the caster
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 0.17, "count": 26, "seed_off": 13,
				"pos0": [0.0, 0.7, 0.0], "pos1": [0.0, 0.7, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.25,
				"hdr": 4.2, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_IMPLODE, "spread": 2.6, "speed": 4.8,
				"swirl": 3.8, "life_min": 0.7, "life_max": 1.0,
			}),
			# Phase 2: hero white-blue detonation dome flash + anamorphic frost flare
			S.shell({
				"t0": 0.14, "t1": 0.32,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 0.55, 0.0],
				"scale0": [0.4, 0.4, 0.4], "scale1": [3.6, 2.2, 3.6],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.68,
				"hdr": 5.4, "turbulence": 0.32, "ease": S.EASE_OUT_CUBIC,
			}),
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.14, "t1": 0.30, "count": 4, "seed_off": 31,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 0.90, 0.0],
				"scale0": [2.2, 0.75, 1.0], "scale1": [0.22, 0.10, 0.22],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.65,
				"hdr": 6.2, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.28, "speed": 0.6,
				"ease": S.EASE_POP, "life_min": 0.55, "life_max": 1.0,
			}),
			# Expanding sharp radial shockwave ring on the stone floor
			S.decal({
				"t0": 0.15, "t1": 0.42,
				"pos0": [0.0, 0.04, 0.0], "pos1": [0.0, 0.04, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [6.4, 1.0, 6.4],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.6,
				"hdr": 4.6, "style": S.DECAL_RING, "ease": S.EASE_OUT_CUBIC,
			}),
			# Persistent 6-point frostbite rime mandala creeping across the arena floor
			S.decal({
				"t0": 0.14, "t1": 0.98,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.7, 1.0, 0.7], "scale1": [5.8, 1.0, 5.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.42, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.32,
				"hdr": 3.4, "style": S.DECAL_FROST, "ease": S.EASE_OUT_CUBIC,
			}),
			# Inner ring of erupting faceted ice crystals
			S.solid({
				"t0": 0.15, "t1": 0.86, "count": 10, "seed_off": 47,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.08, 0.0],
				"scale0": [0.22, 0.25, 0.22], "scale1": [0.3, 1.45, 0.3],
				"rot0": [0.25, 0.0, 0.0], "rot1": [0.34, 0.0, 0.0],
				"c0": 1, "c1": 3, "alpha_in": 0.07, "alpha_out": 0.28,
				"hdr": 2.6, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_RING, "spread": 1.35, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Outer staggered crown of tall jagged crystal blades
			S.solid({
				"t0": 0.22, "t1": 0.92, "count": 16, "seed_off": 83,
				"pos0": [0.0, 0.0, 0.0], "pos1": [0.0, 0.06, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [0.34, 1.85, 0.34],
				"rot0": [0.32, 0.2, 0.0], "rot1": [0.42, 0.2, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.3,
				"hdr": 2.4, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_RING, "spread": 2.55, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Low creeping glacial mist rolling outward along the ground
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.16, "t1": 0.96, "count": 32, "seed_off": 113,
				"pos0": [0.0, 0.28, 0.0], "pos1": [0.0, 0.55, 0.0],
				"scale0": [0.5, 0.5, 0.5], "scale1": [1.55, 1.55, 1.55],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.5,
				"hdr": 1.15, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_RING, "spread": 0.8, "speed": 3.6,
				"gravity": -0.25, "drag": 1.9, "turbulence": 0.48,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Drifting 6-fold dendritic snowflakes & crystalline sparkles lingering in the cold air
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.16, "t1": 1.0, "count": 38, "seed_off": 157,
				"pos0": [0.0, 0.5, 0.0], "pos1": [0.0, 1.8, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 4.0, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_SPHERE, "spread": 1.2, "speed": 4.4,
				"gravity": -1.1, "drag": 2.4, "swirl": 1.2, "turbulence": 0.55,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Intense nova flash decaying into icy afterglow
			S.light({
				"t0": 0.12, "t1": 0.85,
				"pos0": [0.0, 1.1, 0.0], "pos1": [0.0, 1.1, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.65,
				"hdr": 6.0, "turbulence": 0.12, "light_range": 10.5,
				"ease": S.EASE_OUT_CUBIC,
			}),
		],
	}
