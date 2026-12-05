extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "pickups/gem-spin",
	"category": "pickups",
	"theme": "crimson-amber-jewel",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#260512", "#A8143B", "#FF4E78", "#FFE6EC"],
		"layers": [
			# Faceted spinning royal ruby jewel
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.94, 0.0], "pos1": [0.0, 1.06, 0.0],
				"scale0": [0.42, 0.56, 0.42], "scale1": [0.42, 0.56, 0.42],
				"rot0": [0.12, 0.0, 0.0], "rot1": [0.12, 6.283, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 3.2, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Inner incandescent ruby heart
			S.shell({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.28, 0.36, 0.28], "scale1": [0.36, 0.44, 0.36],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.2, "turbulence": 0.2, "ease": S.EASE_PULSE,
			}),
			# Sweeping prismatic sheen ring orbiting the facets
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"scale0": [0.68, 0.22, 0.68], "scale1": [0.68, 0.22, 0.68],
				"rot0": [0.38, 0.0, 0.22], "rot1": [0.38, 6.283, 0.22],
				"c0": 2, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.4, "stretch": 0.35, "turbulence": 0.18, "ease": S.EASE_LINEAR,
			}),
			# Orbiting diamond-bright facet sparkles
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 53,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 5.2, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 0.72, "speed": 0.9, "gravity": 0.2, "drag": 0.8,
				"swirl": 2.2, "turbulence": 0.35, "life_min": 0.35, "life_max": 0.85,
			}),
			# Fine crimson stardust drifting gently upward
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 67,
				"pos0": [0.0, 0.72, 0.0], "pos1": [0.0, 1.65, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.02, 0.02, 0.02],
				"c0": 2, "c1": 1, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 3.4, "style": S.PARTICLE_ORB, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.52, "speed": 0.75, "gravity": 0.85, "drag": 0.5,
				"swirl": 1.2, "life_min": 0.45, "life_max": 0.9,
			}),
			# Refracted ruby caustic pattern slowly turning across the floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 83,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.25, 1.0, 1.25], "scale1": [1.4, 1.0, 1.4],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.6, "style": S.DECAL_RUNE, "ease": S.EASE_LINEAR,
			}),
			# Glowing ruby pickup light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 97,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 0.98, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.5, "light_range": 6.2, "turbulence": 0.15,
				"ease": S.EASE_PULSE,
			}),
		],
	}
