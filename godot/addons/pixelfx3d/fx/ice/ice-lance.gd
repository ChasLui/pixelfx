extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ice/ice-lance",
	"category": "ice",
	"theme": "Carian Glintstone Ice Lance",
	"duration": 0.8,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 1.25,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["frostbite"],
		"layers": [
			# Subtle ground frost rime wake trailing below the flying lance
			S.decal({
				"t0": 0.0, "t1": 1.0,
				"pos0": [-0.35, 0.03, 0.0], "pos1": [-0.35, 0.03, 0.0],
				"scale0": [2.2, 1.0, 1.0], "scale1": [2.6, 1.0, 1.15],
				"c0": 2, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.4, "style": S.DECAL_FROST, "ease": S.EASE_PULSE,
			}),
			# Faceted crystal spearhead flying point-first along +X
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 17,
				"pos0": [-0.35, 0.0, 0.0], "pos1": [-0.35, 0.0, 0.0],
				"scale0": [0.24, 1.95, 0.24], "scale1": [0.24, 1.95, 0.24],
				"rot0": [0.0, 0.0, -1.5708], "rot1": [3.1416, 0.0, -1.5708],
				"c0": 1, "c1": 3, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.2, "style": S.SOLID_CRYSTAL, "ease": S.EASE_LINEAR,
			}),
			# Incandescent core pulse running along the spear shaft
			S.beam({
				"t0": 0.0, "t1": 1.0,
				"pos0": [-2.1, 0.0, 0.0], "pos1": [1.55, 0.0, 0.0],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.06, 1.0, 0.06],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 4.6, "style": S.BEAM_LASER, "speed": 9.0,
				"swirl": 2.0, "turbulence": 0.15, "ease": S.EASE_LINEAR,
			}),
			# Shearing Mach-collar rings of cold air peeling off the tip
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 39,
				"pos0": [1.1, 0.0, 0.0], "pos1": [-1.2, 0.0, 0.0],
				"scale0": [0.35, 0.35, 0.35], "scale1": [0.95, 0.45, 0.95],
				"rot0": [0.0, 0.0, 1.5708], "rot1": [3.1416, 0.0, 1.5708],
				"c0": 3, "c1": 2, "alpha_in": 0.1, "alpha_out": 0.35,
				"hdr": 3.4, "arc_span": 0.9, "stretch": 0.4,
				"turbulence": 0.2, "ease": S.EASE_OUT_QUAD,
			}),
			# Sparkling glacial vapour wake peeling off behind the lance
			S.stream({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.0, "t1": 1.0, "count": 22, "seed_off": 67,
				"pos0": [0.8, 0.0, 0.0], "pos1": [-2.8, 0.0, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.68, 0.68, 0.68],
				"c0": 2, "c1": 1, "alpha_in": 0.1, "alpha_out": 0.45,
				"hdr": 1.12, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_CONE, "spread": 0.22, "speed": 5.5,
				"gravity": -0.3, "drag": 1.2, "turbulence": 0.35,
				"life_min": 0.35, "life_max": 0.8,
			}),
			# Dendritic 6-fold frost stars spiralling in the lance slipstream
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 81,
				"pos0": [0.9, 0.0, 0.0], "pos1": [-2.5, 0.0, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.05, 0.05, 0.05],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.38,
				"hdr": 3.8, "style": S.PARTICLE_FROST,
				"emit_mode": S.EMIT_CONE, "spread": 0.26, "speed": 4.8,
				"gravity": -0.3, "drag": 1.0, "swirl": 2.4, "turbulence": 0.35,
				"life_min": 0.35, "life_max": 0.8,
			}),
			# High-velocity crystalline streaks and shed frost splinters
			S.stream({
				"batch_mode": S.MODE_ADD,
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 93,
				"pos0": [1.0, 0.0, 0.0], "pos1": [-2.6, 0.0, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.38,
				"hdr": 4.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.2, "speed": 6.8,
				"gravity": -0.4, "drag": 0.7, "stretch": 3.2,
				"life_min": 0.3, "life_max": 0.75,
			}),
			# Shed mini crystal chips tumbling in the slipstream
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 121,
				"pos0": [0.5, 0.0, 0.0], "pos1": [-2.2, -0.15, 0.0],
				"scale0": [0.08, 0.2, 0.08], "scale1": [0.03, 0.08, 0.03],
				"rot0": [0.0, 0.0, 0.0], "rot1": [4.8, 3.6, 5.2],
				"c0": 2, "c1": 3, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 2.8, "style": S.SOLID_SHARD,
				"emit_mode": S.EMIT_CONE, "spread": 0.26, "speed": 4.6,
				"gravity": -1.8, "drag": 0.8, "life_min": 0.35, "life_max": 0.85,
			}),
			# Piercing lance tip light
			S.light({
				"t0": 0.0, "t1": 1.0,
				"pos0": [0.6, 0.0, 0.0], "pos1": [0.6, 0.0, 0.0],
				"c0": 3, "c1": 2, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 3.8, "turbulence": 0.18, "light_range": 6.0,
				"ease": S.EASE_LINEAR,
			}),
		],
	}
