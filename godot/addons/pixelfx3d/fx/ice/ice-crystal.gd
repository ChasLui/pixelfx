extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/ice-crystal",
	"category": "ice",
	"theme": "Dark Moon Floating Frost Relic",
	"duration": 3.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0F223B", "#3B7EB5", "#A6E4FF", "#F5FDFF"],
		"layers": [
			# Soft 6-point frosted mandala resting on the ground beneath
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [1.35, 1.0, 1.35], "scale1": [1.60, 1.0, 1.60],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.0472, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.8, "style": S.DECAL_FROST, "ease": S.EASE_PULSE,
			}),
			# Primary levitating faceted ice crystal rotating smoothly
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 21,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.28, 0.0],
				"scale0": [0.42, 1.05, 0.42], "scale1": [0.42, 1.05, 0.42],
				"rot0": [0.08, 0.0, 0.05], "rot1": [0.08, 6.2832, 0.05],
				"c0": 1, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Delicate Fresnel aura envelope around the floating crystal
			S.shell({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.55, 0.0],
				"scale0": [0.58, 0.85, 0.58], "scale1": [0.68, 0.96, 0.68],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.1, "alpha_out": 0.1,
				"hdr": 2.4, "turbulence": 0.15, "ease": S.EASE_PULSE,
			}),
			# Twin miniature crystalline shards orbiting slowly
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 59,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.1, 0.26, 0.1], "scale1": [0.1, 0.26, 0.1],
				"rot0": [0.3, 0.0, 0.2], "rot1": [0.3, 6.2832, 0.2],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.6, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.85, "speed": 0.4,
				"swirl": 2.1, "life_min": 0.9, "life_max": 1.0,
			}),
			# Crisp 4-point specular facet glints flashing off the edges
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 83,
				"pos0": [0.0, 1.48, 0.0], "pos1": [0.0, 1.62, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.18, "alpha_out": 0.45,
				"hdr": 4.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.42, "speed": 0.25,
				"gravity": 0.1, "drag": 1.5, "life_min": 0.22, "life_max": 0.5,
			}),
			# Orbiting 6-fold dendritic frost stars drifting softly around it
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 117,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.75, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.18, "alpha_out": 0.45,
				"hdr": 3.6, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.95, "speed": 0.65,
				"gravity": 0.2, "drag": 0.6, "swirl": 1.8, "turbulence": 0.3,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Sparkling glacial frost vapour sinking off the relic
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 139,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 0.55, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [0.82, 0.82, 0.82],
				"c0": 2, "c1": 1, "alpha_in": 0.18, "alpha_out": 0.45,
				"hdr": 1.10, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_RING, "spread": 0.55, "speed": 0.7,
				"gravity": -0.45, "drag": 1.2, "swirl": 1.2, "turbulence": 0.32,
				"life_min": 0.5, "life_max": 0.95,
			}),
			# Serene glacial light radiating from the crystal
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.8, "turbulence": 0.12, "light_range": 6.5,
				"ease": S.EASE_PULSE,
			}),
		],
	}
