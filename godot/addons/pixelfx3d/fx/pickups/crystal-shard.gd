extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/crystal-shard",
	"category": "pickups",
	"theme": "amber-starlight-shard",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#241005", "#A64B12", "#FFA838", "#FFF2CC"],
		"layers": [
			# Primary tilted fractured crystal shard rotating serenely
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 17,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.34, 0.84, 0.28], "scale1": [0.34, 0.84, 0.28],
				"rot0": [0.18, 0.0, 0.22], "rot1": [0.18, 6.283, 0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.0, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Orbiting fractured splinters suspended around the relic
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 4, "seed_off": 29,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 1.04, 0.0],
				"scale0": [0.10, 0.26, 0.09], "scale1": [0.10, 0.26, 0.09],
				"rot0": [0.3, 0.0, 0.4], "rot1": [0.3, 6.283, 0.4],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.6, "style": S.SOLID_SHARD, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.68, "speed": 1.4, "swirl": 1.8, "ease": S.EASE_LINEAR,
			}),
			# Translucent internal amber fracture glow shell
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.38, 0.68, 0.38], "scale1": [0.46, 0.78, 0.46],
				"rot0": [0.15, 0.0, 0.2], "rot1": [0.15, -3.14, 0.2],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.4, "turbulence": 0.28, "ease": S.EASE_PULSE,
			}),
			# Rising helical rune motes shedding from the shard
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 59,
				"pos0": [0.0, 0.62, 0.0], "pos1": [0.0, 1.8, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.2, "style": S.PARTICLE_RUNE, "emit_mode": S.EMIT_HELIX,
				"spread": 0.62, "speed": 0.95, "gravity": 0.85, "drag": 0.45,
				"swirl": 2.0, "turbulence": 0.35, "life_min": 0.45, "life_max": 0.92,
			}),
			# Crisp facet star glints flashing along the ridge
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 73,
				"pos0": [0.0, 1.02, 0.0], "pos1": [0.0, 1.1, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.5,
				"hdr": 5.4, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.44, "speed": 0.35, "gravity": 0.15, "drag": 1.6,
				"life_min": 0.3, "life_max": 0.72,
			}),
			# Ground geometric hex crystal projection
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.35, 1.0, 1.35], "scale1": [1.55, 1.0, 1.55],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.57, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.4, "style": S.DECAL_HEX, "ease": S.EASE_PULSE,
			}),
			# Warm amber crystal light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 101,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "light_range": 6.0, "turbulence": 0.12,
				"ease": S.EASE_PULSE,
			}),
		],
	}
